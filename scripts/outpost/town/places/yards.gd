extends RefCounted
## Ground that is worked on: the training yard, the stable yard, and what the bathhouse keeps out of doors.
## Each in a frame of its own; the last two in that of their house (door on +Z).

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Street := preload("res://scripts/outpost/town/street_props.gd")
const Details := preload("res://scripts/outpost/town/town_details.gd")
const TownFx := preload("res://scripts/outpost/town/town_fx.gd")
const Towers := preload("res://scripts/outpost/town/places/watchtowers.gd")
const Landmarks := preload("res://scripts/outpost/town/town_landmarks.gd")
const TRAINING := Vector2(-120, -16)
const ARENA := Vector3(5.2, 0, -1.2)
const STABLE := Vector2(113.98, -154.85)
const STABLE_YAW := -19.2
const BATHS := Vector2(99.11, 16.94)
const BATHS_YAW := 9.4
const POOL := Vector3(9.6, 0, -5.0)


static func draw(tm: TownMesh, h: Callable) -> void:
	_training(tm, Towers._in(tm, h, TRAINING, 0.0))
	tm.pop()
	_stable(tm, Towers._in(tm, h, STABLE, STABLE_YAW))
	tm.pop()
	_baths(tm, Towers._in(tm, h, BATHS, BATHS_YAW))
	tm.pop()


static func finish(root: Node3D, h: Callable) -> void:
	var p := Vector3(BATHS.x, 0, BATHS.y) + Basis(Vector3.UP, deg_to_rad(BATHS_YAW)) * POOL
	root.add_child(TownFx.smoke(Kit.on(h, p.x, p.z, 0.3)))
	TownFx.light(root, Kit.on(h, p.x, p.z, 1.1), Color(1, 0.72, 0.42), 0.9, 6)


# ---------------------------------------------------------------- the training yard

static func _training(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(9100)
	_sword_gate(tm, Vector3(1.0, 0, 10.6))
	_arena(tm, r)
	_butts(tm, r)
	_shed(tm, Vector3(1.2, 0, -10.2), r)
	# a tree trunk to walk along with a sack hung in the way
	Kit.limb(tm, [Vector3(5.2, 0.62, 7.4), Vector3(7.0, 0.72, 6.9), Vector3(8.8, 0.68, 6.2), Vector3(10.4, 0.8, 5.0)], 0.2, 0.14, "timber_old", 9110, 12, 0.07, 0.3)
	for e: Array in [[5.9, 7.2], [9.6, 5.6]]:
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(e[0] + s * 0.36, -0.15, float(e[1]) + s * 0.24), Vector3(float(e[0]) - s * 0.12, 0.95, float(e[1]) - s * 0.06), 0.13, 0.12, "timber_old", 9112 + int(s), {"arris": 0.02})
	var pole := Vector3(7.5, 0, 8.3)
	Kit.limb(tm, [pole - Vector3(0, 0.3, 0), pole + Vector3(0.05, 1.8, -0.1), pole + Vector3(0, 3.0, -0.5), pole + Vector3(0.05, 3.3, -1.4)], 0.09, 0.055, "timber_old", 9114, 9, 0.08, 0.4)
	tm.tube([pole + Vector3(0.05, 3.27, -1.35), pole + Vector3(0.05, 2.1, -1.4)], [0.014, 0.014], "rope", 5)
	tm.push(Transform3D(Basis.from_scale(Vector3(0.9, 1.5, 0.9)), pole + Vector3(0.05, 1.25, -1.4)))
	W.sack(tm, Vector3.ZERO, 30, "leather")
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(5.4, 0.9, 0.5)), Transform3D(Basis(Vector3.UP, 0.42), Vector3(7.8, 0.4, 6.4)), "timber")
	# stones to lift: the last one has never moved, and has been given a face
	for k in 5:
		var s := 0.26 + k * 0.115
		var c := Vector3(10.6 - k * 0.12, s * 0.42, 1.6 - k * 1.1)
		TownProps.boulder(tm, c, Vector3(s, s * 0.8, s * 0.92), 9120 + k, "river_stone")
		if k < 4:
			tm.tube([c + Vector3(-s * 0.5, s * 0.72, 0), c + Vector3(0, s * 1.12, 0), c + Vector3(s * 0.5, s * 0.72, 0)], [0.026, 0.026, 0.026], "iron_rust", 6)
		else:
			for q: float in [-0.17, 0.17]:
				tm.blob(c + Vector3(-s * 0.93, 0.1, q), Vector3(0.02, 0.05, 0.04), "paint_black", 7, 4)
			tm.tube([c + Vector3(-s * 0.93, -0.1, -0.16), c + Vector3(-s * 0.97, -0.16, 0), c + Vector3(-s * 0.93, -0.1, 0.16)], [0.012, 0.014, 0.012], "paint_black", 4)
	for e: Array in [[-12.2, -6.5, "bush"], [-12.4, 5.2, "daisy"], [12.4, -6.0, "spikes"], [12.6, 5.6, "daisy"], [3.4, 11.8, "bells"], [-1.6, 11.4, "daisy"], [-4.4, -12.0, "bush"]]:
		tm.herb(e[2], Kit.on(low, e[0], e[1]), r.randf_range(0.9, 1.3), r.randf() * TAU, Color(0.9, 0.85, 0.6))


## Two wooden swords as tall as a house, crossed over the way in.
static func _sword_gate(tm: TownMesh, at: Vector3) -> void:
	tm.push_at(at)
	for s: float in [-1.0, 1.0]:
		var a := Vector3(s * 2.05, -0.5, 0.06 * s)
		var b := Vector3(-s * 1.05, 4.5, 0.06 * s)
		var d := (b - a).normalized()
		# the blade is planted point down; grip and guard are up in the air
		J.beam(tm, a, a.lerp(b, 0.74), 0.4, 0.13, "timber_old", 9130 + int(s), {"up": Vector3.BACK, "arris": 0.05, "rough": 0.012})
		var g := a.lerp(b, 0.74)
		var side := d.cross(Vector3.BACK)
		J.beam(tm, g - side * 0.62, g + side * 0.62, 0.2, 0.2, "timber_old", 9134 + int(s), {"up": Vector3.BACK, "arris": 0.04})
		J.beam(tm, g, b, 0.17, 0.15, "timber_old", 9136 + int(s), {"arris": 0.03})
		for k in 9:
			tm.tube([g + d * (0.2 + k * 0.085) - side * 0.11, g + d * (0.22 + k * 0.085) + Vector3(0, 0, 0.11), g + d * (0.24 + k * 0.085) + side * 0.11, g + d * (0.22 + k * 0.085) - Vector3(0, 0, 0.11), g + d * (0.2 + k * 0.085) - side * 0.11], [0.034, 0.034, 0.034, 0.034, 0.034], "leather", 5)
		tm.blob(b + d * 0.06, Vector3(0.17, 0.17, 0.15), "verdigris", 12, 8)
		for k in 5:      # wedged in with stones, notched by everyone who ever went under it
			var w := TAU * k / 5.0
			Stones.block(tm, Vector3(s * 1.95 + cos(w) * 0.42, 0.1, sin(w) * 0.36), Vector3(0.44, 0.38, 0.36), "ancient_cut", Vector3(6, rad_to_deg(w), 5), 4, 0.1)
		for k in 7:
			var n := a.lerp(b, 0.16 + k * 0.055) + side * s * -0.2
			tm.tube([n + side * s * 0.03 + Vector3(0, 0, 0.09), n + side * s * 0.07 + Vector3(0, 0.02, 0.0)], [0.014, 0.01], "wood", 4)
		tm.add_shape(TownMesh.box_shape(Vector3(0.45, 2.2, 0.3)), Transform3D(Basis(Vector3.BACK, s * 0.55), Vector3(s * 1.5, 0.8, 0)), "timber")
	Stall.lash(tm, Vector3(0, 2.75, 0), Vector3.UP, 0.25, J.dice(9138), 7, 0.018)
	J.cloth(tm, 5, 8, "cloth_rust", 5, Vector2(0.7, 1.1), func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 0.7 * (1.0 - 0.15 * v), 2.62 - 1.05 * v - 0.12 * absf(u - 0.5) * v, 0.2 + 0.06 * sin(u * 6.0 + v * 3.0)))
	tm.pop()


## A ring of sand behind a kerb of split trunks, with posts that have been hit for years.
static func _arena(tm: TownMesh, r: RandomNumberGenerator) -> void:
	var rad := 4.9
	tm.push_at(ARENA)
	J.sheet(tm, 40, 8, "earth", Vector3.UP, Vector2(9.6, 9.6), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var q := v * rad
		var x := cos(a) * q
		var z := sin(a) * q
		return Vector3(x, 0.05 + 0.025 * sin(x * 2.3 + 1.0) * sin(z * 1.9) - 0.03 * (1.0 - v), z))
	var n := 15
	for k in n:
		if k in [3, 4]:      # the way in, toward the gate
			continue
		var a0 := TAU * k / n + 0.02
		var a1 := TAU * (k + 1) / n - 0.02
		var p := Vector3(cos(a0), 0, sin(a0)) * (rad + 0.1)
		var q := Vector3(cos(a1), 0, sin(a1)) * (rad + 0.1)
		Kit.limb(tm, [p + Vector3(0, 0.14, 0), (p + q) * 0.505 + Vector3(0, 0.17 + r.randf_range(-0.02, 0.03), 0), q + Vector3(0, 0.14, 0)], 0.19, 0.165, "bark" if k % 4 else "timber_old", 9140 + k, 10, 0.05, 0.2)
		for e: Vector3 in [p, q]:
			tm.tube([e + Vector3(0, -0.15, 0) + e.normalized() * 0.2, e + Vector3(0, r.randf_range(0.34, 0.5), 0) + e.normalized() * 0.2], [0.05, 0.042], "timber_old", 7)
	# pells: trunks set in the ground, hacked to a waist at the height of a neck, a hip and a knee
	for e: Array in [[Vector3(-1.9, 0, -2.4), 0], [Vector3(0.9, 0, -3.0), 1], [Vector3(3.0, 0, -1.4), 2]]:
		var c: Vector3 = e[0]
		var k: int = e[1]
		var prof := [Vector2(0.2, -0.3), Vector2(0.2, 0.32), Vector2(0.155, 0.5), Vector2(0.19, 0.72), Vector2(0.13 if k == 1 else 0.17, 0.98), Vector2(0.19, 1.2), Vector2(0.11 if k != 1 else 0.16, 1.48), Vector2(0.17, 1.66), Vector2(0.16, 1.92), Vector2(0.09, 1.97), Vector2(0, 1.96)]
		J.turned(tm, c, prof, 13, "timber_old")
		for q in 16:      # fresh cuts show pale
			var a := r.randf() * TAU
			var y: float = [0.5, 0.98, 1.48][q % 3] + r.randfn(0, 0.07)
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, r.randf_range(-0.4, 0.4), d.x) * 0.075
			tm.tube([c + d * 0.15 + Vector3(0, y, 0) - s, c + d * 0.165 + Vector3(0, y, 0), c + d * 0.15 + Vector3(0, y, 0) + s], [0.006, 0.016, 0.006], "wood", 4)
			if q < 6:
				tm.push_at(c + d * r.randf_range(0.35, 0.8) + Vector3(0, 0.07, 0), r.randf() * 360.0, Vector3(r.randf_range(-15, 15), 0, 0))
				tm.box(Vector3.ZERO, Vector3(0.09, 0.012, 0.035), "wood", Vector3.ZERO, false)
				tm.pop()
		tm.add_shape(TownMesh.cyl_shape(0.2, 1.9), Transform3D(Basis(), c + Vector3(0, 0.95, 0)), "timber")
	W.axe(tm, Vector3(3.12, 1.2, -1.3), 60, Vector3(0, 0, 96), 0.8)
	# the straw knights who lost, and the quintain that hits back
	Street.straw_man(tm, Vector3(-3.4, 0.03, 0.4), 78.0, 1)
	Street.straw_man(tm, Vector3(-2.6, 0.03, 2.6), 118.0, 3)
	_quintain(tm, Vector3(1.6, 0.03, 1.7), 24.0)
	tm.pop()


static func _quintain(tm: TownMesh, at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	J.beam(tm, Vector3(0, -0.4, 0), Vector3(0, 1.95, 0), 0.19, 0.19, "timber_old", 9160, {"arris": 0.03})
	for k in 4:
		var a := TAU * k / 4.0
		J.beam(tm, Vector3(cos(a) * 0.75, 0.0, sin(a) * 0.75), Vector3(cos(a) * 0.05, 0.75, sin(a) * 0.05), 0.11, 0.1, "timber_old", 9161 + k, {"arris": 0.02})
	J.beam(tm, Vector3(-1.25, 1.62, 0), Vector3(1.2, 1.64, 0), 0.12, 0.13, "timber_old", 9166, {"arris": 0.02, "up": Vector3.UP})
	tm.lathe(Vector3(0, 1.7, 0), [Vector2(0.14, 0), Vector2(0.14, 0.05), Vector2(0, 0.06)], 10, "iron_rust")
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3(-1.15, 1.5, 0.1)))
	W.heater_shield(tm, Vector3.ZERO, 0, "shutter_clay", 1.0)
	tm.pop()
	tm.tube([Vector3(1.12, 1.6, 0), Vector3(1.14, 1.05, 0)], [0.014, 0.014], "rope", 5)
	W.sack(tm, Vector3(1.14, 0.6, 0), 20, "sackcloth", 1.0)
	# a barrel helm for a head, dented on one side only
	tm.lathe(Vector3(0, 1.93, 0), [Vector2(0.15, 0), Vector2(0.17, 0.05), Vector2(0.165, 0.27), Vector2(0.13, 0.33), Vector2(0, 0.35)], 14, "iron_rust")
	tm.box(Vector3(0, 2.12, 0.16), Vector3(0.2, 0.025, 0.03), "coal", Vector3.ZERO, false)
	tm.pop()


## Three lanes, three lengths, and a bank of logs and turf behind them full of other people's arrows.
static func _butts(tm: TownMesh, r: RandomNumberGenerator) -> void:
	for k in 3:
		var x := -10.0 + k * 2.9
		var z: float = [-7.4, -5.2, -2.6][k]
		Street.archery_butt(tm, Vector3(x, 0, z), [4.0, -3.0, 7.0][k], k)
		# the stand: a worn sill of oak, a bucket for arrows, a peg for a cloak
		J.plank(tm, Vector3(x, 0.03, 6.4), Vector3(1.5, 0.1, 0.2), "timber_old", 9170 + k, {"arris": 0.025, "rough": 0.012})
		var b := Vector3(x + 0.95, 0, 6.75)
		F.barrel(tm, b, true) if k == 1 else W.bucket(tm, b, false)
		W.arrow_sheaf(tm, b + Vector3(0, 0.82 if k == 1 else 0.12, 0), r, 9)
		if k < 2:      # low ropes between the lanes, so nobody strolls across
			for q in 4:
				var p := Vector3(x + 1.45, 0, 5.2 - q * 3.0)
				tm.tube([p - Vector3(0, 0.2, 0), p + Vector3(0.02, 0.62, 0)], [0.045, 0.036], "timber_old", 7)
				if q < 3:
					Kit.rope(tm, p + Vector3(0, 0.52, 0), p + Vector3(0, 0.52, -3.0), 0.12, 0.013)
		tm.box(Vector3(x - 0.9, 0.0, z - 0.1), Vector3(0.05, 0.05, 0.05), "timber_old", Vector3.ZERO, false)
	# arrows that missed
	for k in 13:
		var p := Vector3(r.randf_range(-11.3, -3.0), 0, r.randf_range(-8.2, -4.0))
		if k < 5:
			p = Vector3(r.randf_range(-11.0, -3.4), r.randf_range(0.5, 1.5), -9.15)
		var d := Vector3(r.randfn(0, 0.08), -0.34 if k >= 5 else -0.05, -1).normalized()
		W.arrow(tm, p - d * 0.62 + Vector3(0, 0.05, 0), d, 0.75, ["feather", "feather_red", "feather_dark"][k % 3])
	# the backstop
	for row in 5:
		Kit.limb(tm, [Vector3(-11.9 + row * 0.13, 0.2 + row * 0.33, -9.5 - 0.04 * row), Vector3(-7.4, 0.23 + row * 0.33, -9.55), Vector3(-2.7 - row * 0.1, 0.2 + row * 0.33, -9.5 - 0.03 * row)], 0.19, 0.165, "bark", 9180 + row, 10, 0.05, 0.2)
	for x: float in [-11.5, -8.8, -6.0, -3.1]:
		for z: float in [-9.24, -9.8]:
			J.beam(tm, Vector3(x, -0.4, z), Vector3(x + 0.03, 1.98 + 0.1 * sin(x), z), 0.14, 0.13, "timber_old", 9190 + int(x * 3.0 + z), {"arris": 0.022})
	tm.add_shape(TownMesh.box_shape(Vector3(9.4, 1.9, 0.6)), Transform3D(Basis(), Vector3(-7.3, 0.9, -9.5)), "timber")


## Where they sit and are told what they did wrong.
static func _shed(tm: TownMesh, at: Vector3, r: RandomNumberGenerator) -> void:
	tm.push_at(at, 4.0)
	for x: float in [-1.9, 0.0, 1.9]:
		J.beam(tm, Vector3(x, -0.3, 0.9), Vector3(x, 2.3, 0.9), 0.17, 0.17, "timber_old", 9200 + int(x * 2), {"arris": 0.03})
		J.beam(tm, Vector3(x, -0.3, -0.8), Vector3(x, 1.8, -0.8), 0.17, 0.17, "timber_old", 9206 + int(x * 2), {"arris": 0.03})
		J.beam(tm, Vector3(x, 1.72, -1.15), Vector3(x, 2.5, 1.35), 0.12, 0.14, "timber_old", 9212 + int(x * 2), {"arris": 0.02})
		tm.add_shape(TownMesh.box_shape(Vector3(0.2, 2.3, 0.2)), Transform3D(Basis(), Vector3(x, 1.15, 0.9)), "timber")
	for z: float in [-0.8, 0.9]:
		J.beam(tm, Vector3(-2.2, 1.84 if z < 0 else 2.36, z), Vector3(2.2, 1.84 if z < 0 else 2.36, z), 0.14, 0.15, "timber_old", 9218 + int(z * 2), {"arris": 0.022})
	J.sheet(tm, 12, 8, "shingle_wood", Vector3.UP, Vector2(4.9, 2.8), func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 4.9, lerpf(1.82, 2.64, v) + 0.05 * sin(u * 5.0) * sin(PI * v) + 0.02 * sin(v * 26.0), lerpf(-1.3, 1.45, v)), true)
	for k in 10:
		J.plank(tm, Vector3(-1.75 + k * 0.39, 0.92, -0.86), Vector3(0.36, 1.75, 0.045), "boards_grey", 9224 + k, {"arris": 0.01, "rough": 0.008})
	# practice swords: a row on pegs, two still in pieces
	J.plank(tm, Vector3(-0.8, 1.45, -0.8), Vector3(2.0, 0.09, 0.07), "timber_old", 9240, {"arris": 0.012})
	for k in 7:
		var x := -1.65 + k * 0.28
		if k == 4:
			continue
		J.plank(tm, Vector3(x, 0.98, -0.72), Vector3(0.055, 0.82, 0.03), "wood", 9241 + k, {"arris": 0.012, "taper": 0.8})
		J.plank(tm, Vector3(x, 1.38, -0.72), Vector3(0.2, 0.05, 0.045), "timber_old", 9250 + k, {"arris": 0.012})
		J.plank(tm, Vector3(x, 1.5, -0.72), Vector3(0.04, 0.2, 0.04), "leather", 9260 + k, {"arris": 0.01})
	for k in 3:
		W.round_shield(tm, Vector3(0.75 + k * 0.55, 1.22 - 0.06 * (k % 2), -0.76), 0, ["shutter_moss", "boards_grey", "shutter_slate"][k], 0.27)
	F.bench(tm, Vector3(-0.7, 0, 0.05), 180, 2.0)
	F.barrel(tm, Vector3(1.55, 0, -0.2), true)
	W.ladle(tm, Vector3(1.55, 0.98, 0.1), 0)
	W.helmet(tm, Vector3(-1.4, 0.52, 0.05), 24, "steel")
	W.boots(tm, Vector3(-0.1, 0, 0.45), 190)
	# the tally: a post scored for every bout, somebody's name for somebody else at the bottom
	var post := Vector3(2.55, 0, 1.25)
	J.beam(tm, post - Vector3(0, 0.3, 0), post + Vector3(0, 2.0, 0), 0.24, 0.24, "timber_old", 9270, {"arris": 0.03})
	for k in 27:
		var y := 0.55 + 0.05 * k
		var w := 0.055 if k % 5 != 4 else 0.09
		tm.tube([post + Vector3(-w, y, 0.122), post + Vector3(w, y + 0.012, 0.122)], [0.008, 0.008], "ancient_dark", 4)
	tm.pop()


# ---------------------------------------------------------------- the stable yard

static func _stable(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(9300)
	# the paddock behind: peeled rails, a trodden ring round the middle where they are walked
	var pts := []
	for k in 23:
		var a := TAU * k / 22.0
		pts.append(Vector2(0.4 + cos(a) * 7.4 * (1.0 + 0.05 * sin(a * 3.0)), -11.2 + sin(a) * 5.2 * (1.0 + 0.06 * cos(a * 2.0))))
	for k in 22:
		if k in [4, 5]:      # toward the back door: a gate of poles that slide
			continue
		var p: Vector2 = pts[k]
		var q: Vector2 = pts[k + 1]
		_post(tm, low, p, 9310 + k)
		if (k + 1) % 22 in [4, 5]:
			_post(tm, low, q, 9340 + k)
		for y: float in [0.55, 1.05]:
			var a := Kit.on(low, p.x, p.y, y + r.randf_range(-0.05, 0.05))
			var b := Kit.on(low, q.x, q.y, y + r.randf_range(-0.05, 0.05))
			var d := (b - a).normalized()
			Kit.limb(tm, [a - d * 0.2, (a + b) * 0.5 - Vector3(0, r.randf_range(0.0, 0.06), 0), b + d * 0.2], 0.055, 0.044, "pole_grey", 9360 + k * 2 + int(y), 7, 0.06, 0.2)
		var m := (p + q) * 0.5
		tm.add_shape(TownMesh.box_shape(Vector3(p.distance_to(q), 1.2, 0.14)), Transform3D(Basis(Vector3.UP, -(q - p).angle()), Kit.on(low, m.x, m.y, 0.6)), "timber")
	var ga := pts[4] as Vector2
	var gb := pts[6] as Vector2
	for k in 3:      # one pole let down, one across, one leaning where it was left
		var a := Kit.on(low, ga.x, ga.y, [0.5, 1.0, 0.95][k])
		var b := Kit.on(low, gb.x, gb.y, [0.52, 0.06, 1.02][k])
		if k == 1:
			continue
		tm.tube([a, (a + b) * 0.5 - Vector3(0, 0.03, 0), b], [0.045, 0.044, 0.04], "pole_grey", 8)
	# a hay rick with a hat of thatch, eaten out on one side
	var rick := Kit.on(low, 3.3, -12.6)
	tm.push_at(rick, 20.0)
	J.sheet(tm, 26, 12, "straw", Vector3.UP, Vector2(6.5, 3.4), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rad := (1.25 + 0.3 * sin(PI * minf(v * 1.4, 1.0))) * sqrt(maxf(1.0 - pow(v, 4.0), 0.0))
		rad *= 1.0 - 0.28 * exp(-pow(angle_difference(a, 1.4) * 1.6, 2.0)) * exp(-pow((v - 0.25) * 3.6, 2.0))
		rad *= 1.0 + 0.035 * sin(a * 7.0 + v * 9.0)
		return Vector3(cos(a) * rad, v * 2.55 - 0.1, sin(a) * rad))
	tm.tube([Vector3(0, 2.2, 0), Vector3(0.03, 3.2, 0)], [0.05, 0.03], "timber_old", 6)
	for k in 60:      # loose ends
		var a := r.randf() * TAU
		var y := r.randf_range(0.05, 2.1)
		var rad := 1.3 + 0.28 * sin(PI * minf(y / 1.8, 1.0)) - 0.35 * maxf(y - 1.5, 0.0)
		var d := Vector3(cos(a), 0, sin(a))
		if absf(angle_difference(a, 1.4)) < 0.5:
			rad -= 0.35
		tm.tube([d * (rad - 0.1) + Vector3(0, y, 0), d * (rad + 0.1) + Vector3(0, y - 0.03, 0), d * (rad + 0.2) + Vector3(r.randfn(0, 0.08), y - 0.16, 0)], [0.02, 0.016, 0.004], "straw", 4)
	tm.add_shape(TownMesh.cyl_shape(1.4, 2.4), Transform3D(Basis(), Vector3(0, 1.2, 0)), "timber")
	tm.pop()
	W.pitchfork(tm, Kit.on(low, 4.6, -11.2), 200, 24.0)
	for k in 15:
		var a := r.randf() * TAU
		var p := Vector2(3.3, -12.6) + Vector2.from_angle(a) * r.randf_range(1.5, 2.8)
		var d := Vector3(cos(a * 3.0), 0, sin(a * 3.0)) * 0.16
		tm.tube([Kit.on(low, p.x, p.y, 0.01) - d, Kit.on(low, p.x, p.y, 0.05), Kit.on(low, p.x, p.y, 0.01) + d], [0.006, 0.022, 0.006], "straw", 4)
	# a trough cut from one trunk, the water going over its lip where it was always bumped
	tm.push_at(Kit.on(low, -4.4, -9.6), 24.0)
	_log_trough(tm, 2.5)
	tm.pop()
	# the farrier's corner, on the west gable
	tm.push_at(Kit.on(low, -9.4, 0.6), 90.0)
	var dip := func(x: float, z: float) -> float:      # how the land lies there against the middle of the corner
		return Kit.on(low, -9.4 + z, 0.6 - x).y - Kit.on(low, -9.4, 0.6).y
	F.anvil(tm, Vector3(0.9, 0.46, 0.5), 20)
	tm.cyl(Vector3(0.9, -0.1, 0.5), 0.3, 0.58, "log", 12)
	for s: float in [-1.4, 1.4]:
		J.beam(tm, Vector3(s, -0.3, 1.9), Vector3(s, 1.5, 1.9), 0.18, 0.18, "timber_old", 9400 + int(s), {"arris": 0.05})
	J.beam(tm, Vector3(-1.6, 1.12, 1.9), Vector3(1.6, 1.12, 1.9), 0.13, 0.13, "timber_old", 9404, {"arris": 0.05, "bow": Vector3(0, -0.04, 0)})
	for s: float in [-0.7, 0.6]:
		var ring := W._arc_v(Vector3(s, 0.94, 1.99), 0.08, 12)
		tm.tube(ring, W._radii(13, 0.012, 0.012), "iron", 5)
	F.stool(tm, Vector3(0.15, dip.call(0.15, 0.75) - 0.02, 0.75))
	W.bucket(tm, Vector3(1.6, dip.call(1.6, 0.1) - 0.01, 0.1))
	W.hammer(tm, Vector3(0.9, 0.74, 0.5), 40, Vector3(0, 0, 90), 0.4)
	for k in 9:
		W.horseshoe(tm, Vector3(-0.6 + r.randfn(0, 0.13), 0.02 + 0.012 * k + dip.call(-0.6, 0.4), 0.4 + r.randfn(0, 0.1)), r.randf() * 360.0, Vector3(-88, 0, 0))
	tm.pop()
	# shoes nailed along the gable, one for every beast ever shod here
	tm.push_at(Vector3(-7.012, 0, 0), -90.0)
	for k in 13:      # between the two windows
		tm.push(Transform3D(Basis(Vector3.BACK, r.randfn(0, 0.12)).scaled(Vector3.ONE * r.randf_range(1.2, 1.7)), Vector3(-0.78 + (k % 5) * 0.38 + 0.06 * (k / 5), 2.5 - 0.36 * (k / 5), 0.0)))
		W.horseshoe(tm, Vector3.ZERO, 0)
		tm.pop()
	tm.pop()
	# the muck heap, steaming, and the barrow that is never empty
	var heap := Kit.on(low, -10.2, -4.6)
	var rough := FastNoiseLite.new()
	rough.seed = 95
	rough.frequency = 1.5
	# forked up in barrow loads, so it is all shoulders, slumped toward the yard and crumbling at the foot
	var top := func(x: float, z: float) -> float:
		var y := 0.0
		for load: Array in [[-0.25, -0.1, 0.62, 0.62], [0.45, 0.15, 0.5, 0.42], [0.05, 0.5, 0.46, 0.3], [-0.75, 0.3, 0.42, 0.24], [0.7, -0.4, 0.4, 0.26]]:
			var d := Vector2(x - load[0], z - load[1]).length() / (load[2] as float)
			y = maxf(y, (load[3] as float) * (1.0 - smoothstep(0.1, 1.15, d)))
		return y + (0.16 * rough.get_noise_2d(x * 0.9, z * 0.9) + 0.06 * rough.get_noise_2d(x * 2.4, z * 2.4 + 9.0)) * smoothstep(0.0, 0.14, y)
	J.sheet(tm, 40, 32, "muck", Vector3.UP, Vector2(2.8, 2.2), func(u: float, v: float) -> Vector3:
		var x := (u - 0.5) * 2.8
		var z := (v - 0.5) * 2.2
		var y := float(top.call(x, z))
		return heap + Vector3(x, y - 0.05 - 0.7 * (1.0 - smoothstep(0.0, 0.05, y)), z))      # the sheet's corners go under
	for k in 60:      # clods, most of them rolled down to the foot
		var a := r.randf() * TAU
		var d := sqrt(r.randf()) * 1.15
		var x := cos(a) * d
		var z := sin(a) * d * 0.8
		var g := r.randf_range(0.035, 0.1) * (1.3 if d < 0.7 else 0.9)
		TownProps.boulder(tm, heap + Vector3(x, float(top.call(x, z)) + g * 0.1, z), Vector3(g * 1.2, g * 0.7, g), 9700 + k, "muck")
	for k in 260:      # straw all through it, in wads and single stalks, bedded in, no two one way
		var wad := J.dice(9800 + k / 9)
		var x := wad.randf_range(-0.95, 0.95) + r.randfn(0, 0.11)
		var z := wad.randf_range(-0.7, 0.7) + r.randfn(0, 0.09)
		var turn := wad.randf() * TAU + r.randfn(0, 0.5)
		var half := Vector3(cos(turn), 0, sin(turn)) * r.randf_range(0.04, 0.11)
		var p0 := heap + Vector3(x, 0, z) - half
		var p1 := heap + Vector3(x, 0, z) + half
		p0.y += float(top.call(x - half.x, z - half.z)) - 0.02
		p1.y += float(top.call(x + half.x, z + half.z)) + r.randf_range(-0.02, 0.025)
		tm.tube([p0, p0.lerp(p1, 0.5) + Vector3(0, r.randf_range(0.0, 0.015), 0), p1], [0.004, 0.006, 0.004], "straw" if k % 4 else "straw_old", 3)
	W.pitchfork(tm, heap + Vector3(-0.2, 0.4, 0.0), 60, 12.0)
	W.wheelbarrow(tm, Kit.on(low, -8.6, -5.6), 100)
	# where people climb up: three steps to nowhere, hollowed by boots
	for k in 3:
		Stones.block(tm, Kit.on(low, 9.6 + k * 0.36, 5.0, 0.12 + k * 0.17), Vector3(0.42, 0.34 + k * 0.05, 0.75), "ancient_cut", Vector3(0, r.randfn(0, 3), 0), 4, 0.06)
	tm.add_shape(TownMesh.box_shape(Vector3(1.1, 0.5, 0.75)), Transform3D(Basis(), Kit.on(low, 9.95, 5.0, 0.25)), "stone")
	# hoof prints from the doors to the paddock gate, full of rain
	for k in 26:
		var t := k / 25.0
		var p := Vector2(-7.9 + 0.35 * (k % 2) + 0.4 * sin(t * 5.0), lerpf(3.6, -5.2, t))
		if t > 0.72:
			p = Vector2(lerpf(-8.0, 0.3, (t - 0.72) / 0.28), -5.6 + 0.3 * (k % 2))
		var ring := []
		for q in 8:
			var a := lerpf(-0.7, PI + 0.7, q / 7.0)
			ring.append(Kit.on(low, p.x + cos(a) * 0.09, p.y + sin(a) * 0.1, 0.012))
		tm.tube(ring, W._radii(8, 0.017, 0.017), "earth", 4)


static func _post(tm: TownMesh, low: Callable, p: Vector2, n: int) -> void:
	Kit.limb(tm, [Kit.on(low, p.x, p.y, -0.3), Kit.on(low, p.x + 0.02, p.y, 0.6), Kit.on(low, p.x, p.y, 1.28 + 0.1 * sin(n * 2.0))], 0.1, 0.082, "pole_grey", n, 9, 0.06, 0.2)


static func _log_trough(tm: TownMesh, long: float) -> void:
	J.sheet(tm, 20, 12, "bark", Vector3.UP, Vector2(1.7, long), func(u: float, v: float) -> Vector3:
		var a := PI + (PI) * u
		return Vector3((v - 0.5) * long, 0.62 + 0.4 * sin(a) * (1.0 + 0.04 * sin(v * 9.0)) + 0.02 * sin(v * 7.0), cos(a) * 0.42), true)
	J.sheet(tm, 12, 8, "wood_dark", Vector3.UP, Vector2(1.3, long), func(u: float, v: float) -> Vector3:
		var a := PI + PI * u
		return Vector3((v - 0.5) * (long - 0.3), 0.63 + 0.28 * sin(a), cos(a) * 0.32), true)
	for s: float in [-1.0, 1.0]:
		J.sheet(tm, 8, 3, "log", Vector3(s, 0, 0), Vector2(0.8, 0.4), func(u: float, v: float) -> Vector3:
			var a := PI + PI * u
			return Vector3(s * long * 0.5, 0.62 + 0.4 * sin(a) * (1.0 - v), cos(a) * 0.42 * (1.0 - v)))
		tm.box(Vector3(s * long * 0.44, 0.5, 0), Vector3(0.22, 0.26, 0.6), "log", Vector3.ZERO, false)
		J.plank(tm, Vector3(0, 0.64, s * 0.37), Vector3(long, 0.05, 0.12), "timber_old", 9420 + int(s), {"arris": 0.02, "rough": 0.012})
		for q: float in [-0.75, 0.75]:
			Stones.block(tm, Vector3(q, 0.1, s * 0.2), Vector3(0.36, 0.34, 0.36), "ancient_cut", Vector3(0, q * 20, 0), 3, 0.09)
	tm.box(Vector3(0, 0.57, 0), Vector3(long - 0.32, 0.02, 0.58), "water", Vector3.ZERO, false)
	tm.add_shape(TownMesh.box_shape(Vector3(long, 0.7, 0.85)), Transform3D(Basis(), Vector3(0, 0.35, 0)), "timber")


# ---------------------------------------------------------------- the bathhouse, out of doors

static func _baths(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(9500)
	# a floor of big blue slabs from the road to the porch, warm from the drain that runs under it
	for j in 5:
		var x := -2.7 + 0.2 * (j % 2)
		while x < 2.5:
			var w := r.randf_range(0.85, 1.5)
			Stones.block(tm, Kit.on(low, x + w * 0.5, 6.9 + j * 0.78, -0.045 + r.randf_range(-0.012, 0.012)), Vector3(w - 0.05, 0.2, 0.74), "stone_dark_cut", Vector3(r.randfn(0, 0.7), r.randfn(0, 1.2), r.randfn(0, 0.7)), 3, 0.05)
			x += w
	# two old bathers in stone either side, one testing the water with a toe
	for s: float in [-1.0, 1.0]:
		tm.push_at(Kit.on(low, s * 3.35, 6.75), s * -24.0)      # not further out: the cliff walk runs there
		_bather(tm, s)
		tm.pop()
	# clogs in a rack, more left than right
	tm.push_at(Vector3(-3.4, 0, 5.45))
	for y: float in [0.28, 0.72]:
		J.plank(tm, Vector3(0, y, 0), Vector3(1.7, 0.05, 0.34), "timber_old", 9510 + int(y * 4), {"arris": 0.012})
		for k in 5:
			if (k + int(y * 4)) % 4 == 3:
				continue
			for q: float in [-0.06, 0.06]:
				var c := Vector3(-0.65 + k * 0.32 + q, y + 0.03, 0.02 + r.randfn(0, 0.02))
				tm.tube([c + Vector3(0, 0.03, -0.12), c + Vector3(0, 0.035, 0.0), c + Vector3(0, 0.045, 0.08), c + Vector3(0, 0.03, 0.14)], [0.03, 0.035, 0.044, 0.012], "wood", 7)
	for s: float in [-0.85, 0.85]:
		J.plank(tm, Vector3(s, 0.48, 0), Vector3(0.06, 1.0, 0.36), "timber_old", 9515 + int(s * 3), {"arris": 0.014})
	tm.pop()
	# duckboards round the gable to the warm pool at the back
	var path := Kit.curve([Vector3(4.3, 0, 7.4), Vector3(9.4, 0, 5.8), Vector3(11.0, 0, 2.2), Vector3(10.8, 0, -1.4), Vector3(10.2, 0, -2.9)], 7)
	for k in path.size() - 1:
		var p := path[k]
		var d := (path[k + 1] - p).normalized()
		tm.push_at(Kit.on(low, p.x, p.z, 0.09), rad_to_deg(atan2(d.x, d.z)) + r.randfn(0, 1.5))
		for q in 2:
			J.plank(tm, Vector3(r.randfn(0, 0.03), 0, -0.13 + q * 0.27), Vector3(1.05 + r.randf_range(-0.06, 0.06), 0.045, 0.21), "timber_old", 9520 + k * 2 + q, {"arris": 0.012, "rough": 0.008})
		for s: float in [-0.36, 0.36]:
			J.plank(tm, Vector3(s, -0.06, 0), Vector3(0.09, 0.09, 0.62), "timber_old", 9560 + k, {"arris": 0.01})
		tm.pop()
	_warm_pool(tm, low, r)
	_boiler(tm, low, r)
	# the bank on the other side held up with stones and planted with what goes in the water
	for k in 11:
		var z := 4.6 - k * 0.92
		Stones.block(tm, Kit.on(low, -7.3 + 0.12 * sin(k * 1.4), z, 0.14), Vector3(0.95, r.randf_range(0.4, 0.62), 0.5), "stone_blue_cut", Vector3(r.randfn(0, 2), 90 + r.randfn(0, 5), r.randfn(0, 2)), 3, 0.08)
		tm.herb(["spikes", "bush", "spikes", "daisy"][k % 4], Kit.on(low, -8.0, z + 0.3, 0.02), r.randf_range(0.9, 1.3), r.randf() * TAU, Color(0.66, 0.52, 0.86))
	F.bench(tm, Kit.on(low, -6.65, 3.4), 90, 1.7)


## Sitting on a block, wrapped in a towel of stone. s > 0: an old woman with a foot out; else a man asleep.
static func _bather(tm: TownMesh, s: float) -> void:
	var m := "ancient_smooth"
	Stones.block(tm, Vector3(0, 0.22, -0.12), Vector3(0.95, 0.52, 0.85), "stone_blue_cut", Vector3.ZERO, 4, 0.05)
	tm.push_at(Vector3(0, 0.46, -0.1))
	# the towel falls from the breast to the knees in folds
	J.sheet(tm, 26, 14, m, Vector3.UP, Vector2(2.2, 1.0), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var y := lerpf(-0.02, 0.62, v)
		var wide := lerpf(0.4, 0.25, smoothstep(0.0, 0.7, v)) * (1.0 + 0.1 * sin(PI * v))
		var lap := 0.3 * smoothstep(0.42, 0.1, v) * maxf(sin(a), 0.0)
		var f := 1.0 + 0.05 * sin(a * 9.0 + v * 2.0) * (1.0 - v)
		return Vector3(cos(a) * wide * f, y, sin(a) * (wide * 0.8 * f + lap) + 0.03))
	tm.tube([Vector3(0, 0.55, 0.0), Vector3(0, 0.72, -0.02), Vector3(0, 0.84, 0.0), Vector3(0, 0.95, 0.03 + (0.07 if s < 0 else 0.0))], [0.25, 0.27, 0.13, 0.09], m, 12)
	var head := Vector3(0, 1.1 if s > 0 else 1.04, 0.08 if s > 0 else 0.15)
	tm.blob(head, Vector3(0.135, 0.17, 0.155), m, 14, 10)
	tm.tube([head + Vector3(0, 0.03, 0.14), head + Vector3(0, -0.03, 0.18), head + Vector3(0, -0.05, 0.14)], [0.015, 0.03, 0.016], m, 6)
	# a towel wound round the head
	for k in 4:
		var ring := []
		for q in 15:
			var a := TAU * q / 14.0
			ring.append(head + Vector3(cos(a) * (0.15 - k * 0.022), 0.08 + k * 0.045 + 0.02 * sin(a + k), sin(a) * (0.16 - k * 0.022) - 0.01))
		tm.tube(ring, W._radii(15, 0.045, 0.045), m, 7)
	tm.blob(head + Vector3(0, 0.24, 0), Vector3(0.08, 0.06, 0.08), m, 9, 6)
	for q: float in [-1.0, 1.0]:
		var hand := Vector3(q * 0.12, 0.3, 0.42) if s < 0 else Vector3(q * 0.44, 0.02, 0.12)
		tm.tube([Vector3(q * 0.24, 0.72, -0.01), Vector3(q * 0.36, 0.45, 0.06), hand], [0.085, 0.07, 0.045], m, 8)
		tm.blob(hand, Vector3(0.055, 0.045, 0.07), m, 8, 5)
		var out := 0.34 if (s > 0 and q > 0) else 0.0
		tm.tube([Vector3(q * 0.15, 0.05, 0.42), Vector3(q * 0.16, -0.12 + out * 0.5, 0.52 + out * 0.6), Vector3(q * 0.16, -0.42 + out * 0.9, 0.5 + out)], [0.105, 0.09, 0.055], m, 9)
		tm.tube([Vector3(q * 0.16, -0.42 + out * 0.9, 0.48 + out), Vector3(q * 0.17, -0.43 + out * 0.8, 0.7 + out)], [0.06, 0.035], m, 7)
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(0.95, 1.4, 0.95)), Transform3D(Basis(), Vector3(0, 0.7, 0)), "stone")


## Where the hot water ends up. Free, out in the weather, and better than what they charge for inside.
static func _warm_pool(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var g := float(low.call(POOL.x, POOL.z))
	tm.push_at(Vector3(POOL.x, g, POOL.z))
	var edge := func(a: float) -> float: return 2.0 + 0.32 * sin(a * 2.0 + 0.6) + 0.16 * sin(a * 3.0)
	J.sheet(tm, 30, 4, "river_stone", Vector3.UP, Vector2(4.0, 4.0), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		return Vector3(cos(a), 0, sin(a)) * (edge.call(a) as float) * v + Vector3(0, 0.03, 0))
	J.sheet(tm, 30, 3, "water", Vector3.UP, Vector2(4.0, 4.0), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		return Vector3(cos(a), 0, sin(a)) * (edge.call(a) as float) * v + Vector3(0, 0.27, 0))
	var n := 19
	for k in n:
		var a := TAU * (k + 0.5) / n
		var d: float = edge.call(a)
		var s := r.randf_range(0.55, 0.95)
		TownProps.boulder(tm, Vector3(cos(a) * (d + 0.18), 0.12 + s * 0.12, sin(a) * (d + 0.18)), Vector3(s * 0.55, s * 0.4, s * 0.46), 9600 + k, "river_stone")
		if k % 3 == 1:
			tm.herb(["iris", "bush", "reeds"][k % 3], Vector3(cos(a) * (d + 0.75), float(low.call(POOL.x + cos(a) * (d + 0.75), POOL.z + sin(a) * (d + 0.75))) - g, sin(a) * (d + 0.75)), r.randf_range(0.8, 1.1), a, Color(0.5, 0.45, 0.85))
	tm.add_shape(TownMesh.cyl_shape(2.3, 0.5), Transform3D(Basis(), Vector3(0, 0.05, 0)), "stone")
	# the spout: a clay pipe out of the wall, mossed, with a face worn off it
	tm.tube([Vector3(-3.6, 0.95, 0.9), Vector3(-2.5, 0.85, 0.7), Vector3(-1.75, 0.7, 0.55)], [0.12, 0.115, 0.13], "clay", 12)
	Stones.block(tm, Vector3(-2.4, 0.38, 0.68), Vector3(0.6, 0.78, 0.5), "stone_blue_cut", Vector3(0, 14, 0), 4, 0.07)
	# flat stones in the water to sit on, a jug, a towel, a duck somebody carved
	for e: Array in [[0.9, -1.0, 0.7], [1.15, 0.9, 0.6]]:
		Stones.block(tm, Vector3(e[0], 0.17, e[1]), Vector3(e[2], 0.3, 0.55), "ancient_cut", Vector3(0, e[1] * 40, 0), 3, 0.09)
	tm.tube([Vector3(-0.42, 0.3, 0.4), Vector3(-0.3, 0.32, 0.42), Vector3(-0.17, 0.33, 0.45), Vector3(-0.13, 0.42, 0.46)], [0.02, 0.07, 0.06, 0.035], "paint_ochre", 8)
	tm.blob(Vector3(-0.11, 0.44, 0.465), Vector3(0.045, 0.04, 0.04), "paint_ochre", 8, 6)
	tm.tube([Vector3(-0.08, 0.435, 0.47), Vector3(-0.035, 0.43, 0.48)], [0.016, 0.006], "cloth_rust", 5)
	var post := Vector3(2.6, 0, 1.7)
	tm.tube([post - Vector3(0, 0.3, 0), post + Vector3(0.02, 1.0, 0), post + Vector3(-0.05, 1.95, 0), post + Vector3(-0.5, 2.15, -0.25)], [0.07, 0.06, 0.05, 0.03], "timber_old", 8)
	F.lantern(tm, post + Vector3(-0.45, 2.1, -0.24), "lantern", 0.9)
	J.cloth(tm, 4, 7, "cloth_oat", 1, Vector2(0.5, 0.9), func(u: float, v: float) -> Vector3:
		return post + Vector3(-0.02 + (u - 0.5) * 0.42, 1.35 - 0.85 * v, 0.09 + 0.05 * sin(u * 8.0) * v))
	tm.pop()


## The fire that heats it all: a copper as big as a room, set in brick under a roof of its own.
static func _boiler(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	tm.push_at(Vector3(0.6, 0, -5.0), 180.0)
	var g := func(x: float, z: float) -> float: return low.call(0.6 - x, -5.0 - z)
	tm.hewn(Vector3(0, 0.5, 1.2), Vector3(2.5, 1.2, 2.2), "brick", Vector3.ZERO, true)
	J.turned(tm, Vector3(0, 1.08, 1.2), [Vector2(0.98, 0), Vector2(1.02, 0.12), Vector2(1.0, 0.75), Vector2(0.93, 0.95), Vector2(0.62, 1.2), Vector2(0.3, 1.32), Vector2(0.28, 1.42), Vector2(0, 1.44)], 26, "copper_old")
	for y: float in [0.1, 0.72]:
		tm.tube(W._arc_v(Vector3.ZERO, 1.03, 24).map(func(v: Vector3) -> Vector3: return Vector3(v.x, 1.1 + y, 1.2 + v.y)), W._radii(25, 0.035, 0.035), "iron_rust", 6)
	for k in 20:
		var a := TAU * k / 20.0
		tm.blob(Vector3(cos(a) * 1.04, 1.52, 1.2 + sin(a) * 1.04), Vector3(0.026, 0.026, 0.026), "copper", 6, 4)
	# the mouth, and what one sees of the fire in it
	for k in 7:
		var a := PI * (k + 0.5) / 7.0
		Stones.block(tm, Vector3(cos(a) * 0.52, 0.42 + sin(a) * 0.46, 2.32), Vector3(0.2, 0.22, 0.22), "ancient_cut", Vector3(0, 0, rad_to_deg(a) - 90.0), 3, 0.06)
	tm.box(Vector3(0, 0.45, 2.31), Vector3(0.8, 0.72, 0.03), "ancient_dark", Vector3.ZERO, false)
	tm.blob(Vector3(0, 0.2, 2.33), Vector3(0.3, 0.09, 0.03), "fire", 10, 4)
	for k in 4:
		tm.tube([Vector3(-0.28 + k * 0.18, 0.18, 2.36), Vector3(-0.2 + k * 0.14, 0.26, 2.36)], [0.04, 0.035], "coal", 6)
	tm.push_at(Vector3(-0.5, 0.45, 2.42), -118.0)
	J.plank(tm, Vector3(0.36, 0, 0), Vector3(0.74, 0.7, 0.04), "iron_rust", 9700, {"arris": 0.01})
	tm.pop()
	# pipes into the wall
	for e: Array in [[0.75, 1.85], [-0.7, 1.4]]:
		tm.tube([Vector3(e[0], e[1], 0.55), Vector3(float(e[0]) * 1.1, e[1], 0.2), Vector3(float(e[0]) * 1.1, e[1], -0.15)], [0.09, 0.09, 0.09], "copper_old", 10)
	tm.tube([Vector3(0, 2.45, 1.2), Vector3(0, 3.3, 1.2), Vector3(0.1, 3.9, 1.35), Vector3(0.1, 5.2, 1.35)], [0.17, 0.17, 0.17, 0.16], "iron_rust", 11)
	tm.lathe(Vector3(0.1, 5.25, 1.35), [Vector2(0.34, 0), Vector2(0.06, 0.25), Vector2(0, 0.26)], 11, "iron_rust")
	# its roof
	for x: float in [-2.0, 2.0]:
		J.beam(tm, Vector3(x, -0.3, 2.7), Vector3(x, 2.75, 2.7), 0.2, 0.2, "timber_old", 9710 + int(x), {"arris": 0.035})
		tm.add_shape(TownMesh.box_shape(Vector3(0.22, 2.7, 0.22)), Transform3D(Basis(), Vector3(x, 1.35, 2.7)), "timber")
		J.beam(tm, Vector3(x, 2.1, 2.7), Vector3(x * 0.72, 2.75, 2.7), 0.12, 0.12, "timber_old", 9712 + int(x), {"arris": 0.02})
	J.beam(tm, Vector3(-4.4, 2.8, 2.7), Vector3(2.5, 2.8, 2.7), 0.18, 0.2, "timber_old", 9716, {"arris": 0.03})
	J.beam(tm, Vector3(-4.2, -0.3, 2.7), Vector3(-4.2, 2.75, 2.7), 0.2, 0.2, "timber_old", 9717, {"arris": 0.035})
	J.sheet(tm, 16, 8, "shingle_wood", Vector3.UP, Vector2(7.2, 3.6), func(u: float, v: float) -> Vector3:
		return Vector3(lerpf(-4.6, 2.7, u), lerpf(3.72, 2.78, v) + 0.05 * sin(u * 6.0) * sin(PI * v) + 0.018 * sin(v * 30.0), lerpf(0.05, 3.15, v)), true)
	# a winter of wood under it, laid by somebody who cares
	Landmarks.woodpile(tm, Vector3(-3.95, 0, 0.35), 12, 8, 1.0, r, false)
	tm.add_shape(TownMesh.box_shape(Vector3(2.9, 1.5, 1.1)), Transform3D(Basis(), Vector3(-2.7, 0.7, 0.85)), "timber")
	tm.cyl(Vector3(-2.6, float(g.call(-2.6, 3.4)) - 0.1, 3.5), 0.33, 0.55, "log", 12)
	W.axe(tm, Vector3(-2.58, float(g.call(-2.6, 3.4)) + 0.86, 3.5), 30, Vector3(0, 0, 200), 0.85)
	W.wheelbarrow(tm, Vector3(3.0, g.call(3.0, 1.6), 1.6), 20)
	W.coal_pile(tm, Vector3(1.6, g.call(1.6, 2.0), 2.0), r, 0.45)
	tm.pop()
