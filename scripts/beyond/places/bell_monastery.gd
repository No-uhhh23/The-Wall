extends "res://scripts/beyond/places/stead.gd"
## The House of Every Bell: when a town falls the monks go and fetch its bell. They hang
## all together in one wall, each still tuned to the place it came from. The monks live
## round it in huts of piled stone and do not speak. They do not need to.

const HALF := 12.0
const ROWS := [[4.3, 6.0, 1.05, [-9.0, -6.0, -3.0, 3.0, 6.0, 9.0]], [8.6, 10.2, 0.95, [-6.4, -3.2, 0.0, 3.2, 6.4]], [12.6, 14.0, 0.82, [-3.0, 0.0, 3.0]], [16.0, 17.1, 0.62, [0.0]]]      # sill, spring, half width, where
const HUTS := [Vector3(-13.5, 3.0, 6.0), Vector3(-9.0, 2.5, 13.5), Vector3(12.8, 3.1, 4.5), Vector3(10.8, 2.3, 13.0), Vector3(-19.5, 2.3, 11.5)]

var _bells: MultiMesh
var _hang: Array = []      # [place, size, phase]
var _rung := -1.0
var _pull := 0
var _which := -1
var _all := -1.0
var _y := 0.0


func tint() -> Dictionary:
	return {"stone_a": Color(0.50, 0.51, 0.47), "stone_b": Color(0.36, 0.39, 0.37), "stone_c": Color(0.62, 0.61, 0.54), "moss_color": Color(0.25, 0.33, 0.13)}


func draw() -> void:
	_y = k._span(Vector3(0, 0, -10), 26, 4).y
	var low := k._span(Vector3(0, 0, -10), 26, 4).x - _y - 0.8
	k.into(Vector3(0, _y, -10))
	var holes := [[HALF, 1.35, -3.0, 2.0, true]]
	for r: Array in ROWS:
		for x: float in r[3]:
			holes.append([HALF + x, r[2], r[0], r[1], true])
			_hang.append([Vector3(x, _y + float(r[1]) + float(r[2]) * 0.62, -10.0), float(r[2]), rng.randf() * TAU])
	var top := func(u: float) -> float:
		var x := absf(u - HALF)
		if x < 1.6:
			return 19.4 - x * 0.75
		if x < 4.6:
			return 16.0 - (x - 1.6) * 0.18
		if x < 8.2:
			return 12.1 - (x - 4.6) * 0.16
		return 7.9 - (x - 8.2) * 0.16
	k.lay(HALF * 2.0, Kit.along(Vector3(-HALF, 0, 0), Vector3(HALF, 0, 0)), 1.5, top, holes, {"key": "stone_moss_cut", "course": 0.62, "longest": 2.2, "foot": low, "plinth": true})
	# ledges at every step, with scrolls to lean the next storey on; little stone jars along them
	for q: Array in [[8.15, 7.75, 11.9], [12.35, 4.35, 8.0], [15.95, 1.55, 4.5]]:
		for sx: float in [-1.0, 1.0]:
			var x0: float = q[1]
			var x1: float = q[2]
			var n := int((x1 - x0) / 1.05)
			for i in n:
				Kit.Stones.block(k.tm, Vector3(sx * (x0 + (i + 0.5) * (x1 - x0) / n), float(q[0]) - 0.05 - i * 0.17, 0), Vector3((x1 - x0) / n * 0.98, 0.3, 1.95), "stone_dark_cut", Vector3(0, 0, -sx * 9.0), 3, 0.05)
			k.tm.lathe(Vector3(sx * (x1 - 0.35), float(q[0]) - 0.45, 0), [Vector2(0.34, 0), Vector2(0.24, 0.22), Vector2(0.36, 0.55), Vector2(0.40, 0.85), Vector2(0.24, 1.15), Vector2(0.10, 1.45), Vector2(0.14, 1.6), Vector2(0, 1.75)], 12, "stone_moss")
	for r: Array in ROWS:
		for x: float in r[3]:
			var h: float = r[2]
			k.tm.box(Vector3(x, float(r[1]) + h * 0.70, 0), Vector3(h * 2.1, 0.20, 0.24), "timber_old", Vector3.ZERO, false)
			Kit.Stones.block(k.tm, Vector3(x, float(r[0]) - 0.08, 0), Vector3(h * 2.0 + 0.7, 0.22, 1.9), "stone_dark_cut", Vector3.ZERO, 3, 0.04)
	k.tm.box(Vector3(0, 20.2, 0), Vector3(0.12, 1.9, 0.12), "iron_rust", Vector3.ZERO, false)
	k.tm.lathe(Vector3(0, 21.0, 0), [Vector2(0, 0), Vector2(0.26, 0.2), Vector2(0.28, 0.35), Vector2(0, 0.62)], 10, "bronze")
	# buttresses at the back, a wooden walk to every row of bells, a ladder between
	for x: float in [-10.6, -4.6, 4.6, 10.6]:
		for s in 4:
			if absf(x) > 6.0 and s > 1:
				continue
			Kit.Stones.block(k.tm, Vector3(x, 1.2 + s * 2.5, -1.7 + s * 0.24), Vector3(1.1, 2.5, 2.3 - s * 0.45), "stone_moss_cut", Vector3.ZERO, 3, 0.06)
	for q: Array in [[4.0, 10.5], [8.3, 7.6], [12.3, 4.0]]:
		k._decking(-float(q[1]), q[1], q[0], -2.4, -0.8, "boards_grey", 0.10)
		k._box_shape(Vector3(0, float(q[0]) - 0.1, -1.6), Vector3(float(q[1]) * 2.0, 0.2, 1.7), "wood")
		for i in 5:
			var x := (i - 2) * float(q[1]) * 0.45
			k.pole(Vector3(x, float(q[0]) - 1.5, -0.8), Vector3(x, float(q[0]) - 0.1, -2.2), 0.08, 0.07, "timber_old", null, 6)
			k.pole(Vector3(x, float(q[0]) - 0.1, -2.35), Vector3(x, float(q[0]) + 1.0, -2.35), 0.05, 0.045, "timber_old", null, 6)
		k.pole(Vector3(-float(q[1]), float(q[0]) + 1.0, -2.35), Vector3(q[1], float(q[0]) + 1.0, -2.35), 0.045, 0.04, "timber_old", null, 6)
	k.ladder(Vector3(9.0, 0.2, -3.2), Vector3(9.0, 4.4, -2.3), 0.6)
	k.ladder(Vector3(-6.0, 4.0, -2.2), Vector3(-6.0, 8.7, -1.9), 0.6)
	k.ladder(Vector3(3.2, 8.3, -2.2), Vector3(3.2, 12.7, -1.9), 0.6)
	# ropes down the front, their ends worn to the shape of hands
	for i in 6:
		var x := [-7.6, -4.6, -2.2, 2.2, 4.6, 7.6][i] as float
		k.rope(Vector3(x, 4.2 + 4.0 * (i % 2), 0.85), Vector3(x + 0.1, 1.0, 1.05), 0.02, 0.022, "rope", false)
		k.fine.lathe(Vector3(x + 0.1, 0.75, 1.05), [Vector2(0.03, 0), Vector2(0.055, 0.1), Vector2(0.05, 0.35), Vector2(0.025, 0.42)], 8, ["cloth_rust", "cloth_slate", "cloth_moss"][i % 3])
	k.out()
	for h: Vector3 in HUTS:
		_hut(Vector3(h.x, 0, h.z), h.y)
	# the court: flags in rings, a dry-stone bench round it, a garden of herbs, one bell not yet hung
	for i in 5:
		var r := 1.2 + i * 1.25
		var n := int(TAU * r / 1.35)
		for j in n:
			if rng.randf() < 0.05 + i * 0.05:
				continue
			var a := TAU * j / n + i * 0.3
			var p := Vector2(cos(a) * r, 4.0 + sin(a) * r)
			k.stones.put("flat", Vector3(p.x, k._g(p.x, p.y) + 0.02, p.y), Vector3(1.28, 0.24, 1.2), k.stones.lie(p.x, p.y, -a), 0.45, 0.5)
	k.stones.wall(range(15).map(func(i: int) -> Vector2: return Vector2(cos(-0.1 - i * 0.075 * PI * 0.62 + PI * 0.47) * 15.5, 4.0 + sin(-0.1 - i * 0.075 * PI * 0.62 + PI * 0.47) * 15.5)), func(_t: float) -> float: return 0.95, k.tm, "stone_moss")
	var c := k._at(4.6, 8.6, 0.0)
	k.into(c, 30.0)
	for x: float in [-1.2, 1.2]:
		k.pole(Vector3(x, -0.3, -0.7), Vector3(x * 0.95, 2.4, 0), 0.11, 0.09, "timber_old", null, 7)
		k.pole(Vector3(x, -0.3, 0.7), Vector3(x * 0.95, 2.4, 0), 0.11, 0.09, "timber_old", null, 7)
	k.pole(Vector3(-1.5, 2.35, 0), Vector3(1.5, 2.35, 0), 0.11, 0.10, "timber_old", null, 8)
	k.chain([Vector3(0, 2.25, 0), Vector3(0, 1.75, 0)], 0.2, 0.11, 0.02)
	_bell(k.tm, Vector3(0, 0.55, 0), 1.25, "copper_old")
	Kit.TownWares.hammer(k.fine, Vector3(1.0, 0.06, 1.1), 60.0)
	Kit.TownWares.bucket(k.fine, Vector3(-1.3, 0.0, 1.1), true)
	k.out()
	for i in 14:
		var p := Vector2(-3.8 - (i % 5) * 0.85, 9.6 + (i / 5) * 0.95)
		k.tm.herb(["bush", "spikes"][i % 2], k._at(p.x, p.y, 0.05), 0.75, i * 1.7, TownMesh.Herbs.petal(rng))
	k.stones.pave(range(16).map(func(i: int) -> Vector2: return Vector2(0.8 * sin(i * 0.4), 11.0 + i * 1.15)), func(_t: float) -> float: return 2.4, func(t: float) -> float: return 0.1 + 0.6 * t)
	for sx: float in [-1.0, 1.0]:      # two prayer posts with strings of tiny bells to the wall
		var p := k._at(sx * 6.5, 14.8, -0.4)
		k.pole(p, p + Vector3(0, 5.2, 0), 0.13, 0.09, "timber_old", null, 8)
		var line := k.rope(p + Vector3(0, 5.0, 0), Vector3(sx * 5.4, _y + 11.6, -9.2), 1.3, 0.016)
		for i in 8:
			var q: Vector3 = line[mini(i + 1, 8)]
			_bell(k.fine, q - Vector3(0, 0.24, 0), 0.16, "bronze")
			k.flags.wall(q + Vector3(0.0, -0.05, 0.22), Vector3.BACK, Vector3(sx, 0, 0), 0.16, 0.5, Vector3(0.0, 0, -0.5), [Kit.Flags.RUST, Kit.Flags.STORM, Kit.Flags.SALT][i % 3], true)


static func _bell(m: TownMesh, foot: Vector3, s: float, mat: String) -> void:
	m.lathe(foot, [Vector2(0.50, 0.0), Vector2(0.52, 0.05), Vector2(0.43, 0.17), Vector2(0.345, 0.42), Vector2(0.305, 0.66), Vector2(0.24, 0.80), Vector2(0.10, 0.88), Vector2(0, 0.89)].map(func(q: Vector2) -> Vector2: return q * s), 18, mat)
	m.lathe(foot, [Vector2(0.49, 0.01), Vector2(0.40, 0.17), Vector2(0.31, 0.42), Vector2(0.26, 0.68), Vector2(0, 0.76)].map(func(q: Vector2) -> Vector2: return q * s), 14, "ancient_dark")
	if s > 0.4:
		for y: Vector2 in [Vector2(0.15, 0.435), Vector2(0.55, 0.325)]:
			m.lathe(foot + Vector3(0, y.x * s, 0), [Vector2(y.y, 0) * s, Vector2(y.y + 0.022, 0.018) * s, Vector2(y.y - 0.008, 0.045) * s], 18, mat)
		m.blob(foot + Vector3(0.05, 0.02, 0) * s, Vector3.ONE * 0.09 * s, "iron_rust", 8, 5)


## A hut like a beehive: ring on ring of flat stones, each a little further in, no mortar.
func _hut(c: Vector3, r: float) -> void:
	var s := k._span(c, r * 2.0, r * 2.0)
	var y := s.y
	var look_ := atan2(-c.x, 4.0 - c.z)      # its door looks at the court
	var tall := r * 1.55
	var prof := []
	for i in 9:
		var t := i / 8.0
		prof.append(Vector2((r - 0.32) * sqrt(maxf(1.0 - pow(t, 2.1), 0.0)), t * tall - (0.9 if i == 0 else 0.0)))
	k.tm.lathe(Vector3(c.x, y, c.z), prof, 16, "ancient_dark")
	var rows := int(tall / 0.27)
	for i in rows:
		var t := i / float(rows)
		var rr := r * sqrt(maxf(1.0 - pow(t, 2.1), 0.02))
		var n := maxi(int(TAU * rr / 0.88), 4)
		for j in n:
			var a := TAU * (j + 0.5 * (i % 2)) / n
			var off := wrapf(a - look_, -PI, PI)
			if absf(off) * rr < 0.62 and t * tall < 1.75:
				continue
			var p := Vector3(c.x + sin(a) * (rr - 0.18), y + t * tall + 0.10 - 0.1, c.z + cos(a) * (rr - 0.18))
			k.stones.put("flat", p, Vector3(TAU * rr / n * 1.08, 0.32, 0.85), Kit.Loose.turned(rng.randfn(4, 2), rad_to_deg(a), rng.randfn(0, 2)), 0.35 + 0.5 * t, 0.5)
	for i in int((y - s.x) / 0.27) + 1:      # down to the low side of the slope
		var n := int(TAU * r / 0.95)
		for j in n:
			var a := TAU * (j + 0.5 * (i % 2)) / n
			k.stones.put("flat", Vector3(c.x + sin(a) * r, y - 0.27 * (i + 1), c.z + cos(a) * r), Vector3(1.0, 0.32, 0.8), Kit.Loose.turned(0, rad_to_deg(a), 0), 0.5, 0.5)
	k.stones.put("round", Vector3(c.x, y + tall + 0.05, c.z), Vector3(0.75, 0.5, 0.7), Kit.Loose.turned(0, 0, 0), 0.4, 0.3)
	k.into(Vector3(c.x, y, c.z), rad_to_deg(look_))
	k.board(Vector3(-0.95, 1.86, r - 0.16), Vector3(0.95, 1.87, r - 0.16), 0.26, 0.55, Vector3(0, 0, 1), "timber_old")
	k.boarding(-0.52, 0.52, 0.0, 1.75, r - 0.42, "boards_grey", [], 0.0)
	k.tm.box(Vector3(0, 1.32, r - 0.36), Vector3(0.24, 0.24, 0.05), "window", Vector3.ZERO, false)
	TownFurniture.lantern(k.tm, Vector3(0.75, 1.72, r + 0.08), "lantern", 0.9)
	if r > 2.6:
		k.lights.append([k.here(Vector3(0.75, 1.3, r + 0.5)), Color(1.0, 0.68, 0.38), 6.0, 1.3])
	Kit.TownWares.boots(k.fine, Vector3(-0.8, 0.02, r + 0.15), 10.0)
	k.out()
	k.tm.add_shape(TownMesh.cyl_shape(r * 0.92, tall * 1.3), Transform3D(Basis(), Vector3(c.x, y + tall * 0.35, c.z)), "stone")


func dress() -> void:
	var t := TownMesh.new()
	_bell(t, Vector3(0, -0.95, 0), 1.0, "copper_old")
	t.tube([Vector3(0, -0.1, 0), Vector3(0, 0.05, 0)], [0.10, 0.12], "iron_rust", 7)
	var holder := Node3D.new()
	add_child(holder)
	var mi := t.commit(holder, "One", false)
	var mesh := mi.mesh
	holder.queue_free()
	_bells = many(mesh, null, _hang.map(func(h: Array) -> Transform3D: return _swung(h, 0.0)), 900.0)
	use_spot(Vector3(2.3, _y + 1.0, -8.7), 2.4, func() -> String: return "" if _rung >= 0.0 and _rung < 2.0 or _all >= 0.0 else "Pull a rope", func() -> void:
		_rung = 0.0
		_which = [2, 9, 5, 12, 14][_pull % 5]
		var size: float = _hang[_which][1]
		hear("ship_bell", _hang[_which][0], 1.0, 1.25 - size * 0.55, 220.0)
		_pull += 1
		if _pull == 1:
			say("A harbour bell, low and wet. You smell tar, and somebody is calling a boat in.", 5.0)
		elif _pull == 2:
			say("A school bell. Running feet, all round you, and then none.", 5.0)
		elif _pull == 3:
			_all = 0.0)


func _swung(h: Array, a: float) -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, a).scaled(Vector3.ONE * float(h[1]) * 1.45), h[0])


func tick(delta: float, _d: float) -> void:
	if _bells == null:
		return
	if _rung >= 0.0 and _rung < 7.0 and _all < 0.0:
		_rung += delta
		_bells.set_instance_transform(_which, _swung(_hang[_which], 0.5 * exp(-_rung * 0.55) * sin(_rung * 4.6)))
	if _all >= 0.0 and _all < 16.0:
		var was := _all
		_all += delta
		for i in _hang.size():
			var s := 0.35 + i * 0.42
			if was < s and _all >= s:
				hear("ship_bell", _hang[i][0], -1.0, 1.25 - float(_hang[i][1]) * 0.55 + 0.04 * (i % 3), 260.0)
			if _all > s:
				_bells.set_instance_transform(i, _swung(_hang[i], 0.5 * exp(-(_all - s) * 0.30) * sin((_all - s) * (3.6 + 0.12 * i))))
		if was < 9.0 and _all >= 9.0:
			chest(k._at(-2.6, 8.2, 0.0), 3, 200.0)
			say("The others join in, one after another, up the whole wall, until you are standing in fifteen market days at once. In the doors of the huts stand men in grey, with their eyes shut, smiling.", 9.0)
