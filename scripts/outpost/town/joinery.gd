@tool
extends RefCounted
## Shapes for things made by hand: hewn beams and boards with worn edges,
## turned legs, sawn slabs, stuffed cushions and hanging cloth. TownFurniture
## and the insides of TownBuilding are made of these.
##
## A finished piece is drawn once (stamp) and then laid down again wherever it
## is wanted, which costs a fraction of drawing it: a town has some 200 chairs.

const SOLID := TownMesh.SOLID_WOOD
const OldWood := preload("res://scripts/outpost/town/old_wood.gd")

static var _pieces := {}      # key -> {material: {v, n, uv}}
static var _lock := Mutex.new()   # a castle may be drawn on a worker


## Draws a piece once per `key` with `draw` (a function taking a TownMesh, in
## its own frame) and lays it into tm at `at`. `turn` picks which part of the
## tree this one was cut from, so twins do not share their grain.
static func stamp(tm: TownMesh, key: String, at: Transform3D, turn: int, draw: Callable) -> void:
	_lock.lock()
	if not _pieces.has(key):
		var bench := TownMesh.new()
		draw.call(bench)
		_pieces[key] = bench._surfaces
	var piece: Dictionary = _pieces[key]
	_lock.unlock()
	var x := tm.xf * at
	var nx := Transform3D(x.basis.orthonormalized(), Vector3.ZERO)
	var shift := Transform2D(0.0, Vector2((turn % 23) * 2.0, ((turn / 23) % 11) * 0.45))
	for mat: String in piece:
		var from: Dictionary = piece[mat]
		var to := tm._surf(mat)
		to.v.append_array(x * (from.v as PackedVector3Array))
		to.n.append_array(nx * (from.n as PackedVector3Array))
		if TownMats.is_grain(mat):
			to.uv.append_array(shift * (from.uv as PackedVector2Array))
		else:
			to.uv.append_array(from.uv)
		if from.has("c"):
			if not to.has("c"):
				to.c = PackedColorArray()
			to.c.append_array(from.c)


## A number of its own for whatever stands at p (building space).
static func seed_at(tm: TownMesh, p: Vector3) -> int:
	return absi(hash(Vector3i((tm.xf * p) * 50.0)))


static func dice(n: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = n
	return r


## One piece of wood from a to b, wide x thick, its edges worn round and no
## face quite true. up: the way its broad face looks.
## Options: arris (how much of the edge is gone), rough (wander, metres),
## taper (size at b compared with a), parts (lengths it is made of),
## bow (Vector3: how far its middle is off the straight line).
static func beam(tm: TownMesh, a: Vector3, b: Vector3, wide: float, thick: float, mat: String, seed_value: int, o := {}) -> Array:
	var length := a.distance_to(b)
	var parts: int = o.get("parts", clampi(roundi(length / 0.55), 1, 7))
	var bow: Vector3 = o.get("bow", Vector3.ZERO)
	if bow != Vector3.ZERO:
		parts = maxi(parts, 6)
	var pts := PackedVector3Array()
	for k in parts + 1:
		var t := float(k) / parts
		pts.append(a.lerp(b, t) + bow * (4.0 * t * (1.0 - t)))
	return sweep(tm, pts, wide, thick, mat, seed_value, o)


## beam() along any path. Returns its rings (8 corners each), so that whatever is
## tied round it can follow the wood (girdle, wind, collar, skin).
static func sweep(tm: TownMesh, pts: PackedVector3Array, wide: float, thick: float, mat: String, seed_value: int, o := {}) -> Array:
	if not tm.aged.is_empty() and TownMats.is_grain(mat):
		return OldWood.sweep(tm, pts, wide, thick, mat, seed_value, o)
	var r := dice(seed_value)
	var rings := []
	var small := minf(wide, thick)
	var arris: float = o.get("arris", clampf(small * 0.16, 0.003, 0.022))
	var rough: float = o.get("rough", clampf(small * 0.05, 0.0008, 0.007))
	var taper: float = o.get("taper", 1.0)
	var up: Vector3 = o.get("up", Vector3.UP)
	var u0 := (SOLID if TownMats.is_grain(mat) else 0.0) + float(seed_value % 17) * 1.7
	var v0 := float(seed_value % 29) * 0.31
	var last: Array = []
	var last_n: Array = []
	var along := 0.0
	var count := pts.size()
	for k in count:
		var dir := (pts[mini(k + 1, count - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var side := dir.cross(up)
		if side.length_squared() < 0.001:
			side = dir.cross(Vector3.BACK if absf(dir.z) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(dir).normalized()
		var t := float(k) / (count - 1)
		var s := lerpf(1.0, taper, t)
		var hw := wide * 0.5 * s
		var ht := thick * 0.5 * s
		var ring := []
		for q: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
			# every corner wears by itself, most where hands and feet reach it
			var c := arris * r.randf_range(0.6, 1.5) * s
			var px := q.x * (hw + r.randf_range(-rough, rough))
			var py := q.y * (ht + r.randf_range(-rough, rough))
			var flat := pts[k] + side * (px - q.x * c) + top * py
			var edge := pts[k] + side * px + top * (py - q.y * c)
			if q.x * q.y > 0.0:
				ring.append_array([flat, edge])
			else:
				ring.append_array([edge, flat])
		var nrm := [top, side, side, -top, -top, -side, -side, top]
		if k > 0:
			along += pts[k].distance_to(pts[k - 1])
			var u1 := u0 + along - pts[k].distance_to(pts[k - 1])
			var u2 := u0 + along
			var v := v0
			for i in 8:
				var j := (i + 1) % 8
				var span: float = (ring[i] as Vector3).distance_to(ring[j])
				tm.quad(last[i], last[j], ring[j], ring[i], mat, [Vector2(u1, v), Vector2(u1, v + span), Vector2(u2, v + span), Vector2(u2, v)], [last_n[i], last_n[j], nrm[j], nrm[i]])
				v += span
		if k == 0 or k == count - 1:
			_end_grain(tm, ring, dir if k > 0 else -dir, mat, side, top, pts[k], v0)
		rings.append(ring)
		last = ring
		last_n = nrm
	return rings


# ---------------------------------------------------------------- round a post

## The 8 corners of an upright beam at height y (rings: what beam() returned).
static func girdle(rings: Array, y: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in 8:
		var k := 1
		while k < rings.size() - 1 and (rings[k][i] as Vector3).y < y:
			k += 1
		var a: Vector3 = rings[k - 1][i]
		var b: Vector3 = rings[k][i]
		out.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
	return out


static func _middle(sec: PackedVector3Array) -> Vector3:
	var c := Vector3.ZERO
	for p in sec:
		c += p / sec.size()
	return c


## Which way corner i of a girdle looks, as long as it takes to stand 1 off both faces.
static func _corner(sec: PackedVector3Array, i: int) -> Vector3:
	var p := sec[i]
	var n0 := (p - sec[(i + 7) % 8]).cross(Vector3.UP).normalized()
	var n1 := (sec[(i + 1) % 8] - p).cross(Vector3.UP).normalized()
	var n := (n0 + n1).normalized()
	n /= maxf(n.dot(n0), 0.6)
	return n if n.dot(p - _middle(sec)) > 0.0 else -n


## Where the wood's face is at height y, looking out along `way` from its heart.
static func skin(rings: Array, y: float, way: Vector3) -> Vector3:
	var sec := girdle(rings, y)
	var c := _middle(sec)
	var d := Vector2(way.x, way.z).normalized()
	for i in 8:
		var a := Vector2(sec[i].x - c.x, sec[i].z - c.z)
		var b := Vector2(sec[(i + 1) % 8].x - c.x, sec[(i + 1) % 8].z - c.z)
		var e := b - a
		var den := d.cross(e)
		if absf(den) < 1e-6:
			continue
		var s := a.cross(e) / den
		var q := a.cross(d) / den
		if s > 0.0 and q >= -0.001 and q <= 1.001:
			return Vector3(c.x + d.x * s, y, c.z + d.y * s)
	return c


## Rope drawn tight round an upright beam from y0 up, both ends tucked under.
static func wind(tm: TownMesh, rings: Array, y0: float, turns: int, thick: float, mat := "rope", sides := 5) -> void:
	var pts := []
	var rad := []
	var n := turns * 8
	for k in n + 1:
		var y := y0 + k * thick * 0.25      # a turn lies against the one before
		var sec := girdle(rings, y)
		pts.append(sec[k % 8] + _corner(sec, k % 8) * thick * (0.85 if k > 0 and k < n else -1.0))
		rad.append(thick)
	tm.tube(pts, rad, mat, sides)


## A band that fits an upright beam. profile: [how far off the wood, height from y], bottom to top.
static func collar(tm: TownMesh, rings: Array, y: float, profile: Array, mat: String) -> void:
	var rows := []
	for q: Vector2 in profile:
		var sec := girdle(rings, y + q.y)
		var row := []
		for i in 9:
			var out := _corner(sec, i % 8)
			row.append([sec[i % 8] + out * q.x, out.normalized()])
		rows.append(row)
	var u0 := SOLID if TownMats.is_grain(mat) else 0.0
	var v := 0.0
	for k in rows.size() - 1:
		var d: Vector2 = profile[k + 1] - profile[k]
		var slope := Vector2(d.y, -d.x).normalized()
		var u := u0
		for i in 8:
			var a: Array = rows[k][i]
			var b: Array = rows[k][i + 1]
			var c: Array = rows[k + 1][i + 1]
			var e: Array = rows[k + 1][i]
			var na: Vector3 = (a[1] as Vector3) * slope.x + Vector3(0, slope.y, 0)
			var nb: Vector3 = (b[1] as Vector3) * slope.x + Vector3(0, slope.y, 0)
			var w: float = (a[0] as Vector3).distance_to(b[0])
			tm.quad(a[0], b[0], c[0], e[0], mat, [Vector2(u, v), Vector2(u + w, v), Vector2(u + w, v + d.length()), Vector2(u, v + d.length())], [na, nb, nb, na])
			u += w
		v += d.length()


static func _end_grain(tm: TownMesh, ring: Array, n: Vector3, mat: String, side: Vector3, top: Vector3, c: Vector3, v0: float) -> void:
	var uv := []
	var aside := 512.0 if TownMats.WEATHERED.has(mat) or tm.has_meta("kept") else 0.0      # (weathered_wood.gdshader draws years in rings there; "kept": HomeBits.handle() will make it that)
	for p: Vector3 in ring:
		uv.append(Vector2((SOLID if TownMats.is_grain(mat) else 0.0) + 40.0 + (p - c).dot(top) * 0.3, aside + v0 + (p - c).dot(side)))
	var ns := [n, n, n]
	for i in range(1, 7):
		tm.tri(ring[0], ring[i], ring[i + 1], mat, [uv[0], uv[i], uv[i + 1]], ns)


## A beam given like TownMesh.box: its middle and its size. The grain runs
## along the longest side.
static func plank(tm: TownMesh, c: Vector3, size: Vector3, mat: String, seed_value: int, o := {}) -> void:
	var axis := size.max_axis_index()
	var half := Vector3.ZERO
	half[axis] = size[axis] * 0.5
	match axis:
		0:
			beam(tm, c - half, c + half, size.z, size.y, mat, seed_value, o)
		1:
			o = o.duplicate()
			o.up = Vector3.BACK
			beam(tm, c - half, c + half, size.x, size.z, mat, seed_value, o)
		2:
			beam(tm, c - half, c + half, size.x, size.y, mat, seed_value, o)


## A slab sawn to an outline (x, z), lying between y0 and y1 with a worn rim.
static func slab(tm: TownMesh, outline: PackedVector2Array, y0: float, y1: float, mat: String, seed_value: int, worn := 0.012) -> void:
	var n := outline.size()
	var mid := Vector2.ZERO
	for p in outline:
		mid += p
	mid /= n
	var v0 := float(seed_value % 31) * 0.37
	var u0 := (SOLID if TownMats.is_grain(mat) else 0.0) + float(seed_value % 13) * 2.3
	var uv := func(p: Vector2, drop: float) -> Vector2: return Vector2(u0 + p.x, v0 + p.y + drop)
	# which side of an edge is outside: from the way round the outline runs, so that a hollow in it counts too
	var area := 0.0
	for i in n:
		area += outline[i].cross(outline[(i + 1) % n])
	var way := signf(area)
	var ring := []      # [inner top, outer top, outer bottom], outward normal
	var fan := true     # whether every corner can be seen from the middle
	for i in n:
		var p := outline[i]
		fan = fan and (p - mid).cross(outline[(i + 1) % n] - mid) * area > 0.0
		var out := ((p - outline[(i - 1 + n) % n]).normalized().orthogonal() + (outline[(i + 1) % n] - p).normalized().orthogonal()).normalized() * way
		ring.append([p - out * worn, p, Vector3(out.x, 0, out.y)])
	for i in n:
		var a: Array = ring[i]
		var b: Array = ring[(i + 1) % n]
		var top := func(q: Vector2, y: float) -> Vector3: return Vector3(q.x, y, q.y)
		var a0: Vector3 = top.call(a[0], y1)
		var b0: Vector3 = top.call(b[0], y1)
		var a1: Vector3 = top.call(a[1], y1 - worn)
		var b1: Vector3 = top.call(b[1], y1 - worn)
		var a2: Vector3 = top.call(a[1], y0)
		var b2: Vector3 = top.call(b[1], y0)
		if fan:
			tm.tri(top.call(mid, y1), a0, b0, mat, [uv.call(mid, 0.0), uv.call(a[0], 0.0), uv.call(b[0], 0.0)], [Vector3.UP, Vector3.UP, Vector3.UP])
		tm.quad(a0, b0, b1, a1, mat, [uv.call(a[0], 0.0), uv.call(b[0], 0.0), uv.call(b[1], worn), uv.call(a[1], worn)], [Vector3.UP, Vector3.UP, b[2], a[2]])
		tm.quad(a1, b1, b2, a2, mat, [uv.call(a[1], worn), uv.call(b[1], worn), uv.call(b[1], y1 - y0), uv.call(a[1], y1 - y0)], [a[2], b[2], b[2], a[2]])
		if fan:
			tm.tri(top.call(mid, y0), b2, a2, mat, [uv.call(mid, 0.5), uv.call(b[1], 0.5), uv.call(a[1], 0.5)], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	if not fan:
		var cut := Geometry2D.triangulate_polygon(outline)
		for k in range(0, cut.size(), 3):
			for side in 2:
				var q := [cut[k], cut[k + 1], cut[k + 2]].map(func(i: int) -> Vector2: return ring[i][side])
				var up := Vector3.UP if side == 0 else Vector3.DOWN
				tm.tri(Vector3(q[0].x, y1 if side == 0 else y0, q[0].y), Vector3(q[1].x, y1 if side == 0 else y0, q[1].y), Vector3(q[2].x, y1 if side == 0 else y0, q[2].y), mat,
					q.map(func(p: Vector2) -> Vector2: return uv.call(p, 0.5 * side)), [up, up, up])


## Turned on a lathe: like TownMesh.lathe, but round along the profile too,
## except where it turns a real corner.
static func turned(tm: TownMesh, base: Vector3, profile: Array, sides: int, mat: String, u0 := 0.0) -> void:
	var n := profile.size()
	var slope := []
	for k in n - 1:
		var d: Vector2 = profile[k + 1] - profile[k]
		slope.append(Vector2(d.y, -d.x).normalized())
	var widest := 0.0
	for q: Vector2 in profile:
		widest = maxf(widest, q.x)
	sides = TownMesh.sides_for(widest, sides)
	var w := widest * TAU / sides
	var along := u0 + SOLID if TownMats.is_grain(mat) else u0
	for k in n - 1:
		var p0: Vector2 = profile[k]
		var p1: Vector2 = profile[k + 1]
		var s: Vector2 = slope[k]
		var s0 := s
		var s1 := s
		if k > 0 and s.dot(slope[k - 1]) > 0.55:
			s0 = (s + slope[k - 1]).normalized()
		if k < n - 2 and s.dot(slope[k + 1]) > 0.55:
			s1 = (s + slope[k + 1]).normalized()
		var step := p0.distance_to(p1)
		for i in sides:
			var a0 := TAU * i / sides
			var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			tm.quad(base + d0 * p0.x + Vector3.UP * p0.y, base + d1 * p0.x + Vector3.UP * p0.y, base + d1 * p1.x + Vector3.UP * p1.y, base + d0 * p1.x + Vector3.UP * p1.y, mat,
				[Vector2(along, i * w), Vector2(along, (i + 1) * w), Vector2(along + step, (i + 1) * w), Vector2(along + step, i * w)],
				[d0 * s0.x + Vector3.UP * s0.y, d1 * s0.x + Vector3.UP * s0.y, d1 * s1.x + Vector3.UP * s1.y, d0 * s1.x + Vector3.UP * s1.y])
		along += step


## Any smooth surface: at.call(u, v) with u and v from 0 to 1. The side seen is
## the one toward `face`. uv_size: how many metres of cloth it is.
static func sheet(tm: TownMesh, nu: int, nv: int, mat: String, face: Vector3, uv_size: Vector2, at: Callable, both := false, uv_at := Vector2.ZERO) -> void:
	var p := []
	for j in nv + 1:
		for i in nu + 1:
			p.append(at.call(float(i) / nu, float(j) / nv))
	var norm := []
	for j in nv + 1:
		for i in nu + 1:
			# (the ends of a cushion are one point, so look a row further in)
			var row := j
			if (p[j * (nu + 1)] as Vector3).is_equal_approx(p[j * (nu + 1) + nu / 2]):
				row = 1 if j == 0 else nv - 1
			var du: Vector3 = p[row * (nu + 1) + mini(i + 1, nu)] - p[row * (nu + 1) + maxi(i - 1, 0)]
			var dv: Vector3 = p[mini(j + 1, nv) * (nu + 1) + i] - p[maxi(j - 1, 0) * (nu + 1) + i]
			norm.append(du.cross(dv).normalized())
	# all one way round: decided in the middle, where the cloth is plainest
	var mid: Vector3 = norm[(nv / 2) * (nu + 1) + nu / 2]
	var sign_ := 1.0 if mid.dot(face) >= 0.0 else -1.0
	if absf(mid.dot(face)) < 0.5:      # that says too little: a round thing goes by the room inside it
		var room := 0.0
		var c: Vector3 = p[0]
		for j in nv:
			for i in nu:
				var a: Vector3 = p[j * (nu + 1) + i] - c
				var d: Vector3 = p[(j + 1) * (nu + 1) + i + 1] - c
				room += a.dot((p[j * (nu + 1) + i + 1] - c).cross(d)) + a.dot(d.cross(p[(j + 1) * (nu + 1) + i] - c))
		var shut := true
		for j in nv + 1:
			shut = shut and (p[j * (nu + 1)] as Vector3).is_equal_approx(p[j * (nu + 1) + nu])
		if shut:
			sign_ = 1.0 if room >= 0.0 else -1.0
	for turn: float in ([sign_, -sign_] if both else [sign_]):
		for j in nv:
			for i in nu:
				var q := [j * (nu + 1) + i, j * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i + 1, (j + 1) * (nu + 1) + i]
				var uv := []
				for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					uv.append(uv_at + Vector2(e.x / nu, e.y / nv) * uv_size)
				var ns := [norm[q[0]] * turn, norm[q[1]] * turn, norm[q[2]] * turn, norm[q[3]] * turn]
				# in a sharp fold the smooth normals can point through the face: it keeps its own
				var own: Vector3 = (p[q[2]] - p[q[0]]).cross(p[q[3]] - p[q[1]]).normalized() * turn
				if own != Vector3.ZERO and own.dot(ns[0] + ns[1] + ns[2] + ns[3]) < 0.4:
					ns = [own, own, own, own]
				tm.quad(p[q[0]], p[q[1]], p[q[2]], p[q[3]], mat, uv, ns)


## Loomed cloth (market_cloth.gdshader): at.call(u, v) with v running down it.
## size: metres across and down. style: its weave (see the shader: 0 plain,
## 1 stripes, 2 pairs, 4 checks, 5 a band above the hem). free: which edges are
## hems (l, r, t, b); the others run on under something.
## shift: metres to another piece of the bolt, so that neighbours don't share their stains and seams.
static func cloth(tm: TownMesh, nu: int, nv: int, key: String, style: int, size: Vector2, at: Callable, free := "lrb", shift := 0.0) -> void:
	var srf := tm._surf("canvas")
	if not srf.has("c"):
		srf.c = PackedColorArray()
	var dye := TownMats.dye(key)
	var p := PackedVector3Array()
	for j in nv + 1:
		for i in nu + 1:
			p.append(tm.xf * (at.call(float(i) / nu, float(j) / nv) as Vector3))
	var row := nu + 1
	var n := PackedVector3Array()
	for j in nv + 1:
		for i in nu + 1:
			var a := p[j * row + mini(i + 1, nu)] - p[j * row + maxi(i - 1, 0)]
			var b := p[mini(j + 1, nv) * row + i] - p[maxi(j - 1, 0) * row + i]
			n.append(b.cross(a).normalized())
	for j in nv:
		for i in nu:
			for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var e := Vector2(i + q.x, j + q.y) / Vector2(nu, nv) * size
				var edge := 1.0
				if "l" in free: edge = minf(edge, e.x / 0.3)
				if "r" in free: edge = minf(edge, (size.x - e.x) / 0.3)
				if "t" in free: edge = minf(edge, e.y / 0.3)
				if "b" in free: edge = minf(edge, (size.y - e.y) / 0.3)
				var k := (j + q.y) * row + i + q.x
				srf.v.append(p[k])
				srf.n.append(n[k])
				srf.uv.append(Vector2(e.x + shift, minf(e.y, 63.0) + style * 64.0))
				srf.c.append(Color(dye.r, dye.g, dye.b, edge))


## Something stuffed: a pillow, a mattress, a tick of straw. puff: 1 is a ball,
## toward 0 it fills its box.
static func cushion(tm: TownMesh, c: Vector3, size: Vector3, mat: String, seed_value: int, puff := 0.35, nu := 16, nv := 8) -> void:
	var h := size * 0.5
	var off := float(seed_value % 97)
	sheet(tm, nu, nv, mat, Vector3.LEFT, Vector2(size.x + size.z, size.y * 2.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var e := (v - 0.5) * PI
		var pw := func(x: float, k: float) -> float: return signf(x) * pow(absf(x), k)
		var ring: float = pw.call(cos(e), puff)
		var d := Vector3(ring * pw.call(cos(a), puff), pw.call(sin(e), maxf(puff, 0.5)), ring * pw.call(sin(a), puff))
		var lump := 1.0 + 0.05 * sin(d.x * 5.0 + off) * cos(d.z * 6.0 + off * 1.7)
		return c + Vector3(d.x * h.x, d.y * h.y * lump, d.z * h.z))


## Points of a circle, for slab().
static func disc(radius: float, sides: int, wobble := 0.0, seed_value := 0) -> PackedVector2Array:
	var r := dice(seed_value)
	var out := PackedVector2Array()
	for k in sides:
		var a := TAU * k / sides
		out.append(Vector2(cos(a), sin(a)) * (radius + r.randf_range(-wobble, wobble)))
	return out


## The piece of a circle between two lines z0 and z1: one board of a round top.
static func disc_board(radius: float, z0: float, z1: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for sx: float in [1.0, -1.0]:
		for k in 5:
			var t := k / 4.0 if sx > 0.0 else 1.0 - k / 4.0
			var z := lerpf(z0, z1, t)
			var p := Vector2(sx * sqrt(maxf(radius * radius - z * z, 0.0)), z)
			if out.is_empty() or out[-1].distance_to(p) > 0.004:
				out.append(p)
	return out


## A small round boss lying on a wall that looks along +Z: a seal, a rosette.
static func turned_flat(tm: TownMesh, c: Vector3, radius: float, thick: float, mat: String) -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c))
	turned(tm, Vector3.ZERO, [Vector2(radius, 0), Vector2(radius * 1.04, thick * 0.4), Vector2(radius * 0.9, thick), Vector2(radius * 0.7, thick * 0.7), Vector2(0, thick * 0.65)], 14, mat)
	tm.pop()
