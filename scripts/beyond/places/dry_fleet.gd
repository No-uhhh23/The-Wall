extends "res://scripts/beyond/places/stead.gd"
## The Fleet That Waits: seven boats on the floor of a sea that left one morning.
## They are still moored, still painted every year, and the last of the crews
## lives in the biggest one and keeps the nets mended. She is sure of the date.

const TIDE := 3.4      # where the water stood, on the mooring posts


func tint() -> Dictionary:
	return {"stone_a": Color(0.70, 0.58, 0.44), "stone_b": Color(0.60, 0.47, 0.36), "stone_c": Color(0.76, 0.66, 0.52), "moss_color": Color(0.80, 0.74, 0.62), "lichen_color": Color(0.86, 0.82, 0.74)}


func draw() -> void:
	# the one that is lived in, chocked upright on her own ballast
	_home()
	# those that lie as the water put them down
	var lying := [[Vector2(-17, 6), 34.0, 9.5, 3.0, 1.5, Vector3(3, 0, 24), "boards_blue", 1.0], [Vector2(15, -9), -52.0, 8.4, 2.7, 1.35, Vector3(-2, 0, -27), "boards_red", 0.6],
		[Vector2(-12, -15), 78.0, 7.2, 2.4, 1.2, Vector3(2, 0, 21), "boards_green", 0.0], [Vector2(20, 13), 12.0, 10.5, 3.3, 1.7, Vector3(4, 0, -19), "boards_blue", 0.8]]
	for q: Array in lying:
		var c: Vector2 = q[0]
		var roll: float = (q[5] as Vector3).z
		var p := k._at(c.x, c.y, -0.30)
		var xf: Transform3D = k.boat(p, q[1], q[2], q[3], q[4], q[5], {"skin": q[6]})
		_rig(xf, q[2], q[3], q[7])
		# the sand has come up on the side she leans to, and stones hold the other
		k.drift(p + xf.basis * Vector3(-signf(roll) * float(q[3]) * 0.42, 0, 0), float(q[3]) * 0.8, float(q[2]) * 0.62, q[1], func(u: float, v: float) -> float: return 0.55 * (1.0 - v * v) * (1.0 - 0.4 * u * u), "dune_drift", 12)
		_moor(xf * Vector3(0, 0.25, float(q[2]) * 0.49), c + Vector2(sin(deg_to_rad(q[1])), cos(deg_to_rad(q[1]))) * (float(q[2]) * 0.5 + 6.5))
	# one little one, hauled up on trestles, half painted; the pot is still open
	for z: float in [-1.4, 1.4]:
		for sx: float in [-1.0, 1.0]:
			k.pole(k._at(4.0 + sx * 0.9, 13.0 + z, -0.2), k._at(4.0 + sx * 0.25, 13.0 + z, 1.25), 0.07, 0.06)
		k.pole(k._at(2.9, 13.0 + z, 1.05), k._at(5.1, 13.0 + z, 1.05), 0.09, 0.08)
	k.boat(k._at(4.0, 13.0, 1.1), 0.0, 4.6, 1.5, 0.7, Vector3(0, 0, 4), {"skin": "boards_red", "ribs": 0})
	Kit.TownWares.jar(k.fine, k._at(5.8, 12.2, 0.0), "paint_blue", 1.0, false)
	Kit.TownWares.bucket(k.fine, k._at(5.9, 13.4, 0.0), true)
	# the quay posts, with the old high water still on them
	for i in 6:
		var p := k._at(-9.0 + i * 3.6, -22.0 - 0.6 * absf(i - 2.5), -0.4)
		k.pole(p, p + Vector3(0.1 * sin(i * 2.0), TIDE + 1.4, 0), 0.24, 0.21, "timber_old", null, 9)
		k.pole_shape(p, p + Vector3(0, TIDE + 1.4, 0), 0.24)
		k.tm.lathe(p + Vector3(0, 0.3, 0), [Vector2(0.27, 0), Vector2(0.31, 0.5), Vector2(0.27, 1.4), Vector2(0.30, 2.2), Vector2(0.26, TIDE - 0.2), Vector2(0.23, TIDE)], 9, "old_bone")
		if i < 5:
			var q := k._at(-9.0 + (i + 1) * 3.6, -22.0 - 0.6 * absf(i - 1.5), 0)
			k.board(p + Vector3(0, TIDE + 1.3, -0.35), q + Vector3(0, TIDE + 0.9, -0.35), 0.5, 0.09, Vector3.UP, "boards_grey")
			k.board(p + Vector3(0, TIDE + 1.3, 0.25), q + Vector3(0, TIDE + 0.9, 0.25), 0.55, 0.09, Vector3.UP, "boards_grey")
	# nets out to dry on oars, though nothing has been wet for a lifetime
	for i in 4:
		var p := k._at(-3.5 + i * 2.7, -12.5 + 0.7 * sin(i * 1.9), -0.3)
		k.pole(p, p + Vector3(0.05, 2.6, 0.1), 0.05, 0.04)
		if i < 3:
			var q := k._at(-3.5 + (i + 1) * 2.7, -12.5 + 0.7 * sin((i + 1) * 1.9), -0.3)
			k.rope(p + Vector3(0, 2.4, 0), q + Vector3(0, 2.4, 0), 0.12)
			k.net(p + Vector3(0.1, 2.3, 0), q + Vector3(-0.1, 2.3, 0), 1.7)
	# small bones of what did not get away in time
	for i in 5:
		_fish(k._at(rng.randf_range(-20, 20), rng.randf_range(-20, 18), 0.05), rng.randf() * TAU, rng.randf_range(0.7, 1.7))
	k.stones.heap(Vector2(-22, -8), 3.0, 18, 0.7)
	k.stones.heap(Vector2(24, 2), 3.0, 14, 0.8)


func _home() -> void:
	const L := 15.0
	const W := 4.8
	const D := 2.6
	var p := k._at(1.0, 0.0, -0.95)
	var xf: Transform3D = k.boat(p, 96.0, L, W, D, Vector3(0, 0, 5), {"skin": "boards_blue", "n": 14, "strakes": 9, "thwarts": []})
	k.stones.heap(Vector2(0.5, 1.5), 3.6, 34, 1.0, 0.35, 0.1, 0.32)
	k.stones.heap(Vector2(1.5, -1.4), 3.6, 30, 0.95, 0.35, 0.1, 0.32)
	for i in 8:      # shored up on both sides with whatever was a mast once
		var side := -1.0 if i < 4 else 1.0
		var t := (i % 4 - 1.5) * 0.36
		var on := xf * (Kit.Shipwright.hull_at(t, 0.30, side, L, W, D, W * 0.16) + Vector3(side * 0.05, 0, 0))
		var out := (xf.basis.x * side * Vector3(1, 0, 1)).normalized()
		var foot := k._at(on.x + out.x * 1.7, on.z + out.z * 1.7, -0.25)
		k.pole(foot, on, 0.13, 0.11, "timber_old", null, 8, 0.02)
		k.board(foot + Vector3(-0.35, 0.28, 0), foot + Vector3(0.35, 0.28, 0), 0.4, 0.09, Vector3.UP, "boards_grey")
	k.tm.push(xf)
	k.fine.push(k.tm.xf)
	# a deck, and a house built on it out of the smaller boats
	for i in 24:
		var t := lerpf(-0.9, 0.9, i / 23.0)
		var q := Kit.Shipwright.hull_at(t, 0.05, 1.0, L, W, D, W * 0.16)
		k.board(Vector3(-q.x, -0.05, q.z), Vector3(q.x, -0.05, q.z), 0.58, 0.06, Vector3.UP, "boards_grey")
	k.tm.box(Vector3(0, 1.0, -2.3), Vector3(2.9, 2.0, 4.4), "wood_dark", Vector3.ZERO, true)
	for side: Array in [[0.0, 2.2, 1.45], [180.0, 2.2, 1.45], [90.0, 1.45, 2.2], [-90.0, 1.45, 2.2]]:
		k.tm.push_at(Vector3(0, 0, -2.3), side[0])
		k.boarding(-float(side[2]), side[2], 0.0, 2.1, float(side[1]) + 0.05, "boards_red" if float(side[0]) == 0.0 else "boards_grey", [Rect2(-0.45, 0.0, 0.9, 1.85)] if float(side[0]) == 0.0 else [Rect2(-0.4, 0.9, 0.8, 0.6)], 0.0)
		k.tm.pop()
	k.tm.box(Vector3(0, 0.95, -0.02), Vector3(0.9, 1.85, 0.06), "boards_blue", Vector3.ZERO, false)
	for q: Array in [[Vector3(1.49, 1.2, -2.3), 90.0], [Vector3(-1.49, 1.2, -2.3), 90.0]]:
		k.tm.box(q[0], Vector3(0.8, 0.6, 0.04), "window", Vector3(0, q[1], 0), false)
		k.tm.box(q[0], Vector3(0.05, 0.62, 0.09), "timber_old", Vector3(0, q[1], 0), false)
		k.tm.box(q[0], Vector3(0.84, 0.05, 0.09), "timber_old", Vector3(0, q[1], 0), false)
	# its roof is a dinghy, keel up
	Kit.Shipwright.hull(k.tm, rng, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, 2.0, -2.3)), 5.8, 3.5, 1.25, {"skin": "boards_green", "lining": "wood_dark", "beam": "timber_old", "n": 10, "strakes": 6})
	k.tm.tube([Vector3(0.9, 2.2, -3.6), Vector3(0.95, 3.9, -3.6), Vector3(1.0, 4.05, -3.55), Vector3(1.35, 4.15, -3.5)], [0.11, 0.11, 0.11, 0.12], "iron_rust", 7)
	# her mast, her lamp, and the sail set: she means to be ready
	k.pole(Vector3(0, -1.2, 2.4), Vector3(0.1, 11.5, 2.1), 0.17, 0.09, "timber_old", null, 9, 0.01)
	k.pole(Vector3(0.05, 1.6, 2.35), Vector3(0.2, 2.1, -4.9), 0.09, 0.07, "timber_old", null, 7, 0.01)
	k.pole(Vector3(0.0, 9.6, 2.3), Vector3(0.1, 9.9, -1.6), 0.07, 0.05, "timber_old", null, 7, 0.01)
	for i in 5:      # brailed up in bights along the gaff
		var a := Vector3(0.03, 9.5, 2.0 - i * 0.7)
		k.tm.tube([a, a + Vector3(0.12, -0.5, -0.1), a + Vector3(0.05, -0.75, -0.35), a + Vector3(0.10, -0.45, -0.62), a + Vector3(0, 0.05, -0.70)], [0.10, 0.17, 0.19, 0.17, 0.10], "cloth_rust", 7)
	for q: Vector3 in [Vector3(2.3, 0, 1.0), Vector3(-2.3, 0, 1.0), Vector3(0, 0.4, 7.2)]:
		k.rope(Vector3(0.08, 10.6, 2.15), q, 0.05, 0.028)
	TownFurniture.lantern(k.tm, Vector3(0.0, 3.2, 2.95), "lantern", 1.5)
	k.tm.tube([Vector3(0.05, 3.55, 2.3), Vector3(0, 3.6, 2.95), Vector3(0, 3.35, 2.95)], [0.03, 0.03, 0.02], "iron", 5)
	TownFurniture.barrel(k.tm, Vector3(1.4, 0, 0.9))
	Kit.TownWares.rope_coil(k.fine, Vector3(-1.1, 0.02, 1.2), 0.3, 5)
	TownFurniture.stool(k.fine, Vector3(-0.9, 0.0, 3.2))
	_line = k.here(Vector3(0, 9.0, 2.3))
	_lamp_at = k.here(Vector3(0, 3.0, 2.95))
	_deck = k.here(Vector3(0.8, 0.0, 4.4))
	k.fine.pop()
	k.tm.pop()
	k.flags.streamer(xf * Vector3(0.1, 11.4, 2.1), Vector3(0.8, 0, 0.5), 3.4, 0.7, Color(0.50, 0.17, 0.12), true)
	# a gangway made of a mast
	var from := xf * Vector3(2.2, 0.0, 3.6)
	var down := k._at(from.x + 1.4, from.z + 5.6, 0.0)
	k.ladder(down, from + Vector3(0, 0.1, 0), 0.8)
	for i in 6:      # her washing, on the forestay
		var t := 0.3 + i * 0.09
		var q := (xf * Vector3(0.08, 10.6, 2.15)).lerp(xf * Vector3(0, 0.4, 7.2), t + 0.2)
		if i % 2 == 0:
			k.flags.wall(q, xf.basis.z, Vector3(0, 0, 1), 0.7, 0.9, Vector3(0.5, 0, 0.2), [Color(0.66, 0.62, 0.52), Color(0.42, 0.24, 0.18), Color(0.30, 0.36, 0.42)][i / 2], true)


var _line := Vector3.ZERO
var _lamp_at := Vector3.ZERO
var _deck := Vector3.ZERO


## Mast and what is left of the sail on one that lies over.
func _rig(xf: Transform3D, long: float, wide: float, left: float) -> void:
	if left <= 0.0:
		return
	var h := long * 0.95 * left
	var top := xf * Vector3(0, h, long * 0.12)
	k.pole(xf * Vector3(0, -wide * 0.4, long * 0.1), top, 0.13, 0.07, "timber_old", null, 8, 0.02)
	if left > 0.7:
		var a := xf * Vector3(-wide * 0.9, h * 0.82, long * 0.12)
		var b := xf * Vector3(wide * 1.0, h * 0.86, long * 0.12)
		k.pole(a, b, 0.07, 0.05, "timber_old", null, 7)
		k.flags.wall(a.lerp(b, 0.5), (b - a).normalized(), xf.basis.z, wide * 1.5, h * 0.62, Vector3(0.6, 0, 0.35), Color(0.62, 0.42, 0.24), true)
	for sx: float in [-1.0, 1.0]:
		k.rope(top - Vector3(0, 0.2, 0), xf * Vector3(sx * wide * 0.48, 0, -long * 0.05), 0.2, 0.02)


## Made fast as if the tide were coming: a line from the bow to a stone ring.
func _moor(bow: Vector3, to: Vector2) -> void:
	var p := k._at(to.x, to.y)
	k.stones.put("round", p + Vector3(0, 0.15, 0), Vector3(1.3, 0.95, 1.1), Kit.Loose.turned(0, rng.randf() * 360.0, 0), 0.1, 0.4)
	var ring := []
	for i in 11:
		ring.append(p + Vector3(cos(TAU * i / 10.0) * 0.26, 0.86 + sin(TAU * i / 10.0) * 0.26, 0.1))
	k.fine.tube(ring, ring.map(func(_q: Vector3) -> float: return 0.035), "iron_rust", 5)
	k.rope(bow, p + Vector3(0, 1.0, 0.1), 0.35, 0.035)


func _fish(p: Vector3, yaw: float, s: float) -> void:
	k.fine.push(Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, PI * 0.5 - 0.15), p))
	k.fine.tube([Vector3(0, 0, -s), Vector3(0, 0.04 * s, 0), Vector3(0, 0, s * 0.8)], [0.025 * s, 0.04 * s, 0.015 * s], "old_bone", 5)
	for i in 9:
		var z := lerpf(-0.75, 0.6, i / 8.0) * s
		var h := 0.32 * s * sin((i + 1.6) / 10.5 * PI)
		k.fine.tube([Vector3(0, h, z + 0.1 * s), Vector3(0, 0, z), Vector3(0, -h, z + 0.1 * s)], [0.006 * s, 0.018 * s, 0.006 * s], "old_bone", 4)
	k.fine.blob(Vector3(0, 0, -s * 1.12), Vector3(0.07, 0.17, 0.24) * s, "old_bone", 7, 5)
	k.fine.pop()


func dress() -> void:
	lamp(_lamp_at, Color(1.0, 0.72, 0.4), 1.8, 12.0)
	sound("ship_creak", Vector3(0, 3, 0), -8.0, 0.9, 40.0)
	chest(_deck, 3, 40.0)
	use_spot(k._at(4.0, 11.4, 0.8), 2.2, func() -> String: return "Read what is painted on the bow", func() -> void:
		say("Fresh paint: a date, forty years ago. It has been crossed out and written again, one year later, each year, in the same hand."))
