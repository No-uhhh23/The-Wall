extends SceneTree
## Frame-time probe (CPU side: scripts, physics, scene work). Headless, so the
## GPU is not measured: rendering cost has to be judged in a real window.
## Walks/sprints the player around the outpost and then the land beyond,
## turning slowly, and reports average / worst frame times and the spikes.
##   Godot --headless --path . --script res://tests/perf_probe.gd [-- --secs=20 --only=beyond]

var secs := 20.0
var only := ""
var _hist: Array = []          # [usec, process_ms, physics_ms, t, added]
var _added := {}               # what entered the tree this frame: owner name -> count


func _on_added(n: Node) -> void:
	var p := n
	var key := String(n.name)
	while p and p.get_parent() and p.get_parent() != current_scene:
		p = p.get_parent()
	if p:
		key = String(p.name).left(24)
	_added[key] = _added.get(key, 0) + 1


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--secs="):
			secs = float(a.substr(7))
		elif a.begins_with("--only="):
			only = a.substr(7)
	node_added.connect(_on_added)
	_run.call_deferred()


func _wait_loading() -> void:
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame


func _player() -> Node3D:
	return current_scene.find_child("Player", true, false) as Node3D if current_scene else null


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0   # headless sleeps ~6.9 ms a frame otherwise
	if only == "" or only == "outpost":
		change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
		await _wait_loading()
		for i in 30:
			await process_frame
		await _measure("outpost")
	if only == "" or only == "beyond":
		BeyondTravel.enter(self, &"verdant_gate")
		await _wait_loading()
		while current_scene == null or not current_scene.get("ready_to_play"):
			await process_frame
		for i in 30:
			await process_frame
		await _measure("beyond")
	quit(0)


func _measure(label: String) -> void:
	_hist.clear()
	var p := _player()
	var ctl: Node = p.get_node_or_null("PlayerController") if p else null
	Input.action_press("move_forward")
	var t0 := Time.get_ticks_usec()
	var last := t0
	var phase := 0.0
	while (Time.get_ticks_usec() - t0) < secs * 1e6:
		_added = {}
		await process_frame
		var now := Time.get_ticks_usec()
		var t := (now - t0) / 1e6
		phase = t
		if ctl and "_yaw" in ctl:
			ctl._yaw += 0.01
		# alternate walk and sprint every 4 s
		if int(t / 4.0) % 2 == 1:
			Input.action_press("sprint")
		else:
			Input.action_release("sprint")
		_hist.append([now - last, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
				Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, t, _added])
		last = now
	Input.action_release("move_forward")
	Input.action_release("sprint")
	var frames := _hist.map(func(h): return h[0] / 1000.0)
	frames.sort()
	var n := frames.size()
	var total := 0.0
	for f in frames:
		total += f
	var over16 := frames.filter(func(f): return f > 16.6).size()
	var over33 := frames.filter(func(f): return f > 33.3).size()
	var proc := 0.0
	var phys := 0.0
	for h in _hist:
		proc += h[1]
		phys += h[2]
	print("[perf] %s: %d frames in %.1fs  avg %.2f ms  p50 %.2f  p95 %.2f  p99 %.2f  max %.2f  >16.6ms: %d  >33ms: %d  avg process %.2f ms  physics %.2f ms  nodes %d  objects %d" % [
		label, n, secs, total / n, frames[n / 2], frames[int(n * 0.95)], frames[int(n * 0.99)], frames[n - 1],
		over16, over33, proc / n, phys / n, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	var spikes := _hist.filter(func(h): return h[0] > 16600)
	spikes.sort_custom(func(a, b): return a[0] > b[0])
	for s in spikes.slice(0, 12):
		print("[perf]   spike %.1f ms at t=%.2fs (process %.1f, physics %.1f) added %s" % [s[0] / 1000.0, s[3], s[1], s[2], str(s[4]).left(200)])
	if p:
		print("[perf]   player ended at ", p.global_position)
