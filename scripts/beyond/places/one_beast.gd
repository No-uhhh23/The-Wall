extends "res://scripts/beyond/places/stead.gd"
## The Hall of One Beast: a hall built out of a single animal. The ribs are its rafters,
## the hide its roof, one goes in by the mouth. Count the eyes on the way.
## And do not lay a hand on the third rib on the left, unless you want to know.

const RINGS := [[-15.0, 2.0, 2.6], [-12.4, 3.0, 3.9], [-9.6, 3.9, 5.0], [-6.8, 4.5, 5.8], [-4.0, 4.8, 6.3], [-1.2, 4.9, 6.4], [1.6, 4.7, 6.1], [4.4, 4.3, 5.5], [7.2, 3.6, 4.7], [9.6, 2.9, 4.0]]
const THIRD := Vector3(-4.55, 1.3, -4.0)

var _beat := -1.0
var _glow: OmniLight3D
var _next := 0.0
var _told := false


func tint() -> Dictionary:
	return {"stone_a": Color(0.55, 0.60, 0.64), "stone_b": Color(0.40, 0.46, 0.52), "stone_c": Color(0.70, 0.74, 0.76), "moss_color": Color(0.92, 0.94, 0.96)}


func draw() -> void:
	var low := k._span(Vector3(0, 0, -2.5), 9.0, 25.0)
	var y := low.y - 0.05
	k.into(Vector3(0, y, 0))
	k.hide_over(RINGS, {"skin": "leather", "lining": "leather_dark", "over": 2.6, "r": 0.30, "thick": 0.2,
		"gone": func(r: float, m: float) -> bool: return (absf(r - 5.4) < 0.5 and m > 0.55 and m < 0.72) or (absf(r - 2.4) < 0.3 and m > 0.28 and m < 0.40)})
	k.hide_end(RINGS[0], -1.0, [0.02, 0.05, 1.0], "leather", "")
	k.hide_end(RINGS[-1], 1.0, [1.55, 2.75, 1.0], "leather", "")
	# patches sewn on where the wind got in, each from something else
	for q: Array in [[-7.6, 0.9, "fur"], [-2.2, 2.15, "fur_pale"], [2.9, 0.75, "cloth_rust"], [5.7, 2.3, "fur_dark"], [-10.8, 2.0, "sackcloth"], [0.2, 1.05, "fur_dark"]]:
		var z: float = q[0]
		var a: float = q[1]
		var row: Array = _ring_at(z)
		var c := _on(row, a, 0.10)
		var n := Vector3(cos(a) / float(row[1]), sin(a) / float(row[2]), 0).normalized()
		var s := Vector3(-n.y, n.x, 0)
		for i in 5:
			for j in 4:
				var f := func(u: int, v: int) -> Vector3:
					var aa := a + (v / 4.0 - 0.5) * 0.42
					return _on(_ring_at(z + (u / 5.0 - 0.5) * 2.3), aa, 0.10 + 0.03 * sin(u * 2.0 + v))
				var p := [f.call(i, j), f.call(i + 1, j), f.call(i + 1, j + 1), f.call(i, j + 1)]
				k.tm.quad(p[0], p[1], p[2], p[3], q[2], [Vector2(i, j) * 0.4, Vector2(i + 1, j) * 0.4, Vector2(i + 1, j + 1) * 0.4, Vector2(i, j + 1) * 0.4], [n, n, n, n])
		for e in 8:
			var u := (e / 7.0 - 0.5) * 2.2
			for sg: float in [-0.52, 0.52]:
				var p := _on(_ring_at(z + u), a + sg * 0.40, 0.13)
				k.fine.tube([p - s * 0.12, p + s * 0.12 + Vector3(0, 0, 0.05)], [0.018, 0.018], "rope", 4)
	# the floor: earth trodden hard, furs, a long pit of embers down the middle with the great stones round it
	for i in 12:
		var z := -13.4 + i * 1.95
		var row := _ring_at(z)
		k.tm.box(Vector3(0, 0.0, z), Vector3(float(row[1]) * 2.0 - 0.3, 0.16, 1.98), "sod" if i > 10 else "leather_dark", Vector3.ZERO, false)
	k.tm.box(Vector3(0, 0.12, -3.0), Vector3(1.0, 0.06, 9.4), "coal", Vector3.ZERO, false)
	for i in 6:
		k.tm.flame(Vector3(0.12 * sin(i * 2.0), 0.14, -6.9 + i * 1.55), 0.75, 0.55 + 0.35 * (i % 2))
	k.lights.append([Vector3(0, y + 1.7, -5.2), Color(1.0, 0.55, 0.26), 9.0, 2.6])
	k.lights.append([Vector3(0, y + 1.7, -0.6), Color(1.0, 0.55, 0.26), 9.0, 2.4])
	for i in 22:
		var side := -1.0 if i % 2 else 1.0
		k.stones.put("field", Vector3(side * 0.78, y + 0.16, -7.7 + (i / 2) * 0.92), Vector3(0.45, 0.34, 0.85), Kit.Loose.turned(0, rng.randfn(0, 6), 0), 0.0, 0.7)
	# benches along the sides cut from its shoulder blades, furs on them, whoever sat here has just gone out
	for side: float in [-1.0, 1.0]:
		for i in 3:
			var z := -8.4 + i * 3.6
			for e: float in [-1.2, 1.2]:
				Kit.Stones.block(k.tm, Vector3(side * 2.75, 0.24, z + e), Vector3(0.6, 0.42, 0.4), "stone_dark_cut", Vector3.ZERO, 2)
			k.board(Vector3(side * 2.75, 0.50, z - 1.55), Vector3(side * 2.75, 0.50, z + 1.55), 0.75, 0.11, Vector3.UP, "old_bone")
			k._box_shape(Vector3(side * 2.75, 0.28, z), Vector3(0.75, 0.56, 3.1), "wood")
			Kit.TownWares.pelt(k.fine, Vector3(side * 2.75, 0.58, z - 0.4), 90.0 + i * 20.0, ["fur", "fur_pale", "fur_dark"][(i + int(side > 0)) % 3], 0.85)
	Kit.TownWares.goblet(k.fine, Vector3(2.7, 0.57, -4.1), "old_bone")
	Kit.TownWares.lute(k.fine, Vector3(-3.4, 0.10, 1.4), 60.0)
	# at the far end the seat: its hip bone, set upright, and the shields of those who brought it down
	k.stones.put("flat", Vector3(0, y + 0.18, -11.6), Vector3(3.6, 0.4, 2.2), Kit.Loose.turned(0, 0, 0), 0.0, 0.5)
	for side: float in [-1.0, 1.0]:
		k.tm.tube([Vector3(side * 0.35, 0.3, -12.1), Vector3(side * 0.95, 0.8, -12.2), Vector3(side * 1.35, 1.7, -12.35), Vector3(side * 1.05, 2.6, -12.45), Vector3(side * 0.45, 2.95, -12.4)], [0.26, 0.24, 0.30, 0.24, 0.10], "old_bone", 10)
		k.tm.tube([Vector3(side * 0.75, 0.35, -12.0), Vector3(side * 0.80, 0.85, -11.6), Vector3(side * 0.78, 0.95, -11.1)], [0.15, 0.13, 0.15], "old_bone", 8)
	k.tm.lathe(Vector3(0, 0.38, -11.75), [Vector2(0.75, 0), Vector2(0.78, 0.28), Vector2(0.62, 0.40), Vector2(0, 0.36)], 16, "old_bone")
	Kit.TownWares.pelt(k.fine, Vector3(0, 0.80, -11.7), 0.0, "fur_pale", 1.0)
	k._box_shape(Vector3(0, 0.8, -12.0), Vector3(2.4, 1.6, 1.2), "wood")
	for i in 5:
		var row := _ring_at(-9.8 + i * 3.0)
		Kit.TownWares.round_shield(k.fine, Vector3(float(row[1]) - 0.75, 2.2, -9.8 + i * 3.0), -90.0, ["red", "blue", "green", "ochre", "red"][i], 0.48, 12.0)
		k.dry_fish(Vector3(-1.4 + 0.5 * i, 4.3, 3.0 + 0.4 * (i % 2)), 0.7)
	k.rope(Vector3(-2.4, 4.4, 3.2), Vector3(2.4, 4.4, 3.2), 0.1, 0.02)
	# a tally on the rib by the seat: strokes for winters, and a gap, and one more
	for i in 31:
		k.fine.box(Vector3(-3.55 + 0.02 * (i % 5), 0.8 + i * 0.05 + (0.35 if i == 30 else 0.0), -9.42), Vector3(0.16, 0.018, 0.03), "coal", Vector3(0, 0, 4), false)
	k.out()
	# outside: ropes and boulders that hold it down, its knuckles for stools, a sledge road of trodden snow
	for side: float in [-1.0, 1.0]:
		for i in 5:
			var z := -11.0 + i * 4.4
			var row := _ring_at(z)
			var p := k._at(side * (float(row[1]) + 2.6), z, 0.25)
			k.rope(Vector3(side * float(row[1]) * 0.72, y + float(row[2]) * 0.80, z), p, 0.12, 0.035)
			k.stones.put("round", p, Vector3(1.25, 0.95, 1.1), Kit.Loose.turned(0, i * 61, 0), 0.7, 0.3)
		for i in 9:
			var z := -14.0 + i * 2.8
			var row := _ring_at(clampf(z, -15.0, 9.6))
			k.stones.put("field", k._at(side * (float(row[1]) + 0.35), z, 0.18), Vector3(1.5, 0.75, 0.9), Kit.Loose.turned(rng.randfn(0, 6), 90 + rng.randfn(0, 8), rng.randfn(0, 6)), 0.75, 0.3)
	k.into(k._at(8.6, 8.0), 70.0)
	for x: float in [-2.2, 2.2]:
		k.pole(Vector3(x, -0.5, 0), Vector3(x, 2.4, 0), 0.10, 0.08, "old_bone", null, 7)
	k.pole(Vector3(-2.5, 2.3, 0), Vector3(2.5, 2.35, 0), 0.07, 0.06, "old_bone", null, 7)
	k.rag(Vector3(-1.9, 2.28, 0), Vector3(0.2, 2.30, 0), 1.7, "fur_dark", 0.1)
	k.rag(Vector3(0.5, 2.30, 0), Vector3(1.9, 2.32, 0), 1.3, "leather", 0.1)
	k.out()
	k.campfire(k._at(-7.4, 11.0), false)
	k.stones.pave(range(12).map(func(i: int) -> Vector2: return Vector2(0.5 * sin(i * 0.6), 17.5 + i * 1.1)), func(_t: float) -> float: return 2.2, func(t: float) -> float: return 0.15 + 0.6 * t)
	k.flags.streamer(Vector3(1.0, y + 8.6, 1.6), Vector3(0.8, 0.05, 0.5), 2.6, 0.32, Kit.Flags.RUST, true)
	k.flags.streamer(Vector3(-1.1, y + 8.9, -4.0), Vector3(0.8, 0.05, 0.5), 2.2, 0.28, Kit.Flags.SALT, true)


func _ring_at(z: float) -> Array:
	for i in RINGS.size() - 1:
		if z <= float(RINGS[i + 1][0]) or i == RINGS.size() - 2:
			var t := clampf(inverse_lerp(RINGS[i][0], RINGS[i + 1][0], z), 0.0, 1.0)
			return [z, lerpf(RINGS[i][1], RINGS[i + 1][1], t), lerpf(RINGS[i][2], RINGS[i + 1][2], t)]
	return RINGS[0]


func _on(row: Array, a: float, by: float) -> Vector3:
	var c := cos(a)
	return Vector3(signf(c) * pow(absf(c), 0.85) * (float(row[1]) + by), pow(sin(a), 0.85) * (float(row[2]) + by), row[0])


func dress() -> void:
	var y := k._span(Vector3(0, 0, -2.5), 9.0, 25.0).y - 0.05
	var bone := stone("hall_bone", Color(0.76, 0.71, 0.60), Color(0.56, 0.50, 0.40), Color(0.90, 0.92, 0.95), 0.35, 0.6)
	carved("far_beast_skull", bone, Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * 1.75), Vector3(0, y - 0.15, 11.6)), 1100.0)
	# the back of it: knuckle after knuckle along the ridge, down behind and away through the snow
	var at := []
	for i in 13:
		var z := -14.6 + i * 1.95
		var row := _ring_at(z)
		at.append(Transform3D(Basis.from_euler(Vector3(atan2(float(_ring_at(z + 1.0)[2]) - float(_ring_at(z - 1.0)[2]), 2.0) * -1.0, 0, 0)).scaled(Vector3.ONE * (0.62 + 0.45 * sin(PI * (i + 1) / 14.0))), Vector3(0, y + float(row[2]) + 0.22, z)))
	for i in 11:
		var t := i / 10.0
		var p := Vector3(4.2 * t * t * sin(t * 2.6), 0, -16.2 - i * lerpf(1.5, 1.0, t))
		p.y = lerpf(y + 1.9, k._g(p.x, p.z) + 0.18, smoothstep(0.0, 0.35, t))
		at.append(Transform3D((Basis(Vector3.UP, -0.9 * t) * Basis(Vector3.RIGHT, 0.5 * (1.0 - smoothstep(0.0, 0.4, t)))).scaled(Vector3.ONE * lerpf(0.75, 0.22, t)), p))
	many(load(BONES % "vertebra"), bone, at, 900.0)
	_glow = lamp(THIRD + Vector3(0.6, y + 0.4, 0), Color(1.0, 0.22, 0.10), 0.0, 6.0)
	use_spot(THIRD + Vector3(0.5, y, 0), 1.9, func() -> String: return "" if _beat >= 0.0 else "Lay a hand on the rib", func() -> void: _beat = 0.0)
	chest(Vector3(1.75, y + 0.1, -12.6), 3, -30.0)


func tick(delta: float, _d: float) -> void:
	if _glow == null:
		return
	if _beat < 0.0 or _beat > 16.0:
		_glow.light_energy = 0.0
		return
	_beat += delta
	_next -= delta
	if _next <= 0.0:
		_next = 1.9
		hear("heart", Vector3(0, 2.0, -4.0), 4.0, 0.7, 60.0)
		_glow.light_energy = 3.2
		shake(0.10, 14.0)
	_glow.light_energy = maxf(0.0, _glow.light_energy - delta * 2.2)
	if not _told and _beat > 5.0:
		_told = true
		say("It is slow, and a long way down, but it is there. The fire bends toward you and back again, all the way along the hall. They built their house in it, and never told anybody that it was only asleep.", 9.0)
