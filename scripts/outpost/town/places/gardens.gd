extends RefCounted
## What each cottage puts between itself and the road. You should be able to tell who lives there from
## the fence. Two hamlets and two houses on their own; the numbers are the cottages'.
## Drawn in the house's own frame (front door on +Z), standing on the ground as it is.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Art := preload("res://scripts/outpost/town/street_art.gd")
const Landmarks := preload("res://scripts/outpost/town/town_landmarks.gd")
const Towers := preload("res://scripts/outpost/town/places/watchtowers.gd")

## [at, yaw, half width, half depth, door x, side the garden runs down, who, path, flowers, their colour]
const HOUSES := {
	0: [Vector2(151.1912, -36.28284), 165.6, 4.30, 3.25, -0.7, 1.0, "fisher", "planks", ["daisy", "meadow", "bush"], MILK],
	1: [Vector2(175.4048, -58.65652), 25.9, 3.45, 3.20, -0.7, 1.0, "gardener", "slabs", ["flowers", "bells", "spikes", "daisy"], PINK],
	2: [Vector2(208.9687, -46.79656), 176.5, 3.85, 3.65, 0.9, -1.0, "woodcutter", "logs", ["bush", "meadow"], SUN],
	4: [Vector2(146.103, -93.28104), -63.5, 4.00, 3.70, -0.4, -1.0, "beekeeper", "pebbles", ["spikes", "daisy", "flowers"], VIOLET],
	5: [Vector2(122.2207, -103.407), 114.7, 3.85, 3.20, -0.2, 1.0, "potter", "slabs", ["flowers", "box"], RED],
	6: [Vector2(146.0886, -137.9093), -161.4, 3.70, 3.15, -1.2, 1.0, "quilter", "pebbles", ["daisy", "flowers", "bells", "box"], PINK],
	7: [Vector2(187.3848, -139.7315), 162.5, 3.30, 3.20, -0.7, -1.0, "stargazer", "slabs", ["spikes", "bells"], VIOLET],
	8: [Vector2(-151.7058, -38.17257), -167.8, 3.95, 3.50, 0.5, -1.0, "birds", "logs", ["daisy", "spikes", "meadow"], SUN],
	9: [Vector2(-175.2561, -59.13213), -19.4, 4.00, 3.35, 0.4, 1.0, "candles", "slabs", ["spikes", "box"], MILK],
	10: [Vector2(-211.0296, -45.27544), -172.2, 3.95, 3.45, -0.8, -1.0, "cider", "pebbles", ["meadow", "daisy", "bush"], MILK],
	11: [Vector2(-224.9664, -60.07899), 13.8, 4.35, 3.35, 1.2, -1.0, "adventurer", "slabs", ["bush", "flowers"], RED],
	12: [Vector2(-146.6051, -91.46597), 62.3, 4.40, 3.65, 0.4, -1.0, "musician", "planks", ["bells", "spikes", "daisy"], VIOLET],
	13: [Vector2(-121.0749, -104.7874), -105.1, 4.15, 3.25, 0.8, 1.0, "painter", "pebbles", ["flowers", "daisy", "bells", "spikes"], SUN],
	14: [Vector2(-145.1833, -139.5298), 153.7, 4.25, 3.25, 0.3, -1.0, "carver", "logs", ["bush", "bells"], MILK],
	15: [Vector2(-187.3396, -138.0664), -169.8, 3.35, 3.10, 0.2, -1.0, "hunter", "planks", ["meadow", "bush"], SUN],
	16: [Vector2(-118.8719, 20.02636), 4.2, 3.75, 3.10, 0.4, -1.0, "cats", "slabs", ["daisy", "spikes", "flowers"], PINK],
	17: [Vector2(161.8113, 19.32813), 10.8, 3.75, 3.55, -0.9, 1.0, "clocks", "slabs", ["box", "daisy"], SUN],
}
const PINK := Color(0.92, 0.55, 0.62)
const SUN := Color(0.95, 0.78, 0.35)
const VIOLET := Color(0.6, 0.5, 0.86)
const MILK := Color(0.95, 0.92, 0.82)
const RED := Color(0.85, 0.3, 0.24)


static func draw(tm: TownMesh, h: Callable) -> void:
	for k: int in HOUSES:
		var o: Array = HOUSES[k]
		_garden(tm, Towers._in(tm, h, o[0], o[1]), k, o)
		tm.pop()


static func _garden(tm: TownMesh, low: Callable, k: int, o: Array) -> void:
	var r := J.dice(12000 + k * 100)
	var hw: float = o[2]
	var hd: float = o[3]
	var door: float = o[4]
	var side: float = o[5]
	var who: String = o[6]
	var z := hd + 1.92
	var mid := door * 0.5
	var gap := 0.98 + absf(door) * 0.5
	# round the garden side of the house, then to the gate; and from the gate to the near corner
	var far := side * (hw + 2.3)
	var near := -side * (hw - 0.1)
	var g0 := mid + side * gap
	var g1 := mid - side * gap
	_fence(tm, low, who, Vector2(side * (hw + 0.15), -hd * 0.72), Vector2(far, -hd * 0.72), r, false)
	_fence(tm, low, who, Vector2(far, -hd * 0.72), Vector2(far, z), r, false)
	_fence(tm, low, who, Vector2(far, z), Vector2(g0, z), r, true)
	_fence(tm, low, who, Vector2(g1, z), Vector2(near, z), r, true)
	_fence(tm, low, who, Vector2(near, z), Vector2(near, hd + 0.1), r, false)
	# the way to the door
	var a := Vector2(door, hd + 0.55)
	var b := Vector2(mid * 0.6, z + 0.5)
	for q in 4:
		var p := a.lerp(b, q / 3.0)
		var at := Kit.on(low, p.x + r.randfn(0, 0.05), p.y, 0.0)
		match String(o[7]):
			"slabs": Stones.block(tm, at, Vector3(r.randf_range(1.0, 1.35), 0.14, 0.62), "ancient_cut", Vector3(r.randfn(0, 1), r.randfn(0, 5), r.randfn(0, 1)), 3, 0.06)
			"logs":      # field stones, two abreast, trodden in till hardly more than their backs show
				for s: float in [-0.33, 0.31]:
					var big := r.randf_range(0.25, 0.33)
					TownProps.boulder(tm, at + Vector3(s + r.randfn(0, 0.04), -0.055, r.randfn(0, 0.05)), Vector3(big, 0.1, big * r.randf_range(0.72, 0.9)), 12060 + k * 40 + q * 2 + int(s > 0.0), "river_stone" if (q + k) % 3 else "boulder")
			"planks": J.plank(tm, at + Vector3(0, 0.04, 0), Vector3(1.35 + r.randfn(0, 0.05), 0.06, 0.5), "timber_old", 12050 + q + k * 9, {"arris": 0.015, "rough": 0.01})
			_:
				for s in 5:
					var e := Vector3(r.randf_range(-0.6, 0.6), 0.0, r.randf_range(-0.28, 0.28))
					tm.blob(at + e, Vector3(r.randf_range(0.13, 0.2), 0.05, r.randf_range(0.11, 0.17)), "river_stone", 8, 4)
	# beds under the front wall and down the side
	var kinds: Array = o[8]
	var dye: Color = o[9]
	for e: Array in [[Vector2(g0 + side * 0.25, hd + 0.62), Vector2(side * (hw + 0.5), hd + 0.62), 0.42], [Vector2(g1 - side * 0.25, hd + 0.62), Vector2(near + side * 0.35, hd + 0.62), 0.36], [Vector2(far - side * 0.62, hd * 0.75), Vector2(far - side * 0.62, -hd * 0.55), 0.42]]:
		_bed(tm, low, e[0], e[1], e[2], kinds, dye, r)
	_heart(tm, low, who, Vector2(side * (hw + 1.0), hd + 1.0), side, r)


static func _bed(tm: TownMesh, low: Callable, a: Vector2, b: Vector2, half: float, kinds: Array, dye: Color, r: RandomNumberGenerator) -> void:
	var long := a.distance_to(b)
	if long < 0.7 or (b - a).dot(Vector2(b.x - a.x, b.y - a.y)) <= 0.0:
		return
	var d := (b - a) / long
	var n := Vector2(-d.y, d.x)
	J.sheet(tm, 12, 6, "earth", Vector3.UP, Vector2(long, half * 2.0), func(u: float, v: float) -> Vector3:
		var t := v * 2.0 - 1.0
		var e := minf(1.0, minf(u, 1.0 - u) * long * 3.0)
		var p := a + d * u * long + n * t * half * (0.75 + 0.25 * e)
		return Kit.on(low, p.x, p.y, -0.06 + 0.19 * (1.0 - t * t) * e + 0.02 * sin(u * 23.0)))
	var x := 0.0
	while x < long:      # an edge of whatever stones came up when it was dug
		var s := r.randf_range(0.1, 0.17)
		var p := a + d * x + n * (half + 0.03) * signf(n.y if absf(n.y) > 0.5 else 1.0)
		tm.blob(Kit.on(low, p.x, p.y, s * 0.2), Vector3(s, s * 0.7, s * 0.8), "river_stone", 8, 5)
		x += s * 1.9
	var count := int(long / 0.42)
	for k in count:
		var p := a + d * (k + 0.5) * long / count + n * r.randf_range(-0.4, 0.4) * half
		var kind: String = kinds[k % kinds.size()]
		tm.herb(kind, Kit.on(low, p.x, p.y, 0.06), r.randf_range(0.75, 1.2), r.randf() * TAU, dye.lerp(Color(0.95, 0.9, 0.75), r.randf() * 0.45))


static func _stake(tm: TownMesh, at: Vector3, high: float, thick: float, n: int, mat := "timber_old") -> void:
	Kit.limb(tm, [at - Vector3(0, 0.3, 0), at + Vector3(0.012 * sin(n), high * 0.55, 0.01), at + Vector3(0.02 * sin(n * 3.0), high, 0)], thick, thick * 0.8, mat, n, 8, 0.07, 0.3)


## One run of it. front: the side people see from the road, where the best of it goes.
static func _fence(tm: TownMesh, low: Callable, who: String, a: Vector2, b: Vector2, r: RandomNumberGenerator, front: bool) -> void:
	var long := a.distance_to(b)
	if long < 0.5:
		return
	var d := (b - a) / long
	var yaw := rad_to_deg(atan2(-d.y, d.x))
	if front and d.x < 0:
		yaw += 180.0      # what has a face looks at the road
	var n := maxi(1, roundi(long / 1.5))
	var on := func(t: float, y: float) -> Vector3:
		var p := a + d * t * long
		return Kit.on(low, p.x, p.y, y)
	var step := func(gap: float, fn: Callable) -> void:
		var m := maxi(1, roundi(long / gap))
		for k in m:
			fn.call(k, on.call((k + 0.5) / m, 0.0))
	var rails := func(ys: Array, mat: String, thick: float) -> void:
		for k in n:
			for y: float in ys:
				Kit.limb(tm, [on.call(float(k) / n, y + r.randf_range(-0.03, 0.03)), on.call((k + 0.5) / n, y - 0.015), on.call((k + 1.0) / n, y + r.randf_range(-0.03, 0.03))], thick, thick * 0.85, mat, 12500 + r.randi() % 900, 7, 0.06, 0.2)
	var wall := func(high: float, key: String) -> void:
		var rows := maxi(1, roundi(high / 0.24))
		for row in rows:
			var x := -0.2 * (row % 2)
			while x < long - 0.08:
				var w := minf(r.randf_range(0.32, 0.6), long - x + 0.05)
				Stones.block(tm, on.call(clampf((x + w * 0.5) / long, 0, 1), 0.05 + row * 0.23), Vector3(w - 0.015, 0.245, 0.4 - 0.03 * row + r.randf_range(-0.03, 0.03)), key, Vector3(r.randfn(0, 1.5), yaw, r.randfn(0, 1.5)), 2, 0.08)
				x += w
	for k in n:      # one stops at it
		var m := a + d * (k + 0.5) * long / n
		tm.add_shape(TownMesh.box_shape(Vector3(long / n, 1.0, 0.22)), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Kit.on(low, m.x, m.y, 0.4)), "timber")
	match who:
		"fisher":      # oars that will not row again, a line between them with floats on it
			step.call(1.15, func(k: int, at: Vector3) -> void:
				tm.push_at(at, yaw + r.randfn(0, 14), Vector3(0, 0, r.randfn(0, 4)))
				tm.tube([Vector3(0, -0.3, 0), Vector3(0, 0.75, 0)], [0.034, 0.03], "timber_old", 7)
				J.plank(tm, Vector3(0, 1.02, 0), Vector3(0.17, 0.62, 0.028), ["shutter_slate", "paint_cream", "shutter_clay", "timber_old"][k % 4], 12100 + k, {"arris": 0.012})
				tm.pop())
			for k in n:
				var line: PackedVector3Array = Kit.rope(tm, on.call(float(k) / n, 0.66), on.call((k + 1.0) / n, 0.66), 0.16, 0.016)
				for q in [2, 5]:
					tm.blob(line[mini(q, line.size() - 1)], Vector3(0.075, 0.06, 0.075), "clay" if q == 2 else "glass_green", 9, 6)
		"gardener":      # woven hazel with roses grown into it
			for k in n + 1:
				_stake(tm, on.call(float(k) / n, 0.0), 0.98, 0.045, 12120 + k, "bark")
			for row in 8:
				var pts := []
				for q in n * 4 + 1:
					var t := q / float(n * 4)
					var s := 0.05 * (1.0 if (q / 2 + row) % 2 else -1.0) * float(q % 2)
					pts.append((on.call(t, 0.1 + row * 0.1) as Vector3) + Vector3(-d.y, 0, d.x) * s)
				tm.tube(pts, W._radii(pts.size(), 0.024, 0.02), "bark" if row % 3 else "timber_old", 5)
			step.call(1.3, func(k: int, at: Vector3) -> void: tm.herb("trail" if k % 2 else "ivy", at + Vector3(0, 0.72, 0), 0.9, r.randf() * TAU, PINK))
		"woodcutter":      # a wall of firewood, taken from one end all winter
			tm.push_at(on.call(0.0 if absf(yaw) < 90.0 else 1.0, 0.0), yaw)
			Landmarks.woodpile(tm, Vector3(0.12, 0, -0.17), maxi(2, int(long / 0.215) - 1), 5 if front else 3, 0.4, r)
			tm.pop()
		"beekeeper":      # low stones with lavender over them
			wall.call(0.26, "stone_warm_cut")
			step.call(0.42, func(_k: int, at: Vector3) -> void: tm.herb("spikes", at + Vector3(0, 0.05, 0), r.randf_range(1.0, 1.35), r.randf() * TAU, VIOLET))
		"potter":      # everything that ever cracked in the kiln, built into the wall upside down
			wall.call(0.5, "stone_warm_cut")
			step.call(0.44, func(k: int, at: Vector3) -> void:
				var s := r.randf_range(0.85, 1.25)
				var m: String = ["clay", "paint_blue", "clay", "paint_ochre", "clay", "paint_green"][(k + int(long * 3.0)) % 6]
				tm.push(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, r.randfn(0, 0.1)), at + Vector3(0, 0.52, 0)))
				tm.lathe(Vector3.ZERO, [Vector2(0.13 * s, 0), Vector2(0.155 * s, 0.03), Vector2(0.14 * s, 0.07), Vector2(0.17 * s, 0.17 * s), Vector2(0.13 * s, 0.29 * s), Vector2(0.085 * s, 0.34 * s), Vector2(0, 0.34 * s)], 13, m)
				tm.pop())
		"quilter":      # a rail airing whatever is finished
			for k in n + 1:
				_stake(tm, on.call(float(k) / n, 0.0), 1.05, 0.05, 12140 + k)
			rails.call([0.98, 0.45], "timber_old", 0.035)
			if front:
				for k in n:
					var c0: Vector3 = on.call((k + 0.12) / n, 1.02)
					var c1: Vector3 = on.call((k + 0.88) / n, 1.02)
					J.cloth(tm, 8, 9, ["cloth_rose", "cloth_slate", "cloth_ochre", "cloth_moss", "cloth_wine"][(k + int(a.x + 9.0)) % 5], k % 4, Vector2(c0.distance_to(c1), 1.3), func(u: float, v: float) -> Vector3:
						var t := (v - 0.45) * 2.0
						return c0.lerp(c1, u) + Vector3(-d.y, 0, d.x) * (0.045 * signf(t) * minf(absf(t) * 6.0, 1.0) + 0.02 * sin(u * 9.0) * t) - Vector3(0, 0.62 * maxf(absf(t) - 0.06, 0.0), 0))
		"stargazer":      # the wanderers in their order, one to a post, their distances paced out wrong
			step.call(1.1, func(k: int, at: Vector3) -> void:
				_stake(tm, at, 0.78, 0.055, 12160 + k)
				var s: float = [0.09, 0.14, 0.12, 0.1, 0.2, 0.17][k % 6]
				tm.blob(at + Vector3(0, 0.8 + s, 0), Vector3(s, s, s), ["copper", "paint_blue", "verdigris", "clay", "brass", "paint_ochre"][k % 6], 14, 9)
				if k % 6 == 5:
					tm.push(Transform3D(Basis(Vector3.RIGHT, 0.4), at + Vector3(0, 0.8 + s, 0)))
					tm.tube(W._arc_v(Vector3.ZERO, 0.28, 20).map(func(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.y)), W._radii(21, 0.018, 0.018), "brass", 5)
					tm.pop())
			for k in n:
				Kit.rope(tm, on.call(float(k) / n, 0.6), on.call((k + 1.0) / n, 0.6), 0.14, 0.012)
		"birds":      # pales, and every third one is let to somebody
			rails.call([0.3, 0.72], "timber_old", 0.034)
			step.call(0.24, func(k: int, at: Vector3) -> void:
				var tall := 0.92 if k % 5 else 1.25
				J.plank(tm, at + Vector3(0, tall * 0.5, 0), Vector3(0.12, tall, 0.03), "boards_grey", 12180 + k, {"arris": 0.012})
				if k % 5 == 0:
					tm.push_at(at + Vector3(0, tall, 0), yaw)
					tm.box(Vector3(0, 0.13, 0), Vector3(0.22, 0.26, 0.2), ["shutter_clay", "shutter_slate", "boards", "shutter_moss"][(k / 5) % 4], Vector3.ZERO, false)
					tm.blob(Vector3(0, 0.15, 0.1), Vector3(0.036, 0.036, 0.01), "ancient_dark", 9, 4)
					tm.tube([Vector3(0, 0.07, 0.09), Vector3(0, 0.07, 0.17)], [0.009, 0.009], "timber_old", 5)
					for s: float in [-1.0, 1.0]:
						tm.box(Vector3(s * 0.075, 0.3, 0.01), Vector3(0.19, 0.018, 0.3), "timber_old", Vector3(0, 0, -s * 38.0), false)
					tm.pop())
		"candles":      # the ends of every candle that ever failed, burnt out along the wall
			wall.call(0.5, "stone_warm_cut")
			step.call(0.5, func(_k: int, at: Vector3) -> void:
				for q in 1 + r.randi() % 3:
					var e := at + Vector3(r.randfn(0, 0.09), 0.5, r.randfn(0, 0.06))
					var s := r.randf_range(0.05, 0.22)
					tm.lathe(e, [Vector2(0.085, 0), Vector2(0.06, 0.02), Vector2(0.045, s * 0.6), Vector2(0.045, s), Vector2(0.03, s - 0.012), Vector2(0, s - 0.014)], 9, "wax"))
		"cider":      # apple trees tied out flat
			for k in n + 1:
				_stake(tm, on.call(float(k) / n, 0.0), 1.3, 0.055, 12200 + k)
			rails.call([0.5, 0.85, 1.2], "timber_old", 0.022)
			step.call(1.6, func(k: int, at: Vector3) -> void:
				var x3 := Vector3(d.x, 0, d.y)
				Kit.limb(tm, [at - Vector3(0, 0.1, 0), at + Vector3(0, 0.6, 0), at + Vector3(0.02, 1.3, 0)], 0.055, 0.025, "bark", 12210 + k, 8, 0.12, 0.6)
				for y: float in [0.5, 0.85, 1.2]:
					for s: float in [-1.0, 1.0]:
						Kit.limb(tm, [at + Vector3(0, y - 0.12, 0), at + x3 * s * 0.3 + Vector3(0, y, 0), at + x3 * s * 0.72 + Vector3(0, y + 0.04, 0)], 0.028, 0.01, "bark", 12220 + k, 6, 0.15, 0.4)
						tm.herb("ivy", at + x3 * s * 0.45 + Vector3(0, y - 0.05, 0), 0.5, r.randf() * TAU, MILK)
						W.apple(tm, at + x3 * s * r.randf_range(0.25, 0.65) + Vector3(0, y - 0.09, 0.05), "apple" if r.randf() < 0.7 else "apple_green"))
		"adventurer":      # what other people came at them with
			step.call(0.62, func(k: int, at: Vector3) -> void:
				if k % 4 == 0:
					W.sword(tm, at + Vector3(0, 0.5, 0), yaw + r.randfn(0, 25), Vector3(0, 0, 180 + r.randfn(0, 8)), 1.05)
				elif k % 4 == 1:
					_stake(tm, at, 0.72, 0.045, 12240 + k)
					W.round_shield(tm, at + Vector3(0, 0.62, 0.06), yaw, ["shutter_clay", "boards_grey", "shutter_moss", "shutter_slate"][(k / 4) % 4], 0.33)
				elif k % 4 == 2:
					W.axe(tm, at + Vector3(0, 0.42, 0), yaw, Vector3(0, 0, r.randfn(0, 6)), 0.95)
				else:
					tm.tube([at - Vector3(0, 0.25, 0), at + Vector3(0.05, 1.45, 0)], [0.024, 0.02], "timber_old", 6)
					W.helmet(tm, at + Vector3(0.05, 1.42, 0), yaw + r.randfn(0, 40), "iron_rust"))
			for k in n:
				Kit.rope(tm, on.call(float(k) / n, 0.42), on.call((k + 1.0) / n, 0.42), 0.1, 0.02)
		"musician":      # copper pipes hung by length; walk past with a stick
			for k in n + 1:
				_stake(tm, on.call(float(k) / n, 0.0), 1.12, 0.05, 12260 + k)
			rails.call([1.04], "timber_old", 0.036)
			step.call(0.17, func(k: int, at: Vector3) -> void:
				var s := 0.38 + 0.36 * absf(sin(k * 0.31 + a.x))
				tm.tube([at + Vector3(0, 1.04, 0), at + Vector3(0, 0.96, 0)], [0.006, 0.006], "rope", 4)
				tm.tube([at + Vector3(0, 0.96, 0), at + Vector3(r.randfn(0, 0.008), 0.96 - s, r.randfn(0, 0.012))], [0.024, 0.024], ["copper", "verdigris", "brass"][k % 3], 8))
		"painter":      # each pale the end of a pot
			rails.call([0.3, 0.68], "timber_old", 0.034)
			step.call(0.2, func(k: int, at: Vector3) -> void:
				tm.push_at(at, yaw, Vector3(0, 0, r.randfn(0, 1.5)))
				var tall := 0.92 + 0.12 * sin(k * 0.9)
				J.plank(tm, Vector3(0, tall * 0.5, 0.03), Vector3(0.135, tall, 0.028), ["paint_blue", "paint_cream", "shutter_clay", "paint_ochre", "shutter_moss", "shutter_slate", "paint_red", "paint_green", "boards_grey"][(k * 5 + int(long)) % 9], 12280 + k, {"arris": 0.02})
				tm.pop())
		"carver":      # posts that were only going to be posts
			step.call(1.45, func(k: int, at: Vector3) -> void:
				J.beam(tm, at - Vector3(0, 0.3, 0), at + Vector3(0, 0.95, 0), 0.24, 0.24, "timber_old", 12300 + k, {"arris": 0.05})
				tm.tube([at + Vector3(0, 0.7, 0), at + Vector3(0, 0.78, 0)], [0.15, 0.15], "timber_old", 9)
				Art._beast_head(tm, Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at + Vector3(0, 0.98, 0)), 0.62, "timber_old", k % 3))
			rails.call([0.4, 0.75], "bark", 0.05)
		"hunter":      # shed antlers, picked up in spring, woven till they hold
			rails.call([0.4, 0.8], "bark", 0.042)
			for k in n + 1:
				_stake(tm, on.call(float(k) / n, 0.0), 1.05, 0.06, 12320 + k, "bark")
			step.call(0.5, func(k: int, at: Vector3) -> void:
				var x3 := Vector3(d.x, 0, d.y) * (1.0 if k % 2 else -1.0)
				var pts := [at, at + x3 * 0.12 + Vector3(0, 0.3, 0.04), at + x3 * 0.36 + Vector3(0, 0.62, 0.0), at + x3 * 0.33 + Vector3(0, 1.0, -0.03)]
				tm.tube(pts, [0.036, 0.032, 0.026, 0.006], "bone", 7)
				for q: Array in [[1, 0.24], [2, -0.2], [2, 0.26]]:
					var e: Vector3 = pts[q[0]]
					tm.tube([e, e - x3 * float(q[1]) * 0.7 + Vector3(0, 0.12, 0.03), e - x3 * float(q[1]) + Vector3(0, 0.3, 0.02)], [0.024, 0.018, 0.004], "bone", 6))
		"cats":      # a warm wall, and the people it is for
			wall.call(0.48, "stone_warm_cut")
			if front:
				step.call(1.3, func(k: int, at: Vector3) -> void: Stall.cat(tm, at + Vector3(0, 0.52, 0), yaw + r.randf_range(-70, 70), ["fur", "fur_pale", "fur_dark"][(k + int(long)) % 3]))
		"clocks":      # wheels too worn to keep time still fill a gap
			for k in n + 1:
				_stake(tm, on.call(float(k) / n, 0.0), 1.0, 0.055, 12340 + k)
			rails.call([0.08, 0.95], "timber_old", 0.034)
			var x := 0.3
			var j := 0
			while x < long - 0.2:
				var s: float = [0.36, 0.24, 0.3, 0.2][j % 4]
				tm.push_at(on.call(x / long, 0.5 + 0.09 * sin(j * 2.0)), yaw)
				_wheel(tm, s, 14 + j % 3 * 4, ["iron_rust", "verdigris", "brass", "copper"][(j + int(long)) % 4])
				tm.pop()
				x += s + ([0.24, 0.3, 0.2, 0.36][j % 4] as float) + 0.03
				j += 1


static func _wheel(tm: TownMesh, rad: float, teeth: int, mat: String) -> void:
	tm.tube(W._arc_v(Vector3.ZERO, rad * 0.86, 22), W._radii(23, 0.03, 0.03), mat, 6)
	tm.tube(W._arc_v(Vector3.ZERO, rad * 0.2, 12), W._radii(13, 0.026, 0.026), mat, 5)
	for k in teeth:
		var a := TAU * k / teeth
		tm.box(Vector3(cos(a), sin(a), 0) * rad * 0.97, Vector3(rad * 0.15, 0.035, 0.04), mat, Vector3(0, 0, rad_to_deg(a)), false)
	for k in 5:
		var a := TAU * k / 5.0
		tm.tube([Vector3(cos(a), sin(a), 0) * rad * 0.2, Vector3(cos(a), sin(a), 0) * rad * 0.86], [0.02, 0.016], mat, 5)


## One thing in the corner of the garden by the road that nobody else in town has.
static func _heart(tm: TownMesh, low: Callable, who: String, at: Vector2, side: float, r: RandomNumberGenerator) -> void:
	var c := Kit.on(low, at.x, at.y)
	tm.push_at(c, side * 24.0)
	match who:
		"fisher":      # half a boat stood on end, with a bench in it
			tm.pop()
			tm.push_at(c, side * 30.0)
			J.sheet(tm, 14, 12, "shutter_slate", Vector3.BACK, Vector2(2.4, 2.4), func(u: float, v: float) -> Vector3:
				var t := u * 2.0 - 1.0
				var half := 0.72 * pow(maxf(1.0 - pow(v, 2.6), 0.0), 0.7)
				return Vector3(t * half, v * 2.25 - 0.1, -0.5 * (1.0 - t * t) * (1.0 - 0.5 * v * v)), true)
			for s: float in [-1.0, 1.0]:
				var rim := []
				for k in 11:
					var v := k / 10.0
					rim.append(Vector3(s * (0.72 * pow(maxf(1.0 - pow(v, 2.6), 0.0), 0.7) + 0.01), v * 2.25 - 0.1, 0.01))
				tm.tube(rim, W._radii(11, 0.04, 0.04), "timber_old", 7)
			J.plank(tm, Vector3(0, 0.46, -0.12), Vector3(1.3, 0.07, 0.42), "timber_old", 12400, {"arris": 0.015})
			tm.add_shape(TownMesh.box_shape(Vector3(1.3, 1.8, 0.5)), Transform3D(Basis(), Vector3(0, 0.8, -0.2)), "timber")
		"gardener":      # a scarecrow better dressed than its owner
			J.beam(tm, Vector3(0, -0.3, 0), Vector3(0, 1.5, 0), 0.08, 0.08, "timber_old", 12404, {"arris": 0.01})
			tm.tube([Vector3(-0.62, 1.22, 0), Vector3(0.62, 1.28, 0)], [0.035, 0.035], "timber_old", 6)
			J.sheet(tm, 16, 8, "cloth_wine", Vector3.UP, Vector2(1.6, 0.9), func(u: float, v: float) -> Vector3:
				var a := TAU * u
				return Vector3(cos(a) * lerpf(0.16, 0.33, v), lerpf(1.36, 0.55, v) + 0.03 * sin(a * 5.0) * v, sin(a) * lerpf(0.11, 0.26, v)), true)
			for s: float in [-1.0, 1.0]:
				tm.tube([Vector3(s * 0.12, 1.28, 0), Vector3(s * 0.4, 1.2, 0), Vector3(s * 0.58, 1.02, 0)], [0.09, 0.085, 0.11], "cloth_wine", 8)
				tm.herb("meadow", Vector3(s * 0.6, 0.95, 0), 0.5, s, SUN)
			tm.blob(Vector3(0, 1.58, 0), Vector3(0.17, 0.2, 0.17), "sackcloth", 12, 9)
			tm.lathe(Vector3(0, 1.68, 0), [Vector2(0.4, -0.03), Vector2(0.38, 0.0), Vector2(0.17, 0.05), Vector2(0.13, 0.22), Vector2(0, 0.24)], 14, "straw")
			for s: float in [-0.06, 0.06]:
				tm.blob(Vector3(s, 1.6, 0.16), Vector3(0.02, 0.026, 0.012), "coal", 6, 4)
			for k in 5:
				tm.herb("box", Vector3(-0.7 + k * 0.32, 0.02, 0.55 + 0.1 * (k % 2)), 0.6, k, MILK)
		"woodcutter":
			tm.cyl(Vector3(0, -0.15, 0), 0.36, 0.7, "log", 14)
			W.axe(tm, Vector3(0.02, 0.92, 0), 20, Vector3(0, 0, 200), 0.9)
			for k in 12:
				var q := Vector3(r.randfn(0, 0.5), 0.05, r.randfn(0, 0.35))
				tm.tube([q, q + Vector3(cos(k), 0.05, sin(k)) * 0.3], [0.07, 0.06], "bark", 6)
		"beekeeper":
			for k in 2:
				F.stool(tm, Vector3(k * 0.75 - 0.4, 0, 0))
				tm.lathe(Vector3(k * 0.75 - 0.4, 0.45, 0), [Vector2(0.27, 0), Vector2(0.29, 0.07), Vector2(0.27, 0.1), Vector2(0.28, 0.17), Vector2(0.25, 0.2), Vector2(0.25, 0.28), Vector2(0.19, 0.32), Vector2(0.18, 0.38), Vector2(0.08, 0.44), Vector2(0, 0.46)], 14, "straw")
				tm.blob(Vector3(k * 0.75 - 0.4, 0.53, 0.28), Vector3(0.05, 0.035, 0.02), "ancient_dark", 8, 4)
		"potter":      # a jar taller than the potter, with a face
			J.turned(tm, Vector3(0, -0.05, 0), [Vector2(0.28, 0), Vector2(0.34, 0.06), Vector2(0.55, 0.55), Vector2(0.6, 0.95), Vector2(0.48, 1.35), Vector2(0.3, 1.55), Vector2(0.28, 1.68), Vector2(0.36, 1.76), Vector2(0.33, 1.78), Vector2(0.24, 1.66), Vector2(0, 1.5)], 24, "clay")
			for s: float in [-1.0, 1.0]:
				tm.tube([Vector3(s * 0.12, 1.18, 0.53), Vector3(s * 0.2, 1.24, 0.5), Vector3(s * 0.3, 1.2, 0.44)], [0.02, 0.035, 0.02], "clay", 6)
				tm.blob(Vector3(s * 0.2, 1.1, 0.535), Vector3(0.06, 0.035, 0.03), "paint_blue", 9, 5)
			tm.tube([Vector3(0, 1.12, 0.55), Vector3(0, 0.95, 0.66), Vector3(0, 0.88, 0.6)], [0.03, 0.06, 0.02], "clay", 7)
			tm.tube([Vector3(-0.17, 0.76, 0.565), Vector3(0, 0.7, 0.6), Vector3(0.17, 0.76, 0.565)], [0.02, 0.032, 0.02], "clay", 6)
			tm.herb("trail", Vector3(0, 1.66, 0), 1.2, 0, RED)
			tm.add_shape(TownMesh.cyl_shape(0.55, 1.6), Transform3D(Basis(), Vector3(0, 0.8, 0)), "stone")
		"quilter", "cats":
			F.bench(tm, Vector3(0, 0, -0.1), 0, 1.6)
			if who == "cats":
				Stall.cat(tm, Vector3(-0.35, 0.5, -0.1), -20, "fur_dark")
				for k in 3:
					tm.lathe(Vector3(0.2 + k * 0.24, 0.0, 0.42), [Vector2(0.06, 0), Vector2(0.1, 0.05), Vector2(0.09, 0.055), Vector2(0, 0.025)], 11, ["paint_blue", "clay", "paint_cream"][k])
			else:
				W.basket(tm, Vector3(0.35, 0.5, -0.1), "yarn", r, 0.8)
				J.cushion(tm, Vector3(-0.35, 0.56, -0.1), Vector3(0.44, 0.14, 0.4), "cloth_rose", 12420)
		"stargazer":      # a ring of small stones that knows midsummer, and a seat to check it from
			for k in 9:
				var a := TAU * k / 9.0
				if k == 2:
					continue
				Stones.block(tm, Vector3(cos(a) * 0.72, 0.2, sin(a) * 0.55), Vector3(0.17, 0.55 + 0.15 * (k % 2), 0.14), "ancient_cut", Vector3(r.randfn(0, 4), rad_to_deg(-a), r.randfn(0, 4)), 3, 0.1)
			tm.blob(Vector3(0, 0.12, 0), Vector3(0.14, 0.14, 0.14), "brass", 12, 8)
		"birds":
			tm.tube([Vector3(0, -0.2, 0), Vector3(0, 0.75, 0)], [0.09, 0.07], "timber_old", 9)
			J.turned(tm, Vector3(0, 0.72, 0), [Vector2(0.08, 0), Vector2(0.42, 0.1), Vector2(0.45, 0.16), Vector2(0.4, 0.15), Vector2(0.1, 0.08), Vector2(0, 0.08)], 20, "ancient_smooth")
			tm.cyl(Vector3(0, 0.83, 0), 0.37, 0.012, "water", 16)
			for k in 3:
				var a := k * 2.2 + 0.4
				tm.push_at(Vector3(cos(a) * 0.42, 0.88, sin(a) * 0.42), rad_to_deg(-a) + 70.0)
				tm.tube([Vector3(0, 0.02, -0.13), Vector3(0, 0.05, -0.04), Vector3(0, 0.07, 0.03), Vector3(0, 0.12, 0.065), Vector3(0, 0.125, 0.1)], [0.008, 0.045, 0.05, 0.032, 0.004], ["feather", "feather_red", "feather_dark"][k], 8)
				tm.pop()
		"candles":      # one candle, as an advertisement
			J.turned(tm, Vector3(0, -0.05, 0), [Vector2(0.5, 0), Vector2(0.52, 0.12), Vector2(0.34, 0.2), Vector2(0.3, 0.26), Vector2(0.27, 1.6), Vector2(0.29, 1.68), Vector2(0.2, 1.62), Vector2(0, 1.58)], 20, "wax")
			for k in 9:
				var a := k * 2.4
				var y := r.randf_range(0.6, 1.3)
				tm.tube([Vector3(cos(a) * 0.265, 1.64, sin(a) * 0.265), Vector3(cos(a) * 0.29, (1.64 + y) * 0.5, sin(a) * 0.29), Vector3(cos(a) * 0.29, y, sin(a) * 0.29)], [0.035, 0.032, 0.05], "wax", 7)
			tm.tube([Vector3(0, 1.55, 0), Vector3(0.02, 1.78, 0.01), Vector3(0.06, 1.86, 0.01)], [0.022, 0.02, 0.016], "coal", 6)
			tm.add_shape(TownMesh.cyl_shape(0.4, 1.6), Transform3D(Basis(), Vector3(0, 0.8, 0)), "stone")
		"cider":
			for k in 3:
				var q := Vector3(-0.35 + k * 0.7, 0.33, 0) if k < 2 else Vector3(0, 0.88, 0)
				tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), q))
				F.barrel(tm, Vector3(0, -0.4, 0), true)
				tm.pop()
			W.tankard(tm, Vector3(0.1, 1.23, 0.1), 40)
		"adventurer":      # a dragon's skull with geraniums in it
			tm.push(Transform3D(Basis(Vector3.UP, 0.3).scaled(Vector3.ONE * 5.2), Vector3(0, 0.02, 0)))
			W.skull(tm, Vector3(0, -0.034, 0), 0, 1.0)
			tm.pop()
			for e: Array in [[-0.32, 0.75], [0.3, 0.8], [0.0, 0.95]]:
				tm.herb("flowers", Vector3(e[0], e[1], 0), 0.75, e[0], RED)
		"musician":      # a horn as a planter
			tm.tube([Vector3(-0.7, 0.05, 0), Vector3(-0.2, 0.12, 0.05), Vector3(0.25, 0.35, 0.02), Vector3(0.45, 0.8, 0), Vector3(0.5, 1.15, 0)], [0.04, 0.07, 0.12, 0.2, 0.4], "brass", 16)
			tm.herb("flowers", Vector3(0.5, 1.12, 0), 1.0, 0, VIOLET)
			F.stool(tm, Vector3(-0.5, 0, 0.35))
		"painter":
			for s: float in [-0.4, 0.4]:
				tm.tube([Vector3(s, -0.1, 0.2), Vector3(s * 0.15, 1.7, 0)], [0.03, 0.022], "timber_old", 6)
			tm.tube([Vector3(0, -0.1, -0.5), Vector3(0, 1.6, 0)], [0.03, 0.022], "timber_old", 6)
			J.plank(tm, Vector3(0, 0.62, 0.17), Vector3(0.9, 0.05, 0.1), "timber_old", 12440, {"arris": 0.01})
			W.wall_sheet(tm, Vector3(0, 1.05, 0.13), 0, Vector2(0.85, 0.75))
		"carver":      # it asked not to be finished
			tm.tube([Vector3(0, -0.2, 0), Vector3(0.02, 0.6, 0), Vector3(0, 1.1, 0.02)], [0.4, 0.37, 0.33], "bark", 14)
			Art._beast_head(tm, Transform3D(Basis(), Vector3(0, 1.1, 0.05)), 1.5, "timber_old", 1)
			W.hammer(tm, Vector3(0.48, 0.03, 0.25), 60, Vector3(0, 0, 90), 0.36)
			tm.add_shape(TownMesh.cyl_shape(0.4, 1.7), Transform3D(Basis(), Vector3(0, 0.85, 0)), "timber")
		"hunter":
			for s: float in [-0.55, 0.55]:
				_stake(tm, Vector3(s, 0, 0), 1.5, 0.05, 12460 + int(s * 4), "bark")
			tm.tube([Vector3(-0.75, 1.44, 0), Vector3(0.75, 1.46, 0)], [0.034, 0.03], "bark", 7)
			for k in 3:
				tm.tube([Vector3(-0.4 + k * 0.4, 1.44, 0), Vector3(-0.4 + k * 0.4, 1.1, 0.02)], [0.008, 0.008], "rope", 4)
				tm.tube([Vector3(-0.4 + k * 0.4, 1.12, 0.02), Vector3(-0.38 + k * 0.4, 0.95, 0.03), Vector3(-0.4 + k * 0.4, 0.7, 0.02)], [0.03, 0.08, 0.03], "fur_dark" if k % 2 else "fur", 8)
		"clocks":      # flowers that open one after another, planted in a ring with a hand to point at them
			for k in 12:
				var a := TAU * k / 12.0
				tm.herb(["daisy", "bells", "flowers"][k % 3], Vector3(cos(a) * 0.7, 0.02, sin(a) * 0.6), 0.55, a, [SUN, VIOLET, PINK, MILK][k % 4])
			tm.lathe(Vector3(0, 0, 0), [Vector2(0.2, 0), Vector2(0.2, 0.3), Vector2(0.3, 0.36), Vector2(0.3, 0.42), Vector2(0, 0.42)], 14, "ancient_smooth")
			tm.tube([Vector3(0, 0.42, 0), Vector3(-0.18, 0.72, -0.05)], [0.03, 0.012], "brass", 6)
	tm.pop()
