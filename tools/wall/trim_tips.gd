extends SceneTree
## Takes the loose fallen blocks that carve_foot.py laid along the Wall's foot out of the two outermost pieces where they
## lie past the brink (ReachShape.edge): the land is gone there and they hung in the air. Run after pack_foot.gd:
##   godot --headless --path . --script res://tools/wall/trim_tips.gd

const DIR := "res://scripts/wall/wings/"
const Pack := preload("res://tools/wall/pack_foot.gd")


func _initialize() -> void:
	for k in [0, 19]:
		var m: ArrayMesh = load(DIR + "%d.res" % k)
		var a := m.surface_get_arrays(0)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var group := _groups(pos, idx)
		var box := {}
		for i in idx:
			box[group[i]] = (box[group[i]] as AABB).expand(pos[i]) if box.has(group[i]) else AABB(pos[i], Vector3.ZERO)
		var gone := {}
		for g: int in box:
			var b: AABB = box[g]
			var c := b.get_center()
			# the Wall itself is one great piece; a block is no longer than a few metres
			if c.y < 20.0 and b.size.length() < 16.0 and c.z - 300.0 + b.size.z * 0.3 > minf(ReachShape.edge(c.x - 1.5), ReachShape.edge(c.x + 1.5)):
				gone[g] = b
		var new := {}
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var col := PackedColorArray()
		var out := PackedInt32Array()
		for i in idx:
			if gone.has(group[i]):
				continue
			if not new.has(i):
				new[i] = v.size()
				v.append(pos[i])
				n.append(a[Mesh.ARRAY_NORMAL][i])
				col.append(a[Mesh.ARRAY_COLOR][i])
			out.append(new[i])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_INDEX] = out
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, null, "foot", Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		im.generate_lods(60.0, 25.0, [])
		var mesh := im.get_mesh()
		var solid: Array = []
		for s: Array in m.get_meta("solid"):
			var from: PackedVector3Array = s[1]
			var kept := PackedVector3Array()
			for t in range(0, from.size(), 3):
				var mid := (from[t] + from[t + 1] + from[t + 2]) / 3.0
				if not gone.values().any(func(b: AABB) -> bool: return b.grow(0.05).has_point(mid)):
					kept.append_array([from[t], from[t + 1], from[t + 2]])
			if not kept.is_empty():
				solid.append([s[0], kept])
		mesh.set_meta("solid", solid)
		var packer := Pack.new()
		mesh.set_meta("shade", packer._shade(im, v, n, out.size() / 3))
		print("%d.res: %d blocks past the brink taken out of %d loose ones, %d of %d triangles kept, saved %d" % [k, gone.size(), box.size() - 1, out.size() / 3, idx.size() / 3,
			ResourceSaver.save(mesh, DIR + "%d.res" % k, ResourceSaver.FLAG_COMPRESS)])
		for b: AABB in gone.values():
			print("   ", b.get_center(), " ", b.size)
	OS.kill(OS.get_process_id())


## Which connected piece each corner belongs to (corners in one place count as one).
static func _groups(pos: PackedVector3Array, idx: PackedInt32Array) -> PackedInt32Array:
	var up := PackedInt32Array()
	up.resize(pos.size())
	var first := {}
	for i in pos.size():
		var at := Vector3i((pos[i] * 100.0).round())
		if not first.has(at):
			first[at] = i
		up[i] = first[at]
	for t in range(0, idx.size(), 3):
		var r := _top(up, idx[t])
		up[_top(up, idx[t + 1])] = r
		up[_top(up, idx[t + 2])] = r
	for i in pos.size():
		up[i] = _top(up, i)
	return up


static func _top(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		i = up[i]
	return i
