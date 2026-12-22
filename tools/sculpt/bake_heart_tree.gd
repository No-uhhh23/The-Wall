extends SceneTree
## heart_tree.py's output into models/town/: heart_tree.res (trunk and roots, with
## LODs and the tipped stones as meta "slabs"), heart_tree_limbs.res (everything
## above, with meta "pads", "hangs", "heart", "looks" for heart_crown.gd),
## _shape.res (collision), _map.res (paving).


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()      # trunk.bin, map.png, limbs.bin
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://models/town"))
	_bake(args[0], "res://models/town/heart_tree.res", 90000, "res://models/town/heart_tree_shape.res")
	_bake(args[2], "res://models/town/heart_tree_limbs.res", 60000)
	var map := Image.load_from_file(args[1])
	ResourceSaver.save(ImageTexture.create_from_image(map), "res://models/town/heart_tree_map.res", ResourceSaver.FLAG_COMPRESS)
	quit()


## most: triangles up close.
func _bake(path: String, to: String, most: int, shape_to := "") -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var n := int(head.v)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(f, n)
	a[Mesh.ARRAY_NORMAL] = _v3(f, n)
	var c := f.get_buffer(n * 16).to_float32_array()
	var cols := PackedColorArray()
	for i in n:
		cols.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
	a[Mesh.ARRAY_COLOR] = cols
	for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		a[k] = f.get_buffer(n * 8).to_vector2_array()
	a[Mesh.ARRAY_INDEX] = f.get_buffer(int(head.i) * 12).to_int32_array()
	a = _thin(a, most)
	var out := ImporterMesh.new()
	out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "heart_bark")
	out.generate_lods(60.0, 25.0, [])
	var lods := PackedInt32Array()
	for l in out.get_surface_lod_count(0):
		lods.append(out.get_surface_lod_indices(0, l).size() / 3)
	var mesh := out.get_mesh()
	for k: String in ["slabs", "pads", "hangs", "heart", "looks"]:
		if head.has(k):
			mesh.set_meta(k, head[k])
	ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
	if shape_to != "":
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(_v3(f, int(head.c) * 3))
		ResourceSaver.save(shape, shape_to, ResourceSaver.FLAG_COMPRESS)
	print(to, ": ", a[Mesh.ARRAY_INDEX].size() / 3, " triangles, LODs ", lods, ", collision ", head.c)


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	return f.get_buffer(n * 12).to_vector3_array()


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
	var from := PackedInt32Array()
	var ni := PackedInt32Array()
	for i in idx:
		if not map.has(i):
			map[i] = from.size()
			from.append(i)
		ni.append(map[i])
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var old = a[k]
		var new = old.duplicate()
		new.resize(from.size())
		for j in from.size():
			new[j] = old[from[j]]
		o[k] = new
	o[Mesh.ARRAY_INDEX] = ni
	return o
