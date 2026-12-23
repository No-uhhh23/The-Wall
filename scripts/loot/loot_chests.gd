extends "res://scripts/loot/loot_creatures.gd"
## What boxes and boards can't make on a treasure chest (ChestModels): the lost
## satchel, and the roots and moss that have grown over the old ones. Part of
## the loot smithy (loot_smith.gd); LootModels.part(id) gives the mesh.
##
## Centimetres, floor at y 0, front toward +Z. Anything that opens is drawn in
## its lid's own space: the hinge line is the origin.

const HIDE := Color("#86603f")
const HIDE_DARK := Color("#5c3a24")
const MOSS := Color("#647f36")
const ROOT := Color("#7a6248")

## Where the satchel's flap is hung.
const SATCHEL_HINGE := Vector3(0, 29.5, -5.0)


# --- the satchel -------------------------------------------------------------

## A stuffed bag that has slumped where it was dropped.
static func _satchel_at(u: float, a: float) -> Vector3:
	var hw := kf([[0, 15.0], [0.05, 21.5], [0.25, 25.0], [0.55, 23.8], [0.85, 21.0], [1, 20.2]], u)
	var hd := kf([[0, 5.0], [0.05, 10.0], [0.25, 13.2], [0.55, 11.2], [0.85, 7.6], [1, 6.0]], u)
	var sx := signf(sin(a)) * pow(absf(sin(a)), 0.62)
	var sz := signf(cos(a)) * pow(absf(cos(a)), 0.8)
	var y := u * 29.0 - 2.4 * u * u * (1.0 - sx * sx)      # sags between its ends
	return Vector3(sx * hw, y, sz * hd - 1.5 * u)


func chest_satchel() -> void:
	surf(K(HIDE), 22, 44, func(u: float, v: float) -> Vector3:
		var a := v * TAU
		var p := _satchel_at(u, a)
		var out := Vector3(p.x * 0.3, 0, p.z).normalized()
		# rucks pulled toward the corners, dents where the load doesn't fill it
		var ruck := sin(p.x * 0.55 + p.y * 0.5 * signf(p.x)) * smoothstep(9.0, 20.0, absf(p.x)) * 0.45
		return p + out * (ns(p * 0.11) * 2.2 + ruck * sin(PI * u)),
		func(u: float, v: float) -> float:
			if u > 0.985:
				return 0.25      # the dark inside, under the flap
			var p := _satchel_at(u, v * TAU)
			return 0.72 + 0.2 * smoothstep(0.0, 0.5, u) + 0.35 * ns(p * 0.16) - 0.12 * smoothstep(0.12, 0.0, u) + 0.1 * smoothstep(17.0, 24.0, absf(p.x)),
		{"wrap": true, "cap": true})
	# piped seams round the front and back faces
	for back: float in [0.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			var pts := []
			for i in 11:
				var u := lerpf(0.03, 0.97, i / 10.0)
				pts.append(_satchel_at(u, s * (0.92 if back == 0.0 else PI - 0.92)) * Vector3(1.012, 1, 1.03))
			tb(K(HIDE_DARK), pts, 0.55, {"sides": 6})
	# front pocket, its own little flap and stud
	surf(K(HIDE), 9, 16, func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.0, 1.0, v)
		var y := lerpf(3.4, 15.0, u)
		var puff := (1.0 - pow(absf(x), 4.0)) * pow(sin(PI * clampf(u * 0.9 + 0.08, 0.0, 1.0)), 0.6)
		var base := _satchel_at(y / 29.0, asin(clampf(x * 0.42, -1, 1)))
		return Vector3(x * 9.6, y, base.z + 0.4 + 2.6 * puff),
		func(u: float, v: float) -> float: return 0.95 - 0.25 * pow(absf(v * 2.0 - 1.0), 6.0) - 0.2 * smoothstep(0.15, 0.0, u))
	# the shoulder strap, thrown down on the grass
	_strap([Vector3(-22, 25, -3), Vector3(-27.5, 20, -1), Vector3(-29.5, 10, 2), Vector3(-31, 2.0, 7), Vector3(-36, 0.8, 14), Vector3(-34, 0.7, 24), Vector3(-22, 0.7, 29),
		Vector3(-6, 0.8, 27), Vector3(8, 1.0, 25.5), Vector3(24, 0.7, 28), Vector3(36, 0.7, 23), Vector3(37, 0.8, 12), Vector3(31.5, 2.2, 5), Vector3(29.5, 10, 1.5), Vector3(27.5, 20, -1), Vector3(22, 25, -3)], 1.9)
	for s: float in [-1.0, 1.0]:
		ring(K(BRONZE, "metal"), Vector3(s * 22.6, 24.2, -3), Vector3(0.3, 0.2, 1), 1.9, 0.36, 8, 18)
	# a rolled map somebody will miss
	at(Vector3(15.5, 24.0, -1.0), turnm(0.1, 0.3, -0.42), func():
		turn(K(PAPER), 0.0, [[0.9, 0], [2.1, 0.05], [2.1, 14.0], [1.75, 14.05], [0.5, 13.2]], 16)
		ring(K(Color("#8c2f28")), Vector3(0, 7.5, 0), UP, 2.15, 0.3, 6, 18))
	for i in 5:
		at(Vector3(-40 + i * 5.5 + rng.randf() * 3, 0.25, 15 + rng.randf() * 20), turnm(rng.randf_range(-0.12, 0.12), rng.randf() * TAU, rng.randf_range(-0.12, 0.12)), func():
			turn(K(GOLD, "metal"), 0.0, [[0.0, -0.18], [1.35, -0.18], [1.35, 0.18], [1.1, 0.12], [0.0, 0.12]], 16))


## A flat strap along points, lying on whatever is under it.
func _strap(pts: Array, w: float, key := "", th := 0.42) -> void:
	var path := line(pts, 5)
	var n := path.size() - 1
	surf(key if key != "" else K(HIDE_DARK), n, 8, func(u: float, v: float) -> Vector3:
		var i := int(round(u * n))
		var tg := (path[mini(i + 1, n)] - path[maxi(i - 1, 0)]).normalized()
		var up := Vector3.UP if absf(tg.y) < 0.75 else Vector3(signf(path[i].x), 0.25, 0.4)
		var side := tg.cross(up).normalized()
		up = side.cross(tg).normalized()
		var a := v * TAU
		return path[i] + side * clampf(cos(a) * 1.35, -1, 1) * w * 0.5 + up * clampf(sin(a) * 1.35, -1, 1) * th,
		func(_u: float, v: float) -> float: return 0.95 if absf(sin(v * TAU)) > 0.6 else 0.6,
		{"wrap": true, "cap": true})


## The flap's line, from the hinge over the top and down the front.
const _FLAP := [Vector3(0, 0.0, -1.6), Vector3(0, 2.0, 0.6), Vector3(0, 2.0, 6.0), Vector3(0, -0.6, 12.6), Vector3(0, -7.0, 17.0), Vector3(0, -13.0, 19.2), Vector3(0, -17.4, 20.4)]

func chest_satchel_flap() -> void:
	var path := line(_FLAP, 4)
	var n := path.size() - 1
	var half := func(u: float) -> float: return 22.6 * (1.0 if u < 0.62 else pow(maxf(1.0 - pow((u - 0.62) / 0.385, 2.6), 0.0), 0.42))
	var top := func(x: float, u: float) -> Vector3:
		var i := clampf(u, 0.0, 1.0) * n
		var k := mini(int(i), n - 1)
		var p := path[k].lerp(path[k + 1], i - k)
		var tg := (path[k + 1] - path[k]).normalized()
		var nm := tg.cross(Vector3.RIGHT).normalized()
		if nm.y + nm.z < 0.0:
			nm = -nm
		var ends := pow(absf(x) / 22.6, 4.0)
		p.y -= 1.3 * (1.0 - ends) * (1.0 - u) + ends * 1.6
		p.z -= ends * 3.4 * u
		return Vector3(x, p.y, p.z) + nm * (0.7 + ns(Vector3(x * 0.1, u * 3.0, 4.0)) * 0.9)
	for under: bool in [false, true]:      # a skin each way: one bent sheet has no middle to face away from
		surf(K(HIDE.lightened(0.06)), n, 20, func(u: float, v: float) -> Vector3:
			var p: Vector3 = top.call(lerpf(-1.0, 1.0, v) * float(half.call(u)), u)
			return p - Vector3(0, 0.55, 0.45) if under else p,
			func(u: float, v: float) -> float:
				return 0.5 if under else (0.92 + 0.3 * ns(Vector3(v * 4.0, u * 6.0, 1.0)) + 0.12 * sin(PI * u)) * (0.8 if absf(v * 2.0 - 1.0) > 0.93 else 1.0),
			{"front": false, "flip": not under, "two": false})
	tb(K(HIDE_DARK), [top.call(-22.6, 0.0), top.call(0.0, 0.0), top.call(22.6, 0.0)], 0.75, {"sides": 6})      # along the hinge
	# bound edge
	var hem := []
	for i in 33:
		var t := i / 32.0
		var u := 0.62 + 0.378 * sin(PI * t)
		hem.append(top.call((-1.0 if t < 0.5 else 1.0) * float(half.call(u)), u))
	for s: float in [-1.0, 1.0]:
		tb(K(HIDE_DARK), [top.call(s * 22.6, 0.04), top.call(s * 22.6, 0.3), top.call(s * 22.6, 0.62)], 0.6, {"sides": 6})
	tb(K(HIDE_DARK), hem, 0.6, {"sides": 6, "steps": 2})
	# two buckled straps
	for s: float in [-1.0, 1.0]:
		var x := s * 9.5
		var pts := []
		for i in 9:
			pts.append((top.call(x, lerpf(0.12, 0.9, i / 8.0)) as Vector3) + Vector3(0, 0.25, 0.45))
		pts.append(pts[-1] + Vector3(0, -4.6, 0.5))
		_strap(pts, 3.2)
		var c: Vector3 = (pts[8] as Vector3) + Vector3(0, 0.6, 0.8)
		var m := K(GOLD.darkened(0.12), "metal")
		at(c, turnm(-0.2), func():
			tb(m, [Vector3(-2.3, -1.9, 0), Vector3(2.3, -1.9, 0)], 0.36, {"sides": 6})
			tb(m, [Vector3(-2.3, 1.9, 0), Vector3(2.3, 1.9, 0)], 0.36, {"sides": 6})
			tb(m, [Vector3(-2.3, -1.9, 0), Vector3(-2.3, 1.9, 0)], 0.36, {"sides": 6})
			tb(m, [Vector3(2.3, -1.9, 0), Vector3(2.3, 1.9, 0)], 0.36, {"sides": 6})
			tb(m, [Vector3(0, 1.9, 0.2), Vector3(0, -1.9, 0.5)], [[0, 0.3], [1, 0.16]], {"sides": 6}))


# --- what grows on them --------------------------------------------------------

## A cushion of moss lying on on(x, z) -> y: ragged edge, humped, with sprigs.
func _cushion(c: Vector2, r: Vector2, on: Callable, high := 2.0) -> void:
	var off := rng.randf() * 60.0
	var tint := MOSS.lerp(Color("#8a9a3c"), rng.randf() * 0.5)
	var spot := func(u: float, a: float) -> Vector3:
		var ragged := 1.0 + 0.55 * ns(Vector3(sin(a) * 1.3, cos(a) * 1.3, off))
		var q := c + Vector2(sin(a) * r.x, cos(a) * r.y) * u * ragged
		var h := high * pow(maxf(1.0 - u * u, 0.0), 0.45) * (0.8 + 0.9 * ns(Vector3(q.x * 0.22, q.y * 0.22, off)))
		return Vector3(q.x, float(on.call(q.x, q.y)) + h - 0.25 * smoothstep(0.85, 1.0, u), q.y)
	surf(K(tint, "fur"), 7, 26, func(u: float, v: float) -> Vector3: return spot.call(maxf(1.0 - u, 0.02), v * TAU),
		func(u: float, v: float) -> float: return 0.5 + 0.45 * u + 0.5 * ns(Vector3(v * 14.0, u * 7.0, off)), {"wrap": true, "cap": true})
	for i in int(r.x * r.y * 0.28):
		var u := sqrt(rng.randf()) * 0.97
		var p: Vector3 = spot.call(u, rng.randf() * TAU)
		leaf(K(tint.lightened(0.12), "fur"), p - Vector3(0, 0.2, 0), Vector3(rng.randf_range(-0.7, 0.7), 1.0, rng.randf_range(-0.7, 0.7)), Vector3(0, 0.3, 1),
			rng.randf_range(0.9, 1.9), 0.55, {"n": 2, "col": grey(rng.randf_range(0.75, 1.1))})


## A runner with small leaves.
func _creeper(pts: Array, leaves: int, key := "") -> void:
	tb(key if key != "" else K(Color("#5c5a34")), pts, [[0, 0.55], [1, 0.18]], {"sides": 5, "steps": 4})
	var path := line(pts, 6)
	for i in leaves:
		var p := path[rng.randi_range(2, path.size() - 1)]
		leaf(K(MOSS.lerp(Color("#3f6a34"), rng.randf())), p + Vector3(0, 0.1, 0.25), Vector3(rng.randf_range(-1, 1), rng.randf_range(-1.0, 0.4), 0.5), Vector3(0, 0.35, 1),
			rng.randf_range(2.6, 4.2), 2.6, {"n": 4, "fold": 0.2, "curl": -0.3, "w": [[0, 0.3], [0.3, 1.0], [0.65, 0.7], [1, 0.03]], "col": grey(rng.randf_range(0.75, 1.1))})


func _root(pts: Array, r0: float, r1: float) -> void:
	limb(K(ROOT.darkened(rng.randf() * 0.2)), pts, [[0, r0 * 0.75], [0.12, r0], [0.6, lerpf(r0, r1, 0.6)], [1, r1]], {"lump": 0.32, "sides": 9, "steps": 7, "tone0": 0.72, "tone1": 1.0})


## Roots that took hold of the chest years ago (body 100 x 50 x 60).
func chest_roots() -> void:
	for s: float in [-1.0, 1.0]:
		_root([Vector3(s * 86, -4, 30), Vector3(s * 70, 3, 25), Vector3(s * 56, 9, 18), Vector3(s * 53.5, 26, 9), Vector3(s * 53, 40, -3), Vector3(s * 51.5, 48, -17)], 5.2, 1.0)
		_root([Vector3(s * 78, -4, -8), Vector3(s * 62, 4, -10), Vector3(s * 54, 14, -8), Vector3(s * 53, 28, -2), Vector3(s * 52.5, 38, 10)], 3.8, 0.8)
		_root([Vector3(s * 55, 12, 16), Vector3(s * 53.5, 20, 22), Vector3(s * 51, 27, 31.5), Vector3(s * 41, 31, 33.5), Vector3(s * 30, 29, 32.6)], 2.4, 0.5)
	_root([Vector3(-74, -4, 52), Vector3(-52, 3, 42), Vector3(-26, 5, 36.5), Vector3(-2, 4, 37.5), Vector3(24, 5, 35.5), Vector3(47, 1, 44), Vector3(62, -4, 56)], 4.4, 1.6)
	_root([Vector3(-34, 4, 37), Vector3(-30, 13, 33.5), Vector3(-22, 22, 32.6), Vector3(-17, 33, 32.2)], 2.3, 0.4)
	_root([Vector3(-40, -4, -58), Vector3(-26, 6, -38), Vector3(-20, 26, -33), Vector3(-8, 44, -32)], 4.2, 0.9)
	_root([Vector3(46, -4, -54), Vector3(30, 5, -38), Vector3(24, 24, -33), Vector3(16, 40, -32)], 3.8, 0.8)
	var ground := func(_x: float, _z: float) -> float: return 0.0
	for q: Array in [[-44, 39, 12, 8], [-14, 41, 10, 6], [30, 40, 13, 7], [58, 26, 9, 9], [-60, 12, 9, 12], [10, -40, 20, 8]]:
		_cushion(Vector2(q[0], q[1]), Vector2(q[2], q[3]), ground, 4.2)
	_creeper([Vector3(38, 2, 36), Vector3(41, 14, 33), Vector3(36, 25, 32), Vector3(39, 37, 32)], 9)
	# mushrooms in the lee of a root
	for i in 6:
		var p := Vector3(-58 + rng.randf_range(-6, 6), 0, 36 + rng.randf_range(-7, 7))
		var k := rng.randf_range(0.65, 1.25)
		var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
		tb(K(Color("#cdbf9e")), [p, p + Vector3(0, 4, 0) * k + lean * 0.3, p + Vector3(0, 8, 0) * k + lean], [[0, 0.95 * k], [1, 0.6 * k]], {"sides": 8})
		at(p + Vector3(0, 7.4, 0) * k + lean, turnm(lean.z * 0.2, 0, -lean.x * 0.2), func():
			turn(K(Color("#a2512e") if i % 3 else Color("#d8b25a")), 0.0, [[0.5 * k, 0.4], [3.4 * k, 0.0], [3.5 * k, 0.45], [2.7 * k, 1.7 * k], [1.3 * k, 2.4 * k], [0.0, 2.6 * k]], 14))


## Moss over its rounded lid (100 x 60, 20 high; hinge space).
func chest_lid_moss() -> void:
	var dome := func(_x: float, z: float) -> float: return sqrt(maxf(32.5 * 32.5 - (z - 30.0) * (z - 30.0), 0.0)) - 12.5
	for q: Array in [[4, 27, 21, 14], [-17, 38, 11, 9], [26, 22, 12, 10], [-41, 25, 7.5, 13], [41, 34, 7, 9]]:
		_cushion(Vector2(q[0], q[1]), Vector2(q[2], q[3]), dome, 2.6)
	for q: Array in [[-6, 0.0], [12, 1.0], [27, 2.0]]:
		var x: float = q[0]
		_creeper([Vector3(x, 19.5, 38), Vector3(x + 2, 15, 50), Vector3(x - 1, 7, 59), Vector3(x + 1, -2, 62.4), Vector3(x - 2, -10 - 3 * float(q[1]), 62.2)], 7)


## Loose cushions for the foot of an old stone chest.
func chest_moss() -> void:
	var ground := func(_x: float, _z: float) -> float: return 0.0
	for q: Array in [[0, 0, 15, 8], [17, 3, 8, 6], [-15, -2, 7, 5]]:
		_cushion(Vector2(q[0], q[1]), Vector2(q[2], q[3]), ground, 4.0)


# --- the hamper ----------------------------------------------------------------

const WILLOW := Color("#a87c48")
const CANE := Color("#7d5730")

## Where v (0 to 1) falls on a rounded rectangle of half size (hw, hd).
static func _round(v: float, hw: float, hd: float, r := 5.0) -> Vector2:
	var a := v * TAU
	var k := maxf(absf(sin(a)) / hw, absf(cos(a)) / hd)
	var p := Vector2(sin(a), cos(a)) / k
	var q := Vector2(clampf(p.x, -hw + r, hw - r), clampf(p.y, -hd + r, hd - r))
	return q + (p - q).limit_length(r)


## The same walk, but every step as long as the last: v = 0 is the middle of the front.
static func _walk(v: float, hw: float, hd: float) -> Vector2:
	var s := fposmod(v, 1.0) * 4.0 * (hw + hd)
	for side: Array in [[hw, Vector2(0, hd), Vector2(1, 0)], [2.0 * hd, Vector2(hw, hd), Vector2(0, -1)], [2.0 * hw, Vector2(hw, -hd), Vector2(-1, 0)], [2.0 * hd, Vector2(-hw, -hd), Vector2(0, 1)]]:
		if s <= side[0]:
			return side[1] + side[2] * s
		s -= side[0]
	return Vector2(-hw + s, hd)


## One willow rod woven in and out of the stakes, all the way round.
func _weaver(y: float, hw: float, hd: float, stakes: int, odd: bool, key: String) -> void:
	var n := stakes * 2
	surf(key, n, 5, func(u: float, v: float) -> Vector3:
		var i := int(round(u * n)) % n
		var c := _round(float(i) / n, hw, hd)
		var out := c.normalized()
		var in_out := (0.85 if (i / 2 + int(odd)) % 2 == 0 else -0.85) if i % 2 == 0 else 0.0
		var a := v * TAU
		return Vector3(c.x, y, c.y) + Vector3(out.x, 0, out.y) * (in_out + sin(a) * 0.55) + Vector3(0, cos(a) * 1.55, 0),
		func(u: float, v: float) -> float: return 0.72 + 0.28 * sin(v * TAU) + 0.35 * ns(Vector3(u * 60.0, y, 2.0)),
		{"wrap": true})


## A thick plaited edge.
func _plait(y: float, hw: float, hd: float, key: String) -> void:
	for k in 2:
		var pts := []
		for i in 49:
			var c := _round(fposmod(i / 48.0, 1.0), hw, hd)
			var t := i * PI / 2.0 + k * PI
			var o := c.normalized()
			pts.append(Vector3(c.x, y + sin(t) * 0.75, c.y) + Vector3(o.x, 0, o.y) * cos(t) * 0.75)
		tb(key, pts, 1.05, {"sides": 5, "steps": 1})


## Willow basket, 70 x 45 x 45, a cloth hanging over the rim.
func chest_hamper() -> void:
	var stakes := 30
	for r in 13:
		var u := r / 12.0
		_weaver(1.8 + r * 3.25, lerpf(31.0, 34.6, u), lerpf(18.8, 22.0, u), stakes, r % 2 == 1, K(WILLOW.lerp(CANE, 0.55 if r in [3, 4, 9] else rng.randf() * 0.18), "wood"))
	for i in stakes:
		var a := _round((i + 0.0) / stakes, 31.0, 18.8)
		var b_ := _round((i + 0.0) / stakes, 34.6, 22.0)
		tb(K(CANE, "wood"), [Vector3(a.x, 0.5, a.y), Vector3(b_.x, 44.0, b_.y)], 0.62, {"sides": 5})
	_plait(1.0, 31.8, 19.6, K(CANE, "wood"))
	_plait(44.0, 35.0, 22.4, K(WILLOW, "wood"))
	surf(K(CANE.darkened(0.45)), 2, 40, func(u: float, v: float) -> Vector3:      # dark between the rods
		var c := _round(v, lerpf(29.6, 33.2, u), lerpf(17.4, 20.6, u))
		return Vector3(c.x, lerpf(1.0, 43.0, u), c.y),
		func(_u: float, _v: float) -> float: return 1.0, {"wrap": true, "two": true})
	# what's inside, seen when it opens, and the cloth over the front
	surf(K(Color("#e6dcc6"), "fur"), 8, 18, func(u: float, v: float) -> Vector3:
		var c := _round(v, 32.5, 20.0) * (1.0 - u)
		return Vector3(c.x, 36.0 + 5.0 * (1.0 - pow(1.0 - u, 2.0)) + ns(Vector3(c.x * 0.12, c.y * 0.12, 8)) * 5.0, c.y),
		func(u: float, v: float) -> float: return 0.75 + 0.25 * u + 0.4 * ns(Vector3(v * 20.0, u * 4.0, 1)), {"wrap": true})
	surf(K(Color("#8c6a5c")), 14, 22, func(u: float, v: float) -> Vector3:
		# a napkin caught under the lid, its corner hanging
		var fall := maxf(u - 0.25, 0.0) / 0.75
		var side := (v - 0.5) * lerpf(34.0, 3.0, fall)
		return Vector3(-11.0 + side + fall * 3.0, 45.3 - fall * 21.0 + absf(v - 0.5) * 3.0 * fall, 17.0 + minf(u, 0.25) * 32.0 + (0.8 + sin(v * 15.0 + 1.0) * 1.1 * minf(fall * 3.0, 1.0)) - fall * 1.2),
		func(u: float, v: float) -> float: return (0.62 if absf(v - 0.5) > 0.4 and absf(v - 0.5) < 0.45 else 1.0) + 0.22 * sin(v * 15.0 + 1.0) + 0.1 * ns(Vector3(u * 9.0, v * 9.0, 6)), {"two": true})


## Its lid (hinge space): woven flat, plaited edge, a cane handle and a toggle.
func chest_hamper_lid() -> void:
	var mid := 22.5
	for i in 21:                                   # ribs from hinge to front
		var x := (i - 10) * 3.4
		var z := _round(asin(clampf(x / 35.0, -1, 1)) / TAU, 35.0, 22.4).y if absf(x) > 29.5 else 22.4
		tb(K(CANE, "wood"), [Vector3(x, 2.2, mid - z), Vector3(x, 3.4, mid), Vector3(x, 2.2, mid + z)], 0.6, {"sides": 5, "steps": 3})
	for r in 14:
		var z := (r - 6.5) * 3.2
		var x := 34.6 if absf(z) < 18.0 else 32.0
		var odd := r % 2
		surf(K(WILLOW.lerp(CANE, rng.randf() * 0.25), "wood"), 41, 5, func(u: float, v: float) -> Vector3:
			var px := lerpf(-x, x, u)
			var wave := cos((px / 3.4 + odd) * PI) * 0.8
			var a := v * TAU
			return Vector3(px, 2.3 + 1.1 * (1.0 - pow(z / 23.0, 2.0)) + wave + sin(a) * 0.5, mid + z + cos(a) * 1.5),
			func(u: float, v: float) -> float: return 0.75 + 0.25 * sin(v * TAU) + 0.35 * ns(Vector3(u * 50.0, z, 3)), {"wrap": true, "cap": true})
	at(Vector3(0, 0, mid), Basis(), func(): _plait(2.0, 35.6, 23.0, K(WILLOW, "wood")))
	tb(K(CANE, "wood"), [Vector3(-15, 3, mid), Vector3(-13, 9, mid), Vector3(0, 12.5, mid), Vector3(13, 9, mid), Vector3(15, 3, mid)], 1.15, {"sides": 7})
	for i in 9:
		ring(K(HIDE_DARK), Vector3((i - 4) * 1.7, 12.3 - absf(i - 4) * 0.12, mid), Vector3.RIGHT, 1.35, 0.5, 5, 9)
	_strap([Vector3(9, 3.6, mid + 17), Vector3(9, 3.2, mid + 23.5), Vector3(9, -1, mid + 25), Vector3(9, -9, mid + 24)], 3.0)
	tb(K(CANE, "wood"), [Vector3(6.4, -7, mid + 25.3), Vector3(11.6, -7, mid + 25.3)], [[0, 0.7], [0.5, 1.05], [1, 0.7]], {"sides": 7, "steps": 3})


# --- the old stone chest -----------------------------------------------------------

## A block somebody dressed square a thousand years ago: corners knocked off,
## faces weathered. deep(x, y) sinks its front, over(x, z) raises its top.
func _block(c: Vector3, size: Vector3, nu: int, nv: int, deep := Callable(), over := Callable()) -> void:
	var h := size * 0.5
	var off := rng.randf() * 90.0
	var last := [1.0]      # shade of the point just made: dirt in the cuts, pale worn edges
	surf(K(Color.WHITE, "rock"), nu, nv, func(u: float, v: float) -> Vector3:
		# u climbs the side and crosses the top; v goes round, its seam at the back
		var q := _walk(v + 0.5, h.x, h.z)
		var side := 0.62
		if u == 0.0:
			return c - Vector3(0, h.y, 0)      # the underside
		last[0] = 0.86
		var p := Vector3(q.x, lerpf(-h.y, h.y, minf(u / side, 1.0)), q.y)
		if u > side:
			var k := 1.0 - (u - side) / (1.0 - side)
			p.x *= k
			p.z *= k
		var near := Vector3(h.x - absf(p.x), h.y - absf(p.y), h.z - absf(p.z))
		var edge := near.x + near.y + near.z - maxf(near.x, maxf(near.y, near.z))      # 0 on an edge
		var chip := maxf(ns((p + c) * 0.075 + Vector3.ONE * off) + 0.1, 0.0) * 9.0 * exp(-edge * 0.28) + 1.1 * exp(-edge * 0.9)
		var into := -Vector3(p.x / h.x, p.y / h.y, p.z / h.z).normalized()
		var res := p + into * chip + Vector3(ns(p * 0.13 + Vector3.ONE * off), ns(Vector3(p.z, p.x, p.y) * 0.13), ns(Vector3(p.y, p.z, p.x) * 0.13)) * 0.9
		if deep.is_valid() and u < side and q.y > h.z - 1.0:
			var cut: float = deep.call(p.x, p.y)
			res.z -= cut
			last[0] -= cut * 0.21
		if over.is_valid() and u > side:
			var lift: float = over.call(p.x, p.z)
			res.y += lift
			last[0] = 0.62 + lift * 0.1
		return c + res,
		func(_u: float, _v: float) -> float: return last[0], {"front": false})


## The front, sunk by hand and worn by weather: the Wall's eye in its ring,
## rays about it, a border.
func _worn(x: float, y: float) -> float:
	var wear := 0.65 + 0.9 * ns(Vector3(x * 0.05, y * 0.05, 40.0))
	var r := Vector2(x, y).length()
	var cut := 0.0
	cut = maxf(cut, smoothstep(1.5, 0.5, absf(r - 20.0)))
	cut = maxf(cut, smoothstep(1.4, 0.4, absf(r - 13.0)))
	var lid := 8.0 * (1.0 - pow(absf(x) / 13.0, 2.0))
	cut = maxf(cut, smoothstep(1.3, 0.4, absf(absf(y) - maxf(lid, 0.0))) if absf(x) < 12.5 else 0.0)
	cut = maxf(cut, smoothstep(4.0, 3.0, r))
	if absf(x) > 23.0 and absf(x) < 54.0:       # long rays to either side
		var fan := absf(fposmod(atan2(y, absf(x) - 8.0) * 7.0 / PI + 0.5, 1.0) - 0.5)
		cut = maxf(cut, smoothstep(0.16, 0.08, fan) if absf(y) < 21.0 else 0.0)
	cut = maxf(cut, smoothstep(1.2, 0.4, absf(maxf(absf(x) - 34.0, absf(y)) - 23.5)))
	return cut * 3.2 * clampf(wear, 0.3, 1.0)


## A sword laid along the lid, grown soft with age.
func _effigy(x: float, z: float) -> float:
	var up := 0.0
	up = maxf(up, smoothstep(3.4, 2.2, absf(z)) * smoothstep(34.0, 30.0, x) * smoothstep(-22.0, -20.0, x))
	up = maxf(up, smoothstep(9.5, 8.5, absf(z)) * smoothstep(2.6, 1.6, absf(x + 23.0)))
	up = maxf(up, smoothstep(2.0, 1.2, absf(z)) * smoothstep(-37.0, -35.0, x) * smoothstep(-22.0, -23.0, x))
	up = maxf(up, smoothstep(3.6, 2.4, Vector2(x + 38.0, z).length()))
	return up * 4.0 * clampf(0.75 + 0.8 * ns(Vector3(x * 0.06, z * 0.06, 12.0)), 0.25, 1.0)


func chest_casket() -> void:
	_block(Vector3(0, 6, 0), Vector3(146, 12, 88), 12, 72)
	_block(Vector3(0, 42, 31), Vector3(130, 60, 10), 60, 300, _worn)
	_block(Vector3(0, 42, -31), Vector3(130, 60, 10), 10, 48)
	for s: float in [-1.0, 1.0]:
		_block(Vector3(s * 60, 42, 0), Vector3(10.5, 60, 53), 12, 48)


func chest_casket_lid() -> void:
	_block(Vector3(0, 7, 36), Vector3(140, 14, 82), 14, 84)
	_block(Vector3(0, 17, 36), Vector3(104, 9, 46), 44, 150, Callable(), _effigy)
