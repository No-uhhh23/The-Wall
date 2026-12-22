extends "res://tools/sculpt/bake_monuments.gd"
## remains.py's output into models/remains/<name>.res: every bone thinned to its
## own budget, then all of them in one surface with LODs.
## COLOR: r = openness, g = what it is made of (id / 8), b = how pale this bone is.
## meta "solid": [[centre, half size, yaw degrees]...] for the collision.

const TO := "res://models/remains/"


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TO))
	var dir: String = OS.get_cmdline_user_args()[0]
	for file in DirAccess.get_files_at(dir):
		_bake(FileAccess.open(dir.path_join(file), FileAccess.READ))
	OS.kill(OS.get_process_id())   # quitting normally can hang for minutes


func _bake(f: FileAccess) -> void:
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	for s: Array in head.pieces:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, int(s[0]))
		a[Mesh.ARRAY_NORMAL] = _v3(f, int(s[0]))
		var cols := PackedColorArray()
		for o in f.get_buffer(int(s[0]) * 4).to_float32_array():
			cols.append(Color(o, float(s[2]) / 8.0, s[3], 1.0))
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(s[1]) * 12).to_int32_array()
		if int(s[4]) > 0:
			a = _thin(a, int(s[4]))
		var first := v.size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		c.append_array(a[Mesh.ARRAY_COLOR])
		for i: int in a[Mesh.ARRAY_INDEX]:
			idx.append(first + i)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_NORMAL] = n
	all[Mesh.ARRAY_COLOR] = c
	all[Mesh.ARRAY_INDEX] = idx
	var out := ImporterMesh.new()
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, all, [], {}, null, head.name)
	out.generate_lods(60.0, 25.0, [])
	var m := out.get_mesh()
	m.set_meta("solid", head.solid)
	ResourceSaver.save(m, TO + String(head.name) + ".res", ResourceSaver.FLAG_COMPRESS)
	print(head.name, ": ", idx.size() / 3, " triangles, ", out.get_surface_lod_count(0), " LODs")
