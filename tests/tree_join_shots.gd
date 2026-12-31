extends SceneTree
## Where branches and roots leave the trunk, from where the player stands (Vulkan, about a minute).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --path . --script res://tests/tree_join_shots.gd -- --out=<dir> [--slope=25] [oak blossom ...]

func _initialize() -> void:
	await process_frame
	var out := "user://shots"
	var kinds: Array = []
	var slope := 0.0      # the ground falls towards the camera of the first view
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--slope="):
			slope = deg_to_rad(float(a.substr(8)))
		else:
			kinds.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1100, 1000)
	RenderingServer.render_loop_enabled = false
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
	ground.rotation.x = slope
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	cam.make_current()
	if kinds.is_empty():
		kinds = P.ROOTS.keys()
	var field = load("res://scripts/plants/plant_field.gd").new()
	field.toon = true
	field.ground = func(_x: float, z: float) -> float: return -z * tan(slope)
	world.add_child(field)
	for k in kinds.size():
		field.add(kinds[k], Transform3D(Basis(), Vector3(k * 45.0, 0, 0)), Color(0.35, 0.45, 0.2))
	await field.finish()
	for k in kinds.size():
		var sp: Dictionary = P.SPECIES[kinds[k]]
		var fork: float = float(sp.h) * float(sp.get("from", 0.3))
		var foot := Vector3(k * 45.0, 0, 0)
		var views := [
			[foot + Vector3(1.4, 2.4, 3.6), foot + Vector3(0, fork * 0.75, 0)],
			[foot + Vector3(-2.6, 2.4, -2.2), foot + Vector3(0, fork + 0.6, 0)],
			[foot + Vector3(3.0, 1.9, -2.6), foot + Vector3(0, 0.3, 0)],
			[foot + Vector3(18.0, 2.5, 34.0), foot + Vector3(0, float(sp.h) * 0.45, 0)],      # the middle shape
		]
		for v in views.size():
			cam.fov = 60.0 if v < 3 else 16.0
			cam.position = views[v][0]
			cam.position.y -= cam.position.z * tan(slope)
			cam.look_at(views[v][1])
			for i in 4:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg(out + "/%s_%d.jpg" % [kinds[k], v], 0.92)
	for sp in kinds:
		print("TRIS ", sp, " ", [0, 1, 2].map(func(l): return P.lod(sp, 0, l, true).surface_get_array_index_len(0) / 3))
	OS.kill(OS.get_process_id())
