extends SceneTree
## monuments.py's output into models/beyond/<name>.res (mesh with LODs, COLOR.r
## = openness) and <name>_shape.res (its collision, from a coarse level).

func _initialize() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/beyond"))
	for s: Array in head:
		var n := int(s[1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, n)
		a[Mesh.ARRAY_NORMAL] = _v3(f, n)
		var cols := PackedColorArray()
		for c in f.get_buffer(n * 4).to_float32_array():
			cols.append(Color(c, c, c, 1.0))
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(s[2]) * 12).to_int32_array()
		var fine := _thin(a, int(s[3]))
		var coarse := _thin(fine, int(s[4]))
		var out := ImporterMesh.new()
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, fine, [], {}, null, s[0])
		out.generate_lods(60.0, 25.0, [])
		ResourceSaver.save(out.get_mesh(), "res://models/beyond/%s.res" % s[0], ResourceSaver.FLAG_COMPRESS)
		var faces := PackedVector3Array()
		for i in coarse[Mesh.ARRAY_INDEX]:
			faces.append(coarse[Mesh.ARRAY_VERTEX][i])
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces)
		ResourceSaver.save(shape, "res://models/beyond/%s_shape.res" % s[0], ResourceSaver.FLAG_COMPRESS)
		print(s[0], ": ", fine[Mesh.ARRAY_INDEX].size() / 3, " triangles, collision ", faces.size() / 3)
	OS.kill(OS.get_process_id())      # quit() can hang for minutes on some machines


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
	return o


## The finest simplified level with no more than `most` triangles, its unused points dropped.
func _thin(a: Array, most: int) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if idx.size() / 3 > most:
			idx = im.get_surface_lod_indices(0, l)
	var map := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ni := PackedInt32Array()
	for i in idx:
		if not map.has(i):
			map[i] = v.size()
			v.append(a[Mesh.ARRAY_VERTEX][i])
			n.append(a[Mesh.ARRAY_NORMAL][i])
			c.append(a[Mesh.ARRAY_COLOR][i])
		ni.append(map[i])
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = n
	o[Mesh.ARRAY_COLOR] = c
	o[Mesh.ARRAY_INDEX] = ni
	return o
