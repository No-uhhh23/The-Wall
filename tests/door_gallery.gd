extends SceneTree
## Every door design side by side, without building a town: 30 s.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/door_gallery.gd -- OUTDIR [names] [--open] [--back] [--one]
## --one: a picture each; otherwise eight to a sheet.

func _initialize() -> void:
	var dir := "user://shots"
	var only: PackedStringArray = []
	var opts: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			opts.append(a)
		elif a.contains("/"):
			dir = a
		else:
			only.append_array(a.split(","))
	DirAccess.make_dir_recursive_absolute(dir)
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(1600, 900)
	await process_frame
	var designs: GDScript = load("res://scripts/outpost/town/doors/door_designs.gd")
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = load("res://art/art_style.gd").environment("outpost_day")
	world.add_child(env)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	world.add_child(sun)
	var keys: Array = designs.LOOKS.keys() if only.is_empty() else Array(only)
	var doors: Array = []
	var gap := 2.45
	var mats: GDScript = load("res://scripts/outpost/town/town_mats.gd")
	var tris := 0
	var t0 := Time.get_ticks_msec()
	for i in keys.size():
		var room: bool = String(keys[i]).begins_with("room")
		var o := {"c": 0.53, "h": 2.2, "outer": 0.6, "top": 2.35, "hang": -0.13, "back": -0.19, "front": 0.01} if room else {}
		var d: Node3D = load("res://scripts/outpost/town/doors/town_door.gd").make(world, "Door", Transform3D(Basis.IDENTITY, Vector3((i % 8) * gap, 0, -40.0 * (i / 8))), designs.look(keys[i], keys[i]), o)
		doors.append(d)
		tris += d.find_child("Leaf", true, false).mesh.surface_get_array_index_len(0) / 3
	print("%d doors, %d ms, %d triangles a leaf" % [keys.size(), Time.get_ticks_msec() - t0, tris / keys.size()])
	for row in (keys.size() + 7) / 8:
		var w := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 12)
		w.mesh = pm
		w.material_override = mats.get_mat("flagstone")
		w.position = Vector3(8, 0, -40.0 * row)
		world.add_child(w)
	var cam := Camera3D.new()
	cam.fov = 30.0
	world.add_child(cam)
	cam.make_current()
	if "--open" in opts:
		for d in doors:
			d.open(d.global_position + Vector3(0, 0, 2))
			d._t = 0.55
			d._pose()
	await process_frame
	var back := -1.0 if "--back" in opts else 1.0
	for k in (keys.size() if "--one" in opts else (keys.size() + 7) / 8):
		if "--one" in opts:
			var at: Vector3 = doors[k].global_position
			cam.position = at + Vector3(1.1, 1.65, 5.6 * back)
			cam.look_at(at + Vector3(0, 1.36, 0))
		else:
			cam.position = Vector3(gap * 3.5, 1.7, -40.0 * k + 19.0 * back)
			cam.look_at(Vector3(gap * 3.5, 1.35, -40.0 * k))
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png("%s/doors_%s.png" % [dir, keys[k] if "--one" in opts else str(k)])
	OS.kill(OS.get_process_id())
