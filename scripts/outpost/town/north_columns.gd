extends RefCounted
## The columns down the north road. Once they were a row of the same; since then one got a stork, one fell on its
## neighbour, one was made into a lamp, one into a cat's bed. Each is drawn at the origin and looks along +Z, at
## the road. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const Rooms := preload("res://scripts/outpost/town/places/old_rooms.gd")
const Giants := preload("res://scripts/outpost/town/giants.gd")
const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")
const J := Kit.J
const Stones := Kit.Stones


static func column(tm: TownMesh, nr: int) -> void:
	var r := J.dice(3700 + nr)
	match nr % 10:
		0: _guard(tm, r, false)
		1: _twisted(tm, r, 3.7, true)
		2: _stork(tm, r)
		3: _leaning(tm, r)
		4: _lamp(tm, r)
		5: _cat(tm, r)
		6: _rows(tm, r)
		7: _guard(tm, r, true)
		8: _tree_eaten(tm, r)
		9: _twisted(tm, r, 1.7, false)
	for k in 4:
		var a := r.randf() * TAU
		if cos(a) > 0.6:
			continue
		tm.herb(["meadow", "daisy", "bells", "spikes"][r.randi() % 4], Vector3(sin(a) * r.randf_range(0.7, 1.0), -0.02, cos(a) * r.randf_range(0.7, 1.0)), r.randf_range(0.7, 1.0), a, [Color(0.93, 0.92, 0.86), Color(0.62, 0.5, 0.86)][k % 2])


static func _foot(tm: TownMesh, r: RandomNumberGenerator, wide := 1.35) -> float:
	Stones.block(tm, Vector3(0, 0.06, 0), Vector3(wide, 0.44, wide), "ancient_cut", Vector3(0, r.randfn(0, 4), 0), 5, 0.05)
	Stones.block(tm, Vector3(0, 0.36, 0), Vector3(wide * 0.8, 0.2, wide * 0.8), "ancient_cut", Vector3(0, r.randfn(0, 4), 0), 5, 0.04)
	return 0.46


static func _solid(tm: TownMesh, rad: float, tall: float) -> void:
	tm.add_shape(TownMesh.cyl_shape(rad, tall), Transform3D(Basis(), Vector3(0, tall * 0.5, 0)), "stone")


## A keeper of the road grown out of the shaft from the waist up. tired: this one has put its head on its arms.
static func _guard(tm: TownMesh, r: RandomNumberGenerator, tired: bool) -> void:
	var y := _foot(tm, r)
	J.sheet(tm, 48, 20, Giants.SKIN, Vector3.LEFT, Vector2(2.4, 2.2), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var t := v
		var rad := lerpf(0.42, 0.3, smoothstep(0.0, 0.8, t)) + 0.05 * exp(-pow((t - 0.98) / 0.06, 2.0))
		rad *= 1.0 + 0.07 * sin(a * 12.0) * smoothstep(0.92, 0.5, t)
		return Vector3(sin(a) * rad, y + t * 1.9, cos(a) * rad))
	y += 1.85
	# chest and shoulders
	J.sheet(tm, 36, 16, Giants.SKIN, Vector3.LEFT, Vector2(2.2, 1.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var g := Vector2(lerpf(0.32, 0.52, smoothstep(0.0, 0.62, v)), lerpf(0.29, 0.33, smoothstep(0.0, 0.5, v))) * (1.0 if v < 0.7 else sqrt(maxf(0.04, 1.0 - pow((v - 0.7) / 0.31, 2.0))))
		var fold := 0.018 * sin(a * 9.0 + v * 5.0)
		return Vector3(sin(a) * (g.x + fold), y + v * 0.86, cos(a) * (g.y + fold)))
	var neck := Vector3(0, y + 1.0, 0.02)
	if tired:
		tm.push(Transform3D(Basis(Vector3.RIGHT, 0.75) * Basis(Vector3.BACK, 0.3), neck + Vector3(0.02, 0.05, 0.24)))
	else:
		tm.push(Transform3D(Basis(Vector3.UP, 0.12), neck + Vector3(0, 0.22, 0)))
	Giants.head(tm, 0.36, {"open": 0.0 if tired else 0.7, "stern": 0.0 if tired else 0.6, "wide": 0.6, "smile": 0.25 if tired else -0.1, "old": 0.3}, 80 + int(tired))
	# a helm, plain, with a ridge
	J.sheet(tm, 30, 10, "ancient_smooth", Vector3.UP, Vector2(1.4, 0.6), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var b := v * PI * 0.5
		var low := 0.42 - 0.75 * smoothstep(0.35, 1.3, absf(wrapf(a, -PI, PI))) * 0.7
		var rad := cos(b) * 0.3 + 0.02 * exp(-pow(v / 0.08, 2.0))
		return Vector3(sin(a) * rad * 0.98, lerpf(low * 0.36, 0.4, sin(b)), cos(a) * rad * 1.14))
	tm.tube([Vector3(0, 0.2, 0.34), Vector3(0, 0.4, 0.2), Vector3(0, 0.46, -0.02), Vector3(0, 0.36, -0.26), Vector3(0, 0.1, -0.36)], [0.02, 0.045, 0.06, 0.045, 0.02], "ancient_smooth", 7)
	tm.pop()
	# arms: folded on a sword stood on its point, or under a sleeping cheek
	for sx: float in [-1.0, 1.0]:
		var hand := Vector3(sx * 0.07, y + (0.42 if not tired else 0.72), 0.5 if not tired else 0.46)
		tm.tube(Array(Kit.curve([Vector3(sx * 0.46, y + 0.66, 0.0), Vector3(sx * 0.56, y + 0.36, 0.12), Vector3(sx * 0.5, y + (0.18 if not tired else 0.48), 0.32), hand], 4)), [0.16, 0.16, 0.155, 0.15, 0.145, 0.14, 0.135, 0.125, 0.115, 0.1, 0.09, 0.085, 0.08], Giants.SKIN, 11)
		tm.blob(hand, Vector3(0.1, 0.075, 0.075), Giants.SKIN, 10, 7)
		J.turned(tm, Vector3(sx * 0.44, y + 0.6, 0), [Vector2(0.24, 0), Vector2(0.26, 0.05), Vector2(0.23, 0.15), Vector2(0.12, 0.22), Vector2(0, 0.24)], 16, "ancient_smooth")
	if not tired:
		J.beam(tm, Vector3(0, 0.62, 0.56), Vector3(0, y + 0.3, 0.52), 0.15, 0.05, "ancient_smooth", 5, {"taper": 1.15})
		tm.tube([Vector3(-0.24, y + 0.3, 0.52), Vector3(0, y + 0.31, 0.53), Vector3(0.24, y + 0.3, 0.52)], [0.035, 0.05, 0.035], "ancient_smooth", 8)
		tm.blob(Vector3(0, y + 0.56, 0.5), Vector3(0.065, 0.065, 0.065), "ancient_smooth", 10, 7)
	_solid(tm, 0.45, 3.4)


## Two strands of stone wound round each other.
static func _twisted(tm: TownMesh, r: RandomNumberGenerator, tall: float, whole: bool) -> void:
	var y := _foot(tm, r)
	for s in 2:
		J.sheet(tm, 14, 46, "ancient_smooth", Vector3.LEFT, Vector2(1.2, tall), func(u: float, v: float) -> Vector3:
			var end := tall if whole else tall * (0.78 if s else 1.0)
			var t := v * end / 3.7
			var turn := t * TAU * 1.7 + s * PI
			var c := Vector3(sin(turn) * 0.17, y + v * end, cos(turn) * 0.17)
			var a := u * TAU
			var rad := 0.235 * (1.0 - 0.12 * t) * (1.0 if whole or v < 0.985 else 0.4)
			var way := Vector3(cos(turn) * 0.8, 1.0, -sin(turn) * 0.8).normalized()
			var side := way.cross(Vector3(sin(turn), 0, cos(turn))).normalized()
			return c + (side * cos(a) + Vector3(sin(turn), 0, cos(turn)) * sin(a)) * rad + Vector3(0, 0.12 * sin(a * 2.0) if not whole and v > 0.97 else 0.0, 0))
	for k in 5 if whole else 2:      # rings that held them together
		var ry := y + 0.02 + k * tall / 4.0
		J.turned(tm, Vector3(0, ry - 0.06, 0), [Vector2(0.38, 0), Vector2(0.43, 0.03), Vector2(0.44, 0.07), Vector2(0.4, 0.12), Vector2(0.36, 0.13)], 20, "ancient_smooth")
	if whole:
		J.turned(tm, Vector3(0, y + tall, 0), [Vector2(0.36, 0), Vector2(0.42, 0.12), Vector2(0.6, 0.3), Vector2(0.66, 0.42), Vector2(0.6, 0.46), Vector2(0, 0.45)], 20, "ancient_smooth")
		for k in 8:      # leaves turning over under the slab
			var a := TAU * k / 8.0
			var d := Vector3(sin(a), 0, cos(a))
			tm.tube([Vector3(0, y + tall + 0.02, 0) + d * 0.38, Vector3(0, y + tall + 0.24, 0) + d * 0.54, Vector3(0, y + tall + 0.34, 0) + d * 0.7, Vector3(0, y + tall + 0.24, 0) + d * 0.77], [0.09, 0.1, 0.06, 0.02], "ancient_smooth", 7)
	else:
		tm.herb("daisy", Vector3(0.05, y + tall - 0.12, 0.02), 0.7, 1.0, Color(0.93, 0.92, 0.86))
		tm.push(Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, PI / 2), Vector3(-0.9, 0.2, -1.1)))
		J.turned(tm, Vector3(0, -0.4, 0), [Vector2(0, 0.03), Vector2(0.24, 0), Vector2(0.27, 0.06), Vector2(0.26, 0.74), Vector2(0.18, 0.84), Vector2(0, 0.8)], 16, "ancient_smooth")
		tm.pop()
	_solid(tm, 0.42, tall + 0.4)


static func _stork(tm: TownMesh, r: RandomNumberGenerator) -> void:
	Rooms._shaft(tm, Vector3.ZERO, 3.7, 0.33, true, 3702)
	_solid(tm, 0.42, 4.2)
	var top := 4.95
	for k in 90:      # the nest, a cartload of sticks
		var a := r.randf() * TAU
		var lay := r.randf()
		var d := lerpf(0.42, 0.72, sqrt(lay))
		var p := Vector3(cos(a) * d, top - 0.25 + lay * 0.36 + r.randfn(0, 0.03), sin(a) * d)
		var way := (Vector3(-sin(a), r.randfn(0, 0.22), cos(a)) + Vector3(cos(a), 0, sin(a)) * r.randfn(0, 0.35)).normalized() * r.randf_range(0.24, 0.5)
		tm.tube([p - way, p + Vector3(0, 0.02, 0), p + way], [0.008, 0.016, 0.006], "timber_old" if k % 3 else "bark", 4)
	J.sheet(tm, 18, 5, "straw", Vector3.UP, Vector2(1.2, 0.7), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		return Vector3(cos(a) * 0.62 * (1.0 - v), top + 0.06 - 0.16 * sin(v * PI * 0.5), sin(a) * 0.62 * (1.0 - v)))
	# the stork on one leg
	var f := Vector3(0.08, top - 0.06, 0.05)
	tm.tube([f, f + Vector3(0, 0.36, 0.02), f + Vector3(0, 0.66, -0.03)], [0.014, 0.017, 0.02], "paint_red", 6)
	tm.tube([f + Vector3(0.09, 0.62, -0.04), f + Vector3(0.09, 0.42, 0.1), f + Vector3(0.05, 0.36, -0.04)], [0.02, 0.015, 0.012], "paint_red", 6)
	var b := f + Vector3(0.02, 0.8, -0.06)
	J.sheet(tm, 18, 14, "paint_cream", Vector3.LEFT, Vector2(0.6, 0.8), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var t := v * 2.0 - 1.0
		var rad := 0.155 * sqrt(maxf(0.0, 1.0 - t * t)) * (1.0 + 0.2 * t)
		return b + Vector3(cos(a) * rad, sin(a) * rad + 0.09 * t, t * 0.34))
	for sx: float in [-1.0, 1.0]:      # black flight feathers
		J.sheet(tm, 5, 10, "paint_black", Vector3(sx, 0, 0), Vector2(0.2, 0.6), func(u: float, v: float) -> Vector3:
			return b + Vector3(sx * (0.15 * sin(clampf(v * 1.3 + 0.25, 0.0, 1.0) * PI) + 0.015), lerpf(0.06, -0.08, u) * (1.0 - v * 0.5) - 0.1 * v, lerpf(0.12, -0.5, v)), true)
	var neck := Kit.curve([b + Vector3(0, 0.05, 0.26), b + Vector3(0, 0.24, 0.38), b + Vector3(0, 0.44, 0.3), b + Vector3(0, 0.58, 0.36)], 4)
	var thick := []
	for k in neck.size():
		thick.append(lerpf(0.075, 0.042, float(k) / (neck.size() - 1)))
	tm.tube(Array(neck), thick, "paint_cream", 9)
	tm.blob(b + Vector3(0, 0.6, 0.38), Vector3(0.052, 0.052, 0.07), "paint_cream", 10, 7)
	tm.tube([b + Vector3(0, 0.6, 0.42), b + Vector3(0, 0.56, 0.58), b + Vector3(0, 0.5, 0.74)], [0.026, 0.018, 0.003], "paint_red", 6)
	for sx: float in [-1.0, 1.0]:
		tm.blob(b + Vector3(sx * 0.044, 0.61, 0.41), Vector3(0.012, 0.012, 0.012), "ink", 6, 4)


## Broken at the hip and caught by a prop somebody cut for it, long ago; the prop has taken root.
static func _leaning(tm: TownMesh, r: RandomNumberGenerator) -> void:
	_foot(tm, r)
	Rooms._shaft(tm, Vector3(0, 0.1, 0), 0.8, 0.36, false, 3703)
	tm.push(Transform3D(Basis(Vector3.RIGHT, 0.0) * Basis(Vector3.BACK, 0.62), Vector3(-0.12, 1.05, -0.05)))
	J.sheet(tm, 42, 16, "ancient_smooth", Vector3.LEFT, Vector2(2.2, 3.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var rad := 0.35 * (1.0 - 0.09 * v) * (1.0 - 0.07 * absf(cos(a * 7.0))) * (1.0 - 0.3 * smoothstep(0.985, 1.0, v) - 0.2 * smoothstep(0.015, 0.0, v))
		return Vector3(sin(a) * rad, v * 2.7 + 0.07 * sin(a * 3.0) * smoothstep(0.1, 0.0, v), cos(a) * rad))
	J.turned(tm, Vector3(0, 2.68, 0), [Vector2(0, 0.0), Vector2(0.3, 0), Vector2(0.38, 0.06), Vector2(0.33, 0.12), Vector2(0.5, 0.36), Vector2(0.54, 0.42), Vector2(0, 0.43)], 18, "ancient_smooth")
	Stones.block(tm, Vector3(0, 3.2, 0), Vector3(1.1, 0.2, 1.1), "ancient_cut", Vector3(0, 6, 0), 4, 0.05)
	tm.add_shape(TownMesh.cyl_shape(0.36, 3.2), Transform3D(Basis(), Vector3(0, 1.6, 0)), "stone")
	tm.pop()
	var fork := Vector3(-1.62, 2.45, 0.0)
	var foot := Vector3(-2.05, -0.1, 0.05)
	Kit.limb(tm, [foot, foot + Vector3(0.12, 0.9, 0.05), foot + Vector3(0.2, 1.7, -0.02), fork - Vector3(0, 0.25, 0)], 0.15, 0.12, "bark", 3713, 11, 0.12, 0.5, 0.5)
	for sz: float in [-1.0, 1.0]:
		Kit.limb(tm, [fork - Vector3(0, 0.32, 0), fork + Vector3(-0.02, -0.1, sz * 0.28), fork + Vector3(0.06, 0.32, sz * 0.46)], 0.09, 0.05, "bark", 3714 + int(sz), 9, 0.12, 0.4)
		tm.herb("bush", fork + Vector3(0.05, 0.26, sz * 0.5), 0.5, sz)
	tm.add_shape(TownMesh.cyl_shape(0.17, 2.4), Transform3D(Basis(), Vector3(-1.9, 1.2, 0)), "wood")


## A stump with its top hollowed to a bowl: oil, a wick, soot down one side; a hood of iron over it.
static func _lamp(tm: TownMesh, r: RandomNumberGenerator) -> void:
	_foot(tm, r)
	Rooms._shaft(tm, Vector3.ZERO, 0.95, 0.36, true, 3704)
	_solid(tm, 0.45, 1.8)
	var y := 1.96
	J.turned(tm, Vector3(0, y, 0), [Vector2(0.2, -0.05), Vector2(0.3, 0.0), Vector2(0.44, 0.13), Vector2(0.48, 0.24), Vector2(0.45, 0.27), Vector2(0.4, 0.22), Vector2(0.24, 0.12), Vector2(0, 0.1)], 22, "verdigris")
	for k in 9:
		var a := TAU * k / 9.0
		tm.tube([Vector3(cos(a) * 0.2, y + 0.16, sin(a) * 0.2), Vector3(cos(a + 0.5) * 0.02, y + 0.25, sin(a + 0.5) * 0.02)], [0.035, 0.026], "coal", 6)
	tm.flame(Vector3(0, y + 0.2, 0), 0.34, 0.55)
	for k in 4:
		var a := PI / 4 + TAU * k / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 0.44 + Vector3(0, y + 0.22, 0), d * 0.5 + Vector3(0, y + 0.6, 0), d * 0.36 + Vector3(0, y + 1.0, 0), Vector3(0, y + 1.16, 0)], [0.022, 0.018, 0.018, 0.016], "iron", 6)
	J.turned(tm, Vector3(0, y + 0.95, 0), [Vector2(0.4, 0.0), Vector2(0.42, 0.02), Vector2(0.28, 0.16), Vector2(0.1, 0.27), Vector2(0.05, 0.36), Vector2(0.07, 0.41), Vector2(0, 0.45)], 16, "iron_rust")


static func _cat(tm: TownMesh, r: RandomNumberGenerator) -> void:
	_foot(tm, r)
	Rooms._shaft(tm, Vector3.ZERO, 0.62, 0.38, true, 3705)
	_solid(tm, 0.5, 1.5)
	# folded blanket, and a stone cat asleep on it; somebody carved it the year the real one died
	J.cushion(tm, Vector3(0, 1.62, 0), Vector3(0.96, 0.12, 0.9), "cloth_rust", 3, 0.3)
	var path := []
	var thick := []
	for k in 20:
		var t := k / 19.0
		var a := lerpf(-0.5, 4.0, t)
		path.append(Vector3(cos(a) * 0.23, 1.78 + 0.04 * sin(t * PI), sin(a) * 0.2))
		thick.append(0.145 * sqrt(sin(clampf(t * 0.92 + 0.06, 0.0, 1.0) * PI)))
	tm.tube(path, thick, "ancient_smooth", 12)
	var hd := Vector3(0.2, 1.84, -0.02)
	tm.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.25), hd))
	J.sheet(tm, 18, 14, "ancient_smooth", Vector3.LEFT, Vector2(0.6, 0.3), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var b := (v - 0.5) * PI
		var p := Vector3(sin(a) * cos(b) * 0.125, sin(b) * 0.105, cos(a) * cos(b) * 0.115)
		p.z += 0.03 * Giants._hump(p.x, 0.045) * Giants._hump(p.y + 0.03, 0.035) * maxf(cos(a), 0.0)
		return p)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.07, 0.07, 0.01), Vector3(sx * 0.095, 0.165, 0.0)], [0.045, 0.004], "ancient_smooth", 6)
		tm.tube([Vector3(sx * 0.025, 0.012, 0.112), Vector3(sx * 0.05, 0.002, 0.108), Vector3(sx * 0.075, 0.014, 0.096)], [0.005, 0.006, 0.004], "ancient_dark", 5)
	tm.pop()
	tm.tube(Array(Kit.curve([Vector3(-0.18, 1.76, -0.14), Vector3(-0.02, 1.74, -0.3), Vector3(0.24, 1.73, -0.24), Vector3(0.36, 1.73, -0.04), Vector3(0.32, 1.73, 0.12)], 4)), [0.05, 0.05, 0.05, 0.048, 0.046, 0.045, 0.045, 0.044, 0.043, 0.042, 0.041, 0.04, 0.038, 0.036, 0.034, 0.03, 0.02], "ancient_smooth", 8)
	J.turned(tm, Vector3(0.0, 0.46, 0.56), [Vector2(0, 0.01), Vector2(0.1, 0), Vector2(0.13, 0.05), Vector2(0.12, 0.05), Vector2(0.08, 0.025), Vector2(0, 0.03)], 14, "clay")


## Cut all the way up with small people walking round and round it, up toward the Wall.
static func _rows(tm: TownMesh, r: RandomNumberGenerator) -> void:
	var y := _foot(tm, r)
	var tall := 3.3
	J.sheet(tm, 28, 12, "ancient_smooth", Vector3.LEFT, Vector2(2.6, tall), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var end := tall - 0.4 * (0.5 + 0.5 * sin(a + 1.0)) - 0.06 * sin(a * 5.0)
		var rad := 0.42 * (1.0 - 0.06 * v)
		return Vector3(sin(a) * rad, y + v * end, cos(a) * rad))
	J.sheet(tm, 28, 4, "ancient_smooth", Vector3.UP, Vector2(0.8, 0.8), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var end := tall - (0.4 * (0.5 + 0.5 * sin(a + 1.0)) + 0.06 * sin(a * 5.0)) * (1.0 - v) - 0.22 * v
		return Vector3(sin(a) * 0.395 * (1.0 - v), y + end, cos(a) * 0.395 * (1.0 - v)))
	var band := []
	var thick := []
	for k in 121:      # the road they walk on winds up like a ribbon
		var t := k / 120.0
		var a := t * TAU * 5.0
		band.append(Vector3(sin(a) * 0.42, y + 0.12 + t * 2.75, cos(a) * 0.42))
		thick.append(0.028)
	tm.tube(band, thick, "ancient_smooth", 5)
	for k in 62:
		var t := (k + 0.5) / 62.0
		var a := t * TAU * 5.0
		var c := Vector3(sin(a) * 0.425, y + 0.15 + t * 2.75, cos(a) * 0.425)
		tm.push(Transform3D(Basis(Vector3.UP, a), c))
		var s := r.randf_range(0.85, 1.1)
		tm.tube([Vector3(0, 0, 0), Vector3(0.01, 0.13 * s, 0.01), Vector3(0.02, 0.24 * s, 0)], [0.05, 0.036, 0.03], "ancient_smooth", 6)
		tm.blob(Vector3(0.03, 0.3 * s, 0.005), Vector3(0.036, 0.042, 0.034), "ancient_smooth", 7, 5)
		if k % 3 == 0:
			tm.tube([Vector3(0.08, 0.0, 0.02), Vector3(0.075, 0.36, 0.02)], [0.009, 0.009], "ancient_smooth", 4)
		tm.pop()
	_solid(tm, 0.44, 3.6)


static func _tree_eaten(tm: TownMesh, r: RandomNumberGenerator) -> void:
	_foot(tm, r)
	Rooms._shaft(tm, Vector3.ZERO, 2.6, 0.34, false, 3708)
	_solid(tm, 0.5, 3.0)
	for k in 5:      # roots that came down it like wax
		var a := k * 1.31 + 0.4
		var pts := []
		for q in 7:
			var t := q / 6.0
			var b := a + 0.9 * sin(t * 2.6 + k) * (1.0 if k % 2 else -1.0)
			var d := lerpf(0.34, 0.4, t) + (0.55 * pow(maxf(0.0, (t - 0.8) / 0.2), 1.4))
			pts.append(Vector3(sin(b) * d, lerpf(2.95, -0.05, t), cos(b) * d))
		Kit.limb(tm, pts, 0.1, 0.075, "bark", 3720 + k, 9, 0.14, 0.4)
	TownProps.tree(tm, Vector3(0, 2.55, 0), r, "autumn", 0.42)
	tm.herb("ivy", Vector3(0, 0.5, 0.4), 1.0)
