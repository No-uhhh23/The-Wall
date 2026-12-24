extends "res://scripts/beyond/places/stead.gd"
## The Lee: the wind has never stopped here, so they built a wave of old ships' planking
## to stand behind. Every roof is chained to a boulder. On the sheltered side a candle burns
## straight; ten steps out it takes your hat.

const EYE := Vector2(-16.0, 0.0)      # the middle of the curve
const R := 33.0
const WIDE := 1.12      # radians to each side
const CURVE := [Vector2(0.0, -1.2), Vector2(0.7, 1.6), Vector2(0.9, 3.4), Vector2(0.6, 5.2), Vector2(-0.3, 6.9), Vector2(-1.8, 8.3), Vector2(-3.7, 9.2), Vector2(-5.7, 9.3)]
const HOUSES := [[Vector2(6.0, -14.5), -48.0, 7.0, 4.8], [Vector2(9.5, -4.5), -82.0, 6.2, 4.6], [Vector2(8.6, 6.4), -106.0, 7.4, 4.8], [Vector2(1.6, 16.5), -150.0, 6.4, 4.6], [Vector2(-6.5, -13.0), 12.0, 6.0, 4.4], [Vector2(-8.0, 10.0), 168.0, 6.6, 4.6]]

var _vane: Node3D
var _heard := false
var _t := 0.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.47, 0.47, 0.44), "stone_b": Color(0.34, 0.35, 0.35), "stone_c": Color(0.58, 0.56, 0.50), "moss_color": Color(0.27, 0.33, 0.12)}


func _on(a: float, off: float, y: float) -> Vector3:
	var x := EYE.x + cos(a) * (R + off)
	var z := EYE.y + sin(a) * (R + off)
	return Vector3(x, _base(a) + y, z)


func _base(a: float) -> float:
	return lerpf(k._g(EYE.x + cos(a) * R, EYE.y + sin(a) * R), _mean, 0.55)


var _mean := 0.0


func draw() -> void:
	for i in 9:
		var a := lerpf(-WIDE, WIDE, i / 8.0)
		_mean += k._g(EYE.x + cos(a) * R, EYE.y + sin(a) * R) / 9.0
	_wave()
	for i in HOUSES.size():
		_house(HOUSES[i], i)
	# the green in the middle: a hearth in the open (here one can), a table, hens' house, a well
	k.campfire(k._at(-1.5, 0.5))
	for a: float in [0.6, 2.3, 4.0, 5.4]:
		k.log_seat(k._at(-1.5 + cos(a) * 2.4, 0.5 + sin(a) * 2.4), rad_to_deg(-a) + 90.0)
	k.stones.pave(range(25).map(func(i: int) -> Vector2: return Vector2(-28.0 + i * 1.25, 1.8 * sin(i * 0.22) - 0.6)), func(_t: float) -> float: return 2.1, func(t: float) -> float: return 0.55 * absf(t - 0.6))
	k.into(k._at(-3.5, -7.0), 20.0)      # washing, hanging straight down: the only place for miles
	for x: float in [-3.0, 3.0]:
		k.pole(Vector3(x, -0.6, 0), Vector3(x, 2.3, 0), 0.08, 0.07, "timber_old", null, 7)
	k.strung(Vector3(-3.0, 2.2, 0), Vector3(3.0, 2.2, 0), 0.22, 6, func(j: int, p: Vector3) -> void:
		k.rag(p + Vector3(-0.38, 0, 0), p + Vector3(0.38, 0, 0), [1.3, 0.8, 1.1, 0.7, 1.4, 0.9][j % 6], ["cloth_cream", "cloth_rust", "cloth_slate", "cloth_moss", "cloth_oat", "cloth_wine"][j % 6], 0.02))
	k.out()
	for q: Array in [[Vector2(1.5, -8.0), 1.0], [Vector2(3.4, 0.6), 1.0], [Vector2(-1.8, 9.0), 1.0]]:
		k.lantern_on(k._at(q[0].x, q[0].y), Vector3(-0.4, 0, 0.1), 2.3)
	k.into(k._at(2.5, 9.6), 30.0)
	for i in 5:      # a kitchen garden, that would not last an hour outside
		for j in 3:
			k.tm.herb(["bush", "spikes"][(i + j) % 2], Vector3((i - 2) * 0.8, 0.02, (j - 1) * 0.85), 0.55, i * 2.0 + j, TownMesh.Herbs.petal(rng))
	Kit.TownWares.bucket(k.fine, Vector3(2.4, 0.0, 0.2), true)
	Kit.TownWares.broom(k.fine, Vector3(2.3, 0.0, 1.0), 10.0, 0.0)
	k.out()
	# outside the wave: what the wind has thrown against it in all these years
	for i in 46:
		var a := rng.randf_range(-WIDE, WIDE) * 0.96
		var off := rng.randf_range(1.6, 4.2)
		var p := _on(a, off, 0.0)
		var s := rng.randf_range(0.6, 1.5) * (1.5 - (off - 1.6) * 0.3)
		k.stones.put("round", k._at(p.x, p.z, s * 0.18), Vector3(s * 1.2, s * 0.8, s), Kit.Loose.turned(rng.randf() * 20, rng.randf() * 360, 0), 0.6, 0.3)
	for i in 9:
		var a := rng.randf_range(-0.9, 0.9)
		var p := _on(a, 1.9, 0.0)
		k.pole(k._at(p.x + 1.8, p.z + rng.randf_range(-2, 2), 0.1), p + Vector3(-0.7, rng.randf_range(1.0, 3.0), 0), 0.09, 0.05, "wreck_wood", null, 7)


## Ribs like a ship's, planks across them, props against the wind and stone on their feet.
func _wave() -> void:
	const N := 22
	for i in N + 1:
		var a := lerpf(-WIDE, WIDE, i / float(N))
		var low := 1.0 - 0.52 * pow(absf(i / float(N) * 2.0 - 1.0), 3.0)      # it dies away at both ends
		var pts := []
		var rad := []
		for j in CURVE.size():
			var c: Vector2 = CURVE[j]
			pts.append(_on(a, c.x - 0.28, c.y * (low if j > 0 else 1.0)))
			rad.append(lerpf(0.26, 0.13, j / 7.0))
		k.tm.tube(pts, rad, "wreck_rib", 8)
		if i % 2 == 0:
			var foot := _on(a, 5.6, 0.0)
			k.pole(k._at(foot.x, foot.z, -0.5), pts[4] + Vector3(cos(a), 0, sin(a)) * 0.5, 0.2, 0.15, "wreck_rib", null, 8)
			for s in 4:
				k.stones.put("field", k._at(foot.x + rng.randfn(0, 0.5), foot.z + rng.randfn(0, 0.5), 0.18 + 0.12 * s), Vector3(1.1, 0.6, 0.9), Kit.Loose.turned(0, s * 80.0 + i * 20.0, 0), 0.4, 0.4)
	var solid := PackedVector3Array()
	const ROWS := 26
	for r in ROWS:
		var i := -(r % 3)
		while i < N:
			var i0 := maxi(i, 0)
			var i1 := mini(i + 3, N)
			i += 3
			if i1 <= i0 or rng.randf() < (0.004 if r < 22 else 0.08):
				continue
			var key: String = ["wreck_wood", "boards_grey", "wreck_wood", "boards_barn", "wreck_wood", "boards_grey", "boards_blue"][rng.randi() % 7]
			var lift := rng.randf_range(-0.02, 0.05)
			for s in range(i0, i1):
				k.board(_plank(s, N, r + 0.5, ROWS, lift), _plank(s + 1, N, r + 0.5, ROWS, lift), _girth(r, ROWS) * 1.13, 0.07, _way(s + 0.5, N, r + 0.5, ROWS), key)
	for r in 8:
		for s in range(0, N, 2):
			var a := _plank(s, N, r * ROWS / 8.0, ROWS, 0.0)
			var b := _plank(s + 2, N, r * ROWS / 8.0, ROWS, 0.0)
			var c := _plank(s + 2, N, (r + 1) * ROWS / 8.0, ROWS, 0.0)
			var d := _plank(s, N, (r + 1) * ROWS / 8.0, ROWS, 0.0)
			solid.append_array([a, b, c, a, c, d])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	k.tm.add_shape(sh, Transform3D.IDENTITY, "wood")
	for i in range(1, N, 2):      # long pennants off the crest, all saying the same thing
		var a := lerpf(-WIDE, WIDE, i / float(N))
		var tip := _plank(i, N, ROWS - 0.3, ROWS, 0.1)
		k.pole(tip + Vector3(0.3, -0.2, 0), tip + Vector3(-0.1, 1.9, 0), 0.05, 0.035, "timber_old", null, 6)
		k.flags.streamer(tip + Vector3(-0.1, 1.8, 0), Vector3(-1.0, 0.04, 0.12 * sin(a * 3.0)).normalized(), 3.2 + 0.8 * (i % 4), 0.55, [Kit.Flags.RUST, Kit.Flags.SALT, Kit.Flags.STORM][(i / 2) % 3], true)


func _girth(r: float, rows: int) -> float:
	return 14.2 / rows * (1.0 if r > 1.0 else 1.1)


func _plank(i: float, n: int, r: float, rows: int, lift: float) -> Vector3:
	var t := i / float(n)
	var a := lerpf(-WIDE, WIDE, t)
	var low := 1.0 - 0.52 * pow(absf(t * 2.0 - 1.0), 3.0)
	var u := clampf(r / rows, 0.0, 1.0) * 7.0
	var j := mini(int(u), 6)
	var c: Vector2 = (CURVE[j] as Vector2).lerp(CURVE[j + 1], u - j)
	return _on(a, c.x + lift, c.y * (low if c.y > 0.0 else 1.0))


func _way(i: float, n: int, r: float, rows: int) -> Vector3:
	var a := _plank(i, n, r - 0.4, rows, 0.0)
	var b := _plank(i, n, r + 0.4, rows, 0.0)
	var c := _plank(i + 0.4, n, r, rows, 0.0) - _plank(i - 0.4, n, r, rows, 0.0)
	return c.cross(b - a).normalized() * -1.0


## Low, thick and round-shouldered, a chain over the thatch at both ends.
func _house(q: Array, i: int) -> void:
	var p: Vector2 = q[0]
	var w: float = q[2]
	var d: float = q[3]
	var at := k._at(p.x, p.y)
	k.cottage(at, q[1], w, d, 1.95, {"key": "stone_cut", "course": 0.56, "roof": "sod" if i % 2 else "thatch", "rise": 1.9, "over": 0.62, "door": -w * 0.12, "windows": [w * 0.26], "sag": 0.3, "chimney": w * 0.33, "shutters": ["shutter_clay", "shutter_slate", "shutter_moss"][i % 3], "door_key": ["boards_blue", "boards_red", "boards_green"][i % 3]})
	var y := k._span(at, w + 0.6, d + 0.6, q[1]).y + 0.10
	k.into(Vector3(p.x, y, p.y), q[1])
	for x: float in [-w * 0.30, w * 0.12]:
		var over := []
		for j in 13:
			var z := lerpf(-d * 0.5 - 0.62, d * 0.5 + 0.62, j / 12.0)
			over.append(Vector3(x, Kit.under_roof(z, d, 1.95, 1.9, 0.62) + 0.30, z))
		for sz: float in [-1.0, 1.0]:
			var stone := k.here(Vector3(x, 0, sz * (d * 0.5 + 1.75)))
			var top := k._at(stone.x, stone.z, 0.55)
			k.stones.put("round", k._at(stone.x, stone.z, 0.25), Vector3(1.15, 0.9, 1.0), Kit.Loose.turned(0, i * 40.0 + x * 9.0, 0), 0.4, 0.4)
			var foot := Vector3(x, top.y - y, sz * (d * 0.5 + 1.75))
			if sz > 0.0:
				over.append(foot)
			else:
				over.push_front(foot)
		k.chain(over, 0.44, 0.23, 0.042, "iron_rust", false)
	TownFurniture.bench(k.fine, Vector3(w * 0.26, 0.0, d * 0.5 + 0.75), 0.0, 1.5)
	match i % 3:
		0: Kit.TownWares.basket(k.fine, Vector3(-w * 0.40, 0.0, d * 0.5 + 0.7), "apples", rng)
		1: Kit.TownWares.wheelbarrow(k.fine, Vector3(-w * 0.5 - 0.6, 0.0, d * 0.5 + 0.4), 30.0)
		2: Kit.TownWares.boots(k.fine, Vector3(-w * 0.30, 0.02, d * 0.5 + 0.6), 170.0)
	for j in 3:      # hats, on pegs, each with a string
		if i % 2 == 0:
			Kit.TownWares.hat_on_peg(k.fine, Vector3(w * 0.02 + j * 0.24 - 0.02, 1.62, d * 0.5 + 0.27), 0.0, ["leather", "straw", "cloth_slate"][j])
	k.out()


func dress() -> void:
	var tip := _plank(11, 22, 25.5, 26, 0.1)
	_vane = piece("Vane", tip + Vector3(0, 2.6, 0), func() -> void:
		k.tm.tube([Vector3(0, -2.8, 0), Vector3(0, 0.1, 0)], [0.06, 0.05], "iron_rust", 7)
		for s in 6:
			var a := TAU * s / 6.0
			var arm := Vector3(0, cos(a), sin(a))
			k.tm.tube([Vector3.ZERO, arm * 1.2], [0.03, 0.02], "iron_rust", 5)
			var side := Vector3(1, 0, 0) * 0.22 + arm.cross(Vector3.RIGHT) * 0.22
			for n: float in [1.0, -1.0]:
				k.tm.quad(arm * 0.45 - side, arm * 0.45 + side, arm * 1.2 + side, arm * 1.2 - side, "wreck_sail", [], [Vector3.RIGHT * n, Vector3.RIGHT * n, Vector3.RIGHT * n, Vector3.RIGHT * n]), 600.0)
	chest(k._at(-10.6, 2.6), 2, 200.0)
	use_spot(k._at(13.0, 1.0, 1.0), 2.6, func() -> String: return "" if _heard else "Put your ear to the planks", func() -> void:
		_heard = true
		hear("sea_answer", k._at(15.0, 1.0, 2.0), 0.0, 0.8, 40.0)
		say("A thousand miles of wind lean on the other side. Between two boards somebody has pushed a purse, and a note: for whoever fixes the next plank.", 7.0)
		chest(k._at(12.2, 3.0), 3, 250.0))


func tick(delta: float, _d: float) -> void:
	_t += delta
	if _vane != null:
		_vane.rotation.x = _t * 6.5
