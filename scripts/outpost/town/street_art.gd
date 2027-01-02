extends RefCounted
## What a street is dressed with, each kind in several hands: strings over the
## road, shutters, the ends of a ridge, chains that lead the rain down, stone
## cressets, standing stones, hanging signs. TownProps, TownDetails,
## TownBuilding and TownCharacter say where; here is how they are made.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")

## Plant dyes that have hung outdoors: never two loud ones side by side.
const DYES := ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_moss", "cloth_wine", "cloth_brown"]


static func _same(n: int, r: float) -> Array:
	var a := []
	a.resize(n)
	a.fill(r)
	return a


# ---------------------------------------------------------------- over the street

## A string across the road. Three hands made them: rags torn from old clothes,
## woven pennants with a fringe, and charms of straw, leaves and wood.
static func string_over(tm: TownMesh, a: Vector3, b: Vector3, off: int, sag: float) -> void:
	var r := J.dice(off)
	var kind := off % 3
	var n := maxi(6, int(a.distance_to(b) / 0.34))
	var pts := []
	for k in n + 1:
		var t := float(k) / n
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
	tm.tube(pts, _same(n + 1, 0.013), "rope", 4)
	var across := (b - a).cross(Vector3.UP).normalized()
	var s := 1.0 + r.randf()
	while s < n - 1.0:
		var i := int(s)
		var p := (pts[i] as Vector3).lerp(pts[i + 1], s - i)
		match kind:
			0: s += _rag(tm, p, (pts[i + 1] as Vector3) - pts[i], across, r)
			1: s += _pennant(tm, p, (pts[i + 1] as Vector3) - pts[i], across, r)
			_: s += _charm(tm, p, across, r)


static func _rag(tm: TownMesh, p: Vector3, along: Vector3, across: Vector3, r: RandomNumberGenerator) -> float:
	along = along.normalized()
	for k in r.randi_range(1, 3):      # knotted on two or three together, then a gap
		var q := p + along * k * 0.13
		var w := r.randf_range(0.07, 0.13)
		var long := r.randf_range(0.3, 0.72)
		var swing := r.randf_range(-0.14, 0.16)
		var ph := r.randf() * TAU
		J.cloth(tm, 1, 4, DYES[r.randi() % DYES.size()], [0, 0, 4, 1][r.randi() % 4], Vector2(w, long), func(u: float, v: float) -> Vector3:
			return q + along * ((u - 0.5) * w * lerpf(0.45, 1.0, minf(v * 3.0, 1.0)) + 0.03 * sin(v * 5.0 + ph) * v) + Vector3(0, -v * long + 0.02, 0) + across * (swing * v * v + 0.025 * sin(v * 7.0 + ph)), "b")
	return r.randf_range(1.5, 3.4)


static func _pennant(tm: TownMesh, p: Vector3, along: Vector3, across: Vector3, r: RandomNumberGenerator) -> float:
	along = along.normalized()
	var w := r.randf_range(0.34, 0.5)
	var long := r.randf_range(0.48, 0.82)
	var swing := r.randf_range(-0.12, 0.14)
	var ph := r.randf() * TAU
	var tail := r.randf_range(0.45, 0.85)
	J.cloth(tm, 4, 5, DYES[r.randi() % DYES.size()], 5 if r.randf() < 0.6 else 0, Vector2(w, long), func(u: float, v: float) -> Vector3:
		var point := v * long * (1.0 - tail * 0.5 * absf(u - 0.5) * 2.0 * v)
		return p + along * (u * w - 0.03 * sin(PI * u) * v) + Vector3(0, -point, 0) + across * (swing * v * v + 0.045 * v * sin(u * 5.0 + ph)))
	for u: float in [0.25, 0.5, 0.75]:      # a tassel or three
		if r.randf() < 0.5:
			var y := long * (1.0 - tail * absf(u - 0.5))
			var q := p + along * u * w + Vector3(0, -y, 0) + across * (swing + 0.045 * sin(u * 5.0 + ph))
			tm.tube([q + Vector3(0, 0.02, 0), q + Vector3(0, -0.04, 0), q + Vector3(0, -0.13, 0)], [0.008, 0.017, 0.012], "sackcloth", 4)
	return w / 0.34 + r.randf_range(0.5, 1.5)


static func _charm(tm: TownMesh, p: Vector3, across: Vector3, r: RandomNumberGenerator) -> float:
	var long := r.randf_range(0.12, 0.42)
	var q := p - Vector3(0, long, 0)
	tm.tube([p, q], [0.006, 0.006], "rope", 3)
	var side := across.cross(Vector3.UP).normalized()
	tm.push(Transform3D(Basis(side, Vector3.UP, across) * Basis(Vector3.UP, r.randf_range(-0.8, 0.8)), q))
	match r.randi() % 5:
		0:      # a star of straw
			for k in 4:
				var a := PI * k / 4.0
				var d := Vector3(cos(a), sin(a), 0) * 0.17
				tm.tube([-d + Vector3(0, -0.15, 0), Vector3(0, -0.15, 0.008 * k), d + Vector3(0, -0.15, 0)], [0.018, 0.009, 0.018], "straw", 4)
		1:      # a sheaf hung head down
			tm.lathe(Vector3(0, -0.36, 0), [Vector2(0, 0), Vector2(0.075, 0.03), Vector2(0.085, 0.12), Vector2(0.026, 0.25), Vector2(0.05, 0.36), Vector2(0, 0.36)], 7, "straw")
			tm.cyl(Vector3(0, -0.125, 0), 0.03, 0.03, "rope", 6, -1.0, false, false)
		2:      # a hoop of willow with feathers in it
			var ring := []
			for k in 11:
				var a := TAU * k / 10.0
				ring.append(Vector3(sin(a) * 0.13, -0.14 + cos(a) * 0.14, 0))
			tm.tube(ring, _same(11, 0.011), "timber", 4)
			for k in 3:
				var x := (k - 1) * 0.075
				tm.tube([Vector3(x, -0.26, 0), Vector3(x * 1.3, -0.36, 0.01), Vector3(x * 1.5, -0.47, 0)], [0.006, 0.024, 0.003], ["feather", "feather_dark", "feather"][k], 4)
		3:      # a wooden leaf, whittled
			var o := PackedVector2Array()
			for k in 10:
				var a := TAU * k / 10.0
				o.append(Vector2(sin(a) * 0.075 * (1.0 + 0.15 * cos(a * 3.0)), cos(a) * 0.14))
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.14, 0)))
			J.slab(tm, o, -0.008, 0.008, "wood", r.randi() % 40, 0.004)
			tm.pop()
		_:      # bells of fired clay, one above the other
			for k in 2:
				tm.lathe(Vector3(0, -0.15 - k * 0.13, 0), [Vector2(0.055 - k * 0.008, 0), Vector2(0.045 - k * 0.006, 0.05), Vector2(0.02, 0.095), Vector2(0, 0.1)], 8, "clay")
			tm.tube([Vector3.ZERO, Vector3(0, -0.32, 0)], [0.006, 0.006], "rope", 3)
	tm.pop()
	return r.randf_range(1.3, 2.8)


# ---------------------------------------------------------------- lamp posts

## What makes each lamp post one of its own: kind 0 carved rings and an owl on
## top, 1 rope wound round where hands wear it, 2 ivy, 3 a carved bud, 4 iron
## straps and a horned beast, 5 a wayfarer's ribbons.
## `post`: the rings of the post itself, which is bowed: all of it follows the wood.
static func lamp_dress(t: TownMesh, kind: int, post: Array) -> void:
	var r := J.dice(4400 + kind)
	match kind:
		0:
			for y: float in [1.18, 1.3, 2.34]:
				J.collar(t, post, y, [Vector2(-0.004, -0.035), Vector2(0.024, -0.02), Vector2(0.024, 0.02), Vector2(-0.004, 0.035)], "timber")
			_owl(t, Vector3(0, 3.765, 0), 0.36)
		1:
			J.wind(t, post, 1.02, 9, 0.017)
			_bud(t, Vector3(0, 3.765, 0), 0.24)
		2:
			var way := r.randf() * TAU
			var vine := []
			for k in 28:
				var q := k / 27.0
				var a := way + q * TAU * 1.7
				var out := Vector3(cos(a), 0, sin(a))
				vine.append(J.skin(post, 0.05 + q * 2.4, out) + out * 0.013)
			t.tube(vine, _same(28, 0.013), "bark", 4)
			_bud(t, Vector3(0, 3.765, 0), 0.2)
		3:
			for k in 4:      # leaves carved round its waist
				var a := TAU * k / 4.0
				var out := Vector3(sin(a), 0, cos(a))
				t.push(Transform3D(Basis(Vector3.UP, a), J.skin(post, 1.5, out) - out * 0.092))
				t.tube([Vector3(0, -0.16, 0.088), Vector3(0, 0.0, 0.112), Vector3(0, 0.2, 0.094)], [0.012, 0.05, 0.008], "timber", 5)
				t.pop()
			_bud(t, Vector3(0, 3.765, 0), 0.3)
		4:
			for y: float in [0.7, 1.9]:
				J.collar(t, post, y, [Vector2(-0.004, -0.045), Vector2(0.009, -0.037), Vector2(0.009, 0.037), Vector2(-0.004, 0.045)], "iron_rust")
			_beast_head(t, Transform3D(Basis(Vector3.UP, PI / 2), Vector3(0, 3.76, 0)), 0.42, "timber")
		_:
			for k in 5:
				var a := r.randf() * TAU
				var out := Vector3(cos(a), 0, sin(a))
				var side := Vector3(-out.z, 0, out.x)
				var long := r.randf_range(0.35, 0.75)
				var knot := J.skin(post, 1.78, out)
				J.cloth(t, 1, 4, DYES[k], 0, Vector2(0.06, long), func(u: float, v: float) -> Vector3:
					return knot - Vector3(0, v * long, 0) + out * (0.022 + 0.05 * absf(sin(v * 4.0 + k * 0.7)) * v) + side * ((u - 0.5) * 0.06 + 0.04 * v * sin(k * 2.0)), "b")      # (torn sides would leave nothing of so thin a strip)
			J.wind(t, post, 1.755, 2, 0.014)
			_bud(t, Vector3(0, 3.765, 0), 0.2)


static func _bud(t: TownMesh, at: Vector3, s: float) -> void:
	J.turned(t, at, [Vector2(0.3 * s, 0), Vector2(0.24 * s, 0.12 * s), Vector2(0.42 * s, 0.4 * s), Vector2(0.36 * s, 0.75 * s), Vector2(0.1 * s, 1.12 * s), Vector2(0, 1.2 * s)], 8, "timber")


## A small owl, cut from the top of a post.
static func _owl(t: TownMesh, at: Vector3, s: float) -> void:
	t.push_at(at, 90.0)
	J.turned(t, Vector3.ZERO, [Vector2(0.24 * s, 0), Vector2(0.36 * s, 0.2 * s), Vector2(0.35 * s, 0.55 * s), Vector2(0.27 * s, 0.72 * s), Vector2(0.32 * s, 0.9 * s), Vector2(0.24 * s, 1.08 * s), Vector2(0, 1.12 * s)], 10, "timber")
	for sx: float in [-1.0, 1.0]:
		t.tube([Vector3(sx * 0.17, 1.0, 0.1) * s, Vector3(sx * 0.25, 1.2, 0.08) * s], [0.08 * s, 0.015 * s], "timber", 5)
		t.tube([Vector3(sx * 0.33, 0.62, 0.05) * s, Vector3(sx * 0.4, 0.35, 0.0) * s, Vector3(sx * 0.2, 0.02, -0.12) * s], [0.04 * s, 0.1 * s, 0.03 * s], "timber", 6)
		J.turned_flat(t, Vector3(sx * 0.12, 0.9, 0.27) * s, 0.105 * s, 0.05 * s, "wood")
		t.blob(Vector3(sx * 0.12, 0.9, 0.31) * s, Vector3(0.045, 0.045, 0.03) * s, "coal", 6, 4)
	t.tube([Vector3(0, 0.86, 0.29) * s, Vector3(0, 0.76, 0.36) * s], [0.045 * s, 0.01 * s], "wood", 4)
	t.pop()


## A beast's head on a long neck, looking along +Z: what carpenters put where
## two boards meet, to frighten off worse.
static func _beast_head(t: TownMesh, at: Transform3D, s: float, mat := "timber_old", kind := 0) -> void:
	t.push(at)
	t.tube([Vector3(0, -0.25, -0.42) * s, Vector3(0, 0.12, -0.12) * s, Vector3(0, 0.62, 0.02) * s, Vector3(0, 0.98, 0.2) * s, Vector3(0, 1.0, 0.5) * s, Vector3(0, 0.86, 0.8) * s],
		[0.17 * s, 0.18 * s, 0.15 * s, 0.17 * s, 0.13 * s, 0.055 * s], mat, 7)
	t.tube([Vector3(0, 0.84, 0.34) * s, Vector3(0, 0.74, 0.56) * s, Vector3(0, 0.72, 0.72) * s], [0.08 * s, 0.06 * s, 0.03 * s], mat, 5)      # the lower jaw, open
	for sx: float in [-1.0, 1.0]:
		if kind == 0:      # horns swept back
			t.tube([Vector3(sx * 0.08, 1.1, 0.22) * s, Vector3(sx * 0.2, 1.32, 0.02) * s, Vector3(sx * 0.18, 1.36, -0.28) * s], [0.05 * s, 0.04 * s, 0.008 * s], mat, 5)
		else:              # ears laid flat
			t.tube([Vector3(sx * 0.09, 1.08, 0.2) * s, Vector3(sx * 0.13, 1.3, 0.06) * s], [0.055 * s, 0.008 * s], mat, 5)
		t.blob(Vector3(sx * 0.115, 1.04, 0.36) * s, Vector3(0.03, 0.035, 0.045) * s, "coal", 5, 3)
	for k in 5:      # its mane, notched with an axe
		var q := k / 4.0
		var c := Vector3(0, lerpf(1.05, 0.0, q), lerpf(0.02, -0.4, q) + 0.1 * sin(q * PI)) * s
		t.tube([c, c + Vector3(0, 0.1, -0.2) * s], [0.05 * s, 0.01 * s], mat, 4)
	t.pop()


# ---------------------------------------------------------------- fire

## A stone cresset: a bowl hollowed from one block, leaves carved up its sides,
## on a drum that a mason turned long ago.
static func cresset(tm: TownMesh, at: Vector3, seed_value: int, drop := 0.0) -> void:
	J.stamp(tm, "cresset/%d" % (seed_value % 2), Transform3D(Basis(Vector3.UP, seed_value % 7), at), 0, _draw_cresset.bind(seed_value % 2))
	if drop > 0.02:      # sloping ground: the foot goes on down
		tm.hewn(at + Vector3(0, -drop * 0.5, 0), Vector3(0.8, drop + 0.12, 0.8), "ancient", Vector3(0, seed_value % 90, 0), false)
	tm.add_shape(TownMesh.cyl_shape(0.5, 1.3), Transform3D(Basis(), at + Vector3(0, 0.65, 0)))
	tm.flame(at + Vector3(0, 1.2, 0), 1.1, 1.25)


static func _draw_cresset(t: TownMesh, kind: int) -> void:
	var r := J.dice(77 + kind)
	Stones.block(t, Vector3(0, 0.07, 0), Vector3(0.92, 0.26, 0.9), "ancient_cut", Vector3(0, 12, 0), 4, 0.05)
	var stem := [Vector2(0.33, 0.18), Vector2(0.36, 0.24), Vector2(0.33, 0.3), Vector2(0.24, 0.36), Vector2(0.21, 0.55), Vector2(0.23, 0.68), Vector2(0.3, 0.73), Vector2(0.3, 0.78), Vector2(0.24, 0.82)]
	if kind == 1:
		stem = [Vector2(0.34, 0.18), Vector2(0.3, 0.32), Vector2(0.32, 0.5), Vector2(0.27, 0.66), Vector2(0.33, 0.76), Vector2(0.24, 0.82)]
	t.lathe(Vector3.ZERO, stem, 14, "ancient_smooth")
	t.lathe(Vector3.ZERO, [Vector2(0.24, 0.8), Vector2(0.4, 0.86), Vector2(0.53, 0.98), Vector2(0.6, 1.14), Vector2(0.64, 1.2), Vector2(0.65, 1.27), Vector2(0.6, 1.3), Vector2(0.53, 1.28), Vector2(0.47, 1.16), Vector2(0.0, 1.13)], 20, "ancient_smooth")
	for k in 9:      # leaves lying up the bowl, one broken off
		if k == 4 and kind == 0:
			continue
		var a := TAU * k / 9.0
		t.push(Transform3D(Basis(Vector3.UP, a), Vector3.ZERO))
		t.tube([Vector3(0, 0.82, 0.27), Vector3(0, 0.92, 0.46), Vector3(0, 1.07, 0.575), Vector3(0, 1.19, 0.66)], [0.03, 0.085, 0.07, 0.012], "ancient_smooth", 5)
		t.pop()
	t.blob(Vector3(0, 1.15, 0), Vector3(0.44, 0.05, 0.44), "fire", 12, 3)
	for k in 9:
		var a := k * 2.4
		var d := 0.13 * sqrt(float(k)) + 0.03
		t.blob(Vector3(cos(a) * d, 1.18, sin(a) * d), Vector3(r.randf_range(0.07, 0.1), 0.055, r.randf_range(0.07, 0.1)), "coal", 6, 4)
	for k in 3:
		var d := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0))
		t.tube([d * 0.4 + Vector3(0, 1.22, 0), d * 0.05 + Vector3(0, 1.36 + 0.03 * k, 0)], [0.05, 0.035], "coal", 6)


# ---------------------------------------------------------------- house fronts

## One shutter: three boards on two ledges, held by strap hinges, something cut
## through the middle for the light. Frame: hinge on x 0, reaching to x = way * w.
static func shutter(tm: TownMesh, w: float, h: float, way: float, mat: String, hole: int, n: int) -> void:
	var r := J.dice(n % 60 + 50)
	var x := 0.0
	for k in 3:
		var bw: float = w * [0.36, 0.3, 0.34][(k + n) % 3]
		var drop := r.randf_range(-0.012, 0.012)
		var tall := h * r.randf_range(0.985, 1.015)
		tm.box(Vector3(way * (x + bw * 0.5), drop, 0.004 * (k % 2)), Vector3(bw - 0.012, tall, 0.036), mat, Vector3(0, 0, r.randf_range(-0.5, 0.5)), false)
		x += bw
	for y: float in [-0.33, 0.33]:
		tm.box(Vector3(way * w * 0.5, y * h, 0.03), Vector3(w * 0.94, 0.085, 0.024), mat, Vector3(0, 0, r.randf_range(-1.2, 1.2)), false)
		tm.box(Vector3(way * w * 0.36, y * h, 0.046), Vector3(w * 0.72, 0.026, 0.01), "iron_rust", Vector3.ZERO, false, 32)
	var c := Vector3(way * w * 0.52, 0.02, 0.026)
	match hole:
		0:      # a leaf
			for s: float in [-1.0, 1.0]:
				_cut(tm, c, [Vector2(0, -0.1), Vector2(s * 0.05, -0.02), Vector2(s * 0.035, 0.05), Vector2(0, 0.11)])
		1:      # a moon
			_cut(tm, c, [Vector2(0.03, 0.09), Vector2(-0.03, 0.07), Vector2(-0.065, 0.0), Vector2(-0.03, -0.07), Vector2(0.03, -0.09), Vector2(-0.008, -0.045), Vector2(-0.022, 0.0), Vector2(-0.008, 0.045)])
		2:      # a bird
			_cut(tm, c, [Vector2(-0.09, 0.05), Vector2(-0.02, 0.0), Vector2(0.03, 0.03), Vector2(0.09, 0.0), Vector2(0.04, -0.03), Vector2(-0.01, -0.045)])
		_:      # three slots
			for k in 3:
				_cut(tm, c + Vector3((k - 1) * 0.05, 0, 0), [Vector2(-0.011, -0.07), Vector2(0.011, -0.07), Vector2(0.011, 0.07), Vector2(-0.011, 0.07)])


static func _cut(tm: TownMesh, c: Vector3, o: Array) -> void:
	var p := PackedVector2Array(o)
	var t := Geometry2D.triangulate_polygon(p)
	for k in range(0, t.size(), 3):
		tm.tri(c + Vector3(p[t[k]].x, p[t[k]].y, 0), c + Vector3(p[t[k + 1]].x, p[t[k + 1]].y, 0), c + Vector3(p[t[k + 2]].x, p[t[k + 2]].y, 0), "ancient_dark", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])


## The crest of a roof. Tiles: half-round caps, each lying a little its own way.
## Thatch: a bound roll with a skirt cut in points and hazel rods pinned over it.
static func crest(tm: TownMesh, half: float, at: Callable, mat: String, r: RandomNumberGenerator) -> void:
	if mat in ["thatch", "sod"]:
		var pts := []
		var rad := []
		var n := maxi(6, int(half / 0.5))
		for i in n + 1:
			var x := lerpf(-half - 0.04, half + 0.04, float(i) / n)
			pts.append(Vector3(x, float(at.call(x)) - 0.02, 0))
			rad.append(r.randf_range(0.19, 0.23))
		tm.tube(pts, rad, mat, 7)
		if mat == "thatch":
			for sz: float in [-1.0, 1.0]:
				var x := -half + 0.1
				while x < half - 0.3:
					var y: float = at.call(x)
					tm.tube([Vector3(x, y - 0.06, sz * 0.23), Vector3(x + 0.36, y - 0.27, sz * 0.45)], [0.014, 0.014], "timber", 3)
					tm.tube([Vector3(x + 0.36, y - 0.06, sz * 0.23), Vector3(x, y - 0.27, sz * 0.45)], [0.014, 0.014], "timber", 3)
					x += 0.42
		return
	var x := -half
	while x < half - 0.05:
		var l := minf(r.randf_range(0.36, 0.5), half - x)
		var y: float = at.call(x + l * 0.5)
		var tip := r.randf_range(-0.012, 0.012)
		var a := r.randf_range(0.118, 0.138)
		tm.tube([Vector3(x - 0.03, y + 0.01 + tip, r.randf_range(-0.01, 0.01)), Vector3(x + l, y + 0.01 - tip, 0)], [a, a * 0.84], mat, 6)
		x += l


## What stands at the two ends of a ridge.
static func crest_end(tm: TownMesh, p: Vector3, out: float, style: int, thatch: bool, r: RandomNumberGenerator) -> void:
	tm.push_at(p, 90.0 * out)      # +Z looks out along the ridge
	if thatch:      # a thatcher signs his work in straw: a bird, or only a tuft
		if style % 2 == 0:
			tm.tube([Vector3(0, 0.12, -0.42), Vector3(0, 0.22, -0.2), Vector3(0, 0.3, 0.05), Vector3(0, 0.44, 0.24), Vector3(0, 0.5, 0.42)], [0.02, 0.13, 0.17, 0.08, 0.02], "straw", 7)
			tm.tube([Vector3(0, 0.2, -0.3), Vector3(0, 0.45, -0.66)], [0.09, 0.02], "straw", 5)
			tm.tube([Vector3(0, -0.1, 0), Vector3(0, 0.2, 0)], [0.02, 0.02], "timber", 4)
		else:
			tm.lathe(Vector3(0, 0.05, 0), [Vector2(0.09, 0), Vector2(0.05, 0.14), Vector2(0.13, 0.42), Vector2(0, 0.38)], 7, "straw")
			tm.cyl(Vector3(0, 0.16, 0), 0.06, 0.05, "rope", 6, -1.0, false, false)
	else:
		match style % 4:
			0: _beast_head(tm, Transform3D(Basis(), Vector3(0, 0.02, 0.05)), 0.72, "timber_old", 0)
			1: _beast_head(tm, Transform3D(Basis(), Vector3(0, 0.02, 0.05)), 0.66, "timber_old", 1)
			2:      # bargeboards crossing, each end cut into a curl
				for sx: float in [-1.0, 1.0]:
					tm.tube([Vector3(sx * -0.3, -0.34, 0.03 * sx), Vector3(sx * 0.1, 0.16, 0.03 * sx), Vector3(sx * 0.3, 0.46, 0.03 * sx), Vector3(sx * 0.27, 0.68, 0.03 * sx), Vector3(sx * 0.12, 0.7, 0.03 * sx), Vector3(sx * 0.13, 0.58, 0.03 * sx)],
						[0.065, 0.06, 0.055, 0.048, 0.036, 0.02], "timber_old", 5)
			_:      # a smith's thistle
				tm.tube([Vector3.ZERO, Vector3(0, 0.3, 0)], [0.022, 0.018], "iron_rust", 5)
				tm.lathe(Vector3(0, 0.28, 0), [Vector2(0.02, 0), Vector2(0.075, 0.07), Vector2(0.05, 0.15), Vector2(0, 0.42)], 7, "iron_rust")
				for k in 4:
					var d := Vector3(cos(TAU * k / 4.0), 0, sin(TAU * k / 4.0))
					tm.tube([Vector3(0, 0.12, 0), d * 0.12 + Vector3(0, 0.24, 0), d * 0.2 + Vector3(0, 0.2, 0)], [0.014, 0.016, 0.004], "iron_rust", 4)
	tm.pop()


## A hollowed log under the eave spills into a chain of little copper cups, and
## the chain leads the rain down into a barrel. top: the eave; way: out of the wall.
static func rain_chain(tm: TownMesh, foot: Vector3, top: float, way: Vector3) -> void:
	var c := foot + way * 0.55
	J.beam(tm, foot + Vector3(0, top + 0.02, 0) - way * 0.25, c + Vector3(0, top - 0.06, 0) + way * 0.14, 0.15, 0.1, "timber_old", J.seed_at(tm, foot) % 30, {"arris": 0.02, "rough": 0.008})
	tm.tube([c + Vector3(0, top - 0.08, 0), c + Vector3(0, 1.0, 0)], [0.007, 0.007], "iron_rust", 3)
	var y := top - 0.3
	while y > 1.12:
		tm.lathe(c + Vector3(0, y, 0), [Vector2(0.016, 0), Vector2(0.05, 0.04), Vector2(0.066, 0.12), Vector2(0.05, 0.11), Vector2(0.0, 0.03)], 6, "verdigris")
		y -= 0.31


## A sign's iron arm over the street with a carved thing hung in a hoop. Frame:
## the wall at z 0. Returns the middle of the hoop.
static func sign_arm(tm: TownMesh, at: Vector3, reach: float, radius: float) -> Vector3:
	var end := at + Vector3(0, 0, reach)
	tm.tube([at + Vector3(0, 0, -0.05), at + Vector3(0, 0.03, reach * 0.5), end, end + Vector3(0, 0.06, 0.1), end + Vector3(0, 0.15, 0.08), end + Vector3(0, 0.15, 0.01)], [0.04, 0.034, 0.028, 0.022, 0.016, 0.01], "iron_rust", 6)
	tm.tube([at + Vector3(0, -0.75, 0), at + Vector3(0, -0.6, reach * 0.2), at + Vector3(0, -0.22, reach * 0.42), at + Vector3(0, 0.0, reach * 0.78)], [0.026, 0.024, 0.022, 0.018], "iron_rust", 5)
	var c := end + Vector3(0, -radius - 0.26, -0.05)
	for z: float in [-0.12, 0.12]:
		tm.tube([end + Vector3(0, 0, -0.05 + z), c + Vector3(0, radius, z * 0.4)], [0.01, 0.01], "iron_rust", 4)
	return c


## A cloth that hangs from a rod and has seen weather: moves a little, frayed at
## the foot, a band woven across it.
static func gonfalon(tm: TownMesh, top: Vector3, x: Vector3, w: float, h: float, dye: String, n: int, points := 3) -> void:
	var out := x.cross(Vector3.UP).normalized()
	var ph := float(n % 13)
	J.cloth(tm, 6, 10, dye, 5, Vector2(w, h), func(u: float, v: float) -> Vector3:
		var cut := h * v * (1.0 - 0.16 * v * absf(sin(PI * u * points)))
		return top + x * ((u - 0.5) * w * (1.0 - 0.05 * sin(v * PI))) - Vector3(0, cut, 0) + out * (0.05 * sin(u * 7.0 + ph) * v + 0.07 * sin(v * 3.0 + ph) * v))
	for k in 5:
		var q := top + x * (k / 4.0 - 0.5) * w * 0.94
		tm.tube([q + Vector3(0, -0.03, 0.02), q + Vector3(0, 0.05, 0), q + Vector3(0, -0.03, -0.02)], [0.011, 0.012, 0.011], "rope", 4)


# ---------------------------------------------------------------- old stones

## The ring round the Moonwell: seven weathered stones, no two alike. One has
## fallen, two still carry their lintel, moss climbs them from the north.
static func standing_stones(tm: TownMesh, c: Vector3, radius: float) -> void:
	var r := J.dice(4343)
	var tops := []
	for k in 7:
		var a := TAU * k / 7.0
		var out := Vector3(cos(a), 0, sin(a))
		var tall: float = [2.7, 2.75, 1.9, 3.3, 2.2, 1.2, 2.5][k]
		var wide := r.randf_range(0.8, 1.15)
		if k == 5:      # this one lies in the grass, its stump beside it
			Stones.block(tm, c + out * (radius + 0.5) + Vector3(0, 0.3, 0), Vector3(2.3, 0.72, 0.95), "boulder", Vector3(5, rad_to_deg(-a) + 64.0, 7), 6, 0.13)
			tall = 0.8
		tm.push(Transform3D(Basis(Vector3.UP, PI / 2 - a) * Basis.from_euler(Vector3(r.randf_range(-0.05, 0.05), r.randf_range(-0.2, 0.2) if k > 1 else 0.0, r.randf_range(-0.06, 0.06) if k > 1 else 0.0)), c + out * radius))
		Stones.block(tm, Vector3(0, tall * 0.5 - 0.3, 0), Vector3(wide, tall + 0.6, r.randf_range(0.55, 0.72)), "boulder", Vector3.ZERO, 8, 0.13, 0.22)
		for j in 3:
			var x := r.randf_range(-0.8, 0.8)
			Stones.block(tm, Vector3(x, 0.06, 0.45 if j % 2 else -0.45), Vector3(0.45, 0.3, 0.36), "boulder", Vector3(r.randf_range(-12, 12), r.randf() * 90, r.randf_range(-12, 12)), 3, 0.12)
		tm.pop()
		tops.append(c + out * radius + Vector3(0, tall, 0))
		tm.add_shape(TownMesh.box_shape(Vector3(wide, tall, 0.6)), Transform3D(Basis(Vector3.UP, PI / 2 - a), c + out * radius + Vector3(0, tall * 0.5, 0)))
		tm.herb("ivy", c + out * (radius - 0.36) + Vector3(0, 0.35, 0), r.randf_range(0.7, 1.0), r.randf() * TAU)
	var a: Vector3 = tops[0]
	var b: Vector3 = tops[1]
	var d := b - a
	tm.push(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3.BACK, 0.015), (a + b) * 0.5 + Vector3(0, 0.1, 0)))
	Stones.block(tm, Vector3.ZERO, Vector3(d.length() + 1.3, 0.55, 0.85), "boulder", Vector3(0, 0, 0), 8, 0.12)
	tm.pop()


## A place's name in stone: a boulder split down the middle, its flat side
## dressed for the letters, smaller ones and moss about its foot.
static func name_boulder(foot: TownMesh, face: TownMesh) -> void:
	Stones.block(face, Vector3(0, 0.92, 0), Vector3(3.1, 1.95, 0.36), "ancient_smooth", Vector3(0, 0, 0), 9, 0.02, 0.10)
	for e: Array in [[Vector3(-1.45, 0.16, 0.12), Vector3(0.95, 0.66, 0.8), 20.0], [Vector3(1.38, 0.12, -0.1), Vector3(1.1, 0.55, 0.85), -14.0], [Vector3(-0.4, 0.02, 0.34), Vector3(0.7, 0.3, 0.46), 6.0],
			[Vector3(0.55, 0.0, 0.42), Vector3(0.5, 0.26, 0.4), 40.0], [Vector3(0.2, 0.03, -0.4), Vector3(0.9, 0.34, 0.45), -8.0], [Vector3(-1.95, 0.02, -0.15), Vector3(0.42, 0.3, 0.4), 55.0]]:
		Stones.block(foot, e[0], e[1], "boulder", Vector3(4, e[2], -3), 5, 0.13)

## What lies about the foot of an old name stone: pieces that came off it, sunk in the turf, clear of the words.
static func stone_foot(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value % 9000)
	for k in 9:
		var s := r.randf_range(0.22, 0.56) * (1.15 if k < 3 else 0.75)
		var side := -1.0 if k % 2 else 1.0
		var x := side * r.randf_range(0.85, 1.75)
		var z := r.randf_range(0.18, 0.62) * (1.0 if k % 3 else -1.0)
		Stones.block(tm, Vector3(x, -s * 0.12, z), Vector3(s * 1.4, s * 0.8, s), "boulder", Vector3(r.randfn(0, 9), r.randf() * 360.0, r.randfn(0, 9)), 5, 0.16)
	for k in 34:      # rank grass where no scythe goes, tight against the stone
		var x := r.randfn(0.0, 0.85)
		tm.herb("tussock" if k % 6 else "meadow", Vector3(clampf(x, -1.6, 1.6), 0.02, (0.24 if k % 3 else -0.24) + r.randf_range(-0.02, 0.14)), r.randf_range(0.45, 0.95) if absf(x) > 0.8 else r.randf_range(0.3, 0.5), r.randf() * TAU, Color(0.93, 0.92, 0.86))
