extends RefCounted
## What makes the outside of a manor more than a box: bays under roofs of their own, a balcony over the front
## door one can walk out on, a terrace behind. Frame: the house's own (manor_house.gd). No class_name: preload it.

const J := preload("res://scripts/outpost/town/joinery.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const BAY := 1.05            # how far a bay stands out
const DECK := 2.3            # how deep the balcony is
const TERRACE := 2.7


static func dress(house) -> void:
	var tm: TownMesh = house.tm
	for r: String in ["west", "east"]:
		if r in house.have:
			bay(tm, Transform3D(Basis(), Vector3(-7.25 if r == "west" else 7.25, 0, 8.0 + house.T * 0.5)), house.style, house.upper)
	if house.upper:
		balcony(tm, Vector3(0, house.UP, 8.0 + house.T * 0.5), house)
	if house.back != "":
		terrace(tm, house)


## A bay of three sides, its foot of cut stone, windows all round; two storeys of it when the house has them.
static func bay(tm: TownMesh, at: Transform3D, style: Dictionary, tall: bool) -> void:
	tm.push(at)
	# its corners from left to right, at the wall and out
	var pts := [Vector2(-1.75, -0.02), Vector2(-1.0, BAY), Vector2(1.0, BAY), Vector2(1.75, -0.02)]
	var levels := [0.0, 3.8] if tall else [0.0]
	for y0: float in levels:
		var h := 2.66 if y0 > 0.0 else (3.75 if tall else 3.35)
		for k in 3:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var d := (b - a).normalized()
			var l := a.distance_to(b)
			var m := (a + b) * 0.5
			tm.push(Transform3D(Basis(Vector3(d.x, 0, d.y), Vector3.UP, Vector3(-d.y, 0, d.x)), Vector3(m.x, y0, m.y)))
			var wall: String = style.wall if y0 == 0.0 else style.upper
			var w := l - 0.42      # of glass
			var wt := 2.34 if y0 > 0.0 else 2.7
			tm.box(Vector3(0, 0.5, -0.12), Vector3(l, 1.0, 0.24), wall, Vector3.ZERO, false)
			tm.box(Vector3(0, (wt + h) * 0.5, -0.12), Vector3(l, h - wt, 0.24), wall, Vector3.ZERO, false)
			tm.box(Vector3(0, (1.0 + wt) * 0.5, -0.1), Vector3(w, wt - 1.0, 0.04), "pane", Vector3.ZERO, false)
			for y: float in [1.0, wt - 0.46, wt + 0.02]:
				tm.box(Vector3(0, y, -0.02), Vector3(l + (0.1 if y < 1.1 else 0.0), 0.13 if y != wt - 0.46 else 0.07, 0.2 if y < 1.1 else 0.13), "wood_dark", Vector3.ZERO, false)
			var n := 2 if k == 1 else 1
			for j in range(1, n + 1):
				if n > 1 or w > 1.0:
					tm.box(Vector3(-w * 0.5 + w * j / (n + 1.0), (1.0 + wt) * 0.5, -0.04), Vector3(0.07, wt - 1.0, 0.09), "wood_dark", Vector3.ZERO, false)
			tm.pop()
		for k in 4:      # a post at every corner
			var q: Vector2 = pts[k]
			J.beam(tm, Vector3(q.x, y0 - 0.1, q.y - 0.05), Vector3(q.x, y0 + h, q.y - 0.05), 0.24, 0.24, "timber", 30 + k, {"arris": 0.02})
	if tall:      # the band between the storeys, carved
		for k in 3:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			J.beam(tm, Vector3(a.x, 3.66, a.y + 0.03), Vector3(b.x, 3.66, b.y + 0.03), 0.3, 0.26, "timber", 40 + k, {"arris": 0.03})
	# the foot
	for k in 3:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		tm.hewn(Vector3((a.x + b.x) * 0.5, 0.05, (a.y + b.y) * 0.5), Vector3(a.distance_to(b) + 0.16, 0.7, 0.34), "stone_dark", Vector3(0, -rad_to_deg((b - a).angle()), 0), false)
	var high := 6.46 if tall else 3.35
	# a roof of three slopes: below the ridge of the wing, or tucked in under the eaves of the house
	var rise := 0.42 if tall else 1.0
	var deep := 0.42 if tall else 0.0
	var over := 1.28 if not tall else 1.2
	for k in 3:
		var a: Vector2 = (pts[k] as Vector2) * over
		var b: Vector2 = (pts[k + 1] as Vector2) * over
		var ta := Vector3(clampf(a.x, -0.85, 0.85), high + rise, deep)
		var tb := Vector3(clampf(b.x, -0.85, 0.85), high + rise, deep)
		var lo := Vector3(0, high - 0.05, 0)
		tm.quad(Vector3(a.x, 0, a.y) + lo, Vector3(b.x, 0, b.y) + lo, tb, ta, style.roof)
		tm.quad(Vector3(b.x, -0.07, b.y) + lo, Vector3(a.x, -0.07, a.y) + lo, Vector3(-0.85 if a.x < 0 else 0.85, high - 0.1, 0), Vector3(0.85 if b.x > 0 else -0.85, high - 0.1, 0), "timber")
		tm.quad(Vector3(a.x, -0.07, a.y) + lo, Vector3(b.x, -0.07, b.y) + lo, Vector3(b.x, 0, b.y) + lo, Vector3(a.x, 0, a.y) + lo, "timber")
	# a box of flowers on the sill
	tm.box(Vector3(0, 0.93, BAY + 0.16), Vector3(1.6, 0.2, 0.26), "wood", Vector3.ZERO, false)
	for k in 5:
		tm.herb("flowers" if k % 2 else "pot", Vector3((k - 2) * 0.34, 1.0, BAY + 0.17), 0.8, k * 1.3, [Color(0.95, 0.5, 0.45), Color(0.98, 0.86, 0.5), Color(0.92, 0.9, 0.95)][k % 3])
	tm.add_shape(TownMesh.box_shape(Vector3(2.3, high, BAY)), Transform3D(Basis(), Vector3(0, high * 0.5, BAY * 0.5)), style.wall)
	for s: float in [-1.0, 1.0]:
		tm.add_shape(TownMesh.box_shape(Vector3(1.3, high, 0.24)), Transform3D(Basis(Vector3.UP, s * 0.955), Vector3(s * 1.36, high * 0.5, BAY * 0.46)), style.wall)
	tm.pop()


## The deck over the porch. at: the foot of its door, on the face of the wall.
static func balcony(tm: TownMesh, at: Vector3, house) -> void:
	tm.push_at(at)
	const HX := 2.35
	var small: TownMesh = house.yard
	small.push_at(at)
	for k in 11:      # boards, along the wall
		J.plank(tm, Vector3(0, -0.035, 0.105 + k * DECK / 11.0), Vector3(HX * 2.0 + 0.16, 0.06, DECK / 11.0 - 0.008), "wood", 3 + k, {"arris": 0.008})
	for s: float in [-1.0, 0.0, 1.0]:
		J.beam(tm, Vector3(s * (HX - 0.1), -0.17, -0.1), Vector3(s * (HX - 0.1), -0.17, DECK + 0.1), 0.17, 0.2, "timber", 16 + int(s), {"arris": 0.02})
	J.beam(tm, Vector3(-HX - 0.1, -0.2, DECK - 0.12), Vector3(HX + 0.1, -0.2, DECK - 0.12), 0.22, 0.24, "timber", 19, {"arris": 0.024})
	for s: float in [-1.0, 1.0]:      # what carries it
		var x := s * 1.95
		tm.hewn(Vector3(x, -at.y + 0.12, DECK - 0.12), Vector3(0.5, 0.36, 0.5), "stone_big", Vector3.ZERO, false)
		J.turned(tm, Vector3(x, -at.y + 0.3, DECK - 0.12), [Vector2(0.16, 0), Vector2(0.17, 0.1), Vector2(0.12, 0.2), Vector2(0.14, 1.3), Vector2(0.11, 2.5), Vector2(0.17, 2.62), Vector2(0.18, 2.78), Vector2(0.15, at.y - 0.6)], 14, "timber")
		tm.add_shape(TownMesh.cyl_shape(0.18, at.y), Transform3D(Basis(), Vector3(x, -at.y * 0.5, DECK - 0.12)), "timber")
		for f: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(x, -1.0, DECK - 0.12), Vector3(x + f * 0.62, -0.32, DECK - 0.12), 0.1, 0.12, "timber", 24 + int(f), {"arris": 0.016})
		J.beam(tm, Vector3(x, -1.0, DECK - 0.12), Vector3(x, -0.32, DECK - 0.75), 0.1, 0.12, "timber", 27, {"arris": 0.016})
	tm.add_shape(TownMesh.box_shape(Vector3(HX * 2.0, 0.2, DECK + 0.3)), Transform3D(Basis(), Vector3(0, -0.105, DECK * 0.5 - 0.1)), "wood")
	# the rail: turned balusters between square posts with brass caps
	var up := Vector3(0, 0.98, 0)
	for run: Array in [[Vector3(-HX, 0, 0.08), Vector3(-HX, 0, DECK)], [Vector3(-HX, 0, DECK), Vector3(HX, 0, DECK)], [Vector3(HX, 0, DECK), Vector3(HX, 0, 0.08)]]:
		var a: Vector3 = run[0]
		var b: Vector3 = run[1]
		J.beam(tm, a + up, b + up, 0.13, 0.08, "wood", 31, {"arris": 0.018})
		J.beam(small, a + Vector3(0, 0.12, 0), b + Vector3(0, 0.12, 0), 0.08, 0.06, "wood_dark", 32)
		var n := roundi(a.distance_to(b) / 0.27)
		for k in range(1, n):
			J.stamp(small, "manor/baluster", Transform3D(Basis(), a.lerp(b, float(k) / n)), k, func(m: TownMesh) -> void:
				J.turned(m, Vector3(0, 0.13, 0), [Vector2(0.025, 0), Vector2(0.045, 0.12), Vector2(0.05, 0.2), Vector2(0.022, 0.4), Vector2(0.034, 0.6), Vector2(0.024, 0.82)], 8, "wood"))
		var guard: Vector3 = (b - a).abs() + Vector3(0.1, 1.08, 0.1)
		tm.add_shape(TownMesh.box_shape(guard), Transform3D(Basis(), (a + b) * 0.5 + Vector3(0, 0.54, 0)), "wood")
	for q: Vector3 in [Vector3(-HX, 0, DECK), Vector3(HX, 0, DECK), Vector3(-HX, 0, 0.1), Vector3(HX, 0, 0.1)]:
		J.plank(tm, q + Vector3(0, 0.55, 0), Vector3(0.15, 1.1, 0.15), "timber", 36, {"arris": 0.014})
		J.turned(small, q + Vector3(0, 1.09, 0), [Vector2(0.03, 0), Vector2(0.07, 0.04), Vector2(0.075, 0.09), Vector2(0, 0.15)], 10, "brass")
	# the house's colours over the rail
	var dye: String = {"slate": "cloth_slate", "moss": "cloth_moss", "ochre": "cloth_rust", "keep": "cloth_crimson", "rose": "cloth_rose", "blue": "cloth_blue", "plum": "cloth_purple"}.get(Homestead.plot_info().style, "cloth_blue")
	for s: float in [-1.0, 1.0]:
		StreetArt.gonfalon(small, Vector3(s * 1.15, 0.94, DECK + 0.1), Vector3.RIGHT, 0.62, 1.25, dye, 4 + int(s))
	# the door's frame, a seat, green in the corners
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * 1.03, -0.02, 0.04), Vector3(s * 1.03, 2.52, 0.04), 0.18, 0.14, "timber", 40 + int(s))
	J.beam(tm, Vector3(-1.3, 2.62, 0.05), Vector3(1.3, 2.62, 0.05), 0.22, 0.16, "timber", 43)
	small.pot("planter", Vector3(-2.02, 0, 1.95), 61, 1.0, {"size": 0.36, "plant": "bush", "moss": 0.1, "collide": false})
	small.pot("planter", Vector3(2.02, 0, 1.95), 62, 1.0, {"size": 0.34, "plant": "flowers", "moss": 0.1, "collide": false})
	F.lantern(small, Vector3(1.4, 2.25, 0.32), "lantern", 0.9)
	small.pop()
	tm.pop()


## Flags outside the back door, a low wall with a way down on to the grass, somewhere to sit.
static func terrace(tm: TownMesh, house) -> void:
	var small: TownMesh = house.yard
	var door: Vector2 = house._back_door()
	var z: float = -8.0 - house.T * 0.5
	var s := signf(door.x)
	var x0 := minf(door.x + s * 4.6, door.x - s * 2.4)
	var x1 := maxf(door.x + s * 4.6, door.x - s * 2.4)
	var rows := 3
	for i in rows:      # big flags, no two rows alike
		var x := x0
		var k := 0
		while x < x1 - 0.05:
			var w := minf([1.25, 0.9, 1.5, 1.1][(k + i * 2) % 4], x1 - x)
			if x1 - x - w < 0.4:
				w = x1 - x
			small.hewn(Vector3(x + w * 0.5, 0.0, z - (i + 0.5) * TERRACE / rows), Vector3(w - 0.02, 0.14, TERRACE / rows - 0.02), "flagstone", Vector3.ZERO, false)
			x += w
			k += 1
	tm.add_shape(TownMesh.box_shape(Vector3(x1 - x0, 0.5, TERRACE)), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, -0.18, z - TERRACE * 0.5)), "flagstone")
	for q: float in [-1.0, 1.0]:      # the back door's frame, and a small roof over it
		J.beam(tm, Vector3(door.x + q * 1.03, -0.05, z - 0.04), Vector3(door.x + q * 1.03, 2.75, z - 0.04), 0.18, 0.14, "timber", 50 + int(q))
		J.beam(tm, Vector3(door.x + q * 1.2, 2.35, z - 0.02), Vector3(door.x + q * 1.2, 3.02, z - 0.85), 0.1, 0.12, "timber", 53 + int(q), {"arris": 0.016})
	J.beam(tm, Vector3(door.x - 1.3, 2.86, z - 0.05), Vector3(door.x + 1.3, 2.86, z - 0.05), 0.24, 0.16, "timber", 56)
	tm.push(Transform3D(Basis(Vector3.RIGHT, -0.42), Vector3(door.x, 3.26, z - 0.5)))
	tm.box(Vector3.ZERO, Vector3(3.1, 0.09, 1.25), house.style.roof, Vector3.ZERO, false)
	tm.box(Vector3(0, -0.07, 0), Vector3(3.0, 0.05, 1.18), "timber", Vector3.ZERO, false)
	tm.pop()
	F.lantern(small, Vector3(door.x - s * 1.5, 2.45, z - 0.35), "lantern", 0.9)
	# a table laid under the wall, a vine on wires over it
	var c := Vector3(door.x + s * 3.1, 0.07, z - 1.35)
	F.table(small, c, 0.0, Vector2(1.05, 1.05), true)
	W.vase_flowers(small, c + Vector3(0.05, 0.79, 0), J.dice(5))
	W.goblet(small, c + Vector3(-0.28, 0.79, 0.2))
	W.goblet(small, c + Vector3(0.3, 0.79, -0.18))
	F.chair(small, c + Vector3(-0.95, 0, 0.1), 84.0)
	F.chair(small, c + Vector3(0.95, 0, -0.1), -95.0)
	for q: Array in [[x0 + 0.35, 71, "flowers"], [x1 - 0.35, 72, "bush"], [door.x - s * 1.75, 73, "flowers"]]:
		small.pot("planter", Vector3(q[0], 0.07, z - TERRACE + 0.4 if q[1] != 73 else z - 0.45), q[1], 1.0, {"size": 0.42, "plant": q[2], "moss": 0.3})
	for x: float in [-8.25, -5.5, 5.5, 8.25]:      # roses up the wall between the windows
		if ("northwest" if x < 0.0 else "northeast") in house.have:
			small.push(Transform3D(Basis(Vector3.UP, PI) * Basis.from_scale(Vector3(1.0, 1.35, 1.0)), Vector3(x, -1.0, z - 0.02)))
			load("res://scripts/housing/manor_dress.gd").trellis(small, int(x + 9.0))
			small.pop()
			small.herb("bush", Vector3(x, 0.02, z - 0.45), 1.1, x)
