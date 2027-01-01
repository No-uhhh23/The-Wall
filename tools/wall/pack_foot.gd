extends SceneTree
## Makes game meshes of what tools/wall/carve_foot.py carved, coarser ones for afar included:
##   godot --headless --path . --script res://tools/wall/pack_foot.gd -- <folder>
## Writes scripts/wall/foot/<n>.res.

const OUT := "res://scripts/wall/foot/"
const SOLID_TOP := 15.0      # what somebody could bump into or climb on; over that the plain face is solid


func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	if OS.get_cmdline_user_args().has("shards"):
		_shards(dir)
		OS.kill(OS.get_process_id())
		return
	var all := 0
	var wing := OS.get_cmdline_user_args().size() > 1      # any second word: the wings
	var low := 20 if wing else 8
	var out := "res://scripts/wall/wings/" if wing else OUT
	DirAccess.make_dir_recursive_absolute(out)
	var maw := OS.get_cmdline_user_args().has("maw")
	if maw:
		wing = false
		out = OUT
		low = 4
	for k in low + (8 if wing else 0 if maw else 6):
		var high := k >= low
		var f := FileAccess.open(dir.path_join(("wing_" if wing else "") + ("high_%d.bin" % (k - low) if high else ("maw_%d.bin" if maw else "foot_%d.bin") % k)), FileAccess.READ)
		var n := f.get_32()
		var t := f.get_32()
		var pos := f.get_buffer(n * 12).to_vector3_array()
		var norm := f.get_buffer(n * 12).to_vector3_array()
		var col := f.get_buffer(n * 16).to_color_array()
		var idx := f.get_buffer(t * 12).to_int32_array()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = pos
		a[Mesh.ARRAY_NORMAL] = norm
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_INDEX] = idx
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "foot", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(60.0, 25.0, [])
		var mesh := im.get_mesh()
		# solid: in upright strips 24 m wide, as WallShape cuts its own
		var strips := {}
		for q in (0 if high else t):
			var u := pos[idx[q * 3]]
			var v := pos[idx[q * 3 + 1]]
			var w := pos[idx[q * 3 + 2]]
			if minf(u.y, minf(v.y, w.y)) > (30.0 if maw else SOLID_TOP):
				continue
			var s := floori((u.x + v.x + w.x) / 72.0)
			if not strips.has(s):
				strips[s] = PackedVector3Array()
			strips[s].append_array([u, v, w])
		mesh.set_meta("solid", strips.keys().map(func(s: int) -> Array: return [s * 24.0 + 12.0, strips[s]]))
		if not high:
			mesh.set_meta("shade", _shade(im, pos, norm, t))
		ResourceSaver.save(mesh, out + ("high_%d.res" % (k - low) if high else ("maw_%d.res" if maw else "%d.res") % k), ResourceSaver.FLAG_COMPRESS)
		all += t
		print(k, ": ", t, " triangles, coarser ones ", range(im.get_surface_lod_count(0)).map(func(i: int) -> int: return im.get_surface_lod_indices(0, i).size() / 3))
	print("packed ", all)
	OS.kill(OS.get_process_id())


## The splinters of the great maw (tools/wall/shards.py): hard slabs, no coarser steps (those would round them off).
func _shards(dir: String) -> void:
	for name: String in ["shard_0", "shard_1", "tall_0", "tall_1", "chunk_0", "chunk_1", "chunk_2", "chunk_3", "chunk_4", "chunk_5"]:
		var f := FileAccess.open(dir.path_join(name + ".bin"), FileAccess.READ)
		var n := f.get_32()
		var t := f.get_32()
		var h := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		a[Mesh.ARRAY_TEX_UV] = f.get_buffer(n * 8).to_vector2_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(t * 12).to_int32_array()
		var hull := f.get_buffer(h * 36).to_vector3_array()
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		if h == 0:
			ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
			continue
		var strips := {}
		for q in h:
			var s := floori((hull[q * 3].x + hull[q * 3 + 1].x + hull[q * 3 + 2].x) / 72.0)
			if not strips.has(s):
				strips[s] = PackedVector3Array()
			strips[s].append_array([hull[q * 3], hull[q * 3 + 1], hull[q * 3 + 2]])
		mesh.set_meta("solid", strips.keys().map(func(s: int) -> Array: return [s * 24.0 + 12.0, strips[s]]))
		var b := []
		b.resize(Mesh.ARRAY_MAX)
		var sunk: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()      # a little inside the stone, or its shade falls on itself in a weave
		for q in sunk.size():
			sunk[q] -= (a[Mesh.ARRAY_NORMAL] as PackedVector3Array)[q] * 1.1
		b[Mesh.ARRAY_VERTEX] = sunk
		var low := PackedInt32Array()      # (no higher, or its shade lies over half the town)
		var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for q in range(0, idx.size(), 3):
			if maxf(at[idx[q]].y, maxf(at[idx[q + 1]].y, at[idx[q + 2]].y)) < 112.0 and absf(at[idx[q]].x) < 150.0:
				low.append_array(idx.slice(q, q + 3))
		b[Mesh.ARRAY_INDEX] = low
		var shade := ArrayMesh.new()
		shade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
		mesh.set_meta("shade", shade)
		ResourceSaver.save(mesh, OUT + name + ".res", ResourceSaver.FLAG_COMPRESS)
		print("packed shards ", t)


## What casts its shadow: the coarser step with about an eighth of the triangles, nothing but its shape,
## drawn in a little, or it would throw blots of shade on the finer rock it stands for.
## (One that stands at the foot is inside the piece's box, where the engine always takes the finest step.)
func _shade(im: ImporterMesh, pos: PackedVector3Array, norm: PackedVector3Array, t: int) -> ArrayMesh:
	var best := im.get_surface_lod_indices(0, 0)
	for i in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, i)
		if absf(idx.size() / 3.0 - t / 8.0) < absf(best.size() / 3.0 - t / 8.0):
			best = idx
	var new := {}
	var v := PackedVector3Array()
	var out := PackedInt32Array()
	for i in best:
		if not new.has(i):
			new[i] = v.size()
			v.append(pos[i] - norm[i].normalized() * 0.38)
		out.append(new[i])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = out
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m
