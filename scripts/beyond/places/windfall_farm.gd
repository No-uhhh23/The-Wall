extends "res://scripts/beyond/places/stead.gd"
## Windfall Farm: one night the wind laid the whole orchard down. The trees went on
## bearing where they fell, so the farmer propped them up on crutches and got rid of
## the ladder. Pay in the box.

const TREES := [[Vector2(-14.0, -13.0), 1.00], [Vector2(-15.0, -5.0), 0.90], [Vector2(-14.5, 3.0), 1.06], [Vector2(-15.0, 11.0), 0.94], [Vector2(-3.5, -15.0), 0.86], [Vector2(-3.0, 9.5), 1.02], [Vector2(-2.5, 16.5), 0.88]]
const WIND := 14.0      # degrees: they all lie the same way, near enough

var _paid := -1.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.50, 0.47, 0.40), "stone_b": Color(0.38, 0.36, 0.32), "stone_c": Color(0.60, 0.56, 0.47), "moss_color": Color(0.28, 0.36, 0.11)}


func draw() -> void:
	for t: Array in TREES:
		_tree(t[0], t[1])
	_house()
	_press(k._at(3.4, 3.4))
	_hives(k._at(1.0, -9.0))
	_cart(k._at(-7.0, -1.0), 24.0)
	k._scarecrow(k._at(-9.0, 7.0))
	# baskets where the boughs hang over them; the last one tipped
	for q: Array in [[-9.2, -11.2], [-9.4, -3.4], [-8.6, 12.4], [1.6, 11.4]]:
		Kit.TownWares.basket(k.fine, k._at(q[0], q[1]), "apples", rng, 1.25)
	k.stones.pave(range(17).map(func(i: int) -> Vector2: return Vector2(9.6 - i * 0.35, -1.6 + i * 1.35)), func(_t: float) -> float: return 1.7, func(t: float) -> float: return 0.1 + 0.65 * t)
	k.stones.wall(range(12).map(func(i: int) -> Vector2: return Vector2(-19.0 + 0.8 * sin(i * 0.6), -17.0 + i * 3.1)), func(t: float) -> float: return 1.0 - 0.75 * smoothstep(0.45, 0.6, t) * (1.0 - smoothstep(0.6, 0.75, t)), k.tm, "stone_moss")
	k.weeds(k._at(-8, 0), 11.0, 26)


## Its root-plate stands up like a hand; the trunk lies on crutches; every bough that was
## a side bough has become a little tree of its own.
func _tree(at: Vector2, s: float) -> void:
	k.into(k._at(at.x, at.y), -WIND + rng.randfn(0, 5.0))
	var line := [Vector3(-0.1, 0.95, 0), Vector3(1.6, 1.05, 0.10), Vector3(3.4, 0.95, -0.12), Vector3(5.2, 1.15, 0.05), Vector3(6.8, 1.75, 0.22), Vector3(7.9, 2.75, 0.10)].map(func(p: Vector3) -> Vector3: return p * s)
	k.tm.tube(line, [0.42 * s, 0.36 * s, 0.31 * s, 0.25 * s, 0.17 * s, 0.07 * s], "great_bark", 11)
	k.pole_shape(line[0], line[3], 0.34 * s)
	k.tm.blob(Vector3(-0.35, 0.75, 0) * s, Vector3(0.45, 1.25, 1.35) * s, "leather_dark", 11, 7)      # earth held in the roots
	for i in 15:
		var a := TAU * i / 15.0 + rng.randf() * 0.3
		var l := rng.randf_range(1.2, 2.0) * s
		var out_ := Vector3(-0.35 - rng.randf() * 0.5, 0, 0)
		var q := Vector3(0, sin(a), cos(a))
		if q.y < -0.35:
			q.y = -0.35
		k.tm.tube([Vector3(0.0, 0.9, 0) * s, Vector3(-0.25, 0.9, 0) * s + q * l * 0.5, Vector3(-0.4, 0.9, 0) * s + q * l * 0.85 + out_ * 0.4, Vector3(-0.5, 0.85, 0) * s + q * l + out_], [0.20 * s, 0.13 * s, 0.07 * s, 0.015], "great_bark", 7)
	for x: float in [2.3, 4.6]:      # crutches, padded with sacking where they take the weight
		for sz: float in [-1.0, 1.0]:
			k.pole(Vector3(x * s + 0.1, -0.4, sz * 0.75), Vector3(x * s, 1.15 * s, -sz * 0.12), 0.075, 0.065, "timber_old", null, 7)
		k.tm.tube([Vector3(x * s - 0.22, 0.98 * s, 0), Vector3(x * s + 0.22, 0.98 * s, 0)], [0.39 * s, 0.38 * s], "sackcloth", 10, true)
	var boughs := [[1, 0.25, 2.2], [2, -0.35, 2.8], [2, 0.45, 2.3], [3, 0.1, 2.9], [3, -0.6, 2.0], [4, 0.5, 2.0], [5, 0.0, 1.0]]
	for b: Array in boughs:
		var foot: Vector3 = line[b[0]]
		var up := Vector3(rng.randf_range(-0.1, 0.35), 1.0, b[1]).normalized()
		var l: float = float(b[2]) * s * rng.randf_range(0.9, 1.1)
		var knee := foot + up * l * 0.5 + Vector3(0.12, 0, float(b[1]) * 0.3)
		var top := foot + up * l + Vector3(0, 0, -float(b[1]) * 0.1)
		k.tm.tube([foot, knee, top], [0.13 * s, 0.085 * s, 0.03], "great_bark", 7)
		for i in 5:
			var t := 0.45 + 0.14 * i
			var p := (knee.lerp(top, (t - 0.45) / 0.55) if i else knee) + Vector3(rng.randfn(0, 0.42), rng.randfn(0.0, 0.16), rng.randfn(0, 0.42)) * s
			k.tm.tube([foot.lerp(top, t), p], [0.035, 0.012], "great_bark", 4)
			k.tm.herb("bush", p - Vector3(0, 0.28, 0), rng.randf_range(1.35, 1.9) * s, rng.randf() * TAU, Color(0.93, 0.80, 0.66))
			if i % 2 == 0:
				for j in 2:
					var a := p + Vector3(rng.randfn(0, 0.24), -0.14 - 0.12 * j, rng.randfn(0, 0.24))
					k.fine.tube([a + Vector3(0, 0.16, 0), a], [0.006, 0.006], "wood_dark", 3)
					k.fine.blob(a - Vector3(0, 0.05, 0), Vector3(0.072, 0.066, 0.072), "apple" if (i + j) % 3 else "apple_green", 9, 6)
	for i in 9:      # windfalls
		var p := k.here(Vector3(rng.randf_range(0.8, 7.5) * s, 0, rng.randfn(0, 1.1)))
		p = k.tm.xf.affine_inverse() * k._at(p.x, p.z, 0.05)
		k.fine.blob(p, Vector3(0.072, 0.066, 0.072), "apple", 8, 5)
	k.out()


func _house() -> void:
	var at := k._at(10.5, -6.5)
	k.cottage(at, -38.0, 9.4, 5.6, 2.7, {"wall": "boards", "key": "boards_barn", "roof": "shingle_moss", "rise": 3.3, "over": 0.7, "door": -1.4, "windows": [-3.4, 1.2, 3.2], "sag": 0.26, "chimney": 3.3, "chimney_key": "stone_cut", "shutters": "limewash", "door_key": "boards_green"})
	var y := k._span(at, 10.0, 6.2, -38.0).y + 0.10
	k.into(Vector3(at.x, y, at.z), -38.0)
	for x: float in [-4.62, 4.62]:
		k.board(Vector3(x, 0, 2.88), Vector3(x, 2.7, 2.88), 0.22, 0.06, Vector3(0, 0, 1), "limewash")
	k._decking(-4.7, 4.7, 0.10, 2.9, 4.6, "boards_grey", 0.05)      # a porch to sit on and look at the damage
	k._box_shape(Vector3(0, 0.0, 3.75), Vector3(9.4, 0.22, 1.7), "wood")
	for i in 5:
		var x := -4.5 + i * 2.25
		k.pole(Vector3(x, -0.7, 4.45), Vector3(x, 2.25, 4.45), 0.09, 0.08, "limewash", null, 8, 0.0)
		k.board(Vector3(x - 0.42, 2.18, 4.45), Vector3(x, 1.80, 4.47), 0.09, 0.06, Vector3(0, 0, 1), "limewash")
		if i > 0:
			k.board(Vector3(x + 0.42 if i < 4 else x - 0.42, 2.18, 4.45), Vector3(x, 1.80, 4.47), 0.09, 0.06, Vector3(0, 0, 1), "limewash")
	k.pole(Vector3(-4.7, 2.28, 4.45), Vector3(4.7, 2.28, 4.45), 0.09, 0.09, "timber_old", null, 8, 0.0)
	for i in 26:      # the porch's own roof, a board for every hand's breadth
		var x := -4.8 + i * 0.384
		k.board(Vector3(x, 2.75, 2.75), Vector3(x, 2.32, 4.95), 0.37, 0.05, Vector3(0, 1, 0.2), "shingle_moss")
	TownFurniture.chair(k.tm, Vector3(2.2, 0.12, 3.7), 180.0)
	TownFurniture.barrel(k.fine, Vector3(4.1, 0.12, 3.5))
	Kit.TownWares.broom(k.fine, Vector3(-4.2, 0.12, 3.15), 0.0)
	Kit.TownWares.boots(k.fine, Vector3(-2.3, 0.14, 3.3), 10.0)
	Kit.TownWares.basket(k.fine, Vector3(0.3, 0.12, 3.4), "apples", rng, 1.1)
	for i in 5:      # rings of apple, drying on a string under the eave
		var x := -3.6 + i * 1.7
		k.strung(Vector3(x - 0.7, 2.15, 4.3), Vector3(x + 0.7, 2.15, 4.3), 0.16, 8, func(_j: int, p: Vector3) -> void:
			k.fine.blob(p, Vector3(0.012, 0.055, 0.055), "parchment", 8, 4))
	TownFurniture.lantern(k.tm, Vector3(-0.2, 2.12, 4.3), "lantern", 1.0)
	k.lights.append([k.here(Vector3(-0.2, 1.6, 4.9)), Color(1.0, 0.70, 0.40), 8.0, 1.5])
	k.out()


## Two posts, a wooden screw as thick as a leg, and what runs out at the bottom.
func _press(c: Vector3) -> void:
	k.into(c, 30.0)
	for sx: float in [-1.0, 1.0]:
		k.pole(Vector3(sx * 0.95, -0.5, 0), Vector3(sx * 0.95, 2.6, 0), 0.15, 0.14, "timber_old", null, 8, 0.0)
		k.pole(Vector3(sx * 0.95, -0.1, 0.75), Vector3(sx * 0.95, 0.9, 0.05), 0.08, 0.08, "timber_old", null, 7, 0.0)
	k.board(Vector3(-1.25, 2.45, 0), Vector3(1.25, 2.45, 0), 0.34, 0.42, Vector3(0, 0, 1), "timber_old")
	k.board(Vector3(-1.2, 0.45, 0), Vector3(1.2, 0.45, 0), 1.3, 0.14, Vector3(0, 1, 0), "timber_old")
	k.tm.lathe(Vector3(0, 0.52, 0), [Vector2(0.55, 0), Vector2(0.55, 0.75), Vector2(0.50, 0.75), Vector2(0.50, 0.62), Vector2(0, 0.62)], 18, "boards_grey")
	for y: float in [0.62, 0.92, 1.18]:
		k.tm.lathe(Vector3(0, y, 0), [Vector2(0.552, 0), Vector2(0.572, 0.01), Vector2(0.572, 0.05), Vector2(0.552, 0.06)], 18, "iron_rust")
	k.tm.lathe(Vector3(0, 1.14, 0), [Vector2(0.48, 0), Vector2(0.48, 0.12), Vector2(0.16, 0.14), Vector2(0.16, 0.3)], 14, "timber_old")
	var screw := []
	for i in 14:
		screw.append_array([Vector2(0.10, i * 0.13), Vector2(0.145, i * 0.13 + 0.05), Vector2(0.10, i * 0.13 + 0.11)])
	k.tm.lathe(Vector3(0, 1.3, 0), screw, 12, "timber_old")
	k.pole(Vector3(-1.25, 1.95, 0.35), Vector3(1.25, 1.95, -0.35), 0.05, 0.045, "timber_old", null, 7, 0.0)
	k._box_shape(Vector3(0, 0.9, 0), Vector3(2.0, 2.0, 1.2), "wood")
	Kit.TownWares.bucket(k.fine, Vector3(0.0, 0.0, 0.95), true)
	k.out()
	for i in 3:
		TownFurniture.barrel(k.fine, c + Vector3(1.9 + 0.1 * i, k._g(c.x + 1.9, c.z - 0.7 + i * 0.95) - c.y, -0.7 + i * 0.95), i != 1)


## Straw skeps on a bench under a lean-to, and one empty place where a swarm has left.
func _hives(c: Vector3) -> void:
	k.into(c, 10.0)
	k.board(Vector3(-2.4, 0.62, 0), Vector3(2.4, 0.62, 0), 0.75, 0.08, Vector3(0, 1, 0), "boards_grey")
	for x: float in [-2.1, 0.0, 2.1]:
		k.pole(Vector3(x, -0.5, 0.25), Vector3(x, 0.6, 0.2), 0.07, 0.07, "timber_old", null, 7)
		k.pole(Vector3(x, -0.5, -0.35), Vector3(x, 1.95, -0.4), 0.07, 0.06, "timber_old", null, 7)
	for i in 14:
		k.board(Vector3(-2.6 + i * 0.4, 2.05, -0.62), Vector3(-2.6 + i * 0.4, 1.72, 0.62), 0.38, 0.05, Vector3(0, 1, 0.2), "boards_grey")
	for i in 5:
		if i == 3:
			continue
		var p := Vector3(-1.9 + i * 0.95, 0.66, 0.02)
		var prof := []
		for j in 9:      # rope upon rope of straw
			var r := 0.31 * sqrt(maxf(1.0 - pow(j / 8.6, 2.6), 0.0))
			prof.append_array([Vector2(r, j * 0.062), Vector2(r + 0.022, j * 0.062 + 0.03)])
		prof.append(Vector2(0, 0.57))
		k.tm.lathe(p, prof, 14, "straw")
		k.tm.box(p + Vector3(0, 0.05, 0.32), Vector3(0.12, 0.06, 0.05), "ancient_dark", Vector3.ZERO, false)
		for j in 6:
			k.fine.blob(p + Vector3(rng.randfn(0, 0.22), 0.25 + rng.randfn(0.0, 0.2), 0.45 + rng.randf() * 0.3), Vector3(0.016, 0.012, 0.022), "gold", 5, 3)
	k.out()
	for i in 12:
		k.tm.herb(["daisy", "meadow", "bells"][i % 3], k._at(c.x - 2.8 + i * 0.5, c.z + 1.2 + 0.5 * sin(i * 2.0)), 0.8, i * 1.3, TownMesh.Herbs.petal(rng))


func _cart(c: Vector3, yaw: float) -> void:
	k.into(c, yaw)
	k.tm.push(Transform3D(Basis(Vector3.BACK, -0.16), Vector3(0, 0.85, 0)))
	for i in 5:
		k.board(Vector3(-1.4, 0, -0.52 + i * 0.26), Vector3(1.4, 0, -0.52 + i * 0.26), 0.25, 0.06, Vector3.UP, "boards_blue")
	for sz: float in [-1.0, 1.0]:
		for j in 2:
			k.board(Vector3(-1.4, 0.18 + j * 0.24, sz * 0.70), Vector3(1.4, 0.18 + j * 0.24, sz * 0.70), 0.22, 0.05, Vector3(0, 0, sz), "boards_blue")
		k.pole(Vector3(1.3, -0.05, sz * 0.5), Vector3(3.3, -0.15, sz * 0.42), 0.055, 0.045, "timber_old", null, 7)
	for i in 130:      # a load of them
		var u := rng.randf_range(-1.0, 1.0)
		var v := rng.randf_range(-1.0, 1.0)
		k.fine.blob(Vector3(u * 1.25, 0.12 + 0.62 * (1.0 - u * u) * (1.0 - v * v) + 0.12, v * 0.6), Vector3(0.075, 0.07, 0.075), "apple" if i % 5 else "apple_green", 7, 5)
	k.tm.box(Vector3(0, 0.26, 0), Vector3(2.5, 0.42, 1.2), "apple", Vector3.ZERO, false)
	k.tm.pop()
	for sz: float in [-0.9, 0.9]:
		k._wheel(Vector3(-0.2, 0.68, sz), 0.68)
	k._box_shape(Vector3(0, 0.8, 0), Vector3(2.8, 1.0, 1.6), "wood")
	k.out()


func dress() -> void:
	# the honesty box, on the post by the path
	var b := k._at(5.8, 8.6)
	piece("Box", b, func() -> void:
		k.pole(Vector3(0, -0.5, 0), Vector3(0, 1.05, 0), 0.07, 0.06, "timber_old", null, 7)
		k.tm.box(Vector3(0, 1.2, 0), Vector3(0.42, 0.30, 0.30), "boards_green", Vector3.ZERO, false)
		k.tm.box(Vector3(0, 1.37, 0), Vector3(0.50, 0.05, 0.38), "timber_old", Vector3.ZERO, false)
		k.tm.box(Vector3(0, 1.40, 0), Vector3(0.14, 0.02, 0.03), "ink", Vector3.ZERO, false)
		Kit.TownWares.apple(k.tm, Vector3(0.14, 1.40, 0.08)), 200.0)
	use_spot(b + Vector3(0, 1.0, 0.4), 2.2, func() -> String: return "" if _paid >= 0.0 else "Look in the box", func() -> void:
		_paid = 0.0
		sound("lid", b + Vector3(0, 1.2, 0), -10.0, 1.1, 14.0)
		say("Eleven coins, a button, a tooth, and a slate: Take what has fallen. Leave what you can. If you have nothing, look behind the hives.", 7.0))
	chest(k._at(0.4, -11.0), 3, 170.0)
