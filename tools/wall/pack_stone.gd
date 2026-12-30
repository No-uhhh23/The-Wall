extends SceneTree
## Makes a game mesh of what tools/wall/carve_stone.py carved: thinned to TRIANGLES, coarser ones for afar included.
##   godot --headless --path . --script res://tools/wall/pack_stone.gd -- <folder>

const OUT := "res://scripts/wall/foot/stone.res"
const TRIANGLES := 12000


func _initialize() -> void:
	await process_frame
	var f := FileAccess.open(OS.get_cmdline_user_args()[0].path_join("stone.bin"), FileAccess.READ)
	var n := f.get_32()
	var t := f.get_32()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
	a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
	a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
	a[Mesh.ARRAY_INDEX] = f.get_buffer(t * 12).to_int32_array()
	var im := _with_lods(a)
	for i in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, i)
		if idx.size() / 3 <= TRIANGLES:
			a = _worn(_only(a, idx), a)
			break
	im = _with_lods(a)
	var mesh := ArrayMesh.new()      # no coarser steps: they would drop the worn place again, and it is one stone
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	var solid := PackedVector3Array()
	for i in _near(im, 2600):
		solid.append(a[Mesh.ARRAY_VERTEX][i])
	mesh.set_meta(&"solid", solid)
	var shade := _only(a, _near(im, 2500))        # casts the shadow: drawn in a little, or it would speckle the finer rock it stands for
	for i in (shade[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		shade[Mesh.ARRAY_VERTEX][i] -= shade[Mesh.ARRAY_NORMAL][i].normalized() * 0.05
	shade[Mesh.ARRAY_NORMAL] = null
	shade[Mesh.ARRAY_COLOR] = null
	var caster := ArrayMesh.new()
	caster.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shade)
	mesh.set_meta(&"shade", caster)
	var chip := ArrayMesh.new()                 # what lies round it: the same block, small and coarse
	var bit := _only(a, _near(im, 660))
	for i in (bit[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():      # on its back, round its middle
		var p: Vector3 = bit[Mesh.ARRAY_VERTEX][i] - Vector3(0, 1.05, 0.1)
		var up: Vector3 = bit[Mesh.ARRAY_NORMAL][i]
		bit[Mesh.ARRAY_VERTEX][i] = Vector3(p.x, p.z, -p.y)
		bit[Mesh.ARRAY_NORMAL][i] = Vector3(up.x, up.z, -up.y)
		bit[Mesh.ARRAY_COLOR][i] = Color(0.19, 0.178, 0.19, 0.62)
	chip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, bit)
	mesh.set_meta(&"chip", chip)
	ResourceSaver.save(mesh, OUT, ResourceSaver.FLAG_COMPRESS)
	print("stone: ", (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, " triangles, to choose from for shade and collision ", range(im.get_surface_lod_count(0)).map(func(i: int) -> int: return im.get_surface_lod_indices(0, i).size() / 3))
	OS.kill(OS.get_process_id())


## Thinning leaves no corner on the smooth place that hands have worn, so its paler colour would be lost: more corners
## there, coloured as they were carved. An edge is halved for both its triangles or for neither, so nothing tears.
func _worn(a: Array, fine: Array) -> Array:
	var palm: Vector3 = load("res://scripts/intro/tour_props.gd").PALM
	var near := []
	for i in (fine[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		if fine[Mesh.ARRAY_VERTEX][i].distance_to(palm) < 0.5:
			near.append(i)
	for turn in 4:
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var halves := {}
		var out := PackedInt32Array()
		for t in range(0, idx.size(), 3):
			var m := [-1, -1, -1]
			for e in 3:
				var p := idx[t + e]
				var q := idx[t + (e + 1) % 3]
				var mid := (v[p] + v[q]) * 0.5
				if v[p].distance_to(v[q]) < 0.07 or mid.distance_to(palm) > 0.42:
					continue
				var key := Vector2i(mini(p, q), maxi(p, q))
				if not halves.has(key):
					halves[key] = v.size()
					var best: int = near[0]
					for i: int in near:
						if fine[Mesh.ARRAY_VERTEX][i].distance_squared_to(mid) < fine[Mesh.ARRAY_VERTEX][best].distance_squared_to(mid):
							best = i
					v.append(mid)
					n.append((n[p] + n[q]).normalized())
					c.append(fine[Mesh.ARRAY_COLOR][best])
				m[e] = halves[key]
			var ring: Array[int] = []
			for e in 3:
				ring.append(idx[t + e])
				if m[e] >= 0:
					ring.append(m[e])
			if ring.size() == 6:
				out.append_array([ring[0], ring[1], ring[5], ring[1], ring[2], ring[3], ring[3], ring[4], ring[5], ring[1], ring[3], ring[5]])
			else:
				var from := 0 if ring.size() == 3 else ring.find(m.filter(func(i: int) -> bool: return i >= 0)[0])
				for k in ring.size() - 2:
					out.append_array([ring[from], ring[(from + k + 1) % ring.size()], ring[(from + k + 2) % ring.size()]])
		a = a.duplicate()
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_INDEX] = out
	return a


## The indices of the step nearest to so many triangles.
func _near(im: ImporterMesh, triangles: int) -> PackedInt32Array:
	var best := im.get_surface_lod_indices(0, 0)
	for i in im.get_surface_lod_count(0):
		var idx := im.get_surface_lod_indices(0, i)
		if absf(idx.size() / 3.0 - triangles) < absf(best.size() / 3.0 - triangles):
			best = idx
	return best


func _with_lods(a: Array) -> ImporterMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "stone", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	im.generate_lods(60.0, 25.0, [])
	return im


func _only(a: Array, idx: PackedInt32Array) -> Array:
	var new := {}
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var out := PackedInt32Array()
	for i in idx:
		if not new.has(i):
			new[i] = v.size()
			v.append(a[Mesh.ARRAY_VERTEX][i])
			n.append(a[Mesh.ARRAY_NORMAL][i])
			c.append(a[Mesh.ARRAY_COLOR][i])
		out.append(new[i])
	var b := []
	b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = v
	b[Mesh.ARRAY_NORMAL] = n
	b[Mesh.ARRAY_COLOR] = c
	b[Mesh.ARRAY_INDEX] = out
	return b
