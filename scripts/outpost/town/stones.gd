extends RefCounted
## Real stones. Every shape here is a body of its own: flat faces split off at
## slightly wrong angles, worn arrises, corners knocked away. Nothing is a box.
##
##   tm.hewn(centre, size, "stone_big_cut")     one dressed block in a TownMesh
##   Stones.courses(tm, centre, size, key, rng) a pier or wall stub, laid block by block
##   Stones.mesh(kind, i, lod)                  a loose stone about 1 m big, for MultiMeshes
##                                              (art/shaders/drystone.gdshader, key "drystone")
##
## A shape is the space inside a set of planes whose meeting edges are rounded
## (a soft minimum), sampled on a cube whose rows crowd toward the arrises.
## Shapes are made once per size and seed, then reused.

const VARIANTS := 7        # different blocks per size
## loose stones: [size, how uneven, chops, arris radius, lumps]
const KINDS := {
	"field": [Vector3(1.0, 0.62, 0.8), 0.16, 8, 0.085, 0.030],     # walling stone, roughly squared
	"flat": [Vector3(1.0, 0.30, 0.8), 0.12, 7, 0.060, 0.022],      # bed stones and pinnings
	"cope": [Vector3(0.62, 1.0, 0.95), 0.15, 8, 0.10, 0.030],      # stands on edge along the top
	"round": [Vector3(1.0, 0.78, 0.9), 0.30, 11, 0.16, 0.045],     # rolled stones lying about
}
const KIND_VARIANTS := 5

static var _shapes := {}
static var _meshes := {}
static var _lock := Mutex.new()


## [vertices, normals, uvs in metres, edge wear], three to a triangle, about the origin.
## plain: the same stone with its corners only (12 triangles), for far off and for shadows.
static func shape(size: Vector3, seed_value: int, uneven := 0.05, chops := 3, arris := 0.028, lumps := 0.010, rows := 5, plain := false) -> Array:
	var made_from := [size, seed_value, uneven, chops, arris, rows]
	var key := made_from + [plain]
	_lock.lock()
	var got: Variant = _shapes.get(key)
	_lock.unlock()
	if got:
		return got
	var r := RandomNumberGenerator.new()
	r.seed = hash(made_from)
	var h := size * 0.5
	var thin := minf(h.x, minf(h.y, h.z))
	var k := minf(arris, thin * 0.5)
	var pn := PackedVector3Array()
	var pd := PackedFloat32Array()
	for ax in 3:
		for s: float in [-1.0, 1.0]:
			var n := Vector3.ZERO
			n[ax] = s
			n[(ax + 1) % 3] = r.randfn(0.0, uneven)
			n[(ax + 2) % 3] = r.randfn(0.0, uneven)
			pn.append(n.normalized())
			pd.append(h[ax] * r.randf_range(1.0 - uneven * 0.8, 1.0))
	for c in chops:
		# knocked-off corners (three axes) and arrises (two)
		var n := Vector3(r.randf_range(0.5, 1.0) * (1 if r.randf() < 0.5 else -1), r.randf_range(0.5, 1.0) * (1 if r.randf() < 0.5 else -1), r.randf_range(0.5, 1.0) * (1 if r.randf() < 0.5 else -1))
		if r.randf() < 0.5:
			n[r.randi() % 3] *= 0.12
		n = n.normalized()
		var corner := absf(n.x) * h.x + absf(n.y) * h.y + absf(n.z) * h.z
		pn.append(n)
		pd.append(corner - r.randf_range(0.25, 1.0) * thin * (0.28 + uneven * 2.2))
	var noise := FastNoiseLite.new()
	noise.seed = r.randi() % 10000
	noise.frequency = 0.9 / maxf(thin * 2.0, 0.08)
	noise.fractal_octaves = 2
	var lines: Array = [[-1.0, 1.0], [-1.0, 0.0, 1.0], [-1.0, -0.8, 0.8, 1.0], [-1.0, -0.8, 0.0, 0.8, 1.0], [-1.0, -0.86, -0.32, 0.32, 0.86, 1.0],
		[-1.0, -0.88, -0.5, 0.0, 0.5, 0.88, 1.0]][clampi(rows, 1, 6) - 1]
	if plain:
		lines = [-1.0, 1.0]
	var m := lines.size()
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var wear := PackedFloat32Array()
	for ax in 3:
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for s: float in [-1.0, 1.0]:
			var gp := PackedVector3Array()
			var gn := PackedVector3Array()
			var gw := PackedFloat32Array()
			for i in m:
				for j in m:
					var d := Vector3.ZERO
					d[ax] = h[ax] * s
					d[a1] = h[a1] * float(lines[i])
					d[a2] = h[a2] * float(lines[j])
					var far := d.length()
					d /= far
					# where the ray leaves the stone, with the edges rounded off
					var best := 1e9
					for q in pn.size():
						var along := d.dot(pn[q])
						if along > 0.02:
							best = minf(best, pd[q] / along)
					if plain:
						gp.append(d * maxf(best * 0.99, thin * 0.3))
						gn.append(pn[ax * 2 + (1 if s > 0.0 else 0)])
						gw.append(0.0)
						continue
					var w_sum := 0.0
					var n := Vector3.ZERO
					for q in pn.size():
						var w := exp(minf((d.dot(pn[q]) * best - pd[q]) / k * 2.2, 0.0))
						w_sum += w
						n += pn[q] * w
					var p := d * maxf(best - k * 0.45 * log(w_sum), thin * 0.3)
					p += d * noise.get_noise_3dv(p) * lumps * minf(1.0, thin * 6.0)
					gp.append(p)
					gn.append(n.normalized())
					gw.append(clampf((w_sum - 1.0) * 0.8, 0.0, 1.0))
			for i in m - 1:
				for j in m - 1:
					var q0 := i * m + j
					var q1 := q0 + m
					# split along the shorter diagonal, so bevels stay clean
					var tris := [q0, q1, q1 + 1, q0, q1 + 1, q0 + 1]
					if gp[q0].distance_squared_to(gp[q1 + 1]) > gp[q1].distance_squared_to(gp[q0 + 1]):
						tris = [q0, q1, q0 + 1, q1, q1 + 1, q0 + 1]
					for t in 2:
						var a: int = tris[t * 3]
						var b: int = tris[t * 3 + 1]
						var c: int = tris[t * 3 + 2]
						var fn := (gp[b] - gp[a]).cross(gp[c] - gp[a])
						if fn.length_squared() < 1e-14:
							continue
						# away from the middle, not along the shading: on a knocked-off
						# corner the two can differ, and that left a hole
						if fn.dot(gp[a] + gp[b] + gp[c]) > 0.0:
							var sw := b
							b = c
							c = sw
						for q: int in [a, b, c]:
							v.append(gp[q])
							nn.append(gn[q])
							wear.append(gw[q])
							# u to the side, v up, as on the walls
							uv.append(Vector2(gp[q][a2], gp[q].y) if ax == 0 else (Vector2(gp[q].z, gp[q].x) if ax == 1 else Vector2(gp[q].x, gp[q].y)))
	var out := [v, nn, uv, wear]
	_lock.lock()
	_shapes[key] = out
	_lock.unlock()
	return out


## Adds one dressed block to a TownMesh, in its current frame. `key` must be a
## TownMats key with pattern P.BLOCK (the "..._cut" keys).
static func block(tm: TownMesh, c: Vector3, size: Vector3, key: String, rot_deg := Vector3.ZERO, rows := 4, uneven := 0.035, taper := 0.0) -> void:
	# sizes are rounded so that shapes are shared; what is left is a small stretch
	var sz := Vector3(maxf(snappedf(size.x, 0.12), 0.06), maxf(snappedf(size.y, 0.12), 0.06), maxf(snappedf(size.z, 0.12), 0.06))
	var w := tm.xf * c
	var id := absi(hash(Vector3i(w * 64.0)) + tm.blocks_laid * 7)
	tm.blocks_laid += 1
	var thin := minf(sz.x, minf(sz.y, sz.z))
	var sh := shape(sz, id % VARIANTS, uneven, 2 + (id / 7) % 4, clampf(thin * 0.12, 0.008, 0.05), clampf(thin * 0.05, 0.003, 0.03), rows)
	var at := Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)) * Basis.from_scale(size / sz), c)
	at = tm.xf * at
	var shift := Transform2D(0.0, Vector2(50.0 + 100.0 * (id % 61), 0.0))
	if tm.stones == null:
		_lay(tm, key, sh, at, shift, taper, sz.y)
	else:
		_lay(tm.stones, key, sh, at, shift, taper, sz.y)
		_lay(tm.plain_stones, key, shape(sz, id % VARIANTS, uneven, 2 + (id / 7) % 4, clampf(thin * 0.12, 0.008, 0.05), clampf(thin * 0.05, 0.003, 0.03), rows, true), at, shift, taper, sz.y)


static func _lay(tm: TownMesh, key: String, sh: Array, at: Transform3D, shift: Transform2D, taper: float, tall: float) -> void:
	var s := tm._surf(key)
	var pts: PackedVector3Array = sh[0]
	if taper != 0.0:      # a voussoir: wider at the top
		pts = pts.duplicate()      # the shape is shared: changed in place, every arch built pulled it further out of shape
		for i in pts.size():
			pts[i].x *= 1.0 + taper * pts[i].y / tall
	s.v.append_array(at * pts)
	s.n.append_array(Transform3D(at.basis.orthonormalized(), Vector3.ZERO) * (sh[1] as PackedVector3Array))
	s.uv.append_array(shift * (sh[2] as PackedVector2Array))


## A pier, a stub of wall, a buttress: `size` filled with courses of hewn
## blocks, joints broken from course to course. crumble > 0 leaves the top
## course ragged. The frame's origin is the middle of the foot.
static func courses(tm: TownMesh, foot: Vector3, size: Vector3, key: String, rng: RandomNumberGenerator, course := 0.5, crumble := 0.0, rows := 4, uneven := 0.035) -> void:
	var y := 0.0
	var n := 0
	while y < size.y - 0.08:
		var ch := minf(course * rng.randf_range(0.8, 1.25), size.y - y)
		if size.y - y - ch < course * 0.45:
			ch = size.y - y
		var last := y + ch > size.y - 0.01
		# long side split in blocks; on alternate courses one block goes right through
		var along := 0 if size.x >= size.z else 2
		var across := 2 - along
		var deep := 1 if size[across] < course * 1.6 or (n % 2 == 1 and size[across] < course * 2.6) else 2
		for side in deep:
			var left := size[along]
			var x := -size[along] * 0.5
			while left > 0.02:
				var l := course * rng.randf_range(1.1, 2.1)
				if left - l < course * 0.7:
					l = left
				if not (last and rng.randf() < crumble):
					var gap := 0.012
					var proud := rng.randf_range(-0.02, 0.025)
					var sz := Vector3.ZERO
					sz[along] = l - gap
					sz[across] = size[across] / deep + proud
					sz.y = ch - gap + (rng.randf_range(-0.12, 0.05) if last else 0.0)
					var at := foot
					at[along] += x + l * 0.5
					at[across] += (size[across] / deep * (side - (deep - 1) * 0.5)) + (proud * 0.5 * (1 if side else -1))
					at.y += y + sz.y * 0.5
					block(tm, at, sz, key, Vector3(rng.randfn(0, 0.5), rng.randfn(0, 0.9), rng.randfn(0, 0.5)), rows, uneven)
				x += l
				left -= l
		y += ch
		n += 1


## Stands in for TownMesh.box where a box of stone would be: a single hewn block
## when small, courses round a core when big. Same arguments.
static func solid(tm: TownMesh, c: Vector3, size: Vector3, mat: String, rot_deg := Vector3.ZERO, collide := true, crumble := 0.0, course := 0.46) -> void:
	var key := cut_key(mat)
	if maxf(size.x, size.z) <= 1.25 and size.y <= 0.8:
		block(tm, c, size, key, rot_deg)
	else:
		var w := tm.xf * c
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(Vector3i(w * 32.0))
		tm.push(Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c))
		if size.y > 0.5:
			var lower := course * 1.2 if crumble > 0.0 else 0.1
			tm.box(Vector3(0, -lower * 0.5, 0), size - Vector3(0.16, lower, 0.16), key, Vector3.ZERO, false)
		courses(tm, Vector3(0, -size.y * 0.5, 0), size, key, rng, course, crumble, 3)
		tm.pop()
	if collide:
		tm.add_shape(TownMesh.box_shape(size), Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), c), mat)


static func cut_key(mat: String) -> String:
	return "ancient_cut" if mat.begins_with("ancient") else mat + "_cut"


## Corner stones: long and short sides by turns, standing a little proud of the
## two walls they tie together. corner: foot of the corner, out: which way it
## points (signs), deep: how far a stone may reach into the wall.
static func corner(tm: TownMesh, foot: Vector3, out: Vector2, top: float, key: String, rng: RandomNumberGenerator, deep := 0.32, long := 0.58, proud := 0.035) -> void:
	var y := foot.y
	var k := rng.randi() % 2
	while y < top - 0.12:
		var ch := rng.randf_range(0.26, 0.42)
		if top - y - ch < 0.2:
			ch = top - y
		var l := long * rng.randf_range(0.8, 1.12)
		var size := Vector3(l, ch - 0.012, deep) if k % 2 == 0 else Vector3(deep, ch - 0.012, l)
		var p := proud + rng.randf_range(-0.012, 0.018)
		block(tm, Vector3(foot.x + out.x * (p - size.x * 0.5), y + ch * 0.5, foot.z + out.y * (p - size.z * 0.5)), size, key, Vector3(0, rng.randfn(0, 0.8), 0), 3)
		y += ch
		k += 1


## Loose stones for MultiMeshes. lod 0 is for walking up to, 1 for across the
## street, 2 for far away. Vertex colour red is how worn the spot is (arrises).
static func mesh(kind: String, i: int, lod: int) -> ArrayMesh:
	var key := "%s %d %d" % [kind, i % KIND_VARIANTS, lod]
	if not _meshes.has(key):
		var k: Array = KINDS[kind]
		var sh := shape(k[0], 100 + i % KIND_VARIANTS, k[1], k[2], k[3], k[4], [5, 3, 1][lod])
		var col := PackedColorArray()
		for w: float in sh[3]:
			col.append(Color(w, 0, 0))
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = sh[0]
		arr[Mesh.ARRAY_NORMAL] = sh[1]
		arr[Mesh.ARRAY_TEX_UV] = sh[2]
		arr[Mesh.ARRAY_COLOR] = col
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.index()
		var am := st.commit()
		am.surface_set_name(0, "drystone")
		_meshes[key] = am
	return _meshes[key]
