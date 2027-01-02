extends SceneTree
## One place on the long ground (ReachPlaces) by itself: its things, the bare land under it, the day's light. Nothing
## else is built, so a picture takes seconds in software Vulkan; for grass, woods and the Wall use town_far_shots.gd.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy \
##     --path . --script res://tests/reach_place_shots.gd -- --place=shipyard --out=/tmp/yard [--size=960x540] [--ship=0] name:x,z,up,yaw,pitch,hour ...
## x and z count from the middle of the place, up from the ground there. yaw 0 looks at the Wall, -90 east.
## name*4:... takes four pictures half a second apart (for whatever moves).

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var views: Array[String] = []
	var place := "shipyard"
	var out := "/tmp/reach_place"
	var ship := 0
	root.size = Vector2i(960, 540)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--place="): place = a.substr(8)
		elif a.begins_with("--ship="): ship = int(a.substr(7))
		elif a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))
		elif not a.begins_with("--"): views.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	WorldTime.set_time(2, 12.0)
	var full: Node = load("res://scenes/main.tscn").instantiate()
	var world := Node3D.new()
	world.name = "Main"
	for n: String in ["WorldEnvironment", "Sun"]:
		var c := full.get_node(n)
		c.owner = null
		full.remove_child(c)
		world.add_child(c)
	full.free()
	(world.get_node("WorldEnvironment") as WorldEnvironment).environment = ArtStyle.environment("outpost_day")
	(world.get_node("Sun") as DirectionalLight3D).directional_shadow_max_distance = 120.0
	root.add_child(world)
	current_scene = world
	var dn := DayNight.attach(world)
	var cam := Camera3D.new()
	cam.fov = 65.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	var mid := ReachPlaces.at(place)
	var reach := Reach.new()
	world.add_child(reach)
	reach.anim = TownAnim.new()
	reach.add_child(reach.anim)
	var S := ReachShape
	var side := "east" if mid.x > 0.0 else "west"
	var paint: Image = load(S.LAND + side + "_paint.res")
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scenes/outpost/materials/town_ground.gdshader")
	mat.set_shader_parameter("open_land", 1.0)      # as Reach has it
	mat.set_shader_parameter("shadow_tint", Color(0.56, 0.46, 0.44))
	mat.set_shader_parameter("shadow_fill", 0.34)
	mat.set_shader_parameter("mask_tex", ImageTexture.create_from_image(paint))
	mat.set_shader_parameter("lane_tex", ImageTexture.create_from_image(load(S.LAND + side + "_lane.res")))
	mat.set_shader_parameter("mask_rect", Vector4(S.FROM - 0.5, S.BACK - 0.5, paint.get_width(), paint.get_height()) if mid.x > 0.0
		else Vector4(-S.FROM + 0.5, S.BACK - 0.5, -paint.get_width(), paint.get_height()))
	for k in S.PIECES:
		if absf(S.FROM + S.PIECE * (k + 0.5) - absf(mid.x)) < S.PIECE * 1.3:
			var mi := MeshInstance3D.new()
			mi.mesh = load(S.LAND + "%s_%d.res" % [side, k])
			mi.material_override = mat
			world.add_child(mi)
	var t := Time.get_ticks_msec()
	await reach._place(place)
	print("SHOT %s stands after %d ms" % [place, Time.get_ticks_msec() - t])
	if place == "shipyard":
		var tm := TownMesh.new()
		var East: GDScript = load("res://scripts/outpost/reach/places/east.gd")
		East.ship(tm, ship)
		var hull := Node3D.new()
		hull.transform = East.ship_frame()
		world.add_child(hull)
		tm.commit(hull, "Ship")
	for v in views:
		var name_ := v.get_slice(":", 0)
		var n := v.get_slice(":", 1).split_floats(",")
		var p := mid + Vector2(n[0], n[1])
		cam.global_position = Vector3(p.x, S.ground(p.x, p.y) + n[2], p.y)
		cam.rotation_degrees = Vector3(n[4], n[3], 0)
		WorldTime.set_time(2, n[5])
		dn.update_now()
		root.disable_3d = false
		for i in 5:
			await process_frame
		for c in root.find_children("*", "CanvasLayer", true, false):
			c.offset = Vector2(9999, 0)
		for k in maxi(int(name_.get_slice("*", 1)) if "*" in name_ else 1, 1):
			if k > 0:
				await create_timer(0.5).timeout
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s%s.jpg" % [out, name_.get_slice("*", 0), "_%d" % k if "*" in name_ else ""], 0.92)
		root.disable_3d = true
		print("SHOT %s  %d draws  %.2fM tris" % [v, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])
	OS.kill(OS.get_process_id())
