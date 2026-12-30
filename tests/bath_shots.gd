extends SceneTree
## The bath at Steamhollow from the kerb, from above and close to the tiles.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --path . \
##     --script res://tests/bath_shots.gd -- --out=/tmp/bath


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "/tmp/bath"
	for a in OS.get_cmdline_user_args():
		out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1600, 900)
	RenderingServer.render_loop_enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var cam := Camera3D.new()
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	await TownBuilding.build(world, {"name": "Bath", "kind": "bath", "w": 12, "d": 10, "floors": 1, "h1": 4.4, "pos": Vector3.ZERO, "yaw": 0.0, "seed": 5, "title": "", "stone_floor": true})
	for s: Array in [["above", Vector3(0.6, 4.1, 2.6), Vector3(0, 0, 0.2), 70.0], ["kerb", Vector3(-3.9, 2.3, 3.2), Vector3(0.6, 0, -0.6), 65.0],
			["koi", Vector3(0.0, 2.3, 1.9), Vector3(0, -0.6, 0.5), 50.0], ["corner", Vector3(1.4, 2.2, 0.6), Vector3(3.4, -0.4, 2.6), 60.0]]:
		cam.fov = s[3]
		cam.look_at_from_position(s[1], s[2])
		for i in 3:
			await process_frame
		for i in 2:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s[0]], 0.92)
		print("saved %s at %.0f s" % [s[0], Time.get_ticks_msec() / 1000.0])
	OS.kill(OS.get_process_id())   # a normal quit hangs for minutes in the cloud
