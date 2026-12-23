@tool
extends RefCounted
## Things found only in the upper rooms of the town (upper_rooms.gd): a
## wardrobe, a telescope, clocks, cages, a cat's own tree. Each is drawn in the
## caller's frame, its back to the wall at z 0 unless it says otherwise.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Char := preload("res://scripts/outpost/town/town_character.gd")
const Art := preload("res://scripts/outpost/town/room_art.gd")


## 1.2 wide, 2 m tall: two panelled doors under a moulding, one of them never quite shut.
static func wardrobe(tm: TownMesh, n: int) -> void:
	J.stamp(tm, "wardrobe/%d" % (n % 2), Transform3D.IDENTITY, n, func(t: TownMesh) -> void:
		for sx: float in [-1.0, 1.0]:
			J.plank(t, Vector3(sx * 0.56, 1.0, 0.27), Vector3(0.05, 1.9, 0.5), "wood_dark", 3 + int(sx), {"arris": 0.012})
			J.turned(t, Vector3(sx * 0.52, 0, 0.47), [Vector2(0, 0), Vector2(0.045, 0.01), Vector2(0.055, 0.05), Vector2(0.035, 0.09), Vector2(0, 0.09)], 10, "wood_dark")
		J.plank(t, Vector3(0, 0.12, 0.27), Vector3(1.14, 0.1, 0.52), "wood_dark", 7)
		J.plank(t, Vector3(0, 1.95, 0.28), Vector3(1.24, 0.07, 0.6), "wood_dark", 8, {"arris": 0.02})
		J.plank(t, Vector3(0, 2.01, 0.27), Vector3(1.16, 0.05, 0.54), "wood_dark", 9, {"arris": 0.02})
		J.plank(t, Vector3(0, 1.04, 0.03), Vector3(1.1, 1.76, 0.03), "wood_dark", 10)
		for sx: float in [-1.0, 1.0]:
			t.push(Transform3D(Basis(Vector3.UP, 0.0 if sx < 0.0 or n % 2 else 0.12), Vector3(sx * 0.54, 0, 0.5)))
			var c := -sx * 0.265
			J.plank(t, Vector3(c, 1.04, 0), Vector3(0.52, 1.74, 0.03), "wood", 12 + int(sx), {"arris": 0.008})
			for y: float in [0.56, 1.42]:
				for e: float in [-1.0, 1.0]:
					J.plank(t, Vector3(c + e * 0.2, y, 0.02), Vector3(0.06, 0.72, 0.022), "wood_dark", 15 + int(y * 3.0 + e))
					J.plank(t, Vector3(c, y + e * 0.36, 0.02), Vector3(0.46, 0.06, 0.022), "wood_dark", 18 + int(y * 3.0 + e))
			J.turned_flat(t, Vector3(-sx * 0.49, 1.0, 0.03), 0.02, 0.03, "brass")
			t.pop())
	tm.tall.append(tm.xf * Vector3(0, 1.1, 0))
	tm.add_shape(TownMesh.box_shape(Vector3(1.2, 2.0, 0.55)), Transform3D(Basis(), Vector3(0, 1.0, 0.28)), "wood")


## A reading glass on a jointed brass arm, its foot at the origin.
static func lens(tm: TownMesh, p: Vector3) -> void:
	tm.push_at(p)
	J.turned(tm, Vector3.ZERO, [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.062, 0.012), Vector2(0.015, 0.024), Vector2(0.01, 0.03)], 12, "brass")
	tm.tube([Vector3(0, 0.02, 0), Vector3(0, 0.2, 0), Vector3(-0.06, 0.28, 0.02), Vector3(-0.15, 0.27, 0.05)], [0.007, 0.006, 0.006, 0.006], "brass", 6)
	tm.push(Transform3D(Basis(Vector3.BACK, 0.35), Vector3(-0.23, 0.245, 0.06)))
	tm.lathe(Vector3.ZERO, [Vector2(0.078, -0.007), Vector2(0.09, -0.007), Vector2(0.09, 0.007), Vector2(0.078, 0.007), Vector2(0.078, -0.007)], 20, "brass")
	tm.lathe(Vector3.ZERO, [Vector2(0.079, -0.001), Vector2(0, 0.005)], 16, "glass_clear")
	tm.pop()
	tm.pop()


## The long poles that reach the street lamps: a wick on one, a snuffer on the other, a hook on the third.
static func lamp_poles(tm: TownMesh) -> void:
	for k in 3:
		var foot := Vector3(-0.35 + k * 0.33, 0, 0.42)
		var tip := Vector3(-0.28 + k * 0.28, 2.35 - 0.12 * k, 0.05)
		tm.tube([foot, foot.lerp(tip, 0.5) + Vector3(0.008, 0, 0), tip], [0.018, 0.02, 0.015], "wood", 7)
		var d := (tip - foot).normalized()
		match k:
			0: tm.tube([tip - d * 0.02, tip + d * 0.1, tip + d * 0.14 + Vector3(0.05, 0, 0)], [0.012, 0.012, 0.02], "brass", 6)
			1:
				tm.push(Transform3D(Basis(Vector3.RIGHT, PI), tip + d * 0.02))
				tm.lathe(Vector3.ZERO, [Vector2(0.055, 0), Vector2(0.05, -0.02), Vector2(0.012, -0.12), Vector2(0, -0.13)], 10, "brass")
				tm.pop()
			2: tm.tube([tip, tip + d * 0.12, tip + d * 0.16 + Vector3(0.05, 0, 0), tip + d * 0.1 + Vector3(0.08, 0, 0)], [0.009, 0.009, 0.008, 0.006], "iron", 5)


## Split logs stacked against the wall between two stakes.
static func log_stack(tm: TownMesh, wide: float) -> void:
	J.stamp(tm, "log_stack/%.1f" % wide, Transform3D.IDENTITY, 3, func(t: TownMesh) -> void:
		var r := J.dice(77)
		var n := int(wide / 0.17)
		for row in 5:
			for k in n - row % 2:
				var x := -wide * 0.5 + 0.1 + (k + 0.5 * (row % 2)) * wide / n
				var y := 0.075 + row * 0.128
				var rad := r.randf_range(0.062, 0.078)
				var z := r.randf_range(-0.02, 0.03)
				t.tube([Vector3(x, y, 0.06 + z), Vector3(x + 0.01, y + 0.004, 0.27), Vector3(x, y, 0.48 + z)], [rad, rad * 1.04, rad * 0.97], "bark", 8)
				t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y, 0.481 + z)))
				t.lathe(Vector3.ZERO, [Vector2(rad * 0.92, 0), Vector2(0, 0.004)], 8, "wood")
				t.pop()
		for sx: float in [-1.0, 1.0]:
			J.beam(t, Vector3(sx * (wide * 0.5 + 0.03), 0, 0.27), Vector3(sx * (wide * 0.5 + 0.06), 0.85, 0.27), 0.06, 0.06, "wood_dark", 5))
	tm.add_shape(TownMesh.box_shape(Vector3(wide + 0.1, 0.7, 0.48)), Transform3D(Basis(), Vector3(0, 0.35, 0.27)), "wood")


## A horse whittled from one billet, on four wheels. p: between its wheels.
static func toy_horse(tm: TownMesh, p: Vector3, yaw: float, s: float) -> void:
	J.stamp(tm, "toy_horse", Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * s), p), int(yaw), func(t: TownMesh) -> void:
		J.plank(t, Vector3(0, 0.035, 0), Vector3(0.09, 0.014, 0.21), "paint_red", 4)
		for z: float in [-0.07, 0.07]:
			for sx: float in [-1.0, 1.0]:
				t.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(sx * 0.055, 0.025, z)))
				t.cyl(Vector3(0, -0.006, 0), 0.025, 0.012, "wood_dark", 10)
				t.pop()
				t.tube([Vector3(sx * 0.022, 0.04, z * 0.9), Vector3(sx * 0.026, 0.11, z * 0.75)], [0.010, 0.017], "wood", 6)
		t.tube([Vector3(0, 0.125, -0.085), Vector3(0, 0.13, -0.05), Vector3(0, 0.125, 0.02), Vector3(0, 0.135, 0.06), Vector3(0, 0.19, 0.10), Vector3(0, 0.225, 0.115)], [0.02, 0.038, 0.034, 0.036, 0.022, 0.018], "wood", 8)
		t.tube([Vector3(0, 0.232, 0.10), Vector3(0, 0.222, 0.135), Vector3(0, 0.196, 0.165)], [0.018, 0.021, 0.013], "wood", 7)
		t.tube([Vector3(0, 0.24, 0.09), Vector3(0, 0.2, 0.075), Vector3(0, 0.16, 0.05)], [0.008, 0.012, 0.008], "wood_dark", 5)
		t.tube([Vector3(0, 0.14, -0.09), Vector3(0, 0.11, -0.115), Vector3(0, 0.065, -0.115)], [0.007, 0.011, 0.005], "wood_dark", 5))


## Three open boards of pots, plates and jugs, no two alike.
static func pot_shelf(tm: TownMesh, wide: float, n: int) -> void:
	J.stamp(tm, "pot_shelf/%.1f" % wide, Transform3D.IDENTITY, n, func(t: TownMesh) -> void:
		for sx: float in [-1.0, 1.0]:
			J.plank(t, Vector3(sx * wide * 0.5, 0.95, 0.2), Vector3(0.05, 1.9, 0.36), "wood_dark", 4 + int(sx))
		for k in 4:
			J.plank(t, Vector3(0, 0.12 + k * 0.56, 0.2), Vector3(wide, 0.035, 0.36), "wood", 7 + k))
	tm.tall.append(tm.xf * Vector3(0, 1.1, 0))
	tm.add_shape(TownMesh.box_shape(Vector3(wide, 1.9, 0.38)), Transform3D(Basis(), Vector3(0, 0.95, 0.2)), "wood")
	var r := J.dice(n)
	for row in 4:
		var x := -wide * 0.5 + 0.17
		while x < wide * 0.5 - 0.12:
			var kind: String = ["jug", "bowl", "bottle", "urn", "jar"][r.randi() % 5]
			var size: float = {"jug": 0.75, "bowl": 0.8, "bottle": 0.7, "urn": 0.5, "jar": 0.5}[kind]
			tm.pot(kind, Vector3(x, 0.138 + row * 0.56, 0.2), n + row * 9 + int(x * 20.0), size, {"moss": 0.0, "collide": false}, r.randf() * TAU)
			x += r.randf_range(0.27, 0.36)


## Brass, on a wooden tripod; its foot at p, looking up along `yaw`.
static func telescope(tm: TownMesh, p: Vector3, yaw: float, s: float) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * s), p))
	var hub := Vector3(0, 1.22, 0)
	for k in 3:
		var d := Vector3.BACK.rotated(Vector3.UP, TAU * k / 3.0 + 0.5)
		J.beam(tm, d * 0.44, hub + d * 0.045 - Vector3(0, 0.05, 0), 0.045, 0.03, "wood_dark", 5 + k)
		tm.tube([d * 0.27 + Vector3(0, 0.48, 0), Vector3(0, 0.44, 0)], [0.007, 0.007], "brass", 5)
	J.turned(tm, hub - Vector3(0, 0.08, 0), [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.075, 0.03), Vector2(0.045, 0.06), Vector2(0.03, 0.12), Vector2(0, 0.13)], 12, "brass")
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.62), hub + Vector3(0, 0.1, 0)))
	J.turned(tm, Vector3(0, -0.62, 0), [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.03, 0.03), Vector2(0.022, 0.05), Vector2(0.03, 0.08), Vector2(0.03, 0.34), Vector2(0.044, 0.35), Vector2(0.044, 0.38), Vector2(0.04, 0.39), Vector2(0.04, 0.78), Vector2(0.056, 0.79), Vector2(0.056, 0.83), Vector2(0.052, 0.84), Vector2(0.052, 1.22), Vector2(0.068, 1.24), Vector2(0.07, 1.33), Vector2(0.06, 1.33)], 18, "brass")
	J.turned(tm, Vector3(0, -0.2, 0), [Vector2(0.0415, 0), Vector2(0.043, 0.01), Vector2(0.043, 0.28), Vector2(0.0415, 0.29)], 18, "leather_dark")
	tm.lathe(Vector3(0, 0.69, 0), [Vector2(0.06, 0), Vector2(0, 0.012)], 16, "glass_dark")
	tm.pop()
	tm.pop()
	tm.push_at(p)
	tm.add_shape(TownMesh.cyl_shape(0.38 * s, 1.5 * s), Transform3D(Basis(), Vector3(0, 0.75 * s, 0)), "wood")
	tm.pop()


## The sky on dark blue cloth, its stars joined up. Middle at the origin.
static func star_chart(tm: TownMesh, half: float, n: int) -> void:
	var r := J.dice(n * 7 + 3)
	J.sheet(tm, 8, 8, "paint_blue", Vector3.BACK, Vector2(half * 2.0, half * 2.0), func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * half * 2.0, (0.5 - v) * half * 2.1, 0.012 + 0.006 * sin(u * 9.0 + n) * v))
	for y: float in [-1.0, 1.0]:
		tm.tube([Vector3(-half * 1.08, y * half * 1.05, 0.016), Vector3(half * 1.08, y * half * 1.05, 0.016)], [0.013, 0.013], "wood_dark", 6)
	tm.tube([Vector3(-half * 0.7, half * 1.05, 0.016), Vector3(0, half * 1.05 + 0.16, 0.0), Vector3(half * 0.7, half * 1.05, 0.016)], [0.005, 0.005, 0.005], "rope", 4)
	var ring := []
	for k in 33:
		ring.append(Vector2.from_angle(TAU * k / 32.0) * half * 0.84)
	Art.stroke(tm, ring, Vector3(0.006, 0.008, 0.006), "paint_cream", 0.024)
	for group in 4:
		var c := Vector2.from_angle(TAU * group / 4.0 + r.randf() * 0.8) * half * 0.46
		var last := Vector2.INF
		for k in 5:
			var p := c + Vector2.from_angle(k * 1.35 + r.randf() * 0.9) * half * r.randf_range(0.12, 0.34)
			Art.dot(tm, p, r.randf_range(0.007, 0.014), "paint_cream", 0.026, 6)
			if last != Vector2.INF:
				Art.stroke(tm, [last, last.lerp(p, 0.5), p], Vector3(0.0028, 0.0028, 0.0028), "paint_ochre", 0.025)
			last = p


## Woven willow, a perch inside, a door in front. Its floor at p.
static func bird_cage(tm: TownMesh, p: Vector3, h: float) -> void:
	tm.push_at(p)
	J.stamp(tm, "bird_cage/%.1f" % h, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		var r := h * 0.36
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(r, 0), Vector2(r + 0.012, 0.012), Vector2(r, 0.035), Vector2(0, 0.03)], 18, "wood_dark")
		for k in 18:
			var a := TAU * k / 18.0
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([d * r + Vector3(0, 0.03, 0), d * r + Vector3(0, h * 0.62, 0), d * r * 0.7 + Vector3(0, h * 0.86, 0), Vector3(0, h, 0)], [0.0045, 0.0045, 0.004, 0.004], "wicker", 4)
		for y: float in [h * 0.32, h * 0.62]:
			Char._hoop(t, Vector3(0, y, 0), r, 0.007, "wicker", 1, 4, 18)
		t.tube([Vector3(-r, h * 0.3, 0), Vector3(r, h * 0.3, 0)], [0.008, 0.008], "wood", 5)
		Char._hoop(t, Vector3(0, h + 0.025, 0), 0.03, 0.005, "iron", 2, 4, 10))
	tm.pop()


## A lute hung by its neck from a peg at the origin.
static func hung_lute(tm: TownMesh, k: int) -> void:
	tm.tube([Vector3(0, 0.36, 0), Vector3(0, 0.38, 0.09)], [0.012, 0.01], "wood_dark", 6)
	tm.push(Transform3D(Basis(Vector3.BACK, 0.05 * (k - 1)), Vector3(0, -0.42, 0.135)))
	W.lute(tm, Vector3.ZERO, 0, 0.0)
	tm.pop()


static func music_stand(tm: TownMesh, p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	for k in 3:
		var d := Vector3.BACK.rotated(Vector3.UP, TAU * k / 3.0)
		tm.tube([d * 0.24, d * 0.07 + Vector3(0, 0.12, 0), Vector3(0, 0.26, 0)], [0.014, 0.014, 0.016], "iron", 6)
	tm.tube([Vector3(0, 0.2, 0), Vector3(0, 1.08, 0)], [0.014, 0.012], "iron", 6)
	tm.push(Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(0, 1.18, 0.0)))
	J.plank(tm, Vector3.ZERO, Vector3(0.5, 0.34, 0.016), "wood_dark", 5)
	J.plank(tm, Vector3(0, -0.17, 0.03), Vector3(0.5, 0.02, 0.05), "wood_dark", 6)
	for sx: float in [-1.0, 1.0]:
		J.sheet(tm, 4, 4, "parchment", Vector3.BACK, Vector2(0.2, 0.28), func(u: float, v: float) -> Vector3: return Vector3(sx * 0.11 + (u - 0.5) * 0.2, (0.5 - v) * 0.28 + 0.01, 0.012 + 0.012 * absf(u - 0.5)))
		for k in 4:
			Art.stroke(tm, [Vector2(sx * 0.11 - 0.08, 0.1 - k * 0.055), Vector2(sx * 0.11, 0.102 - k * 0.055), Vector2(sx * 0.11 + 0.08, 0.1 - k * 0.055)], Vector3(0.002, 0.002, 0.002), "ink", 0.022)
			for q in 4:
				Art.dot(tm, Vector2(sx * 0.11 - 0.06 + q * 0.04, 0.1 - k * 0.055 + 0.012 * sin(q * 2.3 + k)), 0.005, "ink", 0.023, 6)
	tm.pop()
	tm.pop()


## A bough with rope wound round it and two platforms, scratched to threads.
static func cat_post(tm: TownMesh, p: Vector3) -> void:
	tm.push_at(p)
	J.slab(tm, J.disc(0.3, 18, 0.01, 4), 0.0, 0.04, "wood_dark", 5)
	tm.tube([Vector3(0, 0.03, 0), Vector3(0.02, 0.6, 0), Vector3(-0.01, 1.3, 0)], [0.07, 0.062, 0.06], "bark", 9)
	var wound := []
	var thick := []
	for k in 73:
		var a := TAU * k / 9.0
		wound.append(Vector3(0.012 + cos(a) * 0.078, 0.25 + k * 0.0055, sin(a) * 0.078))
		thick.append(0.022)
	tm.tube(wound, thick, "rope", 5)
	J.slab(tm, PackedVector2Array([Vector2(0.02, -0.14), Vector2(0.34, -0.12), Vector2(0.38, 0.05), Vector2(0.3, 0.15), Vector2(0.02, 0.13)]), 0.78, 0.81, "wood", 6)
	J.slab(tm, J.disc(0.23, 16, 0.01, 8), 1.3, 1.34, "wood", 7)
	J.cushion(tm, Vector3(0, 1.36, 0), Vector3(0.4, 0.07, 0.4), "cloth_gold", 3, 0.4)
	tm.add_shape(TownMesh.cyl_shape(0.2, 1.3), Transform3D(Basis(), Vector3(0, 0.65, 0)), "wood")
	tm.pop()


## Hour marks and two hands on a face lying in the wall's plane. All clocks in the house agree: twenty to eleven.
static func _face(t: TownMesh, r: float, z: float) -> void:
	J.turned_flat(t, Vector3(0, 0, z), r, 0.012, "brass")
	Art.dot(t, Vector2.ZERO, r * 0.9, "parchment", z + 0.013, 24)
	for k in 12:
		var d := Vector2.from_angle(TAU * k / 12.0)
		Art.stroke(t, [d * r * (0.66 if k % 3 == 0 else 0.74), d * r * 0.76, d * r * 0.83], Vector3(r * 0.045, r * 0.045, r * 0.045), "ink", z + 0.0145)
	for e: Array in [[PI / 2 + deg_to_rad(40.0), 0.48, 0.07], [PI / 2 - deg_to_rad(240.0), 0.72, 0.045]]:
		var d := Vector2.from_angle(e[0])
		Art.stroke(t, [-d * r * 0.12, d * r * float(e[1]) * 0.5, d * r * float(e[1])], Vector3(r * e[2], r * e[2], r * 0.01), "ink", z + 0.017)
	Art.dot(t, Vector2.ZERO, r * 0.07, "brass", z + 0.019, 8)


static func wall_clock(tm: TownMesh, r: float, k: int) -> void:
	J.stamp(tm, "wall_clock/%.2f/%d" % [r, k % 3], Transform3D.IDENTITY, k, _draw_wall_clock.bind(r, k % 3))


static func _draw_wall_clock(t: TownMesh, r: float, style: int) -> void:
	match style:
		0:      # a round one in a turned ring
			J.turned_flat(t, Vector3.ZERO, r * 1.22, 0.06, "wood_dark")
			_face(t, r, 0.05)
		1:      # a little house, its weights on chains
			J.plank(t, Vector3(0, 0, 0.06), Vector3(r * 2.3, r * 2.5, 0.12), "wood_dark", 5, {"arris": 0.012})
			for sx: float in [-1.0, 1.0]:
				J.beam(t, Vector3(sx * r * 1.5, r * 1.15, 0.08), Vector3(0, r * 2.15, 0.08), 0.2, 0.03, "wood", 7, {"up": Vector3(sx, 1, 0).normalized()})
				t.tube([Vector3(sx * r * 0.45, -r * 1.2, 0.07), Vector3(sx * r * 0.45, -r * (2.4 + 0.8 * sx), 0.07)], [0.004, 0.004], "brass", 4)
				J.turned(t, Vector3(sx * r * 0.45, -r * (2.4 + 0.8 * sx) - 0.12, 0.07), [Vector2(0, 0), Vector2(0.022, 0.012), Vector2(0.028, 0.05), Vector2(0.018, 0.105), Vector2(0, 0.12)], 9, "wood")
			_face(t, r * 0.9, 0.122)
		_:      # the works left open, a pendulum below
			J.plank(t, Vector3(0, -r * 0.1, 0.02), Vector3(r * 2.2, r * 2.4, 0.04), "wood", 9)
			Char._gear(t, Vector3(-r * 0.4, r * 0.3, 0.06), r * 0.5, 12, "brass", 0.02)
			Char._gear(t, Vector3(r * 0.32, -r * 0.25, 0.07), r * 0.38, 10, "copper", 0.02)
			t.tube([Vector3(0, -r * 0.4, 0.09), Vector3(0.02, -r * 2.2, 0.09)], [0.004, 0.004], "brass", 4)
			J.turned_flat(t, Vector3(0.02, -r * 2.3, 0.082), r * 0.26, 0.016, "brass")
			_face(t, r * 0.55, 0.1)


## As tall as he is, and older.
static func long_clock(tm: TownMesh, k: int) -> void:
	J.stamp(tm, "long_clock", Transform3D.IDENTITY, k * 5, func(t: TownMesh) -> void:
		J.plank(t, Vector3(0, 0.25, 0.18), Vector3(0.52, 0.5, 0.34), "wood_dark", 3, {"arris": 0.02})
		J.plank(t, Vector3(0, 0.95, 0.16), Vector3(0.38, 0.96, 0.26), "wood", 4, {"arris": 0.014})
		J.plank(t, Vector3(0, 1.66, 0.18), Vector3(0.54, 0.52, 0.32), "wood_dark", 5, {"arris": 0.016})
		J.plank(t, Vector3(0, 0.95, 0.292), Vector3(0.2, 0.7, 0.012), "coal", 6)
		for sx: float in [-1.0, 1.0]:
			J.plank(t, Vector3(sx * 0.115, 0.95, 0.296), Vector3(0.03, 0.74, 0.02), "wood_dark", 7 + int(sx))
			J.beam(t, Vector3(sx * 0.31, 1.9, 0.18), Vector3(0, 2.1, 0.18), 0.36, 0.04, "wood", 9, {"up": Vector3(sx * 0.55, 1, 0).normalized()})
			J.turned(t, Vector3(sx * 0.24, 1.42, 0.34), [Vector2(0.02, 0), Vector2(0.014, 0.05), Vector2(0.018, 0.24), Vector2(0.013, 0.42), Vector2(0.022, 0.48)], 8, "wood")
		t.tube([Vector3(0, 1.25, 0.302), Vector3(0.015, 0.76, 0.302)], [0.004, 0.004], "brass", 4)
		J.turned_flat(t, Vector3(0.017, 0.72, 0.299), 0.062, 0.014, "brass")
		t.push_at(Vector3(0, 1.66, 0.0))
		_face(t, 0.19, 0.342)
		t.pop()
		J.turned(t, Vector3(0, 2.1, 0.18), [Vector2(0.03, 0), Vector2(0.05, 0.04), Vector2(0.03, 0.08), Vector2(0, 0.13)], 9, "brass"))
	tm.tall.append(tm.xf * Vector3(0, 1.1, 0))
	tm.add_shape(TownMesh.box_shape(Vector3(0.54, 2.1, 0.36)), Transform3D(Basis(), Vector3(0, 1.05, 0.18)), "wood")


## Pigeonholes full of rolled maps, tied and tagged. Middle of its foot at the origin, open toward +Z.
static func scroll_rack(tm: TownMesh, wide: float, n: int) -> void:
	const H := 1.9
	const D := 0.36
	var cols := roundi(wide / 0.23)
	J.stamp(tm, "scroll_rack/%.2f" % wide, Transform3D.IDENTITY, n, func(t: TownMesh) -> void:
		for k in cols + 1:
			J.plank(t, Vector3((float(k) / cols - 0.5) * wide, H * 0.5, 0), Vector3(0.022 if k % cols else 0.04, H, D), "wood_dark", 3 + k)
		for k in 9:
			J.plank(t, Vector3(0, 0.08 + k * (H - 0.1) / 8.0, 0), Vector3(wide, 0.02, D), "wood", 12 + k)
		J.plank(t, Vector3(0, H * 0.5, -D * 0.5), Vector3(wide, H, 0.02), "wood_dark", 25))
	var r := J.dice(n)
	for row in 8:
		for k in cols:
			var c := Vector3(((k + 0.5) / cols - 0.5) * wide, 0.09 + row * (H - 0.1) / 8.0, 0)
			for q in r.randi_range(0, 3):
				var rad := r.randf_range(0.022, 0.034)
				var at := c + Vector3([-0.055, 0.045, 0.0][q], rad + (0.055 if q == 2 else 0.0), 0)
				var out := D * 0.5 + r.randf_range(-0.06, 0.05)
				tm.tube([at - Vector3(0, 0, 0.1), at + Vector3(0, 0, out)], [rad, rad], "parchment", 7)
				tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(0, 0, out + 0.001)))
				tm.lathe(Vector3.ZERO, [Vector2(rad * 0.98, 0), Vector2(rad * 0.4, -0.004), Vector2(rad * 0.35, -0.03), Vector2(0, -0.03)], 7, "parchment")
				tm.pop()
				if r.randf() < 0.4:
					tm.tube([at + Vector3(-rad - 0.002, 0, out - 0.05), at + Vector3(0, rad + 0.003, out - 0.05), at + Vector3(rad + 0.002, 0, out - 0.05)], [0.005, 0.005, 0.005], ["cloth_red", "cloth_blue", "cloth_gold"][r.randi() % 3], 4)
	tm.add_shape(TownMesh.box_shape(Vector3(wide, H, D)), Transform3D(Basis(), Vector3(0, H * 0.5, 0)), "wood")


## The mill's upright shaft going on through the floors.
static func mill_shaft(tm: TownMesh, y0: float, y1: float) -> void:
	J.beam(tm, Vector3(0, y0, 0), Vector3(0, y1, 0), 0.24, 0.24, "timber", 50, {"up": Vector3.BACK, "arris": 0.05, "rough": 0.012})
	for h: float in [0.35, 1.5]:
		tm.lathe(Vector3(0, y0 + h, 0), [Vector2(0.13, 0), Vector2(0.155, 0), Vector2(0.155, 0.06), Vector2(0.13, 0.06)], 12, "iron")
	tm.add_shape(TownMesh.cyl_shape(0.15, y1 - y0), Transform3D(Basis(), Vector3(0, (y0 + y1) * 0.5, 0)), "wood")


## Under the cap: the great brake wheel the sails turn, and the wallower it
## drives on the top of the shaft. p: where the two shafts meet.
static func mill_gears(tm: TownMesh, p: Vector3) -> void:
	J.beam(tm, p + Vector3(0, 0, -1.9), p + Vector3(0, 0.05, 1.95), 0.2, 0.2, "timber", 12, {"arris": 0.045})
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), p + Vector3(0, 0.0, 0.62)))
	J.turned(tm, Vector3.ZERO, [Vector2(0.56, -0.06), Vector2(0.7, -0.06), Vector2(0.71, 0), Vector2(0.7, 0.06), Vector2(0.56, 0.06), Vector2(0.56, -0.06)], 28, "wood_dark")
	for k in 3:
		var d := Vector3.RIGHT.rotated(Vector3.UP, PI * k / 3.0)
		J.beam(tm, -d * 0.6, d * 0.6, 0.09, 0.08, "wood_dark", 20 + k)
	for k in 26:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 26.0)
		tm.push(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), d * 0.64 - Vector3(0, 0.1, 0)))
		tm.box(Vector3.ZERO, Vector3(0.07, 0.1, 0.05), "wood", Vector3.ZERO, false)
		tm.pop()
	tm.pop()
	for y: float in [-0.72, -0.46]:
		J.turned(tm, p + Vector3(0, y, 0), [Vector2(0, 0), Vector2(0.3, 0), Vector2(0.31, 0.03), Vector2(0.3, 0.06), Vector2(0, 0.06)], 16, "wood")
	for k in 10:
		var d := Vector3(0.24, 0, 0).rotated(Vector3.UP, TAU * k / 10.0)
		tm.tube([p + d - Vector3(0, 0.7, 0), p + d - Vector3(0, 0.42, 0)], [0.022, 0.022], "wood_dark", 6)


## Three panels of stretched cloth, standing in a zigzag. 1.5 m wide.
static func folding_screen(tm: TownMesh, cloth: String) -> void:
	for k in 3:
		tm.push(Transform3D(Basis(Vector3.UP, 0.42 * (1.0 if k % 2 else -1.0)), Vector3((k - 1) * 0.5, 0, 0)))
		for sx: float in [-0.255, 0.255]:
			J.beam(tm, Vector3(sx, 0, 0), Vector3(sx, 1.62, 0), 0.036, 0.036, "wood_dark", 11 + k, {"up": Vector3.BACK, "arris": 0.006})
		for h: float in [0.14, 1.02, 1.56]:
			J.beam(tm, Vector3(-0.25, h, 0), Vector3(0.25, h, 0), 0.028, 0.05, "wood_dark", 17 + k, {"arris": 0.005})
		for sz: float in [1.0, -1.0]:
			J.sheet(tm, 6, 8, cloth, Vector3(0, 0, sz), Vector2(0.48, 1.42), func(u: float, v: float) -> Vector3:
				return Vector3((u - 0.5) * 0.48, 1.55 - v * 1.4, sz * (0.006 + 0.012 * sin(u * PI) * sin(v * PI))))
		tm.add_shape(TownMesh.box_shape(Vector3(0.54, 1.6, 0.1)), Transform3D(Basis(), Vector3(0, 0.8, 0)), "wood")
		tm.pop()


## Posts, rails and drawn-back curtains round a bed `w` wide whose head is at z 0. Stands in the bed's wall frame.
static func bed_curtains(tm: TownMesh, w: float, cloth: String) -> void:
	var hw := w * 0.5 + 0.1
	var foot := 2.24
	for sx: float in [-1.0, 1.0]:
		for z: float in [0.05, foot]:
			J.beam(tm, Vector3(sx * hw, 0, z), Vector3(sx * hw, 2.08, z), 0.07, 0.07, "wood_dark", 21 + int(sx + z), {"up": Vector3.BACK, "arris": 0.012})
		J.beam(tm, Vector3(sx * hw, 2.06, 0.02), Vector3(sx * hw, 2.06, foot + 0.03), 0.06, 0.09, "wood_dark", 31 + int(sx), {"arris": 0.01})
		# gathered at the head and at the foot, the middle left open
		for part: Vector2 in [Vector2(0.1, 0.62), Vector2(foot - 0.36, foot - 0.04)]:
			for face: float in [1.0, -1.0]:
				J.sheet(tm, 22, 7, cloth, Vector3(face, 0, 0), Vector2(1.0, 1.75), func(u: float, v: float) -> Vector3:
					var pull := 1.0 - 0.32 * sin(clampf(v / 0.72, 0.0, 1.0) * PI * 0.5)
					var from := part.x if part.x < 1.0 else part.y
					return Vector3(sx * (hw - 0.01) + 0.035 * sin(u * TAU * 4.0) * (0.5 + 0.5 * v) + face * 0.004, 2.02 - v * 1.72, lerpf(from, lerpf(part.x, part.y, u), pull)))
	J.beam(tm, Vector3(-hw, 2.06, foot), Vector3(hw, 2.06, foot), 0.06, 0.09, "wood_dark", 41, {"arris": 0.01})
	J.sheet(tm, 20, 3, cloth, Vector3.BACK, Vector2(w, 0.25), func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * hw * 2.0, 2.02 - v * (0.2 + 0.05 * absf(sin(u * PI * 5.0))), foot + 0.036 + 0.008 * sin(u * 40.0)))


## A quilt stretched to be sewn, on two trestles. 1.9 by 1.2.
static func quilt_frame(tm: TownMesh, quilt: Callable) -> void:
	for sx: float in [-0.86, 0.86]:
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx, 0, sz * 0.42), Vector3(sx, 0.79, sz * 0.16), 0.05, 0.05, "wood", 5 + int(sx + sz * 2.0), {"up": Vector3.RIGHT, "arris": 0.008})
		J.beam(tm, Vector3(sx, 0.79, -0.6), Vector3(sx, 0.79, 0.6), 0.05, 0.05, "wood", 9 + int(sx), {"arris": 0.008})
	for sz: float in [-0.56, 0.56]:
		J.beam(tm, Vector3(-0.95, 0.835, sz), Vector3(0.95, 0.835, sz), 0.045, 0.045, "wood_dark", 13 + int(sz * 2.0), {"arris": 0.008})
	tm.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, 0.848, -0.56)))
	quilt.call()
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(1.9, 0.8, 1.15)), Transform3D(Basis(), Vector3(0, 0.44, 0)), "wood")
