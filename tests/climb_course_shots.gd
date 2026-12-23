extends SceneTree
## Pictures of the intro climb on its own (no town: a minute or two in the
## cloud). Needs a renderer:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --path . \
##     --script res://tests/climb_course_shots.gd -- --out=/tmp/climb --hour=12 --only=far,0.1,5.1
##   far          the whole climb from over the drop
##   L.K          leg L, crossing K, as the player sees it from the ledge before it
##   L.K.side     the same from out over the drop;  L.K.down  from its middle, looking down
##   L.K.back     looking back along it

var trail: ClimbTrail
var cam := Camera3D.new()
var args := {"out": "/tmp/climb", "hour": "12", "only": "far", "size": "1280x720"}


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String, from: Vector3, to: Vector3, fov := 70.0) -> void:
	for k in 3:
		await process_frame
	cam.global_position = from
	cam.look_at(to)
	cam.fov = fov
	for k in 2:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, name], 0.88)
	print("%s  %d draws, %d k triangles" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	RenderingServer.render_loop_enabled = false
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var we := WorldEnvironment.new()
	we.environment = ArtStyle.environment("golden_hour" if float(args.hour) > 17.0 else "outpost_day")
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	sun.directional_shadow_max_distance = 220.0
	sun.rotation_degrees = Vector3(-45, 30, 0)
	scene.add_child(sun)
	var vista: Node = load("res://scenes/vista/cliff_vista.tscn").instantiate()
	vista.position = Vector3(0, 0, 40)
	scene.add_child(vista)
	trail = ClimbTrail.new()
	trail.arrival = Vector3(-70, 0, 38)
	trail.vista = vista
	scene.add_child(trail)
	while not trail.is_built:
		await process_frame
	cam.far = 30000.0
	scene.add_child(cam)
	cam.current = true
	for k in 20:
		await process_frame
	RenderingServer.force_draw(false)
	for what: String in args.only.split(","):
		if what == "far":
			await _shot("far", Vector3(-118, -50, 185), Vector3(-112, -56, 50))
			await _shot("far", Vector3(-118, -50, 185), Vector3(-112, -56, 50), 62.0)
			await _shot("far_left", Vector3(-215, -75, 120), Vector3(-110, -55, 50), 60.0)
			continue
		var bits := what.split(".")
		var i := int(bits[0])
		var c: Dictionary = trail.crossings[i][int(bits[1])]
		var a := trail.road(i, c["s0"])
		var b := trail.road(i, c["s1"])
		var mid := trail.road(i, (c["s0"] + c["s1"]) * 0.5)
		var way := ((b - a) * Vector3(1, 0, 1)).normalized()
		match bits[2] if bits.size() > 2 else "":
			"side":
				await _shot(what, mid + Vector3(-way.x * 7.0, 3.5, 17.0), mid + Vector3(0, -1.0, 0))
			"down":
				await _shot(what, mid - way * 3.0 + Vector3(0.0, 2.6, -0.4), mid + way * 3.5 + Vector3(0, -5.0, 2.0))
			"back":
				await _shot(what, b + way * 4.0 + Vector3(0, 2.3, 0), a + Vector3(0, 0.5, 0))
			_:
				await _shot(what, trail.road(i, maxf(c["s0"] - 4.5, 0.0)) + Vector3(0, 2.1, 0.3), mid + Vector3(0, 0.6, 0))
	OS.kill(OS.get_process_id())
