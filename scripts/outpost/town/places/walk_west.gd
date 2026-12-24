extends RefCounted
## Along the cliff walk west of the gate, where the town keeps what wants quiet: the bee wall, the sheepfold
## with its stone hut, and the last shrine before the edge of the plateau.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const MarketStall := preload("res://scripts/outpost/town/market_stall.gd")
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const BEES := Vector2(-113.0, 35.2)
const FOLD := Vector2(-160.0, 33.9)
const SHRINE := Vector2(-222.5, 34.2)


static func draw(tm: TownMesh, h: Callable) -> void:
	_bees(tm, h)
	_fold(tm, h)
	_shrine(tm, h)


## A wall of niches, each with a straw skep in it, out of the wind that comes over the edge.
static func _bees(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(5100)
	tm.push(Transform3D(Basis(Vector3.UP, PI + 0.05), Kit.on(h, BEES.x, BEES.y, -0.1)))      # +Z looks at the road
	var bays := 5
	var pitch := 1.12
	var long := bays * pitch + 0.5
	# courses, left open where the niches are
	for face in 2:
		var y := 0.0
		var row := 0
		while y < 2.0:
			var ch: float = [0.34, 0.25, 0.26, 0.24, 0.3, 0.25, 0.26, 0.24][row % 8]
			var x := -long * 0.5
			while x < long * 0.5 - 0.02:
				var l := minf(r.randf_range(0.32, 0.72), long * 0.5 - x)
				if long * 0.5 - x - l < 0.18:
					l = long * 0.5 - x
				var m := x + l * 0.5
				var hole := false
				if face == 0:
					for e in bays:
						var c := (e - (bays - 1) * 0.5) * pitch
						for shelf: float in [0.36, 1.14]:
							if y + ch * 0.5 > shelf and y + ch * 0.5 < shelf + 0.7 and m + l * 0.5 > c - 0.33 and m - l * 0.5 < c + 0.33:
								hole = true
				if not hole:
					Stones.block(tm, Vector3(m, y + ch * 0.5, 0.2 if face == 0 else -0.26), Vector3(l - 0.014, ch - 0.012, 0.52 if face == 0 else 0.34), "ancient_cut" if r.randf() < 0.7 else "stone_dark_cut",
						Vector3(r.randfn(0, 1.0), r.randfn(0, 1.6), r.randfn(0, 1.0)), 4, 0.08)
				x += l
			y += ch
			row += 1
	tm.box(Vector3(0, 1.0, -0.1), Vector3(long - 0.1, 1.9, 0.12), "ancient_bed", Vector3.ZERO, false)
	for e in bays:
		var c := (e - (bays - 1) * 0.5) * pitch
		for k in 2:
			var y: float = [0.36, 1.14][k]
			for s: float in [-1.0, 1.0]:      # jambs, dressed
				Stones.block(tm, Vector3(c + s * 0.42, y + 0.34, 0.2), Vector3(0.2, 0.68, 0.54), "ancient_cut", Vector3(0, r.randfn(0, 1.5), r.randfn(0, 1.0)), 5, 0.06)
			Stones.block(tm, Vector3(c, y - 0.03, 0.27), Vector3(0.98, 0.09, 0.66), "ancient_cut", Vector3(0, r.randfn(0, 1.0), r.randfn(0, 0.7)), 5, 0.05)
			Stones.block(tm, Vector3(c, y + 0.72, 0.23), Vector3(1.04, 0.14, 0.6), "ancient_cut", Vector3(0, r.randfn(0, 1.0), r.randfn(0, 1.0)), 5, 0.06)
			if e == 3 and k == 0:      # one has been taken to be mended
				TownWares.bucket(tm, Vector3(c, y + 0.02, 0.22), false)
				continue
			_skep(tm, Vector3(c, y + 0.015, 0.2), r.randf_range(0.92, 1.06), r)
	# a lean-to of split boards that keeps the rain off the straw
	for k in 26:
		var x := -long * 0.5 - 0.12 + (long + 0.24) * (k + 0.5) / 26.0
		J.beam(tm, Vector3(x, 2.36 + r.randf_range(-0.01, 0.01), -0.55), Vector3(x + r.randf_range(-0.01, 0.01), 1.98 + r.randf_range(-0.025, 0.025), 0.86 + r.randf_range(-0.05, 0.05)), (long + 0.24) / 26.0 + 0.03, 0.03, ["boards_grey", "pole_grey", "timber_old"][r.randi() % 3], r.randi_range(0, 300), {"arris": 0.007, "rough": 0.004, "parts": 3})
	for z: float in [-0.35, 0.62]:
		J.beam(tm, Vector3(-long * 0.5 - 0.1, 2.26 - (z + 0.35) * 0.29, z), Vector3(long * 0.5 + 0.1, 2.27 - (z + 0.35) * 0.29, z), 0.12, 0.12, "timber_old", 300 + int(z * 10.0), {"arris": 0.018, "rough": 0.008})
	for sx: float in [-1.0, 1.0]:
		J.sweep(tm, Kit.curve([Vector3(sx * long * 0.46, 1.35, 0.47), Vector3(sx * long * 0.46, 1.62, 0.62), Vector3(sx * long * 0.46, 1.93, 0.64)], 4), 0.09, 0.1, "timber_old", 310, {"arris": 0.014})
	tm.add_shape(TownMesh.box_shape(Vector3(long, 2.3, 1.0)), Transform3D(Basis(), Vector3(0, 1.1, 0.0)), "stone")
	tm.pop()
	# what they feed on: rows of it, thickest by the wall, with a trodden way between
	for k in 54:
		var row := k % 3
		var x := BEES.x - 3.3 + (k / 3) * 0.38 + r.randf_range(-0.1, 0.1)
		var z := BEES.y - 1.75 - row * 0.62 + 0.14 * sin(x * 1.7)
		if absf(x - BEES.x + 0.8) < 0.55:
			continue
		tm.herb(["spikes", "spikes", "flowers"][row], Kit.on(h, x, z), r.randf_range(0.75, 1.15), r.randf() * TAU, [Color(0.62, 0.5, 0.86), Color(0.52, 0.5, 0.92), Color(0.98, 0.8, 0.32)][row])
	# the keeper's stool, smoker and hat
	var st := Kit.on(h, BEES.x + 3.75, BEES.y - 1.0)
	TownFurniture.stool(tm, st)
	TownWares.jar(tm, st + Vector3(0.5, 0, 0.2), "clay", 1.3)
	TownWares.jar(tm, st + Vector3(0.75, 0, -0.1), "clay", 1.0)


## A coil of straw, round and round, sewn with bramble: a doorway at the foot, and a hackle worn soft.
static func _skep(tm: TownMesh, at: Vector3, s: float, r: RandomNumberGenerator) -> void:
	var turns := 13
	var pts := []
	var lean := Vector3(r.randf_range(-0.03, 0.03), 0, r.randf_range(-0.02, 0.02))
	for k in turns * 16 + 1:
		var t := float(k) / (turns * 16)
		var a := TAU * k / 16.0
		var y := 0.5 * t
		var rad := 0.235 * sqrt(maxf(1.0 - pow(maxf(t - 0.32, 0.0) / 0.68, 2.3), 0.012)) + 0.008 * sin(a * 3.0)
		pts.append(at + (Vector3(cos(a) * rad, y + 0.022, sin(a) * rad) + lean * t) * s)
	var th := []
	th.resize(pts.size())
	th.fill(0.024 * s)
	tm.tube(pts, th, "straw", 5)
	for k in 10:      # the stitches
		var a := TAU * k / 10.0
		var line := []
		for q in 6:
			var i := clampi(int((q / 6.0) * turns) * 16 + int(a / TAU * 16.0), 0, pts.size() - 1)
			line.append((pts[i] as Vector3) + Vector3(cos(a), 0.0, sin(a)) * 0.022 * s)
		tm.tube(line, [0.005, 0.005, 0.005, 0.005, 0.005, 0.004], "bark", 3)
	tm.blob(at + Vector3(0, 0.055, 0.236) * s, Vector3(0.055, 0.045, 0.03) * s, "ancient_dark", 9, 5)
	tm.tube([at + (Vector3(0, 0.49, 0) + lean) * s, at + (Vector3(0.01, 0.6, 0) + lean) * s], [0.028 * s, 0.018 * s], "straw", 6)


## A round fold of dry stone with a corbelled hut built into its wall, for whoever has the night with the ewes.
static func _fold(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(5200)
	var R := 4.1
	var n := 30
	for k in n:
		var a := TAU * k / n
		var gate := absf(wrapf(a + PI * 0.5, -PI, PI)) < 0.24      # toward the road (-Z)
		var hut := absf(wrapf(a - 2.75, -PI, PI)) < 0.42
		if gate or hut:
			continue
		var p := FOLD + Vector2(cos(a), sin(a)) * R
		if p.y > 37.6:
			p.y = 37.6
		var foot := Kit.on(h, p.x, p.y, -0.14)
		tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5 - a), foot))
		var tall := 1.06 + 0.16 * sin(k * 0.9)
		if k == 6 or k == 7:
			tall = 0.62
		var y := 0.0
		var row := 0
		while y < tall - 0.1:
			var ch := r.randf_range(0.17, 0.26)
			var parts := 2 + (row + k) % 2
			for q in parts:
				var w := 0.92 / parts
				Stones.block(tm, Vector3(-0.46 + w * (q + 0.5) + r.randf_range(-0.03, 0.03), y + ch * 0.5, 0), Vector3(w * r.randf_range(0.94, 1.04), ch - 0.008, 0.56 - y * 0.14 + r.randf_range(-0.04, 0.06)), "ancient_cut" if r.randf() < 0.65 else "stone_dark_cut",
					Vector3(r.randfn(0, 2), r.randfn(0, 3), r.randfn(0, 2)), 2, 0.1)
			y += ch
			row += 1
		if tall > 0.9:      # cope stones on edge, leaning on one another
			for q in 5:
				Stones.block(tm, Vector3(-0.4 + q * 0.2, y + 0.11, 0), Vector3(0.17, r.randf_range(0.24, 0.32), r.randf_range(0.4, 0.5)), "ancient_cut", Vector3(r.randfn(0, 3), r.randfn(0, 4), -14.0 + r.randfn(0, 4)), 2, 0.1)
		tm.add_shape(TownMesh.box_shape(Vector3(0.95, 1.4, 0.6)), Transform3D(Basis(), Vector3(0, 0.6, 0)), "stone")
		tm.pop()
	Kit.rubble(tm, h, FOLD + Vector2(cos(TAU * 6.5 / n), sin(TAU * 6.5 / n)) * (R - 0.8), 0.6, 7, 0.4, 5201)
	# the hut: rings of flat stones, each a hand further in, closed with one slab
	var c := FOLD + Vector2(cos(2.75), sin(2.75)) * (R + 0.5)
	tm.push(Transform3D(Basis(Vector3.UP, 0.0), Kit.on(h, c.x, c.y, -0.12)))
	var y := 0.0
	var row := 0
	while y < 2.75:
		var t := y / 2.75
		var rad := 1.55 * sqrt(maxf(1.0 - pow(t, 2.1), 0.0)) + 0.12
		var ch := r.randf_range(0.13, 0.21)
		var m := maxi(5, roundi(TAU * rad / 0.52))
		for k in m:
			var a := TAU * (k + 0.5 * (row % 2)) / m + r.randf_range(-0.05, 0.05)
			if y < 1.28 and absf(wrapf(a + 0.62, -PI, PI)) * rad < 0.42:      # the way in, from inside the fold
				continue
			Stones.block(tm, Vector3(cos(a) * rad, y + ch * 0.5, sin(a) * rad), Vector3(TAU * rad / m * 1.03, ch - 0.006, 0.56 + r.randf_range(-0.07, 0.09)), "ancient_cut" if r.randf() < 0.75 else "stone_dark_cut",
				Vector3(-7.0 * t + r.randfn(0, 1.6), 90.0 - rad_to_deg(a) + r.randfn(0, 3), r.randfn(0, 1.6)), 2, 0.1)
		y += ch
		row += 1
	Stones.block(tm, Vector3(0, 2.84, 0), Vector3(0.95, 0.16, 0.8), "ancient_cut", Vector3(3, 30, 2), 5, 0.1)
	tm.lathe(Vector3(0, 0, 0), [Vector2(1.36, 0.0), Vector2(1.36, 0.9), Vector2(1.05, 1.8), Vector2(0.3, 2.62), Vector2(0, 2.66)], 16, "ancient_dark")
	var way := Vector3(cos(-0.62), 0, sin(-0.62))
	var turn := rad_to_deg(atan2(way.x, way.z))
	Stones.block(tm, way * 1.52 + Vector3(0, 1.4, 0), Vector3(1.25, 0.22, 0.62), "ancient_cut", Vector3(0, turn, 2), 6, 0.08)
	for s: float in [-1.0, 1.0]:
		Stones.block(tm, way * 1.6 + Vector3(way.z, 0, -way.x) * s * 0.5 + Vector3(0, 0.62, 0), Vector3(0.26, 1.36, 0.6), "ancient_cut", Vector3(0, turn, s * 2.0), 6, 0.08)
	J.cloth(tm, 5, 8, "cloth_brown", 1, Vector2(0.74, 1.1), func(u: float, v: float) -> Vector3:      # a blanket for a door, hitched up on one side
		return way * (1.36 + 0.03 * sin(u * 14.0) * v) + Vector3(way.z, 0, -way.x) * ((u - 0.5) * lerpf(0.76, 0.42, v) + 0.12 * v) + Vector3(0, 1.3 - v * (1.02 - 0.16 * u), 0), "lrb")
	tm.add_shape(TownMesh.cyl_shape(1.75, 2.8), Transform3D(Basis(), Vector3(0, 1.3, 0)), "stone")
	tm.pop()
	# a wattle hurdle for a gate, swung half open on a hazel loop
	var g := Kit.on(h, FOLD.x - 0.72, FOLD.y - R)
	tm.push(Transform3D(Basis(Vector3.UP, 0.75), g))
	tm.push_at(Vector3(0.78, 0, 0))
	MarketStall.wattle(tm, 1.5, 0.08, 1.0, 0.0, r)
	tm.pop()
	tm.pop()
	# inside: a rack of hay, a trough cut from one block, ground eaten bare
	var f := Kit.on(h, FOLD.x + 1.2, FOLD.y + 1.6)
	tm.push_at(f, 14.0)
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(s * 0.85, -0.1, z * 0.42), Vector3(s * 0.85, 0.98, z * -0.2), 0.075, 0.07, "timber_old", 400 + int(s + z * 3.0), {"up": Vector3.RIGHT, "arris": 0.012})
	for z: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(-1.0, 1.0, z * 0.46), Vector3(1.0, 1.01, z * 0.46), 0.07, 0.07, "timber_old", 410 + int(z), {"arris": 0.012})
		for k in 9:
			J.beam(tm, Vector3(-0.88 + k * 0.22, 1.0, z * 0.45), Vector3(-0.88 + k * 0.22, 0.46, z * 0.07), 0.035, 0.03, "pole_grey", 420 + k, {"up": Vector3.RIGHT, "arris": 0.006, "parts": 2})
	J.cushion(tm, Vector3(0, 0.95, 0), Vector3(1.75, 0.62, 0.72), "straw", 12, 0.6, 18, 8)
	for k in 60:
		var p := Vector3(r.randf_range(-0.88, 0.88), r.randf_range(0.8, 1.2), r.randf_range(-0.4, 0.4))
		var d := Vector3(r.randfn(0, 1), r.randfn(0, 0.8), r.randfn(0, 1)).normalized() * r.randf_range(0.12, 0.26)
		tm.tube([p, p + d * 0.5 + Vector3(0, 0.02, 0), p + d - Vector3(0, 0.05, 0)], [0.007, 0.006, 0.003], "straw", 3)
	tm.pop()
	tm.push_at(Kit.on(h, FOLD.x + 1.9, FOLD.y - 1.6), 70.0)
	for z: float in [-0.24, 0.24]:
		Stones.block(tm, Vector3(0, 0.2, z), Vector3(1.4, 0.42, 0.13), "ancient_cut", Vector3.ZERO, 6, 0.05)
	for x: float in [-0.66, 0.66]:
		Stones.block(tm, Vector3(x, 0.2, 0), Vector3(0.13, 0.42, 0.5), "ancient_cut", Vector3.ZERO, 6, 0.05)
	tm.box(Vector3(0, 0.17, 0), Vector3(1.3, 0.24, 0.4), "spring", Vector3.ZERO, false)
	tm.pop()


## The last shrine: a little roofed box on a leaning post, a lamp, and a heap that every passer-by has made one stone higher.
static func _shrine(tm: TownMesh, h: Callable) -> void:
	var r := J.dice(5300)
	var at := Kit.on(h, SHRINE.x, SHRINE.y)
	for ring in 7:      # the heap
		var rad := 1.9 - ring * 0.27
		var n := maxi(4, roundi(rad * 15.0))
		for k in n:
			var a := TAU * k / n + ring * 0.7 + r.randf_range(-0.2, 0.2)
			var d := rad + r.randf_range(-0.12, 0.12)
			var s := r.randf_range(0.22, 0.42) * (1.0 - ring * 0.05)
			Stones.block(tm, at + Vector3(cos(a) * d, ring * 0.17 + 0.05, sin(a) * d), Vector3(s * 1.2, s * 0.72, s), ["ancient_cut", "stone_dark_cut", "ancient_cut"][r.randi() % 3], Vector3(r.randf_range(-16, 16), r.randf() * 360.0, r.randf_range(-16, 16)), 2, 0.14)
	tm.lathe(at, [Vector2(1.6, -0.1), Vector2(1.3, 0.1), Vector2(0.66, 0.55), Vector2(0.2, 0.9), Vector2(0, 0.95)], 14, "stone_dark_cut")
	tm.push(Transform3D(Basis(Vector3.UP, PI + 0.3) * (Basis(Vector3.BACK, 0.06) * Basis.from_scale(Vector3.ONE * 1.3)), at + Vector3(0, 0.75, 0)))      # +Z to the road
	var post := J.beam(tm, Vector3(0, -0.4, -0.06), Vector3(0, 1.5, -0.06), 0.2, 0.18, "timber_old", 500, {"up": Vector3.BACK, "arris": 0.03, "rough": 0.012})
	J.wind(tm, post, 0.9, 4, 0.014, "cloth_rust")
	J.beam(tm, Vector3(-0.38, 1.14, 0.06), Vector3(0.38, 1.15, 0.06), 0.42, 0.06, "timber_old", 501, {"arris": 0.012})
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * 0.32, 1.16, 0.0), Vector3(s * 0.32, 1.74, 0.0), 0.05, 0.36, "boards_grey", 502, {"up": Vector3.RIGHT, "arris": 0.01, "parts": 2})
		for k in 6:      # shakes
			J.beam(tm, Vector3(s * 0.62, 1.6, -0.27 + k * 0.125), Vector3(s * -0.01, 2.12, -0.27 + k * 0.125), 0.128, 0.026, ["boards_grey", "pole_grey"][k % 2], 510 + k, {"up": Vector3(s * 0.6, 0.8, 0), "arris": 0.006, "parts": 2})
	J.beam(tm, Vector3(0, 1.45, -0.17), Vector3(0, 2.0, -0.17), 0.6, 0.03, "boards_grey", 503, {"up": Vector3.BACK, "arris": 0.006})
	# who it is for has been worn away by hands: a cloaked figure holding a lamp
	J.turned(tm, Vector3(0, 1.18, 0.0), [Vector2(0.105, 0), Vector2(0.115, 0.05), Vector2(0.09, 0.2), Vector2(0.1, 0.27), Vector2(0.055, 0.33), Vector2(0.065, 0.39), Vector2(0.055, 0.45), Vector2(0, 0.48)], 14, "wood")
	tm.tube([Vector3(-0.08, 1.42, 0.03), Vector3(-0.05, 1.36, 0.12), Vector3(0, 1.35, 0.14)], [0.03, 0.026, 0.02], "wood", 6)
	tm.tube([Vector3(0.08, 1.42, 0.03), Vector3(0.05, 1.36, 0.12), Vector3(0, 1.35, 0.14)], [0.03, 0.026, 0.02], "wood", 6)
	for k in 3:
		tm.cyl(Vector3(-0.2 + k * 0.2, 1.17, 0.2), 0.022, [0.07, 0.04, 0.09][k], "wax", 7, 0.02)
		tm.flame(Vector3(-0.2 + k * 0.2, 1.17 + [0.07, 0.04, 0.09][k], 0.2), 0.05, 0.08)
	for k in 5:
		var p := Vector3(-0.42 + k * 0.21, 1.62 - 0.0 * k, 0.33)
		J.cloth(tm, 1, 4, ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_wine", "cloth_moss"][k], 0, Vector2(0.07, 0.4), func(u: float, v: float) -> Vector3: return p + Vector3((u - 0.5) * 0.07 + 0.05 * v * sin(k * 2.0), -v * (0.3 + 0.07 * (k % 3)), 0.03 * sin(v * 5.0 + k)), "b")
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(1.7, 1.2), Transform3D(Basis(), at + Vector3(0, 0.5, 0)), "stone")
	# a thorn the wind has combed flat, holding on behind it
	var t := at + Vector3(2.6, -0.1, 0.9)
	Kit.limb(tm, [t, t + Vector3(-0.15, 0.7, 0), t + Vector3(-0.7, 1.4, -0.1), t + Vector3(-1.7, 1.9, -0.2), t + Vector3(-2.9, 2.1, -0.15)], 0.17, 0.03, "bark", 520, 10, 0.18, 1.1, 0.7)
	for k in 9:
		var q := t + Vector3(-0.6 - k * 0.27, 1.35 + 0.09 * k, -0.12)
		var tip := q + Vector3(-0.7 - r.randf() * 0.5, 0.18 + r.randf() * 0.35, r.randf_range(-0.6, 0.6))
		Kit.limb(tm, [q, q.lerp(tip, 0.5) + Vector3(0, 0.12, 0), tip], 0.045, 0.01, "bark", 530 + k, 5, 0.1, 0.6)
		tm.herb("bush", tip - Vector3(0, 0.12, 0), r.randf_range(0.7, 1.0), r.randf() * TAU, Color(0.93, 0.92, 0.86))
		tm.herb("bush", q.lerp(tip, 0.55), r.randf_range(0.6, 0.85), r.randf() * TAU, Color(0.93, 0.92, 0.86))


static func finish(root: Node3D, h: Callable) -> void:
	TownFx.light(root, Kit.on(h, SHRINE.x, SHRINE.y - 0.6, 2.2), Color(1, 0.7, 0.42), 0.9, 6.0)
