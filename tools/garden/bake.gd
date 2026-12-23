extends SceneTree
## carve.py's output into res://models/garden/<name>.res (one mesh each, with
## LODs, COLOR.r = how much water runs over it), and its two sheets into
## res://art/textures/garden/ (then import: godot --headless --editor --quit).
##   godot --headless --path . --script res://tools/garden/bake.gd -- /tmp/garden_bake/fountain.bin fountain

func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0]
	var sheet := OS.get_cmdline_user_args()[1]
	for d: String in ["res://models/garden", "res://art/textures/garden"]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(d))
	var got := read(from)
	for n: String in got:
		ResourceSaver.save(got[n], "res://models/garden/%s.res" % n, ResourceSaver.FLAG_COMPRESS)
		print(n, ": ", (got[n] as ArrayMesh).surface_get_array_index_len(0) / 3, " triangles")
	for part: String in ["normal", "mask"]:
		var src := "%s_%s.webp" % [from.trim_suffix(".bin"), part]
		if FileAccess.file_exists(src):
			DirAccess.copy_absolute(src, ProjectSettings.globalize_path("res://art/textures/garden/%s_%s.webp" % [sheet, part]))
	OS.kill(OS.get_process_id())   # a normal quit hangs for minutes in the cloud


## name -> ArrayMesh
static func read(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var out := {}
	for s: Array in head:
		var n := int(s[1])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, n)
		a[Mesh.ARRAY_NORMAL] = _v3(f, n)
		var uv := f.get_buffer(n * 8).to_float32_array()
		var uvs := PackedVector2Array()
		for i in n:
			uvs.append(Vector2(uv[i * 2], uv[i * 2 + 1]))
		a[Mesh.ARRAY_TEX_UV] = uvs
		var cols := PackedColorArray()
		for c in f.get_buffer(n * 4).to_float32_array():
			cols.append(Color(c, 0, 0, 1))
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(s[2]) * 12).to_int32_array()
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, s[0])
		if int(s[2]) > 800:         # (round things made of few pieces turn into polygons)
			im.generate_lods(60.0, 25.0, [])
		out[s[0]] = im.get_mesh()
	return out


static func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
	return o
