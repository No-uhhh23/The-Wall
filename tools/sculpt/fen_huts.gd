extends SceneTree
## fen_huts.py's output into models/beyond/fen_huts.res: a PackedDataContainer is no good for meshes, so a small Resource with
## the five meshes, where their lamps hang and where the smoke comes out (metadata "fisher" .. "post": [mesh, lights, smoke]).


func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var head: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(dir + "/huts.json"))
	var out := Resource.new()
	for key: String in head:
		var h: Dictionary = head[key]
		var f := FileAccess.open("%s/%s.bin" % [dir, key], FileAccess.READ)
		var n := int(h.v)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		for what: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
			a[what] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		var cols := PackedColorArray()
		var c := f.get_buffer(n * 16).to_float32_array()
		for i in n:
			cols.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(h.f) * 12).to_int32_array()
		var m := ImporterMesh.new()
		m.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, key)
		m.generate_lods(60.0, 25.0, [])
		var lamps := PackedVector3Array()
		var big := PackedFloat32Array()
		for l: Array in h.lights:
			lamps.append(Vector3(l[0], l[1], l[2]))
			big.append(l[3])
		out.set_meta(key, [m.get_mesh(), lamps, big, Vector3(h.smoke[0], h.smoke[1], h.smoke[2]) if h.smoke else Vector3.INF])
		print(key, " ", int(h.f), " triangles")
	ResourceSaver.save(out, "res://models/beyond/fen_huts.res", ResourceSaver.FLAG_COMPRESS)
	OS.kill(OS.get_process_id())
