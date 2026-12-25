extends SceneTree
## Makes game meshes of what tools/wall/carve_foot.py carved, coarser ones for afar included:
##   godot --headless --path . --script res://tools/wall/pack_foot.gd -- <folder>
## Writes scripts/wall/foot/<n>.res.

const OUT := "res://scripts/wall/foot/"
const SOLID_TOP := 15.0      # what somebody could bump into or climb on; over that the plain face is solid


func _initialize() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(OUT)
	var all := 0
	for k in 14:
		var high := k >= 8
		var f := FileAccess.open(dir.path_join("high_%d.bin" % (k - 8) if high else "foot_%d.bin" % k), FileAccess.READ)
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
			if minf(u.y, minf(v.y, w.y)) > SOLID_TOP:
				continue
			var s := floori((u.x + v.x + w.x) / 72.0)
			if not strips.has(s):
				strips[s] = PackedVector3Array()
			strips[s].append_array([u, v, w])
		mesh.set_meta("solid", strips.keys().map(func(s: int) -> Array: return [s * 24.0 + 12.0, strips[s]]))
		ResourceSaver.save(mesh, OUT + ("high_%d.res" % (k - 8) if high else "%d.res" % k), ResourceSaver.FLAG_COMPRESS)
		all += t
		print(k, ": ", t, " triangles, coarser ones ", range(im.get_surface_lod_count(0)).map(func(i: int) -> int: return im.get_surface_lod_indices(0, i).size() / 3))
	print("packed ", all)
	OS.kill(OS.get_process_id())
