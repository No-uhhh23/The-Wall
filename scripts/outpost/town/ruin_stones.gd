extends RefCounted
## The carved and standing stones of the ruins (town_ruins.gd says where):
## weathered slabs that taper and lean, signs cut into them, and the pieces of
## broken giants. Every shape is a function sampled over a grid, never a box.

const J := preload("res://scripts/outpost/town/joinery.gd")

const SKIN := "ancient_statue"
const CUT := "ancient_dark"


# ---------------------------------------------------------------- slabs

## A slab stood on end. shape: 0 a rough menhir with a sheared head, 1 a dressed
## stele with shoulders and a round head. Its foot is at y 0 (and goes deeper);
## front.call(x, y) gives the point of its front face there, for what is cut in it.
static func slab(tm: TownMesh, h: float, w: float, d: float, shape: int, seed_value: int, mat := "ancient_smooth") -> Callable:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.55
	noise.fractal_octaves = 3
	var rough := 0.035 if shape else 0.11
	var shear := (seed_value % 7 - 3) * 0.09
	var half := func(y: float) -> float:      # half width at a height
		var t := clampf(y / h, 0.0, 1.0)
		if shape == 1:
			var head := clampf((t - 0.8) / 0.2, 0.0, 1.0)
			return w * 0.5 * (1.04 - 0.08 * t) * (0.86 if t > 0.8 else 1.0) * sqrt(maxf(1.0 - pow(head, 2.4), 0.0))
		return w * 0.5 * (1.06 - 0.34 * t * t) * sqrt(maxf(1.0 - pow(clampf((t - 0.86) / 0.14, 0.0, 1.0), 2.0) * 0.8, 0.0))
	var thick := func(y: float) -> float:
		return d * 0.5 * (1.05 - 0.22 * clampf(y / h, 0.0, 1.0)) * (1.0 if shape == 1 else 1.0 - 0.45 * smoothstep(0.84, 1.0, y / h))
	var power := 7.0 if shape else 3.4
	var skew := func(y: float) -> float: return noise.get_noise_2d(y * 1.3, 40.0) * rough * 2.2
	var out := func(x: float, y: float, s: float) -> Vector3:      # s: +1 front, -1 back
		var a: float = maxf(half.call(y), 0.001)
		var q := clampf(x / a, -1.0, 1.0)
		var z: float = thick.call(y) * pow(maxf(1.0 - pow(absf(q), power), 0.0), 1.0 / power)
		z += (noise.get_noise_3d(x * 2.0, y * 1.7, s * 9.0) * rough) * minf(z / (d * 0.25), 1.0)
		return Vector3(q * a + skew.call(y), y + (x * shear * smoothstep(0.7, 1.0, y / h) if shape == 0 else 0.0), s * z)
	var nv := 22 if shape else 18
	J.sheet(tm, 28, nv, mat, Vector3.FORWARD, Vector2(w * 2.0 + d * 2.0, h), func(u: float, v: float) -> Vector3:
		var y := lerpf(-0.45, h, 1.0 - pow(1.0 - v, 1.35))
		var a := u * TAU + PI * 0.5
		var c := cos(a)
		var x: float = signf(c) * pow(absf(c), 0.62) * half.call(y)
		return out.call(x, y, 1.0 if sin(a) >= 0.0 else -1.0))
	# the crown of it, front to back
	J.sheet(tm, 10, 2, mat, Vector3.UP, Vector2(w, d), func(u: float, v: float) -> Vector3:
		var x: float = (u * 2.0 - 1.0) * half.call(h)
		return (out.call(x, h, 1.0) as Vector3).lerp(out.call(x, h, -1.0), v) + Vector3(0, 0.012 * sin(v * PI), 0))
	var body := BoxShape3D.new()
	body.size = Vector3(w * 0.94, h, d)
	tm.add_shape(body, Transform3D(Basis(), Vector3(0, h * 0.5, 0)), "stone")
	return func(x: float, y: float) -> Vector3: return out.call(x, y, 1.0)


# ---------------------------------------------------------------- signs

## Chisel strokes: a list of lines (each an Array of Vector2) in metres, laid on
## front.call(x, y). A stroke starts and ends in a point, as a chisel leaves it.
static func cut(tm: TownMesh, front: Callable, lines: Array, wide: float, mat := CUT) -> void:
	for line: Array in lines:
		var n := line.size()
		for k in n - 1:
			var a: Vector2 = line[k]
			var b: Vector2 = line[k + 1]
			if a.is_equal_approx(b):
				continue
			var d := (b - a).normalized()
			var o := Vector2(-d.y, d.x)
			var wa := wide * 0.5 * (0.35 if k == 0 and n > 1 else 1.0)
			var wb := wide * 0.5 * (0.35 if k == n - 2 else 1.0)
			var pts := [a + o * wa, a - o * wa, b - o * wb, b + o * wb].map(func(p: Vector2) -> Vector3: return (front.call(p.x, p.y) as Vector3) + Vector3(0, 0, 0.013))
			tm.quad(pts[0], pts[1], pts[2], pts[3], mat, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
			if mat == CUT:      # the lip below catches the light
				var lip := [a - o * wa, a - o * (wa + wide * 0.32), b - o * (wb + wide * 0.32), b - o * wb].map(func(p: Vector2) -> Vector3: return (front.call(p.x, p.y) as Vector3) + Vector3(0, 0, 0.012))
				var up := Vector3(0, 0.75, 0.66)
				tm.quad(lip[0], lip[1], lip[2], lip[3], "ancient_drum", [], [up, up, up, up])


static func _ring(c: Vector2, r: float, a0 := 0.0, a1 := TAU, n := 16, squash := 1.0) -> Array:
	var out := []
	for k in n + 1:
		var a := lerpf(a0, a1, float(k) / n)
		out.append(c + Vector2(cos(a) * r, sin(a) * r * squash))
	return out


static func _spiral(c: Vector2, r: float, turns: float, n := 34) -> Array:
	var out := []
	for k in n + 1:
		var t := float(k) / n
		out.append(c + Vector2.from_angle(t * TAU * turns) * r * (0.08 + 0.92 * t))
	return out


## One big sign, about `s` across, middle at c. which: 0 ear listening, 1 open
## hand, 2 two legs, 3 closed eye, 4 empty chair, 5 sixteen doors in a ring,
## 6 columns, 7 a doorway scratched out, 8 spiral, 9 cup and rings, 10 eye.
static func sign_of(which: int, c: Vector2, s: float) -> Array:
	var r := s * 0.5
	match which:
		0: return [_spiral(c, r * 0.6, 1.75), _ring(c + Vector2(-r * 0.1, 0), r * 0.98, -1.2, 1.2, 10), _ring(c + Vector2(-r * 0.1, 0), r * 1.25, -0.8, 0.8, 8)]
		1:
			var hand := [_ring(c + Vector2(0, -r * 0.45), r * 0.42, PI * 0.95, TAU + 0.15, 10)]
			for k in 4:
				var x := (k - 1.5) * r * 0.27
				hand.append([c + Vector2(x, -r * 0.42), c + Vector2(x * 1.25, r * (0.75 - 0.12 * absf(k - 1.3)))])
			hand.append([c + Vector2(r * 0.4, -r * 0.5), c + Vector2(r * 0.85, r * 0.12)])
			hand.append(_ring(c + Vector2(0, -r * 0.45), r * 0.16, 0.0, TAU, 8))
			return hand
		2: return [[c + Vector2(-r * 0.35, r * 0.8), c + Vector2(-r * 0.3, 0), c + Vector2(-r * 0.4, -r * 0.8), c + Vector2(-r * 0.8, -r * 0.85)],
			[c + Vector2(r * 0.3, r * 0.3), c + Vector2(r * 0.35, -r * 0.2), c + Vector2(r * 0.3, -r * 0.8), c + Vector2(-r * 0.05, -r * 0.85)], [c + Vector2(-r, -r), c + Vector2(r, -r)]]
		3: return [_ring(c, r, PI * 1.12, PI * 1.88, 12, 0.7), [c + Vector2(-r * 0.5, -r * 0.55), c + Vector2(-r * 0.68, -r * 0.9)], [c + Vector2(0, -r * 0.68), c + Vector2(0, -r * 1.05)], [c + Vector2(r * 0.5, -r * 0.55), c + Vector2(r * 0.68, -r * 0.9)],
			_ring(c + Vector2(0, -r * 0.1), r * 1.05, PI * 0.2, PI * 0.8, 10, 0.7)]
		4: return [[c + Vector2(-r * 0.5, r), c + Vector2(-r * 0.5, -r)], [c + Vector2(-r * 0.5, -r * 0.1), c + Vector2(r * 0.6, -r * 0.1), c + Vector2(r * 0.6, -r)], [c + Vector2(-r * 0.62, r), c + Vector2(-r * 0.1, r * 0.95)], _ring(c + Vector2(r * 0.25, r * 0.5), r * 0.2, 0.0, TAU, 9)]
		5:
			var doors := [_ring(c, r * 0.35, 0.0, TAU, 12)]
			for k in 16:
				var d := Vector2.from_angle(TAU * k / 16.0)
				doors.append([c + d * r * 0.6, c + d * r])
			return doors
		6:
			var hall := [[c + Vector2(-r, r * 0.75), c + Vector2(0, r * 1.1), c + Vector2(r, r * 0.75)], [c + Vector2(-r, -r * 0.8), c + Vector2(r, -r * 0.8)]]
			for k in 5:
				hall.append([c + Vector2((k - 2) * r * 0.42, r * 0.6), c + Vector2((k - 2) * r * 0.42, -r * 0.7)])
			return hall
		7: return [[c + Vector2(-r * 0.5, -r), c + Vector2(-r * 0.5, r * 0.3)], [c + Vector2(r * 0.5, -r), c + Vector2(r * 0.5, r * 0.3)], _ring(c + Vector2(0, r * 0.3), r * 0.5, 0.0, PI, 10), [c + Vector2(-r * 0.8, r * 0.6), c + Vector2(r * 0.7, -r * 0.7)], [c + Vector2(-r * 0.9, r * 0.2), c + Vector2(r * 0.5, -r)]]
		8: return [_spiral(c, r, 3.0, 44)]
		9: return [_ring(c, r * 0.16, 0.0, TAU, 8), _ring(c, r * 0.45, 0.2, TAU - 0.1, 14), _ring(c, r * 0.75, 0.1, TAU - 0.25, 18), _ring(c, r, 0.3, TAU - 0.1, 22), [c + Vector2(r * 0.1, -r * 0.1), c + Vector2(r * 0.35, -r * 1.5)]]
	return [_ring(c, r, 0.35, PI - 0.35, 12, 0.75), _ring(c, r, PI + 0.35, TAU - 0.35, 12, 0.75), _ring(c, r * 0.28, 0.0, TAU, 10)]


## A line of old writing: small upright signs of two to four strokes.
static func writing(r: RandomNumberGenerator, x0: float, x1: float, y: float, s: float) -> Array:
	var out := []
	var x := x0 + s * 0.4
	while x < x1 - s * 0.3:
		if r.randf() < 0.14:      # a gap between words, or one worn away
			x += s * 0.6
			continue
		out.append([Vector2(x, y - s * 0.5), Vector2(x + r.randf_range(-0.08, 0.08) * s, y + s * 0.5)])
		match r.randi_range(0, 5):
			0: out.append([Vector2(x, y + s * 0.45), Vector2(x + s * 0.4, y + s * 0.15)])
			1: out.append([Vector2(x - s * 0.25, y + s * 0.1), Vector2(x + s * 0.3, y - s * 0.12)])
			2: out.append(_ring(Vector2(x + s * 0.18, y + s * 0.2), s * 0.2, 0.0, TAU, 7))
			3: out.append_array([[Vector2(x, y + s * 0.4), Vector2(x + s * 0.35, y + s * 0.2)], [Vector2(x, y + s * 0.05), Vector2(x + s * 0.35, y - s * 0.15)]])
			4: out.append([Vector2(x, y), Vector2(x + s * 0.32, y + s * 0.45)])
			5: out.append([Vector2(x + s * 0.05, y - s * 0.45), Vector2(x + s * 0.4, y - s * 0.4), Vector2(x + s * 0.42, y - s * 0.05)])
		x += s * r.randf_range(0.62, 0.85)
	return out


# ---------------------------------------------------------------- whole stones

## The stele of one of the ruins: its sign in the round head, and under a cut
## border the lines nobody reads without help. One line still glimmers.
static func stele(tm: TownMesh, which: int, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var front := slab(tm, 2.15, 1.12, 0.3, 1, seed_value)
	cut(tm, front, sign_of(which, Vector2(0, 1.79), 0.36), 0.026)
	cut(tm, front, [[Vector2(-0.46, 0.3), Vector2(-0.45, 1.0), Vector2(-0.44, 1.52)], [Vector2(-0.44, 1.52), Vector2(0, 1.53), Vector2(0.44, 1.52)], [Vector2(0.44, 1.52), Vector2(0.45, 1.0), Vector2(0.46, 0.3)]], 0.022)
	for k in 7:
		cut(tm, front, writing(r, -0.4, 0.4 - (0.25 if k == 6 else 0.0), 1.41 - k * 0.155, 0.095), 0.017, "rune_old" if k == 2 else CUT)
	# the socket it was let into, cracked across
	for sx: float in [-1.0, 1.0]:
		tm.hewn(Vector3(sx * 0.42, 0.0, 0.0), Vector3(0.82, 0.34, 0.78), "ancient_slab", Vector3(r.randf_range(-3, 3), r.randf_range(-4, 4), sx * r.randf_range(-5, 1)), false, 0.25)


## A standing stone of the Listeners' rings.
static func menhir(tm: TownMesh, h: float, seed_value: int, which: int, lit: bool) -> void:
	var front := slab(tm, h, 1.35 + (seed_value % 5) * 0.08, 0.72, 0, seed_value)
	cut(tm, front, sign_of(which, Vector2(0.0, h * 0.64), 0.62), 0.045, "rune_old" if lit else CUT)
	var r := J.dice(seed_value + 1)
	cut(tm, front, writing(r, -0.4, 0.4, h * 0.36, 0.15), 0.026)
	for k in 3:      # packing stones round the foot
		var a := r.randf() * TAU
		tm.hewn(Vector3(cos(a) * 0.72, 0.38, sin(a) * 0.5), Vector3(0.42, 0.26, 0.34) * r.randf_range(0.7, 1.2), "ancient_slab", Vector3(r.randf_range(-12, 12), r.randf_range(0, 180), r.randf_range(-12, 12)), false, 0.3)


# ---------------------------------------------------------------- pieces of giants

## A bare foot standing flat, toes toward +Z, ankle over the origin. long: heel to toe.
static func foot(tm: TownMesh, at: Vector3, long: float, inward: float) -> void:
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * long), at))
	# rows from heel to the ball: [z, half width, height, x]
	var rows := [[-0.3, 0.02, 0.1, 0.0], [-0.285, 0.1, 0.2, 0.0], [-0.2, 0.135, 0.3, 0.0], [-0.08, 0.13, 0.36, 0.0], [0.05, 0.13, 0.34, 0.0], [0.18, 0.15, 0.26, 0.005], [0.3, 0.175, 0.19, 0.01], [0.42, 0.19, 0.14, 0.012], [0.5, 0.185, 0.115, 0.012], [0.55, 0.16, 0.08, 0.012], [0.57, 0.1, 0.04, 0.012]]
	J.sheet(tm, 18, rows.size() - 1, SKIN, Vector3.UP, Vector2(1.0, 1.0) * long, func(u: float, v: float) -> Vector3:
		var row: Array = rows[roundi(v * (rows.size() - 1))]
		var a := u * TAU - PI * 0.5
		var c := cos(a)
		var s := sin(a)
		return Vector3(row[3] * inward + c * row[1] * (1.0 - 0.25 * maxf(s, 0.0)), maxf(row[2] * (0.42 + 0.58 * s), 0.0) if s < 0.0 else row[2] * (0.42 + 0.58 * s), row[0]))
	for k in 5:
		var big := k == 0
		var x := inward * (0.128 - k * 0.068 - (0.012 if k else 0.0))
		var z := 0.52 - k * k * 0.0105
		var r := 0.056 if big else 0.037 - k * 0.0018
		tm.tube([Vector3(x, 0.07, z - 0.12), Vector3(x, 0.072 if big else 0.066, z), Vector3(x * 1.02, 0.05, z + 0.075), Vector3(x * 1.02, 0.036, z + (0.125 if big else 0.1))], [r * 0.95, r, r * 1.02, r * 0.55], SKIN, 9)
		tm.blob(Vector3(x * 1.02, 0.036, z + (0.12 if big else 0.095)), Vector3.ONE * r * 0.6, SKIN, 8, 5)
		tm.blob(Vector3(x * 1.02, 0.066 if big else 0.058, z + 0.075), Vector3(r * 0.62, r * 0.42, r * 0.7), "ancient_slab", 8, 4)      # the nail
	tm.pop()


## A leg from the ankle up, broken off at height h. girth 1 is a leg about 1.3 m across the calf.
static func leg(tm: TownMesh, at: Vector3, h: float, girth: float, seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.9
	# [height, across, front, back] of a leg 7.4 m to the hip
	var rows := [[0.0, 0.42, 0.44, 0.5], [0.45, 0.36, 0.38, 0.44], [1.1, 0.42, 0.4, 0.56], [1.9, 0.56, 0.44, 0.78], [2.6, 0.58, 0.46, 0.76], [3.3, 0.5, 0.48, 0.56], [3.75, 0.5, 0.6, 0.5], [4.05, 0.52, 0.64, 0.5], [4.4, 0.52, 0.54, 0.54], [5.2, 0.64, 0.66, 0.68], [6.2, 0.74, 0.78, 0.8], [7.4, 0.82, 0.86, 0.9]]
	var size := func(y: float) -> Vector3:
		for k in rows.size() - 1:
			if y <= rows[k + 1][0]:
				var t := smoothstep(0.0, 1.0, (y - rows[k][0]) / (rows[k + 1][0] - rows[k][0]))
				return Vector3(rows[k][1], rows[k][2], rows[k][3]).lerp(Vector3(rows[k + 1][1], rows[k + 1][2], rows[k + 1][3]), t)
		return Vector3(0.82, 0.86, 0.9)
	var skin := func(a: float, t: float) -> Vector3:
		var brk := h + 0.55 * sin(a + seed_value) + 0.5 * noise.get_noise_2d(cos(a) * 2.6, sin(a) * 2.6)
		var y := brk * t
		var g: Vector3 = size.call(y)
		var s := sin(a)
		var r := girth * (1.0 + 0.04 * noise.get_noise_3d(cos(a) * 2.0, y * 1.4, s * 2.0))
		# the shin has an edge, the kneecap a rim
		var shin := 0.05 * pow(maxf(s, 0.0), 8.0) * smoothstep(0.3, 1.0, y) * (1.0 - smoothstep(2.8, 3.4, y))
		return at + Vector3(cos(a) * g.x * r, y, s * ((g.y if s > 0.0 else g.z) + shin) * r)
	J.sheet(tm, 28, 26, SKIN, Vector3.LEFT, Vector2(4.0, h), func(u: float, v: float) -> Vector3: return skin.call(u * TAU, v))
	# where it broke: raw stone, hollow and rough
	J.sheet(tm, 28, 5, "ancient_smooth", Vector3.UP, Vector2(1.4, 1.4), func(u: float, v: float) -> Vector3:
		var edge: Vector3 = skin.call(u * TAU, 1.0)
		var mid := at + Vector3(0, h - 0.18, 0)
		var p := edge.lerp(mid, v)
		return p + Vector3(0, noise.get_noise_2d(p.x * 2.0, p.z * 2.0) * 0.3 * sin(v * PI), 0))
	# a greave strap below the knee, half worn away
	var strap := []
	var thick := []
	for k in 22:
		var a := lerpf(-0.6, PI + 0.9, k / 21.0)
		var y := 3.12 + 0.05 * sin(a * 2.0)
		if y < h - 0.8:
			strap.append((skin.call(a, y / (h + 0.55 * sin(a + seed_value) + 0.5 * noise.get_noise_2d(cos(a) * 2.6, sin(a) * 2.6))) as Vector3))
			thick.append(0.07 if k > 0 and k < 21 else 0.02)
	if strap.size() > 3:
		tm.tube(strap, thick, SKIN, 7)
	var s := CylinderShape3D.new()
	s.radius = 0.62 * girth
	s.height = h
	tm.add_shape(s, Transform3D(Basis(), at + Vector3(0, h * 0.5, 0)), "stone")


## A calm, closed-eyed face, size = half its height. Faces +Z. chipped: how much
## has broken away (cheek and brow on one side).
static func face(tm: TownMesh, size: float, chipped: float, seed_value: int, detail := 1.0) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 1.1
	var b := func(x: float, w: float) -> float: return exp(-(x * x) / (w * w))
	# across the face in units of its half width, up it in units of its half height
	var shape := func(u: float, v: float) -> Vector3:
		var cv := cos(v)
		var p := Vector3(sin(u) * cv * 0.72, sin(v) * 1.02, cos(u) * cv * 0.84)
		if p.y < 0.0:      # the jaw narrows to the chin
			p.x *= 1.0 - 0.26 * p.y * p.y
		var x := absf(p.x)
		var y := p.y
		var f := smoothstep(-0.05, 0.35, cos(u) * cv)      # only the front is carved
		var z := 0.0
		var up := clampf((0.22 - y) / 0.42, 0.0, 1.0)            # 0 at the root of the nose, 1 at its tip
		if y < 0.3 and y > -0.32:
			var ridge: float = lerpf(0.035, 0.085, up)
			z += lerpf(0.05, 0.25, up) * exp(-pow(x / ridge, 2.0)) * smoothstep(-0.27, -0.2, y) * smoothstep(0.3, 0.16, y)
			z += 0.075 * b.call(x - 0.085, 0.045) * b.call(y + 0.18, 0.05)      # nostril wings
		z += 0.075 * b.call(y - 0.27 - 0.05 * cos(x * 5.0) + 0.1 * x * x, 0.05) * smoothstep(0.62, 0.4, x) * smoothstep(0.01, 0.07, x)      # brows
		z -= 0.085 * b.call(x - 0.27, 0.15) * b.call(y - 0.13, 0.085)           # the hollow of the eye
		var lid: float = b.call(x - 0.27, 0.115) * b.call(y - 0.1, 0.062)
		z += 0.085 * lid                                                             # the closed lid
		z -= 0.035 * b.call(y - 0.062 + 0.35 * pow(x - 0.27, 2.0) * -1.0, 0.013) * smoothstep(0.17, 0.12, absf(x - 0.27))      # its lashes' line
		z += 0.035 * b.call(x - 0.4, 0.14) * b.call(y + 0.1, 0.11)              # cheekbone
		z -= 0.03 * b.call(x - 0.36, 0.09) * b.call(y + 0.4, 0.15)              # hollow cheek
		z += 0.085 * b.call(x, 0.17) * b.call(y + 0.405 - 0.02 * cos(x * 16.0), 0.034)   # upper lip
		z += 0.09 * b.call(x, 0.13) * b.call(y + 0.505, 0.042)                     # lower lip
		z -= 0.05 * b.call(y + 0.452 - 0.12 * x * x, 0.014) * smoothstep(0.27, 0.2, x)      # the mouth, shut
		z -= 0.03 * b.call(x, 0.03) * b.call(y + 0.335, 0.045)                     # the groove above it
		z += 0.085 * b.call(x, 0.15) * b.call(y + 0.74, 0.12)                      # chin
		z -= 0.04 * b.call(x, 0.16) * b.call(y + 0.6, 0.04)
		p.z += z * f
		# ears, back of the cheek
		p.x += signf(p.x) * 0.075 * b.call(absf(u) - 1.5, 0.13) * b.call(y - 0.03, 0.2) * (1.0 - 0.5 * b.call(absf(u) - 1.45, 0.05))
		# a great flake is gone from one temple down across the cheek
		var lost := smoothstep(0.1, 0.16, u * 0.55 + v * 0.3 - 0.32 + noise.get_noise_2d(v * 2.0, 3.0) * 0.35) * smoothstep(1.9, 1.5, u)
		var n := noise.get_noise_3d(p.x * 4.0, p.y * 4.0, p.z * 4.0)
		return p * (1.0 - chipped * lost * (0.075 + 0.05 * n) + n * 0.012) * size
	J.sheet(tm, int(88 * detail), int(64 * detail), SKIN, Vector3.BACK, Vector2(4.6, 3.2) * size * 0.7, func(u: float, v: float) -> Vector3:
		# more of the grid where the features are
		var a := (u * 2.0 - 1.0)
		return shape.call(PI * (0.45 * a + 0.55 * a * a * a), lerpf(-PI * 0.5, PI * 0.5, v) if v == 0.0 or v == 1.0 else lerpf(-1.45, 1.5, v)))
	# hair drawn back under a circlet
	var band := []
	var thick := []
	for k in 41:
		var a := TAU * k / 40.0
		var q: Vector3 = shape.call(a - PI, 0.62)
		band.append(q * Vector3(1.025, 1, 1.025) + Vector3(0, 0.02 * size * cos(a), 0))
		thick.append(size * 0.055)
	tm.tube(band, thick, "ancient_slab", 8)
	for k in range(-4, 5):
		if absi(k * 5 + seed_value) % 4 == 1:
			continue
		var a := k * 0.34
		var q: Vector3 = shape.call(a, 0.64)
		var l := size * (0.42 - 0.035 * absf(k)) * (0.4 if absi(k * 3 + seed_value) % 3 == 0 else 1.0)
		var way := (Vector3(q.x, 0, q.z).normalized() * 0.28 + Vector3.UP).normalized()
		tm.tube([q, q + way * l * 0.6, q + way * l], [size * 0.062, size * 0.045, size * 0.012], "ancient_slab", 5)
	for e: Array in [[0.8, 0.0], [0.6, 0.4]]:
		var s := SphereShape3D.new()
		s.radius = size * float(e[0])
		tm.add_shape(s, Transform3D(Basis(), Vector3(0, size * float(e[1]), 0)), "stone")
