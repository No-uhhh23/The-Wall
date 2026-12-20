extends SceneTree
## The foot of every kind of tree, close up.
##   godot --audio-driver Dummy --path . --script res://tests/tree_roots_shots.gd -- --out=<dir>

func _initialize() -> void:
	await process_frame
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var P = load("res://scripts/plants/plant_mesh.gd")
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 1.3
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1400, 300)
	ground.mesh = pm
	ground.material_override = ArtStyle.toon(Color(0.30, 0.31, 0.17))
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 42.0
	world.add_child(cam)
	cam.make_current()
	var kinds: Array = P.ROOTS.keys()
	var field = load("res://scripts/plants/plant_field.gd").new()
	field.toon = true
	world.add_child(field)
	for k in kinds.size():
		field.add(kinds[k], Transform3D(Basis(), Vector3(k * 40.0, 0, 0)), Color(0.35, 0.45, 0.2))
	await field.finish()
	for k in kinds.size():
		var r: float = P.SPECIES[kinds[k]].r
		cam.position = Vector3(k * 40.0 + r * 4.0, 1.0 + r * 5.5, r * 17.0)
		cam.look_at(Vector3(k * 40.0, r * 1.8, 0))
		for i in 12:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out + "/%s.jpg" % kinds[k])
	print("VERTS ", kinds.map(func(s): return P.lod(s, 0, 0, true).surface_get_array_len(0)))
	quit()
