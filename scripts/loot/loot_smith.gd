extends "res://scripts/loot/loot_natural.gd"
## The loot smithy: the shape of everything a bag can hold. LootModels asks for
## a shape by its LootCatalog name; an item with a method named after its id
## has a design of its own, which wins over the shared one.
##
##   loot_kit.gd        the tools              loot_natural.gd  stones, plants, flasks
##   loot_creatures.gd  off a beast            this file        what hands made


func make(shape_name: String) -> void:
	if id != "" and has_method(id):
		call(id)
	elif has_method("s_" + shape_name):
		call("s_" + shape_name)
	else:
		s_pouch()


# --- metalwork -------------------------------------------------------------------

func s_goblet() -> void:
	_cup(false)


func gilded_chalice() -> void:
	_cup(true)


func _cup(jewelled: bool) -> void:
	var m := A("metal")
	turn(m, 0.0, [[4.2, -9.0], [4.4, -8.6], [3.8, -8.1], [1.6, -7.2], [0.9, -6.0], [0.85, -4.6], [1.7, -4.1], [1.9, -3.4], [1.6, -2.8], [0.95, -2.3], [1.2, -1.4], [3.6, -0.2], [5.0, 2.0], [5.4, 4.8], [5.3, 8.2], [5.6, 8.6], [5.3, 8.8]], 32)
	turn(K(c1.darkened(0.45), "metal"), 0.0, [[5.3, 8.75], [4.9, 8.2], [4.8, 5.8], [0.0, 5.6]], 32)
	ring(m, Vector3(0, 6.9, 0), UP, 5.42, 0.22, 7, 36)
	ring(m, Vector3(0, 3.2, 0), UP, 5.28, 0.22, 7, 36)
	for i in 8:
		var o := Vector3.BACK.rotated(UP, TAU * i / 8.0)
		if jewelled:
			set_stone(B("gem"), m, o * 5.4 + UP * 5.05, o, 0.95)
		leaf(m, o * 3.0 + UP * -0.4, o * 0.7 + UP, o, 3.7, 1.9, {"n": 6, "curl": -0.1, "fold": -0.2})


func s_hilt() -> void:
	at(Vector3.ZERO, turnm(0, 0.3, -0.62), func():
		var m := A("metal")
		cross(m, 2.6, 6.4, 0.95, 0.9, "curl")
		grip("wire", -5.6, 1.2, 1.35, K(Color("#4a2e24")), m)
		collar(m, 1.2, 1.5, 0.9)
		collar(m, -5.6, 1.4, 0.8)
		ball(m, Vector3(0, -7.4, 0), 1.9, 18)
		set_stone(B("gem"), m, Vector3(0, -7.4, 1.7), F, 1.0)
		set_stone(B("gem"), m, Vector3(0, 2.6, 1.7), F, 1.35)
		plate(K(Color("#8b909c"), "metal"), shape([Vector3(-1.5, 3.8, 1), Vector3(-1.4, 7.6, 1), Vector3(-0.5, 6.8, 1), Vector3(0.1, 8.6, 1), Vector3(0.7, 7.2, 1), Vector3(1.4, 9.0, 1), Vector3(1.5, 3.8, 1)]), 0.45, {"bev": 0.6, "e": 0.06}))


func s_bell() -> void:
	at(Vector3.ZERO, turnm(0.1, 0, 0.14), func():
		var m := A("metal")
		turn(m, 0.0, [[6.3, -7.8], [6.8, -7.4], [6.3, -6.2], [5.2, -4.0], [4.5, -0.8], [4.2, 2.4], [3.4, 4.6], [1.8, 5.6], [0.0, 5.8]], 34)
		for q: Array in [[6.35, -6.3], [4.65, -1.4], [4.3, 1.4]]:
			ring(m, Vector3(0, q[1], 0), UP, q[0], 0.24, 7, 36)
		turn(K(VOID), 0.0, [[6.2, -7.75], [0.0, -7.2]], 30)
		ball(K(IRON, "metal"), Vector3(0.6, -8.2, 1.0), 1.3, 14)
		tb(m, [Vector3(-1.4, 5.2, 0), Vector3(-1.2, 7.8, 0), Vector3(1.2, 7.8, 0), Vector3(1.4, 5.2, 0)], 0.5, {"sides": 9})
		tb(B(), [Vector3(0.2, 7.4, -0.8), Vector3(-0.4, 8.2, 0.5), Vector3(1.6, 5.4, 2.8), Vector3(2.8, 1.6, 4.2)], 0.42, {"sq": Vector2(1.5, 0.5)})
		for i in 5:
			var o := Vector3.BACK.rotated(UP, -0.8 + i * 0.4)
			leaf(m, o * 4.7 + UP * -0.9, o * 0.1 + UP, o, 2.0, 1.0, {"n": 4}))


func s_key() -> void:
	at(Vector3.ZERO, turnm(0, 0.3, -0.7), func():
		var m := A("metal")
		haft(m, -8.4, 3.4, 0.75)
		collar(m, 3.0, 1.0, 1.0, Vector2.ONE)
		collar(m, 1.4, 0.9, 0.8, Vector2.ONE)
		for i in 3:
			var a := PI * 0.5 + (i - 1) * 1.45
			ring(m, Vector3(cos(a) * 2.6, 6.4 + sin(a) * 2.4, 0), F, 1.9, 0.5, 8, 24)
		if lit:
			cut(GL(), Vector3(0, 6.4, 0.3), F, 1.0, 6)
		for q: Array in [[-8.0, 3.0], [-6.2, 2.0], [-5.0, 2.8]]:
			var w: float = q[1]
			box(m, Vector3(w * 0.5 + 0.4, q[0], 0), Vector3(w, 0.9, 0.8), 0.12))


func s_brand() -> void:
	at(Vector3.ZERO, turnm(0, 0.3, -0.55), func():
		var m := K(IRON, "metal")
		haft(m, -6.0, 5.4, 0.62, {"wob": 0.08})
		coil(m, -1.6, 1.6, 0.7, 5.0, 0.24)
		grip("cord", -11.0, -6.0, 1.0, K(LEATHER), K(TWINE))
		ring(m, Vector3(0, -11.6, 0), F, 0.9, 0.28)
		ring(GL(), Vector3(0, 9.0, 0), F, 3.5, 0.62, 9, 36)
		at(Vector3(0, 9.0, 0), Basis(), func():
			tb(GL(), [Vector3(-3.2, -0.6, 0), Vector3(3.2, -0.6, 0)], 0.5)
			tb(GL(), [Vector3(-2.2, -0.6, 0), Vector3(0, 2.6, 0)], 0.45)
			tb(GL(), [Vector3(0, 2.6, 0), Vector3(2.2, -0.6, 0)], 0.45)
			tb(GL(), [Vector3(0, -0.6, 0), Vector3(0, -3.2, 0)], 0.5)))


func s_torc() -> void:
	at(Vector3.ZERO, turnm(0.55, 0.3, 0), func():
		for k in 3:
			var pts := []
			for i in 41:
				var a := -PI * 0.5 + 0.3 + (TAU - 0.6) * i / 40.0
				var w := a * 14.0 + k * TAU / 3.0
				pts.append(Vector3(cos(a), sin(a), 0) * (7.0 + 0.55 * cos(w)) + F * 0.55 * sin(w))
			tb(A("metal"), pts, 0.62, {"sides": 7, "steps": 3, "col": grey(0.72 + 0.1 * k)})
		for s: float in [-1.0, 1.0]:   # ram's-head ends
			at(Vector3(s * 2.0, -6.7, 0), Basis(), func():
				ball(A("metal"), Vector3.ZERO, 1.5, 16)
				ring(B("metal"), Vector3(s * 0.9, 0.05, 0), Vector3(1, 0.1 * s, 0), 1.25, 0.3, 7, 20)
				limb(A("metal"), [Vector3(0, 1.0, 0.6), Vector3(s * 1.4, 1.5, 1.4), Vector3(s * 0.9, -0.3, 2.0), Vector3(-s * 0.2, 0.2, 1.9)], [[0, 0.5], [1, 0.1]], {"rings": 7, "depth": 0.15, "steps": 5, "sides": 8})))


func s_disc() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.36, 0), func():
		var m := A("metal")
		at(Vector3.ZERO, turnm(PI * 0.5), func():
			turn(m, 0.0, [[8.2, -0.9], [9.0, -0.4], [9.0, 0.4], [8.3, 0.9], [7.6, 0.6], [6.4, 0.6], [6.1, 1.0], [5.6, 1.0], [5.3, 0.6], [3.4, 0.6], [3.1, 1.2], [2.6, 1.3]], 48)
			turn(GL(), 0.0, [[2.6, 1.1], [2.0, 1.7], [0.0, 1.9]], 28))
		for i in 24:   # rays, then a ring of tally marks
			var d := Vector3(cos(TAU * i / 24.0), sin(TAU * i / 24.0), 0)
			if i % 2 == 0:
				leaf(m, d * 3.3 + F * 0.8, d, F, 2.2, 1.1, {"n": 3, "fold": -0.4, "w": [[0, 1.0], [1, 0.05]]})
			ink(B(), [d * 6.6 + F * 0.68, d * 7.5 + F * 0.68], 0.36 if i % 3 else 0.7)
		for i in 8:
			var d := Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0)
			ink(GL(), [d * 3.4 + F * 1.2, d * 5.2 + F * 0.8], 0.18))


func s_scarab() -> void:
	at(Vector3.ZERO, turnm(0.95) * turnm(0, 0.4, 0), func():
		var m := A("metal")
		both_x(func():   # wing cases, split down the back
			surf(B("gem"), 14, 14, func(u: float, v: float) -> Vector3:
				var z := lerpf(-2.2, 8.0, u)
				var w := 5.0 * sqrt(maxf(0.0, 1.0 - pow((z - 1.6) / 6.5, 2.0)))
				var a := v * PI * 0.5
				return Vector3(0.14 + sin(a) * w, 0.6 + cos(a) * 3.4 * sqrt(maxf(0.0, 1.0 - pow((z - 1.0) / 7.2, 2.0))) + 0.08 * sin(v * 34.0), z),
				func(_u: float, v: float) -> float: return 0.8 + 0.18 * sin(v * 34.0), {"front": false, "two": true})
			tb(m, [Vector3(0.25, 3.6, -2.2), Vector3(0.25, 4.05, 2.0), Vector3(0.2, 1.0, 7.9)], 0.24)
			for i in 3:
				var z := -2.6 + i * 3.0
				limb(m, [Vector3(4.0, 0.2, z), Vector3(7.0, 1.2, z - 1.4 + i * 1.2), Vector3(8.2, -1.2, z - 2.4 + i * 2.2)], [[0, 0.6], [0.5, 0.42], [1, 0.12]], {"sides": 8, "tone0": 0.85})
			limb(m, [Vector3(1.0, 0.6, -6.8), Vector3(2.4, 1.0, -8.6), Vector3(1.6, 0.8, -10.0)], [[0, 0.4], [1, 0.08]], {"sides": 7, "tone0": 0.85}))
		blob(m, Vector3(0, 0.6, -3.6), Vector3(4.6, 2.9, 2.3), 0.0)
		blob(m, Vector3(0, 0.4, -6.0), Vector3(2.7, 1.8, 1.8), 0.0)
		blob(m, Vector3(0, -0.6, 1.4), Vector3(4.9, 1.4, 6.4), 0.0, 1.0, 0.7)
		set_stone(K(Color("#c0481c"), "gem"), m, Vector3(0, 3.4, -3.7), Vector3(0, 1, -0.1), 1.2))


func s_mask() -> void:
	at(Vector3.ZERO, turnm(0, 0.36, 0), func():
		surf(A("metal"), 34, 38, func(u: float, v: float) -> Vector3:
			var y := lerpf(9.0, -9.4, u)
			var a := lerpf(-1.35, 1.35, v)
			var x := sin(a) * 6.6 * kf([[0, 0.35], [0.12, 0.8], [0.4, 1.0], [0.7, 0.8], [0.9, 0.42], [1, 0.12]], u)
			var ax := absf(x)
			var z := cos(a) * 4.4 * (0.72 + 0.28 * sin(minf(u * 1.1, 1.0) * PI))
			z += 0.9 * exp(-pow((y - 3.6) / 0.9, 2.0) - pow((ax - 2.4) / 1.9, 2.0))     # brows
			z -= 1.5 * exp(-pow((y - 1.6) / 1.0, 2.0) - pow((ax - 2.5) / 1.3, 2.0))     # sockets
			z += 2.1 * exp(-pow(x / 0.95, 2.0)) * smoothstep(-2.6, -1.4, y) * smoothstep(3.4, 0.0, y)   # nose
			z += 0.5 * exp(-pow((y + 0.9) / 1.3, 2.0) - pow((ax - 3.4) / 1.3, 2.0))     # cheeks
			return Vector3(x, y, z),
			func(u: float, v: float) -> float: return 0.85 + 0.3 * ns(Vector3(u * 5.0, v * 5.0, 1)), {"two": true})
		both_x(func():
			limb(K(VOID), [Vector3(1.0, 1.4, 3.35), Vector3(2.5, 1.8, 3.35), Vector3(4.0, 1.5, 2.55)], [[0, 0.08], [0.5, 0.75], [1, 0.08]], {"sides": 10})
			limb(GL() if lit else B("gloss"), [Vector3(1.6, 0.2, 3.8), Vector3(1.9, -2.2, 3.8), Vector3(2.3, -5.4, 2.8)], [[0, 0.3], [0.5, 0.16], [1, 0.03]], {"sides": 7}))
		limb(K(VOID), [Vector3(-2.0, -4.4, 3.4), Vector3(0, -4.9, 4.1), Vector3(2.0, -4.4, 3.4)], [[0, 0.08], [0.5, 0.6], [1, 0.08]], {"sides": 10})
		for i in 7:
			var a := (i - 3) * 0.3
			spike(B("metal"), Vector3(sin(a) * 4.6, 7.0 + cos(a) * 1.2, 2.0), Vector3(sin(a) * 1.2, 1, 0.1), 3.4 - absf(i - 3.0) * 0.5, 0.6, 6))


## Squat, drowned, its hands over its belly.
func s_idol() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.35, 0), func():
		var k := A("gloss")
		turn(K(c1.darkened(0.3)), 0.0, [[5.2, -9.4], [5.6, -9.0], [5.2, -8.0], [4.6, -7.6]], 10, Vector2(1.1, 0.9), true)
		blob(k, Vector3(0, -4.0, 0), Vector3(4.6, 4.6, 3.8), 0.03, 1.4, 0.85, 18, 26)
		loft(k, [[-1.4, 0, 0.2, 3.2, 2.8], [0.6, 0, 0.5, 3.9, 3.1], [3.2, 0, 0.5, 4.3, 3.2], [6.0, 0, 0.2, 3.8, 3.0], [7.8, 0, -0.2, 2.6, 2.2], [8.6, 0, -0.4, 0.4, 0.4]], 18, 2.8)
		tb(k, [Vector3(-3.4, 4.9, 2.9), Vector3(0, 4.3, 4.0), Vector3(3.4, 4.9, 2.9)], 0.75)
		both_x(func():
			ball(GL() if lit else B("gem"), Vector3(1.75, 3.4, 3.3), 0.95, 14, Vector3(1.15, 0.8, 0.7), HI)
			for i in 4:   # a beard of tentacles
				limb(k, [Vector3(0.4 + i * 0.75, 1.6, 3.3), Vector3(0.6 + i * 0.95, -1.4, 4.4 - i * 0.2), Vector3(0.9 + i * 1.05 + 0.6 * sin(i * 2.0), -4.0 - 0.5 * (i % 2), 4.2 - i * 0.35)], [[0, 0.62], [0.7, 0.4], [1, 0.12]], {"rings": 8, "depth": 0.16, "sides": 8})
			limb(k, [Vector3(4.0, -0.8, 0.4), Vector3(5.8, -3.8, 1.8), Vector3(2.6, -6.0, 3.8)], [[0, 1.4], [0.6, 1.0], [1, 0.9]])
			blob(k, Vector3(3.2, -7.2, 2.6), Vector3(2.4, 1.3, 2.6), 0.05)
			leaf(k, Vector3(3.8, 4.8, 0), Vector3(1, 0.5, -0.2), Vector3(0, 0.2, 1), 4.0, 3.2, {"n": 6, "th": 0.2, "w": [[0, 0.6], [0.5, 1.0], [1, 0.2]]}))
		for i in 7:
			var a := -0.9 + i * 0.3
			ball(K(Color("#8fd0c0"), "gem"), Vector3(sin(a) * 4.6, -2.4 - 0.9 * (i % 3), cos(a) * 3.9), 0.34, 8, Vector3(1, 1.5, 1), HI))


## A saint with a frozen beard.
func s_plaque() -> void:
	at(Vector3.ZERO, turnm(0, 0.35, 0), func():
		var m := A("metal")
		plate(m, shape([Vector3(-5.8, -8.6, 1), Vector3(5.8, -8.6, 1), Vector3(5.8, 4.0, 1), Vector2(4.0, 7.8), Vector2(0, 9.4), Vector2(-4.0, 7.8), Vector3(-5.8, 4.0, 1)], 6), 0.9, {"bev": 0.6})
		plate(B("gloss"), shape([Vector3(-4.6, -7.4, 1), Vector3(4.6, -7.4, 1), Vector3(4.6, 3.6, 1), Vector2(3.2, 6.8), Vector2(0, 8.1), Vector2(-3.2, 6.8), Vector3(-4.6, 3.6, 1)], 6), 0.98)
		at(F * 0.9, Basis().scaled(Vector3(1, 1, 0.55)), func():
			ring(K(GOLD, "metal"), Vector3(0, 3.8, 0.2), F, 3.2, 0.36, 8, 34)
			blob(m, Vector3(0, 3.6, 0.5), Vector3(1.7, 2.2, 1.6), 0.02)
			blob(m, Vector3(0, -3.6, 0.2), Vector3(3.6, 3.8, 1.6), 0.03)
			for i in 9:
				var x := (i - 4) * 0.36
				spike(K(Color("#cfe0ee"), "gloss"), Vector3(x, 2.6, 1.7), Vector3(x * 0.1, -1, 0.15), 4.6 - absf(i - 4.0) * 0.6, 0.34, 6)
			for s: float in [-1.0, 1.0]:
				stud(K(INK), Vector3(s * 0.65, 4.0, 2.0), F, 0.22, 0.3)
				limb(m, [Vector3(s * 2.8, -1.4, 0.8), Vector3(s * 2.6, -4.0, 1.8), Vector3(s * 0.3, -2.6, 2.4)], [[0, 0.9], [1, 0.55]], {"sides": 9}))
		for q: Vector2 in [Vector2(-5.0, -7.8), Vector2(5.0, -7.8), Vector2(-5.0, 3.6), Vector2(5.0, 3.6)]:
			stud(m, Vector3(q.x, q.y, 1.0), F, 0.5))


# --- writing -----------------------------------------------------------------------

## A carved slab, broken at a corner.
func s_tablet() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.42, 0.05), func():
		plate(A(), shape([Vector3(-6.0, -8.8, 1), Vector3(5.8, -9.0, 1), Vector3(6.2, -1.0, 1), Vector3(5.6, 4.2, 1), Vector3(3.4, 5.0, 1), Vector3(2.0, 7.4, 1), Vector2(-1.4, 9.0), Vector2(-5.0, 7.6), Vector3(-6.2, 4.6, 1)], 5), 1.4, {"bev": 0.7, "e": 0.9})
		var signs := [[[-0.5, 0.8, -0.5, -0.8], [-0.5, 0.8, 0.5, 0.2], [0.5, 0.2, -0.5, -0.2]], [[0, 0.8, 0, -0.8], [-0.6, 0.3, 0.6, 0.3]], [[-0.6, -0.8, 0, 0.8], [0, 0.8, 0.6, -0.8], [-0.3, -0.1, 0.3, -0.1]],
			[[-0.5, 0.8, 0.5, 0.0], [0.5, 0.0, -0.5, -0.8]], [[0, 0.8, 0, -0.8], [0, 0.4, 0.6, 0.8], [0, 0, 0.6, 0.4]], [[-0.5, 0.8, 0.5, -0.8], [0.5, 0.8, -0.5, -0.8]]]
		for r in 5:
			for c in 5:
				var p := Vector3(-4.2 + c * 2.1, 5.0 - r * 2.9, 1.45)
				if p.x > 2.2 and p.y > 3.0:
					continue
				for s: Array in signs[(r * 5 + c * 2 + rng.randi() % 3) % 6]:
					ink(GL() if lit else B(), [p + Vector3(s[0], s[1], 0) * 1.05, p + Vector3(s[2], s[3], 0) * 1.05], 0.34)
		ink(K(c1.darkened(0.55)), [Vector3(5.6, -4.0, 1.45), Vector3(3.8, -4.9, 1.45), Vector3(3.2, -6.6, 1.45)], 0.3)
		moss(K(Color("#5a6e3a"), "fur"), [Vector3(-5.2, -8.4, 1.2), Vector3(-3.8, -8.8, 1.4), Vector3(-5.8, -6.8, 1.0)], 0.8))


func s_book() -> void:
	at(Vector3.ZERO, turnm(-0.12, 0.5, 0.12), func():
		var hide := A()
		var m := B("metal")
		for z: float in [-1.9, 1.9]:
			at(F * z, Basis(), func():
				plate(hide, shape([Vector3(-6.0, -8.0, 1), Vector3(5.6, -8.2, 1), Vector2(6.3, -7.6), Vector2(6.3, 7.6), Vector3(5.6, 8.2, 1), Vector3(-6.0, 8.0, 1)], 4), 0.42, {"bev": 0.35}))
		for i in 13:   # the pages, a few out of line
			box(K(PAPER.darkened(0.12 * float(i % 2)).lerp(Color("#b89a68"), rng.randf() * 0.2)), Vector3(0.1 + rng.randf() * 0.2, 0, -1.45 + i * 0.24), Vector3(11.6, 15.4, 0.2), 0.0)
		surf(hide, 30, 14, func(u: float, v: float) -> Vector3:   # spine, with raised bands
			var a := lerpf(-PI * 0.5, PI * 0.5, v)
			var band := 0.35 if absf(fposmod(u * 5.0, 1.0) - 0.5) < 0.13 else 0.0
			return Vector3(-5.8 - cos(a) * (1.1 + band), lerpf(-8.0, 8.0, u), sin(a) * (2.3 + band * 0.4)), 0.85, {"front": false, "two": true})
		at(F * 2.35, Basis(), func():
			for s: float in [1.0, -1.0]:
				plate(m, shape([Vector3(6.4, 8.3 * s, 1), Vector3(6.4, 5.0 * s, 1), Vector2(4.4, 6.0 * s), Vector3(3.0, 8.3 * s, 1)], 5), 0.2, {"bev": 0.2})
				stud(m, Vector3(5.6, 7.4 * s, 0.2), F, 0.4)
			ring(m, Vector3(0.6, 0.8, 0.1), F, 3.0, 0.26, 7, 34)
			for i in 8:
				leaf(m, Vector3(0.6, 0.8, 0.15), Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0.05), F, 2.7, 0.9, {"n": 4, "fold": -0.2}))
		tb(K(LEATHER), [Vector3(6.2, 0.6, 2.4), Vector3(7.2, 0.6, 0), Vector3(6.2, 0.6, -2.4)], 0.6)
		box(m, Vector3(5.6, 0.6, 2.5), Vector3(2.0, 1.8, 0.5), 0.12)
		ribbon(K(Color("#8a1f2a")), [Vector3(2.0, -7.6, 0.4), Vector3(2.2, -9.0, 0.8), Vector3(1.6, -10.4, 1.2)], 0.9))


## Lying open, half filled in.
func caravan_ledger() -> void:
	at(Vector3(0, 0.6, 0), turnm(0.85, 0.2, 0.05), func():
		var bow := func(v: float) -> float: return lerpf(1.7 * sin(minf(v * 1.6, 1.0) * PI * 0.75) + 0.3, 0.3, v)
		for s: float in [-1.0, 1.0]:
			for k in 4:
				surf(K(PAPER.darkened(0.04 * k)), 4, 14, func(u: float, v: float) -> Vector3:
					return Vector3(s * v * (8.6 + k * 0.12), float(bow.call(v)) - k * 0.28 * v - k * 0.1, lerpf(-6.4, 6.4, u)),
					func(_u: float, v: float) -> float: return 0.62 + 0.4 * smoothstep(0.0, 0.2, v), {"two": true, "front": false})
			at(Vector3(s * 4.4, -1.1, 0), turnm(-PI * 0.5), func(): plate(A(), shape([Vector3(-4.6, -6.9, 1), Vector3(4.6, -6.9, 1), Vector3(4.6, 6.9, 1), Vector3(-4.6, 6.9, 1)]), 0.35, {"bev": 0.3}))
			for r in (8 if s < 0 else 5):
				var pts := []
				for i in 5:
					var v := 0.24 + i * 0.15 * (1.0 if r % 3 else 0.8)
					pts.append(Vector3(s * v * 8.6, float(bow.call(v)) + 0.06, -5.0 + r * 1.3 + 0.1 * sin(i * 5.0)))
				tb(K(INK), pts, 0.13, {"sides": 4, "steps": 2})
		_feather_at(K(Color("#e0d8c8"), "fur"), K(Color("#c8b890")), Vector3(1.0, 1.6, 3.0), Vector3(0.6, 0.9, -0.6), 10.0, 2.6))


## A sheet of parchment, curled at its ends, lying toward the viewer.
func _parchment(key: String, w: float, h: float) -> void:
	surf(key, 26, 16, func(u: float, v: float) -> Vector3:
		var y := lerpf(h * 0.38, -h * 0.38, clampf((u - 0.12) / 0.76, 0.0, 1.0))
		var x := lerpf(-w * 0.5, w * 0.5, v)
		var z := _paper_z(x, y)
		if v < 0.01 or v > 0.99:
			x += 0.35 * ns(Vector3(x * 0.8, y * 0.8, 4))
		var curl := maxf(0.12 - u, u - 0.88) / 0.12 * 4.4
		if curl > 0.0:
			y += (1.0 if u < 0.5 else -1.0) * sin(curl)
			z += 1.0 - cos(curl)
		return Vector3(x, y, z),
		func(u: float, v: float) -> float:
			return (0.72 + 0.26 * minf(minf(v, 1.0 - v) * 5.0, 1.0)) * (1.0 + 0.3 * ns(Vector3(u * 4.0, v * 4.0, 7))), {"two": true})


func _paper_z(x: float, y: float) -> float:
	return 0.35 * ns(Vector3(x, y, 0) * 0.2)


## A pen line on the parchment.
func _pen(pts: Array, w: float, key: String) -> void:
	var q := []
	for p: Vector2 in pts:
		q.append(Vector3(p.x, p.y, _paper_z(p.x, p.y) + 0.12))
	ink(key, q, w)


func s_map() -> void:
	at(Vector3.ZERO, turnm(-0.3, 0.22, 0.1), func():
		_parchment(K(c1.lerp(PAPER, 0.55)), 16.0, 19.0)
		var k := K(c2.darkened(0.25))
		var red := K(Color("#8a2a22"))
		_pen([Vector2(-6.6, 5.6), Vector2(-3.6, 4.6), Vector2(-1.0, 5.8), Vector2(2.4, 4.8), Vector2(6.6, 5.8)], 0.3, k)
		_pen([Vector2(-1.0, 5.6), Vector2(-2.0, 2.6), Vector2(0.0, 0.0), Vector2(-1.2, -3.0), Vector2(0.6, -5.8)], 0.42, K(Color("#4c7088")))
		for q: Vector2 in [Vector2(-5.2, 2.0), Vector2(-3.8, 1.0), Vector2(-5.4, -0.4), Vector2(3.4, 2.8), Vector2(5.2, 2.2), Vector2(4.2, 1.0)]:
			_map_mark(k, q)
		var way := func(t: float) -> Vector2: return Vector2(-6.0, -5.0).lerp(Vector2(4.2, -2.6), t) + Vector2(0, sin(t * 7.2) * 0.7)
		for i in 8:
			_pen([way.call(i / 8.0), way.call((i + 0.55) / 8.0)], 0.36, red)
		_pen([Vector2(4.2, -1.6), Vector2(6.0, -3.6)], 0.56, red)
		_pen([Vector2(6.0, -1.6), Vector2(4.2, -3.6)], 0.56, red)
		for i in 4:
			var d := Vector2.from_angle(PI * 0.5 * i + 0.2)
			_pen([Vector2(-4.6, -3.0) + d * 0.3, Vector2(-4.6, -3.0) + d * 1.3], 0.3, k))


## The corner of a map: torn off just past the cross.
func map_scrap() -> void:
	at(Vector3.ZERO, turnm(-0.3, 0.22, -0.16), func():
		surf(K(c1.lerp(PAPER, 0.4)), 22, 22, func(u: float, v: float) -> Vector3:
			var x := lerpf(-7.0, 6.4, v)
			var top := 6.6
			var low := -6.2 + 0.55 * x + 1.1 * sin(x * 1.9) + 0.5 * sin(x * 5.1)      # the tear
			return Vector3(x + (0.5 * sin(u * 23.0) if v > 0.98 else 0.0), lerpf(top, low, u), _paper_z(x, lerpf(top, low, u)) + 1.1 * pow(maxf(v - 0.75, 0.0) * 4.0, 2.0)),
			func(u: float, v: float) -> float: return (0.66 + 0.32 * minf(minf(minf(v, 1.0 - v), minf(u, 1.0 - u)) * 6.0, 1.0)) * (1.0 + 0.3 * ns(Vector3(u * 4.0, v * 4.0, 3))), {"two": true})
		var red := K(Color("#a01f1c"))
		_pen([Vector2(-1.4, 3.6), Vector2(2.8, -0.8)], 0.95, red)
		_pen([Vector2(2.6, 3.8), Vector2(-1.2, -0.6)], 0.95, red)
		for i in 3:
			_pen([Vector2(-6.0 + i * 1.6, -4.2 + i * 1.3), Vector2(-5.2 + i * 1.6, -3.5 + i * 1.3)], 0.42, red)
		_pen([Vector2(-6.0, 4.8), Vector2(-4.6, 3.4), Vector2(-4.4, 1.0)], 0.32, K(c2)))


## Blue-washed paper, ruled and lettered in white, one place circled three times.
func map_wardens_survey() -> void:
	at(Vector3.ZERO, turnm(-0.3, 0.22, 0.1), func():
		_parchment(K(Color("#2f5578")), 16.0, 19.0)
		var pale := K(Color("#dcecf6"))
		for i in 4:
			_pen([Vector2(-7.0, 5.4 - i * 3.6), Vector2(0.0, 5.4 - i * 3.6), Vector2(7.0, 5.4 - i * 3.6)], 0.12, pale)
			_pen([Vector2(-5.4 + i * 3.6, 6.2), Vector2(-5.4 + i * 3.6, 0.0), Vector2(-5.4 + i * 3.6, -6.2)], 0.12, pale)
		_pen([Vector2(-6.6, -4.6), Vector2(-3.6, -2.0), Vector2(-3.0, 1.6), Vector2(-0.6, 3.4), Vector2(1.8, 5.8)], 0.36, pale)
		_pen([Vector2(-5.6, 3.0), Vector2(-4.8, 4.8), Vector2(-4.0, 3.0)], 0.36, pale)
		for r: float in [1.3, 2.1, 2.9]:
			var c := []
			for i in 21:
				c.append(Vector2(2.6, -1.4) + Vector2.from_angle(TAU * i / 20.0 + r) * (r + 0.12 * sin(i * 1.7)))
			_pen(c, 0.36, K(Color("#ffc65a")))
		_pen([Vector2(2.0, -0.8), Vector2(3.2, -2.0)], 0.5, K(Color("#ffc65a")))
		_pen([Vector2(3.2, -0.8), Vector2(2.0, -2.0)], 0.5, K(Color("#ffc65a"))))


## Calfskin edged in gold leaf, a crown over the cross, and the last king's seal.
func map_kings_chart() -> void:
	at(Vector3.ZERO, turnm(-0.3, 0.22, 0.1), func():
		_parchment(K(Color("#f0dca0")), 17.0, 20.0)
		var gold := K(GOLD, "metal")
		var red := K(c2)
		for i: float in [-1.0, 1.0]:
			_pen([Vector2(i * 7.4, 6.4), Vector2(i * 7.4, 0.0), Vector2(i * 7.4, -6.4)], 0.6, gold)
			_pen([Vector2(-7.4, i * 6.4), Vector2(0.0, i * 6.4), Vector2(7.4, i * 6.4)], 0.6, gold)
		_pen([Vector2(-2.8, 2.2), Vector2(-3.2, 5.0), Vector2(-1.4, 3.6), Vector2(0.0, 5.6), Vector2(1.4, 3.6), Vector2(3.2, 5.0), Vector2(2.8, 2.2), Vector2(-2.8, 2.2)], 0.6, gold)
		_pen([Vector2(-1.7, 0.6), Vector2(1.7, -3.2)], 0.85, red)
		_pen([Vector2(1.7, 0.6), Vector2(-1.7, -3.2)], 0.85, red)
		for i in 5:
			_pen([Vector2(-6.2 + i * 0.9, -5.0 + i * 0.7), Vector2(-5.7 + i * 0.9, -4.6 + i * 0.7)], 0.4, red)
		at(Vector3(5.0, -4.4, 0.5), turnm(PI * 0.5), func():
			turn(K(Color("#9a1f2a"), "gloss"), 0.0, [[2.1, 0.0], [2.2, 0.45], [1.6, 0.8], [1.3, 0.6], [0.0, 0.6]], 13)))


## Each map says which region it is by its little drawings.
func _map_mark(k: String, q: Vector2) -> void:
	var strokes: Array
	if id.contains("frost") or id.contains("highland") or id.contains("warden"):
		strokes = [[Vector2(-1.1, -0.8), Vector2(0, 1.2)], [Vector2(0, 1.2), Vector2(1.1, -0.8)], [Vector2(0.1, 0.5), Vector2(0.5, -0.4)]]
	elif id.contains("bad"):
		strokes = [[Vector2(-1.2, -0.5), Vector2(-0.8, 0.5)], [Vector2(-0.8, 0.5), Vector2(0.8, 0.5)], [Vector2(0.8, 0.5), Vector2(1.2, -0.5)], [Vector2(-0.6, 0.0), Vector2(0.7, 0.0)]]
	elif id.contains("mire"):
		strokes = [[Vector2(-0.7, -0.8), Vector2(-0.9, 0.8)], [Vector2(0, -0.8), Vector2(0, 1.1)], [Vector2(0.7, -0.8), Vector2(0.9, 0.6)], [Vector2(-1.2, -0.9), Vector2(0, -0.7), Vector2(1.2, -0.9)]]
	elif id.contains("ashen"):
		strokes = [[Vector2(-1.2, -0.8), Vector2(-0.4, 0.7)], [Vector2(0.4, 0.7), Vector2(1.2, -0.8)], [Vector2(0, 0.7), Vector2(0.4, 1.4), Vector2(-0.2, 2.0)]]
	elif id.contains("shimmer"):
		strokes = [[Vector2(0, -0.9), Vector2(-0.9, 0.5)], [Vector2(0, -0.9), Vector2(0, 1.1)], [Vector2(0, -0.9), Vector2(0.9, 0.5)]]
	else:   # trees
		strokes = [[Vector2(0, -0.9), Vector2(0, 0)], [Vector2(-0.8, -0.1), Vector2(-0.6, 0.9), Vector2(0.5, 1.0), Vector2(0.8, -0.1)], [Vector2(-0.8, -0.1), Vector2(0.8, -0.1)]]
	for s: Array in strokes:
		_pen(s.map(func(p: Vector2) -> Vector2: return q + p), 0.28, k)


func s_scroll() -> void:
	at(Vector3.ZERO, turnm(-0.2, 0.25, 0.1), func():
		_parchment(K(PAPER), 13.0, 19.0)
		for r in 6:
			var pts := []
			for i in 7:
				pts.append(Vector2(-4.6 + i * (1.45 if r != 5 else 0.7), 4.6 - r * 1.5 + 0.12 * sin(i * 4.0 + r)))
			_pen(pts, 0.34, K(INK))
		at(Vector3(3.4, -5.0, 0.4), turnm(PI * 0.5), func():
			turn(K(Color("#8a1f2a"), "gloss"), 0.0, [[1.9, 0.0], [2.0, 0.4], [1.5, 0.75], [1.2, 0.55], [0.0, 0.55]], 13)))


func relic_sunscar_banner() -> void:
	at(Vector3.ZERO, turnm(0, 0.3, -0.12), func():
		tb(K(WOOD, "wood"), [Vector3(-6.4, -10.0, 0), Vector3(-6.4, 9.6, 0)], 0.5, {"sides": 10})
		tb(K(WOOD, "wood"), [Vector3(-7.4, 7.6, 0), Vector3(7.6, 7.6, 0)], 0.4, {"sides": 10})
		spike(K(GOLD, "metal"), Vector3(-6.4, 9.6, 0), UP, 3.0, 0.8, 8)
		surf(A(), 18, 40, func(u: float, v: float) -> Vector3:
			var x := lerpf(-5.8, 7.0, v)
			var hem := -6.4 + 1.6 * sin(x * 1.3) - (2.2 if absf(x) < 1.6 else 0.0) + 0.9 * sin(x * 3.7)
			var y := lerpf(7.4, hem, u)
			return Vector3(x, y, 0.7 * sin(x * 0.8 + 1.0) * (7.4 - y) / 15.0 + 0.3), func(u: float, v: float) -> float: return 0.85 + 0.2 * sin(v * 10.0 + 1.0) * u, {"two": true})
		var gold := K(GOLD)
		var c := Vector3(0.6, 1.8, 1.0)
		ring(gold, c, F, 1.7, 0.3, 6, 26)
		for i in 12:
			var d := Vector3(cos(TAU * i / 12.0), sin(TAU * i / 12.0), 0)
			leaf(gold if i % 2 else GL(), c + d * 2.2, d, F, 2.4, 0.8, {"n": 3})
		tb(gold, [Vector3(-5.7, 6.2, 0.4), Vector3(0.6, 6.2, 0.6), Vector3(6.9, 6.2, 0.45)], 0.18))


# --- rings ---------------------------------------------------------------------------

static func _hoop(r: float) -> Array:
	var out := []
	for i in 49:
		var a := TAU * i / 48.0 + PI * 0.5
		out.append(Vector3(cos(a) * r, sin(a) * r, 0))
	return out


## A plain band, and what sits on top of it (f, +Y pointing out).
func _band(m: String, f: Callable) -> void:
	at(Vector3(0, -1.8, 0), turnm(0.22, 0.42, 0), func():
		tb(m, _hoop(5.6), 0.8, {"sides": 12, "steps": 1, "sq": Vector2(1.45, 0.85)})
		at(Vector3(0, 6.3, 0), Basis(), f))


func s_ring() -> void:
	var m := A("metal")
	_band(m, func():
		turn(m, 0.0, [[1.4, -0.8], [2.2, 0.0], [2.5, 0.8]], 20)
		set_stone(B("gem"), m, Vector3(0, 1.4, 0), Vector3(0, 1, 0.5), 2.4)
		both_x(func(): leaf(m, Vector3(1.6, 0.0, 0.8), Vector3(1, -0.4, 0.05), Vector3(0, 0.5, 1), 3.4, 1.4, {"n": 5, "curl": -0.12})))


## Living clover, still growing.
func ring_of_greenmeadow() -> void:
	_band(A("metal"), func():
		for i in 3:
			var o := Vector3.BACK.rotated(UP, TAU * i / 3.0 + 0.5)
			at(o * 1.4 + Vector3(0, 1.4, 0.6), along(Vector3(o.x * 0.4, 1, 1.2)), func():
				for k in 3:
					for s: float in [-0.32, 0.32]:
						leaf(K(Color("#4f9a3c")), Vector3.ZERO, Vector3.BACK.rotated(UP, TAU * k / 3.0 + s) + UP * 0.15, UP, 2.1, 1.5, {"n": 5, "w": [[0, 0.1], [0.6, 0.9], [0.85, 1.0], [1, 0.3]]}))
		tb(K(Color("#3f7a30")), [Vector3(-3.6, -1.6, 0.9), Vector3(-1.4, 0.2, 1.3), Vector3(0, 1.2, 0.8), Vector3(1.8, 0.0, 1.3), Vector3(3.8, -1.8, 0.8)], 0.26)
		ball(GL(), Vector3(0, 1.7, 1.7), 0.5, 9, Vector3.ONE, HI))


func rootbound_band() -> void:
	at(Vector3(0, -1.0, 0), turnm(0.22, 0.42, 0), func():
		for k in 3:
			var pts := []
			for i in 25:
				var a := TAU * i / 24.0
				pts.append(Vector3(cos(a), sin(a), 0) * (6.0 + 0.6 * cos(a * 6.0 + k * 2.1)) + F * 0.75 * sin(a * 6.0 + k * 2.1))
			tb(K(c1.lightened(0.08 * k), "wood"), pts, 0.55, {"sides": 8, "steps": 2})
		for i in 6:
			var a := 0.5 + i * 0.42
			leaf(B(), Vector3(cos(a) * 6.6, sin(a) * 6.6, 0.7), Vector3(cos(a + 0.6), sin(a + 0.6), 0.4), F, 2.6, 1.5, {"n": 6})
		ball(GL(), Vector3(0, 6.9, 0.8), 0.9, 12, Vector3.ONE, HI))


func band_of_the_long_winter() -> void:
	_band(K(SILVER, "metal"), func():
		for i in 9:
			var x := (i - 4) * 0.85
			crystal(K(c1.darkened(0.12), "gem"), Vector3(x, -0.6 - absf(x) * 0.3, 0.2), Vector3(x * 0.25, 1, 0.3), 4.4 - absf(x) * 0.75, 0.62)
		ball(GL(), Vector3(0, 0.4, 1.4), 0.62, 10, Vector3.ONE, HI))


## Its own tail makes the band.
func scorpion_ring() -> void:
	at(Vector3(0, -2.2, 0), turnm(0.22, 0.42, 0), func():
		var m := A("metal")
		var pts: Array[Vector3] = []
		for i in 21:
			var a := PI * 0.5 - TAU * 0.86 * i / 20.0
			pts.append(Vector3(cos(a), sin(a), 0) * 5.6)
		limb(m, pts, [[0, 1.0], [0.8, 0.75], [1, 0.6]], {"rings": 15, "rings_to": 1.2, "depth": 0.22, "sides": 10, "steps": 3, "tone0": 0.85})
		limb(m, [pts[20], Vector3(-5.2, 7.0, 0.4), Vector3(-2.6, 9.4, 0.8), Vector3(-0.4, 8.6, 1.2)], [[0, 0.65], [0.8, 0.5], [0.9, 0.85], [1, 0.05]], {"rings": 7, "rings_to": 0.8, "depth": 0.2, "tone0": 0.85})
		blob(m, Vector3(1.0, 6.0, 0.4), Vector3(2.0, 1.4, 1.5), 0.0)
		for s: float in [-1.0, 1.0]:
			limb(m, [Vector3(2.4, 6.2, s * 0.9), Vector3(4.6, 7.2, s * 1.8), Vector3(6.4, 6.4, s * 1.4)], [[0, 0.35], [0.6, 0.5], [0.8, 0.85], [1, 0.05]], {"sides": 8, "tone0": 0.85})
			for i in 3:
				tb(m, [Vector3(1.4 - i * 0.9, 5.6, s * 1.2), Vector3(1.6 - i, 6.4, s * 2.5), Vector3(1.8 - i, 4.6, s * 2.9)], 0.2, {"sides": 6})
		ball(GL(), Vector3(-2.7, 9.3, 1.3), 0.45, 8, Vector3.ONE, HI)
		ball(GL(), Vector3(2.2, 6.9, 1.2), 0.3, 8, Vector3.ONE, HI))


func toad_king_ring() -> void:
	_band(K(GOLD, "metal"), func():
		at(Vector3(0, 1.4, 0.3), turnm(0.4), func():
			var k := A("gloss")
			blob(k, Vector3.ZERO, Vector3(3.6, 2.3, 3.0), 0.05, 2.0)
			for s: float in [-1.0, 1.0]:
				ball(K(GOLD, "gem"), Vector3(s * 1.7, 1.9, 1.6), 0.95, 12)
				blob(K(VOID), Vector3(s * 1.7, 2.0, 2.45), Vector3(0.6, 0.18, 0.15), 0.0, 1.0, 0.9, 5, 8)
				blob(k, Vector3(s * 3.0, -1.0, 0.6), Vector3(1.3, 1.2, 1.7), 0.05)
			tb(K(c1.darkened(0.5)), [Vector3(-2.4, 0.4, 2.35), Vector3(0, -0.4, 3.1), Vector3(2.4, 0.4, 2.35)], 0.13)
			for i in 5:
				spike(K(GOLD, "metal"), Vector3((i - 2) * 0.6, 2.1, 0.0), Vector3((i - 2) * 0.12, 1, 0), 1.7, 0.36, 5)))


func stonehide_band() -> void:
	at(Vector3.ZERO, turnm(0.22, 0.42, 0), func():
		limb(A(), _hoop(6.4), 1.7, {"steps": 1, "lump": 0.13, "sides": 9, "tone0": 0.85, "tone1": 0.85})
		for i in 7:
			var a := TAU * i / 7.0
			ink(B(), [Vector3(cos(a) * 5.4, sin(a) * 5.4, 1.75), Vector3(cos(a + 0.12) * 6.4, sin(a + 0.12) * 6.4, 2.0), Vector3(cos(a) * 7.4, sin(a) * 7.4, 1.6)], 0.3))


func prism_loop() -> void:
	at(Vector3.ZERO, turnm(0.22, 0.42, 0), func():
		for i in 12:
			var d := Vector3(cos(TAU * i / 12.0), sin(TAU * i / 12.0), 0)
			cut(K([c1.darkened(0.1), c2, Color("#8ab4d8"), Color("#cc90bc")][i % 4], "gem"), d * 6.2, d, 2.2, 6, {"deep": 0.7})
		crystal(GL(), Vector3(0, 7.0, 0.4), UP, 3.0, 0.7))


## A live coal in black iron prongs.
func cinderheart_ring() -> void:
	var m := K(Color("#55525a"), "metal")
	_band(m, func():
		turn(m, 0.0, [[1.4, -0.8], [2.4, 0.2], [2.7, 1.2]], 8)
		at(Vector3(0, 2.0, 0.2), Basis(), func():
			blob(GL(), Vector3.ZERO, Vector3(1.9, 1.7, 1.9), 0.1)
			_shell_of_rock(K(Color("#3a2c2a")), 14, func(d: Vector3) -> Vector3: return d * 1.95, Vector3(0.7, 0.4, 0.65)))
		both_x(func():
			for z: float in [-0.9, 0.9]:
				tb(m, [Vector3(1.8, 0.2, z), Vector3(2.7, 1.8, z), Vector3(1.6, 3.4, z * 0.8)], [[0, 0.4], [1, 0.12]])))


func royal_seal_ring() -> void:
	var m := A("metal")
	_band(m, func():
		at(Vector3(0, 0.8, 0.4), turnm(0.7), func():
			turn(m, 0.0, [[1.6, -1.4], [3.2, -0.2], [3.5, 0.6], [3.2, 0.9], [2.8, 0.75], [0.0, 0.7]], 30)
			turn(B("gem"), 0.0, [[2.75, 0.78], [2.6, 0.95], [0.0, 1.0]], 30)
			at(Vector3(0, 1.05, 0), turnm(-PI * 0.5), func(): _gate_mark(m, 1.0))))


## Snapped at the top, its stone knocked loose.
func oathbreaker_ring() -> void:
	at(Vector3(0, -1.6, 0), turnm(0.22, 0.42, 0), func():
		for s: float in [-1.0, 1.0]:
			var pts := []
			for i in 12:
				var a := -PI * 0.5 + s * 2.72 * i / 11.0
				pts.append(Vector3(cos(a) * 5.8, sin(a) * 5.8 + (0.6 if s > 0 and i > 9 else 0.0), 0))
			limb(A("metal"), pts, [[0, 0.95], [0.9, 0.95], [1, 0.45]], {"sides": 10, "tone0": 0.85, "tone1": 0.85})
		for i in 5:
			var a := PI + 0.3 + i * 0.55
			ink(GL() if lit else B(), [Vector3(cos(a) * 5.3, sin(a) * 5.3, 0.96), Vector3(cos(a + 0.1) * 6.3, sin(a + 0.1) * 6.3, 0.96)], 0.24))
	cut(B("gem"), Vector3(0.6, 6.2, 1.0), Vector3(0.2, 0.7, 0.9), 2.0, 7)


# --- brooches and pendants -------------------------------------------------------------

## A silver leaf with a drop of dew.
func s_brooch() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.3, -0.5), func():
		var m := A("metal")
		surf(m, 40, 20, func(u: float, v: float) -> Vector3:
			var x := (v * 2.0 - 1.0) * 5.6 * kf([[0, 0.12], [0.3, 0.95], [0.5, 1.0], [0.8, 0.55], [1, 0.02]], u) * (1.0 + 0.07 * absf(sin(u * 26.0)))
			return Vector3(x, lerpf(-7.4, 9.0, u), 0.8 - x * x * 0.03 + 0.22 * sin((u - absf(v - 0.5) * 0.7) * 44.0)),
			func(u: float, v: float) -> float: return 0.78 + 0.18 * sin((u - absf(v - 0.5) * 0.7) * 44.0), {"two": true})
		tb(m, [Vector3(1.0, -10.4, 0.6), Vector3(0, -7.0, 1.0), Vector3(0, 1.0, 1.35), Vector3(0, 9.0, 0.8)], [[0, 0.5], [1, 0.1]])
		set_stone(B("gem"), m, Vector3(0.6, -1.6, 1.5), Vector3(0.1, 0.2, 1), 1.9)
		tb(K(c1.darkened(0.2), "metal"), [Vector3(-7.0, -3.0, -0.5), Vector3(7.4, 2.4, -0.5)], [[0, 0.24], [0.9, 0.2], [1, 0.02]]))


func yeti_fur_mantle_clasp() -> void:
	var m := K(SILVER, "metal")
	for i in 70:
		var d := Vector3(cos(i * 2.4), sin(i * 2.4) * 0.9, 0)
		leaf(K(Color("#c9d4de"), "fur"), d * rng.randf_range(4.0, 6.0) + F * -rng.randf_range(0.6, 1.6), d + Vector3(0, -0.4, 0.15), F, rng.randf_range(3.2, 4.8), 1.1, {"n": 4, "curl": -0.15, "col": grey(rng.randf_range(0.7, 1.0))})
	at(Vector3.ZERO, turnm(PI * 0.5 - 0.1), func():
		turn(m, 0.0, [[5.4, -0.4], [5.9, 0.0], [5.7, 0.7], [5.0, 0.9], [4.7, 0.5], [2.4, 0.5], [2.2, 0.9], [0.0, 1.2]], 32))
	for i in 6:   # a snow crystal in relief
		var d := Vector3(cos(TAU * i / 6.0 + PI / 6), sin(TAU * i / 6.0 + PI / 6), 0)
		tb(m, [F * 1.1, d * 4.4 + F * 0.9], 0.28, {"sides": 7})
		for s: float in [-1.0, 1.0]:
			tb(m, [d * 2.4 + F * 0.9, d * 3.5 + d.cross(F) * s * 1.1 + F * 0.85], 0.2, {"sides": 6})
	set_stone(K(ICE, "gem"), m, F * 1.2, F, 1.3)


## f hangs from a chain of beads, or from a cord.
func _pendant(m: String, f: Callable, cord := "") -> void:
	_cord_loop(cord if cord != "" else m, Vector2(5.4, 6.0), Vector3(0, 4.6, 0), 0.24, 0 if cord != "" else 19, m)
	ring(m, Vector3(0, -1.5, 0.2), X, 0.7, 0.24, 7, 16)
	at(Vector3(0, -6.0, 0.4), turnm(0, 0.18, 0), f)


func s_amulet() -> void:
	var m := A("metal")
	_pendant(m, func():
		at(Vector3.ZERO, turnm(PI * 0.5), func(): turn(m, 0.0, [[3.6, -0.6], [4.1, -0.2], [4.1, 0.4], [3.7, 0.7], [3.2, 0.4], [0.0, 0.4]], 32))
		for i in 12:
			stud(m, Vector3(cos(TAU * i / 12.0) * 3.6, sin(TAU * i / 12.0) * 3.6, 0.6), F, 0.3)
		set_stone(B("gem"), m, F * 0.8, F, 2.2, 10))


## Plaited straw round a drop of amber.
func harvest_charm() -> void:
	_pendant(K(BRONZE, "metal"), func():
		for s: float in [-1.0, 1.0]:
			for k in 2:
				var pts := []
				for i in 9:
					var t := i / 8.0
					pts.append(Vector3(s * (4.2 * sin(t * PI * 0.92) - 0.3 * k), 3.6 - t * 8.4, 0.5 * sin(t * 12.0 + k * 3.0)))
				tb(K(Color("#c89a3c")), pts, 0.34, {"sides": 6, "steps": 3})
			for i in 7:
				leaf(K(Color("#d8b050"), "gloss"), Vector3(s * (0.4 + i * 0.12), -4.4 - i * 0.55, 0.4), Vector3(s * 0.8, -0.8, 0.5), F, 1.9, 0.9, {"n": 4, "fold": -0.3})
		blob(A("gem"), Vector3(0, -0.4, 0.4), Vector3(1.9, 2.2, 1.6), 0.0, 1.0, 0.95)
		ball(GL(), Vector3(-0.6, 0.4, 1.8), 0.4, 8, Vector3.ONE, HI), K(TWINE))


func sunwards_amulet() -> void:
	var m := A("metal")
	_pendant(m, func():
		at(Vector3.ZERO, turnm(PI * 0.5), func(): turn(m, 0.0, [[2.4, -0.4], [2.9, 0.0], [2.7, 0.7], [2.2, 0.8], [0.0, 1.5]], 28))
		for i in 16:
			var d := Vector3(cos(TAU * i / 16.0), sin(TAU * i / 16.0), 0)
			leaf(m, d * 2.7, d, F, 2.6 if i % 2 else 1.7, 1.0, {"n": 4, "fold": -0.35, "w": [[0, 1.0], [1, 0.02]]})
		ball(GL(), F * 1.2, 0.9, 12, Vector3(1, 1, 0.7), HI), K(LEATHER))


func marsh_lights_charm() -> void:
	var m := K(BRONZE.darkened(0.2), "metal")
	_pendant(m, func():
		blob(K(Color("#4a8a78"), "gem"), Vector3(0, -0.6, 0), Vector3(3.4, 3.6, 3.2), 0.0, 1.0, 0.8, 18, 26)
		flame(GL(), Vector3(0, -2.4, 3.2), 4.0)
		turn(m, 2.4, [[2.2, 0.0], [2.4, 0.4], [1.5, 1.0], [0.8, 1.8], [0.0, 2.2]], 18)
		for i in 4:
			var o := Vector3.BACK.rotated(UP, TAU * i / 4.0 + 0.78)
			tb(m, [o * 2.0 + UP * 2.6, o * 3.6 + UP * -0.6, UP * -4.4], 0.26), K(LEATHER))


## A little anvil with a live coal on it.
func smiths_ember_pendant() -> void:
	var m := K(IRON.lightened(0.1), "metal")
	_pendant(m, func():
		plate(m, shape([Vector3(-4.4, 1.4, 1), Vector3(3.4, 1.4, 1), Vector3(3.4, -0.4, 1), Vector2(1.6, -1.0), Vector2(1.2, -2.4), Vector3(2.8, -3.6, 1), Vector3(2.8, -4.6, 1), Vector3(-2.8, -4.6, 1), Vector3(-2.8, -3.6, 1), Vector2(-1.2, -2.4), Vector2(-1.8, -0.8)], 5), 1.3, {"bev": 0.4})
		at(Vector3(-0.2, 2.3, 0), Basis(), func():
			blob(GL(), Vector3.ZERO, Vector3(1.7, 1.2, 1.3), 0.16)
			_shell_of_rock(K(Color("#3a2c2a")), 10, func(d: Vector3) -> Vector3: return d * Vector3(1.75, 1.2, 1.35), Vector3(0.6, 0.35, 0.55))))


func glass_moth_pendant() -> void:
	var m := K(SILVER, "metal")
	_pendant(m, func():
		for s: float in [-1.0, 1.0]:
			for t: Vector2 in [Vector2(4.8, 2.6), Vector2(3.6, -2.8)]:
				plate(K(c1.lerp(c2, 0.3), "gem"), shape([Vector3(s * 0.4, 0.2, 1), Vector2(s * t.x * 0.55, t.y * 1.25), Vector2(s * t.x, t.y), Vector2(s * t.x * 0.95, t.y * 0.35), Vector2(s * t.x * 0.4, -t.y * 0.05)], 5), 0.22, {"bev": 0.3})
				tb(m, [Vector3(s * 0.4, 0.2, 0.2), Vector3(s * t.x * 0.55, t.y * 0.7, 0.35), Vector3(s * t.x * 0.95, t.y * 0.95, 0.25)], [[0, 0.2], [1, 0.06]])
				ball(GL(), Vector3(s * t.x * 0.62, t.y * 0.66, 0.3), 0.42, 8, Vector3(1, 1, 0.4), HI)
			tb(m, [Vector3(s * 0.2, 2.2, 0.3), Vector3(s * 1.2, 3.6, 0.4), Vector3(s * 2.0, 4.0, 0.4)], [[0, 0.14], [1, 0.05]])
		blob(m, Vector3(0, -0.4, 0.2), Vector3(0.7, 2.7, 0.7), 0.05))


## A bead of Stillreed glass in an eel-trap of willow, with a curl of the Hark's light in it.
func kept_glow() -> void:
	var willow := K(Color("#a8833e"), "wood")
	_pendant(willow, func():
		var glass := func(u: float, r: float) -> Vector2: return Vector2(sin(PI * u) * r * (1.0 + 0.12 * sin(PI * u)), cos(PI * u) * r * 1.12 - 0.6)
		surf(K(Color("#2f7a68"), "gem"), 14, 28, func(u: float, v: float) -> Vector3:
			var q: Vector2 = glass.call(u, 3.7)
			return Vector3(sin(TAU * v) * q.x, q.y, cos(TAU * v) * q.x), 0.8, {"wrap": true})
		# What was kept: a small bright thing, curled up asleep.
		var pts := []
		for i in 12:
			var a := 0.9 + i * 0.42
			pts.append(Vector3(cos(a) * (2.0 - i * 0.05), -0.7 + sin(a) * (2.1 - i * 0.05), 3.45 + 0.25 * sin(i * 0.28)))
		tb(GL(), pts, [[0, 0.75], [0.5, 0.55], [1, 0.12]], {"sides": 10, "steps": 3})
		for s: float in [-0.5, 0.0, 0.5]:
			leaf(GL(), pts[0], Vector3(0.7 + s, 0.9 - s, 0.15), F, 1.3, 0.5, {"n": 4})
		for i in 9:                                  # the basket it is carried in
			var turned := TAU * i / 9.0 + 0.2
			var rib := []
			for k in 9:
				var q: Vector2 = glass.call(lerpf(0.98, 0.10, k / 8.0), 3.95)
				if absf(wrapf(turned, -PI, PI)) < 0.75 and q.y > -2.9 and q.y < 2.2:
					break                             # open at the front
				rib.append(Vector3(sin(turned) * q.x, q.y, cos(turned) * q.x))
			if rib.size() > 2:
				tb(willow, rib, 0.24, {"sides": 6})
		for y: float in [-3.3, -2.75, 2.45, 2.95]:
			var r: float = 3.95 * sqrt(maxf(0.0, 1.0 - pow((y + 0.6) / 4.4, 2.0)))
			ring(K(TWINE) if y > 0.0 else willow, Vector3(0, y, 0), UP, r + 0.25, 0.32, 8, 36)
		turn(willow, 3.2, [[1.7, 0.0], [1.9, 0.5], [1.2, 1.0], [0.6, 1.1]], 16)
		both_x(func(): leaf(K(Color("#5f8a48")), Vector3(0.9, 3.8, 1.0), Vector3(0.8, -0.8, 0.5), F, 3.2, 1.1, {"n": 6, "curl": -0.15, "fold": -0.25})), K(TWINE))


## The last inch of the Long Candle in a snuffer's cage, on soot-black chain.
func candle_end() -> void:
	var iron := K(IRON.darkened(0.15), "metal")
	var brass := K(BRONZE, "metal")
	_pendant(iron, func():
		at(Vector3(0, -0.6, 0), Basis(), func():
			turn(brass, -4.6, [[0.0, -1.5], [0.5, -1.2], [0.7, -0.7], [2.6, -0.3], [4.2, 0.1], [4.4, 0.6], [4.0, 0.9], [3.6, 0.5], [0.0, 0.5]], 32)
			turn(A("gloss"), -4.1, [[2.7, 0.0], [2.45, 1.2], [2.4, 3.2], [2.55, 3.7], [2.1, 3.9], [1.3, 3.55], [0.0, 3.4]], 24)
			for i in 8:                                  # three hundred years of runs
				var o := Vector3.BACK.rotated(UP, i * 0.83)
				var l: float = [2.4, 1.2, 3.0, 1.7, 2.7, 1.0, 2.2, 1.5][i]
				tb(A("gloss"), [o * 2.2 + UP * -0.3, o * 2.6 + UP * -0.6, o * 2.62 + UP * (-0.5 - l * 0.6), o * 2.72 + UP * (-0.5 - l)], [[0, 0.3], [0.7, 0.34], [0.93, 0.5], [1, 0.1]], {"sides": 8})
			tb(K(Color("#2a2022")), [Vector3(0, -0.7, 0), Vector3(0.1, 0.2, 0)], 0.17)
			flame(GL(), Vector3(0, -0.1, 0), 3.6)
			for i in 6:
				var o := Vector3.BACK.rotated(UP, TAU * i / 6.0 + 0.52)
				tb(iron, [o * 4.0 + UP * -4.0, o * 4.15 + UP * -1.6, o * 3.2 + UP * 1.8, o * 1.1 + UP * 4.0], 0.26, {"sides": 7})
			ring(iron, Vector3(0, -1.6, 0), UP, 4.15, 0.2, 7, 36)
			turn(brass, 3.7, [[2.0, -0.7], [2.1, -0.4], [1.3, 0.3], [0.7, 1.1], [0.0, 1.3]], 20)))


## A ship's brass ring with a porthole in it, and a sea behind the glass.
func tide_glass() -> void:
	var m := A("metal")
	_band(m, func():
		at(Vector3(0, 2.6, 0.6), Basis(X, 0.0), func():
			at(Vector3.ZERO, turnm(PI * 0.5), func():
				turn(m, 0.0, [[3.2, -1.1], [4.3, -0.8], [4.5, 0.1], [4.1, 0.75], [3.3, 0.85], [3.1, 0.3]], 34)
				turn(K(Color("#17466e"), "gem"), 0.0, [[3.15, 0.35], [0.0, 0.42]], 34))
			for i in 8:
				stud(m, Vector3(cos(TAU * i / 8.0 + 0.39) * 3.75, sin(TAU * i / 8.0 + 0.39) * 3.75, 0.75), F, 0.38)
			for row in 3:                                # the sea, coming in
				var pts := []
				var y := -0.5 - row * 0.85
				var w := sqrt(9.0 - y * y) - 0.15
				for i in 13:
					var x := lerpf(-w, w, i / 12.0)
					pts.append(Vector3(x, y + 0.28 * sin(x * 3.1 + row * 2.0), 0.62 + row * 0.12))
				tb(GL() if row == 0 else K(c2.lightened(0.16 * (2 - row)), "gloss"), pts, 0.24 + 0.09 * row, {"sides": 8, "steps": 2})
			ball(GL(), Vector3(1.1, 1.3, 0.6), 0.62, 14, Vector3(1, 1, 0.4), HI)
			for q: Vector2 in [Vector2(-1.4, 1.7), Vector2(-0.5, 1.0), Vector2(-1.8, 0.7)]:
				ball(GL(), Vector3(q.x, q.y, 0.6), 0.17, 8, Vector3(1, 1, 0.5), HI))
		both_x(func(): leaf(K(Color("#e08a74")), Vector3(4.2, 1.0, 0.8), Vector3(0.7, -0.9, 0.1), Vector3(0.6, 0.3, 1), 2.4, 1.9, {"n": 6, "curl": -0.2, "w": [[0, 0.35], [0.6, 1.0], [1, 0.8]]})))


## A ram's head, cast in bronze.
func warlords_pendant() -> void:
	var m := K(BRONZE, "metal")
	_pendant(m, func():
		loft(m, [[-4.4, 0, 0.8, 0.9, 0.8], [-3.4, 0, 0.9, 1.4, 1.2], [-1.0, 0, 0.7, 1.7, 1.4], [1.4, 0, 0.3, 2.5, 1.8], [3.0, 0, 0, 2.0, 1.4], [3.7, 0, 0, 0.4, 0.4]], 16, 2.3)
		both_x(func():
			limb(m, [Vector3(1.4, 2.6, 0.2), Vector3(4.2, 3.6, -0.2), Vector3(5.4, 0.6, 0.2), Vector3(3.8, -1.6, 0.9), Vector3(2.9, 0.0, 1.6)], [[0, 1.0], [0.5, 0.85], [1, 0.1]], {"rings": 12, "rings_to": 0.95, "depth": 0.14, "steps": 5})
			ball(GL(), Vector3(1.35, 1.0, 1.75), 0.55, 10, Vector3.ONE, HI)
			ink(K(INK), [Vector3(0.3, -3.6, 2.15), Vector3(0.8, -3.0, 2.05)], 0.3)))


func amulet_of_the_wall() -> void:
	var m := K(SILVER.darkened(0.15), "metal")
	_pendant(m, func():
		plate(m, shape([Vector3(-3.6, 3.4, 1), Vector3(3.6, 3.4, 1), Vector2(3.8, -1.0), Vector3(0, -5.2, 1), Vector2(-3.8, -1.0)], 6), 0.9, {"bev": 0.6})
		for r in 5:   # courses of stone
			for c in 3:
				var p := Vector3((c - 1) * 2.1 + (1.0 if r % 2 else 0.0) - 0.3, 2.3 - r * 1.25, 0.9)
				if absf(p.x) < 3.1 - r * 0.42:
					box(K(STONE.lightened(rng.randf() * 0.15)), p, Vector3(2.0, 1.05, 0.7), 0.15)
		set_stone(GL() if lit else B("gem"), m, Vector3(0, -0.4, 1.4), F, 1.3))


func s_locket() -> void:
	var m := A("metal")
	_pendant(m, func():
		blob(m, Vector3.ZERO, Vector3(4.4, 5.0, 1.5), 0.02, 1.0, 0.85, 18, 32)
		for i in 26:
			ball(m, Vector3(cos(TAU * i / 26.0) * 4.4, sin(TAU * i / 26.0) * 5.0, 0.0), 0.34, 7)
		for q: Array in [[Vector3(-2.4, -2.4, 1.35), Vector3(-1.0, 1.4, 1.6), Vector3(1.6, 2.8, 1.3)], [Vector3(-1.4, -0.4, 1.6), Vector3(0.4, -1.2, 1.7), Vector3(1.6, -0.2, 1.6)]]:
			tb(m, q, [[0, 0.1], [0.5, 0.24], [1, 0.08]])
		set_stone(B("gem"), m, Vector3(0.3, 0.2, 1.5), F, 0.9)
		moss(K(Color("#4a6a48"), "fur"), [Vector3(-2.6, -3.4, 1.0), Vector3(-1.8, -4.0, 0.9)], 0.6))


# --- badges and crowns -------------------------------------------------------------------

## The Wardens' mark: a gate under a pointed arch.
func _gate_mark(key: String, s: float) -> void:
	tb(key, [Vector3(-1.3, -1.6, 0) * s, Vector3(-1.3, 0.2, 0) * s, Vector3(0, 1.7, 0) * s, Vector3(1.3, 0.2, 0) * s, Vector3(1.3, -1.6, 0) * s], 0.24 * s, {"sides": 7})
	tb(key, [Vector3(0, -1.6, 0) * s, Vector3(0, 0.6, 0) * s], 0.2 * s, {"sides": 7})
	tb(key, [Vector3(-1.9, -1.7, 0) * s, Vector3(1.9, -1.7, 0) * s], 0.2 * s, {"sides": 7})


func s_sigil() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.34, 0), func():
		var m := A("metal")
		at(Vector3.ZERO, turnm(PI * 0.5), func():
			turn(m, 0.0, [[7.4, -0.9], [8.2, -0.4], [8.2, 0.5], [7.6, 0.9], [6.9, 0.7], [6.6, 0.3], [0.0, 0.3]], 40)
			turn(B("gloss"), 0.0, [[6.5, 0.32], [6.2, 0.42], [0.0, 0.42]], 36))
		for i in 16:
			stud(m, Vector3(cos(TAU * i / 16.0) * 7.4, sin(TAU * i / 16.0) * 7.4, 0.8), F, 0.36)
		at(F * 0.9, Basis(), func(): _sigil_sign(GL() if lit else m, m)))


## What each badge shows.
func _sigil_sign(k: String, m: String) -> void:
	match id:
		"warden_sigil_wood":
			tb(m, [Vector3(0, -4.6, 0), Vector3(0, 1.0, 0.2)], [[0, 0.8], [1, 0.4]])
			for q: Vector2 in [Vector2(-1.0, -0.4), Vector2(1.0, -0.4), Vector2(-0.6, 1.2), Vector2(0.6, 1.2), Vector2(0.0, 1.6)]:
				leaf(k, Vector3(q.x * 0.3, q.y, 0.1), Vector3(q.x * 1.2, 1, 0), F, 3.3, 1.9, {"n": 6})
		"warden_sigil_sun", "warlord_sigil":
			ring(k, Vector3.ZERO, F, 1.9, 0.44, 8, 30)
			for i in 12:
				var d := Vector3(cos(TAU * i / 12.0), sin(TAU * i / 12.0), 0)
				leaf(k if i % 2 else m, d * 2.6, d, F, 2.7, 1.0, {"n": 3, "fold": -0.3})
		"warden_sigil_bell":
			at(Vector3(0, -0.4, 0), Basis().scaled(Vector3(1, 1, 0.4)), func(): turn(k, 0.0, [[3.6, -3.4], [3.9, -3.0], [2.8, -1.4], [2.3, 1.6], [1.4, 3.0], [0.0, 3.4]], 24))
			ball(m, Vector3(0, -4.3, 0.2), 0.9, 10)
			ring(k, Vector3(0, 3.6, 0), F, 0.8, 0.3)
		"warden_sigil_ember":
			flame(k, Vector3(0, -4.2, 0), 8.6)
		"warden_sigil_prism":
			cut(k, Vector3(0, 0.4, 0), F, 2.4, 6)
			for i in 6:
				var d := Vector3(cos(TAU * i / 6.0 + PI / 6), sin(TAU * i / 6.0 + PI / 6), 0)
				crystal(K(c1.lerp(g, 0.4), "gem"), d * 2.8, d + F * 0.1, 2.6, 0.7)
		"warden_sigil_horn":
			both_x(func(): limb(k, [Vector3(0.4, -1.4, 0.2), Vector3(3.4, 1.6, 0.4), Vector3(4.2, -1.6, 0.4), Vector3(2.2, -2.8, 0.7), Vector3(1.7, -1.2, 0.9)], [[0, 1.0], [0.5, 0.8], [1, 0.1]], {"rings": 10, "depth": 0.14, "steps": 5}))
			tb(m, [Vector3(0, -4.6, 0.2), Vector3(0, -1.0, 0.4)], [[0, 0.4], [1, 1.0]])
		"relic_hollow_seal":
			for i in 5:
				spike(k, Vector3((i - 2) * 1.5, -0.2, 0.2), Vector3((i - 2) * 0.1, 1, 0), 3.6 - absf(i - 2.0) * 0.5, 0.7, 5)
			tb(m, [Vector3(-3.6, -0.6, 0.2), Vector3(0, -1.0, 0.5), Vector3(3.6, -0.6, 0.2)], 0.6)
			ring(k, Vector3(0, -3.2, 0.1), F, 1.2, 0.24, 7, 24)
		_:
			_gate_mark(k, 2.3)


## A crown's band, and what stands on it.
func _crown(m: String, f: Callable) -> void:
	at(Vector3(0, -2.0, 0), turnm(0.42, 0.2, 0.06), func():
		turn(m, 0.0, [[6.9, -1.6], [7.3, -1.3], [7.1, -0.8], [7.1, 0.9], [7.3, 1.4], [7.1, 1.7]], 48)
		turn(K(Color("#4a2a34")), 0.0, [[6.95, 1.68], [6.0, 0.6], [0.0, 0.2]], 40)
		f.call())


func s_crown() -> void:
	var m := A("metal")
	_crown(m, func():
		for i in 8:
			var a := TAU * i / 8.0
			var d := Vector3.BACK.rotated(UP, a)
			var h := 4.4 if i % 2 else 6.4
			at(d * 7.1 + UP * 1.4, Basis(UP, a), func():
				plate(m, shape([Vector3(-1.9, 0, 1), Vector2(-1.0, h * 0.4), Vector2(-1.5, h * 0.62), Vector3(0, h, 1), Vector2(1.5, h * 0.62), Vector2(1.0, h * 0.4), Vector3(1.9, 0, 1)], 5), 0.34, {"bev": 0.35})
				ball(m, Vector3(0, h + 0.4, 0), 0.6, 10))
			set_stone(GL() if lit and i == 0 else B("gem"), m, d * 7.35, d, 1.05))


## Tall broken tines round an empty setting.
func hollow_crown() -> void:
	var m := K(c1.lightened(0.12), "metal")
	_crown(m, func():
		for i in 9:
			var a := TAU * i / 9.0
			var h: float = [8.0, 6.0, 7.2, 3.0, 6.6, 7.6, 2.4, 6.8, 5.6][i]
			at(Vector3.BACK.rotated(UP, a) * 7.0 + UP * 1.2, Basis(UP, a), func(): plate(m, shape([Vector3(-1.2, 0, 1), Vector3(-0.7, h * 0.7, 1), Vector3(0.1, h, 1), Vector3(0.6, h * 0.62, 1), Vector3(1.2, 0, 1)]), 0.36, {"bev": 0.35}))
		ring(m, F * 7.6, F, 1.7, 0.4, 8, 26)
		at(F * 7.5, turnm(PI * 0.5), func(): turn(K(VOID), 0.0, [[1.5, 0.05], [0.0, 0.0]], 20))
		for i in 7:
			ball(GL(), Vector3(rng.randf_range(-3, 3), rng.randf_range(2, 7), rng.randf_range(-3, 3)), rng.randf_range(0.2, 0.45), 7, Vector3.ONE, HI))


## Four quarters of four metals, joined with gold.
func sundered_crown() -> void:
	at(Vector3(0, -2.0, 0), turnm(0.42, 0.2, 0.06), func():
		for q in 4:
			var k := K([GOLD, SILVER, Color("#4060a8"), Color("#66748a")][q], "metal")
			surf(k, 3, 14, func(u: float, v: float) -> Vector3:
				var i := int(round(u * 3))
				return Vector3.BACK.rotated(UP, (q + 0.03 + v * 0.94) * PI * 0.5 - 0.5) * float([7.0, 7.4, 7.4, 7.0][i]) + UP * float([-1.6, -1.1, 1.1, 1.6][i]), 0.88, {"two": true, "front": false})
			for i in 2:
				var a := (q + 0.27 + i * 0.46) * PI * 0.5 - 0.5
				var h := 6.4 - i * 1.4
				at(Vector3.BACK.rotated(UP, a) * 7.2 + UP * 1.3, Basis(UP, a), func():
					plate(k, shape([Vector3(-1.9, 0, 1), Vector2(-0.8, h * 0.45), Vector3(0, h, 1), Vector2(0.8, h * 0.45), Vector3(1.9, 0, 1)], 5), 0.34, {"bev": 0.35})
					set_stone(K([Color("#f0a030"), Color("#c0d0f0"), Color("#80b0f0"), Color("#98a8e8")][q], "gem"), k, Vector3(0, -1.2, 0.2), F, 0.9))
			var e := (q + 1.0) * PI * 0.5 - 0.5
			tb(GL(), [Vector3.BACK.rotated(UP, e) * 7.45 + UP * -1.6, Vector3.BACK.rotated(UP, e + 0.05) * 7.5, Vector3.BACK.rotated(UP, e - 0.03) * 7.45 + UP * 1.7], 0.24, {"sides": 6}))


func relic_verdant_crown() -> void:
	_wreath(func():
		both_x(func():
			var horn := K(Color("#c0a478"))
			limb(horn, [Vector3(5.4, 1.0, 2.0), Vector3(7.6, 5.0, 2.2), Vector3(6.6, 9.6, 1.6)], [[0, 0.8], [1, 0.08]], {"lump": 0.1})
			limb(horn, [Vector3(7.2, 4.2, 2.1), Vector3(9.6, 5.8, 2.6), Vector3(10.4, 8.4, 2.4)], [[0, 0.5], [1, 0.06]], {"lump": 0.1}))
		_bloom(Vector3(0, 1.8, 7.0), Vector3(0, 0.3, 1), 2.8, 7, K(Color("#e0d8a0")), GL()))


func secret_hedge_crown() -> void:
	_wreath(func():
		for i in 6:
			var o := Vector3.BACK.rotated(UP, TAU * i / 6.0 + 0.3)
			_bloom(o * 7.2 + UP * 1.6, o + UP * 0.6, 1.8, 5, K(Color("#d8a0b0")), GL() if lit else K(GOLD))
		for i in 9:
			ball(K(Color("#a02a2a"), "gloss"), Vector3.BACK.rotated(UP, i * 2.4 + 0.7) * 7.4 + UP * (0.6 + 0.6 * sin(i)), 0.62, 10))


## Twisted stems and leaves, with f woven in.
func _wreath(f: Callable) -> void:
	at(Vector3(0, -2.2, 0), turnm(0.42, 0.2, 0.06), func():
		for k in 4:
			var pts := []
			for i in 25:
				var a := TAU * i / 24.0
				pts.append(Vector3.BACK.rotated(UP, a) * (6.8 + 0.6 * cos(a * 5.0 + k * 1.6)) + UP * (0.7 * sin(a * 5.0 + k * 1.6) + 0.4))
			tb(K(Color("#5a4026").lightened(0.06 * k), "wood"), pts, 0.44, {"sides": 7, "steps": 2})
		for i in 44:
			var d := Vector3.BACK.rotated(UP, i * 2.4)
			leaf(K(c1.lerp(Color("#3f6a24"), rng.randf() * 0.7)), d * 7.0 + UP * rng.randf_range(0.0, 1.0), d * 0.7 + d.cross(UP) * 0.6 + UP * rng.randf_range(0.2, 1.5), d, rng.randf_range(2.4, 3.8), 1.4, {"n": 5, "curl": 0.1})
		f.call())


## Battlements of the first wall.
func secret_first_warden_crown() -> void:
	var m := K(IRON.lightened(0.12), "metal")
	_crown(m, func():
		for i in 8:
			var a := TAU * i / 8.0
			at(Vector3.BACK.rotated(UP, a) * 7.1 + UP * 1.4, Basis(UP, a), func():
				box(K(STONE.lightened(0.1)), Vector3(0, 1.3, 0), Vector3(3.2, 2.8, 1.2), 0.25)
				box(m, Vector3(0, 2.9, 0), Vector3(3.6, 0.6, 1.5), 0.15)
				if i % 2 == 0:
					spike(m, Vector3(0, 3.1, 0), UP, 3.0, 0.5, 6))
		at(Vector3(0, 0.0, 7.5), Basis(), func(): _gate_mark(GL() if lit else K(GOLD, "metal"), 0.62)))


## A quarter of the broken crown.
func s_shard() -> void:
	var m := A("metal")
	at(Vector3(0, -3.0, -5.0), turnm(0.12, 0.1, 0.12), func():
		surf(m, 5, 18, func(u: float, v: float) -> Vector3:
			var i := int(round(u * 5))
			var a := lerpf(-0.85, 0.85, v) + (0.1 * sin(u * 11.0) if v < 0.02 or v > 0.98 else 0.0)
			return Vector3.BACK.rotated(UP, a) * float([8.6, 9.1, 8.9, 8.9, 9.1, 8.7][i]) + UP * float([-2.4, -2.0, -1.4, 1.2, 1.8, 2.1][i]), 0.88, {"two": true, "crisp": true, "front": false})
		for i in 3:
			var a := (i - 1) * 0.56
			var d := Vector3.BACK.rotated(UP, a)
			var h := 9.0 if i == 1 else 6.0
			at(d * 8.8 + UP * 1.8, Basis(UP, a), func():
				plate(m, shape([Vector3(-2.2, 0, 1), Vector2(-1.0, h * 0.4), Vector2(-1.5, h * 0.6), Vector3(0, h, 1), Vector2(1.5, h * 0.6), Vector2(1.0, h * 0.4), Vector3(2.2, 0, 1)], 5), 0.4, {"bev": 0.4}))
			set_stone(GL() if i == 1 else B("gem"), m, d * 9.0, d, 1.5 if i == 1 else 1.0)
		at(Vector3(0, 6.4, 9.35), Basis(), _shard_sign))


func _shard_sign() -> void:
	match id:
		"crown_shard_moon":
			var pts := []
			for i in 9:
				pts.append(Vector3(cos(0.9 + i * 0.56), sin(0.9 + i * 0.56), 0) * 1.1)
			tb(GL(), pts, [[0, 0.03], [0.5, 0.36], [1, 0.03]])
		"crown_shard_star":
			for i in 5:
				leaf(GL(), Vector3.ZERO, Vector3(cos(TAU * i / 5.0 + PI * 0.5), sin(TAU * i / 5.0 + PI * 0.5), 0), F, 1.4, 0.8, {"n": 3, "fold": -0.3, "w": [[0, 1.0], [1, 0.02]]})
		"crown_shard_storm":
			tb(GL(), [Vector3(0.6, 1.5, 0), Vector3(-0.5, 0.1, 0)], 0.22)
			tb(GL(), [Vector3(-0.5, 0.1, 0), Vector3(0.6, 0.1, 0)], 0.22)
			tb(GL(), [Vector3(0.6, 0.1, 0), Vector3(-0.5, -1.6, 0)], [[0, 0.22], [1, 0.03]])
		_:
			ball(GL(), Vector3.ZERO, 0.6, 12, Vector3(1, 1, 0.5), HI)
			for i in 8:
				var d := Vector3(cos(TAU * i / 8.0), sin(TAU * i / 8.0), 0)
				tb(GL(), [d * 0.85, d * 1.4], [[0, 0.15], [1, 0.03]], {"sides": 5})


# --- glass and light ------------------------------------------------------------------------

func s_lens() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.4, -0.5), func():
		var m := B("metal")
		at(Vector3(0, 3.4, 0), turnm(PI * 0.5), func():
			turn(m, 0.0, [[5.5, -0.8], [6.2, -0.5], [6.4, 0.0], [6.2, 0.5], [5.5, 0.8], [5.3, 0.0]], 40)
			turn(A("gem"), 0.0, [[5.4, -0.3], [5.4, 0.2], [4.0, 0.7], [2.0, 1.0], [0.0, 1.1]], 40, Vector2.ONE, false, grey(0.9)))
		for q: Array in [[[Vector3(-3.4, 4.6, 0.95), Vector3(-1.6, 6.6, 1.0), Vector3(0.6, 7.2, 0.85)], 0.3], [[Vector3(-2.4, 3.8, 1.1), Vector3(-1.2, 5.2, 1.15), Vector3(0.4, 5.7, 1.1)], 0.16]]:
			tb(K(Color.WHITE, "gloss"), q[0], [[0, 0.03], [0.5, q[1]], [1, 0.03]], {"sides": 5, "col": HI})
		turn(m, 0.0, [[0.8, -4.0], [1.2, -3.4], [0.8, -2.8]], 14)
		grip("wire", -10.6, -4.0, 0.95, K(Color("#4a3428")), m)
		ball(m, Vector3(0, -11.2, 0), 1.2, 12)
		if lit:
			for i in 6:
				var d := Vector3(cos(TAU * i / 6.0), sin(TAU * i / 6.0), 0)
				tb(GL(), [Vector3(0, 3.4, 1.12), Vector3(0, 3.4, 0.98) + d * 2.2], [[0, 0.16], [1, 0.03]], {"sides": 5}))


## A curved old pane, etched with the gate.
func lantern_glass() -> void:
	at(Vector3.ZERO, turnm(0, 0.35, 0.1), func():
		var arc := func(v: float, r: float) -> Vector3: return Vector3(sin(lerpf(-0.95, 0.95, v)) * 8.0 * r, 0, cos(lerpf(-0.95, 0.95, v)) * 6.0 * r - 3.0)
		surf(K(Color("#9fbcc0"), "gem"), 12, 22, func(u: float, v: float) -> Vector3:
			return arc.call(v, 1.0) + UP * (lerpf(9.0, -9.0, u) + (0.7 * sin(v * 17.0) if u < 0.02 else 0.0)),
			func(u: float, v: float) -> float: return 0.7 + 0.3 * smoothstep(0.35, 0.0, absf(v - 0.3)) + 0.2 * ns(Vector3(u * 4.0, v * 3.0, 0)), {"two": true})
		at(Vector3(0, -0.4, 3.0), Basis(), func(): _gate_mark(K(Color("#e8f0f0"), "gloss"), 2.0))
		for y: float in [7.6, -7.8]:
			var pts := []
			for i in 9:
				pts.append(arc.call(i / 8.0, 1.01) + UP * y)
			tb(B("metal"), pts, 0.34))


func secret_ash_mirror() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.35, -0.35), func():
		var m := K(Color("#6c564e"), "metal")
		at(Vector3(0, 3.0, 0), turnm(PI * 0.5), func():
			turn(m, 0.0, [[6.0, -0.6], [6.8, 0.0], [6.4, 0.7], [5.5, 0.6], [5.3, 0.3]], 34, Vector2(0.88, 1.0))
			turn(K(Color("#8d8f9c"), "gem"), 0.0, [[5.4, 0.35], [0.0, 0.5]], 34, Vector2(0.88, 1.0)))
		for i in 11:
			var d := Vector3(cos(TAU * i / 11.0 + PI * 0.5) * 0.9, sin(TAU * i / 11.0 + PI * 0.5), 0)
			leaf(m if i % 2 else K(Color("#a8562a"), "metal"), Vector3(0, 3.0, 0.2) + d * 6.3, d + F * 0.1, F, 2.6, 1.3, {"n": 4})
		ink(K(Color("#2a2226")), [Vector3(-2.4, 7.0, 0.55), Vector3(-0.4, 4.0, 0.62), Vector3(-1.2, 1.6, 0.62), Vector3(1.6, -1.6, 0.55)], 0.22)
		grip("ribbed", -11.0, -3.6, 1.0, K(Color("#4a3428")), m)
		ball(GL() if lit else m, Vector3(0, -11.4, 0), 1.1, 12))


func s_lantern() -> void:
	var m := A("metal")
	turn(m, 0.0, [[5.0, -9.4], [5.3, -8.8], [4.6, -8.0], [4.2, -7.4]], 8, Vector2.ONE, true)
	turn(m, 0.0, [[4.4, 3.4], [5.4, 3.8], [5.6, 4.3], [3.4, 6.0], [2.0, 7.4], [1.8, 8.4], [2.4, 8.8], [1.2, 9.6], [0.0, 9.8]], 8, Vector2.ONE, true)
	for i in 8:
		var o := Vector3.BACK.rotated(UP, TAU * i / 8.0)
		tb(m, [o * 4.4 + UP * -7.8, o * 4.5 + UP * 3.8], 0.34, {"sides": 7})
	surf(K(Color("#b8a878").lerp(g, 0.35), "gem"), 1, 8, func(u: float, v: float) -> Vector3:   # only the far panes
		return Vector3.BACK.rotated(UP, lerpf(PI * 0.5, PI * 1.5, v)) * 4.2 + UP * lerpf(-7.6, 3.6, u), 0.7, {"two": true, "flat": true, "front": false})
	flame(K(g if lit else Color("#f0a840"), "glow"), Vector3(0, -5.2, 0), 7.0)
	turn(K(Color("#d8c8a0")), 0.0, [[1.8, -8.0], [1.7, -5.4], [0.0, -5.2]], 14)
	ring(m, Vector3(0, -2.0, 0), UP, 4.5, 0.24, 6, 8)
	ring(m, Vector3(0, 12.0, 0), F, 2.3, 0.4, 8, 26)


## Grown rather than made: a cage of twigs round a light.
func fae_lantern() -> void:
	for i in 7:
		var o := func(turn_by: float, r: float, y: float) -> Vector3: return Vector3.BACK.rotated(UP, TAU * i / 7.0 + turn_by) * r + UP * y
		limb(A("wood"), [o.call(0.0, 0.6, -8.8), o.call(0.2, 5.4, -5.0), o.call(0.5, 5.2, 1.4), o.call(0.8, 0.8, 6.0)], [[0, 0.4], [0.5, 0.5], [1, 0.4]], {"lump": 0.14, "sides": 8})
	blob(GL(), Vector3(0, -2.0, 0), Vector3(2.2, 2.6, 2.2), 0.04)
	for s: float in [-1.0, 1.0]:
		leaf(GL(), Vector3(s * 0.8, -0.6, 1.6), Vector3(s, 0.9, 0.2), F, 3.2, 1.6, {"n": 5})
	limb(A("wood"), [Vector3(0, 5.6, 0), Vector3(-1.6, 8.6, 0), Vector3(1.0, 11.0, 0), Vector3(2.8, 9.0, 0), Vector3(1.4, 8.0, 0)], [[0, 0.8], [1, 0.12]], {"lump": 0.1})
	_leaves(K(Color("#5f9a3a")), [[Vector3(0, 6.0, 0.4), Vector3(1, 0.2, 0.5)], [Vector3(0, 6.0, 0.4), Vector3(-1, 0.1, 0.5)], [Vector3(0, 6.2, 0.2), Vector3(0.3, 0.3, 1)]], 4.6, 2.4)


func s_cage() -> void:
	var m := K(IRON.lightened(0.08), "metal")
	turn(m, 0.0, [[5.0, -9.0], [5.3, -8.4], [4.6, -7.8], [0.0, -7.7]], 8, Vector2.ONE, true)
	for i in 8:
		var o := Vector3.BACK.rotated(UP, TAU * i / 8.0)
		tb(m, [o * 4.4 + UP * -8.0, o * 4.9 + UP * -2.0, o * 4.2 + UP * 4.0, o * 0.8 + UP * 7.4], 0.4, {"sides": 7})
	for y: float in [-4.8, 0.2]:
		ring(m, Vector3(0, y, 0), UP, 4.85, 0.26, 6, 24)
	turn(m, 0.0, [[1.0, 6.8], [1.6, 7.4], [1.0, 8.2], [0.6, 9.0]], 14)
	ring(m, Vector3(0, 10.8, 0), F, 2.0, 0.42, 8, 24)
	at(Vector3(0, -2.4, 5.2), Basis(), func():
		plate(B("metal"), circle(Vector2.ZERO, 2.6, 26), 0.3, {"bev": 0.25})
		at(F * 0.4, Basis(), func(): _gate_mark(m, 0.95)))


func s_wick() -> void:
	var pewter := K(Color("#7e8490"), "metal")
	turn(pewter, 0.0, [[6.4, -7.6], [7.0, -7.2], [6.8, -6.6], [5.0, -6.8], [4.4, -7.0]], 32)
	tb(pewter, [Vector3(6.4, -7.2, 0), Vector3(9.4, -6.0, 0), Vector3(9.0, -8.6, 0), Vector3(6.6, -7.6, 0)], 0.42)
	surf(K(Color("#dccda4"), "gloss"), 18, 40, func(u: float, v: float) -> Vector3:
		var a := v * TAU
		var r := 3.5 + 0.9 * pow(1.0 - u, 3.0) + 0.45 * pow(maxf(0.0, sin(a * 3.0 + 0.8)), 4.0) * (1.0 - u * 0.3)
		return Vector3(sin(a) * r, lerpf(-7.0, 1.8, u) + (0.7 * sin(a * 2.0 + 1.0) if u > 0.9 else 0.0), cos(a) * r),
		func(u: float, _v: float) -> float: return 0.72 + 0.3 * u, {"wrap": true, "cap": true})
	tb(K(VOID), [Vector3(0, 1.4, 0), Vector3(0.2, 3.0, 0), Vector3(0.7, 3.8, 0)], 0.24)
	flame(GL(), Vector3(0.3, 3.0, 0.2), 6.6)


func s_orb() -> void:
	var m := A("metal")
	var c := Vector3(0, 2.0, 0)
	blob(K(c1.lerp(g, 0.35), "gem"), c, Vector3.ONE * 6.6, 0.0, 1.0, 0.85, 24, 34)
	for k in 3:   # what swims inside
		var pts := []
		for i in 9:
			var a := -1.1 + i * 0.27 + k * 0.1
			var y := 0.55 * sin(i * 0.8 + k * 2.2) + (k - 1) * 0.35
			var q := sqrt(maxf(0.05, 1.0 - y * y))
			pts.append(c + Vector3(sin(a) * q, y, cos(a) * q).normalized() * 6.55)
		tb(GL(), pts, [[0, 0.03], [0.4, 0.4 - k * 0.1], [1, 0.03]], {"sides": 6, "steps": 3})
	turn(m, 0.0, [[5.4, -9.4], [5.8, -8.9], [4.8, -8.0], [3.0, -7.2], [2.6, -6.2], [3.6, -5.0], [4.6, -3.9], [4.2, -3.8]], 26)
	for i in 5:
		var o := Vector3.BACK.rotated(UP, TAU * i / 5.0 + 0.3)
		limb(m, [o * 3.6 + UP * -5.6, o * 6.6 + UP * -3.0, o * 7.0 + UP * 0.8, o * 6.4 + UP * 3.4], [[0, 0.8], [0.6, 0.55], [1, 0.05]], {"sides": 8, "tone0": 0.85})
	ball(K(Color.WHITE, "gloss"), Vector3(-2.6, 5.2, 5.2), 0.9, 10, Vector3(1.3, 0.7, 0.4), HI)


## A colossus's stone eye, still looking.
func relic_sunken_eye() -> void:
	at(Vector3.ZERO, turnm(0.05, 0.3, 0), func():
		blob(K(Color("#a88a58")), Vector3.ZERO, Vector3(8.4, 7.6, 6.4), 0.05, 1.8, 0.85, 20, 28)
		at(F * 5.6, turnm(PI * 0.5), func():
			turn(K(GOLD, "metal"), 0.0, [[4.8, -0.6], [5.0, 0.4], [4.4, 1.0], [3.9, 0.7]], 34)
			turn(K(Color("#c07a22"), "gem"), 0.0, [[4.0, 0.7], [2.6, 1.3], [1.6, 1.4]], 34)
			turn(GL(), 0.0, [[1.6, 1.4], [0.8, 1.7], [0.0, 1.8]], 24)))


# --- the Wanderer's Chessmen -------------------------------------------------------------------

func _chess_foot(k: String, h: float) -> void:
	turn(k, 0.0, [[5.0, -9.4], [5.2, -8.8], [4.6, -7.9], [4.8, -7.4], [3.6, -6.4], [2.5, -4.6], [1.9, -1.4], [1.75, h - 1.2], [2.2, h - 0.6]], 30)
	turn(B("gloss"), 0.0, [[4.72, -8.0], [4.9, -7.7], [4.72, -7.4]], 30)
	turn(k, 0.0, [[2.2, h - 0.6], [3.2, h - 0.2], [3.2, h + 0.2], [2.2, h + 0.7]], 28)


func s_chess() -> void:
	chess_mire_pawn()


func chess_mire_pawn() -> void:
	var k := A("gloss")
	_chess_foot(k, 1.6)
	blob(k, Vector3(0, 5.0, 0), Vector3.ONE * 3.2, 0.03)
	moss(K(Color("#5c7a4a"), "fur"), [Vector3(-3.0, -8.2, 3.2), Vector3(-1.8, -8.8, 4.2), Vector3(1.0, 7.6, 1.2)], 0.8)


func chess_vale_knight() -> void:
	var k := A("gloss")
	_chess_foot(k, -2.5)
	at(Vector3(0, -2.0, 0), turnm(0, -0.5, 0), func():
		limb(k, [Vector3(-0.8, 0, 0), Vector3(-1.6, 3.8, 0), Vector3(0.4, 7.4, 0), Vector3(1.4, 8.6, 0)], [[0, 2.7], [0.5, 2.3], [1, 1.9]], {"sides": 16, "sq": Vector2(0.72, 1.1), "tone0": 0.85})
		limb(k, [Vector3(0.2, 8.6, 0), Vector3(3.0, 7.2, 0), Vector3(5.0, 4.6, 0)], [[0, 2.1], [0.5, 1.55], [0.85, 1.25], [1, 0.9]], {"sides": 14, "sq": Vector2(0.72, 1.0), "tone0": 0.9})
		both_z(func():
			leaf(k, Vector3(0.0, 10.2, 0.8), Vector3(-0.2, 1, 0.25), Vector3(0.6, 0, 1), 2.4, 1.3, {"n": 5, "th": 0.1})
			ball(K(INK), Vector3(2.0, 8.0, 1.35), 0.36, 9)
			ball(K(INK), Vector3(4.9, 5.0, 0.78), 0.22, 7)
			for i in 7:   # mane
				leaf(k, Vector3(-0.2 - i * 0.45 + 0.05 * i * i, 10.0 - i * 1.35, 0.35), Vector3(-1, -0.7, 0.35), F, 2.6, 1.3, {"n": 5, "curl": -0.1, "col": grey(0.8 + 0.12 * (i % 2))})))


func chess_highland_rook() -> void:
	var k := A()
	turn(k, 0.0, [[5.0, -9.4], [5.2, -8.8], [4.6, -7.9], [4.8, -7.4], [3.9, -6.4], [3.3, -4.0], [3.1, 3.6], [3.5, 4.4], [4.5, 5.2], [4.5, 6.2], [3.4, 6.2], [3.3, 5.6], [0.0, 5.5]], 30)
	for i in 6:
		var a := TAU * i / 6.0
		at(Vector3.BACK.rotated(UP, a), Basis(UP, a), func():
			box(k, Vector3(0, 7.0, 2.95), Vector3(2.4, 2.0, 1.2), 0.2)
			at(Vector3(0, 0.6, 2.2), Basis(), func(): plate(K(VOID), shape([Vector3(-0.5, -1.2, 1), Vector3(0.5, -1.2, 1), Vector2(0.5, 0.6), Vector3(0, 1.3, 1), Vector2(-0.5, 0.6)]), 0.12)))
	for i in 15:
		var a := i * 1.26
		ink(K(c1.darkened(0.35)), [Vector3.BACK.rotated(UP, a) * 3.3 + UP * (-4.4 + (i % 5) * 1.7), Vector3.BACK.rotated(UP, a + 0.35) * 3.3 + UP * (-4.4 + (i % 5) * 1.7)], 0.2)


func chess_deepwood_rook() -> void:
	chess_highland_rook()
	moss(K(Color("#5c7a3a"), "fur"), [Vector3(-0.8, -0.2, 3.3), Vector3(2.6, 6.4, 3.2), Vector3(-2.8, 6.2, 3.4), Vector3(-3.4, -7.6, 3.4), Vector3(3.6, -8.2, 3.0)], 0.85)


func chess_badlands_bishop() -> void:
	_bishop(A())


func chess_shimmer_bishop() -> void:
	_bishop(A("gem"))


func _bishop(k: String) -> void:
	_chess_foot(k, 2.0)
	turn(k, 0.0, [[1.9, 2.6], [3.0, 4.0], [3.1, 5.6], [2.4, 7.6], [1.2, 9.2], [0.5, 9.8]], 26)
	ball(k, Vector3(0, 10.3, 0), 0.85, 14)
	at(Vector3(0.9, 6.4, 0.6), turnm(0, 0, -0.65), func(): box(K(c1.darkened(0.65)), Vector3.ZERO, Vector3(0.42, 4.0, 5.2), 0.05))


func chess_frost_queen() -> void:
	var k := A("gem")
	_chess_foot(k, 2.8)
	turn(k, 0.0, [[1.8, 3.4], [2.4, 5.0], [3.5, 7.2], [3.3, 7.6], [2.0, 7.2], [0.0, 7.4]], 26)
	for i in 8:
		var o := Vector3.BACK.rotated(UP, TAU * i / 8.0)
		crystal(k, o * 3.1 + UP * 7.0, o * 0.35 + UP, 3.0, 0.6)
	ball(B("gem"), Vector3(0, 8.6, 0), 1.3, 16)


func chess_ashen_king() -> void:
	var k := A("gloss")
	_chess_foot(k, 2.8)
	turn(k, 0.0, [[1.8, 3.4], [2.4, 5.0], [3.2, 6.8], [3.4, 7.4], [2.6, 7.6], [0.0, 7.7]], 26)
	for i in 6:
		flame(B("glow"), Vector3.BACK.rotated(UP, TAU * i / 6.0) * 2.7 + UP * 7.2, 3.2)
	tb(k, [Vector3(0, 7.4, 0), Vector3(0, 12.2, 0)], 0.5)
	tb(k, [Vector3(-1.5, 10.6, 0), Vector3(1.5, 10.6, 0)], 0.46)


## The whole set out on its board, one piece from each region.
func s_chessboard() -> void:
	at(Vector3(0, -1.8, 0), turnm(0.55, 0.55, 0), func():
		loft(K(Color("#5e3a20"), "wood"), [[-1.4, 0, 0, 10.0, 10.0], [-1.1, 0, 0, 10.3, 10.3], [0.0, 0, 0, 10.3, 10.3], [0.3, 0, 0, 9.9, 9.9]], 32, 14.0)
		for i in 64:
			var x := i % 8
			var z := i / 8
			box(K(Color("#c8b382") if (x + z) % 2 else Color("#4a3228"), "gloss"), Vector3(-7.7 + x * 2.2, 0.42, -7.7 + z * 2.2), Vector3(2.16, 0.3, 2.16), 0.06, 1, grey(rng.randf_range(0.8, 0.95)))
		var own := [id, c1, c2]
		for m: Array in [["chess_vale_knight", "#dcd0ae", "#8a6a3a", 1, 6], ["chess_deepwood_rook", "#6a4a2e", "#2c4a1f", 6, 5], ["chess_frost_queen", "#a8d0e8", "#7ab0d8", 3, 2], ["chess_badlands_bishop", "#c88a62", "#a06a4a", 5, 0],
				["chess_mire_pawn", "#46583a", "#a8c8a0", 2, 4], ["chess_ashen_king", "#4a4060", "#ff7a2a", 4, 5], ["chess_shimmer_bishop", "#a898dc", "#8f7ed0", 6, 2], ["chess_highland_rook", "#8a8478", "#5a544a", 0, 3]]:
			id = m[0]
			c1 = Color(m[1])
			c2 = Color(m[2])
			at(Vector3(-7.7 + int(m[3]) * 2.2, 3.4, -7.7 + int(m[4]) * 2.2), Basis().scaled(Vector3.ONE * 0.31), Callable(self, id))
		id = own[0]
		c1 = own[1]
		c2 = own[2])


# --- supplies ------------------------------------------------------------------------------------

func s_bread() -> void:
	at(Vector3.ZERO, turnm(0.35, 0.4, 0.05), func():
		surf(A(), 26, 34, func(u: float, v: float) -> Vector3:
			var x := lerpf(-9.2, 9.2, u)
			var w := sqrt(maxf(0.0, 1.0 - pow(x / 9.2, 2.0)))
			var y := sin(v * TAU) * 4.8 * pow(w, 0.8)
			return Vector3(x, y * (0.45 if y < 0.0 else 1.0), cos(v * TAU) * 5.4 * pow(w, 0.75)),
			func(u: float, v: float) -> float: return 0.62 + 0.42 * maxf(0.0, sin(v * TAU)) + 0.35 * ns(Vector3(u * 5.0, v * 5.0, 0)), {"wrap": true})
		for i in 4:   # slashes, pale inside
			var x := -5.0 + i * 3.4
			var w := sqrt(1.0 - pow(x / 9.2, 2.0))
			limb(K(Color("#dcbc80")), [Vector3(x + 1.2, 4.1 * w, -2.6), Vector3(x, 4.9 * w, 0.2), Vector3(x - 1.2, 4.0 * w, 2.9)], [[0, 0.06], [0.5, 0.75], [1, 0.06]], {"sides": 8, "lump": 0.1})
		for i in 26:
			var x := rng.randf_range(-7, 7)
			var a := rng.randf_range(-1.0, 1.0)
			var w := sqrt(1.0 - pow(x / 9.2, 2.0))
			ball(K(Color("#e0d0a8")), Vector3(x, cos(a) * 4.85 * pow(w, 0.8) + 0.1, sin(a) * 5.4 * pow(w, 0.75)), 0.17, 5))


## Three arrows, points up, tied with twine.
func s_arrows() -> void:
	for i in 3:
		at(Vector3((i - 1) * 0.5, 0, (1 - absi(i - 1)) * 0.9), turnm(0, 0.5 * i, (1 - i) * 0.3), func():
			limb(A(), [UP * -11.0, UP * 9.0], [[0, 0.36], [1, 0.32]], {"sides": 8})
			spike(K(Color("#8b909c"), "metal"), UP * 8.6, UP, 3.4, 1.0, 4)
			ring(K(TWINE), UP * 8.5, UP, 0.42, 0.16, 6, 14)
			ring(K(TWINE), UP * -4.6, UP, 0.42, 0.14, 6, 14)
			for v in 3:
				var o := Vector3.BACK.rotated(UP, TAU * v / 3.0 + 0.4)
				var side := UP.cross(o)
				plate_vane(B() if v > 0 else K(Color("#a8202e")), o, side))
	ring(K(TWINE), Vector3(0, 0.3, 0.3), UP, 1.35, 0.3, 7, 24)
	ring(K(TWINE), Vector3(0, -0.4, 0.3), UP, 1.35, 0.3, 7, 24)


## One feather of an arrow: standing out from the shaft along `o`.
func plate_vane(key: String, o: Vector3, side: Vector3) -> void:
	for s: float in [-1.0, 1.0]:
		surf(key, 8, 3, func(u: float, v: float) -> Vector3:
			var wide := 1.7 * pow(1.0 - u, 0.5) * minf(1.0, 0.55 + u * 4.0)
			return UP * lerpf(-10.4, -4.8, u) + o * (0.3 + wide * v) + side * s * 0.07 * (1.0 - v),
			func(u: float, _v: float) -> float: return 0.8 + 0.12 * sin(u * 40.0), {"front": false, "flip": s > 0.0})


## Waxed cloth, dried meat, an apple.
func s_bundle() -> void:
	at(Vector3.ZERO, turnm(0.3, 0.45, 0), func():
		surf(B(), 16, 44, func(u: float, v: float) -> Vector3:
			var a := v * TAU
			var y := lerpf(-4.6, 4.2, u)
			var sq := pow(maxf(0.02, 1.0 - pow(absf(y) / 5.0, 4.0)), 0.35)
			var d := Vector3(signf(sin(a)) * sqrt(absf(sin(a))), 0, signf(cos(a)) * sqrt(absf(cos(a))))
			return d * Vector3(8.0, 1, 5.4) * sq + UP * (y + 0.35 * sin(a * 7.0 + u * 5.0)) + d * 0.35 * sin(a * 9.0 + u * 8.0),
			func(u: float, v: float) -> float: return 0.78 + 0.16 * sin(v * TAU * 9.0 + u * 8.0) + 0.1 * u, {"wrap": true, "cap": true})
		for x: float in [-3.6, 3.8]:
			tb(K(TWINE), [Vector3(x, -4.7, 0), Vector3(x, -3.0, 5.9), Vector3(x, 2.6, 5.9), Vector3(x, 4.8, 0), Vector3(x, 2.6, -5.9)], 0.32)
		tb(K(TWINE), [Vector3(-8.4, 0, 0.6), Vector3(-3.6, 0.4, 6.0), Vector3(3.8, 0.4, 6.0), Vector3(8.4, 0, 0.6)], 0.32)
		for i in 3:
			limb(K(Color("#7a3424"), "gloss"), [Vector3(-6.0 + i * 2.2, 4.0, 1.4 - i), Vector3(-6.4 + i * 2.4, 7.0, 1.2 - i), Vector3(-5.6 + i * 2.6, 9.2, 0.6 - i)], [[0, 1.1], [0.5, 1.2], [1, 0.7]], {"lump": 0.2, "sq": Vector2(0.4, 1.0)})
		at(Vector3(4.4, 4.0, 0.6), Basis(), func():
			turn(K(Color("#a8302a"), "gloss"), 0.0, [[0.8, 0.0], [2.4, 0.5], [3.1, 2.4], [2.8, 4.0], [1.6, 4.8], [0.3, 4.2]], 24)
			tb(K(WOOD), [Vector3(0, 4.2, 0), Vector3(0.4, 6.0, 0)], 0.2)
			leaf(K(Color("#5a8a34")), Vector3(0.2, 5.2, 0), Vector3(1, 0.5, 0.4), F, 2.4, 1.3, {"n": 5})))


func s_spool() -> void:
	at(Vector3.ZERO, turnm(0.2, 0, 0.22), func():
		for y: float in [-8.6, 6.8]:
			turn(K(WOOD, "wood"), y, [[5.6, 0.0], [6.0, 0.4], [6.0, 1.2], [5.4, 1.7], [2.0, 1.8]], 30)
		surf(A("gloss"), 96, 20, func(u: float, v: float) -> Vector3:
			var r := 4.5 + 0.7 * sin(u * PI) + 0.17 * sin((u * 24.0 + v) * TAU)
			return Vector3(sin(v * TAU) * r, lerpf(-6.9, 6.9, u), cos(v * TAU) * r), func(u: float, v: float) -> float: return 0.76 + 0.2 * sin((u * 24.0 + v) * TAU), {"wrap": true})
		tb(A("gloss"), [Vector3(3.0, 3.0, 4.0), Vector3(6.8, 0.6, 5.2), Vector3(8.4, -4.2, 4.0), Vector3(6.6, -9.0, 4.6)], 0.17, {"sides": 6})
		if lit:
			for i in 6:
				ball(GL(), Vector3(4.4 + i * 0.6, 2.0 - i * 1.7, 4.8 + 0.4 * sin(i)), 0.3, 8, Vector3.ONE, HI))
