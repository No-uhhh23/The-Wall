extends SceneTree
## Renders all five classes, male and female, in a row and saves
## user://shots/classes_*.png. Not headless (needs a GPU or software GL).
## Run: godot --audio-driver Dummy --path . --script res://tests/character_lineup.gd

func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	world.add_child(ground)
	var i := 0
	for sex in ClassCatalog.SEXES:
		for id in ClassCatalog.IDS:
			var look := CharacterLook.new()
			look.class_id = id
			look.sex = sex
			look.position = Vector3((i % 5) * 1.1 - 2.2, 0, 0 if sex == "male" else -2.0)
			world.add_child(look)
			i += 1
	var cam := Camera3D.new()
	world.add_child(cam)
	cam.fov = 50
	DirAccess.make_dir_recursive_absolute("user://shots")
	for k in 30:
		await process_frame
	var shots := {
		"front": [Vector3(0, 1.3, -6.0), Vector3(0, 1.0, -1.0)],
		"back": [Vector3(0, 1.5, 4.5), Vector3(0, 1.0, -1.0)],
		"close": [Vector3(-0.6, 1.5, 2.6), Vector3(-0.6, 1.1, 0)],
		"close_back": [Vector3(1.2, 1.4, -4.6), Vector3(1.2, 1.0, -2.0)],
	}
	for name in shots:
		cam.look_at_from_position(shots[name][0], shots[name][1])
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://shots/classes_%s.png" % name)
		print("saved ", ProjectSettings.globalize_path("user://shots/classes_%s.png" % name))
	quit()
