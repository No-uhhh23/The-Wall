extends SceneTree
## Bakes the land to both sides of the town from ReachShape and ReachPlaces (about 1 min, both sides at once):
##   for s in west east; do godot --headless --path . --script res://tools/reach/bake_reach.gd -- $s & done; wait
## Writes scripts/outpost/reach/land/: <side>_land.res (heights), <side>_paint.res, <side>_lane.res (the ground shader's maps, 1 m),
## <side>_<k>.res (one piece's ground, its rock face as meta "rock").

var side := -1.0
var hgt := PackedFloat32Array()
const S := preload("res://scripts/outpost/reach/reach_shape.gd")


func _initialize() -> void:
	var name := OS.get_cmdline_user_args()[0]
	side = 1.0 if name == "east" else -1.0
	DirAccess.make_dir_recursive_absolute(S.LAND)
	ReachShape.pads()
	ReachShape._noise()
	hgt.resize(S.NX * S.NZ)
	var bytes := PackedByteArray()
	bytes.resize(S.NX * S.NZ * 2)
	for j in S.NZ:
		var z := S.BACK + j * S.STEP
		for i in S.NX:
			var x := side * (S.FROM + i * S.STEP)
			var h := ReachShape.height(x, minf(z, ReachShape.edge(x) + 3.0))
			hgt[j * S.NX + i] = h
			bytes.encode_u16((j * S.NX + i) * 2, clampi(roundi((h + 8.0) * 1000.0), 0, 65535))
	var land := Resource.new()
	land.set_meta("heights", bytes)
	ResourceSaver.save(land, S.LAND + name + "_land.res", ResourceSaver.FLAG_COMPRESS)
	_paint(name)
	for k in S.PIECES:
		var ground := _ground(k)
		ground.set_meta("rock", _rock(k))
		ResourceSaver.save(ground, S.LAND + "%s_%d.res" % [name, k], ResourceSaver.FLAG_COMPRESS)
	print("reach ", name, " done")
	OS.kill(OS.get_process_id())


func _paint(name: String) -> void:
	var w := int(S.TO - S.FROM) + 1
	var d := int(S.FRONT - S.BACK) + 1
	var paint := PackedByteArray()
	paint.resize(w * d * 4)
	var off := PackedByteArray()
	off.resize(w * d * 2)
	var stamp := func(p: Vector2, half: float, how: float) -> void:
		var r := half + 1.4
		for j in range(maxi(int(p.y - r - S.BACK), 0), mini(int(p.y + r - S.BACK) + 2, d)):
			for i in range(maxi(int(absf(p.x) - r - S.FROM), 0), mini(int(absf(p.x) + r - S.FROM) + 2, w)):
				var away := Vector2(S.FROM + i, S.BACK + j).distance_to(Vector2(absf(p.x), p.y))
				var v := int(255.0 * how * (1.0 - smoothstep(half - 0.5, r, away)))
				var k := (j * w + i) * 4
				paint[k] = maxi(paint[k], v)
	for i in w:
		var x := side * (S.FROM + i)
		var worn := 0.86 + 0.14 * sin(x * 0.05)
		stamp.call(Vector2(x, ReachShape.road(x)), 1.9, worn * smoothstep(2128.0, 2112.0, absf(x)))
		if absf(x) < S.FORK_END:
			stamp.call(Vector2(x, ReachShape.wood_path(x)), 1.2, 0.85)
		var mid := ReachShape.road(x)
		var slope := ReachShape.road(x + 1.0) - ReachShape.road(x - 1.0)
		for j in range(maxi(int(mid - S.BACK) - 6, 0), mini(int(mid - S.BACK) + 7, d)):
			var away := (S.BACK + j - mid) / sqrt(1.0 + slope * slope * 0.25)
			off[(j * w + i) * 2] = clampi(roundi((0.5 + away / 8.0) * 255.0), 0, 255)
			off[(j * w + i) * 2 + 1] = 255 if absf(away) < 4.5 else 0
	for v: Array in ReachPlaces.WAYS:
		if ReachPlaces.at(v[0]).x * side < 0.0:
			continue
		var pts := ReachPlaces.way(v)
		for p in pts:
			stamp.call(p, v[2], 0.85)
		stamp.call(pts[pts.size() - 1], v[2] + 0.8, 0.8)
		if float(v[2]) > 1.5:      # carts go there
			for q in pts.size() - 1:
				var along := (pts[q + 1] - pts[q]).normalized()
				for j in range(int(pts[q].y - S.BACK) - 4, int(pts[q].y - S.BACK) + 6):
					for i in range(int(absf(pts[q].x) - S.FROM) - 4, int(absf(pts[q].x) - S.FROM) + 6):
						var rel := Vector2(side * (S.FROM + i), S.BACK + j) - pts[q]
						if absf(rel.dot(along)) < 1.0 and absf(rel.cross(along)) < 3.6 and i >= 0 and i < w and j >= 0 and j < d:
							off[(j * w + i) * 2] = clampi(roundi((0.5 + rel.cross(along) / 8.0) * 255.0), 0, 255)
							off[(j * w + i) * 2 + 1] = 255
	for n: String in ["lychgate", "last_bell", "harbour_gate", "beacon", "shipyard"]:
		var c := ReachPlaces.at(n)
		if c.x * side > 0.0:
			for q in 22 if n == "shipyard" else 5:
				stamp.call(c + Vector2.from_angle(q * (2.39996 if n == "shipyard" else 1.3)) * (5.2 * sqrt(q + 0.5) if n == "shipyard" else 2.4), 3.4 + 2.0 * (q % 3) if n == "shipyard" else 1.8, 0.62)
	for i in ReachFolk.POSTS.size():      # and wherever somebody stands all day
		var o := ReachFolk.spot(i).origin
		if o.x * side > 0.0:
			stamp.call(Vector2(o.x, o.z), 1.5 + 0.5 * (i % 3), 0.72)
			for q in 4:
				stamp.call(Vector2(o.x, o.z) + Vector2.from_angle(q * 1.9 + i) * (2.2 + 0.7 * (q % 2)), 0.7, 0.55)
	for i in ReachFolk.WALKS.size():
		if ReachFolk.WALKS[i][0] != "" and ReachPlaces.at(ReachFolk.WALKS[i][0]).x * side > 0.0:
			for p in ReachFolk.walk(i):
				stamp.call(p, 0.6, 0.7)
	ResourceSaver.save(Image.create_from_data(w, d, false, Image.FORMAT_RGBA8, paint), S.LAND + name + "_paint.res", ResourceSaver.FLAG_COMPRESS)
	ResourceSaver.save(Image.create_from_data(w, d, false, Image.FORMAT_RG8, off), S.LAND + name + "_lane.res", ResourceSaver.FLAG_COMPRESS)


func _at(ax: float, z: float) -> float:
	var fx := clampf((ax - S.FROM) / S.STEP, 0.0, S.NX - 1.001)
	var fz := clampf((z - S.BACK) / S.STEP, 0.0, S.NZ - 1.001)
	var i := int(fx)
	var k := int(fz) * S.NX + i
	return lerpf(lerpf(hgt[k], hgt[k + 1], fx - i), lerpf(hgt[k + S.NX], hgt[k + S.NX + 1], fx - i), fz - int(fz))


## The turf of piece k: rows run from under the Wall to the brink and roll over it.
func _ground(k: int) -> ArrayMesh:
	var nx := 62
	var a0 := S.FROM + k * S.PIECE
	var nz := clampi(int((ReachShape.edge(side * (a0 + S.PIECE * 0.5)) - S.BACK) / 2.2), 12, 160)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in nz + 2:
		for i in nx + 1:
			var ax := a0 + S.PIECE * i / nx
			var e := ReachShape.edge(side * ax)
			var z := lerpf(S.BACK, e, minf(float(j) / nz, 1.0))
			var h := _at(ax, z)
			if j == nz:
				z += 0.45
				h -= 0.18
			elif j > nz:
				z += 0.8
				h -= 1.7
			v.append(Vector3(side * ax, h, z))
			n.append(Vector3(side * (_at(ax - 2.0, z) - _at(ax + 2.0, z)), 4.0, _at(ax, z - 2.0) - _at(ax, z + 2.0) if j < nz else 3.0).normalized())
			uv.append(Vector2(ax, z))
	return _mesh(v, n, uv, nx, nz + 1, 40.0)


## The rock under the brink, down to where the vista's mountain takes over.
func _rock(k: int) -> ArrayMesh:
	var a0 := S.FROM + k * S.PIECE
	var long := S.PIECE + (90.0 if k == S.PIECES - 1 else 0.0)
	var nx := int(long / 2.6)
	var nz := 90
	var big := FastNoiseLite.new()
	big.seed = 5
	big.frequency = 1.0 / 90.0
	big.fractal_octaves = 4
	var cell := FastNoiseLite.new()
	cell.seed = 9
	cell.noise_type = FastNoiseLite.TYPE_CELLULAR
	cell.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	cell.frequency = 1.0 / 26.0
	var small := cell.duplicate() as FastNoiseLite
	small.frequency = 1.0 / 8.5
	var point := func(ax: float, t: float) -> Vector3:
		var x := side * ax
		var down := 345.0 * pow(t, 1.35)
		var e := ReachShape.rim(x)
		var s := (ReachShape.rim(x + 2.0) - ReachShape.rim(x - 2.0)) / 4.0
		var out := Vector2(-s, 1.0).normalized()
		var y := -down
		var o := -1.6 + down * 0.16 + big.get_noise_3d(x, y * 0.6, 0.0) * 34.0 * smoothstep(3.0, 70.0, down)
		o += (cell.get_noise_3d(x + y * 0.15, y * 0.42, 5.0) * 6.0 * smoothstep(2.0, 24.0, down) + small.get_noise_3d(x, y * 0.6, 5.0) * 1.9) * smoothstep(0.4, 6.0, down)
		# beds, tilted: ledges that come and go
		var bed := (y + x * 0.11 + big.get_noise_2d(x, 40.0) * 20.0) / 11.0
		o += (1.0 - smoothstep(0.0, 0.55, bed - floorf(bed))) * 2.2 * smoothstep(3.0, 14.0, down)
		return Vector3(x + out.x * o, _at(minf(ax, S.TO), e - 2.0) - 0.9 - down, e + out.y * o)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	for j in nz + 1:
		for i in nx + 1:
			v.append(point.call(a0 + long * i / nx, float(j) / nz))
			uv.append(Vector2(v[-1].x, v[-1].y))
	var n := PackedVector3Array()
	n.resize(v.size())
	for j in nz + 1:
		for i in nx + 1:      # (over the piece's own edge too, so that no seam shows)
			var ax := a0 + long * i / nx
			var t := float(j) / nz
			var u: Vector3 = point.call(ax + 1.3, t) - point.call(ax - 1.3, t)
			var w: Vector3 = point.call(ax, minf(t + 0.006, 1.0)) - point.call(ax, maxf(t - 0.006, 0.0))
			n[j * (nx + 1) + i] = (w.cross(u) * side).normalized()
	return _mesh(v, n, uv, nx, nz, 60.0)


func _mesh(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, nx: int, nz: int, angle: float) -> ArrayMesh:
	var idx := PackedInt32Array()
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var q := [a, a + 1, a + nx + 2, a, a + nx + 2, a + nx + 1]
			if side < 0.0:
				q.reverse()
			idx.append_array(q)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var col := PackedColorArray()
	col.resize(v.size())
	col.fill(Color.WHITE)
	arr[Mesh.ARRAY_COLOR] = col
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(angle, 25.0, [])
	var lods := {}
	for i in im.get_surface_lod_count(0):
		lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	return m
