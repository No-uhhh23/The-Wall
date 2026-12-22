extends SceneTree
## What the castles cost the graphics card, in the real land beyond: outside
## the gate, inside the courtyard and in the hall, with parts switched off in
## turn so another program using the card weighs on all of them alike. Needs a
## real graphics card for honest times, with nothing else using it. On Noah's PC,
## only with a fresh yes from Noah:
##   godot --path . --audio-driver Dummy --windowed --resolution 3840x2160 --position 12000,12000 \
##     --script res://tests/castle_cost_test.gd -- [--castles=Duskhold,SunscarBastion] [--rounds=6]

var args := {"castles": "Duskhold,FrostfangCitadel,SunscarBastion", "rounds": "6"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	root.disable_3d = true
	WorldTime.set_time(2, 14.0)
	var t0 := Time.get_ticks_msec()
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	print("LOADED %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	await _frames(10)
	if scene.get("player"):      # a death would end the scene halfway through
		for h in scene.player.find_children("*", "", true, false):
			if "invulnerable" in h:
				h.invulnerable = true
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 70.0
	scene.add_child(cam)
	cam.make_current()
	scene.terrain.viewer = cam
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	root.scaling_3d_scale = 0.5
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	for l: Node3D in scene.landmarks.get_children():
		if not String(l.name) in (args.castles as String).split(","):
			continue
		var big: bool = l.has_meta("garrison_high")      # false for the castles before Dec 21
		var views := {
			"outside": [Vector3(30, 6, -110), Vector3(0, 16, 0)],
			"courtyard": [Vector3(4, 1.8, -42 if big else -22), Vector3(-2, 12 if big else 7, 20)],
			"hall": [Vector3(0, 8.3 if big else 2.4, 16 if big else 4), Vector3(0, 9.5 if big else 2.5, 40 if big else 20)]}
		for v: String in views:
			cam.global_position = l.to_global(views[v][0])
			if v == "outside":
				cam.global_position.y = scene.gen.height_at(cam.global_position.x, cam.global_position.z) + 3.0
			cam.look_at(l.to_global(views[v][1]))
			if scene.get("player"):
				scene.player.global_position = cam.global_position + cam.global_basis.z * 4.0
				scene.player.velocity = Vector3.ZERO
			await scene.terrain.refresh_now(cam.global_position)
			root.disable_3d = false
			await _frames(40)
			await _time(String(l.name), v, l)
	OS.kill(OS.get_process_id())


func _time(castle: String, view: String, l: Node3D) -> void:
	var meshes := l.find_children("*", "GeometryInstance3D", true, false)
	var lights: Array = l.find_children("*", "Light3D", true, false)
	var modes := {
		"all": [],
		"no_castle": [l],
		"no_lights": lights,
		"no_fine": meshes.filter(func(m: Node) -> bool: return m.name == "CastleFine"),
		"no_rooms": meshes.filter(func(m: Node) -> bool: return m.name == "CastleRooms"),
		"no_shadows": []}
	var got := {}
	var shapes := {}
	for m: GeometryInstance3D in meshes:
		shapes[m] = m.cast_shadow
	for r in int(args.rounds):
		for mode: String in modes:
			if mode != "all" and mode != "no_shadows" and (modes[mode] as Array).is_empty():
				continue
			var was := {}
			for n: Node3D in modes[mode]:
				was[n] = n.visible
				n.visible = false
			if mode == "no_shadows":
				for m: GeometryInstance3D in meshes:
					m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			await _frames(8)
			var g: Dictionary = got.get_or_add(mode, {"gpu": [], "cpu": [], "frame": [], "draws": 0})
			for i in 16:
				var t := Time.get_ticks_usec()
				await process_frame
				g.frame.append((Time.get_ticks_usec() - t) / 1000.0)
				g.gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				g.cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()))
			g.draws = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			g.tris = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			for n: Node3D in was:
				n.visible = was[n]
			if mode == "no_shadows":
				for m: GeometryInstance3D in meshes:
					m.cast_shadow = shapes[m]
	for mode: String in got:
		var g: Dictionary = got[mode]
		for k: String in ["gpu", "cpu", "frame"]:
			g[k].sort()
		print("COST %-17s %-9s %-10s gpu low %.2f median %.2f  cpu %.2f  frame %.2f  draws %d  tris %dk" % [castle, view, mode,
				g.gpu[g.gpu.size() / 10], g.gpu[g.gpu.size() / 2], g.cpu[g.cpu.size() / 2], g.frame[g.frame.size() / 2], g.draws, g.tris / 1000])


func _frames(n: int) -> void:
	for i in n:
		await process_frame
