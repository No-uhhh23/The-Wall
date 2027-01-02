extends RefCounted
## A home under an upturned ship: her gunwales on a low wall of field stones, her keel for a ridge, a chimney let in where
## a strake had gone, and the door in what was her stern. Whoever lives here owns little, and every bit of it was made to last.
##   HullHome.draw(tm, room, h, at: Vector2, yaw in degrees, seed)      (worker)   the door looks along the home's own -X;
##                                                                          room: a mesh of its own for what is inside, seen from near by only
## how: {"porch": true}: half her boat is the roof over the door, and a stump of a mast stands on her with a rag for the wind.
##   HullHome.finish(root, h, at, yaw, seed)                      (main)     its fire light, lamp, smoke
## Weather (tm.weather()) is switched on and off here: the outside is old, what stands inside is kept with care.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Farm := preload("res://scripts/outpost/reach/places/farm_things.gd")
const Bits := preload("res://scripts/outpost/reach/places/home_bits.gd")

const BACK := -4.1         ## her stern, where the door is
const FRONT := 5.0         ## her stem
const WIDE := 2.35         ## half her beam
const FLOOR := 0.14
const KEEL := 3.55
const DOOR := 0.47         ## half the doorway
const LINTEL := 2.06


static func _full(t: float) -> float:      # t: -1 stern .. 1 stem
	if t < -0.15:
		return lerpf(0.90, 1.0, smoothstep(-1.0, -0.15, t))
	return pow(maxf(1.0 - pow((t + 0.15) / 1.15, 2.0), 0.0), 0.74)


static func _rail(t: float) -> float:      # how high the gunwale lies: her sheer, upside down
	return 1.22 - 0.34 * t * t


static func _ridge(t: float) -> float:
	return KEEL + 0.16 * smoothstep(0.1, -1.0, t) - 0.10 * t * t - 2.45 * pow(clampf((t - 0.34) / 0.66, 0.0, 1.0), 2.3)


## Her skin: a 0 at the gunwale .. 1 at the keel. z comes out positive.
static func _hull(a: float, t: float) -> Vector3:
	var x := lerpf(BACK, FRONT, (t + 1.0) * 0.5)
	var q := a * PI * 0.5
	var y0 := _rail(t)
	return Vector3(x + 0.34 * a * smoothstep(0.55, 1.0, t) * -1.0, y0 + (_ridge(t) - y0) * pow(sin(q), 1.10), WIDE * _full(t) * pow(maxf(cos(q), 0.0), 0.70))


## How high her inside is over this spot.
static func under(x: float, z: float) -> float:
	var t := clampf((x - BACK) / (FRONT - BACK) * 2.0 - 1.0, -1.0, 1.0)
	var c := clampf(absf(z) / maxf(WIDE * _full(t), 0.01), 0.0, 1.0)
	var q := acos(pow(c, 1.0 / 0.70))
	return _rail(t) + (_ridge(t) - _rail(t)) * pow(sin(q), 1.10)


static func draw(tm: TownMesh, room: TownMesh, h: Callable, at: Vector2, yaw: float, seed_value: int, how := {}) -> void:
	var o := Kit.on(h, at.x, at.y)
	room.push_at(o, yaw)
	tm.push_at(o, yaw)
	Farm.weather(tm)
	_walls(tm, seed_value)
	_ship(tm, seed_value)
	_stern(tm, room, seed_value, how.get("porch", false))
	_chimney(tm, seed_value)
	if how.get("porch", false):
		_porch(tm, seed_value)
	_about(tm, seed_value)
	tm.weather(false)
	tm.pop()
	_inside(room, seed_value)
	Bits.handle(room)
	room.pop()


# ---------------------------------------------------------------- outside

static func _walls(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 1)
	for s: float in [-1.0, 1.0]:
		var y := -0.75
		while y < 1.2:
			var high := r.randf_range(0.19, 0.31)
			var t := -0.93 + r.randf_range(0.0, 0.03)
			while t < 0.985:
				var long := r.randf_range(0.26, 0.5) if r.randf() < 0.5 else r.randf_range(0.5, 0.82)
				var p := _hull(0.0, clampf(t, -1.0, 1.0))
				var t2 := t
				while t2 < 1.0 and _hull(0.0, clampf(t2, -1.0, 1.0)).distance_to(p) < long:
					t2 += 0.01
				var b := _hull(0.0, minf(t2, 1.0))
				var mid := (p + b) * 0.5
				var top := _rail((t + t2) * 0.5) - 0.02
				var d := (b - p) * Vector3(1, 0, 1)
				var size := d.length()
				t = t2
				if y > top - 0.07 or size < 0.05:
					continue
				var tall := minf(high, top - y + 0.03)
				var key: String = ["wallstone", "wallstone_dark", "wallstone", "wallstone_dark", "wallstone_pale"][r.randi() % 5]
				if y < 0.24 and r.randf() < 0.75:
					key = "wallstone_low"
				if y + tall > top - 0.16:
					key = "wallstone_top"
				var batter := 0.10 * (1.0 - clampf(y, 0.0, 1.2) / 1.2)
				var out := Vector3(-d.z, 0, d.x).normalized()
				if out.z < 0.0:
					out = -out
				var c := mid + out * (batter - 0.075 + r.randfn(0, 0.025))
				Stones.block(tm, Vector3(c.x, y + tall * 0.5, c.z * s), Vector3(size * 1.02, tall * r.randf_range(0.95, 1.07), r.randf_range(0.27, 0.33)), key,
					Vector3(r.randfn(0, 2.5), -rad_to_deg(atan2(d.z * s, d.x)) + r.randfn(0, 3.0), r.randfn(0, 2.0)), 4, 0.14)
			y += high
		var corner := -0.4      # and at her stern a pier of bigger ones, squared, for the door's wall to end on
		var turn := 0
		while corner < _rail(-1.0) - 0.06:
			var high := minf(r.randf_range(0.24, 0.32), _rail(-1.0) - 0.03 - corner)
			Stones.block(tm, Vector3(BACK + 0.50, corner + high * 0.5, (WIDE * _full(-1.0) - 0.16) * s), Vector3(0.50 if turn % 2 else 0.50, high * 0.99, 0.46 if turn % 2 else 0.54), "wallstone_dark" if turn % 3 else "wallstone", Vector3(r.randfn(0, 1.0), r.randfn(0, 2.0), r.randfn(0, 1.0)), 5, 0.06)
			corner += high
			turn += 1
		J.sheet(tm, 30, 4, Bits.CLAY, Vector3(0, 0, -s), Vector2(9.0, 1.4), func(u: float, v: float) -> Vector3:      # within, the stones lie in clay up to their faces; it closes the top of the wall too
			var t := lerpf(-1.0, 0.97, u)
			var p := _hull(0.0, t)
			var top := _rail(t) - 0.03
			if v > 0.76:
				return Vector3(p.x, top, maxf(p.z - 0.04, 0.0) * s)
			var up := lerpf(-0.1, top, v / 0.75)
			return Vector3(p.x, up, maxf(p.z - lerpf(0.235, 0.295, clampf(up, 0.0, 1.2) / 1.2) + 0.010 * sin(u * 91.0 + v * 9.0), 0.0) * s), true)
		var core := []      # no light through its joints
		for q in 21:
			var p := _hull(0.0, lerpf(-1.0, 1.0, q / 20.0))
			core.append(Vector3(p.x, 0, maxf(p.z - 0.22, 0.0) * s))
		for q in 20:
			for side: float in [-1.0, 1.0]:
				var a: Vector3 = core[q] + Vector3(0, -0.8, side * 0.12)
				var b: Vector3 = core[q + 1] + Vector3(0, -0.8, side * 0.12)
				var n := Vector3(0, 0, side)
				tm.quad(a, b, b + Vector3(0, 0.8 + _rail(q / 10.0 - 0.9), 0), a + Vector3(0, 0.8 + _rail(q / 10.0 - 1.0), 0), "stone_smoked", [], [n, n, n, n])
			if q % 2 == 0:
				var a: Vector3 = core[q]
				var b: Vector3 = core[mini(q + 2, 20)]
				var d := b - a
				tm.add_shape(TownMesh.box_shape(Vector3(0.5, 4.2, d.length() + 0.1)), Transform3D(Basis.looking_at(-d.normalized()), (a + b) * 0.5 + Vector3(0, 1.3, 0)), "stone")


static func _ship(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 2)
	var strakes := 11
	var paint: String = ["paint_red", "paint_ochre", "paint_cream"][seed_value % 3]
	for s: float in [-1.0, 1.0]:
		for q in strakes:
			var a0 := float(q) / strakes
			var a1 := minf((q + 1.16) / strakes, 1.0)
			var mat := "timber_old" if r.randf() < 0.72 else "timber_fresh"
			if q == 0:
				mat = paint      # what is left of her colours, along the rail
			var wave := r.randf() * TAU
			# every strake is two or three planks, butted where a frame was
			var cuts := [0.0, r.randf_range(0.28, 0.46), r.randf_range(0.60, 0.78), 1.0]
			for k in 3:
				var own := mat if r.randf() < 0.8 or q == 0 else ("timber_fresh" if mat == "timber_old" else "timber_old")
				var proud := r.randfn(0, 0.004)
				J.sheet(tm, 12, 3, own, Vector3(0, 0.6, s), Vector2(8.6 * (cuts[k + 1] - cuts[k]), 0.34), func(u: float, v: float) -> Vector3:
					var t := lerpf(-1.0, 1.0, lerpf(cuts[k] + 0.0008, cuts[k + 1] - 0.0008, u))
					var p := _hull(lerpf(a0, a1, v), t)
					var n := Vector3(0, 0.35 + a0, 1.0 - a0 * 0.8).normalized()
					var off := 0.058 * (1.0 - v) + proud + 0.006 * sin(t * 9.0 + wave) + 0.012 * sin(v * PI)
					var w := p + n * off
					return Vector3(w.x, w.y, w.z * s))
			# the edge of each, which throws the line of shadow
			var edge := PackedVector3Array()
			for k in 25:
				var p := _hull(a0, lerpf(-1.0, 0.995, k / 24.0))
				var n := Vector3(0, 0.35 + a0, 1.0 - a0 * 0.8).normalized()
				edge.append(Vector3(p.x, p.y, 0) + Vector3(0, n.y, 0) * 0.024 + Vector3(0, 0, (p.z + n.z * 0.024) * s))
			J.sweep(tm, edge, 0.030, 0.060, "wood_dark" if q > 0 else mat, seed_value + 100 + q + int(s) * 20, {"arris": 0.007})
			for k in 9:      # rust has run from her nails
				var p := _hull(a0 + 0.030, lerpf(-0.96, 0.9, (k + 0.5) / 9.0))
				var n := Vector3(0, 0.35 + a0, 1.0 - a0 * 0.8).normalized()
				var w := p + n * 0.036
				tm.blob(Vector3(w.x, w.y, w.z * s), Vector3(0.011, 0.011, 0.011), "iron_rust", 5, 3)
		var rail := PackedVector3Array()
		for k in 21:
			var p := _hull(0.0, lerpf(-1.0, 1.0, k / 20.0))
			rail.append(Vector3(p.x, p.y - 0.02, p.z * s))
		J.sweep(tm, rail, 0.15, 0.12, "timber_old", seed_value + 150 + int(s), {"arris": 0.016})
	# keel, stem and the iron on them
	var spine := PackedVector3Array()
	for k in 23:
		var t := lerpf(-1.05, 1.0, k / 22.0)
		var p := _hull(1.0, clampf(t, -1.0, 1.0))
		spine.append(Vector3(p.x + minf(t + 1.0, 0.0) * 4.0, p.y + 0.07, 0))
	spine.append(Vector3(FRONT + 0.02, 0.55, 0))
	spine.append(Vector3(FRONT + 0.16, -0.25, 0))
	J.sweep(tm, spine, 0.17, 0.26, "timber_old", seed_value + 160, {"arris": 0.03})
	for k in 5:
		var t := -0.9 + 0.32 * k
		var p := _hull(1.0, t)
		tm.box(Vector3(p.x, p.y + 0.125, 0), Vector3(0.07, 0.19, 0.205), "iron_rust", Vector3(0, 0, r.randfn(0, 2)), false)
	# three places where she was holed: boards, a beaten sheet of tin, tarred sailcloth
	for e: Array in [[0.44, -0.55, 1.0, 0], [0.30, 0.34, -1.0, 1], [0.62, 0.12, 1.0, 2], [0.52, -0.66, -1.0, 2]]:
		var s: float = e[2]
		var half := Vector2(r.randf_range(0.065, 0.10), r.randf_range(0.075, 0.12))
		var turn := r.randfn(0, 0.10)
		var skin := func(u: float, v: float, lift: float) -> Vector3:
			var du := (u - 0.5) * 2.0
			var dv := (v - 0.5) * 2.0
			var p := _hull(clampf(float(e[0]) + dv * half.x + du * turn * half.x, 0.0, 1.0), float(e[1]) + du * half.y)
			var w := p + Vector3(0, 0.55, 0.75) * lift
			return Vector3(w.x, w.y, w.z * s)
		if e[3] == 0:
			for k in 4:
				var a: Vector3 = skin.call(0.0, (k + 0.5) / 4.0, 0.075)
				var b: Vector3 = skin.call(1.0, (k + 0.5) / 4.0 + r.randfn(0, 0.03), 0.075)
				J.beam(tm, a, b, 0.16, 0.026, "timber_fresh" if k % 2 else "timber_old", seed_value + 170 + k, {"arris": 0.006, "up": Vector3(0, 0.6, 0.8 * s)})
		else:
			J.sheet(tm, 8, 7, "iron_rust" if e[3] == 1 else "hessian", Vector3(0, 0.6, 0.8 * s), Vector2(0.9, 0.7), func(u: float, v: float) -> Vector3:
				return skin.call(u + 0.03 * sin(v * 9.0), v + 0.03 * sin(u * 8.0), 0.062 + (0.010 if e[3] == 1 else 0.022) * sin(u * 13.0 + v * 5.0) * sin(v * 11.0)), true)
			for k in 12:
				var u := [(k % 4) / 3.0, 1.0 if k % 2 else 0.0][int(k >= 8)] as float
				var v: float = ((k - 8) / 3.0) if k >= 8 else (0.0 if k < 4 else 1.0)
				tm.blob(skin.call(lerpf(0.06, 0.94, u), lerpf(0.06, 0.94, v), 0.078), Vector3(0.014, 0.014, 0.014), "iron_rust", 5, 3)
	# grass and moss have taken the lee of the keel, and what the wind sowed
	for k in 46:
		var t := r.randf_range(-0.95, 0.72)
		var s := 1.0 if r.randf() < 0.66 else -1.0
		var p := _hull(1.0 - absf(r.randfn(0.0, 0.06)) - 0.03, t)
		tm.herb(["tussock", "meadow", "carpet", "trail", "spikes"][k % 5], Vector3(p.x, p.y + 0.02, p.z * s), r.randf_range(0.28, 0.62), r.randf() * TAU, Color(0.78, 0.74, 0.5))


## The stern: her transom boards, the door in the middle, a pane on either side of it, and her name board over it, worn blank.
static func _stern(tm: TownMesh, room: TownMesh, seed_value: int, porch: bool) -> void:
	var r := J.dice(seed_value + 3)
	var x := BACK + 0.06
	var half := WIDE * _full(-1.0)
	var pane := [0.92, 1.44, 1.18, 1.72]      # z from, to; y from, to
	var n := 21
	for k in n:
		var z := lerpf(-half + 0.08, half - 0.08, k / (n - 1.0))
		var w := (half * 2.0 - 0.16) / (n - 1.0)
		var top := under(BACK + 0.02, absf(z) + w * 0.5) - 0.03
		var mat := "timber_old" if r.randf() < 0.5 else "timber_fresh"
		var az := absf(z)
		var spans := [[-0.15, top]]
		if az < DOOR + w * 0.35:
			spans = [[LINTEL, top]]
		elif az > float(pane[0]) - w * 0.3 and az < float(pane[1]) + w * 0.3:
			spans = [[-0.15, pane[2]], [pane[3], top]]
		for e: Array in spans:
			if float(e[1]) - float(e[0]) < 0.05:
				continue
			for deep: float in [0.0, 0.055]:      # two skins: no light between the boards
				var z2 := z + (w * 0.5 if deep > 0.0 else 0.0)
				if deep > 0.0 and (absf(z2) > half - 0.06 or (float(e[0]) < 0.0 and az < DOOR + w)):
					continue
				J.beam(tm, Vector3(x + deep, e[0], z2), Vector3(x + deep + r.randfn(0, 0.004), minf(e[1], under(BACK + 0.02, absf(z2) + w * 0.5) - 0.03), z2 + r.randfn(0, 0.004)), w * 1.01, 0.045, mat, seed_value + 200 + k + int(deep * 900.0), {"arris": 0.008, "up": Vector3.RIGHT})
	var slip := -half + 0.03
	while slip < half - 0.03:      # tarred felt between the two skins
		var az := absf(slip)
		var top := under(BACK + 0.02, az + 0.025) - 0.03
		var spans := [[-0.1, top]]
		if az < DOOR + 0.04:
			spans = [[LINTEL, top]]
		elif az > float(pane[0]) and az < float(pane[1]):
			spans = [[-0.1, pane[2]], [pane[3], top]]
		for e: Array in spans:
			if float(e[1]) > float(e[0]) + 0.02:
				tm.box(Vector3(x + 0.028, (float(e[0]) + float(e[1])) * 0.5, slip), Vector3(0.006, float(e[1]) - float(e[0]), 0.052), "wood_dark", Vector3.ZERO, false)
		slip += 0.05
	for s: float in [-1.0, 1.0]:      # the fashion piece: one bent timber round her stern, which the strakes end on
		var line := PackedVector3Array()
		for k in 15:
			var p := _hull(k / 14.0, -1.0)
			line.append(Vector3(x - 0.02, p.y - 0.045, maxf(p.z - 0.05, 0.0) * s))
		J.sweep(tm, line, 0.13, 0.15, "timber_old", seed_value + 236 + int(s), {"arris": 0.018, "up": Vector3.RIGHT})
	# door posts and lintel
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(x - 0.03, -0.4, s * (DOOR + 0.08)), Vector3(x - 0.03, LINTEL + 0.06, s * (DOOR + 0.07)), 0.17, 0.20, "timber_old", seed_value + 240 + int(s), {"arris": 0.02, "up": Vector3.RIGHT})
		tm.add_shape(TownMesh.box_shape(Vector3(0.35, 3.4, half - DOOR)), Transform3D(Basis(), Vector3(x, 1.5, s * (half + DOOR) * 0.5)), "timber")
		# the pane: thick glass in a frame of four, one of them mended with horn
		var z0: float = pane[0]
		var z1: float = pane[1]
		var mid := (z0 + z1) * 0.5 * s
		for e: Array in [[pane[2], z0, pane[2], z1], [pane[3], z0, pane[3], z1], [pane[2], z0, pane[3], z0], [pane[2], z1, pane[3], z1]]:
			J.beam(tm, Vector3(x - 0.035, e[0], float(e[1]) * s), Vector3(x - 0.035, e[2], float(e[3]) * s), 0.075, 0.10, "timber_fresh", seed_value + 250 + int(float(e[0]) * 10.0 + float(e[1]) * 7.0), {"arris": 0.010, "up": Vector3.RIGHT})
		var my: float = (float(pane[2]) + float(pane[3])) * 0.5
		J.beam(tm, Vector3(x - 0.02, pane[2], mid), Vector3(x - 0.02, pane[3], mid), 0.032, 0.05, "timber_fresh", seed_value + 255, {"arris": 0.005, "up": Vector3.RIGHT})
		J.beam(tm, Vector3(x - 0.02, my, z0 * s), Vector3(x - 0.02, my, z1 * s), 0.032, 0.05, "timber_fresh", seed_value + 256, {"arris": 0.005, "up": Vector3.RIGHT})
		for k in 4:
			var c := Vector3(x - 0.015, lerpf(pane[2], pane[3], 0.25 + 0.5 * (k / 2)), lerpf(z0, z1, 0.25 + 0.5 * (k % 2)) * s)
			Bits.pane(room, tm, c, Vector3.LEFT, Vector2(0.25, 0.27), k == seed_value % 4)
		for e: Array in [[z1 + 0.115, 0.16], [z0 - 0.085, 0.10]]:      # boards beside it, in and out: no light past the frame
			for off: float in [-0.012, 0.105]:
				J.beam(tm, Vector3(x + off, float(pane[2]) - 0.07, float(e[0]) * s), Vector3(x + off, float(pane[3]) + 0.07, float(e[0]) * s), e[1], 0.03, "timber_old", seed_value + 263 + int(float(e[0]) * 9.0), {"arris": 0.006, "up": Vector3.RIGHT})
		J.beam(tm, Vector3(x - 0.10, float(pane[2]) - 0.05, z0 * s - 0.08 * s), Vector3(x - 0.10, float(pane[2]) - 0.05, z1 * s + 0.08 * s), 0.17, 0.04, "timber_old", seed_value + 258, {"arris": 0.008, "up": Vector3.UP})
		for k in 3:      # something growing on the sill
			tm.pot(["planter", "jug", "bowl"][k], Vector3(x - 0.11, float(pane[2]) - 0.03, lerpf(z0, z1, 0.14 + 0.36 * k) * s), seed_value + 260 + k + int(s) * 3, 0.36)
	J.beam(tm, Vector3(x - 0.05, LINTEL + 0.10, -DOOR - 0.34), Vector3(x - 0.05, LINTEL + 0.10, DOOR + 0.34), 0.20, 0.22, "timber_old", seed_value + 245, {"arris": 0.025, "up": Vector3.RIGHT})
	if not porch:
		# her name board, cut letters gone under the knife of the weather
		J.beam(tm, Vector3(x - 0.07, LINTEL + 0.48, -0.86), Vector3(x - 0.07, LINTEL + 0.52, 0.86), 0.25, 0.045, "paint_ochre", seed_value + 246, {"arris": 0.012, "up": Vector3.RIGHT})
		for s: float in [-1.0, 1.0]:      # scrolled ends
			for k in 3:
				W._hoop(tm, Vector3(x - 0.10, LINTEL + 0.50, s * (0.72 - k * 0.07)), 0.055 - k * 0.012, 0.012, "timber_old", 12)
	# the door itself stands open against the boards: planks, two bars, straps, a worn rope for a handle
	tm.push_at(Vector3(x - 0.10, FLOOR, DOOR + 0.02), -16.0 + r.randfn(0, 3.0))
	for k in 5:
		var z := 0.10 + k * 0.19
		J.beam(tm, Vector3(-0.02, 0.0, z), Vector3(-0.02, LINTEL - FLOOR - 0.06 + r.randfn(0, 0.008), z), 0.183, 0.04, ("weathered_green" if seed_value % 2 else "weathered_red") if k != 3 else "timber_fresh", seed_value + 280 + k, {"arris": 0.008, "up": Vector3.RIGHT})
	for y: float in [0.34, 1.52]:
		J.beam(tm, Vector3(-0.055, y, 0.03), Vector3(-0.055, y, 0.94), 0.12, 0.032, "timber_old", seed_value + 286 + int(y), {"arris": 0.008, "up": Vector3.RIGHT})
		tm.box(Vector3(0.008, y, 0.36), Vector3(0.012, 0.055, 0.70), "iron_rust", Vector3.ZERO, false)
	var pull := Kit.rope(tm, Vector3(0.02, 1.16, 0.80), Vector3(0.02, 0.88, 0.80), 0.0, 0.015, "rope", 2)
	tm.blob(pull[0], Vector3(0.03, 0.03, 0.03), "rope", 7, 5)
	tm.blob(pull[-1], Vector3(0.03, 0.03, 0.03), "rope", 7, 5)
	tm.add_shape(TownMesh.box_shape(Vector3(0.10, 1.9, 0.95)), Transform3D(Basis(), Vector3(0, 0.95, 0.48)), "timber")
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(1.3, 0.16, 1.1)), Transform3D(Basis(Vector3.BACK, atan2(FLOOR, 1.0)), Vector3(BACK - 0.44, FLOOR * 0.5 - 0.075, 0)), "stone")      # one walks up it without a stumble
	for k in 3:      # the step: one broad stone, and two more where feet go
		Stones.block(tm, Vector3(BACK - [0.34, 0.95, 1.62][k], [-0.02, -0.085, -0.115][k], [0.0, 0.14, -0.10][k]), Vector3([0.62, 0.56, 0.5][k], 0.22, [1.25, 0.8, 0.62][k]), "hearth_dark_cut", Vector3(r.randfn(0, 1.5), r.randfn(0, 8), 0), 5, 0.12)


## Half of her boat, keel up, on two oars before the door; on her own keel the stump of a mast and a rag that tells the wind.
static func _porch(tm: TownMesh, seed_value: int) -> void:
	var out := 1.75
	var y0 := LINTEL + 0.24
	var boat := func(a: float, t: float) -> Vector3:      # a 0 gunwale .. 1 keel, t 0 at the wall .. 1 her stem
		var full := pow(maxf(1.0 - pow(t, 2.3), 0.0), 0.62)
		var q := a * PI * 0.5
		return Vector3(BACK + 0.10 - t * out - 0.10 * t * (1.0 - a), y0 + 0.10 * t * t + (0.60 - 0.22 * pow(t, 3.0)) * pow(sin(q), 1.05) * lerpf(1.0, 0.72, t * t), 0.96 * full * pow(maxf(cos(q), 0.0), 0.72))
	for s: float in [-1.0, 1.0]:
		for q in 6:
			var mat: String = ["paint_ochre", "timber_old", "timber_fresh", "timber_old", "timber_old", "timber_fresh"][q]
			J.sheet(tm, 12, 2, mat, Vector3(0, 0.6, s), Vector2(1.9, 0.2), func(u: float, v: float) -> Vector3:
				var p: Vector3 = boat.call(minf((q + v * 1.15) / 6.0, 1.0), u)
				return Vector3(p.x, p.y + 0.024 * (1.0 - v), (p.z + 0.020 * (1.0 - v)) * s), true)
		var rail := PackedVector3Array()
		for k in 13:
			var p: Vector3 = boat.call(0.0, k / 12.0)
			rail.append(Vector3(p.x, p.y - 0.01, p.z * s))
		J.sweep(tm, rail, 0.07, 0.06, "timber_old", seed_value + 360 + int(s), {"arris": 0.010})
		Farm.oar(tm, Vector3(BACK - 1.22, 0.0, s * 0.98), Vector3(BACK - 1.10, y0 + 0.08, s * 0.68), seed_value + 364 + int(s), Vector3.BACK, "paint_red" if s > 0.0 else "")
		W._bound(tm, Vector3(BACK - 1.10, y0 + 0.01, s * 0.69), 0.05, 4, "rope", 0.011)
	for t: float in [0.12, 0.42, 0.70]:
		var rib := PackedVector3Array()
		for k in 15:
			var a := k / 7.0 - 1.0
			var p: Vector3 = boat.call(1.0 - absf(a), t)
			rib.append(Vector3(p.x, p.y - 0.028, signf(a) * maxf(p.z - 0.02, 0.0)))
		J.sweep(tm, rib, 0.045, 0.034, "timber_old", seed_value + 368 + int(t * 10.0), {"arris": 0.008, "up": Vector3.RIGHT})
	var spine := PackedVector3Array()
	for k in 9:
		spine.append((boat.call(1.0, k / 8.0) as Vector3) + Vector3(0, 0.035, 0))
	spine.append(Vector3(BACK + 0.06 - out - 0.13, y0 - 0.06, 0))
	J.sweep(tm, spine, 0.07, 0.10, "timber_old", seed_value + 372, {"arris": 0.014})
	tm.add_shape(TownMesh.box_shape(Vector3(1.6, 0.5, 1.7)), Transform3D(Basis(), Vector3(BACK - 0.75, y0 + 0.40, 0)), "timber")
	F.lantern(tm, Vector3(BACK - 1.05, y0 - 0.06, 0), "lantern", 0.62)
	Kit.rope(tm, Vector3(BACK - 1.05, y0 + 0.42, 0), Vector3(BACK - 1.05, y0 + 0.20, 0), 0.0, 0.008, "rope", 2)
	# the mast
	var foot := Vector3(1.9, _ridge((1.9 - BACK) / (FRONT - BACK) * 2.0 - 1.0) - 0.2, 0)
	var top := foot + Vector3(-0.10, 2.9, 0.05)
	Kit.limb(tm, [foot, foot + Vector3(0, 1.5, 0), top], 0.085, 0.045, "timber_old", seed_value + 380, 10, 0.06, 0.1)
	for k in 4:
		tm.box(foot + Vector3(0, 0.30 + 0.10 * (k % 2), 0).rotated(Vector3.UP, 0) + Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5)) * 0.11, Vector3(0.10, 0.24, 0.07), "timber_old", Vector3(0, -k * 90.0, 8), false)
	for e: Array in [[-1.9, 1.0], [-1.9, -1.0], [4.0, 1.0], [4.0, -1.0]]:
		var p := _hull(0.25, (float(e[0]) - BACK) / (FRONT - BACK) * 2.0 - 1.0)
		Kit.rope(tm, top - Vector3(0, 0.25, 0), Vector3(p.x, p.y + 0.05, (p.z + 0.03) * float(e[1])), 0.06, 0.012, "rope", 8)
	W._bound(tm, top - Vector3(0, 0.25, 0), 0.055, 5, "rope", 0.012)
	J.cloth(tm, 14, 5, "cloth_rust", 1, Vector2(1.15, 0.36), func(u: float, v: float) -> Vector3:
		return top + Vector3(-0.03, -0.08, 0) + Vector3(-0.35 * u, 0, 1.06 * u) + Vector3(0.10 * sin(u * 8.0), -0.22 * u * u + 0.04 * sin(u * 6.0 + 1.0) - v * 0.34 * (1.0 - 0.55 * u), 0), "rtb", 3.0)


static func _chimney(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 4)
	var c := Vector2(HEARTH.x, HEARTH.y + 0.20)
	var y := under(c.x, absf(c.y) + 0.44) - 0.16
	while y < 4.35:
		var high := r.randf_range(0.17, 0.26)
		var s := lerpf(1.08, 0.86, smoothstep(2.4, 4.3, y))
		var shy := 0.15 if y < under(c.x, 1.42) + 0.16 else 0.0      # behind the breast of the hearth, which is seen from within
		if shy > 0.0:
			s *= 0.80
		tm.box(Vector3(c.x, y + high * 0.5, c.y - shy * 0.5), Vector3(1.02 * s, high + 0.02, 0.70 * s - shy), "stone_smoked", Vector3.ZERO, false)      # bedded in clay and soot
		for e: Array in [[-0.27, 0.19, 0.52], [0.27, 0.19, 0.52], [-0.27, -0.19, 0.5], [0.27, -0.19, 0.5]]:
			var shift := (0.10 if int(y * 7.0) % 2 else -0.10)
			Stones.block(tm, Vector3(c.x + (float(e[0]) + shift * 0.4) * s, y + high * 0.5, c.y + float(e[1]) * s - (shy if float(e[1]) > 0.0 else 0.0)), Vector3((float(e[2]) + shift * signf(e[0])) * s * 1.03, high * 1.04, 0.39 * s), ["ancient_cut", "ancient_cut", "stone_dark_cut"][r.randi() % 3] if y > under(c.x, 1.42) + 0.45 else ["fieldstone", "fieldstone_dark", "fieldstone_sooty"][r.randi() % 3], Vector3(r.randfn(0, 2), r.randfn(0, 3), r.randfn(0, 2)), 4, 0.13)
		y += high
	for e: Vector2 in [Vector2(-0.30, 0), Vector2(0.30, 0)]:      # two stones and a slab keep the rain out
		Stones.block(tm, Vector3(c.x + e.x, y + 0.10, c.y), Vector3(0.2, 0.24, 0.5), "stone_cut", Vector3(0, r.randfn(0, 6), 0), 4, 0.12)
	Stones.block(tm, Vector3(c.x, y + 0.26, c.y), Vector3(1.0, 0.09, 0.74), "stone_dark_cut", Vector3(1.5, 5, 2.0), 4, 0.10)
	# tarred cloth tucked round its foot
	for side: float in [-1.0, 1.0]:
		J.sheet(tm, 10, 4, "hessian", Vector3(0, 1, -0.3), Vector2(1.3, 0.3), func(u: float, v: float) -> Vector3:
			var z := c.y + side * (0.42 + v * 0.14)
			var x := c.x + (u - 0.5) * 1.35
			return Vector3(x, under(x, z) + 0.14 - v * 0.05 + 0.02 * sin(u * 17.0), z), true)


## Sods laid over her from the keel down, as far as somebody could reach: she is warm under them, and by now a hill with a door.
static func _sods(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var ph := r.randf() * TAU
	var hem := func(t: float) -> float: return 0.24 + 0.05 * sin(t * 7.0 + ph) + 0.03 * sin(t * 17.0 - ph) + 0.50 * smoothstep(-0.05, 0.34, t)
	for s: float in [-1.0, 1.0]:
		var at := func(t: float, v: float) -> Vector3:      # v 0 at the hem, 1 on the keel
			var a := lerpf(hem.call(t * s), 1.0, v)
			var p := _hull(a, t)
			var n := Vector3(0, 0.35 + a, 1.0 - a * 0.9).normalized()
			var thick := 0.10 * smoothstep(0.0, 0.10, v) * (1.0 - 0.3 * v) + 0.045 * smoothstep(0.0, 0.05, v) + 0.012 + 0.016 * sin(t * 23.0 + v * 9.0 + ph) * smoothstep(0.0, 0.2, v) + 0.07 * v
			thick *= smoothstep(0.34, 0.27, t) * smoothstep(-0.985, -0.93, t)
			return Vector3(p.x, p.y + n.y * thick, (p.z + n.z * thick) * s)
		J.sheet(tm, 44, 14, "mound_turf", Vector3(0, 0.6, s), Vector2(5.6, 2.0), func(u: float, v: float) -> Vector3: return at.call(lerpf(-0.985, 0.34, u), v), true)
		for q in 90:
			var t := r.randf_range(-0.95, 0.27)
			var v := 0.02 if q < 26 else r.randf()
			tm.herb(["tussock", "meadow", "tussock", "daisy", "tussock"][r.randi() % 5], (at.call(t, v) as Vector3) - Vector3(0, 0.02, 0), r.randf_range(0.28, 0.62), r.randf() * TAU, Color(0.84, 0.82, 0.60))
		var pole := []      # poles pinned along the hem, or the first rain would have them down
		for q in 9:
			var t := lerpf(-0.95, 0.14, q / 8.0)
			pole.append((at.call(t, 0.13) as Vector3) + Vector3(0, 0.03, 0.035 * s))
		Kit.limb(tm, pole, 0.045, 0.032, "timber_old", seed_value + 390 + int(s), 8, 0.06, 0.1)


## Round about: her anchors hold her down, wood is stacked out of the rain, and things wait to be mended.
static func _about(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 5)
	for e: Array in [[-2.2, 1.0, 1], [1.7, 1.0, 2], [-1.6, -1.0, 3], [2.2, -1.0, 4]]:
		var x: float = e[0]
		var s: float = e[1]
		var t := (x - BACK) / (FRONT - BACK) * 2.0 - 1.0
		var foot := Vector3(x + r.randfn(0, 0.2), 0.04, s * (WIDE * _full(t) + 1.35))
		var ring := Farm.anchor(tm, foot, -90.0 * s, 0.8, seed_value + 300 + int(e[2])) if int(e[2]) == 1 + seed_value % 2 * 2 else Farm.stake(tm, foot, -90.0 * s, seed_value + 300 + int(e[2]))
		var line := [ring]      # up over her side to the keel
		for k in 9:
			var p := _hull(k / 8.0, t)
			line.append(Vector3(p.x, p.y + 0.055 + 0.03 * k / 8.0, (p.z + 0.055 * (1.0 - k / 8.0)) * s))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.019), "rope", 6)
	# split wood under the curve of her bow
	for row in 5:
		for k in 9 - row % 2:
			var z := WIDE * _full(0.25) + 0.28
			var q := Vector3(0.35 + k * 0.155 + 0.07 * (row % 2) + r.randfn(0, 0.012), 0.08 + row * 0.128, z + r.randfn(0, 0.02))
			var flip := 1.0 if r.randf() < 0.5 else -1.0
			Kit.trunk(tm, q - Vector3(0, 0, 0.24 * flip), q + Vector3(0, 0, 0.24 * flip), r.randf_range(0.066, 0.076), r.randf_range(0.060, 0.070), "bark_felled" if r.randf() < 0.75 else "timber_old", seed_value + 320 + row * 10 + k)
	if seed_value % 2:
		_lean_to(tm, seed_value, r)
		_sods(tm, seed_value, r)
	else:
		_sailcloth(tm, seed_value, r)
	F.barrel(tm, Vector3(BACK + 0.55, 0.0, -WIDE - 0.42))      # rain off the hull
	W.bucket(tm, Vector3(BACK - 0.35, 0.0, -1.25), false)
	W.broom(tm, Vector3(BACK - 0.16, 0.0, -0.84), 90.0, 9.0)
	F.bench(tm, Vector3(BACK - 0.42, 0.0, -1.95), 90.0, 1.2)
	W.rope_coil(tm, Vector3(-0.9, 0.05, WIDE + 0.42), 0.27, 5)
	for s: float in [-1.0, 1.0]:      # two oars lean on her quarter
		if s > 0.0:
			Farm.oar(tm, Vector3(BACK + 0.3, 0.02, WIDE + 0.55), Vector3(BACK + 0.9, 2.45, WIDE - 0.20), seed_value + 340, Vector3.RIGHT, "paint_red")
			Farm.oar(tm, Vector3(BACK + 0.62, 0.02, WIDE + 0.62), Vector3(BACK + 0.66, 2.30, WIDE - 0.10), seed_value + 341, Vector3.RIGHT)
	for k in 46:      # grass stands along the foot of the wall
		var t := r.randf_range(-0.98, 0.98)
		var s := 1.0 if r.randf() < 0.5 else -1.0
		var p := _hull(0.0, t)
		tm.herb(["tussock", "meadow", "nettle", "dock", "spikes", "daisy"][r.randi() % 6], Vector3(p.x, -0.04, (p.z + 0.16 + absf(r.randfn(0, 0.14))) * s), r.randf_range(0.5, 1.0), r.randf() * TAU, Color(0.84, 0.82, 0.62))


## Where her planks let the rain in she wears a sail, held down with ropes and stones, and patched itself.
static func _sailcloth(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var ropes := [-1.72, -0.86, 0.05, 0.94]
	var on := func(x: float, v: float, off: float) -> Vector3:      # v: 0 on her far side .. 1 near the gunwale on this one
		var t := (x - BACK) / (FRONT - BACK) * 2.0 - 1.0
		var a := 0.62 + v * 1.24      # past the keel and down again
		var p := _hull(a if a < 1.0 else 2.0 - a, t)
		if a < 1.0:
			p.z = -p.z
		return p + Vector3(0, p.y - 1.1, p.z).normalized() * off
	var belly := func(x: float, v: float) -> float:      # drawn tight under every rope, slack between them
		var near := 9.0
		for q: float in ropes:
			near = minf(near, absf(x - q))
		return 0.085 + 0.085 * smoothstep(0.02, 0.40, near) * (0.6 + 0.4 * sin(v * 9.0 + x * 2.0)) + 0.012 * sin(x * 23.0 + v * 5.0)
	J.sheet(tm, 60, 34, "old_sail", Vector3(0, 1, 0.6), Vector2(3.6, 4.6), func(u: float, v: float) -> Vector3:
		var x := lerpf(-2.15, 1.42, u) + 0.05 * sin(v * 8.0) + 0.10 * (v - 0.5) + smoothstep(0.75, 1.0, u) * (0.13 * sin(v * 11.0 + 1.0) + 0.06 * sin(v * 31.0))
		var w := v * (0.965 + 0.035 * sin(u * 13.0) + 0.018 * sin(u * 41.0))
		return on.call(x, w, belly.call(x, w) - 0.03 * smoothstep(0.06, 0.0, minf(u, 1.0 - u))), true)
	for e: Array in [[-1.32, 0.60, 0.62, 0.17, "cloth_rust"], [0.42, 0.79, 0.50, 0.13, "cloth_slate"], [-0.30, 0.48, 0.40, 0.10, "cloth_cream"], [-1.95, 0.84, 0.30, 0.12, "cloth_brown"]]:      # patches, sewn on
		J.sheet(tm, 12, 10, e[4], Vector3(0, 1, 0.6), Vector2(e[2], 0.6), func(u: float, v: float) -> Vector3:
			var x := float(e[0]) + (u - 0.5) * float(e[2]) + 0.03 * sin(v * 5.0)
			var w := float(e[1]) + (v - 0.5) * float(e[3]) + 0.006 * sin(u * 7.0)
			return on.call(x, w, belly.call(x, w) + 0.012), true)
		for k in 44:      # each with its own clumsy stitches
			var side := k / 11
			var q := (k % 11 + 0.5 + r.randfn(0, 0.12)) / 11.0
			var on_edge := func(out: float) -> Vector3:
				var u: float = [q, 1.0 - out, q, out][side]
				var v: float = [out, q, 1.0 - out, q][side]
				var x := float(e[0]) + (u - 0.5) * float(e[2]) + 0.03 * sin(v * 5.0)
				var w := float(e[1]) + (v - 0.5) * float(e[3]) + 0.006 * sin(u * 7.0)
				return on.call(x, w, belly.call(x, w) + 0.017)
			tm.tube([on_edge.call(-0.04 + r.randfn(0, 0.01)), on_edge.call(0.06 + r.randfn(0, 0.015))], [0.0045, 0.0035], "rope", 3)
	for q in ropes.size():      # over her from side to side, and a stone at the end of each
		var x: float = ropes[q]
		var line := []
		for k in 25:
			var x1 := x + 0.02 * sin(k * 0.7)
			line.append(on.call(x1, k / 24.0, maxf(belly.call(x1 - 0.03, k / 24.0), belly.call(x1 + 0.03, k / 24.0)) + 0.014))
		var end: Vector3 = line[-1]
		line.append(end + Vector3(0.01, -0.22, 0.10))
		line.append(end + Vector3(0.0, -0.46 - 0.08 * (q % 2), 0.11))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.013), "rope", 6)
		var s: Vector3 = line[-1]
		Stones.block(tm, s - Vector3(0, 0.11, 0), Vector3(0.24, 0.20, 0.19), "boulder", Vector3(r.randfn(0, 12), r.randf() * 90.0, r.randfn(0, 12)), 4, 0.2)
		tm.tube([s + Vector3(0.13, -0.12, 0), s + Vector3(0.05, -0.005, 0.02), s, s + Vector3(-0.06, -0.01, 0.0), s + Vector3(-0.13, -0.12, 0), s + Vector3(0, -0.225, 0), s + Vector3(0.13, -0.12, 0)], [0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010], "rope", 5)


## Boards off some other ship lean on her side and keep the rain off the split wood; what is used every day hangs under them.
static func _lean_to(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var x0 := -0.25
	var x1 := 2.35
	var out := WIDE + 1.42
	for x: float in [x0 + 0.12, x1 - 0.15]:
		Kit.limb(tm, [Vector3(x, -0.4, out - 0.14), Vector3(x + r.randfn(0, 0.04), 0.7, out - 0.12), Vector3(x + r.randfn(0, 0.03), 1.44, out - 0.14)], 0.062, 0.050, "timber_old", seed_value + 360 + int(x * 3.0), 10, 0.14, 0.3)
		tm.add_shape(TownMesh.cyl_shape(0.07, 1.4), Transform3D(Basis(), Vector3(x, 0.7, out - 0.13)), "timber")
	Kit.limb(tm, [Vector3(x0 - 0.16, 1.47, out - 0.14), Vector3((x0 + x1) * 0.5, 1.43, out - 0.13), Vector3(x1 + 0.18, 1.49, out - 0.14)], 0.055, 0.050, "timber_old", seed_value + 366, 10, 0.10, 0.2)
	var x := x0
	var k := 0
	while x < x1:
		var wide := r.randf_range(0.17, 0.27)
		var t := (x + wide * 0.5 - BACK) / (FRONT - BACK) * 2.0 - 1.0
		var a := 0.0
		while a < 0.9 and _hull(a, t).y < 2.16:
			a += 0.01
		var top := _hull(a, t)
		if k != 6:      # one has blown off
			J.beam(tm, Vector3(x + wide * 0.5, top.y + 0.05, top.z + 0.03), Vector3(x + wide * 0.5 + r.randfn(0, 0.03), 1.50, out + r.randf_range(-0.02, 0.16)), wide - 0.012, 0.026, ["timber_old", "paint_red", "timber_old", "wood_dark"][(k * 3 + k / 4) % 4], seed_value + 370 + k, {"arris": 0.006, "up": Vector3(0, 1, 0.4)})
		x += wide
		k += 1
	Kit.limb(tm, [Vector3(x0 - 0.1, 1.80, out - 0.80), Vector3(1.0, 1.77, out - 0.79), Vector3(x1 + 0.1, 1.81, out - 0.80)], 0.035, 0.030, "timber_old", seed_value + 390, 8, 0.08, 0.2)      # a pole laid over them against the wind
	for e: Array in [[0.35, 0.30], [1.05, 0.22], [1.70, 0.34]]:      # coils and a basket on the front beam
		var c := Vector3(e[0], 1.40 - float(e[1]) * 0.5, out - 0.05)
		for q in 3:
			var ring := []
			for i in 15:
				var b := TAU * i / 14.0
				ring.append(c + Vector3(cos(b) * float(e[1]) * 0.36 + 0.01 * q, sin(b) * float(e[1]) * 0.52, 0.016 * q + 0.01 * sin(b * 2.0)))
			tm.tube(ring, ring.map(func(_p: Vector3) -> float: return 0.011), "rope", 5)


# ---------------------------------------------------------------- inside

const HEARTH := Vector2(0.35, -1.98)      ## the wall the fire stands against


static func _inside(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value + 6)
	# her own deck, turned the right way up again
	var n := 25
	for k in n:
		var z := lerpf(-1.98, 1.98, k / (n - 1.0))
		var t := 1.0
		while t > -0.9 and WIDE * _full(t) - 0.42 < absf(z):
			t -= 0.02
		var x1 := lerpf(BACK, FRONT, (t + 1.0) * 0.5)
		var x0 := BACK + 0.02
		var cut := lerpf(x0, x1, r.randf_range(0.3, 0.7))
		for e: Vector2 in [Vector2(x0, cut - 0.004), Vector2(cut + 0.004, x1)]:
			if e.y - e.x > 0.1:
				J.beam(tm, Vector3(e.x, FLOOR - 0.025 + r.randfn(0, 0.002), z), Vector3(e.y, FLOOR - 0.025 + r.randfn(0, 0.002), z), 0.160, 0.05, ["timber_old", "wood", "timber_old", "wood_dark", "timber_old"][r.randi() % 5], seed_value + 400 + k, {"arris": 0.006, "up": Vector3.UP})
	J.sheet(tm, 24, 2, "ancient_dark", Vector3.UP, Vector2(8.0, 3.8), func(u: float, v: float) -> Vector3:      # under it only the dark: daylight on the grass outside came up through its joints in dotted lines
		var t := lerpf(-0.97, 0.97, u)
		return Vector3(lerpf(BACK + 0.10, FRONT, (t + 1.0) * 0.5), FLOOR - 0.065, (v * 2.0 - 1.0) * maxf(WIDE * _full(t) - 0.24, 0.0)))
	tm.add_shape(TownMesh.box_shape(Vector3(FRONT - BACK - 0.5, 0.3, 3.9)), Transform3D(Basis(), Vector3((FRONT + BACK) * 0.5 - 0.2, FLOOR - 0.15, 0)), "wood")
	# the wall as it is seen from within: stones chosen for their faces, fitted close, a finger of clay between them
	for s: float in [-1.0, 1.0]:
		var y := FLOOR - 0.02
		while y < 1.14:
			var high := r.randf_range(0.15, 0.23)
			var t := -0.95 + r.randf_range(0.0, 0.03)
			while t < 0.90:
				var long := r.randf_range(0.20, 0.34) if r.randf() < 0.6 else r.randf_range(0.34, 0.52)
				var a := _hull(0.0, t)
				var t2 := t
				while t2 < 0.95 and _hull(0.0, t2).distance_to(a) < long:
					t2 += 0.004
				var b := _hull(0.0, t2)
				var top := _rail((t + t2) * 0.5) - 0.035
				var tall := minf(high, top - y)
				t = t2
				if tall < 0.05:
					continue
				if top - y - tall < 0.07:
					tall = top - y
				var d := (b - a) * Vector3(1, 0, 1)
				var out := Vector3(-d.z, 0, d.x).normalized()
				if out.z < 0.0:
					out = -out
				var c := (a + b) * 0.5 - out * (0.285 + 0.06 * y + r.randfn(0, 0.008))
				Stones.block(tm, Vector3(c.x, y + tall * 0.5, c.z * s), Vector3(d.length() - 0.014, tall - 0.012, 0.20), ["fieldstone", "fieldstone_dark", "fieldstone", "fieldstone_pale", "fieldstone_dark"][r.randi() % 5],
					Vector3(r.randfn(0, 0.8), -rad_to_deg(atan2(d.z * s, d.x)) + r.randfn(0, 1.0), r.randfn(0, 0.7)), 4, 0.07)
			y += high
	# a board along the top of the wall, from rib to rib: it closes the joint between stone and ship, and everybody puts things down on it
	for s: float in [-1.0, 1.0]:
		for k in 11:
			var t0 := -0.985 if k == 0 else -0.90 + (k - 1) * 0.165 + 0.012
			var t1 := minf(-0.90 + k * 0.165 - 0.012, 0.76)
			var a := _hull(0.0, t0)
			var b := _hull(0.0, t1)
			var d := ((b - a) * Vector3(1, 0, 1)).normalized()
			var in_ := Vector3(d.z, 0, -d.x)
			if in_.z > 0.0:
				in_ = -in_
			a += in_ * 0.262 + Vector3(0, 0.052 + r.randfn(0, 0.003), 0)
			b += in_ * 0.262 + Vector3(0, 0.052 + r.randfn(0, 0.003), 0)
			J.beam(tm, Vector3(a.x, a.y, a.z * s), Vector3(b.x, b.y, b.z * s), 0.50 + r.randfn(0, 0.010), 0.034, ["timber_old", "wood_dark", "timber_old", "wood"][r.randi() % 4], seed_value + 1400 + k + int(s) * 20, {"arris": 0.009, "up": Vector3.UP})
	# her planking, seen from the bed
	for s: float in [-1.0, 1.0]:
		for q in 11:
			var mat: String = ["cabin_wood", "cabin_wood", "cabin_wood_dark", "cabin_wood"][r.randi() % 4]
			var cuts := [0.0, 0.25 + 0.09 * (q % 3) + r.randfn(0, 0.02), 0.62 + 0.07 * ((q + 1) % 3) + r.randfn(0, 0.02), 1.0]      # no plank was ever as long as she is
			var lies := 0.045 + r.randf() * 0.010
			for k in 3:
				var deep := lies + r.randf() * 0.003
				var own := mat if r.randf() < 0.75 else ["cabin_wood_dark", "cabin_wood", "cabin_wood"][r.randi() % 3] as String
				J.sheet(tm, 9, 2, own, Vector3(0, -0.5, -s), Vector2(8.8 * (cuts[k + 1] - cuts[k]), 0.3), func(u: float, v: float) -> Vector3:
					var p := _hull(clampf((q + v * 1.06) / 11.0, 0.0, 1.0), lerpf(-1.0, 1.0, lerpf(cuts[k] + 0.0001, cuts[k + 1] - 0.0001, u)))
					return Vector3(p.x, p.y - deep - 0.014 * v, maxf(p.z - deep - 0.014 * v, 0.0) * s), false, Vector2(TownMesh.SOLID_WOOD + 64.0 * r.randi_range(1, 50), r.randf() * 20.0))
		J.sheet(tm, 30, 9, "ancient_dark", Vector3(0, -0.5, -s), Vector2(8.8, 3.0), func(u: float, v: float) -> Vector3:      # tar between her two skins: no daylight at the seams
			var p := _hull(clampf(v * 1.02 - 0.01, 0.0, 1.0), lerpf(-1.0, 1.0, u))
			return Vector3(p.x, p.y - 0.022, maxf(p.z - 0.022, 0.0) * s), true)
	# her ribs, and the keelson over one's head
	for k in 11:
		var t := -0.90 + k * 0.165
		for s: float in [-1.0, 1.0]:
			var line := PackedVector3Array()
			for q in 19:
				var p := _hull(q / 18.0, t)
				line.append(Vector3(p.x, p.y - 0.10 - 0.02 * q / 18.0, maxf(p.z - 0.11, 0.0) * s))
			J.sweep(tm, line, 0.095, 0.085, "timber_old", seed_value + 440 + k * 2 + int(s > 0.0), {"arris": 0.014, "up": Vector3.RIGHT})
	J.beam(tm, Vector3(BACK + 0.05, KEEL - 0.30, 0), Vector3(2.6, KEEL - 0.27, 0), 0.19, 0.17, "timber_old", seed_value + 470, {"arris": 0.022})
	for s: float in [-1.0, 1.0]:      # a clamp along either side, from rib to rib: everything hangs from it
		var line := PackedVector3Array()
		for k in 13:
			var p := _hull(0.36, lerpf(-0.95, 0.62, k / 12.0))
			line.append(Vector3(p.x, p.y - 0.14, (p.z - 0.20) * s))
		J.sweep(tm, line, 0.07, 0.13, "timber_old", seed_value + 475 + int(s), {"arris": 0.012, "up": Vector3.UP})
	Bits.hearth(tm, Vector3(HEARTH.x, FLOOR, HEARTH.y + 0.02), func(y: float) -> float:      # its stones run back to her planking
		var z := 2.2
		while z > 1.5 and under(HEARTH.x, z) < y + FLOOR + 0.26:
			z -= 0.03
		return -(z - 0.10) - HEARTH.y if y + FLOOR > 0.95 else -0.14, under(HEARTH.x, 1.42) - FLOOR - 0.02, seed_value + 480)
	_bed(tm, seed_value, r)
	_table(tm, seed_value, r)
	_store(tm, seed_value, r)
	_hanging(tm, seed_value, r)
	# a rag rug, wound in a round out of everything that was past mending
	var c := Vector3(-0.15, FLOOR + 0.012, 0.0)
	var ring := 0.05
	var k := 0
	while ring < 0.78:
		var line := []
		var many := maxi(int(ring * 62.0), 22)
		for q in many + 1:
			var a := TAU * q / many
			line.append(c + Vector3(cos(a) * ring * 1.22, 0.004 * sin(a * 5.0 + k), sin(a) * ring * 0.94))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.0235), RAGS[(k * 7 + k / 3 + seed_value) % RAGS.size()], 6)
		ring += 0.043
		k += 1


const RAGS := ["cloth_oat", "cloth_deep_slate", "cloth_rust", "cloth_cream", "cloth_deep_wine", "cloth_moss", "cloth_brown", "cloth_deep_moss", "cloth_oat", "cloth_slate"]


## The bed fills her bow: boards, a straw mattress, a quilt of every dress the family ever wore, a shelf at its head.
static func _bed(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var x0 := 2.05
	var side := func(x: float) -> float: return WIDE * _full((x - BACK) / (FRONT - BACK) * 2.0 - 1.0) - 0.45
	J.beam(tm, Vector3(x0, FLOOR + 0.36, -float(side.call(x0))), Vector3(x0, FLOOR + 0.36, side.call(x0)), 0.34, 0.05, "wood", seed_value + 500, {"arris": 0.012, "up": Vector3.RIGHT})
	J.beam(tm, Vector3(x0 - 0.02, FLOOR + 0.09, -float(side.call(x0))), Vector3(x0 - 0.02, FLOOR + 0.09, side.call(x0)), 0.20, 0.045, "timber_old", seed_value + 501, {"arris": 0.010, "up": Vector3.RIGHT})
	for s: float in [-1.0, 1.0]:      # two drawers under it, a knot of rope to pull each by
		J.beam(tm, Vector3(x0 - 0.03, FLOOR + 0.33, s * 0.28), Vector3(x0 - 0.03, FLOOR + 0.33, s * 1.12), 0.20, 0.035, "timber_old", seed_value + 503 + int(s), {"arris": 0.012, "up": Vector3.RIGHT})
		tm.blob(Vector3(x0 - 0.065, FLOOR + 0.33, s * 0.70), Vector3(0.026, 0.030, 0.030), "rope", 8, 6)
	var head := 3.95
	var high := FLOOR + 0.56
	# mattress: ticking stuffed with straw, two hollows where they lie
	var bed := func(u: float, v: float) -> Vector3:      # u along x from its foot, v across
		var x := lerpf(x0 - 0.02, head, u)
		var w: float = float(side.call(x)) - 0.02
		var z := lerpf(-w, w, v)
		var e := minf(minf(u * (head - x0), (1.0 - absf(v * 2.0 - 1.0)) * w), 0.16) / 0.16
		var hollow := 0.045 * (exp(-pow((v - 0.30) / 0.13, 2.0)) + exp(-pow((v - 0.70) / 0.13, 2.0)))
		return Vector3(x, high + 0.15 * sqrt(clampf(1.0 - (1.0 - e) * (1.0 - e), 0.0, 1.0)) - hollow - 0.10, z)
	J.sheet(tm, 18, 22, "cloth_bed", Vector3.UP, Vector2(1.9, 3.0), bed)
	# the quilt, patch by patch, every patch a little cushion
	var nx := 7
	var nz := 11
	for i in nx:
		for j in nz:
			var mat: String = QUILT[(i * 5 + j * 3 + (i * j) % 4 + seed_value) % QUILT.size()]
			var lift := r.randf_range(0.018, 0.028)
			J.sheet(tm, 4, 4, mat, Vector3.UP, Vector2(0.2, 0.25), func(u: float, v: float) -> Vector3:
				var a := (i + u) / nx
				var b := (j + v) / nz
				var p: Vector3 = bed.call(0.03 + a * 0.66, lerpf(0.015, 0.985, b))
				var puff := lift * pow(maxf(sin(u * PI) * sin(v * PI), 0.0), 0.45)
				var fold := 0.016 * sin(b * 23.0 + a * 4.0) * (1.0 - a) + 0.012 * sin(a * 15.0 + b * 9.0)
				return p + Vector3(0, 0.026 + puff + fold, 0))
	J.sheet(tm, 30, 6, "cloth_oat", Vector3(-1, 0.1, 0), Vector2(3.0, 0.3), func(u: float, v: float) -> Vector3:      # its border hangs over the board
		var p: Vector3 = bed.call(0.03, lerpf(0.015, 0.985, u))
		return Vector3(x0 - 0.052 - 0.014 * sin(u * 31.0) * v - 0.02 * sin(v * PI), lerpf(p.y + 0.03, high - 0.085 - 0.014 * sin(u * 9.0) - 0.018 * absf(sin(u * 14.0)), v), p.z), true)
	J.sheet(tm, 24, 5, "cloth_cream", Vector3.UP, Vector2(3.0, 0.3), func(u: float, v: float) -> Vector3:      # the sheet folded back over it
		var p: Vector3 = bed.call(0.665 + v * 0.11, lerpf(0.02, 0.98, u))
		return p + Vector3(0, 0.030 + 0.028 * sin(v * PI) + 0.006 * sin(u * 29.0 + v * 4.0), 0))
	for s: float in [-1.0, 1.0]:
		Bits.pad(tm, Vector3(3.52, high + 0.17, s * 0.40), Vector3(0.42, 0.17, 0.66), "cloth_cream" if s > 0.0 else "cloth_oat", seed_value + 520 + int(s), 0.42)
	# the curtain that shuts it off at night, drawn to either side on a line
	for s: float in [-1.0, 1.0]:
		var w: float = side.call(x0)
		J.cloth(tm, 22, 14, "cloth_deep_slate" if seed_value % 2 else "cloth_deep_moss", 1, Vector2(1.0, 1.75), func(u: float, v: float) -> Vector3:
			var z := lerpf(w + 0.02, w - 0.34 - 0.10 * (1.0 - v) * u + 0.12 * exp(-pow((v - 0.56) / 0.12, 2.0)) * u, u)
			return Vector3(x0 - 0.10 + 0.040 * sin(u * 30.0) * (0.5 + 0.5 * v), lerpf(2.22, 0.50, v), z * s), "b", 31.0)
		tm.tube([Vector3(x0 - 0.15, 1.27, s * (w + 0.02)), Vector3(x0 - 0.17, 1.24, s * (w - 0.13)), Vector3(x0 - 0.10, 1.27, s * (w - 0.26))], [0.012, 0.012, 0.012], "rope", 5)
	Kit.rope(tm, Vector3(x0 - 0.10, 2.25, -1.62), Vector3(x0 - 0.10, 2.25, 1.62), 0.03, 0.010, "rope", 8)
	# where her planks run together they shut her off with boards: behind them is only the dark of her stem
	var foot := 0.80
	while foot < under(3.97, 0.0) - 0.06:
		var high_ := r.randf_range(0.15, 0.21)
		var z := 0.0
		while z < WIDE and under(3.97, z) > foot + high_ * 0.45 and under(3.97, z) > 0.9:
			z += 0.02
		z = minf(z + 0.03, float(side.call(3.97)) + 0.42)
		var cut := r.randf_range(-0.5, 0.5) * z
		for e: Array in ([[-z, cut - 0.003], [cut + 0.003, z]] if z > 0.5 else [[-z, z]]):
			var skew := r.randfn(0, 0.004)
			J.beam(tm, Vector3(3.97, foot + high_ * 0.5 - skew, e[0]), Vector3(3.97, foot + high_ * 0.5 + skew, e[1]), high_ - 0.006, 0.026, ["wood", "timber_old", "wood", "wood_dark"][r.randi() % 4], seed_value + 600 + int(foot * 50.0) + int(float(e[0]) * 7.0), {"arris": 0.006, "up": Vector3.RIGHT})
			for at: float in [e[0] + 0.07, e[1] - 0.04]:
				if absf(at) < z - 0.03:
					for dy: float in [-0.04, 0.045]:
						tm.blob(Vector3(3.955, foot + high_ * 0.5 + dy, at), Vector3(0.004, 0.007, 0.007), "iron", 6, 4)
		foot += high_
	# a shelf against them with what is dear
	J.beam(tm, Vector3(3.86, 1.30, -0.62), Vector3(3.86, 1.30, 0.62), 0.20, 0.03, "wood", seed_value + 530, {"arris": 0.007, "up": Vector3.UP})
	for s: float in [-0.52, 0.52]:      # slung from her last frame
		Kit.rope(tm, Vector3(3.80, 1.28, s), Vector3(3.74, 1.86, s * 0.90), 0.0, 0.009, "rope", 3)
		tm.blob(Vector3(3.80, 1.275, s), Vector3(0.020, 0.018, 0.020), "rope", 6, 4)
		tm.tube([Vector3(3.98, 1.845, s * 0.90), Vector3(3.76, 1.855, s * 0.90), Vector3(3.715, 1.885, s * 0.90)], [0.016, 0.014, 0.012], "timber_old", 8)      # over a peg, and a turn round it
		for q in 3:
			W._hoop(tm, Vector3(3.738 + 0.014 * q, 1.858, s * 0.90), 0.020, 0.012, "rope", 9)
	W.candle(tm, Vector3(3.84, 1.315, -0.42), 0.11)
	W.book_stack(tm, Vector3(3.86, 1.315, 0.34), r, 2)
	_toy_ship(tm, Vector3(3.84, 1.315, -0.04), 90.0, seed_value)


const QUILT := ["cloth_oat", "cloth_deep_slate", "cloth_cream", "cloth_rust", "cloth_moss", "cloth_brown", "cloth_slate", "cloth_deep_wine", "cloth_cream", "cloth_deep_moss", "cloth_deep_rust"]


## A ship whittled for a child, a rag for her sail.
static func _toy_ship(tm: TownMesh, at: Vector3, yaw: float, seed_value: int) -> void:
	tm.push_at(at, yaw)
	for s: float in [-1.0, 1.0]:
		J.sheet(tm, 10, 4, "wood", Vector3(0, 0.1, s), Vector2(0.3, 0.1), func(u: float, v: float) -> Vector3:
			var t := u * 2.0 - 1.0
			var full := pow(maxf(1.0 - pow(absf(t), 2.6), 0.0), 0.7)
			return Vector3(t * 0.14, 0.02 + v * 0.055 + 0.022 * t * t, s * 0.040 * full * sqrt(v)))
	J.sheet(tm, 10, 2, "timber_fresh", Vector3.UP, Vector2(0.3, 0.1), func(u: float, v: float) -> Vector3:
		var t := u * 2.0 - 1.0
		return Vector3(t * 0.14, 0.066 + 0.022 * t * t, lerpf(-0.039, 0.039, v) * pow(maxf(1.0 - pow(absf(t), 2.6), 0.0), 0.7)))
	tm.tube([Vector3(0.01, 0.05, 0), Vector3(0.015, 0.25, 0)], [0.005, 0.003], "wood", 5)
	tm.tube([Vector3(0.012, 0.215, -0.06), Vector3(0.012, 0.215, 0.06)], [0.003, 0.003], "wood", 4)
	J.sheet(tm, 6, 6, ["cloth_rust", "cloth_red", "cloth_slate"][seed_value % 3], Vector3.RIGHT, Vector2(0.1, 0.1), func(u: float, v: float) -> Vector3:
		return Vector3(0.016 + 0.022 * sin(v * PI) * sin(u * PI), 0.213 - v * 0.115, lerpf(-0.056, 0.056, u) * (1.0 + 0.1 * v)), true)
	tm.pop()


## Under the pane beside the door: the table, two stools that were casks, supper.
static func _table(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var at := Vector3(-2.35, FLOOR, 1.10)
	F.table(tm, at, 0.0, Vector2(1.25, 0.74), false, r)
	var y := FLOOR + 0.80
	tm.push_at(Vector3(at.x, y, at.z))
	W.plate(tm, Vector3(-0.36, 0.0, 0.08), "cheese", r)
	W.plate(tm, Vector3(0.38, 0.0, -0.10), "bread", r)
	W.round_loaf(tm, Vector3(0.02, 0.0, 0.14), 0.9)
	W.jar(tm, Vector3(0.14, 0.0, -0.16), "clay", 0.8, false)
	W.candle(tm, Vector3(-0.10, 0.0, -0.12), 0.10)
	W.tankard(tm, Vector3(-0.50, 0.0, -0.18), 40.0)
	tm.pop()
	F.stool(tm, at + Vector3(-0.32, 0, -0.66))
	F.chair(tm, at + Vector3(0.52, 0, -0.68), 168.0)
	# a cradle made from half a cask, on two bent staves
	tm.push_at(Vector3(-1.36, FLOOR, -0.94), 14.0)
	for x: float in [-0.24, 0.24]:
		var line := PackedVector3Array()
		for q in 9:
			var a := lerpf(-0.62, 0.62, q / 8.0)
			line.append(Vector3(x, 0.52 - cos(a) * 0.50, sin(a) * 0.50))
		J.sweep(tm, line, 0.05, 0.03, "wood", seed_value + 540 + int(x * 9.0), {"arris": 0.006, "up": Vector3.RIGHT})
	for k in 11:
		var a := lerpf(-1.45, 1.45, k / 10.0)
		var rad := 0.235
		J.beam(tm, Vector3(-0.38, 0.30 - cos(a) * rad, sin(a) * rad), Vector3(0.38, 0.30 - cos(a) * rad, sin(a) * rad), 0.072, 0.018, "wood" if k % 3 else "timber_fresh", seed_value + 545 + k, {"arris": 0.005, "up": Vector3(0, -cos(a), sin(a))})
	for x: float in [-0.36, 0.36]:
		var fan := []
		for q in 13:
			var a := lerpf(-1.5, 1.5, q / 12.0)
			fan.append(Vector3(x, 0.30 - cos(a) * 0.232, sin(a) * 0.232))
		for q in 12:
			for f: float in [-1.0, 1.0]:
				var nn := Vector3(f, 0, 0)
				tm.tri(Vector3(x + 0.008 * f, 0.30, 0), (fan[q] as Vector3) + nn * 0.008, (fan[q + 1] as Vector3) + nn * 0.008, "wood", [], [nn, nn, nn])
	for x: float in [-0.30, 0.0, 0.30]:      # its hoops
		var line := []
		for q in 13:
			var a := lerpf(-1.5, 1.5, q / 12.0)
			line.append(Vector3(x, 0.30 - cos(a) * 0.25, sin(a) * 0.25))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.007), "iron", 4)
	Bits.pad(tm, Vector3(-0.02, 0.25, 0), Vector3(0.64, 0.12, 0.34), "cloth_cream", seed_value + 560, 0.45)
	Bits.pad(tm, Vector3(0.10, 0.295, 0), Vector3(0.42, 0.08, 0.35), "cloth_moss", seed_value + 561, 0.4)
	tm.pop()


## Two planks across her ribs by the door, and what must last until spring.
static func _store(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	for e: Array in [[1.30, 1.72, 0], [1.72, 1.60, 1]]:
		var y: float = e[0]
		var z: float = -float(e[1]) + 0.06
		J.beam(tm, Vector3(-3.55, y, z), Vector3(-1.05, y + 0.01, z), 0.23, 0.034, "wood", seed_value + 570 + int(e[2]), {"arris": 0.007, "up": Vector3.UP})
		for x: float in [-3.3, -2.3, -1.3]:      # carried by rope from the clamp
			Kit.rope(tm, Vector3(x, y, z + 0.10), Vector3(x, under(x, z + 0.07) - 0.05, z + 0.07), 0.0, 0.008, "rope", 2)
			tm.blob(Vector3(x, y - 0.03, z + 0.10), Vector3(0.018, 0.018, 0.018), "rope", 6, 5)
		var x := -3.46
		var k := 0
		while x < -1.14:
			var kind := (k * 3 + int(e[2]) * 2 + seed_value) % 6
			var p := Vector3(x, y + 0.018, z + r.randfn(0, 0.012))
			match kind:
				0: W.jar(tm, p, "clay", r.randf_range(0.7, 0.95))
				1:
					if k % 2:
						W.jar(tm, p, "stone_dark", r.randf_range(0.5, 0.65), false)
					else:
						W.bottle(tm, p, "glass_green", 0.85)
				2: W.cheese(tm, p, 0.10, k % 2 == 0)
				3: W.jar(tm, p, "stone_warm", r.randf_range(0.6, 0.8), false)
				4: tm.pot(["bowl", "jug", "planter"][(k + int(e[2])) % 3], p, seed_value + 590 + k, r.randf_range(0.30, 0.42))
				_: W.round_loaf(tm, p, 0.62)
			x += r.randf_range(0.20, 0.27)
			k += 1
	# under them a chest, sacks, a basket, and the water
	F.chest(tm, Vector3(-3.05, FLOOR, -1.42), 0.0)
	W.sack(tm, Vector3(-2.22, FLOOR, -1.50), 20.0, "hessian", 0.95)
	W.sack(tm, Vector3(-1.86, FLOOR, -1.60), 75.0, "hessian", 0.78, true)
	W.boots(tm, Vector3(-3.62, FLOOR, 0.92), 104.0)
	W.cloak_on_peg(tm, Vector3(-3.90, 1.74, -0.74), 90.0, "cloth_deep_rust")
	# the other side, between table and bed: the wheel, wool, and mending in a basket
	W.spinning_wheel(tm, Vector3(0.62, FLOOR, 1.28), 200.0)
	Bits.basket(tm, Vector3(-0.52, FLOOR, 1.50), "yarn", r, 0.95)
	Bits.basket(tm, Vector3(1.62, FLOOR, 1.38), "yarn", r, 0.8)
	W.bucket(tm, Vector3(1.52, FLOOR, -1.22), true)


## From the keelson and the clamps: herbs, a ham, a leaf of the harvest, pans, a net, the lamp.
static func _hanging(tm: TownMesh, seed_value: int, r: RandomNumberGenerator) -> void:
	var beam := KEEL - 0.38
	for k in 7:
		var x := -3.3 + k * 0.42
		if absf(x - LAMP.x) < 0.25:
			continue
		Kit.rope(tm, Vector3(x, beam + 0.05, 0.0), Vector3(x, beam - 0.16, r.randfn(0, 0.02)), 0.0, 0.006, "rope", 2)
		if k % 3 == 2:
			W.hanging_ham(tm, Vector3(x, beam - 0.15, 0), 0.72)
		else:
			Bits.strung(tm, Vector3(x, beam - 0.15, 0), r) if k % 2 == 0 else W.herb_braid(tm, Vector3(x, beam - 0.15, 0), r, false)
	Kit.limb(tm, [Vector3(1.06, 1.925, -1.635), Vector3(1.50, 1.915, -1.60), Vector3(1.92, 1.925, -1.53)], 0.017, 0.014, "timber_old", seed_value + 1480, 8, 0.07)      # a stick slung from two ribs, and the pans on it
	for e: Vector3 in [Vector3(1.10, 1.925, -1.633), Vector3(1.88, 1.925, -1.535)]:
		Kit.rope(tm, e, Vector3(e.x, under(e.x, e.z) - 0.04, e.z), 0.0, 0.008, "rope", 2)
		tm.blob(e, Vector3(0.022, 0.024, 0.024), "rope", 7, 5)
	for k in 4:      # pans by the fire
		W.pan(tm, Vector3(1.24 + k * 0.17, 1.86 - 0.05 * (k % 2), -1.60 + 0.03 * k), 0.0, 0.10 + 0.012 * (k % 3)) if k < 3 else W.ladle(tm, Vector3(1.72, 1.82, -1.52), 0.0)
	# the net he is mending, slung along the far side
	var at := func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.55, 1.45, u)
		var p := _hull(0.36, (x - BACK) / (FRONT - BACK) * 2.0 - 1.0)
		return Vector3(x, p.y - 0.20 - 0.16 * sin(u * PI) - v * (0.34 + 0.14 * sin(u * PI)), p.z - 0.24 - 0.05 * sin(v * PI))
	for k in 19:
		for s: float in [-1.0, 1.0]:
			var line := []
			for q in 7:
				line.append(at.call(clampf(k / 18.0 + s * q * 0.026, 0.0, 1.0), q / 6.0))
			tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.0035), "rope", 3)
	for v: float in [0.0, 1.0]:
		var line := []
		for q in 21:
			line.append(at.call(q / 20.0, v))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.008), "rope", 5)
	for q in 6:      # its floats: necks of gourds, sealed
		tm.blob(at.call(0.08 + q * 0.168, 0.0), Vector3(0.045, 0.030, 0.030), "timber_fresh", 8, 6)
	Kit.rope(tm, Vector3(LAMP.x, beam + 0.05, 0), Vector3(LAMP.x, LAMP.y + 0.36, 0), 0.0, 0.009, "rope", 3)
	Bits.lamp(tm, LAMP, 0.80)


const LAMP := Vector3(-1.62, 2.18, 0.0)


# ---------------------------------------------------------------- the main thread's part

static func finish(root: Node3D, h: Callable, at: Vector2, yaw: float, seed_value: int) -> void:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Kit.on(h, at.x, at.y))
	var fire := Bits.light(root, xf * Vector3(HEARTH.x, FLOOR + 0.65, HEARTH.y + 1.15), Color(1.0, 0.63, 0.35), 1.7, 5.5)
	fire.set_meta("seed", seed_value)
	Bits.light(root, xf * (LAMP + Vector3(0, -0.34, 0)), Color(1.0, 0.82, 0.60), 1.7, 5.0)
	Bits.smoke(root, xf * Vector3(HEARTH.x, 4.75, HEARTH.y + 0.2))
