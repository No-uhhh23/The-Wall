class_name ClimbCourse
extends RefCounted
## The crossings between the ledges of the intro climb: rope bridges with
## boards missing, plank walks on struts, a fallen tree, pillars of rock to
## jump to. ClimbTrail.COURSE says what goes where; ClimbHazards moves the
## parts that give way.

const TimberBag := preload("res://scripts/intro/timber_bag.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const ROPE := Color(0.50, 0.38, 0.22, 0.0)
const PALE := Color(0.88, 0.78, 0.60)        # rotten boards: bleached, easy to tell
const DECK := 0.95            # half a rope bridge's width
const WALK := 1.15            # half a plank walk's
const STONE_GAP := 3.2

var t: ClimbTrail
var root: Node3D
var hazards: ClimbHazards
var rng := RandomNumberGenerator.new()
## The way a player goes, for the test: [{"p": Vector3, "jump": bool, "leg", "what"}].
## `jump` = take off here for the next point.
var route: Array = []

var _deck := PackedVector3Array()
var _rock := PackedVector3Array()
var _stakes := TimberBag.new()
var _rags := SurfaceTool.new()
var _bark := PackedVector3Array()
var _walls := PackedVector3Array()
var _rubble: Array = [[], [], []]


static func wood(r: RandomNumberGenerator, dark := 1.0) -> Color:
	var k := r.randf_range(0.66, 0.96) * dark
	if r.randf() < 0.07:      # mended since, with fresh wood
		return Color(0.62 * k, 0.44 * k, 0.25 * k)
	return Color(0.40 * k, 0.285 * k * r.randf_range(0.95, 1.04), 0.19 * k * r.randf_range(0.88, 1.12))


static func _lat(a: Vector3, b: Vector3) -> Vector3:
	var l := Vector3(b.x - a.x, 0, b.z - a.z).normalized().cross(Vector3.UP)
	return l if l.z > 0.0 else -l    # always toward the drop


## Where the post at one end of a crossing stands, on the drop's side (1) or
## the rock's (-1).
static func post_foot(trail: ClimbTrail, i: int, c: Dictionary, at_start: bool, side: float) -> Vector3:
	var a := trail.road(i, c["s0"])
	var b := trail.road(i, c["s1"])
	var way := (b - a) * Vector3(1, 0, 1)
	var half := (DECK if c["kind"] == "bridge" else WALK) + 0.22
	var p := (a if at_start else b) + _lat(a, b) * side * half + way.normalized() * (-0.45 if at_start else 0.45)
	p.y = trail.lane_y(i, (p.x - trail._legs[i]["x0"]) * trail._legs[i]["dir"])
	return p


func build(trail: ClimbTrail) -> void:
	t = trail
	rng.seed = t.rock_seed + 301
	_stakes.rng.seed = t.rock_seed + 77
	_rags.begin(Mesh.PRIMITIVE_TRIANGLES)
	root = Node3D.new()
	root.name = "Course"
	t.add_child(root)
	hazards = ClimbHazards.new()
	hazards.name = "Hazards"
	hazards.trail = t
	root.add_child(hazards)
	_way(t.start_point, false, 0, "start")
	for i in t.legs:
		for q in t.crossings[i].size():
			var c: Dictionary = t.crossings[i][q]
			_along(i, t.ledges[i][q])
			match c["kind"]:
				"stones":
					await _stones(i, c)
				"log":
					_log(i, c)
				_:
					_span(i, c)
			await Pace.rest("climb: crossing")
			_rubble_at(i, c["s0"], 1.0)
			_rubble_at(i, c["s1"], -1.0)
		_along(i, t.ledges[i][-1])
		if i < t.legs - 1:
			# round the hairpin
			var d: float = t._legs[i]["dir"]
			var end := t.road(i, t.leg_length)
			_way(end + Vector3(d * 2.2, 0, 1.0), false, i, "hairpin")
			_way(Vector3(end.x + d * 2.2, end.y, t.road(i + 1, 0.0).z), false, i, "hairpin")
	_way(t.top_point, false, t.legs - 1, "top")
	# where a ledge passes close over the leg below, blocks break up its underside
	for i in range(1, t.legs):
		var part: Array = t.ledges[i][1]
		for k in 9:
			var s: float = lerpf(part[0], part[1], (k + rng.randf()) / 9.0)
			var r := rng.randf_range(0.7, 1.15)
			var d := lerpf(t.lane_inner_d(i, s) + 0.4, t.lane_outer_d(i, s) - 0.7, rng.randf())
			_rubble[k % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.BACK, rng.randf_range(-0.4, 0.4)).scaled(Vector3(r * 1.3, r * 0.7, r)),
				Vector3(t.lane_x(i, s), t.lane_y(i, s) - 1.15 - r * 0.3, t.cliff_z + d)))
	for v in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = ClimbScenery.broken_rock(40 + v, Vector3(1.0, 0.7, 0.85))
		mm.instance_count = _rubble[v].size()
		for k in _rubble[v].size():
			mm.set_instance_transform(k, _rubble[v][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Rubble%d" % v
		mmi.multimesh = mm
		mmi.material_override = ClimbScenery.rock_material(false)
		root.add_child(mmi)
		await Pace.rest("climb: rubble")
	_stakes.commit(root, "Stakes", 140.0)
	_rags.generate_normals()
	var rags := MeshInstance3D.new()
	rags.name = "StakeRags"
	rags.mesh = _rags.commit()
	rags.material_override = ArtStyle.cloth(Color.WHITE, Color.WHITE, {"use_vertex_color": true, "trim_width": 0.0, "flutter": 0.14})
	rags.visibility_range_end = 220.0
	root.add_child(rags)
	_collision()


func _along(i: int, part: Array) -> void:
	var s: float = part[0] + 1.0
	while s < part[1] - 0.8:
		_way(t.road(i, s), false, i, "ledge")
		s += 1.5


func _way(p: Vector3, jump: bool, leg: int, what: String) -> void:
	route.append({"p": p, "jump": jump, "leg": leg, "what": what})


## Blocks lodged in the broken end of a ledge, their tops below the road.
func _rubble_at(i: int, s: float, dir: float) -> void:
	for k in 4:
		var r := rng.randf_range(0.45, 0.85)
		var d := lerpf(t.lane_inner_d(i, s) + 0.3, t.lane_outer_d(i, s) - 0.3, (k + rng.randf()) / 4.0)
		var x := t.lane_x(i, s + dir * rng.randf_range(-0.3, 0.25))
		var b := Basis(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.25, 0.25)).scaled(Vector3.ONE * r)
		_rubble[k % 3].append(Transform3D(b, Vector3(x, t.lane_y(i, s) - r * 0.8 - rng.randf_range(0.12, 0.5), t.cliff_z + d)))


# ---------------------------------------------------- bridges and plank walks

func _span(i: int, c: Dictionary) -> void:
	var roped: bool = c["kind"] == "bridge"
	var half := DECK if roped else WALK
	var a := t.road(i, c["s0"])
	var b := t.road(i, c["s1"])
	var lat := _lat(a, b)
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	var sag := ClimbTrail.sag_of(c)
	var bare: int = c.get("bare", 0)
	var what: String = "leg %d %s" % [i, c["kind"]]
	var bag := TimberBag.new()
	bag.rng.seed = rng.randi()
	bag.phase = rng.randf() * TAU
	var swing := clampf(length * 0.008, 0.08, 0.24) if roped else 0.0
	var at := func(m: float) -> Vector3:
		var f := m / length
		if f < 0.0 or f > 1.0:      # the ends lie on the road, never a lip to trip on
			return t.road(i, lerpf(c["s0"], c["s1"], f)) + Vector3(0, -0.03, 0)
		return a.lerp(b, f) + Vector3(0, -sag * 4.0 * f * (1.0 - f), 0)
	var weight := func(m: float) -> float:
		return swing * sin(PI * clampf(m / length, 0.0, 1.0))
	var gaps: Array = c.get("gaps", [])
	var loose: Array = c.get("loose", [])

	# --- the boards
	var loose_bags: Array = []
	for l in loose:
		var lb := TimberBag.new()
		lb.rng.seed = rng.randi()
		loose_bags.append(lb)
	var m := -0.25
	while m < length + 0.2:
		var w := rng.randf_range(0.24, 0.36)
		var mid := m + w * 0.5
		m += w + rng.randf_range(0.03, 0.08)
		if _within(gaps, mid, 0.0) >= 0:
			continue
		var li := _within(loose, mid, 0.0)
		var into: TimberBag = bag if li < 0 else loose_bags[li]
		# here and there one is missing: a foot spans that, no gap to fall through
		if li < 0 and mid > 1.0 and mid < length - 1.0 and _within(gaps, mid, 0.5) < 0 and rng.randf() < 0.09:
			continue
		var p: Vector3 = at.call(mid)
		var along: Vector3 = ((at.call(mid + 0.1) as Vector3) - (at.call(mid - 0.1) as Vector3)).normalized()
		var axis := lat.rotated(Vector3.UP, rng.randf_range(-0.07, 0.07)).rotated(along, rng.randf_range(-0.035, 0.035))
		var up := axis.cross(along).normalized()
		if up.y < 0.0:
			up = -up
		var size := Vector3(half * 2.0 + rng.randf_range(-0.12, 0.2), rng.randf_range(0.045, 0.07), w)
		var shift := lat * rng.randf_range(-0.06, 0.06)
		var col := wood(rng)
		if li >= 0:
			col = PALE * rng.randf_range(0.9, 1.05)
			col.a = 1.0
			p -= _middle(at, loose[li])
		into.sway = weight.call(mid)
		into.phase = bag.phase
		into.plank(p + shift + Vector3(0, 0.035, 0), axis, up, size, col)
	# splintered boards still hanging at the edges of the holes
	for g: Array in gaps:
		for e in 2:
			var em: float = g[0] if e == 0 else g[0] + g[1]
			if rng.randf() < 0.75 and em > 0.5 and em < length - 0.5:
				var p: Vector3 = at.call(em)
				bag.sway = weight.call(em)
				var sd := -1.0 if rng.randf() < 0.5 else 1.0
				bag.plank(p + lat * sd * half * 0.8 + Vector3(0, -0.55, 0), Vector3(rng.randf_range(-0.2, 0.2), -1, rng.randf_range(-0.2, 0.2)).normalized(),
					(b - a).normalized(), Vector3(rng.randf_range(0.7, 1.1), 0.05, 0.22), wood(rng, 0.85))
	bag.sway = 0.0

	if roped:
		_ropes(bag, i, c, at, weight, length, half, lat, bare)
	else:
		_struts(bag, at, gaps, length, half, lat)
	bag.commit(root, "Crossing_%d_%d" % [i, int(c["s0"])])

	# --- what holds you
	var cuts: Array = gaps + loose
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var from := -0.6
	for g: Array in cuts:
		_strip(_deck, at, from, g[0], half, lat)
		from = g[0] + g[1]
	_strip(_deck, at, from, length + 0.6, half, lat)
	for side: float in [-1.0, 1.0]:
		if int(side) == bare:
			continue
		var k := -0.5
		while k < length + 0.4:
			if c.has("mid") and _within(gaps, k + 0.5, 0.0) >= 0:
				k += 1.0
				continue
			var p: Vector3 = at.call(k)
			var q: Vector3 = at.call(minf(k + 1.0, length + 0.5))
			_wall(p + lat * side * (half + 0.08), q + lat * side * (half + 0.08), 1.1)
			k += 1.0
	for k in loose.size():
		var faces := PackedVector3Array()
		var centre := _middle(at, loose[k])
		_strip(faces, at, loose[k][0], loose[k][0] + loose[k][1], half, lat)
		hazards.add_loose(loose_bags[k], centre, faces, float(loose[k][1]), (b - a) * Vector3(1, 0, 1))
	hazards.add_bridge(a, b, roped)

	# --- the way over
	_way(at.call(0.0), false, i, what)
	for g: Array in gaps:
		_way(at.call(g[0] - 0.15), true, i, what + " gap at %.1f" % g[0])
		if c.has("mid"):
			var stone: Vector3 = at.call(g[0] + g[1] * 0.5)
			var r: float = 1.25
			_stone(stone, r, 8.5)
			var fwd := ((b - a) * Vector3(1, 0, 1)).normalized()
			_way(stone, false, i, what)
			_way(stone + fwd * (r - 0.3), true, i, what + " pillar")
		_way(at.call(g[0] + g[1] + 0.35), false, i, what)
	_way(at.call(length), false, i, what)


func _middle(at: Callable, part: Array) -> Vector3:
	return at.call(part[0] + part[1] * 0.5)


static func _within(parts: Array, m: float, more: float) -> int:
	for k in parts.size():
		if m > parts[k][0] - more and m < parts[k][0] + parts[k][1] + more:
			return k
	return -1


func _strip(into: PackedVector3Array, at: Callable, m0: float, m1: float, half: float, lat: Vector3) -> void:
	if m1 - m0 < 0.05:
		return
	var n := maxi(1, int(ceil((m1 - m0) / 1.0)))
	for k in n:
		var p: Vector3 = at.call(lerpf(m0, m1, float(k) / n))
		var q: Vector3 = at.call(lerpf(m0, m1, float(k + 1) / n))
		into.append_array([p - lat * half, q - lat * half, q + lat * half, p - lat * half, q + lat * half, p + lat * half])


func _wall(p: Vector3, q: Vector3, h: float) -> void:
	var up := Vector3.UP * h
	_walls.append_array([p, q, q + up, p, q + up, p + up])


## Two ropes under the boards, two to hold on to, and the cords between them.
func _ropes(bag: TimberBag, i: int, c: Dictionary, at: Callable, weight: Callable, length: float, half: float, lat: Vector3, bare: int) -> void:
	var steps := maxi(8, int(length / 0.8))
	for side: float in [-1.0, 1.0]:
		var foot0 := post_foot(t, i, c, true, side)
		var foot1 := post_foot(t, i, c, false, side)
		var fwd := ((foot1 - foot0) * Vector3(1, 0, 1)).normalized()
		var top0 := foot0 + Vector3(0, 1.32, 0) - fwd * 0.1
		var top1 := foot1 + Vector3(0, 1.32, 0) + fwd * 0.1
		for post: Array in [[foot0, top0, -1.0], [foot1, top1, 1.0]]:
			bag.pole(post[0] + Vector3(0, -0.4, 0), post[1] + Vector3(0, 0.22, 0), 0.13, wood(rng, 0.72))
			bag.lash(post[1], Vector3.UP, 0.125, ROPE, 4)
			bag.lash(post[0] + Vector3(0, 0.12, 0), Vector3.UP, 0.13, ROPE, 3)
			# tied back to a stake in the road
			var peg: Vector3 = post[0] + fwd * post[2] * 1.5
			bag.rope(post[1], peg + Vector3(0, 0.12, 0), 0.04, 0.026, ROPE, 4)
			bag.pole(peg + Vector3(0, -0.2, 0), peg + Vector3(0, 0.26, 0) + fwd * post[2] * 0.08, 0.05, wood(rng, 0.7))
		var under := PackedVector3Array([foot0 + Vector3(0, 0.12, 0)])
		var sway_u := PackedFloat32Array([0.0])
		var hold := PackedVector3Array([top0])
		var sway_h := PackedFloat32Array([0.0])
		for k in range(0, steps + 1):
			var m := length * k / steps
			var p: Vector3 = at.call(m)
			var f := 2.0 * m / length - 1.0
			under.append(p + lat * side * (half - 0.12) + Vector3(0, -0.045, 0))
			sway_u.append(weight.call(m))
			if k > 0 and k < steps:
				hold.append(p + lat * side * (half + 0.08) + Vector3(0, 0.92 + 0.3 * f * f + 0.05 * sin(m * 2.1 + side), 0))
				sway_h.append(weight.call(m) * 1.15)
		under.append(foot1 + Vector3(0, 0.12, 0))
		sway_u.append(0.0)
		hold.append(top1)
		sway_h.append(0.0)
		bag.tube(under, 0.036, 0.036, 6, ROPE, 0.0, false, sway_u)
		if int(side) == bare:
			# this one parted long ago: its two ends hang off the posts
			for post: Array in [[top0, 1.0], [top1, -1.0]]:
				var e: Vector3 = post[0]
				bag.tube(PackedVector3Array([e, e + fwd * post[1] * 0.35 + Vector3(0, -0.5, 0) + lat * side * 0.1,
					e + fwd * post[1] * 0.45 + Vector3(0, -1.5, 0) + lat * side * 0.16, e + fwd * post[1] * 0.42 + Vector3(0, -2.7, 0) + lat * side * 0.14]), 0.032, 0.02, 5, ROPE)
			continue
		bag.tube(hold, 0.034, 0.034, 6, ROPE, 0.0, false, sway_h)
		for k in range(1, steps):
			if rng.randf() < 0.12:
				continue
			bag.tube(PackedVector3Array([hold[k], hold[k].lerp(under[k + 1], 0.5) + lat * side * 0.03, under[k + 1]]), 0.016, 0.016, 4, ROPE, 0.0, false,
				PackedFloat32Array([sway_h[k], sway_h[k], sway_u[k + 1]]))


## A plank walk: beams under the boards, struts down to the rock, a rail.
func _struts(bag: TimberBag, at: Callable, gaps: Array, length: float, half: float, lat: Vector3) -> void:
	var from := -0.4
	for g: Array in gaps + [[length + 0.4, 0.0]]:
		var to: float = g[0]
		if to - from > 0.6:
			for side: float in [-1.0, 1.0]:
				var over0 := rng.randf_range(0.0, 0.35) if from > 0.0 else 0.0
				var over1 := rng.randf_range(0.0, 0.35) if to < length else 0.0
				bag.pole(at.call(from - over0) + lat * side * half * 0.68 + Vector3(0, -0.14, 0), at.call(to + over1) + lat * side * half * 0.68 + Vector3(0, -0.14, 0), 0.105, wood(rng, 0.62), 0.95)
				# rail: posts at the ends of what still stands
				var n := maxi(1, int(round((to - from) / 2.2)))
				var last := Vector3.ZERO
				for k in n + 1:
					var m := lerpf(maxf(from + 0.15, 0.4), minf(to - 0.15, length - 0.4), float(k) / n)
					var foot: Vector3 = at.call(m) + lat * side * (half + 0.08)
					var top := foot + Vector3(rng.randf_range(-0.06, 0.06), rng.randf_range(1.0, 1.14), rng.randf_range(-0.05, 0.05))
					bag.pole(foot + Vector3(0, -0.32, 0), top + Vector3(0, 0.08, 0), 0.06, wood(rng, 0.8))
					bag.lash(top, Vector3.UP, 0.055, ROPE, 2)
					if k > 0:
						bag.pole(last, top, 0.042, wood(rng, 0.92))
					last = top
			for k in 2:
				var m := lerpf(from, to, 0.2 + 0.6 * k)
				if m < 0.6 or m > length - 0.6:
					continue
				var p: Vector3 = at.call(m) + Vector3(0, -0.26, 0)
				bag.pole(p - lat * (half + 0.2), p + lat * (half + 0.2), 0.085, wood(rng, 0.6))
				var fy := p.y - rng.randf_range(4.0, 5.5)
				var foot := Vector3(p.x + rng.randf_range(-0.4, 0.4), fy, t.cliff_z + t._rock_d(p.x, fy) - 0.3)
				bag.pole(foot, p + lat * half * 0.75, 0.13, wood(rng, 0.62), 0.8)
				bag.pole(foot + Vector3(0, 1.6, -0.2), p - lat * half * 0.5, 0.1, wood(rng, 0.6), 0.85)
		from = g[0] + g[1]


# ------------------------------------------------------------ pillars of rock

func _stones(i: int, c: Dictionary) -> void:
	var a := t.road(i, c["s0"])
	var b := t.road(i, c["s1"])
	var lat := _lat(a, b)
	var fwd := ((b - a) * Vector3(1, 0, 1)).normalized()
	var length := Vector2(b.x - a.x, b.z - a.z).length()
	var n: int = maxi(1, int(round((length - STONE_GAP) / (STONE_GAP + 2.5))))
	var r := clampf((length - (n + 1) * STONE_GAP) / (2.0 * n), 0.95, 1.4)
	var gap := (length - 2.0 * n * r) / (n + 1)
	var what := "leg %d stones" % i
	_way(a - fwd * 0.3, true, i, what)
	for k in n:
		var m := gap + r + k * (gap + 2.0 * r)
		var p := a.lerp(b, m / length) + lat * (0.7 if (k + i) % 2 == 0 else -0.5)
		_stone(p, r)
		_stake(p - lat * (r * 0.86), fwd, lat)
		_way(p, false, i, what)
		_way(p + fwd * (r - 0.3), true, i, what)
		await Pace.rest("climb: pillar")
	_way(b + fwd * 0.4, false, i, what)


## Whoever climbed here before left a stake with a red rag on every pillar, on
## the rock's side: the tops lie below the rim, and without it the road just
## seems to end. Nothing to bump into.
func _stake(foot: Vector3, fwd: Vector3, lat: Vector3) -> void:
	var g := _stakes.rng
	var top := foot + Vector3(0, g.randf_range(2.5, 2.9), 0) + fwd * g.randf_range(-0.2, 0.2) - lat * 0.12
	_stakes.pole(foot - Vector3(0, 0.35, 0), top, 0.055, wood(g, 0.85))
	var up := (top - foot).normalized()
	var knot := top - up * 0.22
	_stakes.lash(knot, up, 0.05, Color(0.62, 0.52, 0.36), 4)
	# stones wedged round its foot
	for k in 4:
		var an := TAU * (k + g.randf() * 0.5) / 4.0
		var s := g.randf_range(0.13, 0.22)
		_rubble[k % 3].append(Transform3D(Basis(Vector3.UP, an * 3.0).scaled(Vector3(s, s, s)), foot + Vector3(cos(an) * 0.17, 0.05, sin(an) * 0.17)))
	# two tails, torn to different lengths, blowing out over the drop
	for tail in 2:
		var red := Color(0.74, 0.17, 0.12) if tail == 0 else Color(0.83, 0.33, 0.13)
		var away := (lat * 0.9 + fwd * (0.35 if tail == 0 else -0.25)).normalized()
		var length := g.randf_range(1.15, 1.35) if tail == 0 else g.randf_range(0.7, 0.9)
		var steps := 7
		var rows: Array = []
		for k in steps + 1:
			var f := float(k) / steps
			var c := knot - Vector3(0, tail * 0.05 + 0.42 * f * f * length, 0) + away * (0.05 + f * length) + fwd * sin(f * 7.0 + tail) * 0.07 * f
			var wide := lerpf(0.10, 0.34, smoothstep(0.0, 0.3, f)) * (1.0 - 0.35 * f) * g.randf_range(0.9, 1.08)
			rows.append([c + Vector3(0, wide, 0) * 0.55, c - Vector3(0, wide, 0) * 0.55 + away * g.randf_range(-0.04, 0.04), f])
		for k in steps:
			var a: Array = rows[k]
			var b: Array = rows[k + 1]
			_rags.set_color(red * (1.0 - 0.12 * float(k % 2)))
			for v: Array in [[a[0], 0.0, a[2]], [b[0], 0.0, b[2]], [a[1], 1.0, a[2]], [a[1], 1.0, a[2]], [b[0], 0.0, b[2]], [b[1], 1.0, b[2]]]:
				_rags.set_uv(Vector2(v[1], v[2]))
				_rags.add_vertex(v[0])


## A pillar the road broke away from: flat worn top, leaning back into the cliff.
## `deep` is how far down it meets the rock; a short one is a horn of rock
## reaching out, so it does not hang over the leg below.
func _stone(top: Vector3, r: float, deep := 17.0) -> void:
	var rings := 20
	var seg := 20
	var horn := deep < 12.0
	var drift := rng.randf_range(-0.8, 0.8)
	# its foot goes well into the cliff, also where a gully runs beside it
	var foot_d := INF
	for dx: float in [-3.0, 0.0, 3.0]:
		foot_d = minf(foot_d, t.cliff_z + t._rock_d(top.x + drift + dx, top.y - deep) - 2.2)
	var ph := rng.randf() * TAU
	var noise: FastNoiseLite = t._noise2
	var rows: Array = []
	for k in rings:
		var f := float(k) / (rings - 1)
		var y := -deep * pow(f, 1.35)
		var c := Vector3(top.x + drift * f, top.y + y, lerpf(top.z, foot_d, pow(f, 1.25 if horn else 2.0)))
		var rad := r * (1.0 + 0.10 * smoothstep(0.0, 0.05, f)) + (0.7 if horn else 2.0) * pow(f, 1.3)
		# beds of harder and softer stone, some standing proud
		rad += 0.0 if k == 0 else 0.22 * noise.get_noise_2d(y * 9.0, ph * 40.0) + (0.12 if (k * 7 + int(ph * 5.0)) % 5 < 2 else 0.0)
		rad *= lerpf(1.0, 0.35, smoothstep(0.55, 1.0, f))
		var row := PackedVector3Array()
		for j in seg:
			var an := TAU * j / seg
			var dir := Vector3(cos(an), 0, sin(an))
			# the outline is a broken one, never a circle, but never less than r
			var k1 := 1.0 + 0.07 * sin(an * 3.0 + ph) + 0.05 * sin(an * 5.0 - ph * 2.0) + 0.06
			var rough := 0.0 if k == 0 else noise.get_noise_3d(c.x * 2.0 + dir.x * 9.0, y * 6.0, dir.z * 9.0 + ph * 20.0) * 0.7
			row.append(c + dir * (rad * k1 + rough) + Vector3(0, 0.0 if k == 0 else rough * 0.3, 0))
		rows.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tint := rng.randf_range(0.3, 0.7)
	st.set_smooth_group(1)
	for k in rings - 1:
		for j in seg:
			var j1 := (j + 1) % seg
			for v: Array in [[k, j], [k + 1, j], [k, j1], [k, j1], [k + 1, j], [k + 1, j1]]:
				st.set_color(Color(0.15 + 0.3 * float(v[0]) / rings, tint, 0))
				st.add_vertex(rows[v[0]][v[1]])
	# the top: a little uneven to look at, flat to stand on
	st.set_smooth_group(2)
	var mid := top + Vector3(0, 0.03, 0)
	for j in seg:
		var p: Vector3 = rows[0][j]
		var q: Vector3 = rows[0][(j + 1) % seg]
		for v: Vector3 in [mid, p, q]:
			st.set_color(Color(0.05, tint, 0))
			st.add_vertex(v)
		_rock.append_array([top, q, p])
	for k in rings - 1:
		for j in seg:
			var j1 := (j + 1) % seg
			_rock.append_array([rows[k][j], rows[k][j1], rows[k + 1][j], rows[k][j1], rows[k + 1][j1], rows[k + 1][j]])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Pillar"
	mi.mesh = st.commit()
	mi.material_override = ClimbScenery.rock_material()
	root.add_child(mi)


# ------------------------------------------------------------- the fallen tree

func _log(i: int, c: Dictionary) -> void:
	var a := t.road(i, c["s0"])
	var b := t.road(i, c["s1"])
	var lat := _lat(a, b)
	var fwd := (b - a).normalized()
	var length := a.distance_to(b)
	var bag := TimberBag.new()
	bag.rng.seed = rng.randi()
	var bark := Color(0.34, 0.25, 0.18, 0.8)
	var pts := PackedVector3Array()
	var n := 12
	for k in n + 1:
		var f := float(k) / n
		var m := lerpf(-1.6, length + 1.8, f)
		var p := a + fwd * m + lat * 0.25 * sin(f * 5.0)
		# sunk into the road at both ends, so you step onto it, not up it
		if m < 0.0 or m > length:
			p.y = t.road(i, lerpf(c["s0"], c["s1"], m / length)).y - 0.05 * absf(m if m < 0.0 else m - length)
		else:
			p.y += 0.12 * sin(PI * m / length)
		pts.append(p - Vector3(0, lerpf(0.52, 0.40, f), 0))
	bag.tube(pts, 0.52, 0.40, 16, bark, 0.035, true)
	# roots at the thick end, broken branches along it
	for k in 7:
		var an := TAU * k / 7.0 + rng.randf_range(-0.3, 0.3)
		var out := lat * cos(an) + Vector3.UP * sin(an)
		if out.y > 0.55:
			continue
		var p := pts[0] + out * 0.3
		bag.tube(PackedVector3Array([p, p - fwd * 0.45 + out * 0.35, p - fwd * 0.6 + out * rng.randf_range(0.7, 1.1)]), 0.16, 0.04, 6, bark, 0.06, true)
	for k in 9:
		var q := rng.randi_range(2, n - 2)
		var sd := -1.0 if rng.randf() < 0.5 else 1.0
		var out := (lat * sd + Vector3(0, rng.randf_range(-0.9, 0.05), 0) + fwd * rng.randf_range(0.2, 0.8)).normalized()
		var l := rng.randf_range(0.5, 1.5)
		var p := pts[q] + out * 0.3
		bag.tube(PackedVector3Array([p, p + out * l * 0.5 + Vector3(0, -0.04, 0), p + out * l + Vector3(0, 0.1 * l, 0)]), 0.09, 0.03, 6, bark, 0.05, true)
	bag.commit(root, "FallenTree")
	# its worn upper side, wide enough for two feet
	var last := PackedVector3Array()
	for k in n + 1:
		var f := float(k) / n
		var top := pts[k] + Vector3(0, lerpf(0.52, 0.40, f), 0)
		var row := PackedVector3Array([top - lat * 0.40 + Vector3(0, -0.10, 0), top, top + lat * 0.40 + Vector3(0, -0.10, 0)])
		if k > 0:
			for j in 2:
				_bark.append_array([last[j], row[j], row[j + 1], last[j], row[j + 1], last[j + 1]])
		last = row
	var what := "leg %d log" % i
	_way(a, false, i, what)
	for k in range(2, n - 1):
		_way(pts[k] + Vector3(0, 0.45, 0), false, i, what)
	_way(b, false, i, what)


# ----------------------------------------------------------------- collision

func _collision() -> void:
	var body := StaticBody3D.new()
	body.name = "CourseBody"
	root.add_child(body)
	for part: Array in [[_deck, "=bridge"], [_rock, "=rock"], [_bark, "=wood"], [_walls, "=wood"]]:
		if (part[0] as PackedVector3Array).is_empty():
			continue
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(part[0])
		cs.shape = shape
		TownMesh.Underfoot.tag(cs, part[1])
		body.add_child(cs)
