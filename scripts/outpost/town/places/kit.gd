extends RefCounted
## What several places share: weathered limbs, drifts of stone, ropes that hang as ropes do.
## No class_name on purpose: preload it.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")


static func on(h: Callable, x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, float(h.call(x, z)) + up, z)


## A smooth path through a few points, `n` steps to each stretch.
static func curve(pts: Array, n := 4) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		var a: Vector3 = pts[maxi(i - 1, 0)]
		var b: Vector3 = pts[i]
		var c: Vector3 = pts[i + 1]
		var d: Vector3 = pts[mini(i + 2, pts.size() - 1)]
		for k in n:
			out.append(b.cubic_interpolate(c, a, d, float(k) / n))
	out.append(pts[-1])
	return out


## A limb with twisted ridges and knots: rings that are not round, turning as they go.
## r0, r1: thickness at both ends. gnarl: how deep the furrows are, as a share of the radius.
static func limb(tm: TownMesh, pts: Array, r0: float, r1: float, mat: String, seed_value: int, sides := 12, gnarl := 0.2, twist := 2.2, flare := 0.0, jag := 1.0) -> PackedVector3Array:      # jag: how raggedly an old one has broken off at the top
	var r := J.dice(seed_value)
	var path := curve(pts, 5)
	var n := path.size()
	var ph := r.randf() * TAU
	var old := not tm.aged.is_empty() and TownMats.is_grain(mat)
	if old:      # grown, not turned: it wanders, and its furrows are deep
		gnarl = maxf(gnarl, 0.10)
		var far := minf(path[0].distance_to(path[n - 1]) * 0.006, r0 * 0.4)
		var way := Vector3(r.randfn(0, 1), r.randfn(0, 0.4), r.randfn(0, 1)) * far
		var way2 := Vector3(r.randfn(0, 1), r.randfn(0, 0.4), r.randfn(0, 1)) * far * 0.6
		for k in n:
			var t := float(k) / (n - 1)
			path[k] += way * sin(t * PI) + way2 * sin(t * TAU)
	var lobes := 3 + r.randi() % 2
	var knots := []
	for k in 2 + int(r0 * 6.0):
		knots.append([r.randf_range(0.1, 0.85), r.randf() * TAU, r.randf_range(0.18, 0.4)])
	var along := PackedFloat32Array([0.0])
	for k in range(1, n):
		along.append(along[k - 1] + path[k].distance_to(path[k - 1]))
	var total := along[n - 1]
	var ref := Vector3.RIGHT
	var rings := []
	for k in n:
		var dir := (path[mini(k + 1, n - 1)] - path[maxi(k - 1, 0)]).normalized()
		if absf(dir.dot(ref)) > 0.9:
			ref = Vector3.FORWARD
		var side := dir.cross(ref).normalized()
		var up := side.cross(dir).normalized()
		ref = up
		var t := along[k] / total
		var rad := lerpf(r0, r1, pow(t, 0.8)) * (1.0 + flare * exp(-t * 9.0))
		var ring := []
		for i in sides + 1:
			var a := TAU * (i % sides) / sides
			var f := 1.0 + gnarl * sin(a * lobes + ph + t * twist * TAU) * (0.6 + 0.4 * sin(t * 11.0 + ph)) + gnarl * 0.45 * sin(a * (lobes * 2 + 1) - t * twist * 5.0 + ph * 2.0)
			if flare > 0.0:
				f += 0.5 * flare * exp(-t * 12.0) * sin(a * 5.0 + ph)
			for q: Array in knots:
				var d := absf(wrapf(a - float(q[1]), -PI, PI))
				f += float(q[2]) * exp(-pow((t - float(q[0])) * total / (rad * 1.1), 2.0) - d * d * 2.4)
			ring.append(path[k] + (side * cos(a) + up * sin(a)) * rad * f)
		rings.append(ring)
	if old:      # weathered off at the top: some of it stands, some of it is long gone
		var dir := (path[n - 1] - path[n - 2]).normalized()
		var lean := r.randf() * TAU
		for i in sides + 1:
			var a := TAU * (i % sides) / sides
			rings[n - 1][i] += dir * r1 * jag * (0.7 * sin(a + lean) + 0.35 * sin(a * 3.0 + lean * 2.0) + (0.5 if i % sides % 3 == 0 else -0.1))
			rings[n - 1][i] = (rings[n - 1][i] as Vector3).lerp(path[n - 1], 0.12)
	var g := TownMesh.SOLID_WOOD if TownMats.is_grain(mat) else 0.0
	if old:
		g += 64.0 * (r.randi() % 40)
	var nrm := []
	for k in n:
		var row := []
		for i in sides + 1:
			var du: Vector3 = rings[k][(i + 1) % sides] - rings[k][(i + sides - 1) % sides]
			var dv: Vector3 = rings[mini(k + 1, n - 1)][i] - rings[maxi(k - 1, 0)][i]
			row.append(dv.cross(du).normalized())      # outward: TownMesh turns every face to look the way its normals do
		nrm.append(row)
	var around := TAU * (r0 + r1) * 0.5
	for k in n - 1:
		for i in sides:
			var v0 := around * i / sides
			var v1 := around * (i + 1) / sides
			var sw := g + float(seed_value % 13) * 1.7
			var uv := [Vector2(sw + along[k], v0), Vector2(sw + along[k], v1), Vector2(sw + along[k + 1], v1), Vector2(sw + along[k + 1], v0)] if g > 0.0 \
				else [Vector2(v0, along[k]), Vector2(v1, along[k]), Vector2(v1, along[k + 1]), Vector2(v0, along[k + 1])]
			tm.quad(rings[k][i], rings[k][i + 1], rings[k + 1][i + 1], rings[k + 1][i], mat, uv, [nrm[k][i], nrm[k][i + 1], nrm[k + 1][i + 1], nrm[k + 1][i]])
	var tip := path[n - 1] + (path[n - 1] - path[n - 2]).normalized() * r1 * (1.6 if not old else -0.5 if jag == 1.0 else 0.12)
	var butt := (path[0] - path[1]).normalized()
	for i in sides:
		var out: Vector3 = nrm[n - 1][i] + nrm[n - 1][i + 1]
		if jag != 1.0 and old:      # its end grain
			var end := (path[n - 1] - path[n - 2]).normalized()
			var e1 := end.cross(ref).normalized()
			var e2 := e1.cross(end)
			var page := Vector2(16.0 * (1 + absi(seed_value) % 60), 0.0)
			var uv := [rings[n - 1][i], rings[n - 1][i + 1], tip].map(func(p: Vector3) -> Vector2: return page + Vector2((p - path[n - 1]).dot(e1), (p - path[n - 1]).dot(e2)))
			tm.tri(rings[n - 1][i], rings[n - 1][i + 1], tip, "log_end", uv, [end, end, end])
		else:
			tm.tri(rings[n - 1][i], rings[n - 1][i + 1], tip, mat, [], [out, out, out])      # a splintered tip
		if r0 > 0.03:
			tm.tri(rings[0][i], rings[0][i + 1], path[0], mat, [], [butt, butt, butt])      # and a foot one can't look into
	return path


## A felled trunk from a (its butt) to b, sawn off at both ends: a little bent, never quite round, stubs where the
## branches were. mat: "bark_felled", or a wood for one that is peeled.
static func trunk(tm: TownMesh, a: Vector3, b: Vector3, r0: float, r1: float, mat: String, seed_value: int) -> void:
	const SIDES := 14
	const N := 8
	var r := J.dice(seed_value)
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(dir)
	var long := a.distance_to(b)
	var bend := (side * r.randfn(0, 1.0) + up * r.randfn(0, 0.4)) * minf(r0 * 0.16, 0.04)
	var ph := r.randf() * TAU
	var grain := TownMats.is_grain(mat)
	var shift := r.randf() * 30.0 + (TownMesh.SOLID_WOOD if grain else 0.0)
	var rings := []
	var nrm := []
	for k in N + 1:
		var t := float(k) / N
		var mid := a.lerp(b, t) + bend * sin(t * PI)
		var ring := []
		var out := []
		for i in SIDES + 1:
			var g := TAU * (i % SIDES) / SIDES
			var f := 1.0 + 0.035 * sin(g * 2.0 + ph + t * 1.5) + 0.02 * sin(g * 3.0 - ph + t * 4.0) + 0.02 * sin(t * 9.0 + ph + g)
			var q := side * cos(g) + up * sin(g)
			ring.append(mid + q * lerpf(r0, r1, t) * f)
			out.append(q)
		rings.append(ring)
		nrm.append(out)
	for k in N:
		for i in SIDES:
			var v0 := TAU * r0 * i / SIDES
			var v1 := TAU * r0 * (i + 1) / SIDES
			var u0 := shift + long * k / N
			var u1 := shift + long * (k + 1) / N
			var uv := [Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1), Vector2(u1, v0)] if grain else [Vector2(v0, u0), Vector2(v1, u0), Vector2(v1, u1), Vector2(v0, u1)]
			tm.quad(rings[k][i], rings[k][i + 1], rings[k + 1][i + 1], rings[k + 1][i], mat, uv, [nrm[k][i], nrm[k][i + 1], nrm[k + 1][i + 1], nrm[k + 1][i]])
	for end: int in [0, N]:      # the sawn faces, their rings round a heart that is never in the middle
		var out := -dir if end == 0 else dir
		var rad := r0 if end == 0 else r1
		var mid := a.lerp(b, float(end) / N)
		var heart := Vector2(r.randfn(0, 0.12), r.randfn(0, 0.12)) * rad
		var page := Vector2(16.0 * (1 + r.randi() % 60), 0.0)
		var flat := func(p: Vector3) -> Vector2: return page + Vector2((p - mid).dot(side), (p - mid).dot(up)) - heart
		for i in SIDES:
			var p: Vector3 = rings[end][i]
			var q: Vector3 = rings[end][i + 1]
			tm.tri(p, q, mid, "log_end", [flat.call(p), flat.call(q), flat.call(mid)], [out, out, out])
	for k in r.randi_range(1, 4):      # stubs
		var t := r.randf_range(0.25, 0.92)
		var g := r.randf() * TAU
		var q := (side * cos(g) + up * sin(g)).lerp(dir, 0.35).normalized()
		var rad := lerpf(r0, r1, t)
		var on := a.lerp(b, t) + bend * sin(t * PI) + q * rad * 0.7
		var thick := rad * r.randf_range(0.16, 0.3)
		tm.tube([on, on + q * rad * r.randf_range(0.4, 0.6)], [thick * 1.3, thick], mat, 7)


## A rope from a to b that hangs through by `sag`.
static func rope(tm: TownMesh, a: Vector3, b: Vector3, sag: float, thick := 0.012, mat := "rope", n := 8) -> PackedVector3Array:
	var pts := []
	for k in n + 1:
		var t := float(k) / n
		pts.append(a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0))
	var rad := []
	rad.resize(n + 1)
	rad.fill(thick)
	tm.tube(pts, rad, mat, 5)
	return PackedVector3Array(pts)


## Field stones lying as they rolled: big ones first, small ones gathered round them, all of them sunk in.
static func rubble(tm: TownMesh, h: Callable, at: Vector2, spread: float, n: int, big: float, seed_value: int, key := "boulder") -> void:
	var r := J.dice(seed_value)
	for k in n:
		var s := big * (1.0 if k == 0 else r.randf_range(0.2, 0.62))
		var p := at + Vector2.from_angle(r.randf() * TAU) * (0.0 if k == 0 else big * 0.55 + absf(r.randfn(0, spread * 0.5)))
		var at_ := on(h, p.x, p.y, s * 0.16)
		var low := at_.y      # on a slope it sits in the ground on the upper side, not over it on the lower
		for d: Vector2 in [Vector2(0.4, 0), Vector2(-0.4, 0), Vector2(0, 0.4), Vector2(0, -0.4)]:
			low = minf(low, on(h, p.x + d.x * s, p.y + d.y * s, s * 0.24).y)
		at_.y = maxf(low, at_.y - s * 0.3)
		Stones.block(tm, at_, Vector3(s, s * r.randf_range(0.5, 0.75), s * r.randf_range(0.65, 0.95)), key,
			Vector3(r.randf_range(-14, 14), r.randf() * 360.0, r.randf_range(-14, 14)), 4, 0.12)


## A wide stair of worn stones up a slope, from -> to, each step one to three stones, with no two alike.
static func steps(tm: TownMesh, h: Callable, from: Vector2, to: Vector2, wide: float, seed_value: int, key := "ancient_cut") -> void:
	var r := J.dice(seed_value)
	var long := from.distance_to(to)
	var n := maxi(2, roundi(long / 0.5))
	var way := (to - from).normalized()
	var turn := rad_to_deg(atan2(way.x, way.y))
	for k in n:
		var c := from.lerp(to, (k + 0.5) / n) + way.orthogonal() * 0.12 * sin(k * 0.9 + seed_value)
		var w := wide * r.randf_range(0.85, 1.1)
		var parts := 1 if r.randf() < 0.3 else (2 if r.randf() < 0.7 else 3)
		var x := -w * 0.5
		for q in parts:
			var l := w / parts * r.randf_range(0.8, 1.15) if q < parts - 1 else w * 0.5 - x
			if l < 0.25:
				break
			var p := c + way.orthogonal() * (x + l * 0.5)
			Stones.block(tm, on(h, p.x, p.y, -0.055 + r.randf_range(-0.015, 0.015)), Vector3(l - 0.03, 0.24, 0.5 + r.randf_range(-0.06, 0.08)), key,
				Vector3(r.randfn(0, 1.4), turn + r.randfn(0, 3.0), r.randfn(0, 1.4)), 5, 0.09)
			x += l


## Stones.block() that also hands back the stone's skin: its triangles in the current frame. No hewn block has
## the flat, square faces of the size asked for, so whatever is cut in or strapped to one goes by touch().
static func block_skin(tm: TownMesh, c: Vector3, size: Vector3, key: String, rot_deg: Vector3, rows: int, uneven: float) -> PackedVector3Array:
	var to: TownMesh = tm if tm.stones == null else tm.stones
	var from := (to._surf(key).v as PackedVector3Array).size()
	Stones.block(tm, c, size, key, rot_deg, rows, uneven)
	return tm.xf.affine_inverse() * (to._surf(key).v as PackedVector3Array).slice(from)


## Where a line from `from` along `way` first meets a skin: the point, or null where it goes past.
static func touch(skin: PackedVector3Array, from: Vector3, way: Vector3) -> Variant:
	var best: Variant = null
	var near := INF
	for i in range(0, skin.size(), 3):
		var hit: Variant = Geometry3D.ray_intersects_triangle(from, way, skin[i], skin[i + 1], skin[i + 2])
		if hit != null and from.distance_squared_to(hit) < near:
			near = from.distance_squared_to(hit)
			best = hit
	return best
