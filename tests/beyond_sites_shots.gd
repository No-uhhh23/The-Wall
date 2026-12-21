extends SceneTree
## Pictures of every castle, site and floating island in the land beyond,
## plus the badlands mesas. Saved to user://shots/sites/. Needs a renderer:
##   godot --audio-driver Dummy --path . --script res://tests/beyond_sites_shots.gd -- --no-mobs
## Add  -- --only=Duskhold,TitansRibs  (node names) to take just those.

func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	root.disable_3d = true
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	DirAccess.make_dir_recursive_absolute("user://shots/sites")
	scene.player.get_node("PlayerController").set_physics_process(false)
	scene.player.visible = false
	for c in scene.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 55.0
	scene.add_child(cam)
	cam.current = true
	root.disable_3d = false
	scene.terrain.viewer = cam
	for l: Node3D in scene.landmarks.get_children():
		if only != "" and not String(l.name) in only.split(","):
			continue
		var kind: String = l.get_meta("landmark_kind", "isle")
		var xf := l.global_transform
		var views := []
		if kind == "castle":
			views = [["far", Vector3(70, 26, -165), Vector3(0, 24, 0)], ["front", Vector3(26, 9, -88), Vector3(0, 20, 0)],
				["ward", Vector3(-20, 9, -42), Vector3(6, 9, 8)], ["hall", Vector3(0, 9.4, 17), Vector3(0, 10, 42)]]
		elif kind == "isle":
			if not String(l.name).ends_with("1") and not String(l.name).ends_with("2") and only == "":
				continue
			views = [["side", Vector3(90, -10, 60), Vector3(0, -20, 0)]]
		elif kind == "beacon":
			views = [["far", Vector3(60, 30, -300), Vector3(0, 110, 0)], ["foot", Vector3(18, 6, -48), Vector3(0, 12, 0)]]
		elif kind == "arch":
			views = [["view", Vector3(35, 12, -110), Vector3(0, 34, 0)], ["near", Vector3(8, 4, -34), Vector3(-22, 22, 0)]]
		elif kind == "ribs":
			views = [["view", Vector3(62, 22, -112), Vector3(0, 12, -20)], ["skull", Vector3(14, 7, -108), Vector3(0, 10, -70)], ["inside", Vector3(4, 4, -38), Vector3(0, 10, 10)]]
		elif kind == "circle":
			views = [["view", Vector3(10, 7, -34), Vector3(0, 2, 0)], ["near", Vector3(0, 2.2, 1), Vector3(12, 3, 4)]]
		elif kind == "elder_tree":
			views = [["view", Vector3(40, 22, -105), Vector3(0, 26, 0)], ["under", Vector3(10, 3, -30), Vector3(0, 30, 0)]]
		elif kind == "colossus":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["face", Vector3(-6, 3, -26), Vector3(0, 11, 0)], ["sword", Vector3(-34, 4, -12), Vector3(-12, 6, 6)]]
		elif kind == "forge":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["anvil", Vector3(6, 4, -26), Vector3(6, 4, 0)], ["forgehall", Vector3(4, 3, 7), Vector3(-3, 0.5, 20)]]
		elif kind == "frozen_falls":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["fall", Vector3(-8, 4, -2), Vector3(0, 14, 25)], ["pillars", Vector3(-4, 3, -4), Vector3(1, 2, 6)]]
		elif kind == "drowned_temple":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["idol", Vector3(-8, 3, -32), Vector3(-17, 2, -18)], ["steps", Vector3(9, 5, -34), Vector3(0, 6, -14)]]
		elif kind == "hamlet":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["mill", Vector3(10, 4, -42), Vector3(0, 9, -22)],
				["lane", Vector3(-2, 2.2, -4), Vector3(-12, 2, -6)], ["ruin", Vector3(18, 3, -4), Vector3(10, 1.5, -10)], ["yard", Vector3(12, 3, 14), Vector3(0, 1, 0)]]
		elif kind == "geode":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["rim", Vector3(14, 5, -42), Vector3(-2, 2, -24)]]
		elif kind == "giants_stair":
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)], ["tower", Vector3(9, 25, -6), Vector3(0, 21, 16)]]
		else:
			views = [["view", Vector3(22, 18, -62), Vector3(0, 8, 0)]]
		for v in views:
			cam.global_position = xf * (v[1] as Vector3)
			var ground: float = scene.gen.height_at(cam.global_position.x, cam.global_position.z)
			if kind != "isle" and v[0] != "hall" and v[0] != "ward":
				cam.global_position.y = maxf(cam.global_position.y, ground + 3.0)
			cam.look_at(xf * (v[2] as Vector3))
			scene.terrain.refresh_now(cam.global_position)
			for i in 20:
				await process_frame
			await RenderingServer.frame_post_draw
			var path := "user://shots/sites/%s_%s.png" % [l.name, v[0]]
			root.get_texture().get_image().save_png(path)
			print("saved ", path, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				" triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if only == "":
		# The badlands mesas, from the ground.
		cam.global_position = Vector3(1348, 0, 57)
		cam.global_position.y = scene.gen.height_at(1348, 57) + 4.0
		cam.look_at(cam.global_position + Vector3(-1, -0.05, 0))
		scene.terrain.refresh_now(cam.global_position)
		for i in 20:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://shots/sites/mesas.png")
		print("saved mesas")
	OS.kill(OS.get_process_id())
