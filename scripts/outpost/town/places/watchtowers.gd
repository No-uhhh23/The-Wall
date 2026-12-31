extends RefCounted
## The four towers at the corners of town, one to a wind. Each is kept by a different watch, and they have
## had a long time to make it their own: storks on the first, a horn on the second as long as a cart,
## a bell in a dead oak, and the beacon that brings people home.
## Drawn in a frame of their own: the door on +Z, looking at the town.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Details := preload("res://scripts/outpost/town/town_details.gd")
const TownFx := preload("res://scripts/outpost/town/town_fx.gd")
const STORKS := Vector2(-244, 18)
const HORN := Vector2(244, 18)
const BELL := Vector2(-233, -178)
const BEACON := Vector2(233, -178)


static func draw(tm: TownMesh, h: Callable) -> void:
	_storks(tm, _in(tm, h, STORKS, 98.0))
	tm.pop()
	_horn(tm, _in(tm, h, HORN, -98.0))
	tm.pop()
	_bell(tm, _in(tm, h, BELL, 52.0))
	tm.pop()
	_beacon(tm, _in(tm, h, BEACON, -52.0))
	tm.pop()


static func finish(root: Node3D, h: Callable) -> void:
	TownFx.light(root, Kit.on(h, STORKS.x, STORKS.y, 9.4), Color(1, 0.72, 0.4), 1.4, 9)
	TownFx.light(root, Kit.on(h, BEACON.x, BEACON.y, 12.6), Color(1, 0.55, 0.22), 2.6, 15)


## Steps into the tower's own frame; the ground there comes back as low.call(x, z).
static func _in(tm: TownMesh, h: Callable, at: Vector2, yaw: float) -> Callable:
	var o := Kit.on(h, at.x, at.y)
	tm.push_at(o, yaw)
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	return func(x: float, z: float) -> float:
		var w := turn * Vector3(x, 0, z)
		return float(h.call(at.x + w.x, at.y + w.z)) - o.y


# ---------------------------------------------------------------- pieces

## A round tower of laid stone, thinner as it rises. `way_in`: half the angle left open for a door on +Z.
## rows: 4 gives every stone flat faces and worn edges (seen from near by); with 2 they are cushions.
static func _drum(tm: TownMesh, y0: float, y1: float, r0: float, r1: float, count: int, key: String, seed_value: int, way_in := 0.0, door_h := 2.3, slits := [], rows := 2) -> void:
	var r := J.dice(seed_value)
	var y := y0
	var row := 0
	while y < y1 - 0.12:
		var tall := minf(r.randf_range(0.42, 0.6), y1 - y)
		var rad := lerpf(r0, r1, pow(clampf((y - y0) / (y1 - y0), 0, 1), 0.8))
		var a := r.randf() * 0.3
		var stop := a + TAU
		while a < stop - 0.06:
			var step := minf(TAU / count * r.randf_range(0.72, 1.3), stop - a)
			var m := a + step * 0.5
			var off := absf(wrapf(m - PI / 2, -PI, PI))
			a += step
			var open := off < way_in + step * 0.32 and y < door_h
			for s: Array in slits:      # [angle, height]
				if absf(wrapf(m - float(s[0]), -PI, PI)) < step * 0.5 and absf(y + tall * 0.5 - float(s[1])) < 0.4:
					open = true
			if open:
				continue
			var proud := r.randf_range(-0.02, 0.03)
			Stones.block(tm, Vector3(cos(m) * (rad - 0.22 + proud), y + tall * 0.5, sin(m) * (rad - 0.22 + proud)), Vector3(step * rad - 0.015, tall - 0.012, 0.5), key,
				Vector3(-rad_to_deg(atan2(r0 - r1, y1 - y0)), 90.0 - rad_to_deg(m), r.randfn(0, 0.3)), rows, 0.026)
		y += tall
		row += 1
	tm.lathe(Vector3(0, y0, 0), [Vector2(r0 - 0.36, 0), Vector2(r1 - 0.36, y1 - y0), Vector2(0, y1 - y0)], 14, "stone_dark")
	tm.add_shape(TownMesh.cyl_shape((r0 + r1) * 0.5 + 0.05, y1 - y0), Transform3D(Basis(), Vector3(0, (y0 + y1) * 0.5, 0)), "stone")


## A door of old boards in a stone frame, its sill on the ground at z.
static func _door(tm: TownMesh, z: float, w: float, high: float, mat: String, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var n := 5
	for k in n:
		var x := (k - (n - 1) * 0.5) * w / n
		J.plank(tm, Vector3(x, high * 0.5, z), Vector3(w / n - 0.012, high - 0.03 * r.randf(), 0.07), mat, seed_value + k, {"arris": 0.014, "rough": 0.006})
	for y: float in [0.45, high - 0.45]:
		J.plank(tm, Vector3(0, y, z + 0.045), Vector3(w * 0.96, 0.09, 0.03), "iron_rust", seed_value + int(y * 9.0), {"arris": 0.01, "rough": 0.004})
		for q: float in [-0.4, -0.13, 0.13, 0.4]:
			tm.blob(Vector3(q * w, y, z + 0.07), Vector3(0.03, 0.03, 0.02), "iron_rust", 6, 3)
	var ring := []
	for k in 11:
		ring.append(Vector3(w * 0.3 + sin(TAU * k / 10.0) * 0.07, high * 0.47 + cos(TAU * k / 10.0) * 0.07, z + 0.07))
	tm.tube(ring, W._radii(11, 0.012, 0.012), "iron", 4)
	for sx: float in [-1.0, 1.0]:
		var y := 0.0
		while y < high:
			var t := minf(r.randf_range(0.5, 0.75), high + 0.02 - y)
			Stones.block(tm, Vector3(sx * (w * 0.5 + 0.15), y + t * 0.5, z + 0.05), Vector3(0.32, t - 0.012, 0.5), "ancient_cut", Vector3(0, r.randfn(0, 1.5), 0), 3, 0.05)
			y += t
	Stones.block(tm, Vector3(0, high + 0.2, z + 0.08), Vector3(w + 0.95, 0.42, 0.58), "ancient_cut", Vector3(0, 0, r.randfn(0, 1.0)), 5, 0.06)
	Stones.block(tm, Vector3(0, 0.02, z + 0.3), Vector3(w + 0.3, 0.2, 0.75), "ancient_cut", Vector3.ZERO, 4, 0.05)


## An eight-sided watch room of timber, wider than what carries it. Boards to the waist, open over that,
## with shutters propped here and there on a stick.
static func _cabin(tm: TownMesh, y: float, rad: float, tall: float, boards: String, seed_value: int, shut := [2, 5], under := 2.2) -> void:
	var r := J.dice(seed_value)
	var at := func(k: float, q: float, up: float) -> Vector3:
		var a := TAU * (k + 0.5) / 8.0
		return Vector3(cos(a) * q, y + up, sin(a) * q)
	J.slab(tm, J.disc(rad + 0.16, 8, 0.0, 1), y - 0.14, y, "floor_dark", seed_value, 0.015)
	for k in 8:
		var p: Vector3 = at.call(k, rad, 0.0)
		J.beam(tm, p - Vector3(0, 0.12, 0), at.call(k, rad * 0.985, tall), 0.2, 0.2, "timber_old", seed_value + k, {"arris": 0.03, "rough": 0.012})
		# struts from the tower to the foot of every post
		J.beam(tm, at.call(k, under - 0.1, -1.35), at.call(k, rad - 0.06, -0.1), 0.17, 0.15, "timber_old", seed_value + 20 + k, {"arris": 0.026, "rough": 0.012, "bow": Vector3(0, -0.08, 0)})
		var q: Vector3 = at.call(k + 1, rad, 0.0)
		var along := (q - p)
		var out := (p + q).normalized() * Vector3(1, 0, 1)
		var yaw := rad_to_deg(atan2(out.x, out.z))
		for up: float in [0.04, 1.02, tall - 0.06]:
			J.beam(tm, p + Vector3(0, up, 0), q + Vector3(0, up, 0), 0.13, 0.17, "timber_old", seed_value + 40 + k + int(up * 7.0), {"arris": 0.02, "rough": 0.01})
		var n := 6
		for i in n:
			var c := p + along * ((i + 0.5) / n) + Vector3(0, 0.52 + r.randf_range(-0.015, 0.015), 0) + out * 0.03
			tm.push_at(c, yaw)
			J.plank(tm, Vector3.ZERO, Vector3(along.length() / n - 0.012, 1.12, 0.045), boards, seed_value + 70 + k * 7 + i, {"arris": 0.01, "rough": 0.006})
			tm.pop()
		for s: float in [0.0, 1.0]:      # knees under the plate
			var c: Vector3 = p.lerp(q, 0.03 if s == 0.0 else 0.97)
			J.beam(tm, c + Vector3(0, tall - 0.6, 0), p.lerp(q, 0.27 if s == 0.0 else 0.73) + Vector3(0, tall - 0.08, 0), 0.09, 0.09, "timber_old", seed_value + 130 + k * 2 + int(s), {"arris": 0.014, "bow": Vector3(0, -0.05, 0)})
		if k in shut:
			tm.push_at((p + q) * 0.5 + Vector3(0, tall - 0.14, 0) + out * 0.1, yaw, Vector3(-r.randf_range(40, 58), 0, 0))
			for i in 5:
				J.plank(tm, Vector3((i - 2) * along.length() * 0.17, -0.42, 0), Vector3(along.length() * 0.17 - 0.01, 0.84, 0.04), boards, seed_value + 160 + k + i, {"arris": 0.01, "rough": 0.005})
			J.plank(tm, Vector3(0, -0.2, 0.035), Vector3(along.length() * 0.8, 0.08, 0.035), "timber_old", k, {"arris": 0.01})
			J.plank(tm, Vector3(0, -0.66, 0.035), Vector3(along.length() * 0.8, 0.08, 0.035), "timber_old", k + 1, {"arris": 0.01})
			tm.pop()
	tm.add_shape(TownMesh.cyl_shape(rad, tall), Transform3D(Basis(), Vector3(0, y + tall * 0.5, 0)), "timber")


## A ladder that has been climbed every night for years: the rungs are hollow in the middle.
static func _ladder(tm: TownMesh, a: Vector3, b: Vector3, seed_value: int, wide := 0.5) -> void:
	var d := (b - a).normalized()
	var side := d.cross(Vector3.UP).normalized() if absf(d.y) < 0.99 else Vector3.RIGHT
	for s: float in [-0.5, 0.5]:
		Kit.limb(tm, [a + side * wide * s, a.lerp(b, 0.5) + side * wide * s + d.cross(side) * 0.03, b + side * wide * s], 0.05, 0.036, "pole_grey", seed_value + int(s * 4.0), 7, 0.06, 0.3)
	var n := int(a.distance_to(b) / 0.34)
	for k in n:
		var p := a.lerp(b, (k + 0.6) / n)
		tm.tube([p - side * wide * 0.58, p + Vector3(0, -0.012, 0), p + side * wide * 0.58], [0.021, 0.017, 0.021], "timber_old", 6)


static func _pennant(tm: TownMesh, foot: Vector3, tall: float, long: float, dye: String, seed_value: int, way := Vector3(0.9, 0, 0.45)) -> void:
	tm.tube([foot, foot + Vector3(0.02, tall * 0.6, 0), foot + Vector3(-0.02, tall, 0.03)], [0.04, 0.032, 0.018], "timber_old", 6)
	var dir := way.normalized()
	var across := dir.cross(Vector3.UP)
	J.cloth(tm, 10, 4, dye, 1, Vector2(long, 0.7), func(u: float, v: float) -> Vector3:
		return foot + Vector3(0, tall - 0.1 - 0.7 * v * (1.0 - 0.6 * u) - 0.35 * u * u * long * 0.4 - 0.2 * u, 0) + dir * u * long + across * 0.16 * sin(u * 8.0 + seed_value) * u, "rtb")


## What gathers at the foot of a tower: fallen stone, weeds, things leaned there.
static func _foot(tm: TownMesh, low: Callable, rad: float, seed_value: int, n := 7) -> void:
	var r := J.dice(seed_value)
	for k in n:
		var a := PI / 2 + 0.75 + (TAU - 1.5) * (k + r.randf() * 0.7) / n
		var p := Vector2(cos(a), sin(a)) * (rad + r.randf_range(0.15, 0.5))
		if k % 2 == 0:
			Kit.rubble(tm, low, p, 0.45, 3, r.randf_range(0.3, 0.55), seed_value + k)
		tm.herb(["bells", "ivy", "daisy", "bush", "spikes"][k % 5], Kit.on(low, p.x * 1.12, p.y * 1.12, -0.02), r.randf_range(0.8, 1.25), r.randf() * TAU, [Color(0.55, 0.5, 0.8), Color(0.95, 0.9, 0.75), Color(0.85, 0.5, 0.45)][k % 3])


# ---------------------------------------------------------------- the four

## The south-west tower. The watch gave up on a weathervane when the storks took the roof.
static func _storks(tm: TownMesh, low: Callable) -> void:
	_drum(tm, -0.6, 6.6, 2.5, 1.95, 13, "stone_cut", 7100, 0.3, 2.25, [[-0.6, 4.2], [2.4, 3.3], [4.2, 5.0]])
	_door(tm, 2.22, 1.05, 2.1, "boards_blue", 7101)
	for k in 10:      # a course of corbels carries the room
		var a := TAU * k / 10.0
		Stones.block(tm, Vector3(cos(a) * 2.05, 6.5, sin(a) * 2.05), Vector3(0.36, 0.4, 0.7), "ancient_cut", Vector3(0, 90 - rad_to_deg(a), 0), 3, 0.05)
	_cabin(tm, 7.3, 2.75, 2.35, "boards_blue", 7110, [1, 4, 6], 2.0)
	# a hat with a lean to it, as if it had been put on in a hurry
	tm.cone_roof(Vector3(0, 9.6, 0), 3.35, 3.7, "shingle_teal", 16, Vector3(0.55, 0, 0.2), 0.4)
	_nest(tm, Vector3(0.5, 12.75, 0.18))
	F.lantern(tm, Vector3(0, 9.5, 0), "lantern", 1.6)
	W.bow(tm, Vector3(1.6, 8.4, 2.66), 0, Vector3(0, 0, 14), 1.5)
	# a basket on a rope brings the supper up, and the empty dish down
	J.beam(tm, Vector3(-0.9, 9.35, 1.6), Vector3(-1.35, 9.55, 4.0), 0.13, 0.13, "timber_old", 7140, {"arris": 0.02})
	var hook := Vector3(-1.33, 9.45, 3.85)
	tm.tube([hook, Vector3(-1.33, 1.75, 3.85)], [0.014, 0.014], "rope", 4)
	W.basket(tm, Vector3(-1.33, 1.42, 3.85), "bread", J.dice(7141), 0.95)
	for q: float in [-0.2, 0.2]:
		tm.tube([Vector3(-1.33, 1.85, 3.85), Vector3(-1.33 + q * 0.6, 1.62, 3.85)], [0.01, 0.01], "rope", 4)
	# the bench by the door, and the game that has been going since autumn
	tm.push_at(Kit.on(low, 1.75, 3.0), 14.0)
	F.bench(tm, Vector3.ZERO, 180, 1.7)
	tm.pop()
	F.stool(tm, Kit.on(low, 2.2, 3.95))
	W.boots(tm, Kit.on(low, 0.95, 2.9), 200)
	Details.rain_barrel(tm, Kit.on(low, -2.35, 1.55))
	_foot(tm, low, 2.55, 7150)


static func _nest(tm: TownMesh, at: Vector3) -> void:
	var r := J.dice(7160)
	for k in 70:
		var a := r.randf() * TAU
		var q := r.randf_range(0.45, 0.85)
		var c := at + Vector3(cos(a) * q, r.randf_range(-0.05, 0.42), sin(a) * q)
		var t := Vector3(-sin(a), r.randfn(0, 0.22), cos(a)) + Vector3(cos(a), 0, sin(a)) * r.randfn(0, 0.35)
		tm.tube([c - t * 0.42, c + Vector3(cos(a), 0, sin(a)) * 0.1, c + t * r.randf_range(0.3, 0.6)], [0.016, 0.024, 0.008], "bark" if k % 3 else "pole_grey", 4)
	tm.lathe(at + Vector3(0, -0.1, 0), [Vector2(0.2, -0.2), Vector2(0.62, 0.05), Vector2(0.66, 0.35), Vector2(0.35, 0.3), Vector2(0, 0.26)], 10, "straw")
	_stork(tm, at + Vector3(0.05, 0.25, 0.1), 40.0, 1.0, false)
	_stork(tm, at + Vector3(-0.3, 0.2, -0.25), 210.0, 0.95, true)


## Standing on one leg, or with its bill thrown back to clatter.
static func _stork(tm: TownMesh, at: Vector3, yaw: float, s: float, loud: bool) -> void:
	tm.push_at(at, yaw)
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	tm.tube([Vector3(0.04, 0, 0), Vector3(0.05, 0.4, 0.03), Vector3(0.05, 0.78, -0.04)], [0.018, 0.024, 0.034], "cloth_rust", 6)
	if loud:
		tm.tube([Vector3(-0.06, 0, 0.02), Vector3(-0.06, 0.4, 0.05), Vector3(-0.05, 0.78, -0.04)], [0.018, 0.024, 0.034], "cloth_rust", 6)
	else:
		tm.tube([Vector3(-0.05, 0.78, -0.03), Vector3(-0.06, 0.52, 0.16), Vector3(-0.03, 0.45, -0.08)], [0.034, 0.024, 0.016], "cloth_rust", 6)
	tm.tube([Vector3(0, 0.72, -0.52), Vector3(0, 0.8, -0.3), Vector3(0, 0.88, 0.0), Vector3(0, 0.98, 0.24), Vector3(0, 1.12, 0.32)], [0.03, 0.13, 0.2, 0.15, 0.07], "feather", 10)
	for sx: float in [-1.0, 1.0]:      # black flight feathers folded over the tail
		tm.tube([Vector3(sx * 0.15, 0.95, 0.12), Vector3(sx * 0.17, 0.86, -0.2), Vector3(sx * 0.05, 0.7, -0.66)], [0.05, 0.1, 0.02], "feather_dark", 7)
	if loud:
		tm.tube([Vector3(0, 1.08, 0.3), Vector3(0, 1.36, 0.36), Vector3(0, 1.52, 0.2), Vector3(0, 1.47, 0.02)], [0.07, 0.045, 0.05, 0.065], "feather", 8)
		for q: float in [-1.0, 1.0]:
			tm.tube([Vector3(0, 1.47, -0.02), Vector3(0, 1.4 + 0.05 * q, -0.42)], [0.03, 0.008], "cloth_rust", 5)
	else:
		tm.tube([Vector3(0, 1.08, 0.3), Vector3(0, 1.3, 0.42), Vector3(0, 1.5, 0.36), Vector3(0, 1.58, 0.42)], [0.07, 0.045, 0.045, 0.065], "feather", 8)
		tm.tube([Vector3(0, 1.57, 0.46), Vector3(0, 1.46, 0.88)], [0.034, 0.008], "cloth_rust", 5)
	tm.pop()
	tm.pop()


## The south-east tower, at the cliff: a square one on spread feet. The horn on its gallery is blown for ships
## of the sky, for fog, and on the watchman's birthday.
static func _horn(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(7200)
	var tall := 6.4
	for side in 4:      # four battered walls of big rough stone
		tm.push_at(Vector3.ZERO, side * 90.0)
		var y := -0.6
		while y < tall - 0.1:
			var t := minf(r.randf_range(0.46, 0.66), tall - y)
			var half := lerpf(2.35, 1.85, (y + 0.6) / (tall + 0.6))
			var x := -half
			while x < half - 0.1:
				var w := minf(r.randf_range(0.6, 1.15), half - x)
				if half - x - w < 0.3:
					w = half - x
				if not (side == 0 and absf(x + w * 0.5) < 0.85 and y < 2.2) and not (side == 1 and absf(x + w * 0.5) < 0.4 and absf(y - 3.8) < 0.35):
					Stones.block(tm, Vector3(x + w * 0.5, y + t * 0.5, half - 0.24 + r.randf_range(-0.03, 0.04)), Vector3(w - 0.015, t - 0.012, 0.5), "ancient_cut" if r.randf() < 0.25 else "stone_dark_cut", Vector3(-4.0, r.randfn(0, 0.8), r.randfn(0, 0.5)), 2, 0.05)
				x += w
			y += t
		tm.pop()
	tm.box(Vector3(0, tall * 0.5 - 0.3, 0), Vector3(3.2, tall + 0.4, 3.2), "stone_dark", Vector3.ZERO, false)
	tm.add_shape(TownMesh.box_shape(Vector3(4.3, tall + 0.6, 4.3)), Transform3D(Basis(), Vector3(0, tall * 0.5 - 0.3, 0)), "stone")
	for sx: float in [-1.0, 1.0]:      # feet spread against the wind off the edge
		for sz: float in [-1.0, 1.0]:
			tm.push_at(Vector3(sx * 1.95, 0, sz * 1.95), rad_to_deg(atan2(sx, sz)))
			var g := float(low.call(sx * 2.4, sz * 2.4))
			for k in 5:
				Stones.block(tm, Vector3(0, g + 0.15 + k * 0.66, 0.62 - k * 0.17), Vector3(0.78 - k * 0.04, 0.7, 1.15 - k * 0.12), "ancient_cut", Vector3(-10, r.randfn(0, 1.5), 0), 4, 0.06)
			tm.pop()
	_door(tm, 2.05, 1.0, 2.05, "boards_red", 7210)
	# the gallery: joists right through the wall, a floor, a rail of crossed sticks
	for k in 5:
		var x := -1.9 + k * 0.95
		J.beam(tm, Vector3(x, tall + 0.08, -3.15), Vector3(x, tall + 0.08, 3.15), 0.2, 0.22, "timber_old", 7220 + k, {"arris": 0.03, "rough": 0.014})
	for k in 15:
		J.plank(tm, Vector3(0, tall + 0.24, -2.94 + k * 0.42), Vector3(5.5 + r.randf_range(-0.12, 0.12), 0.07, 0.4), "timber_old", 7230 + k, {"arris": 0.012, "rough": 0.008})
	var fl := tall + 0.27
	for side in 4:
		tm.push_at(Vector3.ZERO, side * 90.0)
		var reach := 3.0 if side % 2 == 0 else 2.65
		var half := 2.65 if side % 2 == 0 else 3.0
		for k in 5:
			var x := lerpf(-half, half, k / 4.0)
			J.beam(tm, Vector3(x, fl - 0.2, reach), Vector3(x, fl + 1.05, reach), 0.12, 0.12, "timber_old", 7250 + side * 5 + k, {"arris": 0.018, "rough": 0.008})
			if k < 4:
				var x1 := lerpf(-half, half, (k + 1) / 4.0)
				for s: float in [0.0, 1.0]:
					tm.tube([Vector3(x, fl + 0.12 + s * 0.8, reach + 0.03 * (s - 0.5)), Vector3(x1, fl + 0.92 - s * 0.8, reach + 0.03 * (s - 0.5))], [0.028, 0.024], "pole_grey", 5)
		J.beam(tm, Vector3(-half - 0.15, fl + 1.05, reach), Vector3(half + 0.15, fl + 1.08, reach), 0.13, 0.11, "timber_old", 7280 + side, {"arris": 0.03, "rough": 0.012})
		tm.pop()
	# the room within, limewashed, with a thatched saddle roof over all of it
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx * 1.6, fl - 0.1, sz * 1.7), Vector3(sx * 1.6, fl + 2.5, sz * 1.7), 0.22, 0.22, "timber_old", 7290 + int(sx * 2 + sz), {"arris": 0.035, "rough": 0.014})
			tm.add_shape(TownMesh.box_shape(Vector3(0.25, 2.5, 0.25)), Transform3D(Basis(), Vector3(sx * 1.6, fl + 1.25, sz * 1.7)), "timber")
	tm.hewn(Vector3(0, fl + 1.2, 1.62), Vector3(3.0, 2.4, 0.14), "limewash_ochre", Vector3.ZERO, false)
	tm.hewn(Vector3(1.54, fl + 1.2, 0.3), Vector3(0.14, 2.4, 2.6), "limewash_ochre", Vector3.ZERO, false)
	tm.hewn(Vector3(-1.54, fl + 1.2, 0.3), Vector3(0.14, 2.4, 2.6), "limewash_ochre", Vector3.ZERO, false)
	tm.box(Vector3(0.5, fl + 1.35, 1.71), Vector3(0.75, 0.85, 0.05), "pane", Vector3.ZERO, false)
	for q: float in [-1.0, 1.0]:
		J.plank(tm, Vector3(0.5 + q * 0.42, fl + 1.35, 1.75), Vector3(0.09, 1.02, 0.09), "timber_old", 3, {"arris": 0.014})
		J.plank(tm, Vector3(0.5, fl + 1.35 + q * 0.47, 1.75), Vector3(1.0, 0.09, 0.09), "timber_old", 4, {"arris": 0.014})
	J.plank(tm, Vector3(0.5, fl + 1.35, 1.745), Vector3(0.035, 0.86, 0.035), "timber_old", 5, {"arris": 0.006})
	tm.push_at(Vector3(0, 0, 0), 90.0)
	tm.gable_roof(Vector3.ZERO, 5.2, 4.2, fl + 2.45, 1.15, "thatch", 0.75, 0.12, 0.1, 0.34, "boards_red", false)
	tm.pop()
	# the horn: a whole larch, split, hollowed, bound up again with root, its mouth over the edge
	var horn := [Vector3(0.95, fl + 1.75, -0.6), Vector3(0.95, fl + 1.5, -1.8), Vector3(0.93, fl + 1.38, -3.2), Vector3(0.9, fl + 1.45, -4.4), Vector3(0.85, fl + 1.95, -5.4)]
	var path := Kit.curve(horn, 4)
	var rad := []
	for k in path.size():
		var t := float(k) / (path.size() - 1)
		rad.append(0.055 + 0.13 * t + 0.32 * pow(t, 7.0))
	tm.tube(Array(path), rad, "wood", 14, true)
	var back := []
	for k in rad.size():
		back.append(float(rad[k]) * 0.88)
	var inner := Array(path)
	inner.reverse()
	back.reverse()
	tm.tube(inner.slice(0, 5), back.slice(0, 5), "wood_dark", 14, true)
	tm.blob(path[-4], Vector3(0.2, 0.2, 0.2), "ancient_dark", 10, 6)
	for k in [1, 4, 7, 10, 13]:
		var d := (path[mini(k + 1, path.size() - 1)] - path[k]).normalized()
		tm.tube([path[k] - d * 0.05, path[k] + d * 0.05], [float(rad[k]) + 0.02, float(rad[k]) + 0.02], "rope" if k % 2 else "leather", 12)
	for z: float in [-2.95, -1.75]:      # the two crutches it lies in
		var y := fl + (1.36 if z < -2.0 else 1.5)
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(0.94 + s * 0.42, fl, z), Vector3(0.94 - s * 0.16, y + 0.12, z), 0.09, 0.08, "timber_old", 7300 + int(s + z), {"arris": 0.012})
	F.lantern(tm, Vector3(-1.2, fl + 2.4, -2.55), "lantern", 1.5)
	J.beam(tm, Vector3(-1.2, fl + 2.42, -1.2), Vector3(-1.2, fl + 2.46, -2.7), 0.09, 0.09, "timber_old", 7310, {"arris": 0.012})
	F.chair(tm, Vector3(-0.6, fl, -2.3), 170)
	_ladder(tm, Kit.on(low, -3.3, 0.9), Vector3(-2.75, fl + 0.6, 0.9), 7320)
	_pennant(tm, Vector3(-2.65, fl + 1.0, 3.0), 2.6, 1.9, "cloth_wine", 3)
	# down below: his cabbage, his wood, and the horn that was too small
	Details.woodpile(tm, Kit.on(low, -0.4, -2.55), Vector3(0, 0, -1), J.dice(7330))
	Details.barrels(tm, Kit.on(low, 2.9, 1.2), Vector3(0, 0, 1), J.dice(7331))
	F.bench(tm, Kit.on(low, -1.75, 2.95), 180, 1.5)
	_foot(tm, low, 3.0, 7340, 6)


## The north-west tower was an oak before there was a town. Lightning hollowed it. The watch only put a door in,
## and a floor where the crown had been.
static func _bell(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(7400)
	var bole := Kit.limb(tm, [Vector3(0, -0.8, 0), Vector3(0.12, 2.0, -0.05), Vector3(-0.1, 4.6, 0.1), Vector3(0.05, 7.2, 0)], 1.75, 1.3, "bark", 7401, 26, 0.09, 0.35, 0.35)
	tm.add_shape(TownMesh.cyl_shape(1.75, 7.4), Transform3D(Basis(), Vector3(0, 3.3, 0)), "timber")
	for k in 9:      # roots, some of them a good place to sit
		var a := PI / 2 + 0.7 + (TAU - 1.4) * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		var far := r.randf_range(2.9, 4.3)
		var side := Vector3(-d.z, 0, d.x) * r.randf_range(-0.9, 0.9)
		var g := func(q: Vector3, up: float) -> Vector3: return Kit.on(low, q.x, q.z, up)
		Kit.limb(tm, [d * 1.2 + Vector3(0, 1.7, 0), d * 1.95 + Vector3(0, 0.62, 0), g.call(d * 2.8 + side * 0.4, 0.12), g.call(d * far + side, -0.25)], 0.5, 0.12, "bark", 7410 + k, 10, 0.12, 0.6)
	# the door, in a pointed frame of two bent boughs
	_porch(tm, low)
	# broken limbs, bare and silver; one holds the bell
	var boughs := [
		[Vector3(0, 6.6, 0), Vector3(1.6, 7.4, 1.2), Vector3(3.0, 8.9, 1.9), Vector3(4.0, 9.5, 1.7), Vector3(4.9, 9.4, 1.4)],
		[Vector3(0, 6.4, 0), Vector3(-1.9, 7.2, 0.4), Vector3(-3.0, 9.2, 0.7), Vector3(-3.3, 11.2, 0.2)],
		[Vector3(0, 6.6, 0), Vector3(-0.4, 7.2, -2.0), Vector3(-0.3, 9.4, -3.1), Vector3(0.4, 11.8, -3.2), Vector3(0.2, 13.4, -3.6)],
		[Vector3(0, 6.2, 0), Vector3(1.4, 6.9, -1.6), Vector3(3.0, 8.4, -2.3), Vector3(3.5, 10.2, -2.0)]]
	for k in boughs.size():
		var p := Kit.limb(tm, boughs[k], 0.62 if k else 0.5, 0.1, "bark", 7430 + k, 11, 0.14, 0.8)
		for q in 4:      # twigs where it still pretends to be a tree
			var i := p.size() - 2 - q * 3
			var out := Vector3(r.randfn(0, 1), r.randf_range(0.3, 1.0), r.randfn(0, 1)).normalized()
			Kit.limb(tm, [p[i], p[i] + out * 0.7 + Vector3(0, 0.1, 0), p[i] + out * 1.5 + Vector3(0, 0.55, 0)], 0.09, 0.015, "bark", 7450 + k * 5 + q, 6, 0.1, 0.5)
	_cabin(tm, 7.4, 2.5, 2.2, "boards_green", 7470, [0, 3, 5], 1.35)
	tm.cone_roof(Vector3(0, 9.55, 0), 3.15, 2.9, "shingle_wood", 13, Vector3(-0.35, 0, 0.3), 0.45)
	# the stovepipe goes out sideways and then thinks better of it
	tm.tube([Vector3(-0.7, 10.9, 0.9), Vector3(-1.0, 11.4, 1.5), Vector3(-1.05, 12.0, 1.65), Vector3(-1.0, 12.9, 1.7)], [0.13, 0.13, 0.12, 0.12], "iron_rust", 9)
	tm.lathe(Vector3(-1.0, 12.95, 1.7), [Vector2(0.3, 0), Vector2(0.06, 0.24), Vector2(0, 0.25)], 10, "iron_rust")
	F.lantern(tm, Vector3(0, 9.4, 0), "lantern", 1.6)
	# the bell, green with age, and its rope right down to the door
	var c := Vector3(4.0, 7.75, 1.7)
	tm.lathe(c, [Vector2(0.5, 0.0), Vector2(0.74, 0.0), Vector2(0.7, 0.16), Vector2(0.52, 0.55), Vector2(0.42, 0.95), Vector2(0.26, 1.16), Vector2(0, 1.2)], 20, "verdigris")
	tm.lathe(c + Vector3(0, 0.02, 0), [Vector2(0.68, 0), Vector2(0.44, 0.6), Vector2(0, 1.0)].map(func(v: Vector2) -> Vector2: return v), 14, "ancient_dark")
	for y: float in [0.3, 0.86]:
		tm.lathe(c + Vector3(0, y, 0), [Vector2(0.6 - y * 0.2, 0.0), Vector2(0.68 - y * 0.25, 0.03), Vector2(0.58 - y * 0.2, 0.07)], 20, "copper_old")
	tm.tube([c + Vector3(0, 0.9, 0), c + Vector3(0.05, -0.12, 0)], [0.025, 0.035], "iron_rust", 6)
	tm.blob(c + Vector3(0.05, -0.14, 0), Vector3(0.11, 0.13, 0.11), "iron_rust", 9, 6)
	for q: float in [-0.14, 0.14]:
		tm.tube([c + Vector3(q, 1.12, 0), c + Vector3(q * 1.4, 1.5, 0), c + Vector3(0, 1.72, 0)], [0.05, 0.05, 0.05], "iron_rust", 6)
	for q in 4:
		tm.tube(W._arc(c + Vector3(-0.12 + q * 0.09, 1.75, -0.02), 0.2, 0, TAU, 9).map(func(v: Vector3) -> Vector3: return v), W._radii(10, 0.026, 0.026), "rope", 4)
	Kit.rope(tm, c + Vector3(0.05, -0.25, 0), Kit.on(low, 2.6, 2.6, 1.3), -0.05, 0.02)
	for k in 3:
		J.cloth(tm, 2, 4, ["cloth_rust", "cloth_oat", "cloth_moss"][k], 0, Vector2(0.1, 0.5), func(u: float, v: float) -> Vector3:
			return Kit.on(low, 2.6, 2.6, 1.35) + Vector3((u - 0.5) * 0.1 + 0.05 * (k - 1) * v * 3.0, -0.5 * v, 0.04 * sin(v * 5.0 + k)), "lrb")
	# pegs driven up the back for the brave, and a hollow with somebody in it
	for k in 17:
		var a := -PI / 2 + 0.55 * sin(k * 0.45)
		var y := 0.7 + k * 0.37
		var q := Vector3(cos(a), 0, sin(a)) * lerpf(1.78, 1.42, y / 7.0) + Vector3(0, y, 0)
		tm.tube([q * Vector3(0.85, 1, 0.85), q * Vector3(1.24, 1, 1.24) + Vector3(0, 0.05, 0)], [0.045, 0.036], "timber_old", 6)
	tm.push_at(Vector3(0.78, 4.7, 1.38), 28.0)
	tm.blob(Vector3(0, 0, -0.1), Vector3(0.3, 0.42, 0.16), "ancient_dark", 12, 8)
	tm.tube(W._arc_v(Vector3(0, 0, 0.02), 0.36, 16), W._radii(W._arc_v(Vector3.ZERO, 0.36, 16).size(), 0.09, 0.09), "bark", 7)
	preload("res://scripts/outpost/town/street_art.gd")._owl(tm, Vector3(0, -0.3, 0.02), 1.25)
	tm.pop()
	# what has come up between the roots
	for k in 9:
		var a := PI / 2 + 0.95 + k * 0.6
		var p := Vector2(cos(a), sin(a)) * r.randf_range(2.3, 3.4)
		TownProps.mushroom(tm, Kit.on(low, p.x, p.y, -0.03), r.randf_range(0.18, 0.42), r, false)
		tm.herb(["bells", "ivy", "leafy", "daisy"][k % 4] if k % 4 != 2 else "bush", Kit.on(low, p.x * 1.25, p.y * 1.25, -0.02), r.randf_range(0.8, 1.3), r.randf() * TAU, Color(0.6, 0.55, 0.85))
	F.stool(tm, Kit.on(low, 1.9, 3.3))
	W.axe(tm, Kit.on(low, -2.0, 2.9, 0.75), 20, Vector3(0, 0, 205), 0.95)
	F.barrel(tm, Kit.on(low, -2.05, 2.35), true)


static func _porch(tm: TownMesh, low: Callable) -> void:
	var g := float(low.call(0, 2.4))
	tm.push_at(Vector3(0, g, 0))
	tm.box(Vector3(0, 1.15, 1.72), Vector3(1.3, 2.4, 0.5), "bark", Vector3.ZERO, false)
	for k in 5:
		var x := (k - 2) * 0.21
		J.plank(tm, Vector3(x, 1.02 + 0.13 * (2 - absi(k - 2)) * 0.5, 2.0), Vector3(0.2, 1.95 + 0.13 * (2 - absi(k - 2)), 0.07), "boards_green", 7480 + k, {"arris": 0.014, "rough": 0.007})
	for y: float in [0.5, 1.5]:
		tm.tube([Vector3(-0.5, y, 2.05), Vector3(-0.1, y + 0.02, 2.06), Vector3(0.22, y + 0.12, 2.05), Vector3(0.3, y + 0.03, 2.05)], [0.03, 0.026, 0.018, 0.008], "iron_rust", 5)
	tm.blob(Vector3(0.36, 1.0, 2.08), Vector3(0.05, 0.05, 0.05), "verdigris", 8, 6)
	for s: float in [-1.0, 1.0]:
		Kit.limb(tm, [Vector3(s * 0.72, -0.3, 2.1), Vector3(s * 0.75, 0.9, 2.12), Vector3(s * 0.62, 1.9, 2.1), Vector3(s * 0.05, 2.62, 2.02), Vector3(-s * 0.3, 2.95, 1.9)], 0.17, 0.05, "bark", 7490 + int(s), 9, 0.12, 0.6)
	Stones.block(tm, Vector3(0, 0.03, 2.4), Vector3(1.5, 0.2, 0.8), "ancient_cut", Vector3(0, 4, 0), 4, 0.07)
	F.lantern(tm, Vector3(0.0, 2.5, 2.35), "lantern", 0.9)
	tm.pop()


## The north-east tower stands on the stump of a column that giants left. Nobody has let its fire go out.
static func _beacon(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(7500)
	_drum(tm, -1.75, -0.42, 2.85, 2.6, 13, "ancient_cut", 7501)      # the hill falls away on the east side
	# three drums of the old column, each slipped a little on the one below
	for k in 3:
		tm.push(Transform3D(Basis.from_euler(Vector3(0.012 * k, k * 0.35, -0.014 * k)), Vector3([0.0, 0.1, -0.04][k], -0.5 + k * 1.75, [0.0, -0.06, 0.05][k])))
		var rad := 2.45 - k * 0.1
		J.sheet(tm, 84, 8, "ancient_drum", Vector3.BACK, Vector2(TAU * rad, 1.75), func(u: float, v: float) -> Vector3:
			var a := -TAU * u
			var flute := 0.13 * pow(absf(sin(a * 9.0)), 0.7) - 0.13
			var lip := 0.1 * exp(-pow(minf(v, 1.0 - v) * 16.0, 2.0))
			var chip := 0.12 * maxf(sin(a * 3.0 + k * 2.0) * sin(v * 5.0 + a * 2.0) - 0.75, 0.0) * 4.0
			return Vector3(cos(a) * (rad + flute - lip - chip), (1.0 - v) * 1.74, sin(a) * (rad + flute - lip - chip)))
		tm.cyl(Vector3(0, 0.02, 0), rad - 0.16, 1.71, "ancient_drum", 24)
		tm.pop()
	_drum(tm, 4.7, 9.0, 2.12, 2.0, 12, "stone_warm_cut", 7510, 0.0, 0.0, [[1.57, 6.6], [3.6, 7.6], [5.6, 6.2]])
	tm.add_shape(TownMesh.cyl_shape(2.4, 5.4), Transform3D(Basis(), Vector3(0, 2.1, 0)), "stone")
	# steps cut round the column to a door halfway up
	var n := 15
	for k in n:
		var a := PI / 2 + 0.35 + 1.95 * (n - 1 - k) / (n - 1)
		var y := lerpf(0.12, 4.72, float(k) / (n - 1))
		var c := Vector3(cos(a), 0, sin(a)) * 2.95
		Stones.block(tm, c + Vector3(0, y - 0.14, 0), Vector3(0.62, 0.32, 1.25), "ancient_cut", Vector3(0, 90 - rad_to_deg(a), r.randfn(0, 1)), 3, 0.05)
		if y > 0.6:      # each on a bracket of its own
			J.beam(tm, Vector3(cos(a), 0, sin(a)) * 2.3 + Vector3(0, y - 0.85, 0), Vector3(cos(a), 0, sin(a)) * 3.35 + Vector3(0, y - 0.28, 0), 0.13, 0.13, "timber_old", 7520 + k, {"arris": 0.02})
		if k % 3 == 1:
			J.beam(tm, c * 1.18 + Vector3(0, y - 0.1, 0), c * 1.18 + Vector3(0, y + 0.95, 0), 0.08, 0.08, "timber_old", 7540 + k, {"arris": 0.012})
	var rail := []
	for k in n:
		var a := PI / 2 + 0.35 + 1.95 * (n - 1 - k) / (n - 1)
		rail.append(Vector3(cos(a) * 3.48, lerpf(0.12, 4.72, float(k) / (n - 1)) + 0.93 - 0.06 * absf(sin(k * PI / 3.0)), sin(a) * 3.48))
	tm.tube(rail, W._radii(n, 0.03, 0.03), "rope", 6)
	# the landing and the door
	for k in 4:
		J.plank(tm, Vector3(0.0, 4.6, 2.4 + k * 0.31), Vector3(1.9, 0.09, 0.3), "timber_old", 7560 + k, {"arris": 0.014, "rough": 0.008})
	for s: float in [-0.75, 0.75]:
		J.beam(tm, Vector3(s, 3.5, 2.2), Vector3(s, 4.52, 3.45), 0.15, 0.14, "timber_old", 7566 + int(s * 2), {"arris": 0.02})
	tm.push_at(Vector3(0, 4.66, 0))
	_door(tm, 2.02, 0.9, 1.95, "boards_red", 7570)
	tm.pop()
	# the crown: a parapet that leans out, with gaps to look through
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		Stones.block(tm, d * 2.16 + Vector3(0, 8.85, 0), Vector3(0.4, 0.42, 0.85), "ancient_cut", Vector3(0, 90 - rad_to_deg(a), 0), 3, 0.05)
		Stones.block(tm, d * 2.42 + Vector3(0, 9.26, 0), Vector3(0.97, 0.36, 0.46), "stone_warm_cut", Vector3(0, 90 - rad_to_deg(a), r.randfn(0, 0.8)), 3, 0.05)
		if k % 2 == 0:
			Stones.block(tm, d * 2.42 + Vector3(0, 9.8 + r.randf_range(-0.05, 0.05), 0), Vector3(0.95, 0.72, 0.42), "stone_warm_cut", Vector3(0, 90 - rad_to_deg(a), r.randfn(0, 1.2)), 4, 0.08)
	tm.cyl(Vector3(0, 8.9, 0), 2.3, 0.24, "stone_dark", 18)
	# four crooked irons hold the basket up where all of Blackwall can see it
	var b := Vector3(0, 11.5, 0)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 1.7 + Vector3(0, 9.1, 0), d * 1.75 + Vector3(0, 10.3, 0), d * 1.05 + Vector3(0, 11.3, 0), d * 0.7 + Vector3(0, 11.5, 0)], [0.085, 0.075, 0.065, 0.055], "iron_rust", 7)
	for k in 14:
		var a := TAU * k / 14.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([b + d * 0.25 + Vector3(0, -0.15, 0), b + d * 0.8 + Vector3(0, 0.1, 0), b + d * 1.02 + Vector3(0, 0.6, 0), b + d * 1.12 + Vector3(0, 1.0 + 0.12 * (k % 2), 0)], [0.03, 0.036, 0.032, 0.012], "iron_rust", 5)
	for e: Array in [[0.82, 0.12], [1.04, 0.62]]:
		tm.tube(W._arc(b + Vector3(0, e[1], 0), e[0], 0, TAU, 20), W._radii(21, 0.036, 0.036), "iron_rust", 5)
	for k in 15:      # logs, the lower ones gone to ember
		var a := r.randf() * TAU
		var d := Vector3(cos(a), r.randf_range(0.3, 1.1), sin(a)).normalized()
		var c := b + Vector3(r.randfn(0, 0.22), 0.25 + 0.03 * k, r.randfn(0, 0.22))
		Kit.limb(tm, [c - d * 0.5, c, c + d * r.randf_range(0.5, 0.85)], 0.11, 0.08, "coal" if k < 7 else "log", 7600 + k, 7, 0.12, 0.4)
	for e: Array in [[Vector3(0, 0.35, 0), 1.0, 1.9], [Vector3(0.35, 0.3, 0.2), 0.7, 1.3], [Vector3(-0.3, 0.3, -0.25), 0.75, 1.45], [Vector3(-0.1, 0.3, 0.4), 0.6, 1.1]]:
		tm.flame(b + e[0], e[1], e[2])
	# firewood coming up on a crane
	J.beam(tm, Vector3(1.3, 9.0, 1.4), Vector3(1.35, 11.0, 1.45), 0.16, 0.16, "timber_old", 7630, {"arris": 0.024})
	J.beam(tm, Vector3(0.95, 10.85, 1.05), Vector3(2.75, 11.05, 2.9), 0.14, 0.14, "timber_old", 7631, {"arris": 0.02})
	tm.tube([Vector3(2.7, 11.0, 2.85), Vector3(2.7, 5.3, 2.85)], [0.018, 0.018], "rope", 5)
	for k in 7:
		var o := Vector3(0.11 * ((k % 3) - 1), 0.11 * (k / 3), 0)
		tm.tube([Vector3(2.7, 4.85, 2.4) + o, Vector3(2.7, 4.87, 3.3) + o], [0.055, 0.052], "log", 7)
	for s: float in [-0.25, 0.25]:
		tm.tube(W._arc_v(Vector3(2.7, 4.97, 2.85 + s), 0.2, 12), W._radii(W._arc_v(Vector3.ZERO, 0.2, 12).size(), 0.014, 0.014), "rope", 4)
		tm.tube([Vector3(2.7, 5.35, 2.85), Vector3(2.7, 5.17, 2.85 + s)], [0.014, 0.014], "rope", 4)
	Details.woodpile(tm, Kit.on(low, 3.1, 0.2), Vector3(1, 0, 0), J.dice(7640))
	Details.woodpile(tm, Kit.on(low, 0.6, -3.0), Vector3(0, 0, -1), J.dice(7641))
	# the block, and the axe left in it
	var chop := Kit.on(low, 3.6, 3.3)
	tm.cyl(chop + Vector3(0, -0.1, 0), 0.34, 0.62, "log", 12)
	W.axe(tm, chop + Vector3(0.02, 0.98, 0), 40, Vector3(0, 0, 200), 0.85)
	for k in 9:
		var a := r.randf() * TAU
		var p := Vector2(3.6, 3.3) + Vector2(cos(a), sin(a)) * r.randf_range(0.5, 1.2)
		tm.push_at(Kit.on(low, p.x, p.y, 0.05), r.randf() * 360.0, Vector3(0, 0, 90))
		tm.tube([Vector3(0, -0.2, 0), Vector3(0, 0.2, 0)], [0.06, 0.055], "log", 5)
		tm.pop()
	_pennant(tm, Vector3(-1.7, 9.4, -1.5), 3.4, 2.2, "cloth_rust", 5, Vector3(-0.8, 0, -0.6))
	_foot(tm, low, 3.0, 7650, 6)
