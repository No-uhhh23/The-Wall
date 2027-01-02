extends "res://scripts/loot/loot_kit.gd"
## What comes off a beast: hides, horns, teeth, shell and what was inside.
## Part of the loot smithy (loot_smith.gd). An s_<shape> method serves every
## item with that shape in LootCatalog; a method named after an item is that
## item's own design.

const GOLD := Color("#d8a440")
const SILVER := Color("#b9bfcc")
const IRON := Color("#4c4f58")
const BRONZE := Color("#a8743c")
const LEATHER := Color("#5e3a22")
const TWINE := Color("#a88a5c")
const PAPER := Color("#d9c79c")
const INK := Color("#33241c")
const CORK := Color("#a87c4e")
const WOOD := Color("#7a5230")
const GLASS := Color("#b8d0cc")
const STONE := Color("#77716a")
const ICE := Color("#8cc4e0")
const VOID := Color("#140e0e")
const F := Vector3(0, 0, 1)      # toward the viewer


# --- hides -------------------------------------------------------------------

## A beast's skin: neck up, four legs, a tail.
func _skin(w := 1.0) -> PackedVector2Array:
	var half: Array[Vector2] = [Vector2(0, 9.4), Vector2(1.7, 9.2), Vector2(2.6, 7.4), Vector2(4.4, 7.2), Vector2(7.2, 8.4), Vector2(7.9, 7.2), Vector2(6.0, 5.0), Vector2(5.1, 2.4),
		Vector2(5.0, -0.6), Vector2(5.5, -3.2), Vector2(7.6, -6.2), Vector2(6.9, -7.6), Vector2(4.6, -6.3), Vector2(2.6, -6.2), Vector2(1.0, -7.0), Vector2(0.55, -9.0)]
	var pts := []
	for p in half:
		pts.append(Vector2(p.x * w * rng.randf_range(0.93, 1.07), p.y * rng.randf_range(0.97, 1.03)))
	pts.append(Vector2(0, -10.6))
	for i in range(half.size() - 1, 0, -1):
		pts.append(Vector2(-half[i].x * w * rng.randf_range(0.9, 1.08), half[i].y * rng.randf_range(0.96, 1.04)))
	return shape(pts, 3)


func _hide_h(p: Vector2, u: float) -> float:
	return 0.55 * ns(Vector3(p.x * 0.22, p.y * 0.22, 3)) + 1.1 * pow(u, 5.0) * (0.5 + ns(Vector3(p.x * 0.2, p.y * 0.2, 9))) + 0.35 * exp(-p.x * p.x * 0.6)


func _comb(p: Vector2) -> Vector2:
	return Vector2(p.x * 0.16, -1.0).normalized()


func _hung(f: Callable) -> void:
	at(Vector3.ZERO, turnm(-0.12, 0.28, 0.1), f)


func _pelt(hair := 170, len := 2.1, wid := 0.75) -> PackedVector2Array:
	var o := _skin()
	at(Vector3(0, 0, -0.35), Basis().scaled(Vector3(1.05, 1.04, 1)), func(): sheet(K(c1.lerp(Color("#c8a67c"), 0.5)), o, _hide_h, 0.75))
	sheet(A("fur"), o, _hide_h, func(p: Vector2, u: float) -> float:
		return (0.88 - 0.3 * exp(-p.x * p.x * 0.35)) * (1.0 - 0.15 * u + 0.35 * ns(Vector3(p.x * 1.6, p.y * 0.4, 5))))
	if hair > 0:
		var pts := inside(o, hair)
		pts.sort_custom(func(a: Vector2, c: Vector2) -> bool: return a.y < c.y)
		var back := []
		var side := []
		for p: Vector2 in pts:
			(back if absf(p.x) < 1.5 else side).append(p)
		tufts(A("fur"), side, _comb, len, wid, _hide_h)
		tufts(K(c1.darkened(0.3), "fur"), back, _comb, len * 1.1, wid, _hide_h)
	return o


func s_pelt() -> void:
	_hung(func():
		_pelt()
		tufts(B("fur"), inside(_skin(0.7), 26), _comb, 2.0, 0.6, _hide_h))


func aurochs_hide() -> void:
	_hung(func(): _pelt(210, 3.2, 0.7))


func boar_hide() -> void:
	_hung(func():
		_pelt(170, 1.5, 0.5)
		for i in 12:
			spike(K(Color("#4a5a2c")), Vector3(rng.randf_range(-0.8, 0.8), 6.5 - i * 1.1, 0.7), Vector3(rng.randf_range(-0.4, 0.4), 0.7, 1), 1.9, 0.28))


func briar_pelt() -> void:
	_hung(func():
		_pelt()
		_briars(false))


func bramble_pelt() -> void:
	_hung(func():
		_pelt(190, 2.6, 0.8)
		_briars(true))


func _briars(flowers: bool) -> void:
	for k in 3:
		var x := (k - 1) * 3.0
		var pts: Array[Vector3] = []
		for i in 6:
			pts.append(Vector3(x + sin(i * 1.7 + k * 2.0) * 1.7, 6.5 - i * 2.6, 1.0 + 0.4 * sin(i * 2.3)))
		limb(K(Color("#4a4a24"), "wood"), pts, [[0, 0.26], [1, 0.1]], {"sides": 6, "tone0": 0.8})
		for i in 5:
			var p := pts[i].lerp(pts[i + 1], 0.5)
			spike(K(Color("#a08850")), p, Vector3(rng.randf_range(-1, 1), 0.3, 1), 1.0, 0.14, 5)
			for q in 2:
				leaf(K(c2.lightened(0.08)), p + Vector3(0, q * 0.7, 0.2), Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.8), 0.5), F, 1.6, 1.0, {"n": 4, "fold": 0.3})
		if flowers and k != 1:
			_bloom(pts[2 + k / 2] + Vector3(0, 0, 0.5), Vector3(0.1, 0.1, 1), 1.5, 5, K(Color("#d890a8")), K(Color("#e0b850")))


func stalker_pelt() -> void:
	_hung(func():
		_pelt(190, 2.6, 0.55)
		for i in 9:
			spike(K(Color("#8a7a62")), Vector3(rng.randf_range(-0.5, 0.5), 6.8 - i * 1.4, 0.7), Vector3(rng.randf_range(-0.5, 0.5), -0.5, 1), 2.2, 0.3))


func rime_pelt() -> void:
	_hung(func():
		_pelt(210, 2.9, 0.7)
		for i in 10:
			crystal(K(ICE, "gem"), Vector3(rng.randf_range(-4, 4), rng.randf_range(-5, 6.5), 0.8), Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.2, 1), 1), rng.randf_range(1.2, 2.2), 0.4))


func frostpeak_pelt() -> void:
	_hung(func(): _pelt(220, 2.6, 0.7))


func ember_hide() -> void:
	_hung(func():
		_pelt(120, 1.8, 0.8)
		for k in 9:
			var p := Vector2(rng.randf_range(-4, 4), rng.randf_range(-5, 6))
			var pts := []
			for i in 4:
				pts.append(Vector3(p.x, p.y, _hide_h(p, 0.5) + 0.42))
				p += Vector2(rng.randf_range(-1.4, 1.4), rng.randf_range(-1.6, 0.2))
			tb(GL(), pts, [[0, 0.05], [0.5, 0.17], [1, 0.03]], {"sides": 5}))


func shimmer_hide() -> void:
	_hung(func():
		_pelt(150, 2.4, 0.7)
		tufts(K(Color("#86b4d8"), "fur"), inside(_skin(0.8), 30), _comb, 2.3, 0.6, _hide_h)
		tufts(K(Color("#c893c8"), "fur"), inside(_skin(0.8), 30), _comb, 2.3, 0.6, _hide_h)
		for i in 8:
			cut(K(Color("#c8b8f0"), "gem"), Vector3(rng.randf_range(-3.6, 3.6), rng.randf_range(-5, 6), 0.9), Vector3(0, 0.2, 1), 0.45, 6))


## Scaled, not furred.
func sandscale_hide() -> void:
	_hung(func():
		var o := _pelt(0)
		for row in 15:
			for col in 15:
				var p := Vector2(-7.4 + col * 1.1 + 0.55 * (row % 2), -6.4 + row)
				if not Geometry2D.is_point_in_polygon(p / 0.95, o):
					continue
				var big := 1.5 - 0.05 * absf(p.x)
				leaf(A("gloss") if absf(p.x) > 1.4 else B("gloss"), Vector3(p.x, p.y + 0.6, _hide_h(p, 0.4) + 0.14), Vector3(0, -1, 0.3), F, big * 1.1, big,
					{"n": 3, "fold": -0.3, "w": [[0, 0.8], [0.45, 1.0], [1, 0.15]], "col": grey(rng.randf_range(0.7, 1.05))}))


func ironhide() -> void:
	_hung(func():
		_pelt(150, 1.3, 0.6)
		for i in 7:
			var p := Vector3(rng.randf_range(-4, 4), rng.randf_range(-5, 6), 0.4)
			var d := Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, 0.8), 1).normalized()
			tb(K(WOOD, "wood"), [p, p + d * rng.randf_range(1.4, 3.4)], 0.17, {"sides": 7})
			ring(K(Color("#7a2a22")), p + d * 0.5, d, 0.2, 0.09)
		for i in 5:
			var p := Vector3(rng.randf_range(-4, 4), rng.randf_range(-5, 6), 0.8)
			tb(K(Color("#8a6a60")), [p, p + Vector3(1.0, 0.8, 0.05), p + Vector3(1.8, 1.9, 0)], [[0, 0.03], [0.5, 0.16], [1, 0.03]]))


## A bat's wing skin: thin leather between finger bones.
func dusk_membrane() -> void:
	at(Vector3.ZERO, turnm(-0.1, 0.25, 0.1), func():
		var hub := Vector2(-6.5, 5.5)
		var tips: Array[Vector2] = [Vector2(7.8, 7.6), Vector2(8.6, 0.4), Vector2(4.6, -5.8), Vector2(-2.0, -8.4), Vector2(-7.0, -6.6)]
		var pts := [Vector3(hub.x, hub.y, 1)]
		for i in tips.size():
			pts.append(Vector3(tips[i].x, tips[i].y, 1))
			if i < tips.size() - 1:
				pts.append(((tips[i] + tips[i + 1]) * 0.5).lerp(hub, 0.24))
		sheet(A(), shape(pts, 5), func(p: Vector2, _u: float) -> float: return 0.4 * sin((p - hub).angle() * 9.0) + 0.5 * ns(Vector3(p.x, p.y, 0) * 0.2),
			func(p: Vector2, u: float) -> float: return 0.75 + 0.35 * u + 0.25 * ns(Vector3(p.x, p.y, 0) * 0.7), hub.lerp(Vector2(1, -1), 0.35), 10)
		for t in tips:
			var m := hub.lerp(t, 0.5) + Vector2(0.4, 0.6)
			limb(B(), [Vector3(hub.x, hub.y, 0.3), Vector3(m.x, m.y, 0.55), Vector3(t.x, t.y, 0.3)], [[0, 0.42], [0.5, 0.26], [1, 0.06]], {"sides": 8})
		spike(K(Color("#c8b890"), "gloss"), Vector3(hub.x, hub.y, 0.3), Vector3(-0.5, 1, 0.2), 2.4, 0.5, 8))


## A fleece, rolled into a loose heap of curls.
func s_wool() -> void:
	blob(K(c1.darkened(0.25), "fur"), Vector3(0, 2.6, 0), Vector3(6.4, 3.8, 5), 0.1)
	for i in 40:
		var a := i * 2.4
		var y := 1.0 - i / 39.0 * 1.15
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var p := Vector3(cos(a) * q * 7.2, y * 4.6 + 4.0, sin(a) * q * 5.4)
		var s := rng.randf_range(1.5, 2.2)
		blob(A("fur"), p * 0.82, Vector3.ONE * s, 0.12, 2.0, rng.randf_range(0.74, 0.95), 6, 9)
		at(p, along(p - Vector3(0, 3, 0), rng.randf() * TAU), func():
			var pts := []
			for k in 9:
				pts.append(Vector3(cos(k * 0.95), 0.1 + k * 0.05, sin(k * 0.95)) * s * (0.92 - k * 0.085))
			tb(A("fur"), pts, [[0, s * 0.12], [0.6, s * 0.2], [1, s * 0.1]], {"sides": 6, "steps": 2, "col": grey(rng.randf_range(0.86, 1.05))}))
	for s: float in [-1.0, 1.0]:
		tb(K(LEATHER), [Vector3(s * 2.6, 9.6, 0.5), Vector3(s * 3.4, 7.2, 6.0), Vector3(s * 3.2, 2.0, 7.4), Vector3(s * 2.8, -0.6, 5.0)], 0.5, {"sq": Vector2(1.4, 0.5)})


# --- bones, horns, teeth -------------------------------------------------------

## The raw end a claw or horn came out of, with its fringe of fur.
func _socket(p: Vector3, d: Vector3, r: float) -> void:
	at(p, along(d), func():
		turn(B(), 0.0, [[r * 0.7, -r], [r * 1.12, -r * 0.7], [r * 1.18, -r * 0.1], [r, r * 0.25]], 14)
		for i in 9:
			var a := TAU * i / 9.0
			var o := Vector3(sin(a), 0, cos(a))
			leaf(B("fur"), o * r * 1.02 + UP * 0.1, o * 0.35 + UP, o, r, r * 0.75, {"n": 3, "curl": 0.1}))


func s_claw() -> void:
	limb(A("gloss"), [Vector3(-4.6, -6.6, 0), Vector3(-4.4, 0.6, 0.6), Vector3(-0.4, 6.4, 0.5), Vector3(7.2, 7.0, 0)], [[0, 2.5], [0.3, 2.15], [0.7, 1.1], [1, 0.03]], {"rings": 9, "rings_to": 0.4, "depth": 0.05, "sq": Vector2(0.75, 1.0), "sides": 14, "steps": 8})
	_socket(Vector3(-4.6, -6.4, 0), Vector3(0.02, 1, 0.05), 2.5)
	if lit:
		tb(GL(), [Vector3(-3.0, -3.0, 2.0), Vector3(-2.4, 1.6, 2.1), Vector3(0.4, 5.4, 1.6), Vector3(4.4, 6.6, 0.7)], [[0, 0.05], [0.4, 0.2], [1, 0.04]], {"sides": 6})


func bear_claw() -> void:
	for i in 3:
		at(Vector3(-3.6 + i * 3.7, -1.0 + (1.0 if i == 1 else 0.0), -0.2 * absf(i - 1.0)), turnm(0, 0.3, 0.16 - i * 0.16).scaled(Vector3.ONE * 0.82), s_claw)


## A crystal sickle.
func mantis_blade() -> void:
	at(Vector3.ZERO, turnm(0, 0.3, 0.0), func():
		plate(K(c1.darkened(0.25), "gem"), shape([Vector3(-6.4, -8.0, 1), Vector2(-6.6, -2.0), Vector2(-3.4, 4.6), Vector2(2.4, 8.2), Vector3(9.4, 7.6, 1), Vector2(3.4, 5.4), Vector2(-0.6, 1.4), Vector2(-2.6, -3.4), Vector3(-3.0, -8.0, 1)], 6), 0.7, {"bev": 1.1, "e": 0.08})
		for i in 6:
			var t := i / 5.0
			spike(A("gem"), Vector3(-2.4, -2.2, 0).lerp(Vector3(3.6, 5.6, 0), t) + Vector3(-0.8, 0.9, 0) * sin(t * PI), Vector3(1, -0.8, 0), 1.5 - t * 0.5, 0.36, 5)
		limb(B("gloss"), [Vector3(-4.7, -7.4, 0), Vector3(-4.9, -9.2, 0), Vector3(-3.6, -11.0, 0)], [[0, 1.9], [0.5, 1.4], [1, 1.7]], {"sides": 12})
		tb(GL(), [Vector3(-4.7, -5.4, 0.8), Vector3(-4.2, -0.4, 0.8), Vector3(-0.6, 5.0, 0.8), Vector3(5.0, 7.3, 0.6)], [[0, 0.06], [0.5, 0.16], [1, 0.04]], {"sides": 6}))


func gryphon_talon() -> void:
	limb(A("gloss"), [Vector3(-3.0, -2.0, 0), Vector3(-3.2, 2.6, 0.6), Vector3(0.6, 6.4, 0.5), Vector3(6.6, 4.6, 0)], [[0, 2.0], [0.4, 1.7], [0.75, 0.8], [1, 0.03]], {"sides": 14, "steps": 8, "tone0": 0.8})
	limb(K(Color("#c89a3c"), "gloss"), [Vector3(-2.6, -9.2, 0), Vector3(-3.2, -5.6, 0), Vector3(-3.0, -1.4, 0.1)], [[0, 1.9], [0.5, 2.3], [1, 2.1]], {"rings": 5, "rings_to": 1.2, "depth": 0.14, "tone0": 0.75})
	for i in 6:
		leaf(K(Color("#7a5430"), "fur"), Vector3(-2.6 + (i - 2.5) * 0.7, -8.4, 1.2), Vector3((i - 2.5) * 0.25, -1, 0.3), F, 3.4, 1.2, {"n": 4})


func frost_claw() -> void:
	s_claw()
	for i in 5:
		crystal(K(ICE, "gem"), Vector3(rng.randf_range(-5.6, -3.2), rng.randf_range(-5, -2.6), 1.9), Vector3(rng.randf_range(-0.8, 0.8), 0.6, 1), 2.2, 0.45)


func s_fang() -> void:
	at(Vector3.ZERO, turnm(0, 0.2, -0.42), func():
		limb(A("gloss"), [Vector3(-1.2, -8.6, 0), Vector3(-1.0, -2.6, 0), Vector3(0.5, 3.6, 0), Vector3(3.8, 9.6, 0)], [[0, 1.8], [0.25, 2.1], [0.6, 1.35], [1, 0.03]], {"sides": 16, "steps": 8, "lump": 0.05, "tone0": 0.55})
		for i in 3:
			ink(K(c2.lerp(c1, 0.3)), [Vector3(-1.9 + i * 0.7, -6.0 + i, 1.9), Vector3(-1.6 + i * 0.7, -3.0 + i, 2.15), Vector3(-1.0 + i * 0.5, 0.4, 1.8)], 0.16)
		blob(K(Color("#9a4a42"), "gloss"), Vector3(-1.2, -8.4, 0), Vector3(2.1, 1.3, 2.1), 0.2, 2.2, 0.8))


func wyrm_fang() -> void:
	at(Vector3.ZERO, turnm(0, 0.2, -0.42), func():
		limb(A("gloss"), [Vector3(-2.2, -9.2, 0), Vector3(-1.6, -2.6, 0), Vector3(1.0, 4.4, 0), Vector3(5.6, 10.4, 0)], [[0, 2.7], [0.25, 2.7], [0.6, 1.6], [1, 0.03]], {"sides": 16, "steps": 10, "rings": 14, "rings_to": 0.6, "depth": 0.05, "tone0": 0.5})
		at(Vector3(-1.8, -4.6, 0), along(Vector3(0.1, 1, 0)), func():
			turn(K(IRON, "metal"), 0.0, [[2.7, -1.1], [3.1, -0.9], [2.95, 0.0], [3.1, 0.9], [2.7, 1.1]], 20))
		chain(K(IRON, "metal"), Vector3(-3.0, -5.0, 2.4), Vector3(-5.0, -11.0, 1.8), 5, 0.9))


func relic_frostfang() -> void:
	at(Vector3.ZERO, turnm(0, 0.2, -0.42), func():
		var m := K(SILVER, "metal")
		limb(K(c1.darkened(0.08), "gem"), [Vector3(-1.2, -6.6, 0), Vector3(-1.0, -1.6, 0), Vector3(0.5, 4.2, 0), Vector3(3.6, 10.2, 0)], [[0, 2.0], [0.25, 2.2], [0.6, 1.4], [1, 0.03]], {"sides": 9, "steps": 6})
		at(Vector3(-1.2, 0, 0), Basis(), func():
			turn(m, -9.4, [[0.6, 0.0], [1.7, 0.4], [2.3, 1.4], [2.3, 2.6], [2.6, 2.9], [2.6, 3.5], [2.2, 3.8]], 18)
			for i in 6:
				var o := Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0))
				leaf(m, o * 2.2 + UP * -5.8, UP, o, 2.8, 1.5, {"n": 4, "curl": -0.05})
			ring(m, Vector3(0, -10.4, 0), F, 1.0, 0.26))
		for i in 3:
			ink(GL(), [Vector3(-1.6, -3.6 + i * 2.4, 2.35 - i * 0.15), Vector3(-0.6, -2.4 + i * 2.4, 2.4 - i * 0.2), Vector3(0.4, -3.4 + i * 2.4, 2.3 - i * 0.2)], 0.3))


func _tusk(o := {}) -> void:
	limb(A("gloss"), [Vector3(-7.2, -5.4, 0), Vector3(-3.0, -5.6, 0.8), Vector3(3.2, -2.0, 0.8), Vector3(6.0, 7.8, 0)], [[0, 2.5], [0.4, 2.2], [0.75, 1.2], [1, 0.04]], {"sides": 16, "steps": 9, "rings": 12, "rings_to": 0.5, "depth": 0.04, "tone0": 0.6}.merged(o, true))


func s_tusk() -> void:
	_tusk()
	_socket(Vector3(-7.0, -5.4, 0), Vector3(1, 0.05, 0.1), 2.3)


func stormhorn() -> void:
	_tusk({"rings": 16, "rings_to": 0.75, "depth": 0.12})
	_socket(Vector3(-7.0, -5.4, 0), Vector3(1, 0.05, 0.1), 2.3)
	for q: Array in [[Vector3(-2.6, -3.2, 2.0), 1.0], [Vector3(2.6, 0.2, 1.8), 0.8]]:   # sparks still climbing it
		var p: Vector3 = q[0]
		var s: float = q[1]
		tb(GL(), [p, p + Vector3(1.2, 1.4, 0.3) * s], 0.14, {"sides": 5})
		tb(GL(), [p + Vector3(1.2, 1.4, 0.3) * s, p + Vector3(0.7, 2.3, 0.4) * s], 0.13, {"sides": 5})
		tb(GL(), [p + Vector3(0.7, 2.3, 0.4) * s, p + Vector3(2.4, 4.2, 0.2) * s], [[0, 0.13], [1, 0.02]], {"sides": 5})


func relic_boar_king() -> void:
	_tusk({"rings": 0.0})
	at(Vector3(-7.4, -5.5, 0), along(Vector3(1, 0, 0.1)), func():
		turn(K(GOLD, "metal"), 0.0, [[1.6, -1.0], [2.7, -0.8], [3.0, -0.2], [2.7, 0.2], [2.7, 1.6], [3.0, 1.9], [2.7, 2.3]], 20))
	for i in 6:   # every hunter it killed, scratched along its length
		var t := i / 5.0
		var p := Vector3(-3.6, -5.2, 2.95).lerp(Vector3(3.8, 0.8, 2.3), t) + Vector3(0.4, -0.7, 0) * sin(t * PI)
		ink(GL() if i % 2 == 0 else K(INK), [p + Vector3(-0.2, -1.0, 0), p + Vector3(0.0, -0.2, 0.05), p + Vector3(0.4, 0.8, 0)], 0.34)


func thorn_tusk() -> void:
	_tusk({"tone0": 0.5})
	_socket(Vector3(-7.0, -5.4, 0), Vector3(1, 0.05, 0.1), 2.3)
	var pts: Array[Vector3] = []
	for i in 12:
		var t := i / 11.0
		var c := Vector3(-6.0, -5.4, 0.4).lerp(Vector3(4.4, 2.2, 0.4), t) + Vector3(1.2, -2.2, 0.4) * sin(t * PI)
		pts.append(c + Vector3(-0.4 * sin(i * 1.6), sin(i * 1.6), cos(i * 1.6)) * lerpf(2.8, 1.4, t))
	tb(K(Color("#5a6a30"), "wood"), pts, [[0, 0.3], [1, 0.1]], {"sides": 6})
	for i in range(1, 11, 2):
		spike(K(Color("#c8b078")), pts[i], Vector3(0.1, 0.8, 0.8), 1.1, 0.16, 5)


## A ram's horn, curling round on itself.
func s_horn() -> void:
	_ramhorn(1.5, 0.12)
	_socket(Vector3(-0.2, -6.5, -1.0), Vector3(-1, 0.06, 0.2), 2.3)


func _ramhorn(turns: float, depth: float) -> void:
	var pts := []
	var n := int(turns * 9)
	for i in n + 1:
		var a := -PI * 0.5 - TAU * turns * i / n
		var q := 6.4 * pow(0.5, i / 9.0 * 0.62)
		pts.append(Vector3(cos(a) * q, sin(a) * q, lerpf(-1.0, 3.2, float(i) / n)))
	limb(A("gloss"), pts, [[0, 2.5], [0.4, 1.9], [0.8, 0.9], [1, 0.06]], {"rings": 26, "rings_to": 0.95, "depth": depth, "sides": 14, "steps": 3, "tone0": 0.65, "sq": Vector2(1.0, 0.86)})


func imp_horn() -> void:
	limb(A("gloss"), [Vector3(-3.4, -7.6, 0), Vector3(-4.6, -1.0, 0.4), Vector3(0.4, 4.4, 0.4), Vector3(2.6, 9.2, 0)], [[0, 2.4], [0.4, 1.7], [0.75, 0.9], [1, 0.03]], {"rings": 12, "rings_to": 0.8, "depth": 0.12, "steps": 7, "tone0": 1.0, "tone1": 0.55})
	_socket(Vector3(-3.3, -7.6, 0), Vector3(-0.1, 1, 0), 2.3)


func relic_ram_kings_horn() -> void:
	_ramhorn(1.35, 0.1)
	var gold := K(GOLD, "metal")
	at(Vector3(-0.2, -6.5, -1.0), along(Vector3(1, 0.06, -0.2)), func():
		turn(gold, 0.0, [[2.0, -1.0], [2.6, -0.6], [2.6, 0.4], [3.0, 0.8], [3.7, 1.9], [3.9, 2.2], [3.4, 2.1], [2.0, 0.6]], 22))
	for q: Array in [[Vector3(-5.5, -2.4, -0.3), Vector3(-0.5, 0.86, 0.1), 2.15], [Vector3(-2.2, 4.5, 0.6), Vector3(0.9, 0.4, 0.15), 1.75]]:
		var r: float = q[2]
		at(q[0], along(q[1]), func():
			turn(gold, 0.0, [[r, -0.7], [r * 1.12, -0.5], [r * 1.08, 0.0], [r * 1.12, 0.5], [r, 0.7]], 18))
		set_stone(GL(), gold, q[0] + Vector3(0, 0, r * 1.05), F, 0.7)


## A war horn on a strap.
func s_warhorn() -> void:
	limb(A("gloss"), [Vector3(-7.4, 3.4, 0), Vector3(-3.6, -3.6, 0.4), Vector3(3.0, -4.2, 0.4), Vector3(8.0, 2.4, 0)], [[0, 2.7], [0.35, 1.9], [0.75, 1.0], [1, 0.6]], {"rings": 14, "rings_to": 0.5, "depth": 0.03, "sides": 16, "steps": 8, "tone0": 0.75, "tone1": 0.9})
	var m := K(BRONZE if id == "old_war_horn" else GOLD, "metal")
	at(Vector3(-7.5, 3.6, 0), along(Vector3(-0.5, 0.86, 0)), func():
		turn(m, 0.0, [[2.6, -1.4], [2.9, -1.2], [2.8, 0.0], [3.3, 0.7], [3.5, 1.0], [3.2, 1.1], [2.5, 0.4]], 22)
		turn(K(VOID), 0.0, [[2.6, 0.55], [0.0, 0.5]], 18))
	at(Vector3(8.0, 2.4, 0), along(Vector3(0.6, 0.8, 0)), func():
		turn(m, 0.0, [[0.7, -1.2], [0.85, -0.6], [0.65, 0.2], [0.8, 0.7], [1.15, 1.2], [0.9, 1.3], [0.4, 0.9]], 14))
	at(Vector3(0.0, -4.15, 0.4), along(X), func(): turn(m, 0.0, [[1.5, -0.6], [1.72, -0.4], [1.62, 0.0], [1.72, 0.4], [1.5, 0.6]], 16))
	ribbon(K(LEATHER), [Vector3(-6.0, 1.0, 1.2), Vector3(-5.0, 6.4, 0.6), Vector3(0.4, 9.0, 0.2), Vector3(5.6, 6.2, 0.6), Vector3(6.6, 0.6, 1.0)], 0.9)


func s_antler() -> void:
	var fin := "gem" if id == "prism_antler" else "plain"
	var main: Array[Vector3] = [Vector3(-3.4, -8.4, 0), Vector3(-4.4, -3.0, 0.4), Vector3(-1.2, 2.8, 0.8), Vector3(4.2, 5.6, 0.3), Vector3(6.4, 9.8, 0)]
	limb(A(fin), main, [[0, 1.5], [0.3, 1.05], [0.7, 0.75], [1, 0.05]], {"lump": 0.1, "sides": 10, "tone0": 0.55})
	for q: Array in [[main[1], Vector3(1.6, -0.8, 1.6), Vector3(3.6, 2.0, 1.8), 0.8], [main[1].lerp(main[2], 0.6), Vector3(-4.8, 3.6, 0), Vector3(-5.0, 7.4, 0.3), 0.75],
			[main[2].lerp(main[3], 0.4), Vector3(0.2, 6.6, 0.2), Vector3(0.6, 10.0, 0.4), 0.65], [main[3], Vector3(7.4, 5.0, 0.6), Vector3(9.4, 6.6, 0.6), 0.5]]:
		limb(A(fin), [q[0], q[1], q[2]], [[0, q[3]], [0.5, q[3] * 0.7], [1, 0.04]], {"lump": 0.08, "sides": 9, "tone0": 0.7})
	at(Vector3(-3.3, -8.6, 0), along(Vector3(-0.1, 1, 0)), func():
		turn(A(fin), 0.0, [[0.8, -1.2], [1.4, -0.6], [2.2, 0.0], [2.0, 0.5], [1.4, 0.7]], 12))
	if fin == "gem":
		for p: Vector3 in [Vector3(-4.4, -5.0, 1.1), Vector3(-2.8, 1.0, 1.4), Vector3(1.8, 4.6, 1.2)]:
			crystal(GL(), p, Vector3(0.4, 0.5, 1), 2.0, 0.42)


func warden_antler() -> void:
	s_antler()
	moss(K(Color("#5a7a34"), "fur"), [Vector3(-4.2, -4.6, 0.9), Vector3(-3.6, -1.2, 1.0), Vector3(-0.8, 3.4, 1.3), Vector3(3.0, 5.6, 0.9)], 0.8)
	tb(K(Color("#4a6a30")), [Vector3(-0.8, 3.0, 1.0), Vector3(-0.4, 0.0, 1.4), Vector3(-0.8, -2.4, 1.0)], [[0, 0.14], [1, 0.05]])


## A strider's jointed leg.
func s_bone() -> void:
	var pts: Array[Vector3] = [Vector3(-7.6, -7.0, 0), Vector3(-3.4, 3.0, 0.6), Vector3(2.8, 6.8, 0.4), Vector3(8.0, -7.6, 0)]
	for i in 3:
		var a := pts[i]
		var d := pts[i + 1]
		limb(A("gloss"), [a, a.lerp(d, 0.5) + Vector3(0.3, 0.2, 0), d], [[0, 1.4 - i * 0.25], [0.12, 0.95 - i * 0.18], [0.8, 0.8 - i * 0.18], [1, 1.1 if i < 2 else 0.04]], {"sides": 9, "tone0": 0.8, "tone1": 0.95})
		for k in 5:
			spike(B(), a.lerp(d, 0.2 + k * 0.15), Vector3(0.6, 0.7, 0.4) if k % 2 else Vector3(-0.7, 0.3, 0.6), 1.5, 0.18, 5)
	for i: int in [1, 2]:
		blob(B("gloss"), pts[i], Vector3.ONE * (1.6 - i * 0.15), 0.1)
	_socket(pts[0], pts[1] - pts[0], 1.3)


## A sun-bleached steer: long face, eye rings, horns.
func s_skull() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.42, 0), func():
		loft(A(), [[8.0, 0, -1.6, 0.6, 0.4], [7.4, 0, -1.2, 2.9, 1.7], [5.6, 0, -0.6, 3.8, 2.6], [3.4, 0, 0, 3.7, 2.7], [1.0, 0, 0.5, 2.6, 2.3], [-2.4, 0, 0.9, 1.9, 1.7], [-5.4, 0, 0.9, 2.1, 1.4], [-7.0, 0, 0.8, 1.6, 0.9], [-7.6, 0, 0.7, 0.3, 0.3]], 20, 2.5, false, grey(0.92))
		both_x(func():
			at(Vector3(2.75, 3.2, 1.75), along(Vector3(0.75, 0.05, 1)), func():
				turn(A(), 0.0, [[1.0, -0.4], [1.35, 0.1], [1.2, 0.45], [0.85, 0.2]], 14)
				turn(K(VOID), 0.0, [[0.95, 0.12], [0.0, 0.1]], 14))
			limb(K(VOID), [Vector3(0.55, -4.0, 2.42), Vector3(0.8, -5.4, 2.32), Vector3(0.5, -6.4, 2.0)], [[0, 0.06], [0.5, 0.42], [1, 0.05]], {"sides": 8})
			limb(B("gloss"), [Vector3(2.8, 6.0, -0.8), Vector3(6.4, 6.4, -0.6), Vector3(8.8, 9.0, 0.4), Vector3(8.4, 12.0, 1.0)], [[0, 1.3], [0.4, 0.95], [1, 0.04]], {"rings": 10, "rings_to": 0.5}))
		for q: Array in [[Vector3(-1.0, 7.0, 1.35), Vector3(-0.3, 5.6, 2.15), Vector3(-0.8, 4.4, 2.65)], [Vector3(0.2, 1.8, 2.95), Vector3(0.1, 0.0, 2.85), Vector3(0.3, -2.0, 2.7)]]:
			ink(K(Color("#7a6248")), q, 0.2))


func secret_vulture_charm() -> void:
	_teeth_cord(K(Color("#4a4248"), "gloss"), true)


func s_necklace() -> void:
	_teeth_cord(A("gloss"), false)


func _cord_loop(key: String, r: Vector2, c: Vector3, w: float, beads := 0, bead := "") -> void:
	var pts: Array[Vector3] = []
	for i in 21:
		var a := -PI * 0.5 + 0.16 + (TAU - 0.32) * i / 20.0
		pts.append(c + Vector3(cos(a) * r.x * (1.0 + 0.04 * sin(a * 3.0)), sin(a) * r.y, 0.3 * sin(a * 2.0)))
	tb(key, pts, w, {"sides": 7, "steps": 3})
	for i in beads:
		ball(bead, pts[1 + int(i * 18.0 / maxi(beads - 1, 1))], w * 2.3, 10)


func _teeth_cord(tooth: String, feathers: bool) -> void:
	_cord_loop(B(), Vector2(6.4, 7.6), Vector3(0, 2.0, 0), 0.24, 10, K(BRONZE, "metal"))
	for i in 7:
		var k := i - 3
		var a := -PI * 0.5 + k * 0.27
		var p := Vector3(cos(a) * 6.4, 2.0 + sin(a) * 7.6, 0.4)
		var l := 4.6 - absf(k) * 0.55
		ring(K(TWINE), p, X, 0.42, 0.13)
		if feathers and k % 2 != 0:
			_feather_at(K(Color("#4a4038"), "fur"), K(Color("#a8a090")), p, Vector3(k * 0.12, -1, 0.15), l * 1.3, 1.5)
			continue
		limb(tooth, [p + Vector3(0, 0.2, 0), p + Vector3(k * 0.08, -l * 0.5, 0.3), p + Vector3(k * 0.36, -l, 0)], [[0, 0.62], [0.35, 0.68], [1, 0.03]], {"sides": 10, "tone0": 0.7})


# --- shell and scale -----------------------------------------------------------

## Growth lines, -1..1: crowded toward the rim, bent and here and there missing,
## as shell really grows (a plain sine reads as a target).
func _growth(p: Vector2, u: float, w: float) -> float:
	var q := Vector3(p.x, p.y, 0) / w
	var t := 34.0 * pow(u, 1.5) + 3.4 * ns(q * 3.1) + 1.2 * ns(q * 9.0 + Vector3(5, 0, 0))
	return sin(t) * clampf(0.55 + 1.5 * ns(q * 4.3 + Vector3(0, 7, 0)), 0.05, 1.0) * smoothstep(0.12, 0.4, u)


## One keeled scale with growth lines, point down.
func _one_scale(key: String, rib: String, w: float, h: float, bright := 1.0) -> void:
	var o := shape([Vector2(0, h * 0.5), Vector2(w * 0.36, h * 0.42), Vector2(w * 0.5, h * 0.08), Vector2(w * 0.32, -h * 0.3), Vector3(0, -h * 0.5, 1), Vector2(-w * 0.32, -h * 0.3), Vector2(-w * 0.5, h * 0.08), Vector2(-w * 0.36, h * 0.42)], 5)
	var dome := func(p: Vector2, u: float) -> float: return (1.0 - u * u) * w * 0.16 + exp(-p.x * p.x / (w * w * 0.006)) * w * 0.05 * (1.0 - u * 0.4) + 0.0025 * w * _growth(p, u, w)
	sheet(key, o, dome, func(p: Vector2, u: float) -> float: return bright * (0.74 + 0.1 * _growth(p, u, w) + 0.22 * u + 0.25 * ns(Vector3(p.x * 2.2, p.y * 0.35, 3) / w * 4.0)), Vector2(0, h * 0.24), 30)
	tb(rib, [Vector3(0, h * 0.36, w * 0.14), Vector3(0, 0, w * 0.2), Vector3(0, -h * 0.46, w * 0.03)], [[0, w * 0.015], [0.4, w * 0.035], [1, w * 0.01]], {"sides": 7})


func s_scale() -> void:
	at(Vector3.ZERO, turnm(-0.15, 0.2, 0), func():
		for q: Array in [[-3.7, 1.6, -1.2, 0.42, 0.8], [3.7, 1.8, -0.9, -0.42, 0.86], [0.0, -1.0, 0.6, 0.0, 1.0]]:
			at(Vector3(q[0], q[1], q[2]), turnm(0, -float(q[0]) * 0.06, -float(q[3])), func(): _one_scale(A(), B("gloss"), 9.4, 14.5, q[4])))


func glass_scute() -> void:
	at(Vector3.ZERO, turnm(-0.15, 0.25, 0.1), func():
		plate(K(c1.darkened(0.25), "gem"), circle(Vector2.ZERO, 7.6, 6), 1.0, {"bev": 2.0, "e": 0.3})
		for i in 6:
			var d := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
			crystal(A("gem"), d * 4.6 + F * 0.6, d * 0.6 + F, 3.4 - (i % 2), 0.9)
		cut(GL(), Vector3(0, 0, 1.0), F, 1.9, 6))


static func _span(o: PackedVector2Array, y: float) -> Vector2:
	var lo := 99.0
	var hi := -99.0
	for i in o.size():
		var a := o[i]
		var c := o[(i + 1) % o.size()]
		if (a.y - y) * (c.y - y) <= 0.0 and absf(a.y - c.y) > 1e-5:
			var x := lerpf(a.x, c.x, (y - a.y) / (c.y - a.y))
			lo = minf(lo, x)
			hi = maxf(hi, x)
	return Vector2(lo, hi) if hi >= lo else Vector2.ZERO


## Furrowed bark over a curved slab.
func barkplate() -> void:
	at(Vector3.ZERO, turnm(-0.12, 0.35, 0.12), func():
		var o := shape([Vector2(-3.4, 8.6), Vector3(-1.0, 9.8, 1), Vector2(0.8, 8.2), Vector3(3.2, 9.2, 1), Vector2(4.6, 4.6), Vector2(4.0, 0), Vector2(5.0, -4.6), Vector3(2.8, -9.0, 1), Vector2(1.0, -7.6), Vector3(-1.4, -9.8, 1), Vector2(-4.2, -5.6), Vector2(-4.0, 0.0), Vector2(-5.0, 4.4)], 4)
		var ridge := func(p: Vector2) -> float: return pow(absf(sin(p.x * 1.9 + 4.8 * ns(Vector3(p.x * 0.3, p.y * 0.22, 1)))), 0.75)
		var spot := func(u: float, v: float) -> Vector2:
			var y := lerpf(9.4, -9.4, u)
			var xs := _span(o, y)
			return Vector2(lerpf(xs.x, xs.y, v), y)
		surf(A(), 30, 26, func(u: float, v: float) -> Vector3:
			var p: Vector2 = spot.call(u, v)
			return Vector3(p.x, p.y, 1.3 - p.x * p.x * 0.05 + 0.75 * ridge.call(p) * (1.0 - pow(absf(v * 2.0 - 1.0), 6.0))),
			func(u: float, v: float) -> float: return 0.42 + 0.62 * ridge.call(spot.call(u, v)))
		plate(K(c1.lightened(0.28), "wood"), o, 0.6)
		if lit:
			for k in 3:
				tb(GL(), [Vector3(-2.2 + k * 2.1, 6.0 - k, 1.7), Vector3(-1.7 + k * 2.0, 2.0, 2.0), Vector3(-2.3 + k * 2.1, -1.6, 1.9), Vector3(-1.6 + k * 1.8, -6.0 + k, 1.6)], [[0, 0.03], [0.5, 0.17], [1, 0.03]], {"sides": 5})
		moss(B("fur"), [Vector3(-3.0, 5.6, 1.2), Vector3(-2.2, 6.6, 1.1), Vector3(3.0, -4.4, 1.2), Vector3(2.2, -5.6, 1.2), Vector3(3.4, 4.6, 1.0)], 0.9))


## A broken piece of Moonfall: craters on a pale curve, one clean broken side.
func moonshell_plate() -> void:
	at(Vector3.ZERO, turnm(-0.25, 0.35, 0.15), func():
		var pits := [Vector3(-2.6, 2.4, 2.1), Vector3(2.4, -1.2, 2.7), Vector3(-1.2, -4.0, 1.5), Vector3(3.6, 4.0, 1.3), Vector3(0.4, 5.6, 0.9), Vector3(-4.6, -1.0, 1.1)]
		var dent := func(p: Vector2) -> float:
			var h := 0.0
			for q: Vector3 in pits:
				var d := p.distance_to(Vector2(q.x, q.y)) / q.z
				h += q.z * (-0.30 * maxf(0.0, 1.0 - d * d) + 0.13 * exp(-pow((d - 1.05) * 4.0, 2.0)))
			return h
		sheet(A(), shape([Vector3(7.4, 1.0, 1), Vector3(4.6, 6.8, 1), Vector3(-1.8, 8.0, 1), Vector3(-7.0, 4.2, 1), Vector3(-6.4, -3.4, 1), Vector3(-1.4, -7.8, 1), Vector3(5.2, -5.6, 1)]),
			func(p: Vector2, u: float) -> float: return (1.0 - u * u) * 2.4 + 0.9 + dent.call(p),
			func(p: Vector2, _u: float) -> float: return 0.86 + 0.32 * dent.call(p), Vector2.ZERO, 34)
		plate(K(c1.darkened(0.25), ""), shape([Vector3(7.4, 1.0, 1), Vector3(4.6, 6.8, 1), Vector3(-1.8, 8.0, 1), Vector3(-7.0, 4.2, 1), Vector3(-6.4, -3.4, 1), Vector3(-1.4, -7.8, 1), Vector3(5.2, -5.6, 1)]), 0.9))


func mossback_scute() -> void:
	at(Vector3.ZERO, turnm(-0.3, 0.3, 0.1), func():
		sheet(A("gloss"), shape([Vector3(8.2, 0, 1), Vector3(4.1, 7.1, 1), Vector3(-4.1, 7.1, 1), Vector3(-8.2, 0, 1), Vector3(-4.1, -7.1, 1), Vector3(4.1, -7.1, 1)]),
			func(p: Vector2, u: float) -> float: return (1.0 - pow(u, 2.2)) * 3.4 + 0.05 * _growth(p, u, 14.0),
			func(p: Vector2, u: float) -> float: return 0.68 + 0.13 * _growth(p, u, 14.0) + 0.2 * u, Vector2.ZERO, 30)
		var spots := []
		for i in 9:
			var a := rng.randf() * TAU
			var q := rng.randf_range(0.2, 4.4)
			spots.append(Vector3(cos(a) * q - 1.0, sin(a) * q + 1.8, 3.2 - q * 0.28))
		moss(B("fur"), spots, 1.05)
		_bloom(Vector3(-1.6, 3.2, 4.2), Vector3(-0.1, 0.4, 1), 1.3, 5, K(Color("#d8c8a0")), K(GOLD)))


func centipede_plate() -> void:
	at(Vector3.ZERO, turnm(0.2, 0.35, 0.12), func():
		for k in 2:
			at(Vector3(0, 3.2 - k * 6.0, -k * 0.9), Basis(), func():
				surf(A("gloss"), 12, 24, func(u: float, v: float) -> Vector3:
					var a := lerpf(-1.25, 1.25, v)
					var flare := 1.0 + 0.16 * u
					return Vector3(sin(a) * 7.2 * flare, lerpf(3.4, -3.2 - 0.9 * absf(sin(a * 2.0)), u), cos(a) * 3.6 * flare + 0.25 * sin(u * 9.0)),
					func(u: float, v: float) -> float: return 0.6 + 0.45 * u - 0.25 * exp(-pow((v - 0.5) * 9.0, 2.0)), {"two": true})
				for s: float in [-1.0, 1.0]:
					limb(B("gloss"), [Vector3(s * 6.8, 0, 1.0), Vector3(s * 9.4, 0.6, 1.4), Vector3(s * 10.4, -3.2, 1.6)], [[0, 0.75], [0.5, 0.5], [1, 0.04]], {"sides": 8})))


func crab_shell() -> void:
	at(Vector3.ZERO, turnm(-0.5, 0.25, 0.08), func():
		surf(A("gloss"), 18, 48, func(u: float, v: float) -> Vector3:
			var a := v * TAU
			var rim := u * (1.0 + 0.05 * absf(sin(a * 8.0)) * smoothstep(-0.2, 0.4, sin(a)))
			var q := Vector2(cos(a) * 9.0, sin(a) * (6.2 if sin(a) > 0.0 else 5.0)) * rim
			return Vector3(q.x, q.y, 3.4 * sqrt(maxf(0.0, 1.0 - u * u)) + 0.5 * ns(Vector3(q.x, q.y, 0) * 0.5) + 0.35 * sin(q.x * 0.9) * (1.0 - u)),
			func(u: float, v: float) -> float: return 0.95 - 0.3 * u + 0.4 * ns(Vector3(u * 6.0, v * 20.0, 2)), {"two": true})
		for i in 10:
			var p := Vector2(rng.randf_range(-6, 6), rng.randf_range(-3, 4))
			stud(K(c1.lightened(0.25), "gloss"), Vector3(p.x, p.y, 3.2 - p.length() * 0.24), Vector3(p.x * 0.05, p.y * 0.05, 1), rng.randf_range(0.35, 0.7), 1.0)
		for s: float in [-1.0, 1.0]:
			spike(B("gloss"), Vector3(s * 8.4, 1.4, 0.6), Vector3(s, 0.5, 0), 2.6, 0.7, 8))


func s_plate() -> void:
	at(Vector3.ZERO, turnm(-0.25, 0.35, 0.1), func():
		for k in 3:
			var w := 8.4 - k * 0.9
			at(Vector3(0, 4.6 - k * 4.4, k * 0.55), Basis(), func():
				surf(A("gloss"), 10, 24, func(u: float, v: float) -> Vector3:
					var a := lerpf(-1.1, 1.1, v)
					return Vector3(sin(a) * w, lerpf(2.9, -2.9 - 0.8 * cos(a * 1.4), u), cos(a) * 3.4 + 0.3 * u),
					func(u: float, v: float) -> float: return 0.66 + 0.4 * u + 0.4 * ns(Vector3(u * 3.0, v * 10.0, k)), {"two": true})
				for i in 5:
					var a := lerpf(-0.85, 0.85, i / 4.0)
					stud(B("gloss"), Vector3(sin(a) * w, -2.4 - 0.6 * cos(a), cos(a) * 3.4 + 0.3), Vector3(sin(a), -0.2, cos(a)), 0.5, 1.1)))


## Half a breastplate, torn down one side and still hot.
func ember_plate() -> void:
	at(Vector3.ZERO, turnm(-0.1, 0.35, 0.08), func():
		var o := shape([Vector2(-6.6, 8.0), Vector2(-3.0, 6.8), Vector3(1.0, 8.6, 1), Vector3(2.4, 5.6, 1), Vector3(1.4, 3.6, 1), Vector3(4.2, 1.0, 1), Vector3(3.0, -1.6, 1), Vector3(5.4, -4.8, 1), Vector2(2.6, -8.6), Vector2(-3.6, -8.2), Vector2(-7.0, -3.4), Vector2(-7.6, 3.0)], 5)
		var bulge := func(x: float, y: float) -> float: return 3.6 - (x - 3.0) * (x - 3.0) * 0.036 - y * y * 0.012
		surf(K(c1.lightened(0.12), "metal"), 26, 22, func(u: float, v: float) -> Vector3:
			var y := lerpf(8.0, -8.5, u)
			var xs := _span(o, y)
			var x := lerpf(xs.x, xs.y, v)
			return Vector3(x, y, bulge.call(x, y)),
			func(u: float, v: float) -> float: return 0.8 + 0.4 * ns(Vector3(u * 5.0, v * 5.0, 1)), {"two": true})
		for k in 5:
			var p := Vector2(rng.randf_range(-1.0, 2.0), 6.0 - k * 2.9)
			var pts := []
			for i in 5:
				pts.append(Vector3(p.x, p.y, float(bulge.call(p.x, p.y)) + 0.08))
				p += Vector2(rng.randf_range(-2.0, -0.6), rng.randf_range(-1.0, 1.0))
			tb(GL(), pts, [[0, 0.3], [0.5, 0.18], [1, 0.03]], {"sides": 5})
		for i in 5:
			var p := Vector2(-6.3 + 0.3 * absf(i - 2.0), 5.6 - i * 2.7)
			stud(K(BRONZE, "metal"), Vector3(p.x, p.y, bulge.call(p.x, p.y)), Vector3(-0.5, 0, 1), 0.55, 0.8))


func s_sac() -> void:
	blob(A("gloss"), Vector3.ZERO, Vector3(6.4, 7.0, 6.0), 0.1, 1.6, 0.85, 18, 26)
	limb(B(), [Vector3(0.2, 6.0, 0), Vector3(-0.4, 8.6, 0.2), Vector3(0.8, 10.6, 0)], [[0, 2.4], [0.4, 1.0], [1, 0.8]], {"lump": 0.15})
	for i in 7:
		var a := TAU * i / 7.0
		limb(B(), [Vector3(sin(a) * 0.9, 7.4, cos(a) * 0.9), Vector3(sin(a) * 5.4, 4.6, cos(a) * 5.2), Vector3(sin(a + 0.2) * 6.8, -0.6, cos(a + 0.2) * 6.4), Vector3(sin(a + 0.1) * 4.6, -5.6, cos(a + 0.1) * 4.4)], [[0, 0.5], [0.6, 0.26], [1, 0.05]], {"sides": 6})
	for i in 14:
		var d := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.8, 0.6), rng.randf_range(0.3, 1)).normalized()
		blob(GL() if i % 2 else K(c1.lightened(0.2), "gloss"), d * Vector3(6.3, 6.9, 6.0), Vector3.ONE * rng.randf_range(0.5, 1.0), 0.05, 1.0, 0.95, 6, 9)


# --- insides -------------------------------------------------------------------

func s_eye() -> void:
	at(Vector3.ZERO, turnm(0.06, 0.3, 0), func():
		blob(K(Color("#d8cdb4"), "gloss"), Vector3.ZERO, Vector3.ONE * 7.0, 0.012, 1.0, 0.95, 20, 28)
		sheet(B("gloss"), circle(Vector2.ZERO, 3.8, 60), func(_p: Vector2, u: float) -> float: return 7.25 - 1.0 * u * u,
			func(p: Vector2, u: float) -> float: return (0.6 + 0.4 * absf(sin(p.angle() * 10.0))) * (1.15 if u > 0.4 and u < 0.8 else 0.8))
		ring(K(c2.darkened(0.6)), Vector3(0, 0, 6.2), F, 3.8, 0.26, 6, 32)
		blob(K(VOID, "gloss"), Vector3(0, 0, 7.15), Vector3(0.75, 2.2, 0.4), 0.0)
		ball(K(Color.WHITE, "gloss"), Vector3(1.1, 1.5, 7.3), 0.42, 8, Vector3.ONE, HI)
		if lit:
			ring(GL(), Vector3(0, 0, 6.95), F, 2.5, 0.13, 6, 28)
		for i in 9:
			var a := TAU * i / 9.0 + rng.randf() * 0.4
			var pts := []
			for k in 5:
				var e := lerpf(2.2, 0.75, k / 4.0)
				var w := a + 0.12 * sin(k * 2.0 + i)
				pts.append(Vector3(cos(w) * sin(e), sin(w) * sin(e), cos(e)) * 7.08)
			tb(K(Color("#9a2a28"), "gloss"), pts, [[0, 0.24], [1, 0.03]], {"sides": 5})
		limb(K(Color("#a04a44"), "gloss"), [Vector3(0, 0, -6.0), Vector3(-3.0, -2.0, -8.0), Vector3(-6.0, -5.6, -7.0), Vector3(-8.4, -6.6, -5.0)], [[0, 2.0], [0.3, 1.2], [1, 0.7]], {"lump": 0.2}))


func relic_glass_eye() -> void:
	at(Vector3.ZERO, turnm(0.06, 0.3, 0), func():
		var m := K(SILVER, "metal")
		cut(K(c1.lerp(c2, 0.35), "gem"), Vector3(0, 0, 0.5), F, 8.0, 12, {"crown": 0.5, "deep": 0.5})
		ring(m, Vector3(0, 0, 0.6), F, 8.2, 0.7, 10, 40)
		cut(K(c2, "gem"), Vector3(0, 0, 4.4), F, 3.2, 10)
		cut(GL(), Vector3(0, 0, 5.8), F, 1.3, 6)
		for i in 12:
			stud(m, Vector3(cos(TAU * i / 12.0) * 8.2, sin(TAU * i / 12.0) * 8.2, 1.2), F, 0.5))


func s_heart() -> void:
	at(Vector3.ZERO, turnm(0, 0.25, -0.2), func():
		var key := A("gloss")
		blob(key, Vector3(0.4, -1.4, 0), Vector3(5.4, 7.0, 4.8), 0.07, 1.3, 0.85, 18, 26)
		blob(key, Vector3(-2.6, 2.6, 0.6), Vector3(3.8, 4.0, 3.8), 0.08, 1.4, 0.8)
		blob(key, Vector3(3.4, 2.8, 0.2), Vector3(3.3, 3.6, 3.4), 0.08, 1.4, 0.8)
		var pipe := K(c1.lerp(c2, 0.6).lightened(0.1), "gloss")
		for q: Array in [[[Vector3(-0.8, 3.6, 0), Vector3(-1.2, 7.8, 0), Vector3(1.8, 10.0, 0), Vector3(4.4, 8.2, -0.4)], 1.6], [[Vector3(-3.4, 4.4, 0), Vector3(-4.0, 7.0, 0), Vector3(-5.6, 8.8, 0.4), Vector3(-6.2, 9.8, 0.4)], 1.1], [[Vector3(1.8, 4.4, 1.0), Vector3(1.6, 6.4, 1.6), Vector3(-0.2, 8.0, 2.0), Vector3(-1.4, 9.4, 2.0)], 0.95]]:
			limb(pipe, q[0], [[0, q[1]], [0.85, q[1] * 0.85], [1, q[1] * 0.95]], {"lump": 0.06})
		var vein := GL() if lit else K(c1.darkened(0.4), "gloss")
		for q: Array in [[Vector3(-2.6, 1.0, 4.5), Vector3(-0.4, -1.4, 5.0), Vector3(0.8, -4.4, 4.3), Vector3(1.0, -7.0, 2.6)], [Vector3(-0.4, -1.4, 5.0), Vector3(2.4, -0.6, 4.7), Vector3(4.2, 1.2, 3.5)], [Vector3(0.4, -3.6, 4.5), Vector3(-2.0, -4.0, 4.0), Vector3(-3.4, -3.0, 3.3)], [Vector3(0.9, -4.6, 4.2), Vector3(2.8, -4.6, 3.7), Vector3(4.0, -3.4, 3.2)]]:
			tb(vein, q, [[0, 0.32], [0.6, 0.2], [1, 0.05]], {"sides": 6}))


func glacial_heart() -> void:
	_stone_heart("gem")


func cinder_heart() -> void:
	_stone_heart("plain")


func molten_heart() -> void:
	_stone_heart("plain")


## Hearts of ice and coal: cracked plates with something alive between them.
func _stone_heart(fin: String) -> void:
	at(Vector3.ZERO, turnm(0, 0.25, -0.1), func():
		blob(GL(), Vector3(0, -0.6, 0), Vector3(5.2, 6.0, 4.0), 0.0, 1.0, 0.9)
		_shell_of_rock(A(fin), 26, func(d: Vector3) -> Vector3:
			var w := 1.0 + 0.32 * maxf(0.0, absf(d.x) - 0.25) * (1.0 if d.y > 0.0 else -0.4)
			return Vector3(d.x * 5.6 * w, d.y * 6.6 + (absf(d.x) * 2.6 if d.y > 0.3 else 0.0) - 1.0, d.z * 4.4), Vector3(1.75, 0.95, 1.75)))


## n plates of rock spread over a body; place(d) puts them.
func _shell_of_rock(key: String, n: int, place: Callable, size: Vector3) -> void:
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n
		var q := sqrt(1.0 - y * y)
		var d := Vector3(cos(TAU * i * 0.382) * q, y, sin(TAU * i * 0.382) * q)
		at(place.call(d), along(d, rng.randf() * TAU), func(): rock(key, Vector3.ZERO, size * rng.randf_range(0.8, 1.1), i * 7 + 3, 0.16, 4, 6))


## Roots grown into the outline of a heart.
func relic_heart_of_the_grove() -> void:
	at(Vector3.ZERO, turnm(0, 0.2, 0), func():
		blob(GL(), Vector3(0, -0.4, 0), Vector3(3.6, 4.4, 2.8), 0.0)
		for i in 9:
			var z := 2.6 * cos(i * 0.7)
			var k := 1.0 - 0.09 * i
			for s: float in [-1.0, 1.0]:
				limb(K(c2.lerp(Color("#8a6238"), 0.1 * i), "wood"), [Vector3(s * 0.3, -8.4 + i * 0.4, z * 0.3), Vector3(s * 5.6 * k, -2.4 + i * 0.2, z), Vector3(s * 6.6 * k, 3.4, z * 0.9), Vector3(s * 3.4 * k, 6.8 - i * 0.2, z * 0.7), Vector3(s * 0.4, 3.8 - i * 0.3, z * 0.8 + 0.6)],
					[[0, 0.4], [0.4, 0.95], [1, 0.3]], {"lump": 0.12, "sides": 8, "tone0": 0.6, "tone1": 0.95})
		for i in 7:
			leaf(K(Color("#6a9a34")), Vector3((i - 3) * 0.7, 6.0 + rng.randf() * 1.6, 1.6), Vector3((i - 3) * 0.4, 1, 0.5), F, 2.6, 1.6, {"n": 5}))


func s_core() -> void:
	at(Vector3.ZERO, turnm(0.25, 0.4, 0.1), func():
		blob(GL(), Vector3.ZERO, Vector3.ONE * 4.6, 0.02)
		var ice := c1.get_luminance() > 0.45
		for i in 8:
			var d := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)
			at(d * 3.35, along(d), func():
				if ice:
					cut(A("gem"), Vector3.ZERO, UP, 2.8, 6, {"deep": 0.6})
				else:
					turn(A("metal"), 0.0, [[2.0, -1.4], [3.3, -0.6], [3.1, 0.3], [2.2, 0.75], [1.6, 0.6], [0.0, 0.6]], 6, Vector2.ONE, true)
					stud(K(BRONZE, "metal"), Vector3(0, 0.6, 0), UP, 0.8, 0.9))
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD]:
			if ice:
				crystal(B("gem"), d * 4.2, d, 4.4, 1.0)
			else:
				ring(K(IRON, "metal"), d * 5.1, d, 1.7, 0.42, 8, 18))


func relic_forge_heart() -> void:
	blob(GL(), Vector3.ZERO, Vector3(5.6, 6.0, 5.0), 0.05)
	_shell_of_rock(A(), 22, func(d: Vector3) -> Vector3: return d * Vector3(6.2, 6.6, 5.6), Vector3(2.2, 1.1, 2.0))
	flame(GL(), Vector3(0, 5.8, 1.0), 5.0)


func s_jelly() -> void:
	surf(K(c1.lightened(0.05), "gem"), 18, 28, func(u: float, v: float) -> Vector3:
		var a := v * TAU
		var q := 6.8 * cos(u * PI * 0.5) + 0.54 * (1.0 - u) * sin(a * 5.0 + 1.0) + 1.8 * pow(1.0 - u, 6.0)
		return Vector3(sin(a) * q, sin(u * PI * 0.5) * 8.6 - 3.6, cos(a) * q * 0.86),
		func(u: float, v: float) -> float: return 0.6 + 0.45 * u + 0.2 * ns(Vector3(u * 3.0, v * 6.0, 0)), {"wrap": true, "cap": true})
	for i in 9:
		var a := rng.randf_range(-PI, PI) * 0.45
		var y := rng.randf_range(-2.0, 3.0)
		var q := 6.6 * sqrt(1.0 - pow((y + 3.6) / 8.6, 2.0))
		blob(B("gloss") if i % 3 else GL(), Vector3(sin(a) * q, y, cos(a) * q * 0.86), Vector3.ONE * rng.randf_range(0.4, 1.0), 0.0, 1.0, 0.95, 6, 9)
	limb(K(Color("#d8cdb4")), [Vector3(-3.0, -1.4, 5.0), Vector3(-0.6, 0.6, 5.3), Vector3(1.8, -0.4, 5.3)], [[0, 0.65], [0.15, 0.3], [0.85, 0.3], [1, 0.6]], {"sides": 8})


# --- feathers and flowers, used all over -----------------------------------------

func _feather_at(vane: String, shaft: String, p: Vector3, d: Vector3, len: float, wid: float) -> void:
	d = d.normalized()
	var side := d.cross(F).normalized()
	at(p, Basis(side, d, side.cross(d)), func():
		tb(shaft, [Vector3(0, -len * 0.12, 0), Vector3(len * 0.03, len * 0.5, 0.15), Vector3(-len * 0.02, len, 0)], [[0, len * 0.02], [1, len * 0.003]], {"sides": 6})
		for i in 26:
			var t := i / 25.0
			var w := wid * 0.5 * kf([[0, 0.25], [0.2, 0.9], [0.6, 1.0], [0.9, 0.55], [1, 0.1]], t)
			for s: float in [-1.0, 1.0]:
				if rng.randf() < 0.04:
					continue
				leaf(vane, Vector3(len * 0.03 * sin(t * PI), len * (0.08 + 0.9 * t), 0.12), Vector3(s * 0.8, 0.9, 0.06), F, w * 1.35 * (0.8 if s > 0 else 1.1), len * 0.075,
					{"n": 3, "curl": -0.12, "fold": 0.0, "w": [[0, 0.9], [0.7, 0.9], [1, 0.1]], "col": grey(0.78 + 0.2 * float(i % 2) + rng.randf() * 0.08)}))


func s_feather() -> void:
	_feather_at(A("fur"), K(Color("#d8cba8"), "gloss"), Vector3(-6.0, -7.4, 0), Vector3(0.75, 1, 0), 18.0, 6.2)


func gryphon_feather() -> void:
	s_feather()
	_feather_at(B("fur"), K(Color("#d8cba8"), "gloss"), Vector3(-5.4, -8.4, -0.6), Vector3(1.4, 1, 0), 12.0, 4.2)


func prismatic_feather() -> void:
	var cols: Array[Color] = [Color("#7a5ac8"), Color("#4a86d0"), Color("#46b0a0"), Color("#c8a040"), Color("#c85a86")]
	for i in 5:
		_feather_at(K(cols[i], "gloss"), K(SILVER, "gloss"), Vector3(-4.6 + i * 0.4, -7.6, i * 0.35), Vector3(0.1 + i * 0.28, 1, 0), 17.0 - i * 1.6, 4.6)


## A frostwisp's wing.
func s_wing() -> void:
	at(Vector3.ZERO, turnm(0, 0.3, 0.05), func():
		for q: Array in [[Vector3(0.75, 0.8, 0), 14.5, 6.4], [Vector3(1.0, -0.25, 0), 11.5, 5.4]]:
			var d: Vector3 = q[0].normalized()
			var l: float = q[1]
			var w: float = q[2]
			at(Vector3(-6.0, -2.0, 0), Basis(Vector3(d.y, -d.x, 0), d, F), func():
				var o := shape([Vector3(0, 0, 1), Vector2(w * 0.42, l * 0.3), Vector2(w * 0.55, l * 0.7), Vector2(w * 0.2, l), Vector2(-w * 0.3, l * 0.86), Vector2(-w * 0.4, l * 0.4)], 5)
				sheet(A("gem"), o, func(p: Vector2, _u: float) -> float: return 0.4 * sin(p.y * 0.4), func(_p: Vector2, u: float) -> float: return 0.72 + 0.3 * u, Vector2(0, l * 0.5))
				for i in 5:
					var e := o[int((i + 1.0) / 6.0 * o.size())]
					tb(B("gem"), [Vector3(0, 0, 0.1), Vector3(e.x * 0.7, e.y * 0.55, 0.55), Vector3(e.x, e.y, 0.35)], [[0, 0.26], [1, 0.05]], {"sides": 5}))
		blob(B("gloss"), Vector3(-6.4, -2.2, 0), Vector3(1.5, 1.2, 1.1), 0.1)
		for i in 9:
			ball(GL(), Vector3(rng.randf_range(-3, 6), rng.randf_range(-4, 7), 0.8), rng.randf_range(0.16, 0.34), 7))


## A blossom at p facing n.
func _bloom(p: Vector3, n: Vector3, r: float, petals: int, key: String, eye: String, cup := 0.35, wide := 0.8) -> void:
	at(p, along(n), func():
		for i in petals:
			var o := Vector3(sin(TAU * i / petals), 0, cos(TAU * i / petals))
			leaf(key, o * r * 0.12, o + UP * cup, UP - o * cup, r, r * wide, {"n": 6, "curl": 0.12, "fold": 0.22, "w": [[0, 0.25], [0.55, 1.0], [0.85, 0.75], [1, 0.1]], "col": grey(rng.randf_range(0.9, 1.08))})
		blob(eye, Vector3(0, r * 0.1, 0), Vector3(r * 0.2, r * 0.14, r * 0.2), 0.1, 3.0, 0.9, 6, 10)
		for i in 9:
			var o := Vector3(sin(TAU * i / 9.0 + 0.2), 0, cos(TAU * i / 9.0 + 0.2)) * r * 0.3
			tb(eye, [o * 0.4 + UP * r * 0.07, o + UP * r * 0.3], r * 0.018, {"sides": 4})
			ball(eye, o + UP * r * 0.32, r * 0.045, 6))


# --- the round land ------------------------------------------------------------

## A drift lynx's tail: a stub at the root, a great soft brush, a dark tip, bound with twine.
func lynx_brush() -> void:
	var at_ := func(u: float) -> Vector3: return Vector3(lerpf(-5.4, 4.6, u) + 1.8 * sin(u * 3.0), lerpf(-8.4, 7.6, u), 0.0)
	var fat := func(u: float) -> float: return 0.7 + 3.1 * sin(PI * pow(clampf(u, 0.0, 1.0), 1.35))
	limb(A("fur"), [at_.call(0.0), at_.call(0.35), at_.call(0.7), at_.call(1.0)], [[0, 0.8], [0.4, 2.3], [0.72, 3.0], [1, 0.5]], {"sides": 16, "lump": 0.06})
	for i in 190:
		var u := pow(rng.randf(), 0.8)
		var a := rng.randf_range(-1.5, 1.5)
		var w: float = fat.call(u)
		var p: Vector3 = at_.call(u) + Vector3(sin(a) * w * 0.85, -sin(a) * w * 0.35, cos(a) * w * 0.8)
		var key := B("fur") if u > 0.80 or absf(u - 0.36) < 0.035 or absf(u - 0.55) < 0.035 else A("fur")
		leaf(key, p, Vector3(0.65 + sin(a) * 0.7, 1.0, cos(a) * 0.3), F, 3.4, 0.7, {"n": 3, "curl": 0.1, "fold": 0.3})
	for i in 4:
		at(at_.call(0.03 + i * 0.022), Basis(), func(): limb(K(TWINE), [Vector3(-1.2, 0.35, 0.3), Vector3(0, 0, 1.3), Vector3(1.2, -0.35, 0.3)], [[0, 0.24], [1, 0.24]], {"sides": 6}))


## Nine moons down the back, new to full to old.
func moon_pelt() -> void:
	_hung(func():
		_pelt(150, 1.3, 0.55)
		for i in 7:
			var full := 1.0 - absf(i - 3) / 3.6
			var r := 0.55 + 0.75 * full
			var c := Vector2(0, 6.6 - i * 2.35)
			var pts := []
			for q in 24:
				var a := q / 24.0 * TAU
				var x := cos(a) * r
				if (i < 3 and x > 0.0) or (i > 3 and x < 0.0):      # the dark side eats in
					x *= -1.0 + 1.9 * full
				pts.append(c + Vector2(x, sin(a) * r))
			sheet(GL() if i == 3 else B("gloss"), shape(pts, 2), func(_p: Vector2, _u: float) -> float: return 1.75, 1.0, c))


## Fringed all round, so that the air makes no noise; pale with grey bars.
func owl_plume() -> void:
	s_feather()
	for i in 5:
		var m := Vector3(-6.0, -7.4, 0.5) + Vector3(0.6, 0.8, 0) * (6.4 + i * 2.5)
		ink(B("fur"), [m + Vector3(-1.9, 1.7, 0), m + Vector3(0, 0.3, 0.1), m + Vector3(1.9, -1.2, 0)], 0.75)
	for i in 34:
		var u := rng.randf()
		var s := 1.0 if i % 2 else -1.0
		leaf(A("fur"), Vector3(-6.0, -7.4, 0.2) + Vector3(0.6, 0.8, 0) * (2.0 + 15.0 * u) + Vector3(0.8, -0.6, 0) * s * 2.2, Vector3(s * 0.7 + 0.4, 0.7 - s * 0.4, 0), F, 1.8, 0.25, {"n": 2})


## The gull off the tower: beaten copper gone green, on its broken rod.
func reeves_vane() -> void:
	at(Vector3.ZERO, turnm(0.0, 0.18, -0.06), func():
		limb(K(Color("#3a3a3c"), "metal"), [Vector3(0, -9.6, 0), Vector3(0.1, -4.0, 0), Vector3(0, 0.4, 0)], [[0, 0.32], [1, 0.42]], {"sides": 8})
		for s: float in [-1.0, 1.0]:
			limb(B("metal"), [Vector3(0, -5.6, 0), Vector3(s * 3.0, -5.6, 0), Vector3(s * 4.6, -5.6, 0)], [[0, 0.3], [1, 0.22]], {"sides": 7})
			ball(B("metal"), Vector3(s * 5.0, -5.6, 0), 0.75, 12)
		ball(B("metal"), Vector3(0, -5.6, 0), 0.95, 12)
		limb(A("metal"), [Vector3(-5.2, 0.2, 0), Vector3(-1.4, 0.2, 0), Vector3(2.6, 1.0, 0), Vector3(5.0, 3.0, 0), Vector3(6.4, 3.1, 0)], [[0, 0.25], [0.35, 1.55], [0.62, 1.35], [0.82, 0.8], [0.93, 0.85], [1, 0.4]], {"sides": 14})
		spike(B("gloss"), Vector3(6.5, 3.1, 0), Vector3(1, -0.22, 0), 2.6, 0.42, 7)
		stud(GL() if lit else K(VOID, "gloss"), Vector3(5.7, 3.4, 0.75), F, 0.24, 0.8)
		for lay in 2:
			for i in 9:
				var u := i / 8.0
				var o := Vector3(lerpf(1.8, -2.6, u), 1.0 + lay * 0.4, 0.7 + lay * 0.5)
				leaf(A("metal") if (i + lay) % 3 else K(c1.lerp(c2, 0.5), "metal"), o, Vector3(lerpf(0.1, -1.1, u), 1.0 - 0.55 * u, 0.12), F, lerpf(8.6, 6.0, u) * (1.0 - 0.38 * lay), 1.15, {"n": 4, "fold": 0.22})
		for i in 5:
			leaf(A("metal"), Vector3(-4.4, 0.2, 0), Vector3(-1.0, 0.34 - i * 0.17, 0.06 * i), F, 4.2, 0.95, {"n": 3, "fold": 0.2}))


## Three spines tied together, banded black and white, the points like teeth.
func thunder_quill() -> void:
	for i in 3:
		var foot := Vector3(-3.4 + i * 1.6, -8.6 + absf(i - 1) * 0.6, i * 0.3)
		var tip := Vector3(0.6 + i * 3.4, 8.8 - i * 1.6, 0.4)
		for k in 9:
			var a := foot.lerp(tip, k / 9.0)
			var b := foot.lerp(tip, (k + 1) / 9.0)
			var r0 := 0.62 * sin(PI * clampf(0.16 + k / 9.0 * 0.80, 0.0, 1.0)) + 0.1
			var r1 := 0.62 * sin(PI * clampf(0.16 + (k + 1) / 9.0 * 0.80, 0.0, 1.0)) + 0.1
			limb(B("gloss") if k % 2 else A("gloss"), [a, b], [[0, r0], [1, r1 if k < 8 else 0.03]], {"sides": 9})
	for i in 3:
		limb(K(TWINE), [Vector3(-3.4, -4.4 + i * 0.45, 0.6), Vector3(-1.2, -4.8 + i * 0.45, 1.5), Vector3(1.4, -5.0 + i * 0.45, 0.8)], [[0, 0.24], [1, 0.24]], {"sides": 6})


## Swallow-tailed, torn, and always streaming, on what is left of its lance.
func gale_pennon() -> void:
	limb(K(WOOD, "wood"), [Vector3(-6.6, -9.6, 0), Vector3(-6.2, 0, 0), Vector3(-5.8, 9.0, 0)], [[0, 0.5], [1, 0.42]], {"sides": 8})
	spike(K(IRON, "metal"), Vector3(-5.8, 8.8, 0), Vector3(0.04, 1, 0), 2.4, 0.75, 6)
	var wave := func(p: Vector2, _u: float) -> float: return 1.1 * sin(p.x * 0.75 + p.y * 0.12) * smoothstep(-6.0, 0.0, p.x)
	var shade := func(p: Vector2, _u: float) -> float: return 0.86 + 0.22 * cos(p.x * 0.75 + p.y * 0.12)
	var cloth := PackedVector2Array([Vector2(-6.0, 7.8), Vector2(-1.0, 7.2), Vector2(4.0, 6.0), Vector2(9.2, 5.2), Vector2(6.8, 4.3), Vector2(8.0, 3.6), Vector2(4.4, 2.8), Vector2(7.4, 1.6), Vector2(6.0, 0.9), Vector2(8.4, -0.6), Vector2(3.4, -0.9), Vector2(-1.4, -1.4), Vector2(-6.2, -1.8)])
	sheet(A("cloth"), cloth, wave, shade, Vector2(0.5, 3.0))
	var spiral := []
	for i in 26:
		var a := i * 0.5
		var r := 0.25 + i * 0.105
		spiral.append(Vector3(-1.6 + cos(a) * r, 3.0 + sin(a) * r, 0))
	for i in spiral.size():
		spiral[i].z = wave.call(Vector2(spiral[i].x, spiral[i].y), 0.0) + 0.3
	ink(B("cloth"), spiral, 0.55)
	for y: float in [7.2, 2.8, -1.4]:
		limb(K(TWINE), [Vector3(-7.0, y, 0.2), Vector3(-6.2, y - 0.1, 0.8), Vector3(-5.2, y, 0.3)], [[0, 0.22], [1, 0.22]], {"sides": 6})


## A ship's lady: head up into the spray, hair blown back into the wood of the bow.
func figurehead() -> void:
	at(Vector3(0.6, 0.6, 0), turnm(0.05, 0.42, -0.08), func():
		var w := A("wood")
		limb(w, [Vector3(-5.6, -9.4, -1.2), Vector3(-2.6, -6.4, -0.6), Vector3(-0.2, -3.0, 0), Vector3(0.2, 0.6, 0)], [[0, 2.6], [0.45, 3.3], [0.72, 1.7], [1, 1.45]], {"sides": 14})
		blob(w, Vector3(0.5, 3.6, 0.3), Vector3(2.7, 3.5, 2.9), 0.02, 1.2, 0.95, 18, 24)
		blob(w, Vector3(0.7, 1.7, 1.5), Vector3(1.6, 1.5, 1.5), 0.02, 1.2, 0.95)
		limb(w, [Vector3(0.7, 4.5, 3.0), Vector3(0.75, 3.3, 3.75), Vector3(0.75, 2.9, 3.2)], [[0, 0.30], [0.7, 0.50], [1, 0.3]], {"sides": 8})
		for s: float in [-1.0, 1.0]:
			blob(K(Color("#e9e2d0"), "gloss"), Vector3(0.65 + s * 1.12, 3.95, 2.62), Vector3(0.62, 0.34, 0.4), 0.0)
			stud(B("gloss"), Vector3(0.68 + s * 1.12, 3.95, 3.0), F, 0.27, 0.4)
			ink(K(c1.darkened(0.5)), [Vector3(0.65 + s * 0.5, 4.75, 3.1), Vector3(0.65 + s * 1.2, 5.1, 2.95), Vector3(0.65 + s * 1.9, 4.75, 2.45)], 0.24)
			blob(K(Color("#c07a5a")), Vector3(0.65 + s * 1.5, 2.65, 2.45), Vector3(0.6, 0.45, 0.3), 0.0)
		limb(K(Color("#a8443a"), "gloss"), [Vector3(-0.45, 1.95, 2.85), Vector3(0.7, 1.45, 3.25), Vector3(1.85, 1.95, 2.85)], [[0, 0.08], [0.5, 0.30], [1, 0.08]], {"sides": 7})
		for i in 13:
			var a := lerpf(-1.9, 1.9, i / 12.0)
			var o := Vector3(0.5 + sin(a) * 2.4, 5.6 + cos(a) * 1.4, 0.6)
			limb(B("wood") if i % 3 == 1 else K(c1.darkened(0.35), "wood"), [o, o + Vector3(sin(a) * 1.8, 0.9, -1.4), o + Vector3(-2.0 + sin(a) * 1.6, -2.4 + cos(a) * 1.6, -3.0), Vector3(-4.6 + sin(a) * 2.2, -4.8 + i * 0.2, -2.0)], [[0, 0.75], [0.4, 0.95], [0.8, 0.65], [1, 0.1]], {"sides": 8})
		for i in 7:
			var a := lerpf(-1.2, 1.2, i / 6.0)
			ball(B("gloss"), Vector3(-0.6 + sin(a) * 2.5, -2.4 - cos(a) * 1.3, cos(a) * 2.4), 0.42, 9)
		for i in 5:
			stud(K(Color("#c8c4b4")), Vector3(-5.4 + i * 0.6, -8.6 + i * 1.1, 2.0), Vector3(-0.2, 0, 1), rng.randf_range(0.35, 0.6), 0.9))


## A plate off the lakemaw's back: dark, keeled, and somebody's whole garden on top.
func lakemaw_scute() -> void:
	at(Vector3(0, -2.0, 0), turnm(-0.62, 0.34, 0.06), func():
		var o := shape([Vector2(0, 8.4), Vector2(4.6, 6.6), Vector3(8.6, 2.2, 1), Vector2(7.6, -3.0), Vector3(4.4, -7.6, 1), Vector2(0, -6.8), Vector3(-4.6, -7.8, 1), Vector2(-7.6, -2.8), Vector3(-8.6, 2.4, 1), Vector2(-4.4, 6.8)], 4)
		var high := func(p: Vector2, u: float) -> float: return (1.0 - pow(u, 2.0)) * 2.6 + 1.2 * exp(-p.x * p.x * 0.5) * (1.0 - u) + 0.45 * absf(sin(p.length() * 1.5 + 2.0 * ns(Vector3(p.x, p.y, 2) * 0.3))) * (1.0 - u * u)
		at(Vector3(0, 0, -1.5), Basis(), func(): plate(K(c1.darkened(0.45), "gloss"), o, 1.3))
		sheet(A("gloss"), o, high, func(p: Vector2, u: float) -> float: return 0.42 + 0.34 * absf(sin(p.length() * 1.5 + 2.0 * ns(Vector3(p.x, p.y, 2) * 0.3))) + 0.22 * u, Vector2.ZERO, 30)
		var spots := []
		for i in 15:
			var a := rng.randf() * TAU
			var q := sqrt(rng.randf()) * 4.8
			spots.append(Vector3(cos(a) * q, sin(a) * q * 0.8 + 1.0, 3.3 - q * 0.30))
		moss(B("fur"), spots, 1.25)
		for i in 9:      # reeds, leaning the way it swam
			var p := Vector3(rng.randf_range(-3.6, 3.4), rng.randf_range(0.0, 3.6), 3.2)
			var tall := rng.randf_range(3.5, 6.0)
			limb(K(c2.lightened(0.12 * (i % 3))), [p, p + Vector3(0.3, tall * 0.30, tall * 0.55), p + Vector3(1.4, tall * 0.66, tall * 0.85)], [[0, 0.20], [0.6, 0.15], [1, 0.02]], {"sides": 5})
			if i % 3 == 0:
				limb(K(Color("#5a3a20")), [p + Vector3(0.75, tall * 0.48, tall * 0.70), p + Vector3(1.25, tall * 0.62, tall * 0.82)], [[0, 0.30], [0.5, 0.42], [1, 0.28]], {"sides": 8})
		for q: Array in [[Vector3(-3.0, -1.6, 3.4), 1.5], [Vector3(1.6, -2.6, 3.2), 1.2], [Vector3(4.2, 1.2, 2.6), 1.0]]:
			_bloom(q[0], Vector3(0.05, -0.1, 1), q[1], 6, K(Color("#efe6ee")), K(GOLD)))


## One wing case, held to the light: outside beetle green, and in the clear of it a desert at noon.
func scarab_case() -> void:
	at(Vector3.ZERO, turnm(-0.08, 0.36, -0.30), func():
		var o := shape([Vector2(-0.6, 9.6), Vector2(3.4, 8.0), Vector2(5.4, 3.0), Vector2(5.0, -3.4), Vector3(1.4, -9.8, 1), Vector2(-2.4, -6.0), Vector2(-4.0, 0.0), Vector2(-3.8, 6.0)], 5)
		var round_ := func(_p: Vector2, u: float) -> float: return (1.0 - pow(u, 2.4)) * 2.6
		at(Vector3(0, 0, -0.9), Basis(), func(): plate(A("metal"), o, 0.8))
		sheet(A("metal"), o, round_, func(p: Vector2, u: float) -> float: return 0.55 + 0.45 * u + 0.12 * sin(p.x * 3.4 + p.y * 0.25), Vector2(0.6, 0), 30)
		var pane := PackedVector2Array()
		for p in o:
			pane.append(Vector2(0.6, 0.2) + (p - Vector2(0.6, 0.2)) * 0.70)
		var over := func(_p: Vector2, u: float) -> float: return 2.95 - u * u * 1.15
		sheet(K(Color("#f0b04a"), "gloss"), pane, over, func(p: Vector2, _u: float) -> float: return 0.95 + 0.05 * p.y, Vector2(0.6, 0.2), 20)
		for d: Array in [[-0.6, Color("#d98a3a"), 0.0], [-2.4, Color("#b8622a"), 1.7], [-4.4, Color("#7c3c20"), 3.1]]:      # dunes, one behind another
			var ridge := []
			var foot := []
			for i in 13:
				var x := lerpf(-3.0, 4.0, i / 12.0)
				var top: float = float(d[0]) + 0.75 * sin(x * 0.9 + float(d[2])) + 0.25 * sin(x * 2.3 + float(d[2]))
				var in_ := _span(pane, top)
				if x > in_.x + 0.1 and x < in_.y - 0.1:
					ridge.append(Vector2(x, top))
					var low := maxf(top - 1.7, -6.2)
					var at_ := _span(pane, low)
					foot.append(Vector2(clampf(x, at_.x + 0.1, at_.y - 0.1), low))
			foot.reverse()
			var lift := 0.22 + 0.10 * absf(float(d[0]))
			sheet(K(d[1]), PackedVector2Array(ridge + foot), func(p: Vector2, _u: float) -> float: return 2.95 + lift - 0.055 * (p - Vector2(0.6, 0.2)).length_squared() * 0.6, func(p: Vector2, _u: float) -> float: return 0.92 + 0.10 * sin(p.y * 6.0 + p.x), Vector2(0.6, float(d[0]) - 1.2), 6)
		stud(GL() if lit else K(Color("#fff0c0"), "gloss"), Vector3(1.9, 2.6, 2.75), F, 1.05, 0.45)
		tb(B("metal"), [Vector3(-0.8, 9.0, 0.6), Vector3(-3.3, 5.6, 1.0), Vector3(-3.5, 0, 1.1), Vector3(-2.1, -5.6, 0.9), Vector3(1.2, -9.4, 0.3)], [[0, 0.10], [0.5, 0.34], [1, 0.05]], {"sides": 7}))


## A bride's veil: fine stuff in folds from a comb of snake's teeth, lace along the hem.
func cobra_veil() -> void:
	at(Vector3(0, 0.4, 0), turnm(-0.06, 0.22, 0.05), func():
		for lay in 2:
			var w := 1.0 - 0.20 * lay
			at(Vector3(0, 0.0, 1.1 * lay), Basis(), func():
				surf(A("cloth") if lay == 0 else K(c1.lightened(0.18), "cloth"), 30, 72, func(u: float, v: float) -> Vector3:
					var x := v * 2.0 - 1.0
					var fold := sin(x * 15.0 + 1.2 * sin(u * 3.0 + x * 2.0))
					var hem := 0.55 * absf(sin(x * 21.0)) * smoothstep(0.9, 1.0, u)
					return Vector3(x * lerpf(3.4, 7.6 * w, pow(u, 0.7)) + 1.6 * u * u, lerpf(6.6, -8.8 + 2.4 * lay, u) - hem + 0.7 * x * x * u, fold * (0.35 + 0.75 * u) + 1.2 * (1.0 - x * x)),
					func(u: float, v: float) -> float:
						var x := v * 2.0 - 1.0
						return 0.80 + 0.26 * sin(x * 15.0 + 1.2 * sin(u * 3.0 + x * 2.0)) - 0.10 * u, {"two": true}))
		for i in 15:      # the lace: a row of eyelets and a row of small flowers
			var x := lerpf(-0.92, 0.92, i / 14.0)
			var p := Vector3(x * 6.1 + 1.0, -5.0 + 0.6 * x * x, 2.9 + 1.2 * (1.0 - x * x))
			if i % 2:
				stud(K(c1.darkened(0.55)), p + Vector3(0, 0.3, 0), F, 0.24, 0.3)
			else:
				for k in 5:
					stud(B("gloss"), p + Vector3(cos(k * TAU / 5.0), sin(k * TAU / 5.0), 0) * 0.40, F, 0.24, 0.6)
		limb(K(Color("#c9b48a"), "gloss"), [Vector3(-4.2, 6.2, 1.0), Vector3(-2.0, 7.7, 1.6), Vector3(2.0, 7.7, 1.6), Vector3(4.2, 6.2, 1.0)], [[0, 0.45], [0.5, 0.75], [1, 0.45]], {"sides": 10})
		for i in 9:
			var x := lerpf(-3.7, 3.7, i / 8.0)
			spike(K(Color("#efe6cf"), "gloss"), Vector3(x, 7.8 - x * x * 0.09, 1.9), Vector3(x * 0.05, 1, 0.12), 2.6 - 0.10 * absf(x) if i % 2 == 0 else 1.7, 0.34, 7)
		for x: float in [-2.4, 0.0, 2.4]:
			ball(B("gloss"), Vector3(x, 7.3 - x * x * 0.05, 2.4), 0.5, 10))


## A plank of a drowned ship: split at one end, nailed, bored, and lived on.
func wreck_plank() -> void:
	at(Vector3.ZERO, turnm(0.30, 0.42, 0.62), func():
		var o := shape([Vector3(-3.0, 9.6, 1), Vector3(3.1, 9.2, 1), Vector2(3.3, 2.0), Vector2(3.0, -5.6), Vector3(2.6, -9.8, 1), Vector3(1.5, -6.6, 1), Vector3(0.6, -10.4, 1), Vector3(-0.5, -7.4, 1), Vector3(-1.6, -9.4, 1), Vector3(-3.1, -5.8, 1), Vector2(-3.3, 2.0)], 4)
		var grain := func(p: Vector2) -> float: return absf(sin(p.x * 3.2 + 1.6 * ns(Vector3(p.x * 0.5, p.y * 0.18, 4)) + 1.1 * exp(-(p - Vector2(0.8, 3.0)).length_squared() * 0.25)))
		at(Vector3(0, 0, -1.2), Basis(), func(): plate(K(c1.darkened(0.35), "wood"), o, 1.9))
		sheet(A("wood"), o, func(p: Vector2, u: float) -> float: return 1.0 + 0.28 * float(grain.call(p)) * (1.0 - pow(u, 6.0)), func(p: Vector2, _u: float) -> float: return 0.50 + 0.50 * float(grain.call(p)), Vector2(0, 0.6), 30)
		for q: Array in [[-1.9, 8.0], [1.9, 7.8], [-1.8, 0.4], [2.0, 0.2]]:      # iron, weeping rust
			limb(K(Color("#7a3a1c")), [Vector3(q[0], q[1], 1.30), Vector3(q[0] + 0.15, q[1] - 1.4, 1.34), Vector3(q[0] - 0.1, q[1] - 3.0, 1.28)], [[0, 0.42], [0.5, 0.26], [1, 0.03]], {"sides": 5})
			stud(K(IRON, "metal"), Vector3(q[0], q[1], 1.3), F, 0.62, 0.7)
		for i in 13:
			stud(K(VOID), Vector3(rng.randf_range(-2.5, 2.5), rng.randf_range(-6.0, 6.8), 1.34), F, rng.randf_range(0.16, 0.34), 0.15)
		for i in 11:      # barnacles
			var a := rng.randf() * TAU
			var p := Vector3(1.0 + cos(a) * rng.randf_range(0.0, 1.9), 3.9 + sin(a) * rng.randf_range(0.0, 2.2), 1.2)
			var r := rng.randf_range(0.42, 0.85)
			limb(K(Color("#c8c2ae")), [p, p + Vector3(0, 0, r * 0.9), p + Vector3(0, 0, r * 1.2)], [[0, r], [0.7, r * 0.62], [1, r * 0.42]], {"sides": 8, "lump": 0.12})
			stud(K(VOID), p + Vector3(0, 0, r * 1.22), F, r * 0.34, 0.2)
		for i in 7:      # weed
			var p := Vector3(-2.9 + i * 0.35, -3.4 + 0.5 * sin(i * 2.0), 1.3)
			leaf(B("gloss"), p, Vector3(rng.randf_range(-0.5, 0.3), -1, 0.25), F, rng.randf_range(4.0, 7.0), 0.75, {"n": 6, "curl": 0.25})
		moss(B("fur"), [Vector3(-2.6, 5.0, 1.2), Vector3(-2.2, 5.9, 1.2), Vector3(-2.8, 4.1, 1.1)], 0.8))
