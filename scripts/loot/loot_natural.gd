extends "res://scripts/loot/loot_chests.gd"
## What is dug up, picked or bottled: stones, ore, plants, flasks and bags.
## Part of the loot smithy (loot_smith.gd).


# --- bottles and bags ----------------------------------------------------------

## Glass with the liquid inside it: the bare wall shows above the fill line.
func _bottle(prof: Array, fill: int, liquid: String, sides := 28) -> void:
	turn(liquid, 0.0, prof.slice(0, fill + 1), sides)
	turn(K(GLASS, "gem"), 0.0, prof.slice(fill), sides)
	for s: Array in [[-0.62, 0.23], [-0.42, 0.1]]:   # the window's shine down one side
		var pts := []
		for i in range(1, fill + 1):
			var r := float(prof[i][0]) * 1.012
			pts.append(Vector3(sin(s[0]) * r, float(prof[i][1]), cos(s[0]) * r))
		tb(K(Color.WHITE, "gloss"), pts, [[0, 0.03], [0.5, s[1]], [1, 0.03]], {"sides": 5, "col": HI})


func _cork(y: float, r: float) -> void:
	if open:
		for i in 10:
			rng.randf()        # the bubbles stay where they were
		turn(K(CORK.darkened(0.8)), y, [[r * 0.9, -0.6], [0.0, -0.6]], 14)      # the dark of the neck
		return
	turn(K(CORK), y, [[r * 0.86, -1.2], [r * 0.95, 0.0], [r * 1.12, 0.3], [r * 1.18, 1.5], [r, 1.9], [0.0, 2.0]], 14)
	for i in 5:
		var o := Vector3.BACK.rotated(UP, rng.randf_range(-1, 1))
		stud(K(CORK.darkened(0.45)), o * r * 1.13 + UP * (y + rng.randf_range(0.5, 1.4)), o, 0.13, 0.4)


func s_vial() -> void:
	at(Vector3.ZERO, turnm(0.1, 0.0, -0.16), func():
		_bottle([[2.4, -8.6], [3.2, -8.2], [3.4, -7.2], [3.4, -2.0], [3.4, 2.4], [3.3, 4.0], [2.4, 5.4], [1.5, 6.2], [1.45, 8.0], [1.9, 8.3], [1.9, 8.8], [1.4, 8.9]], 4, A("gem"))
		_cork(8.8, 1.45)
		coil(B(), 5.9, 7.2, 1.62, 4.0, 0.2, {"res": 14})
		tb(B(), [Vector3(1.0, 6.2, 1.4), Vector3(1.8, 4.6, 2.9), Vector3(1.3, 2.8, 3.5)], 0.16)
		for i in 8:
			ball(GL() if lit else K(c1.lightened(0.45), "gloss"), Vector3(rng.randf_range(-1.6, 1.8), rng.randf_range(-6.4, 1.8), 3.05), rng.randf_range(0.18, 0.42), 8, Vector3.ONE, HI))


func s_potion() -> void:
	at(Vector3.ZERO, turnm(0.1, 0.0, 0.1), func():
		_bottle([[2.6, -8.0], [3.6, -7.7], [5.6, -6.0], [6.5, -3.4], [6.3, -0.8], [5.0, 1.6], [3.0, 3.4], [1.7, 4.4], [1.45, 6.4], [1.55, 7.6], [2.2, 7.9], [2.2, 8.5], [1.5, 8.6]], 5, A("gem"), 32)
		_cork(8.5, 1.5)
		for i in 9:
			var a := rng.randf_range(-0.9, 0.9)
			var y := rng.randf_range(-5.0, 0.6)
			var q := 6.4 - 0.09 * pow(y + 3.0, 2.0)
			ball(GL() if lit else K(c1.lightened(0.45), "gloss"), Vector3(sin(a) * q, y, cos(a) * q), rng.randf_range(0.2, 0.5), 8, Vector3.ONE, HI)
		ring(K(TWINE), Vector3(0, 4.7, 0), UP, 1.75, 0.28)
		ring(K(TWINE), Vector3(0, 5.2, 0), UP, 1.7, 0.26)
		at(Vector3(2.7, 1.6, 4.9), turnm(-0.55, 0.42, -0.25), func():   # a paper tag, tied on
			plate(K(PAPER), shape([Vector3(-1.5, 1.6, 1), Vector3(0, 2.6, 1), Vector3(1.5, 1.6, 1), Vector3(1.5, -2.2, 1), Vector3(-1.5, -2.2, 1)]), 0.06)
			ink(K(c1.darkened(0.3)), [Vector3(0, 1.1, 0.12), Vector3(-0.8, -0.3, 0.12), Vector3(0, -1.3, 0.12), Vector3(0.8, -0.3, 0.12), Vector3(0, 1.1, 0.12)], 0.3))
		tb(K(TWINE), [Vector3(0.9, 4.8, 1.5), Vector3(2.0, 4.6, 3.0), Vector3(2.4, 3.8, 4.3)], 0.1))


func phoenix_tears() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.2, 0), func():
		var m := K(GOLD, "metal")
		cut(K(c1.darkened(0.1), "gem"), Vector3(0, -1.2, 0), UP, 5.4, 8, {"crown": 0.6, "deep": 1.2, "turn": 0.0})
		turn(m, 0.0, [[3.0, 1.9], [2.2, 2.6], [1.2, 3.4], [1.0, 5.0], [1.5, 5.3], [1.5, 5.9]] + ([[1.0, 5.9], [0.9, 5.4], [0.0, 5.4]] if open else [[1.0, 6.2], [1.4, 7.0], [0.8, 8.2], [0.0, 8.6]]), 16)
		both_x(func():
			for i in 4:
				leaf(m, Vector3(1.6, 2.6 + i * 0.3, 0.2), Vector3(1.0, 0.9 - i * 0.55, 0.0), Vector3(0, 0.3, 1), 6.6 - i * 0.7, 1.9, {"n": 7, "curl": 0.12}))
		for i in 3:
			blob(GL(), Vector3((i - 1) * 1.6, -3.4 + absf(i - 1.0), 4.2), Vector3(0.5, 0.85, 0.4), 0.0, 1.0, 1.0, 7, 9))


## A crock of honey under a tied cloth, with the dipper left in reach.
func s_jar() -> void:
	turn(K(Color("#b88850"), "gloss"), 0.0, [[4.2, -7.6], [5.4, -7.0], [6.4, -4.0], [6.4, 0.6], [5.6, 3.4], [4.7, 4.4], [4.7, 5.2], [5.3, 5.5], [5.3, 6.1], [4.6, 6.2]], 28)
	turn(K(Color("#6a4326"), "gloss"), 0.0, [[6.46, -2.6], [6.54, -2.2], [6.54, 0.0], [6.46, 0.4]], 28)
	if open:
		turn(A("gem"), 0.0, [[4.6, 5.0], [0.0, 5.0]], 28)       # what is in it, close under the rim
		return
	surf(B(), 10, 48, func(u: float, v: float) -> Vector3:
		var a := v * TAU
		var top := minf(u * 1.7, 1.0)
		var hem := maxf(0.0, u - 0.6)
		var q := 5.5 * top + hem * (3.6 + sin(a * 9.0))
		return Vector3(sin(a) * q, 6.2 + 0.9 * (1.0 - pow(top, 4.0)) - hem * 6.0, cos(a) * q),
		func(u: float, v: float) -> float: return 0.85 + 0.15 * sin(v * TAU * 9.0) * u, {"two": true, "wrap": true})
	ring(K(TWINE), Vector3(0, 5.6, 0), UP, 5.7, 0.32, 7, 30)
	for q: Array in [[-0.5, 4.6], [-0.1, 6.6], [0.45, 3.2]]:
		var a: float = q[0]
		var pts := []
		for i in 4:
			var y := 3.4 - float(q[1]) * i / 3.0
			var r := 6.55 if y < 0.6 else lerpf(5.75, 6.5, (3.4 - y) / 2.8)
			pts.append(Vector3(sin(a) * r, y, cos(a) * r))
		limb(A("gem"), pts, [[0, 0.8], [0.6, 0.5], [0.9, 0.75], [1, 0.3]], {"sides": 9, "tone0": 0.95})


## A drawstring bag, gathered at the neck.
func _bag(key: String, h := 1.0) -> void:
	surf(key, 26, 44, func(u: float, v: float) -> Vector3:
		var a := v * TAU
		var r := kf([[0, 1.6], [0.08, 4.6], [0.3, 6.6], [0.55, 5.6], [0.74, 2.0], [0.8, 1.7], [0.92, 3.0], [1, 3.6]], u)
		var fold := kf([[0, 0.0], [0.35, 0.02], [0.7, 0.12], [0.8, 0.14], [1, 0.22]], u)
		r *= 1.0 + fold * sin(a * 11.0) + 0.05 * ns(Vector3(sin(a) * 1.4, u * 3.0, cos(a) * 1.4))
		return Vector3(sin(a) * r, lerpf(-7.6, 8.6, u) * h + (0.5 * sin(a * 5.0) if u > 0.95 else 0.0), cos(a) * r * 0.9),
		func(u: float, v: float) -> float: return 0.82 + 0.2 * smoothstep(0.35, 0.75, u) * sin(v * TAU * 11.0) - 0.2 * smoothstep(0.2, 0.0, u), {"wrap": true, "cap": true})


func _drawstring(key: String) -> void:
	for y: float in [4.9, 5.4]:
		ring(key, Vector3(0, y, 0), UP, 1.95, 0.3, 7, 22)
	for s: float in [-1.0, 1.0]:
		tb(key, [Vector3(s * 0.5, 5.2, 1.9), Vector3(s * 2.0, 4.2, 3.6), Vector3(s * 2.4, 1.6, 5.9), Vector3(s * 1.7, 0.0, 6.4)], 0.24)
		ball(K(BRONZE, "metal"), Vector3(s * 1.7, -0.3, 6.4), 0.55, 10)


func s_pouch() -> void:
	_bag(A())
	_drawstring(B())
	if lit:
		for i in 16:
			var q := 0.6 + i * 0.13
			ball(GL(), Vector3(cos(i * 2.4) * q, 8.4 + rng.randf() * 1.2 + (i * 0.16 if i > 10 else 0.0), sin(i * 2.4) * q), rng.randf_range(0.18, 0.5), 7, Vector3.ONE, HI)


func glacier_salt() -> void:
	_bag(K(Color("#6e7f94")))
	_drawstring(K(TWINE))
	var grains := []
	for i in 12:
		var q := 0.5 + i * 0.16
		grains.append(Vector3(cos(i * 2.4) * q, 8.2 + rng.randf() * 0.9, sin(i * 2.4) * q))
	for i in 5:
		grains.append(Vector3(4.6 + rng.randf() * 3.6, -6.9, 1.0 + rng.randf() * 3))
	for p: Vector3 in grains:
		at(p, turnm(rng.randf() * 3, rng.randf() * 3, 0), func(): box(K(Color("#b4cce0"), "gem"), Vector3.ZERO, Vector3.ONE * rng.randf_range(0.9, 1.6), 0.15))


## A fen witch's bundle: reeds, teeth, a knot of hair, and something looking out.
func witch_fetish() -> void:
	at(Vector3.ZERO, turnm(0, 0.2, 0.12), func():
		for i in 13:
			var o := Vector3(sin(TAU * i / 13.0), 0, cos(TAU * i / 13.0) * 0.7)
			limb(K(Color("#8a8248").lerp(Color("#56602e"), rng.randf())), [o * 2.4 + UP * (rng.randf() * 2.0 - 9.0), o * 1.3 + UP * -1.0, o * 2.6 + UP * (8.0 + rng.randf() * 2.4)], [[0, 0.3], [0.5, 0.42], [1, 0.08]], {"sides": 6})
		blob(K(Color("#3a2c22"), "fur"), Vector3(0, 0, 0.4), Vector3(3.6, 2.8, 2.8), 0.15, 2.0)
		for i in 7:
			ring(K(Color("#4a382c"), "fur"), Vector3(0, -1.8 + i * 0.6, 0.4), Vector3(rng.randf_range(-0.4, 0.4), 1, rng.randf_range(-0.3, 0.3)), 2.7 + sin(i * 0.6) * 0.8, 0.3, 6, 18)
		for s: float in [-1.0, 1.0]:
			ball(GL(), Vector3(s * 1.2, 0.7, 3.4), 0.6, 10, Vector3(1.1, 0.8, 0.6), HI)
			_feather_at(K(Color("#3c3a40"), "fur"), K(Color("#7a7468")), Vector3(s * 2.2, 2.0, 0.8), Vector3(s * 0.9, 1, 0.1), 7.4, 2.2)
		for i in 5:
			spike(K(Color("#d8cba4"), "gloss"), Vector3((i - 2) * 0.95, -1.2, 3.2), Vector3((i - 2) * 0.12, -1, 0.2), 2.0 - absf(i - 2.0) * 0.3, 0.36, 8))


func s_purse() -> void:
	at(Vector3(-1.4, 0.6, 0), Basis(), func():
		_bag(A(), 0.95)
		_drawstring(B()))
	for q: Array in [[5.4, -6.9, 3.4, 0.0], [3.0, -6.9, 6.0, 0.1], [6.9, -6.3, 5.0, 0.4], [4.8, -6.2, 4.6, -0.2]]:
		at(Vector3(q[0], q[1], q[2]), turnm(q[3], 0, q[3]), func(): _coin(K(GOLD, "metal"), 2.0))


func _coin(key: String, r: float) -> void:
	turn(key, 0.0, [[r * 0.94, -0.28], [r, -0.2], [r, 0.2], [r * 0.94, 0.28], [r * 0.84, 0.28], [r * 0.8, 0.18], [0.0, 0.18]], 26)
	stud(key, Vector3(0, 0.12, 0), UP, r * 0.34, 0.5, 5)


## A stack, and one stood up to show a king nobody remembers.
func s_coin() -> void:
	for i in 5:
		at(Vector3(sin(i * 2.2) * 0.7 - 2.2, -5.4 + i * 1.12, cos(i * 1.7) * 0.6), turnm(0.04 * sin(i), i * 1.1, 0.05 * cos(i * 2)).scaled(Vector3(1, 1.7, 1)), func(): _coin(K(c1.darkened(0.06 * (i % 3)), "metal"), 5.0))
	at(Vector3(3.6, 0.6, 3.6), turnm(-0.15, 0.0, -0.4), func():
		at(Vector3.ZERO, turnm(PI * 0.5), func(): turn(A("metal"), 0.0, [[5.0, -0.5], [5.3, -0.36], [5.3, 0.36], [5.0, 0.5], [4.5, 0.5], [4.3, 0.2], [0.0, 0.2]], 32))
		at(Vector3(0, 0, 0.25), Basis(), func():
			var k := K(c1.lightened(0.1), "metal")
			plate(k, shape([Vector2(-1.6, -2.8), Vector2(-1.4, -0.8), Vector2(-1.9, 0.8), Vector2(-0.8, 2.0), Vector2(0.8, 1.9), Vector3(1.4, 0.9, 1), Vector3(2.1, -0.1, 1), Vector2(1.5, -0.5), Vector2(1.6, -1.3), Vector2(0.7, -1.7), Vector2(1.2, -2.9)]), 0.3, {"bev": 0.25})
			for i in 4:
				spike(k, Vector3(-1.3 + i * 0.75, 1.9, 0), Vector3((i - 1.5) * 0.2, 1, 0), 1.2, 0.25, 5)))


# --- stones --------------------------------------------------------------------

func s_gem() -> void:
	at(Vector3.ZERO, turnm(0.62, 0.3, 0.12), func():
		cut(A("gem"), Vector3(0, 1.6, 0), UP, 8.6, 10)
		if lit:
			for i in 6:
				var o := Vector3(sin(TAU * i / 6.0), 0, cos(TAU * i / 6.0))
				tb(GL(), [UP * 5.3, o * 3.6 + UP * 5.25], [[0, 0.3], [1, 0.02]], {"sides": 5}))


## A step cut, square.
func cut_sapphire() -> void:
	at(Vector3.ZERO, turnm(0.75, 0.35, 0.1), _step_cut)


func cut_emerald() -> void:
	at(Vector3.ZERO, turnm(0.75, 0.35, 0.45) * Basis().scaled(Vector3(1.2, 1, 0.86)), _step_cut)


func _step_cut() -> void:
	var k := A("gem")
	for q: Array in [[6.7, 0.0, 5.9, 1.6, 0.8], [5.9, 1.6, 4.5, 2.9, 0.98], [4.5, 2.9, 3.7, 3.3, 1.1], [6.7, 0.0, 4.8, -3.4, 0.62], [4.8, -3.4, 0.3, -7.6, 0.8]]:
		var w0: float = q[0]
		var y0: float = q[1]
		var w1: float = q[2]
		var y1: float = q[3]
		var lift := 0.4 if y1 > y0 else -0.4
		for i in 4:
			var bs := Basis(UP, PI * 0.5 * i)
			var nx := Basis(UP, PI * 0.5 * (i + 1))
			var t := grey(float(q[4]) * float([1.0, 0.72, 0.85, 1.1][i]))
			var a := bs * Vector3(w0 * 0.84, y0, w0)
			var c := bs * Vector3(w1 * 0.84, y1, w1)
			b(k).quad(bs * Vector3(-w0 * 0.84, y0, w0), a, c, bs * Vector3(-w1 * 0.84, y1, w1), bs * Vector3(0, lift, 1), t)
			b(k).quad(a, nx * Vector3(-w0 * 0.84, y0, w0), nx * Vector3(-w1 * 0.84, y1, w1), c, bs * Vector3(1, lift, 1), t * 0.85)
	_table(k, 3.7, 3.3)


func _table(k: String, w: float, y: float) -> void:
	var o := []
	for i in 4:
		var bs := Basis(UP, PI * 0.5 * i)
		o.append(bs * Vector3(-w * 0.84, y, w))
		o.append(bs * Vector3(w * 0.84, y, w))
	for i in 8:
		b(k).tri(UP * y, o[i], o[(i + 1) % 8], UP, grey(0.8), grey(1.0), grey(1.0))


func rough_garnet() -> void:
	rock(A("gem"), Vector3(-1.2, 0, 0), Vector3(6.4, 5.4, 5.0), 5, 0.16, 7, 9, 2.6)
	rock(A("gem"), Vector3(5.2, -2.8, 1.6), Vector3(3.2, 3.0, 3.0), 9, 0.16, 6, 8, 2.6)
	rock(K(STONE), Vector3(-1.0, -3.6, -1.0), Vector3(7.4, 3.0, 5.4), 3, 0.15)


## Polished smooth, with a band of light that slides across it.
func moonstone() -> void:
	at(Vector3.ZERO, turnm(0.35, 0.3, 0.2), func():
		blob(A("gem"), Vector3.ZERO, Vector3(7.4, 5.8, 4.4), 0.0, 1.0, 0.92, 24, 34)
		blob(GL(), Vector3(-1.4, 1.2, 3.75), Vector3(3.2, 0.9, 0.75), 0.0, 1.0, 0.9))


func fire_opal() -> void:
	at(Vector3.ZERO, turnm(0.3, 0.3, 0.2), func():
		blob(K(Color("#c8481c"), "gem"), Vector3.ZERO, Vector3(7.4, 6.0, 4.6), 0.0, 1.0, 0.92, 24, 34)
		for i in 16:
			var d := Vector3(rng.randf_range(-0.85, 0.85), rng.randf_range(-0.8, 0.8), 0)
			d.z = sqrt(maxf(0.05, 1.0 - d.length_squared()))
			d = d.normalized()
			at(d * Vector3(7.42, 6.02, 4.62), along(d / Vector3(7.4, 6, 4.6), rng.randf() * TAU), func():
				ball(K([Color("#e89a2a"), Color("#4aa878"), Color("#e8602a"), Color("#d0b840")][i % 4], "glow"), Vector3.ZERO, rng.randf_range(0.5, 1.2), 7, Vector3(1.3, 0.14, 0.7), HI)))


## A wyrm's tear, frozen as it fell.
func relic_frozen_tear() -> void:
	turn(K(c1.darkened(0.12), "gem"), 0.0, [[0.0, -8.0], [3.0, -7.2], [5.4, -4.8], [6.0, -2.0], [4.9, 1.2], [2.8, 4.8], [1.1, 7.8], [0.0, 9.8]], 10, Vector2.ONE, true)
	blob(GL(), Vector3(0, -2.6, 5.2), Vector3(1.4, 2.2, 0.8), 0.0)
	for i in 9:
		var o := Vector3(sin(TAU * i / 9.0), 0, cos(TAU * i / 9.0))
		crystal(K(Color("#7fb8dc"), "gem"), o * 3.8 + UP * -7.6, o + UP * 0.7, rng.randf_range(2.4, 4.4), 0.8)


## In its shell, the lid tipped back.
func s_pearl() -> void:
	at(Vector3(0, -2.4, 0), turnm(0.15, 0.2, 0), func():
		for k in 2:
			at(Vector3(0, 0, -3.2 if k else 0.0), turnm(-1.25 if k else 0.32), func():
				surf(K(Color("#b0a6a8") if k else Color("#8a7f78"), "gloss"), 14, 48, func(u: float, v: float) -> Vector3:
					var a := v * TAU
					var q := u * (1.0 + 0.045 * cos(a * 16.0) * u) * (8.2 + 1.4 * cos(a))
					return Vector3(sin(a) * q, -2.6 * (1.0 - u * u) + 0.12 * cos(a * 16.0) * u, cos(a) * q * 0.86),
					func(u: float, v: float) -> float: return 0.72 + 0.16 * cos(v * TAU * 16.0) * u + 0.2 * u, {"two": true, "front": false}))
		blob(A("gem"), Vector3(0, 1.8, 1.0), Vector3.ONE * 4.1, 0.015, 1.0, 0.98, 18, 26)
		ball(GL() if lit else K(Color.WHITE, "gloss"), Vector3(-1.4, 3.6, 4.3), 0.7, 9, Vector3(1.2, 0.8, 0.6), HI))


## A beetle, close under the surface, that did not get away.
func amber_drop() -> void:
	at(Vector3.ZERO, turnm(0.1, 0.25, 0.3), func():
		turn(A("gem"), 0.0, [[0.0, -7.4], [3.4, -6.6], [5.4, -4.0], [5.9, -1.0], [5.0, 2.0], [3.4, 4.6], [1.8, 6.8], [0.8, 8.2], [0.0, 8.8]], 30, Vector2(1, 0.8))
		at(Vector3(0, -1.6, 4.5), turnm(-0.08, 0, 0.5), func():
			var k := K(Color("#2c160c"), "gloss")
			blob(k, Vector3(0, -0.5, 0), Vector3(1.35, 1.9, 0.5), 0.0, 1.0, 0.8, 8, 12)
			blob(k, Vector3(0, 1.7, 0), Vector3(0.85, 0.6, 0.45), 0.0, 1.0, 0.8, 6, 10)
			ink(K(Color("#8a4a18")), [Vector3(0, 1.2, 0.55), Vector3(0, -2.2, 0.35)], 0.14)
			for s: float in [-1.0, 1.0]:
				for i in 3:
					tb(k, [Vector3(s, 0.8 - i * 1.1, 0), Vector3(s * 2.1, 1.3 - i * 1.4, 0.1), Vector3(s * 2.6, 0.5 - i * 1.7, 0)], 0.13, {"sides": 5}))
		for i in 5:
			ball(K(c1.lightened(0.4), "gloss"), Vector3(rng.randf_range(-3, 3), rng.randf_range(-5, 3), 4.2), 0.24, 7, Vector3.ONE, HI))


func s_crystal() -> void:
	rock(K(STONE), Vector3(0, -7.4, 0), Vector3(6.6, 2.0, 4.6), 11 + id.length(), 0.18)
	for i in 9:
		var a := i * 2.4
		var q := 0.5 + 0.5 * i
		var t := pow(i / 8.0, 0.7)
		crystal(K(c1.lerp(c2, 0.45), "gem") if i % 3 == 1 else A("gem"), Vector3(sin(a) * q * 0.85, -7.2, cos(a) * q * 0.75), Vector3(sin(a) * q * 0.16, 1, cos(a) * q * 0.1), lerpf(15.0, 5.0, t) * rng.randf_range(0.9, 1.1), lerpf(2.3, 0.9, i / 8.0), 6, rng.randf())
	if lit:
		for i in 3:
			crystal(GL(), Vector3((i - 1) * 2.8, -6.4, 3.0), Vector3((i - 1) * 0.35, 1, 0.5), 3.4, 0.5)


func _shard_piece(o: Array, th := 1.5) -> void:
	at(Vector3.ZERO, turnm(0.1, 0.35, 0.18), func():
		plate(K(c1.darkened(0.12), "gem"), shape(o), th, {"bev": 1.3, "e": 0.25})
		for i in 3:
			tb(GL(), [Vector3(rng.randf_range(-1.6, 1.6), -4.5 + i * 2.4, th + 0.05), Vector3(rng.randf_range(-0.8, 0.8), -2.0 + i * 2.4, th + 0.05), Vector3(rng.randf_range(-1.6, 1.6), 0.4 + i * 2.2, th + 0.05)], [[0, 0.02], [0.5, 0.16], [1, 0.02]], {"sides": 5}))


func prism_shard() -> void:
	_shard_piece([Vector3(-2.4, -8.6, 1), Vector3(2.0, -7.0, 1), Vector3(4.8, -0.6, 1), Vector3(2.4, 5.6, 1), Vector3(0.4, 9.4, 1), Vector3(-2.2, 4.4, 1), Vector3(-4.6, -1.8, 1)], 2.0)


func starglass_shard() -> void:
	_shard_piece([Vector3(-4.8, -6.8, 1), Vector3(1.0, -8.8, 1), Vector3(5.6, -3.0, 1), Vector3(3.6, 3.0, 1), Vector3(4.2, 8.8, 1), Vector3(-1.4, 5.0, 1), Vector3(-5.8, 0.6, 1)])
	at(Vector3.ZERO, turnm(0.1, 0.35, 0.18), func():
		for i in 14:
			var p := Vector3(rng.randf_range(-3.4, 3.4), rng.randf_range(-6, 4), 1.55)
			for d: Vector3 in [X * 0.45, UP * 0.45]:
				tb(K(Color("#e8ecff"), "glow"), [p - d, p, p + d], [[0, 0.01], [0.5, 0.09], [1, 0.01]], {"sides": 4, "steps": 1}))


func shimmer_shard() -> void:
	_shard_piece([Vector3(-1.4, -9.2, 1), Vector3(2.8, -5.0, 1), Vector3(3.6, 1.8, 1), Vector3(0.6, 9.4, 1), Vector3(-3.0, 3.0, 1), Vector3(-3.8, -3.6, 1)], 1.8)


func beacon_shard() -> void:
	_shard_piece([Vector3(-4.0, -7.6, 1), Vector3(2.6, -8.4, 1), Vector3(4.6, -2.0, 1), Vector3(1.8, 1.4, 1), Vector3(3.0, 8.6, 1), Vector3(-2.6, 6.0, 1), Vector3(-4.6, 0.4, 1)], 2.0)


func ember_shard() -> void:
	relic_forge_ember()


func relic_shard_of_the_sky() -> void:
	_shard_piece([Vector3(-5.0, -5.0, 1), Vector3(0.6, -9.6, 1), Vector3(3.6, -4.4, 1), Vector3(6.0, 1.4, 1), Vector3(1.4, 4.2, 1), Vector3(0.6, 10.2, 1), Vector3(-3.6, 4.4, 1)], 2.2)
	for i in 6:
		var a := TAU * i / 6.0
		crystal(A("gem"), Vector3(cos(a) * 9.0, sin(a) * 8.4, sin(a * 2.0)), Vector3(sin(a), cos(a), 0.4), 2.2, 0.55)


func relic_forge_ember() -> void:
	blob(GL(), Vector3.ZERO, Vector3(5.6, 5.0, 4.8), 0.12, 1.4)
	_shell_of_rock(K(Color("#3a2b24")), 20, func(d: Vector3) -> Vector3: return d * Vector3(6.0, 5.4, 5.2), Vector3(1.9, 1.0, 1.8))


func s_ore() -> void:
	at(Vector3.ZERO, turnm(0.1, 0.3, 0), func():
		var c := Vector3(-1.4, 0.4, 0)
		rock(A(), c, Vector3(7.0, 6.0, 5.4), 21 + id.length(), 0.13, 9, 12, 2.6)
		rock(A(), Vector3(5.4, -3.2, 1.4), Vector3(3.8, 3.0, 3.6), 5 + id.length(), 0.15, 7, 9, 2.6)
		for i in 16:
			var d := Vector3(rng.randf_range(-0.9, 0.9), rng.randf_range(-0.7, 0.9), rng.randf_range(0.35, 1)).normalized()
			var p := c + d * Vector3(6.6, 5.6, 5.1)
			if id == "iron_ore":
				rock(B("metal"), p, Vector3.ONE * rng.randf_range(0.6, 1.4), i, 0.2, 4, 6)
			else:
				crystal(GL() if lit else B("gem"), p - d * 0.6, d + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.2, 0.4), 0), rng.randf_range(1.8, 3.2), rng.randf_range(0.5, 1.0)))


func brimstone() -> void:
	rock(K(Color("#5c5648")), Vector3(0, -4.0, 0), Vector3(8.0, 3.4, 5.6), 4, 0.15)
	for i in 22:
		var o := Vector3(cos(i * 2.4), 0, sin(i * 2.4) * 0.7) * 1.35 * sqrt(i)
		crystal(K(c1.lerp(Color("#a88a1c"), rng.randf() * 0.5), "gem"), o + UP * (rng.randf() - 1.6), UP + o * 0.09, rng.randf_range(2.6, 6.8) * (1.0 - o.length() * 0.07), rng.randf_range(0.8, 1.6), 5, rng.randf() * 3)


func obsidian_chunk() -> void:
	at(Vector3.ZERO, turnm(0.1, 0.4, 0.15), func():
		rock(A("gem"), Vector3(-0.6, 0, 0), Vector3(6.6, 7.2, 4.6), 14, 0.2, 6, 8, 2.2)
		for i in 4:
			at(Vector3(4.0 - i * 2.2, -5.6 + i * 0.6, 3.4), turnm(0.4, i * 0.8, i), func(): rock(A("gem"), Vector3.ZERO, Vector3(2.4, 1.0, 1.7), i + 30, 0.25, 4, 6, 2.0)))


func s_ingot() -> void:
	var key := A("hammered")
	for q: Array in [[Vector3(-3.6, -4.4, -0.4), 0.42], [Vector3(3.8, -4.4, 0.6), 0.5], [Vector3(0.2, -0.3, 0.2), 0.32]]:
		at(q[0], turnm(0, q[1], 0), func():
			loft(key, [[-2.0, 0, 0, 7.0, 2.8], [-1.6, 0, 0, 7.3, 3.1], [1.7, 0, 0, 6.5, 2.4], [2.0, 0, 0, 6.1, 2.05]], 28, 9.0)
			loft(key, [[2.0, 0, 0, 4.6, 1.3], [2.12, 0, 0, 4.4, 1.1]], 24, 6.0, false, grey(0.55))
			stud(key, Vector3(0, 2.1, 0), UP, 0.8, 0.5)
			if lit:
				tb(GL(), [Vector3(-5.4, 0.2, 2.8), Vector3(-1.0, 0.5, 2.85), Vector3(3.6, -0.3, 2.95)], [[0, 0.03], [0.5, 0.2], [1, 0.03]], {"sides": 5}))


## A desert rose: petals of stone.
func s_rose() -> void:
	rock(B(), Vector3(0, -5.0, 0), Vector3(5.6, 1.8, 5.0), 8, 0.2)
	for layer in 4:
		var n: int = [9, 8, 6, 4][layer]
		var tilt: float = [0.25, 0.6, 0.95, 1.3][layer]
		var w := 3.4 - layer * 0.3
		for i in n:
			var a := TAU * i / n + layer * 0.45
			var o := Vector3(sin(a), 0, cos(a))
			at(o * (3.0 - layer * 0.8) + UP * (layer * 0.7 - 3.6), along(o * cos(tilt) + UP * sin(tilt), a + PI * 0.5 + rng.randf_range(-0.3, 0.3)), func():
				plate(K(c1.lerp(c2, rng.randf() * 0.55)), shape([Vector2(-w * 0.6, 0), Vector2(-w, 3.2), Vector3(-w * 0.55, 5.6, 1), Vector2(0.2, 6.4), Vector3(w * 0.7, 5.2, 1), Vector2(w, 2.6), Vector2(w * 0.5, 0)], 3), 0.42, {"bev": 0.5, "e": 0.08}))


# --- growing things --------------------------------------------------------------

func _stem(pts: Array, key: String, r := 0.34) -> void:
	limb(key, pts, [[0, r * 1.1], [1, r * 0.8]], {"sides": 7})


func _leaves(key: String, spots: Array, len := 5.0, wid := 2.2) -> void:
	for q: Array in spots:
		leaf(key, q[0], q[1], Vector3(0, 0.35, 1), len * rng.randf_range(0.85, 1.1), wid, {"n": 8, "curl": -0.18, "fold": 0.3, "rib": key})


func s_flower() -> void:
	var fin := "gem" if lit else "plain"
	var eye := GL() if lit else K(GOLD)
	var st := B()
	_stem([Vector3(-1.4, -9.6, 0), Vector3(-0.4, -3.0, 0.6), Vector3(0.6, 3.0, 0.2)], st)
	_stem([Vector3(-0.8, -5.0, 0.3), Vector3(-3.0, -1.2, 0.6), Vector3(-4.4, 1.0, 0.4)], st, 0.24)
	_leaves(st, [[Vector3(-0.6, -5.6, 0.4), Vector3(1, 0.5, 0.2)], [Vector3(-1.0, -7.0, 0.3), Vector3(-1, 0.35, 0.3)], [Vector3(0.0, -1.0, 0.4), Vector3(0.9, 0.7, 0.2)]])
	_bloom(Vector3(0.7, 4.0, 0.4), Vector3(0.15, 0.45, 1), 5.6, 8, A(fin), eye)
	_bloom(Vector3(0.7, 4.2, 0.7), Vector3(0.15, 0.45, 1), 3.6, 6, K(c1.lightened(0.12), fin), eye, 0.8)
	at(Vector3(-4.6, 1.8, 0.4), along(Vector3(-0.4, 1, 0.3)), func():   # one still shut
		for i in 5:
			var o := Vector3(sin(TAU * i / 5.0), 0, cos(TAU * i / 5.0))
			leaf(A(fin), o * 0.5 + UP * -0.4, o * 0.3 + UP, o, 2.9, 1.7, {"n": 5, "curl": -0.2}))


## Hanging bells and three berries nobody should eat.
func nightshade() -> void:
	var st := B()
	_stem([Vector3(1.4, -9.6, 0), Vector3(0.6, -2.0, 0.6), Vector3(-1.0, 5.6, 0.4), Vector3(-3.4, 8.4, 0.6)], st)
	_leaves(st, [[Vector3(0.6, -4.0, 0.4), Vector3(1, 0.5, 0.2)], [Vector3(0.9, -6.4, 0.3), Vector3(-1, 0.3, 0.3)], [Vector3(-0.6, 3.6, 0.4), Vector3(1, 0.7, 0.1)], [Vector3(-1.4, 6.4, 0.4), Vector3(0.7, 1, 0.1)]], 5.6, 3.0)
	for q: Array in [[Vector3(-3.6, 8.2, 0.8), Vector3(-5.2, 5.6, 1.4), 1.0], [Vector3(0.4, 1.0, 0.7), Vector3(-2.8, -0.4, 2.0), 0.9], [Vector3(-0.4, 3.6, 0.6), Vector3(3.6, 1.4, 2.0), 0.85]]:
		tb(st, [q[0], (q[0] + q[1]) * 0.5 + Vector3(0, 1.0, 0.4), q[1]], 0.18)
		at(q[1], turnm(PI - 0.25).scaled(Vector3.ONE * float(q[2])), func():
			surf(A("gloss"), 10, 30, func(u: float, v: float) -> Vector3:
				var a := v * TAU
				var r := kf([[0, 0.4], [0.2, 1.4], [0.6, 1.8], [0.85, 2.3], [1, 3.1]], u) * (1.0 + 0.16 * u * u * cos(a * 5.0))
				return Vector3(sin(a) * r, u * 5.0, cos(a) * r), func(u: float, _v: float) -> float: return 0.6 + 0.45 * u, {"wrap": true, "two": true})
			for i in 5:
				var o := Vector3(sin(TAU * i / 5.0), 0, cos(TAU * i / 5.0))
				tb(GL(), [UP * 2.0, o * 0.8 + UP * 5.6], 0.11, {"sides": 5}))
	for p: Vector3 in [Vector3(3.6, -2.0, 1.6), Vector3(4.6, -3.4, 1.2), Vector3(2.9, -3.8, 2.2)]:
		ball(K(Color("#2c1c3a"), "gloss"), p, 1.0, 14)


func desert_sage() -> void:
	for k in 5:
		var x := k - 2.0
		var foot := Vector3(x * 0.3, -9.4, 0)
		var top := Vector3(x * 3.0, 8.0 - absf(x) * 1.5, sin(k * 2.0))
		_stem([foot, Vector3(x * 1.2, -1.0, 0.4), top], K(Color("#8a7a5a"), "wood"), 0.28)
		for i in 11:
			var t := 0.3 + i * 0.065
			var p := foot.lerp(top, t) + Vector3(-x * 0.55 * sin(t * PI), 0, 0.3)
			for s: float in [-1.0, 1.0]:
				leaf(K(c1.lerp(c2, rng.randf() * 0.5)), p, Vector3(s, 0.75, rng.randf_range(-0.2, 0.7)), F, 2.9 - t, 1.0, {"n": 4, "curl": 0.1})
	for i in 4:
		ring(K(TWINE), Vector3(0, -6.0 + i * 0.4, 0.1), UP, 1.0, 0.24)


func highland_thistle() -> void:
	var st := B()
	_stem([Vector3(-1.0, -9.6, 0), Vector3(-0.6, -3.0, 0.4), Vector3(0.4, 1.4, 0.2)], st, 0.42)
	for i in 6:
		leaf(st, Vector3(-0.8 + i * 0.1, -8.0 + i * 1.5, 0.4), Vector3(1.0 if i % 2 else -1.0, 0.7, 0.3), Vector3(0, 0.2, 1), 5.6 - i * 0.4, 1.8,
			{"n": 9, "fold": 0.35, "w": [[0, 0.3], [0.2, 1.0], [0.32, 0.45], [0.48, 0.95], [0.6, 0.4], [0.75, 0.7], [1, 0.02]], "rib": K(Color("#c8d0a0"))})
	at(Vector3(0.6, 3.0, 0.3), along(Vector3(0.1, 1, 0.25)), func():
		blob(st, Vector3.ZERO, Vector3(2.8, 2.6, 2.8), 0.05)
		for r in 4:
			var y := -1.4 + r * 0.95
			var q := sqrt(maxf(0.2, 1.0 - pow(y / 2.7, 2.0))) * 2.8
			for i in 12:
				var o := Vector3.BACK.rotated(UP, TAU * (i + 0.5 * (r % 2)) / 12.0)
				spike(K(Color("#8a9a58")), o * q + UP * y, o + UP * 0.7, 1.5, 0.3, 5)
		for i in 70:
			var q := sqrt(i / 70.0)
			var o := Vector3.BACK.rotated(UP, i * 2.4) * q
			tb(A() if i % 3 else K(c1.lightened(0.25)), [o * 1.7 + UP * 2.0, o * 2.4 + UP * 4.4, o * 4.0 + UP * (6.6 - q * 1.2)], [[0, 0.2], [1, 0.07]], {"sides": 4, "steps": 2, "col": grey(rng.randf_range(0.75, 1.05))}))


func sunpetal() -> void:
	var st := B()
	_stem([Vector3(-1.4, -9.6, 0), Vector3(-0.2, -3.0, 0.8), Vector3(0.4, 2.6, 0)], st, 0.42)
	_leaves(st, [[Vector3(-0.8, -5.4, 0.4), Vector3(1, 0.5, 0.2)], [Vector3(-1.0, -7.2, 0.3), Vector3(-1, 0.4, 0.3)]], 5.6, 2.8)
	at(Vector3(0.4, 3.4, 0.4), along(Vector3(0.1, 0.3, 1)), func():
		for r in 2:
			for i in 15:
				var o := Vector3.BACK.rotated(UP, TAU * (i + 0.5 * r) / 15.0)
				leaf(K(c1.darkened(0.08 * r)), o * 1.8 + UP * -0.2 * r, o + UP * (0.16 - r * 0.1), UP, 4.6, 1.8, {"n": 5, "curl": 0.08, "fold": 0.25, "w": [[0, 0.5], [0.4, 1.0], [1, 0.05]]})
		blob(K(Color("#5a3418")), Vector3(0, 0.2, 0), Vector3(2.4, 0.9, 2.4), 0.02)
		for i in 60:
			var q := sqrt(i / 60.0) * 2.2
			var o := Vector3.BACK.rotated(UP, i * 2.4) * q
			stud(K(Color("#8a5420") if i % 2 else Color("#c08a2c")), o + UP * (1.1 - q * q * 0.13), o * 0.3 + UP, 0.2, 1.2, 5))


func s_mushroom() -> void:
	for q: Array in [[Vector3(-1.4, -8.0, 0), 1.0, 0.1], [Vector3(4.4, -8.0, 1.6), 0.56, -0.25], [Vector3(-5.6, -8.0, 1.8), 0.42, 0.35]]:
		at(q[0], turnm(0.05, 0, float(q[2]) * 0.5).scaled(Vector3.ONE * float(q[1])), func():
			limb(B(), [Vector3(0, 0, 0), Vector3(0.6, 4.6, 0.2), Vector3(-0.2, 9.4, 0)], [[0, 2.0], [0.25, 1.35], [0.8, 1.15], [1, 1.5]], {"lump": 0.05, "tone0": 0.7})
			ring(B(), Vector3(-0.05, 7.0, 0), UP, 1.4, 0.35)
			surf(A("gloss"), 14, 30, func(u: float, v: float) -> Vector3:
				var a := v * TAU
				var r := 6.6 * sin(minf(u * 1.12, 1.0) * PI * 0.5) * (1.0 - maxf(0.0, u - 0.89) * 0.6) * (1.0 + 0.03 * sin(a * 7.0) * u)
				return Vector3(sin(a) * r, 14.0 - 5.6 * pow(u, 2.2), cos(a) * r),
				func(u: float, _v: float) -> float: return 1.0 - 0.35 * u, {"wrap": true})
			surf(K(c2.lerp(g, 0.25) if lit else c2), 3, 60, func(u: float, v: float) -> Vector3:   # gills
				var a := v * TAU
				var r := lerpf(6.1, 1.2, u)
				return Vector3(sin(a) * r, 8.4 + u + 0.25 * cos(a * 30.0), cos(a) * r),
				func(_u: float, v: float) -> float: return 0.7 + 0.3 * cos(v * TAU * 30.0), {"wrap": true, "two": true})
			for i in 13:
				var u := 0.2 + 0.06 * i
				var r := 6.6 * sin(minf(u * 1.12, 1.0) * PI * 0.5)
				ball(GL(), Vector3(sin(i * 2.4) * r, 14.05 - 5.6 * pow(u, 2.2), cos(i * 2.4) * r), rng.randf_range(0.3, 0.62), 8, Vector3(1.2, 0.5, 1.2), HI))
	moss(K(Color("#55703a"), "fur"), [Vector3(-3.4, -8.2, 2.0), Vector3(1.6, -8.2, 2.4), Vector3(3.0, -8.4, 0.2), Vector3(-1.0, -8.4, 2.8)], 1.3)


func s_moss() -> void:
	rock(K(STONE), Vector3(0, -2.8, 0), Vector3(7.4, 3.6, 5.2), 17, 0.12, 8, 11)
	var spots: Array[Vector3] = []
	for i in 34:
		var q := sqrt(i / 34.0)
		spots.append(Vector3(cos(i * 2.4) * q * 6.6, 1.6 - q * q * 2.4 + rng.randf() * 0.4, sin(i * 2.4) * q * 4.6))
	moss(A("fur"), spots, 1.35)
	for i in 12:
		var p := spots[i * 2]
		tb(K(c1.lightened(0.15)), [p, p + Vector3(0.2, 1.6, 0.1), p + Vector3(0.6, 2.8, 0.2)], 0.09, {"sides": 5})
		ball(GL() if lit else K(Color("#b88a4a")), p + Vector3(0.6, 3.0, 0.2), 0.34, 8, Vector3(1, 1.4, 1), HI)


func s_root() -> void:
	limb(A("wood"), [Vector3(-0.6, 7.0, 0), Vector3(0.6, 2.6, 0.4), Vector3(-1.0, -3.0, 0.2), Vector3(1.6, -9.0, 0)], [[0, 1.6], [0.25, 2.7], [0.6, 1.5], [1, 0.05]], {"lump": 0.16, "rings": 12, "rings_to": 0.9, "depth": 0.07, "steps": 8})
	for q: Array in [[Vector3(0.4, 1.0, 0.8), Vector3(4.4, -2.4, 1.4), Vector3(5.6, -7.6, 0.8), 1.1], [Vector3(-0.8, -1.6, 0.6), Vector3(-4.6, -4.2, 1.0), Vector3(-5.6, -8.2, 0), 0.9], [Vector3(0.4, 3.4, 0.4), Vector3(-4.0, 1.8, 1.2), Vector3(-6.6, -1.4, 0.6), 0.8]]:
		limb(A("wood"), [q[0], q[1], q[2]], [[0, q[3]], [0.5, q[3] * 0.55], [1, 0.04]], {"lump": 0.14, "sides": 9})
	for i in 14:
		var p := Vector3(rng.randf_range(-2, 2.4), rng.randf_range(-6, 3), 1.6)
		tb(K(c1.lightened(0.2)), [p, p + Vector3(rng.randf_range(-1.6, 1.6), -0.8, 0.6), p + Vector3(rng.randf_range(-2.4, 2.4), -2.4, 0.2)], [[0, 0.1], [1, 0.02]], {"sides": 4})
	for i in 6:
		var o := Vector3.BACK.rotated(UP, TAU * i / 6.0) * 0.6
		leaf(B(), o + Vector3(-0.6, 7.0, 0), o + UP, o + Vector3(0, 0.2, 0.4), 5.0, 2.0, {"n": 6, "curl": -0.3})


## Splitting down its side, already sprouting.
func s_seed() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.2, 0.2), func():
		surf(A("gloss"), 22, 40, func(u: float, v: float) -> Vector3:
			var a := v * TAU
			var r := kf([[0, 0.05], [0.12, 3.6], [0.42, 6.0], [0.75, 4.0], [1, 0.1]], u) * (1.0 + 0.05 * absf(cos(a * 5.0)) * sin(u * PI))
			return Vector3(sin(a) * r, lerpf(-8.2, 5.4, u), cos(a) * r * 0.92),
			func(u: float, v: float) -> float: return 0.6 + 0.35 * absf(cos(v * TAU * 5.0)) + 0.1 * u, {"wrap": true})
		tb(GL(), [Vector3(-0.8, -5.4, 4.2), Vector3(0.5, -2.4, 5.65), Vector3(-0.4, 0.6, 5.1), Vector3(0.4, 3.8, 2.9)], [[0, 0.04], [0.5, 0.45], [1, 0.06]], {"sides": 6})
		_stem([Vector3(0, 5.2, 0.6), Vector3(0.4, 7.4, 0.8), Vector3(-0.2, 9.4, 0.4)], B(), 0.34)
		_leaves(K(c2.lightened(0.2)), [[Vector3(0, 9.0, 0.4), Vector3(1, 0.6, 0.2)], [Vector3(0, 9.0, 0.4), Vector3(-1, 0.75, 0.2)]], 4.4, 2.4))


func s_log() -> void:
	at(Vector3.ZERO, turnm(0.25, 0.62, 0.22), func():
		var furrow := func(u: float, v: float) -> float: return absf(sin(v * TAU * 6.0 + 3.0 * ns(Vector3(u * 2.0, sin(v * TAU), 1))))
		at(Vector3.ZERO, turnm(0, 0, PI * 0.5), func():
			var bark := func(u: float, v: float) -> Vector3:
				var a := v * TAU
				var r := 4.3 + 0.55 * float(furrow.call(u, v)) + 0.5 * ns(Vector3(sin(a), u * 3.0, cos(a)))
				return Vector3(sin(a) * r, lerpf(-8.4, 8.4, u) + 0.3 * sin(a * 3.0), cos(a) * r)
			surf(A(), 26, 48, bark,
				func(u: float, v: float) -> float: return 0.4 + 0.6 * float(furrow.call(u, v)), {"wrap": true})
			for s: float in [-1.0, 1.0]:
				surf(K(Color("#b88a56")), 24, 48, func(u: float, v: float) -> Vector3:
					var edge: Vector3 = bark.call(0.5 + 0.5 * s, v)      # the sawn end reaches the bark all round
					return Vector3(edge.x * u, lerpf(s * 8.3, edge.y, u * u), edge.z * u),
					func(u: float, _v: float) -> float: return 0.82 + 0.16 * sin(u * 40.0) - 0.3 * smoothstep(0.88, 1.0, u), {"wrap": true, "two": true}))
		limb(A(), [Vector3(-2.4, 3.6, 1.0), Vector3(-3.4, 6.4, 1.6), Vector3(-4.6, 8.0, 1.8)], [[0, 1.2], [0.6, 0.8], [1, 0.65]], {"lump": 0.1})
		var spots := []
		for i in 9:
			spots.append(Vector3(rng.randf_range(-6.5, 6.5), 4.4, rng.randf_range(-1.5, 2.4)))
		moss(B("fur"), spots, 1.0)
		if lit:
			tb(GL(), [Vector3(-5.0, 0.6, 4.95), Vector3(0, -0.4, 5.1), Vector3(5.4, 0.5, 4.95)], [[0, 0.03], [0.5, 0.26], [1, 0.03]], {"sides": 5}))


## Peeled bark in rolls, tied up.
func elderbark() -> void:
	at(Vector3.ZERO, turnm(0.2, 0.5, 0.35), func():
		for q: Array in [[Vector3(0, -2.4, 1.0), 0.0], [Vector3(0.6, 1.4, 1.6), 2.0], [Vector3(-0.6, 0.4, -2.2), 4.0]]:
			at(q[0], turnm(0, 0, PI * 0.5) * turnm(0, q[1], 0), func():
				surf(A(), 20, 60, func(u: float, v: float) -> Vector3:
					var a := v * TAU * 1.35
					var r := 1.2 + v * 1.7 + 0.22 * absf(sin(v * 26.0))
					return Vector3(sin(a) * r, lerpf(-8.6, 8.6, u) + 0.4 * sin(v * 12.0), cos(a) * r),
					func(u: float, v: float) -> float: return 0.45 + 0.55 * absf(sin(v * 26.0 + 2.0 * ns(Vector3(u * 3.0, v * 3.0, 0)))), {"two": true, "front": false}))
		for x: float in [-3.6, -3.0, 3.8, 4.4]:
			ring(K(TWINE), Vector3(x, 0, 0), Vector3(1, 0.05 * x, 0), 4.7, 0.32, 7, 26)
		moss(B("fur"), [Vector3(1.0, 4.4, 2.0), Vector3(-1.6, 4.2, 1.8), Vector3(5.8, 3.6, 2.6)], 0.9))


func thornkin_twig() -> void:
	var main := [Vector3(-7.4, -6.6, 0), Vector3(-2.6, -2.4, 0.6), Vector3(1.6, 3.6, 0.2), Vector3(7.0, 7.6, 0)]
	limb(A("wood"), main, [[0, 1.0], [0.5, 0.7], [1, 0.1]], {"lump": 0.18})
	for q: Array in [[Vector3(-2.6, -2.4, 0.6), Vector3(-4.8, 1.6, 0.8), Vector3(-4.4, 5.4, 0.4)], [Vector3(1.2, 3.0, 0.2), Vector3(4.4, 1.6, 0.8), Vector3(7.6, 2.4, 0.4)], [Vector3(-0.4, 0.8, 0.4), Vector3(-0.6, 4.6, 0.8), Vector3(0.8, 8.0, 0.2)]]:
		limb(A("wood"), q, [[0, 0.5], [1, 0.05]], {"lump": 0.15, "sides": 8})
		for i in 3:
			leaf(B(), (q[1] as Vector3).lerp(q[2], i * 0.5), Vector3(rng.randf_range(-1, 1), 0.8, 0.5), F, 2.6, 1.5, {"n": 5})
	var path := line(main, 6)
	for i in 12:
		spike(K(Color("#c0a878")), path[i + 3], Vector3(sin(i * 2.0), cos(i * 2.6), 0.5), 1.5, 0.22, 5)
