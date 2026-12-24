extends "res://scripts/beyond/small_places.gd"
## The carpentry of Halfwater (halfwater.gd): five houses on piles over the lake, the square between
## them, walks of odd planks and a ramp down to the boats. All in the village's own space: -Z ashore,
## y = 0 on the lake bed in the middle. Everything here may run on a worker.

var water := 0.0                 # the lake's surface
var deck := 0.0                  # and the square's boards
var lamps: Array = []            # where lanterns hang, for the ones below


func village() -> void:
	water = -at.origin.y
	deck = water + 1.55
	_square()
	# house: middle of the deck, the way its door looks (degrees), size, roof
	_house(Vector3(-12.2, deck + 0.15, -7.0), -90.0, Vector3(5.6, 2.85, 4.2), "thatch", 0)
	_house(Vector3(12.6, deck - 0.1, -4.4), 90.0, Vector3(5.2, 2.8, 4.0), "shingle_moss", 1)
	_house(Vector3(-13.4, deck + 0.3, 8.2), -90.0, Vector3(5.0, 2.95, 4.4), "shingle_moss", 2)
	_house(Vector3(13.2, deck + 0.1, 9.0), 90.0, Vector3(5.8, 2.8, 4.2), "thatch", 3)
	_house(Vector3(-5.4, deck + 0.45, 19.4), 0.0, Vector3(7.6, 3.1, 5.0), "thatch", 4)
	_walk(Vector3(-5.4, deck, -1.6), Vector3(-8.95, deck + 0.15, -5.8), 1.5, 0)
	_walk(Vector3(5.4, deck, -1.0), Vector3(9.45, deck - 0.1, -3.6), 1.5, 0)
	_walk(Vector3(-5.4, deck, 2.8), Vector3(-10.05, deck + 0.3, 7.0), 1.5, 1)
	_walk(Vector3(5.4, deck, 2.6), Vector3(9.95, deck + 0.1, 7.7), 1.5, -1)
	_walk(Vector3(-2.2, deck, 4.4), Vector3(-4.7, deck + 0.45, 15.75), 1.7, 1)
	_walk(Vector3(2.8, deck, 4.4), Vector3(6.0, deck, 19.0), 1.6, -1)
	_bell_stage(Vector3(6.6, deck, 21.4))
	_ashore()
	_ramp()
	for b: Array in [[Vector3(8.8, 0, -15.5), 0.4], [Vector3(6.4, 0, -20.2), -0.15], [Vector3(-7.0, 0, 11.6), 1.2], [Vector3(17.6, 0, 1.8), 1.75], [Vector3(-20.0, 0, 3.0), 0.9]]:
		var p: Vector3 = b[0]
		_punt(Vector3(p.x, water - 0.10, p.z), b[1])
		var q := p + Vector3(cos(float(b[1])), 0, -sin(float(b[1]))) * 2.9      # the post it is tied to
		pole(Vector3(q.x, _g(q.x, q.z) - 0.8, q.z), Vector3(q.x + rng.randfn(0, 0.06), water + rng.randf_range(0.7, 1.2), q.z), 0.09, 0.07, "pole_grey", null, 7)
		fine.tube([Vector3(q.x, water + 0.5, q.z), q.lerp(p, 0.15) + Vector3(0, water + 0.2, 0), q.lerp(p, 0.28) + Vector3(0, water + 0.38, 0)], [0.014, 0.014, 0.014], "rope", 5)


## A boat on the water lies level, whatever the bed does.
func _lie(_p: Vector3, _much := 1.0) -> Basis:
	return Basis.from_euler(Vector3(rng.randfn(0.0, 0.015), 0, rng.randfn(0.0, 0.015)))


## Piles from the bed up to `top`, over a deck of w x d round c (turned by b).
func _piles(c: Vector3, b: Basis, w: float, d: float, nx: int, nz: int) -> void:
	var feet := []
	for i in nx:
		for j in nz:
			var p := c + b * Vector3((float(i) / (nx - 1) - 0.5) * w, 0, (float(j) / (nz - 1) - 0.5) * d)
			var foot := Vector3(p.x + rng.randfn(0, 0.2), 0, p.z + rng.randfn(0, 0.2))
			foot.y = _g(foot.x, foot.z) - 0.9
			var top := p - Vector3(0, 0.1, 0)
			pole(foot, top, 0.19, 0.135, "pole_grey", null, 9)
			pole_shape(foot, top, 0.18)
			feet.append([Vector3(foot.x, water - 0.5, foot.z).lerp(Vector3(p.x, water - 0.5, p.z), 0.6), top])
	for i in nx - 1:                         # braces just over the water, where you see them
		for j in [0, nz - 1]:
			var a: Array = feet[i * nz + j]
			var e: Array = feet[(i + 1) * nz + j]
			if rng.randf() < 0.75:
				pole(a[0], (e[1] as Vector3) - Vector3(0, 0.2, 0), 0.06, 0.05, "pole_grey", null, 6)
			else:
				pole(e[0], (a[1] as Vector3) - Vector3(0, 0.2, 0), 0.06, 0.05, "pole_grey", null, 6)


## A deck of boards along local z, on beams and piles.
func _deck(c: Vector3, yaw: float, w: float, d: float, nx: int, nz: int, mat := "boards_grey") -> void:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	_piles(c, b, w - 0.5, d - 0.5, nx, nz)
	tm.push(Transform3D(b, c))
	for j in nz:
		var z := (float(j) / (nz - 1) - 0.5) * (d - 0.5)
		pole(Vector3(-w * 0.5 - 0.1, -0.15, z), Vector3(w * 0.5 + 0.1, -0.14, z), 0.12, 0.11, "pole_grey", null, 8, 0.01)
	_decking(-w * 0.5, w * 0.5, 0.0, -d * 0.5, d * 0.5, mat, 0.08)
	_box_shape(Vector3(0, -0.05, 0), Vector3(w, 0.16, d))
	tm.pop()


## A hand rail from a to b: posts, a crooked pole on top, a rope below it.
func _rail(a: Vector3, b: Vector3) -> void:
	var l := a.distance_to(b)
	var n := maxi(1, roundi(l / 1.9))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		pole(p - Vector3(0, 0.25, 0), p + Vector3(rng.randfn(0, 0.03), rng.randf_range(0.98, 1.12), rng.randfn(0, 0.03)), 0.06, 0.05, "pole_grey", null, 6)
		if k < n:
			var q := a.lerp(b, float(k + 1) / n)
			pole(p + Vector3(0, 0.93, 0), q + Vector3(0, 0.95, 0), 0.045, 0.04, "pole_grey", null, 6)
			fine.tube([p + Vector3(0, 0.55, 0), p.lerp(q, 0.5) + Vector3(0, 0.44, 0), q + Vector3(0, 0.55, 0)], [0.012, 0.012, 0.012], "rope", 4)
	_box_shape((a + b) * 0.5 + Vector3(0, 0.5, 0), Vector3(0.1, 1.0, l), "wood", Basis(Vector3.UP, atan2(b.x - a.x, b.z - a.z)))


## Odd planks laid across from a to b. rail: -1 and 1 the side, 2 both, 0 none.
func _walk(a: Vector3, b: Vector3, w: float, rail := 0) -> void:
	var l := a.distance_to(b)
	var d := (b - a) / l
	var side := Vector3.UP.cross(d).normalized()
	var n := maxi(3, roundi(l / 0.36))
	var bow := rng.randf_range(-0.03, 0.03) * l
	var on := func(t: float) -> Vector3: return a.lerp(b, t) + side * sin(t * PI) * bow - Vector3(0, sin(t * PI) * 0.05, 0)
	for k in n:
		var p: Vector3 = on.call((k + 0.5) / n)
		if rng.randf() > 0.035:
			var skew := d * rng.randfn(0, 0.035)
			board(p - side * (w * 0.5 + rng.randfn(0, 0.06)) - skew, p + side * (w * 0.5 + rng.randfn(0, 0.06)) + skew, l / n * rng.randf_range(0.86, 0.97), 0.06, Vector3.UP, "boards_grey")
	for s: float in [-0.34, 0.34]:
		pole((on.call(0.0) as Vector3) + side * w * s - Vector3(0, 0.10, 0), (on.call(0.5) as Vector3) + side * w * s - Vector3(0, 0.10, 0), 0.07, 0.06, "pole_grey", null, 6, 0.0)
		pole((on.call(0.5) as Vector3) + side * w * s - Vector3(0, 0.10, 0), (on.call(1.0) as Vector3) + side * w * s - Vector3(0, 0.10, 0), 0.06, 0.07, "pole_grey", null, 6, 0.0)
	var m := maxi(1, roundi(l / 3.6))
	for k in range(1, m):
		var p: Vector3 = on.call(float(k) / m)
		var g := _g(p.x, p.z)
		if p.y - g < 0.35:
			continue
		for s: float in [-0.5, 0.5]:
			var foot := p + side * (w * s + rng.randfn(0, 0.08))
			foot.y = g - 0.7
			pole(foot, p + side * w * s * 0.96 - Vector3(0, 0.02, 0), 0.10, 0.08, "pole_grey", null, 7)
			pole_shape(foot, p + side * w * s * 0.96, 0.1)
		pole(p - side * w * 0.6 - Vector3(0, 0.18, 0), p + side * w * 0.6 - Vector3(0, 0.18, 0), 0.065, 0.06, "pole_grey", null, 6, 0.01)
	var parts := maxi(1, roundi(l / 2.4))
	for k in parts:
		var p: Vector3 = on.call(float(k) / parts)
		var q: Vector3 = on.call(float(k + 1) / parts)
		_box_shape((p + q) * 0.5 - Vector3(0, 0.05, 0), Vector3(w, 0.16, p.distance_to(q) + 0.12), "wood", Basis.looking_at((q - p).normalized()))
	for s: float in [-1.0, 1.0]:
		if rail == 2 or rail == int(s):
			_rail(a + side * s * (w * 0.5 + 0.02) + d * 0.3, b + side * s * (w * 0.5 + 0.02) - d * 0.3)


## `lit`: with a light of its own. Most only glow, the village may have a dozen lights in all.
func _lamp(p: Vector3, reach: Vector3, h := 2.3, lit := false) -> void:
	var top := p + Vector3(rng.randfn(0, 0.04), h, rng.randfn(0, 0.04))
	pole(p - Vector3(0, 0.3, 0), top, 0.075, 0.055, "pole_grey", null, 7)
	pole(top - Vector3(0, 0.25, 0) - reach * 0.15, top + reach - Vector3(0, 0.1, 0), 0.04, 0.035, "pole_grey", null, 6)
	pole_shape(p, top, 0.09)
	var hang := top + reach * 0.9 - Vector3(0, 0.12, 0)
	fine.tube([hang, hang - Vector3(0, 0.2, 0)], [0.012, 0.012], "iron", 4)
	TownFurniture.lantern(tm, hang - Vector3(0, 0.18, 0), "lantern", 1.15)
	if lit:
		lights.append([hang - Vector3(0, 0.5, 0), Color(1.0, 0.70, 0.38), 9.0, 1.5])
	lamps.append(hang - Vector3(0, 0.35, 0))


func _fish(top: Vector3, s: float, turn: float) -> void:
	fine.push(Transform3D(Basis(Vector3.UP, turn), top))
	fine.tube([Vector3.ZERO, Vector3(0, -0.07 * s, 0)], [0.005, 0.005], "rope", 3)
	fine.blob(Vector3(0, -0.29 * s, 0), Vector3(0.065, 0.20, 0.022) * s, "parchment", 7, 5)
	for e: float in [-1.0, 1.0]:
		fine.quad(Vector3(0, -0.11 * s, 0), Vector3(0.07, -0.02, 0.0) * s, Vector3(0.0, -0.05, 0.0) * s, Vector3(-0.07, -0.02, 0.0) * s, "parchment", [], [Vector3(0, 0, e), Vector3(0, 0, e), Vector3(0, 0, e), Vector3(0, 0, e)])
	fine.pop()


## Two forked posts, two poles, the week's catch.
func _fish_rack(p: Vector3, yaw: float, l := 2.4) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw)) * l * 0.5
	for s: float in [-1.0, 1.0]:
		pole(p + d * s, p + d * s + Vector3(rng.randfn(0, 0.04), 1.9, rng.randfn(0, 0.04)), 0.06, 0.05, "pole_grey", null, 6)
	_box_shape(p + Vector3(0, 0.9, 0), Vector3(l, 1.8, 0.12), "wood", Basis(Vector3.UP, -yaw))
	for h: float in [1.78, 1.15]:
		pole(p - d * 1.12 + Vector3(0, h, 0), p + d * 1.12 + Vector3(0, h + 0.03, 0), 0.032, 0.028, "pole_grey", null, 6)
		var x := -0.85
		while x < 0.88:
			if rng.randf() < 0.82:
				_fish(p + d * x + Vector3(0, h - 0.02, 0), rng.randf_range(0.8, 1.15), -yaw + rng.randfn(0, 0.5))
			x += rng.randf_range(0.13, 0.2)


## The middle: one long table laid for everybody, a fire that has not gone out.
func _square() -> void:
	_deck(Vector3(0, deck, 0), 0.0, 11.0, 9.0, 4, 4, "boards")
	for r: Array in [[-5.4, -4.4, -0.9, -4.4], [1.0, -4.4, 5.4, -4.4], [-5.4, -4.4, -5.4, -2.6], [-5.4, -0.6, -5.4, 1.8], [5.4, -4.4, 5.4, -2.0], [5.4, 0.0, 5.4, 1.5], [-1.2, 4.4, 1.8, 4.4]]:
		_rail(Vector3(r[0], deck, r[1]), Vector3(r[2], deck, r[3]))
	# fire: an iron bowl on three legs
	var f := Vector3(-2.9, deck, 0.6)
	tm.lathe(f + Vector3(0, 0.42, 0), [Vector2(0.0, 0.0), Vector2(0.30, 0.03), Vector2(0.50, 0.16), Vector2(0.60, 0.34), Vector2(0.55, 0.34), Vector2(0.44, 0.18), Vector2(0.0, 0.10)], 16, "iron")
	for k in 3:
		var a := TAU * k / 3.0
		tm.tube([f + Vector3(cos(a) * 0.62, 0.0, sin(a) * 0.62), f + Vector3(cos(a) * 0.45, 0.62, sin(a) * 0.45)], [0.03, 0.03], "iron", 6)
	tm.blob(f + Vector3(0, 0.60, 0), Vector3(0.46, 0.09, 0.46), "coal", 12, 4)
	for k in 5:
		var a := TAU * k / 5.0
		pole(f + Vector3(cos(a) * 0.45, 0.66, sin(a) * 0.45), f + Vector3(cos(a + 0.6) * 0.1, 0.92, sin(a + 0.6) * 0.1), 0.055, 0.045, "coal" if k % 2 else "pole_grey", null, 6)
	tm.flame(f + Vector3(0, 0.66, 0), 0.95, 1.15)
	var s := CylinderShape3D.new()
	s.radius = 0.62
	s.height = 0.9
	tm.add_shape(s, Transform3D(Basis(), f + Vector3(0, 0.45, 0)), "iron")
	lights.append([f + Vector3(0, 1.6, 0), Color(1.0, 0.60, 0.28), 11.0, 2.4])
	# the table: planks on trestles, seven bowls, and the bread is still soft
	var t := Vector3(1.6, deck, 0.4)
	for x: float in [-0.33, 0.0, 0.33]:
		board(t + Vector3(x, 0.77, -2.3), t + Vector3(x + rng.randfn(0, 0.01), 0.77, 2.3), 0.31, 0.05, Vector3.UP, "boards")
	for z: float in [-1.8, 1.8]:
		for sx: float in [-1.0, 1.0]:
			pole(t + Vector3(sx * 0.42, 0, z), t + Vector3(-sx * 0.12, 0.74, z), 0.045, 0.04, "pole_grey", null, 6)
	_box_shape(t + Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 4.6))
	for sx: float in [-1.0, 1.0]:
		TownFurniture.bench(tm, t + Vector3(sx * 0.95, 0, 0), 90.0, 4.0)
		for k in 4:
			if sx > 0.0 and k == 3:
				continue
			var q := t + Vector3(sx * 0.30, 0.80, -1.75 + k * 1.12 + rng.randfn(0, 0.05))
			TownWares.plate(fine, q, ["stew", "bread", "fish", "stew"][k], rng)
			TownWares.tankard(fine, q + Vector3(-sx * 0.05, 0, 0.32), rng.randf() * 360.0)
	TownWares.round_loaf(fine, t + Vector3(0.02, 0.80, 0.55))
	TownWares.loaf(fine, t + Vector3(-0.05, 0.80, -0.95), 25.0)
	TownWares.candle(fine, t + Vector3(0, 0.80, -0.2))
	TownWares.jar(fine, t + Vector3(0.05, 0.80, 1.5))
	_lamp(Vector3(-5.1, deck, -4.1), Vector3(0.5, 0, 0.3))
	_lamp(Vector3(5.1, deck, 4.1), Vector3(-0.5, 0, -0.3))
	_fish_rack(Vector3(3.6, deck, -3.5), 0.05, 2.5)
	TownFurniture.barrel(tm, Vector3(-4.7, deck, 3.7))
	TownFurniture.crate(tm, Vector3(-3.8, deck, 3.85), 0.7, 14.0)
	TownWares.basket(fine, Vector3(-3.8, deck + 0.72, 3.85), "apple", rng)
	TownWares.rope_coil(fine, Vector3(4.6, deck + 0.02, -2.6), 0.24, 5)
	_net(Vector3(1.2, deck + 0.95, -4.52), Vector3(3.9, deck + 0.97, -4.5), 1.3)


## A house on its own deck, the door toward its local -z.
func _house(c: Vector3, yaw: float, size: Vector3, roofing: String, n: int) -> void:
	var w := size.x
	var h := size.y
	var d := size.z
	var dw := w + 1.7
	var dd := d + 2.6
	# (low eaves stop your head: h less what the roof falls past the wall has to clear 2.1)
	_deck(c, yaw, dw, dd, 3, 3)
	var turn := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), c)
	tm.push(turn * Transform3D(Basis(), Vector3(0, 0.03, dd * 0.5 - d * 0.5 - 0.35)))
	fine.push(tm.xf)
	var hw := w * 0.5
	var hd := d * 0.5
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pole(Vector3(sx * hw, -0.1, sz * hd), Vector3(sx * hw + rng.randfn(0, 0.04), h + 0.1, sz * hd), 0.13, 0.1, "pole_grey", null, 8)
	var wall: String = ["boards_grey", "boards", "boards_grey", "boards", "boards_grey"][n]
	var door := -0.35 * hw if n % 2 else 0.0
	var win := hw * 0.5
	boarding(-hw, hw, 0.0, h, hd, wall, [Rect2(-0.5, 1.0, 1.0, 0.85)], 0.0)
	boarding(-hw, hw, 0.0, h, -hd, wall, [Rect2(door - 0.6, -0.2, 1.2, 2.25), Rect2(win, 1.0, 0.8, 0.8)], 0.0)
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
		boarding(-hd, hd, 0.0, func(z: float) -> float: return under_roof(z, d, h, 2.2, 0.55), hw, wall, [Rect2(-0.4, 1.05, 0.8, 0.75)] if (sx > 0.0) == (n % 2 == 0) else [], 0.0)
		tm.pop()
	roof(w, d, h, 2.2, 0.55, roofing, Callable(), 0.26)
	# a curtain tied back at the door, shutters held up with sticks
	rag(Vector3(door - 0.6, 2.1, -hd - 0.06), Vector3(door - 0.22, 2.12, -hd - 0.06), 1.85, ["leather", "cloth_moss", "cloth_rust", "cloth_slate", "cloth_wine"][n], 0.04)
	pole(Vector3(door - 0.78, 2.15, -hd - 0.06), Vector3(door + 0.75, 2.17, -hd - 0.06), 0.035, 0.03, "pole_grey", null, 6)
	for sh: Array in [[Vector3(win + 0.4, 1.85, -hd - 0.08), -1.0, 0.85], [Vector3(0, 1.9, hd + 0.08), 1.0, 1.05]]:
		var p: Vector3 = sh[0]
		for k in 3:
			var ox: float = (k - 1) * float(sh[2]) / 3.0
			board(p + Vector3(ox, 0, 0), p + Vector3(ox, -0.45, sh[1] * 0.65), float(sh[2]) / 3.0, 0.035, Vector3(0, 0.6, sh[1]), "boards")
		pole(p + Vector3(0.3, -0.85, 0), p + Vector3(0.32, -0.42, sh[1] * 0.6), 0.018, 0.018, "pole_grey", fine, 5)
	var left := door - 0.6 + hw
	var right := hw - door - 0.6
	for s: Array in [[Vector3(0, h * 0.5, hd), Vector3(w, h, 0.25)], [Vector3(-hw, h * 0.5, 0), Vector3(0.25, h, d)], [Vector3(hw, h * 0.5, 0), Vector3(0.25, h, d)],
			[Vector3(-hw + left * 0.5, h * 0.5, -hd), Vector3(left, h, 0.25)], [Vector3(hw - right * 0.5, h * 0.5, -hd), Vector3(right, h, 0.25)]]:
		_box_shape(s[0], s[1])
	_inside(n, hw, hd, h)
	lights.append([tm.xf * Vector3(door, 1.9, -hd + 0.5), Color(1.0, 0.66, 0.34), 7.0, 1.5])      # in the doorway: the room and the porch
	fine.pop()
	tm.pop()
	# on the porch
	tm.push(turn)
	fine.push(turn)
	var front := -dd * 0.5
	_rail(Vector3(-dw * 0.5 + 0.1, 0, front + 0.1), Vector3(-dw * 0.5 + 0.1, 0, front + 1.7))
	_rail(Vector3(dw * 0.5 - 0.1, 0, front + 0.1), Vector3(dw * 0.5 - 0.1, 0, front + 1.7))
	fine.pop()
	tm.pop()
	_lamp(turn * Vector3(dw * 0.5 - 0.25, 0, front + 0.3), turn.basis * Vector3(-0.5, 0, 0.1), 2.15)
	var corner := turn * Vector3(-dw * 0.5 + 0.55, 0.02, front + 1.9)
	match n:
		0: TownFurniture.barrel(tm, corner)
		1: _fish_rack(turn * Vector3(-dw * 0.5 + 1.0, 0, front + 0.45), -deg_to_rad(yaw), 1.5)
		2: TownWares.spinning_wheel(fine, corner, yaw + 40.0)
		3: TownWares.sack(fine, corner, 20.0)
		4: TownWares.basket(fine, corner, "bread", rng, 1.2)


func _inside(n: int, hw: float, hd: float, h: float) -> void:
	TownFurniture.bed(fine, Vector3(-hw + 0.85, 0.02, hd - 1.25), 0.0, ["rug_green", "rug_blue", "rug_red", "rug_green", "rug_blue"][n], n == 4)
	TownWares.herb_rack(fine, Vector3(hw - 0.2, 0.0, 0.3), -90.0, rng)
	fine.tube([Vector3(0, h + 1.0, 0.2), Vector3(0, 2.05, 0.2)], [0.01, 0.01], "iron", 4)
	TownFurniture.lantern(tm, Vector3(0, 2.05, 0.2), "lantern", 0.95)
	TownFurniture.rug(fine, Vector3(0, 0.02, 0.1), Vector2(1.7, 1.2), ["rug_red", "rug_green", "rug_blue", "rug_red", "rug_green"][n], rng.randf_range(-8.0, 8.0))
	match n:
		0, 3: TownWares.cooking_pot(fine, Vector3(hw - 1.0, 0.02, hd - 0.9))
		1:
			TownWares.hanging_coil(fine, Vector3(hw - 0.2, 1.7, -hd * 0.5), 0.2)
			TownFurniture.stool(fine, Vector3(hw - 1.0, 0.02, hd - 0.9))
		2: TownWares.spools(fine, Vector3(hw - 0.8, 0.03, hd - 0.7), rng)
		4:
			TownFurniture.chair(fine, Vector3(hw - 1.4, 0.02, hd - 1.1), 200.0)
			TownWares.pelt(fine, Vector3(-0.2, 0.03, hd - 1.0), 30.0, "fur", 1.0, rng)
			TownWares.book_stack(fine, Vector3(hw - 0.6, 0.03, hd - 0.6), rng)


## Out over the deep water, with nothing beyond it but the lake: the frame for the bell.
func _bell_stage(c: Vector3) -> void:
	_deck(c, 0.0, 5.2, 5.0, 3, 3)
	for sx: float in [-1.0, 1.0]:
		var a := c + Vector3(sx * 1.15, 0, 0.9)
		pole(a - Vector3(0, 0.3, 0), a + Vector3(-sx * 0.15, 3.0, 0), 0.13, 0.1, "pole_grey", null, 9)
		pole_shape(a, a + Vector3(-sx * 0.15, 3.0, 0), 0.13)
		pole(a + Vector3(sx * 0.1, 0.0, 0.9), a + Vector3(-sx * 0.1, 1.9, 0.05), 0.07, 0.06, "pole_grey", null, 7)
	pole(c + Vector3(-1.55, 2.85, 0.9), c + Vector3(1.6, 2.9, 0.9), 0.11, 0.1, "pole_grey", null, 9)
	for sx: float in [-1.0, 1.0]:
		lashing(c + Vector3(sx * 1.0, 2.87, 0.9), Vector3.RIGHT, 0.13)
	_rail(c + Vector3(-2.5, 0, 2.4), c + Vector3(-0.8, 0, 2.4))
	_rail(c + Vector3(0.8, 0, 2.4), c + Vector3(2.5, 0, 2.4))
	_rail(c + Vector3(2.5, 0, -2.4), c + Vector3(2.5, 0, 2.4))
	_lamp(c + Vector3(-2.3, 0, 2.1), Vector3(0.45, 0, -0.2), 2.5, true)
	TownWares.rope_coil(fine, c + Vector3(1.9, 0.02, -1.8), 0.2, 4)


## The long walk to dry ground, never quite straight.
func _ashore() -> void:
	var z := -20.0
	while z > -60.0 and _g(1.0, z) < water + 0.35:
		z -= 0.5
	z -= 1.6
	var pts := [Vector3(0, deck, -4.4), Vector3(0.7, deck - 0.05, -14.0), Vector3(-0.5, deck - 0.05, (z - 14.0) * 0.5 - 2.0), Vector3(1.0, maxf(_g(1.0, z), water + 0.3) + 0.10, z)]
	_walk(pts[0], pts[1], 1.9, -1)
	_walk(pts[1], pts[2], 1.9, 1)
	_walk(pts[2], pts[3], 1.9, 0)
	_lamp((pts[1] as Vector3) + Vector3(-1.1, 0, 0), Vector3(0.45, 0, 0))
	_lamp((pts[2] as Vector3) + Vector3(1.15, 0, 0), Vector3(-0.45, 0, 0))
	var e: Vector3 = pts[3]
	var foot := _at(e.x - 1.5, e.z - 0.6)
	_lamp(foot, Vector3(0.45, 0, 0), 2.5, true)
	_fish_rack(_at(e.x + 6.0, e.z - 3.0), 0.3, 3.0)
	_grow(Vector3(1, 0, z - 3.0), 7.0, 14)


## Down into the water, for the boats and for whoever comes up out of it.
func _ramp() -> void:
	var from := Vector3(1.55, deck - 0.05, -13.0)
	_deck(from + Vector3(1.6, 0, 0), 0.0, 3.2, 2.8, 2, 2)
	_walk(from + Vector3(3.2, 0, 0), Vector3(from.x + 9.4, water - 1.1, -13.4), 2.2, 0)
