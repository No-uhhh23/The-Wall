extends SceneTree
# Minimal debugger peer: turns the script profiler on when the game says so, prints totals.
var tcp := TCPServer.new()
var peer: PacketPeerStream
var con: StreamPeerTCP
var names := {}
var sums := {}   # id -> [calls, self, total]
var srv := {}
var frames := 0
var fr := [0.0,0.0,0.0,0.0,0.0]
var on := false
var stop_t := -1
func _initialize() -> void:
	tcp.listen(int(OS.get_cmdline_user_args()[0]), "127.0.0.1")
func send(m: String, d: Array) -> void:
	peer.put_var([m, 1, d])
var main_id: Variant = null
func _process(_d: float) -> bool:
	if con == null:
		if tcp.is_connection_available():
			con = tcp.take_connection()
			peer = PacketPeerStream.new()
			peer.input_buffer_max_size = 1 << 26
			peer.output_buffer_max_size = 1 << 22
			peer.stream_peer = con
		return false
	con.poll()
	while peer.get_available_packet_count() > 0:
		var v: Variant = peer.get_var()
		if not (v is Array) or v.size() < 3: continue
		var m := String(v[0])
		var d: Array = v[2]
		if m == "servers:function_signature": names[d[1]] = String(d[0])
		elif m == "servers:profile_frame" and on: _frame(d)
		elif m == "probe:start":
			sums.clear(); srv.clear(); frames = 0; fr = [0.0,0.0,0.0,0.0,0.0]; on = true
			peer.put_var(["profiler:servers", v[1], [true, [512, true]]])
		elif m == "probe:stop":
			peer.put_var(["profiler:servers", v[1], [false]])
			on = false
			_report(String(d[0]))
		elif m == "error" and OS.get_environment("ERR") != "": print(d)
		elif m == "debug_enter": print("BREAK ", d); peer.put_var(["continue", v[1], []])
	if con.get_status() != StreamPeerTCP.STATUS_CONNECTED: quit()
	return false
func _frame(d: Array) -> void:
	frames += 1
	for i in 5: fr[i] += float(d[1 + i])
	var i := 6
	var ns: int = d[i]; i += 1
	for s in ns:
		var nm := String(d[i]); var c: int = d[i + 1]; i += 2
		for k in c / 2:
			var key := nm + "." + String(d[i]); srv[key] = srv.get(key, 0.0) + float(d[i + 1]); i += 2
	var n: int = d[i]; i += 1
	for k in n / 5:
		var a: Array = sums.get(d[i], [0, 0.0, 0.0])
		a[0] += int(d[i + 1]); a[1] += float(d[i + 2]); a[2] += float(d[i + 3])
		sums[d[i]] = a; i += 5
func _report(label: String) -> void:
	var f := maxf(frames, 1)
	print("==== %s: %d frames; per frame ms: frame %.2f process %.2f physics %.2f physframe %.2f script %.2f" % [label, frames, fr[0]*1000/f, fr[1]*1000/f, fr[2]*1000/f, fr[3]*1000/f, fr[4]*1000/f])
	for k in srv: if srv[k] * 1000 / f > 0.02: print("  srv %-40s %.3f" % [k, srv[k] * 1000 / f])
	for mode in [2, 1]:
		var ids := sums.keys()
		ids.sort_custom(func(a, b): return sums[a][mode] > sums[b][mode])
		print("  -- by ", "total" if mode == 2 else "self")
		for id in ids.slice(0, 400):
			print("  %7.3f total %7.3f self  %7.1f calls  %s" % [sums[id][2] * 1000 / f, sums[id][1] * 1000 / f, sums[id][0] / f, names.get(id, "?")])
