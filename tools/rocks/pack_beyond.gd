extends SceneTree
## Packs the stones tools/rocks/carve.py carved for the land beyond into one file BeyondRocks reads:
##   godot --headless --path . --script res://tools/rocks/pack_beyond.gd -- /tmp/rocks/beyond
## Meta "stones": for each stone the sizes it comes in, coarse to fine, each [corners, normals, how deep in a crack, triangles].

const OUT := "res://scripts/beyond/rocks_beyond.res"
const LOOSE := [80, 320, 1280, 2600]      # the triangles of _stone's detail 1, 2, 3 and 4
const REACH := Vector3(0.90, 0.90, 0.90)      # a loose stone fills this box, as the spheres cut by planes did before
const FLAG_TOP := 0.72


func _initialize() -> void:
	await process_frame
	var dir := OS.get_cmdline_user_args()[0]
	var stones := []
	for k in 22:
		var f := FileAccess.open(dir.path_join("rock_%d.bin" % k), FileAccess.READ)
		var n := f.get_32()
		var t := f.get_32()
		var v := f.get_buffer(n * 12).to_vector3_array()
		var nm := f.get_buffer(n * 12).to_vector3_array()
		var c := f.get_buffer(n * 16).to_color_array()
		var idx := f.get_buffer(t * 12).to_int32_array()
		var box := AABB(v[0], Vector3.ZERO)
		for p in v:
			box = box.expand(p)
		var s := Vector3.ONE
		var off := Vector3.ZERO
		if k < 15:
			s = REACH * 2.0 / box.size
			off = -box.get_center() * s
			if k >= 10:      # flags: flat on top, lower than they are thick below
				s.y = (FLAG_TOP + 0.95) / box.size.y
				off.y = FLAG_TOP - box.end.y * s.y
		elif k < 19:      # ledges: their feet a little over half a metre down
			s = Vector3.ONE * 0.95
			off = Vector3(-box.get_center().x, -0.72 - box.position.y, -box.get_center().z) * 0.95
		else:
			s = Vector3.ONE * 5.0
		for i in n:
			v[i] = v[i] * s + off
			nm[i] = (nm[i] / s).normalized()
		var sizes := []
		for want: int in (LOOSE if k < 15 else [1500] if k < 19 else [5200]):
			sizes.append(_coarse(v, nm, c, idx, want))
		stones.append(sizes)
		print(k, " ", sizes.map(func(a: Array) -> int: return a[3].size() / 3), " ", s)
	var out := Resource.new()
	out.set_meta("stones", stones)
	ResourceSaver.save(out, OUT, ResourceSaver.FLAG_COMPRESS)
	OS.kill(OS.get_process_id())


func _coarse(v: PackedVector3Array, nm: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array, want: int) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nm
	a[Mesh.ARRAY_INDEX] = idx
	var st := SurfaceTool.new()
	st.create_from_arrays(a)
	var few := st.generate_lod(1.0, want * 3)
	var new := {}
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var od := PackedFloat32Array()
	var oi := PackedInt32Array()
	for i in few:
		if not new.has(i):
			new[i] = ov.size()
			ov.append(v[i])
			on.append(nm[i])
			od.append(clampf((1.0 - c[i].r) / 0.6, 0.0, 1.0))      # rock_prop_pbr darkens by 0.6 of it
		oi.append(new[i])
	if want <= 320:      # with so few corners the fine stone's normals point anywhere
		var sum := PackedVector3Array()
		sum.resize(ov.size())
		for i in range(0, oi.size(), 3):
			var cr := (ov[oi[i + 2]] - ov[oi[i]]).cross(ov[oi[i + 1]] - ov[oi[i]])
			cr *= cr.length()
			for e in 3:
				sum[oi[i + e]] += cr
		for i in on.size():
			on[i] = (sum[i].normalized() * 0.8 + on[i] * 0.2).normalized()
	return [ov, on, od, oi]
