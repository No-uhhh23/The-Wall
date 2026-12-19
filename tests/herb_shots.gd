extends SceneTree
## Pictures of the garden plants (scripts/plants/herbs.gd), one row per kind.
##   -- --out=<dir>

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "user://"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
	var H: GDScript = load("res://scripts/plants/herbs.gd")
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.55, 0.62, 0.66)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.environment.ambient_light_energy = 0.8
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 35, 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var h = H.new()
	var kinds := ["bush", "flowers", "spikes", "box", "basket", "pot", "ivy", "bundle"]
	for i in kinds.size():
		var lift: float = {"ivy": 0.6, "bundle": 0.6, "basket": 0.5, "box": 0.3}.get(kinds[i], 0.0)
		h.add(kinds[i], Transform3D(Basis(), Vector3((i % 4) * 1.0 - 1.5, lift + 0.05 - (i / 4) * 1.15, 0)), H.PETALS[i % 6])
		print("%s: %d triangles" % [kinds[i], H.mesh(kinds[i], 0).surface_get_array_len(0) / 3])
	h.commit(world)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.35, 3.1)
	cam.rotation_degrees.x = -9
	cam.fov = 48
	world.add_child(cam)
	cam.make_current()
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_jpg(out + "/herbs.jpg", 0.92)
	quit()
