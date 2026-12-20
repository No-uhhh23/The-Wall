extends SceneTree
## Every mesh of scripts/wall/wall_relics.gd in a row, close up, in seconds.
##   godot --audio-driver Dummy --path . --script res://tests/wall_relics_shots.gd -- --out=<dir>

func _initialize() -> void:
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var R = load("res://scripts/wall/wall_relics.gd")
	var world := Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.45, 0.5, 0.56)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.6, 0.65, 0.75)
	we.environment.ambient_light_energy = 0.6
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 35, 0)
	world.add_child(sun)
	var mats: Dictionary = R.materials()
	for m: ShaderMaterial in mats.values():
		TheWall.light_like_rock(m)
	var rock := TheWall.rock_material(Color(0.42, 0.39, 0.42))
	var fangs = R.Bag.new(13)
	R.fang(fangs, Vector3(0, 8, 0), Vector3(0.5, 0, 2), 1.8, 4.0)
	# [mesh, material, scale, across]
	var rows := [
		[[R.thorn(40), mats["thorn"], 10.0], [R.thorn(41), mats["thorn"], 10.0], [R.iron_spike(60), mats["rust"], 10.0], [R.iron_spike(61), mats["rust"], 10.0],
			[R.splintered_bone(80), mats["bone"], 10.0], [R.rock_burst(90), rock, 2.2], [fangs.commit(true), rock, 1.0]],
		[[R.carcass(20), mats["flesh"], 2.6], [R.carcass(21), mats["flesh"], 2.6], [R.skeleton(true), mats["bone"], 6.0], [R.skull(), mats["bone"], 5.0],
			[R.vertebra(1), rock, 2.4], [R.rag(5), mats["rag_red"], 5.0], [R.pack(), mats["wood"], 7.0]],
	]
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.make_current()
	for r in rows.size():
		var made: Array = []
		for i in rows[r].size():
			var e: Array = rows[r][i]
			var mi := MeshInstance3D.new()
			mi.mesh = e[0]
			mi.material_override = e[1]
			mi.scale = Vector3.ONE * float(e[2])
			world.add_child(mi)
			var box := mi.mesh.get_aabb()
			mi.position = Vector3((i - 3) * 5.4, 0, 0) - box.get_center() * float(e[2])
			made.append(mi)
		cam.position = Vector3(0, 3.0, 29)
		cam.look_at(Vector3.ZERO)
		for k in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out + "/relics%d.jpg" % r)
		for m in made:
			m.queue_free()
	quit()
