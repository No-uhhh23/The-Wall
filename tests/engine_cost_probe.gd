extends SceneTree
## What the engine's own per-frame work costs, by switching one kind of work off at a time:
## physics, animation players and trees, skeleton modifiers, CPU particles, 3D sound, scripts.
## Mean frame over N frames for each, and with a real window on a real card also the render-side
## processor time and the graphics card's time, so the cost of drawing moving things shows too.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/engine_cost_probe.gd [-- --scene=beyond --frames=300]
##   On the PC: godot --rendering-driver vulkan --windowed --resolution 1920x1080 --position 12000,12000 --audio-driver Dummy \
##     --path . --script res://tests/engine_cost_probe.gd -- [--scene=beyond] [--at=x,z,yaw]

var scene := "outpost"
var frames := 300


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scene = a.substr(8)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
	_run.call_deferred()


var cpu := 0.0
var gpu := 0.0


func _mean() -> float:
	for i in 30:
		await process_frame
	var v := root.get_viewport_rid()
	cpu = 0.0
	gpu = 0.0
	var t0 := Time.get_ticks_usec()
	for i in frames:
		await process_frame
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(v) + RenderingServer.get_frame_setup_time_cpu()
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(v)
	cpu /= frames
	gpu /= frames
	return (Time.get_ticks_usec() - t0) / 1000.0 / frames


var _sun_mode := {}
var _sun_reach := {}


## The suns that cast shadows (their settings kept, to put back).
func _suns() -> Array:
	var out := []
	for l: DirectionalLight3D in root.find_children("*", "DirectionalLight3D", true, false):
		if l.visible and (l.shadow_enabled or _sun_mode.has(l)):
			if not _sun_mode.has(l):
				_sun_mode[l] = l.directional_shadow_mode
				_sun_reach[l] = l.directional_shadow_max_distance
			out.append(l)
	return out


## DayNight sets the sun's shadow every frame: hold it while a shadow setting is changed.
func _day_night(on: bool) -> void:
	for n in root.find_children("*", "", true, false):
		var sc: Script = n.get_script()
		if sc and sc.resource_path.ends_with("day_night.gd"):
			n.set_process(on)
			n.set_physics_process(on)


func _hide(on: bool, group: String) -> void:
	for n in get_nodes_in_group(group):
		if n is Node3D:
			n.visible = on


func _run() -> void:
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	Engine.max_fps = 0
	SaveGame.intro_done = true
	if scene == "beyond":
		BeyondTravel.enter(self, &"verdant_gate")
	else:
		change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
	var loading: Node = root.get_node("Loading")
	await process_frame
	var t := Time.get_ticks_msec()
	while loading.get("busy") and Time.get_ticks_msec() - t < 900000:
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame
	await create_timer(25.0).timeout
	var w := current_scene
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at=") and w and w.get("player"):
			var p := a.substr(5).split(",")
			var pl: Node3D = w.player
			pl.global_position = Vector3(float(p[0]), pl.global_position.y + 30.0, float(p[1]))
			await create_timer(3.0).timeout
			if pl.get_node_or_null("PlayerController"):
				pl.get_node("PlayerController")._yaw = deg_to_rad(float(p[2]) if p.size() > 2 else 0.0)
			await create_timer(5.0).timeout
	print("ENGINE scene %s, nodes %d" % [w.name if w else "?", get_node_count()])
	var base := await _mean()
	print("ENGINE all on: %.2f ms a frame, render cpu %.2f, gpu %.2f" % [base, cpu, gpu])
	paused = true
	var p_ms := await _mean()
	print("ENGINE whole game paused: %.2f ms a frame, render cpu %.2f, gpu %.2f" % [p_ms, cpu, gpu])
	paused = false
	var tests := {
		"physics": func(on: bool) -> void: PhysicsServer3D.set_active(on),
		"animation players/trees": func(on: bool) -> void:
			for n in root.find_children("*", "AnimationMixer", true, false): n.active = on,
		"skeletons (modifiers, bones)": func(on: bool) -> void:
			for n in root.find_children("*", "Skeleton3D", true, false): n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED,
		"CPU particles": func(on: bool) -> void:
			for n in root.find_children("*", "CPUParticles3D", true, false): n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED,
		"3D sound": func(on: bool) -> void:
			for n in root.find_children("*", "AudioStreamPlayer3D", true, false): n.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED,
		"GPU particles": func(on: bool) -> void:
			for n in root.find_children("*", "GPUParticles3D", true, false): n.emitting = on,
		"sun shadows off": func(on: bool) -> void:
			_day_night(on)
			for l in _suns(): l.shadow_enabled = on,
		"sun shadows 2 splits": func(on: bool) -> void:
			_day_night(on)
			for l in _suns(): l.directional_shadow_mode = _sun_mode[l] if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS,
		"sun shadows reach 100 m": func(on: bool) -> void:
			_day_night(on)
			for l in _suns(): l.directional_shadow_max_distance = _sun_reach[l] if on else 100.0,
		"people and mobs hidden": func(on: bool) -> void:
			for n in root.find_children("*", "CharacterBody3D", true, false):
				if n != w.get("player"): n.visible = on,
	}
	for name: String in tests:
		var f: Callable = tests[name]
		f.call(false)
		var off := await _mean()
		f.call(true)
		var oc := cpu
		var og := gpu
		var back := await _mean()
		print("ENGINE %-30s off %.2f ms (render cpu %.2f, gpu %.2f), back on %.2f ms (cpu %.2f, gpu %.2f) -> costs about %.2f ms" % [name, off, oc, og, back, cpu, gpu, (back + base) / 2.0 - off])
		base = back
	OS.kill(OS.get_process_id())
