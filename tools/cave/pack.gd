extends SceneTree
## Turns build.py's output into models/cave/cave.scn (one mesh per 24 m piece,
## with levels of detail), solid.scn (what people bump into), cave.json (lamps,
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
		if h.surf == "gate":
			var uv := PackedVector2Array()
			var more := PackedVector2Array()      # which picture, how deep in the dark
			var four := f.get_buffer(n * 16).to_vector4_array()
			for v in four:
				uv.append(Vector2(v.x, v.y))
				more.append(Vector2(v.z, v.w))
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_TEX_UV2] = more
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
	preload("res://tools/cave/people_light.gd").make(ps)      # the same light for people
	ResourceSaver.save(preload("res://tools/cave/mushroom.gd").make(), "res://models/cave/mushroom.res", ResourceSaver.FLAG_COMPRESS)
	# In 20 m squares: physics takes each one in on the main thread, and the whole cave at once froze the loading screen.
	var faces := FileAccess.get_file_as_bytes(dir + "/solid.f32").to_vector3_array()
	var squares := {}
	for i in range(0, faces.size(), 3):
		var c := (faces[i] + faces[i + 1] + faces[i + 2]) / 60.0
		var key := Vector2i(floori(c.x), floori(c.z))
		if not squares.has(key):
			squares[key] = []
		squares[key].append(i)
	var solid := Node3D.new()
	for key: Vector2i in squares:
		var part := PackedVector3Array()
		for i: int in squares[key]:
			part.append_array([faces[i], faces[i + 1], faces[i + 2]])
		var cs := CollisionShape3D.new()
		var shp := ConcavePolygonShape3D.new()
		shp.backface_collision = true
		shp.set_faces(part)
		cs.shape = shp
		cs.name = "solid_%d_%d" % [key.x, key.y]
		solid.add_child(cs)
		cs.owner = solid
	var pack := PackedScene.new()
	pack.pack(solid)
	ResourceSaver.save(pack, "res://models/cave/solid.scn", ResourceSaver.FLAG_COMPRESS)
	print("solid: %d squares" % squares.size())
	DirAccess.copy_absolute(dir + "/cave.json", ProjectSettings.globalize_path("res://models/cave/cave.json"))
	DirAccess.copy_absolute(dir + "/plan.bin", ProjectSettings.globalize_path("res://models/cave/plan.bin"))
	for i in (JSON.parse_string(FileAccess.get_file_as_string(dir + "/cave.json")).pools as Array).size():
		if not FileAccess.file_exists(dir + "/pool_%d.png" % i):      # (a draft has none)
			continue
		var im := Image.load_from_file(dir + "/pool_%d.png" % i)
		im.save_webp(ProjectSettings.globalize_path("res://art/cave/pool_%d.webp" % i), true, 0.9)
	OS.kill(OS.get_process_id())
