extends SceneTree
## Renders every chest kind (ChestModels): a closed row and an open row,
## plus close-ups. Run (needs a renderer, not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/chest_shots.gd [-- --out=DIR kind1,kind2]
## Saves PNGs to user://shots/chest_*.png (or --out).

const SPACING := 2.2


func _initialize() -> void:
	var out := "user://shots"
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	if OS.get_environment("NOLOD") != "":
		root.mesh_lod_threshold = 0.0
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(200, 200)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var kinds: Array = ChestModels.KINDS.keys()
	var t0 := Time.get_ticks_msec()
	var pivots: Array = []
	for i in kinds.size():
		var x := (i - (kinds.size() - 1) * 0.5) * SPACING
		for row in 2:
			var n := Node3D.new()
			world.add_child(n)
			n.position = Vector3(x, 0, -row * 3.0)
			var info := ChestModels.make(n, kinds[i], 1234 + i)
			if row == 1:
				(info.pivot as Node3D).rotation.x = info.open
				(info.pivot as Node3D).position += info.slide
			var lt := OmniLight3D.new()
			lt.light_color = info.light
			lt.light_energy = 0.0 if row == 0 else 1.2
			lt.omni_range = 2.5
			lt.position = Vector3(0, 0.9, 0.3)
			n.add_child(lt)
	print("built %d chests x2: %d ms" % [kinds.size(), Time.get_ticks_msec() - t0])
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	for i in 4:
		await process_frame
	var shots := {}
	var half := (kinds.size() - 1) * 0.5 * SPACING
	shots["row_a"] = [Vector3(-half * 0.5, 2.6, 6.5), Vector3(-half * 0.5, 0.3, -1.0)]
	shots["row_b"] = [Vector3(half * 0.5, 2.6, 6.5), Vector3(half * 0.5, 0.3, -1.0)]
	for i in kinds.size():
		var x := (i - (kinds.size() - 1) * 0.5) * SPACING
		shots[kinds[i]] = [Vector3(x + 1.4, 1.3, 2.3), Vector3(x, 0.4, -0.6)]
	var sx := (kinds.find("satchel") - half / SPACING) * SPACING
	shots["satchel"] = [Vector3(sx + 0.9, 0.95, 1.5), Vector3(sx, 0.12, 0.05)]
	shots["satchel_open"] = [Vector3(sx + 0.6, 1.3, -1.7), Vector3(sx, 0.18, -3.0)]
	for name: String in shots:
		if not only.is_empty() and not (name in only):
			continue
		cam.global_position = shots[name][0]
		cam.look_at(shots[name][1])
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var p: String = out + "/chest_%s.png" % name
		root.get_texture().get_image().save_png(p)
		print("saved ", ProjectSettings.globalize_path(p))
	quit()
