extends SceneTree
## The real outpost at the cliff edge, on a real graphics card: how long a frame
## takes looking out (and through the spyglass), and each region at full zoom.
##   godot --path . --resolution 3840x2160 --script res://tests/cliff_edge_shots.gd -- --out=DIR
##     [--scale=0.5] [--mode=fsr2|none] [--only-time] [--zooms=12,5] [--frames=60]
## Also runs on commits from before the spyglass: then it only times the view.

const REGIONS := [["frost_teeth", -62.0, -13.0], ["greenvale", -26.0, -18.0], ["glimmerreach", 33.0, -12.0], ["ember_spires", 62.0, -14.0]]
var args := {"out": "/tmp/cliff", "scale": "0.5", "mode": "fsr2", "zooms": "12,5", "frames": "60"}

var _stage := "starting"
var _since := 0
var _allowed := 240000               # ms; loading takes longest


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_since = Time.get_ticks_msec()
	_dog.start(_watch)
	_run.call_deferred()


var _dog := Thread.new()


## On its own thread, so it also ends a run whose drawing hangs: this must
## never sit on somebody's screen.
func _watch() -> void:
	while true:
		OS.delay_msec(500)
		if Time.get_ticks_msec() - _since > _allowed * (5 if args.has("slow") else 1) or Time.get_ticks_msec() > (2400000 if args.has("slow") else 600000):
			print("STUCK at: %s (%d ms). Ending." % [_stage, Time.get_ticks_msec() - _since])
			OS.kill(OS.get_process_id())
			return


func _at(stage: String) -> void:
	_stage = stage
	_since = Time.get_ticks_msec()
	_allowed = 90000      # a first start prepares graphics for a long while
	print("AT ", stage)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	SaveGame.new_game("metal", "male")
	SaveGame.mark_intro_done()
	SaveGame.loaded = true
	WorldTime.set_time(2, 14.0)
	if args.has("plain"):      # the far land as it was before Dec 21, to compare
		CliffVista.fine = false
	root.disable_3d = true
	if ResourceLoader.exists("res://scripts/outpost/spyglass.gd"):
		var spy: GDScript = load("res://scripts/outpost/spyglass.gd")
		spy.set("usable", true)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var vista: Node = main.get_node("Vista")
	var glass: Node = null
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 90000:
		await create_timer(0.5).timeout
		var land_ready: bool = args.has("plain") or vista.get("front") == null or vista.front.is_ready
		for s in get_nodes_in_group("spyglass_spots"):
			if s.get_meta("view") == "lookout":
				glass = s.get_node_or_null("Spyglass")
		if land_ready and Time.get_ticks_msec() - t0 > 20000 and (glass or not args.has("plain") and vista.get("front") == null):
			break
	print("READY %.1f s, spyglass %s" % [(Time.get_ticks_msec() - t0) / 1000.0, glass != null])
	_at("setting up the view")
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
		if args.has("hang"):      # tries the watchdog
			OS.delay_msec(60000)
		_at("opening the spyglass")
		glass.look()
		var asked := Time.get_ticks_msec()
		while glass._lens == null or not glass._lens.visible:
			await process_frame
			if Time.get_ticks_msec() - asked > 85000:      # never sit on somebody's screen
				print("STUCK opening the spyglass: is_open %s, layer %s, lens %s, shade %s, paused %s" % [glass.is_open, glass._layer, glass._lens, glass._shade.color.a if glass._shade else -1.0, paused])
				OS.kill(OS.get_process_id())
				return
		print("LENS OPEN after %d ms" % (Time.get_ticks_msec() - asked))
		await create_timer(0.6).timeout
		for z: String in args.zooms.split(","):
			for r: Array in REGIONS:
				glass._yaw = r[1]
				glass._pitch = r[2]
				glass._zoom_want = float(z)
				glass._zoom = glass._zoom_want
				await _time("%s x%s" % [r[0], z])
				await _save("%s_x%s" % [r[0], z])
	if glass and not args.has("only-time"):      # step away, then the ones in town
		glass.close()
		while glass._layer:
			await process_frame
		var n := 0
		for spot in get_nodes_in_group("spyglass_spots"):
			var other: Node = spot.get_node_or_null("Spyglass")
			if other == null or other == glass:
				continue
			n += 1
			if root.get_node_or_null("Main/Player"):
				root.get_node("Main/Player").global_position = spot.global_position - spot.global_basis.z * 1.3 + Vector3.UP * 0.4
			await create_timer(1.5).timeout
			_at("opening the spyglass in town %d" % n)
			other.look()
			while other._lens == null or not other._lens.visible:
				await process_frame
			await create_timer(1.0).timeout
			await _time("town %d as it opens" % n)
			await _save("town_%d" % n)
			print("TOWN %d turned to %.0f (set down at %.0f), sees %.0f m, near %.1f" % [n, other._yaw, other._view.start.x, other._reach(other._cam.global_position, -other._cam.global_basis.z, 400.0), other._cam.near])
			other._yaw = wrapf(other._yaw + 60.0, -180.0, 180.0)
			other._zoom_want = 2.5
			await create_timer(0.8).timeout
			await _save("town_%d_right" % n)
			other.close()
			while other._layer:
				await process_frame
	print("DONE")
	OS.kill(OS.get_process_id())


func _time(what: String) -> void:
	_at("timing " + what)
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var n := int(args.frames)
	for i in maxi(n / 3, 2):
		await process_frame
	var gpu := []
	var t0 := Time.get_ticks_usec()
	for i in n:
		await process_frame
		gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	var frame := (Time.get_ticks_usec() - t0) / (1000.0 * n)
	gpu.sort()
	print("TIME %-28s frame %.1f ms (%.0f fps), GPU best %.1f median %.1f ms" % [what, frame, 1000.0 / frame, gpu[0], gpu[n / 2]])


func _save(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_at("saving " + nm)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [args.out, nm])
	print("SHOT ", nm)
