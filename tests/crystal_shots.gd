extends SceneTree
## Renders CrystalCluster druses (the crystals beyond the Wall) to
## user://shots/crystals_*.png. Needs a renderer (not --headless).
## Run: godot --audio-driver Dummy --path . --resolution 1600x900 --script res://tests/crystal_shots.gd


const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
func _initialize() -> void:
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("beyond_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.material_override = ArtStyle.toon(Color(0.55, 0.5, 0.6))
	world.add_child(ground)
	var palettes := ["violet", "teal", "blue"]
	for k in 9:
		var x := (k % 3 - 1) * 16.0
		var z := -(k / 3) * 18.0
		CrystalCluster.place(world, Transform3D(Basis(Vector3.UP, k * 1.3), Vector3(x, 0, z)), 9.0 * (0.7 + 0.15 * (k % 4)),
			palettes[(k / 3 + k) % 3], 7301 + k * 17, [0.15, 0.55, 0.95][k % 3])
	var cam := Camera3D.new()
	cam.fov = 55
	world.add_child(cam)
	ArtStyle.add_post(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")
	for v in [["field", Vector3(4, 7, 26), Vector3(0, 4, -18)], ["close", Vector3(-6, 3.5, 9), Vector3(-16, 3.5, 0)]]:
		cam.look_at_from_position(v[1], v[2])
		for i in 8:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://shots/crystals_%s.png" % v[0])
		print("saved ", v[0])
	quit()
