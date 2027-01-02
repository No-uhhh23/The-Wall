extends RefCounted
## A home built round a giant dead tree (steading.gd, kind "tree"): eight crooked panels of timber and limed clay, a roof of
## split shakes that leans on the trunk and lets it out, and in the hollow of the tree the family's shelves. The roots
## run over the floor and out under the walls.
## Origin: middle of the room, on its floor; +Z out of the door. Steading.draw() and finish() call it.

const S := preload("res://scripts/outpost/reach/places/steading.gd")
const Kit := S.Kit
const J := S.J
const W := S.W
const F := S.F

const R := 3.0           # from the middle to the inside of a wall
const THICK := 0.13
const EAVE := 2.60
const PEAK := 5.0       # where the roof meets the tree
const TREE := Vector3(0.0, 0.0, -0.40)
const HIGH := 8.4        # where it broke
const STOVE := Vector3(2.28, 0.0, 0.0)


static func _noise(seed_value: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.5
	n.fractal_octaves = 2
	return n


## The trunk, seen from its middle: how thick it is this way at this height.
static func _girth(a: float, y: float, n: FastNoiseLite) -> float:
	var g := lerpf(0.90, 0.52, clampf(y / HIGH, 0.0, 1.0)) + 0.60 * exp(-maxf(y + 0.1, 0.0) * 2.3) * (0.55 + 0.45 * sin(a * 7.0 + 0.8))
	g += 0.16 * exp(-pow((y - 5.6) / 0.5, 2.0)) * maxf(0.0, sin(a * 2.0 - 0.4)) + 0.12 * exp(-pow((y - 7.0) / 0.4, 2.0)) * maxf(0.0, sin(a * 2.0 + 2.2))      # where boughs were
	var w := a + 0.16 * y + 0.10 * n.get_noise_2d(y * 1.3, 11.0)      # it grew with a twist
	g *= 1.0 + 0.085 * sin(w * 4.0) + 0.05 * sin(w * 9.0 + 1.0) + 0.16 * n.get_noise_3d(sin(a) * 2.4, y * 0.9, cos(a) * 2.4)
	# furrows, deep and none of them straight
	var f := w * 21.0 + 3.2 * n.get_noise_3d(sin(a) * 2.5, y * 0.8, cos(a) * 2.5)
	var f2 := w * 43.0 + 4.0 * n.get_noise_3d(sin(a) * 3.0 + 30.0, y * 1.1, cos(a) * 3.0)
	return g - 0.050 * pow(0.5 + 0.5 * sin(f), 3.0) - 0.020 * pow(0.5 + 0.5 * sin(f2), 2.0)


static func _core(y: float) -> Vector3:
	return TREE + Vector3(0.16 * sin(y * 0.55) + 0.62 * pow(maxf(y - 4.6, 0.0) / 3.8, 1.4), y, 0.12 * sin(y * 0.4 + 1.0) - 0.10 - 0.30 * maxf(y - 4.6, 0.0) / 3.8)


static func draw(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value * 41 + 5)
	var n := _noise(seed_value)
	var was := {}
	for key: String in ["croft_wash", "clay_daub", "earth_floor"]:
		was[key] = tm._surf(key).v.size()
	var wood := {}
	for key: String in S.HANDLED:
		wood[key] = tm._surf(key).v.size()
	var holes := {0: [[-0.74, 0.74, -0.2, 2.18]], 1: [[-0.36, 0.36, 1.10, 1.72]], 7: [[-0.36, 0.36, 1.10, 1.72]], 4: [[-0.42, 0.42, 1.12, 1.74]]}
	var before := {}
	for key: String in tm._surfaces:
		before[key] = tm._surfaces[key].v.size()
	# inside
	for k in 8:
		_side(tm, k)
		_daub(tm, holes.get(k, []), 0.0, Vector3.FORWARD, n, k)
		_frame(tm, holes.get(k, []), -0.035, seed_value + k * 10, r, false)
		tm.pop()
	S._floor(tm, R + 0.2, R + 0.2, seed_value, [[0.0, 2.4, 0.85], [STOVE.x - 0.9, 0.0, 0.6]], true)
	_rafters(tm, r, seed_value)
	_things(tm, r, seed_value)
	S._settle(tm, was, -99.0, R, false)
	S._handle(tm, wood)
	_stove(tm, r, n)
	# outside
	tm.weather()
	for k in 8:
		_side(tm, k)
		var own := {"croft_wash": tm._surf("croft_wash").v.size()}
		_daub(tm, holes.get(k, []), THICK, Vector3.BACK, n, k + 20)
		S._settle(tm, own, -99.0)
		_frame(tm, holes.get(k, []), THICK + 0.03, seed_value + k * 10 + 5, r, true)
		if k != 0:
			for h: Array in holes.get(k, []):
				_window(tm, h, seed_value + k, r)
			tm.add_shape(TownMesh.box_shape(Vector3(2.6, 2.7, 0.2)), Transform3D(Basis(), Vector3(0, 1.1, THICK * 0.5)), "wood")
		else:
			for sx: float in [-1.0, 1.0]:
				tm.add_shape(TownMesh.box_shape(Vector3(0.5, 2.7, 0.2)), Transform3D(Basis(), Vector3(sx * 1.0, 1.1, THICK * 0.5)), "wood")
		for q in 7:      # it stands on field stones
			var x := (q - 3) * 0.40 + r.randfn(0, 0.03)
			S._stone(tm, Vector3(x, -0.06, 0.10 + r.randfn(0, 0.02)), Vector3(r.randf_range(0.38, 0.46), r.randf_range(0.20, 0.27), 0.42), Vector3(r.randfn(0, 4), r.randfn(0, 9), r.randfn(0, 3)), 4)
		tm.pop()
	_side(tm, 0)
	J.plank(tm, Vector3(0, 2.20, THICK * 0.5), Vector3(1.5, 0.30, 0.10), "timber_old", seed_value + 97)
	tm.pop()
	_roof(tm, r, n, seed_value)
	tm.weather(false)
	_sag(tm, before)
	_tree(tm, r, n, seed_value)
	_outside(tm, r, seed_value)


## The years have pulled at it: one side has sunk, the eaves wander, the posts lean. The doorway has been kept true.
static func _sag(tm: TownMesh, before: Dictionary) -> void:
	var back := tm.xf.affine_inverse()
	for key: String in tm._surfaces:
		var v: PackedVector3Array = tm._surfaces[key].v
		for i in range(before.get(key, 0), v.size()):
			var p := back * v[i]
			var free := 1.0 - smoothstep(1.9, 2.5, p.z) * (1.0 - smoothstep(0.85, 1.25, absf(p.x))) * (1.0 - smoothstep(2.25, 2.7, p.y))
			var high := smoothstep(0.5, 2.5, p.y) * free
			var out := smoothstep(0.8, 3.4, Vector2(p.x, p.z).length())
			var a := atan2(p.x, p.z)
			p.y += high * out * (-0.20 * smoothstep(0.1, 1.0, sin(a - 2.6)) + 0.045 * sin(a * 3.0 + 1.0) + 0.02 * sin(a * 7.0))
			p.x += high * 0.085
			p.z -= high * 0.03
			v[i] = tm.xf * p
		tm._surfaces[key].v = v


## Into the frame of one of the eight sides: x along it, y up, +Z out, 0 at the inside of the wall.
static func _side(tm: TownMesh, k: int) -> void:
	var a := TAU * k / 8.0
	tm.push_at(Vector3(sin(a) * R, 0, cos(a) * R), rad_to_deg(a))


static func _half(z: float) -> float:
	return (R + z) * tan(PI / 8.0)


static func _daub(tm: TownMesh, holes: Array, z: float, face: Vector3, n: FastNoiseLite, k: int) -> void:
	var w := _half(z) + 0.02
	var parts := [[-w, w, -0.1, EAVE]]
	if not holes.is_empty():
		var h: Array = holes[0]
		parts = [[-w, h[0], -0.1, EAVE], [h[1], w, -0.1, EAVE], [h[0], h[1], h[3], EAVE]]
		if h[2] > 0.0:
			parts.append([h[0], h[1], -0.1, h[2]])
	for p: Array in parts:
		J.sheet(tm, maxi(3, int((p[1] - p[0]) / 0.13)), maxi(3, int((p[3] - p[2]) / 0.13)), "croft_wash", face, Vector2.ONE, func(u: float, v: float) -> Vector3:
			var x := lerpf(p[0], p[1], u)
			var y := lerpf(p[2], p[3], v)
			return Vector3(x, y, z + 0.035 * n.get_noise_3d(x * 3.0, y * 3.0, k * 7.0) + 0.012 * n.get_noise_3d(x * 11.0, y * 11.0, k * 7.0)))


## The timbers of a side: sill, plate, rail, a brace as it grew. The posts stand in the corners.
static func _frame(tm: TownMesh, holes: Array, z: float, sd: int, r: RandomNumberGenerator, out: bool) -> void:
	var w := _half(z)
	var wood := "timber_old"
	var door: bool = not holes.is_empty() and holes[0][2] < 0.0
	J.beam(tm, Vector3(-w, EAVE - 0.07, z), Vector3(w, EAVE - 0.07 + r.randfn(0, 0.02), z), 0.13, 0.17, wood, sd)
	if not door:
		J.beam(tm, Vector3(-w, 0.13, z), Vector3(w, 0.13, z), 0.14, 0.18, wood, sd + 1)
		var rail: float = 1.02 if not holes.is_empty() else 1.02 + r.randfn(0, 0.05)
		J.beam(tm, Vector3(-w, rail, z), Vector3(w, rail + r.randfn(0, 0.02), z), 0.10, 0.12, wood, sd + 2)
		if holes.is_empty():
			var s := 1.0 if sd % 20 < 10 else -1.0
			Kit.limb(tm, [Vector3(-s * w * 0.92, 0.2, z), Vector3(-s * w * r.randf_range(0.2, 0.6), 0.62 + r.randfn(0, 0.12), z), Vector3(s * w * r.randf_range(0.0, 0.4), 1.35 + r.randfn(0, 0.12), z), Vector3(s * w * 0.72, EAVE - 0.14, z)], 0.062, 0.05, wood, sd + 3, 8, 0.12, 0.4)
	for h: Array in holes:
		for x: float in [h[0] - 0.05, h[1] + 0.05]:
			J.beam(tm, Vector3(x, 0.02 if door else 1.0, z), Vector3(x + r.randfn(0, 0.008), EAVE - 0.1, z), 0.12, 0.12, wood, sd + 4 + int(x * 9.0), {"up": Vector3.BACK})
		J.beam(tm, Vector3(h[0] - 0.1, h[3] + 0.06, z), Vector3(h[1] + 0.1, h[3] + 0.05, z), 0.12, 0.13, wood, sd + 7)
	if door and out:
		J.beam(tm, Vector3(-1.05, 2.30, z + 0.07), Vector3(1.05, 2.32, z + 0.07), 0.24, 0.20, wood, sd + 9)
	# the post on this side's right hand, half of it in each
	var c := Vector3((R + z) * tan(PI / 8.0), 0, z)
	Kit.limb(tm, [c + Vector3(0, -0.12, 0), c + Vector3(r.randfn(0, 0.025), 0.9, 0), c + Vector3(r.randfn(0, 0.025), 1.7, 0), c + Vector3(0, EAVE + 0.06, 0)], 0.105, 0.088, wood, sd + 8, 10, 0.14, 0.5, 0.15)


static func _window(tm: TownMesh, h: Array, sd: int, r: RandomNumberGenerator) -> void:
	var w: float = h[1] - h[0]
	J.beam(tm, Vector3(h[0] - 0.16, h[2] - 0.02, THICK * 0.5 + 0.03), Vector3(h[1] + 0.16, h[2] - 0.03, THICK * 0.5 + 0.03), 0.30, 0.055, "timber_old", sd + 31)
	for k in 3:
		var x := lerpf(h[0], h[1], (k + 1) / 4.0) + r.randfn(0, 0.012)
		Kit.limb(tm, [Vector3(x, h[2] - 0.02, 0.06), Vector3(x + r.randfn(0, 0.02), (h[2] + h[3]) * 0.5, 0.06), Vector3(x + r.randfn(0, 0.01), h[3] + 0.03, 0.06)], 0.014, 0.011, "timber_old", sd + 40 + k, 6, 0.15, 0.4)
	Kit.limb(tm, [Vector3(h[0] - 0.02, (h[2] + h[3]) * 0.5 + 0.03, 0.06), Vector3(0, (h[2] + h[3]) * 0.5, 0.072), Vector3(h[1] + 0.02, (h[2] + h[3]) * 0.5 + 0.02, 0.06)], 0.012, 0.011, "timber_old", sd + 44, 6, 0.15, 0.4)
	for sx: float in [-1.0, 1.0]:      # shutters, each of two boards and two battens, one of them never quite open
		var open := deg_to_rad(r.randf_range(8, 30))
		tm.push(Transform3D(Basis(Vector3.UP, -sx * open), Vector3(h[0] - 0.02 if sx < 0.0 else h[1] + 0.02, 0, THICK + 0.10)))
		for b in 2:
			J.plank(tm, Vector3(sx * (w * 0.125 + b * w * 0.255 + 0.01), (h[2] + h[3]) * 0.5 + r.randfn(0, 0.008), 0), Vector3(w * 0.245, h[3] - h[2] + 0.06, 0.024), "timber_old", sd + 50 + b + int(sx) * 3, {"arris": 0.008, "rough": 0.006})
		for y: float in [h[2] + 0.11, h[3] - 0.11]:
			J.plank(tm, Vector3(sx * w * 0.25, y, 0.022), Vector3(w * 0.46, 0.06, 0.02), "timber_old", sd + 60 + int(y * 9.0) + int(sx), {"arris": 0.006, "rough": 0.004})
		tm.pop()


static func _roof_at(a: float, d: float, lift := 0.0) -> Vector3:
	var t := clampf((d - 0.5) / (R - 0.5), 0.0, 1.5)
	return Vector3(sin(a) * d, lerpf(PEAK, EAVE + 0.02, minf(t, 1.0)) - maxf(t - 1.0, 0.0) * 1.25 - 0.16 * sin(minf(t, 1.0) * PI) + lift, cos(a) * d)


static func _rafters(tm: TownMesh, r: RandomNumberGenerator, seed_value: int) -> void:
	# boards on poles; the poles lean on the tree
	for k in 8:
		var a := TAU * k / 8.0
		J.sheet(tm, 6, 8, "house_wood", Vector3(sin(a) * -0.6, -0.8, cos(a) * -0.6), Vector2(2.4, 3.6), func(u: float, v: float) -> Vector3:
			var d := lerpf(0.42, R + 0.14, v)
			var p := _roof_at(a, d)
			return p + Vector3(cos(a), 0, -sin(a)) * lerpf(-1.0, 1.0, u) * d * tan(PI / 8.0))
		for e: Array in [[PI / 8.0, 0.066, 1.0 / cos(PI / 8.0)], [0.0, 0.05, 1.0]]:
			var b: float = a + e[0]
			var side := Vector3(cos(b), 0, -sin(b))
			var pts := []
			for q in 5:
				var d := lerpf(0.62, R + 0.02, q / 4.0)
				var p := _roof_at(0.0, d, -0.055)
				pts.append(Vector3(sin(b) * d * e[2], p.y, cos(b) * d * e[2]) + side * (r.randfn(0, 0.035) if q in [1, 2, 3] else 0.0))
			Kit.limb(tm, pts, e[1], e[1] * 1.1, "timber_old", seed_value + k * 13 + int(e[1] * 100.0), 8, 0.14, 0.6)
	for k in 8:      # short ties from post to post, good for hanging things on
		if k in [2, 6]:
			var z := 1.25 if k == 2 else -1.35
			Kit.limb(tm, [Vector3(-2.75, EAVE - 0.02, z), Vector3(-0.9, EAVE + 0.07, z + 0.05), Vector3(0.9, EAVE + 0.05, z - 0.04), Vector3(2.75, EAVE - 0.02, z)], 0.075, 0.065, "timber_old", seed_value + 70 + k, 9, 0.14, 0.6)


static func _roof(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite, seed_value: int) -> void:
	# split shakes, each from another log, laid from the eaves up
	const ROWS := 9
	for k in 8:
		var a := TAU * k / 8.0
		tm.push(Transform3D(Basis(Vector3.UP, a), Vector3.ZERO))
		J.sheet(tm, 4, 6, "house_wood_dark", Vector3(0, 0.8, 0.6), Vector2(2, 3), func(u: float, v: float) -> Vector3:
			var d := lerpf(0.42, R + 0.52, v)
			return _roof_at(0.0, d, 0.05) + Vector3(lerpf(-1.0, 1.0, u) * d * tan(PI / 8.0), 0, 0))
		for row in ROWS:
			var d1 := lerpf(R + 0.66, 0.95, float(row) / (ROWS - 1))      # the lower end
			var lower := _roof_at(0.0, d1, 0.0)
			var upper := _roof_at(0.0, maxf(d1 - 0.52, 0.3), 0.0)
			var half := d1 * tan(PI / 8.0)
			var x := -half - 0.03
			while x < half:
				var w := r.randf_range(0.13, 0.27)
				var m := x + w * 0.5
				x += w + 0.006
				if absf(m) > half + 0.02 or row > 0 and r.randf() < 0.022:      # one is missing here and there
					continue
				var slip := r.randfn(0, 0.03) + (0.12 if r.randf() < 0.05 else 0.0)
				var down := (lower - upper).normalized()
				var up := Vector3(0, -down.z, down.y) * -1.0
				var crook := r.randfn(0, 0.022)
				J.beam(tm, upper + Vector3(m * 0.93 if row == 0 else m, 0, 0) + up * 0.085, lower + Vector3(m + crook, 0, 0) + down * slip + up * (0.125 + absf(r.randfn(0, 0.012))), w, r.randf_range(0.018, 0.030), "timber_old", r.randi() % 9000, {"up": up, "arris": 0.007, "rough": 0.007})
		tm.pop()
	for k in 8:      # poles on the corners hold them down, made fast with withies
		var b := TAU * (k + 0.5) / 8.0
		var out := 1.0 / cos(PI / 8.0)
		var pts := []
		for q in 5:
			var d := lerpf(0.70, R + 0.72, q / 4.0)
			var p := _roof_at(0.0, d, 0.20)
			pts.append(Vector3(sin(b) * d * out, p.y, cos(b) * d * out) + Vector3(cos(b), 0, -sin(b)) * r.randfn(0, 0.03))
		Kit.limb(tm, pts, 0.050, 0.064, "timber_old", seed_value + 300 + k, 8, 0.16, 0.6)
	J.sheet(tm, 48, 5, "roof_moss", Vector3.UP, Vector2(6, 0.55), func(u: float, v: float) -> Vector3:      # moss packed in where the tree goes out
		var a := u * TAU
		var q := lerpf(_girth(a, PEAK, n) - 0.06, _girth(a, PEAK, n) + 0.22 + 0.16 * n.get_noise_2d(sin(a) * 3.0, cos(a) * 3.0 + 50.0), v)
		var c := _core(PEAK)
		var x := c.x + sin(a) * q
		var z := c.z + cos(a) * q
		return Vector3(x, _roof_at(0.0, Vector2(x, z).length()).y + 0.15 + 0.10 * sqrt(maxf(1.0 - v * v, 0.0)) + 0.03 * n.get_noise_2d(x * 9.0, z * 9.0), z))
	for k in 8:
		var a0 := TAU * (k - 0.5) / 8.0
		var a1 := TAU * (k + 0.5) / 8.0
		var out := 1.0 / cos(PI / 8.0)
		var pts := PackedVector3Array()
		for a: float in [a0, a1]:
			for d: float in [0.5, R + 0.6]:
				var p := _roof_at(0.0, d)
				pts.append(Vector3(sin(a) * d * out, p.y + 0.16, cos(a) * d * out))
				pts.append(Vector3(sin(a) * d * out, p.y, cos(a) * d * out))
		tm.add_shape(TownMesh.hull_shape(pts), Transform3D.IDENTITY, "wood")


# ---------------------------------------------------------------- hollow things

## Everything drawn in `key` since `from`: its picture moved and scaled. (Grain keeps its number: whole 64s of x.)
static func _picture(tm: TownMesh, key: String, from: int, move: Vector2, scale := 1.0) -> void:
	var uv: PackedVector2Array = tm._surf(key).uv
	for i in range(from, uv.size()):
		var b := floorf(uv[i].x / 64.0) * 64.0
		uv[i] = Vector2(b + (uv[i].x - b) * scale, uv[i].y * scale) + move
	tm._surf(key).uv = uv


## A round thing one can look into: the skin of it, an opening, the thickness at its edge and the hollow behind.
## girth.call(a, y): how far out; mid.call(y): its middle; hole: [angle, low, high]; gap.call(t, side): half the width of
## the opening in radians, t 0 to 1 up it, side -1 or 1.
static func _hollow(tm: TownMesh, y0: float, y1: float, rows: int, sides: int, mid: Callable, girth: Callable, hole: Array, gap: Callable, skin: String, inner: String, deep: float, uv_at: Callable, swell: Callable) -> void:
	var low: float = hole[1]
	var high: float = hole[2]
	var half := func(y: float, side: float) -> float:
		var t := (y - low) / (high - low)
		return 0.0 if t <= 0.0 or t >= 1.0 else float(gap.call(t, side))
	var at := func(a: float, y: float, k: float) -> Vector3:
		return (mid.call(y) as Vector3) + Vector3(sin(a), 0, cos(a)) * float(girth.call(a, y)) * k
	var ys := []
	for q in rows + 1:
		var y := lerpf(y0, y1, pow(float(q) / rows, 1.2))
		if y < low - 0.02 or y > high + 0.02:
			ys.append(y)
	const STEPS := 26
	const NEAR := 9
	const WIDE := 0.95
	for q in STEPS + 1:      # enough rows where the opening bends
		ys.append(lerpf(low, high, 0.5 - 0.5 * cos(PI * q / STEPS)))
	ys.sort()
	# its own surface swells round the opening and turns in: [how far from the edge, how far out, both at their most]
	const LIP := [[0.0, -2.9], [0.0, -0.8], [0.015, 0.35], [0.05, 0.85], [0.11, 1.0], [0.20, 0.80], [0.33, 0.42], [0.52, 0.14], [0.76, 0.02], [1.0, 0.0]]
	var p := []
	var uv := []
	for y: float in ys:
		var row := []
		var pic := []
		for k in sides + 1:
			var side := 1.0 if k <= NEAR else -1.0
			var j := mini(k, sides - k)
			var a := lerpf(WIDE, TAU - WIDE, float(k - NEAR) / (sides - 2 * NEAR))
			var out := 0.0
			if j <= NEAR:
				var g: float = half.call(y, side)
				a = side * lerpf(g, WIDE, LIP[j][0]) + (TAU if side < 0.0 else 0.0)
				out = (LIP[j][1] * float(swell.call(y, side)) if j > 0 else -0.25 * float(girth.call(hole[0], y))) * smoothstep(0.0, 0.10, g)
			a += hole[0]
			var c: Vector3 = mid.call(y)
			row.append(c + Vector3(sin(a), 0, cos(a)) * (float(girth.call(a, y)) + out))
			var at_: Vector2 = uv_at.call(a, y)
			if j < 5 and skin == "croft_wash" and y > low and y < high:      # black from the smoke, and less so further out
				at_ = at_.lerp(Vector2(100.0, 1.6), [1.0, 1.0, 1.0, 1.0, 0.5][j])
			pic.append(at_ + Vector2(0, out * 0.8 if skin != "croft_wash" else 0.0))
		p.append(row)
		uv.append(pic)
	var m := []
	for q in ys.size():
		var row := []
		for k in sides + 1:
			var left: Vector3 = p[q][k - 1] if k > 0 else p[q][0]
			var right: Vector3 = p[q][k + 1] if k < sides else p[q][sides]
			if k in [0, sides] and (p[q][0] as Vector3).distance_to(p[q][sides]) < 0.01:
				left = p[q][sides - 1]
				right = p[q][1]
			var du: Vector3 = right - left
			var dv: Vector3 = p[mini(q + 1, ys.size() - 1)][k] - p[maxi(q - 1, 0)][k]
			row.append(du.cross(dv).normalized())
		m.append(row)
	var clay := skin == "croft_wash"
	for q in ys.size() - 1:
		for k in sides:
			var j := mini(k, sides - 1 - k)
			if j < 3 and ys[q] > low - 0.01 and ys[q + 1] < high + 0.01:      # what is turned in is dark: rot, or soot
				var pic := []
				for e: Array in [[k, q], [k + 1, q], [k + 1, q + 1], [k, q + 1]]:
					var deep_in := float(mini(e[0], sides - e[0]))
					var y: float = ys[e[1]]
					pic.append(Vector2(100.0 + y - (low + high) * 0.5, 1.22 + 0.06 * deep_in) if clay else Vector2(TownMesh.SOLID_WOOD + 20.0 + y * 1.7, deep_in * 0.10))
				tm.quad(p[q][k], p[q][k + 1], p[q + 1][k + 1], p[q + 1][k], skin if clay else inner, pic, [m[q][k], m[q][k + 1], m[q + 1][k + 1], m[q + 1][k]])
				continue
			tm.quad(p[q][k], p[q][k + 1], p[q + 1][k + 1], p[q + 1][k], skin, [uv[q][k], uv[q][k + 1], uv[q + 1][k + 1], uv[q + 1][k]], [m[q][k], m[q][k + 1], m[q + 1][k + 1], m[q + 1][k]])
	J.sheet(tm, 30, 14, inner, Vector3(sin(hole[0]), 0, cos(hole[0])), Vector2(3.0, high - low + 0.5), func(u: float, v: float) -> Vector3:      # the hollow
		var a: float = hole[0] + PI + lerpf(-PI, PI, u) * 0.97
		var y := lerpf(low - 0.12, high + float(hole[3]), v)
		return at.call(a, y, deep * minf(1.0, sqrt(7.0 * minf(v, 1.0 - v)))))


static func _tree(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite, seed_value: int) -> void:
	var hole := [0.24, 0.30, 2.42, 0.15]
	var split := func(t: float, side: float) -> float:      # wide where the rot sat, and a crack at the top
		var w := 0.64 * pow(t, 0.38) * pow(1.0 - t, 0.85) * 1.55
		return maxf(w * (1.0 + 0.75 * n.get_noise_2d(t * 5.0, side * 20.0)), 0.012)
	var girth := func(a: float, y: float) -> float: return _girth(a, y, n) * (1.0 if y < HIGH - 1.0 else 1.0 - 0.10 * (y - HIGH + 1.0))
	var g := TownMesh.SOLID_WOOD
	tm.weather()
	var wood := "timber_old"
	_hollow(tm, -0.35, HIGH, 44, 104, _core, girth, hole, split, wood, "house_wood_dark", 0.80, func(a: float, y: float) -> Vector2: return Vector2(g + 4.0 + y * 1.7, fposmod(a, TAU) * 2.1), func(y: float, side: float) -> float: return maxf(0.02, 0.085 + 0.13 * n.get_noise_2d(y * 2.6, side * 40.0)))
	# the top, where it broke: splinters as long as an arm
	for k in 15:
		var a := TAU * k / 15.0 + r.randfn(0, 0.1)
		var q: float = girth.call(a, HIGH) * r.randf_range(0.45, 0.94)
		var c := _core(HIGH) + Vector3(sin(a) * q, -0.25, cos(a) * q)
		var long := r.randf_range(0.5, 1.5) * (1.0 if sin(a) > -0.2 else 0.6)
		Kit.limb(tm, [c, c + Vector3(0, long * 0.6, 0), c + Vector3(r.randfn(0, 0.05), long, r.randfn(0, 0.05))], r.randf_range(0.13, 0.20), 0.02, wood, seed_value + 400 + k, 6, 0.2, 0.3)
	# what it has left of boughs
	for e: Array in [[1.2, 5.6, 2.9, 0.21, false], [-1.5, 6.3, 3.5, 0.25, false], [2.9, 6.9, 2.4, 0.19, true], [0.1, 7.4, 2.1, 0.17, false], [-0.6, 5.5, 1.3, 0.19, true], [-2.5, 7.6, 1.9, 0.15, true]]:
		var a: float = e[0] + r.randfn(0, 0.15)
		var d := Vector3(sin(a), 0, cos(a))
		var side := Vector3(d.z, 0, -d.x)
		var long: float = e[2]
		var base := _core(e[1]) + d * 0.35
		var pts := [base, base + d * long * 0.3 + Vector3(0, long * 0.16, 0) + side * r.randfn(0, 0.12), base + d * long * 0.62 + Vector3(0, long * 0.42, 0) + side * r.randfn(0, 0.22), base + d * long * 0.95 + Vector3(0, long * 0.58, 0) + side * r.randfn(0, 0.4)]
		var broke: bool = e[4]
		if broke:      # the wind has had it
			pts = pts.slice(0, 3)
		Kit.limb(tm, pts, e[3], 0.10 if broke else 0.03, wood, seed_value + 500 + int(a * 10.0), 12, 0.26, 1.2, 1.1)
		if broke:
			continue
		for q in 5:      # and of twigs
			var t := r.randf_range(0.35, 0.95)
			var from := (pts[1] as Vector3).lerp(pts[2], (t - 0.3) / 0.35) if t < 0.65 else (pts[2] as Vector3).lerp(pts[3], (t - 0.65) / 0.35)
			var way := (d * r.randf_range(0.2, 1.0) + side * (1.0 if q % 2 else -1.0) * r.randf_range(0.4, 1.0) + Vector3(0, r.randf_range(-0.1, 0.9), 0)).normalized()
			var l := r.randf_range(0.6, 1.3)
			Kit.limb(tm, [from, from + way * l * 0.5 + Vector3(0, r.randfn(0, 0.07), 0), from + way * l + Vector3(0, r.randfn(0.05, 0.12), 0)], 0.045, 0.007, wood, r.randi() % 9000, 7, 0.3, 1.2, 0.9)
			if q % 2:
				var f := from + way * l * 0.55
				Kit.limb(tm, [f, f + (way.rotated(Vector3.UP, 0.7) + Vector3(0, 0.3, 0)) * l * 0.22, f + (way.rotated(Vector3.UP, 0.9) + Vector3(0, 0.15, 0)) * l * 0.42], 0.022, 0.005, wood, r.randi() % 9000, 5, 0.2, 0.7)
	for e: Array in [[0.9, 5.9, 0.55, 0.9], [-0.9, 6.9, 0.6, 0.8], [2.7, 6.0, 0.7, 1.0], [-2.2, 5.5, 0.5, 0.7]]:      # the bark that still holds on
		var ph := r.randf() * TAU
		J.sheet(tm, 12, 14, "bark", Vector3(sin(e[0]), 0, cos(e[0])), Vector2(e[2] * 1.4, e[3] * 1.4), func(u: float, v: float) -> Vector3:
			var x := u * 2.0 - 1.0
			var wide: float = e[2] * (0.55 + 0.45 * sin(v * PI)) * (1.0 + 0.3 * sin(v * 11.0 + ph) + 0.15 * sin(v * 27.0))
			var y: float = e[1] + (v - 0.5) * e[3] * (1.0 + 0.25 * sin(u * 9.0 + ph)) 
			var a: float = e[0] + x * wide
			var peel := 0.035 + 0.05 * pow(absf(x), 4.0) + 0.05 * pow(absf(v * 2.0 - 1.0), 6.0)
			return _core(y) + Vector3(sin(a), 0, cos(a)) * (float(girth.call(a, y)) + peel + 0.02 * sin(u * 31.0 + sin(v * 9.0))))
	# roots: over the floor, under the walls, and a way out into the field
	for k in 7:
		var a := TAU * (k + 0.5) / 7.0 + r.randfn(0, 0.12)
		if absf(wrapf(a, -PI, PI)) < 0.80:      # (not before the door, nor the hollow)
			a = 0.95 * (1.0 if wrapf(a, -PI, PI) > 0.0 else -1.0)
		var long := r.randf_range(3.6, 5.6)
		var bend := r.randfn(0, 0.28)
		var fat := r.randf_range(0.17, 0.25)
		var start := _girth(a, 0.25, n) * (0.34 if absf(wrapf(a - 0.24, -PI, PI)) > 1.5 else 0.86)
		var drawn: int = tm._surf(wood).v.size()
		var way := func(t: float, turn: float) -> Vector3:
			var b := a + bend * t * t + 0.15 * sin(t * 9.0 + k) + turn
			var d := start + long * t
			var y := lerpf(0.24 if absf(wrapf(a - 0.24, -PI, PI)) < 1.5 else 0.20, fat * 0.10, smoothstep(0.02, 0.30, t)) - (S.UP * smoothstep(R - 0.3, R + 0.3, d)) + 0.035 * sin(t * 15.0 + k) * (1.0 - t) - fat * 0.9 * smoothstep(0.55, 1.0, t)
			return Vector3(TREE.x + sin(b) * d, y, TREE.z + cos(b) * d)
		Kit.limb(tm, range(9).map(func(q: int) -> Vector3: return way.call(q / 8.0, 0.0)), fat, 0.03, wood, seed_value + 600 + k, 12, 0.26, 1.6, 0.4)
		for f: float in [-1.0, 1.0]:      # and each of them forks
			var from := r.randf_range(0.25, 0.55)
			Kit.limb(tm, range(5).map(func(q: int) -> Vector3: return way.call(from + q * 0.10, f * 0.11 * q * (1.0 - 0.1 * q)) - Vector3(0, 0.06 * maxf(0.0, 1.0 - q) + 0.012 * q * q, 0)), fat * 0.40, 0.015, wood, seed_value + 640 + k * 2 + int(f), 9, 0.26, 1.4)
		_picture(tm, wood, drawn, Vector2.ZERO, 1.7)
	tm.weather(false)
	# the family's shelves in the hollow
	for e: Array in [[0.44, 0], [0.98, 1], [1.46, 2]]:
		var y: float = e[0]
		var c := _core(y)
		var ring := PackedVector2Array()
		for q in 14:
			var a := TAU * q / 14.0
			var d := _girth(a, y, n) * 0.79
			ring.append(Vector2(c.x + sin(a) * d, c.z + cos(a) * d))
		J.slab(tm, ring, y - 0.035, y, "house_wood", seed_value + 80 + e[1], 0.01)
		var f := Vector3(sin(0.24), 0, cos(0.24))
		var s := Vector3(f.z, 0, -f.x)
		var front := Vector3(c.x, y, c.z) + f * 0.36
		match int(e[1]):
			0:
				W.folded_cloth(tm, front - s * 0.16, 20, r, 3)
				W.jar(tm, front + s * 0.18, "clay", 1.3)
			1:      # those who are gone: a candle, a skull of some small beast, a carved horse
				W.candle(tm, front + f * 0.06 + s * 0.08, 0.09)
				W.skull(tm, front - s * 0.11 + f * 0.05, 15, 0.8)
				S.U.toy_horse(tm, front + s * 0.20, -60, 0.16)
			2:
				W.jar(tm, front - s * 0.16, "clay", 1.0, false)
				W.tankard(tm, front + s * 0.13, 40)
				W.round_loaf(tm, front - f * 0.3 + s * 0.02, 0.9)
	var col := PackedVector3Array()
	for q in 10:
		for y: float in [-0.3, HIGH]:
			var c := _core(y)
			col.append(Vector3(c.x + sin(TAU * q / 10.0) * (1.0 if y < 1.0 else 0.5), y, c.z + cos(TAU * q / 10.0) * (1.0 if y < 1.0 else 0.5)))
	tm.add_shape(TownMesh.hull_shape(col), Transform3D.IDENTITY, "wood")


## A stove of clay, built by hand like a beehive, with a pipe of the same through the roof.
static func _stove(tm: TownMesh, r: RandomNumberGenerator, n: FastNoiseLite) -> void:
	var dome := func(a: float, y: float) -> float:
		var t := clampf((y - 0.35) / 0.95, 0.0, 1.0)
		return (0.60 * pow(maxf(1.0 - pow(t, 2.2), 0.0), 0.62) + 0.13) * (1.0 + 0.16 * n.get_noise_3d(sin(a) * 3.0, y * 4.0, cos(a) * 3.0) + 0.035 * n.get_noise_3d(sin(a) * 9.0, y * 10.0, cos(a) * 9.0))
	for k in 12:      # on a ring of stones
		var a := TAU * k / 12.0
		for row in 2:
			S._stone(tm, STOVE + Vector3(sin(a + row * 0.26) * 0.56, 0.06 + row * 0.18, cos(a + row * 0.26) * 0.56), Vector3(0.33, 0.20, 0.30), Vector3(r.randfn(0, 4), rad_to_deg(a + row * 0.26), r.randfn(0, 3)), 4, "house_stone")
	J.sheet(tm, 20, 3, "ash", Vector3.UP, Vector2(2, 0.6), func(u: float, v: float) -> Vector3: return STOVE + Vector3(sin(u * TAU) * v * 0.62, 0.385 + 0.03 * (1.0 - v), cos(u * TAU) * v * 0.62))
	_hollow(tm, 0.33, 1.34, 14, 44, func(y: float) -> Vector3: return STOVE + Vector3(0, y, 0), dome, [-PI * 0.5, 0.45, 0.93, 0.35], func(t: float, side: float) -> float: return 0.56 * pow(4.0 * t * (1.0 - t), 0.45) * (1.0 + 0.35 * n.get_noise_2d(t * 1.6, side * 9.0)) + 0.005, "croft_wash", "coal", 0.82, func(a: float, y: float) -> Vector2:
		return Vector2(100.0 + wrapf(a + PI * 0.5, -PI, PI) * 0.95, 1.35 + (y - 0.5) * 1.5), func(y: float, side: float) -> float: return 0.055 + 0.02 * n.get_noise_2d(y * 2.0, side * 40.0))
	# its pipe
	var top := _roof_at(0.0, STOVE.x).y
	var own := {"croft_wash": tm._surf("croft_wash").v.size()}
	J.sheet(tm, 18, 70, "croft_wash", Vector3.LEFT, Vector2.ONE, func(u: float, v: float) -> Vector3:      # of pots without bottoms, each set in the neck of the one below and daubed over
		var a := u * TAU
		var y := lerpf(1.12, top + 0.95, v)
		var t := fposmod(y, 0.42) / 0.42
		var id := floorf(y / 0.42)
		var q := lerpf(0.152, 0.126, t) + 0.013 * exp(-pow((t - 0.10) / 0.10, 2.0)) + 0.008 * n.get_noise_3d(sin(a) * 4.0, y * 5.0, cos(a) * 4.0)
		return STOVE + Vector3(sin(a) * q + 0.10 * smoothstep(1.3, 2.6, y) + 0.010 * sin(id * 2.3), y, cos(a) * q + 0.010 * sin(id * 4.1)))
	S._settle(tm, own, -99.0)
	_picture(tm, "croft_wash", own.croft_wash, Vector2(0, 1.1))
	for k in 9:
		var a := TAU * k / 9.0
		S._stone(tm, STOVE + Vector3(0.10 + sin(a) * 0.24, top + 0.21 - 0.16 * sin(a), cos(a) * 0.24), Vector3(0.20, 0.13, 0.16), Vector3(0, rad_to_deg(a), -30.0 * sin(a)), 4)
	for k in 12:
		tm.blob(STOVE + Vector3(-0.22 + r.randfn(0, 0.08), 0.41, r.randfn(0, 0.10)), Vector3(0.04, 0.026, 0.035) * r.randf_range(0.7, 1.3), "coal", 6, 4)
	for k in 3:
		tm.tube([STOVE + Vector3(-0.50, 0.43, -0.10 + k * 0.09), STOVE + Vector3(-0.20, 0.45 + 0.02 * k, -0.06 + k * 0.05), STOVE + Vector3(0.05, 0.44, (1 - k) * 0.05)], [0.032, 0.034, 0.028], "bark" if k % 2 else "coal", 7)
	tm.flame(STOVE + Vector3(-0.36, 0.43, 0.02), 0.42, 0.40)
	tm.flame(STOVE + Vector3(-0.26, 0.43, 0.15), 0.32, 0.32)
	tm.flame(STOVE + Vector3(-0.26, 0.43, -0.13), 0.30, 0.30)
	W.pan(tm, Vector3(R - 0.12, 1.70, -1.02), -90, 0.13)
	tm.add_shape(TownMesh.box_shape(Vector3(1.15, 1.3, 1.15)), Transform3D(Basis(), STOVE + Vector3(0, 0.65, 0)), "stone")


static func _things(tm: TownMesh, r: RandomNumberGenerator, seed_value: int) -> void:
	var n := _noise(seed_value)
	J.sheet(tm, 64, 6, "earth_floor", Vector3.UP, Vector2.ONE, func(u: float, v: float) -> Vector3:      # earth swept up against the tree
		var a := u * TAU
		var d := _girth(a, 0.12, n) - 0.06 + (0.42 + 0.3 * n.get_noise_2d(sin(a) * 4.0, cos(a) * 4.0)) * v
		var c := _core(0.1)
		return Vector3(c.x + sin(a) * d, 0.07 * pow(1.0 - v, 1.8) - 0.03 * v + 0.05 * n.get_noise_2d(sin(a) * d * 14.0, cos(a) * d * 14.0), c.z + cos(a) * d))
	tm.push_at(Vector3(-2.38, 0, -0.10), 180)
	S._pallet(tm, Vector3.ZERO, seed_value)
	tm.pop()
	S._box(tm, Vector3(-1.72, 0, -2.00), 45, seed_value)
	F.table(tm, Vector3(0.15, 0, -2.52), 0, Vector2(1.25, 0.66), false, null)
	S._meal(tm, Vector3(0.15, 0.78, -2.52), r)
	F.stool(tm, Vector3(-0.62, 0, -2.20))
	F.stool(tm, Vector3(0.98, 0, -2.20))
	tm.push_at(Vector3(1.86, 0, -1.86), 225 + 90)
	S._trade(tm, Vector3.ZERO, seed_value + 1, r)
	tm.pop()
	F.chair(tm, Vector3(1.72, 0, 1.28), 150)
	S._rag_rug(tm, Vector3(0.05, 0.03, 1.72), 0.44, seed_value)
	tm.push_at(Vector3(2.62, 0, 1.02), -90)
	S._logs(tm, 0.62, 4, seed_value + 3)
	tm.pop()
	W.sack(tm, Vector3(-1.86, 0, 1.84), 30, "hessian", 1.0)
	W.sack(tm, Vector3(-1.45, 0, 2.18), 200, "hessian", 0.8, true)
	W.broom(tm, Vector3(1.05, 0, R - 0.14), 180, 10)
	W.cloak_on_peg(tm, Vector3(-1.02, 1.72, R - 0.10), 180, ["cloth_moss", "cloth_slate", "cloth_brown"][(seed_value + 1) % 3])
	for z: float in [1.25, -1.35]:      # drying on the ties
		for k in 9:
			var x := r.randf_range(-2.3, 2.1)
			if z > 0.0 and absf(x) < 0.55:
				continue
			var top := Vector3(x, EAVE - 0.06, z + r.randfn(0, 0.02))
			tm.tube([top + Vector3(0, 0.12, 0), top], [0.005, 0.005], "rope", 4)
			S._bunch(tm, top, r)


static func _outside(tm: TownMesh, r: RandomNumberGenerator, seed_value: int) -> void:
	S._stone(tm, Vector3(0.0, -0.07, R + 0.46), Vector3(1.4, 0.16, 0.66), Vector3(1.0, 4, 0.6), 7)
	tm.weather()
	tm.push_at(Vector3(-2.58, -S.UP, 2.58), -45)
	F.bench(tm, Vector3(0, 0, 0.15), 180, 1.3)
	tm.pop()
	W.bucket(tm, Vector3(1.02, -S.UP, R + 0.45))
	tm.weather(false)
	for k in 46:      # weeds where no one treads
		var a := r.randf() * TAU
		if absf(wrapf(a, -PI, PI)) < 0.32:
			continue
		var d := R + 0.42 + absf(r.randfn(0, 0.35))
		tm.herb(["tussock", "meadow", "tussock", "spikes", "bush", "plume"][r.randi() % 6], Vector3(sin(a) * d, -S.UP - 0.02, cos(a) * d), r.randf_range(0.45, 0.95), r.randf() * TAU, S.OAT)


static func finish(home: Node3D, seed_value: int) -> void:
	S._door(home, Vector3(0, 0, R + THICK + 0.10), seed_value, Rect2(-2.1, -2.1, 4.2, 4.9))
	S._fire(home, STOVE + Vector3(-0.92, 0.50, 0))
	TownFx.light(home, Vector3(-0.3, 2.0, 1.2), Color(1.0, 0.76, 0.48), 0.75, 5.5)
	S._smoke(home, STOVE + Vector3(0.1, _roof_at(0.0, STOVE.x).y + 1.0, 0))
