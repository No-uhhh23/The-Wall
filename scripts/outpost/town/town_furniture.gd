@tool
class_name TownFurniture
extends RefCounted
## Furniture and small props, drawn into a TownMesh in its current frame.
## Positions are the point on the floor under the object's centre; yaw turns
## it about Y. Big pieces (tables, beds, counters) collide; clutter does not.

##
## Every piece is joined from hewn boards and turned legs (joinery.gd) in a few
## patterns; where it stands decides which pattern and which tree it came from.

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Pieces := preload("res://scripts/outpost/town/room_pieces.gd")
const RoomArt := preload("res://scripts/outpost/town/room_art.gd")
## Stands a slab (Joinery.slab) up on its edge: outline x runs along +Z, y up.
const ON_EDGE := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))


static func _at(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	tm.push_at(pos, yaw)


## A throwaway RNG for little decorations, seeded from where they stand, so the
## shared building RNG is drawn exactly as many times as before.
static func _r(p: Vector3) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(int(p.x * 100.0), int(p.y * 100.0), int(p.z * 100.0)))
	return r


static func table(tm: TownMesh, pos: Vector3, yaw: float = 0.0, size: Vector2 = Vector2(1.8, 0.9), round_top: bool = false, rng: RandomNumberGenerator = null) -> void:
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	var covered := not round_top and n % 5 < 2 and size.y >= 0.7
	if round_top:
		J.stamp(tm, "table_round/%.2f/%d" % [size.x, n % 3], Transform3D(Basis(Vector3.UP, (n % 7) * 0.9), Vector3.ZERO), n, _draw_round_table.bind(size.x * 0.5, n % 3))
		tm.add_shape(TownMesh.cyl_shape(size.x / 2, 0.8), Transform3D(Basis(), Vector3(0, 0.4, 0)), "wood")
	else:
		J.stamp(tm, "table/%.2f/%.2f/%d" % [size.x, size.y, n % 3], Transform3D(Basis(Vector3.UP, PI * (n % 2)), Vector3.ZERO), n, _draw_table.bind(size, n % 3))
		if covered:
			var stuff: String = RoomArt.STUFFS[n % RoomArt.STUFFS.size()]
			J.stamp(tm, "runner/%.2f/%s" % [size.x, stuff], Transform3D(Basis(), Vector3(0, 0, 0.03 * sin(n))), n, Pieces.runner.bind(size.x * 0.5, 0.8, 0.34, stuff, [1, 4, 5][n % 3]))
		tm.add_shape(TownMesh.box_shape(Vector3(size.x, 0.8, size.y)), Transform3D(Basis(), Vector3(0, 0.4, 0)), "wood")
	# a few things on top
	if rng:
		for i in rng.randi_range(1, 3):
			var p := Vector3(rng.randf_range(-size.x * 0.35, size.x * 0.35), 0.8, rng.randf_range(-size.y * 0.3, size.y * 0.3))
			# (same rng draws as before, so nothing else in the building moves)
			var pick := absi(hash(Vector2i(int(p.x * 100.0), int(p.z * 100.0)) + Vector2i(int(pos.x * 10.0), int(pos.z * 10.0))))
			if covered and absf(p.z - 0.03 * sin(n)) < 0.17:
				p.y += Pieces.RUNNER_LIFT
			match rng.randi() % 4:
				0: TownWares.tankard(tm, p, float(pick % 360), ["wood", "brass", "clay"][pick % 3])
				1:
					var food: String = ["bread", "cheese", "meat", "apples"][pick % 4]
					var frng := RandomNumberGenerator.new()
					frng.seed = pick
					TownWares.plate(tm, p, food, frng)
				2: TownWares.candle(tm, p, 0.16)
				3: TownWares.book(tm, p, _book_yaw(rng), ["book_red", "book_green", "leather"][pick % 3], Vector3(0.22, 0.05, 0.3))
	tm.pop()


## Long boards on battens. style 0: hewn legs and a stretcher, 1: two trestles
## pegged to a beam, 2: turned legs under an apron. The top is at 0.8 m.
static func _draw_table(t: TownMesh, size: Vector2, style: int) -> void:
	var r := J.dice(int(size.x * 100.0) + style * 7)
	var hx := size.x * 0.5
	var hz := size.y * 0.5
	var boards := maxi(3, roundi(size.y / 0.24))
	var bw := size.y / boards
	for k in boards:
		var z := -hz + (k + 0.5) * bw
		var y := 0.774 + r.randf_range(-0.0025, 0.002)
		J.beam(t, Vector3(-hx + r.randf_range(-0.02, 0.012), y, z), Vector3(hx + r.randf_range(-0.012, 0.02), y, z), bw - 0.005, 0.052, "wood", 20 + k + style * 9, {"arris": 0.008, "parts": 3})
	for sx: float in [-1.0, 1.0]:
		J.beam(t, Vector3(sx * (hx - 0.22), 0.722, -hz + 0.05), Vector3(sx * (hx - 0.22), 0.722, hz - 0.05), 0.09, 0.052, "wood_dark", 40 + int(sx))
	match style:
		0:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					J.beam(t, Vector3(sx * (hx - 0.08), 0.0, sz * (hz - 0.06)), Vector3(sx * (hx - 0.14), 0.75, sz * (hz - 0.11)), 0.07, 0.07, "wood_dark", 50 + int(sx + sz * 3.0), {"taper": 1.35, "up": Vector3.BACK, "parts": 2})
				J.beam(t, Vector3(sx * (hx - 0.1), 0.2, -hz + 0.08), Vector3(sx * (hx - 0.1), 0.2, hz - 0.08), 0.035, 0.06, "wood_dark", 60)
			J.beam(t, Vector3(-hx + 0.1, 0.2, 0), Vector3(hx - 0.1, 0.2, 0), 0.04, 0.06, "wood_dark", 61)
		1:
			for sx: float in [-1.0, 1.0]:
				var x := sx * (hx - 0.26)
				J.beam(t, Vector3(x, 0.05, -hz + 0.04), Vector3(x, 0.05, hz - 0.04), 0.1, 0.1, "wood_dark", 63 + int(sx), {"arris": 0.02, "bow": Vector3(0, 0.02, 0)})
				J.beam(t, Vector3(x, 0.08, 0), Vector3(x, 0.7, 0), 0.06, 0.2, "wood_dark", 65 + int(sx), {"up": Vector3.BACK, "taper": 0.85})
				for sz: float in [-1.0, 1.0]:
					J.beam(t, Vector3(x, 0.38, sz * 0.05), Vector3(x, 0.69, sz * (hz - 0.14)), 0.05, 0.05, "wood_dark", 67 + int(sz))
				t.cyl(Vector3(x + sx * 0.055, 0.2, 0), 0.014, 0.15, "wood", 6)
			J.beam(t, Vector3(-hx + 0.15, 0.3, 0), Vector3(hx - 0.15, 0.3, 0), 0.035, 0.09, "wood", 70)
		2:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var foot := Vector3(sx * (hx - 0.13), 0, sz * (hz - 0.12))
					J.turned(t, foot, [Vector2(0.0, 0), Vector2(0.03, 0), Vector2(0.042, 0.03), Vector2(0.036, 0.07), Vector2(0.024, 0.09), Vector2(0.03, 0.14), Vector2(0.045, 0.3), Vector2(0.036, 0.42), Vector2(0.027, 0.47),
						Vector2(0.044, 0.5), Vector2(0.044, 0.53), Vector2(0.03, 0.55)], 9, "wood_dark", sx * 3.0 + sz)
					J.plank(t, foot + Vector3(0, 0.64, 0), Vector3(0.085, 0.19, 0.085), "wood_dark", 72)
				J.plank(t, Vector3(sx * (hx - 0.13), 0.68, 0), Vector3(0.03, 0.1, size.y - 0.32), "wood_dark", 75)
				J.plank(t, Vector3(0, 0.68, sx * (hz - 0.12)), Vector3(size.x - 0.34, 0.1, 0.03), "wood_dark", 76)


## Boards sawn round. style 0: a turned post on four feet, 1: three splayed
## legs, 2: an old cask standing on end.
static func _draw_round_table(t: TownMesh, radius: float, style: int) -> void:
	var r := J.dice(int(radius * 100.0) + style)
	var boards := maxi(4, roundi(radius * 2.0 / 0.2))
	for k in boards:
		var z0 := -radius + 2.0 * radius * k / boards
		var z1 := z0 + 2.0 * radius / boards - 0.004
		J.slab(t, J.disc_board(radius, z0, z1), 0.752, 0.8 + r.randf_range(-0.003, 0.0), "wood", 80 + k * 3 + style, 0.007)
	for sx: float in [-0.5, 0.5]:
		var l := sqrt(1.0 - sx * sx) * radius - 0.05
		J.plank(t, Vector3(sx * radius, 0.73, 0), Vector3(0.08, 0.045, l * 2.0), "wood_dark", 90)
	match style:
		0:
			J.turned(t, Vector3.ZERO, [Vector2(0.0, 0.1), Vector2(0.075, 0.1), Vector2(0.085, 0.16), Vector2(0.06, 0.2), Vector2(0.045, 0.24), Vector2(0.07, 0.36), Vector2(0.075, 0.44), Vector2(0.045, 0.58), Vector2(0.06, 0.62), Vector2(0.12, 0.71)], 12, "wood_dark")
			for k in 4:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 4.0 + 0.4)
				J.sweep(t, PackedVector3Array([d * 0.04 + Vector3(0, 0.2, 0), d * 0.17 + Vector3(0, 0.17, 0), d * 0.29 + Vector3(0, 0.09, 0), d * 0.38 + Vector3(0, 0.03, 0), d * 0.45 + Vector3(0, 0.025, 0)]), 0.06, 0.055, "wood_dark", 92 + k)
		1:
			for k in 3:
				var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 3.0)
				J.beam(t, d * radius * 0.85, d * radius * 0.35 + Vector3(0, 0.74, 0), 0.06, 0.06, "wood_dark", 95 + k, {"taper": 1.3})
				var e := Vector3.RIGHT.rotated(Vector3.UP, TAU * (k + 1) / 3.0)
				J.beam(t, d * radius * 0.7 + Vector3(0, 0.24, 0), e * radius * 0.7 + Vector3(0, 0.24, 0), 0.03, 0.04, "wood_dark", 98 + k)
		2:
			t.push(Transform3D(Basis.from_scale(Vector3(0.86, 0.73, 0.86)), Vector3.ZERO))
			_draw_barrel(t)
			t.pop()


static func _book_yaw(rng: RandomNumberGenerator) -> float:
	rng.randf()   # the old colour pick
	return rng.randf_range(0, 90)


static func stool(tm: TownMesh, pos: Vector3) -> void:
	var n := J.seed_at(tm, pos)
	J.stamp(tm, "stool/%d" % (n % 3), Transform3D(Basis(Vector3.UP, (n % 40) * 0.157), pos), n, _draw_stool.bind(n % 3))


static func _draw_stool(t: TownMesh, style: int) -> void:
	var legs := 3 if style != 2 else 4
	J.slab(t, J.disc(0.195, 16, 0.006, style) if style != 2 else PackedVector2Array([Vector2(-0.2, -0.13), Vector2(-0.16, -0.16), Vector2(0.17, -0.155), Vector2(0.21, -0.12), Vector2(0.2, 0.13), Vector2(0.16, 0.16), Vector2(-0.17, 0.155), Vector2(-0.205, 0.12)]),
		0.425, 0.48, "wood", 5 + style, 0.014)
	for k in legs:
		var a := TAU * (k + 0.5) / legs
		var d := Vector3(cos(a), 0, sin(a) * (1.0 if style != 2 else 0.75))
		if style == 1:
			t.tube([d * 0.2, d * 0.175 + Vector3(0, 0.16, 0), d * 0.15 + Vector3(0, 0.3, 0), d * 0.125 + Vector3(0, 0.44, 0)], [0.017, 0.025, 0.021, 0.015], "wood_dark", 7)
		else:
			J.beam(t, d * 0.205, d * 0.12 + Vector3(0, 0.44, 0), 0.038, 0.038, "wood_dark", 9 + k, {"parts": 2, "taper": 1.15, "arris": 0.008})
		if style != 0:
			var b := TAU * (k + 1.5) / legs
			var e := Vector3(cos(b), 0, sin(b) * (1.0 if style != 2 else 0.75))
			t.tube([d * 0.178 + Vector3(0, 0.15, 0), e * 0.178 + Vector3(0, 0.15, 0)], [0.011, 0.011], "wood_dark", 5)


static func chair(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	J.stamp(tm, "chair/%d" % (n % 3), Transform3D.IDENTITY, n, _draw_chair.bind(n % 3))
	tm.pop()


## style 0: a ladder back and a rush seat, 1: spindles under a bent comb,
## 2: one broad board with a hole to lift it by.
static func _draw_chair(t: TownMesh, style: int) -> void:
	for sx: float in [-1.0, 1.0]:
		# back posts: straight to the seat, leaning from there
		var post := PackedVector3Array([Vector3(sx * 0.195, 0, -0.22), Vector3(sx * 0.195, 0.24, -0.2), Vector3(sx * 0.198, 0.46, -0.195), Vector3(sx * 0.202, 0.72, -0.225), Vector3(sx * 0.206, 1.04, -0.29)])
		if style == 1:
			post = post.slice(0, 3)
		J.sweep(t, post, 0.042, 0.042, "wood_dark", 11 + int(sx), {"arris": 0.011})
		if style == 0:
			J.turned(t, post[-1] - Vector3(0, 0.01, 0), [Vector2(0.018, 0), Vector2(0.012, 0.015), Vector2(0.024, 0.035), Vector2(0.018, 0.055), Vector2(0, 0.063)], 8, "wood_dark")
		J.beam(t, Vector3(sx * 0.215, 0, 0.2), Vector3(sx * 0.2, 0.45, 0.185), 0.042, 0.042, "wood_dark", 14 + int(sx), {"arris": 0.011, "parts": 2})
		for y: float in [0.14, 0.27]:
			t.tube([Vector3(sx * 0.2, y, -0.2), Vector3(sx * 0.208, y + 0.01, 0.19)], [0.012, 0.012], "wood_dark", 5)
	t.tube([Vector3(-0.21, 0.2, 0.195), Vector3(0.21, 0.2, 0.195)], [0.013, 0.013], "wood_dark", 5)
	if style == 0:
		for sz: float in [-0.19, 0.185]:
			t.tube([Vector3(-0.2, 0.445, sz), Vector3(0.2, 0.445, sz)], [0.017, 0.017], "wood_dark", 6)
		J.cushion(t, Vector3(0, 0.455, 0), Vector3(0.41, 0.05, 0.39), "wicker", 3, 0.25, 12, 6)
		for k in 3:
			var y := 0.6 + k * 0.155
			var z := -0.215 - (y - 0.6) * 0.17
			J.beam(t, Vector3(-0.2, y, z), Vector3(0.2, y, z), 0.016, 0.075 + 0.012 * k, "wood", 20 + k, {"bow": Vector3(0, 0.012, -0.035), "arris": 0.005})
		return
	J.slab(t, PackedVector2Array([Vector2(-0.19, -0.225), Vector2(0.19, -0.225), Vector2(0.225, -0.1), Vector2(0.24, 0.12), Vector2(0.21, 0.21), Vector2(0.1, 0.235), Vector2(-0.1, 0.235), Vector2(-0.21, 0.21), Vector2(-0.24, 0.12), Vector2(-0.225, -0.1)]),
		0.44, 0.482, "wood", 4 + style, 0.013)
	if style == 1:
		for k in 7:
			var x := (k - 3) * 0.062
			var back := -0.2 - 0.02 * cos(x * 6.0)
			t.tube([Vector3(x, 0.47, back), Vector3(x * 1.05, 0.74, back - 0.035), Vector3(x * 1.13, 1.0, back - 0.095)], [0.011, 0.014, 0.009], "wood_dark", 5)
		J.beam(t, Vector3(-0.26, 1.01, -0.275), Vector3(0.26, 1.01, -0.275), 0.026, 0.085, "wood", 31, {"bow": Vector3(0, 0.03, -0.035), "arris": 0.008})
	else:
		J.beam(t, Vector3(-0.19, 0.6, -0.21), Vector3(0.19, 0.6, -0.21), 0.022, 0.05, "wood_dark", 33)
		J.beam(t, Vector3(-0.235, 1.0, -0.285), Vector3(0.235, 1.0, -0.285), 0.03, 0.09, "wood", 34, {"bow": Vector3(0, 0.03, -0.01), "arris": 0.009})
		for k in 3:
			J.beam(t, Vector3((k - 1) * 0.118, 0.61, -0.213), Vector3((k - 1) * 0.118, 0.98, -0.28), 0.018, 0.1, "wood", 35 + k, {"arris": 0.004, "up": Vector3.RIGHT})


static func bed(tm: TownMesh, pos: Vector3, yaw: float, blanket: String = "rug_red", wide: bool = false) -> void:
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	J.stamp(tm, "bed/%s/%d" % [wide, n % 5], Transform3D.IDENTITY, n, _draw_bed.bind(1.5 if wide else 1.0, blanket, n % 5))
	tm.add_shape(TownMesh.box_shape(Vector3(1.5 if wide else 1.0, 0.4, 2.1)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "wood")
	tm.pop()


## Head at -Z. style: how the head board is made (0 boards under a bowed rail,
## 1 turned posts and spindles, 2 a tall panelled one, 3 and 4 one painted board).
static func _draw_bed(t: TownMesh, w: float, blanket: String, style: int) -> void:
	var hw := w * 0.5
	var head: float = [1.12, 1.12, 1.32, 0.98, 1.05][style]
	for end: float in [-1.0, 1.0]:
		var tall := head if end < 0.0 else 0.66
		var z := end * 1.03
		for sx: float in [-1.0, 1.0]:
			var x := sx * (hw + 0.01)
			if style == 1:
				J.turned(t, Vector3(x, 0, z), [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.036, 0.42), Vector2(0.026, 0.46), Vector2(0.042, 0.5), Vector2(0.026, 0.54), Vector2(0.034, lerpf(0.54, tall, 0.5)), Vector2(0.024, tall - 0.05),
					Vector2(0.04, tall - 0.02), Vector2(0.018, tall), Vector2(0.036, tall + 0.04), Vector2(0.026, tall + 0.07), Vector2(0, tall + 0.08)], 10, "wood_dark", x)
			else:
				J.beam(t, Vector3(x, 0, z), Vector3(x, tall, z), 0.08, 0.08, "wood_dark", 3 + int(sx * 2.0 + end), {"up": Vector3.BACK, "arris": 0.014})
				J.turned(t, Vector3(x, tall - 0.005, z), [Vector2(0.034, 0), Vector2(0.046, 0.012), Vector2(0.034, 0.028), Vector2(0.02, 0.034), Vector2(0.03, 0.055), Vector2(0.0, 0.075)], 8, "wood_dark")
		if style > 2:
			Pieces.painted_head(t, w - 0.02, 0.3, tall + 0.12, z, "paint_green" if style == 3 else "paint_blue")
			continue
		var rail := tall - 0.08
		J.beam(t, Vector3(-hw, rail, z), Vector3(hw, rail, z), 0.045, 0.11, "wood_dark", 8 + int(end), {"bow": Vector3(0, 0.07 if style == 0 else 0.0, 0)})
		J.beam(t, Vector3(-hw, 0.3, z), Vector3(hw, 0.3, z), 0.04, 0.1, "wood_dark", 9 + int(end))
		var boards := maxi(4, roundi(w / 0.17))
		for k in boards:
			var x := -hw + 0.04 + (k + 0.5) * (w - 0.08) / boards
			if style == 1:
				t.tube([Vector3(x, 0.33, z), Vector3(x, lerpf(0.33, rail, 0.5), z), Vector3(x, rail, z)], [0.012, 0.018, 0.011], "wood", 6)
			else:
				var up := rail + (0.06 * (1.0 - pow(x / hw, 2.0)) if style == 0 else 0.0)
				J.plank(t, Vector3(x, (0.32 + up) * 0.5, z), Vector3((w - 0.08) / boards - 0.006, up - 0.32, 0.022), "wood", 12 + k + style * 5, {"arris": 0.005, "parts": 1})
	for sx: float in [-1.0, 1.0]:
		J.plank(t, Vector3(sx * (hw - 0.01), 0.31, 0), Vector3(0.045, 0.17, 2.04), "wood_dark", 26 + int(sx))
	J.cushion(t, Vector3(0, 0.42, 0), Vector3(w - 0.07, 0.24, 1.97), "cloth_bed", 4, 0.16, 20, 8)
	for k in (2 if w > 1.2 else 1):
		var x := 0.0 if w < 1.2 else (k - 0.5) * 0.68
		t.push(Transform3D(Basis.from_euler(Vector3(0.16, 0.06 - k * 0.14, 0)), Vector3(x, 0.605, -0.72)))
		J.cushion(t, Vector3.ZERO, Vector3(0.6, 0.17, 0.4), "cloth_bed", 7 + k, 0.42, 18, 8)
		t.pop()
	# a quilt over the rails and down both sides, the sheet turned back over it
	var across := (w * 0.5 + 0.03 + 0.27) * 2.0
	Pieces.quilt(t, across, 1.4, style * 3 + int(w * 2.0), func(u: float, v: float) -> Vector3: return _lie(w, (u - 0.5) * across, lerpf(-0.42, 0.985, v), 0.0, 0.27))
	_cover(t, w, -0.5, -0.27, 0.022, 0.2, "cloth_bed", 4)


## Cloth laid across a bed between z0 and z1, hanging `drop` down each side.
static func _cover(t: TownMesh, w: float, z0: float, z1: float, lift: float, drop: float, mat: String, rows: int) -> void:
	var hw := w * 0.5 + 0.03 + lift
	var across := hw + drop
	J.sheet(t, 26, rows, mat, Vector3.UP, Vector2(across * 2.0, z1 - z0), func(u: float, v: float) -> Vector3: return _lie(w, (u * 2.0 - 1.0) * across, lerpf(z0, z1, v), lift, drop))


## Where cloth lies on a bed w wide: s metres from its middle line, at z.
static func _lie(w: float, s: float, z: float, lift: float, drop: float) -> Vector3:
	var hw := w * 0.5 + 0.03 + lift
	var over := maxf(absf(s) - hw + 0.05, 0.0)
	var y := 0.545 + lift + 0.014 * sin(z * 3.1 + s * 2.0) + 0.02 * cos(s * PI / hw * 0.5)
	if over <= 0.0:
		return Vector3(s, y + 0.006 * sin(z * 9.0 + s * 7.0), z)
	var turn := minf(over / 0.08, 1.0)
	var hang := maxf(over - 0.05, 0.0)
	var wave := sin(z * 17.0 + signf(s) * 1.3) * 0.013 + sin(z * 7.3) * 0.01
	return Vector3(signf(s) * (hw - 0.05 + 0.05 * sin(turn * PI * 0.5) + wave * hang / drop), y - 0.05 * (1.0 - cos(turn * PI * 0.5)) - hang * (1.0 + 0.09 * sin(z * 5.0)), z)


static func bunk(tm: TownMesh, pos: Vector3, yaw: float, blanket: String) -> void:
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	J.stamp(tm, "bunk/%s" % blanket, Transform3D.IDENTITY, n, _draw_bunk.bind(blanket))
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, 0.4, 2.0)), Transform3D(Basis(), Vector3(0, 0.22, 0)), "wood")
	tm.pop()


static func _draw_bunk(t: TownMesh, blanket: String) -> void:
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			J.beam(t, Vector3(sx * 0.48, 0, sz * 0.97), Vector3(sx * 0.48, 2.05, sz * 0.97), 0.085, 0.085, "wood_dark", 3 + int(sx * 2.0 + sz), {"up": Vector3.BACK, "arris": 0.015})
	for y: float in [0.0, 1.25]:
		for sx: float in [-1.0, 1.0]:
			J.plank(t, Vector3(sx * 0.47, 0.29 + y, 0), Vector3(0.045, 0.16, 1.9), "wood", 10 + int(sx + y * 4.0))
		for sz: float in [-1.0, 1.0]:
			J.plank(t, Vector3(0, 0.29 + y, sz * 0.97), Vector3(0.92, 0.16, 0.045), "wood", 14 + int(sz + y * 4.0))
			J.plank(t, Vector3(0, 0.72 + y, sz * 0.97), Vector3(0.92, 0.1, 0.035), "wood", 18 + int(sz + y * 4.0))
		for k in 5:      # the boards the tick lies on, seen from the bunk below
			J.plank(t, Vector3(0, 0.27 + y, -0.76 + k * 0.38), Vector3(0.9, 0.025, 0.2), "wood_dark", 22 + k, {"parts": 1})
		t.push(Transform3D(Basis(), Vector3(0, y - 0.02, 0)))
		J.cushion(t, Vector3(0, 0.4, 0), Vector3(0.9, 0.22, 1.86), "cloth_bed", 4 + int(y), 0.18, 18, 7)
		J.cushion(t, Vector3(0, 0.56, -0.68), Vector3(0.52, 0.14, 0.34), "cloth_bed", 6 + int(y), 0.42, 14, 7)
		Pieces.quilt(t, 0.96, 1.3, 5 + int(y), func(u: float, v: float) -> Vector3: return _lie(0.86, (u - 0.5) * 0.96, lerpf(-0.4, 0.9, v), -0.015, 0.05))
		t.pop()
	J.plank(t, Vector3(0.48, 1.78, -0.25), Vector3(0.03, 0.09, 1.4), "wood", 30)      # so nobody rolls out
	# the ladder
	for sx: float in [-1.0, 1.0]:
		J.beam(t, Vector3(0.62, 0, 0.62 + sx * 0.17), Vector3(0.53, 1.72, 0.62 + sx * 0.17), 0.04, 0.06, "wood_dark", 32 + int(sx))
	for k in 5:
		var y := 0.28 + k * 0.29
		t.tube([Vector3(0.62 - y * 0.052, y, 0.44), Vector3(0.62 - y * 0.052, y, 0.8)], [0.017, 0.017], "wood", 6)


static func shelf(tm: TownMesh, pos: Vector3, yaw: float, width: float, kind: String, rng: RandomNumberGenerator) -> void:
	## Against a wall: pos is on the floor at the wall face, shelf extends +Z.
	_at(tm, pos, yaw)
	var h := 2.2
	var n := J.seed_at(tm, Vector3.ZERO)
	J.stamp(tm, "shelf/%.2f/%d" % [width, n % 3], Transform3D.IDENTITY, n, _draw_shelf.bind(width, h, n % 3))
	tm.tall.append(tm.xf * Vector3(0, 1.1, 0))
	tm.add_shape(TownMesh.box_shape(Vector3(width, h, 0.42)), Transform3D(Basis(), Vector3(0, h / 2, 0.2)), "wood")
	var own := J.dice(n)
	for k in 4:
		var y := 0.1 + k * 0.55
		var row := []      # books: chosen first, so a few can be taken down and laid flat
		var x := -width / 2 + 0.1
		while x < width / 2 - 0.15:
			var item_w := 0.1
			match kind:
				"books":
					item_w = rng.randf_range(0.05, 0.09)
					var bh := rng.randf_range(0.26, 0.38)
					var bk: String = ["book_red", "book_blue", "book_green", "parchment", "wood_dark"][rng.randi() % 5]
					row.append([x + item_w / 2, item_w, bh, bk, rng.randf_range(-6, 6)])
				"potions":
					item_w = 0.16
					var pk: String = ["potion_red", "potion_green", "potion_blue", "crystal"][rng.randi() % 4]
					if rng.randf() < 0.75:
						TownWares.flask(tm, Vector3(x + 0.07, y + 0.02, 0.25), pk if pk != "crystal" else "potion_blue", 1.05)
				"goods":
					item_w = rng.randf_range(0.25, 0.4)
					if rng.randf() < 0.7:
						var gi := rng.randi() % 6
						var gh := rng.randf_range(0.15, 0.4)
						var gyaw := rng.randf_range(-15, 15)
						var gp := Vector3(x + item_w / 2, y + 0.02, 0.24)
						match gi:   # a shopkeeper's mixed stock: sacks, jars, baskets, cloth, pots
							0: TownWares.sack(tm, gp, gyaw * 6.0, "sackcloth", gh * 1.3)
							1: TownWares.cooking_pot(tm, gp, "iron")
							2: TownWares.scroll(tm, gp, gyaw, item_w * 0.9)
							3: TownWares.basket(tm, gp, "apples", _r(gp), 0.75)
							4: TownWares.jar(tm, gp, "clay", 0.7 + gh)
							5: TownWares.folded_cloth(tm, gp, gyaw, _r(gp), 2)
				"jars":
					item_w = 0.22
					if rng.randf() < 0.8:
						var jh := rng.randf_range(0.16, 0.3)
						TownWares.jar(tm, Vector3(x + 0.1, y + 0.02, 0.25), "stone_warm" if rng.randf() < 0.5 else "clay", jh / 0.24 * 0.8)
				_:
					item_w = 0.3
			x += item_w
		if not row.is_empty():
			_book_row(tm, y + 0.02, row, own)
	tm.pop()


const LEATHERS := ["book_red", "leather_dark", "book_green", "leather", "book_blue", "leather_dark", "wood_dark", "book_red", "leather", "parchment", "leather", "book_green"]

## One shelf of books. A run bound alike here and there, tall ones and small
## ones, a gap, and often a few lying flat with a small one on top.
static func _book_row(tm: TownMesh, y: float, row: Array, own: RandomNumberGenerator) -> void:
	var flat_from := own.randi_range(1, maxi(row.size() - 6, 1)) if own.randf() < 0.65 else 999
	var flat_x := 0.0
	var run := ""
	var left := 0
	for i in row.size():
		var q: Array = row[i]
		if i == flat_from:
			flat_x = q[0] - q[1] * 0.5
		if i >= flat_from and q[0] + q[1] * 0.5 < flat_x + 0.36:
			continue
		if i > flat_from and flat_x != INF:      # their room is made
			var h := y
			var wide: float = q[0] - q[1] * 0.5 - flat_x
			for k in own.randi_range(3, 5):
				var thick := own.randf_range(0.03, 0.055)
				var size := Vector3(wide * own.randf_range(0.66, 0.9), thick, 0.23)
				TownWares.book(tm, Vector3(flat_x + wide * 0.5, h, 0.23), own.randf_range(-5, 5), LEATHERS[own.randi() % LEATHERS.size()], size)
				h += thick
			flat_x = INF
		if left <= 0:
			run = LEATHERS[own.randi() % LEATHERS.size()]
			left = own.randi_range(2, 4) if own.randf() < 0.22 else 1
		left -= 1
		if own.randf() < 0.05:
			continue      # lent to somebody
		var tall: float = q[2] * own.randf_range(0.72, 1.06)
		_shelf_book(tm, Vector3(q[0], y, 0.24 + own.randf_range(-0.03, 0.025)), Vector3(q[1] * 0.94, tall, own.randf_range(0.2, 0.26)), run, q[4], own.randi())


## Sides sawn to a shape, boards behind, four thick shelves.
static func _draw_shelf(t: TownMesh, width: float, h: float, style: int) -> void:
	var hw := width * 0.5
	for sx: float in [-1.0, 1.0]:
		J.plank(t, Vector3(sx * hw, h * 0.5, 0.205), Vector3(0.05, h, 0.38), "wood_dark", 3 + int(sx) + style * 4, {"arris": 0.01, "parts": 4})
		if style == 1:
			J.turned(t, Vector3(sx * hw, h - 0.01, 0.36), [Vector2(0.024, 0), Vector2(0.034, 0.015), Vector2(0.018, 0.03), Vector2(0.03, 0.055), Vector2(0, 0.08)], 8, "wood_dark")
	var backs := roundi(width / 0.2)
	for k in backs:
		J.plank(t, Vector3(-hw + (k + 0.5) * width / backs, h * 0.5, 0.025), Vector3(width / backs - 0.005, h - 0.08, 0.022), "wood_dark", 10 + k + style * 3, {"arris": 0.004, "parts": 2})
	for k in 4:
		J.plank(t, Vector3(0, 0.1 + k * 0.55, 0.215), Vector3(width - 0.04, 0.042, 0.35), "wood", 24 + k + style * 4, {"arris": 0.009, "bow": Vector3(0, -0.006, 0)})
	# the head: a cornice, a bowed board, or just a top
	J.plank(t, Vector3(0, h + 0.005, 0.215), Vector3(width + 0.13, 0.045, 0.43), "wood", 30 + style)
	if style == 0:
		J.beam(t, Vector3(-hw + 0.02, h - 0.075, 0.385), Vector3(hw - 0.02, h - 0.075, 0.385), 0.025, 0.09, "wood_dark", 33, {"bow": Vector3(0, 0.03, 0)})
	elif style == 2:
		J.plank(t, Vector3(0, h - 0.05, 0.395), Vector3(width + 0.09, 0.06, 0.04), "wood_dark", 34)
	J.plank(t, Vector3(0, 0.045, 0.37), Vector3(width - 0.04, 0.08, 0.03), "wood_dark", 35)


## A book on a shelf, its spine out: rounded, with raised bands, the pages set
## back between the covers.
static func _shelf_book(tm: TownMesh, p: Vector3, size: Vector3, mat: String, lean: float, n: int) -> void:
	var at := Transform3D(Basis.from_euler(Vector3(0, 0, deg_to_rad(lean * 0.45))) * Basis.from_scale(size), p)
	J.stamp(tm, "book/%s/%d" % [mat, n % 2], at, n, func(t: TownMesh) -> void:
		var h := 1.0
		for sx: float in [-1.0, 1.0]:
			var x := sx * 0.5
			t.quad(Vector3(x, 0, -0.5), Vector3(x, 0, 0.42), Vector3(x, h, 0.42), Vector3(x, h, -0.5), mat, [], [Vector3(sx, 0, 0), Vector3(sx, 0, 0), Vector3(sx, 0, 0), Vector3(sx, 0, 0)])
		t.quad(Vector3(-0.5, h, -0.5), Vector3(0.5, h, -0.5), Vector3(0.5, h, 0.42), Vector3(-0.5, h, 0.42), mat, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		t.quad(Vector3(-0.38, h + 0.004, -0.47), Vector3(0.38, h + 0.004, -0.47), Vector3(0.38, h + 0.004, 0.4), Vector3(-0.38, h + 0.004, 0.4), "parchment", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		var cap := func(x: float, z: float) -> Vector3: return Vector3(x, h, z)
		t.quad(cap.call(-0.5, 0.42), cap.call(0.5, 0.42), cap.call(0.25, 0.42 + 0.0693), cap.call(-0.25, 0.42 + 0.0693), mat, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])      # the head of the spine
		var ys := [0.0, 0.17, 0.20, 0.23, 0.77, 0.80, 0.83, 1.0] if n % 2 else [0.0, 0.31, 0.34, 0.37, 1.0]
		for k in ys.size() - 1:
			var proud0 := 0.05 if k % 3 == 2 else 0.0
			var proud1 := 0.05 if (k + 1) % 3 == 2 else 0.0
			for q in 3:
				var a0 := PI * q / 3.0
				var a1 := PI * (q + 1) / 3.0
				var d0 := Vector3(-cos(a0), 0, sin(a0))
				var d1 := Vector3(-cos(a1), 0, sin(a1))
				var c := func(d: Vector3, y: float, proud: float) -> Vector3: return Vector3(d.x * (0.5 + proud * 0.6), y, 0.42 + d.z * (0.08 + proud * 0.5))
				t.quad(c.call(d0, ys[k], proud0), c.call(d1, ys[k], proud0), c.call(d1, ys[k + 1], proud1), c.call(d0, ys[k + 1], proud1), mat, [], [d0, d1, d1, d0]))


## Every trade has its own (RoomArt.COUNTERS); the top is at 1.12 m.
static func counter(tm: TownMesh, pos: Vector3, yaw: float, length: float, top: String = "wood") -> void:
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	var style: int = RoomArt.COUNTERS.get(tm.get_meta("trade", "shop"), 5)
	J.stamp(tm, "counter/%.2f/%d" % [length, style], Transform3D.IDENTITY, n, RoomArt.counter.bind(length, style))
	if top == "wood":
		RoomArt.counter_top(tm, length, n % 97)
	if top != "wood":      # one long slab
		var h := Vector2(length * 0.5 + 0.06, 0.42)
		J.slab(tm, PackedVector2Array([Vector2(-h.x, -h.y + 0.03), Vector2(-h.x + 0.05, -h.y), Vector2(h.x - 0.02, -h.y + 0.01), Vector2(h.x, -h.y + 0.05), Vector2(h.x - 0.01, h.y - 0.02), Vector2(h.x - 0.05, h.y), Vector2(-h.x + 0.03, h.y - 0.01), Vector2(-h.x + 0.01, h.y - 0.06)]), 1.03, 1.12, "slab_stone", n, 0.02)
	tm.add_shape(TownMesh.box_shape(Vector3(length, 1.04, 0.7)), Transform3D(Basis(), Vector3(0, 0.52, 0)), "boards")
	tm.pop()


static func barrel(tm: TownMesh, pos: Vector3, upright: bool = true) -> void:
	var n := J.seed_at(tm, pos)
	var turn := Basis(Vector3.UP, (n % 63) * 0.1)
	if upright:
		J.stamp(tm, "barrel/%d" % (n % 4), Transform3D(turn, pos), n, _draw_barrel.bind(n % 4))
		tm.add_shape(TownMesh.cyl_shape(0.43, 1.0), Transform3D(Basis(), pos + Vector3(0, 0.5, 0)), "wood")
	else:
		J.stamp(tm, "barrel/%d" % (n % 4), Transform3D(Basis(Vector3.FORWARD, PI / 2) * turn, pos + Vector3(0.5, 0.42, 0)), n, _draw_barrel.bind(n % 4))


## Fifteen staves, four hoops, and heads let into each end.
## style 0: four iron hoops, 1: hoops of split willow, bound in bundles,
## 2: a cider cask, its middle painted, 3: iron at the ends, rope at the waist.
static func _draw_barrel(t: TownMesh, style := 0) -> void:
	var staves: int = [15, 13, 17, 14][style]
	var r := J.dice(5 + style)
	var hoop := func(y: float) -> float: return 0.36 + 0.07 * (1.0 - pow(absf(y - 0.5) * 2.0, 2.0))
	for k in staves:
		var a0 := TAU * k / staves + 0.004
		var a1 := TAU * (k + 1) / staves - 0.004
		var am := (a0 + a1) * 0.5
		var proud := r.randf_range(-0.004, 0.004)
		var last := []
		for j in 5:
			var y := j / 4.0
			var rad: float = hoop.call(y) + proud
			var row := []
			for a: float in [a0, am, a1]:
				row.append(Vector3(cos(a) * rad, y + (proud if j in [0, 4] else 0.0), sin(a) * rad))
			if j > 0:
				for q in 2:
					var n0 := Vector3(cos([a0, am, a1][q]), 0, sin([a0, am, a1][q]))
					var n1 := Vector3(cos([a0, am, a1][q + 1]), 0, sin([a0, am, a1][q + 1]))
					# a stave is a board of its own: its edges fall away a little
					var m0 := (n0 + Vector3(-sin(am), 0, cos(am)) * (-0.3 if q == 0 else 0.0)).normalized()
					var m1 := (n1 + Vector3(-sin(am), 0, cos(am)) * (0.3 if q == 1 else 0.0)).normalized()
					var u0 := J.SOLID + k * 2.6 + (j - 1) / 4.0
					var v := k * 0.31 + q * 0.09
					t.quad(last[q], last[q + 1], row[q + 1], row[q], "wood", [Vector2(u0, v), Vector2(u0, v + 0.09), Vector2(u0 + 1.0 / 4.0, v + 0.09), Vector2(u0 + 1.0 / 4.0, v)], [m0, m1, m1, m0])
			last = row
	var bands: Array = [[0.05, 0.24, 0.72, 0.91], [], [0.03, 0.10, 0.86, 0.925], [0.05, 0.90]][style]
	for y: float in bands:
		var lo: float = hoop.call(y)
		var hi: float = hoop.call(y + 0.045)
		t.lathe(Vector3.ZERO, [Vector2(lo, y), Vector2(lo + 0.009, y), Vector2(hi + 0.009, y + 0.045), Vector2(hi, y + 0.045)], 18, "iron")
	var cords: Array = [[], [0.06, 0.09, 0.12, 0.25, 0.28, 0.70, 0.73, 0.88, 0.91, 0.94], [], [0.44, 0.475, 0.51, 0.545]][style]
	for y: float in cords:
		var ring := []
		for k in 19:
			var a := TAU * k / 18.0 + y * 30.0
			ring.append(Vector3(cos(a), 0, sin(a)) * (hoop.call(y) + 0.008) + Vector3(0, y + 0.004 * sin(a * 2.0), 0))
		var thick := []
		thick.resize(19)
		thick.fill(0.0155)
		t.tube(ring, thick, "bark" if style == 1 else "rope", 6)
	if style == 2:
		for band: Array in [[0.30, 0.70, "paint_red", 0.004], [0.27, 0.30, "paint_ochre", 0.005], [0.70, 0.73, "paint_ochre", 0.005]]:
			var prof := []
			for k in 5:
				var y := lerpf(band[0], band[1], k / 4.0)
				prof.append(Vector2(hoop.call(y) + band[3], y))
			J.turned(t, Vector3.ZERO, prof, 24, band[2])
		for k in 6:
			var a := TAU * k / 6.0
			for q in 6:
				var b := TAU * q / 6.0
				var tip := Vector2(cos(b), sin(b)) * 0.095
				var d := func(v: Vector2) -> Vector3: return Vector3(cos(a + v.x / 0.42), 0, sin(a + v.x / 0.42)) * (hoop.call(0.5 + v.y) + 0.007) + Vector3(0, 0.5 + v.y, 0)
				var w := Vector2(-tip.y, tip.x) * 0.22
				var o := Vector3(cos(a), 0, sin(a))
				t.quad(d.call(Vector2.ZERO), d.call(tip * 0.55 - w), d.call(tip), d.call(tip * 0.55 + w), "paint_cream", [], [o, o, o, o])
				t.quad(d.call(tip * 0.55 + w), d.call(tip), d.call(tip * 0.55 - w), d.call(Vector2.ZERO), "paint_cream", [], [o, o, o, o])
	# chimes and heads
	J.turned(t, Vector3.ZERO, [Vector2(0.36, 1.0), Vector2(0.335, 1.0), Vector2(0.335, 0.955)], 18, "wood_dark")
	J.turned(t, Vector3.ZERO, [Vector2(0.335, 0.045), Vector2(0.335, 0.0), Vector2(0.36, 0.0)], 18, "wood_dark")
	for k in 4:
		J.slab(t, J.disc_board(0.337, -0.337 + k * 0.1685, -0.337 + (k + 1) * 0.1685 - 0.003), 0.03, 0.965, "wood", 60 + k * 3, 0.004)


static func crate(tm: TownMesh, pos: Vector3, s: float = 0.8, yaw: float = 0.0) -> void:
	## A nailed crate: boards a hand's width apart on every side, a frame of
	## battens on the edges, a brace across two faces. No two boards alike.
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector3i(tm.xf * pos * 50.0))
	var h := s * 0.5
	var t := maxf(s * 0.045, 0.022)   # board thickness
	tm.push_at(pos + Vector3(0, h, 0), yaw)
	if not tm.aged.is_empty():
		_old_crate(tm, s, t, r)
		tm.pop()
		tm.add_shape(TownMesh.box_shape(Vector3(s, s, s)), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos + Vector3(0, h, 0)))
		return
	tm.box(Vector3.ZERO, Vector3(s - t * 2.2, s - t * 2.2, s - t * 2.2), "wood_dark", Vector3.ZERO, false)
	var rows := 3 if s < 0.7 else 4
	var bw := s / rows
	for face in 6:
		var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP, Vector3.DOWN][face]
		if face == 5:
			continue
		var u: Vector3 = Vector3.BACK if absf(n.x) > 0.5 else Vector3.RIGHT
		var v: Vector3 = n.cross(u)
		for k in rows:
			var off := (k - (rows - 1) * 0.5) * bw
			var c := n * (h - t * 0.5) + v * off + n * r.randf_range(-0.004, 0.006)
			var size := u.abs() * (s - t * 2.0 + r.randf_range(-0.01, 0.0)) + v.abs() * (bw - 0.012 - r.randf_range(0.0, 0.01)) + n.abs() * t
			tm.box(c, size, "wood", n * r.randf_range(-0.6, 0.6), false)
	# battens on the twelve edges
	for e in 12:
		var axis := e / 4
		var a := 1.0 if e % 2 == 0 else -1.0
		var b := 1.0 if (e / 2) % 2 == 0 else -1.0
		var c := Vector3.ZERO
		var size := Vector3.ONE * t * 1.6
		match axis:
			0:
				c = Vector3(0, a * (h - t * 0.5), b * (h - t * 0.5))
				size.x = s
			1:
				c = Vector3(a * (h - t * 0.5), 0, b * (h - t * 0.5))
				size.y = s
			2:
				c = Vector3(a * (h - t * 0.5), b * (h - t * 0.5), 0)
				size.z = s
		tm.box(c + c.normalized() * t * 0.35, size, "wood_dark", Vector3.ZERO, false)
	# a brace corner to corner on the front and back
	for sz in [-1.0, 1.0]:
		var lean := 45.0 if r.randf() < 0.5 else -45.0
		tm.box(Vector3(0, 0, sz * (h + t * 0.45)), Vector3(s * 1.28, t * 1.5, t * 0.9), "wood_dark", Vector3(0, 0, lean), false)
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(s, s, s)), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), pos + Vector3(0, h, 0)))


## A crate that has been dropped, sat on and left in the rain (TownMesh.weather()): boards of odd widths, one sprung or
## split off short, battens that don't meet. Its middle at the origin.
static func _old_crate(tm: TownMesh, s: float, t: float, r: RandomNumberGenerator) -> void:
	var h := s * 0.5
	tm.box(Vector3.ZERO, Vector3.ONE * (s - t * 2.6), "ancient_dark", Vector3.ZERO, false)      # the dark inside
	var n := r.randi() % 9000
	for face in 5:
		var out: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD, Vector3.UP][face]
		var u: Vector3 = Vector3.BACK if absf(out.x) > 0.5 else Vector3.RIGHT
		var v := out.cross(u)
		var y := -h + t * 0.4
		while y < h - s * 0.1:
			var w := minf(s * r.randf_range(0.17, 0.31), h - t * 0.3 - y)
			var sprung := r.randf()
			var lift := out * (h - t * 0.5 + r.randf_range(-0.004, 0.006))
			var a := lift + v * (y + w * 0.5) - u * (h - t * r.randf_range(0.6, 1.2))
			var b := lift + v * (y + w * 0.5 + r.randfn(0, s * 0.012)) + u * (h - t * r.randf_range(0.6, 1.2))
			if sprung < 0.10:      # one nail left
				b += out * s * 0.05 - v * s * 0.03
			elif sprung < 0.19:      # broken off short
				b = a.lerp(b, r.randf_range(0.5, 0.75))
			J.beam(tm, a, b, w - r.randf_range(0.008, 0.024), t, "wood" if r.randf() < 0.7 else "wood_dark", n, {"up": out, "broken": 0.9 if sprung < 0.19 and sprung >= 0.10 else 0.1})
			y += w
			n += 1
	for e in 12:
		var p := 1.0 if e % 2 == 0 else -1.0
		var q := 1.0 if (e / 2) % 2 == 0 else -1.0
		var k := h - t * 0.15
		var c: Vector3 = [Vector3(0, p, q), Vector3(p, 0, q), Vector3(p, q, 0)][e / 4] * k
		var d: Vector3 = [Vector3.RIGHT, Vector3.UP, Vector3.BACK][e / 4]
		var up: Vector3 = Vector3.UP if e / 4 != 1 else Vector3.BACK
		J.beam(tm, c - d * h * r.randf_range(0.95, 1.03), c + d * h * r.randf_range(0.95, 1.03), t * r.randf_range(1.5, 2.1), t * r.randf_range(1.4, 1.9), "wood_dark", n + e, {"up": up})
	for sz: float in [-1.0, 1.0]:
		if r.randf() < 0.8:
			var side := 1.0 if r.randf() < 0.5 else -1.0
			J.beam(tm, Vector3(-side * h * 0.86, -h * 0.86, sz * (h + t * 0.45)), Vector3(side * h * 0.84, h * 0.86, sz * (h + t * 0.45)), t * 1.8, t * 0.9, "wood_dark", n + 20 + int(sz), {"up": Vector3.BACK * sz})


static func fireplace(tm: TownMesh, pos: Vector3, yaw: float, width: float = 2.0) -> Vector3:
	## Against a wall (pos on the wall face, opening toward +Z). Returns the fire point (local).
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	var open_w := width * 0.54
	# a hearth of flat stones, their edge worn by boots
	tm.hewn(Vector3(-open_w * 0.24, 0.0, 0.5), Vector3(open_w * 0.76, 0.1, 0.96), "flagstone", Vector3.ZERO, false)
	tm.hewn(Vector3(open_w * 0.43, -0.004, 0.49), Vector3(open_w * 0.55, 0.1, 0.92), "flagstone", Vector3.ZERO, false)
	var style: int = {"tavern": 2, "inn": 0, "bakery": 3, "scribe": 1, "fletcher": 0, "exchange": 1, "warden": 1, "smithy": 2, "armory": 2}.get(tm.get_meta("trade", "home"), n % 4)
	J.stamp(tm, "hearth/%.2f/%d" % [width, style], Transform3D.IDENTITY, n, Pieces.hearth.bind(width, style))
	tm.flame(Vector3(0, 0.2, 0.34), 0.78, 0.8)
	tm.flame(Vector3(-0.17, 0.17, 0.4), 0.42, 0.5)
	tm.flame(Vector3(0.19, 0.17, 0.37), 0.46, 0.55)
	# things on the mantel
	TownWares.candle(tm, Vector3(-width * 0.38, 1.6, 0.36), 0.16)
	TownWares.jar(tm, Vector3(width * 0.3, 1.6, 0.34), "clay", 0.8)
	match n % 3:
		0: TownWares.book_stack(tm, Vector3(-width * 0.12, 1.6, 0.34), J.dice(n), 3)
		1: TownWares.goblet(tm, Vector3(width * 0.12, 1.6, 0.36))
		2: TownWares.jar(tm, Vector3(width * 0.14, 1.6, 0.36), "stone_warm", 0.55)
	tm.add_shape(TownMesh.box_shape(Vector3(width, 1.5, 0.62)), Transform3D(Basis(), Vector3(0, 0.75, 0.31)), "stone")
	# the hood: without it the camera swings behind the plaster and loses the hero
	tm.add_shape(TownMesh.box_shape(Vector3(width * 0.84, 1.5, 0.46)), Transform3D(Basis(), Vector3(0, 2.2, 0.23)), "stone")
	var fire := tm.xf * Vector3(0, 0.6, 0.8)
	tm.pop()
	return fire


static func rug(tm: TownMesh, pos: Vector3, size: Vector2, mat: String, yaw: float = 0.0) -> void:
	# drawn by rug.gdshader: the whole part of the UV says how big the rug is
	tm.push_at(pos + Vector3(0, 0.082, 0), yaw)
	var n := Vector2(roundf(size.x * 10.0), roundf(size.y * 10.0))
	var h := size * 0.5
	tm.rugs.append([tm.xf, h])
	tm.quad(Vector3(-h.x, 0, h.y), Vector3(h.x, 0, h.y), Vector3(h.x, 0, -h.y), Vector3(-h.x, 0, -h.y), mat.replace("rug_", "woven_"),
		[n + Vector2(0.0005, 0.9995), n + Vector2(0.9995, 0.9995), n + Vector2(0.9995, 0.0005), n + Vector2(0.0005, 0.0005)],
		[Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	tm.pop()


## A chest from ChestModels: plain trunks and footlockers in homes, fine ones
## (ornate, royal) where glint says there's treasure.
static func chest(tm: TownMesh, pos: Vector3, yaw: float, glint: bool = false) -> void:
	var seed_value := ChestModels.seed_at(tm.xf * pos)
	ChestModels.draw_closed(tm, ChestModels.pick_town(seed_value, glint), seed_value, pos, yaw)


static func cauldron(tm: TownMesh, pos: Vector3, brew: String = "potion_green") -> void:
	J.turned(tm, pos, [Vector2(0.0, 0.12), Vector2(0.2, 0.13), Vector2(0.38, 0.2), Vector2(0.52, 0.36), Vector2(0.55, 0.52), Vector2(0.5, 0.7), Vector2(0.455, 0.82), Vector2(0.475, 0.87), Vector2(0.53, 0.9), Vector2(0.53, 0.92), Vector2(0.48, 0.92), Vector2(0.44, 0.84), Vector2(0.46, 0.76)], 20, "iron")
	tm.cyl(pos + Vector3(0, 0.79, 0), 0.455, 0.02, brew, 18)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([pos + d * 0.4 + Vector3(0, 0.28, 0), pos + d * 0.47 + Vector3(0, 0.12, 0), pos + d * 0.44, pos + d * 0.5], [0.055, 0.04, 0.03, 0.035], "iron", 7)
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, PI / 2), pos + Vector3(sx * 0.53, 0.74, 0)))
		_hoop(tm, Vector3.ZERO, 0.075, 0.012, true)
		tm.pop()
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([pos + d * 0.1 + Vector3(0, 0.09, 0), pos + d * 0.42 + Vector3(0, 0.045, 0)], [0.035, 0.042], "wood_dark", 7)
	for i in 4:
		tm.blob(pos + Vector3(cos(i * 1.7) * 0.1, 0.04, sin(i * 1.7) * 0.1), Vector3(0.07, 0.04, 0.06), "fire", 6, 3)
	tm.add_shape(TownMesh.cyl_shape(0.53, 0.9), Transform3D(Basis(), pos + Vector3(0, 0.46, 0)), "iron")


static func anvil(tm: TownMesh, pos: Vector3, yaw: float) -> void:
	_at(tm, pos, yaw)
	J.stamp(tm, "anvil", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), _draw_anvil)
	tm.add_shape(TownMesh.cyl_shape(0.4, 0.6), Transform3D(Basis(), Vector3(0, 0.3, 0)), "log")
	tm.pop()


## On an oak butt bound with iron: waisted foot, broad face, heel and horn.
## The face is at 0.93 m.
static func _draw_anvil(t: TownMesh) -> void:
	J.turned(t, Vector3.ZERO, [Vector2(0.42, 0), Vector2(0.385, 0.1), Vector2(0.37, 0.35), Vector2(0.365, 0.565), Vector2(0.345, 0.59)], 16, "wood_dark")
	t.cyl(Vector3(0, 0.575, 0), 0.352, 0.015, "log", 16)
	for y: float in [0.12, 0.47]:
		t.lathe(Vector3(0, y, 0), [Vector2(0.37, 0), Vector2(0.392, 0), Vector2(0.386, 0.045), Vector2(0.36, 0.045)], 16, "iron")
	# the body, swept upward in rounded blocks: [height, half length, half width]
	var rows := [[0.585, 0.25, 0.17], [0.63, 0.25, 0.17], [0.665, 0.17, 0.1], [0.71, 0.13, 0.075], [0.75, 0.16, 0.085], [0.79, 0.29, 0.1], [0.82, 0.31, 0.105], [0.925, 0.31, 0.105], [0.93, 0.305, 0.1]]
	var last := []
	for k in rows.size():
		var ring := []
		for q in 16:
			var a := TAU * (q + 0.5) / 16.0
			var e := 0.35
			ring.append(Vector3(signf(cos(a)) * pow(absf(cos(a)), e) * rows[k][1], rows[k][0], signf(sin(a)) * pow(absf(sin(a)), e) * rows[k][2]))
		if k > 0:
			for q in 16:
				t.quad(last[(q + 1) % 16], last[q], ring[q], ring[(q + 1) % 16], "iron")
		last = ring
	for q in 16:
		t.tri(Vector3(0, 0.93, 0), last[q], last[(q + 1) % 16], "steel", [], [Vector3.UP, Vector3.UP, Vector3.UP])
	t.tube([Vector3(0.28, 0.865, 0), Vector3(0.38, 0.872, 0), Vector3(0.48, 0.885, 0), Vector3(0.56, 0.905, 0), Vector3(0.6, 0.917, 0)], [0.085, 0.07, 0.048, 0.023, 0.004], "iron", 12)
	J.beam(t, Vector3(-0.28, 0.89, 0), Vector3(-0.42, 0.9, 0), 0.17, 0.065, "iron", 3, {"taper": 0.8, "arris": 0.01})
	t.box(Vector3(-0.35, 0.93, 0.03), Vector3(0.025, 0.006, 0.025), "void", Vector3.ZERO, false)


static func weapon_rack(tm: TownMesh, pos: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Swords, axes, hammers, a staff. No modern weapons.
	_at(tm, pos, yaw)
	J.stamp(tm, "weapon_rack", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), _draw_rack)
	for i in 6:
		var x := -0.75 + i * 0.3
		var foot := Vector3(x, 0.36, 0.2)
		match (i + rng.randi()) % 4:
			0:  # sword, point down in the trough
				TownWares.sword(tm, Vector3(x, 1.3, 0.19), 0.0, Vector3(3.0, 0, 180.0 + rng.randf_range(-4, 4)), 0.95)
			1:
				TownWares.axe(tm, foot, 0.0, Vector3(-3.0, 0, 0), 1.15)
			2:
				TownWares.hammer(tm, foot, 0.0, Vector3(-3.0, 0, 0), 1.05, 0.07)
			3:  # staff with a crystal in a cage of twigs
				tm.tube([foot, Vector3(x + 0.012, 0.95, 0.17), Vector3(x - 0.006, 1.68, 0.15)], [0.019, 0.022, 0.026], "wood", 7)
				for q in 3:
					var d := Vector3(cos(q * 2.1), 0, sin(q * 2.1))
					tm.tube([Vector3(x, 1.66, 0.15), Vector3(x, 1.74, 0.15) + d * 0.055, Vector3(x, 1.86, 0.15) + d * 0.05], [0.014, 0.01, 0.005], "wood", 5)
				tm.lathe(Vector3(x, 1.69, 0.15), [Vector2(0, 0), Vector2(0.036, 0.07), Vector2(0.026, 0.13), Vector2(0, 0.19)], 6, "crystal")
	tm.pop()


static func _draw_rack(t: TownMesh) -> void:
	for sx: float in [-1.0, 1.0]:
		J.beam(t, Vector3(sx * 0.95, 0.03, 0.17), Vector3(sx * 0.95, 1.22, 0.09), 0.09, 0.07, "wood_dark", 3 + int(sx), {"up": Vector3.BACK, "arris": 0.014})
		J.plank(t, Vector3(sx * 0.95, 0.05, 0.2), Vector3(0.1, 0.1, 0.42), "wood_dark", 6 + int(sx), {"arris": 0.02})
		J.turned(t, Vector3(sx * 0.95, 1.21, 0.09), [Vector2(0.03, 0), Vector2(0.042, 0.015), Vector2(0.024, 0.035), Vector2(0.034, 0.06), Vector2(0, 0.085)], 8, "wood_dark")
	J.plank(t, Vector3(0, 1.02, 0.08), Vector3(1.96, 0.1, 0.045), "wood", 9, {"arris": 0.012})
	# pegs that keep each piece in its place
	for k in 7:
		t.tube([Vector3(-0.9 + k * 0.3, 1.03, 0.09), Vector3(-0.9 + k * 0.3, 1.045, 0.24)], [0.013, 0.016], "wood_dark", 6)
	J.plank(t, Vector3(0, 0.31, 0.2), Vector3(1.86, 0.035, 0.26), "wood", 11)
	J.plank(t, Vector3(0, 0.37, 0.33), Vector3(1.86, 0.1, 0.03), "wood_dark", 12)
	J.plank(t, Vector3(0, 0.37, 0.07), Vector3(1.86, 0.1, 0.03), "wood_dark", 13)


static func candle_ring(tm: TownMesh, pos: Vector3, radius: float = 0.6) -> void:
	## Hanging chandelier: a cart wheel on three chains, candles in iron cups.
	var n := J.seed_at(tm, pos)
	var style: int = {"tavern": 1, "warden": 1, "fletcher": 1, "inn": 0, "exchange": 3, "scribe": 3, "chapel": 3, "smithy": 0, "bakery": 2}.get(tm.get_meta("trade", "home"), n % 4)
	J.stamp(tm, "candle_ring/%.2f/%d" % [radius, style], Transform3D(Basis(Vector3.UP, (n % 9) * 0.23), pos), n, _draw_candle_ring.bind(radius) if style == 0 else Pieces.chandelier.bind(radius, style, _chain))


static func _draw_candle_ring(t: TownMesh, radius: float) -> void:
	J.turned(t, Vector3.ZERO, [Vector2(radius - 0.075, 0.0), Vector2(radius, 0.0), Vector2(radius + 0.008, 0.03), Vector2(radius, 0.062), Vector2(radius - 0.075, 0.062), Vector2(radius - 0.075, 0.0)], 24, "wood_dark")
	t.lathe(Vector3.ZERO, [Vector2(radius + 0.003, 0.016), Vector2(radius + 0.013, 0.016), Vector2(radius + 0.013, 0.046), Vector2(radius + 0.003, 0.046)], 24, "iron")
	J.turned(t, Vector3(0, -0.035, 0), [Vector2(0, 0), Vector2(0.03, 0.005), Vector2(0.062, 0.04), Vector2(0.062, 0.09), Vector2(0.035, 0.12), Vector2(0, 0.13)], 10, "wood_dark")
	var spokes := 6
	for k in spokes:
		var a := TAU * (k + 0.5) / spokes
		var d := Vector3(cos(a), 0, sin(a))
		J.beam(t, d * 0.04 + Vector3(0, 0.03, 0), d * (radius - 0.06) + Vector3(0, 0.03, 0), 0.034, 0.03, "wood_dark", 4 + k, {"parts": 1})
	for k in 6:
		var a := TAU * k / 6.0
		var c := Vector3(cos(a), 0, sin(a)) * (radius - 0.037) + Vector3(0, 0.062, 0)
		t.lathe(c, [Vector2(0, 0), Vector2(0.03, 0.0), Vector2(0.048, 0.02), Vector2(0.05, 0.026), Vector2(0.03, 0.018)], 10, "iron")
		var tall := 0.1 + 0.05 * absf(sin(k * 2.3))
		t.lathe(c + Vector3(0, 0.01, 0), [Vector2(0.026, 0), Vector2(0.024, tall * 0.3), Vector2(0.021, tall * 0.82), Vector2(0.025, tall * 0.9), Vector2(0.017, tall), Vector2(0, tall)], 8, "wax")
		t.lathe(c + Vector3(0, 0.012 + tall, 0), [Vector2(0, 0), Vector2(0.013, 0.014), Vector2(0.011, 0.03), Vector2(0, 0.062)], 6, "candle")
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		var foot := Vector3(cos(a), 0, sin(a)) * (radius - 0.03) + Vector3(0, 0.06, 0)
		_chain(t, foot, Vector3(0, 0.62, 0))
	_hoop(t, Vector3(0, 0.64, 0), 0.03, 0.007, true)
	_chain(t, Vector3(0, 0.67, 0), Vector3(0, 0.98, 0))


## Links, each a quarter turn from the last.
static func _chain(t: TownMesh, a: Vector3, b: Vector3) -> void:
	var dir := (b - a).normalized()
	var side := dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
	var other := side.cross(dir)
	var links := roundi(a.distance_to(b) / 0.05)
	for k in links:
		var c := a.lerp(b, (k + 0.5) / links)
		var s := side if k % 2 else other
		t.tube([c - dir * 0.031, c - dir * 0.014 + s * 0.013, c + dir * 0.014 + s * 0.013, c + dir * 0.031], [0.0042, 0.0042, 0.0042, 0.0042], "iron", 3)
		t.tube([c - dir * 0.031, c - dir * 0.014 - s * 0.013, c + dir * 0.014 - s * 0.013, c + dir * 0.031], [0.0042, 0.0042, 0.0042, 0.0042], "iron", 3)


static func bottles(tm: TownMesh, pos: Vector3, rng: RandomNumberGenerator, n: int = 5) -> void:
	for i in n:
		var p := pos + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.15, 0.15))
		var k: String = ["potion_red", "potion_green", "potion_blue", "brass"][rng.randi() % 4]
		if k == "brass":
			TownWares.bottle(tm, p, "glass_amber", 0.8)
		else:
			TownWares.flask(tm, p, k, 1.0)


static func pot_plant(tm: TownMesh, pos: Vector3, leaf: String = "leaf") -> void:
	# a pot of its own making for every door and corner
	var n := absi(hash(Vector3i((tm.xf * pos) * 50.0)) + tm.pottery.pots.size() * 977 + tm.blocks_laid)
	tm.pot("planter" if n % 3 else "urn", pos, n, 1.0, {"size": 0.36 + 0.02 * (n % 5) if n % 3 else 0.58, "plant": "bush" if leaf == "hedge" else "pot", "moss": 0.15, "collide": false}, n % 7)


static func map_table(tm: TownMesh, pos: Vector3, yaw: float, shrink := 1.0) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(Vector3(shrink, 1.0, shrink)), pos))
	J.stamp(tm, "map_table", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), _draw_map_table)
	tm.add_shape(TownMesh.box_shape(Vector3(2.4, 0.9, 1.4)), Transform3D(Basis(), Vector3(0, 0.45, 0)), "wood")
	J.stamp(tm, "map_wall", Transform3D.IDENTITY, 0, Pieces.carved_wall)
	tm.pop()


## The top is at 0.92 m, the map a finger above it.
static func _draw_map_table(t: TownMesh) -> void:
	for k in 6:
		J.plank(t, Vector3(0, 0.885, -0.7 + (k + 0.5) * 1.4 / 6.0), Vector3(2.42, 0.06, 1.4 / 6.0 - 0.005), "wood_dark", 3 + k, {"arris": 0.01})
	for sx: float in [-1.0, 1.0]:
		J.plank(t, Vector3(sx * 1.04, 0.78, 0), Vector3(0.045, 0.14, 1.08), "wood_dark", 12)
		J.plank(t, Vector3(0, 0.78, sx * 0.55), Vector3(2.04, 0.14, 0.045), "wood_dark", 14)
		for sz: float in [-1.0, 1.0]:
			J.turned(t, Vector3(sx * 1.04, 0, sz * 0.55), [Vector2(0, 0), Vector2(0.055, 0), Vector2(0.07, 0.04), Vector2(0.055, 0.09), Vector2(0.036, 0.11), Vector2(0.05, 0.17), Vector2(0.078, 0.32), Vector2(0.07, 0.45), Vector2(0.04, 0.56), Vector2(0.065, 0.6), Vector2(0.065, 0.64), Vector2(0.045, 0.67)], 12, "wood_dark", sx + sz * 3.0)
			J.plank(t, Vector3(sx * 1.04, 0.76, sz * 0.55), Vector3(0.12, 0.2, 0.12), "wood_dark", 17)
		J.beam(t, Vector3(sx * 1.04, 0.14, -0.5), Vector3(sx * 1.04, 0.14, 0.5), 0.05, 0.07, "wood_dark", 18)
	# a shelf between the legs, rolled charts on it
	for k in 4:
		J.plank(t, Vector3(0, 0.185, -0.42 + k * 0.28), Vector3(2.1, 0.028, 0.27), "wood", 20 + k)
	for k in 7:
		var y := 0.24 + (0.07 if k > 3 else 0.0)
		var z := -0.3 + (k % 4) * 0.085 + (0.04 if k > 3 else 0.0)
		t.tube([Vector3(-0.55 + (k % 3) * 0.05, y, z), Vector3(0.35 + (k % 2) * 0.12, y, z + 0.02)], [0.036, 0.036], "parchment", 9)
		t.tube([Vector3(-0.1, y, z), Vector3(-0.07, y, z)], [0.039, 0.039], ["cloth_red", "cloth_blue", "cloth_gold"][k % 3], 9)
	# the map: a hide of parchment whose corners will not lie down
	J.sheet(t, 20, 12, "parchment", Vector3.UP, Vector2(2.2, 1.2), func(u: float, v: float) -> Vector3:
		var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
		var corner := maxf(absf(q.x) + absf(q.y) - 1.62, 0.0)
		var rag := 1.0 + 0.012 * sin(q.x * 9.0 + q.y * 7.0)
		return Vector3(q.x * 1.08 * rag, 0.9195 + corner * corner * 0.4 + 0.002 * sin(q.x * 6.0) * cos(q.y * 5.0), q.y * 0.58 * rag))
	# drawn on it: coast, rivers, hills, the ways between
	var pen := func(pts: Array, w: float, mat: String) -> void:
		for k in pts.size() - 1:
			var a := Vector3(pts[k].x, 0.924, pts[k].y)
			var b := Vector3(pts[k + 1].x, 0.924, pts[k + 1].y)
			var side := (b - a).normalized().cross(Vector3.UP) * w
			t.quad(a - side, b - side, b + side, a + side, mat, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var coast := []
	var river := []
	for k in 26:
		var q := k / 25.0
		coast.append(Vector2(-0.98 + q * 1.96, 0.44 + 0.04 * sin(q * 19.0) + 0.025 * sin(q * 43.0)))
		river.append(Vector2(0.3 + 0.12 * sin(q * 9.0) + q * 0.15, -0.36 + q * 0.8))
	pen.call(coast, 0.005, "ink")
	pen.call(coast.map(func(q: Vector2) -> Vector2: return q + Vector2(0, 0.022)), 0.002, "ink")
	pen.call(river, 0.004, "cloth_blue")
	for k in 14:
		var c := Vector2(-0.85 + fmod(k * 0.377, 1.1), -0.28 + fmod(k * 0.231, 0.55))
		pen.call([c + Vector2(-0.035, 0.02), c + Vector2(0, -0.025), c + Vector2(0.03, 0.02)], 0.0025, "ink")
	for road: Array in [[Vector2(0, -0.38), Vector2(-0.12, -0.2), Vector2(-0.3, -0.05), Vector2(-0.35, 0.2)], [Vector2(0, -0.38), Vector2(0.1, -0.1), Vector2(0.55, 0.05), Vector2(0.75, 0.25)]]:
		for k in road.size() - 1:
			for d in 5:
				var p0: Vector2 = road[k].lerp(road[k + 1], d / 5.0)
				pen.call([p0, p0.lerp(road[k + 1], 0.12)], 0.003, "cloth_red")
	for k in 5:      # turned markers standing where the parties are
		var at := Vector3(-0.72 + k * 0.36, 0.922, 0.12 + 0.13 * sin(k * 2.2))
		J.turned(t, at, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.028, 0.012), Vector2(0.012, 0.025), Vector2(0.009, 0.06), Vector2(0.018, 0.068), Vector2(0.019, 0.085), Vector2(0, 0.102)], 10, "brass" if k % 2 else "wood")


static func bench(tm: TownMesh, pos: Vector3, yaw: float, length: float = 2.0) -> void:
	_at(tm, pos, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	J.stamp(tm, "bench/%.2f/%d" % [length, n % 2], Transform3D(Basis(Vector3.UP, PI * (n / 2 % 2)), Vector3.ZERO), n, _draw_bench.bind(length, n % 2))
	tm.add_shape(TownMesh.box_shape(Vector3(length, 0.49, 0.42)), Transform3D(Basis(), Vector3(0, 0.245, 0)), "wood")
	tm.pop()


## Half a log, flat side up, on splayed legs; or a plank between two shaped
## ends. The seat is at 0.49 m.
static func _draw_bench(t: TownMesh, length: float, style: int) -> void:
	var hl := length * 0.5
	if style == 0:
		var edge := PackedVector2Array()
		var steps := roundi(length / 0.22)
		for sz: float in [-1.0, 1.0]:
			for k in steps + 1:
				var x := (-hl + length * k / steps) * -sz
				edge.append(Vector2(x, sz * (0.205 + 0.012 * sin(x * 5.1 + sz) + 0.007 * sin(x * 13.0))))
		J.slab(t, edge, 0.4, 0.49, "wood", 3, 0.02)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				J.beam(t, Vector3(sx * (hl - 0.14), 0, sz * 0.2), Vector3(sx * (hl - 0.27), 0.42, sz * 0.12), 0.06, 0.06, "wood_dark", 6 + int(sx + sz * 3.0), {"taper": 1.2, "parts": 2, "arris": 0.014})
		return
	J.plank(t, Vector3(0, 0.462, 0), Vector3(length, 0.056, 0.4), "wood", 9, {"arris": 0.016})
	J.plank(t, Vector3(0, 0.375, 0), Vector3(length - 0.3, 0.1, 0.035), "wood_dark", 10)
	for sx: float in [-1.0, 1.0]:
		t.push(Transform3D(ON_EDGE, Vector3(sx * (hl - 0.2), 0, 0)))
		J.slab(t, PackedVector2Array([Vector2(-0.19, 0), Vector2(-0.075, 0), Vector2(-0.05, 0.05), Vector2(0.05, 0.05), Vector2(0.075, 0), Vector2(0.19, 0), Vector2(0.15, 0.14), Vector2(0.15, 0.3), Vector2(0.18, 0.435), Vector2(-0.18, 0.435), Vector2(-0.15, 0.3), Vector2(-0.15, 0.14)]),
			-0.03, 0.03, "wood_dark", 11, 0.007)
		t.pop()


static func pew(tm: TownMesh, pos: Vector3, yaw: float, length: float = 3.0, wood := "wood", dark := "wood_dark") -> void:
	_at(tm, pos, yaw)
	J.stamp(tm, "pew/%.2f/%s" % [length, wood], Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), _draw_pew.bind(length, wood, dark))
	tm.add_shape(TownMesh.box_shape(Vector3(length, 0.49, 0.45)), Transform3D(Basis(), Vector3(0, 0.245, 0)), "wood")
	tm.pop()


static func _draw_pew(t: TownMesh, length: float, wood: String, dark: String) -> void:
	var hl := length * 0.5
	J.plank(t, Vector3(0, 0.462, 0.0), Vector3(length - 0.04, 0.05, 0.42), wood, 3, {"arris": 0.014})
	J.plank(t, Vector3(0, 0.38, 0.1), Vector3(length - 0.08, 0.11, 0.03), dark, 4)
	for k in 3:
		var y := 0.6 + k * 0.165
		J.beam(t, Vector3(-hl + 0.03, y, -0.215 - (y - 0.6) * 0.15), Vector3(hl - 0.03, y, -0.215 - (y - 0.6) * 0.15), 0.022, 0.16, dark, 5 + k, {"arris": 0.006})
	J.plank(t, Vector3(0, 1.03, -0.275), Vector3(length, 0.05, 0.075), dark, 9, {"arris": 0.014})
	J.plank(t, Vector3(0, 0.72, -0.31), Vector3(length - 0.1, 0.03, 0.12), wood, 10)      # for the books of the row behind
	for sx: float in [-1.0, 1.0]:
		t.push(Transform3D(ON_EDGE, Vector3(sx * hl, 0, 0)))
		J.slab(t, PackedVector2Array([Vector2(-0.29, 0), Vector2(0.25, 0), Vector2(0.25, 0.08), Vector2(0.215, 0.16), Vector2(0.215, 0.42), Vector2(0.255, 0.52), Vector2(0.24, 0.6), Vector2(0.17, 0.645), Vector2(0.06, 0.64), Vector2(-0.06, 0.68), Vector2(-0.14, 0.78), Vector2(-0.17, 0.95),
			Vector2(-0.155, 1.06), Vector2(-0.2, 1.13), Vector2(-0.27, 1.15), Vector2(-0.33, 1.1), Vector2(-0.335, 1.02), Vector2(-0.3, 0.9), Vector2(-0.265, 0.6), Vector2(-0.25, 0.1)]),
			-0.03, 0.03, wood, 12 + int(sx), 0.008)
		t.pop()


static func lantern(tm: TownMesh, pos: Vector3, glow: String = "lantern", s: float = 1.0) -> void:
	## A small hanging lantern: blown glass in a cage of bent iron under a
	## beaten hood. pos is where it hangs from.
	_hoop(tm, pos + Vector3(0, -0.035 * s, 0), 0.034 * s, 0.007 * s, true)
	tm.lathe(pos + Vector3(0, -0.205 * s, 0), [Vector2(0.06 * s, 0.015 * s), Vector2(0.138 * s, -0.022 * s), Vector2(0.146 * s, -0.012 * s), Vector2(0.112 * s, 0.022 * s), Vector2(0.066 * s, 0.05 * s),
		Vector2(0.046 * s, 0.085 * s), Vector2(0.056 * s, 0.095 * s), Vector2(0.04 * s, 0.118 * s), Vector2(0.012 * s, 0.135 * s), Vector2(0, 0.137 * s)], 14, "iron")
	var glass: Array[Vector2] = [Vector2(0.062, 0), Vector2(0.092, 0.04), Vector2(0.108, 0.1), Vector2(0.110, 0.16), Vector2(0.097, 0.225), Vector2(0.074, 0.275), Vector2(0.064, 0.305)]
	var foot := pos + Vector3(0, -0.5 * s, 0)
	var prof := []
	for g in glass:
		prof.append(g * s)
	tm.lathe(foot, prof, 16, glow)
	for k in 6:
		var a := TAU * k / 6.0
		var pts := []
		var rad := []
		for g in glass:
			pts.append(foot + Vector3(cos(a) * (g.x + 0.007) * s, g.y * s, sin(a) * (g.x + 0.007) * s))
			rad.append(0.0065 * s)
		tm.tube(pts, rad, "iron", 4)
	_hoop(tm, foot + Vector3(0, 0.13 * s, 0), 0.117 * s, 0.007 * s, false)
	tm.lathe(foot, [Vector2(0, -0.085 * s), Vector2(0.014 * s, -0.075 * s), Vector2(0.01 * s, -0.056 * s), Vector2(0.05 * s, -0.04 * s), Vector2(0.1 * s, -0.022 * s), Vector2(0.11 * s, -0.005 * s),
		Vector2(0.096 * s, 0.012 * s), Vector2(0.05 * s, 0.014 * s)], 14, "iron")


## A ring of bent iron rod, standing up or lying flat.
static func _hoop(tm: TownMesh, c: Vector3, r: float, thick: float, upright: bool) -> void:
	var pts := []
	var rad := []
	for k in 13:
		var a := TAU * k / 12.0
		pts.append(c + (Vector3(cos(a) * r, sin(a) * r, 0) if upright else Vector3(cos(a) * r, 0, sin(a) * r)))
		rad.append(thick)
	tm.tube(pts, rad, "iron", 4)
