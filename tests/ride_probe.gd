extends SceneTree
## What a ride through the land beyond costs: every script's _process and
## _physics_process is called from here and timed, so long frames have names.
##   godot --headless --path . --script res://tests/ride_probe.gd -- [--from=x,z] [--to=x,z] [--speed=16] [--seconds=30] [--no-mobs]
## With a renderer (--rendering-driver opengl3) it also prints draw calls and triangles.

var from := Vector2(0, 1500)
var to := Vector2(-1000, -3000)
var speed := 16.0
var seconds := 30.0
var _proc: Array[Node] = []
var _phys: Array[Node] = []
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var _known := {}
var _sum := {}        # name -> [usec, calls, worst usec]
var _frame := {}      # name -> usec this frame
var _new: Array[Node] = []
var _tick_from := 0
var _draw_from := 0
var _draw_us := 0             # the last picture, from asking for it to having it
var _came: Array = []        # what was added this frame


class Driver extends Node:
	var probe
	func _ready() -> void:
		process_priority = 10000
		process_physics_priority = 10000
	func _process(d: float) -> void:
		probe.drive(d, false)
	func _physics_process(d: float) -> void:
		probe.drive(d, true)


## First in every physics tick: from here to Driver the engine's own nodes run
## (sounds, skeletons, timers), which no script's time shows.
class Early extends Node:
	var probe
	func _ready() -> void:
		process_physics_priority = -10000
	func _physics_process(_d: float) -> void:
		probe._tick_from = Time.get_ticks_usec()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var v := a.get_slice("=", 1)
		if a.begins_with("--from="):
			from = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
		elif a.begins_with("--to="):
			to = Vector2(float(v.get_slice(",", 0)), float(v.get_slice(",", 1)))
		elif a.begins_with("--speed="):
			speed = float(v)
		elif a.begins_with("--seconds="):
			seconds = float(v)
	_run.call_deferred()


func _take(n: Node) -> void:
	# FrameLog takes the time from its first node to its last. Called from here, in our
	# order, it booked every whole frame as physics (the "physics stops" of Dec 23).
	if n is FrameLog or n is FrameLog.Start:
		return
	if n.get_script() == null or n is Driver or n is Early or _known.has(n.get_instance_id()):
		return
	_known[n.get_instance_id()] = true
	if n.has_method("_process"):
		_proc.append(n)
	if n.has_method("_physics_process"):
		_phys.append(n)


func _name(n: Node) -> String:
	var s: Script = n.get_script()
	var p := s.resource_path.get_file()
	return p if p != "" else "<in %s>" % (n.get_parent().get_script().resource_path.get_file() if n.get_parent() and n.get_parent().get_script() else String(n.name))


func drive(d: float, physics: bool) -> void:
	if physics and _tick_from > 0:
		_note("(engine, physics)", Time.get_ticks_usec() - _tick_from)
	for n in _new:
		if is_instance_valid(n):
			_take(n)
	_new.clear()
	var list := _phys if physics else _proc
	var gone := false
	for n: Variant in list.duplicate():
		if not is_instance_valid(n) or not n.is_inside_tree():
			gone = true
			continue
		var node: Node = n
		if physics:
			if node.is_physics_processing():
				node.set_meta("_pp", true)
			if not node.get_meta("_pp", false) or not node.can_process():
				continue
			node.set_physics_process(true)
			var t := Time.get_ticks_usec()
			node._physics_process(d)
			_note(_name(node) + " (physics)", Time.get_ticks_usec() - t)
			if is_instance_valid(node):
				node.set_meta("_pp", node.is_physics_processing())
				node.set_physics_process(false)
		else:
			if node.is_processing():
				node.set_meta("_p", true)
			if not node.get_meta("_p", false) or not node.can_process():
				continue
			node.set_process(true)
			var t := Time.get_ticks_usec()
			node._process(d)
			_note(_name(node), Time.get_ticks_usec() - t)
			if is_instance_valid(node):
				node.set_meta("_p", node.is_processing())
				node.set_process(false)
	if gone:
		list.assign(list.filter(func(n: Variant) -> bool: return is_instance_valid(n)))


func _note(what: String, usec: int) -> void:
	var v: Array = _sum.get_or_add(what, [0, 0, 0])
	v[0] += usec
	v[1] += 1
	v[2] = maxi(v[2], usec)
	_frame[what] = _frame.get(what, 0) + usec


## What the graphics side did up to now: pipelines begun (surface, draw, special; the first kind in the
## background, "draw" while the frame waits), MB of textures and buffers, and what FirstLook holds back.
func _card() -> Array:
	var i := RenderingServer
	var look := root.find_child("FirstLook", true, false)
	return [i.get_rendering_info(i.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE), i.get_rendering_info(i.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW),
		i.get_rendering_info(i.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION), i.get_rendering_info(i.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		i.get_rendering_info(i.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0, look.holding() if look else 0]


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 60
	load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame
	while current_scene == null or not current_scene.get("ready_to_play"):
		await process_frame
	var land := current_scene
	while not land.north_ready:
		await process_frame
	var player: Node3D = land.player
	player.global_position = Vector3(from.x, land.gen.height_at(from.x, from.y) + 1.0, from.y)
	player.set_physics_process(false)
	for c in player.get_children():
		if c.has_method("_physics_process") and c.name == "PlayerController":
			c.set_physics_process(false)
	await create_timer(12.0).timeout
	var drawn := DisplayServer.get_name() != "headless"
	node_added.connect(func(n: Node) -> void:
		_new.append(n)
		if _came.size() < 400:
			_came.append("%s/%s" % [n.get_parent().name, n.name]))
	var all: Array[Node] = [root]
	while not all.is_empty():
		var n: Node = all.pop_back()
		_take(n)
		all.append_array(n.get_children())
	_phys.erase(player)
	var ctl := player.get_node_or_null("PlayerController")
	_phys.erase(ctl)
	var driver := Driver.new()
	driver.probe = self
	root.add_child(driver)
	var early := Early.new()
	early.probe = self
	root.add_child(early)
	Pace.record = true
	var way := (to - from).normalized()
	var times: Array = []
	var long: Array = []
	var last := Time.get_ticks_usec()
	var t0 := last
	var draws := 0
	var tris := 0
	var frames := 0
	var frames_log := root.find_child("FrameLog", true, false)
	RenderingServer.frame_pre_draw.connect(func() -> void: _draw_from = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _draw_us = Time.get_ticks_usec() - _draw_from)
	var card := _card()
	var before := card           # the frame before counts too: work begun there can hold up this one
	while (last - t0) / 1e6 < seconds:
		_frame = {}
		_came = []
		Pace.log = []
		var nodes := get_node_count()
		await process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - last) / 1000.0
		last = now
		var at := from + way * speed * (now - t0) / 1e6
		player.global_position = Vector3(at.x, land.gen.height_at(at.x, at.y) + 0.1, at.y)
		times.append(ms)
		frames += 1
		if drawn:
			draws += int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			tris += int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		var now_card := _card()
		var made := []
		for i in 3:
			made.append("%d+%d" % [card[i] - before[i], now_card[i] - card[i]])
		# Which part of the frame: FrameLog's cut runs from drawing to drawing, so its last whole frame ends
		# inside this one; the drawing after it is what is left. "sort" is the engine's own time to set the picture up.
		var vp := root.get_viewport_rid()
		var graphics := "%s, draw %.0f, sort %.0f+%.0f, card %.0f ms, " % [
			Array(frames_log.parts).map(func(v: float) -> String: return "%.0f" % v) if frames_log else "", _draw_us / 1000.0, RenderingServer.get_frame_setup_time_cpu(),
			RenderingServer.viewport_get_measured_render_time_cpu(vp), RenderingServer.viewport_get_measured_render_time_gpu(vp)] + "pipelines %s, textures %+.1f MB, buffers %+.1f MB, held back %d>%d" % ["/".join(made), now_card[3] - before[3], now_card[4] - before[4], before[5], now_card[5]]
		before = card
		card = now_card
		if ms > 25.0:
			var top: Array = _frame.keys()
			var f := _frame
			top.sort_custom(func(a: String, b: String) -> bool: return f[a] > f[b])
			var parts: Array = top.slice(0, 4).map(func(k: String) -> String: return "%s %.1f" % [k, f[k] / 1000.0])
			var built: Array = Pace.log.slice(0, 6).map(func(e: Array) -> String: return e[1])
			long.append([ms, "%.1f ms at %.0f,%.0f nodes +%d: %s   PARTS(builders,scripts,physics,late,rest) %s   CAME %s   BUILT %s" % [ms, at.x, at.y, get_node_count() - nodes, ", ".join(parts), graphics, ", ".join(_came.slice(0, 8)), ", ".join(built)]])
	times.sort()
	print("RIDE %d frames, median %.1f, 95%% %.1f, 99%% %.1f, worst %.1f ms; over 25 ms: %d" % [frames, times[frames / 2], times[int(frames * 0.95)], times[int(frames * 0.99)], times[-1], long.size()])
	if drawn:
		print("RIDE draws %d, triangles %.2fM" % [draws / frames, tris / float(frames) / 1e6])
	var names: Array = _sum.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return _sum[a][0] > _sum[b][0])
	for k: String in names.slice(0, 22):
		print("RIDE  %-38s %.3f ms a frame, %d calls a frame, worst %.1f ms" % [k, _sum[k][0] / 1000.0 / frames, _sum[k][1] / frames, _sum[k][2] / 1000.0])
	long.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for l: Array in long.slice(0, 20):
		print("RIDE LONG ", l[1])
	OS.kill(OS.get_process_id())
