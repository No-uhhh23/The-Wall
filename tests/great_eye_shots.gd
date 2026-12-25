extends SceneTree
## The great eye in the bare Wall, in the light players see:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a -s "-screen 0 960x540x24" godot --rendering-driver vulkan \
##     --audio-driver Dummy --path . --resolution 960x540 --script res://tests/great_eye_shots.gd -- --out=/tmp/eye [--hour=12] [--film] [--open=1]
## From the plaza as the camera shows it, and through a long lens; --film: ten moments of the opening.

var opt := {"out": "/tmp/eye", "hour": "12", "open": "1"}
var cam := Camera3D.new()


func _initialize() -> void:
	_run.call_deferred()


func _save(what: String) -> void:
	for c: Node in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	for i in 2:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [opt.out, opt.hour, what], 0.92)


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		opt[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1) if "=" in a else "1"
	DirAccess.make_dir_recursive_absolute(opt.out)
	RenderingServer.render_loop_enabled = false
	WorldTime.set_time(2, float(opt.hour))
	WorldTime.frozen = true
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(world)
	var wall := TheWall.new()
	wall.carved_foot = true
	wall.name = "Wall"
	wall.position = Vector3(0, 7.0, OutpostBuilder.WALL_Z)
	wall.shaft_xs = PackedFloat32Array()
	wall.fissure_hw0 = WallCavern.HW0
	wall.fissure_top = WallCavern.TOP
	wall.carved_gates = true
	world.add_child(wall)
	wall.finish_now()
	cam.far = 30000.0
	world.add_child(cam)
	cam.make_current()
	for i in 40:
		await process_frame
	var eye := GreatEye.new()
	eye.wall = wall
	world.add_child(eye)
	var worst := 0.0
	var t := [Time.get_ticks_usec()]
	process_frame.connect(func() -> void: t.append(Time.get_ticks_usec()))
	await eye.build()
	for i in t.size() - 1:
		worst = maxf(worst, (t[i + 1] - t[i]) / 1000.0)
	print("PASS built, longest frame %.1f ms" % worst)
	var at: Vector3 = wall.global_transform * eye.frame.origin
	var from := Vector3(0, 3.5, -20)
	var dir := (at - from).normalized()
	print("PASS eye at ", at, ", ", at.distance_to(from), " m off")
	if opt.has("film"):
		cam.fov = 30.0
		cam.look_at_from_position(from, at)
		eye.open(false)
		for i in 10:
			for k in 26:
				await process_frame
				if k % 2 == 0:
					RenderingServer.force_draw(false)
			_save("film%d" % i)
	else:
		eye.open(true)
		eye._part(float(opt.open))
		for i in 200:
			eye._next = 9.0
			eye._process(0.05)
		for v: Array in [["plaza", 70.0, -0.10], ["near", 24.0, 0.0], ["lens", 11.0, 0.0]]:
			cam.fov = v[1]
			cam.look_at_from_position(from, from + dir + Vector3(0, v[2], 0))
			for k in 4:
				await process_frame
			_save(v[0])
	OS.kill(OS.get_process_id())
