extends "res://scripts/beyond/places/stead.gd"
## The Quiet Under the Ash: a street up to its eaves. Rags on poles mark the way from
## chimney to chimney. One door has been dug free, from the inside, and somebody
## sweeps the step.

const DUG := Vector2(2.0, -5.0)
const SPIRE := Vector2(-17.0, 6.0)
const ROOFS := [[Vector2(-7.5, -9.0), 12.0, 7.4, 5.4, -2.05, "slate"], [Vector2(10.5, 3.5), -72.0, 8.2, 5.6, -2.55, "shingle_wood"], [Vector2(-5.0, 6.5), 172.0, 6.6, 5.0, -1.75, "slate"], [Vector2(6.0, 14.5), -160.0, 7.0, 5.2, -2.95, "shingle_plum"], [Vector2(-15.0, -7.0), 48.0, 6.0, 4.8, -2.7, "slate"], [Vector2(13.0, -10.0), -30.0, 6.4, 5.0, -2.25, "shingle_wood"]]
const H := 2.6

var _asked := false
var _wait := -1.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.27, 0.26, 0.26), "stone_b": Color(0.19, 0.18, 0.19), "stone_c": Color(0.36, 0.34, 0.33), "moss_color": Color(0.21, 0.20, 0.18)}


func draw() -> void:
	for i in ROOFS.size():
		var r: Array = ROOFS[i]
		k.cottage(k._at(r[0].x, r[0].y), r[1], r[2], r[3], H, {"key": "stone_dark_cut", "course": 0.6, "roof": r[5], "rise": 2.7, "over": 0.45, "lift": r[4], "lit": false, "door": -1.4, "windows": [1.5], "sag": 0.42, "chimney": r[2] * (0.3 if i % 2 else -0.3), "shutters": "shutter_bare"})
		# ash climbs one side of every roof and lies in the valley behind
		var away := deg_to_rad(float(r[1]) + 180.0)
		var c: Vector2 = r[0] + Vector2(sin(away), cos(away)) * 2.4
		k.drift(Vector3(c.x, 0, c.y), float(r[2]) * 0.95, 4.6, r[1], func(u: float, v: float) -> float: return (1.35 + 0.25 * sin(u * 5.0 + i)) * exp(-(u * u * 2.0 + (v - 0.1) * (v - 0.1) * 3.0)), "ash_drift", 18)
	_dug_house()
	_spire()
	# poles with rags from chimney to chimney: the street, as it runs now
	var way := [Vector2(3.4, 5.4), Vector2(0.5, 10.5), Vector2(-7.5, 11.5), Vector2(-13.0, 10.5)]
	var last := Vector3.ZERO
	for i in way.size():
		var p := k._at(way[i].x, way[i].y, -0.5)
		var top := p + Vector3(0.1, 2.6, 0.05)
		k.pole(p, top, 0.05, 0.04, "timber_old", null, 6)
		k.rag(top - Vector3(0, 0.05, 0), top + Vector3(0.45, -0.1, 0.1), 0.35, "cloth_rust", 0.4)
		if i:
			k.rope(last, top - Vector3(0, 0.3, 0), 0.5, 0.018)
		last = top - Vector3(0, 0.3, 0)
	for i in 30:      # footprints from the dug door to the spire and back, always the same feet
		var t := i / 29.0 * (way.size() - 1)
		var j := mini(int(t), way.size() - 2)
		var a: Vector2 = way[j].lerp(way[j + 1], t - j)
		var d: Vector2 = (way[j + 1] - way[j]).normalized()
		var side := Vector2(-d.y, d.x) * (0.14 if i % 2 else -0.14)
		var q := k._at(a.x + side.x, a.y + side.y, 0.012)
		k.tm.push(Transform3D(Basis(Vector3.UP, atan2(d.x, d.y)), q))
		k.fine.push(k.tm.xf)
		k.fine.blob(Vector3.ZERO, Vector3(0.06, 0.010, 0.15), "coal", 9, 4)
		k.fine.pop()
		k.tm.pop()
	# the tops of things: a garden fence, a cart, the well's roof, a swing whose seat lies on the ground
	for i in 11:
		var p := k._at(-2.4 + i * 0.55, 1.4 + 0.25 * sin(i), -0.4)
		k.board(p, p + Vector3(rng.randfn(0, 0.05), 0.75 - 0.35 * absf(sin(i * 0.7)), rng.randfn(0, 0.08)), 0.12, 0.04, Vector3(0, 0, 1), "boards_grey")
	k.into(k._at(8.4, -3.0, -0.62), 40.0, Vector3(0.0, 0, 12.0))
	for z: float in [-0.7, 0.7]:
		k._wheel(Vector3(0, 0.6, z), 0.72)
	k.out()
	var w := k._at(-1.0, -13.5, -1.5)
	k.into(w, 20.0)
	for x: float in [-0.9, 0.9]:
		k.pole(Vector3(x, 0, 0), Vector3(x, 2.3, 0), 0.09, 0.08, "timber_old", null, 7)
	k.roof(2.2, 1.6, 2.1, 0.8, 0.25, "shingle_wood")
	k.out()
	_dead_tree(k._at(16.5, 6.0, -0.8), 1.0, true)
	_dead_tree(k._at(-9.0, 15.0, -1.2), 0.8, false)
	_dead_tree(k._at(-21.0, -2.0, -1.0), 0.9, false)


func _dead_tree(p: Vector3, s: float, swing: bool) -> void:
	var trunk := [p, p + Vector3(0.1, 1.8, 0.1) * s, p + Vector3(-0.15, 3.4, 0.0) * s, p + Vector3(0.1, 5.2, -0.1) * s]
	k.tm.tube(trunk, [0.36 * s, 0.28 * s, 0.22 * s, 0.10 * s], "black_bark", 10)
	k.pole_shape(trunk[0], trunk[2], 0.3 * s)
	for i in 9:
		var a := i * 2.4 + p.x
		var from: Vector3 = (trunk[1] as Vector3).lerp(trunk[3], 0.25 + 0.08 * i)
		var l := (2.6 - i * 0.18) * s
		var d := Vector3(cos(a), 0.35, sin(a))
		if i == 0 and swing:
			d = Vector3(-1.0, 0.15, 0.1)
		var mid := from + d * l * 0.55 + Vector3(0, 0.15, 0)
		var end := from + d * l + Vector3(0, 0.35, 0)
		k.tm.tube([from, mid, end], [0.12 * s, 0.075 * s, 0.015], "black_bark", 6)
		for j in 3:
			var q := mid.lerp(end, 0.2 + j * 0.3)
			k.tm.tube([q, q + Vector3(sin(a + j * 2.0) * 0.5, 0.45, cos(a + j * 2.0) * 0.5) * s], [0.03 * s, 0.006], "black_bark", 4)
		if i == 0 and swing:
			for z: float in [-0.25, 0.25]:
				var g := k._at(mid.x, mid.z + z, 0.04)
				k.rope(mid + Vector3(0, 0, z), g, 0.0, 0.018, "rope", false)
			var g := k._at(mid.x, mid.z, 0.05)
			k.board(g - Vector3(0, 0, 0.36), g + Vector3(0, 0, 0.36), 0.24, 0.05, Vector3.UP, "boards_red")


## The one with a light: ash to the eaves on three sides, a trench up to the door with
## planks to hold it, a swept step, a broom.
func _dug_house() -> void:
	var at := k._at(DUG.x, DUG.y)
	k.cottage(at, 0.0, 7.2, 5.2, H, {"key": "stone_dark_cut", "course": 0.6, "roof": "slate", "rise": 2.8, "over": 0.45, "door": -0.6, "windows": [1.7], "sag": 0.3, "chimney": 2.3, "shutters": "shutter_clay", "door_key": "boards_red"})
	var y := k._span(at, 7.8, 5.8).y + 0.1
	var dig := func(u: float, v: float) -> float:
		var x := u * 11.0 + 0.6      # metres from the middle of the trench
		var z := v * 10.5
		var high := 2.15 * exp(-(u * u * 1.7 + v * v * 1.3)) + 0.15 * sin(u * 9.0 + v * 5.0)
		if z > 2.2:
			var cut := 1.0 - smoothstep(0.85, 1.55, absf(x - 0.6 * sin((z - 2.6) * 0.45)))
			high = lerpf(high, -0.05, cut)
		return high
	k.drift(Vector3(DUG.x, 0, DUG.y), 11.0, 10.5, 0.0, dig, "ash_drift", 56)
	k.into(Vector3(DUG.x, y, DUG.y), 0.0)
	for sx: float in [-1.0, 1.0]:      # what holds the ash back from the way in
		for i in 5:
			var z := 3.3 + i * 0.95
			var x := -0.6 + 0.6 * sin((z - 2.6) * 0.45) + sx * 1.12
			k.pole(Vector3(x, -0.6, z), Vector3(x + sx * 0.10, 1.75 - i * 0.18, z), 0.07, 0.06, "timber_old", null, 7)
			if i < 4:
				var x2 := -0.6 + 0.6 * sin((z + 0.95 - 2.6) * 0.45) + sx * 1.12
				for j in 5 - i / 2:
					k.board(Vector3(x + sx * 0.12, 0.12 + j * 0.31, z), Vector3(x2 + sx * 0.12, 0.10 + j * 0.31, z + 0.95), 0.29, 0.05, Vector3(-sx, 0, 0), ["boards_grey", "wreck_wood", "boards_barn"][(i + j) % 3])
	Kit.TownWares.broom(k.fine, Vector3(0.45, 0.0, 2.95), 200.0)
	Kit.TownWares.bucket(k.fine, Vector3(-1.45, 0.0, 3.1), false)
	Kit.TownWares.boots(k.fine, Vector3(0.1, 0.05, 3.0), 185.0)
	TownFurniture.lantern(k.tm, Vector3(0.25, 1.92, 2.98), "lantern", 1.1)
	k.lights.append([k.here(Vector3(0.0, 1.5, 3.7)), Color(1.0, 0.64, 0.34), 9.0, 2.4])
	k.tm.box(Vector3(2.3, H + 2.8 + 0.62, -0.62), Vector3(0.44, 0.05, 0.36), "fire", Vector3.ZERO, false)      # the only chimney with anything in it
	k.lights.append([k.here(Vector3(2.3, H + 4.0, -0.6)), Color(1.0, 0.45, 0.2), 4.0, 1.2])
	k.out()


## The church went down on one knee. Its spire leans out of the ash, louvres open, and a
## ladder goes in.
func _spire() -> void:
	var p := k._at(SPIRE.x, SPIRE.y, -1.6)
	k.into(p, 24.0, Vector3(4.0, 0, -13.0))
	Kit.Stones.courses(k.tm, Vector3(0, -2.5, 0), Vector3(4.4, 4.6, 4.4), "stone_dark_cut", rng, 0.56, 0.0, 3)
	for turn in 4:      # the belfry: four posts, louvres between them, one side stove in
		k.tm.push(Transform3D(Basis(Vector3.UP, turn * PI * 0.5), Vector3.ZERO))
		Kit.Stones.courses(k.tm, Vector3(1.85, 2.1, 1.85), Vector3(0.75, 2.9, 0.75), "stone_dark_cut", rng, 0.5, 0.0, 2)
		if turn != 0:
			for j in 7:
				k.board(Vector3(-1.5, 2.35 + j * 0.38, 1.82), Vector3(1.5, 2.35 + j * 0.38 + rng.randfn(0, 0.03), 1.82), 0.42, 0.05, Vector3(0, 0.55, 1), "boards_grey")
			k.tm.box(Vector3(0, 3.55, 1.45), Vector3(3.0, 2.9, 0.08), "ancient_dark", Vector3.ZERO, false)
		k.board(Vector3(-2.4, 5.12, 2.0), Vector3(2.4, 5.12, 2.0), 0.36, 0.42, Vector3(0, 0, 1), "timber_old")
		k.tm.pop()
	k.tm.lathe(Vector3(0, 5.2, 0), [Vector2(3.35, -0.12), Vector2(3.3, 0.05), Vector2(2.55, 1.0), Vector2(2.0, 2.4), Vector2(1.1, 6.0), Vector2(0.18, 9.8), Vector2(0, 9.9)], 8, "slate", Vector3.ZERO, false, 1.0, PI / 8.0)
	k.tm.lathe(Vector3(0, 5.05, 0), [Vector2(3.3, 0.02), Vector2(0, 0.02)], 8, "timber_old", Vector3.ZERO, false, 1.0, PI / 8.0)
	for a in 8:
		var q := TAU * a / 8.0 + PI / 8.0
		var d := Vector3(cos(q), 0, sin(q))
		k.tm.tube([d * 3.33 + Vector3(0, 5.25, 0), d * 2.57 + Vector3(0, 6.2, 0), d * 2.02 + Vector3(0, 7.6, 0), d * 1.12 + Vector3(0, 11.2, 0), d * 0.2 + Vector3(0, 15.0, 0)], [0.07, 0.07, 0.065, 0.055, 0.05], "roof_lead", 6)
	k.pole(Vector3(0, 14.9, 0), Vector3(0, 16.9, 0), 0.06, 0.03, "iron_rust", null, 6, 0.0)
	k.tm.blob(Vector3(0, 15.4, 0), Vector3(0.24, 0.24, 0.24), "verdigris", 10, 7)
	k.board(Vector3(-0.55, 16.2, 0), Vector3(0.75, 16.2, 0), 0.10, 0.03, Vector3(0, 0, 1), "iron_rust")
	k.tm.lathe(Vector3(0, 3.25, 0), [Vector2(0.80, 0.0), Vector2(0.84, 0.08), Vector2(0.68, 0.28), Vector2(0.55, 0.7), Vector2(0.48, 1.05), Vector2(0.36, 1.28), Vector2(0, 1.42)], 16, "copper_old")
	k.pole(Vector3(-1.9, 4.8, 0), Vector3(1.9, 4.8, 0), 0.13, 0.13, "timber_old", null, 8, 0.0)
	k._box_shape(Vector3(0, 0, 0), Vector3(4.4, 4.4, 4.4), "stone", k.tm.xf.basis)
	k.ladder(Vector3(0.5, 0.6, 3.4), Vector3(0.5, 2.6, 2.1), 0.6)
	TownFurniture.lantern(k.tm, Vector3(-0.9, 2.95, 1.9), "lantern", 1.0)
	k.lights.append([k.here(Vector3(-0.6, 2.9, 2.6)), Color(1.0, 0.66, 0.36), 8.0, 1.8])
	k.out()
	k.drift(Vector3(SPIRE.x - 0.8, 0, SPIRE.y - 1.0), 6.5, 6.5, 24.0, func(u: float, v: float) -> float: return 1.5 * exp(-(u * u * 2.4 + (v + 0.2) * (v + 0.2) * 2.4)), "ash_drift", 22)


func dress() -> void:
	var y := k._span(k._at(DUG.x, DUG.y), 7.8, 5.8).y + 0.1
	var door := Vector3(DUG.x - 0.6, y + 1.0, DUG.y + 3.1)
	use_spot(door, 2.2, func() -> String: return "" if _asked else "Knock", func() -> void:
		_asked = true
		_wait = 0.0
		sound("door_knock", door, -6.0, 1.0, 24.0))
	chest(k._at(SPIRE.x + 3.2, SPIRE.y + 3.6), 3, 30.0)


func tick(delta: float, _d: float) -> void:
	if _wait < 0.0 or _wait > 12.0:
		return
	var was := _wait
	_wait += delta
	var spot := Vector3(DUG.x - 0.6, k._g(DUG.x, DUG.y) + 1.0, DUG.y + 3.1)
	if was < 1.6 and _wait >= 1.6:
		say("A long quiet. Then a voice, very close to the wood: \"Is it morning?\"", 4.5)
		sound("small_step", spot, -8.0, 0.9, 14.0)
	elif was < 7.0 and _wait >= 7.0:
		say("\"No matter. We keep a plate warm. Whoever digs out the next house, take what is by the bell.\"", 6.0)
