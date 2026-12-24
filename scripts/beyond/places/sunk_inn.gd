extends "res://scripts/beyond/places/stead.gd"
## The Inn Under the Dune: a caravan inn of mud and stone with a yard, an arcade and a
## gate tower, half of it gone under the sand. One window is lit, one table is laid.

const OUT := 10.5        # half the length of a side
const YARD := 6.4        # half the length of the yard
const H := 4.3

var _book := Vector3.ZERO
var _read := false


func tint() -> Dictionary:
	return {"stone_a": Color(0.70, 0.55, 0.40), "stone_b": Color(0.58, 0.43, 0.31), "stone_c": Color(0.78, 0.66, 0.50), "moss_color": Color(0.74, 0.64, 0.48)}


func draw() -> void:
	var y := k._span(Vector3.ZERO, 21, 21).y + 0.05
	var low := y      # the lowest sand along its walls: they are built down to it, so no corner hangs in the air
	for i in 22:
		var e := -OUT + i
		for q: Vector2 in [Vector2(e, OUT), Vector2(e, -OUT), Vector2(OUT, e), Vector2(-OUT, e)]:
			low = minf(low, k._g(q.x, q.y))
	var deep := minf(-1.6, low - y - 0.7)
	k.into(Vector3(0, y, 0))
	var stone_key := "stone_sand_cut"
	var gate := 3.9      # the gate tower's half width
	# four ranges round a yard: rough stone to the height of a camel, plaster above it, shed in places
	var sides := [[Vector3(-OUT, 0, OUT), Vector3(-gate + 1.0, 0, OUT)], [Vector3(gate - 1.0, 0, OUT), Vector3(OUT, 0, OUT)], [Vector3(OUT, 0, OUT), Vector3(OUT, 0, -OUT)], [Vector3(OUT, 0, -OUT), Vector3(-OUT, 0, -OUT)], [Vector3(-OUT, 0, -OUT), Vector3(-OUT, 0, OUT)]]
	for s: Array in sides:
		var a: Vector3 = s[0]
		var b: Vector3 = s[1]
		var l := a.distance_to(b)
		k.lay(l, Kit.along(a, b), 1.0, func(u: float) -> float: return 1.45 + 0.35 * sin(u * 0.9 + a.x) + 0.2 * sin(u * 2.3), [], {"key": stone_key, "foot": deep, "course": 0.60, "longest": 2.1, "plinth": false})
	var mass := [[Vector3(0, 0, -(OUT + YARD) * 0.5 - 0.6), Vector3(OUT * 2.0, H, OUT - YARD - 1.2)], [Vector3((OUT + YARD) * 0.5 + 0.6, 0, 0), Vector3(OUT - YARD - 1.2, H, OUT * 2.0)], [Vector3(-(OUT + YARD) * 0.5 - 0.6, 0, 0), Vector3(OUT - YARD - 1.2, H, OUT * 2.0)],
		[Vector3(-(OUT + gate) * 0.5, 0, (OUT + YARD) * 0.5 + 0.6), Vector3(OUT - gate, H, OUT - YARD - 1.2)], [Vector3((OUT + gate) * 0.5, 0, (OUT + YARD) * 0.5 + 0.6), Vector3(OUT - gate, H, OUT - YARD - 1.2)]]
	for m: Array in mass:
		_mud(m[0], m[1])
	# the arcade: piers and arches of cut stone all round the yard, a walk behind them in the shade
	for i in 4:
		var turn := i * 90.0
		k.into(Vector3.ZERO, turn)
		var holes := []
		for j in 4:
			if i == 0 and (j == 1 or j == 2):
				continue
			holes.append([YARD - 4.6 + j * 3.07, 1.15, -1.0, 1.75, true])
		if i == 0:
			holes.append([YARD, 1.9, -1.0, 1.9, true])
		k.lay(YARD * 2.0, Kit.along(Vector3(-YARD, 0, YARD), Vector3(YARD, 0, YARD)), 0.6, H - 0.35, holes, {"key": stone_key, "course": 0.56, "foot": -0.5, "plinth": false})
		k.tm.box(Vector3(0, H - 0.25, YARD + 0.7), Vector3(YARD * 2.0 + 2.6, 0.22, 2.2), "limewash_ochre", Vector3.ZERO, false)
		k.tm.box(Vector3(0, H + 0.1, YARD - 0.18), Vector3(YARD * 2.0 + 0.7, 0.5, 0.42), "limewash_ochre", Vector3.ZERO, false)
		for j in 15:      # beam ends
			k.pole(Vector3(-YARD + 0.4 + j * 0.90, H - 0.42, YARD + 0.4), Vector3(-YARD + 0.4 + j * 0.90, H - 0.40, YARD - 0.72 - 0.12 * (j % 3)), 0.085, 0.08, "timber_old", null, 7, 0.0)
		# doors of the guest rooms, back in the shade, each with its own colour
		for j in 3 if i != 0 else 0:
			var x := -3.6 + j * 3.6
			k.tm.push(Transform3D(Basis(Vector3.UP, PI), Vector3(x, 0.05, YARD + 1.52)))
			k.boarding(-0.55, 0.55, 0.0, 2.05, 0.0, ["shutter_slate", "shutter_clay", "shutter_moss", "boards_blue", "shutter_bare"][(i * 3 + j) % 5], [], 0.0)
			k.board(Vector3(-0.8, 2.15, 0.02), Vector3(0.8, 2.15, 0.02), 0.22, 0.16, Vector3(0, 0, 1), "timber_old")
			k.fine.tube([Vector3(0.3, 1.0, 0.07), Vector3(0.36, 1.08, 0.09), Vector3(0.42, 1.0, 0.07)], [0.014, 0.014, 0.014], "iron", 4)
			k.tm.pop()
		k.out()
	# upstairs on the far side: a gallery, the one good room, and the lamp somebody lit in it
	_mud(Vector3(1.6, H, -(OUT + YARD) * 0.5 - 0.4), Vector3(9.5, 3.1, 3.6))
	k._decking(-3.4, 6.6, H + 0.18, -YARD - 1.4, -YARD + 0.3, "boards_grey", 0.05)
	for j in 5:
		k.pole(Vector3(-3.1 + j * 2.35, H + 0.1, -YARD + 0.15), Vector3(-3.1 + j * 2.35, H + 2.7, -YARD + 0.1), 0.09, 0.08, "timber_old", null, 8)
		if j < 4:
			for e in 6:
				k.pole(Vector3(-2.75 + j * 2.35 + e * 0.33, H + 0.2, -YARD + 0.15), Vector3(-2.75 + j * 2.35 + e * 0.33, H + 1.05, -YARD + 0.15), 0.03, 0.03, "timber_old", null, 5, 0.0)
	k.pole(Vector3(-3.2, H + 1.08, -YARD + 0.15), Vector3(6.4, H + 1.08, -YARD + 0.15), 0.06, 0.06, "timber_old", null, 7, 0.0)
	k.pole(Vector3(-3.4, H + 2.72, -YARD + 0.1), Vector3(6.6, H + 2.72, -YARD + 0.1), 0.09, 0.09, "timber_old", null, 7, 0.0)
	for j in 34:      # reeds for a roof, a few gone
		if j % 9 != 4:
			k.pole(Vector3(-3.4 + j * 0.3, H + 2.82, -YARD + 0.5), Vector3(-3.4 + j * 0.3, H + 3.12, -YARD - 1.7), 0.06, 0.05, "straw", null, 5, 0.01)
	k.tm.push(Transform3D(Basis(), Vector3(1.0, H + 0.22, -YARD - 1.55)))
	k._door_and_panes(1.9, [-0.6, 4.2], 0.12, 0.2, true, "shutter_slate", "boards_blue")
	k.tm.pop()
	k.lights.append([Vector3(0.4, y + H + 1.7, -YARD - 0.4), Color(1.0, 0.70, 0.38), 7.0, 2.2])
	# the stair up to it, along the west range
	var steps := 18
	for i in steps:
		var t := (i + 0.5) / steps
		var h := (H + 0.2) * (i + 1.0) / steps
		k.tm.box(Vector3(-YARD + 0.95, h * 0.5 - 0.25, lerpf(2.2, -YARD + 1.0, t)), Vector3(1.25, h + 0.5, (YARD + 1.2) / steps + 0.01), "limewash_ochre", Vector3.ZERO, false)
		k.stones.put("flat", Vector3(-YARD + 0.95, y + h + 0.02, lerpf(2.2, -YARD + 1.0, t)), Vector3(1.35, 0.12, 0.42), Kit.Loose.turned(0, 0, 0), 0.0, 0.3)
	var ramp := PackedVector3Array([Vector3(-YARD + 0.3, 0, 2.5), Vector3(-YARD + 1.6, 0, 2.5), Vector3(-YARD + 1.6, H + 0.25, -YARD + 1.0), Vector3(-YARD + 0.3, 0, 2.5), Vector3(-YARD + 1.6, H + 0.25, -YARD + 1.0), Vector3(-YARD + 0.3, H + 0.25, -YARD + 1.0)])
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(ramp)
	k.tm.add_shape(sh, Transform3D.IDENTITY, "stone")
	k._box_shape(Vector3(1.2, H + 0.1, -YARD - 0.6), Vector3(12.0, 0.2, 2.2), "wood")
	k._box_shape(Vector3(-YARD + 0.4, H + 0.1, -YARD + 0.4), Vector3(2.4, 0.2, 2.2), "wood")
	k._decking(-YARD - 0.6, -3.35, H + 0.18, -YARD - 1.4, -YARD + 1.0, "boards_grey", 0.03)
	# the gate tower
	_tower(gate)
	# the yard: a dry basin, a dead tree with a lamp in it, the table that is laid for one
	k.lay(TAU * 1.5, Kit.round_about(Vector3(2.0, 0, 0.6), 1.5), 0.45, 0.72, [], {"key": stone_key, "bend": 1.5, "course": 0.34, "foot": -0.4, "plinth": false})
	k.tm.lathe(Vector3(2.0, 0, 0.6), [Vector2(1.32, 0.38), Vector2(0.7, 0.50), Vector2(0, 0.55)], 18, "dune_drift")
	k.tm.lathe(Vector3(2.0, 0, 0.6), [Vector2(0.34, 0.3), Vector2(0.24, 0.5), Vector2(0.20, 1.1), Vector2(0.30, 1.3), Vector2(0.52, 1.42), Vector2(0.55, 1.5), Vector2(0.40, 1.48), Vector2(0, 1.40)], 14, "stone_sand")
	var tree := Vector3(-2.6, 0, 1.0)
	k.trunk(tree - Vector3(0, 0.6, 0), tree + Vector3(0.35, 2.5, 0.1), 0.30, 0.7)
	for q: Array in [[Vector3(0.35, 2.4, 0.1), Vector3(1.9, 4.2, 0.5), 0.17], [Vector3(0.3, 2.3, 0.1), Vector3(-1.2, 4.4, -0.4), 0.18], [Vector3(1.1, 3.3, 0.3), Vector3(1.5, 4.9, -0.7), 0.09], [Vector3(-0.5, 3.4, -0.1), Vector3(-0.2, 5.3, 0.6), 0.09], [Vector3(-0.8, 3.8, -0.25), Vector3(-2.3, 4.6, 0.3), 0.08], [Vector3(1.4, 3.7, 0.35), Vector3(2.7, 4.3, 1.2), 0.07]]:
		k.pole(tree + (q[0] as Vector3), tree + (q[1] as Vector3), q[2], float(q[2]) * 0.35, "great_bark", null, 7, 0.09)
	TownFurniture.lantern(k.tm, tree + Vector3(1.55, 3.7, 0.4), "lantern", 1.5)
	k.lights.append([tree + Vector3(1.4, 2.7 + y, 0.6), Color(1.0, 0.70, 0.40), 7.0, 1.8])
	TownFurniture.table(k.fine, tree + Vector3(1.5, 0, 0.6), 20.0, Vector2(1.5, 0.9), false, rng)
	TownFurniture.chair(k.fine, tree + Vector3(1.75, 0, 1.45), 200.0)
	Kit.TownWares.plate(k.fine, tree + Vector3(1.7, 0.80, 0.85), "bread", rng)
	Kit.TownWares.goblet(k.fine, tree + Vector3(1.35, 0.80, 0.75), "copper")
	Kit.TownWares.candle(k.fine, tree + Vector3(1.1, 0.80, 0.45))
	Kit.TownWares.ledger(k.fine, tree + Vector3(1.75, 0.80, 0.35), 20.0, rng)
	_book = k.here(tree + Vector3(1.6, 0.8, 0.6))
	# saddles that nobody came back for, jars to the roof, a rug hung out and forgotten
	for i in 3:
		Kit.TownWares.saddle(k.fine, Vector3(-YARD + 0.7 - 1.2, 0.0, 3.0 + i * 1.2), 90.0)
	for i in 11:
		Kit.TownWares.jar(k.fine, Vector3(3.4 + (i % 4) * 0.62, 0.0, YARD + 0.6 + (i / 4) * 0.55), "clay", rng.randf_range(1.2, 2.3), i % 3 == 0)
	k.rag(Vector3(4.2, H + 1.05, -YARD + 0.2), Vector3(5.8, H + 1.05, -YARD + 0.2), 2.3, "rug_red", 0.05)
	k.rag(Vector3(-1.6, H + 1.05, -YARD + 0.2), Vector3(-0.4, H + 1.05, -YARD + 0.2), 1.7, "cloth_stripe", 0.05)
	k.out()
	# and the dune: over the north-east corner up to the roof, down into the yard, out through an arch
	k.drift(Vector3(OUT + 0.5, 0, -OUT + 1.0), 20.0, 15.0, 38.0, func(u: float, v: float) -> float: return 6.4 * exp(-(u * u * 3.2 + v * v * 4.2)) + 0.25 * sin(u * 26.0 + v * 6.0) * exp(-(u * u + v * v) * 3.0), "dune_drift", 34)
	k.drift(Vector3(OUT + 1.5, 0, OUT - 0.5), 13.0, 11.0, -32.0, func(u: float, v: float) -> float: return 5.2 * exp(-(u * u * 3.4 + v * v * 4.0)) + 0.18 * sin(u * 22.0 + v * 7.0) * exp(-(u * u + v * v) * 3.0), "dune_drift", 28)
	k.drift(Vector3(3.6, 0, -3.2), 5.4, 4.6, 30.0, func(u: float, v: float) -> float: return y + 1.7 * exp(-((u - 0.4) * (u - 0.4) + (v + 0.4) * (v + 0.4)) * 2.2) - 0.25, "dune_drift", 20)
	k.drift(Vector3(-OUT - 1.0, 0, 3.0), 4.0, 9.0, 4.0, func(u: float, v: float) -> float: return 1.5 * exp(-(u * u * 2.0 + v * v * 2.4)), "dune_drift", 20)
	for q: Array in [[Vector3(-OUT - 1.5, 0, -4.0), 9.0, 14.0, 6.0, 0.8], [Vector3(-3.0, 0, -OUT - 1.5), 15.0, 8.5, -5.0, 0.8], [Vector3(-OUT - 0.5, 0, OUT + 0.5), 10.0, 8.5, 40.0, 0.8]]:      # sand blown up against what stands clear
		var gap := maxf(0.0, y - k._g(q[0].x, q[0].z))
		k.drift(q[0], q[1], q[2], q[3], func(u: float, v: float) -> float: return (gap * 0.62 + 0.55) * exp(-(u * u * 2.6 + v * v * 2.6)) * (1.0 + float(q[4]) * 0.3 * sin(u * 5.0 + v * 4.0)), "dune_drift", 24)
	k.stones.heap(Vector2(-14.0, 9.0), 2.6, 18, 0.9, 0.3, 0.05)
	k.stones.pave(range(12).map(func(i: int) -> Vector2: return Vector2(0.6 * sin(i * 0.5), 13.5 + i * 1.15)), func(_t: float) -> float: return 3.0, func(t: float) -> float: return 0.25 + 0.55 * t)


## A block of mud brick under old plaster: walls that lean in a little, a soft edge along the
## roof, patches where the plaster has let go of the bricks, beam ends, spouts.
func _mud(c: Vector3, s: Vector3) -> void:
	var hx := s.x * 0.5
	var hz := s.z * 0.5
	var ring := func(y: float, by: float) -> Array:
		return [Vector3(c.x - hx - by, c.y + y, c.z - hz - by), Vector3(c.x + hx + by, c.y + y, c.z - hz - by), Vector3(c.x + hx + by, c.y + y, c.z + hz + by), Vector3(c.x - hx - by, c.y + y, c.z + hz + by)]
	var rows := [ring.call(-0.8, 0.16), ring.call(0.9, 0.08), ring.call(s.y * 0.6, 0.0), ring.call(s.y + 0.25, -0.05), ring.call(s.y + 0.42, -0.14), ring.call(s.y + 0.42, -0.42), ring.call(s.y + 0.05, -0.46)]
	for i in rows.size() - 1:
		for e in 4:
			var a: Vector3 = rows[i][e]
			var b: Vector3 = rows[i][(e + 1) % 4]
			var d: Vector3 = rows[i + 1][(e + 1) % 4]
			var f: Vector3 = rows[i + 1][e]
			var n := (b - a).cross(f - a).normalized()
			var out_ := ((a + b) * 0.5 - c) * Vector3(1, 0, 1)
			if (i < 4 and n.dot(out_) < 0.0) or (i == 5 and n.dot(out_) > 0.0) or (i == 4 and n.y < 0.0):
				n = -n
			k.tm.quad(a, b, d, f, "limewash_ochre", [], [n, n, n, n])
	k.tm.box(Vector3(c.x, c.y + s.y, c.z), Vector3(s.x - 0.6, 0.12, s.z - 0.6), "dune_drift", Vector3.ZERO, false)
	k._box_shape(Vector3(c.x, c.y + s.y * 0.5, c.z), s, "stone")
	# beams that come through, two spouts
	for sg: float in [-1.0, 1.0]:
		var long := s.x > s.z
		var n := int((s.x if long else s.z) / 1.1)
		for i in n:
			var u := ((i + 0.5) / n - 0.5) * (s.x if long else s.z)
			var p := Vector3(u, 0, sg * hz) if long else Vector3(sg * hx, 0, u)
			var o := Vector3(0, 0, sg) if long else Vector3(sg, 0, 0)
			if c.y < 1.0 and p.length() > 0.0 and (c + p + o).length() < c.length():
				continue      # (the side to the yard has the arcade)
			k.pole(c + p + Vector3(0, s.y - 0.45, 0) - o * 0.2, c + p + Vector3(0, s.y - 0.44, 0) + o * rng.randf_range(0.3, 0.55), 0.09, 0.085, "timber_old", null, 7, 0.0)
	for i in 4:      # bricks showing
		var long := s.x > s.z
		var u := rng.randf_range(-0.42, 0.42) * (s.x if long else s.z)
		var sg := signf(c.z if long else c.x)
		var o := Vector3(0, 0, sg) if long else Vector3(sg, 0, 0)
		var x := Vector3.RIGHT if long else Vector3.BACK
		var at0 := c + (Vector3(u, 0, sg * (hz + 0.02)) if long else Vector3(sg * (hx + 0.02), 0, u)) + Vector3(0, rng.randf_range(1.9, s.y - 0.9), 0)
		for r in 4:
			for q in 5:
				var off := Vector2((q - 2 + 0.5 * (r % 2)) * 0.36, (r - 1.5) * 0.19)
				if off.length() + rng.randf() * 0.25 > 0.72:
					continue
				k.tm.push(Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), at0 + x * off.x + Vector3(0, off.y, 0) - o * 0.02))
				k.tm.box(Vector3.ZERO, Vector3(0.34, 0.165, 0.10), "brick", Vector3.ZERO, false)
				k.tm.pop()


func _tower(gate: float) -> void:
	var key := "stone_sand_cut"
	var z := OUT + 0.2
	var tall := 9.6
	k.lay(gate * 2.0, Kit.along(Vector3(-gate, 0, z + 1.0), Vector3(gate, 0, z + 1.0)), 1.0, 5.6, [[gate, 1.75, -1.6, 2.3, true]], {"key": key, "course": 0.62, "foot": -1.6, "plinth": true})
	k.lay(gate * 2.0, Kit.along(Vector3(gate, 0, YARD + 1.1), Vector3(-gate, 0, YARD + 1.1)), 0.8, 5.6, [[gate, 1.75, -1.6, 2.3, true]], {"key": key, "course": 0.62, "foot": -1.0, "plinth": false})
	for sx: float in [-1.0, 1.0]:      # the walls of the passage, solid behind
		k.tm.box(Vector3(sx * (gate + 1.85) * 0.5, 2.3, (z + YARD + 1.4) * 0.5), Vector3(gate - 1.85, 6.4, z - YARD - 0.6), "limewash_ochre", Vector3.ZERO, false)
		k._box_shape(Vector3(sx * (gate + 1.85) * 0.5, 2.3, (z + YARD + 1.4) * 0.5), Vector3(gate - 1.85, 6.4, z - YARD), "stone")
		k.lay(z - YARD + 0.3, Kit.along(Vector3(sx * (gate - 0.1), 0, z + 1.0 if sx > 0 else YARD + 0.9), Vector3(sx * (gate - 0.1), 0, YARD + 0.9 if sx > 0 else z + 1.0)), 0.6, 5.6, [], {"key": key, "course": 0.62, "foot": -1.0, "plinth": false})
	k.tm.box(Vector3(0, 4.75, (z + YARD + 1.6) * 0.5), Vector3(3.8, 1.5, z - YARD - 0.7), "timber_old", Vector3.ZERO, false)
	_mud(Vector3(0, 5.5, (z + YARD + 1.9) * 0.5), Vector3(gate * 2.0 - 0.3, tall - 5.6, z - YARD - 0.2))
	# a dovecote's worth of holes in the head of it, a crown of stepped teeth, a lattice window
	for i in 5:
		for j in 2:
			k.tm.box(Vector3(-2.4 + i * 1.2, 8.3 + j * 0.62 - 0.4, z + 0.99), Vector3(0.30, 0.34, 0.10), "ancient_dark", Vector3.ZERO, false)
			k.tm.box(Vector3(-2.4 + i * 1.2, 8.08 + j * 0.62 - 0.4, z + 1.10), Vector3(0.40, 0.06, 0.26), "timber_old", Vector3.ZERO, false)
	for i in 4:
		for q: Array in [[Vector3(-gate + 0.7 + i * 2.13, 0, z + 0.7), 0.0], [Vector3(-gate + 0.7 + i * 2.13, 0, YARD + 1.5), 0.0]]:
			for s in 3:
				k.tm.box((q[0] as Vector3) + Vector3(0, tall + 0.35 + s * 0.30, 0), Vector3(1.2 - s * 0.36, 0.32, 0.36), "limewash_ochre", Vector3.ZERO, false)
	# the sign of the house: a camel's bell as big as a bucket, and doors that sand holds open
	k.pole(Vector3(-0.9, 5.6, z + 1.2), Vector3(-0.9, 5.75, z + 2.7), 0.09, 0.07, "timber_old", null, 7)
	k.chain([Vector3(-0.9, 5.65, z + 2.5), Vector3(-0.9, 5.0, z + 2.5)], 0.16, 0.09, 0.016, "iron_rust")
	k.tm.lathe(Vector3(-0.9, 4.2, z + 2.5), [Vector2(0.34, 0), Vector2(0.30, 0.2), Vector2(0.24, 0.6), Vector2(0.12, 0.78), Vector2(0, 0.8)], 14, "copper_old")
	for sx: float in [-1.0, 1.0]:
		k.tm.push(Transform3D(Basis(Vector3.UP, sx * 1.25), Vector3(sx * 1.72, 0, z + 0.4)))
		k.boarding(-sx * 1.65 if sx > 0 else 0.0, 0.0 if sx > 0 else 1.65, -0.2, 3.3, 0.0, "boards_blue", [], 0.03)
		k.tm.pop()


func dress() -> void:
	use_spot(_book, 2.2, func() -> String: return "Read the guest book", func() -> void:
		sound("page", _book)
		if _read:
			say("\"Room at the top of the stair. Bed made up. Lamp lit. One guest expected.\"", 6.0)
			return
		_read = true
		say("Four hundred years of names, all in the same hand. Under today's date: \"One guest, on foot, from the Wall. Will be hungry.\" The bread is warm.", 9.0))
	chest(Vector3(5.6, k._span(Vector3.ZERO, 21, 21).y + 0.05 + H + 0.3, -YARD - 0.9), 3, 0.0)
