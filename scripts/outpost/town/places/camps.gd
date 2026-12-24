extends RefCounted
## The two camps at the edges of town, of two peoples who never camp the same way. East: the road folk, who live
## in painted wagons and hang their whole life between them. West: the herders from the high snow, with round felt
## houses, racks of fish, and a pole on which every winter they lived through has its own beast.
## The fire in the middle, its smoke and the board are TownBuilder's; six metres round it stay open.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Art := preload("res://scripts/outpost/town/street_art.gd")
const Details := preload("res://scripts/outpost/town/town_details.gd")
const TownFx := preload("res://scripts/outpost/town/town_fx.gd")
const EAST := Vector2(205, -100)
const WEST := Vector2(-205, -100)


static func draw(tm: TownMesh, h: Callable) -> void:
	tm.push_at(Kit.on(h, EAST.x, EAST.y))
	_road_folk(tm)
	tm.pop()
	tm.push_at(Kit.on(h, WEST.x, WEST.y))
	_herders(tm)
	tm.pop()


static func finish(root: Node3D, h: Callable) -> void:
	TownFx.light(root, Kit.on(h, EAST.x - 4.2, EAST.y - 7.2, 2.4), Color(1, 0.7, 0.38), 1.2, 7)
	TownFx.light(root, Kit.on(h, WEST.x + 4.6, WEST.y - 6.0, 1.7), Color(1, 0.62, 0.3), 1.3, 6)


# ---------------------------------------------------------------- east: the road folk

static func _road_folk(tm: TownMesh) -> void:
	var r := J.dice(8100)
	_wagon(tm, Vector3(-6.4, 0, -6.2), 38.0, "boards_red", "cloth_moss", 8110, false)
	_wagon(tm, Vector3(4.6, 0, -8.2), 104.0, "boards_blue", "cloth_oat", 8130, true)
	_wagon(tm, Vector3(8.9, 0, 0.9), 6.0 + 180.0, "boards_green", "cloth_rust", 8150, false)
	_patch_awning(tm, Vector3(-2.9, 0, -8.9), r)
	# washing between the wagon and a pole, music under it
	var a := Vector3(7.2, 2.75, -5.6)
	var b := Vector3(9.6, 2.55, -1.6)
	Stall.pole(tm, Vector3(7.2, -0.3, -5.6), a + Vector3(0, 0.15, 0), 0.06, 0.045, r, "timber_old", 1.6)
	Kit.rope(tm, a, b, 0.16)
	for k in 4:
		var t0 := 0.12 + k * 0.21
		var wide: float = [0.17, 0.12, 0.15, 0.1][k]
		var long: float = [1.15, 0.6, 0.95, 0.45][k]
		J.cloth(tm, 6, 7, ["cloth_oat", "cloth_rust", "cloth_slate", "cloth_wine"][k], [4, 0, 1, 2][k], Vector2(a.distance_to(b) * wide, long), func(u: float, v: float) -> Vector3:
			var t := t0 + u * wide
			return a.lerp(b, t) + Vector3(0.12 * sin(u * 7.0 + k) * v + 0.16 * v * v, -0.64 * t * (1.0 - t) - long * v, 0.05 * sin(u * 9.0 + k) * v))
	# rugs and cushions on the ground by the fire, and what was being played
	F.rug(tm, Vector3(-3.7, 0.02, 0.9), Vector2(2.6, 1.7), "woven_red", 74.0)
	F.rug(tm, Vector3(-3.1, 0.035, -1.5), Vector2(1.9, 1.3), "woven_blue", 122.0)
	for e: Array in [[Vector3(-4.3, 0.13, 1.6), "cloth_wine", 20.0], [Vector3(-4.4, 0.13, 0.1), "cloth_slate", 75.0], [Vector3(-3.7, 0.14, -2.0), "cloth_rust", 130.0], [Vector3(-3.4, 0.13, 1.9), "cloth_moss", 10.0]]:
		tm.push_at(e[0], e[2])
		J.cushion(tm, Vector3.ZERO, Vector3(0.58, 0.2, 0.52), e[1], int(e[2]), 0.4, 12, 6)
		tm.pop()
	W.lute(tm, Vector3(-4.55, 0.06, 0.85), 95, 38.0)
	W.dice_game(tm, Vector3(-3.25, 0.05, 0.75), r)
	_kettle_irons(tm, r)
	# the road folk's own sign: a wheel up on a pole, with a ribbon for every town
	var foot := Vector3(-9.6, 0, 1.6)
	Stall.pole(tm, foot + Vector3(0, -0.4, 0), foot + Vector3(0.12, 5.2, 0.05), 0.1, 0.07, r, "timber_old", 1.2)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2 - 0.12), foot + Vector3(0.12, 5.2, 0.05)))
	Stall.wheel(tm, Vector3.ZERO, 0.8, r)
	tm.pop()
	for k in 13:
		var q := TAU * k / 13.0
		var top := foot + Vector3(0.12 + cos(q) * 0.76, 5.2 + 0.09 * sin(q), 0.05 + sin(q) * 0.76)
		var long := r.randf_range(0.9, 2.1)
		J.cloth(tm, 2, 7, ["cloth_rust", "cloth_slate", "cloth_oat", "cloth_wine", "cloth_moss"][k % 5], 0, Vector2(0.16, long), func(u: float, v: float) -> Vector3:
			return top + Vector3((u - 0.5) * 0.16 + 0.45 * v * v, -long * v + 0.2 * v * v, 0.12 * sin(v * 5.0 + k) + 0.3 * v * v), "lrb")
	tm.add_shape(TownMesh.cyl_shape(0.12, 5.0), Transform3D(Basis(), foot + Vector3(0, 2.5, 0)), "timber")
	# a horse block, a bucket, hens' coop, all the things that have no place in a wagon
	W.bucket(tm, Vector3(6.6, 0, 3.0))
	W.wheelbarrow(tm, Vector3(-9.0, 0, -2.2), 70)
	Details.crates(tm, Vector3(1.5, 0, -9.8), r)
	_coop(tm, Vector3(7.0, 0, 5.4), -48.0)
	F.stool(tm, Vector3(-1.9, 0, -6.6))
	for e: Array in [[-7.4, 5.6, "daisy"], [-8.6, 4.6, "bush"], [10.6, -3.6, "bells"], [2.4, -11.2, "spikes"], [-10.4, -6.4, "bush"], [8.8, 7.0, "daisy"]]:
		tm.herb(e[2], Vector3(e[0], 0, e[1]), r.randf_range(0.9, 1.3), r.randf() * TAU, Color(0.92, 0.82, 0.6))


## A house on wheels, long along X, its door and steps at +X. `ledge`: shingled with a raised light along the
## ridge; else bowed canvas.
static func _wagon(tm: TownMesh, at: Vector3, yaw: float, boards: String, dye: String, seed_value: int, ledge: bool) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	var half := 1.95
	var fl := 0.98
	var eave := 2.7
	var wide := func(y: float) -> float: return lerpf(0.86, 1.12, clampf((y - fl) / (eave - fl), 0.0, 1.0))
	# frame and wheels, the hind ones as high as a child
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(-half - 0.25, fl - 0.12, s * 0.62), Vector3(half + 0.75, fl - 0.12, s * 0.62), 0.13, 0.16, "timber_old", seed_value + int(s), {"arris": 0.02})
		Stall.wheel(tm, Vector3(-1.2, 0.72, s * 1.02), 0.72, r)
		Stall.wheel(tm, Vector3(1.25, 0.56, s * 1.0), 0.56, r)
		for x: float in [-1.75, -0.62]:      # chocks
			tm.hewn(Vector3(x, 0.08, s * 1.02), Vector3(0.3, 0.16, 0.2), "timber_old", Vector3(0, 0, 22 if x < -1.0 else -22), false)
	J.beam(tm, Vector3(-1.2, 0.72, -1.05), Vector3(-1.2, 0.72, 1.05), 0.11, 0.11, "timber_old", seed_value + 3, {"arris": 0.02})
	J.beam(tm, Vector3(1.25, 0.56, -1.05), Vector3(1.25, 0.56, 1.05), 0.11, 0.11, "timber_old", seed_value + 4, {"arris": 0.02})
	J.beam(tm, Vector3(1.25, 0.56, 0), Vector3(1.25, 0.95, 0), 0.24, 0.24, "timber_old", seed_value + 5, {"arris": 0.02})
	# floor, corner posts, boards
	J.plank(tm, Vector3(0, fl - 0.02, 0), Vector3(half * 2 + 0.1, 0.07, 1.8), "timber_old", seed_value + 6, {"arris": 0.014})
	for sx: float in [-1.0, 1.0]:
		for s: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx * half, fl - 0.05, s * wide.call(fl)), Vector3(sx * half, eave + 0.02, s * wide.call(eave)), 0.11, 0.11, "timber_old", seed_value + 8 + int(sx * 2 + s), {"arris": 0.02})
	var n := 13
	for s: float in [-1.0, 1.0]:
		for k in n:
			var x := lerpf(-half, half, (k + 0.5) / n)
			var win := k in ([4, 5, 7, 8] if s > 0.0 else [6, 7])
			for part: Vector2 in ([Vector2(fl, 1.62), Vector2(2.36, eave)] if win else [Vector2(fl, eave)]):
				J.beam(tm, Vector3(x, part.x, s * (wide.call(part.x) as float)), Vector3(x, part.y, s * (wide.call(part.y) as float)), half * 2 / n - 0.008, 0.04, boards, seed_value + 20 + k, {"arris": 0.008, "rough": 0.004, "up": Vector3(0, 0, s)})
		for y: float in [fl + 0.03, eave - 0.02]:
			J.beam(tm, Vector3(-half - 0.05, y, s * (wide.call(y) + 0.03)), Vector3(half + 0.05, y, s * (wide.call(y) + 0.03)), 0.1, 0.07, "paint_ochre", seed_value + 40, {"arris": 0.014})
		# windows with their painted shutters thrown back
		for x: float in ([-0.45, 0.45] if s > 0.0 else [0.15]):
			var z: float = s * (wide.call(2.0) as float)
			tm.push_at(Vector3(x, 1.99, z), 0.0 if s > 0.0 else 180.0, Vector3(6.0, 0, 0))
			tm.box(Vector3(0, 0, -0.03), Vector3(0.56, 0.74, 0.03), "pane", Vector3.ZERO, false)
			for e: Array in [[Vector3(0, 0.39, 0.03), Vector3(0.72, 0.07, 0.07)], [Vector3(0, -0.39, 0.05), Vector3(0.76, 0.07, 0.13)], [Vector3(-0.31, 0, 0.03), Vector3(0.06, 0.8, 0.07)], [Vector3(0.31, 0, 0.03), Vector3(0.06, 0.8, 0.07)], [Vector3(0, 0, 0.0), Vector3(0.03, 0.74, 0.03)], [Vector3(0, 0.05, 0.0), Vector3(0.56, 0.03, 0.03)]]:
				J.plank(tm, e[0], e[1], "paint_cream", seed_value + 50, {"arris": 0.008, "rough": 0.003})
			tm.pop()
	# the ends: a stove end, and a door end with a little porch
	for k in 9:
		var t := (k + 0.5) / 9.0 * 2.0 - 1.0
		var top := eave + 0.72 * sqrt(maxf(1.0 - t * t, 0.0)) * 0.94
		J.beam(tm, Vector3(-half, fl, t * (wide.call(fl) as float)), Vector3(-half, top, t * (wide.call(eave) as float)), 0.235, 0.04, boards, seed_value + 60 + k, {"arris": 0.008, "rough": 0.004, "up": Vector3.LEFT})
		if absf(t) > 0.4:
			J.beam(tm, Vector3(half, fl, t * (wide.call(fl) as float)), Vector3(half, top, t * (wide.call(eave) as float)), 0.235, 0.04, boards, seed_value + 70 + k, {"arris": 0.008, "rough": 0.004, "up": Vector3.RIGHT})
		else:
			J.beam(tm, Vector3(half, 2.86, t * 1.1), Vector3(half, top, t * (wide.call(eave) as float)), 0.235, 0.04, boards, seed_value + 70 + k, {"arris": 0.008, "rough": 0.004, "up": Vector3.RIGHT})
	tm.box(Vector3(half - 0.12, 1.9, 0), Vector3(0.05, 1.9, 0.9), "ancient_dark", Vector3.ZERO, false)
	tm.box(Vector3(half - 0.08, 2.35, 0.1), Vector3(0.05, 0.5, 0.5), "pane", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:      # its two half-doors, the lower shut, the upper open to the talk outside
		if s < 0.0:
			for k in 4:
				J.plank(tm, Vector3(half, fl + 0.46, (k - 1.5) * 0.2), Vector3(0.05, 0.9, 0.19), "paint_cream", seed_value + 80 + k, {"arris": 0.01})
			J.plank(tm, Vector3(half + 0.035, fl + 0.46, 0), Vector3(0.03, 0.09, 0.78), "paint_ochre", seed_value + 85, {"arris": 0.008})
		else:
			tm.push_at(Vector3(half + 0.02, fl + 1.4, -0.42), -112.0)
			for k in 4:
				J.plank(tm, Vector3(0, 0, 0.1 + k * 0.2), Vector3(0.045, 0.88, 0.19), "paint_cream", seed_value + 90 + k, {"arris": 0.01})
			tm.pop()
		J.plank(tm, Vector3(half + 0.02, 1.9, s * 0.45), Vector3(0.08, 1.9, 0.07), "paint_ochre", seed_value + 95, {"arris": 0.012})
	# a roof the wagon wears like a hat, long at the door
	var x0 := -half - 0.22
	var x1 := half + 0.72
	var arch := func(u: float, x: float, up: float) -> Vector3:
		var a := PI * u
		return Vector3(x, eave - 0.04 + up + (0.8 + up) * sin(a) - 0.16 * exp(-pow(minf(u, 1.0 - u) * 14.0, 2.0)) * 0.6, -cos(a) * (1.3 + up))
	if ledge:
		J.sheet(tm, 22, 10, "shingle_wood", Vector3.UP, Vector2(3.6, x1 - x0), func(u: float, v: float) -> Vector3: return arch.call(u, lerpf(x0, x1, v), 0.03))
		tm.hewn(Vector3(0, eave + 0.98, 0), Vector3(2.5, 0.42, 0.95), boards, Vector3.ZERO, false)
		for s: float in [-1.0, 1.0]:
			for k in 4:
				tm.box(Vector3(-0.9 + k * 0.6, eave + 0.99, s * 0.485), Vector3(0.42, 0.24, 0.02), "pane", Vector3.ZERO, false)
		J.sheet(tm, 12, 4, "shingle_wood", Vector3.UP, Vector2(1.6, 2.9), func(u: float, v: float) -> Vector3: return Vector3(lerpf(-1.45, 1.45, v), eave + 1.18 + 0.2 * sin(PI * u), -cos(PI * u) * 0.68))
	else:
		J.cloth(tm, 22, 16, dye, 1, Vector2(3.9, x1 - x0), func(u: float, v: float) -> Vector3:
			var x := lerpf(x0, x1, v)
			return (arch.call(u, x, 0.03) as Vector3) - Vector3(0, 0.035 * absf(sin(v * PI * 5.0)) * sin(PI * u), 0), "lrtb")
	J.sheet(tm, 18, 3, "timber_old", Vector3.DOWN, Vector2(3.6, x1 - x0), func(u: float, v: float) -> Vector3: return arch.call(u, lerpf(x0 + 0.04, x1 - 0.04, v), -0.02))
	for x: float in [x0, x1, half + 0.06]:
		var bow := []
		for k in 15:
			bow.append(arch.call(k / 14.0, x, 0.0))
		tm.tube(bow, W._radii(15, 0.035, 0.035), "paint_ochre", 6)
	for k in 11:      # scalloped board under the porch eave
		var p: Vector3 = arch.call((k + 0.5) / 11.0, x1 + 0.01, -0.06)
		tm.blob(p, Vector3(0.025, 0.09, 0.1), "paint_cream", 8, 5)
	for s: float in [-1.0, 1.0]:      # carved brackets
		var z: float = s * (wide.call(eave) as float)
		tm.tube(Kit.curve([Vector3(half + 0.04, 2.05, z * 0.95), Vector3(half + 0.3, 2.12, z * 0.98), Vector3(half + 0.32, 2.4, z), Vector3(half + 0.5, 2.62, z * 1.03)], 4), W._radii(13, 0.045, 0.03), "paint_ochre", 6)
	# steps, a lantern, a stovepipe with a hat
	for k in 3:
		J.plank(tm, Vector3(half + 0.42 + k * 0.3, 0.72 - k * 0.25, 0), Vector3(0.28, 0.05, 0.75), "timber_old", seed_value + 100 + k, {"arris": 0.012})
	for s: float in [-0.36, 0.36]:
		J.beam(tm, Vector3(half + 0.15, 0.95, s), Vector3(half + 1.22, 0.0, s), 0.1, 0.05, "timber_old", seed_value + 105, {"arris": 0.012})
	F.lantern(tm, Vector3(half + 0.55, eave + 0.52, 0.0), "lantern", 0.95)
	tm.tube([Vector3(-1.2, eave + 0.4, 0.55), Vector3(-1.2, eave + 1.35, 0.55), Vector3(-1.16, eave + 1.62, 0.55)], [0.085, 0.085, 0.085], "iron_rust", 9)
	tm.lathe(Vector3(-1.15, eave + 1.64, 0.55), [Vector2(0.19, 0), Vector2(0.03, 0.15), Vector2(0, 0.16)], 10, "iron_rust")
	# what hangs from it on the road: pans, a barrel, onions, a birdcage
	W.pan(tm, Vector3(-1.5, 1.95, wide.call(1.95) + 0.05), 0, 0.17)
	W.pan(tm, Vector3(-1.08, 2.0, wide.call(1.95) + 0.05), 0, 0.13)
	W.herb_braid(tm, Vector3(1.45, 2.45, wide.call(2.45) + 0.06), r, true)
	W.hanging_coil(tm, Vector3(1.2, 2.2, -(wide.call(2.2) as float) - 0.05), 0.2)
	tm.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(-half - 0.1, 0.62, 0)))
	F.barrel(tm, Vector3(0, 0.05, 0), true)
	tm.pop()
	# the shafts, let down on the grass
	for s: float in [-0.42, 0.42]:
		tm.tube([Vector3(-half - 0.2, 0.86, s), Vector3(-half - 1.1, 0.5, s * 1.1), Vector3(-half - 2.1, 0.06, s * 0.9)], [0.05, 0.045, 0.03], "timber_old", 6)
	tm.add_shape(TownMesh.box_shape(Vector3(4.4, 3.4, 2.3)), Transform3D(Basis(), Vector3(0, 1.8, 0)), "timber")
	tm.pop()


## A shade pieced together out of everything that wore out, over a table that is never cleared.
static func _patch_awning(tm: TownMesh, at: Vector3, r: RandomNumberGenerator) -> void:
	tm.push_at(at, 8.0)
	var tops := []
	for e: Array in [[-1.6, -1.2, 2.5], [1.6, -1.2, 2.35], [-1.75, 1.3, 2.05], [1.7, 1.45, 2.15]]:
		var foot := Vector3(e[0] * 1.06, 0, e[1] * 1.08)
		var top := Vector3(e[0], e[2], e[1])
		Stall.pole(tm, foot + Vector3(0, -0.25, 0), top + Vector3(0, 0.16, 0), 0.05, 0.038, r, "pole_grey", 1.8)
		tops.append(top)
		var out := Vector3(signf(e[0]) * 1.0, 0.0, signf(e[1]) * 0.7)
		tm.tube([top, foot + out], [0.009, 0.009], "rope", 4)
		tm.tube([foot + out + Vector3(0, 0.16, 0), foot + out - Vector3(0, 0.1, 0)], [0.022, 0.012], "wood_dark", 5)
	var dyes := ["cloth_rust", "cloth_oat", "cloth_slate", "cloth_moss", "cloth_wine", "cloth_brown"]
	for i in 5:
		for j in 3:
			J.cloth(tm, 4, 4, dyes[(i * 5 + j * 2 + i / 2) % 6], [0, 1, 4, 5, 2][(i + j * 2) % 5], Vector2(0.72, 0.95), func(u: float, v: float) -> Vector3:
				var x := (i + u * 1.03) / 5.0
				var z := (j + v * 1.03) / 3.0
				var p: Vector3 = (tops[0] as Vector3).lerp(tops[1], x).lerp((tops[2] as Vector3).lerp(tops[3], x), z)
				return p - Vector3(0, 0.34 * sin(PI * clampf(x, 0, 1)) * sin(PI * clampf(z, 0, 1)) - 0.02 * sin(x * 21.0 + z * 9.0), 0), "lrtb")
	F.table(tm, Vector3(0.1, 0, 0.1), 4, Vector2(1.8, 0.85))
	W.tankard(tm, Vector3(-0.4, 0.8, 0.2), 30)
	W.cooking_pot(tm, Vector3(0.45, 0.78, 0.0))
	W.round_loaf(tm, Vector3(0.0, 0.8, -0.05))
	W.cheese(tm, Vector3(-0.15, 0.8, 0.3), 0.12, true)
	F.stool(tm, Vector3(-1.1, 0, 0.45))
	F.bench(tm, Vector3(0.1, 0, 0.95), 184, 1.6)
	F.lantern(tm, Vector3(0.1, 1.98, 0.1), "lantern", 0.8)
	tm.pop()


## Three irons over the fire with a pot on a chain.
static func _kettle_irons(tm: TownMesh, r: RandomNumberGenerator) -> void:
	var top := Vector3(0.05, 2.35, -0.05)
	for k in 3:
		var a := TAU * k / 3.0 + 1.1
		tm.tube([Vector3(cos(a) * 1.25, -0.05, sin(a) * 1.25), top + Vector3(-cos(a) * 0.1, 0.12, -sin(a) * 0.1)], [0.03, 0.024], "iron_rust", 6)
	Stall.lash(tm, top, Vector3.UP, 0.07, r, 5)
	F._chain(tm, top, top - Vector3(0, 1.0, 0))
	tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 1.5), top - Vector3(0, 1.52, 0)))
	W.cooking_pot(tm, Vector3.ZERO)
	tm.pop()
	tm.tube(W._arc(top - Vector3(0, 1.22, 0), 0.29, 0.1, PI - 0.1, 10), W._radii(11, 0.012, 0.012), "iron_rust", 5)


static func _coop(tm: TownMesh, at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	for k in 9:
		tm.tube([Vector3(-0.6 + k * 0.15, 0.1, 0.36), Vector3(-0.6 + k * 0.15, 0.72, 0.36)], [0.014, 0.012], "wicker", 5)
		tm.tube([Vector3(-0.6 + k * 0.15, 0.1, -0.36), Vector3(-0.6 + k * 0.15, 0.72, -0.36)], [0.014, 0.012], "wicker", 5)
	J.plank(tm, Vector3(0, 0.08, 0), Vector3(1.35, 0.07, 0.82), "timber_old", 1, {"arris": 0.012})
	for s: float in [-1.0, 1.0]:
		tm.push_at(Vector3(0, 0.84, s * 0.22), 0.0, Vector3(s * 32.0, 0, 0))
		J.plank(tm, Vector3.ZERO, Vector3(1.5, 0.045, 0.6), "boards_green", 3 + int(s), {"arris": 0.012})
		tm.pop()
		J.plank(tm, Vector3(s * 0.64, 0.42, 0), Vector3(0.05, 0.7, 0.74), "boards_green", 7 + int(s), {"arris": 0.01})
	for e: Array in [[Vector3(-0.2, 0.12, 0.0), 30.0, "feather"], [Vector3(0.3, 0.12, 0.08), 200.0, "crust"], [Vector3(-0.5, -0.02, 0.95), 120.0, "crust"], [Vector3(0.75, -0.02, 1.2), -60.0, "feather"]]:
		_hen(tm, e[0], e[1], e[2])
	tm.add_shape(TownMesh.box_shape(Vector3(1.4, 1.0, 0.9)), Transform3D(Basis(), Vector3(0, 0.5, 0)), "timber")
	tm.pop()


static func _hen(tm: TownMesh, at: Vector3, yaw: float, mat: String) -> void:
	tm.push_at(at, yaw)
	for s: float in [-0.04, 0.04]:
		tm.tube([Vector3(s, 0, 0.02), Vector3(s, 0.12, 0.0)], [0.009, 0.012], "paint_ochre", 4)
	tm.tube([Vector3(0, 0.36, -0.24), Vector3(0, 0.26, -0.14), Vector3(0, 0.2, 0.0), Vector3(0, 0.26, 0.1), Vector3(0, 0.38, 0.14), Vector3(0, 0.42, 0.17)], [0.02, 0.07, 0.115, 0.085, 0.042, 0.035], mat, 8)
	tm.tube([Vector3(0, 0.42, 0.18), Vector3(0, 0.4, 0.24)], [0.014, 0.003], "paint_ochre", 4)
	tm.tube([Vector3(0, 0.45, 0.13), Vector3(0, 0.48, 0.17), Vector3(0, 0.45, 0.2)], [0.008, 0.016, 0.006], "cloth_wine", 4)
	tm.pop()


# ---------------------------------------------------------------- west: the herders

static func _herders(tm: TownMesh) -> void:
	var r := J.dice(8200)
	_yurt(tm, Vector3(5.6, 0, -7.4), rad_to_deg(atan2(-5.6, 7.4)), 2.7, 8210, "boards_blue")
	_yurt(tm, Vector3(-8.4, 0, -2.6), rad_to_deg(atan2(8.4, 2.6)), 2.1, 8230, "boards_red")
	_lean(tm, Vector3(-3.0, 0, -8.8), 18.0, r)
	_winters(tm, Vector3(0.9, 0, -9.6))
	_racks(tm, Vector3(8.6, 0, 1.6), -78.0, r)
	_stretched(tm, Vector3(-7.4, 0, 4.4), 128.0, r)
	# furs round the fire, on the cold side a screen of hide
	Stall.hides(tm, Vector3(2.9, 0.02, 1.6), r, 3, 1.0)
	Stall.hides(tm, Vector3(-1.2, 0.02, 3.4), r, 2, 0.95)
	Stall.hides(tm, Vector3(-3.3, 0.02, -0.9), r, 2, 0.9)
	W.bow(tm, Vector3(-3.6, 0.08, 0.1), 60, Vector3(86, 0, 0), 1.4)
	# a spit across the fire on two forked sticks: supper for eleven
	for s: float in [-1.0, 1.0]:
		var foot := Vector3(s * 1.35, -0.2, 0.15)
		Kit.limb(tm, [foot, foot + Vector3(0.02, 0.8, 0), foot + Vector3(0, 1.42, 0)], 0.05, 0.036, "bark", 8240 + int(s), 7, 0.1, 0.4)
		for q: float in [-1.0, 1.0]:
			tm.tube([foot + Vector3(0, 1.38, 0), foot + Vector3(0, 1.55, q * 0.12)], [0.03, 0.018], "bark", 5)
	tm.tube([Vector3(-1.75, 1.26, 0.15), Vector3(1.6, 1.26, 0.15)], [0.024, 0.02], "timber_old", 6)
	for k in 6:
		_fish(tm, Vector3(-0.85 + k * 0.32, 1.27, 0.15), r.randf_range(-12, 12), 0.36)
	# their sledges, waiting for snow on an island in the sky
	_sledge(tm, Vector3(9.0, 0, -4.2), 62.0)
	_dog(tm, Vector3(3.9, 0, -4.0), 150.0, "fur_pale")
	_dog(tm, Vector3(-5.6, 0, -4.6), 60.0, "fur")
	for e: Array in [[10.2, 5.4, "spikes"], [-10.6, 2.0, "bush"], [-9.0, -7.6, "daisy"], [8.8, -9.8, "bush"], [2.4, -11.4, "bells"]]:
		tm.herb(e[2], Vector3(e[0], 0, e[1]), r.randf_range(0.9, 1.3), r.randf() * TAU, Color(0.66, 0.6, 0.85))


## A round house of felt over a lattice, roped down against the wind, with a painted door on +Z.
static func _yurt(tm: TownMesh, at: Vector3, yaw: float, rad: float, seed_value: int, door: String) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	var tall := 1.75
	var peak := tall + rad * 0.62
	var gap := 0.62 / rad      # half the angle the door takes
	var ph := r.randf() * TAU
	J.cloth(tm, 52, 7, "cloth_cream", 0, Vector2(TAU * rad, tall), func(u: float, v: float) -> Vector3:
		var a := PI / 2 + gap + (TAU - gap * 2.0) * u
		var q := rad + 0.05 * sin(PI * v) + 0.028 * sin(a * 17.0 + ph) * (0.4 + v) + 0.1 * v * v
		return Vector3(cos(a) * q, tall * (1.0 - v) - 0.02, sin(a) * q), "b")
	# the roof felts, one over the other, the upper one cut in points
	for layer in 2:
		var out: float = [rad + 0.24, rad * 0.62][layer]
		J.cloth(tm, 56, 8, ["cloth_cream", "cloth_oat"][layer], 0, Vector2(TAU * out, rad * 1.2), func(u: float, v: float) -> Vector3:
			var a := TAU * u + 0.3
			var rim := out + (0.1 * absf(sin(a * 9.0)) if layer else 0.02 * sin(a * 13.0))
			var q := lerpf(0.34, rim, v)
			var y := lerpf(peak, tall - 0.02, q / rad) + 0.02 + layer * 0.03 - 0.07 * sin(PI * clampf(q / rad, 0, 1)) + 0.018 * sin(a * 21.0) * v
			if q > rad:
				y -= (q - rad) * 1.4
			return Vector3(cos(a) * q, y, sin(a) * q), "b")
	# woven bands and the ropes over all of it
	for e: Array in [[tall - 0.2, "cloth_rust", 0.17], [0.85, "cloth_slate", 0.12]]:
		J.cloth(tm, 52, 1, e[1], 2, Vector2(TAU * rad, e[2]), func(u: float, v: float) -> Vector3:
			var a := PI / 2 + gap + (TAU - gap * 2.0) * u
			var w: float = 1.0 - float(e[0]) / tall
			var q := rad + 0.05 * sin(PI * w) + 0.028 * sin(a * 17.0 + ph) * (0.4 + w) + 0.1 * w * w + 0.016
			return Vector3(cos(a) * q, float(e[0]) - float(e[2]) * v, sin(a) * q), "tb")
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		if absf(wrapf(a - PI / 2, -PI, PI)) < gap:
			continue
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([d * 0.36 + Vector3(0, peak + 0.06, 0), d * rad * 0.6 + Vector3(0, lerpf(peak, tall, 0.6) + 0.04, 0), d * (rad + 0.2) + Vector3(0, tall - 0.02, 0), d * (rad + 0.2) + Vector3(0, 0.9, 0), d * (rad + 0.5) + Vector3(0, 0.02, 0)], W._radii(5, 0.012, 0.012), "rope", 4)
		Stones.block(tm, d * (rad + 0.52) + Vector3(0, 0.07, 0), Vector3(0.3, 0.22, 0.24), "ancient_cut", Vector3(r.randfn(0, 8), r.randf() * 360, r.randfn(0, 8)), 3, 0.12)
	# the crown ring and the smoke hole with its flap
	tm.tube(W._arc_v(Vector3.ZERO, 0.4, 18).map(func(v: Vector3) -> Vector3: return Vector3(v.x, peak + 0.07, v.y)), W._radii(19, 0.05, 0.05), door, 7)
	for k in 4:
		var a := TAU * k / 8.0
		tm.tube([Vector3(cos(a) * 0.4, peak + 0.07, sin(a) * 0.4), Vector3(0, peak + 0.2, 0), Vector3(-cos(a) * 0.4, peak + 0.07, -sin(a) * 0.4)], [0.02, 0.02, 0.02], "timber_old", 5)
	tm.cyl(Vector3(0, peak - 0.02, 0), 0.36, 0.01, "ancient_dark", 14)
	J.cloth(tm, 4, 4, "cloth_brown", 0, Vector2(0.8, 0.7), func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 0.85, peak + 0.42 - 0.5 * v + 0.18 * sin(v * PI), -0.1 - 0.5 * v), "lrb")
	# the door: carved posts, a painted leaf standing open on lamplight, a rug for a sill
	var z := rad + 0.06
	tm.box(Vector3(0, 0.82, z - 0.3), Vector3(1.05, 1.62, 0.04), "ancient_dark", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * 0.56, -0.1, z), Vector3(s * 0.56, 1.72, z - 0.02), 0.17, 0.2, door, seed_value + 5 + int(s), {"arris": 0.024})
		for k in 4:
			tm.blob(Vector3(s * 0.56, 0.35 + k * 0.38, z + 0.1), Vector3(0.05, 0.05, 0.02), "paint_ochre", 8, 4)
	J.beam(tm, Vector3(-0.8, 1.78, z), Vector3(0.8, 1.8, z), 0.2, 0.24, door, seed_value + 9, {"arris": 0.03})
	for s: float in [-1.0, 1.0]:
		Art._beast_head(tm, Transform3D(Basis(Vector3.UP, s * PI / 2), Vector3(s * 0.78, 1.72, z)), 0.34, "timber_old", 1)
	tm.push_at(Vector3(-0.47, 0, z + 0.05), 118.0)
	for k in 4:
		J.plank(tm, Vector3(-0.12 - k * 0.235, 0.84, 0), Vector3(0.225, 1.58, 0.05), door, seed_value + 12 + k, {"arris": 0.012})
	for y: float in [0.35, 1.35]:
		J.plank(tm, Vector3(-0.47, y, 0.04), Vector3(0.86, 0.09, 0.03), "paint_ochre", seed_value + 17, {"arris": 0.01})
	tm.pop()
	F.rug(tm, Vector3(0, 0.015, z + 0.7), Vector2(0.95, 1.2), "woven_red", 0)
	W.boots(tm, Vector3(0.62, 0.0, z + 0.4), 20)
	tm.add_shape(TownMesh.cyl_shape(rad + 0.05, 2.6), Transform3D(Basis(), Vector3(0, 1.3, 0)), "timber")
	tm.pop()


## Where the young ones sleep in summer: one slope of hides on a frame of poles.
static func _lean(tm: TownMesh, at: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw)
	for s: float in [-1.0, 1.0]:
		Stall.pole(tm, Vector3(s * 1.5 - 0.35, -0.2, 0.75), Vector3(s * 1.5 + 0.08, 2.2, 0.6), 0.05, 0.036, r, "pole_grey", 1.6)
		Stall.pole(tm, Vector3(s * 1.5 + 0.4, -0.2, 0.8), Vector3(s * 1.5 - 0.06, 2.25, 0.58), 0.05, 0.036, r, "pole_grey", 1.6)
		Stall.lash(tm, Vector3(s * 1.5 + 0.02, 1.95, 0.62), Vector3.UP, 0.075, r, 5)
	Stall.pole(tm, Vector3(-1.95, 2.0, 0.6), Vector3(1.95, 2.02, 0.6), 0.05, 0.04, r, "pole_grey", 1.2)
	for k in 5:
		Stall.pole(tm, Vector3(-1.6 + k * 0.8, 2.12, 0.72), Vector3(-1.6 + k * 0.8 + r.randfn(0, 0.05), -0.05, -1.7), 0.035, 0.03, r, "pole_grey", 1.6)
	for j in 3:      # laid like shingles, from the foot up
		for i in 4:
			var t := 0.86 - j * 0.33
			var c := Vector3(-1.45 + i * 0.95 + 0.2 * (j % 2), 2.1 - t * 2.15, 0.72 - t * 2.4)
			Stall.hide(tm, Transform3D(Basis(Vector3.RIGHT, -2.3) * Basis(Vector3.BACK, r.randfn(PI, 0.25)), c + Vector3(0, 0.05 + 0.03 * j + 0.012 * (i % 2), -0.03 - 0.03 * j)), 2.0, ["fur", "fur_dark", "fur_pale"][(i + j * 2) % 3], r)
	W.bedroll(tm, Vector3(-0.7, 0.04, -0.2), 90, "cloth_brown")
	W.bedroll(tm, Vector3(0.75, 0.04, -0.2), 86, "cloth_moss")
	W.backpack(tm, Vector3(1.4, 0, 0.35), -30, r)
	W.spear_bundle(tm, Vector3(-1.75, 0, 0.9), r, 4)
	tm.pop()


## The pole of winters: a beast carved for each, one sitting on another. The top one has its wings out still.
static func _winters(tm: TownMesh, at: Vector3) -> void:
	tm.push_at(at, 0.0)
	J.turned(tm, Vector3(0, -0.4, 0), [Vector2(0.34, 0), Vector2(0.33, 0.5), Vector2(0.31, 0.55), Vector2(0.27, 5.3), Vector2(0.1, 5.4), Vector2(0, 5.42)], 14, "timber_old")
	var y := 0.35
	for k in 4:      # bear, hare, whale-toothed seal, owl
		var paint: String = ["boards_red", "paint_cream", "boards_blue", "paint_ochre"][k]
		var tall: float = [1.35, 1.1, 1.0, 1.15][k]
		var c := Vector3(0, y + tall * 0.55, 0.12)
		tm.tube([Vector3(0, y, 0.05), Vector3(0, y + tall * 0.4, 0.13), Vector3(0, y + tall * 0.75, 0.12), Vector3(0, y + tall * 0.97, 0.04)], [0.36, 0.42, 0.4, 0.28], "timber_old", 14)
		for s: float in [-1.0, 1.0]:      # eyes ringed with paint
			var e := c + Vector3(s * 0.15, tall * 0.14, 0.32)
			tm.blob(e, Vector3(0.1, 0.055, 0.05), "bone", 12, 6)
			tm.blob(e + Vector3(0, 0, 0.03), Vector3(0.042, 0.045, 0.04), "coal", 10, 6)
			var brow := [e + Vector3(-s * 0.13, 0.03, 0.03), e + Vector3(0, 0.1, 0.02), e + Vector3(s * 0.16, 0.13, -0.05)]
			tm.tube(brow, [0.045, 0.05, 0.02], paint, 6)
			match k:
				0:      # round ears, paws holding on
					tm.blob(Vector3(s * 0.27, y + tall * 0.95, 0.06), Vector3(0.11, 0.12, 0.06), "timber_old", 10, 6)
					tm.tube([Vector3(s * 0.42, y + 0.5, 0.0), Vector3(s * 0.36, y + 0.3, 0.32), Vector3(s * 0.13, y + 0.32, 0.46)], [0.12, 0.11, 0.09], "timber_old", 8)
				1:      # long ears down its back
					tm.tube([Vector3(s * 0.14, y + tall * 0.9, 0.0), Vector3(s * 0.34, y + tall * 1.1, -0.06), Vector3(s * 0.5, y + tall * 0.75, -0.1)], [0.05, 0.09, 0.03], "timber_old", 8)
				2:      # two tusks
					tm.tube([c + Vector3(s * 0.1, -0.08, 0.36), c + Vector3(s * 0.12, -0.3, 0.46), c + Vector3(s * 0.1, -0.48, 0.44)], [0.045, 0.035, 0.008], "bone", 7)
				3:      # wings held out over everybody
					tm.tube([Vector3(s * 0.2, y + tall * 0.7, -0.05), Vector3(s * 0.75, y + tall * 0.86, -0.05), Vector3(s * 1.55, y + tall * 0.76, -0.05)], [0.14, 0.1, 0.04], "timber_old", 8)
					for q in 5:
						var w := Vector3(s * (0.4 + q * 0.27), y + tall * 0.72 + 0.09 * q - 0.025 * q * q, -0.03)
						tm.tube([w + Vector3(-s * 0.06, 0.1, 0), w + Vector3(0, -0.35, 0.02), w + Vector3(s * 0.05, -0.78 + 0.07 * q, 0)], [0.11, 0.13, 0.03], "timber_old" if q % 2 else paint, 7)
		if k in [0, 2]:      # a muzzle, a wide mouth with teeth
			tm.tube([c + Vector3(0, -0.02, 0.25), c + Vector3(0, -0.04, 0.52)], [0.17, 0.1], "timber_old", 10)
			tm.blob(c + Vector3(0, 0.03, 0.55), Vector3(0.07, 0.05, 0.04), "paint_black", 8, 5)
		elif k == 3:
			tm.tube([c + Vector3(0, 0.1, 0.36), c + Vector3(0, 0.02, 0.5), c + Vector3(0, -0.1, 0.46)], [0.08, 0.05, 0.01], "paint_ochre", 7)
		else:
			tm.blob(c + Vector3(0, 0.0, 0.4), Vector3(0.05, 0.04, 0.04), "boards_red", 8, 5)
			for s: float in [-0.028, 0.028]:
				tm.box(c + Vector3(s, -0.13, 0.4), Vector3(0.05, 0.13, 0.03), "bone", Vector3.ZERO, false)
		if k != 3:
			tm.tube([c + Vector3(-0.22, -0.16, 0.33), c + Vector3(0, -0.22, 0.42), c + Vector3(0.22, -0.16, 0.33)], [0.02, 0.028, 0.02], paint, 6)
		tm.tube(W._arc_v(Vector3.ZERO, 0.38, 16).map(func(v: Vector3) -> Vector3: return Vector3(v.x, y + 0.02, v.y + 0.04)), W._radii(17, 0.05, 0.05), paint, 6)
		y += tall
	tm.add_shape(TownMesh.cyl_shape(0.42, 5.0), Transform3D(Basis(), Vector3(0, 2.5, 0)), "timber")
	# bowls at its foot: a little of every supper
	for k in 3:
		J.turned(tm, Vector3(-0.5 + k * 0.5, 0.0, 0.95 - 0.1 * (k % 2)), [Vector2(0, 0.01), Vector2(0.08, 0), Vector2(0.13, 0.06), Vector2(0.12, 0.06), Vector2(0.06, 0.03), Vector2(0, 0.03)], 12, "wood")
	tm.pop()


static func _fish(tm: TownMesh, at: Vector3, lean: float, long: float) -> void:
	tm.push_at(at, 90.0, Vector3(0, 0, lean))
	tm.push(Transform3D(Basis.from_scale(Vector3(0.45, 1, 1)), Vector3.ZERO))
	tm.tube([Vector3(0, 0.03, 0), Vector3(0, -0.08, 0), Vector3(0, -long * 0.45, 0.0), Vector3(0, -long * 0.82, 0)], [0.02, long * 0.14, long * 0.17, long * 0.045], "crust", 8)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(0, -long * 0.8, 0), Vector3(0, -long * 1.02, s * long * 0.16)], [long * 0.06, 0.004], "crust", 4)
	tm.pop()
	tm.pop()


## Fish split and hung to dry on three rails, with bunches of red weed against the flies.
static func _racks(tm: TownMesh, at: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw)
	for s: float in [-1.0, 1.0]:
		for q: float in [-1.0, 1.0]:
			Stall.pole(tm, Vector3(s * 1.9, -0.25, q * 0.75), Vector3(s * 1.9, 2.5, -q * 0.12), 0.05, 0.036, r, "pole_grey", 1.3)
		Stall.lash(tm, Vector3(s * 1.9, 2.2, 0), Vector3.UP, 0.08, r, 6)
	for e: Array in [[2.26, 0.0], [1.55, 0.36], [1.55, -0.36]]:
		tm.tube([Vector3(-2.2, e[0], e[1]), Vector3(0, float(e[0]) - 0.04, e[1]), Vector3(2.2, e[0], e[1])], [0.032, 0.03, 0.026], "pole_grey", 6)
		for k in 13:
			if r.randf() < 0.14:
				continue
			_fish(tm, Vector3(-1.75 + k * 0.29, float(e[0]) - 0.03, e[1]), r.randf_range(-7, 7), r.randf_range(0.34, 0.5))
	for s: float in [-1.0, 1.0]:
		tm.herb("bundle", Vector3(s * 1.75, 2.2, 0.05), 1.1, 0.0, Color(0.75, 0.35, 0.3))
	tm.add_shape(TownMesh.box_shape(Vector3(4.0, 2.2, 0.9)), Transform3D(Basis(), Vector3(0, 1.1, 0)), "timber")
	W.basket(tm, Vector3(1.0, 0, 1.0), "fish", r, 1.2)
	F.stool(tm, Vector3(0.2, 0, 1.25))
	tm.pop()


## A great hide laced into a frame, half scraped.
static func _stretched(tm: TownMesh, at: Vector3, yaw: float, r: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw, Vector3(-9, 0, 0))
	for s: float in [-1.0, 1.0]:
		Stall.pole(tm, Vector3(s * 1.15, -0.3, 0), Vector3(s * 1.08, 2.55, 0), 0.055, 0.042, r, "pole_grey", 1.4)
		Stall.pole(tm, Vector3(s * 1.1, 1.9, -0.05), Vector3(s * 1.25, -0.2, -1.1), 0.045, 0.04, r, "pole_grey", 1.2)
	for y: float in [0.3, 2.35]:
		Stall.pole(tm, Vector3(-1.4, y, 0.05), Vector3(1.4, y, 0.05), 0.05, 0.042, r, "pole_grey", 1.2)
		for s: float in [-1.0, 1.0]:
			Stall.lash(tm, Vector3(s * 1.1, y, 0.03), Vector3.UP, 0.07, r, 4)
	Stall.hide(tm, Transform3D(Basis(), Vector3(0, 1.32, 0.05)), 2.3, "leather", r)
	for k in 20:
		var a := TAU * k / 20.0
		var p := Vector3(cos(a) * 0.74, 1.32 + sin(a) * 0.72, 0.06)
		var q := Vector3(clampf(cos(a) * 1.9, -1.1, 1.1), clampf(1.32 + sin(a) * 1.9, 0.33, 2.33), 0.04)
		tm.tube([p, q], [0.007, 0.007], "rope", 3)
	tm.pop()


static func _sledge(tm: TownMesh, at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	for s: float in [-0.42, 0.42]:
		J.sweep(tm, Kit.curve([Vector3(s, 0.04, -1.5), Vector3(s, 0.03, 0), Vector3(s, 0.05, 1.2), Vector3(s, 0.28, 1.75), Vector3(s, 0.75, 1.95), Vector3(s, 1.0, 1.72)], 4), 0.08, 0.05, "timber_old", 8260 + int(s * 3), {"arris": 0.012})
		for z: float in [-1.2, -0.3, 0.6, 1.2]:
			tm.tube([Vector3(s, 0.06, z), Vector3(s * 0.85, 0.42, z)], [0.028, 0.024], "timber_old", 5)
		tm.tube([Vector3(s * 0.85, 0.42, -1.5), Vector3(s * 0.85, 0.42, 1.3)], [0.03, 0.026], "timber_old", 6)
		tm.tube([Vector3(s * 0.85, 0.42, -1.4), Vector3(s * 0.8, 1.15, -1.62)], [0.03, 0.024], "timber_old", 6)
	tm.tube([Vector3(-0.36, 1.12, -1.6), Vector3(0.36, 1.12, -1.6)], [0.026, 0.026], "leather", 6)
	for k in 9:
		J.plank(tm, Vector3(0, 0.46, -1.35 + k * 0.32), Vector3(0.86, 0.03, 0.13), "timber_old", 8270 + k, {"arris": 0.008})
	Stall.hides(tm, Vector3(0, 0.48, -0.4), J.dice(8280), 4, 0.8)
	W.bedroll(tm, Vector3(0, 0.62, 0.7), 0, "cloth_slate")
	W.rope_coil(tm, Vector3(0.1, 0.5, -1.15), 0.2, 4)
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, 0.8, 3.2)), Transform3D(Basis(), Vector3(0, 0.4, 0)), "timber")
	tm.pop()


## Asleep, nose under tail, one ear not asleep.
static func _dog(tm: TownMesh, at: Vector3, yaw: float, mat: String) -> void:
	tm.push_at(at, yaw)
	var ring := []
	var thick := []
	for k in 13:
		var a := lerpf(-0.35, 4.6, k / 12.0)
		var t := k / 12.0
		ring.append(Vector3(cos(a) * 0.3, 0.13 + 0.05 * sin(PI * t), sin(a) * 0.27))
		thick.append([0.05, 0.13, 0.17, 0.18, 0.17, 0.165, 0.165, 0.17, 0.17, 0.15, 0.12, 0.09, 0.05][k])
	tm.tube(ring, thick, mat, 9)
	tm.tube([Vector3(0.2, 0.2, -0.24), Vector3(0.05, 0.2, -0.33), Vector3(-0.1, 0.13, -0.36), Vector3(-0.2, 0.1, -0.33)], [0.1, 0.105, 0.06, 0.035], mat, 8)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(0.1 + s * 0.05, 0.27, -0.32 + s * 0.045), Vector3(0.13 + s * 0.06, 0.38 if s > 0.0 else 0.33, -0.31 + s * 0.06)], [0.038, 0.006], mat, 5)
	tm.blob(Vector3(-0.23, 0.11, -0.33), Vector3(0.02, 0.018, 0.02), "coal", 6, 4)
	tm.pop()
