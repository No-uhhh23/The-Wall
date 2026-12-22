extends SceneTree
## The real outpost at the cliff edge, on a real graphics card: how long a frame
## takes looking out (and through the spyglass), and each region at full zoom.
##   godot --path . --resolution 3840x2160 --script res://tests/cliff_edge_shots.gd -- --out=DIR
##     [--scale=0.5] [--mode=fsr2|none] [--only-time] [--zooms=12,5]
## Also runs on commits from before the spyglass: then it only times the view.

const REGIONS := [["frost_teeth", -62.0, -13.0], ["greenvale", -26.0, -18.0], ["glimmerreach", 33.0, -12.0], ["ember_spires", 62.0, -14.0]]
var args := {"out": "/tmp/cliff", "scale": "0.5", "mode": "fsr2", "zooms": "12,5"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	SaveGame.new_game("metal", "male")
	SaveGame.mark_intro_done()
	SaveGame.loaded = true
	WorldTime.set_time(2, 14.0)
	root.disable_3d = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var vista: Node = main.get_node("Vista")
	var glass: Node = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		await create_timer(0.5).timeout
		var land_ready: bool = vista.get("front") == null or vista.front.is_ready
		for s in get_nodes_in_group("spyglass_spots"):
			if s.get_meta("view") == "lookout":
				glass = s.get_node_or_null("Spyglass")
		if land_ready and Time.get_ticks_msec() - t0 > 20000 and (glass or vista.get("front") == null):
			break
	print("READY %.1f s, spyglass %s" % [(Time.get_ticks_msec() - t0) / 1000.0, glass != null])
	Engine.max_fps = 0
	root.scaling_3d_mode = {"none": Viewport.SCALING_3D_MODE_BILINEAR, "fsr1": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2}[args.mode]
	root.scaling_3d_scale = float(args.scale)
	var home := root.get_camera_3d()
	var cam := Camera3D.new()
	cam.far = 30000.0
	cam.fov = 70.0
	main.add_child(cam)
	cam.global_position = Vector3(3.0, 1.7, 40.5)
	cam.rotation = Vector3(deg_to_rad(-10.0), PI, 0)
	ArtStyle.add_post(cam)
	cam.make_current()
	root.disable_3d = false
	await _time("looking out from the edge")
	await _save("bare_eye")
	home.make_current()
	cam.queue_free()
	if glass and not args.has("only-time"):
		GameSettings.set_value("camera_shake", false)
		glass.look()
		while glass._lens == null or not glass._lens.visible:
			await process_frame
		await create_timer(0.6).timeout
		for z: String in args.zooms.split(","):
			for r: Array in REGIONS:
				glass._yaw = r[1]
				glass._pitch = r[2]
				glass._zoom_want = float(z)
				glass._zoom = glass._zoom_want
				await _time("%s x%s" % [r[0], z])
				await _save("%s_x%s" % [r[0], z])
	print("DONE")
	OS.kill(OS.get_process_id())


func _time(what: String) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	for i in 20:
		await process_frame
	var gpu := []
	var t0 := Time.get_ticks_usec()
	for i in 60:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	var frame := (Time.get_ticks_usec() - t0) / 60000.0
	gpu.sort()
	print("TIME %-28s frame %.1f ms (%.0f fps), GPU best %.1f median %.1f ms" % [what, frame, 1000.0 / frame, gpu[0], gpu[30]])


func _save(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [args.out, nm])
	print("SHOT ", nm)
