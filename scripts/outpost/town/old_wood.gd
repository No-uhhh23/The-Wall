@tool
extends RefCounted
## Beams and boards that have stood outside for a lifetime. Joinery.sweep comes here for a TownMesh under weather():
## hewn by eye, so that no side is straight; corners rubbed round and knocked out; ends worn or broken off.

const BASE := TownMesh.SOLID_WOOD


## As Joinery.sweep, whose options it takes (arris, taper, up), and: broken (how likely each end is a splintered one).
static func sweep(tm: TownMesh, path: PackedVector3Array, wide: float, thick: float, mat: String, seed_value: int, o := {}) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(seed_value, int(path[0].distance_to(path[-1]) * 977.0) + int((tm.xf * path[0]).x * 131.0) + int((tm.xf * path[0]).z * 71.0)))
	var small := minf(wide, thick)
	var big := maxf(wide, thick)
	var long := 0.0
	for k in range(1, path.size()):
		long += path[k].distance_to(path[k - 1])
	var parts := clampi(roundi(long / clampf(big * 1.5, 0.2, 0.55)), 1 if long < 0.5 else 2, 16)
	var pts := _spread(path, long, parts)
	var taper: float = o.get("taper", 1.0)
	var up: Vector3 = o.get("up", Vector3.UP)
	var amp := clampf(small * 0.085 + 0.0014, 0.0016, 0.018)
	var ph := []
	for k in 16:
		ph.append(r.randf() * TAU)
	var chips := []      # [where along, which corner, half its length, how deep]
	for k in int(long * 0.9 + r.randf() * 1.6):
		chips.append([r.randf() * long, r.randi() % 4, r.randf_range(0.04, 0.16), small * r.randf_range(0.12, 0.36)])
	var warp := Vector2(r.randfn(0, 1), r.randfn(0, 1)) * minf(long * 0.0032, 0.022) * (0.4 if small > 0.2 else 1.0)
	var twist := r.randfn(0, 0.03) if small < 0.12 else 0.0
	var odds: float = o.get("broken", 0.16 if small < 0.12 else 0.07)
	var ends := [r.randf() < odds, r.randf() < odds]
	var u0 := BASE + 64.0 * (r.randi() % 40) + r.randf() * 20.0
	var v0 := r.randf() * 3.0
	var on := range(12) if big > 0.2 else [0, 1, 3, 4, 6, 7, 9, 10]      # a thin one does without the middles of its faces
	var m := on.size()
	var vs := [v0]      # how far round each corner lies: the same all along, or the grain would jump at every ring
	for i in m:
		vs.append(float(vs[i]) + [thick, wide][int(i * 4 / m) % 2] * 4.0 / m)
	var rings := []
	var bases := []
	var n := pts.size()
	var along := 0.0
	var alongs := []
	for k in n:
		if k > 0:
			along += pts[k].distance_to(pts[k - 1])
		alongs.append(along)
		var dir := (pts[mini(k + 1, n - 1)] - pts[maxi(k - 1, 0)]).normalized()
		var side := dir.cross(up)
		if side.length_squared() < 0.001:
			side = dir.cross(Vector3.BACK if absf(dir.z) < 0.9 else Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(dir).normalized()
		var t := along / long
		var turn := twist * (t - 0.5)
		var side_ := side * cos(turn) + top * sin(turn)
		top = top * cos(turn) - side * sin(turn)
		side = side_
		var s := lerpf(1.0, taper, t)
		var mid := pts[k] + (side * warp.x + top * warp.y) * sin(t * PI)
		var hw := wide * 0.5 * s
		var ht := thick * 0.5 * s
		var ring := []
		for q in 4:
			var c: Vector2 = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)][q]
			var wave := sin(along * 4.1 + float(ph[q])) + 0.7 * sin(along * 9.7 + float(ph[q + 4]))
			var cut := small * (0.10 + 0.055 * sin(along * 3.3 + float(ph[q + 8])) + 0.05 * r.randf())
			cut += small * 0.09 * (exp(-along * 9.0 / maxf(big, 0.1)) + exp(-(long - along) * 9.0 / maxf(big, 0.1)))      # most at the ends
			for e: Array in chips:
				if int(e[1]) == q:
					cut += float(e[3]) * maxf(1.0 - absf(along - float(e[0])) / (float(e[2]) + long / parts * 0.6), 0.0)
			cut = minf(cut, small * 0.42)
			var px := c.x * (hw + amp * wave)
			var py := c.y * (ht + amp * (0.7 * sin(along * 5.3 + float(ph[q + 12])) + 0.5 * wave))
			var flat := mid + side * (px - c.x * cut) + top * py
			var edge := mid + side * px + top * (py - c.y * cut)
			var next: Vector2 = [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)][(q + 1) % 4]
			ring.append_array([flat, edge] if c.x * c.y > 0.0 else [edge, flat])
			# the middle of the face that follows: hollowed or bellied
			var face := (c + next) * 0.5
			ring.append(mid + side * face.x * (hw + amp * 0.8 * sin(along * 3.7 + float(ph[q]) * 2.0)) + top * face.y * (ht + amp * 0.8 * sin(along * 4.6 + float(ph[q + 4]) * 2.0)))
		if k in [0, n - 1]:
			var gone: bool = ends[0 if k == 0 else 1]
			var into := dir if k == 0 else -dir
			var lean := r.randf() * TAU
			for i in 12:
				var bite := r.randf_range(0.0, small * 0.10)
				if gone:      # broken off across the grain, long splinters left standing
					bite = minf(big * 0.55, long * 0.12) * (0.5 + 0.5 * sin(TAU * i / 12.0 + lean)) * r.randf_range(0.5, 1.3) + r.randf_range(0.0, minf(0.07, long * 0.06))
				ring[i] += into * minf(bite, long / parts * 0.85)
		rings.append(ring)
		bases.append([dir, side, top, mid])
	for k in range(1, n):
		var b0: Array = bases[k - 1]
		var b1: Array = bases[k]
		for i_ in m:
			var i: int = on[i_]
			var j: int = on[(i_ + 1) % m]
			var v: float = vs[i_]
			var span: float = float(vs[i_ + 1]) - v
			var q := [rings[k - 1][i], rings[k - 1][j], rings[k][j], rings[k][i]]
			var own: Vector3 = ((q[2] as Vector3) - q[0]).cross((q[3] as Vector3) - q[1]).normalized()
			if own.dot(((q[0] as Vector3) + q[2]) * 0.5 - ((b0[3] as Vector3) + b1[3]) * 0.5) < 0.0:
				own = -own
			var ua: float = u0 + alongs[k - 1]
			var ub: float = u0 + alongs[k]
			tm.quad(q[0], q[1], q[2], q[3], mat, [Vector2(ua, v), Vector2(ua, v + span), Vector2(ub, v + span), Vector2(ub, v)],
				[_soft(own, b0, i), _soft(own, b0, j), _soft(own, b1, j), _soft(own, b1, i)])
	for k: int in [0, n - 1]:
		var b: Array = bases[k]
		var out: Vector3 = -(b[0] as Vector3) if k == 0 else b[0]
		var c := Vector3.ZERO
		for p: Vector3 in rings[k]:
			c += p / 12.0
		c -= out * (small * 0.05 if not ends[0 if k == 0 else 1] else small * 0.4)
		var uv := func(p: Vector3) -> Vector2: return Vector2(u0 + 5.0 + (p - (b[3] as Vector3)).dot(b[2]) * 0.3, 512.0 + v0 + (p - (b[3] as Vector3)).dot(b[1]))
		for i_ in m:
			var p: Vector3 = rings[k][on[i_]]
			var q: Vector3 = rings[k][on[(i_ + 1) % m]]
			tm.tri(p, q, c, mat, [uv.call(p), uv.call(q), uv.call(c)], [out, out, out])
	# (eight corners a ring, as Joinery.sweep gives them)
	return rings.map(func(g: Array) -> Array: return [g[0], g[1], g[3], g[4], g[6], g[7], g[9], g[10]])


## Half the true slope, half the squared timber it once was: soft at the corners, plain on the faces.
static func _soft(own: Vector3, b: Array, i: int) -> Vector3:
	var side: Vector3 = b[1]
	var top: Vector3 = b[2]
	var was: Vector3 = [top, side, side, side, -top, -top, -top, -side, -side, -side, top, top][i]
	return (own * 1.2 + was * 0.8).normalized() if own.dot(was) > -0.2 else own


static func _spread(path: PackedVector3Array, long: float, parts: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var k := 1
	var done := 0.0
	for i in parts + 1:
		var at := long * i / parts
		while k < path.size() - 1 and done + path[k].distance_to(path[k - 1]) < at:
			done += path[k].distance_to(path[k - 1])
			k += 1
		var span := path[k].distance_to(path[k - 1])
		out.append(path[k - 1].lerp(path[k], clampf((at - done) / maxf(span, 1e-5), 0.0, 1.0)))
	return out
