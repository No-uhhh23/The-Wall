extends "res://scripts/beyond/places/stead.gd"
## The Cloud Fishers: tarred houses as tall and narrow as cupboards, shoulder to shoulder
## on the brink. They fly their nets on kites, haul them in heavy, and comb the cloud out
## on racks until it is thread.

const LIP := -47.0      # how far west the ground goes on
const HOUSES := [[Vector2(-27.0, -15.0), 62.0, "boards_blue", "shingle_plum"], [Vector2(-31.5, -6.5), 78.0, "boards_tarred", "shingle_red"], [Vector2(-32.5, 2.5), 90.0, "boards_red", "slate"], [Vector2(-31.0, 11.5), 104.0, "boards_tarred", "shingle_teal"], [Vector2(-25.5, 19.5), 124.0, "boards_green", "shingle_plum"]]
const WINCHES := [Vector2(-42.0, -11.0), Vector2(-43.5, 1.5), Vector2(-42.0, 14.0)]
const PAINT := [["cloth_rust", "cloth_cream"], ["cloth_teal", "cloth_gold"], ["cloth_wine", "cloth_cream"]]

var _kites: Array = []
var _hauled := -1.0
var _t := 0.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.45, 0.44, 0.50), "stone_b": Color(0.33, 0.32, 0.40), "stone_c": Color(0.55, 0.53, 0.58)}


func draw() -> void:
	for i in HOUSES.size():
		var q: Array = HOUSES[i]
		_house(q[0], q[1], q[2], q[3], i)
	for i in WINCHES.size():
		_winch(k._at(WINCHES[i].x, WINCHES[i].y, 0.0), i)
	# racks of combed cloud between the houses and the square, one half done
	for q: Array in [[Vector2(-17.0, -10.5), 20.0, 6.5], [Vector2(-15.0, -6.0), 14.0, 6.0], [Vector2(-14.5, 13.0), -22.0, 6.5], [Vector2(-11.0, 9.0), -26.0, 4.0]]:
		_rack(k._at(q[0].x, q[0].y), q[1], q[2])
	# a boardwalk before the doors, on posts where the ground dips
	var line := HOUSES.map(func(q: Array) -> Vector2: return (q[0] as Vector2) + Vector2(sin(deg_to_rad(q[1])), cos(deg_to_rad(q[1]))) * 4.6)
	for i in line.size() - 1:
		var a: Vector2 = line[i]
		var b: Vector2 = line[i + 1]
		var l := a.distance_to(b)
		var c := (a + b) * 0.5
		var turn := rad_to_deg(atan2(-(b - a).y, (b - a).x))
		var s := k._span(Vector3(c.x, 0, c.y), l, 2.2, turn)
		k.into(Vector3(c.x, s.y + 0.22, c.y), turn)
		k._decking(-l * 0.5 - 0.3, l * 0.5 + 0.3, 0.0, -1.0, 1.0, "boards_grey", 0.08)
		k._box_shape(Vector3(0, -0.06, 0), Vector3(l + 0.6, 0.16, 2.0), "wood")
		for x: float in [-l * 0.4, 0.0, l * 0.4]:
			for z: float in [-0.85, 0.85]:
				k.pole(Vector3(x, -1.6, z), Vector3(x, -0.04, z), 0.10, 0.10, "timber_old", null, 6)
		k.out()
	# lines from gable to gable: washing, and small paper kites the children made
	for i in HOUSES.size() - 1:
		var a := k._at(line[i].x, line[i].y, 4.9)
		var b := k._at(line[i + 1].x, line[i + 1].y, 4.7)
		k.strung(a, b, 0.6, 5, func(j: int, p: Vector3) -> void:
			var dye: String = ["cloth_cream", "cloth_slate", "cloth_rust", "cloth_oat", "cloth_teal"][(j + i) % 5]
			k.rag(p + Vector3(0, 0, -0.28), p + Vector3(0, 0, 0.28), 0.75, dye, 0.35))
	# the well-kept middle: a long table under the open sky, benches, spinning wheels, a fire in a ring
	k.into(k._at(-20.0, 1.6), 84.0)
	TownFurniture.table(k.tm, Vector3.ZERO, 0.0, Vector2(3.6, 1.0))
	TownFurniture.bench(k.tm, Vector3(0, 0, 1.0), 0.0, 3.2)
	TownFurniture.bench(k.tm, Vector3(0, 0, -1.0), 0.0, 3.2)
	Kit.TownWares.cooking_pot(k.fine, Vector3(0.2, 0.78, 0.0))
	Kit.TownWares.loaf(k.fine, Vector3(-0.8, 0.78, 0.1), 20.0)
	for i in 5:
		Kit.TownWares.tankard(k.fine, Vector3(-1.4 + i * 0.65, 0.78, 0.30 if i % 2 else -0.3), i * 70.0)
	Kit.TownWares.spinning_wheel(k.fine, Vector3(3.6, 0.0, 0.6), 200.0)
	Kit.TownWares.spinning_wheel(k.fine, Vector3(4.4, 0.0, -0.9), 160.0)
	Kit.TownWares.basket(k.fine, Vector3(3.2, 0.0, -0.8), "yarn", rng)
	k.out()
	k.campfire(k._at(-19.0, -4.4))
	k.stones.pave(range(20).map(func(i: int) -> Vector2: return Vector2(-19.0 + i * 1.5, 4.0 + 1.6 * sin(i * 0.35))), func(_t: float) -> float: return 2.0, func(t: float) -> float: return 0.12 + 0.6 * t)
	for q: Array in [[-24.0, -2.0, 0.4], [-23.6, 7.4, -0.4], [-39.0, -4.4, 0.4], [-38.8, 8.4, 0.4]]:
		k.lantern_on(k._at(q[0], q[1]), Vector3(q[2], 0, 0.1), 2.6)
	for i in 4:      # a rail along the brink, for the children and the drunk
		k.fence(range(7).map(func(j: int) -> Vector3: return k._at(-44.6 + 0.4 * sin(j + i), -18.0 + i * 10.4 + j * 1.35)), 0.10)


## Three floors on a footprint like a cupboard, a gallows and a rope at the top.
func _house(at: Vector2, yaw: float, wall_key: String, tile: String, i: int) -> void:
	var w := 4.4 + 0.5 * (i % 2)
	var h := 5.0 + 0.7 * ((i * 2) % 3)
	k.cottage(k._at(at.x, at.y), yaw, w, 5.4, h, {"wall": "boards", "key": wall_key, "roof": tile, "rise": 3.6, "over": 0.35, "door": -w * 0.2, "windows": [w * 0.24], "sag": 0.08, "chimney": w * 0.22, "chimney_key": "stone_dark_cut", "shutters": ["shutter_clay", "shutter_bare", "shutter_slate", "shutter_moss", "shutter_clay"][i], "door_key": ["boards_red", "boards_blue", "boards_green", "boards_red", "boards_blue"][i]})
	var y := k._span(k._at(at.x, at.y), w + 0.6, 6.0, yaw).y + 0.10
	k.into(Vector3(at.x, y, at.y), yaw)
	for back: float in [1.0, -1.0]:      # white corner boards, and the upper windows both to the lane and to the sky
		k.tm.push(Transform3D(Basis(Vector3.UP, 0.0 if back > 0.0 else PI), Vector3.ZERO))
		for sx: float in [-1.0, 1.0]:
			k.board(Vector3(sx * (w * 0.5 + 0.02), 0.0, 2.72), Vector3(sx * (w * 0.5 + 0.02), h, 2.72), 0.24, 0.07, Vector3(0, 0, 1), "timber_old" if wall_key != "boards_tarred" else "limewash")
		for yy: float in [3.3] if h < 5.6 else [2.9, 4.8]:
			for x: float in [-w * 0.24, w * 0.24]:
				k.tm.box(Vector3(x, yy, 2.74), Vector3(0.86, 1.12, 0.06), "limewash", Vector3.ZERO, false)
				k.tm.box(Vector3(x, yy, 2.77), Vector3(0.66, 0.92, 0.04), "window" if (i + int(yy)) % 3 else "pane_cool", Vector3.ZERO, false)
				k.tm.box(Vector3(x, yy, 2.80), Vector3(0.05, 0.92, 0.04), "limewash", Vector3.ZERO, false)
				k.tm.box(Vector3(x, yy + 0.08, 2.80), Vector3(0.66, 0.05, 0.04), "limewash", Vector3.ZERO, false)
				k.tm.box(Vector3(x, yy - 0.66, 2.92), Vector3(1.0, 0.22, 0.30), "timber_old", Vector3.ZERO, false)
				if back > 0.0:
					for e in 3:
						k.tm.herb("bush", Vector3(x - 0.3 + e * 0.3, yy - 0.58, 2.94), 0.32, e * 2.0, [Color(0.86, 0.30, 0.22), Color(0.95, 0.80, 0.42), Color(0.80, 0.55, 0.85)][(i + e) % 3])
		k.tm.pop()
	k.pole(Vector3(0, h + 2.5, -2.2), Vector3(0, h + 2.7, -4.6), 0.11, 0.09, "timber_old", null, 8)
	k.rope(Vector3(0, h + 2.66, -4.4), Vector3(0, 1.4, -4.4), 0.0, 0.025, "rope", false)
	Kit.TownWares.sack(k.fine, Vector3(0, 0.75, -4.4), 20.0)
	Kit.TownWares.basket(k.fine, Vector3(w * 0.36, 0.25, 3.3), ["yarn", "bread", "yarn", "apples", "yarn"][i], rng)
	k.out()


func _winch(c: Vector3, i: int) -> void:
	k.into(c, 90.0 + (i - 1) * 8.0)
	k._decking(-2.2, 2.2, 0.35, -2.0, 2.0, "boards_grey", 0.05)
	k._box_shape(Vector3(0, 0.0, 0), Vector3(4.4, 0.7, 4.0), "wood")
	for sx: float in [-1.0, 1.0]:
		k.pole(Vector3(sx * 1.3, -1.2, -0.7), Vector3(sx * 1.2, 1.9, 0), 0.14, 0.12, "timber_old", null, 8, 0.0)
		k.pole(Vector3(sx * 1.3, -1.2, 0.7), Vector3(sx * 1.2, 1.9, 0), 0.14, 0.12, "timber_old", null, 8, 0.0)
		for s in 6:      # the spokes one walks round on
			var a := TAU * s / 6.0 + i
			k.pole(Vector3(sx * 1.55, 1.75, 0), Vector3(sx * 1.6, 1.75 + sin(a) * 1.05, cos(a) * 1.05), 0.045, 0.035, "timber_old", null, 6, 0.0)
	k.pole(Vector3(-1.7, 1.75, 0), Vector3(1.7, 1.75, 0), 0.13, 0.13, "timber_old", null, 10, 0.0)
	var coil := []
	for j in 60:
		coil.append(Vector3(-0.85 + j * 0.029, 1.75 + 0.27 * sin(j * TAU / 8.0), 0.27 * cos(j * TAU / 8.0)))
	k.tm.tube(coil, k._same(60, 0.045), "rope", 5)
	k.out()


## Cloud, combed: long white hanks over a frame, drawn thinner toward the ground.
func _rack(c: Vector3, yaw: float, long: float) -> void:
	k.into(c, yaw)
	for x: float in [-long * 0.5, 0.0, long * 0.5]:
		k.pole(Vector3(x, -0.6, -0.5), Vector3(x, 2.5, 0.05), 0.075, 0.06, "timber_old", null, 7)
		k.pole(Vector3(x, -0.6, 0.5), Vector3(x, 2.5, -0.05), 0.075, 0.06, "timber_old", null, 7)
	k.pole(Vector3(-long * 0.5 - 0.3, 2.42, 0), Vector3(long * 0.5 + 0.3, 2.42, 0), 0.06, 0.055, "timber_old", null, 7)
	var n := int(long / 0.36)
	for i in n:
		var x := -long * 0.5 + (i + 0.5) * long / n
		var fall := 1.55 + 0.3 * sin(i * 2.1) - (0.8 if i > n - 4 else 0.0)
		var blow := 0.22 + 0.12 * sin(i * 0.9)
		k.tm.tube([Vector3(x, 1.2, -0.13), Vector3(x, 2.40, -0.09), Vector3(x, 2.53, 0), Vector3(x + 0.02, 2.36, 0.10), Vector3(x + 0.05, 2.42 - fall * 0.5, 0.12 + blow * 0.4), Vector3(x + 0.03, 2.42 - fall, 0.12 + blow)], [0.05, 0.14, 0.11, 0.15, 0.13, 0.02], "snow_cap", 7)
	k.out()


func dress() -> void:
	for i in WINCHES.size():
		var foot := k._at(WINCHES[i].x, WINCHES[i].y, 1.75)
		_kites.append(piece("Kite%d" % i, foot, _kite.bind(i), 1100.0))
	chest(k._at(-37.0, -14.6), 3, 120.0)
	use_spot(k._at(WINCHES[1].x + 1.9, WINCHES[1].y, 1.2), 2.4, func() -> String: return "" if _hauled >= 0.0 else "Help haul in a net", func() -> void:
		_hauled = 0.0
		sound("reel", _kites[1].position, -4.0, 0.8, 40.0)
		say("Something in the net is heavier than cloud. You lean back and walk the spokes round.", 5.0))


## A kite as wide as a barn door is tall, its line, and the long net under it.
func _kite(i: int) -> void:
	var up := Vector3(-34.0 - i * 5.0, 26.0 + (i * 7) % 11, (i - 1) * 6.0)
	var line := []
	for j in 11:
		var t := j / 10.0
		line.append(up * t + Vector3(0, -5.0 * sin(PI * t), 0))
	k.tm.tube(line, k._same(11, 0.05), "rope", 5)
	var dye: Array = PAINT[i]
	var b := Basis.from_euler(Vector3(0.0, PI * 0.5 + (i - 1) * 0.2, 0.0)) * Basis(Vector3.RIGHT, -0.62)
	var wide := 6.2
	var tip := up + b * Vector3(0, 4.6, 0)
	var tail := up + b * Vector3(0, -6.0, 0)
	var arms := [up + b * Vector3(-wide, 1.4, -1.1), up + b * Vector3(wide, 1.4, -1.1)]
	var mid := up + b * Vector3(0, 1.4, 0.35)
	k.pole(tip, tail, 0.11, 0.09, "timber_old", null, 7, 0.0)
	k.pole(arms[0], mid, 0.07, 0.10, "timber_old", null, 7, 0.0)
	k.pole(mid, arms[1], 0.10, 0.07, "timber_old", null, 7, 0.0)
	for s in 2:
		for e: Vector3 in [tip, tail]:
			for m in 4:      # each quarter in bands of two dyes, bellied by the wind
				var t0 := m / 4.0
				var t1 := (m + 1) / 4.0
				var belly := b.z * -0.55
				var q := [mid.lerp(arms[s], t0), mid.lerp(arms[s], t1), e.lerp(arms[s], t1), e.lerp(arms[s], t0)]
				var c: Vector3 = ((q[0] as Vector3) + (q[1] as Vector3) + (q[2] as Vector3) + (q[3] as Vector3)) * 0.25 + belly * (1.0 - t0)
				var key: String = dye[(m + (1 if e == tail else 0)) % 2]
				for f in 4:
					var a: Vector3 = q[f]
					var d: Vector3 = q[(f + 1) % 4]
					if a.distance_squared_to(d) < 0.001:
						continue
					var n: Vector3 = (d - a).cross(c - a).normalized()
					var uv := [Vector2(a.x, a.y), Vector2(d.x, d.y), Vector2(c.x, c.y)]
					k.tm.quad(a, d, c, c, key, uv + [uv[2]], [n, n, n, n])
					k.tm.quad(d, a, c, c, key, [uv[1], uv[0], uv[2], uv[2]], [-n, -n, -n, -n])
	for j in 9:      # bows on its tail
		var p := tail + Vector3(-1.0 * j, -0.9 * j - 0.3 * sin(j * 1.4), 0.5 * sin(j * 1.1))
		var q := tail + Vector3(-1.0 * (j + 1), -0.9 * (j + 1) - 0.3 * sin((j + 1) * 1.4), 0.5 * sin((j + 1) * 1.1))
		k.tm.tube([p, q], [0.03, 0.03], "rope", 4)
		k.tm.blob(q, Vector3(0.12, 0.22, 0.5), dye[j % 2], 7, 4)
	# the net: a long bag on hoops, streaming down-wind, white with catch at its end
	var mouth: Vector3 = line[6] + Vector3(0, -2.6, 0)
	var way := Vector3(-0.80, -0.42, 0.12 * (i - 1)).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var over := side.cross(way).normalized()
	const HOOPS := [2.3, 2.1, 1.8, 1.45, 1.05, 0.55]
	for h in 6:
		var c := mouth + way * h * 2.3
		var ring := []
		for a in 13:
			ring.append(c + (side * cos(TAU * a / 12.0) + over * sin(TAU * a / 12.0)) * float(HOOPS[h]))
		k.tm.tube(ring, k._same(13, 0.06 if h == 0 else 0.03), "wicker" if h == 0 else "rope", 5)
		if h < 5:
			var c2 := mouth + way * (h + 1) * 2.3
			for a in 12:
				for turn: float in [1.0, -1.0]:
					var p0 := c + (side * cos(TAU * a / 12.0) + over * sin(TAU * a / 12.0)) * float(HOOPS[h])
					var p1 := c2 + (side * cos(TAU * (a + turn) / 12.0) + over * sin(TAU * (a + turn) / 12.0)) * float(HOOPS[h + 1])
					k.tm.tube([p0, p1], [0.02, 0.02], "rope", 3, true)
	for j in 11:
		var t := 0.45 + 0.55 * j / 10.0
		var c := mouth + way * t * 11.2 + (side * rng.randfn() + over * rng.randfn()) * 0.28
		var r := lerpf(1.25, 0.5, (t - 0.45) / 0.55)
		k.tm.blob(c, Vector3(r * 1.1, r * 0.8, r), "snow_cap", 10, 6)
	for a: int in [1, 5, 9]:
		k.tm.tube([mouth + (side * cos(TAU * a / 12.0) + over * sin(TAU * a / 12.0)) * 2.3, line[6]], [0.03, 0.03], "rope", 4)


func tick(delta: float, _d: float) -> void:
	_t += delta
	for i in _kites.size():
		var n: Node3D = _kites[i]
		n.rotation = Vector3(0.05 * sin(_t * 0.43 + i * 2.0), 0.13 * sin(_t * 0.27 + i * 1.7), 0.055 * sin(_t * 0.61 + i))
	if _hauled >= 0.0 and _hauled < 6.0:
		var was := _hauled
		_hauled += delta
		_kites[1].scale = Vector3.ONE * lerpf(1.0, 0.72, smoothstep(0.0, 5.0, _hauled))
		if was < 5.0 and _hauled >= 5.0:
			chest(k._at(WINCHES[1].x + 3.6, WINCHES[1].y + 2.0), 4, 100.0)
			say("Out of the wet white wool rolls a chest with somebody else's crest on it. It has been up there a long time.", 6.0)
