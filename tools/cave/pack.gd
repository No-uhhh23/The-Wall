extends SceneTree
## Turns build.py's output into models/cave/cave.scn (one mesh per 24 m piece,
## with levels of detail), solid.res (what people bump into), cave.json (lamps,
## flames, pools) and art/cave/pool_*.png.
## Run: godot --headless --path . --script res://tools/cave/pack.gd -- /tmp/cave


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/cave"))
	var head: Array = JSON.parse_string(FileAccess.get_file_as_string(dir + "/head.json"))
	var f := FileAccess.open(dir + "/cave.bin", FileAccess.READ)
	var top := Node3D.new()
	top.name = "CaveModel"
	for h: Dictionary in head:
		var n := int(h.v)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		var c := f.get_buffer(n * 4)
		var cols := PackedColorArray()
		cols.resize(n)
		for i in n:
			cols[i] = Color8(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3])
		a[Mesh.ARRAY_COLOR] = cols
		for k in 3:
			var b := f.get_buffer(n * 4)
			if k < 2 or h.surf == "things":
				a[Mesh.ARRAY_CUSTOM0 + k] = b
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(h.i) * 4).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, h.surf, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(60.0, 25.0, [])
		var mi := MeshInstance3D.new()
		mi.mesh = im.get_mesh()
		mi.set_meta("surf", h.surf)
		mi.name = h.name
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top.add_child(mi)
		mi.owner = top
	var ps := PackedScene.new()
	ps.pack(top)
	print("cave saved: ", ResourceSaver.save(ps, "res://models/cave/cave.scn", ResourceSaver.FLAG_COMPRESS))
	var shp := ConcavePolygonShape3D.new()
	shp.backface_collision = true
	shp.set_faces(FileAccess.get_file_as_bytes(dir + "/solid.f32").to_vector3_array())
	ResourceSaver.save(shp, "res://models/cave/solid.res", ResourceSaver.FLAG_COMPRESS)
	DirAccess.copy_absolute(dir + "/cave.json", ProjectSettings.globalize_path("res://models/cave/cave.json"))
	DirAccess.copy_absolute(dir + "/plan.bin", ProjectSettings.globalize_path("res://models/cave/plan.bin"))
	for i in (JSON.parse_string(FileAccess.get_file_as_string(dir + "/cave.json")).pools as Array).size():
		var im := Image.load_from_file(dir + "/pool_%d.png" % i)
		im.save_webp(ProjectSettings.globalize_path("res://art/cave/pool_%d.webp" % i), true, 0.9)
	OS.kill(OS.get_process_id())
