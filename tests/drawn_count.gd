extends SceneTree
## What is really drawn (draw calls, triangles after level of detail, shadows included) at places of your choice, to
## compare two versions of the game. OpenGL, about 2.5 min:
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/drawn_count.gd -- --out=DIR --lod=0.667 --v=name:x,z,up,yaw,pitch ... [--scene=outpost]
## --lod: 1280 / 1920 shows what a 4K screen with the 1080p cap draws; 1280 / 3840 for versions before 454f0055.
var a := {"scene": "beyond", "out": "/tmp/drawn", "lod": "0.667"}
var vs: Array = []
func _initialize() -> void:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--v="): vs.append(s.substr(4))
		else: a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	_r.call_deferred()
func _r() -> void:
	DirAccess.make_dir_recursive_absolute(a.out)
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1280, 720)
	WorldTime.set_time(2, 12.0)
	var scene: Node
	if a.scene == "beyond":
		scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
		BeyondTravel.pending_spawn = &"glasswind_steppe"
		root.add_child(scene); current_scene = scene
		await scene.world_ready
		while not scene.north_ready or (scene.get("rim_ready") == false): await process_frame
	else:
		SaveGame.intro_done = true      # or the climb stands there, and hides the town from the first view
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene); current_scene = scene
	for i in 90: await process_frame
	for v in root.find_children("*", "SubViewport", true, false): (v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var p: Node3D = scene.get("player") if scene.get("player") else get_first_node_in_group("player")
	p.visible = false; p.process_mode = Node.PROCESS_MODE_DISABLED
	for c in root.find_children("*", "CanvasLayer", true, false): c.visible = false
	var cam := Camera3D.new(); cam.far = 6000.0; cam.fov = 65.0; scene.add_child(cam)
	print("DRAWN window %s, scale %.2f, threshold set by the game %.2f" % [root.size, root.scaling_3d_scale, root.mesh_lod_threshold])
	for s: String in vs:
		var n := s.get_slice(":", 0); var f := s.get_slice(":", 1).split_floats(",")
		var g := 0.0
		if a.scene == "beyond": g = scene.gen.height_at(f[0], f[1])
		else:
			var q := PhysicsRayQueryParameters3D.create(Vector3(f[0], 90, f[1]), Vector3(f[0], -30, f[1]), 1)
			var h := root.get_world_3d().direct_space_state.intersect_ray(q)
			g = h.position.y if h else 0.0
		var at := Vector3(f[0], g + f[2], f[1])
		p.global_position = at
		for i in 30: await process_frame
		cam.global_position = at; cam.rotation_degrees = Vector3(f[4], f[3], 0); cam.make_current()
		paused = true
		await process_frame      # the renderer hears of the camera's move only then: without it every view is the one before
		root.scaling_3d_scale = 1.0
		root.mesh_lod_threshold = float(a.lod)
		for i in 2: RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [a.out, n], 0.9)
		print("DRAWN %s: %d draws, %dk triangles" % [n, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])
		paused = false
	OS.kill(OS.get_process_id())
