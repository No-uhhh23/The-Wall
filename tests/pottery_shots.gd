extends SceneTree
## A shelf of pots from the generator (scripts/outpost/town/pottery.gd), without
## the town (seconds). OUT=<dir>:
##   Godot --path . --audio-driver Dummy --position 12000,12000 --script res://tests/pottery_shots.gd -- --out=<dir> [--seed=7]

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := "user://shots"
	var first := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--seed="):
			first = a.trim_prefix("--seed=").to_int()
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.68)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.65, 0.75)
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -35, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var tm := TownMesh.new()
	tm.box(Vector3(0, -0.1, 0), Vector3(14, 0.2, 9), "flagstone", Vector3.ZERO, false)
	var kinds := ["pithos", "amphora", "jar", "urn", "beehive", "jug", "bottle", "planter", "bowl", "trough"]
	for k in 10:
		for row in 3:
			var opts := {"moss": [0.05, 0.3, 0.6][row]}
			if row == 2 and k < 6:
				opts.broken = 0.3 + 0.12 * k
			if kinds[k] in ["planter", "trough"] or (row == 1 and k == 8):
				opts.plant = ["flowers", "pot", "spikes"][row]
			if row == 1 and kinds[k] in ["jug", "bottle"]:
				opts.lying = true
			tm.pot(kinds[k], Vector3((k - 4.5) * 1.02, 0, (row - 1) * 1.45), first + k * 13 + row * 101, 1.0, opts, k * 1.3)
	var t := Time.get_ticks_usec()
	tm.commit(w, "Shelf")
	print("POTS 30 in %.0f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	for v in [["pots_all", Vector3(0, 4.0, 8.6), Vector3(0, 0.3, 0)], ["pots_close", Vector3(-2.4, 1.7, 3.3), Vector3(-2.6, 0.45, -0.6)]]:
		cam.look_at_from_position(v[1], v[2])
		cam.make_current()
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, v[0]], 0.9)
	quit()
