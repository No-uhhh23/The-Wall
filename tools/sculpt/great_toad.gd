extends "res://tools/sculpt/bake_monuments.gd"
## great_toad.py's output into models/beyond/wonder_fen_toad.res (COLOR.rgb its photographed skin, linear; COLOR.a how open it lies) and its shape.

const FINE := 260000
const SOLID := 7000


func _initialize() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var n := f.get_32()
	var tris := f.get_32()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(f, n)
	a[Mesh.ARRAY_NORMAL] = _v3(f, n)
	var c := f.get_buffer(n * 16).to_float32_array()
	var cols := PackedColorArray()
	for i in n:
		cols.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]).srgb_to_linear())
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_INDEX] = f.get_buffer(tris * 12).to_int32_array()
	var fine := _thin(a, FINE)
	var out := ImporterMesh.new()
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, fine, [], {}, null, "wonder_fen_toad")
	out.generate_lods(60.0, 25.0, [])
	ResourceSaver.save(out.get_mesh(), "res://models/beyond/wonder_fen_toad.res", ResourceSaver.FLAG_COMPRESS)
	print("wonder_fen_toad: ", fine[Mesh.ARRAY_INDEX].size() / 3, " triangles")
	_shape("wonder_fen_toad", _corners(fine), SOLID)
	OS.kill(OS.get_process_id())
