extends SceneTree
## monuments.py's output into models/beyond/<name>.res (mesh with LODs, COLOR.r
## = openness) and <name>_shape.res (its collision, from a coarse level). No collision triangles asked for: no shape;
## <name>_solid: only <name>'s shape, as it is. tests/solid_rocks_test.gd compares what one sees with what is solid.
##   -- --shapes rim_dyke:7300 ...   only the shapes again, from the finished meshes

func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	if asked[0] == "--shapes":
		for i in range(1, asked.size()):
			var n := asked[i].get_slice(":", 0)
			_shape(n, (load("res://models/beyond/%s.res" % n) as Mesh).get_faces(), int(asked[i].get_slice(":", 1)))
		OS.kill(OS.get_process_id())
		return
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
		var fine := a if int(s[3]) == 0 else _thin(a, int(s[3]))
		var into: String = s[0]
		if into.ends_with("_solid"):
			into = into.trim_suffix("_solid")
		else:
			var out := ImporterMesh.new()
			out.add_surface(Mesh.PRIMITIVE_TRIANGLES, fine, [], {}, null, into)
			out.generate_lods(60.0, 25.0, [])
			ResourceSaver.save(out.get_mesh(), "res://models/beyond/%s.res" % into, ResourceSaver.FLAG_COMPRESS)
			print(into, ": ", fine[Mesh.ARRAY_INDEX].size() / 3, " triangles")
		if int(s[4]) > 0:
			_shape(into, _corners(fine), int(s[4]))
	OS.kill(OS.get_process_id())      # quit() can hang for minutes on some machines


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
	return o


func _corners(a: Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	for i: int in a[Mesh.ARRAY_INDEX]:
		o.append(a[Mesh.ARRAY_VERTEX][i])
	return o


## What one bumps into. The faces are joined at their corners first: thinned out apart, as the flat-faced rocks are
## drawn, whole faces vanish, and one walks into the rock.
func _shape(into: String, faces: PackedVector3Array, most: int) -> void:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	var known := {}
	for i in range(0, faces.size(), 3):
		var of := PackedInt32Array()
		for k in 3:
			var at := Vector3i((faces[i + k] * 200.0).round())
			if not known.has(at):
				known[at] = v.size()
				v.append(faces[i + k])
				n.append(Vector3.ZERO)
			of.append(known[at])
		if of[0] == of[1] or of[1] == of[2] or of[2] == of[0]:
			continue
		for k in of:
			n[k] += (faces[i + 2] - faces[i]).cross(faces[i + 1] - faces[i])
		idx.append_array(of)
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 0.0 else Vector3.UP
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_INDEX] = idx
	if idx.size() / 3 > most:
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
		im.generate_lods(180.0, 25.0, [])
		for l in im.get_surface_lod_count(0):
			var less := im.get_surface_lod_indices(0, l)
			if idx.size() / 3 > most and less.size() / 3 > most / 4:      # (loose stones thin out all at once, to nothing)
				idx = less
		a[Mesh.ARRAY_INDEX] = idx
	# Sharply carved scans will not thin out: their corners are then gathered into ever wider cells.
	var cell := 90.0
	while idx.size() / 3 > most * 3 / 2 and cell > 8.0:
		var into_: Array[int] = []
		into_.resize(v.size())
		var first := {}
		for i in v.size():
			var at := Vector3i((v[i] * cell).round())
			if not first.has(at):
				first[at] = i
			into_[i] = first[at]
		idx = PackedInt32Array()
		var seen := {}
		var whole: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in range(0, whole.size(), 3):
			var t := [into_[whole[i]], into_[whole[i + 1]], into_[whole[i + 2]]]
			if t[0] == t[1] or t[1] == t[2] or t[2] == t[0]:
				continue
			var key := t.duplicate()
			key.sort()
			if seen.has(key):
				continue
			seen[key] = true
			idx.append_array(PackedInt32Array(t))
		cell *= 0.8
	a[Mesh.ARRAY_INDEX] = idx
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(_corners(a))
	ResourceSaver.save(shape, "res://models/beyond/%s_shape.res" % into, ResourceSaver.FLAG_COMPRESS)
	print(into, ": collision ", idx.size() / 3)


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
