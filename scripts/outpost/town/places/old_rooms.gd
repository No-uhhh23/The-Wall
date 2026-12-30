extends RefCounted
## Rooms of the old city with the roof off. Each still says what it was: a feasting hall, a house of books,
## baths, a home with its hearth, a home a tree moved into. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const Giants := preload("res://scripts/outpost/town/giants.gd")
const Old := preload("res://scripts/outpost/town/places/old_giants.gd")
const J := Kit.J
const Stones := Kit.Stones

## [what it was, middle, yaw, seed]
const ROOMS := [
	["feast", Vector2(74, 0), 24.0, 1], ["books", Vector2(-87, -67), 8.0, 2],
	["baths", Vector2(-170, -104), 30.0, 4],
	["hearth", Vector2(44, -32), -20.0, 7], ["tree", Vector2(154, -8), 35.0, 8], ["tree", Vector2(-98, -124), 14.0, 9],
	["hearth", Vector2(138, -168), 4.0, 10], ["hearth", Vector2(202, -24), -28.0, 11],
]


static func draw(tm: TownMesh, h: Callable) -> void:
	for q: Array in ROOMS:
		if not has_room(q[1]):
			continue
		var low := Old.frame(tm, h, q[1], q[2])
		var r := J.dice(2700 + int(q[3]))
		match q[0]:
			"feast": _feast(tm, low, r)
			"books": _books(tm, low, r)
			"baths": _baths(tm, low, r)
			"hearth": _hearth(tm, low, r)
			"tree": _tree_house(tm, low, r)
		tm.pop()


## Where the town left it standing: town_ruins.gd fills this in, since it knows the roads and houses.
static var standing := {}


static func has_room(at: Vector2) -> bool:
	return standing.is_empty() or standing.has(at)


## A wall from a to b, stone on stone. high.call(t) is how much of it stands, 0 to 1 along it.
## holes: [from metres, to metres, sill, head]: doors and windows.
static func wall(tm: TownMesh, low: Callable, a: Vector2, b: Vector2, high: Callable, r: RandomNumberGenerator, holes := [], thick := 0.56) -> void:
	var long := a.distance_to(b)
	var way := (b - a) / long
	var turn := rad_to_deg(atan2(-way.y, way.x))
	var foot := 99.0
	for k in 9:
		var p := a.lerp(b, k / 8.0)
		foot = minf(foot, low.call(p.x, p.y))
	foot -= 0.25
	var y := foot
	var top := 0.0
	for k in 21:
		var p := a.lerp(b, k / 20.0)
		top = maxf(top, float(low.call(p.x, p.y)) + float(high.call(k / 20.0)))
	var course := 0
	while y < top:
		var c := r.randf_range(0.3, 0.46)
		var x := 0.0 if course % 2 else -r.randf_range(0.0, 0.3)
		while x < long - 0.05:
			var l := r.randf_range(0.5, 1.15)
			if long - x - l < 0.35:
				l = long - x
			var x0 := maxf(x, 0.0)
			var x1 := x + l
			for hole: Array in holes:
				if y + c * 0.5 > float(hole[2]) + foot + 0.25 and y + c * 0.5 < float(hole[3]) + foot + 0.25:
					if x0 < hole[0] and x1 > hole[0]:
						x1 = hole[0]
					elif x0 >= float(hole[0]) - 0.01 and x0 < hole[1]:
						x0 = hole[1]
			if x1 - x0 > 0.12:
				var m := (x0 + x1) * 0.5
				var p := a + way * m
				var g: float = low.call(p.x, p.y)
				var stands: float = g + float(high.call(m / long)) + r.randf_range(-0.16, 0.12)
				if y + c * 0.7 < stands and y + c > g - 0.12:
					var last := y + c * 1.7 > stands
					Stones.block(tm, Vector3(p.x, y + c * 0.5, p.y), Vector3(x1 - x0 - 0.014, c - 0.012, thick + r.randf_range(-0.03, 0.04)), "ancient_cut",
						Vector3(r.randfn(0, 2.2 if last else 0.5), turn + r.randfn(0, 2.5 if last else 0.6), r.randfn(0, 1.6 if last else 0.4)), 3, 0.08 if last else 0.05)
			x += l
		y += c
		course += 1
	var n := maxi(1, roundi(long / 1.0))
	for k in n:
		var t := (k + 0.5) / n
		var p := a.lerp(b, t)
		var tall: float = high.call(t)
		var open := false
		for hole: Array in holes:
			if float(hole[2]) < 0.3 and t * long > float(hole[0]) - 0.1 and t * long < float(hole[1]) + 0.1:
				open = true
		if tall > 0.3 and not open:
			tm.add_shape(TownMesh.box_shape(Vector3(long / n, tall + 0.3, thick)), Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3(p.x, float(low.call(p.x, p.y)) + tall * 0.5 - 0.15, p.y)), "stone")


## A frame round an opening: two jambs and the stone over them. Middle of the threshold, facing +Z turned by yaw.
static func frame(tm: TownMesh, at: Vector3, yaw: float, wide: float, tall: float, r: RandomNumberGenerator, sill := false) -> void:
	tm.push_at(at, yaw)
	for sx: float in [-1.0, 1.0]:
		Stones.block(tm, Vector3(sx * (wide * 0.5 + 0.13), tall * 0.5, 0), Vector3(0.3, tall, 0.72), "ancient_cut", Vector3(0, r.randfn(0, 1), sx * 0.4), 7, 0.045)
	Stones.block(tm, Vector3(0, tall + 0.17, 0), Vector3(wide + 0.86, 0.36, 0.76), "ancient_cut", Vector3(0, r.randfn(0, 1), r.randfn(0, 1.0)), 6, 0.045)
	if sill:
		Stones.block(tm, Vector3(0, -0.07, 0.02), Vector3(wide + 0.5, 0.16, 0.8), "ancient_cut", Vector3.ZERO, 4, 0.04)
	else:
		Stones.block(tm, Vector3(0, -0.04, 0.1), Vector3(wide + 0.3, 0.2, 0.95), "ancient_cut", Vector3(1.5, 0, 0), 6, 0.05)
		for sx: float in [-1.0, 1.0]:
			tm.add_shape(TownMesh.box_shape(Vector3(0.3, tall, 0.72)), Transform3D(Basis(), Vector3(sx * (wide * 0.5 + 0.13), tall * 0.5, 0)), "stone")
	tm.pop()


## What is left of a floor: flags in rows, many sunk or gone, grass in the gaps. skip.call(x, z) leaves room.
static func flags(tm: TownMesh, low: Callable, size: Vector2, one: float, left: float, r: RandomNumberGenerator, skip := Callable()) -> void:
	var nx := int(size.x / one)
	var nz := int(size.y / one)
	for i in nx:
		for j in nz:
			var x := (i - (nx - 1) * 0.5) * one
			var z := (j - (nz - 1) * 0.5) * one
			if (skip.is_valid() and skip.call(x, z)):
				continue
			if r.randf() > left:
				if r.randf() < 0.3:
					tm.herb(["meadow", "daisy"][r.randi() % 2], Vector3(x, low.call(x, z), z), r.randf_range(0.6, 0.9), r.randf() * TAU, Color(0.93, 0.92, 0.86))
				continue
			Stones.block(tm, Vector3(x, float(low.call(x, z)) + 0.0 + r.randf_range(-0.02, 0.025), z), Vector3(one - 0.05, 0.18, one - 0.05), "ancient_cut", Vector3(r.randfn(0, 1.6), r.randfn(0, 1.2), r.randfn(0, 1.6)), 3, 0.06)


static func _shell(tm: TownMesh, low: Callable, w: float, l: float, back: Callable, sides: Callable, front: Callable, r: RandomNumberGenerator, door := 1.3, holes := []) -> void:
	var c := [Vector2(-w, l) * 0.5, Vector2(-w, -l) * 0.5, Vector2(w, -l) * 0.5, Vector2(w, l) * 0.5]
	wall(tm, low, c[1], c[2], back, r, holes)
	wall(tm, low, c[0], c[1], sides, r)
	wall(tm, low, c[2], c[3], func(t: float) -> float: return sides.call(1.0 - t), r)
	wall(tm, low, c[3], c[0], front, r, [[w * 0.5 - door * 0.5 - 0.26, w * 0.5 + door * 0.5 + 0.26, -1.0, 2.6]])


# ---------------------------------------------------------------- the feasting hall

static func _feast(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var w := 8.0
	var l := 13.0
	_shell(tm, low, w, l, func(t: float) -> float: return 2.5 - 1.7 * absf(t - 0.42) + 0.3 * sin(t * 21.0),
		func(t: float) -> float: return 0.55 + 1.5 * t * t + 0.25 * sin(t * 17.0), func(t: float) -> float: return 0.8 + 0.3 * sin(t * 9.0), r, 1.7)
	frame(tm, Vector3(0, float(low.call(0, l * 0.5)), l * 0.5), 0.0, 1.6, 2.35, r)
	# the long fire, and what was last burnt in it
	flags(tm, low, Vector2(7.0, 11.6), 1.02, 0.72, r, func(x: float, z: float) -> bool: return absf(x) < 0.75 and absf(z - 0.4) < 3.2)
	for side: float in [-1.0, 1.0]:
		for k in 7:
			var z := -2.5 + k * 0.97
			Stones.block(tm, Vector3(side * 0.72, float(low.call(side * 0.72, z)) + 0.1, z), Vector3(0.3, 0.34, 0.94), "ancient_cut", Vector3(r.randfn(0, 1.5), r.randfn(0, 2), r.randfn(0, 2)), 4, 0.07)
		var ze := 0.4 + side * 3.4
		Stones.block(tm, Vector3(0, float(low.call(0, ze)) + 0.1, ze), Vector3(1.7, 0.34, 0.3), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 4, 0.07)
	J.sheet(tm, 8, 26, "earth", Vector3.UP, Vector2(1.3, 6.4), func(u: float, v: float) -> Vector3:
		var x := lerpf(-0.62, 0.62, u)
		var z := lerpf(-2.9, 3.7, v)
		return Vector3(x, float(low.call(x, z)) + 0.06 + 0.07 * sin(u * PI) * (1.0 + 0.6 * sin(v * 19.0)), z))
	for k in 13:
		var z := r.randf_range(-2.4, 3.2)
		var a := r.randf() * TAU
		var p := Vector3(r.randf_range(-0.2, 0.2), float(low.call(0, z)) + 0.17, z)
		var d := Vector3(cos(a) * 0.6, r.randf_range(-0.12, 0.12), sin(a)) * r.randf_range(0.22, 0.45)
		tm.tube([p - d, p, p + d], [0.05, 0.07, 0.035], "log", 7)
	# crossed timbers that carried the roof, carved to beasts where they cross; one pair whole, one fallen in
	var zc := -l * 0.5 + 0.9
	for sx: float in [-1.0, 1.0]:
		_blade(tm, low, sx, zc, 6.6, 1.0, 40 + int(sx))
	J.beam(tm, Vector3(-2.35, 3.7, zc), Vector3(2.35, 3.75, zc), 0.26, 0.2, "timber_old", 47)
	_blade(tm, low, -1.0, 1.9, 6.6, 0.62, 44)
	_blade(tm, low, 1.0, 1.9, 6.6, 0.3, 45)
	tm.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.BACK, 1.42), Vector3(2.3, float(low.call(2.3, 4.2)) + 0.28, 4.4)))
	Kit.limb(tm, [Vector3(0, -2.2, 0), Vector3(0.2, -0.6, 0), Vector3(0.1, 1.2, 0), Vector3(-0.5, 2.4, 0)], 0.19, 0.12, "timber_old", 46, 9, 0.08, 0.2)
	tm.pop()
	# two boards of stone: one still laid, one that broke when the roof came down
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var z := -2.1 + k * 2.15
			var whole := side < 0.0 or k == 0
			var y: float = low.call(side * 2.15, z)
			for e: float in [-0.75, 0.75]:
				if whole or e < 0.0:
					Stones.block(tm, Vector3(side * 2.15, y + 0.33, z + e), Vector3(0.62, 0.72, 0.3), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 4, 0.06)
			if whole:
				Stones.block(tm, Vector3(side * 2.15, y + 0.77, z), Vector3(0.98, 0.17, 2.12), "ancient_cut", Vector3(r.randfn(0, 0.5), 0, r.randfn(0, 0.5)), 7, 0.03)
				tm.add_shape(TownMesh.box_shape(Vector3(0.98, 0.86, 2.12)), Transform3D(Basis(), Vector3(side * 2.15, y + 0.43, z)), "stone")
			else:
				Stones.block(tm, Vector3(side * 2.2, y + 0.4, z + 0.1), Vector3(0.98, 0.17, 2.0), "ancient_cut", Vector3(24.0 if k == 1 else 14.0, 4, 6), 7, 0.05)
			# benches
			var bx := side * 3.15
			var yb: float = low.call(bx, z)
			if not (side > 0.0 and k == 2):
				Stones.block(tm, Vector3(bx, yb + 0.41, z), Vector3(0.42, 0.13, 1.9), "ancient_cut", Vector3(0, r.randfn(0, 1.5), r.randfn(0, 1)), 5, 0.05)
				for e: float in [-0.6, 0.6]:
					Stones.block(tm, Vector3(bx, yb + 0.16, z + e), Vector3(0.36, 0.38, 0.24), "ancient_cut", Vector3.ZERO, 3, 0.06)
				tm.add_shape(TownMesh.box_shape(Vector3(0.42, 0.48, 1.9)), Transform3D(Basis(), Vector3(bx, yb + 0.24, z)), "stone")
	# somebody still lays the places
	for k in 5:
		var z := -2.8 + k * 1.15
		var p := Vector3(-1.98, float(low.call(-2.15, z)) + 0.865, z)
		J.turned(tm, p, [Vector2(0, 0.01), Vector2(0.09, 0), Vector2(0.15, 0.02), Vector2(0.155, 0.03), Vector2(0.1, 0.018), Vector2(0, 0.022)], 16, "wood")
		J.turned(tm, p + Vector3(-0.28, 0, 0.12), [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.03, 0.02), Vector2(0.018, 0.05), Vector2(0.042, 0.09), Vector2(0.05, 0.15), Vector2(0.044, 0.15), Vector2(0.03, 0.08), Vector2(0, 0.075)], 12, "copper_old")
		if k == 2:
			tm.herb("pot", p + Vector3(-0.25, 0, -0.45), 0.7, 0.0, Color(0.95, 0.62, 0.72))
	# the high seat under the timbers, boars for arms
	var hy: float = low.call(0, -5.2)
	Stones.block(tm, Vector3(0, hy + 0.12, -5.1), Vector3(3.2, 0.34, 1.7), "ancient_cut", Vector3.ZERO, 6, 0.05)
	Stones.block(tm, Vector3(0, hy + 0.55, -5.2), Vector3(1.3, 0.56, 0.86), "ancient_cut", Vector3.ZERO, 5, 0.04)
	J.sheet(tm, 14, 12, "ancient_smooth", Vector3.BACK, Vector2(1.4, 1.9), func(u: float, v: float) -> Vector3:
		var x := lerpf(-0.66, 0.66, u)
		return Vector3(x, hy + 0.75 + v * (1.5 + 0.42 * cos(x * 2.3)), -5.48 - 0.16 * v + 0.05 * Giants._hump(x * x + pow(v - 0.62, 2.0) * 1.6 - 0.1, 0.04)))
	J.sheet(tm, 14, 4, "ancient_smooth", Vector3.FORWARD, Vector2(1.4, 1.9), func(u: float, v: float) -> Vector3:
		var x := lerpf(-0.7, 0.7, u)
		return Vector3(x, hy + 0.2 + v * (2.07 + 0.44 * cos(x * 2.3)), -5.72 - 0.1 * v))
	J.sheet(tm, 14, 2, "ancient_smooth", Vector3.UP, Vector2(1.4, 0.3), func(u: float, v: float) -> Vector3:
		var x := lerpf(-0.68, 0.68, u)
		return Vector3(x, hy + 2.26 + 0.43 * cos(x * 2.3), lerpf(-5.62, -5.83, v)))
	for sx: float in [-1.0, 1.0]:
		J.sheet(tm, 3, 8, "ancient_smooth", Vector3(sx, 0, 0), Vector2(0.3, 2.0), func(u: float, v: float) -> Vector3:
			return Vector3(sx * 0.68, hy + 0.5 + v * 1.76, lerpf(-5.45, -5.78, u) - 0.12 * v))
		Stones.block(tm, Vector3(sx * 0.76, hy + 0.98, -5.06), Vector3(0.24, 0.3, 0.9), "ancient_cut", Vector3.ZERO, 4, 0.05)
		_boar(tm, Vector3(sx * 0.76, hy + 1.06, -4.62), 0.34)
	tm.add_shape(TownMesh.box_shape(Vector3(1.6, 2.4, 1.0)), Transform3D(Basis(), Vector3(0, hy + 1.2, -5.4)), "stone")
	for e: Array in [[3.4, 5.2, "bush", 0.9], [-3.4, 5.4, "bells", 1.0], [4.9, -3.0, "meadow", 1.1], [-4.8, 1.0, "bush", 1.0], [4.8, 2.0, "daisy", 1.0], [-3.6, -5.8, "ivy", 1.6]]:
		tm.herb(e[2], Vector3(e[0], low.call(e[0], e[1]), e[1]), e[3], 0.0, Color(0.93, 0.92, 0.86))
	Kit.rubble(tm, low, Vector2(4.7, -4.6), 1.1, 7, 0.7, r.randi())
	Kit.rubble(tm, low, Vector2(-4.7, 5.0), 0.9, 6, 0.55, r.randi())


## Half a pair of crossed roof timbers. left: how much of its length still stands.
static func _blade(tm: TownMesh, low: Callable, sx: float, z: float, top: float, left: float, seed_value: int) -> void:
	var foot := Vector3(sx * 3.35, float(low.call(sx * 3.35, z)) - 0.25, z + sx * 0.12)
	var pts := []
	for k in 9:
		var t := k / 8.0 * left
		pts.append(foot + Vector3(-sx * (3.35 + 0.95) * pow(t, 1.55), (top + 0.6) * t, 0))
	Kit.limb(tm, pts, 0.24, lerpf(0.24, 0.15, left), "timber_old", seed_value, 10, 0.07, 0.15)
	tm.add_shape(TownMesh.cyl_shape(0.24, 3.0 * left + 0.4), Transform3D(Basis(), foot + Vector3(-sx * 0.15, 1.5 * left, 0)), "wood")
	Stones.block(tm, foot + Vector3(0, 0.22, 0), Vector3(0.78, 0.4, 0.74), "ancient_cut", Vector3(0, 8, 0), 4, 0.08)
	if left < 1.0:
		return
	# a dragon's neck and head at the crossing
	var end: Vector3 = pts[8]
	var out := Vector3(-sx, 0, 0)
	var neck := Kit.curve([end - Vector3(-sx * 0.2, 0.3, 0), end + out * 0.28 + Vector3(0, 0.42, 0), end + out * 0.34 + Vector3(0, 0.9, 0), end + out * 0.75 + Vector3(0, 1.1, 0), end + out * 1.2 + Vector3(0, 0.95, 0)], 5)
	var thick := []
	for k in neck.size():
		var t := float(k) / (neck.size() - 1)
		thick.append(lerpf(0.17, 0.12, t) * (1.0 + 0.35 * exp(-pow((t - 0.72) / 0.09, 2.0))) * (0.5 if k == neck.size() - 1 else 1.0))
	tm.tube(Array(neck), thick, "timber_old", 10)
	var brow := end + out * 0.68 + Vector3(0, 1.17, 0)
	tm.tube([brow + out * 0.42 + Vector3(0, -0.36, 0), brow + out * 0.1 + Vector3(0, -0.33, 0)], [0.035, 0.075], "timber_old", 7)      # the jaw, open
	for s: float in [-1.0, 1.0]:
		tm.tube([brow + Vector3(0, 0, s * 0.09), brow - out * 0.22 + Vector3(0, 0.16, s * 0.15), brow - out * 0.46 + Vector3(0, 0.12, s * 0.17)], [0.055, 0.04, 0.01], "timber_old", 7)
		tm.blob(brow + out * 0.1 + Vector3(0, -0.02, s * 0.12), Vector3(0.045, 0.045, 0.025), "ancient_dark", 8, 5)


static func _boar(tm: TownMesh, at: Vector3, s: float) -> void:
	J.sheet(tm, 16, 12, "ancient_smooth", Vector3.BACK, Vector2(0.8, 0.6), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var rad := lerpf(0.52, 0.24, smoothstep(0.1, 0.7, v)) * (1.0 if v < 0.93 else 0.7)
		return at + Vector3(cos(a) * rad * 0.8, sin(a) * rad - 0.1 * v + 0.3, v * 1.15 - 0.2) * s)
	tm.blob(at + Vector3(0, 0.2, 0.95) * s, Vector3(0.18, 0.17, 0.05) * s, "ancient_smooth", 10, 6)
	for sx: float in [-1.0, 1.0]:
		tm.tube([at + Vector3(sx * 0.2, 0.05, 0.6) * s, at + Vector3(sx * 0.36, 0.12, 0.72) * s, at + Vector3(sx * 0.36, 0.42, 0.66) * s], [0.07 * s, 0.06 * s, 0.01 * s], "ancient_slab", 6)
		tm.tube([at + Vector3(sx * 0.3, 0.6, 0.0) * s, at + Vector3(sx * 0.45, 1.05, -0.1) * s], [0.16 * s, 0.02 * s], "ancient_smooth", 6)


# ---------------------------------------------------------------- the house of books

static func _books(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var w := 8.4
	var l := 12.0
	_shell(tm, low, w, l, func(t: float) -> float: return 0.5 + 0.2 * sin(t * 12.0),
		func(t: float) -> float: return 0.7 + 1.3 * t + 0.25 * sin(t * 19.0), func(t: float) -> float: return 0.7 + 0.8 * t + 0.2 * sin(t * 11.0), r, 1.3)
	frame(tm, Vector3(0, float(low.call(0, l * 0.5)), l * 0.5), 0.0, 1.25, 2.3, r)
	flags(tm, low, Vector2(7.6, 11.2), 0.94, 0.78, r)
	# shelves of stone up the back wall, higher than a ladder; books of clay and slate still in them
	_shelf(tm, Vector3(-1.95, float(low.call(-1.95, -5.2)), -5.35), Basis(), 5, 6, r, [0, 0, 0, 1, 1])
	_shelf(tm, Vector3(1.55, float(low.call(1.55, -5.2)), -5.35), Basis(), 4, 6, r, [2, 1, 3, 5])
	# one that toppled against its neighbour, its books on the floor
	_shelf(tm, Vector3(3.15, float(low.call(3.2, -1.2)), -0.9), Basis(Vector3.UP, -PI / 2), 5, 3, r, [0, 0, 1, 0, 0])
	tm.push(Transform3D(Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, deg_to_rad(38)), Vector3(-3.35, float(low.call(-3.3, -1.0)) + 0.1, -0.9)))
	_shelf(tm, Vector3.ZERO, Basis(), 5, 4, r, [1, 0, 0, 0, 2], 0.35)
	tm.pop()
	for k in 26:
		var p := Vector3(-1.9 + r.randfn(0, 0.65), 0, -0.9 + r.randfn(0, 1.3))
		p.y = float(low.call(p.x, p.z)) + 0.13 + r.randf_range(0, 0.1)
		_book(tm, Transform3D(Basis.from_euler(Vector3(PI / 2 + r.randfn(0, 0.2), r.randf() * TAU, r.randfn(0, 0.2))), p), r)
	# reading desks: a slope of stone on a foot, a stone book open on each
	for k in 3:
		var z := 0.2 + k * 1.75
		for sx: float in [0.0, 1.0]:
			if k == 1 and sx > 0.0:
				continue
			var x := -0.55 + sx * 2.0
			var y: float = low.call(x, z)
			tm.push_at(Vector3(x, y, z), 180.0 + r.randfn(0, 3))
			Stones.block(tm, Vector3(0, 0.4, 0), Vector3(0.34, 0.86, 0.34), "ancient_cut", Vector3.ZERO, 5, 0.04)
			Stones.block(tm, Vector3(0, 0.05, 0), Vector3(0.62, 0.16, 0.56), "ancient_cut", Vector3.ZERO, 4, 0.05)
			tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28)), Vector3(0, 0.95, 0.02)))
			Stones.block(tm, Vector3.ZERO, Vector3(0.86, 0.1, 0.62), "ancient_cut", Vector3.ZERO, 6, 0.03)
			_open_book(tm, Vector3(0, 0.055, 0), 0.34, r)
			tm.pop()
			tm.add_shape(TownMesh.box_shape(Vector3(0.8, 1.05, 0.6)), Transform3D(Basis(), Vector3(0, 0.52, 0)), "stone")
			tm.pop()
			Stones.block(tm, Vector3(x, float(low.call(x, z + 0.72)) + 0.23, z + 0.72), Vector3(0.44, 0.46, 0.36), "ancient_cut", Vector3(0, r.randfn(0, 6), 0), 4, 0.06)
	# its keeper, on the end of a wall, not blinking
	_owl(tm, Transform3D(Basis(Vector3.UP, 0.25), Vector3(1.75, float(low.call(1.75, 6.0)) + 1.5, 6.0)), 0.95)
	Stones.courses(tm, Vector3(1.75, float(low.call(1.75, 6.0)) - 0.2, 6.0), Vector3(0.62, 1.35, 0.6), "ancient_cut", r, 0.4, 0.0, 3)
	Stones.block(tm, Vector3(1.75, float(low.call(1.75, 6.0)) + 1.32, 6.0), Vector3(0.7, 0.36, 0.66), "ancient_cut", Vector3(0, 6, 0), 4, 0.05)
	for e: Array in [[3.5, 4.6, "bush", 0.9], [-3.6, 4.8, "bells", 1.0], [-4.9, -2.0, "meadow", 1.1], [5.0, 1.0, "bush", 0.9], [0.4, -4.2, "daisy", 0.8]]:
		tm.herb(e[2], Vector3(e[0], low.call(e[0], e[1]), e[1]), e[3], 0.0, Color(0.62, 0.5, 0.86))
	tm.herb("ivy", Vector3(-3.3, float(low.call(-3.3, -4.9)) + 0.1, -4.93), 1.5)
	tm.herb("ivy", Vector3(2.6, float(low.call(2.6, -4.9)) + 0.1, -4.93), 1.3)
	Kit.rubble(tm, low, Vector2(3.6, -6.8), 1.0, 7, 0.6, r.randi())


## A case of stone pigeonholes, its foot at `at`, open to +Z. gone: how many holes are missing off the top of each column.
static func _shelf(tm: TownMesh, at: Vector3, turn: Basis, nx: int, ny: int, r: RandomNumberGenerator, gone: Array, full := 0.72) -> void:
	const W := 0.66
	const H := 0.56
	const D := 0.5
	tm.push(Transform3D(turn, at))
	var x0 := -nx * W * 0.5
	for i in nx + 1:
		var tall: int = ny - mini(gone[clampi(i - 1, 0, nx - 1)], gone[clampi(i, 0, nx - 1)])
		if tall > 0:
			var y := 0.0
			while y < tall * H - 0.01:
				var c := minf(H * 2.0, tall * H - y)
				Stones.block(tm, Vector3(x0 + i * W, 0.1 + y + c * 0.5, 0), Vector3(0.11, c - 0.006, D), "ancient_cut", Vector3(0, r.randfn(0, 0.6), 0), 4, 0.03)
				y += c
	for i in nx:
		var tall: int = ny - int(gone[i])
		for j in tall + 1:
			Stones.block(tm, Vector3(x0 + (i + 0.5) * W, 0.1 + j * H, 0.01), Vector3(W + 0.03, 0.085 if j else 0.2, D + 0.05), "ancient_cut", Vector3(r.randfn(0, 0.4), 0, r.randfn(0, 0.7)), 3, 0.03)
		for j in tall:
			tm.box(Vector3(x0 + (i + 0.5) * W, 0.1 + (j + 0.5) * H, -D * 0.5 + 0.03), Vector3(W, H, 0.05), "ancient_dark", Vector3.ZERO, false)
			var x := 0.09
			var kind := r.randi() % 4
			if kind == 3:      # scroll jars instead
				for q in 2:
					J.turned(tm, Vector3(x0 + i * W + 0.2 + q * 0.26, 0.15 + j * H, 0.02), [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.105, 0.12), Vector2(0.09, 0.24), Vector2(0.05, 0.29), Vector2(0.065, 0.33), Vector2(0.04, 0.33), Vector2(0, 0.3)], 12, "clay")
				continue
			while x < W - 0.14:
				var t := r.randf_range(0.045, 0.095)
				if r.randf() < full:
					var lean := r.randf_range(-0.16, -0.05) if r.randf() < 0.25 else 0.0
					_book(tm, Transform3D(Basis(Vector3.BACK, lean) * Basis.from_scale(Vector3(t / 0.07, r.randf_range(0.85, 1.12), 1.0)), Vector3(x0 + i * W + x + t * 0.5, 0.145 + j * H + 0.18, 0.05)), r)
				x += t + 0.012
	# walled up behind, stone on stone: without it the dark inside of the holes is what one sees from outside
	var back := J.dice(3100 + nx * 7 + ny + roundi(at.x * 10.0))      # dice of its own, so the books stay where they are
	for j in ny:
		var i := 0
		while i < nx:
			if ny - int(gone[i]) <= j:
				i += 1
				continue
			var first := i
			while i < nx and ny - int(gone[i]) > j:
				i += 1
			var x := x0 + first * W - 0.05
			var end := x0 + i * W + 0.05
			while x < end - 0.01:
				var long := back.randf_range(0.45, 1.05)
				if end - x - long < 0.35:
					long = end - x
				var foot := 0.1 + j * H if j else -0.05
				var tall := 0.1 + (j + 1) * H - foot
				Stones.block(tm, Vector3(x + long * 0.5, foot + tall * 0.5, -D * 0.5 - 0.06), Vector3(long - 0.008, tall - 0.008, 0.16 + back.randf_range(-0.02, 0.03)), "ancient_cut",
					Vector3(back.randfn(0, 0.4), back.randfn(0, 0.6), back.randfn(0, 0.4)), 3, 0.04)
				x += long
	tm.add_shape(TownMesh.box_shape(Vector3(nx * W, ny * H, D + 0.12)), Transform3D(Basis(), Vector3(0, ny * H * 0.5, -0.06)), "stone")
	tm.pop()


## A book of slate or clay, upright, back toward +Z, middle at the origin, 0.07 x 0.34 x 0.3.
static func _book(tm: TownMesh, at: Transform3D, r: RandomNumberGenerator) -> void:
	var mat: String = ["slate", "ancient_smooth", "clay", "ancient_slab", "slate"][r.randi() % 5]
	tm.push(at)
	tm.box(Vector3.ZERO, Vector3(0.07, 0.34, 0.28), mat, Vector3.ZERO, false)
	for y: float in [-0.1, 0.1]:
		tm.box(Vector3(0, y, 0.004), Vector3(0.074, 0.022, 0.284), "ancient_dark" if mat != "slate" else "ancient_smooth", Vector3.ZERO, false)
	tm.pop()


static func _open_book(tm: TownMesh, at: Vector3, s: float, r: RandomNumberGenerator) -> void:
	for sx: float in [-1.0, 1.0]:
		var page := func(x: float, z: float) -> Vector3: return at + Vector3(x * sx * s, 0.03 + 0.055 * sin(minf(x * 1.1, 1.0) * PI) * (1.0 - 0.3 * x), z * s * 0.72)
		J.sheet(tm, 10, 3, "ancient_smooth", Vector3.UP, Vector2(s, s * 1.4), func(u: float, v: float) -> Vector3: return page.call(u, v * 2.0 - 1.0))
		J.sheet(tm, 10, 1, "ancient_smooth", Vector3.BACK, Vector2(s, 0.08), func(u: float, v: float) -> Vector3:
			var p: Vector3 = page.call(u, 1.0)
			return Vector3(p.x, lerpf(at.y, p.y, v), p.z))
		J.sheet(tm, 10, 1, "ancient_smooth", Vector3.FORWARD, Vector2(s, 0.08), func(u: float, v: float) -> Vector3:
			var p: Vector3 = page.call(u, -1.0)
			return Vector3(p.x, lerpf(at.y, p.y, v), p.z))
		for k in 6:
			var z := -0.75 + k * 0.27
			var x := 0.16
			while x < 0.85:
				var l := r.randf_range(0.05, 0.16)
				var a: Vector3 = page.call(x, z)
				var b: Vector3 = page.call(minf(x + l, 0.88), z)
				tm.tube([a + Vector3(0, 0.002, 0), b + Vector3(0, 0.002, 0)], [0.005, 0.005], "ancient_dark", 3)
				x += l + 0.05


static func _owl(tm: TownMesh, at: Transform3D, s: float) -> void:
	tm.push(at * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO))
	J.sheet(tm, 26, 24, Giants.SKIN, Vector3.LEFT, Vector2(1.4, 1.0), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var y := v * 0.86
		var rad := 0.2 * pow(sin(clampf(v * 1.02 + 0.04, 0.0, 1.0) * PI), 0.42) * (1.0 + 0.12 * exp(-pow((v - 0.36) / 0.2, 2.0))) * (1.0 - 0.1 * exp(-pow((v - 0.63) / 0.05, 2.0)))
		var scale_ := 0.012 * absf(sin(y * 34.0 + absf(sin(a * 7.0)))) * smoothstep(0.62, 0.5, v)
		var disc := 0.05 * smoothstep(0.1, 0.05, Vector2(absf(sin(a) * rad) - 0.075, y - 0.655).length()) * maxf(cos(a), 0.0)
		return Vector3(sin(a) * (rad + scale_), y, cos(a) * (rad * 0.9 + scale_) + disc))
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.08, 0.76, 0.05), Vector3(sx * 0.13, 0.87, 0.03), Vector3(sx * 0.15, 0.95, 0.0)], [0.055, 0.035, 0.004], Giants.SKIN, 7)
		var ring := []
		var thick := []
		for k in 15:
			ring.append(Vector3(sx * 0.076 + cos(TAU * k / 14.0) * 0.062, 0.655 + sin(TAU * k / 14.0) * 0.062, 0.228 - 0.012 * absf(cos(TAU * k / 14.0))))
			thick.append(0.013)
		tm.tube(ring, thick, "ancient_smooth", 6)
		tm.blob(Vector3(sx * 0.076, 0.655, 0.213), Vector3(0.03, 0.03, 0.02), "ancient_dark", 10, 6)
		J.sheet(tm, 6, 10, Giants.SKIN, Vector3(sx, 0, 0), Vector2(0.3, 0.6), func(u: float, v: float) -> Vector3:      # wings
			var z := lerpf(-0.17, 0.1, u) * (1.0 - v * 0.75) - 0.12 * v
			return Vector3(sx * (0.215 - 0.05 * v + 0.012 * cos(u * 18.0)), 0.52 - v * 0.42, z), true)
		for k in 3:
			tm.tube([Vector3(sx * (0.06 + k * 0.032), 0.05, 0.14), Vector3(sx * (0.06 + k * 0.034), 0.0, 0.215)], [0.022, 0.012], "ancient_smooth", 6)
	tm.tube([Vector3(0, 0.655, 0.225), Vector3(0, 0.6, 0.25), Vector3(0, 0.565, 0.225)], [0.03, 0.022, 0.004], "ancient_slab", 7)
	tm.pop()


# ---------------------------------------------------------------- the baths

static func _baths(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var w := 9.0
	var l := 12.0
	_shell(tm, low, w, l, func(t: float) -> float: return 3.0 - 2.4 * pow(absf(t - 0.5) * 1.7, 2.0) + 0.2 * sin(t * 23.0),
		func(t: float) -> float: return 0.5 + 0.9 * t + 0.2 * sin(t * 15.0), func(t: float) -> float: return 0.65 + 0.2 * sin(t * 9.0), r, 1.4)
	var pc := Vector2(0, -1.4)
	var y := -9.0
	for q: Vector2 in [Vector2(-2.6, -4), Vector2(2.6, -4), Vector2(-2.6, 1.2), Vector2(2.6, 1.2), Vector2(0, -1.4)]:
		y = maxf(y, low.call(q.x, q.y))
	# an eight-sided pool: two steps up, a rolled lip, water green with standing
	for ring in 2:
		for k in 8:
			var a := TAU * (k + 0.5) / 8.0
			var d := 3.28 - ring * 0.42
			var side := 2.0 * d * tan(PI / 8.0)
			var parts := 3
			for q in parts:
				var x := ((q + 0.5) / parts - 0.5) * side
				var p := Basis(Vector3.UP, a) * Vector3(x, 0, d) + Vector3(pc.x, y, pc.y)
				var c := 0.42 + ring * 0.36
				if ring == 1 and k == 5 and q == 1:
					continue
				Stones.block(tm, Vector3(p.x, y - 0.22 + c * 0.5, p.z), Vector3(side / parts - 0.02, c + 0.1, 0.46), "ancient_cut", Vector3(r.randfn(0, 0.7), rad_to_deg(a) + r.randfn(0, 1), r.randfn(0, 0.9)), 4, 0.05)
		tm.add_shape(TownMesh.cyl_shape(3.45 - ring * 0.42, 0.44 + ring * 0.36), Transform3D(Basis(), Vector3(pc.x, y - 0.1 + (0.44 + ring * 0.36) * 0.5 - 0.1, pc.y)), "stone")
	var deep := y + 0.4
	tm.lathe(Vector3(pc.x, y - 0.35, pc.y), [Vector2(2.7, 0.7), Vector2(2.6, 0.3), Vector2(2.2, 0.22), Vector2(0, 0.2)], 8, "ancient_bed", Vector3.ZERO, false, 1.0, PI / 8.0)
	J.sheet(tm, 32, 4, "water", Vector3.UP, Vector2(1, 1), func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var d := lerpf(2.66, 0.0, v) / maxf(cos(wrapf(a, 0.0, PI / 4.0) - PI / 8.0), 0.9) * 0.98
		return Vector3(pc.x + sin(a) * d, deep, pc.y + cos(a) * d))
	for k in 6:
		var a := k * 1.1 + 0.4
		tm.herb("lily", Vector3(pc.x + sin(a) * r.randf_range(1.1, 2.1), deep, pc.y + cos(a) * r.randf_range(1.1, 2.1)), r.randf_range(0.7, 1.0), a, Color(0.95, 0.8, 0.86))
	# the spout: a lion in the back wall that has run dry to a dribble
	var zw := -l * 0.5 + 0.32
	var ly := float(low.call(0, zw)) + 1.65
	_lion(tm, Vector3(0, ly, zw), 0.62)
	Stones.block(tm, Vector3(0, ly - 1.02, zw + 0.24), Vector3(1.0, 0.24, 0.66), "ancient_cut", Vector3(5, 0, 0), 5, 0.05)
	tm.tube([Vector3(0, ly - 0.16, zw + 0.44), Vector3(0.0, ly - 0.36, zw + 0.55), Vector3(0.01, ly - 0.88, zw + 0.58)], [0.018, 0.022, 0.03], "water", 7)
	# four columns at its corners, two still up
	var head := maxf(low.call(-2.86, pc.y - 2.86), low.call(2.86, pc.y - 2.86)) + 3.1
	for k in 4:
		var a := PI / 4 + k * PI / 2
		var p := Vector3(pc.x + sin(a) * 4.05, 0, pc.y + cos(a) * 4.05)
		p.y = low.call(p.x, p.z)
		var tall: float = [1.1, head - p.y, head - p.y, 0.6][k]
		_shaft(tm, p, tall, 0.27, tall > 2.0, 900 + k)
	Stones.block(tm, Vector3(pc.x, head + 0.4 + 0.27 * 0.34 + 0.27 + 0.33, pc.y - 2.86), Vector3(6.4, 0.42, 0.56), "ancient_cut", Vector3(0, 0, 0.6), 9, 0.03)      # the beam they carry
	# how it was kept warm: a floor on little pillars, open at the broken corner
	var gx := 3.0
	var gz := 4.0
	var fy: float = low.call(gx, gz)
	for i in 5:
		for j in 4:
			var p := Vector3(1.35 + i * 0.62, 0, 2.75 + j * 0.62)
			p.y = low.call(p.x, p.z)
			var high := 6 if i + j > 2 else 1 + (i + j)
			for q in high:
				tm.box(Vector3(p.x + r.randfn(0, 0.006), p.y + 0.035 + q * 0.082, p.z + r.randfn(0, 0.006)), Vector3(0.23, 0.066, 0.23), "clay", Vector3(0, r.randfn(0, 3), 0), false)
	for i in 3:
		for j in 2:
			if i == 0 and j == 0:
				continue
			Stones.block(tm, Vector3(1.75 + i * 0.95 + 0.3, fy + 0.58, 3.25 + j * 0.95 + 0.2), Vector3(0.93, 0.12, 0.93), "ancient_cut", Vector3(r.randfn(0, 1), r.randfn(0, 1), r.randfn(0, 1)), 4, 0.05)
	Stones.block(tm, Vector3(1.5, fy + 0.3, 3.0), Vector3(0.93, 0.12, 0.93), "ancient_cut", Vector3(24, 14, -20), 4, 0.05)
	tm.add_shape(TownMesh.box_shape(Vector3(3.0, 0.64, 2.3)), Transform3D(Basis(), Vector3(2.75, fy + 0.32, 3.75)), "stone")
	flags(tm, low, Vector2(8.2, 11.2), 0.9, 0.7, r, func(x: float, z: float) -> bool: return Vector2(x, z - pc.y).length() < 3.7 or (x > 0.9 and z > 2.2 and z < 5.2))
	# a bench along the wall with hooks over it, and one towel
	for k in 3:
		var z := -3.4 + k * 1.5
		var bx := -w * 0.5 + 0.62
		var by: float = low.call(bx, z)
		Stones.block(tm, Vector3(bx, by + 0.42, z), Vector3(0.5, 0.13, 1.46), "ancient_cut", Vector3(0, r.randfn(0, 1), 0), 5, 0.05)
		Stones.block(tm, Vector3(bx, by + 0.17, z), Vector3(0.4, 0.4, 0.3), "ancient_cut", Vector3.ZERO, 3, 0.05)
	J.cloth(tm, 8, 10, "cloth_cream", 5, Vector2(0.5, 1.0), func(u: float, v: float) -> Vector3:
		var x := -w * 0.5 + 0.62
		var z := -3.3 + u * 0.5
		var top := float(low.call(x, -3.0)) + 0.5
		return Vector3(x - 0.2 + minf(v * 0.9, 0.47) + 0.015 * sin(u * 14.0), top - maxf(v - 0.5, 0.0) * 0.8 + 0.01 * sin(u * 9.0), z))
	for e: Array in [[-3.9, 4.6, "bush", 0.9], [-1.4, 5.2, "bells", 0.9], [5.2, -2.0, "reeds", 0.7], [-3.6, 2.6, "iris", 0.9]]:
		tm.herb(e[2], Vector3(e[0], low.call(e[0], e[1]), e[1]), e[3], 0.0, Color(0.52, 0.62, 0.92))
	tm.herb("ivy", Vector3(2.4, float(low.call(2.4, zw)) + 0.1, zw + 0.04), 1.4)
	Kit.rubble(tm, low, Vector2(5.0, 5.4), 1.0, 7, 0.6, r.randi())


## A smooth column of three drums, with a plain moulded head if it is whole.
static func _shaft(tm: TownMesh, at: Vector3, tall: float, rad: float, whole: bool, seed_value: int) -> void:
	var r := J.dice(seed_value)
	Stones.block(tm, at + Vector3(0, 0.1, 0), Vector3(rad * 3.0, 0.34, rad * 3.0), "ancient_cut", Vector3(0, r.randfn(0, 3), 0), 4, 0.05)
	J.turned(tm, at + Vector3(0, 0.26, 0), [Vector2(rad * 1.35, 0), Vector2(rad * 1.42, 0.07), Vector2(rad * 1.3, 0.14), Vector2(rad * 1.1, 0.17), Vector2(rad * 1.05, 0.22)], 18, "ancient_smooth")
	var y := 0.46
	var end := tall + 0.4
	while y < end - 0.05:
		var c := minf(r.randf_range(0.85, 1.2), end - y)
		var last := y + c >= end - 0.05 and not whole
		var lean := r.randf() * TAU
		J.sheet(tm, 20, 6, "ancient_smooth", Vector3.LEFT, Vector2(TAU * rad, c), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var hh := c - 0.012 - (0.32 * (0.5 + 0.5 * cos(a - lean)) + 0.05 * sin(a * 5.0) if last else 0.0)
			var bevel := 0.02 * (smoothstep(0.1, 0.0, v) + smoothstep(0.9, 1.0, v))
			return at + Vector3(sin(a) * (rad * (1.0 - 0.03 * y) - bevel), y + v * hh, cos(a) * (rad * (1.0 - 0.03 * y) - bevel)))
		if last:
			J.sheet(tm, 20, 3, "ancient_smooth", Vector3.UP, Vector2(rad, rad), func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var hh := c - 0.012 - (0.32 * (0.5 + 0.5 * cos(a - lean) * (1.0 - v)) + 0.05 * sin(a * 5.0) * (1.0 - v))
				return at + Vector3(sin(a) * rad * (1.0 - v) * 0.93, y + hh, cos(a) * rad * (1.0 - v) * 0.93))
		y += c
	if whole:
		J.turned(tm, at + Vector3(0, y, 0), [Vector2(rad * 0.95, 0), Vector2(rad * 1.08, 0.04), Vector2(rad * 0.98, 0.09), Vector2(rad * 1.15, 0.2), Vector2(rad * 1.5, 0.3), Vector2(rad * 1.55, 0.34)], 18, "ancient_smooth")
		Stones.block(tm, at + Vector3(0, y + 0.42, 0), Vector3(rad * 3.3, 0.18, rad * 3.3), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 4, 0.04)
	tm.add_shape(TownMesh.cyl_shape(rad * 1.2, tall + 0.4), Transform3D(Basis(), at + Vector3(0, tall * 0.5 + 0.2, 0)), "stone")


static func _lion(tm: TownMesh, at: Vector3, s: float) -> void:
	J.turned_flat(tm, at + Vector3(0, 0, -0.06), 0.98 * s, 0.16, "ancient_smooth")
	for k in 17:      # the mane
		var a := TAU * k / 17.0
		var d := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0) * (0.12 if k % 2 else -0.12)
		Giants.lock(tm, [at + (d * 0.4 + Vector3(0, 0, 0.26)) * s, at + (d * 0.66 + side + Vector3(0, 0, 0.3)) * s, at + (d * 0.9 - side + Vector3(0, 0, 0.12)) * s], 0.13 * s, 500 + k, 0.3)
	J.sheet(tm, 30, 20, Giants.SKIN, Vector3.BACK, Vector2(1.6, 1.0) * s, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var d := v
		var x := cos(a) * d * 0.5
		var y := sin(a) * d * 0.54
		var ax := absf(x)
		var z := 0.34 * sqrt(maxf(0.0, 1.0 - d * d)) + 0.08
		z += 0.2 * Giants._hump(x, 0.17) * Giants._hump(y + 0.12, 0.15)                 # muzzle
		z += 0.09 * Giants._hump(x, 0.07) * smoothstep(-0.12, 0.0, y) * smoothstep(0.34, 0.1, y)
		z += 0.08 * Giants._hump(ax - 0.17, 0.1) * Giants._hump(y - 0.2 + 0.2 * (0.17 - ax), 0.05)      # brow
		z -= 0.1 * Giants._hump(ax - 0.17, 0.06) * Giants._hump(y - 0.09, 0.045)
		z -= 0.3 * Giants._in(Vector2(x * 0.8, (y + 0.27) * 1.25).length(), 0.07, 0.03)               # the mouth
		z += 0.07 * Giants._hump(x, 0.09) * Giants._hump(y + 0.42, 0.05)
		return at + Vector3(x, y, z) * s)
	for sx: float in [-1.0, 1.0]:
		tm.blob(at + Vector3(sx * 0.4, 0.46, 0.28) * s, Vector3(0.12, 0.13, 0.07) * s, Giants.SKIN, 10, 6)


# ---------------------------------------------------------------- the home with its hearth

static func _hearth(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var w := 6.4
	var l := 7.6
	_shell(tm, low, w, l, func(t: float) -> float: return 1.5 + 1.3 * exp(-pow((t - 0.5) / 0.3, 2.0)) + 0.15 * sin(t * 19.0),
		func(t: float) -> float: return 0.5 + 1.0 * t * t + 0.2 * sin(t * 13.0), func(t: float) -> float: return 0.75 + 0.9 * smoothstep(0.35, 0.5, t) * smoothstep(0.8, 0.6, t) + 0.15 * sin(t * 11.0), r, 1.05)
	frame(tm, Vector3(0, float(low.call(0, l * 0.5)), l * 0.5), 0.0, 1.0, 2.05, r)
	flags(tm, low, Vector2(5.6, 6.6), 0.88, 0.75, r)
	# the chimney stands when everything else has gone
	var y: float = float(low.call(0, -3.2)) - 0.1
	var z := -l * 0.5 + 0.62
	for sx: float in [-1.0, 1.0]:
		Stones.courses(tm, Vector3(sx * 0.98, y, z), Vector3(0.5, 1.4, 1.0), "ancient_cut", r, 0.42, 0.0, 3)
	Stones.block(tm, Vector3(0, y + 1.56, z + 0.04), Vector3(2.7, 0.34, 1.12), "ancient_cut", Vector3(0, 0, 0.6), 8, 0.05)
	var yy := y + 1.73
	var n := 0
	while yy < y + 5.0:
		var t := (yy - y - 1.73) / 3.3
		var c := r.randf_range(0.3, 0.42)
		var ww := lerpf(2.2, 1.12, smoothstep(0.0, 0.42, t))
		var dd := lerpf(1.0, 0.8, smoothstep(0.0, 0.42, t))
		for q in 2:
			var split := 0.42 if n % 2 else 0.58
			var a := -ww * 0.5 if q == 0 else -ww * 0.5 + ww * split
			var b := -ww * 0.5 + ww * split if q == 0 else ww * 0.5
			if yy > y + 4.6 and q == 0:
				continue
			Stones.block(tm, Vector3((a + b) * 0.5, yy + c * 0.5, z - 0.1), Vector3(b - a - 0.012, c - 0.012, dd), "ancient_cut", Vector3(r.randfn(0, 0.8), r.randfn(0, 1), r.randfn(0, 0.8)), 4, 0.06)
		yy += c
		n += 1
	tm.add_shape(TownMesh.box_shape(Vector3(2.4, 5.0, 1.0)), Transform3D(Basis(), Vector3(0, y + 2.5, z)), "stone")
	tm.box(Vector3(0, y + 0.8, z - 0.42), Vector3(1.6, 1.5, 0.12), "coal", Vector3.ZERO, false)
	Stones.block(tm, Vector3(0, y + 0.08, z + 0.6), Vector3(2.3, 0.22, 0.75), "ancient_cut", Vector3(1, 0, 0), 6, 0.06)
	# a pot on its hook, and a swept hearth with kindling laid
	tm.tube([Vector3(0.0, y + 1.42, z), Vector3(0.0, y + 0.95, z), Vector3(0.05, y + 0.88, z), Vector3(0.0, y + 0.84, z)], [0.014, 0.014, 0.012, 0.01], "iron_rust", 6)
	J.turned(tm, Vector3(0, y + 0.44, z), [Vector2(0, 0), Vector2(0.13, 0.01), Vector2(0.21, 0.1), Vector2(0.22, 0.2), Vector2(0.17, 0.29), Vector2(0.2, 0.32), Vector2(0.18, 0.33), Vector2(0.14, 0.28), Vector2(0, 0.24)], 18, "iron")
	tm.tube([Vector3(-0.19, y + 0.75, z), Vector3(-0.12, y + 0.86, z), Vector3(0, y + 0.9, z), Vector3(0.12, y + 0.86, z), Vector3(0.19, y + 0.75, z)], [0.011, 0.011, 0.012, 0.011, 0.011], "iron", 6)
	for k in 7:
		var a := TAU * k / 7.0
		tm.tube([Vector3(cos(a) * 0.3, y + 0.21, z + sin(a) * 0.24), Vector3(cos(a) * 0.03, y + 0.38, z + sin(a) * 0.03)], [0.026, 0.016], "log", 6)
	# on the shelf: what the family left, in order of size
	for k in 5:
		var x := -0.95 + k * 0.44
		J.turned(tm, Vector3(x, y + 1.74, z + 0.42), [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.085, 0.07), Vector2(0.075, 0.15), Vector2(0.045, 0.2), Vector2(0.055, 0.22), Vector2(0, 0.2)].map(func(q: Vector2) -> Vector2: return q * (1.25 - k * 0.17)), 14, "clay")
	# a stone bed in the corner, a table, two seats and a smaller one
	var bx := -1.95
	var bz := -1.4
	var by: float = low.call(bx, bz)
	Stones.block(tm, Vector3(bx + 0.62, by + 0.2, bz), Vector3(0.16, 0.46, 2.1), "ancient_cut", Vector3.ZERO, 6, 0.05)
	Stones.block(tm, Vector3(bx, by + 0.28, bz + 1.05), Vector3(1.36, 0.62, 0.16), "ancient_cut", Vector3.ZERO, 5, 0.05)
	Stones.block(tm, Vector3(bx - 0.05, by + 0.12, bz), Vector3(1.2, 0.3, 2.0), "ancient_cut", Vector3.ZERO, 5, 0.03)
	J.cushion(tm, Vector3(bx - 0.05, by + 0.34, bz), Vector3(1.12, 0.2, 1.95), "straw", 5, 0.25)
	var ty: float = low.call(1.25, 0.6)
	J.turned(tm, Vector3(1.25, ty, 0.6), [Vector2(0.3, 0), Vector2(0.24, 0.2), Vector2(0.2, 0.5), Vector2(0.3, 0.64)], 14, "ancient_smooth")
	J.turned(tm, Vector3(1.25, ty + 0.62, 0.6), [Vector2(0, 0), Vector2(0.6, 0), Vector2(0.64, 0.05), Vector2(0.62, 0.11), Vector2(0, 0.115)], 20, "ancient_smooth")
	tm.add_shape(TownMesh.cyl_shape(0.6, 0.74), Transform3D(Basis(), Vector3(1.25, ty + 0.37, 0.6)), "stone")
	for e: Array in [[0.35, 0.9, 0.42], [2.1, 0.1, 0.42], [1.35, 1.6, 0.27]]:
		Stones.block(tm, Vector3(e[0], float(low.call(e[0], e[1])) + e[2] * 0.5, e[1]), Vector3(0.42, e[2], 0.4) * (1.0 if e[2] > 0.3 else 0.8), "ancient_cut", Vector3(0, r.randf() * 90.0, 0), 4, 0.08)
	J.turned(tm, Vector3(1.3, ty + 0.735, 0.55), [Vector2(0, 0.0), Vector2(0.06, 0), Vector2(0.12, 0.06), Vector2(0.125, 0.09), Vector2(0.1, 0.06), Vector2(0, 0.04)], 14, "clay")
	# notches up the doorpost: how tall somebody was, year after year
	var jx := -0.5
	var jy: float = low.call(0, l * 0.5)
	for k in 9:
		tm.box(Vector3(jx - 0.002, jy + 0.72 + k * 0.095 - k * k * 0.0035, l * 0.5 - 0.1), Vector3(0.014, 0.016, 0.16 + 0.07 * (k % 2)), "ancient_dark", Vector3.ZERO, false)
	for e: Array in [[2.5, -2.4, "bush", 0.8], [-2.4, 2.6, "bells", 1.0], [3.9, 1.0, "meadow", 1.1], [-3.9, -1.0, "spikes", 1.0], [0.9, 4.6, "daisy", 1.0], [-1.0, 4.6, "daisy", 0.9]]:
		tm.herb(e[2], Vector3(e[0], low.call(e[0], e[1]), e[1]), e[3], 0.0, Color(0.95, 0.62, 0.72))
	Kit.rubble(tm, low, Vector2(3.9, -3.4), 0.9, 6, 0.55, r.randi())


# ---------------------------------------------------------------- the home a tree moved into

static func _tree_house(tm: TownMesh, low: Callable, r: RandomNumberGenerator) -> void:
	var w := 6.8
	var l := 7.4
	_shell(tm, low, w, l, func(t: float) -> float: return 5.0 - 6.6 * absf(t - 0.5) - 0.5 * smoothstep(0.6, 0.9, t) + 0.12 * sin(t * 31.0),
		func(t: float) -> float: return 0.6 + 1.4 * t * t + 0.2 * sin(t * 16.0), func(t: float) -> float: return 0.7 + 0.25 * sin(t * 10.0), r, 1.05,
		[[1.35, 2.35, 0.95, 2.1], [4.4, 5.4, 0.95, 2.1], [2.95, 3.75, 3.0, 3.95]])
	var zb := -l * 0.5
	var yb := 99.0
	for k in 9:
		yb = minf(yb, low.call(lerpf(-w, w, k / 8.0) * 0.5, zb))
	for e: Array in [[1.85, 0.95, 0.74, 1.1], [4.9, 0.95, 0.74, 1.1], [3.35, 3.0, 0.55, 0.88]]:
		frame(tm, Vector3(-w * 0.5 + e[0], yb + e[1] + 0.03, zb), 0.0, e[2], e[3], r, true)
	frame(tm, Vector3(0, float(low.call(0, l * 0.5)), l * 0.5), 0.0, 1.0, 2.05, r)
	flags(tm, low, Vector2(6.0, 6.6), 0.9, 0.62, r, func(x: float, z: float) -> bool: return Vector2(x - 0.7, z + 0.7).length() < 1.5)
	# it came up through the floor, thickened, and went out by the roof
	var o := Vector3(0.7, float(low.call(0.7, -0.7)) - 0.15, -0.7)
	TownProps.tree(tm, o + Vector3(0, 0.1, 0), r, "blossom", 1.05)
	# roots over the flags and through the wall
	for k in 8:
		var a := TAU * k / 8.0 + 0.3
		var pts := []
		var long := r.randf_range(1.5, 2.8)
		for q in 5:
			var t := q / 4.0
			var p := Vector2(o.x, o.z) + Vector2.from_angle(a + 0.35 * sin(t * 4.0 + k)) * (0.42 + long * t)
			pts.append(Vector3(p.x, float(low.call(p.x, p.y)) + lerpf(0.34, -0.06, t) + 0.06 * sin(t * 9.0 + k), p.y))
		Kit.limb(tm, pts, 0.17, 0.05, "bark", 100 + k, 8, 0.14, 0.5)
	# children have found it: a board on two stones, and a kingdom of small things set out in the window
	J.plank(tm, Vector3(-1.75, float(low.call(-1.75, -0.4)) + 0.42, -0.4), Vector3(0.34, 0.05, 1.7), "wood", 7)
	for z: float in [-1.0, 0.2]:
		Stones.block(tm, Vector3(-1.75, float(low.call(-1.75, z)) + 0.18, z), Vector3(0.36, 0.42, 0.3), "ancient_cut", Vector3(0, r.randfn(0, 8), 0), 4, 0.08)
	for k in 6:
		var x := -w * 0.5 + 1.55 + k * 0.12
		J.turned(tm, Vector3(x, yb + 1.0, zb + 0.24 + 0.03 * (k % 2)), [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.018, 0.05), Vector2(0.024, 0.075), Vector2(0.014, 0.11), Vector2(0, 0.115)].map(func(q: Vector2) -> Vector2: return q * (1.5 if k == 2 else 1.0)), 8, ["wood", "clay", "bone", "wood_dark", "clay", "bone"][k])
	for e: Array in [[-2.6, 2.6, "bells", 1.0], [2.7, 2.4, "daisy", 1.0], [-2.7, -2.9, "bush", 0.9], [4.2, 0.0, "meadow", 1.1], [-4.1, 1.0, "bush", 0.9], [1.2, 4.5, "flowers", 1.0], [2.2, 0.6, "daisy", 0.8], [-0.9, 0.6, "daisy", 0.7]]:
		tm.herb(e[2], Vector3(e[0], low.call(e[0], e[1]), e[1]), e[3], 0.0, Color(0.93, 0.92, 0.86))
	tm.herb("ivy", Vector3(-2.2, yb + 0.1, zb + 0.3), 1.6)
	Kit.rubble(tm, low, Vector2(3.9, -4.3), 1.0, 7, 0.6, r.randi())
