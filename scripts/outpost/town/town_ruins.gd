@tool
extends RefCounted
## What was here before the outpost: broken colonnades, gate arches over the
## streets that climb the terraces, half-buried colossi, worn obelisks, the
## foundations of houses nobody remembers, and steles you can read
## (people_outpost.gd adds the E prompt from group "town_steles").
##
## Everything is batched by TownMesh into 64 m chunks with a visibility range.
## Sites are in SITES; each is skipped if a road or building needs the room.
## blocks (Array of [centre, half, yaw]) is what trees and lamps must avoid.

const Levels := preload("res://scripts/outpost/town/town_levels.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Pottery := preload("res://scripts/outpost/town/pottery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")
const Rooms := preload("res://scripts/outpost/town/places/old_rooms.gd")
const Northern := preload("res://scripts/outpost/town/north_columns.gd")
const CHUNK := 64.0
const VIEW := 300.0

## [kind, centre, yaw in degrees, clear radius]
const SITES := [
	["head", Vector2(-75, 2), 118.0, 0.0],
	["hand", Vector2(74, -84), -35.0, 7.0],
	["legs", Vector2(-70, -168), 12.0, 6.0],
	["fallen_head", Vector2(42, -164), -20.0, 6.0],
	["throne", Vector2(-234, 2), 96.0, 6.0],
	["circle", Vector2(230, -132), 0.0, 7.0],
	["circle", Vector2(-240, -128), 0.0, 6.0],
	["hall", Vector2(74, 0), 24.0, 8.0],
	["hall", Vector2(-87, -67), 8.0, 7.0, true],      # a later one: rolls no dice of the others
	["hall", Vector2(170, -108), -14.0, 7.0],
	["hall", Vector2(-170, -104), 30.0, 7.0],
	["hall", Vector2(-134, -168), -6.0, 7.0],
	["hall", Vector2(202, -168), 10.0, 7.0],
	["house", Vector2(44, -32), -20.0, 5.0],
	["house", Vector2(-98, -124), 14.0, 6.0],
	["house", Vector2(154, -8), 35.0, 6.0],
	["house", Vector2(138, -168), 4.0, 6.0],
	["house", Vector2(202, -24), -28.0, 6.0],
	["obelisk", Vector2(-27, -84), 20.0, 2.0],
	["obelisk", Vector2(26, -80), -14.0, 2.0],
	["obelisk", Vector2(-28, -106), 5.0, 2.0],
	["obelisk", Vector2(-14, -170), 30.0, 2.0],
	["obelisk", Vector2(14, -160), 8.0, 2.0],
	["obelisk", Vector2(250, 0), 12.0, 3.0],
	["obelisk", Vector2(-250, -60), 40.0, 3.0],
	["obelisk", Vector2(-58, 14), 40.0, 2.0],
]

## What the steles say. Index = meta "stele" on the marker.
const STELES := [
	["The Sunken Court", "HERE WE SAT TO HEAR IT BREATHE.\nBRING NO LAMP. IT COUNTS LAMPS."],
	["The Open Hand", "IT ASKED FOR ONE OF US EACH WINTER.\nWE BUILT IT A HAND, SO IT COULD ASK FOR STONE INSTEAD."],
	["Two Legs", "THE REST OF HIM WALKED ON."],
	["The Fallen Face", "TURN THE FACES FROM THE WALL.\nTHE ONES THAT WATCHED IT BEGAN TO SMILE."],
	["The Empty Seat", "KEEP THIS CHAIR WARM.\nHE IS ONLY LATE."],
	["The Listeners' Ring", "SIXTEEN DOORS WERE CUT FROM THE OTHER SIDE."],
	["A Hall Without a Name", "COUNT THE COLUMNS AT NIGHT.\nIF THERE IS ONE MORE, DO NOT LEAN ON IT."],
	["A Scratched Threshold", "WE WERE NOT THE FIRST TOWN ON THIS LEDGE.\nWE ARE SORRY WE COULD NOT TELL YOU SOONER."],
]

var ground: TownGround
var town: Node3D
var blocked: Callable
var rng := RandomNumberGenerator.new()
var blocks: Array = []
var lights: Array = []
var root: Node3D
var _tms := {}
var _stele_n := 0
var hand_at := Vector2.INF


func build(p_town: Node3D, p_ground: TownGround, p_blocked: Callable) -> Array:
	town = p_town
	ground = p_ground
	blocked = p_blocked
	rng.seed = 7771
	root = Node3D.new()
	root.name = "Ruins"
	town.add_child(root)
	Rooms.standing.clear()
	for s in SITES:
		var at: Vector2 = s[1]
		var kept := rng.state
		var moved: bool = s.size() > 4
		if s[0] != "head" and not _clear(at, s[3]):
			if s[0] != "hand":      # there is only one of it, and its stele tells a story
				continue
			at = _near_clear(at, s[3])
			if at == Vector2.INF:
				continue
			moved = true
			print_verbose("Ruins: the hand stands at %s" % at)
		await call("_site_" + String(s[0]), at, float(s[2]))
		if moved:
			rng.state = kept      # the other ruins stay as they were
		await Pace.rest("ruins: " + String(s[0]))
		blocks.append([at, Vector2(1, 1) * maxf(float(s[3]) * 0.8, 2.0), 0.0])
	await _gates()
	await _colonnade()
	for key in _tms:
		await Pace.rest("ruins: commit")
		await (_tms[key] as TownMesh).pottery.flush(root, "Ruin")
		var mi: MeshInstance3D = (_tms[key] as TownMesh).commit(root, "Ruin_%d_%d" % [key.x, key.y])
		if mi:
			mi.visibility_range_end = VIEW
		(_tms[key] as TownMesh).commit_stones(root, "Ruin_%d_%d" % [key.x, key.y], VIEW)
	return blocks


func _clear(c: Vector2, r: float) -> bool:
	if blocked.call(c, r):
		return false
	for k in 12:
		var p := c + Vector2.from_angle(k * TAU / 12.0) * r
		if ground._cell(ground.flat, p.x, p.y) > 0.75 or ground._cell(ground.carve, p.x, p.y) > 0.1:
			return false
	return true


## The nearest clear ground to c, in widening rings.
func _near_clear(c: Vector2, r: float) -> Vector2:
	for ring in range(1, 20):
		for k in 16:
			var p := c + Vector2.from_angle(TAU * k / 16.0 + ring * 0.2) * ring * 4.0
			if _clear(p, r) and blocks.all(func(b: Array) -> bool: return (b[0] as Vector2).distance_to(p) > r + 12.0):
				return p
	return Vector2.INF


func _tm(p: Vector3) -> TownMesh:
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _tms.has(key):
		_tms[key] = TownMesh.new().part_stones()
	return _tms[key]


func _g(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x, ground.height(p.x, p.y) + lift, p.y)


func _rot(v: Vector2, yaw: float) -> Vector2:
	return v.rotated(-deg_to_rad(yaw))


# ---------------------------------------------------------------- pieces

const FLUTES := 14

## A column of the old city. h = standing height; whole = capital on top, else
## snapped off, with a piece of it lying at its foot. Fluted drums on a turned
## base, each shifted a little by the years, so that a stump reads as a column.
func _column(at: Vector3, h: float, r: float, whole: bool) -> void:
	for i in 3 if whole else 15:      # what the old, plain columns threw: the rest of the ruins stay where they were
		rng.randf()
	var own := RandomNumberGenerator.new()
	own.seed = hash(Vector2i(roundi(at.x * 8.0), roundi(at.z * 8.0)))
	if not whole:
		h = maxf(h, r * 4.4)
	var tm := _tm(at)
	tm.push_at(at - Vector3(0, 0.25, 0), own.randf() * 360.0, Vector3(own.randf_range(-2, 2), 0, own.randf_range(-2, 2)) * (1.0 if whole else 1.6))
	Stones.block(tm, Vector3(0, 0.22, 0), Vector3(r * 3.1, 0.56, r * 3.1), "ancient_cut", Vector3.ZERO, 5, 0.03)
	var foot := 0.5
	_turned(tm, foot, [Vector2(1.42, 0), Vector2(1.50, 0.07), Vector2(1.50, 0.15), Vector2(1.40, 0.22), Vector2(1.22, 0.25), Vector2(1.16, 0.32), Vector2(1.20, 0.38), Vector2(1.30, 0.42), Vector2(1.33, 0.49), Vector2(1.26, 0.55), Vector2(1.04, 0.58)], r)
	foot += r * 0.58
	var y := foot
	var slip := Vector2.ZERO
	var turn := own.randf() * TAU
	while y < foot + h - 0.05:
		var tall := minf(own.randf_range(0.8, 1.15), foot + h - y)
		if foot + h - y - tall < 0.35:
			tall = foot + h - y
		var last := y + tall >= foot + h - 0.05
		_drum(tm, Transform3D(Basis(Vector3.UP, turn), Vector3(slip.x, y, slip.y)), tall, r * lerpf(1.0, 0.86, (y - foot) / 4.3), r * lerpf(1.0, 0.86, (y + tall - foot) / 4.3), own, last and not whole)
		y += tall
		slip += Vector2(own.randf_range(-0.025, 0.025), own.randf_range(-0.025, 0.025))
		turn += own.randf_range(-0.05, 0.05)
	if whole:
		_turned(tm, y - 0.02, [Vector2(0.86, 0), Vector2(0.98, 0.05), Vector2(1.0, 0.13), Vector2(0.92, 0.18), Vector2(0.90, 0.32), Vector2(1.0, 0.5), Vector2(1.22, 0.72), Vector2(1.42, 0.86), Vector2(1.46, 0.96), Vector2(1.38, 1.04)], r)
		Stones.block(tm, Vector3(0, y + r * 1.02 + 0.13, 0), Vector3(r * 3.2, 0.3, r * 3.2), "ancient_cut", Vector3(0, own.randf_range(-3, 3), own.randf_range(-1.5, 1.5)), 5, 0.03)
	var cs := CylinderShape3D.new()
	cs.radius = r * 1.1
	cs.height = h + 0.6
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, h * 0.5 + 0.3, 0)))
	tm.pop()
	if not whole:      # where the rest of it fell
		var d := Vector2.from_angle(own.randf() * TAU)
		for k in 6:
			var p := Vector2(at.x, at.z) + d.rotated(k * TAU / 6.0) * r * 3.6
			if ground._cell(ground.flat, p.x, p.y) < 0.7 and not blocked.call(p, 0.7) and town.nearest_road(p).dist > 4.2:
				_lying(p, own.randf() * 360.0, r * 0.93, own.randf_range(0.9, 1.4), own)
				break


## A turned moulding, rounded: profile in column radii, from height y.
func _turned(tm: TownMesh, y: float, profile: Array, r: float) -> void:
	const SIDES := 28
	var n: Array[Vector2] = []
	for k in profile.size():
		var q: Vector2 = (profile[mini(k + 1, profile.size() - 1)] as Vector2) - (profile[maxi(k - 1, 0)] as Vector2)
		n.append(Vector2(q.y, -q.x).normalized())
	var v0 := y       # measured along the moulding, so that the stone isn't stretched over its flat parts
	for k in profile.size() - 1:
		var p0: Vector2 = profile[k] * r
		var p1: Vector2 = profile[k + 1] * r
		var v1 := v0 + p0.distance_to(p1)
		for i in SIDES:
			var a := TAU * i / SIDES
			var b := TAU * (i + 1) / SIDES
			tm.quad(Vector3(cos(a) * p0.x, y + p0.y, sin(a) * p0.x), Vector3(cos(b) * p0.x, y + p0.y, sin(b) * p0.x), Vector3(cos(b) * p1.x, y + p1.y, sin(b) * p1.x), Vector3(cos(a) * p1.x, y + p1.y, sin(a) * p1.x), "ancient_smooth",
				[Vector2(a * r, v0), Vector2(b * r, v0), Vector2(b * r, v1), Vector2(a * r, v1)],
				[Vector3(cos(a) * n[k].x, n[k].y, sin(a) * n[k].x), Vector3(cos(b) * n[k].x, n[k].y, sin(b) * n[k].x), Vector3(cos(b) * n[k + 1].x, n[k + 1].y, sin(b) * n[k + 1].x), Vector3(cos(a) * n[k + 1].x, n[k + 1].y, sin(a) * n[k + 1].x)])
		v0 = v1


## One fluted drum standing on `at`. snapped: its top is a slanting break.
func _drum(tm: TownMesh, at: Transform3D, h: float, r0: float, r1: float, own: RandomNumberGenerator, snapped := false, closed := false) -> void:
	const N := FLUTES * 4
	const HOLLOW: Array[float] = [1.0, 0.925, 0.89, 0.925]      # sharp ribs, round hollows between
	const TILT: Array[float] = [0.0, 0.55, 0.0, -0.55]
	tm.push(at)
	var lean := own.randf() * TAU
	var wild := own.randf() * 9.0
	var drop := minf(h * 0.42, r0 * 1.1) if snapped else 0.0
	var top := func(a: float, k: float) -> float:      # k: how far out, 0 the middle
		return h - drop * (0.5 - 0.5 * cos(a - lean) * k) - (0.16 * r0 * k * (sin(a * 3.0 + wild) + 0.6 * sin(a * 7.0 + wild * 2.0) + 0.15 * sin(a * 13.0)) if snapped else 0.0)
	var rows := [[0.0, 0.965, 0.0], [0.025, 1.0, 0.0], [0.0, 1.0, 0.5], [-0.03, 1.0, 1.0], [0.0, 0.955 if not snapped else 0.97, 1.0]]
	var pt := func(row: Array, i: int) -> Vector3:
		var a := TAU * i / N
		var y: float = lerpf(0.0, top.call(a, 1.0), row[2]) + float(row[0])
		var r: float = lerpf(r0, r1, clampf(y / h, 0.0, 1.0)) * float(row[1]) * HOLLOW[i % 4] * (1.0 + 0.012 * sin(a * 2.0 + y * 4.0 + wild))
		return Vector3(cos(a) * r, y, sin(a) * r)
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		# a hollow's far side faces back towards the rib
		var na := Vector3(cos(a + TILT[i % 4]), 0, sin(a + TILT[i % 4]))
		var nb := Vector3(cos(b + TILT[(i + 1) % 4]), 0, sin(b + TILT[(i + 1) % 4]))
		if i % 4 == 0:
			na = Vector3(cos(a + 0.45), 0, sin(a + 0.45))
		if i % 4 == 3:
			nb = Vector3(cos(b - 0.45), 0, sin(b - 0.45))
		for k in rows.size() - 1:
			var p0: Vector3 = pt.call(rows[k], i)
			var p1: Vector3 = pt.call(rows[k], i + 1)
			var p2: Vector3 = pt.call(rows[k + 1], i + 1)
			var p3: Vector3 = pt.call(rows[k + 1], i)
			var lift := Vector3(0, [-0.6, 0.0, 0.0, 0.7][k], 0)
			tm.quad(p0, p1, p2, p3, "ancient_smooth", [Vector2(a * r0, at.origin.y + p0.y), Vector2(b * r0, at.origin.y + p1.y), Vector2(b * r0, at.origin.y + p2.y), Vector2(a * r0, at.origin.y + p3.y)],
				[(na + lift).normalized(), (nb + lift).normalized(), (nb + lift).normalized(), (na + lift).normalized()])
		if snapped or closed:      # the face of the break, or the end of a fallen piece
			var e0: Vector3 = pt.call(rows[4], i)
			var e1: Vector3 = pt.call(rows[4], i + 1)
			var m0 := Vector3(e0.x * 0.5, top.call(a, 0.5) + (0.05 * r0 * sin(a * 5.0 + wild) if snapped else 0.0), e0.z * 0.5)
			var m1 := Vector3(e1.x * 0.5, top.call(b, 0.5) + (0.05 * r0 * sin(b * 5.0 + wild) if snapped else 0.0), e1.z * 0.5)
			var mid := Vector3(0, top.call(0.0, 0.0), 0)
			# one flat stone, not a fan of them
			var flat := [e0, e1, m1, m0].map(func(p: Vector3) -> Vector2: return Vector2(p.x, p.z))
			# (tri() draws the side from which the corners run anticlockwise, and `a` runs clockwise seen from above)
			tm.quad(e1, e0, m0, m1, "ancient_smooth", [flat[1], flat[0], flat[3], flat[2]])
			tm.tri(m1, m0, mid, "ancient_smooth", [flat[2], flat[3], Vector2.ZERO])
			if closed:
				var u0: Vector3 = pt.call(rows[0], i)
				var u1: Vector3 = pt.call(rows[0], i + 1)
				tm.tri(u0, u1, Vector3.ZERO, "ancient_smooth", [Vector2(u0.x, u0.z), Vector2(u1.x, u1.z), Vector2.ZERO])
	tm.pop()


## A piece of column on its side, sunk a little into the turf.
func _lying(p: Vector2, yaw: float, r: float, l: float, own: RandomNumberGenerator) -> void:
	var w := _g(p, r * 0.62)
	var tm := _tm(w)
	var lie := Basis.from_euler(Vector3(PI / 2, deg_to_rad(yaw), 0))
	tm.push(Transform3D(lie, w - lie * Vector3(0, l * 0.5, 0)))
	_drum(tm, Transform3D(Basis(Vector3.UP, own.randf() * TAU), Vector3.ZERO), l, r, r * 0.96, own, own.randf() < 0.5, true)
	var cs := CylinderShape3D.new()
	cs.radius = r
	cs.height = l
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, l * 0.5, 0)))
	tm.pop()


func _obelisk(at: Vector3, h: float, w: float, lean: float, whole: bool, yaw: float) -> void:
	var tm := _tm(at)
	tm.push_at(at - Vector3(0, 0.4, 0), yaw, Vector3(lean, 0, lean * 0.6))
	tm.hewn(Vector3(0, 0.45, 0), Vector3(w * 2.2, 1.0, w * 2.2), "ancient", Vector3.ZERO, true)
	tm.hewn(Vector3(0, 1.05, 0), Vector3(w * 1.7, 0.35, w * 1.7), "ancient_slab", Vector3.ZERO, true)
	var r := w * 0.7071
	var prof := [Vector2(r, 1.2), Vector2(r * 0.72, h)]
	prof.append(Vector2(0, h + w * 0.9) if whole else Vector2(r * 0.3, h + 0.25))
	if not whole:
		prof.append(Vector2(0, h - 0.1))
	# four flat faces: draw as quads so the edges stay crisp
	for f in 4:
		for k in prof.size() - 1:
			var a0 := PI / 4 + f * PI / 2
			var a1 := a0 + PI / 2
			var p: Vector2 = prof[k]
			var q: Vector2 = prof[k + 1]
			var way := 1.0 if q.y > p.y else -1.0      # the break falls in towards the middle
			var nn := Vector3(cos(a0 + PI / 4) * way, (p.x - q.x) / maxf(absf(q.y - p.y), 0.05), sin(a0 + PI / 4) * way).normalized()
			tm.quad(Vector3(cos(a0) * p.x, p.y, sin(a0) * p.x), Vector3(cos(a1) * p.x, p.y, sin(a1) * p.x),
				Vector3(cos(a1) * q.x, q.y, sin(a1) * q.x), Vector3(cos(a0) * q.x, q.y, sin(a0) * q.x), "ancient_smooth", [], [nn, nn, nn, nn])
	# a column of cut signs on two faces, a few still faintly alight
	for f in [0, 2]:
		var n := Vector3(0, 0, 1) if f == 0 else Vector3(0, 0, -1)
		var y := 1.8
		while y < h - 0.8:
			var lit := rng.randf() < 0.3
			var off := Vector2(rng.randf_range(-0.06, 0.06), y)
			var size := w * rng.randf_range(0.3, 0.5)
			var which := (rng.randi() % 5) + 6
			for spare in 2:
				rng.randf()
			tm.push(Transform3D(Basis(Vector3.UP, 0.0 if n.z > 0.0 else PI), Vector3.ZERO))
			Carved.cut(tm, func(gx: float, gy: float) -> Vector3: return Vector3(gx, gy, lerpf(w * 0.5, w * 0.36, (gy - 1.2) / (h - 1.2)) + 0.004),
				Carved.sign_of(which, off, size), 0.035, "rune_old" if lit else "ancient_dark")
			tm.pop()
			y += rng.randf_range(0.5, 0.75)
	var s := BoxShape3D.new()
	s.size = Vector3(w * 0.9, h, w * 0.9)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, h * 0.5, 0)))
	tm.pop()


func _stele(at2: Vector2, yaw: float, text: int) -> void:
	var at := _g(at2)
	var tm := _tm(at)
	tm.push_at(at, yaw, Vector3(rng.randf_range(-7, 3), 0, rng.randf_range(-5, 5)))
	for spare in 12:      # the sites after this one count on them
		rng.randf()
	Carved.stele(tm, text, 60 + _stele_n * 7)
	tm.pop()
	var m := Marker3D.new()
	m.name = "Stele%d" % _stele_n
	_stele_n += 1
	m.set_meta("stele", text)
	root.add_child(m)
	m.position = at + Vector3(0, 0.2, 0)
	m.add_to_group("town_steles", true)


# ---------------------------------------------------------------- sites

## The giants themselves are drawn by places/old_giants.gd: here is what stands round them, and the stones to read.
func _site_head(_c: Vector2, _yaw: float) -> void:
	# what is left of the colonnade round the court
	for k in 12:
		await Pace.rest("ruins: piece")
		var a := TAU * k / 12.0 + 0.1
		var pc: Vector2 = Levels.PITS[0].c + Vector2.from_angle(a) * (float(Levels.PITS[0].r) + 2.6)
		if ground._cell(ground.flat, pc.x, pc.y) < 0.2 and ground.relief(pc.x, pc.y) > 0.8:
			continue
		if _near_stair(a):
			continue
		var whole := rng.randf() < 0.45
		_column(_g(pc), rng.randf_range(4.2, 4.6) if whole else rng.randf_range(0.8, 3.0), 0.42, whole)
	var m: Vector2 = Levels.PITS[0].c
	_stele(m + Vector2(6.6, -1.6), 100.0, 0)
	_tm(_g(m)).cyl(_g(m + Vector2(5.4, -5.0), 0.03), 1.5, 0.05, "water", 24)      # rain that never dries
	await Pace.rest("ruins: piece")
	blocks.append([m, Vector2(15, 15), 0.0])


func _near_stair(a: float) -> bool:
	for f: float in Levels.PITS[0].stairs:
		if absf(angle_difference(a, TAU * f)) < 0.32:
			return true
	return false


func _site_fallen_head(c: Vector2, yaw: float) -> void:
	_stele(c + _rot(Vector2(4.6, 3.0), yaw), yaw + 10.0, 3)


func _site_hand(c: Vector2, yaw: float) -> void:
	hand_at = c
	_stele(c + _rot(Vector2(-4.3, 4.4), yaw), yaw + 14.0, 1)


func _site_legs(c: Vector2, yaw: float) -> void:
	_stele(c + _rot(Vector2(3.6, 4.6), yaw), yaw, 2)


func _site_throne(c: Vector2, yaw: float) -> void:
	_stele(c + _rot(Vector2(4.6, 5.6), yaw), yaw, 4)


func _site_circle(c: Vector2, _yaw: float) -> void:      # drawn by places/rings.gd
	if c.x > 0.0:
		_stele(c + Vector2(-7.6, 2.6), -75.0, 5)
	else:
		_stele(c, 100.0, 5)


## Halls and houses are drawn by places/old_rooms.gd.
func _site_hall(c: Vector2, yaw: float) -> void:
	Rooms.standing[c] = true
	if rng.randf() < 0.6:
		_stele(c + _rot(Vector2(-3.4, 8.2), yaw), yaw, 6)


func _site_house(c: Vector2, yaw: float) -> void:
	Rooms.standing[c] = true
	if rng.randf() < 0.7:
		_stele(c + _rot(Vector2(2.6, 5.4), yaw), yaw, 7)


func _site_obelisk(c: Vector2, yaw: float) -> void:
	var big := rng.randf_range(5.5, 8.5)
	_obelisk(_g(c), big, 1.15, rng.randf_range(-3.5, 3.5), rng.randf() < 0.5, yaw)


# ---------------------------------------------------------------- along the streets

## A gate where each street climbs onto a terrace: two great piers, and on
## some the arch is still up.
func _gates() -> void:
	var done: Array = []
	for rname in town.roads:
		if rname in ["cliff_walk", "ring_road", "duel_path"]:
			continue
		var rd: Dictionary = town.roads[rname]
		var pts: PackedVector2Array = rd.pts
		for i in Levels.PLATEAUS.size():
			var prev := Levels.inside(i, pts[0].x, pts[0].y)
			for k in range(1, pts.size()):
				var d := Levels.inside(i, pts[k].x, pts[k].y)
				if (d > 0.0) != (prev > 0.0):
					var p := pts[k]
					if k > 3 and k < pts.size() - 3 and done.all(func(q): return (q as Vector2).distance_to(p) > 16.0):
						await Pace.rest("ruins: gates")
						if await _gate(p, (pts[k + 2] - pts[k - 2]).normalized(), float(rd.w), rd.kind == "cobble"):
							done.append(p)
				prev = d


## Would a gate post at q stand on somebody's way from the road to their door?
func _on_way_in(q: Vector2) -> bool:
	return town.buildings.any(func(b: Dictionary) -> bool:
		var out: Vector3 = (b.node as Node3D).global_basis.z
		var door := Vector2(b.door.x + out.x * 1.2, b.door.z + out.z * 1.2)
		var road: Vector2 = town.nearest_road(door).p
		return Geometry2D.get_closest_point_to_segment(q, door, road).distance_to(q) < 1.8)


func _gate(p: Vector2, dir: Vector2, w: float, grand: bool) -> bool:
	var n := Vector2(-dir.y, dir.x)
	var off := w * 0.5 + 1.7
	for sx in [-1.0, 1.0]:
		var q: Vector2 = p + n * sx * off
		if blocked.call(q, 1.3) or ground._cell(ground.carve, q.x, q.y) > 0.01 or _on_way_in(q):
			return false
	var gy := ground.height(p.x, p.y)
	var yaw := rad_to_deg(atan2(dir.x, dir.y))
	var at := Vector3(p.x, gy, p.y)
	var tm := _tm(at)
	var arch := grand or rng.randf() < 0.35
	var h := 5.6 if grand else 4.2
	tm.push_at(at, yaw)
	for sx in [-1.0, 1.0]:
		var ph: float = h if arch else rng.randf_range(1.6, h)
		tm.hewn(Vector3(sx * off, ph * 0.5 - 0.1, 0), Vector3(1.7, ph + 0.2, 2.0), "ancient", Vector3(0, 0, rng.randf_range(-1, 1)), true, 0.0 if arch else 0.5)
		tm.hewn(Vector3(sx * off, 0.05, 0), Vector3(2.1, 2.5, 2.4), "ancient", Vector3.ZERO, false)
		if arch or rng.randf() < 0.4:
			tm.hewn(Vector3(sx * off, ph + 0.13, 0), Vector3(2.0, 0.3, 2.3), "ancient_slab", Vector3(0, rng.randf_range(-3, 3), rng.randf_range(-2, 2)), false)
	await Pace.rest("ruins: gate piers")
	if arch:
		# voussoirs over the street; a couple are missing on the old ones
		var inner := off - 0.85
		var rise := inner * 0.8
		var m := 11
		for k in m:
			var a0 := PI * k / m
			var a1 := PI * (k + 1) / m
			var am := (a0 + a1) * 0.5
			var mid := Vector3(-cos(am) * (inner + 0.45), h + 0.2 + sin(am) * (rise + 0.4), 0)
			var tang := Vector2(sin(am) * (inner + 0.45), cos(am) * (rise + 0.4))
			# two stones deep, each its own cut, wider at the back than at the opening
			await Pace.rest("ruins: voussoir")
			for side: float in [-1.0, 1.0]:
				Stones.block(tm, mid + Vector3(0, 0, side * (0.41 + rng.randf_range(-0.03, 0.03))), Vector3(tang.length() * PI / m, rng.randf_range(0.86, 1.02), 0.8 + rng.randf_range(-0.04, 0.1)), "ancient_cut",
					Vector3(rng.randfn(0, 0.8), rng.randfn(0, 0.8), rad_to_deg(atan2(tang.y, tang.x))), 5, 0.04, 0.22)
		Stones.block(tm, Vector3(0, h + rise + 0.55, 0), Vector3(0.8, 1.3, 1.9), "ancient_cut", Vector3.ZERO, 5, 0.03, 0.3)
		# crumbling wall above one shoulder
		for k in 4:
			tm.hewn(Vector3(off - 0.2 - k * 0.5, h + 0.7 + k * 0.55, 0), Vector3(1.6 - k * 0.15, 0.6, 1.5), "ancient", Vector3(0, 0, rng.randf_range(-3, 3)), false)
	if grand:
		# fire bowls on iron stands at the foot
		for sx in [-1.0, 1.0]:
			var bp := Vector3(sx * (off - 0.2), 0.0, 1.75)
			var frame := tm.xf
			var on_ground := func(q: Vector3) -> float:
				var spot: Vector3 = frame * q
				return ground.height(spot.x, spot.z) - frame.origin.y
			bp.y = on_ground.call(bp)
			TownProps.fire_bowl(tm, bp, hash(at) + int(sx), on_ground)
			print_verbose("Ruins: fire bowl at %s" % (frame * bp))
		lights.append([tm.xf * Vector3(0, 2.4, 1.9), Color(1.0, 0.6, 0.3), 2.0, 12.0])
	tm.pop()
	for sx in [-1.0, 1.0]:
		blocks.append([p + n * sx * off, Vector2(1.6, 1.6), 0.0])
	return true


## The processional way: columns either side of the climb to the plaza.
func _colonnade() -> void:
	var pts: PackedVector2Array = town.roads["lantern_way"].pts
	var k := 84
	while k < pts.size() - 4:
		var dir := (pts[k + 1] - pts[k - 1]).normalized()
		var n := Vector2(-dir.y, dir.x)
		for sx in [-1.0, 1.0]:
			_try_street_column(pts[k] + n * sx * 4.7)
			await Pace.rest("ruins: column")
		k += 5
	# and down the far side toward the Wall, where no two are alike any more
	pts = town.roads["lantern_north"].pts
	k = 8
	var nr := 0
	while k < 60:
		var dir := (pts[k + 1] - pts[k - 1]).normalized()
		var n := Vector2(-dir.y, dir.x)
		for sx in [-1.0, 1.0]:
			var p: Vector2 = pts[k] + n * sx * 4.6
			if _street_room(p):
				var at := _g(p)
				var in_: Vector2 = -n * sx      # they look at the road
				_tm(at).plants = town._plants
				_tm(at).push_at(at, rad_to_deg(atan2(in_.x, in_.y)))
				Northern.column(_tm(at), nr)
				_tm(at).pop()
				blocks.append([p, Vector2(0.9, 0.9), 0.0])
				print_verbose("Ruins: north road column %d at %s" % [nr, p])
				nr += 1
			await Pace.rest("ruins: column")
		k += 6


func _street_room(p: Vector2) -> bool:
	if blocked.call(p, 1.4) or town.near_stall(p, 3.4) or town.nearest_road(p).dist < 4.0:
		return false
	return blocks.all(func(b: Array) -> bool: return (b[0] as Vector2).distance_to(p) >= 3.2)


func _try_street_column(p: Vector2) -> void:
	if not _street_room(p):
		return
	var whole := rng.randf() < 0.65
	var h := rng.randf_range(4.0, 4.3) if whole else rng.randf_range(0.7, 3.2)
	_column(_g(p), h, 0.4, whole)
	blocks.append([p, Vector2(0.8, 0.8), 0.0])
