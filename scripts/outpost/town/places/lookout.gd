extends RefCounted
## The Lookout: a balcony over the drop walled with whatever the old city had lying about (column
## drums, a frieze, cornice), a long bench under it, fires on its two great piers, a wind rose
## in the floor, and a table that says what you are looking at.
## parapet() is called by cliff_wall.gd, the rest by places.gd.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const ROSE := Vector2(0.0, 35.0)
const ROSE_R := 3.9
const TABLE := Vector3(3.5, 0, 38.35)


## at: Callable(s) -> the frame at s metres along the curve, +Z out over the drop. broken: where a shoulder leaned too often.
static func parapet(tm: TownMesh, at: Callable, total: float, broken: float) -> void:
	var r := J.dice(4038)
	var tall := func(s: float) -> float:        # how much wall stands here: never the same for long
		var h := 0.86 + 0.13 * sin(s * 1.1 + 0.6) + 0.08 * sin(s * 2.7)
		return lerpf(0.3, h, smoothstep(0.55, 1.5, absf(s - broken)))
	# a footing of great slabs, then courses of anything, tops left as they came
	var s := -0.2
	while s < total:
		var l := r.randf_range(0.8, 1.5)
		tm.push(at.call(clampf(s + l * 0.5, 0.3, total - 0.3)))
		Stones.block(tm, Vector3(0, 0.12, 0), Vector3(l - 0.015, 0.4, r.randf_range(0.56, 0.66)), "ancient_cut", Vector3(r.randfn(0, 0.8), r.randfn(0, 1.5), r.randfn(0, 0.8)), 6, 0.06)
		tm.pop()
		s += l
	await Pace.rest("lookout: footing")
	var y := 0.32
	var row := 0
	while y < 1.0:
		var ch: float = [0.24, 0.3, 0.2, 0.26][row % 4]
		s = 0.0 if row % 2 else -0.35
		while s < total:
			var l := r.randf_range(0.3, 0.95)
			var m := clampf(s + l * 0.5, 0.15, total - 0.15)
			s += l
			if y + ch * 0.55 > float(tall.call(m)):
				continue
			tm.push(at.call(m))
			Stones.block(tm, Vector3(0, y + ch * 0.5, r.randf_range(-0.03, 0.03)), Vector3(l - 0.014, ch - 0.01, r.randf_range(0.4, 0.5)), "ancient_cut" if r.randf() < 0.72 else "stone_dark_cut",
				Vector3(r.randfn(0, 1.4), r.randfn(0, 1.4), r.randfn(0, 1.6)), 5, 0.07)
			tm.pop()
		y += ch
		row += 1
		await Pace.rest("lookout: course")
	# coping: cornice stones laid on their backs, every one its own depth, some gone
	s = -0.1
	while s < total:
		var l := r.randf_range(0.55, 1.25)
		var m := s + l * 0.5
		s += l
		var h: float = tall.call(clampf(m, 0.0, total))
		if h < 0.66 or m > total + 0.1:
			continue
		tm.push(at.call(m))
		var slope := rad_to_deg(atan2(float(tall.call(m + 0.3)) - float(tall.call(m - 0.3)), 0.6))
		Stones.block(tm, Vector3(0, h + 0.05, r.randf_range(-0.04, 0.03)), Vector3(l - 0.02, r.randf_range(0.14, 0.2), r.randf_range(0.56, 0.72)), "ancient_cut", Vector3(r.randfn(0, 2.0), r.randfn(0, 2.5), slope + r.randfn(0, 1.0)), 6, 0.07)
		tm.pop()
	# buttresses made of column drums, set on end, no two of one column
	for k in 4:
		var m: float = total * [0.15, 0.36, 0.53, 0.82][k]
		tm.push(at.call(m))
		tm.push_at(Vector3(0, 0, 0.02), k * 40.0, Vector3(r.randfn(0, 1.0), 0, r.randfn(0, 1.0)))
		_drum(tm, 0.0, 0.5, 0.42, 16, 210 + k)
		_drum(tm, 0.5, [0.92, 1.04, 0.84, 0.98][k], 0.385, 16 if k != 1 else 0, 220 + k)
		if k != 2:      # a worn capital turned over to make a seat for a gull
			J.turned(tm, Vector3(0, [0.92, 1.04, 0.84, 0.98][k], 0), [Vector2(0.37, 0), Vector2(0.4, 0.04), Vector2(0.38, 0.08), Vector2(0.47, 0.17), Vector2(0.5, 0.24), Vector2(0.48, 0.28), Vector2(0, 0.3)], 18, "ancient_smooth")
		tm.pop()
		tm.pop()
	await Pace.rest("lookout: drums")
	# what broke away, on the paving inside
	var spot: Transform3D = at.call(broken)
	for k in 6:
		var p: Vector3 = spot * Vector3(r.randfn(0, 0.7), 0, -r.randf_range(0.55, 1.3))
		var z := r.randf_range(0.2, 0.5)
		Stones.block(tm, p + Vector3(0, z * 0.25, 0), Vector3(z * 1.4, z * 0.66, z), "ancient_cut", Vector3(r.randf_range(-14, 14), r.randf() * 360.0, r.randf_range(-14, 14)), 4, 0.1)
	# a bench all the way round: slabs on stubs, hollowed where people have sat for longest
	s = 1.0
	while s < total - 1.2:
		var l := r.randf_range(1.15, 1.75)
		var m := s + l * 0.5
		s += l
		if absf(m - broken) < 1.6:
			continue
		tm.push(at.call(m))
		for e: float in [-0.36, 0.36]:
			Stones.block(tm, Vector3(e * l, 0.17, -0.55), Vector3(0.24, 0.38, 0.36), "stone_dark_cut", Vector3(0, r.randfn(0, 4), 0), 4, 0.08)
		Stones.block(tm, Vector3(0, 0.42, -0.56), Vector3(l - 0.03, 0.13, r.randf_range(0.46, 0.54)), "ancient_cut", Vector3(r.randfn(0, 1.0), r.randfn(0, 1.4), r.randfn(0, 0.9)), 7, 0.05)
		tm.add_shape(TownMesh.box_shape(Vector3(l, 0.5, 0.5)), Transform3D(Basis(), Vector3(0, 0.23, -0.55)), "stone")
		tm.pop()
	await Pace.rest("lookout: bench")
	# two great piers with a fire on each: they see it from the foot of the climb
	for sx: float in [-1.0, 1.0]:
		tm.push_at(Vector3(sx * 7.85, 0, 37.95), 3.0 * sx, Vector3(0, 0, sx * 0.9))
		Stones.courses(tm, Vector3(0, -0.1, 0), Vector3(1.12, 0.62, 1.2), "ancient_cut", r, 0.34, 0.0, 5, 0.06)
		Stones.block(tm, Vector3(0, 0.6, 0), Vector3(1.0, 0.18, 1.06), "ancient_cut", Vector3(0, 2, 0), 6, 0.05)
		var top := 1.86
		_drum(tm, 0.68, 1.22, 0.4, 16, 230 + int(sx))
		_drum(tm, 1.22, top, 0.385, 16, 240 + int(sx))
		tm.push_at(Vector3(0, top - 0.02, 0), 20.0 * sx)
		StreetArt._draw_cresset(tm, 0 if sx > 0.0 else 1)
		tm.pop()
		tm.flame(Vector3(0, top + 1.13, 0), 0.56, 0.62)
		tm.pop()


## One drum of a fluted column between y0 and y1, chipped where it met the next. flutes 0: worn smooth.
static func _drum(tm: TownMesh, y0: float, y1: float, radius: float, flutes: int, seed_value: int, mat := "ancient_smooth") -> void:
	var r := J.dice(seed_value)
	var n := 48 if flutes else 20
	var bites := []
	for k in 4:
		bites.append([r.randf() * TAU, r.randf_range(0.1, 0.28), r.randf_range(0.03, 0.09), k % 2])
	var turn := r.randf() * TAU
	J.sheet(tm, n, 8, mat, Vector3.RIGHT, Vector2(TAU * radius, y1 - y0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var y := lerpf(y0, y1, v)
		var rad := radius
		if flutes:
			rad -= 0.075 * radius * pow(absf(sin((a + turn) * flutes * 0.5)), 0.7) * smoothstep(0.0, 0.12, v) * smoothstep(1.0, 0.88, v)
		rad *= 1.0 - 0.05 * (1.0 - smoothstep(0.0, 0.05, minf(v, 1.0 - v)))
		for b: Array in bites:
			var d := absf(wrapf(a - float(b[0]), -PI, PI)) / float(b[1])
			var dv := (1.0 - v if b[3] else v) * (y1 - y0) / 0.16
			rad -= float(b[2]) * maxf(0.0, 1.0 - d * d - dv * dv)
		return Vector3(cos(a) * rad, y, sin(a) * rad))
	for y: float in [y0, y1]:
		J.turned(tm, Vector3(0, y, 0), [Vector2(0, 0.0), Vector2(radius * 0.96, 0.0)] if y == y0 else [Vector2(radius * 0.96, 0.0), Vector2(0, 0.004)], 24, mat)


# ---------------------------------------------------------------- the floor and what stands on it

static func draw(tm: TownMesh, _h: Callable) -> void:
	_rose(tm)
	_table(tm, TABLE)
	_troughs(tm)


## A wind rose in the paving, eight points in two stones each, worn down in the middle where everyone stands.
static func _rose(tm: TownMesh) -> void:
	var r := J.dice(3500)
	tm.push_at(Vector3(ROSE.x, 0, ROSE.y))
	# the bed between the points: small setts in rings, none under the points' middles
	for ring in 9:
		var rad := 0.72 + ring * 0.31
		var n := roundi(TAU * rad / 0.38)
		for k in n:
			var a := TAU * (k + 0.5 * (ring % 2)) / n + r.randf_range(-0.02, 0.02)
			Stones.block(tm, Vector3(cos(a) * rad, -0.028 + r.randf_range(-0.006, 0.006), sin(a) * rad), Vector3(TAU * rad / n - 0.02, 0.13, 0.29), "ancient_cut" if ring > 6 else "stone_warm_cut",
				Vector3(r.randfn(0, 1.0), 90.0 - rad_to_deg(a), r.randfn(0, 1.0)), 2, 0.06)
	# the points: long ones first; each is a pale half and a slate half meeting in a ridge you can feel with a boot
	for k in 8:
		var a := TAU * k / 8.0
		var long := 3.5 if k % 2 == 0 else 2.3
		var wide := 0.74 if k % 2 == 0 else 0.56
		var y := 0.074 if k % 2 == 0 else 0.06
		var tip := Vector3(sin(a) * long, y - 0.03, -cos(a) * long)
		for s: float in [-1.0, 1.0]:
			var sh := Vector3(sin(a + s * PI / 8.0) * wide * 1.75, y - 0.022, -cos(a + s * PI / 8.0) * wide * 1.75)
			var c := Vector3(0, y, 0)
			var mat := "slate_dressed" if s > 0.0 else "trim_stone"
			var nrm := (tip - c).cross(sh - c).normalized()
			nrm = nrm if nrm.y > 0.0 else -nrm
			var tri := [c, tip, sh] if (tip - c).cross(sh - c).y < 0.0 else [c, sh, tip]
			tm.tri(tri[0], tri[1], tri[2], mat, tri.map(func(p: Vector3) -> Vector2: return Vector2(p.x + k * 3.0, p.z)), [nrm, nrm, nrm])
			tm.quad(sh, tip, tip - Vector3(0, 0.12, 0), sh - Vector3(0, 0.12, 0), mat)
			tm.quad(tip, sh, sh - Vector3(0, 0.12, 0), tip - Vector3(0, 0.12, 0), mat)
			tm.tube([sh + Vector3(0, 0.004, 0), tip + Vector3(0, 0.004, 0)], [0.016, 0.01], "brass", 4)
	J.turned(tm, Vector3(0, 0, 0), [Vector2(0.62, -0.05), Vector2(0.62, 0.075), Vector2(0.57, 0.09), Vector2(0.5, 0.085), Vector2(0.48, 0.074), Vector2(0.16, 0.072), Vector2(0.12, 0.095), Vector2(0, 0.1)], 32, "verdigris")
	for k in 16:
		var a := TAU * k / 16.0
		tm.tube([Vector3(sin(a) * 0.2, 0.082, -cos(a) * 0.2), Vector3(sin(a) * (0.46 if k % 2 == 0 else 0.36), 0.076, -cos(a) * (0.46 if k % 2 == 0 else 0.36))], [0.014, 0.005], "brass", 4)
	# the rim, and in it a disc of copper for every wind there is, the biggest toward the drop
	for k in 32:
		var a := TAU * k / 32.0
		var great := k % 8 == 0
		var out := Vector3(sin(a), 0, -cos(a))
		if k % 4 == 0:
			tm.push(Transform3D(Basis(Vector3.UP, -a), out * 3.72))
			Stones.block(tm, Vector3(0, -0.03, 0), Vector3(0.78, 0.17, 0.66), "ancient_cut", Vector3.ZERO, 4, 0.03)
			J.turned(tm, Vector3(0, 0.045, 0), [Vector2(0.25, 0), Vector2(0.24, 0.014), Vector2(0.2, 0.018), Vector2(0.19, 0.01), Vector2(0, 0.012)], 18, "verdigris")
			for q in 3 if great else 2:      # curls of moving air
				var pts := []
				for e in 7:
					var t := e / 6.0
					pts.append(Vector3(-0.13 + 0.2 * t + 0.035 * sin(t * 5.0), 0.064, (q - 0.8) * 0.085 - 0.05 * sin(t * PI) + 0.03 * t))
				tm.tube(pts, [0.004, 0.009, 0.011, 0.011, 0.01, 0.008, 0.004], "brass", 4)
			tm.pop()
			continue
		Stones.block(tm, out * 3.72, Vector3(0.7, 0.15, 0.4), "ancient_cut", Vector3(r.randfn(0, 0.5), -rad_to_deg(a) + r.randfn(0, 1.0), r.randfn(0, 0.5)), 4, 0.045)
	tm.pop()
	# at either side, clear of both streets, an arm of bench to sit and watch the others look: a game left on one,
	# supper on the other
	for s: float in [-1.0, 1.0]:
		for k in 3 if s > 0.0 else 2:
			var a := s * ((1.33 if s > 0.0 else 1.58) + k * 0.235)
			var out := Vector3(sin(a), 0, -cos(a))
			tm.push(Transform3D(Basis(Vector3.UP, -a), Vector3(ROSE.x, 0, ROSE.y) + out * (5.7 if s > 0.0 else 6.45)))
			for e: float in [-0.42, 0.42]:
				Stones.block(tm, Vector3(e, 0.17, 0), Vector3(0.26, 0.4, 0.42), "stone_dark_cut", Vector3(0, r.randfn(0, 4), 0), 3, 0.08)
			Stones.block(tm, Vector3(0, 0.43, 0), Vector3(1.3, 0.14, 0.56), "ancient_cut", Vector3(r.randfn(0, 0.8), r.randfn(0, 1), r.randfn(0, 0.8)), 6, 0.05)
			tm.add_shape(TownMesh.box_shape(Vector3(1.3, 0.5, 0.55)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "stone")
			if k == 1 and s < 0.0:
				TownWares.dice_game(tm, Vector3(0.1, 0.51, 0), r)
				TownWares.tankard(tm, Vector3(-0.36, 0.51, 0.05), 40)
			elif k == 2 and s > 0.0:
				TownWares.cheese(tm, Vector3(0.05, 0.51, 0.02), 0.12, true)
				TownWares.loaf(tm, Vector3(-0.3, 0.51, 0.0), 30)
				TownWares.bottle(tm, Vector3(0.36, 0.51, -0.08))
			tm.pop()


## A drum with a slate on it, tilted so you can read it with the view behind.
static func _table(tm: TownMesh, at: Vector3) -> void:
	tm.push_at(at, 0.0)
	Stones.block(tm, Vector3(0, 0.03, 0), Vector3(1.0, 0.2, 0.9), "ancient_cut", Vector3(0, 5, 0), 5, 0.07)
	_drum(tm, 0.1, 0.74, 0.34, 14, 260)
	J.turned(tm, Vector3(0, 0.72, 0), [Vector2(0.33, 0), Vector2(0.36, 0.04), Vector2(0.34, 0.09), Vector2(0.42, 0.17), Vector2(0.44, 0.22), Vector2(0, 0.24)], 18, "ancient_smooth")
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(16.0)), Vector3(0, 1.0, 0)))
	var out := PackedVector2Array()
	for k in 17:      # a half moon, straight side toward the reader
		var a := PI * k / 16.0
		out.append(Vector2(cos(a) * 0.86, sin(a) * 0.66 - 0.3))
	J.slab(tm, out, -0.05, 0.05, "slab_stone", 88, 0.02)
	# the skyline, cast in bronze along its far edge: peaks, the great wave, the towers nobody has been to
	var r := J.dice(4040)
	var tops := PackedVector3Array()
	for k in 41:
		var a := PI * (k + 0.5) / 41.0
		var h := 0.05 + 0.05 * absf(sin(k * 0.7)) + 0.03 * absf(sin(k * 1.9 + 1.0)) + (0.09 if k in [11, 12] else 0.0) + (0.1 if k == 27 else 0.0) + r.randf_range(0.0, 0.015)
		tops.append(Vector3(cos(a) * 0.76, 0.05 + h, sin(a) * 0.57 - 0.3))
	for k in 40:
		var a := tops[k]
		var b := tops[k + 1]
		var a0 := Vector3(a.x, 0.045, a.z)
		var b0 := Vector3(b.x, 0.045, b.z)
		var back := Vector3(0, 0, 0.022)
		tm.quad(a0, b0, b, a, "verdigris")
		tm.quad(b0 + back, a0 + back, a + back, b + back, "verdigris")
		tm.quad(a, b, b + back, a + back, "brass")
		tm.quad(b, a, a + back, b + back, "brass")
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.62, 1.1), Transform3D(Basis(), Vector3(0, 0.55, 0)), "stone")
	tm.pop()


## Lavender and thyme in things that were never meant for them: a sarcophagus nobody claimed, a hollowed drum,
## and the boots of somebody who said they were done with climbing.
static func _troughs(tm: TownMesh) -> void:
	var r := J.dice(4141)
	# the coffer, at the west side
	tm.push_at(Vector3(-8.0, 0, 35.3), 87.0, Vector3(0, 0, 1.0))
	for z: float in [-0.29, 0.29]:
		Stones.block(tm, Vector3(0, 0.37, z), Vector3(1.9, 0.62, 0.14), "ancient_cut", Vector3(z * 6.0, 0, 0), 8, 0.03)
	for x: float in [-0.9, 0.9]:
		Stones.block(tm, Vector3(x, 0.37, 0), Vector3(0.14, 0.62, 0.62), "ancient_cut", Vector3(0, 0, x * 2.0), 8, 0.03)
	for x: float in [-0.7, 0.7]:
		Stones.block(tm, Vector3(x, 0.04, 0), Vector3(0.3, 0.16, 0.78), "stone_dark_cut", Vector3(0, r.randfn(0, 3), 0), 4, 0.08)
	tm.box(Vector3(0, 0.33, 0), Vector3(1.7, 0.5, 0.5), "ancient_bed", Vector3.ZERO, false)
	for z: float in [-0.37, 0.37]:      # an arcade in low relief, five bays, and a rope moulding along the lip
		for k in 6:
			var x := -0.8 + k * 0.32
			tm.tube([Vector3(x, 0.12, z), Vector3(x, 0.44, z)], [0.03, 0.026], "ancient_smooth", 6)
			if k < 5:
				var pts := []
				for q in 7:
					pts.append(Vector3(x + 0.16 - cos(PI * q / 6.0) * 0.16, 0.44 + sin(PI * q / 6.0) * 0.12, z))
				tm.tube(pts, [0.022, 0.022, 0.022, 0.022, 0.022, 0.022, 0.022], "ancient_smooth", 5)
				tm.blob(Vector3(x + 0.16, 0.33, z), Vector3(0.06, 0.13, 0.03), "ancient_smooth", 8, 5)      # the worn figure in it
				tm.blob(Vector3(x + 0.16, 0.48, z), Vector3(0.038, 0.045, 0.03), "ancient_smooth", 8, 5)
	for k in 9:
		tm.herb("spikes" if k % 3 else "flowers", Vector3(-0.72 + k * 0.18, 0.56, r.randf_range(-0.13, 0.13)), r.randf_range(0.85, 1.15), r.randf() * TAU, Color(0.62, 0.5, 0.86))
	tm.add_shape(TownMesh.box_shape(Vector3(2.0, 0.75, 0.8)), Transform3D(Basis(), Vector3(0, 0.36, 0)), "stone")
	tm.pop()
	# the drum, by the east pier
	tm.push_at(Vector3(6.75, 0, 36.6), 25.0, Vector3(2.0, 0, -1.5))
	_drum(tm, -0.05, 0.62, 0.5, 18, 270)
	tm.cyl(Vector3(0, 0.6, 0), 0.4, 0.035, "ancient_bed", 16)
	for k in 6:
		var a := TAU * k / 6.0
		tm.herb(["flowers", "bush", "spikes"][k % 3], Vector3(cos(a) * 0.23, 0.62, sin(a) * 0.23), r.randf_range(0.8, 1.05), a, tm.Herbs.petal(r))
	tm.add_shape(TownMesh.cyl_shape(0.5, 0.7), Transform3D(Basis(), Vector3(0, 0.3, 0)), "stone")
	tm.pop()
	# boots on the end of the bench
	for q: Array in [[Vector3(-6.55, 0.0, 37.2), -40.0]]:
		tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(q[1])).scaled(Vector3.ONE * 1.12), q[0]))
		TownWares.boots(tm, Vector3.ZERO, 0.0)
		tm.pop()


static func finish(root: Node3D, _h: Callable) -> void:
	for sx: float in [-1.0, 1.0]:
		TownFx.light(root, Vector3(sx * 7.6, 3.5, 37.6), Color(1, 0.64, 0.34), 2.0, 13.0)
	var up := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(16.0 - 90.0)), TABLE + Vector3(0, 1, 0) + Vector3(0, 0.052, 0.0).rotated(Vector3.RIGHT, deg_to_rad(16.0)))
	Carving.cut(root, up.translated_local(Vector3(0, 0.02, 0)), "What you climbed", Vector2(1.15, 0.24), "slab", 24.0)
