@tool
extends RefCounted
## The Cathedral of the Long Way Home: older than the outpost, and partly fallen.
## A high nave between two rows of carved drums, a stone vault on ribs with a
## hole the sky comes through, a round end of tall coloured windows, flying
## buttresses, and two towers of which one still has its spire.
##
## TownBuilding (kind "cathedral") calls shell(), then inside(). Everything is
## in the building's frame: the door looks along +Z, the altar is at -Z.
##
##   z  12.5 west front   11.7 .. -8.3 five bays of 4 m   -8.3 .. -12.4 the round end
##   x  0 .. 3.3 nave   3.3 .. 4.1 its wall, on the drums   4.1 .. 7.3 aisle   7.9 outside

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Great := preload("res://scripts/outpost/town/great_rooms.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

const OUT := 7.9            # outer face of the aisle walls
const IN := 7.3
const NAVE := 3.3           # the nave wall's two faces
const NAVE_OUT := 4.1
const DRUM_X := 3.7
const FRONT := 12.5
const Z0 := 11.7
const BAY := 4.0
const APSE := -8.3
const APSE_R := 3.5
const APSE_OUT := 4.1
const SPRING := 4.2         # where the arcade and the aisle vaults spring
const AISLE_RISE := 1.9
const HIGH := 9.0           # where the nave vault springs
const RISE := 4.2
const EAVE := 13.3
const RIDGE := 19.1
const TOWER := Rect2(3.2, 7.4, 5.1, 5.3)      # x, z of the tower at +X
const WHOLE := 1.0          # the side whose tower still stands to the top
const GAP := Vector3(1.7, 1.5, 1.35)          # the hole in the vault: x, z, radius

const STONE := "minster_wall"
const CUT := "minster_wall_cut"
const TRIM := "ancient_smooth"
const WITHIN := "minster_in"
const RIB := "minster_rib"
const WEB := "minster_vault"

## Openings: [middle, half width, sill, springing, rise of the point]
const AISLE_WIN := [0.0, 0.8, 1.6, 4.0, 1.3]
const HIGH_WIN := [0.0, 0.8, 9.4, 10.9, 1.3]
const APSE_WIN := [0.0, 0.6, 2.6, 9.0, 1.1]
const ROSE := Vector2(0, 10.2)
const ROSE_R := 1.95
## Window numbers for art/shaders/stained_glass.gdshader; + OUTSIDE is the same glass seen from the street.
const N_ROSE := 20
const N_AISLE := 30
const N_HIGH := 50
const N_APSE := 70
const OUTSIDE := 100


# ---------------------------------------------------------------- shapes

## Height of a pointed arch (0..1) at u, its distance from the middle (0..1).
static func _pt(u: float) -> float:
	const K := 1.31
	return sqrt(maxf(K * K - pow(minf(absf(u), 1.0) + K - 1.0, 2.0), 0.0)) / sqrt(2.0 * K - 1.0)


## Its slope there.
static func _slope(u: float) -> float:
	return (_pt(u + 0.01) - _pt(u - 0.01)) / 0.02 if absf(u) > 0.01 and absf(u) < 0.985 else (-2.2 if absf(u) >= 0.985 else -0.25) * signf(u)


## An opening's edge from its left foot over the point to its right foot.
static func _outline(h: Array, grow := 0.0, n := 7) -> PackedVector2Array:
	var out := PackedVector2Array()
	var half: float = h[1] + grow
	out.append(Vector2(h[0] - half, h[2] - grow))
	for k in n * 2 + 1:
		var u := -1.0 + float(k) / n
		# crowd the steps toward the foot, where the curve is tight
		u = signf(u) * pow(absf(u), 0.72)
		out.append(Vector2(h[0] + u * half, h[3] + _pt(u) * (float(h[4]) + grow)))
	out.append(Vector2(h[0] + half, h[2] - grow))
	return out


## One face of a wall (x0..x1, y0..y1) in the current frame at depth z, looking
## along `way` (+1 or -1), with an opening left in it.
static func _face(tm: TownMesh, x0: float, x1: float, y0: float, y1: float, hole: Array, z: float, way: float, mat: String, grow := 0.0) -> void:
	var n := Vector3(0, 0, way)
	var nn := [n, n, n, n]
	var rect := func(a: float, b: float, c: float, d: float) -> void:
		if b - a > 0.004 and d - c > 0.004:
			tm.quad(Vector3(a, c, z), Vector3(b, c, z), Vector3(b, d, z), Vector3(a, d, z), mat, [], nn)
	if hole.is_empty():
		rect.call(x0, x1, y0, y1)
		return
	var line := _outline(hole, grow)
	var l := line[0].x
	var r := line[-1].x
	rect.call(x0, l, y0, y1)
	rect.call(r, x1, y0, y1)
	rect.call(l, r, y0, line[0].y)
	for k in range(1, line.size() - 2):
		var a := line[k]
		var b := line[k + 1]
		tm.quad(Vector3(a.x, a.y, z), Vector3(b.x, b.y, z), Vector3(b.x, y1, z), Vector3(a.x, y1, z), mat, [], nn)


## The stone between two outlines at two depths: a splay, a step, a soffit.
static func _band(tm: TownMesh, a: PackedVector2Array, za: float, b: PackedVector2Array, zb: float, mat: String, sill := true, arched := false) -> void:
	var mid := Vector2.ZERO
	for p in a:
		mid += p
	mid /= a.size()
	var dist := 0.0
	for k in (a.size() if sill else a.size() - 1):
		var j := (k + 1) % a.size()
		var p0 := Vector3(a[k].x, a[k].y, za)
		var p1 := Vector3(a[j].x, a[j].y, za)
		var q0 := Vector3(b[k].x, b[k].y, zb)
		var q1 := Vector3(b[j].x, b[j].y, zb)
		var n := (p1 - p0).cross(q0 - p0)
		if n.length_squared() < 1e-9:
			n = (p1 - q1).cross(q0 - q1)
		n = n.normalized()
		var to := Vector3(mid.x, mid.y, (za + zb) * 0.5) - (p0 + q1) * 0.5
		if absf(za - zb) < 0.001:
			n = Vector3.BACK      # (the steps of the portal, seen from the street)
		elif n.dot(to) < 0.0:
			n = -n
		var step := p0.distance_to(p1)
		var deep := p0.distance_to(q0)
		tm.quad(p0, p1, q1, q0, mat, [Vector2(0, dist), Vector2(0, dist + step), Vector2(deep, dist + step), Vector2(deep, dist)] if arched else [Vector2(dist, 0), Vector2(dist + step, 0), Vector2(dist + step, deep), Vector2(dist, deep)], [n, n, n, n])
		dist += step


## A round moulding along an outline.
static func _roll(tm: TownMesh, line: PackedVector2Array, z: float, r: float, mat: String, sides := 6, feet := true) -> void:
	var pts := []
	var rad := []
	for k in line.size():
		if not feet and (k == 0 or k == line.size() - 1):
			continue
		pts.append(Vector3(line[k].x, line[k].y, z))
		rad.append(r)
	tm.tube(pts, rad, mat, sides)


## Teeth cut along an arch, the way the oldest masons did it.
static func _zigzag(tm: TownMesh, hole: Array, grow: float, z: float, mat: String, teeth: int, size := 0.09, r := 0.05) -> void:
	var inner := _outline(hole, grow - size, 12)
	var outer := _outline(hole, grow + size, 12)
	var at := func(line: PackedVector2Array, t: float) -> Vector2:
		var f := 1.0 + t * (line.size() - 3)
		var k := mini(int(f), line.size() - 3)
		return line[k].lerp(line[k + 1], f - k)
	var pts := []
	var rad := []
	for k in teeth * 2 + 1:
		var t := float(k) / (teeth * 2)
		var p: Vector2 = at.call(inner if k % 2 else outer, t)
		pts.append(Vector3(p.x, p.y, z))
		rad.append(r)
	tm.tube(pts, rad, mat, 4)


static func _glass(tm: TownMesh, hole: Array, z: float, way: float, number: int) -> void:
	var line := _outline(hole)
	var n := Vector3(0, 0, way)
	var uv := func(p: Vector2) -> Vector2: return Vector2(number * 10.0 + (p.x - hole[0]) * way, p.y - hole[2])
	for k in range(1, line.size() - 1):
		tm.tri(Vector3(line[0].x, line[0].y, z), Vector3(line[k].x, line[k].y, z), Vector3(line[k + 1].x, line[k + 1].y, z), "stained_glass",
			[uv.call(line[0]), uv.call(line[k]), uv.call(line[k + 1])], [n, n, n])


## Two lights and an eye over them, in stone bars.
static func _tracery(tm: TownMesh, hole: Array, z: float, mat: String, r := 0.05, sides := 5) -> void:
	var half: float = hole[1]
	var sp: float = hole[3]
	tm.tube([Vector3(hole[0], hole[2], z), Vector3(hole[0], sp - 0.05, z)], [r, r], mat, sides)
	for sx: float in [-1.0, 1.0]:
		var sub := _outline([hole[0] + sx * half * 0.5, half * 0.5, sp - 0.6, sp - 0.12, half * 0.75], 0.0, 4)
		_roll(tm, sub, z, r * 0.85, mat, sides, false)
	var c := Vector3(hole[0], sp + float(hole[4]) * 0.5, z)
	var ring := []
	var rad := []
	for k in 13:      # four soft lobes
		var a := TAU * k / 12.0
		ring.append(c + Vector3(cos(a), sin(a), 0) * half * (0.34 + 0.05 * cos(a * 4.0)))
		rad.append(r * 0.85)
	tm.tube(ring, rad, mat, sides)


## Courses of dressed blocks: worn round where you can touch them, plain above.
static func _blocks(tm: TownMesh, foot: Vector3, size: Vector3, r: RandomNumberGenerator, course: float, crumble := 0.0) -> void:
	var low := clampf(4.6 - foot.y, 0.0, size.y)
	if size.y - low < course * 1.5:
		low = size.y
	if low > 0.1:
		Stones.courses(tm, foot, Vector3(size.x, low, size.z), CUT, r, course, 0.0, 3)
	if low < size.y:
		Stones.courses(tm, foot + Vector3(0, low, 0), Vector3(size.x, size.y - low, size.z), CUT, r, course, crumble, 1)


static func _solid(tm: TownMesh, c: Vector3, size: Vector3, mat := STONE) -> void:
	var s := BoxShape3D.new()
	s.size = size
	tm.add_shape(s, Transform3D(Basis(), c), mat)


## A slender shaft with a base and a leafy capital; foot at p.
static func _col(tm: TownMesh, p: Vector3, h: float, r: float, mat: String, sides := 9) -> void:
	J.stamp(tm, "minster_col/%.2f/%.3f/%s/%d" % [h, r, mat, sides], Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		var top := minf(r * 3.4, h * 0.2)
		J.turned(t, Vector3.ZERO, [Vector2(r * 1.75, 0), Vector2(r * 1.7, r * 0.7), Vector2(r * 1.3, r * 1.4), Vector2(r, r * 2.0), Vector2(r * 0.94, h - top),
			Vector2(r * 1.22, h - top * 0.9), Vector2(r * 1.05, h - top * 0.8), Vector2(r * 1.85, h - top * 0.2), Vector2(r * 1.85, h)], sides, mat))


## A stone spike with buds up its edges.
static func _pinnacle(tm: TownMesh, fine: TownMesh, p: Vector3, half: float, h: float, broken := false) -> void:
	var top := h * (0.45 if broken else 1.0)
	var r1 := half * 1.05 * (1.0 - top / h) + 0.02
	tm.lathe(p, [Vector2(half * 1.5, -0.12), Vector2(half * 1.5, 0.06), Vector2(half * 1.05, 0.16), Vector2(r1, top), Vector2(0, top + (0.05 if broken else 0.0))], 4, TRIM, Vector3.ZERO, false, 1.0, PI / 4)
	if broken:
		return
	for k in 3:
		var t := 0.24 + k * 0.24
		for q in 4:
			var a := TAU * q / 4.0 + PI / 4
			var d := Vector3(cos(a), 0, sin(a))
			var at := p + d * half * 1.05 * (1.0 - t) + Vector3(0, t * h, 0)
			fine.tube([at, at + d * 0.09 + Vector3(0, 0.03, 0), at + d * 0.1 + Vector3(0, 0.12, 0)], [0.05, 0.045, 0.012], TRIM, 4)
	fine.blob(p + Vector3(0, h, 0), Vector3(0.11, 0.13, 0.11), TRIM, 7, 5)


## A round moulding or a square course from a to b along a wall.
static func _course(tm: TownMesh, a: Vector3, b: Vector3, deep: float, high: float, mat := TRIM) -> void:
	J.beam(tm, a, b, deep, high, mat, int(absf(a.x * 7.0 + a.y * 13.0 + a.z * 3.0)), {"arris": high * 0.28, "rough": 0.008, "parts": 1 if mat == RIB else clampi(int(a.distance_to(b) / 1.6), 1, 5)})


## A slope of old slates (or webs of anything) between two lines, sagging a little.
static func _slope_of(tm: TownMesh, a0: Vector3, a1: Vector3, b0: Vector3, b1: Vector3, nu: int, nv: int, mat: String, sag: float, skip := Callable(), turn := 1.0) -> void:
	var long := a0.distance_to(a1)
	var high := a0.distance_to(b0)
	var n := (a1 - a0).cross(b0 - a0).normalized()
	if n.y < 0.0:
		n = -n
	var at := func(u: float, v: float) -> Vector3:
		var p := a0.lerp(a1, u).lerp(b0.lerp(b1, u), v)
		return p + Vector3(0, -sag * sin(v * PI) * (0.7 + 0.5 * sin(u * 9.0 + 1.0)) + 0.03 * sin(u * 23.0) * sin(v * 7.0), 0)
	for i in nu:
		for k in nv:
			var u0 := float(i) / nu
			var u1 := float(i + 1) / nu
			var v0 := float(k) / nv
			var v1 := float(k + 1) / nv
			var mid: Vector3 = at.call((u0 + u1) * 0.5, (v0 + v1) * 0.5)
			if skip.is_valid() and skip.call(mid):
				continue
			var m := n * turn
			tm.quad(at.call(u0, v0), at.call(u1, v0), at.call(u1, v1), at.call(u0, v1), mat, [Vector2(u0 * long, v0 * high), Vector2(u1 * long, v0 * high), Vector2(u1 * long, v1 * high), Vector2(u0 * long, v1 * high)], [m, m, m, m])


# ---------------------------------------------------------------- outside

static func shell(b) -> void:
	var tm: TownMesh = b.tm
	b.top_y = EAVE
	b.top_hw = NAVE_OUT
	b.top_hd = b.hd
	b.markers["_ridge"] = Vector3(0, RIDGE, 0)
	b.markers["_sag"] = Vector3.ZERO
	_aisles(b)
	await Pace.rest("cathedral: aisles")
	_buttresses(b)
	await Pace.rest("cathedral: buttresses")
	_roofs(b)
	await Pace.rest("cathedral: roofs")
	_round_end(b)
	await Pace.rest("cathedral: round end")
	for s: float in [-1.0, 1.0]:
		_tower(b, s)
		await Pace.rest("cathedral: tower")
	_west_front(b)
	await Pace.rest("cathedral: west front")
	_overgrown(b)
	# what stops you
	for s: float in [-1.0, 1.0]:
		_solid(tm, Vector3(s * (IN + 0.4), 4.0, -0.7), Vector3(0.8, 8.0, 16.4))
		_solid(tm, Vector3(s * 5.6, 4.0, APSE - 0.3), Vector3(4.6, 8.0, 0.6))
		_solid(tm, Vector3(s * 5.75, 8.0, 12.2), Vector3(5.1, 16.0, 1.0))
		_solid(tm, Vector3(s * 7.8, 8.0, 10.05), Vector3(1.0, 16.0, 5.3))
		_solid(tm, Vector3(s * 2.35, 4.0, 12.35), Vector3(2.06, 8.0, 1.4))
	_solid(tm, Vector3(0, 6.6, 12.35), Vector3(2.7, 4.6, 1.4))


static func _aisles(b) -> void:
	var tm: TownMesh = b.tm
	var fine: TownMesh = b.trade
	for s: float in [-1.0, 1.0]:
		for k in range(1, 5):
			var zc := Z0 - BAY * k - BAY * 0.5
			var number := k + (4 if s > 0.0 else 0)
			var tail := 0.6 if k == 4 else 0.0
			var x0 := -2.0 - (tail if s < 0.0 else 0.0)
			var x1 := 2.0 + (tail if s > 0.0 else 0.0)
			# the aisle's wall
			tm.push_at(Vector3(s * OUT, 0, zc), s * 90.0)
			fine.push(tm.xf)
			_face(tm, x0, x1, -0.4, 6.6, AISLE_WIN, 0.0, 1.0, STONE, 0.13)
			_band(tm, _outline(AISLE_WIN, 0.13), 0.0, _outline(AISLE_WIN), -0.3, TRIM)
			_glass(tm, AISLE_WIN, -0.27, 1.0, N_AISLE + number + OUTSIDE)
			_roll(tm, _outline(AISLE_WIN, 0.2), 0.03, 0.075, TRIM, 6)
			_tracery(fine, AISLE_WIN, -0.2, TRIM)
			_course(tm, Vector3(x0, 0.18, 0.05), Vector3(x1, 0.18, 0.05), 0.36, 0.95, CUT)
			_course(tm, Vector3(x0, 1.36, 0.05), Vector3(x1, 1.36, 0.05), 0.3, 0.16)
			_course(tm, Vector3(x0, 6.5, 0.1), Vector3(x1, 6.5, 0.1), 0.42, 0.26)
			for q in 6:
				J.stamp(fine, "minster_corbel/%d" % (q % 3), Transform3D(Basis(), Vector3(-1.6 + q * 0.64, 6.36, 0.0)), 0, _corbel.bind(q % 3))
			tm.pop()
			# the nave's wall over the aisle roof
			tm.push_at(Vector3(s * NAVE_OUT, 0, zc), s * 90.0)
			fine.pop()
			fine.push(tm.xf)
			_face(tm, -2.0, 2.0, 6.2, EAVE, HIGH_WIN, 0.0, 1.0, STONE, 0.12)
			_band(tm, _outline(HIGH_WIN, 0.12), 0.0, _outline(HIGH_WIN), -0.3, TRIM)
			_glass(tm, HIGH_WIN, -0.27, 1.0, N_HIGH + number + OUTSIDE)
			_roll(tm, _outline(HIGH_WIN, 0.19), 0.03, 0.07, TRIM, 6)
			_tracery(fine, HIGH_WIN, -0.2, TRIM)
			_course(tm, Vector3(-2, EAVE - 0.1, 0.12), Vector3(2, EAVE - 0.1, 0.12), 0.5, 0.3)
			tm.pop()
			fine.pop()
		# the aisle's end, beside the round end, up to its sloping roof
		var z := APSE - 0.6
		var back := Vector3.FORWARD
		var bn := [back, back, back, back]
		tm.quad(Vector3(s * NAVE_OUT * 0.9, -0.4, z), Vector3(s * OUT, -0.4, z), Vector3(s * OUT, 6.6, z), Vector3(s * NAVE_OUT * 0.9, 9.1, z), STONE, [], bn)
		_course(tm, Vector3(s * 4.2, 0.18, z - 0.05), Vector3(s * (OUT + 0.1), 0.18, z - 0.05), 0.36, 0.95, CUT)
		_course(tm, Vector3(s * 4.0, 9.12, z), Vector3(s * (OUT + 0.3), 6.62, z), 0.45, 0.24)


## Under the eaves: a worn little head, a knot or a plain stone.
static func _corbel(t: TownMesh, which: int) -> void:
	t.push(Transform3D(Basis(), Vector3(0, 0, 0.1)))
	t.tube([Vector3(0, -0.2, -0.12), Vector3(0, -0.13, 0.04), Vector3(0, 0.08, 0.12)], [0.07, 0.1, 0.12], TRIM, 6)
	if which == 1:
		t.blob(Vector3(0, -0.07, 0.12), Vector3(0.1, 0.12, 0.1), "ancient_statue", 6, 4)
	elif which == 2:
		t.blob(Vector3(0, -0.02, 0.14), Vector3(0.13, 0.08, 0.08), "ancient_statue", 6, 4)
	t.pop()


static func _buttresses(b) -> void:
	var tm: TownMesh = b.tm
	var fine: TownMesh = b.trade
	var r := J.dice(812)
	for s: float in [-1.0, 1.0]:
		for k in range(2, 6):
			var z := Z0 - BAY * k
			var foot := Vector3(s * (OUT + 0.58), -0.3, z)
			tm.box(foot + Vector3(0, 3.2, 0), Vector3(1.0, 6.4, 0.78), CUT, Vector3.ZERO, false)
			_blocks(tm, foot, Vector3(1.24, 6.6, 0.95), r, 0.72, 0.0)
			tm.box(foot + Vector3(-s * 0.12, 7.9, 0), Vector3(0.75, 3.0, 0.55), CUT, Vector3.ZERO, false)
			_blocks(tm, foot + Vector3(-s * 0.12, 6.6, 0), Vector3(0.92, 2.9, 0.72), r, 0.72, 0.0)
			_solid(tm, foot + Vector3(0, 3.3, 0), Vector3(1.24, 6.6, 0.95))
			# shed stones where it steps in
			tm.hewn(foot + Vector3(s * 0.45, 6.62, 0), Vector3(0.55, 0.2, 1.05), TRIM, Vector3(0, 0, -s * 38.0), false)
			_pinnacle(tm, fine, foot + Vector3(-s * 0.12, 9.6, 0), 0.42, 2.3, k == 4 and s < 0.0)
			# and the arm it holds the high wall up with
			var from := Vector3(s * (OUT + 0.25), 8.6, z)
			var to := Vector3(s * NAVE_OUT, 11.4, z)
			var arc := PackedVector3Array()
			for q in 8:
				var t := q / 7.0
				arc.append(Vector3(lerpf(from.x, to.x, t), lerpf(from.y, to.y, sin(t * PI * 0.5)), z))
			J.sweep(tm, arc, 0.42, 0.36, TRIM, 40 + k, {"arris": 0.05, "rough": 0.012})
			var top0 := from + Vector3(0, 0.75, 0)
			var top1 := to + Vector3(0, 1.25, 0)
			J.beam(tm, top0, top1, 0.52, 0.24, TRIM, 60 + k, {"arris": 0.05, "rough": 0.012, "parts": 4})
			for side: float in [-1.0, 1.0]:
				var n := Vector3(0, 0, side)
				for q in 7:
					var off := Vector3(0, 0, side * 0.17)
					tm.quad(arc[q] + off, arc[q + 1] + off, top0.lerp(top1, (q + 1) / 7.0) + off, top0.lerp(top1, q / 7.0) + off, STONE, [], [n, n, n, n])


static func _roof_gap(p: Vector3) -> bool:
	var d := Vector2(p.x - GAP.x, (p.z - GAP.y) * 0.8).length()
	return p.x > 0.35 and d < GAP.z * 1.45 + 0.3 * sin(p.z * 5.0 + p.x * 3.0)


static func _roofs(b) -> void:
	var tm: TownMesh = b.tm
	for s: float in [-1.0, 1.0]:
		var e := s * (NAVE_OUT + 0.45)
		_slope_of(tm, Vector3(e, EAVE - 0.05, FRONT - 0.2), Vector3(e, EAVE - 0.05, APSE - 0.5), Vector3(0, RIDGE, FRONT - 0.2), Vector3(0, RIDGE - 0.1, APSE - 0.5), 42, 14, "slate", 0.13, _roof_gap if s > 0.0 else Callable())
		_slope_of(tm, Vector3(s * (OUT + 0.42), 6.5, TOWER.position.y + 0.1), Vector3(s * (OUT + 0.42), 6.5, APSE - 0.75), Vector3(s * NAVE_OUT, 9.12, TOWER.position.y + 0.1), Vector3(s * NAVE_OUT, 9.12, APSE - 0.75), 14, 5, "slate", 0.08)
	_course(tm, Vector3(0, RIDGE + 0.05, FRONT - 0.3), Vector3(0, RIDGE - 0.05, APSE - 0.6), 0.34, 0.26)
	# the gap: bare rafters, one of them snapped, and the ragged underside of the slates round it
	var slope := (Vector3(NAVE_OUT + 0.45, EAVE - 0.05, 0) - Vector3(0, RIDGE, 0))
	for k in 6:
		var z := GAP.y - 2.5 + k * 1.0
		var a := Vector3(0.05, RIDGE - 0.28, z)
		var c := a + slope * 0.96
		if k == 3:
			J.beam(tm, a, a.lerp(c, 0.24), 0.17, 0.2, "timber_old", 90, {"bow": Vector3(0, -0.08, 0)})
			J.beam(tm, a.lerp(c, 0.7), c, 0.17, 0.2, "timber_old", 91)
			continue
		J.beam(tm, a, c, 0.17, 0.2, "timber_old", 80 + k, {"bow": Vector3(0, -0.06 * (k % 3), 0)})
	for v: float in [0.3, 0.52, 0.74]:
		var p := Vector3(0.05, RIDGE - 0.14, 0) + slope * v
		J.beam(tm, p + Vector3(0, 0, GAP.y - 2.9), p + Vector3(0, 0, GAP.y + (2.9 if v != 0.52 else -0.3)), 0.05, 0.09, "timber_old", int(v * 100.0))
	_slope_of(tm, Vector3(0.05, RIDGE - 0.22, GAP.y + 3.2), Vector3(0.05, RIDGE - 0.22, GAP.y - 3.2), Vector3(0.05, RIDGE - 0.22, GAP.y + 3.2) + slope, Vector3(0.05, RIDGE - 0.22, GAP.y - 3.2) + slope, 13, 14, "boards_grey", 0.0, _roof_gap, -1.0)
	_slope_of(tm, Vector3(0.05, RIDGE - 0.2, GAP.y + 3.2), Vector3(0.05, RIDGE - 0.2, GAP.y - 3.2), Vector3(0.05, RIDGE - 0.2, GAP.y + 3.2) + slope, Vector3(0.05, RIDGE - 0.2, GAP.y - 3.2) + slope, 13, 14, "boards_grey", 0.0, _roof_gap)      # their upper side, where the slates have slid off them
	# what the gap lets you see, from the vault below or the hills above: the boards
	# under the other slope, and the attic's walls
	var far := slope * Vector3(-1, 1, 1)
	_slope_of(tm, Vector3(-0.05, RIDGE - 0.3, GAP.y + 7.5), Vector3(-0.05, RIDGE - 0.3, GAP.y - 7.5), Vector3(-0.05, RIDGE - 0.3, GAP.y + 7.5) + far, Vector3(-0.05, RIDGE - 0.3, GAP.y - 7.5) + far, 15, 6, "boards_grey", 0.0, Callable(), -1.0)
	for s: float in [-1.0, 1.0]:
		var x := s * (NAVE_OUT - 0.1)
		var into := Vector3(-s, 0, 0)
		tm.quad(Vector3(x, 12.3, GAP.y + 7.5), Vector3(x, 12.3, GAP.y - 7.5), Vector3(x, EAVE, GAP.y - 7.5), Vector3(x, EAVE, GAP.y + 7.5), STONE, [], [into, into, into, into])
		# and the last of the high wall outside, up behind the eaves
		var top := EAVE + 0.45
		tm.quad(Vector3(x + s * 0.07, 12.3, FRONT - 0.3), Vector3(x + s * 0.07, 12.3, APSE - 0.4), Vector3(x + s * 0.07, top, APSE - 0.4), Vector3(x + s * 0.07, top, FRONT - 0.3), STONE, [], [-into, -into, -into, -into])
	# the gable over the round end
	var n := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	tm.tri(Vector3(-NAVE_OUT, EAVE - 0.2, APSE - 0.45), Vector3(NAVE_OUT, EAVE - 0.2, APSE - 0.45), Vector3(0, RIDGE - 0.1, APSE - 0.45), STONE, [], n)
	for s: float in [-1.0, 1.0]:
		_course(tm, Vector3(s * (NAVE_OUT + 0.5), EAVE - 0.05, APSE - 0.5), Vector3(0, RIDGE + 0.15, APSE - 0.5), 0.4, 0.3)


## Where a corner of the round end stands; i 0..5, from +X round the back to -X.
static func _corner(i: int, r: float) -> Vector3:
	var a := PI * i / 5.0
	return Vector3(cos(a) * r, 0, APSE - sin(a) * r)


## The frame of one of its five sides, +Z outward, on the outer face.
static func _side(i: int) -> Transform3D:
	var mid := (_corner(i, APSE_OUT) + _corner(i + 1, APSE_OUT)) * 0.5
	var out := (mid - Vector3(0, 0, APSE)).normalized()
	return Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), mid)


static func _round_end(b) -> void:
	var tm: TownMesh = b.tm
	var fine: TownMesh = b.trade
	var r := J.dice(77)
	var half := APSE_OUT * sin(PI / 10.0)
	for i in 5:
		tm.push(_side(i))
		fine.push(_side(i))
		_face(tm, -half, half, -0.4, EAVE, APSE_WIN, 0.0, 1.0, STONE, 0.12)
		_band(tm, _outline(APSE_WIN, 0.12), 0.0, _outline(APSE_WIN), -0.3, TRIM)
		_glass(tm, APSE_WIN, -0.27, 1.0, N_APSE + i + OUTSIDE)
		_roll(tm, _outline(APSE_WIN, 0.18), 0.03, 0.07, TRIM, 6)
		_tracery(fine, APSE_WIN, -0.2, TRIM, 0.045)
		_course(tm, Vector3(-half, 0.18, 0.05), Vector3(half, 0.18, 0.05), 0.36, 0.95, CUT)
		_course(tm, Vector3(-half, 2.3, 0.05), Vector3(half, 2.3, 0.05), 0.3, 0.16)
		_course(tm, Vector3(-half - 0.05, EAVE - 0.1, 0.1), Vector3(half + 0.05, EAVE - 0.1, 0.1), 0.5, 0.3)
		tm.pop()
		fine.pop()
		var e0 := _corner(i, APSE_OUT + 0.5) + Vector3(0, EAVE - 0.02, 0)
		var e1 := _corner(i + 1, APSE_OUT + 0.5) + Vector3(0, EAVE - 0.02, 0)
		var tip := Vector3(0, RIDGE - 1.1, APSE - 0.35)
		_slope_of(tm, e0, e1, tip, tip, 5, 8, "slate", 0.05)
		tm.tube([e0, e0.lerp(tip, 0.5) + Vector3(0, 0.02, 0), tip], [0.09, 0.09, 0.09], "slate", 5)
		_shape_between(tm, _corner(i, 3.8), _corner(i + 1, 3.8))
	for i in range(1, 5):
		var out := (_corner(i, 1.0) - Vector3(0, 0, APSE)).normalized()
		tm.push(Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), _corner(i, APSE_OUT + 0.16)))
		fine.push(tm.xf)
		tm.box(Vector3(0, 5.6, 0), Vector3(0.42, 11.6, 0.5), CUT, Vector3.ZERO, false)
		_blocks(tm, Vector3(0, -0.3, 0.05), Vector3(0.56, 11.9, 0.72), r, 0.8, 0.0)
		tm.pop()
		var foot := _corner(i, APSE_OUT + 0.18) + Vector3(0, 11.6, 0)
		fine.pop()
		_pinnacle(tm, fine, foot, 0.34, 2.6, i == 3)


static func _shape_between(tm: TownMesh, a: Vector3, c: Vector3) -> void:
	var s := BoxShape3D.new()
	s.size = Vector3(a.distance_to(c) + 0.2, 10.0, 0.6)
	var d := (c - a).normalized()
	tm.add_shape(s, Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), (a + c) * 0.5 + Vector3(0, 5, 0)), STONE)


# ---------------------------------------------------------------- the towers

const T_WIN := [0.0, 0.7, 2.0, 4.2, 1.2]
const T_BLIND := [0.0, 0.62, 8.2, 10.9, 1.0]
const T_BELL := [0.0, 0.95, 14.6, 17.3, 1.5]
const T_TOP := 20.0


static func _tower(b, s: float) -> void:
	var tm: TownMesh = b.tm
	var fine: TownMesh = b.trade
	var stands := s == WHOLE
	var c := Vector3(s * TOWER.get_center().x, 0, TOWER.get_center().y)
	var hx := TOWER.size.x * 0.5
	var hz := TOWER.size.y * 0.5
	var r := J.dice(300 + int(s))
	# [frame, half width, which: 0 street, 1 outer side, 2 back, 3 toward the nave]
	var sides := [[Vector3(0, 0, hz), 0.0, hx, 0], [Vector3(s * hx, 0, 0), s * 90.0, hz, 1], [Vector3(0, 0, -hz), 180.0, hx, 2], [Vector3(-s * hx, 0, 0), -s * 90.0, hz, 3]]
	for e: Array in sides:
		var half: float = e[2]
		var which: int = e[3]
		tm.push_at(c + (e[0] as Vector3), e[1])
		fine.push(tm.xf)
		if which < 2:      # the ground floor: a window into the aisle
			_face(tm, -half, half, -0.4, 7.2, T_WIN, 0.0, 1.0, STONE, 0.14)
			_band(tm, _outline(T_WIN, 0.14), 0.0, _outline(T_WIN), -0.32, TRIM)
			_glass(tm, T_WIN, -0.3, 1.0, N_AISLE + 10 + which + (2 if s > 0.0 else 0) + OUTSIDE)
			_roll(tm, _outline(T_WIN, 0.21), 0.03, 0.08, TRIM, 6)
			_tracery(fine, T_WIN, -0.22, TRIM)
			_course(tm, Vector3(-half, 0.18, 0.05), Vector3(half, 0.18, 0.05), 0.4, 0.95, CUT)
			_course(tm, Vector3(-half, 7.2, 0.06), Vector3(half, 7.2, 0.06), 0.42, 0.26)
		var low := 7.2 if which < 2 else 6.0
		# the middle: two tall niches; the street side has a watcher in one deep one
		if which == 0:
			var niche := [0.0, 0.85, 7.7, 10.2, 1.4]
			_face(tm, -half, half, low, 13.6, niche, 0.0, 1.0, STONE)
			_band(tm, _outline(niche), 0.0, _outline(niche), -0.75, WITHIN)
			_glass_of(tm, niche, -0.74, "ancient_dark")
			_roll(tm, _outline(niche, 0.09), 0.02, 0.09, TRIM, 6)
			_zigzag(fine, niche, 0.28, 0.03, TRIM, 13)
			fine.push(Transform3D(Basis(Vector3.UP, 0.12 * s), Vector3(0, 7.72, -0.28)))
			_saint(fine, 2.55, "minster_statue_old", s < 0.0)
			fine.pop()
		else:
			for sx: float in [-1.0, 1.0]:
				var n: Array = T_BLIND.duplicate()
				n[0] = sx * half * 0.42
				_face(tm, minf(0.0, sx * half), maxf(0.0, sx * half), low, 13.6, n, 0.0, 1.0, STONE)
				_band(tm, _outline(n), 0.0, _outline(n), -0.3, TRIM)
				_glass_of(tm, n, -0.29, "ancient_dark" if which < 3 else STONE)
				_roll(tm, _outline(n, 0.07), 0.02, 0.06, TRIM, 5)
		_course(tm, Vector3(-half - 0.05, 13.6, 0.08), Vector3(half + 0.05, 13.6, 0.08), 0.46, 0.3)
		if stands:
			_face(tm, -half, half, 13.6, T_TOP, T_BELL, 0.0, 1.0, STONE, 0.12)
			_band(tm, _outline(T_BELL, 0.12), 0.0, _outline(T_BELL), -0.55, TRIM)
			_glass_of(tm, T_BELL, -0.56, "ancient_dark")
			_roll(tm, _outline(T_BELL, 0.2), 0.03, 0.08, TRIM, 6)
			_zigzag(fine, T_BELL, 0.42, 0.03, TRIM, 14)
			tm.tube([Vector3(0, 14.6, -0.2), Vector3(0, 17.4, -0.2)], [0.09, 0.09], TRIM, 6)
			for k in 7:      # the boards that let the bell out and keep the rain off
				tm.box(Vector3(0, 14.95 + k * 0.42, -0.36), Vector3(1.86 if k < 6 else 1.5, 0.05, 0.36), "timber_old", Vector3(38, 0, 0), false)
			_course(tm, Vector3(-half - 0.1, T_TOP, 0.12), Vector3(half + 0.1, T_TOP, 0.12), 0.6, 0.36)
			for q in 6:
				J.stamp(fine, "minster_corbel/%d" % ((q + which) % 3), Transform3D(Basis(), Vector3((q - 2.5) * 0.78, T_TOP - 0.18, 0.02)), 0, _corbel.bind((q + which) % 3))
				tm.hewn(Vector3((q - 2.5) * 0.86, T_TOP + 0.5, 0.0), Vector3(0.5, 0.74, 0.34), STONE, Vector3.ZERO, false)
		else:
			_ragged(tm, half, which, r)
		tm.pop()
		fine.pop()
	# the corners, clasped in big blocks, thinner as they climb
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := c + Vector3(sx * (hx - 0.12), 0, sz * (hz - 0.12))
			var hidden := sx == -s and sz < 0.0
			var y0 := 12.0 if hidden else -0.3
			var top := T_TOP + 0.3 if stands else [16.8, 14.6, 18.6, 15.6][int(sx + 1.0) + int(sz > 0.0)] as float
			if not hidden:
				tm.box(at + Vector3(0, 6.4, 0), Vector3(0.8, 13.4, 0.8), CUT, Vector3.ZERO, false)
				_blocks(tm, at + Vector3(0, y0, 0), Vector3(1.0, 13.9, 1.0), r, 0.85, 0.0)
			tm.box(at + Vector3(0, (13.4 + top) * 0.5 - 0.3, 0), Vector3(0.62, top - 13.8, 0.62), CUT, Vector3.ZERO, false)
			_blocks(tm, at + Vector3(0, 13.6, 0), Vector3(0.8, top - 13.6, 0.8), r, 0.8, 0.0 if stands else 0.4)
			if stands:
				_pinnacle(tm, fine, at + Vector3(0, top + 0.1, 0), 0.4, 2.7)
	if stands:
		# a tall eight-sided spire, leaning a hand's breadth after all this time
		var up := c + Vector3(0, T_TOP + 0.1, 0)
		var prof := []
		for k in 9:
			var t := k / 8.0
			prof.append(Vector2(2.3 * (1.0 - t) + 0.05 + 0.18 * pow(1.0 - t, 6.0), t * 10.2))
		tm.lathe(up, prof, 8, "slate", Vector3(0.28, 0, -0.12), false, 1.0, PI / 8.0)
		for q in 8:
			var a := TAU * q / 8.0 + PI / 8.0
			tm.tube(range(5).map(func(k: int) -> Vector3:
				var t := k / 4.0
				return up + Vector3(cos(a), 0, sin(a)) * (2.36 * (1.0 - t) + 0.05) + Vector3(0.28, 0, -0.12) * t * t + Vector3(0, t * 10.2, 0)), [0.085, 0.08, 0.07, 0.06, 0.05], TRIM, 4)
		var tip := up + Vector3(0.28, 10.2, -0.12)
		fine.tube([tip, tip + Vector3(0, 1.3, 0)], [0.05, 0.03], "iron", 6)
		sun(fine, tip + Vector3(0, 1.5, 0), 0.34, "brass")
		tm.box(c + Vector3(0, T_TOP, 0), Vector3(hx * 2.0 - 0.2, 0.2, hz * 2.0 - 0.2), "stone_dark", Vector3.ZERO, false)
	else:
		tm.box(c + Vector3(0, 13.7, 0), Vector3(hx * 2.0 - 0.3, 0.3, hz * 2.0 - 0.3), "ancient_bed", Vector3.ZERO, false)
		for k in 16:      # what came down stayed where it fell
			tm.hewn(c + Vector3(r.randf_range(-1.7, 1.7), 13.95 + r.randf() * 0.5, r.randf_range(-1.7, 1.7)), Vector3(r.randf_range(0.4, 0.9), r.randf_range(0.3, 0.5), r.randf_range(0.4, 0.7)), STONE, Vector3(r.randf_range(-30, 30), r.randf_range(0, 180), r.randf_range(-30, 30)), false)


static func _glass_of(tm: TownMesh, hole: Array, z: float, mat: String) -> void:
	var line := _outline(hole)
	for k in range(1, line.size() - 1):
		tm.tri(Vector3(line[0].x, line[0].y, z), Vector3(line[k].x, line[k].y, z), Vector3(line[k + 1].x, line[k + 1].y, z), mat, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])


## The top of the fallen tower: walls that stop where they broke, block by block.
static func _ragged(tm: TownMesh, half: float, which: int, r: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 40 + which
	noise.frequency = 0.42
	var n := 11
	var step := half * 2.0 / n
	for k in n:
		var x := -half + k * step
		var mid := x + step * 0.5
		var h: float = [16.4, 17.6, 15.4, 15.0][which] + noise.get_noise_1d(mid * 1.7 + which * 9.0) * 3.4
		if absf(mid) < 1.0:
			h = 14.6 + 0.3 * float(k % 2)      # the bell opening: only its sill is left
		h = 13.6 + snappedf(maxf(h - 13.6, 0.5), 0.42)
		tm.box(Vector3(mid, (13.6 + h) * 0.5, -0.3), Vector3(step, h - 13.6, 0.6), STONE, Vector3.ZERO, false, 8)
		if r.randf() < 0.75:
			tm.hewn(Vector3(mid + r.randf_range(-0.1, 0.1), h + 0.14, -0.3), Vector3(step * r.randf_range(0.8, 1.3), r.randf_range(0.28, 0.44), 0.62), STONE, Vector3(r.randfn(0, 4), r.randfn(0, 9), r.randfn(0, 5)), false)


## A sun on its road: the sign of the house. Looks along +Z.
static func sun(tm: TownMesh, c: Vector3, r: float, mat: String) -> void:
	var ring := []
	var rad := []
	for k in 21:
		var a := TAU * k / 20.0
		ring.append(c + Vector3(cos(a), sin(a), 0) * r)
		rad.append(r * 0.13)
	tm.tube(ring, rad, mat, 6)
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var d := Vector3(cos(a), sin(a), 0)
		tm.tube([c + d * r * 1.05, c + d * r * (1.75 if k % 2 else 1.45)], [r * 0.13, r * 0.02], mat, 5)
	tm.tube(range(9).map(func(k: int) -> Vector3:
		var t := k / 8.0
		return c + Vector3(0.28 * r * sin(t * 6.0) * (1.0 - t * 0.6), lerpf(-0.95, 0.35, t) * r, 0.02)), range(9).map(func(k: int) -> float: return r * lerpf(0.15, 0.05, k / 8.0)), mat, 6)


# ---------------------------------------------------------------- the west front

## Where the door hangs, for TownBuilding: [z, half width, clear height, half width of the hole, its height]
const DOOR := [12.12, 1.16, 3.18, 1.36, 3.5]
const PORTAL_OUT := [0.0, 2.2, -0.4, 2.75, 2.35]
const PORTAL_IN := [0.0, 1.24, -0.4, 2.75, 1.4]


static func _west_front(b) -> void:
	var tm: TownMesh = b.tm
	var fine: TownMesh = b.trade
	var x := TOWER.position.x + 0.05
	var lead := FRONT + 0.6      # the porch stands out this far
	# porch: its face, its two cheeks, a steep little gable
	_face(tm, -2.65, 2.65, -0.4, 5.35, PORTAL_OUT, lead, 1.0, STONE)
	var back := [Vector3.BACK, Vector3.BACK, Vector3.BACK]
	tm.tri(Vector3(-2.65, 5.35, lead), Vector3(2.65, 5.35, lead), Vector3(0, 7.75, lead), STONE, [], back)
	for s: float in [-1.0, 1.0]:
		var n := Vector3(s, 0, 0)
		tm.quad(Vector3(s * 2.65, -0.4, FRONT), Vector3(s * 2.65, -0.4, lead), Vector3(s * 2.65, 5.35, lead), Vector3(s * 2.65, 5.35, FRONT), STONE, [], [n, n, n, n])
		_face(tm, minf(s * 2.6, s * x), maxf(s * 2.6, s * x), -0.4, 5.3, [], FRONT, 1.0, STONE)
		var up := Vector3(s * 0.67, 0.74, 0)
		tm.quad(Vector3(s * 2.75, 5.3, FRONT), Vector3(s * 2.75, 5.3, lead + 0.08), Vector3(0, 7.8, lead + 0.08), Vector3(0, 7.8, FRONT), "slate", [], [up, up, up, up])
		_course(tm, Vector3(s * 2.85, 5.3, lead + 0.02), Vector3(0, 7.86, lead + 0.02), 0.3, 0.26)
		_course(tm, Vector3(s * 2.2, 0.18, lead + 0.04), Vector3(s * 2.72, 0.18, lead + 0.04), 0.3, 0.95, CUT)
	# five orders of arches, one inside the other, each on its own pair of shafts
	const ORDERS := 5
	var ring := func(j: int) -> Array:
		var t := float(j) / ORDERS
		return [0.0, lerpf(PORTAL_OUT[1], PORTAL_IN[1], t), -0.4, 2.75, lerpf(PORTAL_OUT[4], PORTAL_IN[4], t)]
	var z_of := func(j: int) -> float: return lerpf(lead, DOOR[0] - 0.02, float(j) / ORDERS)
	for j in ORDERS:
		var o0 := _outline(ring.call(j))
		var o1 := _outline(ring.call(j + 1))
		var z0: float = z_of.call(j)
		var z1: float = z_of.call(j + 1)
		_band(tm, o0, z0, o0, z1, TRIM, false)
		_band(tm, o0, z1, o1, z1, TRIM, false)
		var g: Array = ring.call(j)
		var at := Vector3(g[1] - 0.085, 0.0, z1 + 0.1)
		for s: float in [-1.0, 1.0]:
			_col(tm, Vector3(s * at.x, 0.06, at.z), 2.72, 0.068, TRIM, 8)
		if j % 2 == 0:
			_roll(tm, _outline(g, -0.085), z1 + 0.1, 0.075, TRIM, 6, false)
		else:
			_zigzag(tm, g, -0.09, z1 + 0.09, TRIM, 15, 0.07, 0.05)
	# the stone over the door, and the sun that has shone on it longest
	tm.box(Vector3(0, 3.9, 11.92), Vector3(2.9, 0.86, 0.3), TRIM, Vector3.ZERO, false)
	var head := [0.0, 1.33, 2.35, 2.58, 0.84]      # clear of the leaves as they open
	_face(tm, -1.36, 1.36, 2.4, 4.3, head, 12.15, 1.0, TRIM)
	_band(tm, _outline(head), 12.15, _outline(head), 12.05, TRIM, false)
	_roll(tm, _outline(head, 0.03), 12.15, 0.035, TRIM, 6, false)
	sun(fine, Vector3(0, 3.76, 12.165), 0.19, "brass")      # gilded once, so it tells from the road
	for s: float in [-1.0, 1.0]:      # the road to it, winding up from either side
		fine.tube(range(12).map(func(k: int) -> Vector3:
			var t := k / 11.0
			return Vector3(s * lerpf(1.02, 0.38, t), lerpf(3.1, 3.66, t) + 0.05 * sin(t * 12.0), 12.155)), range(12).map(func(k: int) -> float: return lerpf(0.042, 0.02, k / 11.0)), TRIM, 5)
	_roll(tm, _outline(PORTAL_OUT, 0.1), lead + 0.03, 0.09, TRIM, 7)
	_zigzag(fine, PORTAL_OUT, 0.21, lead + 0.03, TRIM, 21, 0.065, 0.05)
	sun(fine, Vector3(0, 6.35, lead + 0.05), 0.42, TRIM)
	# steps worn down in the middle
	var laid := J.dice(51)
	for row in 3:
		var edge: float = [2.45, 1.9, 1.5][row]
		var x0 := -edge
		for q in 3:
			var wide: float = edge * 2.0 * [0.3, 0.42, 0.28][(q + row) % 3]
			var z: float = [lead + 0.27, lead - 0.18, lead - 0.62][row]
			var deep: float = [0.3, 0.215, 0.225][row]
			var out: float = laid.randf_range(-0.05, 0.05) if row == 0 else 0.0
			J.slab(tm, PackedVector2Array([Vector2(x0 + 0.01, z - deep), Vector2(x0 + wide - 0.01, z - deep), Vector2(x0 + wide - 0.012, z + deep + out), Vector2(x0 + wide * 0.5, z + deep + out + 0.03), Vector2(x0 + 0.012, z + deep + out)]),
				-0.35, [0.075, 0.07, 0.066][row] + laid.randf_range(-0.008, 0.006), "minster_step", 30 + row * 3 + q, 0.03)
			x0 += wide
	_solid(tm, Vector3(0, -0.05, 12.75), Vector3(4.6, 0.2, 1.7), "ancient_smooth")
	# the wall between the towers and the great round window
	_face(tm, -x, x, 5.2, 7.9, [], FRONT, 1.0, STONE)
	_round_face(tm, -x, x, 7.9, 13.4, FRONT, 1.0, STONE, 0.14)
	for s: float in [-1.0, 1.0]:
		tm.quad(Vector3(s * x, 13.4, FRONT), Vector3(0, 13.4, FRONT), Vector3(0, 19.7, FRONT), Vector3(s * x, 15.2, FRONT), STONE, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		tm.quad(Vector3(s * x, 13.4, FRONT - 0.5), Vector3(0, 13.4, FRONT - 0.5), Vector3(0, 19.7, FRONT - 0.5), Vector3(s * x, 15.2, FRONT - 0.5), STONE, [], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
		_course(tm, Vector3(s * (x + 0.1), 15.25, FRONT - 0.2), Vector3(0, 19.85, FRONT - 0.2), 0.8, 0.32)
	_course(tm, Vector3(-x, 7.95, FRONT + 0.06), Vector3(x, 7.95, FRONT + 0.06), 0.4, 0.24)
	_course(tm, Vector3(-x, 13.4, FRONT + 0.06), Vector3(x, 13.4, FRONT + 0.06), 0.42, 0.28)
	_rose(tm, fine, FRONT, 1.0, N_ROSE + OUTSIDE, TRIM)
	sun(fine, Vector3(0, 16.0, FRONT + 0.05), 0.75, TRIM)
	_pinnacle(tm, fine, Vector3(0, 19.95, FRONT - 0.2), 0.3, 1.5)
	# a lantern by the door, and its name cut in one slab
	fine.tube([Vector3(1.0, 5.0, lead + 0.05), Vector3(0.6, 5.6, lead + 0.5), Vector3(0, 5.55, lead + 0.55)], [0.03, 0.025, 0.02], "iron", 6)
	TownFurniture.lantern(tm, Vector3(0, 5.55, lead + 0.55), "lantern", 1.35)


static func _circle(r: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in n:
		var a := TAU * k / n - PI * 0.5
		out.append(ROSE + Vector2(cos(a), sin(a)) * r)
	return out


static func _round_face(tm: TownMesh, x0: float, x1: float, y0: float, y1: float, z: float, way: float, mat: String, grow: float) -> void:
	var ring := _circle(ROSE_R + grow, 32)
	var n := Vector3(0, 0, way)
	var nn := [n, n, n, n]
	for k in 32:      # from the circle straight up or down to the edge
		var a := ring[k]
		var c := ring[(k + 1) % 32]
		var y := y1 if (a.y + c.y) * 0.5 > ROSE.y else y0
		tm.quad(Vector3(a.x, a.y, z), Vector3(c.x, c.y, z), Vector3(c.x, y, z), Vector3(a.x, y, z), mat, [], nn)
	var r := ROSE_R + grow
	tm.quad(Vector3(x0, y0, z), Vector3(ROSE.x - r, y0, z), Vector3(ROSE.x - r, y1, z), Vector3(x0, y1, z), mat, [], nn)
	tm.quad(Vector3(ROSE.x + r, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(ROSE.x + r, y1, z), mat, [], nn)


static func _rose(tm: TownMesh, fine: TownMesh, z: float, way: float, number: int, mat: String) -> void:
	_band(tm, _circle(ROSE_R + 0.14, 32), z, _circle(ROSE_R, 32), z - way * 0.32, mat)
	var n := Vector3(0, 0, way)
	var o := Vector3(ROSE.x, ROSE.y, z - way * 0.3)
	var ring := _circle(ROSE_R, 40)
	for k in 40:
		var a := ring[k] - ROSE
		var c := ring[(k + 1) % 40] - ROSE
		var f := 1.2 / ROSE_R      # the picture is drawn 1.2 m in radius
		tm.tri(o, o + Vector3(a.x, a.y, 0), o + Vector3(c.x, c.y, 0), "stained_glass", [Vector2(number * 10.0, 0), a * f + Vector2(number * 10.0, 0), c * f + Vector2(number * 10.0, 0)], [n, n, n])
	var hoop := func(m: TownMesh, r: float, thick: float, deep: float, sides: int) -> void:
		var pts := []
		var rad := []
		for k in 33:
			var a := TAU * k / 32.0
			pts.append(Vector3(ROSE.x + cos(a) * r, ROSE.y + sin(a) * r, z + way * deep))
			rad.append(thick)
		m.tube(pts, rad, mat, sides)
	hoop.call(tm, ROSE_R + 0.22, 0.11, 0.03, 7)
	hoop.call(tm, ROSE_R * 0.2, 0.06, -0.22, 6)
	hoop.call(fine, ROSE_R * 0.46, 0.045, -0.22, 5)
	for k in 16:      # spokes like a wheel, a small arch between each two
		var a := TAU * k / 16.0
		var d := Vector3(cos(a), sin(a), 0)
		var c := Vector3(ROSE.x, ROSE.y, z - way * 0.22)
		var from := ROSE_R * (0.2 if k % 2 == 0 else 0.46)
		tm.tube([c + d * from, c + d * ROSE_R * 0.78], [0.045, 0.04], mat, 5)
		var e := Vector3(cos(a + TAU / 16.0), sin(a + TAU / 16.0), 0)
		var m := (d + e).normalized()
		fine.tube([c + d * ROSE_R * 0.78, c + (d * 0.75 + m * 0.25).normalized() * ROSE_R * 0.89, c + m * ROSE_R * 0.94, c + (e * 0.75 + m * 0.25).normalized() * ROSE_R * 0.89, c + e * ROSE_R * 0.78], [0.04, 0.04, 0.04, 0.04, 0.04], mat, 5)


## What has grown on it since.
static func _overgrown(b) -> void:
	var p: TownMesh = b.trade
	var r := J.dice(5150)
	var cx := -WHOLE * TOWER.get_center().x
	var side := -WHOLE * (TOWER.end.x + 0.04)
	for k in 17:      # ivy up the fallen tower, thick at the foot, a few arms to the top
		var t := pow(r.randf(), 1.5)
		var z := TOWER.get_center().y + r.randf_range(-2.3, 2.3) * (1.0 - t * 0.6) - t * 0.8
		p.herb("ivy", Vector3(side, 0.4 + t * 13.0, z), r.randf_range(1.8, 2.5), -WHOLE * PI / 2)
	for k in 11:
		var t := pow(r.randf(), 1.4)
		p.herb("ivy", Vector3(-WHOLE * lerpf(7.7, 6.6, t) + r.randf_range(-0.5, 0.5), 0.4 + t * 9.5, TOWER.end.y + 0.05), r.randf_range(1.7, 2.3), 0.0)
	for k in 2:
		p.herb("bush", Vector3(cx + r.randf_range(-1.6, 1.6), 13.8, TOWER.get_center().y + r.randf_range(-1.6, 1.6)), r.randf_range(1.2, 1.8), r.randf() * TAU)
	for k in 3:
		p.herb("ivy", Vector3(WHOLE * (OUT + 0.04), r.randf_range(0.3, 3.2), -1.0 + r.randf_range(-2.6, -1.1)), r.randf_range(1.3, 1.9), WHOLE * PI / 2)
	for k in 12:      # ferns and flowers along the foot of the walls
		var s := 1.0 if k % 2 else -1.0
		p.herb(["bells", "daisy", "meadow"][k % 3], Vector3(s * (OUT + r.randf_range(0.4, 0.8)), 0, r.randf_range(-7.5, 6.5)), r.randf_range(0.9, 1.3), r.randf() * TAU)


# ---------------------------------------------------------------- inside

static func inside(b) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	tm.box(Vector3(0, y - 0.1, 1.7), Vector3(IN * 2.0, 0.2, 20.0), "floor_stone_minster")
	tm.box(Vector3(0, y - 0.1, -10.0), Vector3(7.0, 0.2, 3.6), "floor_stone_minster")
	_walls_within(b)
	await Pace.rest("cathedral: walls within")
	for s: float in [-1.0, 1.0]:
		for k in 6:
			_drum(tm, Vector3(s * DRUM_X, y, Z0 - BAY * k), k % 4, k > 0 and k < 5)
		await Pace.rest("cathedral: drums")
	for k in 5:
		_vault(tm, 0.0, Z0 - BAY * k - BAY * 0.5, NAVE, BAY * 0.5, HIGH, RISE, 14, k == 2, true)
		for s: float in [-1.0, 1.0]:
			_vault(tm, s * (NAVE_OUT + IN) * 0.5, Z0 - BAY * k - BAY * 0.5, (IN - NAVE_OUT) * 0.5, BAY * 0.5, SPRING, AISLE_RISE, 8, false)
		await Pace.rest("cathedral: vault")
	_half_dome(tm)
	await Pace.rest("cathedral: half dome")
	_floor(b)
	await Pace.rest("cathedral: floor")
	_pews(b)
	await Pace.rest("cathedral: pews")
	_choir(b)
	await Pace.rest("cathedral: choir")
	_furnish(b)
	await Pace.rest("cathedral: furnishing")
	_fallen(b)


static func _walls_within(b) -> void:
	var tm: TownMesh = b.tm
	var arch := [0.0, 1.45, SPRING, SPRING, AISLE_RISE]
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var zc := Z0 - BAY * k - BAY * 0.5
			var number := k + (4 if s > 0.0 else 0)
			var glass := N_AISLE + number
			var win: Array = AISLE_WIN
			if k == 0:
				win = T_WIN
				glass = N_AISLE + 11 + (2 if s > 0.0 else 0)
			# aisle wall, splayed wide to the window
			tm.push_at(Vector3(s * OUT, 0, zc), s * 90.0)
			var shift := 0.35 * s if k == 0 else 0.0      # the tower's window sits in the middle of the tower
			var w: Array = win.duplicate()
			w[0] = -shift
			_face(tm, -2, 2, 0.0, SPRING + AISLE_RISE + 0.1, w, -0.6, -1.0, WITHIN, 0.26)
			_band(tm, _outline(w), -0.32, _outline(w, 0.26), -0.6, WITHIN, true, true)
			_glass(tm, w, -0.34, -1.0, glass)
			_tracery(tm, w, -0.38, RIB, 0.045)
			_roll(tm, _outline(w, 0.31), -0.62, 0.05, RIB, 5)
			_course(tm, Vector3(-2, 1.05, -0.62), Vector3(2, 1.05, -0.62), 0.14, 0.12, RIB)
			_course(tm, Vector3(-2, 0.16, -0.62), Vector3(2, 0.16, -0.62), 0.24, 0.32, RIB)
			if k in [1, 3, 4]:
				_light_on_floor(tm, w, glass, b.FLOOR_TOP + 0.012, -0.95, 0.35 * s)
			tm.pop()
			# the nave's wall: arcade, a dark gallery of three small arches, high window
			tm.push_at(Vector3(s * NAVE, 0, zc), -s * 90.0)
			_face(tm, -2, 2, SPRING, 6.55, arch, 0.0, 1.0, WITHIN)
			_face(tm, -2, 2, SPRING, 6.3, arch, -0.8, -1.0, WITHIN)
			_band(tm, _outline(arch), 0.0, _outline(arch), -0.8, WITHIN, false, true)
			_roll(tm, _outline(arch, 0.07), 0.03, 0.08, RIB, 6, false)
			_zigzag(tm, arch, 0.27, 0.03, RIB, 13, 0.08, 0.05)
			_roll(tm, _outline(arch, 0.07), -0.83, 0.07, RIB, 5, false)
			for q in 3:
				var g := [(q - 1) * 1.1, 0.4, 6.95, 7.75, 0.6]
				var gx0 := -2.0 if q == 0 else (q - 1.5) * 1.1
				var gx1 := 2.0 if q == 2 else (q - 0.5) * 1.1
				_face(tm, gx0, gx1, 6.55, 8.75, g, 0.0, 1.0, WITHIN)
				_band(tm, _outline(g, 0.0, 4), 0.0, _outline(g, 0.0, 4), -0.45, RIB)
				_glass_of(tm, g, -0.44, "ancient_dark")
				_roll(tm, _outline(g, 0.05, 4), 0.02, 0.045, RIB, 4, false)
				for sx: float in [-1.0, 1.0]:
					tm.tube([Vector3(g[0] + sx * 0.44, 6.95, 0.02), Vector3(g[0] + sx * 0.44, 7.6, 0.02), Vector3(g[0] + sx * 0.44, 7.77, 0.02)], [0.045, 0.045, 0.085], RIB, 5)
			_course(tm, Vector3(-2, 6.72, 0.03), Vector3(2, 6.72, 0.03), 0.2, 0.16, RIB)
			_course(tm, Vector3(-2, 8.86, 0.03), Vector3(2, 8.86, 0.03), 0.22, 0.18, RIB)
			_face(tm, -2, 2, 8.75, EAVE, HIGH_WIN if k > 0 else [], 0.0, 1.0, WITHIN, 0.24)
			if k > 0:
				_band(tm, _outline(HIGH_WIN, 0.24), 0.0, _outline(HIGH_WIN), -0.44, RIB)
				_glass(tm, HIGH_WIN, -0.43, 1.0, N_HIGH + number)
				_tracery(tm, HIGH_WIN, -0.38, RIB, 0.045, 4)
			tm.pop()
			# shafts from the drums up to the vault
		for k in 6:
			var z := Z0 - BAY * k
			for q: Vector3 in [Vector3(-0.03, 0, 0), Vector3(0.05, 0, 0.17), Vector3(0.05, 0, -0.17)]:
				_col(tm, Vector3(s * (NAVE + q.x), SPRING + 0.02, z + q.z), HIGH - SPRING, 0.1 if q.z == 0.0 else 0.07, RIB, 6)
			_course(tm, Vector3(s * (NAVE - 0.02), 6.72, z - 0.3), Vector3(s * (NAVE - 0.02), 6.72, z + 0.3), 0.42, 0.13, RIB)
		# aisle ends
		tm.push_at(Vector3(s * (NAVE_OUT + IN) * 0.5, 0, APSE), 0.0)
		_face(tm, -1.7, 1.7, 0.0, 6.2, [], 0.0, 1.0, WITHIN)
		tm.pop()
		tm.push_at(Vector3(s * (NAVE_OUT + IN) * 0.5, 0, Z0), 180.0)
		var fw: Array = T_WIN.duplicate()
		fw[0] = s * ((NAVE_OUT + IN) * 0.5 - TOWER.get_center().x)
		_face(tm, -1.7, 1.7, 0.0, 6.2, fw, 0.0, 1.0, WITHIN, 0.26)
		_band(tm, _outline(fw, 0.26), 0.0, _outline(fw), -0.66, RIB)
		_glass(tm, fw, -0.64, 1.0, N_AISLE + 10 + (2 if s > 0.0 else 0))
		_tracery(tm, fw, -0.58, RIB, 0.045)
		tm.pop()
	# the inside of the west front
	tm.push_at(Vector3(0, 0, Z0), 180.0)
	_face(tm, -DRUM_X, DRUM_X, 0.0, 7.9, [0.0, 1.22, -0.1, 2.75, 1.42], 0.0, 1.0, WITHIN)
	_band(tm, _outline([0.0, 1.22, -0.1, 2.75, 1.42]), 0.0, _outline([0.0, 1.22, -0.1, 2.75, 1.42]), -0.08, RIB, false)
	_roll(tm, _outline([0.0, 1.22, 0.06, 2.75, 1.42], 0.12), 0.03, 0.09, RIB, 6)
	_round_face(tm, -DRUM_X, DRUM_X, 7.9, EAVE, 0.0, 1.0, WITHIN, 0.14)
	_rose(tm, tm, 0.0, 1.0, N_ROSE, RIB)
	_course(tm, Vector3(-NAVE, 7.6, 0.04), Vector3(NAVE, 7.6, 0.04), 0.24, 0.2, RIB)
	tm.pop()
	# the round end
	var half := APSE_R * sin(PI / 10.0)
	var deep := (APSE_OUT - APSE_R) * cos(PI / 10.0)
	for i in 5:
		tm.push(_side(i))
		_face(tm, -half, half, 0.0, EAVE, APSE_WIN, -deep, -1.0, WITHIN, 0.2)
		_band(tm, _outline(APSE_WIN), -0.32, _outline(APSE_WIN, 0.2), -deep, RIB)
		_glass(tm, APSE_WIN, -0.34, -1.0, N_APSE + i)
		_tracery(tm, APSE_WIN, -0.38, RIB, 0.04, 4)
		_roll(tm, _outline(APSE_WIN, 0.26), -deep - 0.02, 0.05, RIB, 5)
		_course(tm, Vector3(-half, 2.1, -deep - 0.02), Vector3(half, 2.1, -deep - 0.02), 0.2, 0.14, RIB)
		tm.pop()
	for i in 6:
		_col(tm, _corner(i, APSE_R - 0.06) + Vector3(0, 0.3, 0), HIGH - 0.3, 0.1, RIB, 9)


## What the sun makes of a window on the floor: soft, long, leaning.
static func _light_on_floor(tm: TownMesh, w: Array, number: int, y: float, z: float, lean: float) -> void:
	var h: float = float(w[3]) + float(w[4]) - float(w[2])
	var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	var u := number * 10.0
	var a := float(w[1]) + 0.12      # (the picture fades out before its edge)
	tm.quad(Vector3(w[0] - a, y, z), Vector3(w[0] + a, y, z), Vector3(w[0] + a * 1.25 + lean, y, z - 2.15), Vector3(w[0] - a * 1.25 + lean, y, z - 2.15), "stained_light", [Vector2(u - a, 0), Vector2(u + a, 0), Vector2(u + a, h), Vector2(u - a, h)], up)


## A drum of the arcade: as thick as three people, cut all over, every pair its own way.
static func _drum(tm: TownMesh, p: Vector3, cut: int, solid: bool) -> void:
	J.stamp(tm, "minster_drum/%d" % cut, Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		var r := 0.47
		J.turned(t, Vector3.ZERO, [Vector2(0.74, 0), Vector2(0.74, 0.16), Vector2(0.68, 0.2), Vector2(0.62, 0.22), Vector2(0.64, 0.29), Vector2(0.58, 0.35), Vector2(0.5, 0.37), Vector2(0.52, 0.42), Vector2(r, 0.46)], 20, RIB)
		var high := 2.92
		var at := func(turn: float, up: float, out := 0.0) -> Vector3:
			return Vector3(cos(turn * TAU) * (r + out - 0.024), 0.46 + up * high, sin(turn * TAU) * (r + out - 0.024))      # (sunk, so it grows out of the drum)
		var cord := func(path: Array, thick: float) -> void:
			# rubbed down where shoulders pass
			t.tube(path, path.map(func(q: Vector3) -> float: return thick * (0.72 + 0.28 * smoothstep(0.9, 1.7, q.y))), WITHIN + "_cut", 5)
		var y := 0.46
		for q in 4:      # four stones high, their joints a finger wide
			var tall: float = high * [0.27, 0.22, 0.28, 0.23][(q + cut) % 4]
			J.turned(t, Vector3(0, y, 0), [Vector2(r - 0.03, 0), Vector2(r, 0.022), Vector2(r, tall - 0.022), Vector2(r - 0.03, tall)], 24, WITHIN + "_cut", 50.0 + 100.0 * (q + cut * 5))
			y += tall
		match cut:
			0:      # cords winding up it
				for q in 6:
					cord.call(range(12).map(func(k: int) -> Vector3: return at.call(q / 6.0 + k / 11.0 * 0.62, k / 11.0)), 0.062)
			1:      # chevrons
				for q in 7:
					cord.call(range(25).map(func(k: int) -> Vector3: return at.call(k / 24.0, (q + 0.35 + (0.42 if k % 2 else 0.0)) / 7.4, 0.002)), 0.05)
			2:      # lozenges
				for way: float in [-1.0, 1.0]:
					for q in 5:
						cord.call(range(12).map(func(k: int) -> Vector3: return at.call(q / 5.0 + way * k / 11.0 * 0.6, k / 11.0)), 0.046)
			3:      # reeds
				for q in 16:
					cord.call([at.call(q / 16.0, 0.0), at.call(q / 16.0, 0.35, -0.004), at.call(q / 16.0, 1.0)], 0.074)
		# a cushion of stone from round to square
		J.turned(t, Vector3(0, 0.46 + high, 0), [Vector2(r, 0), Vector2(r + 0.05, 0.03), Vector2(r + 0.05, 0.07), Vector2(r, 0.1)], 20, RIB)
		J.sheet(t, 24, 5, WITHIN + "_cut", Vector3.LEFT, Vector2(3.4, 0.5), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var k := pow(v, 0.7)
			var c := cos(a)
			var s := sin(a)
			var square := 0.56 / maxf(absf(c), absf(s))
			var q := lerpf(r, minf(square, 0.74), k)
			return Vector3(c * q, 0.46 + high + 0.1 + v * 0.44, s * q))
		J.beam(t, Vector3(-0.62, 4.03, 0), Vector3(0.62, 4.03, 0), 1.24, 0.2, WITHIN + "_cut", 5 + cut, {"arris": 0.03}))
	if solid:
		var s := CylinderShape3D.new()
		s.radius = 0.55
		s.height = 4.2
		tm.add_shape(s, Transform3D(Basis(), p + Vector3(0, 2.1, 0)), RIB)


## One bay of ribbed vault: two pointed barrels crossing.
static func _vault(tm: TownMesh, cx: float, cz: float, a: float, c: float, y0: float, rise: float, n: int, gap: bool, topped := false) -> void:
	var at := func(u: float, v: float) -> Vector3:
		return Vector3(cx + u * a, y0 + _pt(minf(absf(u), absf(v))) * rise, cz + v * c)
	var line := func(u: float, half: float) -> float:      # length along the arch, for the courses
		return u * half + signf(u) * rise * (1.0 - _pt(u)) * 0.8
	var edge: Array = []
	for i in n:
		for k in n:
			var u0 := -1.0 + 2.0 * i / n
			var u1 := u0 + 2.0 / n
			var v0 := -1.0 + 2.0 * k / n
			var v1 := v0 + 2.0 / n
			var um := (u0 + u1) * 0.5
			var vm := (v0 + v1) * 0.5
			if gap:
				var d := Vector2(cx + um * a - GAP.x, cz + vm * c - GAP.y).length() + 0.16 * sin(i * 2.7 + k * 1.9)
				if d < GAP.z:
					continue
				if d < GAP.z + 0.32:
					edge.append(at.call(um, vm))
			# split each square along the groin
			var tris := [[Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1)], [Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1)]]
			if um * vm < 0.0:
				tris = [[Vector2(u0, v0), Vector2(u1, v0), Vector2(u0, v1)], [Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1)]]
			for t: Array in tris:
				var m: Vector2 = (t[0] + t[1] + t[2]) / 3.0
				var by_u := absf(m.x) < absf(m.y)
				var p := []
				var ns := []
				var uv := []
				for q: Vector2 in t:
					p.append(at.call(q.x, q.y))
					if by_u:
						ns.append(Vector3(_slope(q.x) * rise / a, -1.0, 0).normalized())
						uv.append(Vector2(q.y * c + cz, line.call(q.x, a)))
					else:
						ns.append(Vector3(0, -1.0, _slope(q.y) * rise / c).normalized())
						uv.append(Vector2(q.x * a + cx, line.call(q.y, c)))
				tm.tri(p[0], p[1], p[2], WEB, uv, ns)
				if topped:      # its rough back, seen through the hole in the roof
					var lift := Vector3(0, 0.2, 0)
					tm.tri(p[0] + lift, p[1] + lift, p[2] + lift, CUT, uv, ns.map(func(q: Vector3) -> Vector3: return -q))
	var big := a > 2.5
	var r := 0.1 if big else 0.07
	for s: float in [-1.0, 1.0]:      # ribs corner to corner
		var parts: Array = [[]]
		for q in 17:
			var t := -1.0 + q / 8.0
			var p: Vector3 = at.call(t, t * s) + Vector3(0, -0.03, 0)
			if gap and Vector2(p.x - GAP.x, p.z - GAP.y).length() < GAP.z - 0.1:
				if not parts[-1].is_empty():
					parts.append([])
				continue
			parts[-1].append(p)
		for e: Array in parts:
			if e.size() > 1:
				tm.tube(e, e.map(func(_p: Vector3) -> float: return r), RIB, 6)
	var cross := []
	for q in 17:
		var u := -1.0 + q / 8.0
		cross.append(Vector3(cx + u * a, y0 + _pt(u) * rise - 0.04, cz - c))
	tm.tube(cross, cross.map(func(_p: Vector3) -> float: return r * 1.7), RIB, 7)
	# the boss that locks them
	var top := Vector3(cx, y0 + rise - 0.06, cz)
	if not gap:
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), top))
		J.turned_flat(tm, Vector3.ZERO, r * 2.6, r * 1.5, RIB)
		for q in 8:
			var w := TAU * q / 8.0
			tm.blob(Vector3(cos(w) * r * 2.2, sin(w) * r * 2.2, r * 0.9), Vector3(r, r, r * 0.55), RIB, 6, 4)
		tm.pop()
	var rr := J.dice(19)
	for p: Vector3 in edge:      # broken stones round the hole, half out of their beds
		if rr.randf() < 0.75:
			tm.hewn(p + Vector3(0, 0.12, 0), Vector3(rr.randf_range(0.35, 0.6), rr.randf_range(0.22, 0.34), rr.randf_range(0.3, 0.45)), WEB, Vector3(rr.randfn(0, 12), rr.randf_range(0, 180), rr.randfn(0, 12)), false)


static func _half_dome(tm: TownMesh) -> void:
	const N := 8
	var tip := Vector3(0, 0, APSE)
	for i in 5:
		var p0 := _corner(i, APSE_R + 0.02) - tip
		var p1 := _corner(i + 1, APSE_R + 0.02) - tip
		var out := ((p0 + p1) * 0.5).normalized()
		for k in N:
			var t0 := float(k) / N
			var t1 := float(k + 1) / N
			var y0 := HIGH + _pt(t0) * RISE
			var y1 := HIGH + _pt(t1) * RISE
			var up := Vector3(0, 1, 0)
			var n0 := (out * _slope(maxf(t0, 0.02)) * RISE / APSE_R - up).normalized()
			var n1 := (out * _slope(t1) * RISE / APSE_R - up).normalized()
			var half := p0.distance_to(p1) * 0.5
			tm.quad(tip + p0 * t0 + up * y0, tip + p1 * t0 + up * y0, tip + p1 * t1 + up * y1, tip + p0 * t1 + up * y1, WEB,
				[Vector2(-half * t0, y0 * 1.2), Vector2(half * t0, y0 * 1.2), Vector2(half * t1, y1 * 1.2), Vector2(-half * t1, y1 * 1.2)], [n0, n0, n1, n1])
	for i in 6:
		var p := _corner(i, APSE_R - 0.03) - tip
		var pts := []
		for k in 10:
			var t := k / 9.0
			pts.append(tip + p * (1.0 - t) + Vector3(0, HIGH + _pt(1.0 - t) * RISE - 0.03, 0))
		tm.tube(pts, pts.map(func(_q: Vector3) -> float: return 0.1), RIB, 6)
	var arch := []
	for q in 17:
		var u := -1.0 + q / 8.0
		arch.append(Vector3(u * NAVE, HIGH + _pt(u) * RISE - 0.05, APSE + 0.02))
	tm.tube(arch, arch.map(func(_p: Vector3) -> float: return 0.2), RIB, 8)


## The road home, let into the aisle in brass (it was here before the pews).
static func _floor(b) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var r := J.dice(77)
	var z0 := -4.55
	var z1 := Z0 - 0.35
	var n := 21
	var step := (z1 - z0) / n
	for k in n:
		tm.box(Vector3(r.randf_range(-0.015, 0.015), y + 0.006 + r.randf_range(-0.003, 0.0), z0 + (k + 0.5) * step), Vector3(1.4, 0.03, step - 0.02), RIB, Vector3(0, r.randf_range(-0.6, 0.6), 0), false)
	var road := func(t: float) -> Vector3:
		return Vector3(0.32 * sin(t * 15.0) * (1.0 - t) + 0.08 * sin(t * 37.0) * (1.0 - t), y + 0.0235, lerpf(z1 - 0.1, z0 + 0.05, t))
	var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	for k in 120:
		if k in [41, 42, 43, 77, 78]:      # pieces somebody prised out, long ago
			continue
		var a: Vector3 = road.call(k / 120.0)
		var c: Vector3 = road.call((k + 1) / 120.0)
		var s0 := Vector3(0.036, 0, 0)
		tm.quad(a - s0, a + s0, c + s0, c - s0, "brass", [], up)
	for k in 13:      # a star wherever somebody turned back for a friend
		var c: Vector3 = road.call((k + 0.5) / 13.0) + Vector3((0.33 if k % 2 else -0.33), 0.0005, 0)
		for q in 4:
			var a := TAU * q / 4.0
			var long := Vector3(cos(a), 0, sin(a)) * 0.085
			var wide := Vector3(-sin(a), 0, cos(a)) * 0.022
			tm.tri(c - wide, c + long, c + wide, "brass", [], [Vector3.UP, Vector3.UP, Vector3.UP])


## Rows facing the altar. The stones came down on two of them.
static func _pews(b) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var r := J.dice(9)
	for k in 9:
		var z := 8.7 - k * 1.42
		for s: float in [-1.0, 1.0]:
			if s > 0.0 and k in [4, 5, 6]:
				continue
			TownFurniture.pew(tm, Vector3(s * 1.92, y, z), 180.0 + r.randfn(0, 0.8), 2.2, "minster_oak", "minster_oak")      # a pew looks along its +Z
			if r.randf() < 0.45:
				W.book(tm, Vector3(s * 1.92 + r.randf_range(-0.8, 0.8), y + 0.49, z), r.randf_range(-30, 30), "book_red")


static func _choir(b) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	# two worn steps up to a paved floor
	for k in 2:
		for q in 5:
			J.beam(tm, Vector3(-3.05 + q * 1.22 + 0.01, y + 0.07 + k * 0.15, -4.85 - k * 0.4), Vector3(-3.05 + (q + 1) * 1.22 - 0.01, y + 0.07 + k * 0.15, -4.85 - k * 0.4), 0.6, 0.16, RIB, 20 + q + k * 7, {"arris": 0.03, "rough": 0.008})
	var hy := y + 0.3
	tm.box(Vector3(0, hy - 0.15, -6.9), Vector3(6.2, 0.3, 3.0), "floor_stone_minster", Vector3.ZERO, false)
	for i in 5:
		tm.tri(Vector3(0, hy, APSE), _corner(i, APSE_R) + Vector3(0, hy, 0), _corner(i + 1, APSE_R) + Vector3(0, hy, 0), "floor_stone_minster", [], [Vector3.UP, Vector3.UP, Vector3.UP])
	_solid(tm, Vector3(0, hy - 0.15, -8.75), Vector3(6.3, 0.3, 6.8), "floor_stone_minster")
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(6.2, 0.1, 1.1)
	tm.add_shape(ramp, Transform3D(Basis(Vector3.RIGHT, atan2(0.3, 1.0)), Vector3(0, y + 0.1, -4.9)), "floor_stone_minster")
	_altar(tm, Vector3(0, hy, -8.6))
	b.lights.append([Vector3(0, hy + 3.2, -8.55), Color(0.78, 0.85, 1.0), 1.8, 9.0])
	b.lights.append([Vector3(0, hy + 2.0, -7.7), Color(1.0, 0.66, 0.34), 1.6, 6.0])
	# two who have stood here longest
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * 2.35, hy, -7.9)
		tm.push(Transform3D(Basis(Vector3.UP, -sx * 0.7), at))
		J.turned(tm, Vector3.ZERO, [Vector2(0.62, 0), Vector2(0.62, 0.16), Vector2(0.52, 0.22), Vector2(0.48, 0.5), Vector2(0.58, 0.58), Vector2(0.58, 0.68), Vector2(0, 0.68)], 8, RIB)
		tm.push(Transform3D(Basis(), Vector3(0, 0.68, 0)))
		_saint(tm, 2.5, "minster_statue", sx > 0.0)
		tm.pop()
		tm.pop()
		_solid(tm, at + Vector3(0, 1.3, 0), Vector3(1.0, 2.6, 1.0), RIB)
		W.candle_stand(tm, Vector3(sx * 1.75, hy, -6.2), 1.35)


## Six walkers in hoods carry the table on their shoulders. Behind it stands a tree of old bronze with a lamp
## hung in it for each party that went through the Wall and has not come back; the shard that was
## carried home by the only one of the first party to return hangs in the crown, in a cage of twigs.
static func _altar(tm: TownMesh, ap: Vector3) -> void:
	var r := J.dice(2212)
	tm.box(ap + Vector3(0, 0.05, -0.05), Vector3(3.0, 0.1, 1.35), RIB, Vector3.ZERO, false)
	for k in 6:
		var x := -1.18 + k * 0.472
		tm.push(Transform3D(Basis(Vector3.UP, r.randf_range(-0.3, 0.3)), ap + Vector3(x, 0.1, 0.26 if k % 5 else 0.12)))
		_saint(tm, 0.88, "minster_statue", k % 3 == 1)
		tm.pop()
	tm.hewn(ap + Vector3(0, 0.5, -0.24), Vector3(2.5, 0.82, 0.42), STONE, Vector3.ZERO, false)
	# the top: one slab, moulded underneath, worn into a hollow where hands are laid
	J.slab(tm, PackedVector2Array([Vector2(ap.x - 1.4, ap.z - 0.52), Vector2(ap.x + 1.4, ap.z - 0.52), Vector2(ap.x + 1.4, ap.z + 0.5), Vector2(ap.x - 1.4, ap.z + 0.5)]), ap.y + 0.93, ap.y + 1.0, RIB, 5, 0.02)
	J.slab(tm, PackedVector2Array([Vector2(ap.x - 1.52, ap.z - 0.6), Vector2(ap.x + 1.5, ap.z - 0.61), Vector2(ap.x + 1.53, ap.z + 0.58), Vector2(ap.x - 1.5, ap.z + 0.6)]), ap.y + 0.995, ap.y + 1.1, RIB, 6, 0.028)
	_solid(tm, ap + Vector3(0, 0.55, 0), Vector3(3.0, 1.1, 1.2), RIB)
	# a runner of undyed wool with a road sewn along it, its ends hanging at the sides
	var run := func(u: float, v: float) -> Vector3:
		var d := (u - 0.5) * 4.1
		var x := clampf(d, -1.535, 1.535)
		var over := maxf(absf(d) - 1.535, 0.0)
		return ap + Vector3(x + signf(d) * (0.012 + 0.02 * sin(v * 16.0) * over * 2.0), 1.108 - over, -0.02 + (v - 0.5) * 0.52)
	J.sheet(tm, 44, 10, "cloth_cream", Vector3.UP, Vector2(4.1, 0.52), run, true)
	for s: float in [0.09, 0.91]:
		var hem := []
		for k in 34:
			hem.append((run.call(k / 33.0, s) as Vector3) + Vector3(0, 0.004, 0))
		tm.tube(hem, W._radii(34, 0.006, 0.006), "cloth_crimson", 4)
	var road := []
	for k in 60:
		road.append((run.call(0.14 + 0.72 * k / 59.0, 0.5 + 0.2 * sin(k * 0.42)) as Vector3) + Vector3(0, 0.005, 0))
	tm.tube(road, W._radii(60, 0.008, 0.008), "gold", 4)
	W.open_book(tm, ap + Vector3(0, 1.112, 0.16), 180, 0.95, "book_red")
	for k in 8:
		if k in [3, 4]:
			continue
		W.candle(tm, ap + Vector3(-1.25 + k * 0.357, 1.1, -0.42 + 0.05 * (k % 2)), 0.12 + 0.11 * absf(k - 3.5) / 3.5 + r.randf_range(0, 0.05), k % 3 == 0)
	# things people put down here before they go
	W.key_ring(tm, ap + Vector3(0.62, 1.13, 0.4), 90)
	W.boots(tm, ap + Vector3(-0.95, 0.1, 0.78), 12)
	W.vase_flowers(tm, ap + Vector3(1.24, 1.1, 0.3), r)
	W.wreath(tm, ap + Vector3(-0.62, 1.13, 0.43), 0, r)
	# the tree, out of a cleft boulder
	var root := ap + Vector3(0, 0, -1.3)
	for q: Array in [[Vector3(-0.42, 0.22, 0), Vector3(0.75, 0.6, 0.7)], [Vector3(0.4, 0.26, 0.05), Vector3(0.7, 0.66, 0.66)], [Vector3(0, 0.16, 0.2), Vector3(0.8, 0.4, 0.5)]]:
		tm.hewn(root + q[0], q[1], RIB, Vector3(r.randfn(0, 6), r.randfn(0, 14), r.randfn(0, 6)), false)
	_solid(tm, root + Vector3(0, 0.9, 0), Vector3(1.0, 1.8, 0.6), RIB)
	var trunk := Kit.limb(tm, [root + Vector3(0, 0.1, 0), root + Vector3(-0.07, 0.75, 0.02), root + Vector3(0.06, 1.4, 0), root + Vector3(0, 1.95, 0.02)], 0.2, 0.13, "bronze_old", 31, 14, 0.2, 1.6, 0.6)
	var crown := root + Vector3(0, 3.15, 0.06)
	var hang := func(p: Vector3, s: float) -> void:
		var drop := r.randf_range(0.1, 0.3)
		tm.tube([p, p - Vector3(0, drop, 0)], [0.0035, 0.0035], "brass", 4)
		TownFurniture.lantern(tm, p - Vector3(0, drop + 0.02, 0), "lantern", s)
	for side: float in [-1.0, 1.0]:
		# two great boughs go round the crown like hands round a flame and meet above it
		Kit.limb(tm, [trunk[-1] - Vector3(0, 0.15, 0), root + Vector3(side * 0.5, 2.3, 0.02), root + Vector3(side * 0.78, 3.0, 0.05), root + Vector3(side * 0.62, 3.75, 0.05), root + Vector3(side * 0.1, 4.25, 0.05)], 0.13, 0.04, "bronze_old", 40 + int(side), 9, 0.16, 1.4)
		for b: Array in [[1.3, 1.0, 0.35, 0.05], [1.75, 1.55, 0.95, -0.04], [2.5, 1.45, 1.05, 0.06], [3.2, 1.3, 0.95, -0.03], [3.75, 0.95, 0.9, 0.04]]:
			var from := root + Vector3(side * (0.1 if b[0] < 2.0 else (0.68 if b[0] < 3.5 else 0.6)), b[0], 0.03)
			var to := root + Vector3(side * float(b[1]), float(b[0]) + float(b[2]) * 0.62, 0.25 * r.randf())
			var path := Kit.limb(tm, [from, from.lerp(to, 0.4) - Vector3(0, 0.1, 0), from.lerp(to, 0.75) + Vector3(0, 0.02, 0), to + Vector3(0, 0.1, 0)], 0.075, 0.02, "bronze_old", 50 + int(b[0] * 7.0) + int(side), 7, 0.14, 1.0)
			for k in 4:
				var p: Vector3 = path[path.size() - 1 - k * 2]
				var d := Vector3(side * r.randf_range(-0.05, 0.3), r.randf_range(0.02, 0.26), r.randf_range(0.02, 0.26))
				tm.tube([p, p + d * 0.6, p + d], [0.012, 0.009, 0.004], "bronze_old", 5)
				for q in 4:
					_leaf(tm, p + d * (0.35 + q * 0.22), Vector3(side * r.randf_range(0.1, 1.0), r.randf_range(-0.4, 0.9), r.randf_range(-0.2, 0.7)).normalized(), r.randf_range(0.11, 0.18))
			hang.call(path[-2], r.randf_range(0.4, 0.55))
			if b[1] > 1.2:
				hang.call(path[path.size() / 2], r.randf_range(0.34, 0.44))
	# the shard, in the middle of its cage
	tm.lathe(crown + Vector3(0, -0.52, 0), [Vector2(0, 0), Vector2(0.13, 0.22), Vector2(0.15, 0.62), Vector2(0, 1.0)], 6, "crystal")
	for q: Array in [[Vector3(0.12, -0.32, 0.05), 0.6, 0.075, 0.35], [Vector3(-0.13, -0.3, 0.03), 0.5, 0.07, -0.42]]:
		tm.push(Transform3D(Basis(Vector3.BACK, -q[3]), crown + q[0]))
		tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(q[2], 0.12), Vector2(float(q[2]) * 0.9, float(q[1]) * 0.6), Vector2(0, q[1])], 6, "crystal")
		tm.pop()
	for k in 7:
		var a := TAU * k / 7.0
		var out := Vector3(cos(a), 0, sin(a))
		tm.tube([crown + Vector3(0, -0.72, 0), crown + out * 0.24 + Vector3(0, -0.48, 0), crown + (out + out.cross(Vector3.UP) * 0.3) * 0.32 + Vector3(0, 0, 0), crown + (out + out.cross(Vector3.UP) * 0.7) * 0.2 + Vector3(0, 0.48, 0), crown + Vector3(0, 0.7, 0)],
			[0.022, 0.015, 0.012, 0.012, 0.016], "bronze_old", 6)
	tm.tube([trunk[-1], crown + Vector3(0, -0.68, 0)], [0.1, 0.03], "bronze_old", 8)
	tm.tube([crown + Vector3(0, 0.66, 0), root + Vector3(0, 4.25, 0.05)], [0.012, 0.012], "brass", 5)


static func _leaf(tm: TownMesh, p: Vector3, way: Vector3, s: float) -> void:
	var side := way.cross(Vector3(0.1, 0.3, 1).normalized()).normalized() * s * 0.3
	var up := side.cross(way).normalized() * s * 0.09
	var tip := p + way * s
	for q: Array in [[p, p + way * s * 0.45 + side - up, tip, p + way * s * 0.5 + up], [p, p + way * s * 0.5 + up, tip, p + way * s * 0.45 - side - up]]:
		for flip in 2:
			var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized() * (1.0 if flip == 0 else -1.0)
			var c := q if flip == 0 else [q[3], q[2], q[1], q[0]]
			tm.quad(c[0], c[1], c[2], c[3], "brass" if s > 0.155 else "verdigris", [], [n, n, n, n])


static func _furnish(b) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var r := J.dice(404)
	# sleepers of stone under the aisle windows
	for s: float in [-1.0, 1.0]:
		var z := Z0 - BAY * 2.5
		var at := Vector3(s * 6.62, y, z)
		tm.box(at + Vector3(0, 0.06, 0), Vector3(1.25, 0.12, 2.6), RIB, Vector3.ZERO, false)
		for q in 4:
			tm.hewn(at + Vector3(0, 0.42, -0.86 + q * 0.575), Vector3(0.92, 0.62, 0.56), WITHIN, Vector3.ZERO, false)
			tm.push_at(at + Vector3(-s * 0.48, 0, -0.86 + q * 0.575), -s * 90.0)
			_roll(tm, _outline([0.0, 0.17, 0.18, 0.4, 0.2], 0.0, 4), 0.0, 0.028, RIB, 5)
			tm.pop()
		J.slab(tm, PackedVector2Array([Vector2(at.x - 0.58, z - 1.25), Vector2(at.x + 0.57, z - 1.24), Vector2(at.x + 0.58, z + 1.25), Vector2(at.x - 0.57, z + 1.24)]), y + 0.73, y + 0.88, RIB, 8, 0.03)
		_sleeper(tm, at + Vector3(0, 0.88, 0))
		_solid(tm, at + Vector3(0, 0.55, 0), Vector3(1.2, 1.1, 2.6), RIB)
		for q in 5:
			W.candle(tm, at + Vector3(-s * 0.46, 0.88, -1.05 + q * 0.5 + r.randf_range(-0.08, 0.08)), r.randf_range(0.05, 0.2), false)
	# candles lit for the ones still out, at the head of each aisle
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 5.7, y, APSE + 0.62)
		for t in 4:
			var h := y + 0.55 + t * 0.24
			var z := at.z + 0.42 - t * 0.24
			J.plank(tm, Vector3(at.x, h, z), Vector3(2.0, 0.045, 0.2), "wood_dark", 50 + t + int(s))
			for e: float in [-0.94, 0.0, 0.94]:
				tm.tube([Vector3(at.x + e, y, z), Vector3(at.x + e, h, z)], [0.017, 0.017], "iron", 5)
			for q in 11:
				if r.randf() < 0.85:
					W.candle(tm, Vector3(at.x - 0.9 + q * 0.18 + r.randf_range(-0.03, 0.03), h + 0.022, z + r.randf_range(-0.03, 0.03)), r.randf_range(0.07, 0.26), false)
		_solid(tm, at + Vector3(0, 0.6, 0.05), Vector3(2.1, 1.2, 1.0), "wood")
		sun(tm, Vector3(at.x, 3.35, APSE + 0.07), 0.42, "brass")
		b.lights.append([at + Vector3(0, 1.9, 1.0), Color(1.0, 0.6, 0.27), 2.0, 7.5])
	# great wheels of candles over the nave
	for z: float in [7.7, -2.3]:
		TownFurniture.candle_ring(tm, Vector3(0, 5.2, z), 1.15)
		tm.tube([Vector3(0, 5.8, z), Vector3(0, 13.1, z)], [0.014, 0.014], "iron", 5)
		b.lights.append([Vector3(0, 4.6, z), Color(1.0, 0.62, 0.3), 2.3, 9.5])
	for k in [1, 2, 4]:
		for s: float in [-1.0, 1.0]:
			W.candle_stand(tm, Vector3(s * 4.75, y, Z0 - BAY * k + 0.35), 1.2 + 0.12 * (k % 2))
	# faded banners on the high shafts
	for k in [1, 4]:
		for s: float in [-1.0, 1.0]:
			_banner(tm, Vector3(s * (NAVE - 0.2), 8.55, Z0 - BAY * k), s, k + int(s))


## One who walked the road, in a hooded cloak that falls in deep folds. h high, feet at the
## origin, looks along +Z; holds a sword point down, or a lantern before the breast.
static func _saint(tm: TownMesh, h: float, mat: String, sword: bool) -> void:
	var k := h / 2.5
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3.ZERO))
	# robe and cloak in one: narrow at the shoulders, folds opening toward the hem
	J.sheet(tm, 54, 11, mat, Vector3.LEFT, Vector2(2.6, 1.9), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var fold := (0.6 * sin(a * 9.0 + 0.8 * sin(v * 3.0)) + 0.4 * sin(a * 14.0 + 1.0)) * 0.11 * smoothstep(0.95, 0.3, v)
		var r := lerpf(0.43, 0.27, smoothstep(0.0, 0.6, v)) + 0.09 * smoothstep(0.55, 0.88, v) - 0.24 * smoothstep(0.88, 1.0, v) + fold
		return Vector3(cos(a) * r * 1.08, v * 1.98, sin(a) * r * 0.78))
	# the hood, open in front, its edge standing clear of the face
	J.sheet(tm, 18, 8, mat, Vector3.BACK, Vector2(0.9, 0.6), func(u: float, v: float) -> Vector3:
		var a := lerpf(-1.15, PI + 1.15, u)
		var w := v * PI * 0.5
		var low := minf(sin(a), 0.0)      # its sides run down onto the shoulders
		var x := signf(cos(a)) * (absf(cos(a)) if low == 0.0 else 1.0 - low * 0.28) * 0.21
		return Vector3(x * cos(w), 2.12 + maxf(sin(a), 0.0) * 0.3 * cos(w) + low * 0.3, 0.17 + low * 0.03 - sin(w) * 0.36), true)
	# a worn face: brow, nose, cheeks, mouth, a beard on the one with the sword
	var f := Vector3(0, 2.15, 0.035)
	tm.blob(f, Vector3(0.125, 0.17, 0.12), mat, 12, 9)
	tm.tube([f + Vector3(-0.085, 0.035, 0.085), f + Vector3(-0.035, 0.055, 0.118), f + Vector3(0.035, 0.055, 0.118), f + Vector3(0.085, 0.035, 0.085)], [0.014, 0.021, 0.021, 0.014], mat, 5)
	tm.tube([f + Vector3(0, 0.05, 0.115), f + Vector3(0, 0.0, 0.142), f + Vector3(0, -0.035, 0.15), f + Vector3(0, -0.045, 0.11)], [0.013, 0.018, 0.024, 0.012], mat, 6)
	for s: float in [-1.0, 1.0]:
		tm.blob(f + Vector3(s * 0.046, 0.017, 0.104), Vector3(0.02, 0.009, 0.01), "ancient_dark", 7, 4)
		tm.blob(f + Vector3(s * 0.055, -0.04, 0.085), Vector3(0.035, 0.032, 0.03), mat, 7, 5)
	tm.tube([f + Vector3(-0.036, -0.082, 0.1), f + Vector3(0, -0.078, 0.112), f + Vector3(0.036, -0.082, 0.1)], [0.008, 0.013, 0.008], mat, 5)
	if sword:
		for q in 7:
			var x := (q - 3) * 0.028
			tm.tube([f + Vector3(x, -0.1, 0.085), f + Vector3(x * 1.1, -0.2, 0.12), f + Vector3(x * 0.5, -0.32 + absf(x), 0.13)], [0.024, 0.026, 0.008], mat, 5)
	# sleeves hang from the wrists; hands meet on the hilt or under the lantern
	var grip := Vector3(0, 1.36, 0.42) if sword else Vector3(0, 1.45, 0.4)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(s * 0.31, 1.78, 0.0), Vector3(s * 0.4, 1.42, 0.08), Vector3(s * 0.23, 1.34, 0.28), grip + Vector3(s * 0.1, 0.0, -0.03)], [0.12, 0.125, 0.115, 0.095], mat, 9)
		tm.tube([Vector3(s * 0.33, 1.36, 0.14), Vector3(s * 0.27, 1.1, 0.24), Vector3(s * 0.22, 0.86, 0.28)], [0.1, 0.075, 0.012], mat, 6)
		tm.blob(grip + Vector3(s * 0.05, 0.0, 0.0), Vector3(0.06, 0.045, 0.05), mat, 8, 5)
		for q in 4:
			tm.tube([grip + Vector3(s * 0.075, 0.03 - q * 0.022, 0.035), grip + Vector3(s * 0.03, 0.03 - q * 0.022, 0.06), grip + Vector3(-s * 0.012, 0.03 - q * 0.022, 0.05)], [0.013, 0.013, 0.009], mat, 4)
	if sword:
		tm.tube([grip + Vector3(-0.21, -0.13, 0), grip + Vector3(0.21, -0.13, 0)], [0.03, 0.03], mat, 6)
		tm.tube([grip + Vector3(0, 0.2, 0), grip + Vector3(0, -0.13, 0)], [0.026, 0.024], mat, 6)
		tm.blob(grip + Vector3(0, 0.23, 0), Vector3(0.05, 0.05, 0.045), mat, 8, 5)
		tm.lathe(Vector3(0, 0.02, 0.42), [Vector2(0.008, 0), Vector2(0.06, 0.12), Vector2(0.07, 1.21), Vector2(0, 1.22)], 4, mat)
	else:
		tm.lathe(grip + Vector3(0, 0.02, 0.05), [Vector2(0.075, 0), Vector2(0.085, 0.03), Vector2(0.06, 0.05), Vector2(0.06, 0.2), Vector2(0.09, 0.22), Vector2(0.02, 0.31), Vector2(0, 0.31)], 6, mat)
	tm.pop()


## Somebody asleep in stone, head to the west on a cushion, hands folded, a dog at the feet:
## the face long since worn away. Lies along Z, p in the middle of the slab.
static func _sleeper(tm: TownMesh, p: Vector3) -> void:
	J.sheet(tm, 14, 14, "minster_statue", Vector3.UP, Vector2(0.9, 1.5), func(u: float, v: float) -> Vector3:
		var a := PI * u
		var wide := lerpf(0.29, 0.2, v) * (1.0 - 0.35 * smoothstep(0.06, 0.0, v))
		var high := lerpf(0.25, 0.2, v) * (0.75 + 0.25 * smoothstep(0.0, 0.14, v)) + 0.09 * smoothstep(0.86, 1.0, v)
		var fold := 0.016 * sin(u * 34.0) * smoothstep(0.35, 0.7, v)
		return p + Vector3(-cos(a) * (wide + fold), sin(a) * (high + fold), 0.72 - v * 1.52))
	for i in 14:      # the shoulders, behind the head
		var a0 := PI * i / 14.0
		var a1 := PI * (i + 1) / 14.0
		var out := Vector3(0, 0.25, 1).normalized()
		tm.tri(p + Vector3(0, 0, 0.75), p + Vector3(-cos(a0) * 0.1885, sin(a0) * 0.1875, 0.72), p + Vector3(-cos(a1) * 0.1885, sin(a1) * 0.1875, 0.72),
			"minster_statue", [], [out, out, out])
	tm.blob(p + Vector3(0, 0.05, 0.86), Vector3(0.27, 0.07, 0.17), "minster_statue", 10, 5)
	tm.blob(p + Vector3(0, 0.19, 0.8), Vector3(0.105, 0.115, 0.145), "minster_statue", 10, 7)
	for s: float in [-1.0, 1.0]:
		tm.tube([p + Vector3(s * 0.27, 0.14, 0.52), p + Vector3(s * 0.3, 0.17, 0.2), p + Vector3(s * 0.04, 0.29, 0.26), p + Vector3(s * 0.015, 0.33, 0.4)], [0.075, 0.07, 0.05, 0.03], "minster_statue", 7)
	tm.blob(p + Vector3(0, 0.1, -0.93), Vector3(0.19, 0.1, 0.1), "minster_statue", 8, 5)
	tm.blob(p + Vector3(0.17, 0.16, -0.9), Vector3(0.07, 0.07, 0.09), "minster_statue", 7, 4)


## Cloth that has hung for lifetimes: long, creased, its hem in tatters.
static func _banner(tm: TownMesh, top: Vector3, s: float, n: int) -> void:
	tm.tube([top + Vector3(-s * 0.06, 0, -0.52), top + Vector3(-s * 0.06, 0, 0.52)], [0.025, 0.025], "timber_old", 6)
	J.sheet(tm, 12, 14, "minster_cloth", Vector3(-s, 0, 0), Vector2(0.92, 3.1), func(u: float, v: float) -> Vector3:
		var hem := 0.28 * absf(sin(u * 17.0 + n)) + 0.2 * absf(sin(u * 7.0 + n * 2.0))
		return top + Vector3(-s * (0.06 + 0.05 * sin(u * 11.0 + v * 2.0 + n) * v), -v * (2.95 - hem * v), (u - 0.5) * (0.92 - 0.05 * v)), true)


## Under the hole: what came down, and what came up.
static func _fallen(b) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var r := J.dice(1313)
	var c := Vector3(2.25, y, GAP.y - 0.1)
	for k in 26:
		var t := pow(r.randf(), 0.7)
		var a := r.randf() * TAU
		var p := c + Vector3(cos(a) * t * 1.0, 0, sin(a) * t * 1.75)
		p.x = maxf(p.x, 1.15)
		var big := lerpf(0.62, 0.22, t) * r.randf_range(0.7, 1.15)
		p.y += big * 0.28 + (1.0 - t) * 0.42 * r.randf()
		tm.hewn(p, Vector3(big * 1.35, big * 0.75, big), WITHIN, Vector3(r.randf_range(-28, 28), r.randf_range(0, 180), r.randf_range(-28, 28)), false)
	# a length of rib, whole
	J.sweep(tm, PackedVector3Array([c + Vector3(-0.7, 0.2, 1.5), c + Vector3(-0.35, 0.45, 0.9), c + Vector3(0.05, 0.62, 0.2)]), 0.26, 0.24, RIB, 7, {"arris": 0.05, "rough": 0.02})
	_solid(tm, c + Vector3(0.1, 0.35, 0), Vector3(1.7, 0.7, 3.2), CUT)
	for k in 24:
		var a := r.randf() * TAU
		var t := sqrt(r.randf())
		var p := c + Vector3(cos(a) * t * 1.15, 0, sin(a) * t * 2.1)
		if p.x < 0.95:
			continue
		tm.herb(["meadow", "bells", "daisy", "meadow", "flowers"][k % 5], p + Vector3(0, 0.25 * (1.0 - t), 0), r.randf_range(0.7, 1.2), r.randf() * TAU, Color(0.92, 0.9, 0.98))
	tm.herb("bush", c + Vector3(0.45, 0.3, -0.5), 1.1, 0.4)
	for k in 3:      # and ivy down the wall beside it
		tm.herb("ivy", Vector3(NAVE - 0.06, 4.6 + r.randf() * 5.0, GAP.y + 0.2 + r.randf_range(-1.2, 1.6)), r.randf_range(1.3, 1.9), -PI / 2)
