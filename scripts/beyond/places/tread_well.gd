extends "res://scripts/beyond/places/stead.gd"
## The Walker's Well: a well so deep that it takes a wheel as tall as a house and
## somebody walking in it to bring the bucket up. Walk it and it turns.

const R := 4.3
const HUB := Vector3(0, 6.1, 3.0)
const WIDE := 1.7

var _wheel: Node3D
var _bucket: Node3D
var _rope: MeshInstance3D
var _turn := 0.0
var _speed := 0.0
var _drawn := 0.0        # 0 the bucket is down, 1 it is up
var _walking := false
var _paid := false
var _dry := Vector2(2.9, -7.6)      # the side where no sand is banked


func tint() -> Dictionary:
	return {"stone_a": Color(0.68, 0.53, 0.40), "stone_b": Color(0.55, 0.40, 0.31), "stone_c": Color(0.74, 0.62, 0.48), "moss_color": Color(0.70, 0.60, 0.45)}


func draw() -> void:
	# the well: a curb of great stones, worn into grooves by ropes, on three steps
	var deep := -0.8      # it stands on the brow of a dune: the lowest step is built down to the sand all round
	for i in 24:
		deep = minf(deep, k._g(sin(TAU * i / 24.0) * 4.9, cos(TAU * i / 24.0) * 4.9 - 3.4) - 0.6)
	for i in 3:
		var r := 4.7 - i * 0.75
		k.lay(TAU * r, Kit.round_about(Vector3(0, 0, -3.4), r), 1.2, 0.34 + i * 0.30, [], {"course": 0.42, "bend": r, "foot": deep if i == 0 else -0.8, "plinth": false})
	k.lay(TAU * 2.3, Kit.round_about(Vector3(0, 0, -3.4), 2.3), 0.62, 1.95, [], {"course": 0.44, "bend": 2.3, "foot": 0.4, "plinth": false})
	k.tm.lathe(Vector3(0, 0, -3.4), [Vector2(2.05, 1.85), Vector2(1.98, 0.9), Vector2(0, 0.9)], 20, "ancient_dark")
	k.tm.lathe(Vector3(0, 0, -3.4), [Vector2(1.99, 1.02), Vector2(0, 1.02)], 20, "glass_dark")
	for i in 7:
		var a := lerpf(-2.6, -0.5, i / 6.0)
		k.fine.tube([Vector3(cos(a) * 2.62, 1.96, -3.4 + sin(a) * 2.62), Vector3(cos(a) * 1.95, 1.98, -3.4 + sin(a) * 1.95)], [0.05, 0.06], "ancient_dark", 5)
	# sand banked against the steps where the dune falls away, so only the top courses stand clear
	var away := Vector2.ZERO
	for i in 24:
		var q := Vector2(sin(TAU * i / 24.0), cos(TAU * i / 24.0))
		away -= q * k._g(q.x * 5.5, q.y * 5.5 - 3.4)
	away = away.normalized()
	_dry = Vector2(-away.x * 6.8, -away.y * 6.8 - 3.4)
	var under := -0.12 - k._g(away.x * 5.2, away.y * 5.2 - 3.4)
	if under > 0.3:
		k.drift(Vector3(away.x * 5.0, 0, away.y * 5.0 - 3.4), 18.0, 15.0, rad_to_deg(atan2(away.x, away.y)), func(u: float, v: float) -> float:
			return under * 0.55 * pow(maxf(0.0, 1.0 - u * u), 2.0) * pow(maxf(0.0, 1.0 - v * v), 2.0) * (1.0 + 0.15 * sin(u * 6.0 + v * 3.0)), "dune_drift", 36)
	# two frames of whole trunks carry the wheel; the head beam goes out over the well
	for sx: float in [-1.0, 1.0]:
		var x := sx * (WIDE * 0.5 + 0.75)
		for sz: float in [-1.0, 1.0]:
			var f := k._at(x + sx * 0.5, HUB.z + sz * 3.4, -0.6)
			k.pole(f, Vector3(x, HUB.y + 0.55, HUB.z + sz * 0.25), 0.27, 0.21, "timber_old", null, 9, 0.02)
			k.pole_shape(f, Vector3(x, HUB.y + 0.55, HUB.z), 0.3)
			k.stones.put("round", k._at(x + sx * 0.5, HUB.z + sz * 3.9, 0.1), Vector3(1.0, 0.8, 0.9), Kit.Loose.turned(0, 40 * sz, 0), 0.1, 0.4)
		k.pole(k._at(x + sx * 0.35, HUB.z - 2.5, 1.7) , k._at(x + sx * 0.35, HUB.z + 2.5, 1.75), 0.14, 0.13, "timber_old", null, 8, 0.02)
		k.lashing(Vector3(x, HUB.y + 0.2, HUB.z), Vector3.UP, 0.34)
		# the jib
		k.pole(Vector3(x, HUB.y + 0.9, HUB.z + 0.9), Vector3(sx * 0.75, HUB.y + 3.4, -4.1), 0.22, 0.16, "timber_old", null, 9, 0.02)
		k.pole(k._at(sx * 3.4, -3.0, 0.2), Vector3(sx * 1.05, HUB.y + 1.9, -1.2), 0.17, 0.14, "timber_old", null, 8, 0.02)
	k.pole(Vector3(-1.5, HUB.y + 3.35, -3.5), Vector3(1.5, HUB.y + 3.4, -3.45), 0.15, 0.14, "timber_old", null, 8, 0.01)
	k.tm.tube([Vector3(-0.17, HUB.y + 3.15, -3.5), Vector3(-0.08, HUB.y + 3.15, -3.5), Vector3(0.08, HUB.y + 3.15, -3.5), Vector3(0.17, HUB.y + 3.15, -3.5)], [0.55, 0.42, 0.42, 0.55], "timber_old", 14)
	k.rope(Vector3(0, HUB.y + 0.5, HUB.z - 0.3), Vector3(0, HUB.y + 3.55, -3.35), 0.05, 0.055, "rope", false)
	# troughs, and all who have drunk here: jars, a saddle, tracks worn in the stone
	for q: Array in [[Vector3(-6.4, 0, -2.0), 78.0], [Vector3(6.8, 0, -4.6), 110.0]]:
		var p := k._at(q[0].x, q[0].z)
		k.into(p, q[1])
		Kit.Stones.block(k.tm, Vector3(0, 0.28, 0), Vector3(3.0, 0.75, 1.1), "stone_big_cut", Vector3.ZERO, 4)
		k.tm.box(Vector3(0, 0.655, 0), Vector3(2.5, 0.03, 0.66), "glass_dark", Vector3.ZERO, false)
		for e: Array in [[Vector3(0, 0.70, 0.43), Vector3(2.9, 0.12, 0.2)], [Vector3(0, 0.70, -0.43), Vector3(2.9, 0.12, 0.2)], [Vector3(1.36, 0.70, 0), Vector3(0.24, 0.12, 1.0)], [Vector3(-1.36, 0.70, 0), Vector3(0.24, 0.12, 1.0)]]:
			Kit.Stones.block(k.tm, e[0], e[1], "stone_big_cut", Vector3.ZERO, 3)
		k._box_shape(Vector3(0, 0.35, 0), Vector3(3.0, 0.8, 1.1), "stone")
		k.out()
	for i in 9:
		var a := 2.2 + i * 0.24
		Kit.TownWares.jar(k.fine, k._at(cos(a) * 7.4, sin(a) * 6.0 - 2.0, 0.0), "clay", rng.randf_range(1.2, 2.2), i % 3 == 0)
	Kit.TownWares.saddle(k.fine, k._at(-6.9, 1.6, 0.0), 30.0)
	# shade: a cloth on poles for whoever waits their turn
	var c := Vector3(8.2, 0, 4.0)
	var top := []
	for q: Vector2 in [Vector2(-2.4, -1.9), Vector2(2.4, -1.9), Vector2(2.4, 1.9), Vector2(-2.4, 1.9)]:
		var f := k._at(c.x + q.x, c.z + q.y, -0.4)
		k.pole(f, f + Vector3(q.x * 0.05, 3.2 if q.y < 0 else 2.7, 0), 0.075, 0.06)
		top.append(f + Vector3(q.x * 0.05, 3.1 if q.y < 0 else 2.6, 0))
		k.rope(top[-1], k._at(c.x + q.x * 1.7, c.z + q.y * 1.8), 0.05, 0.018)
	for i in 6:
		for j in 6:
			var q := []
			for e: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
				var u := e.x / 6.0
				var v := e.y / 6.0
				q.append((top[0] as Vector3).lerp(top[1], u).lerp((top[3] as Vector3).lerp(top[2], u), v) - Vector3(0, 0.55 * sin(u * PI) * sin(v * PI), 0))
			var uv := [Vector2(i, j) * 0.8, Vector2(i + 1, j) * 0.8, Vector2(i + 1, j + 1) * 0.8, Vector2(i, j + 1) * 0.8]
			k.tm.quad(q[0], q[1], q[2], q[3], "cloth_stripe", uv, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
			k.tm.quad(q[0], q[1], q[2], q[3], "cloth_stripe", uv, [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	TownFurniture.rug(k.fine, k._at(c.x, c.z, 0.04), Vector2(3.4, 2.4), "rug_red", 4.0)
	k.stones.heap(Vector2(-8, 6), 2.6, 14, 0.8, 0.25, 0.1)
	k.stones.pave([Vector2(0, -20), Vector2(0.3, -18.8), Vector2(0.4, -17.6), Vector2(0.2, -16.4), Vector2(0, -15.2), Vector2(-0.2, -14), Vector2(-0.2, -12.8), Vector2(0, -11.6), Vector2(0.1, -10.4), Vector2(0, -9.2)], func(_t: float) -> float: return 3.0, func(t: float) -> float: return 0.55 - 0.45 * t)


func _draw_wheel() -> void:
	k.tm.tube([Vector3(-1.9, 0, 0), Vector3(1.9, 0, 0)], [0.30, 0.30], "timber_old", 12)
	k.tm.tube([Vector3(-0.35, 0, 0), Vector3(0.35, 0, 0)], [0.52, 0.52], "rope", 14)
	for sx: float in [-1.0, 1.0]:
		var x := sx * WIDE * 0.5
		var rim := []
		for i in 33:
			rim.append(Vector3(x, sin(TAU * i / 32.0) * R, cos(TAU * i / 32.0) * R))
		k.tm.tube(rim, rim.map(func(_q: Vector3) -> float: return 0.14), "timber_old", 7)
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			var d := Vector3(0, sin(a), cos(a))
			k.pole(Vector3(x * 0.85, 0, 0) + d * 0.25, Vector3(x, 0, 0) + d * R, 0.10, 0.08, "pole_grey", null, 7, 0.01)
	for i in 40:      # the floor one walks on, a cleat to every step
		var a := TAU * i / 40.0
		var d := Vector3(0, sin(a), cos(a))
		var t := Vector3(0, cos(a), -sin(a))
		k.board(Vector3(-WIDE * 0.55, 0, 0) + d * R, Vector3(WIDE * 0.55, 0, 0) + d * R, TAU * R / 40.0 * 0.96, 0.06, -d, "boards_grey" if i % 7 else "boards_barn")
		if i % 2 == 0:
			k.tm.box(d * (R - 0.07) , Vector3(WIDE, 0.07, 0.09), "timber_old", Vector3(rad_to_deg(-a), 0, 0), false)


func dress() -> void:
	_wheel = piece("Wheel", HUB, _draw_wheel)
	_bucket = piece("Bucket", Vector3(0, 1.0, -3.55), func() -> void:
		k.tm.lathe(Vector3(0, -1.05, 0), [Vector2(0, 0), Vector2(0.40, 0.02), Vector2(0.52, 0.8), Vector2(0.47, 0.8), Vector2(0.44, 0.62), Vector2(0, 0.62)], 12, "boards_grey")
		k.tm.lathe(Vector3(0, -1.05, 0), [Vector2(0.445, 0.66), Vector2(0, 0.66)], 12, "glass_dark")
		for y: float in [0.16, 0.62]:
			k.tm.lathe(Vector3(0, -1.05 + y, 0), [Vector2(0.42 + y * 0.14, 0), Vector2(0.445 + y * 0.14, 0.01), Vector2(0.45 + y * 0.14, 0.06), Vector2(0.42 + y * 0.14, 0.07)], 12, "iron_rust")
		var bow := []
		for i in 9:
			var a := PI * i / 8.0
			bow.append(Vector3(cos(a) * 0.5, -0.3 + sin(a) * 0.5, 0))
		k.tm.tube(bow, bow.map(func(_q: Vector3) -> float: return 0.025), "iron_rust", 5))
	_rope = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.055
	cyl.bottom_radius = 0.055
	cyl.height = 1.0
	cyl.radial_segments = 6
	_rope.mesh = cyl
	_rope.material_override = TownMats.get_mat("rope")
	add_child(_rope)
	_hang()
	use_spot(Vector3(0, 0.6, HUB.z - R - 0.4), 2.6, func() -> String: return "" if _walking or _drawn > 0.98 else "Walk the wheel", func() -> void:
		_walking = true
		hear("hull_creak", HUB, 0.0, 0.8, 60.0))


func _hang() -> void:
	var y := lerpf(1.2, 4.4, _drawn)
	_bucket.position.y = y
	var top := HUB.y + 3.0
	_rope.position = Vector3(0, (y + 0.2 + top) * 0.5, -3.55)
	_rope.scale = Vector3(1, top - y - 0.2, 1)


func tick(delta: float, _d: float) -> void:
	var want := 0.55 if _walking else 0.0
	_speed = move_toward(_speed, want, delta * 0.35)
	if _speed == 0.0 and not _walking:
		return
	_turn += _speed * delta
	_wheel.rotation.x = _turn
	_drawn = clampf(_drawn + _speed * delta * 0.22, 0.0, 1.0)
	_hang()
	if _walking and _drawn >= 1.0:
		_walking = false
		if not _paid:
			_paid = true
			chest(k._at(_dry.x, _dry.y, 0.0), 3, 160.0)
			say("The bucket comes up heavy. The water in it is a little warm, and there is a strongbox under it with the rope's own knot on.")


func rest() -> void:
	_walking = false
	_speed = 0.0
