extends SceneTree
## Turns monster sculpts (tools/sculpt/monsters.py) into skinned meshes with LODs.
## Run by bake_mobs.sh in an empty project (the game's autoloads only slow it):
##   godot --headless --path <empty project> --script bake_mob.gd -- in_dir out_dir [id ...]
## Writes out_dir/<id>.res. The skin is thinned to the sculpt's own
## triangle budget; hair, horn and claws are added after that, whole.

const CUSTOM := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var ids := args.slice(2)
	if ids.is_empty():
		for file in DirAccess.get_files_at(args[0]):
			if file.ends_with(".bin"):
				ids.append(file.get_basename())
	DirAccess.make_dir_recursive_absolute(args[1])
	for id in ids:
		_bake("%s/%s.bin" % [args[0], id], "%s/%s.res" % [args[1], id])
	quit()


func _bake(path: String, to: String) -> void:
	var f := FileAccess.open(path, FileAccess.READ)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var parts := {}
	for s: Array in head.surfaces:
		parts[s[0]] = _read(f, int(s[1]), int(s[2]))
	if parts.has("hide") and (parts.hide[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():      # all of it is land
		parts.erase("hide")
	if parts.has("hide"):
		parts.hide = _thin(parts.hide, int(head.meta.tris))
	if parts.has("extra"):      # what stands on it
		parts["hide"] = _join(parts.hide, parts.extra) if parts.has("hide") else parts.extra
		parts.erase("extra")
	var out := ImporterMesh.new()
	var note := ""
	var hair := []
	for k: String in ["hide", "hair", "crystal", "eye", "wing", "glow"]:
		if not parts.has(k):
			continue
		var a: Array = parts[k]
		var fmt := 0
		if k == "hide" or k == "hair":
			a[Mesh.ARRAY_CUSTOM0] = _floats(a[Mesh.ARRAY_VERTEX])
			fmt = CUSTOM
		if k == "hair":
			hair = a
			note += " hair %d" % [(a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3]
			continue
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, k, fmt)
		note += " %s %d" % [k, (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3]
	out.generate_lods(60.0, 25.0, [])
	var mesh := out.get_mesh()
	if not hair.is_empty():
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, hair, [], _fewer_locks(hair), CUSTOM)
		mesh.surface_set_name(mesh.get_surface_count() - 1, "hair")
	mesh.set_meta("pivots", head.pivots)
	mesh.set_meta("shape", head.meta)
	if FileAccess.file_exists(path.replace(".bin", ".land")):      # ground a home brings along: RimHomes gives it the land's own material
		var g := FileAccess.open(path.replace(".bin", ".land"), FileAccess.READ)
		var n := g.get_32()
		var tris := g.get_32()
		var land := []
		land.resize(Mesh.ARRAY_MAX)
		land[Mesh.ARRAY_VERTEX] = _v3(g, n)
		land[Mesh.ARRAY_NORMAL] = _v3(g, n)
		land[Mesh.ARRAY_INDEX] = g.get_buffer(tris * 12).to_int32_array()
		land = _thin(land, 3000)
		mesh.set_meta("land", land)
		note += " land %d" % [(land[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3]
	var err := ResourceSaver.save(mesh, to, ResourceSaver.FLAG_COMPRESS)
	print(to.get_file(), note, "  ", error_string(err), " ", mesh.get_aabb().size)


func _read(f: FileAccess, n: int, tris: int) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v3(f, n)
	a[Mesh.ARRAY_NORMAL] = _v3(f, n)
	var c := f.get_buffer(n * 16).to_float32_array()
	var cols := PackedColorArray()
	for i in n:
		cols.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2], c[i * 4 + 3]))
	a[Mesh.ARRAY_COLOR] = cols
	a[Mesh.ARRAY_TEX_UV] = _v2(f, n)
	a[Mesh.ARRAY_TEX_UV2] = _v2(f, n)
	a[Mesh.ARRAY_WEIGHTS] = f.get_buffer(n * 16).to_float32_array()
	a[Mesh.ARRAY_BONES] = f.get_buffer(n * 16).to_int32_array()
	a[Mesh.ARRAY_INDEX] = f.get_buffer(tris * 12).to_int32_array()
	return a


func _v3(f: FileAccess, n: int) -> PackedVector3Array:
	var x := f.get_buffer(n * 12).to_float32_array()
	var o := PackedVector3Array()
	for i in n:
		o.append(Vector3(x[i * 3], x[i * 3 + 1], x[i * 3 + 2]))
	return o


func _v2(f: FileAccess, n: int) -> PackedVector2Array:
	var x := f.get_buffer(n * 8).to_float32_array()
	var o := PackedVector2Array()
	for i in n:
		o.append(Vector2(x[i * 2], x[i * 2 + 1]))
	return o


## Hair can't be simplified lock by lock, so from further off there are fewer locks.
func _fewer_locks(a: Array) -> Dictionary:
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var locks: Array[PackedInt32Array] = []
	var top := -1
	for t in range(0, idx.size(), 3):
		if mini(idx[t], mini(idx[t + 1], idx[t + 2])) > top:
			locks.append(PackedInt32Array())
		top = maxi(top, maxi(idx[t], maxi(idx[t + 1], idx[t + 2])))
		locks[-1].append_array(idx.slice(t, t + 3))
	var lods := {}
	for l: Array in [[0.006, 2], [0.014, 4], [0.035, 10], [0.09, 30]]:
		var some := PackedInt32Array()
		for i in range(0, locks.size(), l[1]):
			some.append_array(locks[i])
		lods[l[0]] = some
	return lods


func _floats(p: PackedVector3Array) -> PackedFloat32Array:
	return p.to_byte_array().to_float32_array()


func _join(a: Array, b: Array) -> Array:
	var at: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for k in Mesh.ARRAY_MAX:
		if a[k] == null:
			continue
		var x: Variant = a[k]
		if k == Mesh.ARRAY_INDEX:
			for i: int in b[k]:
				x.append(i + at)
		else:
			x.append_array(b[k])
		a[k] = x
	return a


## The sculpt is far denser than needed: the first level under `most`.
func _thin(a: Array, most: int) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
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
	var total: int = (a[0] as PackedVector3Array).size()
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var src: Variant = a[k]
		var dst: Variant = src.duplicate()
		dst.clear()
		var w: int = src.size() / total
		for i in keep:
			for j in w:
				dst.append(src[i * w + j])
		o[k] = dst
	o[Mesh.ARRAY_INDEX] = ni
	return o
