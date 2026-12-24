extends RefCounted
## What stands along the town's roads, each piece worked by hand like the
## furniture indoors (joinery.gd): lamp posts, fences, bridges, the notice
## board, the training yard, the flags over the market. TownProps and
## TownBuilder say where; here is only how they are made.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")

const Stones := preload("res://scripts/outpost/town/stones.gd")
const Art := preload("res://scripts/outpost/town/street_art.gd")

const LAMP_KINDS := 6


# ---------------------------------------------------------------- lamp posts

## A squared post in a socket of stones. Half of them carry a timber arm on a
## curved brace, half a smith's bracket. The arm reaches along local -X.
## height: of the post. Returns where the light sits, in tm's outer space.
static func lamp_post(tm: TownMesh, base: Vector3, yaw: float, height: float, lean: Vector2, glow: String) -> Vector3:
	tm.push_at(base, yaw)
	var n := J.seed_at(tm, Vector3.ZERO)
	var kind := n % LAMP_KINDS
	var at := Transform3D(Basis.from_euler(Vector3(lean.x, 0, lean.y)) * Basis.from_scale(Vector3(1, height / 3.8, 1)), Vector3.ZERO)
	J.stamp(tm, "lamp_post/%d" % kind, at, n, _draw_post.bind(kind))
	J.stamp(tm, "lamp_foot/%d" % (n % 4), Transform3D(Basis(Vector3.UP, n % 6), Vector3.ZERO), n, _draw_foot.bind(n % 4))
	if kind == 2:      # what grows up the one with the vine (plants can't be stamped)
		for k in 6:
			var a := k * 2.1
			tm.herb("ivy", at * (_post_heart(kind, 0.15 + k * 0.38) + Vector3(cos(a) * 0.14, 0, sin(a) * 0.14)), 0.46 - 0.04 * k, -a)
	var hook := at * Vector3(-0.66 if kind % 2 else -0.62, 3.4 if kind % 2 else 3.36, 0)
	J.stamp(tm, "lamp_glass/" + glow, Transform3D(Basis(Vector3.UP, n % 5), hook), 0, func(t: TownMesh) -> void: TownFurniture.lantern(t, Vector3.ZERO, glow, 1.35))
	var world := tm.xf * (hook + Vector3(0, -0.45, 0))
	var cs := CylinderShape3D.new()
	cs.radius = 0.2
	cs.height = height
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, height / 2, 0)))
	tm.pop()
	return world


static func _draw_foot(t: TownMesh, kind: int) -> void:
	var r := J.dice(300 + kind)
	var n := 5 + kind % 2
	for k in n:
		var a := TAU * k / n
		t.push_at(Vector3(cos(a) * 0.2, 0.03 + r.randf_range(-0.03, 0.02), sin(a) * 0.2), rad_to_deg(-a))
		t.hewn(Vector3.ZERO, Vector3(0.2, r.randf_range(0.24, 0.36), 0.24), "stone_dark", Vector3(r.randf_range(-5, 5), r.randf_range(-8, 8), 7), false, 0.2)
		t.pop()


## How far the middle of each kind of post is off the straight line.
static func _post_bow(r: RandomNumberGenerator) -> Vector3:
	return Vector3(r.randf_range(-0.09, 0.09), 0, r.randf_range(-0.09, 0.09))


## The heart of a post at height y (it is bowed, so not over its foot).
static func _post_heart(kind: int, y: float) -> Vector3:
	var t := (y + 0.35) / 4.15
	return _post_bow(J.dice(400 + kind)) * 4.0 * t * (1.0 - t) + Vector3(0, y, 0)


static func _draw_post(t: TownMesh, kind: int) -> void:
	var r := J.dice(400 + kind)
	var post := J.beam(t, Vector3(0, -0.35, 0), Vector3(0, 3.8, 0), 0.19, 0.18, "timber", kind,
		{"taper": 0.74, "arris": 0.03, "rough": 0.014, "bow": _post_bow(r), "up": Vector3.BACK})
	Art.lamp_dress(t, kind, post)
	if kind % 2:      # timber arm, tenoned through the post and pegged, on a grown brace
		J.beam(t, _post_heart(kind, 3.52) + Vector3(0.17, 0, 0), Vector3(-0.8, 3.55 + r.randf_range(-0.02, 0.03), 0), 0.1, 0.11, "timber", kind + 9, {"taper": 0.8, "arris": 0.019})
		var pts := PackedVector3Array()
		for k in 7:
			var q := k / 6.0
			pts.append((_post_heart(kind, 2.92) * Vector3(1, 0, 1)) * (1.0 - q) + Vector3(-0.06 - 0.5 * q, 2.92 + 0.56 * sin(q * PI * 0.5), 0))
		J.sweep(t, pts, 0.075, 0.07, "timber", kind + 20, {"arris": 0.019, "rough": 0.004})
		for p: Vector3 in [_post_heart(kind, 3.52) + Vector3(0.12, 0, 0), _post_heart(kind, 2.99) - Vector3(0.09, 0, 0)]:
			t.tube([p + Vector3(0, 0, -0.1), p + Vector3(0, 0, 0.1)], [0.014, 0.014], "wood", 6)
		for y: float in [3.535]:      # the iron strap its hook hangs from
			t.tube([Vector3(-0.66, y + 0.065, 0.056), Vector3(-0.66, y - 0.06, 0.056), Vector3(-0.66, y - 0.075, 0.0), Vector3(-0.66, y - 0.06, -0.056), Vector3(-0.66, y + 0.065, -0.056), Vector3(-0.66, y + 0.065, 0.056)], [0.011, 0.011, 0.011, 0.011, 0.011, 0.011], "iron", 5)
		t.tube([Vector3(-0.66, 3.465, 0), Vector3(-0.66, 3.4, 0)], [0.009, 0.009], "iron", 5)
	else:             # a smith's bracket: a bar drawn out into a curl, a scroll beneath
		for y: float in [2.98, 3.5]:
			J.collar(t, post, y, [Vector2(-0.004, -0.03), Vector2(0.009, -0.023), Vector2(0.009, 0.023), Vector2(-0.004, 0.03)], "iron")
		var arm := [J.skin(post, 3.5, Vector3.LEFT), Vector3(-0.3, 3.535, 0), Vector3(-0.5, 3.52, 0), Vector3(-0.66, 3.45, 0), Vector3(-0.7, 3.38, 0), Vector3(-0.665, 3.335, 0), Vector3(-0.615, 3.345, 0), Vector3(-0.605, 3.385, 0)]
		t.tube(arm, [0.021, 0.02, 0.018, 0.016, 0.014, 0.013, 0.012, 0.009], "iron", 6)
		var scroll := []
		var thick := []
		for k in 22:      # it unrolls from a tight eye under the arm down to the post
			var q := k / 21.0
			var a := lerpf(-1.4 * TAU, 0.0, q) - 0.5
			var rad := lerpf(0.025, 0.17, q)
			scroll.append(Vector3(-0.29 + cos(a) * rad * 0.9, 3.33 + sin(a) * rad, 0))
			thick.append(lerpf(0.009, 0.015, q))
		scroll.append(J.skin(post, 3.1, Vector3.LEFT) - Vector3(0.012, 0, 0))
		thick.append(0.015)
		scroll.append(J.skin(post, 2.98, Vector3.LEFT) - Vector3(0.008, 0, 0))
		thick.append(0.015)
		t.tube(scroll, thick, "iron", 5)


# ---------------------------------------------------------------- fences

## Split rails through mortised posts, following the ground.
static func fence(tm: TownMesh, pts: Array, height: Callable, collide: bool) -> void:
	var dice := J.dice(J.seed_at(tm, Vector3((pts[0] as Vector2).x, 0, (pts[0] as Vector2).y)))
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n := maxi(1, int(a.distance_to(b) / 2.4))
		for i in n:
			var p0 := a.lerp(b, float(i) / n)
			var p1 := a.lerp(b, float(i + 1) / n)
			var from := Vector3(p0.x, height.call(p0.x, p0.y), p0.y)
			var to := Vector3(p1.x, height.call(p1.x, p1.y), p1.y)
			var way := (to - from).normalized()
			var flat := atan2(way.x, way.z)
			_fence_post(tm, from, flat, dice)
			if k == pts.size() - 2 and i == n - 1 and not p1.is_equal_approx(pts[0]):
				_fence_post(tm, to, flat, dice)
			var side := way.cross(Vector3.UP).normalized()
			for row in 2:
				# rails run past each other inside the post, the thin ends side by side
				var over := side * 0.028 * (1.0 if i % 2 else -1.0)
				var h := 0.46 + row * 0.42
				var v := dice.randi_range(0, 7)
				var tilt := dice.randf_range(-0.05, 0.05)
				var p := from + Vector3(0, h + tilt, 0) + over - way * 0.12
				var q := to + Vector3(0, h - tilt + dice.randf_range(-0.03, 0.03), 0) + over + way * 0.12
				var run := (q - p)
				var z := run.normalized()
				var x := Vector3.UP.cross(z).normalized()
				J.stamp(tm, "rail/%d" % v, Transform3D(Basis(x * (1.0 if v % 3 else -1.0), z.cross(x) * (1.0 if v % 3 else -1.0), z * run.length()), p), dice.randi_range(0, 200), _draw_rail.bind(v))
			if collide:
				var s := BoxShape3D.new()
				s.size = Vector3(0.2, 1.2, from.distance_to(to))
				var d := to - from
				tm.add_shape(s, Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), (from + to) / 2 + Vector3(0, 0.6, 0)), "timber")


static func _fence_post(tm: TownMesh, p: Vector3, yaw: float, dice: RandomNumberGenerator) -> void:
	var v := dice.randi_range(0, 5)
	J.stamp(tm, "fence_post/%d" % v, Transform3D(Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(dice.randf_range(-0.05, 0.05), 0, dice.randf_range(-0.07, 0.07))), p), dice.randi_range(0, 200), func(t: TownMesh) -> void:
		var r := J.dice(500 + v)
		var top := r.randf_range(1.08, 1.28)
		J.beam(t, Vector3(0, -0.25, 0), Vector3(r.randf_range(-0.02, 0.02), top, r.randf_range(-0.02, 0.02)), r.randf_range(0.15, 0.18), r.randf_range(0.14, 0.17), "timber", v, {"taper": 0.86, "arris": 0.023, "rough": 0.012, "up": Vector3.BACK})
		t.cyl(Vector3(0, top - 0.004, 0), 0.05, 0.012, "log", 8, 0.045))


## One metre of rail along +Z, to be drawn out to the length it is needed.
static func _draw_rail(t: TownMesh, v: int) -> void:
	var r := J.dice(600 + v)
	var wide := r.randf_range(0.085, 0.12)
	var pts := PackedVector3Array()
	for k in 6:
		var q := k / 5.0
		pts.append(Vector3(sin(q * PI) * r.randf_range(-0.03, 0.03), sin(q * PI) * r.randf_range(-0.035, 0.02), q))
	J.sweep(t, pts, wide, wide * r.randf_range(0.65, 0.95), "timber", v, {"taper": r.randf_range(0.7, 0.95), "arris": 0.023, "rough": 0.01})


# ---------------------------------------------------------------- bridges

## Arched bridge from a to b (both on the banks). Walkable: a chain of ten flat
## shapes under what is seen, so feet and wheels never catch.
static func bridge(tm: TownMesh, a: Vector3, b: Vector3, width: float, stone: bool) -> void:
	var d := b - a
	var length := d.length()
	tm.push(Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), a))
	var slope := d.y / length
	var rise := 0.9
	var n := 10
	var prev := Vector3.ZERO
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := Vector3(0, rise * sin(PI * t) + slope * length * t, length * t)
		var mid := (prev + p) / 2
		var seg := p - prev
		var tip := Basis(Vector3.RIGHT, -atan2(seg.y, seg.z))
		var deck := BoxShape3D.new()
		deck.size = Vector3(width, 0.24, seg.length() + 0.05)
		tm.add_shape(deck, Transform3D(tip, mid + Vector3(0, -0.1, 0)), "cobble" if stone else "=bridge")
		for sx: float in [-1.0, 1.0]:
			var s := BoxShape3D.new()
			s.size = Vector3(0.3 if stone else 0.2, 0.9 if stone else 1.1, seg.length() + 0.05)
			tm.add_shape(s, Transform3D(tip, mid + Vector3(sx * (width / 2 + (0.15 if stone else 0.0)), 0.45 if stone else 0.55, 0)), "stone" if stone else "timber")
		prev = p
	var line := func(t: float) -> float: return rise * sin(PI * t) + slope * length * t
	if stone:
		_stone_bridge(tm, length, width, line)
	else:
		_wood_bridge(tm, length, width, line)
	tm.pop()


static func _stone_bridge(tm: TownMesh, length: float, width: float, line: Callable) -> void:
	var r := J.dice(J.seed_at(tm, Vector3.ZERO))
	var half := width * 0.5
	# the paving: every stone its own, two ways of long slabs where the wheels go, small ones in between
	J.sheet(tm, 2, 26, "ancient_bed", Vector3.UP, Vector2(width, length), func(u: float, v: float) -> Vector3:
		return Vector3((u * 2.0 - 1.0) * (half + 0.02), line.call(v) - 0.025, v * length))
	var tip := func(z: float) -> float: return rad_to_deg(-atan2(line.call(minf(z / length + 0.02, 1.0)) - line.call(maxf(z / length - 0.02, 0.0)), 0.04 * length))
	for s: float in [-1.0, 1.0]:
		var z := 0.02
		while z < length - 0.1:
			var l := minf(r.randf_range(0.7, 1.25), length - z)
			Stones.block(tm, Vector3(s * width * 0.215 + r.randfn(0, 0.012), line.call((z + l * 0.5) / length) - 0.05 + r.randf_range(-0.008, 0.006), z + l * 0.5), Vector3(0.52 + r.randf_range(-0.04, 0.04), 0.17, l - 0.03), "ancient_cut", Vector3(tip.call(z + l * 0.5), r.randfn(0, 1.0), -s * 1.2), 4, 0.05)
			z += l
	var strips := [[-half + 0.02, -width * 0.215 - 0.28], [-width * 0.215 + 0.28, width * 0.215 - 0.28], [width * 0.215 + 0.28, half - 0.02]]
	for q: Array in strips:
		var z := 0.0
		var row := 0
		while z < length - 0.08:
			var d := minf(r.randf_range(0.27, 0.38), length - z)
			var x: float = q[0]
			var wide: float = q[1] - q[0]
			var n := maxi(1, roundi(wide / 0.37)) + (row % 2 if wide > 0.8 else 0)
			for k in n:
				var w := wide / n * (r.randf_range(0.82, 1.18) if k < n - 1 else 1.0)
				w = minf(w, q[1] - x) if k < n - 1 else float(q[1]) - x
				if w > 0.12:
					Stones.block(tm, Vector3(x + w * 0.5, line.call((z + d * 0.5) / length) - 0.05 + r.randf_range(-0.016, 0.012), z + d * 0.5), Vector3(w - 0.028, 0.17, d - 0.028), ["ancient_cut", "stone_dark_cut", "ancient_cut", "stone_big_cut"][r.randi() % 4], Vector3(tip.call(z + d * 0.5) + r.randfn(0, 1.4), r.randfn(0, 2.2), r.randfn(0, 1.4)), 2, 0.09)
				x += w
			z += d
			row += 1
	# one arch over the water, sprung from below the banks
	var s0 := 0.17
	var s1 := 0.83
	var under := func(t: float) -> float:
		if t <= s0 or t >= s1:
			return -2.6
		var q := (t - s0) / (s1 - s0) * 2.0 - 1.0
		return lerpf(-1.75, line.call(0.5) - 0.62, sqrt(maxf(1.0 - q * q, 0.0)))
	var steps := [0.0, 0.05, 0.11, 0.1699, 0.1701, 0.18, 0.2, 0.23, 0.27, 0.32, 0.38, 0.44, 0.5, 0.56, 0.62, 0.68, 0.73, 0.77, 0.8, 0.82, 0.8299, 0.8301, 0.89, 0.95, 1.0]
	for sx: float in [-1.0, 1.0]:
		var out := half + 0.3
		# spandrel and parapet in one face outside, the parapet's own face inside
		J.sheet(tm, steps.size() - 1, 5, "stone", Vector3(sx, 0, 0), Vector2(length, 1.0), func(u: float, v: float) -> Vector3:
			var t: float = steps[roundi(u * (steps.size() - 1))]
			return Vector3(sx * out, lerpf(under.call(t), line.call(t) + 0.62, v), t * length))
		J.sheet(tm, 24, 2, "ancient_bed", Vector3(-sx, 0, 0), Vector2(length, 0.7), func(u: float, v: float) -> Vector3:
			return Vector3(sx * (half + 0.05), line.call(u) - 0.05 + 0.69 * v, u * length))
		J.sheet(tm, 1, 24, "ancient_bed", Vector3.UP, Vector2(0.3, length), func(u: float, v: float) -> Vector3:      # its top, under the coping's joints
			return Vector3(sx * lerpf(half, out, u), line.call(v) + 0.62, v * length))
		for row in 2:      # two courses inside
			var zc := 0.3 - 0.2 * row
			while zc < length - 0.25:
				var l := minf(r.randf_range(0.42, 0.95), length - 0.2 - zc)
				if length - 0.2 - zc - l < 0.3:
					l = length - 0.2 - zc
				Stones.block(tm, Vector3(sx * (half + 0.1 + r.randf_range(-0.012, 0.012)), line.call((zc + l * 0.5) / length) + 0.15 + row * 0.31, zc + l * 0.5), Vector3(0.22, 0.3, l - 0.022), "ancient_cut" if r.randf() < 0.75 else "stone_big_cut", Vector3(tip.call(zc + l * 0.5), r.randfn(0, 1.2), r.randfn(0, 1.2)), 3, 0.07)
				zc += l
		# the coping: rounded stones as long as an arm, rubbed hollow where people lean, one gone altogether
		var z := 0.1
		var gone := r.randi_range(3, 8)
		var nth := 0
		while z < length - 0.5:
			var l := minf(r.randf_range(0.6, 1.1), length - 0.1 - z)
			if length - 0.1 - z - l < 0.45:
				l = length - 0.1 - z
			nth += 1
			if nth != gone:
				Stones.block(tm, Vector3(sx * (half + 0.15 + r.randfn(0, 0.012)), line.call((z + l * 0.5) / length) + 0.71 + r.randf_range(-0.014, 0.014), z + l * 0.5), Vector3(0.48 + r.randf_range(-0.04, 0.05), 0.2, l - 0.016), "ancient_cut", Vector3(tip.call(z + l * 0.5) + r.randfn(0, 0.8), r.randfn(0, 1.6), r.randfn(0, 2.2)), 5, 0.075, 0.12)
			elif sx > 0.0:      # what grew in its place
				tm.herb("bells", Vector3(sx * (half + 0.15), line.call((z + l * 0.5) / length) + 0.6, z + l * 0.5), 0.8, 1.0)
			z += l
		# a pier at each end
		for e: float in [0.0, 1.0]:
			var foot := Vector3(sx * (half + 0.17), line.call(e), length * e)
			tm.hewn(foot + Vector3(0, -0.42, 0), Vector3(0.78, 0.6, 0.78), "stone_big", Vector3(0, 2.0 * sx, 0), true)      # its footing, in the bank
			Stones.block(tm, foot + Vector3(0, 0.14, 0), Vector3(0.7, 0.6, 0.7), "ancient_cut", Vector3(0, r.randf_range(-3, 3), 0), 6, 0.06)
			Stones.block(tm, foot + Vector3(0, 0.62, 0), Vector3(0.62, 0.4, 0.62), "ancient_cut", Vector3(0, r.randf_range(-4, 4), 0), 5, 0.06)
			Stones.block(tm, foot + Vector3(0, 0.92, 0), Vector3(0.8, 0.2, 0.8), "stone_dark_cut", Vector3(0, r.randf_range(-4, 4), 0), 5, 0.06)
			if (sx > 0.0) == (e > 0.5):      # corner to corner: a stone lantern house, a light kept in it for whoever comes late
				for c in 4:
					Stones.block(tm, foot + Vector3(0.2 if c % 2 else -0.2, 1.22, 0.2 if c / 2 else -0.2), Vector3(0.13, 0.44, 0.13), "ancient_cut", Vector3(0, r.randfn(0, 3), 0), 3, 0.05)
				tm.cyl(foot + Vector3(0, 1.02, 0), 0.07, 0.13, "wax", 9, 0.06)
				tm.flame(foot + Vector3(0, 1.15, 0), 0.11, 0.2)
				Stones.block(tm, foot + Vector3(0, 1.5, 0), Vector3(0.74, 0.16, 0.74), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 5, 0.05, 0.25)
				Stones.block(tm, foot + Vector3(0, 1.65, 0), Vector3(0.48, 0.18, 0.48), "ancient_cut", Vector3(0, r.randfn(0, 4), 0), 4, 0.06, 0.5)
				J.turned(tm, foot + Vector3(0, 1.72, 0), [Vector2(0.1, 0), Vector2(0.075, 0.05), Vector2(0.12, 0.12), Vector2(0.1, 0.2), Vector2(0, 0.27)], 10, "ancient_smooth")
			else:      # and an acorn, worn blunt
				J.turned(tm, foot + Vector3(0, 1.0, 0), [Vector2(0.2, 0), Vector2(0.16, 0.05), Vector2(0.27, 0.12), Vector2(0.29, 0.19), Vector2(0.25, 0.21), Vector2(0.24, 0.32), Vector2(0.14, 0.46), Vector2(0.03, 0.52), Vector2(0, 0.52)], 14, "ancient_smooth")
			tm.herb("ivy", foot + Vector3(sx * 0.37, 0.3, 0.05), 0.95, PI / 2 * sx)
		# the ring of wedge stones round the arch
		var count := 23
		for k in count:
			var ang := PI * (k + 0.5) / count
			var q := -cos(ang)
			var t := lerpf(s0, s1, (q + 1.0) * 0.5)
			var top: float = line.call(0.5) - 0.62
			var at := Vector3(sx * (out + 0.02), lerpf(-1.75, top, sin(ang)), t * length)
			var tang := Vector3(0, cos(ang) * (top + 1.75), sin(ang) * (s1 - s0) * 0.5 * length)
			var l := tang.length() * PI / count
			var key := k == count / 2
			var up := Vector3(0, tang.z, -tang.y).normalized()
			tm.push(Transform3D(Basis(tang.normalized() * -1.0, up, (tang.normalized() * -1.0).cross(up)), at + up * 0.14))
			tm.hewn(Vector3(0, 0.05 if key else 0.0, 0), Vector3(l * 1.0, 0.46 if key else r.randf_range(0.3, 0.38), 0.2 if key else 0.14), "stone_big", Vector3.ZERO, false)
			tm.pop()
		# over the keystone the head of whatever lives in the water here, its nose worn off by floods
		Art._beast_head(tm, Transform3D(Basis(Vector3.UP, sx * PI / 2) * Basis(Vector3.RIGHT, 0.12), Vector3(sx * (out + 0.02), line.call(0.5) - 0.62, length * 0.5)), 0.62, "ancient_smooth", 1)
		for t: float in [0.24, 0.36, 0.66, 0.79]:
			tm.herb("trail", Vector3(sx * (out + 0.06), line.call(t) + 0.5, t * length), 1.7, PI / 2 * sx, Color(0.93, 0.92, 0.86))
			tm.herb("ivy", Vector3(sx * (out + 0.02), line.call(t) - 0.1, (t + 0.03) * length), 1.3, PI / 2 * sx)
	# the vault underneath
	J.sheet(tm, 1, 20, "stone_dark", Vector3.DOWN, Vector2(width, length * 0.8), func(u: float, v: float) -> Vector3:
		var q := -cos(v * PI)
		return Vector3((u - 0.5) * (width + 0.6), under.call(lerpf(s0 + 0.0001, s1 - 0.0001, (q + 1.0) * 0.5)), lerpf(s0, s1, (q + 1.0) * 0.5) * length))


static func _wood_bridge(tm: TownMesh, length: float, width: float, line: Callable) -> void:
	var seed_value := J.seed_at(tm, Vector3.ZERO)
	var r := J.dice(seed_value)
	var half := width * 0.5
	# three bearers, whole trunks bent to the arch
	for x: float in [-half + 0.28, 0.0, half - 0.28]:
		var pts := []
		var rad := []
		for k in 13:
			var t := k / 12.0
			pts.append(Vector3(x, line.call(t) - 0.24, length * t))
			rad.append(0.15)
		tm.tube(pts, rad, "timber", 9)
	# the deck, plank by plank, no two alike
	var z := 0.0
	var i := 0
	while z < length:
		var w := r.randf_range(0.19, 0.3)
		var t := clampf((z + w * 0.5) / length, 0.0, 1.0)
		var tip := atan2(line.call(minf(t + 0.02, 1.0)) - line.call(maxf(t - 0.02, 0.0)), (minf(t + 0.02, 1.0) - maxf(t - 0.02, 0.0)) * length)
		var v := i % 7
		J.stamp(tm, "deck/%d" % v, Transform3D(Basis(Vector3.RIGHT, -tip) * Basis(Vector3.UP, r.randf_range(-0.02, 0.02)) * Basis.from_scale(Vector3(width + r.randf_range(0.02, 0.24), 1, w - 0.018)), Vector3(r.randf_range(-0.05, 0.05), line.call(t) - 0.035 + r.randf_range(-0.008, 0.008), z + w * 0.5)), seed_value + i * 5, func(tt: TownMesh) -> void:
			J.beam(tt, Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), 1.0, 0.075, "wood" if v % 3 else "timber", v, {"parts": 4, "arris": 0.007, "rough": 0.004}))
		z += w
		i += 1
	for q in 9:      # moss where the feet don't go
		var t := r.randf_range(0.06, 0.94)
		var side := -1.0 if q % 2 else 1.0
		tm.herb("trail", Vector3(side * (half + 0.06), line.call(t) + 0.0, t * length), r.randf_range(0.7, 1.2), PI / 2 * side, Color(0.93, 0.92, 0.86))
	const Kit := preload("res://scripts/outpost/town/places/kit.gd")
	for sx: float in [-1.0, 1.0]:
		var x := sx * (half + 0.05)
		# the posts are young trees, no two of them straight, each let down past the deck and pinned
		var posts := maxi(4, roundi(length / 1.75))
		var heads := []
		for k in posts + 1:
			var t := float(k) / posts
			var foot := Vector3(x, line.call(t), length * t)
			var end := k == 0 or k == posts
			if end:
				continue
			var top := foot + Vector3(sx * r.randf_range(0.0, 0.1), 1.02 + r.randf_range(-0.03, 0.03), r.randf_range(-0.07, 0.07))
			Kit.limb(tm, [foot + Vector3(-sx * 0.02, -0.5, 0), foot + Vector3(sx * r.randf_range(0.0, 0.05), 0.4, r.randf_range(-0.05, 0.05)), top], 0.075, 0.055, "timber_old", seed_value + k, 9, 0.1, 0.5)
			heads.append(top)
			for y: float in [-0.04, 0.0, 0.04]:
				J.turned(tm, top + Vector3(0, y - 0.03, 0), [Vector2(0.06, 0), Vector2(0.088, 0.016), Vector2(0.06, 0.036)], 8, "rope")
			J.turned(tm, foot + Vector3(sx * 0.0, 0.05, 0), [Vector2(0.075, 0), Vector2(0.1, 0.018), Vector2(0.075, 0.04)], 8, "rope")
		# the handrail: two long boughs that overlap in the middle, polished by hands
		for half_way in 2:
			var pts := []
			for k in 7:
				var t := lerpf(0.0, 0.56, k / 6.0) if half_way == 0 else lerpf(0.46, 1.0, k / 6.0)
				pts.append(Vector3(x + sx * (0.05 + r.randf_range(-0.035, 0.035)), line.call(t) + 1.04 + 0.05 * half_way + r.randf_range(-0.035, 0.035), length * t))
			Kit.limb(tm, pts if half_way == 0 else [pts[6], pts[5], pts[4], pts[3], pts[2], pts[1], pts[0]], 0.07, 0.042, "pole_grey", seed_value + 40 + half_way, 9, 0.08, 0.6)
		# under it crooked branches, in whatever way they happened to fit
		for k in posts:
			var t0 := (k + 0.08) / posts
			var t1 := (k + 0.92) / posts
			var a := Vector3(x, line.call(t0) + 0.12, length * t0)
			var b := Vector3(x + sx * 0.03, line.call(t1) + 0.93, length * t1)
			if k % 2:
				a.y = line.call(t0) + 0.93
				b.y = line.call(t1) + 0.14
			var c := a.lerp(b, 0.5) + Vector3(sx * 0.03, r.randf_range(-0.14, 0.14), r.randf_range(-0.1, 0.1))
			Kit.limb(tm, [a, a.lerp(c, 0.5) + Vector3(0, r.randf_range(-0.05, 0.05), 0), c, b], 0.042, 0.026, "pole_grey", seed_value + 60 + k, 7, 0.12, 0.7)
			var tip := c + Vector3(0, 0.34 * (1.0 if k % 3 else -1.0), r.randf_range(-0.3, 0.3))
			Kit.limb(tm, [c, c.lerp(tip, 0.5) + Vector3(0, 0, 0.04), tip], 0.026, 0.016, "pole_grey", seed_value + 80 + k, 6, 0.1, 0.5)
	# at each end two trunks that lean together over the way, a beast's head on each, a lantern where they cross
	for e: float in [0.0, 1.0]:
		var ze := length * e
		var y: float = line.call(e)
		for sx: float in [-1.0, 1.0]:
			var foot := Vector3(sx * (half + 0.14), y, ze)
			Kit.limb(tm, [foot + Vector3(sx * 0.05, -0.7, 0), foot + Vector3(sx * 0.1, 0.9, 0), foot + Vector3(-sx * 0.12, 2.15, 0), foot + Vector3(-sx * (half * 0.62), 3.1, sx * 0.09), Vector3(-sx * 0.42, y + 3.42, ze + sx * 0.09)], 0.15, 0.075, "timber_old", seed_value + 100 + int(sx) + int(e) * 4, 11, 0.12, 0.6, 0.35)
			Art._beast_head(tm, Transform3D(Basis(Vector3.UP, sx * -PI / 2) * Basis(Vector3.RIGHT, 0.25), Vector3(-sx * 0.42, y + 3.36, ze + sx * 0.09)), 0.42, "timber_old", int(e))
			for q in 5:
				var a := TAU * q / 5.0 + sx
				Stones.block(tm, foot + Vector3(sx * 0.05 + cos(a) * 0.3, 0.02, sin(a) * 0.3), Vector3(0.36, 0.3, 0.28), "ancient_cut", Vector3(r.randfn(0, 9), 90 - rad_to_deg(a), 0), 3, 0.13)
			tm.herb("ivy", foot + Vector3(sx * 0.02, 0.5, 0.15 if e > 0.5 else -0.15), 0.8, 0.0 if e > 0.5 else PI)
		for q in 4:
			J.turned(tm, Vector3(0, y + 3.36 + q * 0.03, ze), [Vector2(0.1, 0), Vector2(0.13, 0.016), Vector2(0.1, 0.034)], 9, "rope")
		tm.tube([Vector3(0, y + 3.4, ze), Vector3(0, y + 2.96, ze)], [0.012, 0.012], "rope", 5)
		TownFurniture.lantern(tm, Vector3(0, y + 2.98, ze), "lantern", 1.0)
	# and it stands in the water on two pairs of piles, braced, green where the stream reaches
	for t: float in [0.36, 0.64]:
		for sx: float in [-1.0, 1.0]:
			Kit.limb(tm, [Vector3(sx * (half + 0.16), -2.0, length * t), Vector3(sx * (half - 0.05), -0.6, length * t), Vector3(sx * (half - 0.28), line.call(t) - 0.1, length * t)], 0.15, 0.11, "timber_old", seed_value + 120 + int(sx), 9, 0.1, 0.5)
		J.beam(tm, Vector3(-half + 0.1, -0.5, length * t), Vector3(half - 0.2, line.call(t) - 0.35, length * t), 0.12, 0.07, "timber_old", seed_value + 130, {"arris": 0.02, "rough": 0.008})


# ---------------------------------------------------------------- the notice board

## Two posts, boards nailed between them, and years of paper. Stands in the
## frame of tm, facing +Z. The roof is the builder's.
static func notice_board(tm: TownMesh) -> void:
	var r := J.dice(77)
	for sx: float in [-1.6, 1.6]:
		J.beam(tm, Vector3(sx, -0.3, 0), Vector3(sx * 0.995, 2.85, 0), 0.23, 0.22, "timber", int(sx * 3.0) + 9, {"arris": 0.017, "rough": 0.008, "taper": 0.9, "up": Vector3.BACK})
		for k in 4:
			var a := TAU * k / 4.0 + 0.5
			tm.hewn(Vector3(sx + cos(a) * 0.21, 0.02, sin(a) * 0.21), Vector3(0.24, 0.26, 0.22), "stone_dark", Vector3(0, rad_to_deg(-a), r.randf_range(-6, 6)), false, 0.2)
		var pts := PackedVector3Array()
		for k in 6:
			var q := k / 5.0
			pts.append(Vector3(sx * (1.0 - 0.27 * sin(q * PI * 0.5)), 2.25 + 0.42 * q, 0.02))
		J.sweep(tm, pts, 0.09, 0.09, "timber", 31, {"arris": 0.019})
	for sx: float in [-1.0, 1.0]:
		var s := BoxShape3D.new()
		s.size = Vector3(0.24, 2.8, 0.24)
		tm.add_shape(s, Transform3D(Basis(), Vector3(sx * 1.6, 1.4, 0)), "timber")
	var y := 1.02
	var i := 0
	while y < 2.52:
		var h := r.randf_range(0.19, 0.29)
		J.plank(tm, Vector3(r.randf_range(-0.03, 0.03), y + h * 0.5, 0.0), Vector3(3.12 + r.randf_range(-0.08, 0.08), h - 0.012, 0.06 + r.randf_range(0.0, 0.014)), "wood", 50 + i, {"up": Vector3.UP, "arris": 0.008, "rough": 0.003})
		for x: float in [-1.42, 1.42]:
			tm.blob(Vector3(x, y + h * 0.5, 0.043), Vector3(0.017, 0.017, 0.008), "iron", 7, 3)
		y += h
		i += 1
	# a narrow ledge, a stub of candle, a pot of nails
	J.plank(tm, Vector3(0, 1.0, 0.1), Vector3(3.0, 0.05, 0.17), "wood_dark", 66, {"arris": 0.013})
	W.candle(tm, Vector3(1.24, 1.025, 0.11), 0.09, false)
	W.jar(tm, Vector3(-1.28, 1.025, 0.11), "clay", 0.5, false)
	# [x, y, width, height, turn, what]
	var z := 0.047
	for b: Array in [[-1.2, 2.02, 0.36, 0.48, -4.0, "face"], [-0.76, 1.94, 0.4, 0.3, 3.0, "text"], [-0.72, 1.5, 0.3, 0.42, -7.0, "seal"], [-1.22, 1.47, 0.34, 0.36, 5.0, "swords"],
			[-0.3, 2.06, 0.34, 0.44, 2.0, "map"], [-0.28, 1.53, 0.42, 0.3, -3.0, "text"], [0.16, 1.88, 0.42, 0.56, -2.0, "beast"], [0.2, 1.37, 0.28, 0.2, 8.0, "text"],
			[0.62, 2.12, 0.32, 0.26, -6.0, "text"], [0.64, 1.63, 0.38, 0.5, 4.0, "swords"], [1.1, 2.0, 0.38, 0.5, -3.0, "face"], [1.08, 1.44, 0.34, 0.3, 6.0, "seal"], [0.86, 1.34, 0.24, 0.2, -12.0, "text"]]:
		z += 0.0016
		bill(tm, Vector3(b[0], b[1], z), Vector2(b[2], b[3]), b[4], b[5], int(b[0] * 100.0) + 300)
	# the challenge nobody has taken down: a dagger through it
	W.sword(tm, Vector3(0.66, 1.83, 0.3), 0.0, Vector3(-68, 8, 0), 0.34)


## One sheet nailed up by its head: it curls away at the foot, a corner may be
## gone, and somebody wrote or drew on it.
static func bill(tm: TownMesh, at: Vector3, size: Vector2, turn: float, what: String, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var curl := r.randf_range(0.012, 0.05)
	var torn := r.randi_range(0, 3)
	var side := 1.0 if r.randf() < 0.5 else -1.0
	var bend := func(p: Vector2) -> Vector3:      # p from -0.5 to 0.5, y up
		var d := 0.5 - p.y
		return Vector3(p.x * size.x, p.y * size.y, curl * d * d * d * (1.0 + side * p.x) + 0.006 * sin(p.x * 7.0 + seed_value) * d)
	tm.push_at(at, 0.0, Vector3(0, 0, turn))
	J.sheet(tm, 6, 6, "parchment", Vector3.BACK, size, func(u: float, v: float) -> Vector3:
		var p := Vector2(u - 0.5, 0.5 - v)
		p.y += 0.012 * sin(u * 19.0 + seed_value) * v
		if torn == 0 and p.x * side > 0.16 and p.y < -0.25:
			p.y = maxf(p.y, -0.5 + (p.x * side - 0.16) * 0.7)
		return bend.call(p), true)
	var pen := func(pts: Array, w: float) -> void:
		for k in pts.size() - 1:
			var a: Vector2 = pts[k]
			var b: Vector2 = pts[k + 1]
			var d := (b - a) * size
			var o := Vector2(-d.y, d.x).normalized() * w / size
			var q := [a + o, b + o, b - o, a - o].map(func(e: Vector2) -> Vector3: return (bend.call(e) as Vector3) + Vector3(0, 0, 0.0022))
			tm.quad(q[3], q[2], q[1], q[0], "ink", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	var lines := func(top: float, foot: float, gap: float) -> void:
		var y := top
		while y > foot:
			var x := -0.38
			while x < 0.3:
				var l := r.randf_range(0.06, 0.2)
				pen.call([Vector2(x, y), Vector2(x + l, y + r.randf_range(-0.008, 0.008))], 0.0032)
				x += l + 0.045
			y -= gap / size.y
	var round_ := func(c: Vector2, rx: float, ry: float, n: int) -> Array:
		var out := []
		for k in n + 1:
			var a := TAU * k / n
			out.append(c + Vector2(cos(a) * rx, sin(a) * ry))
		return out
	match what:
		"text":
			pen.call([Vector2(-0.25, 0.34), Vector2(0.25, 0.345)], 0.008)
			lines.call(0.18, -0.36, 0.034)
		"seal":
			lines.call(0.34, -0.1, 0.032)
			var s: Vector3 = bend.call(Vector2(0.14, -0.28))
			J.turned_flat(tm, s + Vector3(0, 0, 0.002), 0.034, 0.012, "wax")
			tm.quad(s + Vector3(-0.012, -0.1, 0.002), s + Vector3(0.012, -0.095, 0.002), s + Vector3(0.012, 0, 0.002), s + Vector3(-0.012, 0, 0.002), "cloth_crimson", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		"swords":
			for sx: float in [-1.0, 1.0]:
				pen.call([Vector2(-0.24 * sx, -0.1), Vector2(0.24 * sx, 0.34)], 0.006)
				pen.call([Vector2(-0.22 * sx, 0.04), Vector2(-0.08 * sx, -0.04)], 0.005)
			lines.call(-0.2, -0.4, 0.034)
		"face":      # wanted
			pen.call([Vector2(-0.36, 0.41), Vector2(0.36, 0.415)], 0.012)
			pen.call(round_.call(Vector2(0, 0.12), 0.19, 0.17, 14), 0.005)
			pen.call([Vector2(-0.24, 0.18), Vector2(-0.1, 0.33), Vector2(0.12, 0.33), Vector2(0.25, 0.16)], 0.012)
			for sx: float in [-1.0, 1.0]:
				pen.call([Vector2(sx * 0.12, 0.15), Vector2(sx * 0.04, 0.135)], 0.005)
			pen.call([Vector2(-0.07, 0.03), Vector2(0.07, 0.035)], 0.004)
			pen.call([Vector2(-0.33, -0.2), Vector2(-0.2, -0.07), Vector2(0.2, -0.07), Vector2(0.33, -0.2)], 0.006)
			lines.call(-0.29, -0.42, 0.034)
		"beast":
			pen.call([Vector2(-0.34, 0.41), Vector2(0.34, 0.41)], 0.012)
			pen.call([Vector2(-0.36, 0.0), Vector2(-0.3, 0.2), Vector2(-0.14, 0.27), Vector2(0.02, 0.2), Vector2(0.16, 0.24), Vector2(0.32, 0.12), Vector2(0.38, 0.03), Vector2(0.2, 0.02), Vector2(0.14, -0.12)], 0.007)
			pen.call([Vector2(-0.36, 0.0), Vector2(-0.42, 0.12)], 0.005)
			pen.call([Vector2(-0.22, 0.02), Vector2(-0.25, -0.13)], 0.007)
			pen.call([Vector2(-0.22, 0.02), Vector2(0.0, 0.03), Vector2(0.06, -0.12)], 0.006)
			pen.call([Vector2(0.16, 0.24), Vector2(0.12, 0.36)], 0.005)
			pen.call([Vector2(0.21, 0.21), Vector2(0.22, 0.35)], 0.005)
			lines.call(-0.22, -0.42, 0.034)
		"map":
			pen.call([Vector2(-0.4, 0.2), Vector2(-0.22, 0.32), Vector2(-0.05, 0.22), Vector2(0.12, 0.35), Vector2(0.4, 0.25)], 0.004)
			pen.call([Vector2(-0.3, -0.35), Vector2(-0.12, -0.18), Vector2(-0.16, 0.0), Vector2(0.05, 0.08), Vector2(0.2, 0.0)], 0.003)
			for sx: float in [-1.0, 1.0]:
				pen.call([Vector2(0.2 - 0.07 * sx, -0.05), Vector2(0.2 + 0.07 * sx, 0.05)], 0.007)
	for x: float in ([0.0] if size.x < 0.33 else [-0.42, 0.42]):
		tm.blob((bend.call(Vector2(x, 0.45)) as Vector3) + Vector3(0, 0, 0.003), Vector3(0.011, 0.011, 0.007), "iron", 6, 3)
	tm.pop()


# ---------------------------------------------------------------- the training yard

## A straw man on a post: sacking stuffed and bound, arms of a broom handle.
## kind: 0 bare, 1 with a shield, 2 in an old helmet, 3 worn half through.
static func straw_man(tm: TownMesh, p: Vector3, yaw: float, kind: int) -> void:
	tm.push_at(p, yaw, Vector3(0, 0, [-2.0, 3.0, -1.0, 6.0][kind % 4]))
	var r := J.dice(700 + kind)
	J.beam(tm, Vector3(0, -0.4, 0), Vector3(0, 1.95, 0), 0.12, 0.12, "timber", kind, {"arris": 0.023, "rough": 0.008, "up": Vector3.BACK})
	for k in 4:       # wedges hold it upright
		var a := TAU * k / 4.0 + 0.4
		J.beam(tm, Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4), Vector3(cos(a) * 0.05, 0.34, sin(a) * 0.05), 0.07, 0.06, "timber", k + 4, {"arris": 0.019})
	J.beam(tm, Vector3(-0.72, 1.5, 0), Vector3(0.72, 1.53, 0), 0.07, 0.07, "wood_dark", kind + 3, {"arris": 0.023, "rough": 0.006})
	J.cushion(tm, Vector3(0, 1.16, 0), Vector3(0.56, 0.86, 0.42), "sackcloth", 11 + kind, 0.42, 20, 12)
	J.cushion(tm, Vector3(0.01, 1.83, 0.01), Vector3(0.32, 0.38, 0.33), "sackcloth", 31 + kind, 0.75, 16, 10)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.2, 1.5, 0), Vector3(sx * 0.42, 1.52, 0), Vector3(sx * 0.62, 1.51, 0)], [0.1, 0.08, 0.068], "sackcloth", 10)
		_wisp(tm, Vector3(sx * 0.62, 1.51, 0), Vector3(sx, -0.12, 0), 13, 0.19, r)
		_binding(tm, Vector3(sx * 0.6, 1.51, 0), Vector3.RIGHT, 0.074)
	_binding(tm, Vector3(0, 1.64, 0), Vector3.UP, 0.09)
	_binding(tm, Vector3(0, 0.98, 0), Vector3.UP, 0.292, 0.77)
	_wisp(tm, Vector3(0, 0.78, 0), Vector3.DOWN, 26, 0.24, r, 0.15)
	_wisp(tm, Vector3(0, 1.64, 0), Vector3(0, 0.1, 1), 7, 0.12, r)
	# stitched eyes, a painted heart to aim at
	for sx: float in [-1.0, 1.0]:
		for turn: float in [-45.0, 45.0]:
			tm.box(Vector3(sx * 0.06, 1.86, 0.17), Vector3(0.05, 0.009, 0.012), "ink", Vector3(0, sx * 18.0, turn), false)
	J.sheet(tm, 12, 3, "paint_red", Vector3.BACK, Vector2(0.2, 0.2), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var q := Vector2(cos(a), sin(a)) * v * 0.085
		return Vector3(-0.07 + q.x, 1.29 + q.y, 0.222 - 0.5 * (q.x - 0.07) * (q.x - 0.07) - 0.3 * q.y * q.y))
	# an old tunic on him, belted, its hem in rags
	var ph := float(kind) * 1.7
	J.cloth(tm, 20, 6, ["cloth_rust", "cloth_moss", "cloth_brown", "cloth_slate"][kind % 4], [0, 5, 1, 0][kind % 4], Vector2(1.7, 0.62), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var wide := 0.30 + 0.09 * v + 0.022 * sin(a * 7.0 + ph) * v
		return Vector3(sin(a) * wide, 1.02 - (0.44 + 0.1 * sin(a * 3.0 + ph)) * v, cos(a) * wide * 0.8), "b")
	if kind % 4 == 1:
		W.round_shield(tm, Vector3(-0.56, 1.42, 0.12), 0.0, "cloth_blue", 0.34)
	if kind % 4 == 2:
		W.helmet(tm, Vector3(0.01, 1.86, 0.01), 0.0, "iron")
	if kind % 4 == 3:       # the stuffing is coming out of it
		_wisp(tm, Vector3(0.16, 1.12, 0.18), Vector3(0.3, -0.5, 1.0), 26, 0.2, r, 0.05)
	else:
		_wisp(tm, Vector3(0.2, 0.96, 0.15), Vector3(0.5, -0.4, 1.0), 9, 0.12, r, 0.02)
	var s := CylinderShape3D.new()
	s.radius = 0.28
	s.height = 1.9
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.95, 0)), "straw")
	tm.pop()


## Straws sticking out of something, fanning round `way`.
static func _wisp(tm: TownMesh, at: Vector3, way: Vector3, n: int, long: float, r: RandomNumberGenerator, wide := 0.04) -> void:
	way = way.normalized()
	var x := way.cross(Vector3.UP if absf(way.y) < 0.8 else Vector3.RIGHT).normalized()
	var y := x.cross(way)
	for k in n:
		var a := r.randf() * TAU
		var o := (x * cos(a) + y * sin(a)) * sqrt(r.randf())
		var l := long * r.randf_range(0.6, 1.15)
		var p := at + o * wide
		tm.tube([p, p + way * l * 0.5 + o * l * 0.12, p + way * l + o * l * 0.45 + Vector3(0, -0.1 * l, 0)], [0.009, 0.007, 0.002], "straw", 3)


## Three turns of cord. flat: how deep it is compared with its width.
static func _binding(tm: TownMesh, c: Vector3, axis: Vector3, radius: float, flat := 1.0) -> void:
	var x := Vector3.BACK if absf(axis.y) < 0.5 else Vector3.RIGHT
	var y := axis.cross(x)
	var pts := []
	var rad := []
	for k in 43:
		var a := TAU * k / 14.0
		pts.append(c + (x * cos(a) + y * sin(a) * flat) * radius + axis * (k / 42.0 - 0.5) * 0.05)
		rad.append(0.0095)
	tm.tube(pts, rad, "rope", 5)


## An archer's butt: a coil of straw rope sewn flat, a painted cloth on it, on a
## three-legged stand. Faces +Z.
static func archery_butt(tm: TownMesh, p: Vector3, yaw: float, seed_value: int) -> void:
	tm.push_at(p, yaw)
	var r := J.dice(800 + seed_value)
	for sx: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(sx * 0.66, -0.15, 0.2), Vector3(sx * 0.12, 2.12, -0.16), 0.09, 0.08, "timber", seed_value + int(sx) + 3, {"arris": 0.022, "rough": 0.006})
	J.beam(tm, Vector3(0, -0.15, -0.95), Vector3(0, 2.08, -0.2), 0.085, 0.08, "timber", seed_value + 6, {"arris": 0.022, "rough": 0.006})
	J.beam(tm, Vector3(-0.72, 0.56, 0.12), Vector3(0.72, 0.59, 0.12), 0.09, 0.08, "timber", seed_value + 7, {"arris": 0.019})
	_binding(tm, Vector3(0, 2.0, -0.15), Vector3.UP, 0.13)
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-9.0)) * Basis(Vector3.BACK, r.randf_range(0, 3)), Vector3(0, 1.32, 0.14)))
	var front := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO)
	tm.push(front)
	# the coil: every turn of it a round ridge
	var prof := [Vector2(0.0, -0.09), Vector2(0.6, -0.09)]
	for k in 9:
		var ring := 0.7 - k * 0.078
		for j in 4:
			var a := lerpf(-0.6, PI * 0.86, j / 3.0) if k == 0 else lerpf(0.5, PI * 0.86, j / 3.0)
			prof.append(Vector2(maxf(ring - 0.04 + cos(a) * 0.044, 0.0), 0.075 + sin(a) * 0.036 - (0.1 if k == 0 and j == 0 else 0.0)))
	prof.append(Vector2(0, 0.1))
	tm.lathe(Vector3.ZERO, prof, 30, "straw")
	tm.pop()
	# the cloth: rings painted by eye, edges not quite round
	for ring: Array in [[0.56, "cloth_oat", 0.112], [0.43, "paint_blue", 0.1145], [0.33, "cloth_oat", 0.117], [0.2, "paint_red", 0.1195], [0.075, "paint_ochre", 0.122]]:
		var rad: float = ring[0]
		var wob := r.randf() * TAU
		J.sheet(tm, 28, 1, ring[1], Vector3.BACK, Vector2(rad * 4.0, rad), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var q := rad * v * (1.0 + 0.018 * sin(a * 3.0 + wob) + 0.012 * sin(a * 7.0 + wob))
			return Vector3(cos(a) * q, sin(a) * q, ring[2]))
	for k in 5 + seed_value % 3:
		var a := r.randf() * TAU
		var d := r.randf_range(0.03, 0.5)
		var hit := Vector3(cos(a) * d, sin(a) * d, 0.1)
		var way := Vector3(r.randf_range(-0.12, 0.12), r.randf_range(0.02, 0.2), 1.0).normalized()
		W.arrow(tm, hit + way * 0.62, -way, 0.75, ["feather", "feather_red", "feather_dark"][k % 3])
	tm.pop()
	_wisp(tm, Vector3(0, 0.62, 0.16), Vector3(0, -1, 0.2), 10, 0.13, r, 0.2)
	var s := BoxShape3D.new()
	s.size = Vector3(1.4, 1.9, 0.4)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.95, 0.0)), "straw")
	tm.pop()


# ---------------------------------------------------------------- flags over the street

## Pennants sewn to a cord: each cut a little differently, each hanging its own way.
static func bunting(tm: TownMesh, a: Vector3, b: Vector3, off: int, sag: float) -> void:
	Art.string_over(tm, a, b, off, sag)


