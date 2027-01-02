extends SceneTree
## What ring.py, stand.py and post.py left in a folder into models/duel/<name>.res, each with its coarser versions.
##   godot --headless --path . --script res://tools/duel/pack.gd -- <folder>

func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/duel"))
	for n: String in ["seal", "ring", "stand", "kerb", "post", "post2", "post3"]:
		if not FileAccess.file_exists(dir + "/" + n + ".bin"):
			continue
		var f := FileAccess.open(dir + "/" + n + ".bin", FileAccess.READ)
		var many := f.get_32()
		var corners := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, many)
		a[Mesh.ARRAY_NORMAL] = _v3(f, many)
		var u := f.get_buffer(many * 8).to_float32_array()
		var uv := PackedVector2Array()
		for i in many:
			uv.append(Vector2(u[i * 2], u[i * 2 + 1]))
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = f.get_buffer(corners * 4).to_int32_array()
		var out := ImporterMesh.new()
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, n)
		out.generate_lods(60.0, 25.0, [])
		ResourceSaver.save(out.get_mesh(), "res://models/duel/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
		var lods := []
		for l in out.get_surface_lod_count(0):
			lods.append(out.get_surface_lod_indices(0, l).size() / 3)
		print(n, ": ", corners / 3, " triangles, coarser ", lods)
	OS.kill(OS.get_process_id())


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
	return o
