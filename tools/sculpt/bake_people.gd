extends SceneTree
## Turns bodies, outfits and armour (tools/sculpt/tailor.py, Book) into mesh
## resources with LODs. Called by bake_people.sh:
##   godot --headless --path . --script res://tools/sculpt/bake_people.gd -- in.bin

const KEY := {"P": Mesh.ARRAY_VERTEX, "N": Mesh.ARRAY_NORMAL, "I": Mesh.ARRAY_INDEX, "C": Mesh.ARRAY_COLOR,
	"U": Mesh.ARRAY_TEX_UV, "U2": Mesh.ARRAY_TEX_UV2, "T": Mesh.ARRAY_CUSTOM0, "X": Mesh.ARRAY_CUSTOM1,
	"K": Mesh.ARRAY_CUSTOM0, "B": Mesh.ARRAY_BONES, "W": Mesh.ARRAY_WEIGHTS}


func _initialize() -> void:
	var f := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.READ)
	var book: Array = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	for e: Dictionary in book:
		var out := ImporterMesh.new()
		var tris := 0
		for s: Dictionary in e.surfaces:
			var a := []
			a.resize(Mesh.ARRAY_MAX)
			var flags := 0
			for k: Array in s.keys:
				var raw := f.get_buffer(int(k[2]))
				var v: Variant
				match k[0]:
					"P", "N":
						v = _v3(raw.to_float32_array())
					"U", "U2":
						v = _v2(raw.to_float32_array())
					"C":
						v = _col(raw.to_float32_array())
					"I", "B":
						v = raw.to_int32_array()
					"T":
						v = raw
						flags |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
					"X":
						v = raw
						flags |= Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
					"K":
						v = raw.to_float32_array()
						flags |= Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
					_:
						v = raw.to_float32_array()
				a[KEY[k[0]]] = v
			if int(s.most) > 0:
				a = _thin(a, int(s.most), flags)
			tris += (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
			out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, s.name, flags)
		out.generate_lods(60.0, 25.0, [])
		var lods := []
		for l in out.get_surface_lod_count(0):
			lods.append(out.get_surface_lod_indices(0, l).size() / 3)
		var mesh := out.get_mesh()
		if not (e.pivots as Array).is_empty():
			mesh.set_meta("pivots", e.pivots)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path((e.path as String).get_base_dir()))
		var err := ResourceSaver.save(mesh, e.path, ResourceSaver.FLAG_COMPRESS)
		print(e.path.get_file(), " ", tris, " ", lods, "" if err == OK else " FAILED " + error_string(err))
	quit()


func _v3(x: PackedFloat32Array) -> PackedVector3Array:
	var o := PackedVector3Array()
	o.resize(x.size() / 3)
	for i in o.size():
		o[i] = Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2])
	return o


func _v2(x: PackedFloat32Array) -> PackedVector2Array:
	var o := PackedVector2Array()
	o.resize(x.size() / 2)
	for i in o.size():
		o[i] = Vector2(x[i * 2], x[i * 2 + 1])
	return o


func _col(x: PackedFloat32Array) -> PackedColorArray:
	var o := PackedColorArray()
	o.resize(x.size() / 4)
	for i in o.size():
		o[i] = Color(x[i * 4], x[i * 4 + 1], x[i * 4 + 2], x[i * 4 + 3])
	return o


## The sculpts are far denser than needed: keep the finest level under `most`.
func _thin(a: Array, most: int, flags: int) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "", flags)
	im.generate_lods(60.0, 25.0, [])
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		if idx.size() / 3 > most:
			idx = im.get_surface_lod_indices(0, l)
	var map := {}
	var keep := PackedInt32Array()
	var ni := PackedInt32Array()
	for i in idx:
		if not map.has(i):
			map[i] = keep.size()
			keep.append(i)
		ni.append(map[i])
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var src: Variant = a[k]
		var dst: Variant = src.duplicate()
		dst.clear()
		var w: int = src.size() / (a[0] as PackedVector3Array).size()
		for i in keep:
			for j in w:
				dst.append(src[i * w + j])
		o[k] = dst
	o[Mesh.ARRAY_INDEX] = ni
	return o
