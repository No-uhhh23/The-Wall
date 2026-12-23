@tool
extends RefCounted
## The ways up inside a TownBuilding. Every house with an upper floor has one
## (spec "stairs": false only for houses nobody is meant to climb). plan() picks
## the form that fits, one flight for every floor:
##   straight  along the back wall (inn, tavern, armoury); further flights stand on the first
##   corner    three steps and a landing in a back corner, then along the back wall:
##             fits a cottage 6.4 m wide. In the corner away from the chimney.
##   spiral    round towers: up along the wall, floor above floor
## Lily's stair (spec "rooms") is drawn elsewhere and not planned here.
##
## A flight is a Dictionary: form, y0 (floor it starts from), rise, hole (Rect2
## in the floor above, straight and corner only) and what its form needs.
## You walk on smooth ramps ("=bridge" sounds like steps), never on the treads.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Fittings := preload("res://scripts/outpost/town/room_fittings.gd")
const WIDE := 1.15       # a corner stair and its landing
const LOW := 0.66        # height of the landing
const LEAD := 0.78       # how far the three steps reach into the room
const HEAD := 2.2        # room for a head
const SPIRAL_FROM := 50.0      # degrees from the door
const SPIRAL_SWEEP := 230.0
const SPIRAL_WIDE := 1.12      # a body is 0.8 wide, and the rail and the wall take some


static func plan(b) -> Array:
	var out := []
	var y: float = b.FLOOR_TOP
	var round_: bool = b.spec.get("round", false)
	for f in range(1, int(b.floors) + (1 if b.spec.get("roof_walk", false) else 0)):
		var top: float = b.floor_y(f)
		var fl := {"y0": y if f > 1 else 0.0, "rise": top - (y if f > 1 else 0.0), "form": "straight", "f": f}
		if round_:
			var from := maxf((fl.rise - 0.25 - HEAD) / fl.rise, 0.1)
			var r1: float = b.hw - b.T
			fl.merge({"form": "spiral", "r1": r1, "r0": r1 - SPIRAL_WIDE, "a0": SPIRAL_FROM, "a1": SPIRAL_FROM + SPIRAL_SWEEP, "cut": SPIRAL_FROM + SPIRAL_SWEEP * from}, true)
		elif straight_fits(b):
			var x0: float = -b.hw + b.T + 1.6
			var z0: float = -b.hd + b.T
			var clear := 0.0 if f == 1 else 1.0
			fl.merge({"x0": x0, "run": b.STAIR_RUN, "wide": 1.4, "z": z0 + 0.75, "hole": Rect2(x0 + clear, z0, b.STAIR_RUN - clear, 1.5)})
		else:
			var s := 1.0 if b._stack_at.z > 0.0 and b._stack_at.x < 0.0 else -1.0      # which back corner
			var ihw: float = b.hw - b.T
			var z0: float = -b.hd + b.T
			var run: float = minf(4.6, ihw * 2.0 - WIDE - 0.6)
			var a := s * (ihw - WIDE)      # where the long flight begins
			var from := clampf((float(fl.rise) - 0.45 - HEAD - LOW) / (float(fl.rise) - LOW) * run, 0.4, run * 0.4)
			var h0 := a - s * from
			var h1 := a - s * run
			fl.merge({"form": "corner", "side": s, "corner": s * ihw, "x0": a, "x1": h1, "run": run, "z0": z0, "hole": Rect2(minf(h0, h1), z0, absf(h1 - h0), WIDE)}, true)
		out.append(fl)
		y = top
	return out


static func straight_fits(b) -> bool:
	return b.w >= 2.0 * b.T + 1.6 + b.STAIR_RUN + 1.5


## What the flight covers of the room it starts in: {x0, x1, z0, z1, run}.
## z1 is where the room proper begins.
static func rect(b, fl: Dictionary) -> Dictionary:
	if fl.form == "corner":
		return {"x0": minf(fl.x0, fl.x1), "x1": maxf(fl.x0, fl.x1), "z0": fl.z0, "z1": fl.z0 + WIDE, "run": fl.run, "foot": fl.side}
	return {"x0": fl.x0, "x1": fl.x0 + fl.run, "z0": fl.z - 0.75, "z1": fl.z + 0.75, "run": fl.run}


## From where to where (x) something h high can stand before the first flight
## without hiding the way up: its tall end only.
static func tall_end(b, h: float) -> Vector2:
	var fl: Dictionary = b.flights[0]
	var low: float = LOW if fl.form == "corner" else 0.0
	var t := clampf((h - 0.25 - low) / (fl.rise - low), 0.0, 1.0)
	var way: float = -fl.side if fl.form == "corner" else 1.0
	var x: float = fl.x0 + way * fl.run * t
	return Vector2(x, b.hw - b.T) if way > 0.0 else Vector2(-b.hw + b.T, x)


## The floor in front of the first step, which nothing may stand on.
static func foot(b, fl: Dictionary) -> Rect2:
	if fl.form == "corner":
		return Rect2(minf(fl.corner, fl.x0), fl.z0, WIDE, WIDE + LEAD + 1.0)
	return Rect2(-b.hw + b.T, fl.z - 0.75, 1.6, 2.4)


## Where one steps off it, in the floor above.
static func head(_b, fl: Dictionary) -> Rect2:
	if fl.form == "corner":
		return Rect2(minf(fl.x1, fl.x1 - fl.side * 1.5), fl.z0 - 0.5, 1.5, WIDE + 1.3)
	return Rect2(fl.x0 + fl.run, fl.z - 1.2, 1.5, 3.0)


## A path up it, for tests and for people: floor points in building space.
static func path(b, fl: Dictionary) -> Array:
	var y0: float = maxf(fl.y0, b.FLOOR_TOP)
	var y1: float = fl.y0 + fl.rise
	match fl.form:
		"corner":
			var c: float = fl.corner - fl.side * WIDE * 0.5
			var z: float = fl.z0 + WIDE * 0.5
			return [Vector3(c, y0, fl.z0 + WIDE + LEAD + 0.6), Vector3(c, fl.y0 + LOW, z), Vector3(fl.x1 - fl.side * 0.5, y1, z), Vector3(fl.x1 - fl.side * 0.5, y1, fl.z0 + WIDE + 0.7)]
		"straight":
			return [Vector3(fl.x0 - 0.8, y0, fl.z), Vector3(fl.x0 + fl.run + 0.7, y1, fl.z)]
	var out := []
	var r: float = (fl.r0 + fl.r1) * 0.5
	out.append(_dir(fl.a0 - 20.0) * float(fl.r0) * 0.8 + Vector3(0, y0, 0))
	out.append(_dir(fl.a0 - 14.0) * r + Vector3(0, y0, 0))
	for k in 13:
		out.append(_dir(lerpf(fl.a0, fl.a1, k / 12.0)) * r + Vector3(0, fl.y0 + fl.rise * k / 12.0, 0))
	out.append(_dir(fl.a1 + 13.0) * r + Vector3(0, y1, 0))
	out.append(_dir(fl.a1 + 18.0) * float(fl.r0) * 0.7 + Vector3(0, y1, 0))
	return out


static func build(b, fl: Dictionary) -> void:
	match fl.form:
		"corner": _corner(b, fl)
		"spiral": _spiral(b, fl)
		_: _straight(b, fl)


static func _wedge(tm: TownMesh, pts: Array, mat := "=bridge") -> void:
	tm.add_shape(TownMesh.hull_shape(PackedVector3Array(pts)), Transform3D.IDENTITY, mat)


static func _straight(b, fl: Dictionary) -> void:
	var tm: TownMesh = b.tm
	tm.push_at(Vector3(fl.x0, fl.y0, fl.z))
	if fl.f == 1:
		var len := Vector2(fl.run, fl.rise).length()
		tm.add_shape(TownMesh.box_shape(Vector3(len, 0.2, 1.4)), Transform3D(Basis(Vector3.BACK, atan2(fl.rise, fl.run)), Vector3(fl.run / 2, fl.rise / 2 - 0.1, 0)), "=bridge")
		Fittings.stairs(tm, fl.run, fl.rise, 1.4, b.FLOOR_TOP, 1.0)
	else:
		_ramp(tm, fl.run, fl.rise, 1.4, 1.0, 0.0, -0.22)
		Fittings.stairs(tm, fl.run, fl.rise, 1.4, 0.0, 1.0, true)
	tm.pop()


## What one walks on, climbing +X from the origin, and the rail beside it at the side `open`.
## low: down to where it is solid (a second flight only as deep as its boards: under < 0).
static func _ramp(tm: TownMesh, run: float, rise: float, wide: float, open: float, low: float, under := 0.0) -> void:
	var h := wide * 0.5
	var pts := []
	var rail := []
	for z: float in [-h, h]:
		if under < 0.0:
			pts.append_array([Vector3(0, under, z), Vector3(0, 0, z), Vector3(run, rise, z), Vector3(run, rise + under, z)])
		else:
			pts.append_array([Vector3(0, low, z), Vector3(0, 0, z), Vector3(run, rise, z), Vector3(run, low, z)])
	for z: float in [open * h, open * (h + 0.06)]:
		rail.append_array([Vector3(0, 0, z), Vector3(run, rise, z), Vector3(run, rise + 0.95, z), Vector3(0, 0.95, z)])
	_wedge(tm, pts)
	_wedge(tm, rail, "wood")


static func _corner(b, fl: Dictionary) -> void:
	var tm: TownMesh = b.tm
	var s: float = fl.side
	var floor_: float = b.FLOOR_TOP if fl.f == 1 else 0.0
	var mid: float = fl.corner - s * WIDE * 0.5
	var y0: float = fl.y0
	# three steps toward the back wall, a landing, and round the corner
	tm.push_at(Vector3(mid, y0, fl.z0 + WIDE + LEAD), 90.0)
	var open := -s      # the room's side of the steps, in their own frame
	var h := WIDE * 0.5
	_wedge(tm, [Vector3(0, 0, -h), Vector3(0, 0, h), Vector3(LEAD, 0, -h), Vector3(LEAD, 0, h), Vector3(LEAD, LOW, -h), Vector3(LEAD, LOW, h)])
	for k in 3:
		var y := (k + 1) * LOW / 3.0
		var x := k * LEAD / 3.0
		if k < 2:
			J.beam(tm, Vector3(x + 0.11, y - 0.024, -h), Vector3(x + 0.11, y - 0.024, h), LEAD / 3.0 + 0.06, 0.048, "wood", 21 + k, {"arris": 0.013, "parts": 4, "bow": Vector3(0, -0.012, 0), "up": Vector3.UP})
		J.beam(tm, Vector3(x + 0.012, y - 0.135, -h), Vector3(x + 0.012, y - 0.135, h), 0.02, 0.22, "wood_dark", 25 + k, {"arris": 0.003, "parts": 1, "up": Vector3.UP})
		J.plank(tm, Vector3(x + 0.13, (floor_ + y - 0.04) * 0.5, open * (h - 0.012)), Vector3(0.262, y - 0.04 - floor_, 0.026), "wood_dark", 31 + k, {"arris": 0.005, "parts": 1})
	var post := Vector3(0.05, floor_, open * (h - 0.05))
	Fittings.newel(tm, post, 1.05)
	J.beam(tm, post + Vector3(0, 0.88, 0), Vector3(LEAD + 0.02, LOW + 0.9, post.z), 0.055, 0.048, "wood", 35, {"arris": 0.016})
	for k in 2:
		var x := 0.32 + k * 0.26
		var y := (k + 2) * LOW / 3.0 - 0.01
		Fittings.baluster(tm, Vector3(x, y, post.z), lerpf(floor_ + 0.88, LOW + 0.9, (x - 0.05) / LEAD) - y)
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(WIDE, LOW, WIDE)), Transform3D(Basis(), Vector3(mid, y0 + LOW * 0.5, fl.z0 + h)), "=bridge")
	for k in 6:
		J.plank(tm, Vector3(mid, y0 + LOW - 0.022, fl.z0 + (k + 0.5) * (WIDE + 0.03) / 6.0), Vector3(WIDE, 0.044, WIDE / 6.0), "wood", 41 + k, {"arris": 0.007, "parts": 3})
	tm.push_at(Vector3(fl.x0, y0 + LOW, fl.z0 + h), 0.0 if s < 0.0 else 180.0)
	open = -s
	_ramp(tm, fl.run, fl.rise - LOW, WIDE, open, -LOW)
	Fittings.stairs(tm, fl.run, fl.rise - LOW, WIDE, floor_ - LOW, open)
	tm.pop()


# ---------------------------------------------------------------- round towers

## The way `deg` looks from the middle of the tower, counted from the door.
static func _dir(deg: float) -> Vector3:
	return Vector3(sin(deg_to_rad(deg)), 0, cos(deg_to_rad(deg)))


## Treads let into the wall at one end and hung from a rail at the other.
static func _spiral(b, fl: Dictionary) -> void:
	var tm: TownMesh = b.tm
	var stone: bool = b.spec.get("kind", "") == "cartographer"
	var r0: float = fl.r0
	var r1: float = fl.r1
	var sweep: float = fl.a1 - fl.a0
	var low: float = b.FLOOR_TOP if fl.f == 1 else 0.0
	tm.push_at(Vector3(0, fl.y0, 0))
	var n := int(fl.rise / 0.215)
	var each := sweep / n
	var rail := []
	var sizes := []
	for k in n:
		var a: float = fl.a0 + k * each
		var y: float = (k + 1) * fl.rise / n
		var tread := PackedVector2Array()
		for q: Vector2 in [Vector2(r1 + 0.03, a - 1.2), Vector2(r1 + 0.03, a + each + 1.2), Vector2(r0, a + each + 1.8), Vector2(r0, a - 1.8)]:
			var d := _dir(q.y) * q.x
			tread.append(Vector2(d.x, d.z))
		var thick := 0.11 if stone else 0.06
		J.slab(tm, tread, y - thick, y, "slab_stone" if stone else "wood", 50 + k, 0.014)
		var in_ := _dir(a + each * 0.5) * (r0 + 0.07)
		if not stone:      # a bearer under every board
			J.beam(tm, _dir(a + each * 0.5) * r1 + Vector3(0, y - 0.11, 0), in_ + Vector3(0, y - 0.10, 0), 0.08, 0.1, "wood_dark", 80 + k)
		tm.tube([in_ + Vector3(0, y - 0.02, 0), in_ + Vector3(0, y + 0.5, 0), in_ + Vector3(0, y + 0.94, 0)], [0.014, 0.011, 0.014], "iron", 6)
		if k % 2 == 0 or k == n - 1:
			rail.append(in_ + Vector3(0, y + 0.95, 0))
			sizes.append(0.034)
	tm.tube(rail, sizes, "wood", 8)
	var post := _dir(fl.a0 - 5.0) * (r0 + 0.07) + Vector3(0, low, 0)
	Fittings.newel(tm, post, 1.12)
	tm.tube([post + Vector3(0, 1.0, 0), rail[0]], [0.034, 0.034], "wood", 8)
	# what one walks on: wedges, as thick as the treads, solid down to the floor at the start
	var parts := 12
	for k in parts:
		var a0: float = fl.a0 - 2.0 + (sweep + 2.0) * k / parts
		var a1: float = fl.a0 - 2.0 + (sweep + 2.0) * (k + 1) / parts
		var y0: float = fl.rise * k / parts
		var y1: float = fl.rise * (k + 1) / parts
		var pts := []
		var side := []
		for e: Array in [[a0, y0], [a1, y1]]:
			for r: float in [r0, r1 / cos(deg_to_rad((a1 - a0) * 0.5))]:
				var d := _dir(e[0]) * r
				pts.append(d + Vector3(0, e[1], 0))
				pts.append(d + Vector3(0, 0.0 if e[1] < 1.3 else e[1] - 0.2, 0))
			for r: float in [r0, r0 + 0.06]:
				var d := _dir(e[0]) * r
				side.append(d + Vector3(0, e[1], 0))
				side.append(d + Vector3(0, e[1] + 0.95, 0))
		_wedge(tm, pts)
		_wedge(tm, side, "wood")
	# nobody walks into the space below the first steps
	tm.pop()


## The floor of a round room at height y (its top), left open over the flight that
## comes up through it, with a rail along the open side. see: is it a deck out of doors?
static func round_floor(b, y: float, fl: Dictionary, mat: String, out_to := 0.0) -> void:
	var tm: TownMesh = b.tm
	const THICK := 0.15
	var r0: float = fl.r0
	var r1: float = maxf(fl.r1 + 0.04, out_to)
	var cut: float = fl.cut
	var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	var down := [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN]
	var at := func(deg: float, r: float, h: float) -> Vector3: return _dir(deg) * r + Vector3(0, h, 0)
	var steps := 36
	for k in steps:
		var a0 := 360.0 * k / steps
		var a1 := 360.0 * (k + 1) / steps
		tm.tri(Vector3(0, y, 0), at.call(a0, r0, y), at.call(a1, r0, y), mat, [], up.slice(0, 3))
		tm.tri(Vector3(0, y - THICK, 0), at.call(a0, r0, y - THICK), at.call(a1, r0, y - THICK), mat, [], down.slice(0, 3))
	tm.add_shape(TownMesh.cyl_shape(r0, THICK), Transform3D(Basis(), Vector3(0, y - THICK * 0.5, 0)), "wood" if mat.begins_with("floor_d") else mat)
	# the ring round it, from where the stair lets you off to where the next head needs room
	var from: float = fl.a1
	var to: float = cut + 360.0
	var n := 20
	for k in n:
		var a0 := lerpf(from, to, float(k) / n)
		var a1 := lerpf(from, to, float(k + 1) / n)
		tm.quad(at.call(a0, r0, y), at.call(a1, r0, y), at.call(a1, r1, y), at.call(a0, r1, y), mat, [], up)
		tm.quad(at.call(a0, r0, y - THICK), at.call(a1, r0, y - THICK), at.call(a1, r1, y - THICK), at.call(a0, r1, y - THICK), mat, [], down)
		if k % 2 == 0:
			var a2 := lerpf(from, to, float(k + 2) / n)
			var pts := []
			for a: float in [a0, a2]:
				for r: float in [r0 - 0.1, r1 + 0.03]:
					pts.append(at.call(a, r, y))
					pts.append(at.call(a, r, y - THICK))
			_wedge(tm, pts, "wood" if mat.begins_with("floor_d") else mat)
	if out_to > 0.0:      # out of doors the opening is only as wide as the stair
		for k in 12:
			var a0 := lerpf(cut, fl.a1, k / 12.0)
			var a1 := lerpf(cut, fl.a1, (k + 1) / 12.0)
			tm.quad(at.call(a0, fl.r1, y), at.call(a1, fl.r1, y), at.call(a1, r1, y), at.call(a0, r1, y), mat, [], up)
	# the edges of the opening
	for k in 14:
		var a0 := lerpf(cut, fl.a1, k / 14.0)
		var a1 := lerpf(cut, fl.a1, (k + 1) / 14.0)
		var n0 := _dir(a0)
		var n1 := _dir(a1)
		tm.quad(at.call(a0, r0, y), at.call(a1, r0, y), at.call(a1, r0, y - THICK), at.call(a0, r0, y - THICK), "wood_dark", [], [n0, n1, n1, n0])
	for a: float in [cut, fl.a1]:
		J.beam(tm, at.call(a, r0, y - THICK * 0.5 - 0.004), at.call(a, fl.r1, y - THICK * 0.5 - 0.004), 0.06, THICK, "wood_dark", int(a))
	# the rail: round the inner side, then out to the wall at the low end
	var top := []
	var low := []
	var th := []
	var tl := []
	var posts := 13
	for k in posts + 1:
		var p: Vector3 = at.call(lerpf(fl.a1, cut, float(k) / posts), r0 - 0.03, y)
		top.append(p + Vector3(0, 0.95, 0))
		low.append(p + Vector3(0, 0.08, 0))
		th.append(0.034)
		tl.append(0.018)
		if k == 0 or k == posts:
			Fittings.newel(tm, p, 1.05)
		else:
			Fittings.baluster(tm, p, 0.95)
	tm.tube(top, th, "wood", 8)
	tm.tube(low, tl, "wood_dark", 6)
	Fittings.railing(tm, at.call(cut, r0 - 0.03, y), at.call(cut, fl.r1 - 0.05, y))
	for k in 7:
		var a0 := lerpf(cut, fl.a1, k / 7.0)
		var a1 := lerpf(cut, fl.a1, (k + 1) / 7.0)
		var pts := []
		for a: float in [a0, a1]:
			for r: float in [r0 - 0.06, r0]:
				pts.append(at.call(a, r, y))
				pts.append(at.call(a, r, y + 0.98))
		_wedge(tm, pts, "wood")
	var e0: Vector3 = at.call(cut, r0 - 0.03, y)
	var e1: Vector3 = at.call(cut, fl.r1, y)
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(cut)), (e0 + e1) * 0.5 + Vector3(0, 0.49, 0)))
	tm.add_shape(TownMesh.box_shape(Vector3(0.07, 0.98, e0.distance_to(e1))), Transform3D.IDENTITY, "wood")
	tm.pop()


## Beams under a round floor (y: its underside), stopping short of the opening.
static func round_joists(b, y: float, fl: Dictionary) -> void:
	var tm: TownMesh = b.tm
	var n: int = absi(hash(String(b.spec.name))) + int(y * 10.0)
	for k in 12:
		var a := k * 30.0 + 15.0
		var over := false
		if not fl.is_empty():
			var q := fposmod(a - fl.cut, 360.0)
			over = q < fl.a1 - fl.cut + 4.0 or q > 356.0
		var reach: float = b.hw - b.T if not over else float(fl.r0) - 0.02
		J.beam(tm, _dir(a) * 0.2 + Vector3(0, y - 0.07, 0), _dir(a) * reach + Vector3(0, y - 0.07, 0), 0.12, 0.13, "wood_dark", n + k, {"arris": 0.02, "rough": 0.01})
	J.turned(tm, Vector3(0, y - 0.24, 0), [Vector2(0, 0), Vector2(0.16, 0.0), Vector2(0.24, 0.07), Vector2(0.24, 0.24)], 16, "wood_dark")
