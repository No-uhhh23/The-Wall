extends SceneTree
## sat_down.py's output into models/beyond/wonder_<name>.res: every piece thinned to its own budget, all in one
## surface with LODs. COLOR: r = openness, g = what it is made of (id / 8), b = how pale, a = whether the cloth
## still holds there (under 0.5 it is gone). UV: metres along the threads.


func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(dir):
		_bake(FileAccess.open(dir.path_join(file), FileAccess.READ))
	OS.kill(OS.get_process_id())   # quitting normally can hang for minutes


func _bake(f: FileAccess) -> void:
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for s: Array in head.pieces:
		var many := int(s[0])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, many)
		a[Mesh.ARRAY_NORMAL] = _v3(f, many)
		var open := f.get_buffer(many * 4).to_float32_array()
		var at := f.get_buffer(many * 8).to_float32_array()
		var keep := f.get_buffer(many * 4).to_float32_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(s[1]) * 12).to_int32_array()
		var fine: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		if int(s[4]) > 0 and fine.size() / 3 > int(s[4]):
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
			im.generate_lods(60.0, 25.0, [])
			for l in im.get_surface_lod_count(0):
				if fine.size() / 3 > int(s[4]):
					fine = im.get_surface_lod_indices(0, l)
		var map := {}
		for i in fine:
			if not map.has(i):
				map[i] = v.size()
				v.append(a[Mesh.ARRAY_VERTEX][i])
				n.append(a[Mesh.ARRAY_NORMAL][i])
				c.append(Color(open[i], float(s[2]) / 8.0, s[3], keep[i]))
				uv.append(Vector2(at[i * 2], at[i * 2 + 1]))
			idx.append(map[i])
		print("  ", int(s[2]), " ", int(s[1]), " -> ", fine.size() / 3) if int(s[4]) > 0 else null
	if head.name == "loose_skull":      # town pieces are drawn on workers, which must not ask the graphics card for a mesh: plain numbers
		var plain := Resource.new()
		var pv := PackedVector3Array()
		var pn := PackedVector3Array()
		var lit := PackedByteArray()      # per triangle, how many of its corners the light reaches
		for i in range(0, idx.size(), 3):
			var n_lit := 0
			for k in 3:
				pv.append(v[idx[i + k]])
				pn.append(n[idx[i + k]])
				n_lit += int(c[idx[i + k]].r > 0.25)
			lit.append(n_lit)
		plain.set_meta("v", pv)
		plain.set_meta("n", pn)
		plain.set_meta("lit", lit)
		ResourceSaver.save(plain, "res://models/beyond/loose_skull.res", ResourceSaver.FLAG_COMPRESS)
		print("loose_skull: ", lit.size(), " triangles")
		return
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_TEX_UV] = uv
	all[Mesh.ARRAY_INDEX] = idx
	var out := ImporterMesh.new()
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, null, head.name)
	out.generate_lods(60.0, 25.0, [])
	ResourceSaver.save(out.get_mesh(), "res://models/beyond/wonder_%s.res" % head.name, ResourceSaver.FLAG_COMPRESS)
	print(head.name, ": ", idx.size() / 3, " triangles, ", out.get_surface_lod_count(0), " LODs")


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
	return o
