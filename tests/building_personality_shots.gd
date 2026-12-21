extends SceneTree
## Every real town building on its own, straight from TownBuilder's specs, so
## their characters can be compared side by side without building the town.
## Run: godot --audio-driver Dummy --path . --script res://tests/building_personality_shots.gd [-- Bakery,Tailor --out=DIR --back --other --hour=22.5]
## Names pick buildings (all when none are given). Needs a renderer, not --headless.

func _initialize() -> void:
	var out := "user://shots"
	var only: Array = []
	var back := false
	var other := false
	var hour := -1.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--back":
			back = true
		elif a == "--other":      # from the side without the yard
			other = true
		elif a.begins_with("--hour="):      # by the game's clock, with its night
			hour = float(a.trim_prefix("--hour="))
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.name = "WorldEnvironment"
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3000, 400)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var street := Node3D.new()
	street.name = "Town"
	world.add_child(street)
	var town := TownBuilder.new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var cam := Camera3D.new()
	cam.fov = 55.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	for s: Dictionary in town._building_specs():
		if not only.is_empty() and not (String(s.name) in only):
			continue
		var d := s.duplicate()
		d.pos = Vector3.ZERO
		d.yaw = 0.0
		var t0 := Time.get_ticks_msec()
		var b: Dictionary = await TownBuilding.build(street, d)
		var node: Node3D = b.node
		var tris := 0
		var surfaces := 0
		for m in node.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh:
				surfaces += (m as MeshInstance3D).mesh.get_surface_count()
				for i in (m as MeshInstance3D).mesh.get_surface_count():
					tris += (m as MeshInstance3D).mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX].size() / 3
		var top := 0.0
		var shell := node.get_node_or_null("Mesh") as MeshInstance3D
		if shell:
			top = shell.get_aabb().end.y
		var far := maxf(float(s.w) + 5.0, top * 1.05) + 1.0
		var side := TownBuilding.yard_side_of(s) * (-1.0 if other else 1.0)      # the yard is the side to see
		cam.position = Vector3(far * 0.68 * side, 2.6, far * 0.86 * (-1.0 if back else 1.0))
		cam.look_at(Vector3(side * float(s.get("yard", 0.0)) * 0.25, top * 0.45, 0))
		if hour >= 0.0:
			WorldTime.set_time(2, hour)
			var dn := world.get_node_or_null("DayNight")
			if dn == null:
				dn = DayNight.attach(world)
				await process_frame
				dn.hud.visible = false
			dn._scan_lamps()
			dn._update_lamps()
			dn.set_process(false)      # the glass's clock is right; keep it still
			dn.update_now()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s%s.jpg" % [out, s.name, "_back" if back else ""], 0.9)
		print("%s %d ms, %.1f m tall, %d surfaces, %d tris" % [s.name, Time.get_ticks_msec() - t0, top, surfaces, tris])
		node.free()
	town.free()
	OS.kill(OS.get_process_id())
