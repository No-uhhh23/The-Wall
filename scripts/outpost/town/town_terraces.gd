@tool
extends RefCounted
## The stone edges of the old city's terraces (town_levels.gd): retaining
## walls along every contour, leaning a little, with a coping, buttresses,
## broken parapets and fallen blocks, and stairs where the bank is tall.
## Reads the real ground on both sides, so walls shrink away by themselves
## where a street ramps through. Committed in 64 m chunks so they cull.

const Levels := preload("res://scripts/outpost/town/town_levels.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CHUNK := 64.0
const HALF_T := 0.75        # hides the 1 m step in the ground grid behind it
const MIN_WALL := 0.55
const STAIR_W := 3.4
const STAIR_SLOPE := 0.55   # ~29 degrees: everyone can walk it
const VIEW := 260.0

var ground: TownGround
var rng := RandomNumberGenerator.new()
var blocked: Callable        # (Vector2, float) -> bool: hits a building
var in_stall: Callable       # (Vector2, float) -> bool: hits a market stall
var stairs: Array = []       # {top: Vector3, foot: Vector3}
var _tms := {}
var _faces := {}
var _left_out := false       # what is being built is not wanted: see _wall_line
var _waste := TownMesh.new()


func build(town: Node3D, p_ground: TownGround, p_blocked: Callable) -> Array:
	ground = p_ground
	blocked = p_blocked
	in_stall = (town as TownBuilder)._hits_stall
	rng.seed = 90210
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
		await Pace.rest("terraces: commit")
	return stairs


func _tm(p: Vector3) -> TownMesh:
	if _left_out:
		return _waste
	var key := Vector2i(floori(p.x / CHUNK), floori(p.z / CHUNK))
	if not _tms.has(key):
		_tms[key] = TownMesh.new()
	return _tms[key]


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
	var c: Vector2 = Levels.PLATEAUS[i].c
	var pts: Array = []
	var a := 0.0
	while a < TAU:
		var r := Levels.radius(i, a) - offset
		pts.append(c + Vector2(cos(a), sin(a)) * r)
		a += 2.0 / r
	await _wall_line(pts, 1.0)


## Round sunken place: the wall faces inward, two stairs lead down.
func _pit(p: Dictionary) -> void:
	var pts: Array = []
	var n := int(TAU * float(p.r) / 1.6)
	for k in n:
		var a := TAU * k / n
		pts.append(p.c + Vector2(cos(a), sin(a)) * float(p.r))
	await _wall_line(pts, -1.0, [int(n * 0.16), int(n * 0.66)])


## A closed line of wall. side = +1: low ground is on the outside of the loop.
func _wall_line(pts: Array, side: float, forced_stairs: Array = []) -> void:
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
	var run := 0.0
	var broken := false
	for k in n:
		await Pace.rest("terraces: wall")
		var A: Dictionary = info[k]
		var B: Dictionary = info[(k + 1) % n]
		# no scrap of old wall before a shop front or through a market stall (still made, but thrown away, so the dice fall the same for all the rest)
		_left_out = TownBuilder.in_open_front(A.p) or TownBuilder.in_open_front(B.p) or in_stall.call(A.p, 0.5) or in_stall.call(B.p, 0.5)
		var ha: float = A.hi - A.lo
		var hb: float = B.hi - B.lo
		if ha < MIN_WALL and hb < MIN_WALL:
			run = 0.0
			continue
		var len2: float = (A.p as Vector2).distance_to(B.p)
		_segment(A, B, run, len2)
		if not _left_out:        # where the wall stops for a stall, it stops in a pier
			var dice := rng.state
			if in_stall.call(info[(k - 1 + n) % n].p, 0.5):
				_end_pier(A)
			if in_stall.call(info[(k + 2) % n].p, 0.5):
				_end_pier(B)
			rng.state = dice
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
	_waste = TownMesh.new()
	for k in n:
		if info[k].stair:
			_stair(info[k])
			await Pace.rest("terraces: stair")


func _v3(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


func _out3(A: Dictionary) -> Vector3:
	return Vector3(A.out.x, 0, A.out.y)


func _segment(A: Dictionary, B: Dictionary, run: float, len2: float) -> void:
	var tm := _tm(_v3(A.p, 0))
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
	tm.quad(f0, f1, f2, f3, "ancient", uv, [oa, ob, ob, oa])
	# coping course: a lip over the face and the walkable top
	var lip := 0.04
	# the lip itself is real coping stones, each a little out of line
	var along := f2 - f3
	var cut := rng.randf_range(0.38, 0.62) if len2 > 1.5 else 1.0
	for part in ([[0.0, cut], [cut, 1.0]] if cut < 1.0 else [[0.0, 1.0]]):
		var at := f3.lerp(f2, (part[0] + part[1]) * 0.5) + (oa + ob).normalized() * (-0.13 + rng.randf_range(-0.03, 0.04)) + Vector3(0, 0.16 + rng.randf_range(-0.015, 0.02), 0)
		Stones.block(tm, at, Vector3(along.length() * (part[1] - part[0]) - 0.015, 0.32, 0.55), "ancient_cut",
			Vector3(0, rad_to_deg(atan2(-along.z, along.x)), rad_to_deg(atan2(along.y, Vector2(along.x, along.z).length()))), 4)
	var c0 := a + oa * (HALF_T + lip) + Vector3(0, ta - 0.3, 0)
	var c1 := b + ob * (HALF_T + lip) + Vector3(0, tb - 0.3, 0)
	var c2 := c1 + Vector3(0, 0.3, 0)
	var c3 := c0 + Vector3(0, 0.3, 0)
	tm.quad(c0, c1, c2, c3, "ancient_slab", [Vector2(run, 0), Vector2(run + len2, 0), Vector2(run + len2, 0.3), Vector2(run, 0.3)], [oa, ob, ob, oa])
	tm.quad(f3, f2, c1, c0, "ancient_slab", [], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	var i0 := a - oa * HALF_T + Vector3(0, ta, 0)
	var i1 := b - ob * HALF_T + Vector3(0, tb, 0)
	tm.quad(c3, c2, i1, i0, "ancient_slab", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	# little back face down into the turf
	tm.quad(i0, i1, i1 - Vector3(0, 0.5, 0), i0 - Vector3(0, 0.5, 0), "ancient", [], [-oa, -ob, -ob, -oa])
	_solid(a, [f0, f1, c2, c3])
	_solid(a, [c3, c2, i1 - Vector3(0, 0.06, 0), i0 - Vector3(0, 0.06, 0)])


func _buttress(A: Dictionary) -> void:
	var h: float = A.hi - A.lo
	var yaw := rad_to_deg(atan2(A.out.x, A.out.y))
	var tm := _tm(_v3(A.p, 0))
	var base := _v3((A.p as Vector2) + A.out * (HALF_T + 0.25), A.lo)
	tm.hewn(base + Vector3(0, h * 0.32, 0), Vector3(1.1, h * 0.9 + 0.6, 0.9), "ancient", Vector3(-5, yaw, 0), true)
	tm.hewn(base + Vector3(0, h * 0.78 + 0.22, 0) - _out3(A) * 0.1, Vector3(1.3, 0.24, 0.9), "ancient_slab", Vector3(0, yaw, 0), false)


func _end_pier(A: Dictionary) -> void:
	var h: float = maxf(A.hi - A.lo, 0.6)
	var yaw := rad_to_deg(atan2(A.out.x, A.out.y))
	var tm := _tm(_v3(A.p, 0))
	var base := _v3(A.p, A.lo)
	var tall := h + rng.randf_range(0.5, 1.3)
	tm.hewn(base + Vector3(0, tall * 0.5 - 0.4, 0), Vector3(1.5, tall + 0.8, 1.9), "ancient", Vector3(rng.randf_range(-3, 3), yaw, rng.randf_range(-3, 3)), true)
	tm.hewn(base + Vector3(0, tall + 0.1, 0), Vector3(1.8, 0.28, 2.2), "ancient_slab", Vector3(0, yaw + rng.randf_range(-6, 6), 0), false)


func _rubble(at: Vector3, count: int) -> void:
	var tm := _tm(at)
	for q in count:
		var p := at + Vector3(rng.randf_range(-1.4, 1.4), 0, rng.randf_range(-1.4, 1.4))
		p.y = ground.height(p.x, p.z)
		var s := rng.randf_range(0.35, 0.9)
		tm.hewn(p + Vector3(0, s * 0.25, 0), Vector3(s * 1.5, s * 0.9, s), "ancient", Vector3(rng.randf_range(-25, 25), rng.randf() * 360.0, rng.randf_range(-25, 25)), s > 0.6)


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
		tm.box(Vector3(rng.randf_range(-0.04, 0.04), y - 0.75, start + (s + 0.5) * tread), Vector3(w, 1.5, tread + 0.05), "ancient_slab",
			Vector3(0, rng.randf_range(-0.8, 0.8), rng.randf_range(-0.7, 0.7)), false, 8)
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
			tm.hewn(Vector3(sx * (hw + 0.28), y0 - 0.55, z0 + dist / m * 0.5), Vector3(0.5, 2.1, dist / m + 0.04), "ancient", Vector3(0, 0, rng.randf_range(-1.5, 1.5)), true)
		var post := Vector3(sx * (hw + 0.28), low, start + dist + 0.3)
		tm.hewn(post + Vector3(0, 0.45, 0), Vector3(0.85, 1.7, 0.85), "ancient", Vector3(0, rng.randf_range(-5, 5), rng.randf_range(-4, 4)), true)
		if rng.randf() < 0.65:
			tm.blob(post + Vector3(0, 1.62, 0), Vector3(0.36, 0.36, 0.36), "ancient_smooth", 10, 6)
	tm.pop()
	stairs.append({"top": _v3(A.p - A.out * 1.5, top_y), "foot": _v3(A.p, low + top_y) + o * (start + dist + 1.2)})
