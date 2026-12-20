extends SceneTree
## One shaft gate on bare ground, close up, in seconds.
##   godot --audio-driver Dummy --path . --script res://tests/gate_close_shots.gd -- --out=<dir> [--region=stonehorn,mire]

func _initialize() -> void:
	await process_frame
	var out := "user://shots"
	var regions: PackedStringArray = ["stonehorn"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--region="):
			regions = a.substr(9).split(",")
	DirAccess.make_dir_recursive_absolute(out)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, 40, 0)
	sun.light_energy = 1.2
	sun.shadow_enabled = true
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(120, 60)
	ground.mesh = pm
	ground.material_override = ArtStyle.toon(Color(0.2, 0.22, 0.13))
	world.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	for r in regions:
		var gate := ShaftGate.new()
		world.add_child(gate)
		var t0 := Time.get_ticks_msec()
		await gate.build(r, 505 if r == "stonehorn" else 808)
		var tris := 0
		for mi: MeshInstance3D in gate._near_node.get_children():
			tris += mi.mesh.surface_get_array_index_len(0) / 3
		print("GATE %s built in %d ms, %d sculpted blocks, %d k triangles" % [r, Time.get_ticks_msec() - t0, gate._near_node.get_child_count(), tris / 1000])
		# things you must not be able to walk into
		await physics_frame
		await physics_frame
		var space := world.get_world_3d().direct_space_state
		for spot: Array in [["brazier", Vector3(6.4, 1.0, 5.4)], ["brazier", Vector3(-6.4, 1.0, 5.4)], ["statue", Vector3(10.2, 4.0, 3.6)], ["statue", Vector3(-10.2, 4.0, 3.6)], ["jamb", Vector3(5.0, 1.0, 1.3)], ["fallen block", Vector3(13.5, 0.6, 8.6)], ["fallen block", Vector3(-13.5, 0.6, 8.6)]]:
			var q := PhysicsPointQueryParameters3D.new()
			q.position = spot[1]
			print("GATE solid %s at %s: %s" % [spot[0], spot[1], not space.intersect_point(q).is_empty()])
		var views := {"front": [Vector3(3, 2.2, 22), Vector3(0, 7, 0)], "jamb": [Vector3(1.5, 1.8, 6.5), Vector3(5, 3.0, 1.5)],
			"stones": [Vector3(6.5, 2.2, 13.5), Vector3(12.5, 1.6, 8.5)], "brazier": [Vector3(4.2, 2.6, 9.2), Vector3(6.6, 1.6, 5.2)],
			"guard": [Vector3(-7.0, 2.5, 13.0), Vector3(-10.4, 4.2, 3.6)], "guard2": [Vector3(7.0, 2.5, 13.0), Vector3(10.4, 4.2, 3.6)]}
		for v in views:
			cam.position = views[v][0]
			cam.look_at(views[v][1])
			for i in 30:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(out + "/%s_%s.jpg" % [r, v], 0.92)
		gate.queue_free()
	quit()
