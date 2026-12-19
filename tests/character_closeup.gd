extends SceneTree
## Close-up turntable shots of one class: front, side, back.
## Run: godot --audio-driver Dummy --path . --script res://tests/character_closeup.gd -- shadow female

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var id: String = args[0] if args.size() > 0 else "shadow"
	var sex: String = args[1] if args.size() > 1 else "male"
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
	var look := CharacterLook.new()
	look.class_id = id
	look.sex = sex
	world.add_child(look)
	if args.has("nooutline"):
		(CharacterMaterials.body(id) as ShaderMaterial).next_pass = null
	var cam := Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")
	for k in 20:
		await process_frame
	var i := 0
	for ang in [PI, PI * 0.75, PI * 0.25, 0.0]:
		var pos := Vector3(sin(ang) * 3.2, 1.25, cos(ang) * 3.2)
		cam.look_at_from_position(pos, Vector3(0, 0.95, 0))
		for k in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.save_png("user://shots/close_%s_%s_%d.png" % [id, sex, i])
		i += 1
	quit()
