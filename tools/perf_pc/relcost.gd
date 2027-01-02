extends Node
const TOWN := [Vector2(26, -133), Vector2(-16, -67), Vector2(3, -100)]
const BEYOND := [Vector2(-339, -159), Vector2(-431, -1065), Vector2(-395, -1651), Vector2(-558, 99)]
var t: SceneTree
func _ready() -> void:
	t = get_tree()
	_run.call_deferred()
func _loaded(from: Node) -> void:
	var loading: Node = t.root.get_node("Loading")
	await t.process_frame
	while t.current_scene == from or loading.get("busy") or not (t.current_scene and t.current_scene.get("player")):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			t.root.push_input(k)
		await t.process_frame
## The same four views a spot as tests/part_cost.gd: frame, then drawing on the processor and on the card.
func _spot(l: String, at: Vector2) -> void:
	var pl: Node3D = t.current_scene.player
	pl.global_position = Vector3(at.x, pl.global_position.y + 40.0, at.y)
	var ctl: Node = pl.get_node_or_null("PlayerController")
	await t.create_timer(12.0).timeout
	var v := t.root.get_viewport_rid()
	for y in [0, 90, 180, 270]:
		if ctl:
			ctl._yaw = deg_to_rad(y)
		await t.create_timer(1.5).timeout
		var s := Time.get_ticks_usec()
		var cpu := 0.0
		var gpu := 0.0
		for i in 150:
			await t.process_frame
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(v) + RenderingServer.get_frame_setup_time_cpu()
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
		_say("REL debug=%s %s facing %d: frame %.2f, drawing on the processor %.2f, card %.2f, size %s" % [OS.is_debug_build(), l, y,
			(Time.get_ticks_usec() - s) / 150000.0, cpu / 150.0, gpu / 150.0, t.root.size])
## The engine for finished games keeps printed lines back and loses them at the end: they go into a file as well,
## user://relcost_debug.txt or user://relcost_release.txt, started anew by each run.
var _file: FileAccess
func _say(line: String) -> void:
	if _file == null:
		_file = FileAccess.open("user://relcost_%s.txt" % ("debug" if OS.is_debug_build() else "release"), FileAccess.WRITE)
	_file.store_line(line)
	_file.flush()
	print(line)
func _free_run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
func _run() -> void:
	await t.process_frame
	while t.current_scene == null:
		await t.process_frame
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	SaveGame.intro_done = true
	RenderingServer.viewport_set_measure_render_time(t.root.get_viewport_rid(), true)
	var t0 := Time.get_ticks_msec()
	var was := t.current_scene
	t.change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
	await _loaded(was)
	_say("REL town load %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_free_run()
	await t.create_timer(20.0).timeout
	for i in 3: await _spot("town %d" % i, TOWN[i])
	if OS.get_environment('ONLY') == 'town':
		_say('REL done')
		OS.kill(OS.get_process_id())
	t0 = Time.get_ticks_msec()
	was = t.current_scene
	BeyondTravel.enter(t, &"verdant_gate")
	await _loaded(was)
	_say("REL beyond load %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	_free_run()
	await t.create_timer(20.0).timeout
	for i in 4: await _spot("beyond %d" % i, BEYOND[i])
	_say("REL done")
	OS.kill(OS.get_process_id())
