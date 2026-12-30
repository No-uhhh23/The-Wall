extends RefCounted
## The Grey Goose's range. The back of its hall stands open over a sill (OPENING, spec
## "range"; TownBuilding cuts the hole and calls front()), and behind it lies a lane with
## three butts, a wooden goose on a line, a hurdle to stop what misses, ropes to keep
## people out. The lane is built by GooseRooms, on the ground as it lies.
## Everything is in the house's space: middle of the floor, the lane runs along -Z.

const Props := preload("res://scripts/outpost/town/street_props.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")

const WIDE := 4.7
const LOW := 0.98
const HIGH := 3.05
const HALF := 5.2                # the lane, half its width
const END := -31.0               # the hurdle
## each butt: foot, how it is turned, size, how far from the sill
const BUTTS := [[Vector2(-2.1, -14.4), 7.0, 1.10, 10], [Vector2(2.0, -21.4), -5.0, 1.25, 17], [Vector2(-0.5, -28.4), 1.0, 1.45, 24]]
const FACE_R := 0.72             # its straw
## ring -> [its edge, points, word], from the middle, as street_props.archery_butt paints them
const RINGS := [[0.095, 10, "Gold"], [0.21, 8, "Red"], [0.34, 6, "White"], [0.44, 4, "Blue"], [0.57, 2, "Outer white"], [FACE_R, 1, "Straw"]]
## the wooden goose: from where to where along the line, how high, how long it takes there and back
const LINE_Z := -18.0
const LINE_Y := 3.0
const LINE_X := 4.2
const FLIGHT := 9.0
const GOOSE := [Vector2(-0.98, 0.02), Vector2(-0.70, 0.13), Vector2(-0.42, 0.20), Vector2(-0.20, 0.46), Vector2(-0.34, 0.60), Vector2(-0.10, 0.62), Vector2(0.14, 0.30), Vector2(0.32, 0.20),
	Vector2(0.62, 0.22), Vector2(0.80, 0.30), Vector2(0.93, 0.27), Vector2(1.10, 0.19), Vector2(0.94, 0.17), Vector2(0.84, 0.13), Vector2(0.60, 0.06), Vector2(0.34, -0.10), Vector2(0.0, -0.17), Vector2(-0.40, -0.12)]


static func hole(hd: float) -> Array:
	return [Vector3(0, (LOW + HIGH) / 2.0, -hd), WIDE, HIGH - LOW]


## Is p (house space, on the ground) within r of the lane?
static func on_lane(x: float, z: float, r: float) -> bool:
	return absf(x) < HALF + r and z < 0.0 and z > END - 1.0 - r


## Oak in the gable over it, on whichever end of the house (yaw 0 or 180).
static func gable(tm: TownMesh, hd: float, yaw: float, half: float, eave: float, pitch: float) -> void:
	tm.push_at(Vector3.ZERO, yaw)
	var z := hd + 0.03
	var opts := {"arris": 0.03, "rough": 0.008}
	J.beam(tm, Vector3(-half, eave, z), Vector3(half, eave, z), 0.27, 0.24, "timber", 300, opts)
	var top := eave + half * pitch
	J.beam(tm, Vector3(0, eave + 0.1, z), Vector3(0, top - 0.35, z), 0.25, 0.22, "timber", 301, opts)
	var mid := eave + half * pitch * 0.48
	var reach := (top - mid) / pitch - 0.15
	J.beam(tm, Vector3(-reach, mid, z), Vector3(reach, mid, z), 0.23, 0.22, "timber", 302, opts)
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * half * 0.62, eave + 0.1, z), Vector3(s * reach * 0.35, mid - 0.08, z), 0.19, 0.19, "timber", 304 + int(s), opts)
	tm.pop()


## What the opening wears outside: posts, a head, a sill, its long flap propped up.
static func front(tm: TownMesh, far: TownMesh, hd: float) -> void:
	var z := -hd - 0.04
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * (WIDE / 2 + 0.10), 0.0, z), Vector3(s * (WIDE / 2 + 0.10), HIGH + 0.12, z), 0.24, 0.20, "timber", 71 + int(s), {"arris": 0.03, "rough": 0.008})
	J.beam(tm, Vector3(-WIDE / 2 - 0.40, HIGH + 0.13, z - 0.02), Vector3(WIDE / 2 + 0.40, HIGH + 0.13, z - 0.02), 0.26, 0.24, "timber", 75, {"arris": 0.03, "rough": 0.008})
	J.beam(tm, Vector3(-WIDE / 2 - 0.15, LOW - 0.10, z - 0.05), Vector3(WIDE / 2 + 0.15, LOW - 0.10, z - 0.05), 0.14, 0.30, "timber", 76, {"arris": 0.02, "rough": 0.006})
	# the flap that shuts it at night, up on two props
	var hinge := Vector3(0, HIGH + 0.22, z - 0.12)
	var tilt := Basis(Vector3.RIGHT, deg_to_rad(16.0))
	tm.push(Transform3D(tilt, hinge))
	for i in 12:
		var x := (i - 5.5) * WIDE / 12.0
		tm.box(Vector3(x, 0.0, -0.74), Vector3(WIDE / 12.0 - 0.012, 0.045, 1.48 + 0.02 * sin(i * 2.3)), "boards", Vector3.ZERO, false)
	for d: float in [0.22, 1.24]:
		tm.box(Vector3(0, -0.045, -d), Vector3(WIDE - 0.2, 0.05, 0.13), "wood_dark", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(s * 1.7, 0.035, -0.22), Vector3(0.07, 0.02, 0.62), "iron", Vector3.ZERO, false)
	tm.pop()
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * 2.15, LOW - 0.02, z - 0.16), hinge + tilt * Vector3(s * 2.15, -0.07, -1.24), 0.06, 0.06, "timber", 80 + int(s), {"arris": 0.014, "rough": 0.004})
	# staves stacked against the wall to season, more laid ready beside the lane
	for k in 13:
		var x := 2.95 + k * 0.095 + 0.02 * sin(k * 5.0)
		J.beam(tm, Vector3(x, 0.0, z - 0.42 - 0.05 * sin(k * 3.1)), Vector3(x + 0.08 * sin(k * 2.2), 1.95 + 0.22 * sin(k * 1.7), z - 0.06), 0.055, 0.045, ["timber", "wood", "wood_dark"][k % 3], 240 + k, {"arris": 0.01})
	for k in 9:
		var row := 0 if k < 4 else (1 if k < 7 else 2)
		J.beam(tm, Vector3(-4.35, 0.07 + row * 0.12, z - 0.35 - (k % 4) * 0.14 - row * 0.05), Vector3(-2.75 + 0.1 * sin(k * 4.0), 0.07 + row * 0.12, z - 0.35 - (k % 4) * 0.14 - row * 0.05), 0.11, 0.11, "timber", 260 + k, {"arris": 0.03})
	far.xf = tm.xf
	far.glass = tm.glass
	far.box(Vector3(0, (LOW + HIGH) / 2.0, -hd + 0.10), Vector3(WIDE, HIGH - LOW, 0.02), "pane", Vector3.ZERO, false)


## What stands before the shop: a goose in full flight over the porch, drawn like an arrow on
## a bow, a rack of bows one may try and one of spears. hd: the front wall.
static func shopfront(tm: TownMesh, hd: float, rng: RandomNumberGenerator) -> void:
	var z := hd + 2.02
	# the sign: bow, string and goose, read from across the street
	J.beam(tm, Vector3(-1.95, 3.42, z - 0.10), Vector3(1.95, 3.42, z - 0.10), 0.16, 0.14, "timber", 210, {"arris": 0.02, "rough": 0.006})
	for x: float in [-1.2, 1.2]:
		J.beam(tm, Vector3(x, 3.38, z - 0.10), Vector3(x * 0.9, 4.15, z - 0.05), 0.09, 0.08, "timber", 212 + int(x * 2), {"arris": 0.016})
	tm.push(Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.BACK, 0.12), Vector3(-0.05, 4.45, z + 0.05)))
	carved_goose(tm)
	tm.pop()
	for x: float in [-1.62, 1.62]:
		J.beam(tm, Vector3(x, 3.42, z - 0.10), Vector3(x, 4.02, z - 0.02), 0.07, 0.07, "timber", 216 + int(x), {"arris": 0.014})
		J.beam(tm, Vector3(x, 3.98, z - 0.08), Vector3(x, 4.02, z + 0.42), 0.05, 0.05, "timber", 219 + int(x), {"arris": 0.012})
		F.lantern(tm, Vector3(x, 3.98, z + 0.36))
	# bows to try, on a rail
	tm.push_at(Vector3(-2.95, 0, hd + 1.15), 10.0)
	_rack(tm, 1.7, 1.72, 220)
	for k in 6:
		W.bow(tm, Vector3(-0.68 + k * 0.27, 0.98, 0.09), 90.0, Vector3(0, 0, 0), [1.45, 1.6, 1.3, 1.65, 1.4, 1.55][k], k % 3 == 1, ["wood", "wood_dark", "timber"][k % 3])
	tm.pop()
	# spears, heads up
	tm.push_at(Vector3(3.05, 0, hd + 1.05), -10.0)
	_rack(tm, 1.3, 1.25, 230)
	for x: float in [-0.36, 0.30]:
		tm.push_at(Vector3(x, 0.1, 0.10))
		W.spear_bundle(tm, Vector3.ZERO, rng, 4)
		tm.pop()
	tm.pop()


## The sign: a goose in the round, neck out, wings up, every quill its own slat. Beak along +X.
static func carved_goose(tm: TownMesh) -> void:
	tm.tube([Vector3(-0.95, 0.10, 0), Vector3(-0.62, 0.05, 0), Vector3(-0.20, 0.0, 0), Vector3(0.25, 0.02, 0), Vector3(0.55, 0.10, 0), Vector3(0.68, 0.16, 0)],
			[0.05, 0.16, 0.25, 0.23, 0.13, 0.085], "slab_stone", 16)
	tm.tube([Vector3(-0.60, -0.05, 0), Vector3(-0.18, -0.10, 0), Vector3(0.22, -0.08, 0), Vector3(0.48, 0.02, 0)], [0.08, 0.185, 0.17, 0.08], "limewash", 14)
	tm.tube([Vector3(0.52, 0.10, 0), Vector3(0.82, 0.22, 0), Vector3(1.12, 0.33, 0), Vector3(1.36, 0.36, 0)], [0.125, 0.078, 0.064, 0.060], "feather_dark", 12)
	tm.blob(Vector3(1.44, 0.37, 0), Vector3(0.125, 0.085, 0.078), "feather_dark", 14, 9)
	tm.tube([Vector3(1.52, 0.365, 0), Vector3(1.64, 0.345, 0), Vector3(1.75, 0.325, 0)], [0.052, 0.036, 0.012], "paint_ochre", 10)
	for s: float in [-1.0, 1.0]:
		tm.blob(Vector3(1.48, 0.40, 0.066 * s), Vector3(0.018, 0.018, 0.012), "limewash", 8, 5)
		# each wing: long quills behind, short ones over them
		for row in 2:
			var many := 11 if row == 0 else 9
			for k in many:
				var t := k / float(many - 1)
				var root := Vector3(0.32 - t * 0.34, 0.12 + t * 0.42, s * (0.17 + t * 0.30 + 0.025 * row))
				var way := Vector3(-0.92 + t * 0.30, 0.10 + t * 0.95, s * (0.10 + t * 0.42)).normalized()
				var long := lerpf(0.55, 1.12, sin(t * 2.3)) * (1.0 if row == 0 else 0.55)
				var flat := Vector3(0, 0, s).cross(way).normalized()
				var tip := root + way * long
				var w := 0.060 if row == 0 else 0.052
				var out := way.cross(flat).normalized() * 0.012
				var mid := root + way * long * 0.72
				var mat: String = ("feather_dark" if k % 3 else "slab_stone") if row == 0 else ("slab_stone" if k % 2 else "limewash")
				for f: float in [-1.0, 1.0]:
					var o := out * f
					var n := out.normalized() * f
					var a := [root - flat * w * 0.6 + o, mid - flat * w + o, mid + flat * w + o, root + flat * w * 0.6 + o]
					if f < 0.0:
						a.reverse()
					tm.quad(a[0], a[1], a[2], a[3], mat, [], [n, n, n, n])
					var b := [mid - flat * w + o, tip + flat * w * 0.2 + o, mid + flat * w + o]
					if f < 0.0:
						b.reverse()
					tm.tri(b[0], b[1], b[2], mat, [], [n, n, n])
		tm.tube([Vector3(0.36, 0.10, s * 0.17), Vector3(0.20, 0.34, s * 0.32), Vector3(0.00, 0.60, s * 0.50)], [0.055, 0.045, 0.02], "slab_stone", 9)
	for k in 5:      # tail
		var t := (k - 2) * 0.20
		tm.box(Vector3(-1.08, 0.12, t * 0.35), Vector3(0.42, 0.020, 0.085), "limewash" if k % 2 else "feather_dark", Vector3(0, rad_to_deg(t), -8), false)


static func _rack(tm: TownMesh, wide: float, high: float, s: int) -> void:
	for x: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(x * wide / 2, 0, 0.16), Vector3(x * wide / 2, high, -0.03), 0.08, 0.07, "timber", s + int(x), {"arris": 0.016, "rough": 0.005})
		J.beam(tm, Vector3(x * wide / 2, 0, -0.34), Vector3(x * wide / 2, high * 0.86, -0.04), 0.07, 0.06, "timber", s + 3 + int(x), {"arris": 0.014, "rough": 0.005})
	for y: float in [0.34, high - 0.12]:
		J.beam(tm, Vector3(-wide / 2 - 0.10, y, 0.02), Vector3(wide / 2 + 0.10, y, 0.02), 0.07, 0.06, "timber", s + 6 + int(y * 3), {"arris": 0.014, "rough": 0.005})


## Where the face of butt i is, +Z out of it.
static func face(i: int, low: Callable) -> Transform3D:
	var b: Array = BUTTS[i]
	var foot := Transform3D(Basis(Vector3.UP, deg_to_rad(b[1])).scaled(Vector3.ONE * b[2]), Vector3(b[0].x, low.call(b[0].x, b[0].y), b[0].y))
	return foot * Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)), Vector3(0, 1.32, 0.14)) * Transform3D(Basis(), Vector3(0, 0, 0.12))


## The lane, under `parent`. low(x, z): the ground's height there. Returns the wooden goose.
static func lane(parent: Node3D, low: Callable) -> Node3D:
	var at := func(x: float, z: float, y := 0.0) -> Vector3: return Vector3(x, low.call(x, z) + y, z)
	var tm := TownMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4410
	for i in BUTTS.size():
		var b: Array = BUTTS[i]
		tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(b[1])).scaled(Vector3.ONE * b[2]), at.call(b[0].x, b[0].y)))
		Props.archery_butt(tm, Vector3.ZERO, 0.0, i + 2)
		tm.pop()
		# how far, in notches on a stake, and a lantern for the evenings
		var s := 1.0 if b[0].x < 0.0 else -1.0
		var post: Vector3 = at.call(b[0].x + s * 1.55, b[0].y + 0.9)
		J.beam(tm, post - Vector3(0, 0.3, 0), post + Vector3(0, 1.75, 0), 0.10, 0.10, "timber", 90 + i, {"arris": 0.022, "rough": 0.006})
		for k in i + 1:
			tm.box(post + Vector3(0, 1.32 - k * 0.12, 0), Vector3(0.125, 0.045, 0.125), "limewash", Vector3.ZERO, false)
		J.beam(tm, post + Vector3(0.05 * s, 1.62, 0), post + Vector3(-0.46 * s, 1.68, 0), 0.05, 0.05, "timber", 95 + i, {"arris": 0.012})
		F.lantern(tm, post + Vector3(-0.40 * s, 1.36, 0))
	# the hurdle: woven panels between stakes
	for k in 5:
		var x := (k - 2) * 2.1
		tm.push_at(at.call(x, END), (k - 2) * -4.0)
		Stall.wattle(tm, 2.0, -0.15, 2.5 + 0.12 * sin(k * 1.9), 0.0, rng)
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(s * 1.0, -0.35, -0.05), Vector3(s * 1.0, 2.75, -0.05), 0.09, 0.09, "timber", 100 + k * 2 + int(s), {"arris": 0.02, "rough": 0.006})
		var sh := BoxShape3D.new()
		sh.size = Vector3(2.1, 2.8, 0.15)
		tm.add_shape(sh, Transform3D(Basis(), Vector3(0, 1.3, 0)), "boards")
		tm.pop()
	# ropes either side, rags on them
	for s: float in [-1.0, 1.0]:
		var was := Vector3.ZERO
		for k in 7:
			var z := lerpf(-8.6, END, k / 6.0)
			var foot: Vector3 = at.call(s * (HALF + 0.12 * sin(k * 2.1)), z)
			J.beam(tm, foot - Vector3(0, 0.3, 0), foot + Vector3(0.03 * sin(k * 3.0), 1.05, 0), 0.08, 0.08, "timber", 120 + k + int(s) * 10, {"arris": 0.02, "rough": 0.006})
			var top := foot + Vector3(0, 0.92, 0)
			if k > 0:
				var pts := []
				var rad := []
				for j in 9:
					var t := j / 8.0
					pts.append(was.lerp(top, t) - Vector3(0, 0.22 * 4.0 * t * (1.0 - t), 0))
					rad.append(0.013)
				tm.tube(pts, rad, "rope", 5)
				for j: int in [2, 6]:
					var p: Vector3 = pts[j]
					var w := 0.10 + 0.02 * sin(k + j)
					J.sheet(tm, 3, 4, ["cloth_oat", "paint_red"][(k + j / 4) % 2], Vector3(s, 0, 0), Vector2(0.3, 0.4), func(u: float, v: float) -> Vector3:
						return p + Vector3(0.03 * sin(v * 3.0 + u * 2.0), -0.32 * v, (u - 0.5) * 2.0 * w * (1.0 - 0.35 * v)))
				var sh := BoxShape3D.new()
				sh.size = Vector3(0.10, 1.1, was.distance_to(top))
				tm.add_shape(sh, Transform3D(Basis.looking_at(top - was), (was + top) / 2.0 - Vector3(0, 0.4, 0)), "rope")
			was = top
	# the line the goose runs on
	for s: float in [-1.0, 1.0]:
		var foot: Vector3 = at.call(s * (LINE_X + 0.75), LINE_Z)
		J.beam(tm, foot - Vector3(0, 0.4, 0), Vector3(foot.x + s * 0.12, LINE_Y + 1.35, LINE_Z), 0.13, 0.13, "timber", 140 + int(s), {"arris": 0.028, "rough": 0.008})
		J.beam(tm, foot + Vector3(0, 1.3, -0.03), foot + Vector3(s * 0.7, -0.2, -0.03), 0.07, 0.07, "timber", 143 + int(s), {"arris": 0.016})
	tm.tube([Vector3(-LINE_X - 0.8, LINE_Y + 1.18, LINE_Z), Vector3(0, LINE_Y + 1.10, LINE_Z), Vector3(LINE_X + 0.8, LINE_Y + 1.18, LINE_Z)], [0.012, 0.012, 0.012], "rope", 5)
	tm.commit(parent, "Lane")
	return _goose(parent)


## Cut from one board and painted: grey back, pale belly, black beak-tip and all.
static func _goose(parent: Node3D) -> Node3D:
	var n := Node3D.new()
	n.name = "WoodenGoose"
	parent.add_child(n)
	var tm := TownMesh.new()
	paint_goose(tm)
	for x: float in [-0.30, 0.34]:      # its cords
		tm.tube([Vector3(x, 0.15, 0), Vector3(x * 0.8, 1.10, 0)], [0.007, 0.007], "rope", 4)
	tm.commit(n, "Board")
	return n


static func paint_goose(tm: TownMesh) -> void:
	_cutout(tm, GOOSE, 0.030, "feather_dark")
	_cutout(tm, [Vector2(-0.42, 0.00), Vector2(0.0, 0.04), Vector2(0.34, -0.01), Vector2(0.58, 0.07), Vector2(0.34, -0.09), Vector2(0.0, -0.16), Vector2(-0.40, -0.11)], 0.036, "cloth_oat")
	_cutout(tm, [Vector2(0.94, 0.172), Vector2(0.93, 0.262), Vector2(1.09, 0.19)], 0.037, "paint_ochre")
	_cutout(tm, [Vector2(-0.95, 0.022), Vector2(-0.70, 0.12), Vector2(-0.64, 0.02)], 0.037, "cloth_oat")
	for k in 5:      # the wing's quills
		var a := Vector2(0.10 - k * 0.075, 0.26 - k * 0.02)
		_cutout(tm, [a, a + Vector2(0.05, 0.0), a + Vector2(-0.17, 0.32 - k * 0.055), a + Vector2(-0.23, 0.30 - k * 0.055)], 0.038 + 0.001 * k, "cloth_oat" if k % 2 else "feather")
	for s: float in [-1.0, 1.0]:
		tm.lathe(Vector3(0.85, 0.245, 0.032 * s), [Vector2(0.018, -0.006), Vector2(0.018, 0.006), Vector2(0, 0.008)], 8, "iron")


static func _cutout(tm: TownMesh, outline: Array, half: float, mat: String) -> void:
	var pts := PackedVector2Array(outline)
	var ids := Geometry2D.triangulate_polygon(pts)
	for i in range(0, ids.size(), 3):
		var a := pts[ids[i]]
		var b := pts[ids[i + 1]]
		var c := pts[ids[i + 2]]
		if (b - a).cross(c - a) < 0.0:
			var t := b
			b = c
			c = t
		tm.tri(Vector3(a.x, a.y, half), Vector3(b.x, b.y, half), Vector3(c.x, c.y, half), mat, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
		tm.tri(Vector3(a.x, a.y, -half), Vector3(c.x, c.y, -half), Vector3(b.x, b.y, -half), mat, [], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
	var turn := 1.0 if not Geometry2D.is_polygon_clockwise(pts) else -1.0
	for i in pts.size():
		var a := pts[i]
		var b := pts[(i + 1) % pts.size()]
		if turn < 0.0:
			var t := a
			a = b
			b = t
		tm.quad(Vector3(a.x, a.y, half), Vector3(a.x, a.y, -half), Vector3(b.x, b.y, -half), Vector3(b.x, b.y, half), mat)


static func hits_goose(p: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(p, PackedVector2Array(GOOSE))
