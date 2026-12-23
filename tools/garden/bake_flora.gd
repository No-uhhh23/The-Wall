extends SceneTree
## Turns what tools/garden/flora.py grew into res://models/garden/flora/<kind>.res.
##   godot --headless --path . --script res://tools/garden/bake_flora.gd -- <its out dir>

const Book := preload("res://scripts/housing/garden/flora_book.gd")


func _initialize() -> void:
	var from := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute("res://models/garden/flora")
	for f in DirAccess.get_files_at(from):
		if f.get_extension() == "flora":
			var b := read(from.path_join(f))
			var to := "res://models/garden/flora/%s.res" % f.get_basename()
			print(f.get_basename(), " ", error_string(ResourceSaver.save(b, to, ResourceSaver.FLAG_COMPRESS)))
	OS.kill(OS.get_process_id())        # a normal quit hangs for minutes in the cloud


static func read(path: String) -> Resource:
	var f := FileAccess.open(path, FileAccess.READ)
	var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var book := Book.new()
	for h: Array in head:
		var n := int(h[2])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v3(f, n)
		a[Mesh.ARRAY_NORMAL] = _v3(f, n)
		var c := f.get_buffer(n * 16).to_float32_array()
		var cols := PackedColorArray()
		for i in n:
			cols.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]) * Color(0.8, 0.8, 0.8, 1.0))       # (room above 1: flora.gdshader takes it back)
		a[Mesh.ARRAY_COLOR] = cols
		a[Mesh.ARRAY_TEX_UV] = _v2(f, n)
		a[Mesh.ARRAY_TEX_UV2] = _v2(f, n)
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(h[3]) * 12).to_int32_array()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		book.meshes.append(m)
	return book


static func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	o.resize(n)
	for i in n:
		o[i] = Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2])
	return o


static func _v2(f: FileAccess, n: int) -> PackedVector2Array:
	var x := f.get_buffer(n * 8).to_float32_array()
	var o := PackedVector2Array()
	o.resize(n)
	for i in n:
		o[i] = Vector2(x[i * 2], x[i * 2 + 1])
	return o
