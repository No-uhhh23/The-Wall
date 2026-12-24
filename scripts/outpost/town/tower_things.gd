@tool
extends RefCounted
## What fills the middle of the round towers' upper floors: the cartographer's (a map to walk on, maps drying
## overhead, a surveyor's glider, an orrery) and the windmill's (the crown wheel, the grain tub, the hoist).
## Underfoot nothing is higher than a carpet; overhead nothing hangs lower than HEAD.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Guard := preload("res://scripts/outpost/town/cliff_guard.gd")
const HEAD := 2.25


static func _blob(c: Vector2, size: Vector2, n: int, wild: float, seed_value: int) -> PackedVector2Array:
	var r := J.dice(seed_value)
	var p1 := r.randf() * TAU
	var p2 := r.randf() * TAU
	var out := PackedVector2Array()
	for k in n:
		var a := TAU * k / n
		var q := 1.0 + wild * (sin(a * 3.0 + p1) * 0.5 + sin(a * 5.0 + p2) * 0.32 + sin(a * 11.0 + p1) * 0.14)
		out.append(c + Vector2(cos(a) * size.x, sin(a) * size.y) * q)
	return out


static func _ring(tm: TownMesh, y: float, rad: float, thick: float, mat: String, n := 40) -> void:
	var pts := []
	for k in n + 1:
		pts.append(Vector3(cos(TAU * k / n) * rad, y, sin(TAU * k / n) * rad))
	tm.tube(pts, W._radii(n + 1, thick, thick), mat, 6)


## The land beyond as far as anybody has walked it, painted on canvas and nailed to the floor, so that you
## can stand in it. The Wall runs along one side; past the last road it is bare cloth.
static func floor_map(tm: TownMesh, y: float) -> void:
	tm.push_at(Vector3(0, y, 0))
	J.slab(tm, J.disc(1.6, 40), 0.0, 0.006, "cloth_oat", 1, 0.002)
	_ring(tm, 0.006, 1.6, 0.013, "brass")
	_ring(tm, 0.005, 1.5, 0.004, "iron")
	J.slab(tm, _blob(Vector2(0.02, 0.06), Vector2(1.22, 1.08), 44, 0.16, 5), 0.004, 0.010, "cloth_cream", 2, 0.002)
	var lands := [      # where, how big, dye
		[Vector2(-0.55, 0.45), Vector2(0.46, 0.34), "cloth_moss"], [Vector2(0.3, 0.55), Vector2(0.42, 0.28), "cloth_green"], [Vector2(0.72, 0.05), Vector2(0.32, 0.42), "cloth_ochre"],
		[Vector2(-0.62, -0.28), Vector2(0.36, 0.34), "cloth_rust"], [Vector2(0.02, -0.02), Vector2(0.36, 0.3), "cloth_oat"], [Vector2(0.28, -0.62), Vector2(0.44, 0.28), "cloth_slate"], [Vector2(-0.3, -0.72), Vector2(0.24, 0.2), "cloth_wine"]]
	for k in lands.size():
		J.slab(tm, _blob(lands[k][0], lands[k][1], 26, 0.2, 10 + k), 0.008, 0.012 + 0.0004 * k, lands[k][2], 20 + k, 0.002)
	for l: Array in [[Vector2(0.12, 0.24), Vector2(0.17, 0.1), 31], [Vector2(-0.32, -0.12), Vector2(0.09, 0.13), 32], [Vector2(0.5, -0.32), Vector2(0.12, 0.08), 33]]:
		J.slab(tm, _blob(l[0], l[1], 20, 0.22, l[2]), 0.010, 0.0165, "paint_blue", l[2], 0.002)
	var r := J.dice(77)
	for m: Array in [[Vector2(0.28, -0.62), 13, 0.32], [Vector2(-0.62, -0.28), 7, 0.24], [Vector2(-0.05, 0.02), 5, 0.2]]:      # peaks, each in light and shade
		for k: int in m[1]:
			var c: Vector2 = m[0] + Vector2(r.randf_range(-1, 1), r.randf_range(-0.6, 0.6)) * float(m[2])
			var s := r.randf_range(0.045, 0.085)
			for q: float in [-1.0, 1.0]:
				J.slab(tm, PackedVector2Array([c + Vector2(0, -s), c + Vector2(q * s * 0.7, s * 0.4), c + Vector2(q * 0.004, s * 0.4)]), 0.010, 0.019, "bone" if q < 0.0 else "slate", k, 0.001)
	for k in 26:      # woods
		var c := Vector2(-0.55, 0.45) + Vector2(r.randfn(0, 0.17), r.randfn(0, 0.12))
		J.turned(tm, Vector3(c.x, 0.012, c.y), [Vector2(0.024, 0), Vector2(0.014, 0.006), Vector2(0, 0.009)], 6, "paint_green")
	for road: Array in [[Vector2(0.1, 1.08), Vector2(0.02, 0.8), Vector2(0.18, 0.5), Vector2(-0.08, 0.3), Vector2(-0.1, 0.05), Vector2(0.08, -0.2), Vector2(0.0, -0.45)], [Vector2(-0.08, 0.3), Vector2(-0.4, 0.3), Vector2(-0.7, 0.1), Vector2(-0.75, -0.2)],
			[Vector2(0.18, 0.5), Vector2(0.5, 0.4), Vector2(0.75, 0.15), Vector2(0.7, -0.15)]]:
		for k in road.size() - 1:
			for q in 4:
				var a: Vector2 = (road[k] as Vector2).lerp(road[k + 1], q / 4.0 + 0.04)
				var b: Vector2 = (road[k] as Vector2).lerp(road[k + 1], q / 4.0 + 0.19)
				tm.tube([Vector3(a.x, 0.018, a.y), Vector3(b.x, 0.018, b.y)], [0.0055, 0.0055], "paint_red", 4)
		for p: Vector2 in road.slice(1):
			J.turned(tm, Vector3(p.x, 0.014, p.y), [Vector2(0.02, 0), Vector2(0.02, 0.006), Vector2(0, 0.008)], 8, "brass")
	for k in 15:      # the Wall
		var a := lerpf(0.42, 0.62, k / 14.0) * PI
		var d := Vector2(cos(a), sin(a) * 0.98) * 1.27
		if k == 8:
			continue
		J.slab(tm, _blob(d, Vector2(0.066, 0.05), 7, 0.3, k), 0.004, 0.02, "slate", k, 0.003)
	var c := Vector3(-1.12, 0.008, -0.72)      # which way is which
	for k in 8:
		var a := TAU * k / 8.0
		var long := 0.2 if k % 2 == 0 else 0.11
		for s: float in [-1.0, 1.0]:
			J.slab(tm, PackedVector2Array([Vector2(c.x, c.z), Vector2(c.x + cos(a) * long, c.z + sin(a) * long), Vector2(c.x + cos(a + s * 0.39) * 0.05, c.z + sin(a + s * 0.39) * 0.05)]), 0.006, 0.014, "brass" if s > 0.0 else "paint_black", k, 0.001)
	tm.pop()


## Fresh sheets pegged up to dry on cords from wall to wall.
static func drying(tm: TownMesh, y: float, rad: float, rng: RandomNumberGenerator) -> void:
	var r := J.dice(311)
	for line: Array in [[0.35, 2.62], [2.45, 2.75], [-0.75, 2.88]]:
		var a: float = line[0]
		var p := Vector3(sin(a), 0, cos(a)) * rad
		var q := Vector3(sin(a + 2.6), 0, cos(a + 2.6)) * rad
		p.y = y + line[1] + 0.3
		q.y = p.y
		var way := (q - p).normalized()
		var long := p.distance_to(q)
		var at := func(t: float) -> Vector3: return p.lerp(q, t) - Vector3(0, 0.26 * sin(PI * t), 0)
		var pts := []
		for k in 13:
			pts.append(at.call(k / 12.0))
		tm.tube(pts, W._radii(13, 0.005, 0.005), "rope", 4)
		var t := 0.17
		while t < 0.86:
			var size := Vector2(r.randf_range(0.36, 0.56), r.randf_range(0.28, 0.42))
			var c: Vector3 = at.call(t)
			if c.y - size.y - y > HEAD:
				tm.push(Transform3D(Basis(way, Vector3.UP, way.cross(Vector3.UP)) * Basis(Vector3.RIGHT, r.randf_range(-0.16, 0.16)), c))
				W.wall_sheet(tm, Vector3(0, -size.y * 0.5 - 0.005, 0.004), 0, size, "parchment", true, rng)
				W.wall_sheet(tm, Vector3(0, -size.y * 0.5 - 0.005, -0.004), 180, size, "parchment", false, rng)
				for s: float in [-0.4, 0.4]:
					J.plank(tm, Vector3(s * size.x, 0.0, 0), Vector3(0.014, 0.07, 0.022), "wood", 3, {"parts": 1})
				tm.pop()
			t += (size.x + r.randf_range(0.06, 0.2)) / long


## Wings of ash laths and sailcloth, and a harness under them. It has flown once, for eleven seconds.
static func glider(tm: TownMesh, c: Vector3, yaw: float) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, 0.12) * Basis(Vector3.RIGHT, 0.1), c))
	for s: float in [-1.0, 1.0]:
		var wing := func(u: float, v: float) -> Vector3:      # u out from the keel, v from the nose back
			var chord := lerpf(0.78, 0.22, pow(u, 1.4))
			var scallop := 0.09 * absf(sin(u * PI * 4.0)) * v
			return Vector3(s * u * 1.3, 0.24 * sin(u * 2.0) + 0.07 * sin(v * PI) * (1.0 - u * 0.6), -0.46 + 0.4 * u * u + v * (chord - scallop))
		J.sheet(tm, 20, 6, "cloth_cream", Vector3.UP, Vector2(1.3, 0.8), wing, true)
		var edge := []
		for k in 9:
			edge.append(wing.call(k / 8.0, 0.0))
		tm.tube(edge, W._radii(9, 0.016, 0.009), "wood", 6)
		for k in range(1, 5):
			var rib := []
			for q in 6:
				rib.append((wing.call(k / 4.0, q / 5.0) as Vector3) - Vector3(0, 0.008, 0))
			tm.tube(rib, W._radii(6, 0.009, 0.005), "wood", 5)
		tm.tube([Vector3(0, -0.2, -0.1), wing.call(0.62, 0.1)], [0.004, 0.004], "rope", 4)
		tm.tube([Vector3(0, 0.02, -0.4), Vector3(s * 0.1, -0.2, -0.05), Vector3(0, 0.02, 0.4)], [0.01, 0.01, 0.01], "leather", 5)
	tm.tube([Vector3(0, 0.0, -0.62), Vector3(0, 0.02, 1.05)], [0.02, 0.013], "wood", 7)
	J.sheet(tm, 6, 5, "cloth_rust", Vector3.UP, Vector2(0.6, 0.4), func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * lerpf(0.12, 0.7, v), 0.05 + 0.08 * absf(u - 0.5), 0.72 + v * 0.4), true)
	tm.pop()
	for z: float in [-0.4, 0.45]:
		var p := c + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0.02, z)
		tm.tube([p, p + Vector3(0, 0.55, 0)], [0.004, 0.004], "rope", 4)


## The lamp is the sun; round it on hoops of brass go the seven wanderers. Its hoops hang above every head.
static func orrery(tm: TownMesh, c: Vector3) -> void:
	var r := J.dice(8)
	for k in 5:
		var rad := 0.38 + k * 0.25
		tm.push(Transform3D(Basis(Vector3(cos(k * 1.7), 0, sin(k * 1.7)), 0.035 * (k % 3)), c + Vector3(0, 0.02 * (k % 2), 0)))
		_ring(tm, 0, rad, 0.0085, "brass" if k % 2 == 0 else "copper", 44)
		for q in 24 + k * 8:
			var a := TAU * q / (24 + k * 8)
			var d := Vector3(cos(a), 0, sin(a))
			if q % 2 == 0:
				tm.tube([d * (rad - 0.018), d * (rad + 0.018)], [0.0035, 0.0035], "brass", 4)
		for q in 2 if k == 3 else 1:
			var a := r.randf() * TAU
			var p := Vector3(cos(a), 0, sin(a)) * rad
			var s: float = [0.034, 0.05, 0.06, 0.044, 0.095][k]
			var mat: String = ["copper", "bone", "verdigris", "clay", "stone_warm"][k]
			tm.blob(p, Vector3.ONE * s, mat, 16, 10)
			if k == 4:
				for w in 3:
					tm.push(Transform3D(Basis(Vector3(1, 0, 0.4).normalized(), 0.4), p))
					_ring(tm, 0, 0.13 + w * 0.02, 0.005, "brass", 28)
					tm.pop()
			if k == 2:
				tm.blob(p + Vector3(0.1, 0.03, 0.02), Vector3.ONE * 0.018, "bone", 8, 6)
				tm.tube([p, p + Vector3(0.1, 0.03, 0.02)], [0.003, 0.003], "brass", 4)
		tm.pop()
	for k in 3:      # hung from the beams
		var a := TAU * k / 3.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		J.beam(tm, c + d * 0.14 + Vector3(0, 0.03, 0), c + d * 1.42 + Vector3(0, 0.03, 0), 0.02, 0.012, "brass", k, {"arris": 0.003, "parts": 1})
		tm.tube([c + d * 0.88 + Vector3(0, 0.03, 0), c + d * 0.88 + Vector3(0, 0.75, 0)], [0.005, 0.005], "iron", 4)


## The sky in brass on dark cloth, and round it the moon through its month.
static func star_floor(tm: TownMesh, y: float) -> void:
	tm.push_at(Vector3(0, y, 0))
	J.slab(tm, J.disc(1.55, 40), 0.0, 0.007, "cloth_blue", 1, 0.002)
	for rad: float in [1.55, 1.27]:
		_ring(tm, 0.007, rad, 0.009, "brass")
	for k in 12:
		var a := TAU * k / 12.0
		var c := Vector2(cos(a), sin(a)) * 1.41
		J.slab(tm, Transform2D(0.0, c) * J.disc(0.085, 18), 0.005, 0.011, "paint_black", k, 0.001)
		var lit := PackedVector2Array()      # the lit part: from the edge to a curve that wanders across
		var phase := cos(a)
		for q in 9:
			var b := -PI / 2 + PI * q / 8.0
			lit.append(c + Vector2(cos(b) * 0.082 * (1.0 if a < PI else -1.0), sin(b) * 0.082))
		for q in range(7, 0, -1):
			var b := -PI / 2 + PI * q / 8.0
			lit.append(c + Vector2(cos(b) * 0.082 * phase * (1.0 if a < PI else -1.0) * 0.96, sin(b) * 0.082))
		if absf(phase - 1.0) > 0.05:
			J.slab(tm, lit, 0.009, 0.015, "bone", k, 0.001)
	var r := J.dice(4242)
	var signs := [      # a gate, a boar, a lantern, a hand
		[[-0.75, -0.2], [-0.72, -0.62], [-0.5, -0.8], [-0.28, -0.62], [-0.25, -0.2]], [[0.15, -0.75], [0.4, -0.88], [0.72, -0.72], [0.88, -0.45], [0.62, -0.4], [0.35, -0.45], [0.15, -0.75]],
		[[0.5, 0.1], [0.72, 0.28], [0.7, 0.6], [0.5, 0.78], [0.3, 0.6], [0.28, 0.28], [0.5, 0.1]], [[-0.7, 0.2], [-0.55, 0.5], [-0.75, 0.72], [-0.55, 0.5], [-0.42, 0.82], [-0.55, 0.5], [-0.2, 0.75], [-0.38, 0.4], [-0.1, 0.42]]]
	for s: Array in signs:
		for k in s.size():
			var p := Vector3(s[k][0], 0.011, s[k][1]) * Vector3(1.15, 1, 1.15)
			_star(tm, p, r.randf_range(0.06, 0.09), r.randf(), "bone")
			if k > 0:
				tm.tube([Vector3(s[k - 1][0] * 1.15, 0.009, s[k - 1][1] * 1.15), p], [0.007, 0.007], "brass", 4)
	for k in 46:
		var d := Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * 1.18
		_star(tm, Vector3(d.x, 0.009, d.y), r.randf_range(0.014, 0.032), r.randf(), "bone")
	tm.pop()


static func _star(tm: TownMesh, p: Vector3, s: float, turn: float, mat: String) -> void:
	var out := PackedVector2Array()
	for k in 8:
		out.append(Vector2(p.x, p.z) + Vector2.from_angle(turn + TAU * k / 8.0) * (s if k % 2 == 0 else s * 0.36))
	J.slab(tm, out, p.y - 0.004, p.y + 0.004, mat, 1, 0.001)


# ---------------------------------------------------------------- the windmill

## A great wooden wheel lying flat, cogs on its underside.
static func crown_wheel(tm: TownMesh, c: Vector3, rad: float) -> void:
	tm.push_at(c)
	J.turned(tm, Vector3.ZERO, [Vector2(rad * 0.8, -0.055), Vector2(rad, -0.055), Vector2(rad + 0.01, 0), Vector2(rad, 0.055), Vector2(rad * 0.8, 0.055), Vector2(rad * 0.8, -0.055)], 36, "wood_dark")
	for s: float in [-1.0, 1.0]:      # two pairs of arms clasp the shaft
		J.beam(tm, Vector3(s * 0.17, 0.01, -rad * 0.86), Vector3(s * 0.17, 0.01, rad * 0.86), 0.1, 0.1, "timber", 30 + int(s), {"arris": 0.02})
		J.beam(tm, Vector3(-rad * 0.86, 0.06, s * 0.17), Vector3(rad * 0.86, 0.06, s * 0.17), 0.1, 0.09, "timber", 34 + int(s), {"arris": 0.02})
	for k in 40:
		var a := TAU * k / 40.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.push(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), d * rad * 0.9 - Vector3(0, 0.105, 0)))
		J.plank(tm, Vector3.ZERO, Vector3(0.07, 0.11, 0.05), "wood", k % 5, {"arris": 0.01, "parts": 1})
		if k % 5 == 0:
			tm.blob(Vector3(0, 0.165, 0), Vector3(0.018, 0.012, 0.018), "iron", 6, 4)
		tm.pop()
	tm.pop()


## Takes its turning off the crown wheel's cogs and winds the sacks up from below. Runs out along `yaw`.
static func hoist(tm: TownMesh, c: Vector3, yaw: float, rad: float, reach: float, y: float) -> void:
	tm.push_at(c, yaw)
	var z := rad * 0.9
	for e: float in [-0.12, 0.12]:      # the lantern pinion: two discs and their rounds
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.33, z + e)))
		J.turned(tm, Vector3.ZERO, [Vector2(0, -0.02), Vector2(0.19, -0.02), Vector2(0.19, 0.02), Vector2(0, 0.02)], 16, "wood")
		tm.pop()
	for k in 8:
		var d := Vector3(cos(TAU * k / 8.0), sin(TAU * k / 8.0), 0) * 0.155
		tm.tube([d + Vector3(0, -0.33, z - 0.12), d + Vector3(0, -0.33, z + 0.12)], [0.02, 0.02], "wood_dark", 6)
	tm.tube([Vector3(0, -0.33, z - 0.2), Vector3(0, -0.33, reach)], [0.05, 0.05], "timber", 9)
	J.beam(tm, Vector3(0, 0.55, z - 0.19), Vector3(0, -0.42, z - 0.19), 0.1, 0.07, "wood_dark", 41)
	var drum := lerpf(z + 0.2, reach, 0.45)
	for q in 7:      # rope on it
		var pts := []
		for k in 13:
			pts.append(Vector3(cos(TAU * k / 12.0) * 0.066, -0.33 + sin(TAU * k / 12.0) * 0.066, drum - 0.08 + (q + k / 12.0) * 0.024))
		tm.tube(pts, W._radii(13, 0.012, 0.012), "rope", 5)
	tm.pop()
	var top := c + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0.066, -0.33, drum)
	tm.tube([top, Vector3(top.x, y + 0.92, top.z)], [0.012, 0.012], "rope", 6)
	# the sack that has just come up, its neck in the noose, over the flaps it came through
	W.sack(tm, Vector3(top.x, y + 0.13, top.z), 40, "sackcloth", 1.05)
	tm.push_at(Vector3(top.x, y, top.z), yaw)
	for s: float in [-1.0, 1.0]:
		for k in 3:
			J.plank(tm, Vector3(s * (0.055 + k * 0.105), 0.012, 0), Vector3(0.1, 0.024, 0.66), "timber_old", 50 + k + int(s), {"arris": 0.006, "parts": 2})
		for e: float in [-0.22, 0.22]:
			J.plank(tm, Vector3(s * 0.2, 0.029, e), Vector3(0.28, 0.008, 0.05), "iron", 3, {"parts": 1, "arris": 0.002})
	tm.pop()


## Where the grain waits: a tub round the shaft, full to the third hoop, a hole in its bottom.
static func grain_tub(tm: TownMesh, y: float) -> void:
	tm.push_at(Vector3(0, y, 0))
	for k in 18:
		var a := TAU * k / 18.0
		tm.push(Transform3D(Basis(Vector3.UP, a), Vector3(sin(a) * 0.48, 0.36, cos(a) * 0.48)))
		J.plank(tm, Vector3.ZERO, Vector3(0.166, 0.72 + 0.03 * sin(k * 2.3), 0.035), "wood", 60 + k, {"arris": 0.006, "parts": 2})
		tm.pop()
	for h: float in [0.1, 0.36, 0.62]:
		_ring(tm, h, 0.502, 0.011, "iron", 30)
	J.sheet(tm, 30, 6, "straw", Vector3.UP, Vector2(2.4, 0.5), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var rad := lerpf(0.12, 0.47, v)
		return Vector3(cos(a) * rad, 0.62 + 0.09 * (1.0 - v) + 0.03 * sin(a + 1.0) + 0.006 * sin(a * 17.0) * sin(v * 21.0), sin(a) * rad))
	tm.push(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.5), Vector3(0.2, 0.72, 0.24)))      # the scoop left in it
	J.turned(tm, Vector3(0, -0.06, 0), [Vector2(0, 0), Vector2(0.07, 0.01), Vector2(0.085, 0.1), Vector2(0.078, 0.1), Vector2(0.062, 0.02), Vector2(0, 0.012)], 12, "wood_dark")
	tm.tube([Vector3(0, 0.02, 0.08), Vector3(0, 0.1, 0.3)], [0.014, 0.017], "wood_dark", 6)
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.5, 0.75), Transform3D(Basis(), Vector3(0, 0.37, 0)), "wood")
	tm.pop()


## A worn stone up against the wall, half its furrows cut again, the tools where the miller put them down.
## In the frame of ring(): back to the wall, the room at +Z.
static func stone_dressing(tm: TownMesh) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.24), Vector3(0, 0.6, 0.06)))
	Guard._millstone(tm, 0.6, 0.17, J.dice(66))
	tm.pop()
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(s * 0.3, 0.04, 0.24), Vector3(0.12, 0.08, 0.2), "wood_dark", Vector3(0, s * 12.0, 0), false)
	for k in 9:
		tm.blob(Vector3(sin(k * 2.4) * 0.4, 0.008, 0.36 + 0.12 * cos(k * 1.7)), Vector3(0.022, 0.01, 0.016), "ancient_smooth", 5, 3)
	W.hammer(tm, Vector3(0.36, 0.03, 0.46), 60, Vector3(0, 0, 90))
	tm.add_shape(TownMesh.box_shape(Vector3(1.1, 1.2, 0.3)), Transform3D(Basis(), Vector3(0, 0.6, 0.1)), "stone")


## The brake: a hoop of poplar round the great wheel, a lever as long as a man to clamp it, a rope to hold it off.
static func brake(tm: TownMesh, p: Vector3, y: float) -> void:
	var pts := []
	for k in 25:
		var a := lerpf(-0.5, PI + 0.9, k / 24.0)
		pts.append(p + Vector3(cos(a) * 0.79, sin(a) * 0.79, 0.62))
	J.sweep(tm, PackedVector3Array(pts), 0.13, 0.045, "timber", 71, {"up": Vector3.BACK, "arris": 0.01})
	J.beam(tm, p + Vector3(0.95, -0.42, 0.62), p + Vector3(-1.5, -0.12, 0.62), 0.12, 0.1, "wood_dark", 72, {"arris": 0.02})
	tm.tube([p + Vector3(0.72, -0.38, 0.62), p + Vector3(0.75, -0.42, 0.62)], [0.03, 0.03], "iron", 6)
	var e := p + Vector3(-1.42, -0.13, 0.62)
	tm.tube([e, e + Vector3(0.01, -0.5, 0), Vector3(e.x, y + 1.05, e.z)], [0.014, 0.014, 0.014], "rope", 6)
	J.turned(tm, Vector3(e.x, y + 0.95, e.z), [Vector2(0.015, 0), Vector2(0.03, 0.03), Vector2(0.024, 0.09), Vector2(0.013, 0.12)], 9, "wood")


# ---------------------------------------------------------------- along the rail, where nobody walks

## Draws `what` with its back to the rail round the stairwell at `deg`, looking to the middle.
static func _by_rail(tm: TownMesh, y: float, r0: float, deg: float, off: float, what: Callable) -> void:
	var a := deg_to_rad(deg)
	tm.push(Transform3D(Basis(Vector3.UP, a + PI), Vector3(sin(a), 0, cos(a)) * (r0 - 0.1 - off) + Vector3(0, y, 0)))
	what.call()
	tm.pop()


## What she takes when she goes out to measure: everything twice, in the order it goes on.
static func kit_for_the_road(tm: TownMesh, y: float, r0: float, rng: RandomNumberGenerator) -> void:
	_by_rail(tm, y, r0, 108, 0.16, func() -> void: W.boots(tm, Vector3.ZERO, 10))
	_by_rail(tm, y, r0, 122, 0.16, func() -> void: W.boots(tm, Vector3.ZERO, -14))
	_by_rail(tm, y, r0, 141, 0.2, func() -> void: W.backpack(tm, Vector3.ZERO, 0, rng))
	_by_rail(tm, y, r0, 164, 0.2, func() -> void:
		W.bedroll(tm, Vector3(0, 0.0, 0), 90, "cloth_moss")
		W.bedroll(tm, Vector3(0.02, 0.22, 0), 84, "cloth_rust"))
	_by_rail(tm, y, r0, 190, 0.24, func() -> void:      # a chain of iron rods to measure with, folded
		J.plank(tm, Vector3(0, 0.13, 0), Vector3(0.62, 0.26, 0.34), "wood", 5, {"arris": 0.01})
		for k in 9:
			tm.tube([Vector3(-0.26, 0.275 + 0.006 * (k % 2), -0.12 + k * 0.03), Vector3(0.26, 0.275 + 0.006 * (k % 2), -0.105 + k * 0.03)], [0.006, 0.006], "iron", 5)
		W.dividers(tm, Vector3(0.12, 0.29, 0.02), 30))
	_by_rail(tm, y, r0, 214, 0.18, func() -> void: W.rope_coil(tm, Vector3.ZERO, 0.17, 5))
	_by_rail(tm, y, r0, 232, 0.08, func() -> void:      # snowshoes against the balusters
		for s: float in [-1.0, 1.0]:
			tm.push(Transform3D(Basis(Vector3.BACK, s * 0.12) * Basis(Vector3.RIGHT, -0.13), Vector3(s * 0.15, 0.36, 0.05)))
			var rim := []
			for k in 21:
				var a := TAU * k / 20.0
				rim.append(Vector3(cos(a) * 0.12 * (1.0 + 0.25 * sin(a)), sin(a) * 0.32 - (0.1 if k in [15] else 0.0), 0))
			tm.tube(rim, W._radii(21, 0.011, 0.011), "wood", 6)
			for k in 7:
				var h := -0.24 + k * 0.08
				var w := 0.12 * sqrt(maxf(1.0 - h * h / 0.1024, 0.0)) * (1.0 + 0.25 * h / 0.32)
				tm.tube([Vector3(-w, h, 0), Vector3(w, h + 0.05, 0)], [0.004, 0.004], "leather", 4)
				tm.tube([Vector3(-w, h + 0.05, 0.002), Vector3(w, h, 0.002)], [0.004, 0.004], "leather", 4)
			tm.pop())


## The wide drawers old maps lie flat in, one left open, and what was being compared.
static func plan_chest(tm: TownMesh, y: float, r0: float, rng: RandomNumberGenerator) -> void:
	_by_rail(tm, y, r0, 176, 0.36, func() -> void:
		J.plank(tm, Vector3(0, 0.36, 0), Vector3(1.12, 0.62, 0.6), "wood_dark", 81, {"arris": 0.01})
		J.plank(tm, Vector3(0, 0.695, 0), Vector3(1.22, 0.05, 0.68), "wood", 82, {"arris": 0.014})
		for k in 5:
			var out := 0.2 if k == 3 else 0.0
			J.plank(tm, Vector3(0, 0.12 + k * 0.118, 0.305 + out), Vector3(1.04, 0.102, 0.024), "wood", 83 + k, {"arris": 0.006, "parts": 2})
			if out > 0.0:
				tm.box(Vector3(0, 0.12 + k * 0.118 + 0.02, 0.29 + out * 0.5), Vector3(0.96, 0.03, out), "parchment", Vector3.ZERO, false)
			for s: float in [-0.32, 0.32]:
				tm.tube([Vector3(s - 0.05, 0.13 + k * 0.118, 0.32 + out), Vector3(s, 0.11 + k * 0.118, 0.345 + out), Vector3(s + 0.05, 0.13 + k * 0.118, 0.32 + out)], [0.006, 0.007, 0.006], "brass", 5)
		tm.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(-0.16, 0.7235, 0)))
		W.wall_sheet(tm, Vector3.ZERO, 0, Vector2(0.72, 0.52), "parchment", true, rng)
		tm.pop()
		W.dividers(tm, Vector3(-0.1, 0.73, 0.06), 40)
		W.book_stack(tm, Vector3(0.42, 0.72, -0.08), rng, 4)
		W.scroll(tm, Vector3(0.36, 0.745, 0.2), 15, 0.4)
		W.candle(tm, Vector3(-0.52, 0.72, -0.2), 0.15)
		tm.add_shape(TownMesh.box_shape(Vector3(1.2, 0.72, 0.66)), Transform3D(Basis(), Vector3(0, 0.36, 0)), "wood"))
	for a: float in [118.0, 232.0]:
		_by_rail(tm, y, r0, a, 0.16, func() -> void:      # rolls too long for the rack, stood in a jar
			J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.11, 0), Vector2(0.15, 0.12), Vector2(0.14, 0.32), Vector2(0.12, 0.4), Vector2(0.135, 0.43), Vector2(0.115, 0.43), Vector2(0.11, 0.38), Vector2(0, 0.36)], 16, "clay" if a < 200.0 else "verdigris")
			for k in 6:
				var d := Vector3(cos(k * 1.05), 0, sin(k * 1.05))
				tm.tube([d * 0.05 + Vector3(0, 0.1, 0), d * 0.13 + Vector3(0, 0.78 + 0.11 * (k % 3), 0)], [0.026, 0.026], "parchment", 8))


## A reading couch for one who sleeps by day, and a table of lenses.
static func star_corner(tm: TownMesh, y: float, r0: float, rng: RandomNumberGenerator) -> void:
	_by_rail(tm, y, r0, 160, 0.3, func() -> void:
		J.plank(tm, Vector3(0, 0.2, 0), Vector3(1.05, 0.08, 0.5), "wood_dark", 91, {"arris": 0.02})
		for sx: float in [-0.45, 0.45]:
			for sz: float in [-0.18, 0.18]:
				J.turned(tm, Vector3(sx, 0, sz), [Vector2(0.03, 0), Vector2(0.035, 0.05), Vector2(0.02, 0.09), Vector2(0.03, 0.17)], 8, "wood_dark")
		J.cushion(tm, Vector3(0, 0.29, 0), Vector3(1.0, 0.14, 0.46), "cloth_wine", 5)
		J.cushion(tm, Vector3(-0.38, 0.41, 0.0), Vector3(0.26, 0.2, 0.4), "cloth_gold", 6)
		W.open_book(tm, Vector3(0.18, 0.38, 0.02), 12, 0.9, "book_blue")
		tm.add_shape(TownMesh.box_shape(Vector3(1.05, 0.42, 0.5)), Transform3D(Basis(), Vector3(0, 0.21, 0)), "wood"))
	_by_rail(tm, y, r0, 212, 0.2, func() -> void: W.book_stack(tm, Vector3.ZERO, rng, 8))
	_by_rail(tm, y, r0, 118, 0.2, func() -> void:
		W.basket(tm, Vector3.ZERO, "scrolls", rng, 1.0))


static func sacks(tm: TownMesh, y: float, r0: float) -> void:
	for k in 6:
		_by_rail(tm, y, r0, 118.0 + k * 21.0, 0.26 + 0.05 * (k % 2), func() -> void: W.sack(tm, Vector3.ZERO, k * 47.0, "sackcloth", 0.95 + 0.1 * (k % 3), k == 4))
	for k in 2:
		_by_rail(tm, y, r0, 129.0 + k * 21.0, 0.3, func() -> void: W.sack(tm, Vector3(0, 0.44, 0), k * 80.0 + 20.0, "sackcloth", 0.9))
