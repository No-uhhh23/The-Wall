extends SceneTree
## Turns a sculpt (tools/sculpt/*.py) into a skinned mesh resource with LODs.
##   godot --headless --path . --script res://tools/sculpt/bake_mount.gd -- in.bin res://models/mounts/kirin.res 26000

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args[0] == "--girth":      # only measure a finished mesh again
		var done: ArrayMesh = load(args[1])
		done.set_meta("girth", _girth(done))
		print("girth ", error_string(ResourceSaver.save(done, args[1], ResourceSaver.FLAG_COMPRESS)))
		OS.kill(OS.get_process_id())
		return
	var f := FileAccess.open(args[0], FileAccess.READ)
	var head: Dictionary = JSON.parse_string(f.get_buffer(f.get_32()).get_string_from_utf8())
	var out := ImporterMesh.new()
	for s: Array in head.surfaces:
		var n := int(s[1])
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
		a[Mesh.ARRAY_INDEX] = f.get_buffer(int(s[2]) * 12).to_int32_array()
		if s[0] == "hide":
			a = _thin(a, int(args[2]))
		out.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, s[0])
		print(s[0], " triangles: ", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)
	out.generate_lods(60.0, 25.0, [])
	var mesh := out.get_mesh()
	mesh.set_meta("pivots", head.pivots)
	mesh.set_meta("shape", head.meta)
	mesh.set_meta("girth", _girth(mesh))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(args[1].get_base_dir()))
	print("saved ", error_string(ResourceSaver.save(mesh, args[1], ResourceSaver.FLAG_COMPRESS)), " ", mesh.get_aabb())
	OS.kill(OS.get_process_id())   # quit() can hang for minutes in the cloud


## The outline of the trunk just behind the stirrups, from under one side of
## the saddle cloth round the belly to the other: [x, y, z] from the body pivot.
func _girth(mesh: ArrayMesh) -> Array:
	var pivots: Array = mesh.get_meta("pivots")
	var at := 0
	for i in pivots.size():
		if pivots[i][0] == "body":
			at = i
	var yc: float = pivots[at][2][1]
	var z := float(mesh.get_meta("shape").saddle_z) + 0.05
	var a := mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var step := bones.size() / (a[0] as PackedVector3Array).size()
	var n := 17
	var far := PackedFloat32Array()
	far.resize(n)
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in vs.size():
		var v := vs[i]
		if absf(v.z - z) > 0.07 or bones[i * step] != at:
			continue
		var ang := atan2(yc - v.y, absf(v.x))       # 0 at the side, PI/2 underneath
		for k in n:
			var want := absf(lerpf(-PI * 0.5 - 0.35, PI * 0.5 + 0.35, float(k) / (n - 1)))
			if absf(PI * 0.5 - want - ang) < 0.16:
				far[k] = maxf(far[k], Vector2(v.x, v.y - yc).length())
	var out := []
	for k in n:
		var w := lerpf(-PI * 0.5 - 0.35, PI * 0.5 + 0.35, float(k) / (n - 1))
		if far[k] > 0.0:
			out.append([sin(w) * (far[k] + 0.006), -cos(w) * (far[k] + 0.006), z])
	return out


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


## The sculpt is far denser than needed: keep the finest level under `most`.
func _thin(a: Array, most: int) -> Array:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a)
	im.generate_lods(60.0, 25.0, [])
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for l in im.get_surface_lod_count(0):
		print("  level ", l, ": ", im.get_surface_lod_indices(0, l).size() / 3)
		if idx.size() / 3 > most:
			idx = im.get_surface_lod_indices(0, l)
	var map := {}
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var keep := PackedInt32Array()
	var ni := PackedInt32Array()
	for i in idx:
		if not map.has(i):
			map[i] = keep.size()
			keep.append(i)
		ni.append(map[i])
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
