@tool
extends RefCounted
## What a room is made of before anything is put in it: limewashed walls with
## their skirting and corner posts, panelling, ceiling beams, window frames and
## curtains, stairs and railings. Drawn by TownBuilding into the mesh that is
## only there from near by. b is the TownBuilding, whose frame everything is in.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Great := preload("res://scripts/outpost/town/great_rooms.gd")
const Art := preload("res://scripts/outpost/town/room_art.gd")
const Colour := preload("res://scripts/outpost/town/room_colour.gd")
const LIME := ["limewash", "limewash", "limewash_ochre", "limewash_rose", "limewash_sage", "limewash_sky"]
## Rooms whose bare stone or boards say what they are.
const BARE := ["smithy", "armory", "stash", "chapel", "runesmith", "stable", "bunkhouse", "cartographer", "bath"]
const PANELLED := ["tavern", "inn", "exchange", "tailor"]
const OWN := {"vault": "vault_stone", "exchange": "limewash_ochre", "warden": "limewash"}
const STONE := ["vault", "chapel", "bath"]      # no wood on these walls
const DADO := ["limewash_dado_clay", "limewash_dado_sage", "limewash_dado_slate", "limewash_dado_ochre"]
const LINING := 0.008      # how far the limewash stands off the wall behind it


## The limewash of this house, or "" for bare walls.
static func wash(b) -> String:
	var kind: String = b.spec.get("kind", "home")
	if kind in BARE:
		return ""
	if OWN.has(kind):
		return OWN[kind]
	if kind in ["tavern", "inn", "bakery"]:
		return "limewash" if kind != "tavern" else "limewash_ochre"
	return LIME[absi(hash(String(b.spec.name) + "wash")) % LIME.size()]


## The four walls round x = +-hw, z = +-hd (inner faces), from y up h.
static func walls(b, y: float, h: float, hw: float, hd: float, ground: bool) -> void:
	var tm: TownMesh = b.tm
	var n: int = absi(hash(String(b.spec.name))) + int(y * 10.0)
	var mat := wash(b)
	var kind: String = b.spec.get("kind", "home")
	var panel := kind in PANELLED
	var paint: String = Colour.PAINTED.get(kind, "wood")
	var stone := kind in STONE
	for f: Array in [[Vector3(0, 0, hd), 180.0, hw], [Vector3(0, 0, -hd), 0.0, hw], [Vector3(hw, 0, 0), -90.0, hd], [Vector3(-hw, 0, 0), 90.0, hd]]:
		var half: float = f[2]
		# free stretches along the wall, either side of a doorway (in the wall's own frame)
		var runs := [Vector2(-half, half)]
		var gap := Vector2.ZERO
		if ground and (f[1] == 180.0 or (f[1] == 0.0 and b.spec.get("back_door", false))):
			var c: float = -b.door_x if f[1] == 180.0 else 0.0
			gap = Vector2(c - b.DW * 0.5, c + b.DW * 0.5)
			runs = [Vector2(-half, gap.x), Vector2(gap.y, half)]
		tm.push_at(f[0] + Vector3(0, y, 0), f[1])
		var up := [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
		if mat != "":
			for r: Vector2 in runs:
				tm.quad(Vector3(r.x, 0, LINING), Vector3(r.y, 0, LINING), Vector3(r.y, h, LINING), Vector3(r.x, h, LINING), mat, [], up)
			if gap != Vector2.ZERO:
				tm.quad(Vector3(gap.x, b.DH, LINING), Vector3(gap.y, b.DH, LINING), Vector3(gap.y, h, LINING), Vector3(gap.x, h, LINING), mat, [], up)
		for r: Vector2 in runs:
			if r.y - r.x < 0.2:
				continue
			if kind == "bath" and ground:      # tiled as high as it splashes
				tm.quad(Vector3(r.x, 0, LINING), Vector3(r.y, 0, LINING), Vector3(r.y, 1.36, LINING), Vector3(r.x, 1.36, LINING), "bath_tile", [], up)
				J.plank(tm, Vector3((r.x + r.y) * 0.5, 1.39, 0.03), Vector3(r.y - r.x, 0.07, 0.07), "slab_stone", n)
			if kind == "warden" and ground:      # the lower half is a log cabin
				for k in 5:
					J.beam(tm, Vector3(r.x, 0.12 + k * 0.235, 0.03), Vector3(r.y, 0.12 + k * 0.235, 0.03), 0.17, 0.235, "wood", n + 90 + k + int(r.x * 3.0), {"arris": 0.07, "rough": 0.012})
				J.plank(tm, Vector3((r.x + r.y) * 0.5, 1.23, 0.07), Vector3(r.y - r.x, 0.05, 0.17), "wood_dark", n + 96)
			if stone:
				continue
			var mid := (r.x + r.y) * 0.5
			if panel:
				var count := roundi((r.y - r.x) / 0.19)
				var bw := (r.y - r.x) / count
				for k in count:
					J.stamp(tm, "wainscot/%s/%.2f/%d" % [paint, bw, k % 5], Transform3D(Basis(), Vector3(r.x + (k + 0.5) * bw, 0, 0)), n + k * 5, _draw_wainscot.bind(snappedf(bw, 0.01), k % 5, paint))
				J.plank(tm, Vector3(mid, 0.99, 0.03), Vector3(r.y - r.x, 0.05, 0.062), "wood_dark", n)
			J.plank(tm, Vector3(mid, 0.075, 0.024), Vector3(r.y - r.x, 0.15, 0.036), "wood_dark", n + 1, {"arris": 0.01})
			if mat != "" or panel:
				J.plank(tm, Vector3(mid, h - 0.07, 0.03), Vector3(r.y - r.x, 0.15, 0.09), "wood_dark", n + 2, {"arris": 0.016})
			if mat != "" and not panel and ground:      # a darker wash as high as chairs and hands reach
				var low := 0.92
				tm.quad(Vector3(r.x, 0, LINING + 0.002), Vector3(r.y, 0, LINING + 0.002), Vector3(r.y, low, LINING + 0.002), Vector3(r.x, low, LINING + 0.002), DADO[n % DADO.size()], [], up)
				var line := []
				var steps := maxi(3, int((r.y - r.x) / 0.4))
				for i in steps + 1:
					line.append(Vector2(lerpf(r.x, r.y, float(i) / steps), low + 0.007 * sin(i * 1.9 + n)))
				Art.stroke(tm, line, Vector3(0.018, 0.024, 0.018), ["fresco_black", "fresco_red", "fresco_ochre"][n % 3])
		if gap != Vector2.ZERO:      # boards round the doorway
			for sx: float in [gap.x - 0.06, gap.y + 0.06]:
				J.plank(tm, Vector3(sx, b.DH * 0.5, 0.012), Vector3(0.12, b.DH, 0.035), "wood_dark", n + 3 + int(sx))
			J.plank(tm, Vector3((gap.x + gap.y) * 0.5, b.DH + 0.08, 0.02), Vector3(b.DW + 0.36, 0.16, 0.06), "wood_dark", n + 6)
		if mat != "" and not stone and h > 2.5:
			Art.frieze(tm, -half + 0.12, half - 0.12, h - 0.34, b.spec, n + int(f[1] / 90.0))
		if mat != "" and not stone:
			J.plank(tm, Vector3(-half + 0.055, h * 0.5, 0.055), Vector3(0.13, h, 0.13), "wood_dark", n + 7 + int(f[1] / 90.0), {"arris": 0.022, "rough": 0.009})
		tm.pop()


static func _draw_wainscot(t: TownMesh, w: float, k: int, paint: String) -> void:
	J.plank(t, Vector3(0, 0.55, 0.018), Vector3(w - 0.004, 0.86, 0.02), paint, 60 + k * 3, {"arris": 0.006, "parts": 2})


## Joists under the floor above (y: its underside) and one great beam across
## them, leaving open where the stair comes up.
static func ceiling(b, y: float, hw: float, hd: float, hole: Rect2) -> void:
	var tm: TownMesh = b.tm
	var n: int = absi(hash(String(b.spec.name))) + 40 + int(y * 10.0)
	var round_: bool = b.spec.get("round", false)
	var count := roundi(hw * 2.0 / 0.82)
	for k in count:
		var x := -hw + (k + 0.5) * hw * 2.0 / count + 0.13 * sin(k * 2.7 + n)
		var reach := sqrt(maxf(hw * hw - x * x, 0.01)) if round_ else hd
		for run: Vector2 in _around(-reach, reach, hole.position.y, hole.end.y, x > hole.position.x - 0.08 and x < hole.end.x + 0.08):
			J.beam(tm, Vector3(x, y - 0.065, run.x), Vector3(x, y - 0.065, run.y), 0.12, 0.14, "wood_dark", n + k, {"arris": 0.02, "rough": 0.01}) if (n + k * 3) % 5 else tm.tube([Vector3(x, y - 0.07, run.x), Vector3(x + 0.03, y - 0.075, (run.x + run.y) * 0.5), Vector3(x, y - 0.065, run.y)], [0.078, 0.07, 0.066], "bark", 9)
	for run: Vector2 in _around(-hw, hw, hole.position.x, hole.end.x, hole.position.y < 0.12 and hole.end.y > -0.12):
		J.beam(tm, Vector3(run.x, y - 0.21, 0), Vector3(run.y, y - 0.21, 0), 0.24, 0.2, "wood_dark", n + 30, {"arris": 0.035, "rough": 0.014})
	if hole.size.x > 0.0:      # the trimmer round the stairwell
		var c := hole.get_center()
		for sz: float in [hole.position.y - 0.05, hole.end.y + 0.05]:
			if absf(sz) < hd - 0.1:
				J.plank(tm, Vector3(c.x, y - 0.07, sz), Vector3(hole.size.x + 0.2, 0.16, 0.1), "wood_dark", n + 32)
		for sx: float in [hole.position.x - 0.05, hole.end.x + 0.05]:
			if absf(sx) < hw - 0.1:
				J.plank(tm, Vector3(sx, y - 0.07, c.y), Vector3(0.1, 0.16, hole.size.y + 0.1), "wood_dark", n + 34)


static func _around(a: float, b: float, h0: float, h1: float, cut: bool) -> Array:
	if not cut:
		return [Vector2(a, b)]
	var out := []
	if h0 - a > 0.15:
		out.append(Vector2(a, h0))
	if b - h1 > 0.15:
		out.append(Vector2(h1, b))
	return out


## The windows seen from the room: [frame, x, middle height, width, height].
## Casing, a deep sill with something on it, curtains where somebody cares.
## shelf: a ledge along the wall, level with the sills, that is the sill of the
## windows over it (UpperRooms._ledge).
static func windows(b, shelf := Rect2()) -> void:
	var tm: TownMesh = b.tm
	var kind: String = b.spec.get("kind", "home")
	var r := J.dice(hash(String(b.spec.name) + "sills"))
	var soft: bool = kind in ["home", "inn", "tailor", "tavern", "shop", "bakery"]
	var drawn := soft and (kind != "home" or r.randf() < 0.75)
	var back := tm.xf
	for e: Array in b.inner_windows:
		var x: float = e[1]
		var wy: float = e[2]
		var ww: float = e[3]
		var wh: float = e[4]
		var n := r.randi()
		tm.xf = back * (e[0] as Transform3D) * Transform3D(Basis(Vector3.UP, PI), Vector3(x, wy, -b.T))
		var hidden := false
		for p: Vector3 in tm.tall:
			var q := (tm.xf.affine_inverse() * p)
			hidden = hidden or (absf(q.x) < 1.25 and q.z > -0.2 and q.z < 0.6 and absf(q.y) < 1.6)
		if hidden:
			continue
		if kind == "chapel":
			Great.chapel_window(b, ww, wh, b.inner_windows.find(e), b.FLOOR_TOP - wy)
			continue
		if kind == "vault":      # walled up but for a slit, and that barred
			tm.box(Vector3(0, 0, 0.02), Vector3(0.2, 0.9, 0.02), "pane_cool", Vector3.ZERO, false)
			for sx: float in [-1.0, 1.0]:
				for k in 3:
					tm.hewn(Vector3(sx * (0.24 + 0.05 * (k % 2)), (k - 1) * 0.36, 0.05), Vector3(0.28 + 0.1 * (k % 2), 0.355, 0.18), "stone_dark", Vector3.ZERO, false)
				tm.hewn(Vector3(0, sx * 0.62, 0.05), Vector3(0.86, 0.22, 0.2), "stone_dark", Vector3.ZERO, false)
			for k in 3:
				tm.box(Vector3(0, (k - 1) * 0.26, 0.08), Vector3(0.24, 0.028, 0.028), "iron", Vector3.ZERO, false)
			tm.box(Vector3(0, 0, 0.085), Vector3(0.028, 0.92, 0.028), "iron", Vector3.ZERO, false)
			continue
		tm.box(Vector3(0, 0, 0.014), Vector3(ww, wh, 0.02), "pane_cool", Vector3.ZERO, false)
		var sill_x := Vector2(-ww * 0.5 - 0.18, ww * 0.5 + 0.18)
		if shelf.has_area() and absf(tm.xf.origin.z - shelf.position.y) < 0.1:      # what the ledge leaves of it
			var on := Vector2(shelf.position.x, shelf.end.x) - Vector2.ONE * tm.xf.origin.x
			if on.x < sill_x.y and on.y > sill_x.x:
				sill_x = Vector2(sill_x.x, on.x) if on.x - sill_x.x > sill_x.y - on.y else Vector2(on.y, sill_x.y)
		J.stamp(tm, "window/%.2f/%d/%.2f/%.2f" % [wh, n % 2, sill_x.x, sill_x.y], Transform3D.IDENTITY, n, _draw_window.bind(ww, wh, n % 2, sill_x))
		if drawn:
			var blocked := 0.0      # the side on which a partition stands against the window
			for p: Vector3 in b.wall_ends:
				var q := tm.xf.affine_inverse() * p
				if absf(q.x) < 0.9 and absf(q.y) < 1.5 and absf(q.z) < 0.3:
					blocked = signf(q.x)
			Art.curtains(tm, ww, wh, absi(hash(String(b.spec.name) + "stuff")), n, blocked)
		var sill := -wh * 0.5 + 0.004
		match n % 5:
			0: W.candle(tm, Vector3(r.randf_range(-0.2, 0.2), sill, 0.2), 0.13)
			1: W.jar(tm, Vector3(r.randf_range(-0.2, 0.2), sill, 0.2), ["clay", "stone_warm"][n % 2], 0.7)
			2: W.bottle(tm, Vector3(r.randf_range(-0.2, 0.2), sill, 0.2), ["glass_green", "glass_amber"][n % 2], 0.9)
			3:
				if soft:
					tm.pot("planter", Vector3(0, sill, 0.18), n % 97, 1.0, {"size": 0.2, "plant": "flowers", "moss": 0.0, "collide": false}, n % 7)
	tm.xf = back


static func _draw_window(t: TownMesh, ww: float, wh: float, style: int, sill: Vector2) -> void:
	for sx: float in [-1.0, 1.0]:
		J.plank(t, Vector3(sx * (ww * 0.5 + 0.05), 0, 0.055), Vector3(0.11, wh + 0.04, 0.11), "wood_dark", 3 + int(sx) + style * 4, {"arris": 0.014})
	J.plank(t, Vector3(0, wh * 0.5 + 0.075, 0.06), Vector3(ww + 0.34, 0.15, 0.125), "wood_dark", 6 + style, {"arris": 0.018, "bow": Vector3(0, 0.02 * style, 0)})
	J.plank(t, Vector3(0, 0, 0.035), Vector3(0.045, wh, 0.035), "wood_dark", 8)
	J.plank(t, Vector3(0, 0.1, 0.035), Vector3(ww, 0.04, 0.032), "wood_dark", 9)
	if sill.y - sill.x < 0.06:
		return
	J.plank(t, Vector3((sill.x + sill.y) * 0.5, -wh * 0.5 - 0.025, 0.14), Vector3(sill.y - sill.x, 0.055, 0.3), "wood", 10 + style, {"arris": 0.016})
	J.plank(t, Vector3(0, -wh * 0.5 - 0.11, 0.03), Vector3(ww + 0.2, 0.12, 0.04), "wood_dark", 12)


## A closed flight of steps: thick treads worn hollow, strings, boards below,
## a turned newel and balusters. In a frame where it climbs along +X from the
## origin and is open to the room on the side `open` (+1 or -1 along Z).
## floor_y: where the floor beside it is; below the origin when it starts from a
## landing. hung: nothing under it but the boards nailed to its strings.
static func stairs(tm: TownMesh, run: float, rise: float, wide: float, floor_y: float, open: float, hung := false) -> void:
	var n := int(rise / 0.22)
	var step := run / n
	var lift := rise / n
	var half := wide * 0.5
	var slope := Vector3(run, rise, 0).normalized()
	for k in n:
		var y := (k + 1) * lift
		J.beam(tm, Vector3((k + 0.5) * step - 0.025, y - 0.024, -half), Vector3((k + 0.5) * step - 0.025, y - 0.024, half), step + 0.06, 0.048, "wood", 11 + k * 3, {"arris": 0.013, "parts": 4, "bow": Vector3(0, -0.012, 0), "up": Vector3.UP})
		J.beam(tm, Vector3(k * step + 0.012, y - lift * 0.5 - 0.024, -half), Vector3(k * step + 0.012, y - lift * 0.5 - 0.024, half), 0.02, lift, "wood_dark", 12 + k * 3, {"arris": 0.003, "parts": 1, "up": Vector3.UP})
	for side: float in [open]:
		var z := side * (half + 0.02)
		J.beam(tm, Vector3(-0.12, maxf(floor_y, 0.0) + 0.02, z) + Vector3(0, 0.02, 0), Vector3(run, rise - 0.06, z), 0.05, 0.36, "wood_dark", 5, {"arris": 0.012, "parts": 8, "up": Vector3(-slope.y, slope.x, 0)})
	# boards closing the space below
	var x := 0.75 if floor_y > -0.1 else 0.1
	var k := 0
	if hung:
		var lie := Basis(Vector3.BACK, atan2(rise, run))
		for q in 6:
			tm.push(Transform3D(lie, Vector3(run * 0.5, rise * 0.5 - 0.2, -half + (q + 0.5) * wide / 6.0)))
			J.plank(tm, Vector3.ZERO, Vector3(Vector2(run, rise).length(), 0.024, wide / 6.0 - 0.003), "wood", 70 + q, {"arris": 0.006, "parts": 4})
			tm.pop()
		x = run
	while x < run:
		var top := x / run * rise - 0.1
		J.plank(tm, Vector3(x, (floor_y + top) * 0.5, open * (half - 0.02)), Vector3(0.185, top - floor_y, 0.024), "wood", 70 + k * 2, {"arris": 0.006, "parts": 2})
		x += 0.19
		k += 1
	if not hung:
		J.plank(tm, Vector3(run + 0.02, (floor_y + rise) * 0.5 - 0.1, open * (half + 0.01)), Vector3(0.12, rise - floor_y - 0.2, 0.12), "wood_dark", 90)
		load("res://scripts/outpost/town/room_pieces.gd").stair_vine(tm, run, rise, open * (half + 0.012), open)
	# the back of the flight, where it stands free of the wall
	for q in 0 if hung else 7:
		J.plank(tm, Vector3(run - 0.02, (floor_y + rise) * 0.5 - 0.08, -half + (q + 0.5) * wide / 7.0), Vector3(0.024, rise - floor_y - 0.16, wide / 7.0 - 0.004), "wood", 92 + q, {"arris": 0.006, "parts": 2})
	# rail and balusters
	var rail_z := open * (half + 0.02)
	newel(tm, Vector3(-0.06, floor_y, rail_z), 1.2 + maxf(-floor_y, 0.0))
	var a := Vector3(-0.06, lift * 0.6 + 0.94, rail_z)
	var c := Vector3(run - 0.05, rise + 0.94, rail_z)
	J.beam(tm, a, c, 0.062, 0.05, "wood", 8, {"arris": 0.016, "up": Vector3(-slope.y, slope.x, 0)})
	for q in n:
		var bx := (q + 0.55) * step
		var by := (q + 1) * lift
		var ry := lerpf(a.y, c.y, (bx - a.x) / (c.x - a.x))
		baluster(tm, Vector3(bx, by - 0.01, rail_z), ry - by)


static func newel(tm: TownMesh, p: Vector3, h: float) -> void:
	J.stamp(tm, "newel/%.2f" % h, Transform3D(Basis(), p), J.seed_at(tm, p), func(t: TownMesh) -> void:
		J.plank(t, Vector3(0, h * 0.5, 0), Vector3(0.105, h, 0.105), "wood_dark", 4, {"arris": 0.016})
		J.turned(t, Vector3(0, h - 0.005, 0), [Vector2(0.05, 0), Vector2(0.072, 0.014), Vector2(0.05, 0.034), Vector2(0.03, 0.045), Vector2(0.052, 0.085), Vector2(0.045, 0.12), Vector2(0, 0.14)], 12, "wood_dark"))


static func baluster(tm: TownMesh, p: Vector3, h: float) -> void:
	J.stamp(tm, "baluster", Transform3D(Basis.from_scale(Vector3(1, h, 1)), p), J.seed_at(tm, p), func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0.02, 0), Vector2(0.02, 0.12), Vector2(0.013, 0.15), Vector2(0.024, 0.26), Vector2(0.02, 0.38), Vector2(0.012, 0.52), Vector2(0.018, 0.56), Vector2(0.012, 0.6), Vector2(0.015, 0.85), Vector2(0.02, 0.88), Vector2(0.02, 1.0)], 7, "wood_dark"))


## A railing on a floor from a to b.
static func railing(tm: TownMesh, a: Vector3, b: Vector3) -> void:
	var up := Vector3(0, 0.95, 0)
	J.beam(tm, a + up, b + up, 0.07, 0.055, "wood", 21, {"arris": 0.018})
	J.beam(tm, a + Vector3(0, 0.07, 0), b + Vector3(0, 0.07, 0), 0.05, 0.05, "wood_dark", 22)
	newel(tm, a, 1.05)
	newel(tm, b, 1.05)
	var count := maxi(1, roundi(a.distance_to(b) / 0.19))
	for k in range(1, count):
		baluster(tm, a.lerp(b, float(k) / count) + Vector3(0, 0.09, 0), 0.84)
