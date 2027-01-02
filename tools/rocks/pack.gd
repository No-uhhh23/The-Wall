extends SceneTree
## Makes game meshes of what tools/rocks/carve.py carved, coarser ones for afar included:
##   godot --headless --path . --script res://tools/rocks/pack.gd -- <folder>
## Writes scripts/outpost/rocks/rock_<n>.res. Meta "solid": corners for a hull; "plain", "plainer": [corners, normals], three to a triangle.

const OUT := "res://scripts/outpost/rocks/rock_%d.res"
const BIG := 2200         # triangles, near by
const SMALL := 110
const COUNT := 13
const FIRST_SMALL := 8


func _initialize() -> void:
	await process_frame
	var dir := OS.get_cmdline_user_args()[0]
	for k in COUNT:
		var f := FileAccess.open(dir.path_join("rock_%d.bin" % k), FileAccess.READ)
		if f == null:
			continue
		var n := f.get_32()
		var t := f.get_32()
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_NORMAL] = f.get_buffer(n * 12).to_vector3_array()
		a[Mesh.ARRAY_COLOR] = f.get_buffer(n * 16).to_color_array()
		a[Mesh.ARRAY_INDEX] = f.get_buffer(t * 12).to_int32_array()
		var want := BIG if k < FIRST_SMALL else SMALL
		var im := _steps(a)
		for i in im.get_surface_lod_count(0):
			var idx := im.get_surface_lod_indices(0, i)
			if idx.size() / 3 <= want * 1.25:
				a = _only(a, idx)
				break
		if k >= FIRST_SMALL:
			for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				a[Mesh.ARRAY_VERTEX][i] *= 0.24
		im = _steps(a)
		var mesh := im.get_mesh()
		if k < FIRST_SMALL:
			var least := im.get_surface_lod_indices(0, im.get_surface_lod_count(0) - 1) if im.get_surface_lod_count(0) > 0 else a[Mesh.ARRAY_INDEX] as PackedInt32Array
			var solid := PackedVector3Array()
			for i in range(0, least.size(), maxi(1, least.size() / 70)):
				if not solid.has(a[Mesh.ARRAY_VERTEX][least[i]]):
					solid.append(a[Mesh.ARRAY_VERTEX][least[i]])
			mesh.set_meta(&"solid", solid)
			for want_plain: int in [380, 120]:      # coarse ones corner by corner, for stones that go into a TownMesh
				var idx := a[Mesh.ARRAY_INDEX] as PackedInt32Array
				for i in im.get_surface_lod_count(0):
					var l := im.get_surface_lod_indices(0, i)
					if absi(l.size() / 3 - want_plain) < absi(idx.size() / 3 - want_plain):
						idx = l
				var vs := PackedVector3Array()
				var ns := PackedVector3Array()
				for i in idx:
					vs.append(a[Mesh.ARRAY_VERTEX][i])
					ns.append(a[Mesh.ARRAY_NORMAL][i])
				mesh.set_meta(&"plain" if want_plain > 200 else &"plainer", [vs, ns])
		ResourceSaver.save(mesh, OUT % k, ResourceSaver.FLAG_COMPRESS)
		print("rock %d: %d triangles, coarser %s" % [k, (a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, range(im.get_surface_lod_count(0)).map(func(i: int) -> int: return im.get_surface_lod_indices(0, i).size() / 3)])
	OS.kill(OS.get_process_id())


func _steps(a: Array) -> ImporterMesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, null, "rock", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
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
