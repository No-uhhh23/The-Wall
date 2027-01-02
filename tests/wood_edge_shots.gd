extends SceneTree
## The slope before the Wall without the town, the caves and the long ground on either side: rocks, trail, turf and the
## Wall's foot, in the renderer players use. A minute and a half, then a few seconds a picture.
##   LOAD_PACE=0 VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy \
##     --path . --script res://tests/wood_edge_shots.gd -- --out=/tmp/we [--size=960x540] [--serve=DIR] name:x,z,up,yaw,pitch,hour ...
## yaw 0 looks at the Wall. --serve: as tests/town_far_shots.gd (DIR/views.txt, DIR/done, DIR/quit; "shader=res://..." reads one again).

class Slope extends OutpostBuilder:
	func build() -> void:
		_rng.seed = forest_seed
		LitterMap.clear()
		_build_ground()
		_throw_ridge_dice()
		var wall := TheWall.new()
		wall.name = "Wall"
		wall.position = Vector3(0, Rise.H, WALL_Z)
		wall.fissure_x = FISSURE_X
		wall.fissure_hw0 = WallCavern.HW0
		wall.fissure_top = WallCavern.TOP
		wall.carved_gates = true
		wall.carved_foot = true
		add_child(wall)
		_trails.append(WallwoodTrails.make_path(FISSURE_X, RING_ROAD_Z, FOREST_NEAR_Z, WALL_Z, _rng))
		TrailBanks.lay(_trails)
		_paths.append(WallwoodTrails.coarse(_trails[0]["main"]))
		for f in _trails[0]["forks"]:
			_clear_paths.append(WallwoodTrails.coarse(f))
		for row: Array in [[4.0, 22.0], [9.5, 20.0], [15.0, 14.0], [20.0, 8.0]]:
			_clear_paths.append(PackedVector2Array([Vector2(-row[1], WALL_Z + row[0]), Vector2(row[1], WALL_Z + row[0])]))
		await _build_forest()
		await _build_trails()
		await _lift_north()
		LitterMap.commit()
		is_built = true

var cam: Camera3D
var out := "/tmp/we"
var place: Slope


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var views: Array[String] = []
	var serve := ""
	root.size = Vector2i(960, 540)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--serve="): serve = a.substr(8)
		elif a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))
		elif not a.begins_with("--"): views.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	var world := Node3D.new()
	world.name = "Main"
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	sun.name = "Sun"
	sun.directional_shadow_max_distance = 200.0
	world.add_child(sun)
	root.add_child(world)
	current_scene = world
	DayNight.attach(world)
	cam = Camera3D.new()
	cam.fov = 65.0
	cam.far = 3000.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	place = Slope.new()
	world.add_child(place)
	while not place.is_built:
		await process_frame
	var wall: TheWall = place.get_node("Wall")
	wall.finish_now()
	print("EDGE ready %d s" % (Time.get_ticks_msec() / 1000))
	for v in views:
		await _shoot(v, wall)
	while serve != "" and not FileAccess.file_exists(serve + "/quit"):
		await create_timer(0.3).timeout
		if FileAccess.file_exists(serve + "/views.txt"):
			var lines := FileAccess.get_file_as_string(serve + "/views.txt").split("\n", false)
			DirAccess.remove_absolute(serve + "/views.txt")
			for l in lines:
				if l.begins_with("shader="):
					(load(l.substr(7)) as Shader).code = FileAccess.get_file_as_string(l.substr(7))
				else:
					await _shoot(l, wall)
			FileAccess.open(serve + "/done", FileAccess.WRITE).store_string("ok")
	OS.kill(OS.get_process_id())


func _shoot(v: String, wall: TheWall) -> void:
	var n := v.get_slice(":", 1).split_floats(",")
	cam.global_position = Vector3(n[0], Rise.north(n[0], n[1]) + n[2], n[1])
	cam.rotation_degrees = Vector3(n[4], n[3], 0)
	RenderingServer.global_shader_parameter_set("plant_viewer", Vector4(cam.position.x, cam.position.y, cam.position.z, 1.0))
	WorldTime.set_time(2, n[5])
	await process_frame
	wall.sync_with_scene()
	var t := Time.get_ticks_msec()
	root.disable_3d = false
	for i in 8:
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.offset = Vector2(9999, 0)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, v.get_slice(":", 0)], 0.92)
	root.disable_3d = true
	print("EDGE %s  %d draws  %.2fM tris  %d s" % [v, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, (Time.get_ticks_msec() - t) / 1000])
