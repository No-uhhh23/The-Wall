extends SceneTree
## Men beside women in class clothes, armour-free: full height, heads close, backs.
## Run: xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##   --resolution 1600x900 --script res://tests/men_shots.gd -- <out dir> [front,heads,...]
class Walker extends Node3D:
	var velocity := Vector3.ZERO


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0] if args.size() > 0 else "user://shots"
	var only: PackedStringArray = args[1].split(",") if args.size() > 1 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(out)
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
	var men: Array[CharacterLook] = []
	for i in 10:   # a man and a woman of each class, side by side
		var look := CharacterLook.new()
		look.class_id = ClassCatalog.NPC_IDS[i / 2]
		look.sex = "male" if i % 2 == 0 else "female"
		look.variant = 11 + i
		look.show_cloak = false
		look.position = Vector3(i * 0.85 - 3.85, 0, 0)
		world.add_child(look)
		if i % 2 == 0:
			men.append(look)
	for i in 10:   # a second row of men only, one after another through the hairstyles
		var look := CharacterLook.new()
		look.class_id = ClassCatalog.NPC_IDS[i % 5]
		look.sex = "male"
		look.variant = 100 + i
		look.features = {"hair_style": (i + 4) if i < 7 else i - 6, "beard": [0, 1, 0, 2, 4, 0, 0, 3, 1, 2][i]}
		look.show_cloak = false
		look.position = Vector3((i % 5) * 0.62 - 1.24, 0, 8.0 + (i / 5) * 6.0)
		world.add_child(look)
	for i in 4:   # man, woman walking; man, woman running (seen from the side)
		var body := Walker.new()
		body.velocity = Vector3(0, 0, -2.2 if i < 2 else -5.0)
		body.position = Vector3(20, 0, i * 1.3 - 2.0)
		world.add_child(body)
		var look := CharacterLook.new()
		look.class_id = "metal"
		look.sex = "male" if i % 2 == 0 else "female"
		look.variant = 11 + i
		look.show_cloak = false
		body.add_child(look)
	for i in 6:   # helms, on men with tall hair and on women
		var look := CharacterLook.new()
		look.class_id = "metal"
		look.sex = "male" if i % 2 == 0 else "female"
		look.variant = 30 + i
		look.features = {"hair_style": [8, 1, 6, 2, 10, 3][i], "beard": 2}
		look.show_cloak = false
		look.position = Vector3(i * 0.62 - 1.55, 0, 26.0)
		world.add_child(look)
		await process_frame
		var armour: String = ["bogiron", "bogiron", "wyrmscale", "wyrmscale", "traveler", "traveler"][i]
		for slot in ["head", "chest", "legs", "feet", "hands"]:
			look.set_covered(slot, true)
			ArmorBuilder.build({"slot": slot, "set": armour}, look)
	var cam := Camera3D.new()
	world.add_child(cam)
	for k in 45:
		await process_frame
	var shots := {   # from, to, fov
		"front": [Vector3(0, 1.2, -6.2), Vector3(0, 0.98, 0), 47],
		"back": [Vector3(0, 1.2, 6.2), Vector3(0, 0.98, 0), 47],
		"side": [Vector3(-5.6, 1.3, -2.4), Vector3(-3.4, 1.0, 0), 40],
		"heads": [Vector3(0, 1.8, 5.2), Vector3(0, 1.72, 8.0), 34],
		"heads2": [Vector3(0, 1.8, 11.2), Vector3(0, 1.72, 14.0), 34],
		"heads_side": [Vector3(-2.6, 1.9, 6.6), Vector3(-0.2, 1.72, 8.0), 34],
		"heads_back": [Vector3(0, 1.9, 10.8), Vector3(0, 1.7, 8.0), 34],
		"stride": [Vector3(14.8, 1.2, 0), Vector3(20, 0.95, 0), 40],
		"face": [Vector3(0.62, 1.78, 5.9), Vector3(0.62, 1.76, 8.0), 30],
		"helms": [Vector3(0, 1.6, 21.8), Vector3(0, 1.1, 26.0), 36],
		"pair": [Vector3(-3.42, 1.35, -2.0), Vector3(-3.42, 1.3, 0), 42],
	}
	for shot: String in shots:
		if not only.is_empty() and not shot in only:
			continue
		cam.fov = shots[shot][2]
		cam.look_at_from_position(shots[shot][0], shots[shot][1])
		for k in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg(out.path_join(shot + ".jpg"), 0.92)
	print("done")
	OS.kill(OS.get_process_id())
