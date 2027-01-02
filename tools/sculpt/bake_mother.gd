extends "res://tools/sculpt/bake_monuments.gd"
## mother.py's output into models/bosses/mother_<name>.res: LODs, COLOR.r = openness, CUSTOM0 = where the point lies at
## rest in metres, CUSTOM1 = its normal there (mother_bark.gdshader paints by those, so the bark never swims), and bones
## for the trunk and the hands (MotherBones says where they sit).

## With --hatch first: hatch.py's output into hatch_<name>.res, by HatchBones.

var Bones: GDScript = load("res://scripts/bosses/colossus/mother_bones.gd")
var into := "mother_"


func _initialize() -> void:
	for path in OS.get_cmdline_user_args():
		if path == "--hatch":
			Bones = load("res://scripts/bosses/hatchling/hatch_bones.gd")
			into = "hatch_"
			continue
		_read(path)
	OS.kill(OS.get_process_id())


func _read(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var head: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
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
		_dress(fine, s[0])
		var out := ImporterMesh.new()
		var flags := (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, fine, [], {}, null, s[0], flags)
		out.generate_lods(60.0, 25.0, [])
		ResourceSaver.save(out.get_mesh(), "res://models/bosses/%s%s.res" % [into, s[0]], ResourceSaver.FLAG_COMPRESS)
		print(s[0], ": ", fine[Mesh.ARRAY_INDEX].size() / 3, " triangles")
		if int(s[4]) > 0:
			_shape("../bosses/" + into + String(s[0]), _corners(fine), int(s[4]))


func _dress(a: Array, part: String) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var size: float = Bones.SIZE[part]
	var at := PackedFloat32Array()
	var way := PackedFloat32Array()
	var tan := PackedFloat32Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for i in v.size():
		var n := nn[i].normalized()
		var t: Vector3 = Bones.lie_of(n)
		at.append_array([v[i].x * size, v[i].y * size, v[i].z * size])
		way.append_array([n.x, n.y, n.z])
		tan.append_array([t.x, t.y, t.z, 1.0])
		if part == "trunk" or part == "hand":
			var w: Dictionary = Bones.trunk_weights(v[i]) if part == "trunk" else Bones.hand_weights(v[i])
			var all: Array = w.keys()
			all.sort_custom(func(p: int, q: int) -> bool: return w[p] > w[q])
			var sum := 0.0
			for k in mini(4, all.size()):
				sum += w[all[k]]
			for k in 4:
				bones.append(all[k] if k < all.size() else 0)
				weights.append(w[all[k]] / sum if k < all.size() else 0.0)
	a[Mesh.ARRAY_CUSTOM0] = at
	a[Mesh.ARRAY_CUSTOM1] = way
	a[Mesh.ARRAY_TANGENT] = tan
	if not bones.is_empty():
		a[Mesh.ARRAY_BONES] = bones
		a[Mesh.ARRAY_WEIGHTS] = weights
