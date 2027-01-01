extends "res://scripts/beyond/place_kit.gd"
## The nine kinds of small place BeyondStructures sets down (see there for
## where and how many). shape(kind) lays out everything that is only geometry,
## on a worker thread; dress(root) adds what needs the scene (carved pillars,
## whole houses) before the kit's finish() makes the nodes.
##
## No two of a kind are alike: every one rolls its own plan, heights and mess
## from the seed it is given. `finds` is where something may be found: spots
## [position, yaw, "main" or "small" or "hidden"], filled by place_finds.gd.

const Street := preload("res://scripts/outpost/town/street_art.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const B := BeyondWorldGen.Biome
const Hewn := preload("res://scripts/beyond/hewn.gd")
const GREEN := [B.VALE, B.DEEPWOOD, B.MIREFEN, B.HIGHLANDS, B.EVERFALL, B.SHORE]

var finds: Array = []
var round_one := false            # a watchtower that is round
var _pillars: Array = []        # [transform, width, height, seed]
var _houses: Array = []         # specs for TownBuilding.build


static func plan(world: BeyondWorldGen, where: Transform3D, region: int, region_look: Array, seed_value: int) -> RefCounted:
	var p := new()
	p.gen = world
	p.at = where
	p.biome = region
	p.look = region_look
	p.rng.seed = seed_value
	return p


func shape(kind: String) -> void:
	match kind:
		"watchtower": _watchtower()
		"fort_ruin": _fort_ruin()
		"shrine": _shrine()
		"camp": _camp()
		"farmstead": _farmstead()
		"lumber_camp": _lumber_camp()
		"cairns": _cairns()
		"dig_site": _dig_site()
		"stilt_hut": _stilt_hut()
	match biome:
		B.FROSTPEAKS: dust_tops("snow_cap", 0.85)
		B.BADLANDS: dust_tops("sand_plain", 0.35)
		B.SALTMIRROR: dust_tops("snow_cap", 0.4)   # salt, blown into every ledge


func dress(root: Node3D) -> void:
	if not _pillars.is_empty():
		var tone := _pillar_look()
		var cut := Hewn.stone("place%d" % biome, tone.merged({"style": 1, "panel_size": Vector2(1.2, 1.5), "border": 0.11, "plain_panels": 0.12,
			"motifs": [Vector3i(6, 3, 0), Vector3i(1, 5, 2), Vector3i(4, 6, 3)][biome % 3]}))
		var rough := Hewn.stone("placer%d" % biome, tone.merged({"style": 3}))
		for p: Array in _pillars:
			await Hewn.pillar(root, p[0], p[1], p[2], cut, rough, p[3])
	for h: Dictionary in _houses:
		await BeyondHouse.put_up(root, h)
		await Pace.rest("place: house")


func _glow() -> Color:
	return ((BeyondMats.GLOWS[look[4]] if BeyondMats.GLOWS.has(look[4]) else TownMats.GLOWS[look[4]]) as Array)[0]


func _pillar_look() -> Dictionary:
	var own: Color = BeyondMats.SURFACES[look[0]][1] if BeyondMats.SURFACES.has(look[0]) else TownMats.SURFACES[look[0]][1]
	var glow := _glow()
	var d := {"base_color": own, "groove_color": own.darkened(0.62), "pigment_color": glow.darkened(0.45), "pigment_amount": 0.25,
		"moss_amount": 0.55 if biome in GREEN else 0.0, "lichen_amount": 0.35, "crack_amount": 0.55, "wear": 0.55, "glow_color": glow, "glow_energy": 1.5}
	if biome == B.FROSTPEAKS:
		d.merge({"cover_amount": 0.7, "cover_color": Color(0.93, 0.96, 1.0)})
	return d


func _grow(c: Vector3, span: float, count: int) -> void:
	if biome in GREEN:
		weeds(c, span, count, ["bush", "flowers", "spikes", "bush"] if biome != B.MIREFEN else ["bush", "spikes"])


func _box_shape(c: Vector3, size: Vector3, what := "wood", turn := Basis()) -> void:
	var s := BoxShape3D.new()
	s.size = size
	tm.add_shape(s, Transform3D(turn, c), what)


## Leans with the ground at p, `much` of the way.
func _lie(p: Vector3, much := 1.0) -> Basis:
	var n := Vector3(_g(p.x - 1.0, p.z) - _g(p.x + 1.0, p.z), 2.0, _g(p.x, p.z - 1.0) - _g(p.x, p.z + 1.0)).normalized()
	return Basis(Quaternion(Vector3.UP, Vector3.UP.lerp(n, much).normalized()))


## Boards laid side by side along x, each reaching from z0 to z1.
func _decking(x0: float, x1: float, y: float, z0: float, z1: float, mat := "boards_grey", ragged := 0.06) -> void:
	var x := x0
	while x < x1 - 0.05:
		var w := minf(rng.randf_range(0.2, 0.33), x1 - x)
		board(Vector3(x + w * 0.5, y, z0 + rng.randfn(0, ragged)), Vector3(x + w * 0.5 + rng.randfn(0, 0.015), y, z1 + rng.randfn(0, ragged)), w, 0.06, Vector3.UP, mat)
		x += w + 0.016


# --- Watchtower -------------------------------------------------------------------

## Square or round, broken open on one side so the inside shows: a stair still
## climbs the wall to what is left of the upper floor.
func _watchtower() -> void:
	if rng.randf() < 0.45:
		round_one = true
		_round_tower()
		return
	const W := 6.4
	const T := 0.95
	var hw := W * 0.5
	var foot := _span(Vector3.ZERO, W, W).x
	var high := rng.randf_range(12.5, 16.0)
	var c := [high * rng.randf_range(0.45, 0.6), high * rng.randf_range(0.5, 0.75), high, high * rng.randf_range(0.6, 0.85)]
	var p := [Vector3(-hw, foot, -hw), Vector3(hw, foot, -hw), Vector3(hw, foot, hw), Vector3(-hw, foot, hw)]
	var sill := _g(0, -hw) - foot
	for s in 4:
		var a: Vector3 = p[s]
		var b: Vector3 = p[(s + 1) % 4]
		var d := (b - a).normalized() * T * (0.5 if s % 2 == 1 else -0.5)   # two walls stand between the other two
		a += d
		b -= d
		var l := a.distance_to(b)
		var h0: float = c[s]
		var h1: float = c[(s + 1) % 4]
		var rough := broken(l, [h0, minf(h0, h1) * rng.randf_range(0.82, 0.98), h1], 0.8)
		var top := func(u: float) -> float:
			var h: float = rough.call(u)
			# what is left of the battlements, at the corner that still stands
			return high + (0.95 if fmod(u + 0.3, 1.7) < 0.95 else 0.0) if h > high * 0.86 else h
		var holes := []
		if s == 0:
			holes.append([l * 0.5, 0.85, -1.0, sill + 2.0, true])
		else:
			holes.append([l * 0.5 + rng.randf_range(-0.5, 0.5), 0.13, sill + 3.0, sill + 4.5, false])
			if [0.35, 0.5, 0.65].all(func(t: float) -> bool: return (rough.call(l * t) as float) > sill + 9.1):      # or its arch hangs in the air
				holes.append([l * 0.5, 0.42, sill + 7.2, sill + 8.1, true])
		var way := along(a, b)
		lay(l, way, T, top, holes)
		for k in 7:       # corbels under the wall walk
			var u := (k + 0.5) * l / 7.0
			if (rough.call(u) as float) > high * 0.86:
				_corbel(way.call(u, high - 0.75))
	_tower_inside(foot, sill, hw - T * 0.5, minf(c[1], c[3]))
	_tower_fall(hw + 0.6)
	_overgrow(hw + 0.5, foot + sill, high * 0.38)
	_flag(Vector3(hw - 0.3, foot + high - 0.3, hw - 0.3))


## Ivy up the shaded walls.
func _overgrow(r: float, foot: float, high: float) -> void:
	if biome in GREEN:
		for k in 22:
			var y := pow(rng.randf(), 1.6) * high
			var u := rng.randf_range(-r, r) * (1.0 - 0.5 * y / high)
			if k % 3:
				tm.herb("ivy", Vector3(r, foot + y, u), rng.randf_range(0.8, 1.7), PI * 0.5)
			else:
				tm.herb("ivy", Vector3(u, foot + y, r), rng.randf_range(0.8, 1.7), 0.0)


func _corbel(xf: Transform3D) -> void:
	var out := signf((xf.origin * Vector3(1, 0, 1)).dot(xf.basis.z))
	stone(xf.translated_local(Vector3(0, 0, out * 0.62)), Vector3(0.42, 0.55, 0.6), Stones.cut_key(look[0]), 0.08)


func _flag(p: Vector3) -> void:
	var top := p + Vector3(rng.randfn(0, 0.15), 4.6, rng.randfn(0, 0.15))
	pole(p, top, 0.07, 0.045, "pole_grey", null, 6)
	var d := Vector3(1, 0, 0).rotated(Vector3.UP, rng.randf() * TAU)
	pole(top + Vector3(0, -0.15, 0) - d * 0.15, top + Vector3(0, -0.1, 0) + d * 1.5, 0.03, 0.025, "pole_grey", null, 5)
	rag(top + Vector3(0, -0.16, 0) + d * 0.08, top + Vector3(0, -0.12, 0) + d * 1.4, 2.5, "old_" + String(look[3]), 0.35)


## Stairs, joists and boards in a square tower whose walls are `r` from the middle.
func _tower_inside(foot: float, sill: float, r: float, low: float) -> void:
	var floor_y := foot + sill + 0.05
	tm.box(Vector3(0, floor_y - 0.6, 0), Vector3(r * 2.0, 1.2, r * 2.0), "rubble")
	var up := clampf(low - sill - 0.6, 3.6, 4.8)
	var key := Stones.cut_key(look[0])
	# two flights round the walls, long stones let into the masonry
	const LANDING := 1.2      # the second flight comes up beside the floor, onto a landing this wide
	const SLOT := 1.2         # as much of the floor is left out over it, or one's head meets the boards
	for flight in 2:
		var run: float = [r * 2.0 - 1.7, r * 2.0 - 1.05 - LANDING][flight]
		var from: Vector3 = [Vector3(r - 0.55, 0, -r + 0.6), Vector3(r - 1.05, 0, r - 0.55)][flight]
		var dir: Vector3 = [Vector3(0, 0, 1), Vector3(-1, 0, 0)][flight]
		var turn := Basis(Vector3.UP, atan2(dir.x, dir.z))
		for k in 8:
			var t := (k + 0.5) / 8.0
			if flight == 1 and k == 5:
				continue      # one has dropped out
			tm.push(Transform3D(turn, from + dir * run * t + Vector3(0, floor_y + up * (flight + t) * 0.5, 0)))
			Stones.block(tm, Vector3.ZERO, Vector3(1.05, 0.24, run / 8.0 + 0.1), key, Vector3(0, rng.randfn(0, 1.5), rng.randfn(0, 0.8)), 2, 0.08)
			tm.pop()
		_box_shape(from + dir * run * 0.5 + Vector3(0, floor_y + up * (flight + 0.5) * 0.5, 0), Vector3(1.05, 0.2, sqrt(run * run + up * up * 0.25)), "stone", turn * Basis(Vector3.RIGHT, -atan2(up * 0.5, run)))
	# an even corner between the two
	tm.push_at(Vector3(r - 0.55, floor_y + up * 0.5, r - 0.55), 0.0)
	Stones.block(tm, Vector3.ZERO, Vector3(1.1, 0.24, 1.12), key, Vector3(0, rng.randfn(0, 1.0), 0), 2, 0.08)
	tm.pop()
	_box_shape(Vector3(r - 0.55, floor_y + up * 0.5, r - 0.55), Vector3(1.1, 0.2, 1.1), "stone")
	# broad low stones at the foot, for whoever turns in from the door
	var rise := up * 0.5 / (r * 2.0 - 1.7)      # of the first flight, for each metre
	for q: Array in [[-0.1, 0.55, 0.85, 1.1], [0.75, 0.5, 0.55, 0.6], [0.35, 0.95, 0.42, 0.5]]:      # along, out, how wide, how long
		var high: float = maxf(0.13, rise * maxf(q[0], 0.0) * (1.0 - (q[1] as float) / 1.35))
		tm.push_at(Vector3(r - 1.05 - q[1] * 0.5, floor_y + high * 0.5, -r + 0.75 + q[0]), rng.randfn(0, 5.0))
		Stones.block(tm, Vector3.ZERO, Vector3(q[2], high + 0.12, q[3]), key, Vector3.ZERO, 2, 0.09)
		tm.pop()
	var ramp := ConvexPolygonShape3D.new()
	var inner := r - 1.05
	ramp.points = PackedVector3Array([Vector3(inner - 0.75, 0, -r), Vector3(inner - 0.75, 0, -r + 1.7), Vector3(inner, 0, -r), Vector3(inner, 0, -r + 1.7),
		Vector3(inner, 0.12, -r), Vector3(inner, 0.12, -r + 0.6), Vector3(inner, 0.1 + rise * 1.1, -r + 1.7), Vector3(r, 0, -r), Vector3(r, 0.12, -r), Vector3(r, 0.12, -r + 0.6)])
	tm.add_shape(ramp, Transform3D(Basis(), Vector3(0, floor_y, 0)), "stone")
	# the floor they led to
	var y := floor_y + up
	for k in 5:
		var z := lerpf(-r + 0.35, r - SLOT - 0.1, k / 4.0)
		var fallen := k == 1
		pole(Vector3(-r - 0.1, y - 0.27, z), Vector3(r * 0.2, y - 1.7, z + 0.3) if fallen else Vector3(r * 0.36 if k > 2 else r + 0.1, y - 0.27, z), 0.13, 0.11, "timber_old")
		if k > 2:      # these stop short of the stair, or one walks up through them
			var foot_at := Vector3(r * 0.33, floor_y - 0.05, z)
			pole(foot_at, Vector3(r * 0.33, y - 0.36, z), 0.12, 0.11, "timber_old")
			pole_shape(foot_at, foot_at + Vector3(0, 1.0, 0), 0.12)      # (one brushes past its top on the stair)
	pole(Vector3(-r + LANDING - 0.12, y - 0.24, r - SLOT - 0.2), Vector3(-r + LANDING - 0.12, y - 0.24, r + 0.1), 0.1, 0.1, "timber_old")
	var x := -r + 0.05
	while x < r * 0.3:
		var w := rng.randf_range(0.24, 0.36)
		var kept := x < -r + LANDING + 0.3      # whole where one lands and where the chest stands
		board(Vector3(x + w * 0.5, y + 0.03, r - 0.05 if x + w < -r + LANDING + 0.1 else r - SLOT), Vector3(x + w * 0.5 + rng.randfn(0, 0.03), y + 0.03, -r + 0.05 if kept else -r * rng.randf_range(0.55, 1.0)), w, 0.055, Vector3.UP)
		x += w + 0.015
	_box_shape(Vector3(-r + LANDING * 0.5, y, 0), Vector3(LANDING, 0.14, r * 2.0))
	_box_shape(Vector3((LANDING - r * 0.7) * 0.5, y, (r * 0.4 - SLOT) * 0.5), Vector3(r * 1.3 - LANDING, 0.14, r * 1.6 - SLOT))
	# jackdaws' sticks in the corner
	var nest := Vector3(-r + 0.5, y + 0.1, -r + 0.45)
	for k in 14:
		var a := rng.randf() * TAU
		var d := Vector3(cos(a), rng.randf_range(-0.1, 0.1), sin(a)) * rng.randf_range(0.2, 0.34)
		fine.tube([nest - d + Vector3(0, 0.05 * (k % 3), 0), nest + d], [0.014, 0.008], "pole_grey", 3)
	# someone kept watch here, long ago
	TownWares.bedroll(fine, Vector3(-r + 0.9, y + 0.06, 0.4), 70.0, "old_" + String(look[3]))
	TownFurniture.crate(tm, Vector3(-r + 0.7, floor_y, -r + 0.8), 0.6, 12.0)
	fine.pot("jar", Vector3(-r + 1.5, floor_y, -r + 0.6), rng.randi() % 1000, 0.9)
	TownWares.skull(fine, Vector3(-r * 0.3, floor_y + 0.08, r - 0.5), 200.0, 1.0)
	finds.append([Vector3(-r + 0.75, y + 0.06, -r + 1.5), 90.0, "main"])
	finds.append([Vector3(-r + 1.7, y + 0.06, 0.9), 40.0, "small"])
	finds.append([Vector3(-0.6, floor_y, r - 1.2), 180.0, "hidden"])      # under the stair


func _tower_fall(r: float) -> void:
	# most of it fell one way
	var a := rng.randf_range(0.2, 2.9)
	var c := Vector3(cos(a), 0, sin(a)) * (r + 1.9)
	rubble(c, 3.0, 30, 1.1)
	var aside := func(p: Vector3) -> Vector3:      # not before the door
		return Vector3(4.2 if p.x >= 0.0 else -4.2, 0, p.z) if p.z < -1.5 and absf(p.x) < 4.2 else p
	rubble(aside.call(-c), 2.0, 10, 0.35)
	rubble(aside.call(Vector3(-c.z, 0, c.x)), 2.2, 9, 0.4)
	# a piece of wall that came down whole
	tm.push(Transform3D(Basis.from_euler(Vector3(PI * 0.5 - 0.16, a, 0.12)), _at(c.x * 1.7, c.z * 1.7, 0.18)))
	for j in 3:
		var u := -1.1 + 0.3 * (j % 2)
		while u < 1.0:
			var l := rng.randf_range(0.6, 1.0)
			Stones.block(tm, Vector3(u + l * 0.5, j * 0.5 - 0.5, 0), Vector3(l, 0.5, 0.7), Stones.cut_key(look[0]), Vector3.ZERO, 2, 0.07)
			u += l
	tm.pop()
	finds.append([_at(c.x * 1.25 - c.z * 0.5, c.z * 1.25 + c.x * 0.5), rad_to_deg(a), "small"])
	_grow(Vector3.ZERO, r + 0.5, 12)


func _round_tower() -> void:
	const R := 3.1
	const T := 0.95
	var foot := _span(Vector3.ZERO, R * 2.2, R * 2.2).x
	var high := rng.randf_range(12.0, 17.0)
	var l := TAU * R
	var sill := _g(0, -R) - foot
	var phase := -PI * 1.5          # u = l / 2 looks out of the front, -z
	var gap := l * 0.5 + rng.randf_range(1.8, 3.2)       # where it split open
	var n := FastNoiseLite.new()
	n.seed = rng.randi() % 9999
	n.frequency = 0.45
	var low := rng.randf_range(4.6, 6.4)
	var top := func(u: float) -> float:
		var off := absf(wrapf(u - gap, -l * 0.5, l * 0.5)) / (l * 0.5)
		var h := lerpf(low, high, smoothstep(0.05, 0.72, off)) + n.get_noise_2d(cos(u / R) * 3.0, sin(u / R) * 3.0) * 2.0
		return high + (0.95 if fmod(u, 1.62) < 0.9 else 0.0) if h > high * 0.9 else h
	var ring := round_about(Vector3(0, foot, 0), R, phase)
	lay(l, ring, T, top, [[l * 0.5, 0.85, -1.0, sill + 2.0, true], [l * 0.12, 0.13, sill + 3.0, sill + 4.5, false], [l * 0.86, 0.13, sill + 5.6, sill + 7.1, false],
		[l * 0.96, 0.4, sill + 8.3, sill + 9.1, true]], {"bend": R, "longest": 1.9})
	for k in 14:
		var u := (k + 0.5) * l / 14.0
		if (top.call(u) as float) >= high:
			_corbel(ring.call(u, high - 0.75))
	# a stair winding up the inside, from beside the door and away from it: the other way round it hung across the doorway
	var floor_y := foot + sill + 0.05
	tm.cyl(Vector3(0, floor_y - 1.2, 0), R - 0.3, 1.2, "rubble", 18, -1.0, true)
	var r := R - T * 0.5 - 0.5
	for k in 24:
		var a := PI * 0.5 - 1.9 + k * 0.17
		var y := floor_y + 0.24 + k * 0.27
		if k in [15, 20]:
			continue
		if (top.call(wrapf((a - phase) * R, 0.0, l)) as float) + foot < y:
			break
		var at_step := Vector3(cos(a) * r, y - 0.12, sin(a) * r)
		tm.push(Transform3D(Basis(Vector3.UP, -a), at_step))
		Stones.block(tm, Vector3.ZERO, Vector3(1.15, 0.24, 0.52), Stones.cut_key(look[0]), Vector3(rng.randfn(0, 0.8), rng.randfn(0, 1.5), 0), 2, 0.08)
		tm.pop()
		_box_shape(at_step, Vector3(1.1, 0.24, 0.6), "stone", Basis(Vector3.UP, -a))
	for k in 4:
		var z := lerpf(-1.7, 1.7, k / 3.0)
		var x := sqrt(R * R - z * z) - 0.3
		pole(Vector3(-x, floor_y + 5.2, z), Vector3(x if k != 2 else 0.2, floor_y + (5.2 if k != 2 else 3.9), z), 0.13, 0.11, "timber_old")
	var on := func(x: float, z: float) -> Vector3:      # against a steep hill the land comes in over the floor
		return Vector3(x, maxf(floor_y, _g(x, z)), z)
	TownFurniture.crate(tm, on.call(-1.4, 1.0), 0.6, 33.0)
	TownWares.bedroll(fine, on.call(0.7, 1.3), 20.0, "old_" + String(look[3]))
	fine.pot("jar", on.call(-0.6, 1.9), rng.randi() % 1000, 0.9)
	finds.append([on.call(0.1, 1.9), 180.0, "main"])
	finds.append([on.call(-1.4, 1.0) + Vector3(0, 0.6, 0), 60.0, "small"])
	_tower_fall(R + 0.5)
	finds.append([_at(cos(2.2) * (R + 0.9), sin(2.2) * (R + 0.9)), 20.0, "hidden"])
	_flag((ring.call(wrapf(gap + l * 0.5, 0.0, l), high - 0.2) as Transform3D).origin)


# --- Fort -------------------------------------------------------------------------

## The front of an old fort: a gate between two buttresses, its doors off their
## hinges, a round corner tower split open, the wall running back until it is
## only a line of stones.
func _fort_ruin() -> void:
	const L := 22.0
	const T := 1.5
	var foot := _span(Vector3.ZERO, L, T).x
	var gate := _g(0, 0) - foot
	var a := Vector3(-L * 0.5, foot, 0)
	var high := gate + rng.randf_range(5.6, 6.8)
	var rough := broken(L, [rng.randf_range(1.2, 3.0) + gate, high * 0.8, high, high, high * rng.randf_range(0.5, 0.95), high * rng.randf_range(0.6, 1.0)], 0.8)
	var top := func(u: float) -> float:
		var h: float = rough.call(u)
		if absf(u - L * 0.5) < 3.4:
			h = maxf(h, high)       # the arch has held
		return high + (0.9 if fmod(u + 0.4, 2.1) < 1.2 else 0.0) if h > high * 0.94 else h
	lay(L, along(a, a + Vector3(L, 0, 0)), T, top, [[L * 0.5, 1.75, -1.0, gate + 2.6, true], [L * 0.16, 0.14, gate + 1.7, gate + 3.0, false], [L * 0.83, 0.14, gate + 1.7, gate + 3.0, false]], {"course": 0.6})
	# buttresses each side of the gate, stepped in as they rise
	for sx: float in [-1.0, 1.0]:
		for tier: Array in [[0.0, high * 0.45, 1.5, 1.1], [high * 0.45, high * 0.85, 1.1, 0.7]]:
			var w: float = tier[2]
			var z := -T * 0.5 - float(tier[3]) * 0.4
			lay(w, along(Vector3(sx * 3.1 - w * 0.5, foot + float(tier[0]), z), Vector3(sx * 3.1 + w * 0.5, foot, z)), tier[3], float(tier[1]) - float(tier[0]), [], {"foot": -0.6 if tier[0] == 0.0 else 0.0, "plinth": tier[0] == 0.0})
	# the doors: one hangs from its last hinge, one lies in the passage
	for leaf in 2:
		tm.push(Transform3D(Basis(Vector3.UP, 1.15) * Basis(Vector3.BACK, -0.07), Vector3(1.62, foot + gate + 0.06, 0.65)) if leaf == 0
			else Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.05), _at(-0.2, 4.1, 0.12)))
		fine.push(tm.xf)
		boarding(-1.6, 0.0, 0.0, func(x: float) -> float: return 2.55 + sqrt(maxf(2.9 - x * x, 0.0)) * 0.95 - 0.6, 0.0, "boards", [], 0.12)
		for y: float in [0.5, 1.5, 2.5]:
			board(Vector3(-1.58, y, 0.06), Vector3(-0.02, y + rng.randfn(0, 0.03), 0.06), 0.2, 0.06, Vector3(0, 0, 1), "timber_old")
			fine.tube([Vector3(0.05, y, -0.05), Vector3(-0.7, y, -0.05), Vector3(-1.2, y + 0.04, -0.05)], [0.03, 0.035, 0.012], "iron", 5)
		fine.pop()
		tm.pop()
	# the corner tower
	const R := 3.3
	var c := Vector3(L * 0.5 + R - 0.4, 0, 1.6)
	c.y = _span(c, R * 2.0, R * 2.0).x
	var l := TAU * R
	var tall := rng.randf_range(8.5, 11.0)
	var gap := (PI * 0.75 + rng.randf_range(-0.5, 0.5)) * R      # it opened toward the yard
	var n := FastNoiseLite.new()
	n.seed = rng.randi() % 9999
	n.frequency = 0.5
	lay(l, round_about(c, R, -PI * 0.25), 1.0, func(u: float) -> float:
		var off := absf(wrapf(u - gap, -l * 0.5, l * 0.5)) / (l * 0.5)
		return lerpf(0.3, tall, smoothstep(0.1, 0.8, off)) + n.get_noise_2d(cos(u / R) * 3.0, sin(u / R) * 3.0) * 2.2,
		[[l * 0.92, 0.14, 2.4, 3.8, false]], {"bend": R, "longest": 1.9})
	rubble(c + Vector3(-0.6, 0, R + 1.6), 2.4, 20, 0.7)
	# the wall that ran back from the far corner
	var b0 := Vector3(-L * 0.5 + 0.2, 0, T * 0.5)
	var b1 := Vector3(-L * 0.5 - 1.5, 0, 12.5)
	b0.y = _span((b0 + b1) * 0.5, 2.0, 12.0).x
	var bl := Vector2(b1.x - b0.x, b1.z - b0.z).length()
	lay(bl, along(b0, b1), 1.2, broken(bl, [3.6, 2.4, 3.1, 1.2, 0.5], 0.7))
	rubble(Vector3(-L * 0.5 + 1.6, 0, 5.0), 2.6, 18, 0.6)
	rubble(Vector3(-L * 0.4, 0, -2.4), 2.6, 12, 0.5)
	rubble(Vector3(5.5, 0, 3.0), 2.2, 10, 0.4)
	# timbers of the hall that leaned on it
	for k in 4:
		var x := -8.0 + k * 1.7
		var p := _at(x, 5.0 + rng.randfn(0, 0.5))
		if k % 2 == 0:
			pole(p - Vector3(0, 0.4, 0), p + Vector3(rng.randfn(0, 0.2), rng.randf_range(1.2, 3.4), rng.randfn(0, 0.2)), 0.16, 0.13, "timber_old")
		else:
			pole(_at(x, 1.0, 2.8), p + Vector3(0, 0.1, 0.6), 0.14, 0.11, "timber_old")
	campfire(_at(-4.4, 8.4))      # somebody still keeps a fire in the yard
	log_seat(_at(-6.5, 8.0), 1.4)
	# what the last fight left
	for k in 4:
		var p := _at(rng.randf_range(-4.0, 7.0), rng.randf_range(-6.5, -2.8))
		var tip := p + Vector3(rng.randfn(0, 0.5), 1.7, rng.randfn(0, 0.5))
		pole(p - Vector3(0, 0.2, 0), tip, 0.022, 0.02, "pole_grey", fine, 5, 0.01)
		if k == 0:
			TownWares.helmet(fine, tip, rng.randf() * 360.0, "iron")
	TownWares.round_shield(fine, _at(4.4, -1.9, 0.38), 160.0, look[3], 0.42, 24.0)
	TownWares.skull(fine, _at(2.4, -3.0, 0.02), 40.0, 1.0)
	_flag(Vector3(3.1, foot + high * 0.85, 0.2))
	finds.append([_at(c.x, c.z, 0.05), 225.0, "main"])
	finds.append([_at(-6.6, 1.5), 180.0, "small"])
	finds.append([_at(-5.6, 9.2), 120.0, "small"])
	finds.append([_at(-L * 0.5 - 2.0, 3.0), 270.0, "hidden"])      # behind the back wall
	_grow(Vector3(0, 0, 0.8), 9.0, 18)


# --- Shrine -----------------------------------------------------------------------

## Worn round steps, a carved pillar (a crown of crystal in the Shimmerglass)
## and a ring of stones nobody cut, some of them down.
func _shrine() -> void:
	var span := _span(Vector3.ZERO, 8.0, 8.0)
	var foot := span.y - 0.12
	var key := Stones.cut_key(look[0])
	var tiers := [[4.3, 1.25], [3.05, 1.25], [1.85, 1.2]]
	for k in 3:
		var r: float = tiers[k][0]
		var deep: float = tiers[k][1]
		var n := int(TAU * r / rng.randf_range(1.0, 1.25))
		var tall := 0.42 + (foot - span.x + 0.3 if k == 0 else 0.25)
		var mid := r - deep * 0.5
		var up := foot + (k + 1) * 0.36
		for i in n:
			if k == 0 and rng.randf() < 0.07:
				continue
			var a := (i + 0.5 * (k % 2)) * TAU / n
			var x := Vector3(-sin(a), 0, cos(a))
			stone(Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(cos(a) * mid, up - tall * 0.5 + rng.randfn(0, 0.018), sin(a) * mid)), Vector3(TAU * mid / n, tall, deep), key, 0.05, -1.0 / mid, 3 if k > 0 else 2)
		tm.cyl(Vector3(0, foot - 0.3, 0), r - deep * 0.4, 0.25 + (k + 1) * 0.36, key, 14)
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = (k + 1) * 0.36 + 1.0
		tm.add_shape(sh, Transform3D(Basis(), Vector3(0, up - sh.height * 0.5, 0)), "stone")
	var top := Vector3(0, foot + 1.06, 0)
	if biome == B.SHIMMER:
		crystals.append([Transform3D(Basis(), top + Vector3(0, -0.3, 0)), 4.6, ["violet", "teal", "rose"][rng.randi() % 3], rng.randi() % 9999])
	else:
		var tilt := Basis.from_euler(Vector3(rng.randfn(0, 0.035), rng.randf() * TAU, rng.randfn(0, 0.035)))
		var h := rng.randf_range(3.4, 4.6)
		_pillars.append([Transform3D(tilt, top + Vector3(0, -0.12, 0)), 0.95, h, float(rng.randi() % 50)])
		_box_shape(top + Vector3(0, h * 0.5 + 0.3, 0), Vector3(1.4, h + 1.0, 1.4), "stone", tilt)
	lights.append([top + Vector3(0, 2.0, 1.4), _glow(), 8.0, 1.2])
	# what people still leave here
	var front := rng.randf() * TAU
	for k in 9:
		var a := front + rng.randfn(0, 0.55)
		var r := rng.randf_range(1.15, 1.75)
		var p := top + Vector3(cos(a) * r, 0.0, sin(a) * r)
		if k < 6:
			TownWares.candle(fine, p, rng.randf_range(0.10, 0.24), false)
		elif k == 6:
			fine.pot("bowl", p, rng.randi() % 1000, 0.8)
		elif biome in [B.ASHEN, B.BADLANDS]:
			TownWares.skull(fine, p + Vector3(0, 0.02, 0), rng.randf() * 360.0, 0.9)
	if biome in GREEN:
		for k in 4:
			tm.herb("flowers", top + Vector3(cos(front + k), 0, sin(front + k)) * 1.6, 0.9, k, TownMesh.Herbs.petal(rng))
	finds.append([top + Vector3(cos(front) * 1.35, 0, sin(front) * 1.35), 90.0 - rad_to_deg(front), "main"])
	finds.append([top + Vector3(cos(front + 1.0) * 1.4, 0, sin(front + 1.0) * 1.4), 0.0, "small"])
	# the ring
	var n := rng.randi_range(6, 9)
	for k in n:
		var a := (k + rng.randf_range(-0.2, 0.2)) * TAU / n
		var r := rng.randf_range(7.6, 8.9)
		var p := _at(cos(a) * r, sin(a) * r, -0.3)
		if k == n / 2:       # this one lies where it fell
			loose(p + Vector3(0, 0.45, 0), Vector3(1.6, 0.62, 0.6), 3, BeyondRocks.Cut.SPLIT, true)
			finds.append([_at(cos(a) * (r + 1.1), sin(a) * (r + 1.1)), 90.0 - rad_to_deg(a), "hidden"])
		else:
			menhir(p, rng.randf_range(1.8, 3.1), rng.randf_range(0.5, 0.72), -a, Vector2(rng.randfn(0, 0.09), rng.randfn(0, 0.09)))
		_grow(p, 0.8, 2)
	for k in 5:
		var a := rng.randf() * TAU
		loose(_at(cos(a) * 5.6, sin(a) * 5.6), Vector3.ONE * rng.randf_range(0.15, 0.35), 1)


# --- Camp -------------------------------------------------------------------------

## Tents round a fire inside a half ring of stakes, a lashed lookout, hides
## drying, whatever the band carries about.
func _camp() -> void:
	var c := _at(0, 0)
	campfire(c)
	var turn := rng.randf() * TAU
	var tents := rng.randi_range(3, 4)
	var step := TAU / (tents + 1.0)
	for k in 3:
		var a := turn + TAU * k / 3.0 + PI / 3.0
		log_seat(_at(cos(a) * 2.5, sin(a) * 2.5), a + PI * 0.5 + rng.randfn(0, 0.15), rng.randf_range(1.4, 2.0))
	for k in tents:
		var a := turn + (k + rng.randf_range(-0.12, 0.12)) * step
		var p := _at(cos(a) * 6.8, sin(a) * 6.8)
		var o := Vector3(cos(a), 0, sin(a))
		tm.push(Transform3D(_lie(p, 0.8), p))
		TownProps.tent(tm, Vector3.ZERO, rad_to_deg(atan2(-o.x, -o.z)) + rng.randfn(0, 8.0), ["old_" + String(look[3]), "old_cloth_oat", "old_cloth_brown", "old_cloth_cream"][k % 4], rng)
		_box_shape(o * 0.9 + Vector3(0, 0.9, 0), Vector3(1.4, 1.8, 1.4), "cloth_cream")
		tm.pop()
		# a shield, a spear or a trophy before each: whose tent it is
		var mark := _at(o.x * 5.0 - o.z * 1.3, o.z * 5.0 + o.x * 1.3)
		var up := mark + Vector3(rng.randfn(0, 0.1), rng.randf_range(1.9, 2.5), rng.randfn(0, 0.1))
		pole(mark - Vector3(0, 0.3, 0), up, 0.05, 0.035, "pole_grey", null, 6)
		match k % 3:
			0: TownWares.skull(tm, up - Vector3(0, 0.06, 0), rad_to_deg(atan2(-o.x, -o.z)), 1.4)
			1: Street._beast_head(tm, Transform3D(Basis.looking_at(o), up - Vector3(0, 0.05, 0)), 0.45, "timber_old", 0)
			_: rag(up - o * 0.02 - Vector3(-o.z, 0, o.x) * 0.02, up - Vector3(-o.z, 0, o.x) * 0.5, 0.9, "old_cloth_wine", 0.3)
		if k == 1:
			finds.append([_at(o.x * 9.6, o.z * 9.6), rad_to_deg(atan2(o.x, o.z)), "hidden"])      # behind a tent
	# stores
	var s := turn + (tents + 0.1) * step
	var store := _at(cos(s) * 6.0, sin(s) * 6.0)
	TownDetails.crates(tm, store, rng)
	TownDetails.barrels(tm, _at(store.x + 1.5, store.z + 0.6), Vector3(cos(s + 1.4), 0, sin(s + 1.4)), rng)
	TownDetails.sacks(fine, _at(store.x - 1.3, store.z + 0.3), rng)
	finds.append([_at(cos(s - 0.2) * 4.6, sin(s - 0.2) * 4.6), rad_to_deg(atan2(-cos(s), -sin(s))), "main"])
	finds.append([_at(cos(turn + 0.6) * 3.4, sin(turn + 0.6) * 3.4), 40.0, "small"])
	TownWares.bucket(fine, _at(1.4, 1.0), biome != B.ASHEN)
	# a pot over the fire on three poles
	var apex := c + Vector3(0, 1.75, 0)
	for k in 3:
		var a := turn + k * TAU / 3.0
		pole(_at(cos(a) * 1.15, sin(a) * 1.15, -0.05), apex + Vector3(-cos(a) * 0.12, 0.2, -sin(a) * 0.12), 0.04, 0.03, "pole_grey", null, 6)
	lashing(apex, Vector3.UP, 0.09)
	fine.tube([apex, apex - Vector3(0, 0.62, 0)], [0.012, 0.012], "iron", 4)
	tm.lathe(apex - Vector3(0, 0.98, 0), [Vector2(0, 0), Vector2(0.14, 0.02), Vector2(0.24, 0.14), Vector2(0.25, 0.26), Vector2(0.2, 0.34), Vector2(0.23, 0.38), Vector2(0.19, 0.36), Vector2(0.0, 0.3)], 14, "iron")
	# hides on a rack
	var ra := turn + 0.5 * step + 0.1
	var out := Vector3(cos(ra), 0, sin(ra))
	var side := Vector3(-out.z, 0, out.x)
	var mid := out * 8.6
	var e0 := _at(mid.x - side.x * 1.4, mid.z - side.z * 1.4)
	var e1 := _at(mid.x + side.x * 1.4, mid.z + side.z * 1.4)
	var hi := maxf(e0.y, e1.y) + 1.85
	for e: Vector3 in [e0, e1]:
		var x := Vector3(e.x, hi, e.z)
		for sz: float in [-0.45, 0.45]:
			pole(e + out * sz - Vector3(0, 0.15, 0), x + Vector3(0, 0.18, 0) - out * sz * 0.2, 0.05, 0.04, "pole_grey", null, 6)
		lashing(x, Vector3.UP, 0.09)
	pole(Vector3(e0.x, hi, e0.z) - side * 0.3, Vector3(e1.x, hi, e1.z) + side * 0.3, 0.05, 0.045, "pole_grey", null, 6)
	for k in 3:
		TownWares.pelt(tm, Vector3(mid.x, hi - 0.62, mid.z) + side * (k - 1) * 0.85, rad_to_deg(atan2(-out.x, -out.z)), ["fur", "fur_dark", "fur_pale"][(k + biome) % 3], 1.25, rng)
	var la := turn + (tents + 0.5) * step
	_lookout(_at(cos(la) * 11.0, sin(la) * 11.0), rad_to_deg(-la) - 90.0)
	# sharpened stakes along the outer side
	for k in 22:
		if k in [7, 8, 9]:
			continue        # the way in
		var a := turn + TAU * 0.12 + (k + rng.randf_range(-0.25, 0.25)) * 0.155
		var r := 12.4 + rng.randf_range(-0.35, 0.35)
		var p := _at(cos(a) * r, sin(a) * r)
		var o := Vector3(cos(a), 0, sin(a))
		var l := rng.randf_range(1.6, 2.5)
		var tip := p + o * l * 0.42 + Vector3(rng.randfn(0, 0.1), l * 0.85, rng.randfn(0, 0.1))
		var w := rng.randf_range(0.07, 0.115)
		tm.tube([p - o * 0.2 - Vector3(0, 0.4, 0), p.lerp(tip, 0.5), p.lerp(tip, 0.84), tip], [w, w * 0.95, w * 0.85, 0.008], "pole_grey", 7)
		if k % 9 == 2:
			TownWares.skull(tm, tip - Vector3(0, 0.1, 0), rad_to_deg(atan2(o.x, o.z)), 1.1)


## Four crooked legs, cross-braced, a deck with a rail and a ladder up to it.
func _lookout(p: Vector3, yaw: float) -> void:
	const H := 4.4
	tm.push_at(Vector3(p.x, _span(p, 3.0, 3.0, yaw).x, p.z), yaw)
	fine.push(tm.xf)
	var legs := []
	for k in 4:
		var x := (k % 2) * 2.0 - 1.0
		var z := (k / 2) * 2.0 - 1.0
		var a := Vector3(x * 1.45, -0.3, z * 1.45)
		var b := Vector3(x * 0.98 + rng.randfn(0, 0.05), H + 1.35, z * 0.98 + rng.randfn(0, 0.05))
		legs.append([a, b])
		pole(a, b, 0.13, 0.09)
		pole_shape(a, b, 0.14)
	for e: Array in [[0, 1], [1, 3], [3, 2], [2, 0]]:
		var a: Array = legs[e[0]]
		var b: Array = legs[e[1]]
		var up := rng.randf() < 0.5
		pole((a[0] as Vector3).lerp(a[1], 0.12 if up else 0.62), (b[0] as Vector3).lerp(b[1], 0.62 if up else 0.12), 0.055, 0.045, "pole_grey", null, 6)
		for y: float in [0.76, 0.93]:
			if e[0] == 3 and y > 0.9:
				continue       # where the ladder comes over
			var q0 := (a[0] as Vector3).lerp(a[1], y)
			var q1 := (b[0] as Vector3).lerp(b[1], y)
			var d := (q1 - q0).normalized() * 0.18
			pole(q0 - d, q1 + d, 0.06, 0.05, "pole_grey", null, 6)
			lashing(q0, Vector3.UP, 0.12)
	_decking(-1.25, 1.25, H + 0.06, -1.3, 1.3)
	_box_shape(Vector3(0, H, 0), Vector3(2.5, 0.14, 2.6))
	ladder(Vector3(0.3, -0.3, 2.5), Vector3(0.3, H + 0.9, 1.25))
	# a scrap of roof
	pole(Vector3(-1.3, H + 1.95, -0.92), Vector3(1.3, H + 1.85, -0.92), 0.04, 0.035, "pole_grey", null, 6)
	for sx: float in [-1.0, 1.0]:
		pole(Vector3(sx * 0.98, H + 1.2, -0.95), Vector3(sx * 1.05, H + 2.05, -0.92), 0.05, 0.04, "pole_grey", null, 6)
	rag(Vector3(-1.2, H + 1.9, -0.9), Vector3(1.2, H + 1.8, -0.9), 1.1, "old_" + String(look[3]), 0.25)
	TownFurniture.lantern(tm, Vector3(0.9, H + 1.1, 1.1), "lantern", 1.0)
	fine.pop()
	tm.pop()


# --- Farmstead --------------------------------------------------------------------

## A lived-in croft: a cottage with rooms, a board barn with one door open, a
## kitchen garden, a hayrick, a paddock and a scarecrow that watches the road.
func _farmstead() -> void:
	var sites := BeyondSites.new()       # shares Millbrook's masonry, hay and cart
	sites.tm = tm
	sites.rng = rng
	var w := rng.randf_range(7.0, 8.2)
	var d := rng.randf_range(5.6, 6.4)
	var yaw := rng.randf_range(-20.0, 20.0)
	var p := Vector3(-5.0, 0, -2.0)
	var span := _span(p, w + 0.8, d + 0.8, yaw)
	p.y = span.y + 0.12
	sites._footing(p, yaw, w + 0.5, d + 0.5, p.y - span.x + 0.35)
	_houses.append({"name": "Cottage", "pos": p, "yaw": yaw, "w": w, "d": d, "floors": 1, "kind": "home", "trade_look": "croft",
		"wall": ["plaster", "plaster_ochre", "plaster_sage"][rng.randi() % 3], "upper": "plaster", "roof": look[2], "ivy": rng.randf() < 0.5,
		"flowers": true, "porch": rng.randf() < 0.5, "chimney": true, "door_x": rng.randf_range(-1.0, 1.0), "seed": rng.randi() % 100000, "title": ""})
	var turn := Basis(Vector3.UP, deg_to_rad(yaw))
	var door := p + turn * Vector3(0, 0, d * 0.5 + 0.9)
	sites._steps(door, yaw, p.y - _g(door.x, door.z))
	finds.append([p + turn * Vector3(w * 0.5 - 1.1, 0.1, -d * 0.5 + 1.1), yaw, "main"])
	var behind := p + turn * Vector3(-1.0, 0, -d * 0.5 - 1.1)
	finds.append([_at(behind.x, behind.z), yaw + 180.0, "hidden"])
	_barn(Vector3(8.5, 0, 4.0), -100.0 + rng.randf_range(-15.0, 15.0))
	# the garden: turned beds with rows in them, a fence round it
	for k in 4:
		var x := -11.5 + k * 1.7
		var pts := []
		for i in 7:
			pts.append(_at(x + rng.randfn(0, 0.04), 6.0 + i * 0.77, 0.02 if i in range(1, 6) else -0.14))
		tm.tube(pts, [0.12, 0.40, 0.45, 0.43, 0.46, 0.4, 0.12], "turned_soil", 9)
		for i in 7:
			tm.herb(["bush", "spikes", "bush", "flowers"][k], _at(x + rng.randfn(0, 0.07), 6.5 + i * 0.62, 0.4), rng.randf_range(0.35, 0.6), rng.randf() * TAU, TownMesh.Herbs.petal(rng))
	fence([Vector3(-13, 0, 5), Vector3(-13, 0, 8.4), Vector3(-13, 0, 11.8), Vector3(-9.6, 0, 12.1), Vector3(-6.2, 0, 11.9), Vector3(-4.9, 0, 8.6)], 0.1)
	_scarecrow(_at(-4.0, 13.6))
	finds.append([_at(-3.4, 14.3), 30.0, "small"])
	# the paddock
	fence([Vector3(-15, 0, -5), Vector3(-15.6, 0, -8.2), Vector3(-15.2, 0, -11.4), Vector3(-12.0, 0, -13.4), Vector3(-8.6, 0, -13.8), Vector3(-5.2, 0, -13.5), Vector3(-1.8, 0, -13.9), Vector3(1.6, 0, -13.2), Vector3(2.4, 0, -10.0)])
	sites._haystack(_at(4.6, -7.2, -0.04), rng)
	sites._cart(_at(1.8, 8.4, -0.04), rng.randf_range(10.0, 60.0))
	_chopping(_at(2.4, -1.4), 0.34)
	lantern_on(_at(3.9, 7.2), Vector3(-0.5, 0, 0.2), 2.8)      # between the house and the barn
	TownDetails.rain_barrel(tm, _at(4.4, -3.2))
	TownProps.well(tm, Vector3(1.6, 0.0, 3.2), func(x: float, z: float) -> float: return _g(x, z))
	_grow(p, 5.6, 10)


## A chopping block with the axe left in it and split wood thrown round.
func _chopping(block: Vector3, r: float) -> void:
	trunk(block - Vector3(0, 0.15, 0), block + Vector3(0, 0.55, 0), r, 0.95)
	pole_shape(block, block + Vector3(0, 0.55, 0), r)
	TownWares.axe(tm, block + Vector3(-0.42, 1.2, 0.03), 0.0, Vector3(0, 0, 214.0), 0.85)
	for k in 12:
		var q := _at(block.x + rng.randfn(0.4, 0.8), block.z + rng.randfn(0.2, 0.8), 0.09)
		pole(q, q + Vector3(rng.randfn(), 0.05, rng.randfn()).normalized() * 0.48, 0.085, 0.08, "bark", fine, 6)


func _barn(p: Vector3, yaw: float) -> void:
	const W := 8.6
	const D := 5.8
	const H := 3.3
	const RISE := 3.0
	var hw := W * 0.5
	var hd := D * 0.5
	var span := _span(p, W, D, yaw)
	p.y = span.y + 0.05
	var drop := p.y - span.x + 0.4
	tm.push_at(p, yaw)
	fine.push(tm.xf)
	for s: Array in [[Vector3(-hw, 0, -hd), Vector3(hw, 0, -hd)], [Vector3(hw, 0, hd), Vector3(-hw, 0, hd)], [Vector3(-hw, 0, hd - 0.2), Vector3(-hw, 0, -hd + 0.2)], [Vector3(hw, 0, -hd + 0.2), Vector3(hw, 0, hd - 0.2)]]:
		var a: Vector3 = s[0] - Vector3(0, drop, 0)
		lay((s[0] as Vector3).distance_to(s[1]), along(a, s[1]), 0.42, drop + (0.02 if a.z == hd else 0.4), [], {"key": "stone_warm_cut" if biome == B.VALE else "stone_cut", "course": 0.36, "foot": 0.0, "plinth": false, "solid": false})
	_box_shape(Vector3(0, -drop * 0.5, 0), Vector3(W, drop, D), "stone")
	# the frame
	for x: float in [-hw, -W * 0.17, W * 0.17, hw]:
		for z: float in [-hd, hd]:
			pole(Vector3(x, 0.1, z), Vector3(x + rng.randfn(0, 0.03), H + 0.1, z), 0.13, 0.12, "timber_old")
		pole(Vector3(x, H, -hd - 0.25), Vector3(x, H, hd + 0.25), 0.12, 0.11, "timber_old")
	for z: float in [-hd, hd]:
		pole(Vector3(-hw - 0.3, H + 0.1, z), Vector3(hw + 0.3, H + 0.08, z), 0.12, 0.11, "timber_old")
	var skin := "boards_barn" if biome == B.VALE else "boards_grey"
	boarding(-hw, hw, 0.35, H, -hd - 0.1, skin)
	boarding(-hw, -1.35, 0.05, H, hd + 0.1, skin)
	boarding(1.35, hw, 0.05, H, hd + 0.1, skin)
	boarding(-1.35, 1.35, 2.65, H, hd + 0.1, skin, [], 0.0)
	for sx: float in [-1.0, 1.0]:      # the gables
		tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
		boarding(-hd, hd, 0.35, func(z: float) -> float: return under_roof(z, D, H, RISE, 0.55), hw + 0.1, skin, [Rect2(-0.5, H + 0.5, 1.0, 1.0)] if sx > 0.0 else [])
		tm.pop()
	# doors: one swung wide, one shut
	for leaf in 2:
		var s := 1.0 if leaf == 0 else -1.0
		tm.push(Transform3D(Basis(Vector3.UP, -1.9 if leaf == 0 else 0.0), Vector3(-1.35 * s, 0.08, hd + 0.18)))
		boarding(minf(0.0, s * 1.32), maxf(0.0, s * 1.32), 0.0, 2.72, 0.0, "boards", [], 0.0)
		for y: float in [0.35, 2.3]:
			board(Vector3(0, y, 0.05), Vector3(s * 1.3, y, 0.05), 0.17, 0.05, Vector3(0, 0, 1), "timber_old")
		board(Vector3(0, 0.45, 0.05), Vector3(s * 1.3, 2.2, 0.05), 0.15, 0.045, Vector3(0, 0, 1), "timber_old")
		tm.pop()
	roof(W, D, H, RISE, 0.55, look[2])
	for sx: float in [-1.0, 1.0]:      # the carpenter's beasts on the gables, one lost its horns
		Street._beast_head(tm, Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3(sx * (hw + 0.45), H + RISE + 0.12, 0)), 0.75, "timber_old", 0 if sx > 0.0 else 1)
	if biome in GREEN:
		for k in 7:
			tm.herb("ivy", Vector3(-hw - 0.16, rng.randf_range(0.0, 2.4), rng.randf_range(-hd, hd * 0.4)), rng.randf_range(0.8, 1.5), -PI * 0.5)
	# inside: straw, a stall, tools
	tm.box(Vector3(0, -0.02, 0), Vector3(W - 0.3, 0.12, D - 0.3), "straw", Vector3.ZERO, true)
	TownDetails.hay(tm, Vector3(-3.0, 0.05, -1.6), Vector3(1, 0, 0), rng)
	pole(Vector3(1.4, 0.0, -hd), Vector3(1.4, 1.5, 0.2), 0.07, 0.06)
	pole(Vector3(1.4, 0.75, -hd), Vector3(1.4, 0.8, 0.3), 0.06, 0.05)
	pole(Vector3(1.4, 0.0, 0.2), Vector3(1.4, 1.6, 0.2), 0.08, 0.07)
	TownWares.wheelbarrow(fine, Vector3(2.8, 0.06, 1.0), 30.0)
	TownWares.pitchfork(fine, Vector3(-1.9, 0.05, 2.3), 200.0)
	for s: Array in [[Vector3(0, H * 0.5, -hd), Vector3(W, H, 0.3)], [Vector3(-hw, H * 0.5, 0), Vector3(0.3, H, D)], [Vector3(hw, H * 0.5, 0), Vector3(0.3, H, D)],
			[Vector3(-hw * 0.5 - 0.67, H * 0.5, hd), Vector3(hw - 1.35, H, 0.3)], [Vector3(hw * 0.5, H * 0.5, hd), Vector3(hw, H, 0.3)]]:
		_box_shape(s[0], s[1])
	finds.append([tm.xf * Vector3(3.3, 0.05, -2.0), yaw, "small"])
	fine.pop()
	tm.pop()


func _scarecrow(p: Vector3) -> void:
	var cloth := "old_" + String(look[3])
	pole(p - Vector3(0, 0.4, 0), p + Vector3(0.08, 2.0, 0.02), 0.055, 0.05, "pole_grey", null, 6)
	var sh := p + Vector3(0.05, 1.5, 0)
	pole(sh - Vector3(0.95, 0.12, 0), sh + Vector3(0.95, 0.06, 0), 0.04, 0.03, "pole_grey", null, 6)
	# an old coat stuffed with straw: sagging sleeves, a ragged hem, a rope for a belt
	tm.lathe(sh + Vector3(0, -0.72, 0.01), [Vector2(0.30, 0.0), Vector2(0.26, 0.13), Vector2(0.21, 0.26), Vector2(0.245, 0.34), Vector2(0.27, 0.5),
		Vector2(0.24, 0.66), Vector2(0.15, 0.77), Vector2(0.075, 0.83)], 13, cloth, Vector3(rng.randfn(0, 0.05), 0, 0.06))
	fine.tube([sh + Vector3(-0.2, -0.46, 0.02), sh + Vector3(-0.1, -0.48, 0.2), sh + Vector3(0.12, -0.47, 0.2), sh + Vector3(0.21, -0.44, 0.02), sh + Vector3(0.1, -0.46, -0.19), sh + Vector3(-0.12, -0.45, -0.18), sh + Vector3(-0.2, -0.46, 0.02)],
		[0.016, 0.016, 0.018, 0.016, 0.016, 0.016, 0.016], "rope", 5)
	for sx: float in [-1.0, 1.0]:
		var hand := sh + Vector3(sx * 0.88, 0.05 * sx - 0.02, 0)
		tm.tube([sh + Vector3(sx * 0.12, 0.0, 0), sh + Vector3(sx * 0.4, -0.05, 0.01), sh + Vector3(sx * 0.65, -0.07, 0.02), hand], [0.13, 0.125, 0.10, 0.115], cloth, 9)
		for k in 9:      # straw for hands, and more of it slipping out at the hem
			fine.tube([hand - Vector3(sx * 0.06, 0, 0), hand + Vector3(sx * rng.randf_range(0.12, 0.26), rng.randfn(-0.07, 0.06), rng.randfn(0, 0.06))], [0.013, 0.004], "straw", 4)
			var a := rng.randf() * TAU
			var hem := sh + Vector3(cos(a) * 0.24, -0.62, sin(a) * 0.24)
			fine.tube([hem, hem + Vector3(cos(a) * 0.07, rng.randf_range(-0.3, -0.12), sin(a) * 0.07)], [0.012, 0.004], "straw", 4)
	rag(sh + Vector3(-0.2, -0.05, 0.24), sh + Vector3(0.16, -0.02, 0.24), 0.3, "old_cloth_red" if cloth != "old_cloth_red" else "sackcloth", 0.02)
	# the head: a sack tied off at the neck, lumpy, slumped to one side
	var hd := p + Vector3(0.06, 1.84, 0.02)
	tm.lathe(hd, [Vector2(0.13, -0.07), Vector2(0.06, 0.0), Vector2(0.125, 0.06), Vector2(0.175, 0.15), Vector2(0.18, 0.24), Vector2(0.15, 0.33), Vector2(0.08, 0.39), Vector2(0.0, 0.41)], 11, "old_cloth_cream", Vector3(0.06, 0, -0.1))
	fine.tube([hd + Vector3(-0.07, 0, 0.03), hd + Vector3(0.0, -0.01, 0.075), hd + Vector3(0.07, 0, 0.03), hd + Vector3(0.05, 0.0, -0.05), hd + Vector3(-0.05, 0, -0.05), hd + Vector3(-0.07, 0, 0.03)], [0.012, 0.014, 0.012, 0.012, 0.012, 0.012], "rope", 5)
	for sx: float in [-1.0, 1.0]:      # button eyes, sewn on crooked
		var eye := hd + Vector3(0.03 + sx * 0.068, 0.22 + sx * 0.012, 0.185)
		fine.blob(eye, Vector3(0.028, 0.028, 0.009), "ink" if sx < 0.0 else "copper", 9, 4)
		for t: float in [-1.0, 1.0]:
			fine.tube([eye + Vector3(-0.016, -0.016 * t, 0.009), eye + Vector3(0.016, 0.016 * t, 0.009)], [0.004, 0.004], "rope", 3)
	var mouth: Array = []
	for k in 6:      # a mouth of long stitches
		mouth.append(hd + Vector3(-0.055 + k * 0.034, 0.125 - 0.018 * sin(k * 0.63), 0.176))
	fine.tube(mouth, [0.005, 0.005, 0.005, 0.005, 0.005, 0.005], "ink", 4)
	for m: Vector3 in mouth:
		fine.tube([m + Vector3(0.004, 0.018, 0.0), m + Vector3(-0.004, -0.018, 0.0)], [0.004, 0.004], "ink", 3)
	for k in 14:     # straw hair from under the hat
		var a := rng.randf_range(-0.3, PI + 0.3) * -1.0
		var q := hd + Vector3(0.03 + cos(a) * 0.15, 0.31, sin(a) * 0.15)
		fine.tube([q, q + Vector3(cos(a) * 0.05, rng.randf_range(-0.16, -0.05), sin(a) * 0.05)], [0.011, 0.004], "straw", 4)
	tm.lathe(hd + Vector3(0.035, 0.32, 0), [Vector2(0, 0.0), Vector2(0.2, -0.01), Vector2(0.33, -0.06), Vector2(0.345, -0.045), Vector2(0.17, 0.045), Vector2(0.155, 0.16), Vector2(0.10, 0.28), Vector2(0.03, 0.33), Vector2(0, 0.31)], 14, "straw", Vector3(0.13, 0, -0.12))


# --- Lumber camp ------------------------------------------------------------------

## A notched-log cabin, felled trunks in stacks, a log on trestles with the
## saw still in the cut, stumps all round.
func _lumber_camp() -> void:
	_cabin(Vector3(-6.5, 0, 4.0), 15.0 + rng.randf_range(-20.0, 20.0))
	for pile in 2:
		var c := Vector3(4.6 + pile * 4.6, 0, -3.5 - pile * 2.4)
		var yaw := rng.randf_range(-20, 20)
		c.y = _span(c, 3.0, 6.0, yaw).x + 0.1
		tm.push_at(c, yaw)
		var rows := [4, 3, 2] if pile == 0 else [3, 2]
		var r := 0.36
		for j in rows.size():
			for k in rows[j]:
				var x: float = (k - (rows[j] - 1) * 0.5) * r * 2.06
				var y := r + j * r * 1.76
				var o := rng.randf_range(-0.45, 0.45)
				trunk(Vector3(x, y, -2.9 + o), Vector3(x + rng.randfn(0, 0.03), y, 2.9 + o), r * rng.randf_range(0.88, 1.02), 0.88)
		for z: float in [-1.8, 1.8]:      # stakes that hold it
			for sx: float in [-1.0, 1.0]:
				var x: float = sx * (rows[0] * r + 0.1)
				pole(Vector3(x, -0.6, z), Vector3(x + sx * 0.1, 1.5, z), 0.07, 0.055, "pole_grey", null, 6)
		_box_shape(Vector3(0, rows.size() * 0.33, 0), Vector3(rows[0] * r * 2.0, rows.size() * 0.66, 6.0))
		if pile == 1:
			finds.append([tm.xf * Vector3(0.0, 0.05, -4.0), yaw + 180.0, "hidden"])
		tm.pop()
	# stumps, and the tops they left lying
	for k in 11:
		var a := rng.randf() * TAU
		var r := rng.randf_range(10.0, 16.0)
		_stump(_at(cos(a) * r, sin(a) * r), rng.randf_range(0.32, 0.6))
	for k in 2:
		var a := 1.1 + k * 3.4
		var p := _at(cos(a) * 12.0, sin(a) * 12.0, 0.3)
		var e := _at(p.x + rng.randf_range(-5, 5), p.z + rng.randf_range(3, 6), 0.35)
		trunk(p, e, 0.3, 0.6)
		pole_shape(p, e, 0.28)
		for i in 4:
			var q := p.lerp(e, 0.4 + i * 0.16)
			pole(q, q + Vector3(rng.randfn(0, 0.6), rng.randf_range(0.5, 1.3), rng.randfn(0, 0.6)), 0.07, 0.03, "bark", null, 6, 0.2)
	_chopping(_at(1.4, 3.4), 0.44)
	TownDetails.woodpile(tm, _at(3.2, 5.6), Vector3(-0.4, 0, -1).normalized(), rng)
	# a log up on trestles, half ripped into planks
	var c := _at(-0.5, -6.0)
	tm.push(Transform3D(_lie(c, 0.6) * Basis(Vector3.UP, 0.3), c))
	fine.push(tm.xf)
	for sx: float in [-1.35, 1.35]:
		for sz: float in [-1.0, 1.0]:
			pole(Vector3(sx, -0.25, sz * 0.75), Vector3(sx, 1.35, -sz * 0.22), 0.075, 0.06, "pole_grey", null, 7)
		lashing(Vector3(sx, 1.08, 0), Vector3.UP, 0.13)
	trunk(Vector3(-2.4, 1.42, 0), Vector3(2.4, 1.42, 0), 0.3, 0.94)
	pole_shape(Vector3(-2.4, 1.42, 0), Vector3(2.4, 1.42, 0), 0.32)
	tm.box(Vector3(0.72, 1.55, 0), Vector3(0.17, 2.0, 0.014), "iron", Vector3(0, 0, -2), false)     # the long saw in its kerf
	for y: float in [0.53, 2.57]:
		pole(Vector3(0.45, y, 0), Vector3(1.0, y, 0), 0.024, 0.024, "pole_grey", null, 6, 0.0)
	for k in 9:       # sawdust, trodden about
		var a := k * 2.4
		tm.blob(Vector3(0.65 + cos(a) * 0.09 * k, -0.02, sin(a) * 0.07 * k), Vector3(0.42 - k * 0.025, 0.13 - k * 0.008, 0.34 - k * 0.02), "wood", 10, 4)
	for k in 5:
		board(Vector3(-2.2 + rng.randfn(0, 0.1), 0.05 + k * 0.055, 1.5 + rng.randfn(0, 0.05)), Vector3(1.9 + rng.randfn(0, 0.15), 0.06 + k * 0.055, 1.5 + rng.randfn(0, 0.08)), 0.34, 0.05, Vector3.UP, "boards")
	fine.pop()
	tm.pop()
	campfire(_at(-1.4, -0.6))
	log_seat(_at(-3.6, -1.0), 1.4)
	log_seat(_at(-0.4, 1.7), 0.2, 1.4)
	finds.append([_at(-3.9, 0.4), 60.0, "small"])
	lantern_on(_at(-2.2, 2.4), Vector3(0.5, 0, 0.3), 2.9)


func _stump(p: Vector3, r: float) -> void:
	const SIDES := 14
	var h := rng.randf_range(0.35, 0.75)
	var pts := []
	var ph := rng.randf() * TAU
	for row: Array in [[-0.35, 1.75], [0.0, 1.4], [0.16, 1.1], [h, 1.0]]:
		var ring := []
		for k in SIDES + 1:
			var a := TAU * k / SIDES
			var flare: float = 1.0 + (float(row[1]) - 1.0) * (0.6 + 0.9 * maxf(0.0, sin(a * 4.0 + ph)))
			ring.append(p + Vector3(cos(a) * r * flare, float(row[0]) + (0.06 * sin(a + ph) if row[1] == 1.0 else 0.0), sin(a) * r * flare))
		pts.append(ring)
	var u := TAU * r / SIDES
	for j in 3:
		for k in SIDES:
			var q := [pts[j][k], pts[j][k + 1], pts[j + 1][k + 1], pts[j + 1][k]]
			var n0 := (((q[0] as Vector3) - p) * Vector3(1, 0, 1)).normalized()
			var n1 := (((q[1] as Vector3) - p) * Vector3(1, 0, 1)).normalized()
			tm.quad(q[0], q[1], q[2], q[3], "great_bark", [Vector2(k * u, j * 0.3), Vector2((k + 1) * u, j * 0.3), Vector2((k + 1) * u, (j + 1) * 0.3), Vector2(k * u, (j + 1) * 0.3)], [n0, n1, n1, n0])
	var mid := p + Vector3(0, h + 0.02, 0)
	for k in SIDES:
		var a: Vector3 = pts[3][k]
		var b: Vector3 = pts[3][k + 1]
		tm.tri(mid, a, b, "log", [Vector2.ZERO, Vector2(a.x - p.x, a.z - p.z), Vector2(b.x - p.x, b.z - p.z)], [Vector3.UP, Vector3.UP, Vector3.UP])
	# the splinter where it tore
	board(mid + Vector3(r * 0.5, -0.1, 0), mid + Vector3(r * 0.55, rng.randf_range(0.12, 0.3), 0.03), r * 0.7, 0.05, Vector3.RIGHT, "timber_old")
	pole_shape(p, p + Vector3(0, h, 0), r * 1.1)


func _cabin(p: Vector3, yaw: float) -> void:
	const W := 5.6
	const D := 4.6
	const R := 0.17
	const OVER := 0.55
	const RISE := 2.0
	var hw := W * 0.5
	var hd := D * 0.5
	var span := _span(p, W + 0.6, D + 0.6, yaw)
	p.y = span.y + 0.2
	tm.push_at(p, yaw)
	fine.push(tm.xf)
	var drop := p.y - span.x + 0.3
	for k in 14:       # boulders under the sills
		var a := k * TAU / 14.0
		loose(tm.xf * Vector3(clampf(cos(a) * 9.0, -hw, hw), -drop * 0.5, clampf(sin(a) * 9.0, -hd, hd)), Vector3(0.5, drop * 0.62 + 0.1, 0.42), 1, BeyondRocks.Cut.WORN)
	for j in 8:
		var y := R + j * R * 1.86
		for s in 4:
			var front := s % 2 == 0
			var l := (W if front else D) * 0.5 + rng.randf_range(0.22, 0.42)
			var z := (D if front else W) * 0.5
			var runs := [[-l, l]]
			if s == 0 and y < 2.05:
				runs = [[-l, -0.55], [0.55, l]]
			elif s == 1 and j in [3, 4, 5]:
				runs = [[-l, -0.45], [0.45, l]]
			tm.push(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(0, y + (0.0 if front else R * 0.93), 0)))
			for run: Array in runs:
				var r := R * rng.randf_range(0.93, 1.07)
				pole(Vector3(run[0], 0, z), Vector3(run[1], rng.randfn(0, 0.012), z), r, r * rng.randf_range(0.9, 1.0), "great_bark" if j < 2 or (j + s) % 6 == 0 else "pole_grey", null, 9, 0.006)
			tm.pop()
	var h := 8.0 * R * 1.86 + R
	# frame for the door, which stands ajar
	for sx: float in [-1.0, 1.0]:
		board(Vector3(sx * 0.6, 0.0, hd), Vector3(sx * 0.6, 2.2, hd), 0.16, 0.42, Vector3(0, 0, 1), "timber_old")
	board(Vector3(-0.85, 2.22, hd), Vector3(0.85, 2.25, hd), 0.2, 0.42, Vector3(0, 0, 1), "timber_old")
	tm.push(Transform3D(Basis(Vector3.UP, -1.75), Vector3(-0.52, 0.05, hd + 0.2)))
	boarding(0.0, 1.05, 0.0, 2.1, 0.0, "boards", [], 0.0)
	for y: float in [0.4, 1.7]:
		board(Vector3(0, y, 0.05), Vector3(1.0, y, 0.05), 0.15, 0.05, Vector3(0, 0, 1), "timber_old")
	tm.pop()
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
		boarding(-hd, hd, h - 0.1, func(z: float) -> float: return under_roof(z, D, h, RISE, OVER), hw, "boards_grey")
		tm.pop()
	roof(W, D, h, RISE, OVER, look[2])
	tm.box(Vector3(0, -0.03, 0), Vector3(W - 0.2, 0.14, D - 0.2), "boards", Vector3.ZERO, true)
	# a chimney of field stones against the gable
	for j in 13:
		for k in 5:
			var a := k * TAU / 5.0 + j * 0.6
			var r := lerpf(0.62, 0.36, smoothstep(2.0, 7.0, float(j)))
			loose(tm.xf * Vector3(-hw - 0.62 + cos(a) * r, 0.05 + j * 0.36, sin(a) * r), Vector3(0.34, 0.22, 0.32), 1, BeyondRocks.Cut.WORN)
	TownFurniture.bed(fine, Vector3(-hw + 0.9, 0.05, -hd + 1.3), 0.0, "rug_green")
	TownFurniture.table(fine, Vector3(1.2, 0.05, -1.0), 10.0, Vector2(1.3, 0.8), false, rng)
	TownFurniture.stool(fine, Vector3(0.4, 0.05, -0.2))
	TownWares.antlers(tm, Vector3(0, h + 0.2, hd + OVER * 0.4), 0.0)
	for s: Array in [[Vector3(0, h * 0.5, -hd), Vector3(W, h, 0.35)], [Vector3(-hw, h * 0.5, 0), Vector3(0.35, h, D)], [Vector3(hw, h * 0.5, 0), Vector3(0.35, h, D)],
			[Vector3(-hw * 0.5 - 0.27, h * 0.5, hd), Vector3(hw - 0.55, h, 0.35)], [Vector3(hw * 0.5 + 0.27, h * 0.5, hd), Vector3(hw - 0.55, h, 0.35)]]:
		_box_shape(s[0], s[1])
	loose(tm.xf * Vector3(0.1, -0.12, hd + 0.75), Vector3(0.8, 0.22, 0.5), 2, BeyondRocks.Cut.SLAB)      # the doorstep
	finds.append([tm.xf * Vector3(2.0, 0.05, 1.3), yaw - 90.0, "main"])
	finds.append([tm.xf * Vector3(-hw + 1.9, 0.05, -hd + 0.6), yaw, "small"])
	fine.pop()
	tm.pop()


# --- Cairns -----------------------------------------------------------------------

## Balanced stones on a bare height, and lines of prayer flags snapping
## between leaning poles.
func _cairns() -> void:
	var n := rng.randi_range(7, 10)
	for k in n:
		var a := TAU * k / n + rng.randf_range(-0.3, 0.3)
		var r := rng.randf_range(2.6, 9.0)
		var p := _at(cos(a) * r, sin(a) * r)
		var count := rng.randi_range(4, 8)
		var size := rng.randf_range(0.6, 1.05) * (1.4 if k == 0 else 1.0)
		stack(p, size, count)
		for q in 5:
			var b := rng.randf() * TAU
			loose(_at(p.x + cos(b) * size * 1.3, p.z + sin(b) * size * 1.3, 0.02), Vector3.ONE * rng.randf_range(0.1, 0.26), 1, BeyondRocks.Cut.WORN)
		var beyond_it := Vector3(cos(a), 0, sin(a)) * (r + size * 1.3 + 0.4)
		if k == 0:
			finds.append([_at(cos(a) * (r - size - 0.7), sin(a) * (r - size - 0.7)), rad_to_deg(atan2(-cos(a), -sin(a))), "main"])
		elif k == 2:
			finds.append([_at(beyond_it.x, beyond_it.z), 90.0 - rad_to_deg(a), "hidden"])
		elif k == 4:
			finds.append([_at(beyond_it.x, beyond_it.z), 90.0 - rad_to_deg(a), "small"])
	# flags: three poles, two sagging lines
	var turn := rng.randf() * TAU
	var heads := []
	for k in 3:
		var a := turn + (k - 1) * 1.15
		var p := _at(cos(a) * 7.0, sin(a) * 7.0)
		var top := p + Vector3(rng.randfn(0, 0.25), rng.randf_range(3.6, 4.8), rng.randfn(0, 0.25))
		pole(p - Vector3(0, 0.5, 0), top, 0.09, 0.05)
		pole_shape(p, top, 0.12)
		for q in 6:
			var b := q * TAU / 6.0
			loose(p + Vector3(cos(b) * 0.3, 0.06, sin(b) * 0.3), Vector3.ONE * rng.randf_range(0.18, 0.28), 1, BeyondRocks.Cut.WORN)
		heads.append(top - Vector3(0, 0.12, 0))
	for line in 2:
		var a: Vector3 = heads[line]
		var b: Vector3 = heads[line + 1]
		# rags, woven pennants or charms of straw and feather: each line by another hand
		Street.string_over(fine, a, b, line + rng.randi() % 3, rng.randf_range(0.8, 1.3))
	# and from the third pole three long strips of thin cloth, each frayed its own way by the wind
	var last: Vector3 = heads[2]
	var blow := Vector3(cos(turn + 2.2), 0, sin(turn + 2.2))
	for k in 3:
		var gust := blow.rotated(Vector3.UP, [0.0, 0.75, -0.6][k])
		var wide := Vector3(-gust.z, 0, gust.x)
		var long: float = [2.7, 1.9, 1.35][k]
		var ph := rng.randf() * TAU
		var tear := []
		for i in 9:
			tear.append(rng.randf_range(0.62, 0.86) if i % 2 else rng.randf_range(0.88, 1.0))
		var from: Vector3 = last - Vector3(0, 0.42 * k, 0) + gust * 0.05
		J.cloth(tm, 8, 11, ["cloth_cream", "cloth_rust", "cloth_oat"][k], 0, Vector2(0.34, long), func(u: float, v: float) -> Vector3:
			var t: float = v * lerpf(1.0, tear[roundi(u * 8.0)], smoothstep(0.6, 1.0, v))      # torn at the end
			var across := (u - 0.5) * lerpf(0.10, 0.36, smoothstep(0.0, 0.3, t))      # gathered where it is tied
			var fold := 0.035 * sin(u * 15.0 + ph + t * 2.5) + 0.09 * t * sin(t * 6.5 + ph)
			return from + gust * long * (0.62 * t * t + 0.16 * t + fold * 0.5) + wide * (across + fold) - Vector3(0, long * 0.78 * t * (1.0 - 0.22 * t), 0) + Vector3(0, 0.05 * sin(u * 9.0 + ph) * t, 0))
	_grow(Vector3.ZERO, 8.0, 8)


# --- Dig site ---------------------------------------------------------------------

## A shaft under a braced headframe, its bucket hanging over the dark, rails
## running out to the spoil heap where a cart went over the end.
func _dig_site() -> void:
	const H := 7.2
	var span := _span(Vector3.ZERO, 4.4, 4.4)
	var c := Vector3(0, span.y, 0)
	# the collar: squared logs, crossed at the corners, round the dark
	for j in 3 + int((c.y - span.x) / 0.34):
		for s in 4:
			tm.push(Transform3D(Basis(Vector3.UP, s * PI * 0.5), Vector3(0, c.y + 0.62 - j * 0.34 + (0.17 if s % 2 else 0.0), 0)))
			pole(Vector3(-1.95 + rng.randfn(0, 0.06), 0, 1.5), Vector3(1.95 + rng.randfn(0, 0.06), 0, 1.5), 0.18, 0.17, "timber_old", null, 8, 0.01)
			tm.pop()
	tm.box(c + Vector3(0, 0.12, 0), Vector3(2.9, 0.04, 2.9), "void", Vector3.ZERO, false)
	for s in 4:
		var turn := Basis(Vector3.UP, s * PI * 0.5)
		_box_shape(c + turn * Vector3(0, 0.1, 1.5), Vector3(3.6, 1.6, 0.4), "wood", turn)
	_box_shape(c + Vector3(0, 0.1, 0), Vector3(3.0, 0.5, 3.0))
	# the headframe
	var legs := []
	for k in 4:
		var sx := (k % 2) * 2.0 - 1.0
		var sz := (k / 2) * 2.0 - 1.0
		var f := _at(sx * 2.7, sz * 2.7, -0.3)
		var top := c + Vector3(sx * 0.75, H, sz * 0.6)
		legs.append([f, top])
		pole(f, top, 0.2, 0.15, "timber_old", null, 9, 0.01)
		pole_shape(f, top, 0.2)
	for e: Array in [[0, 1], [1, 3], [3, 2], [2, 0]]:
		var a0: Vector3 = legs[e[0]][0]
		var a1: Vector3 = legs[e[0]][1]
		var b0: Vector3 = legs[e[1]][0]
		var b1: Vector3 = legs[e[1]][1]
		for t: float in [0.36, 0.7]:
			var a := a0.lerp(a1, t)
			var b := b0.lerp(b1, t)
			var o := (b - a).normalized() * 0.25
			pole(a - o, b + o, 0.1, 0.09, "timber_old", null, 7, 0.01)
			lashing(a, a1 - a0, 0.2)
		var up: bool = e[0] < e[1]
		pole(a0.lerp(a1, 0.36 if up else 0.7), b0.lerp(b1, 0.7 if up else 0.36), 0.075, 0.07, "timber_old", null, 7)
	for sz: float in [-0.6, 0.6]:
		pole(c + Vector3(-1.2, H + 0.05, sz), c + Vector3(1.2, H + 0.05, sz), 0.15, 0.14, "timber_old", null, 8, 0.01)
		board(c + Vector3(0, H + 0.1, sz), c + Vector3(0, H + 1.0, sz), 0.3, 0.12, Vector3(0, 0, 1), "timber_old")
	# the wheel, its rope down to a bucket and over to the windlass
	_wheel(c + Vector3(0, H + 0.75, 0), 0.85)
	pole(c + Vector3(0, H + 0.75, -0.75), c + Vector3(0, H + 0.75, 0.75), 0.06, 0.06, "iron", null, 7, 0.0)
	var hang := c + Vector3(0.78, 1.95, 0)
	tm.tube([c + Vector3(0.83, H + 0.75, 0), c + Vector3(0.8, H * 0.6, 0), hang], [0.028, 0.028, 0.028], "rope", 5)
	tm.lathe(hang + Vector3(0, -0.85, 0), [Vector2(0, 0), Vector2(0.3, 0), Vector2(0.38, 0.5), Vector2(0.34, 0.5), Vector2(0.27, 0.06), Vector2(0, 0.06)], 14, "wood")
	for h: float in [0.08, 0.4]:
		tm.lathe(hang + Vector3(0, -0.85 + h, 0), [Vector2(0.31 + h * 0.13, 0), Vector2(0.34 + h * 0.13, 0), Vector2(0.345 + h * 0.13, 0.05), Vector2(0.315 + h * 0.13, 0.05)], 14, "iron")
	tm.tube([hang + Vector3(-0.35, -0.38, 0), hang + Vector3(-0.2, -0.05, 0), hang, hang + Vector3(0.2, -0.05, 0), hang + Vector3(0.35, -0.38, 0)], [0.015, 0.015, 0.02, 0.015, 0.015], "iron", 5)
	_windlass(_at(-5.2, 0.0), c + Vector3(-0.83, H + 0.75, 0))
	# rails to the spoil heap
	var from := Vector3(0, 0, 2.6)
	var to := Vector3(1.2, 0, 14.0)
	var ways := [[], []]
	for k in 12:
		var t := k / 11.0
		var p := from.lerp(to, t) + Vector3(sin(t * 3.0) * 0.8, 0, 0)
		p.y = _g(p.x, p.z) + 0.1 + 0.35 * (1.0 - smoothstep(0.0, 0.15, t))
		if k < 11:
			pole(p + Vector3(-0.75, -0.02, rng.randfn(0, 0.08)), p + Vector3(0.75, -0.02, rng.randfn(0, 0.08)), 0.1, 0.09, "timber_old", null, 6)
		for s in 2:
			ways[s].append(p + Vector3((s * 2 - 1) * 0.45, 0.13 if k < 11 else -0.1, 0))
	for w: Array in ways:
		tm.tube(w, w.map(func(_p: Vector3) -> float: return 0.04), "iron", 5)
	var heap := _at(to.x + 0.4, to.z + 3.6)
	for k in 34:
		var a := rng.randf() * TAU
		var r := 3.6 * sqrt(rng.randf())
		var s := rng.randf_range(0.25, 0.75)
		loose(_at(heap.x + cos(a) * r, heap.z + sin(a) * r * 0.8, 1.7 * maxf(0.0, 1.0 - r / 3.9)), Vector3(s, s * 0.8, s * 0.9), 1)
	for k in 3:
		loose(_at(heap.x + (k - 1) * 1.6, heap.z, 0.1), Vector3(2.1, 1.35, 1.8) * rng.randf_range(0.8, 1.05), 2, BeyondRocks.Cut.WORN, true)
	_mine_cart(Transform3D(Basis.from_euler(Vector3(0.75, 0.5, 0.5)), _at(to.x + 0.5, to.z + 0.7, 0.55)), true)
	var run: Vector3 = (ways[0][4] as Vector3) - ways[0][3]
	_mine_cart(Transform3D(Basis.looking_at(run.normalized()), ((ways[0][3] as Vector3) + ways[1][3]) * 0.5 + Vector3(0, 0.04, 0)), false)
	_shed(Vector3(-7.4, 0, -5.4), 30.0)
	# ore they sorted, tools they dropped
	var ore: String = {B.ASHEN: "crystal_ember", B.BADLANDS: "crystal_teal"}.get(biome, "crystal_blue")
	for k in 7:
		var s := rng.randf_range(0.12, 0.3)
		var q := _at(4.6 + rng.randfn(0, 0.5), 3.4 + rng.randfn(0, 0.5), 0.05)
		loose(q, Vector3(s, s, s), 1)
		if k % 2 == 0:
			TownWares.crystal_cluster(tm, q + Vector3(0, s * 0.5, 0), rng, 0.8, ore)
	TownFurniture.crate(tm, _at(5.7, 2.6), 0.7, 14.0)
	TownFurniture.crate(tm, _at(5.5, 4.4), 0.8, -20.0)
	TownWares.pickaxe(tm, _at(4.9, 2.7, 0.03), 40.0, Vector3(0, 0, 22))
	TownWares.wheelbarrow(tm, _at(3.4, 5.4), 210.0, "coal")
	TownWares.rope_coil(fine, _at(-3.9, 1.7), 0.26, 5)
	lantern_on(_at(3.8, -3.6), Vector3(-0.6, 0, 0.3), 3.1)
	finds.append([_at(4.2, 1.6), 90.0, "small"])
	finds.append([_at(heap.x + 1.0, heap.z + 4.0), 0.0, "hidden"])


func _windlass(p: Vector3, rope_from: Vector3) -> void:
	tm.tube([rope_from, p + Vector3(0.12, 1.15, 0)], [0.028, 0.028], "rope", 5)
	for sz: float in [-1.0, 1.0]:
		for sx: float in [-1.0, 1.0]:
			pole(p + Vector3(sx * 0.6, -0.25, sz * 0.95), p + Vector3(-sx * 0.1, 1.3, sz * 0.85), 0.09, 0.075, "timber_old", null, 7)
		pole(p + Vector3(0, 1.0, sz * 1.2), p + Vector3(0.35 * sz, 1.3, sz * 1.2), 0.03, 0.03, "iron", null, 6, 0.0)
		pole(p + Vector3(0.35 * sz, 1.3, sz * 1.2), p + Vector3(0.35 * sz, 1.3, sz * 1.5), 0.03, 0.03, "pole_grey", null, 6, 0.0)
	pole(p + Vector3(0, 1.0, -1.25), p + Vector3(0, 1.0, 1.25), 0.06, 0.06, "iron", null, 7, 0.0)
	pole(p + Vector3(0, 1.0, -0.75), p + Vector3(0, 1.0, 0.75), 0.17, 0.17, "timber_old", null, 10, 0.0)
	var coil := []
	var rad := []
	for i in 65:
		coil.append(p + Vector3(cos(i * TAU / 8.0) * 0.2, 1.0 + sin(i * TAU / 8.0) * 0.2, -0.4 + i * 0.0085))
		rad.append(0.03)
	fine.tube(coil, rad, "rope", 4)
	pole_shape(p + Vector3(0, 0.6, -1.0), p + Vector3(0, 0.6, 1.0), 0.6)


func _wheel(p: Vector3, r: float) -> void:
	tm.push(Transform3D(Basis(), p))
	var rim := []
	var rad := []
	for k in 21:
		var a := k * TAU / 20.0
		rim.append(Vector3(cos(a) * r, sin(a) * r, 0))
		rad.append(0.05)
	tm.tube(rim, rad, "iron", 6)
	for sz: float in [-0.055, 0.055]:
		tm.tube(rim.map(func(q: Vector3) -> Vector3: return q * 1.06 + Vector3(0, 0, sz)), rad.map(func(_x: float) -> float: return 0.022), "iron", 5)
	for k in 6:
		var a := k * TAU / 6.0
		tm.tube([Vector3.ZERO, Vector3(cos(a) * r, sin(a) * r, 0)], [0.035, 0.026], "iron", 6)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO))
	tm.cyl(Vector3(0, -0.1, 0), 0.11, 0.2, "iron", 10)
	tm.pop()
	tm.pop()


## A tub of planks and iron straps on four small wheels, running along z.
func _mine_cart(xf: Transform3D, tipped: bool) -> void:
	const HX := 0.55
	const HZ := 0.85
	tm.push(xf)
	for s in 4:
		var side := s % 2 == 0
		var half := HZ if side else HX
		var off := HX if side else HZ
		tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5 + s * PI * 0.5), Vector3.ZERO))
		for k in 4:
			var l := half * (0.84 + k * 0.07)
			var z := off * (0.82 + k * 0.07)
			board(Vector3(-l, 0.42 + k * 0.2, z), Vector3(l, 0.42 + k * 0.2, z), 0.21, 0.05, Vector3(0, 0.25, 1).normalized(), "boards")
		for x: float in [-0.55, 0.55]:
			tm.tube([Vector3(x * half, 0.3, off * 0.84), Vector3(x * half, 1.12, off * 1.13)], [0.028, 0.028], "iron", 5)
		tm.tube([Vector3(-half * 1.08, 1.14, off * 1.08), Vector3(half * 1.08, 1.14, off * 1.08)], [0.035, 0.035], "iron", 6)
		tm.pop()
	tm.box(Vector3(0, 0.34, 0), Vector3(HX * 1.6, 0.08, HZ * 1.6), "boards", Vector3.ZERO, false)
	for sz: float in [-0.5, 0.5]:
		tm.tube([Vector3(-0.55, 0.18, sz), Vector3(0.55, 0.18, sz)], [0.03, 0.03], "iron", 6)
		for sx: float in [-0.45, 0.45]:
			tm.push(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(sx, 0.18, sz)))
			tm.lathe(Vector3(0, -0.04, 0), [Vector2(0, -0.01), Vector2(0.09, 0), Vector2(0.17, 0), Vector2(0.18, 0.03), Vector2(0.165, 0.08), Vector2(0.08, 0.075), Vector2(0, 0.09)], 14, "iron")
			tm.pop()
	if not tipped:
		for k in 12:
			loose(tm.xf * Vector3(rng.randf_range(-0.35, 0.35), 0.98 + rng.randf_range(0.0, 0.2), rng.randf_range(-0.6, 0.6)), Vector3.ONE * rng.randf_range(0.2, 0.3), 1)
	_box_shape(Vector3(0, 0.6, 0), Vector3(1.2, 1.15, 1.8))
	tm.pop()


## A lean-to of boards over a tool bench, open to the front (+z).
func _shed(p: Vector3, yaw: float) -> void:
	var span := _span(p, 3.6, 2.8, yaw)
	p.y = span.y
	tm.push_at(p, yaw)
	fine.push(tm.xf)
	var deep := span.x - p.y - 0.3
	for x: float in [-1.7, 0.0, 1.7]:
		pole(Vector3(x, deep, -1.2), Vector3(x + rng.randfn(0, 0.04), 1.95, -1.2), 0.09, 0.08)
		if x != 0.0:
			pole(Vector3(x, deep, 1.2), Vector3(x + rng.randfn(0, 0.04), 2.65, 1.2), 0.09, 0.08)
	pole(Vector3(-2.0, 2.68, 1.2), Vector3(2.0, 2.64, 1.2), 0.08, 0.07)
	pole(Vector3(-2.0, 1.98, -1.2), Vector3(2.0, 2.0, -1.2), 0.08, 0.07)
	boarding(-1.75, 1.75, deep + 0.2, 1.95, -1.3, "boards_grey", [], 0.08)
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
		boarding(-1.2, 1.1, deep + 0.2, func(x: float) -> float: return 2.3 - sx * x * 0.29, 1.78, "boards_grey", [], 0.1)
		tm.pop()
	var x := -2.05
	while x < 2.0:
		var w := rng.randf_range(0.24, 0.38)
		board(Vector3(x + w * 0.5, 1.92 + rng.randf_range(0, 0.03), -1.75), Vector3(x + w * 0.5 + rng.randfn(0, 0.03), 2.92, 1.7), w + 0.03, 0.045, Vector3(0, 1, -0.29), "boards_grey")
		x += w
	for k in 3:       # stones that keep the roof on
		loose(tm.xf * Vector3(-1.3 + k * 1.2, 2.5, -0.1 + rng.randfn(0, 0.2)), Vector3(0.26, 0.17, 0.22), 1, BeyondRocks.Cut.WORN)
	board(Vector3(-1.5, 0.85, -0.95), Vector3(1.5, 0.87, -0.95), 0.6, 0.07, Vector3.UP, "boards")
	for sx: float in [-1.3, 1.3]:
		pole(Vector3(sx, deep, -0.85), Vector3(sx, 0.83, -0.85), 0.06, 0.06)
	TownWares.hammer(fine, Vector3(-0.6, 0.93, -0.9), 30.0, Vector3(90, 0, 0))
	Street._beast_head(tm, Transform3D(Basis(), Vector3(-1.7, 2.62, 1.3)), 0.4, "timber_old", 1)
	TownWares.skull(tm, Vector3(1.7, 2.72, 1.28), 0.0, 0.9)
	TownWares.pickaxe(fine, Vector3(1.0, 0.05, -0.4), 90.0, Vector3(-14, 0, 0))
	TownWares.candle(fine, Vector3(0.4, 0.9, -1.0), 0.12, true)
	TownWares.hanging_coil(fine, Vector3(-1.1, 1.6, -1.2), 0.2)
	_box_shape(Vector3(0, 1.0, -1.3), Vector3(3.6, 2.4, 0.3))
	finds.append([tm.xf * Vector3(-0.9, 0.0, 0.2), yaw, "main"])
	fine.pop()
	tm.pop()


# --- Stilt hut --------------------------------------------------------------------

## A fen-dweller's house up on crooked piles: board walls, a shaggy reed roof,
## a porch hung with nets and lanterns, a walk of odd planks to dry ground and
## a punt pulled up underneath.
func _stilt_hut() -> void:
	const W := 6.0
	const D := 4.4
	const H := 3.05      # so high that the eave over the porch clears one's head
	const OVER := 0.55
	var span := _span(Vector3.ZERO, 7.6, 7.4)
	var c := Vector3(0, maxf(span.y, 0.0) + 1.9, 0)
	# piles, braced
	var piles := []
	for i in 3:
		for j in 3:
			var x := (i - 1) * 3.1
			var z := -3.7 + j * 2.95
			var f := _at(x + rng.randfn(0, 0.22), z + rng.randfn(0, 0.22), -0.9)
			var top := Vector3(x, c.y + (1.05 if j == 0 and i != 1 else 0.0), z)
			pole(f, top, 0.17, 0.13, "pole_grey", null, 9)
			pole_shape(f, top, 0.17)
			piles.append([f + Vector3(0, 1.15, 0), top])
	for e: Array in [[0, 1], [4, 5], [3, 6], [8, 7], [2, 5], [6, 7]]:
		pole(piles[e[0]][0], (piles[e[1]][0] as Vector3).lerp(piles[e[1]][1], 0.7), 0.065, 0.055, "pole_grey", null, 7)
	for j in 3:
		pole(Vector3(-3.5, c.y - 0.16, -3.7 + j * 2.95), Vector3(3.5, c.y - 0.14, -3.7 + j * 2.95), 0.12, 0.11, "pole_grey", null, 8, 0.01)
	_decking(-3.6, 3.6, c.y, -4.0, 2.55, "boards", 0.09)
	_box_shape(c + Vector3(0, -0.04, -0.72), Vector3(7.2, 0.16, 6.6))
	# the house stands at the back of the deck
	var hw := W * 0.5
	var hd := D * 0.5
	tm.push_at(c + Vector3(0, 0.03, 0.2), 0.0)
	fine.push(tm.xf)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			pole(Vector3(sx * hw, -0.1, sz * hd), Vector3(sx * hw + rng.randfn(0, 0.04), H + 0.1, sz * hd), 0.12, 0.1, "pole_grey", null, 8)
	boarding(-hw, hw, 0.0, H, hd, "boards_grey", [Rect2(-0.5, 1.0, 1.0, 0.85)])
	boarding(-hw, hw, 0.0, H, -hd, "boards_grey", [Rect2(-0.6, -0.2, 1.2, 2.25), Rect2(1.3, 1.0, 0.8, 0.8)])
	for sx: float in [-1.0, 1.0]:
		tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.5), Vector3.ZERO))
		boarding(-hd, hd, 0.0, func(z: float) -> float: return under_roof(z, D, H, 2.3, OVER), hw, "boards_grey", [Rect2(-0.4, 1.05, 0.8, 0.75)] if sx > 0.0 else [])
		tm.pop()
	roof(W, D, H, 2.3, OVER, "thatch", Callable(), 0.3)
	# a hide drawn half across the door, shutters propped with sticks
	rag(Vector3(-0.6, 2.1, -hd - 0.06), Vector3(-0.1, 2.12, -hd - 0.06), 1.9, "leather", 0.05)
	pole(Vector3(-0.75, 2.15, -hd - 0.06), Vector3(0.75, 2.17, -hd - 0.06), 0.035, 0.03, "pole_grey", null, 6)
	for sh: Array in [[Vector3(1.7, 1.85, -hd - 0.08), -1.0, 0.85], [Vector3(0, 1.9, hd + 0.08), 1.0, 1.05]]:
		var p: Vector3 = sh[0]
		for k in 3:
			var ox: float = (k - 1) * float(sh[2]) / 3.0
			board(p + Vector3(ox, 0, 0), p + Vector3(ox, -0.45, sh[1] * 0.65), float(sh[2]) / 3.0, 0.035, Vector3(0, 0.6, sh[1]), "boards")
		pole(p + Vector3(0.3, -0.85, 0), p + Vector3(0.32, -0.42, sh[1] * 0.6), 0.018, 0.018, "pole_grey", fine, 5)
	TownFurniture.bed(fine, Vector3(-hw + 0.9, 0.02, hd - 1.3), 0.0, "rug_green")
	TownWares.herb_rack(fine, Vector3(hw - 0.2, 0.0, 0.0), -90.0, rng)
	TownWares.cooking_pot(fine, Vector3(1.4, 0.02, 0.6))
	for s: Array in [[Vector3(0, H * 0.5, hd), Vector3(W, H, 0.25)], [Vector3(-hw, H * 0.5, 0), Vector3(0.25, H, D)], [Vector3(hw, H * 0.5, 0), Vector3(0.25, H, D)],
			[Vector3(-hw * 0.5 - 0.3, H * 0.5, -hd), Vector3(hw - 0.6, H, 0.25)], [Vector3(hw * 0.5 + 0.3, H * 0.5, -hd), Vector3(hw - 0.6, H, 0.25)]]:
		_box_shape(s[0], s[1])
	finds.append([tm.xf * Vector3(0.1, 0.03, hd - 0.7), 180.0, "main"])
	finds.append([tm.xf * Vector3(2.2, 0.03, 1.5), 220.0, "small"])
	fine.pop()
	tm.pop()
	# porch rail, a net drying on it, strings of charms
	for side: float in [-1.0, 1.0]:
		pole(Vector3(side * 0.95, c.y + 0.95, -3.75), Vector3(side * 3.3, c.y + 0.98, -3.72), 0.05, 0.045, "pole_grey", null, 6)
		pole(Vector3(side * 0.95, c.y - 0.1, -3.75), Vector3(side * 0.95, c.y + 1.1, -3.75), 0.06, 0.05, "pole_grey", null, 6)
		_box_shape(Vector3(side * 2.1, c.y + 0.5, -3.75), Vector3(2.4, 1.0, 0.1))
		var q := Vector3(side * 3.1, c.y + 2.1, -3.7)
		pole(q - Vector3(0, 1.2, 0), q + Vector3(0, 0.15, 0), 0.07, 0.055, "pole_grey", null, 7)
		pole(q, q + Vector3(-side * 0.55, 0.12, -0.15), 0.035, 0.03, "pole_grey", null, 6)
		TownFurniture.lantern(tm, q + Vector3(-side * 0.5, 0.05, -0.14), "lantern", 1.15)
		lights.append([q + Vector3(-side * 0.5, -0.35, -0.3), Color(0.95, 0.95, 0.55), 7.0, 1.2])
	_net(Vector3(1.0, c.y + 1.0, -3.8), Vector3(3.2, c.y + 1.02, -3.78), 1.25)
	for k in 4:
		var q := Vector3(-3.0 + k * 0.55, c.y + 0.9, -3.8)
		fine.tube([q, q - Vector3(0, 0.3 + 0.1 * (k % 2), 0)], [0.008, 0.008], "rope", 4)
		if k == 1:
			TownWares.skull(fine, q - Vector3(0, 0.52, 0), 180.0, 0.6)
		else:
			fine.herb("bundle", q - Vector3(0, 0.25, 0), 1.0, k)
	TownFurniture.barrel(tm, c + Vector3(-2.9, 0.04, -2.6))
	# the walk ashore
	var from := Vector3(0, c.y, -4.1)
	var to := _at(rng.randf_range(-3.0, 3.0), -16.0, 0.12)
	const N := 34
	var last := from
	for k in N:
		var t := (k + 0.5) / N
		var p := from.lerp(to, t) + Vector3(sin(t * 5.0) * 0.45 * (1.0 - t), 0, 0)
		var gy := _g(p.x, p.z)
		p.y = maxf(lerpf(from.y, to.y, t) - sin(t * PI * 3.0) * 0.05, gy + 0.14)
		if k % 6 == 3:
			for sx: float in [-0.8, 0.8]:
				pole(Vector3(p.x + sx, gy - 0.8, p.z), Vector3(p.x + sx + rng.randfn(0, 0.06), p.y + (1.05 if sx > 0.0 and k < 28 else 0.05), p.z), 0.075, 0.06, "pole_grey", null, 6)
			pole(p + Vector3(-0.95, -0.1, 0), p + Vector3(0.95, -0.1, 0), 0.055, 0.05, "pole_grey", null, 6)
		if rng.randf() > 0.05:
			var skew := rng.randfn(0, 0.05)
			board(p + Vector3(-0.82 + rng.randfn(0, 0.07), 0, skew), p + Vector3(0.82 + rng.randfn(0, 0.07), 0, -skew), 12.0 / N * rng.randf_range(0.82, 0.97), 0.06, Vector3.UP, "boards_grey")
		if k % 2 == 1:
			var d := p - last
			_box_shape((p + last) * 0.5, Vector3(1.7, 0.12, d.length() + 0.1), "wood", Basis.looking_at(d.normalized()))
			last = p
	_punt(_at(5.4, 1.0, 0.12), 1.4)
	finds.append([_at(-1.4, -0.6), 40.0, "hidden"])      # in the dark under the floor
	_grow(Vector3.ZERO, 5.5, 16)


## A fishing net thrown over a rail to dry.
func _net(a: Vector3, b: Vector3, drop: float) -> void:
	const N := 9
	var p := func(i: int, j: int) -> Vector3:
		var u := float(i) / N
		var t := float(j) / 6.0
		return a.lerp(b, u) + Vector3(0, -drop * t * (0.75 + 0.25 * sin(u * 7.0)), -0.06 - 0.09 * sin(u * 11.0 + t * 3.0) * t)
	var rad := [0.007, 0.007, 0.007, 0.007, 0.007, 0.007, 0.007]
	for i in N + 1:
		var line := []
		var other := []
		for j in 7:
			line.append(p.call(clampi(i + j / 2 - 1, 0, N), j))
			other.append(p.call(clampi(i - j / 2 + 1, 0, N), j))
		fine.tube(line, rad, "rope", 3)
		fine.tube(other, rad, "rope", 3)
	for k in 5:
		fine.blob(p.call(k * 2, 6), Vector3(0.05, 0.045, 0.05), "bark", 7, 4)


## A flat-bottomed boat, its sides bent in at the ends, the pole lying in it.
func _punt(p: Vector3, yaw: float) -> void:
	const L := 2.2
	tm.push(Transform3D(_lie(p) * Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, 0.06), p))
	fine.push(tm.xf)
	var wide := func(t: float) -> float: return 0.62 * (1.0 - 0.55 * pow(absf(t), 2.6))
	var keel := func(t: float) -> float: return 0.34 * pow(absf(t), 3.0)
	for sx: float in [-1.0, 1.0]:
		for strake in 2:
			for k in 6:
				var t0 := -1.0 + k / 3.0
				var t1 := t0 + 1.0 / 3.0
				var y0 := 0.09 + strake * 0.19
				var out := 1.0 + strake * 0.12
				board(Vector3(t0 * L, y0 + keel.call(t0), sx * wide.call(t0) * out), Vector3(t1 * L + 0.03, y0 + keel.call(t1), sx * wide.call(t1) * out), 0.21, 0.035, Vector3(0, 0.12, sx).normalized(), "boards_grey")
	for k in 9:
		var t := -0.9 + k * 0.225
		var w: float = wide.call(t)
		board(Vector3(t * L, 0.02 + keel.call(t), -w), Vector3(t * L, 0.02 + keel.call(t), w), 0.5, 0.035, Vector3.UP, "boards_grey")
	for e: float in [-1.0, 1.0]:
		var w: float = wide.call(e)
		for k in 3:
			board(Vector3(e * L, 0.42 + k * 0.11, -w * 1.05), Vector3(e * L, 0.42 + k * 0.11, w * 1.05), 0.14, 0.04, Vector3(e, 0.2, 0).normalized(), "boards_grey")
	for t: float in [-0.35, 0.4]:
		var w: float = wide.call(t)
		board(Vector3(t * L, 0.34, -w * 1.08), Vector3(t * L, 0.34, w * 1.08), 0.24, 0.045, Vector3.UP, "boards")
	pole(Vector3(-L * 0.9, 0.44, 0.2), Vector3(L * 1.5, 0.52, -0.15), 0.03, 0.025, "pole_grey", null, 6, 0.01)
	TownWares.rope_coil(fine, Vector3(L * 0.65, 0.12, 0), 0.16, 4)
	_box_shape(Vector3(0, 0.25, 0), Vector3(L * 2.0, 0.55, 1.3))
	fine.pop()
	tm.pop()
