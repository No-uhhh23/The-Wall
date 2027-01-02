@tool
extends RefCounted
## The stone edges of the old city's terraces (town_levels.gd): retaining
## walls along every contour, leaning a little, with a coping, buttresses,
## broken parapets and fallen blocks, and stairs where the bank is tall.
## Reads the real ground on both sides, so walls shrink away by themselves
## where a street ramps through, and stop short of every street and house
## path (TownBuilder.in_street). Committed in 64 m chunks so they cull.

const Levels := preload("res://scripts/outpost/town/town_levels.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CHUNK := 64.0
const HALF_T := 0.75        # hides the 1 m step in the ground grid behind it
const MIN_WALL := 0.55
const STAIR_W := 3.4
const STAIR_SLOPE := 0.55   # ~29 degrees: everyone can walk it
const VIEW := 260.0
const CLEAR := 1.5          # from the middle of a wall to the edge of a street
const NEAR := 42.0
const NEAR_CHUNK := 20.0
const SCRAP := 4            # fewer corners than this between two openings: no wall
const BED := 0.06           # the paving on a wall is this much thicker than the wall behind it shows from afar
## Stairs taken out (where they met the wall, world XZ): the wall runs on there.
const GONE_STAIRS: Array[Vector2] = [Vector2(172.0, -28.1)]     # led nowhere (Noah, Dec 23)
## Corners where a wall runs out in a bank: it ends in level, broken steps before them, not in a slanting piece.
const STEPPED_ENDS: Array[Vector2] = [Vector2(177.1, -24.9)]
const JOINT := 0.07         # how deep the joints between the facing stones are

var ground: TownGround
var rng := RandomNumberGenerator.new()
var _stones := RandomNumberGenerator.new()      # the facing stones have dice of their own
var blocked: Callable        # (Vector2, float) -> bool: hits a building
var in_stall: Callable       # (Vector2, float) -> bool: hits a market stall
var in_street: Callable      # (Vector2, float) -> bool: on a street or a house's path
var in_house: Callable       # (Vector2, float) -> bool: inside the walls of a house
var stairs: Array = []       # {top: Vector3, foot: Vector3}
var _tms := {}
var _close := {}
var _faces := {}
var _left_out := false       # what is being built is not wanted: see _wall_line
var _waste := TownMesh.new()
var _kerb := 0.0            # a second row of slabs behind the wall, this wide, over the seam in the turf


func build(town: Node3D, p_ground: TownGround, p_blocked: Callable) -> Array:
	_ask(town, p_ground, p_blocked)
	rng.seed = 90210
	_stones.seed = 5150
	var root := Node3D.new()
	root.name = "Terraces"
	town.add_child(root)
	for i in Levels.PLATEAUS.size():
		for t in Levels.PLATEAUS[i].terr:
			await _edge(i, float(t[0]), false)
			await Pace.rest("terraces: edge")
	for k in Levels.PITS.size():
		await _pit(Levels.PITS[k])
		await Pace.rest("terraces: pit")
	for key in _tms:
		var tm: TownMesh = _tms[key]
		if _faces.has(key):
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(_faces[key])
			tm.add_shape(shape, Transform3D.IDENTITY, "ancient_slab")
		var mi := tm.commit(root, "Terrace_%d_%d" % [key.x, key.y])
		if mi:
			mi.visibility_range_end = VIEW
		tm.commit_stones(root, "Terrace_%d_%d" % [key.x, key.y], VIEW)
		await Pace.rest("terraces: commit")
	for key in _close:
		var mi: MeshInstance3D = (_close[key] as TownMesh).commit(root, "Stones_%d_%d" % [key.x, key.y])
		if mi:
			mi.visibility_range_end = NEAR
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		await Pace.rest("terraces: stones")
	return stairs


func _tm(p: Vector3) -> TownMesh:
	if _left_out:
		return _waste
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _tms.has(key):
		_tms[key] = TownMesh.new().part_stones()
	return _tms[key]


## The single stones: drawn only up close, in small chunks, and without shadows of
## their own. From further off the wall behind them, with its painted joints, is enough.
func _near(p: Vector3) -> TownMesh:
	if _left_out:
		return _waste
	var key := Vector2i(floori(p.x / NEAR_CHUNK), floori(p.z / NEAR_CHUNK))
	if not _close.has(key):
		_close[key] = TownMesh.new()
	return _close[key]


func _solid(p: Vector3, quad: Array) -> void:
	if _left_out:
		return
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _faces.has(key):
		_faces[key] = PackedVector3Array()
	# PackedVector3Array is copied out of a Dictionary: write it back
	var f: PackedVector3Array = _faces[key]
	f.append_array([quad[0], quad[1], quad[2], quad[0], quad[2], quad[3]])
	_faces[key] = f


func _edge(i: int, offset: float, _unused: bool) -> void:
	await _wall_line(_ring(i, offset), 1.0)


func _ring(i: int, offset: float) -> Array:
	var c: Vector2 = Levels.PLATEAUS[i].c
	var pts: Array = []
	var a := 0.0
	while a < TAU:
		var r := Levels.radius(i, a) - offset
		pts.append(c + Vector2(cos(a), sin(a)) * r)
		a += 2.0 / r
	return pts


## Round sunken place: the wall faces inward, two stairs lead down.
func _pit(p: Dictionary) -> void:
	var pts: Array = []
	var n := Levels.pit_pieces(p)
	for k in n:
		var a := TAU * k / n
		pts.append(p.c + Vector2(cos(a), sin(a)) * float(p.r))
	_kerb = 0.95
	await _wall_line(pts, -1.0, p.stairs.map(func(turn: float) -> int: return int(n * turn)))
	_kerb = 0.0


## Every point of a line of wall: where, which way the low ground lies, the ground on both sides, stairs, openings.
func _survey(pts: Array, side: float, forced_stairs: Array) -> Array:
	var n := pts.size()
	var info: Array = []
	for k in n:
		var p: Vector2 = pts[k]
		var t: Vector2 = ((pts[(k + 1) % n] as Vector2) - (pts[(k - 1 + n) % n] as Vector2)).normalized()
		var out := Vector2(t.y, -t.x) * side       # toward the low ground
		var hi_p := p - out * 1.3
		var lo_p := p + out * 1.3
		info.append({"p": p, "out": out, "hi": ground.height(hi_p.x, hi_p.y), "lo": ground.height(lo_p.x, lo_p.y), "stair": false, "r": rng.randf()})
	_pick_stairs(info, forced_stairs)
	_drop_scraps(info)
	return info


## Nothing of the wall is built between these two: a shop front, a stall, a street or a manor's land is here.
func _gap(A: Dictionary, B: Dictionary) -> bool:
	return TownBuilder.in_open_front(A.p) or TownBuilder.in_open_front(B.p) or A.open or B.open \
		or _listed(STEPPED_ENDS, A.p) or Homestead.on_land(A.p, 5.0) or Homestead.on_land(B.p, 5.0)


## Before anything is built: the spots [middle, radius] where a wall, a stair or a pit will hold the ground up.
## Everywhere else TownGround.soften() turns the step into a grassy bank.
func holding(town: Node3D, p_ground: TownGround) -> Array:
	_ask(town, p_ground, (town as TownBuilder)._hits_footprint)
	var out: Array = []
	for i in Levels.PLATEAUS.size():
		for t in Levels.PLATEAUS[i].terr:
			var info := _survey(_ring(i, float(t[0])), 1.0, [])
			for k in info.size():
				var A: Dictionary = info[k]
				var B: Dictionary = info[(k + 1) % info.size()]
				if (A.hi - A.lo >= MIN_WALL or B.hi - B.lo >= MIN_WALL) and not _gap(A, B):
					out.append([A.p, 2.3])
					out.append([B.p, 2.3])
				if A.stair and not A.open:
					for m in 5:
						out.append([(A.p as Vector2) + A.out * m * 1.6, 2.6])
	for p in Levels.PITS:
		out.append([p.c, float(p.r) + 3.0])
	out.append([Vector2(-58, -112), 15.0])      # the Duel Ring
	return out


func _ask(town: Node3D, p_ground: TownGround, p_blocked: Callable) -> void:
	ground = p_ground
	blocked = p_blocked
	in_stall = (town as TownBuilder)._hits_stall
	in_house = (town as TownBuilder).in_house
	in_street = (town as TownBuilder).in_street


## A closed line of wall. side = +1: low ground is on the outside of the loop.
func _wall_line(pts: Array, side: float, forced_stairs: Array = []) -> void:
	var n := pts.size()
	var info := _survey(pts, side, forced_stairs)
	var run := 0.0
	var broken := false
	for k in n:
		await Pace.rest("terraces: wall")
		var A: Dictionary = info[k]
		var B: Dictionary = info[(k + 1) % n]
		# no scrap of old wall before a shop front, through a market stall or across a street (still made, but thrown away, so the dice fall the same for all the rest)
		_left_out = _gap(A, B)
		var stepped := _listed(STEPPED_ENDS, A.p)
		var ha: float = A.hi - A.lo
		var hb: float = B.hi - B.lo
		if ha < MIN_WALL and hb < MIN_WALL:
			run = 0.0
			continue
		var len2: float = (A.p as Vector2).distance_to(B.p)
		_segment(A, B, run, len2)
		if not _left_out:        # where the wall stops for a stall or a street, it stops in a broken end
			var dice := rng.state
			if info[(k - 1 + n) % n].open:
				_end_pier(A)
			if info[(k + 2) % n].open:
				_end_pier(B)
			rng.state = dice
		if stepped:
			_step_down(B, A)
		run += len2
		# loose dressing
		if k % 9 == 0:
			broken = rng.randf() < 0.45
		var mid := _v3(((A.p as Vector2) + (B.p as Vector2)) * 0.5, (A.hi + B.hi) * 0.5)
		var yaw := rad_to_deg(atan2(A.out.x, A.out.y))
		if A.stair or B.stair:
			continue
		if not broken and ha > 1.2 and rng.randf() < 0.8:
			# parapet stones, gap-toothed
			var ph := rng.randf_range(0.35, 0.75)
			var tm := _tm(mid)
			tm.hewn(mid + Vector3(0, ph * 0.5, 0) + _out3(A) * 0.4, Vector3(len2 * rng.randf_range(0.7, 0.98), ph, 0.5), "ancient", Vector3(rng.randf_range(-3, 3), yaw, rng.randf_range(-2, 2)), true)
		elif rng.randf() < 0.22 and ha > 1.2:
			_rubble(_v3((A.p as Vector2) + A.out * rng.randf_range(1.5, 3.0), A.lo), 2 + rng.randi() % 3)
		if k % 5 == 0 and ha > 1.5:
			_buttress(A)
		if ha >= MIN_WALL and (hb < MIN_WALL or info[(k - 1 + n) % n].hi - info[(k - 1 + n) % n].lo < MIN_WALL):
			_end_pier(A)
	_left_out = false
	for k in n:
		if info[k].stair and not info[k].open:
			_left_out = _listed(GONE_STAIRS, info[k].p) or Homestead.on_land(info[k].p, 7.0)      # (made, but thrown away: the dice again)
			_stair(info[k])
			_left_out = false
			await Pace.rest("terraces: stair")
	_waste = TownMesh.new()


static func _listed(spots: Array[Vector2], p: Vector2) -> bool:
	return spots.any(func(q: Vector2) -> bool: return q.distance_to(p) < 0.5)


## No wall here: a stall or a house stands here, or people walk here.
func _open(p: Vector2) -> bool:
	return in_house.call(p, 0.3) or in_stall.call(p, 0.5) or in_street.call(p, CLEAR)


## A metre or two of wall left between two openings is no wall: it goes as well.
func _drop_scraps(info: Array) -> void:
	var n := info.size()
	for A: Dictionary in info:
		A.open = _open(A.p)
	for k in n:
		if not info[k].open:
			continue
		var m := 1
		while m < n and not info[(k + m) % n].open and info[(k + m) % n].hi - info[(k + m) % n].lo >= MIN_WALL:
			m += 1
		if m > 1 and m <= SCRAP:
			for q in range(1, m):
				info[(k + q) % n].open = true
	for k in range(n - 1, -1, -1):      # the same from the other end, where it runs out in the bank
		if not info[k].open:
			continue
		var m := 1
		while m < n and not info[(k - m + n) % n].open and info[(k - m + n) % n].hi - info[(k - m + n) % n].lo >= MIN_WALL:
			m += 1
		if m > 1 and m <= SCRAP:
			for q in range(1, m):
				info[(k - q + n) % n].open = true


func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _out3(A: Dictionary) -> Vector3:
	return Vector3(A.out.x, 0, A.out.y)


func _segment(A: Dictionary, B: Dictionary, run: float, len2: float) -> void:
	var tm := _tm(_v3(A.p, 0))
	var close := _near(_v3(A.p, 0))
	var oa := _out3(A)
	var ob := _out3(B)
	var a := _v3(A.p, 0)
	var b := _v3(B.p, 0)
	var ta: float = A.hi + 0.07
	var tb: float = B.hi + 0.07
	var ba: float = A.lo - 0.8
	var bb: float = B.lo - 0.8
	# face, leaning back into the bank
	var f0 := a + oa * (HALF_T + 0.18) + Vector3(0, ba, 0)
	var f1 := b + ob * (HALF_T + 0.18) + Vector3(0, bb, 0)
	var f2 := b + ob * HALF_T + Vector3(0, tb - 0.3, 0)
	var f3 := a + oa * HALF_T + Vector3(0, ta - 0.3, 0)
	var uv := [Vector2(run, ba), Vector2(run + len2, bb), Vector2(run + len2, tb - 0.3), Vector2(run, ta - 0.3)]
	# earth and small stuff between the stones, set back; then the stones
	var back := [-oa * JOINT, -ob * JOINT]
	tm.quad(f0 + back[0], f1 + back[1], f2 + back[1], f3 + back[0], "ancient", uv, [oa, ob, ob, oa])
	_facing(close, f0 + Vector3(0, 0.55, 0), f1 + Vector3(0, 0.55, 0), f2, f3, (oa + ob).normalized())
	# coping course: a lip over the face and the walkable top
	var lip := 0.04
	# the lip itself is real coping stones, each a little out of line
	var along := f2 - f3
	var cut := rng.randf_range(0.38, 0.62) if len2 > 1.5 else 1.0
	for part in ([[0.0, cut], [cut, 1.0]] if cut < 1.0 else [[0.0, 1.0]]):
		var at := f3.lerp(f2, (part[0] + part[1]) * 0.5) + (oa + ob).normalized() * (-0.13 + rng.randf_range(-0.03, 0.04)) + Vector3(0, 0.16 + rng.randf_range(-0.015, 0.02), 0)
		Stones.block(close, at, Vector3(along.length() * (part[1] - part[0]) - 0.015, 0.32, 0.55), "ancient_cut",
			Vector3(0, rad_to_deg(atan2(-along.z, along.x)), rad_to_deg(atan2(along.y, Vector2(along.x, along.z).length()))), 3)
	var c0 := a + oa * (HALF_T + lip) + Vector3(0, ta - 0.3, 0)
	var c1 := b + ob * (HALF_T + lip) + Vector3(0, tb - 0.3, 0)
	var c2 := c1 + Vector3(0, 0.3 - BED, 0)      # the paving slabs lie on this, up to where you walk
	var c3 := c0 + Vector3(0, 0.3 - BED, 0)
	tm.quad(c0, c1, c2, c3, "ancient_slab", [Vector2(run, 0), Vector2(run + len2, 0), Vector2(run + len2, 0.3), Vector2(run, 0.3)], [oa, ob, ob, oa])
	tm.quad(f3, f2, c1, c0, "ancient_slab", [], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	var i0 := a - oa * HALF_T + Vector3(0, ta - BED, 0)
	var i1 := b - ob * HALF_T + Vector3(0, tb - BED, 0)
	_paving(close, i0, i1, c2 - ob * 0.43, c3 - oa * 0.43)
	tm.quad(c3, c2, i1, i0, "ancient_slab", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	if _kerb > 0.0:
		# let into the ground, falling a little outward
		var k0 := i0 - oa * _kerb - Vector3(0, 0.03, 0)
		var k1 := i1 - ob * _kerb - Vector3(0, 0.03, 0)
		_paving(close, k0, k1, i1, i0)
		tm.quad(i0, i1, k1, k0, "ancient_slab", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		_solid(a, [i0, i1, k1, k0])
		i0 = k0
		i1 = k1
	# little back face down into the turf
	tm.quad(i0, i1, i1 - Vector3(0, 0.5, 0), i0 - Vector3(0, 0.5, 0), "ancient", [], [-oa, -ob, -ob, -oa])
	var top := Vector3(0, BED, 0)
	_solid(a, [f0, f1, c2 + top, c3 + top])
	_solid(a, [c3 + top, c2 + top, i1, i0])


## The top of a wall behind its coping: real slabs, worn and a little out of level.
## a, b: its inner edge; c, d: its outer edge, c beside b. All on the bed.
func _paving(tm: TownMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	var across := b - a
	var turn := Vector3(0, rad_to_deg(atan2(-across.z, across.x)), rad_to_deg(atan2(across.y, Vector2(across.x, across.z).length())))
	var split := _stones.randf_range(0.38, 0.62)
	for row: Array in ([[0.0, split], [split, 1.0]] if _stones.randf() < 0.6 else [[0.0, 1.0]]):
		var mid: float = (row[0] + row[1]) * 0.5
		var l := a.lerp(d, mid)
		var e := b.lerp(c, mid)
		var long := l.distance_to(e)
		var deep: float = (a.distance_to(d) + b.distance_to(c)) * 0.5 * (row[1] - row[0])
		var x := 0.0
		while x < long - 0.02:
			var w := _stones.randf_range(0.6, 1.3)
			if long - x - w < 0.5:
				w = long - x
			var at := l.lerp(e, (x + w * 0.5) / long) + Vector3(0, BED - 0.075 + _stones.randf_range(-0.012, 0.014), 0)
			Stones.block(tm, at, Vector3(w - 0.02, 0.18, deep - 0.02), "ancient_cut",
				turn + Vector3(_stones.randfn(0, 0.7), _stones.randfn(0, 1.2), _stones.randfn(0, 0.5)), 3)
			x += w


## The face of a wall: rough courses of real stones, no two alike.
## a, b: its foot; c, d: its top, c over b.
func _facing(tm: TownMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	var tall := maxf(d.y - a.y, c.y - b.y)
	if tall < 0.1:
		return
	var rows := maxi(1, roundi(tall / 0.52))
	var cuts := [0.0]
	for r in rows - 1:
		cuts.append((r + 1 + _stones.randf_range(-0.22, 0.22)) / rows)
	cuts.append(1.0)
	var across := b - a
	var yaw := rad_to_deg(atan2(-across.z, across.x))
	var lean := rad_to_deg(atan2(0.18, tall)) * -signf(Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw))).dot(out))
	for r in rows:
		var t0: float = cuts[r]
		var t1: float = cuts[r + 1]
		var mid := (t0 + t1) * 0.5
		var l := a.lerp(d, mid)
		var e := b.lerp(c, mid)
		var long := l.distance_to(e)
		var high := tall * (t1 - t0)
		var roll := rad_to_deg(atan2(e.y - l.y, Vector2(e.x - l.x, e.z - l.z).length()))
		var x := 0.0
		while x < long - 0.02:
			var w := _stones.randf_range(0.5, 1.25)
			if long - x - w < 0.45:
				w = long - x
			var deep := 0.42
			var at := l.lerp(e, (x + w * 0.5) / long) - out * (deep * 0.5 - _stones.randf_range(0.0, 0.07))
			Stones.block(tm, at, Vector3(w + 0.02, high + 0.02, deep), "ancient_cut",
				Vector3(lean, yaw + _stones.randfn(0, 1.6), roll + _stones.randfn(0, 1.4)), 3, 0.075)
			x += w


func _buttress(A: Dictionary) -> void:
	var h: float = A.hi - A.lo
	var yaw := rad_to_deg(atan2(A.out.x, A.out.y))
	var tm := _tm(_v3(A.p, 0))
	var base := _v3((A.p as Vector2) + A.out * (HALF_T + 0.25), A.lo)
	tm.hewn(base + Vector3(0, h * 0.32, 0), Vector3(1.1, h * 0.9 + 0.6, 0.9), "ancient", Vector3(-5, yaw, 0), true)
	tm.hewn(base + Vector3(0, h * 0.78 + 0.22, 0) - _out3(A) * 0.1, Vector3(1.3, 0.24, 0.9), "ancient_slab", Vector3(0, yaw, 0), false)


## Where a wall ends: torn off, its last stones uneven and the top ones gone.
func _end_pier(A: Dictionary) -> void:
	var h: float = maxf(A.hi - A.lo, 0.6)
	var yaw := atan2(A.out.x, A.out.y)
	var tm := _tm(_v3(A.p, 0))
	var tall := h + rng.randf_range(0.15, 0.55)
	tm.push(Transform3D(Basis(Vector3.UP, yaw), _v3(A.p, A.lo)))
	Stones.courses(tm, Vector3(0, -0.4, 0), Vector3(1.05, tall + 0.4, 1.7), "ancient_cut", _stones, 0.44, 0.55, 3, 0.11)
	tm.box(Vector3(0, h * 0.5 - 0.3, 0), Vector3(0.8, h + 0.2, 1.4), "ancient_bed", Vector3.ZERO, false)
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.05, tall, 1.7)
	tm.add_shape(shape, Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.5, 0)), "ancient")
	tm.pop()


## The last stretch of a wall, from A down to B: three broken piers, each lower than the one before, all level.
func _step_down(A: Dictionary, B: Dictionary) -> void:
	var dice := rng.state
	var stones := _stones.state
	var out := _left_out
	_left_out = false
	for t: float in [0.0, 0.5, 1.0]:
		_end_pier({"p": (A.p as Vector2).lerp(B.p, t), "out": (A.out as Vector2).slerp(B.out, t),
			"hi": lerpf(A.hi, B.hi, t), "lo": lerpf(A.lo, B.lo, t)})
	_left_out = out
	rng.state = dice
	_stones.state = stones


func _rubble(at: Vector3, count: int) -> void:
	var tm := _tm(at)
	for q in count:
		var p := at + Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4))
		p.y = ground.laid(p.x, p.z)
		var s := rng.randf_range(0.35, 0.9)
		var turn := Vector3(rng.randf_range(-25, 25), rng.randf() * 360.0, rng.randf_range(-25, 25))
		if in_street.call(Vector2(p.x, p.z), s):
			continue
		for d: Vector2 in [Vector2(-0.4, 0), Vector2(0.4, 0), Vector2(0, -0.4), Vector2(0, 0.4)]:      # bedded on the low side of a bank
			p.y = minf(p.y, ground.laid(p.x + d.x * s * 1.5, p.z + d.y * s * 1.5))
		tm.hewn(p + Vector3(0, s * 0.25, 0), Vector3(s * 1.5, s * 0.9, s), "ancient", turn, s > 0.6)


## Evenly spread stairs at tall spots with clear ground at the foot.
func _pick_stairs(info: Array, forced: Array) -> void:
	for k in forced:
		info[k].stair = true
	if not forced.is_empty():
		return
	var last := -100
	for k in info.size():
		var A: Dictionary = info[k]
		var h: float = A.hi - A.lo
		if k - last < 22 or h < 1.5 or h > 4.2:
			continue
		var foot: Vector2 = A.p + A.out * (HALF_T + h / STAIR_SLOPE + 1.0)
		var top: Vector2 = A.p - A.out * 2.5
		# (the wall is left out where a street runs, and its cheeks may not stand in one)
		if in_street.call(A.p, CLEAR + STAIR_W * 0.5 + 0.8) or in_street.call(foot, STAIR_W * 0.5):
			continue
		if blocked.call(foot, 2.5) or blocked.call(top, 2.5) or blocked.call(A.p, 2.5):
			continue
		if ground._cell(ground.carve, foot.x, foot.y) > 0.01 or ground.relief(foot.x, foot.y, 1.4) > 0.9:
			continue
		# the wall must be level across the stair
		var l: Dictionary = info[(k - 1 + info.size()) % info.size()]
		var r: Dictionary = info[(k + 1) % info.size()]
		if absf(l.hi - A.hi) > 0.35 or absf(r.hi - A.hi) > 0.35:
			continue
		A.stair = true
		last = k


## The lowest ground under a strip of a stair's side (x +- half, z0..z1 in the stair's frame), in that frame.
func _lowest(frame: Transform3D, x: float, half: float, z0: float, z1: float) -> float:
	var y := INF
	for side: float in [-half, half]:
		for k in 5:
			var p := frame * Vector3(x + side, 0, lerpf(z0, z1, k / 4.0))
			y = minf(y, ground.height(p.x, p.z) - frame.origin.y)
	return y


func _stair(A: Dictionary) -> void:
	var yaw := atan2(A.out.x, A.out.y)
	var o := _out3(A)
	var top_y: float = A.hi + 0.07
	# walk out until the slope meets the ground
	var dist := 0.0
	var start := HALF_T + 0.1
	while dist < 12.0:
		var q: Vector2 = A.p + A.out * (start + dist)
		if top_y - dist * STAIR_SLOPE <= ground.height(q.x, q.y) + 0.03:
			break
		dist += 0.1
	var tm := _tm(_v3(A.p, 0))
	tm.push(Transform3D(Basis(Vector3.UP, yaw), _v3(A.p, top_y)))
	var n := maxi(2, int(ceil(dist * STAIR_SLOPE / 0.19)))
	var tread := dist / n
	for s in n:
		var y := -(s + 0.5) * dist * STAIR_SLOPE / n
		var w := STAIR_W - rng.randf_range(0.0, 0.12)
		# one long stone or two, dished where everybody steps
		var at := Vector3(rng.randf_range(-0.04, 0.04), y - 0.25, start + (s + 0.5) * tread)
		var turn := Vector3(0, rng.randf_range(-0.8, 0.8), rng.randf_range(-0.7, 0.7))
		var cut := _stones.randf_range(0.35, 0.65) if _stones.randf() < 0.7 else 1.0
		for part: Array in ([[0.0, cut], [cut, 1.0]] if cut < 1.0 else [[0.0, 1.0]]):
			Stones.block(tm, at + Vector3(((part[0] + part[1]) * 0.5 - 0.5) * w, _stones.randf_range(-0.012, 0.008), 0),
				Vector3(w * (part[1] - part[0]) - 0.012, 0.5, tread + 0.09), "ancient_cut", turn, 3)
	# the walkable slope itself
	var hw := STAIR_W * 0.5
	var ramp := ConvexPolygonShape3D.new()
	var low := -dist * STAIR_SLOPE
	ramp.points = PackedVector3Array([Vector3(-hw, 0, start - 0.25), Vector3(hw, 0, start - 0.25),
		Vector3(-hw, 0, start), Vector3(hw, 0, start),
		Vector3(-hw, low - 0.05, start + dist + 0.1), Vector3(hw, low - 0.05, start + dist + 0.1),
		Vector3(-hw, low - 1.2, start - 0.25), Vector3(hw, low - 1.2, start - 0.25)])
	tm.add_shape(ramp, Transform3D.IDENTITY, "ancient_slab")
	# cheek walls stepping down, ending in worn posts
	for sx in [-1.0, 1.0]:
		var m := 3
		for s in m:
			var z0: float = start + dist * s / m
			var y0 := -dist * STAIR_SLOPE * s / m
			var foot := minf(y0 - 1.6, _lowest(tm.xf, sx * (hw + 0.28), 0.25, z0, z0 + dist / m) - 0.3)
			tm.hewn(Vector3(sx * (hw + 0.28), (y0 + 0.5 + foot) * 0.5, z0 + dist / m * 0.5), Vector3(0.5, y0 + 0.5 - foot, dist / m + 0.04), "ancient", Vector3(0, 0, rng.randf_range(-1.5, 1.5)), true)
		var post := Vector3(sx * (hw + 0.28), low, start + dist + 0.3)
		var under := minf(-0.4, _lowest(tm.xf, post.x, 0.43, post.z - 0.43, post.z + 0.43) - low - 0.2)
		tm.hewn(post + Vector3(0, (1.3 + under) * 0.5, 0), Vector3(0.85, 1.3 - under, 0.85), "ancient", Vector3(0, rng.randf_range(-5, 5), rng.randf_range(-4, 4)), true)
		if rng.randf() < 0.65:
			tm.blob(post + Vector3(0, 1.62, 0), Vector3(0.36, 0.36, 0.36), "ancient_smooth", 10, 6)
	tm.pop()
	stairs.append({"top": _v3(A.p - A.out * 1.5, top_y), "foot": _v3(A.p, low + top_y) + o * (start + dist + 1.2), "gone": _left_out})
