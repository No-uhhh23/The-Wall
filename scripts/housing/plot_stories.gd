extends RefCounted
## What stands on some of the manor plots while nobody owns them. Each has been somebody's plan.
## It goes the day the plot is bought. Local frame: middle of the plot, road on +Z.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")


## h is height(x, z) in the world.
static func draw(tm: TownMesh, id: String, at: Transform3D, h: Callable) -> void:
	tm.push(at)
	var low := func(x: float, z: float) -> float:
		var p := at * Vector3(x, 0, z)
		return h.call(p.x, p.z)
	match id:
		"hillcrest": _only_the_door(tm, low)
		"millside": _what_burned(tm, low)
		"lanternview": _where_they_land(tm, low)
		"oakshade": _next_spring(tm, low)
	tm.pop()


## They bought the door first. Then they laid the rooms out in pebbles, sat down in the best of them
## to look at the view, and the money was gone.
static func _only_the_door(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(8100)
	# the walls, in white pebbles
	var walls := [[-4.6, 3.6, -0.7, 3.6], [0.7, 3.6, 4.6, 3.6], [4.6, 3.6, 4.6, -3.4], [4.6, -3.4, -4.6, -3.4], [-4.6, -3.4, -4.6, 3.6], [-0.9, -3.4, -0.9, 0.2], [-0.9, 0.2, -3.2, 0.2], [1.0, -3.4, 1.0, -0.8]]
	for w: Array in walls:
		var a := Vector2(w[0], w[1])
		var b := Vector2(w[2], w[3])
		var n := int(a.distance_to(b) / 0.27)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n) + Vector2(r.randfn(0, 0.03), r.randfn(0, 0.03))
			var s := r.randf_range(0.09, 0.15)
			if r.randf() < 0.06:
				continue      # kicked away
			tm.blob(Kit.on(low, p.x, p.y, s * 0.25), Vector3(s, s * 0.62, s * 0.8), "ancient_smooth" if k % 5 else "river_stone", 7, 5)
	# the door, very good, in its frame, on its own step
	tm.push_at(Kit.on(low, 0, 3.6))
	for s: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(s * 0.66, -0.45, 0), Vector3(s * 0.66, 2.3, 0), 0.2, 0.22, "timber_old", 8110 + int(s), {"arris": 0.03})
		J.beam(tm, Vector3(s * 0.7, 1.1, -0.08), Vector3(s * 0.86, -0.15, -1.0), 0.1, 0.1, "timber", 8114 + int(s), {"arris": 0.015})
		tm.add_shape(TownMesh.box_shape(Vector3(0.22, 2.3, 0.24)), Transform3D(Basis(), Vector3(s * 0.66, 1.1, 0)), "timber")
	for k in 7:
		var a := PI * (k + 0.5) / 7.0
		var d := Vector3(cos(a), sin(a), 0)
		tm.hewn(Vector3(0, 2.22, 0) + d * 0.68, Vector3(0.27, 0.33, 0.24), "timber_old", Vector3(0, 0, rad_to_deg(a) - 90.0), false)
	tm.push_at(Vector3(-0.54, 0, 0.02), 24.0)      # ajar
	for k in 5:
		var x := 0.11 + k * 0.212
		var top := 2.2 + sqrt(maxf(0.0, 0.29 - pow(x - 0.54, 2.0)))
		J.plank(tm, Vector3(x, 0.1 + (top - 0.1) * 0.5, 0), Vector3(0.208, top - 0.1, 0.06), "shutter_slate", 8120 + k, {"arris": 0.012})
	for y: float in [0.5, 1.9]:
		J.plank(tm, Vector3(0.42, y, 0.045), Vector3(0.84, 0.07, 0.016), "iron", 8126 + int(y), {"arris": 0.006})
		tm.blob(Vector3(0.86, y, 0.045), Vector3(0.06, 0.06, 0.014), "iron", 9, 5)
	var ring := W._arc_v(Vector3(0.88, 1.12, 0.07), 0.085, 14)
	tm.tube(ring, W._radii(15, 0.014, 0.014), "brass", 6)
	tm.blob(Vector3(0.88, 1.2, 0.05), Vector3(0.045, 0.045, 0.03), "brass", 9, 6)
	tm.pop()
	Stones.block(tm, Vector3(0, 0.02, 0.45), Vector3(1.6, 0.2, 0.62), "ancient_cut", Vector3(0, 1.5, 0), 4, 0.06)
	tm.push_at(Vector3(0.02, 0.13, 0.46), 2.0)
	F.rug(tm, Vector3.ZERO, Vector2(0.9, 0.45), "straw")
	tm.pop()
	W.boots(tm, Vector3(-0.98, 0.0, 0.35), 172)
	tm.pop()
	# the best room: rug, chair, a table with a bottle, facing where the window would be
	tm.push_at(Kit.on(low, 2.8, 1.5))
	F.rug(tm, Vector3(0, 0.03, 0), Vector2(2.5, 1.8), "rug_red", 5)
	F.chair(tm, Vector3(-0.1, 0.03, -0.1), 8)
	F.table(tm, Vector3(1.0, 0.03, 0.1), 84, Vector2(0.9, 0.55))
	W.flask(tm, Vector3(0.95, 0.85, 0.2), "potion_red", 1.0)
	W.open_book(tm, Vector3(1.05, 0.84, -0.12), 80, 0.9)
	tm.pop()
	# the window itself: two sticks, a lintel, and a jar of flowers on the sill
	tm.push_at(Kit.on(low, 2.8, 3.55))
	for s: float in [-0.75, 0.75]:
		Kit.limb(tm, [Vector3(s, -0.3, 0), Vector3(s * 1.02, 0.9, 0.01), Vector3(s, 1.95, 0)], 0.05, 0.04, "bark", 8130 + int(s * 2), 8, 0.08, 0.3)
	for y: float in [0.85, 1.85]:
		Kit.limb(tm, [Vector3(-1.0, y, 0.05), Vector3(0, y - 0.02, 0.05), Vector3(1.0, y + 0.02, 0.05)], 0.045, 0.04, "bark", 8134 + int(y), 8, 0.08, 0.3)
		for s: float in [-0.75, 0.75]:
			Stall.lash(tm, Vector3(s, y, 0.02), Vector3.UP, 0.06, r, 4)
	for e: float in [-0.7, 0.7]:
		J.cloth(tm, 5, 8, "cloth_cream", 2, Vector2(0.6, 1.0), func(u: float, v: float) -> Vector3:
			var pull := 1.0 - 0.72 * smoothstep(0.1, 0.62, v) + 0.12 * smoothstep(0.66, 1.0, v)
			return Vector3(e - signf(e) * u * 0.55 * pull, 1.82 - 0.93 * v, 0.02 + 0.05 * sin(u * 17.0) * (0.3 + v)))
	tm.pop()
	# what else they owned
	tm.push_at(Kit.on(low, -2.9, -1.8), 90.0)
	F.bed(tm, Vector3(0, 0.02, 0), 0, "rug_red")
	tm.pop()
	F.chest(tm, Kit.on(low, -1.7, 1.9), 0)
	for e: Array in [[-5.6, 4.6, "daisy"], [5.6, 4.6, "bells"], [-1.0, 4.3, "box"], [1.1, 4.35, "box"], [-5.7, -4.6, "bush"], [5.5, -4.4, "bush"], [0.2, -4.6, "daisy"], [2.8, 4.1, "flowers"]]:
		tm.herb(e[2], Kit.on(low, e[0], e[1]), r.randf_range(0.7, 1.1), r.randf() * TAU, Color(0.92, 0.8, 0.5))


## The first house on the row. A hearth and a stair of four steps don't burn; a cat came back.
static func _what_burned(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(8200)
	var course := func(a: Vector2, b: Vector2, high: Callable, thick: float) -> void:
		var d := (b - a).normalized()
		var long := a.distance_to(b)
		for row in 6:
			var x := -0.25 * (row % 2)
			while x < long:
				var w := r.randf_range(0.42, 0.78)
				var m := x + w * 0.5
				var p := a + d * clampf(m, 0.15, long - 0.15)
				if row * 0.25 < (high.call(clampf(m / long, 0.0, 1.0)) as float):
					Stones.block(tm, Kit.on(low, p.x, p.y, 0.05 + row * 0.25), Vector3(w - 0.02, 0.26, thick + r.randf_range(-0.04, 0.04)), "ancient_cut" if r.randf() < 0.85 else "stone_dark_cut", Vector3(r.randfn(0, 1.5), -rad_to_deg(d.angle()) + r.randfn(0, 2.0), r.randfn(0, 1.5)), 3, 0.07)
				x += w
	course.call(Vector2(-4.0, -3.6), Vector2(-4.0, 2.8), func(t: float) -> float: return 1.35 - 1.1 * t + 0.15 * sin(t * 11.0), 0.46)
	course.call(Vector2(-3.7, -3.7), Vector2(3.8, -3.7), func(t: float) -> float: return 1.3 - 0.8 * absf(t - 0.4) * 2.0, 0.46)
	course.call(Vector2(4.0, -3.6), Vector2(4.0, 0.4), func(t: float) -> float: return 0.75 - 0.6 * t, 0.46)
	course.call(Vector2(-3.7, 2.9), Vector2(-1.2, 2.9), func(t: float) -> float: return 0.3 + 0.2 * t, 0.46)
	course.call(Vector2(0.6, 2.9), Vector2(3.4, 2.9), func(t: float) -> float: return 0.45 - 0.4 * t, 0.46)
	tm.add_shape(TownMesh.box_shape(Vector3(0.5, 1.3, 6.4)), Transform3D(Basis(), Kit.on(low, -4.0, -0.4, 0.3)), "stone")
	tm.add_shape(TownMesh.box_shape(Vector3(7.6, 1.6, 0.5)), Transform3D(Basis(), Kit.on(low, 0, -3.7, 0.4)), "stone")
	# the chimney, whole to the top
	tm.push_at(Kit.on(low, 0.4, -3.05))
	for s: float in [-1.0, 1.0]:
		for row in 5:
			Stones.block(tm, Vector3(s * (0.88 - 0.02 * (row % 2)), 0.13 + row * 0.27, 0), Vector3(0.46, 0.28, 0.95), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 3, 0.06)
	Stones.block(tm, Vector3(0, 1.52, 0.08), Vector3(2.5, 0.3, 1.15), "ancient_cut", Vector3(0, 0, 1.0), 5, 0.06)
	for row in 13:
		var w := lerpf(2.0, 1.02, smoothstep(0.0, 5.0, float(row)))
		for q in 2:
			var part := w * (0.44 if (row + q) % 2 else 0.56)
			Stones.block(tm, Vector3((w * 0.5 - part * 0.5) * (1.0 if q else -1.0), 1.8 + row * 0.27, -0.08), Vector3(part - 0.01, 0.28, 0.86 - 0.02 * row), "ancient_cut" if row % 5 != 3 else "stone_dark_cut", Vector3(0, r.randfn(0, 1.5), r.randfn(0, 1.0)), 3, 0.06)
	Stones.block(tm, Vector3(0, 5.3, -0.08), Vector3(1.24, 0.17, 0.88), "ancient_cut", Vector3(0, 0, 2.0), 4, 0.05)
	tm.box(Vector3(0, 0.7, -0.4), Vector3(1.4, 1.4, 0.1), "coal", Vector3.ZERO, false)
	for row in 5:      # the back of it, seen from outside where the wall has come down
		var part := 0.62 if row % 2 else 0.86
		for q in 2:
			var wide := part if q else 1.48 - part
			Stones.block(tm, Vector3((0.74 - wide * 0.5) * (1.0 if q else -1.0), 0.13 + row * 0.27, -0.49), Vector3(wide - 0.01, 0.28, 0.16), "ancient_cut", Vector3(0, 0, (row - 2) * 0.3), 3, 0.05)
	Stones.block(tm, Vector3(0, -0.02, 0.62), Vector3(2.4, 0.2, 0.8), "ancient_cut", Vector3.ZERO, 4, 0.04)
	tm.tube([Vector3(-0.66, 1.25, 0.1), Vector3(0.0, 1.27, 0.12), Vector3(0.66, 1.25, 0.1)], [0.022, 0.022, 0.022], "iron_rust", 6)
	tm.tube([Vector3(0.1, 1.25, 0.11), Vector3(0.12, 0.85, 0.12)], [0.014, 0.014], "iron_rust", 5)
	W.cooking_pot(tm, Vector3(0.12, 0.42, 0.12), "stew")
	# on the mantel: a clock that stopped, two jugs, a bird's nest
	tm.lathe(Vector3(-0.7, 1.66, 0.36), [Vector2(0.09, 0), Vector2(0.13, 0.1), Vector2(0.07, 0.24), Vector2(0.085, 0.29), Vector2(0, 0.29)], 12, "paint_blue")
	tm.lathe(Vector3(-0.38, 1.66, 0.4), [Vector2(0.06, 0), Vector2(0.09, 0.07), Vector2(0.05, 0.17), Vector2(0.06, 0.2), Vector2(0, 0.2)], 11, "clay")
	Stall.cat(tm, Vector3(0.62, 1.67, 0.36), 8, "fur")
	tm.add_shape(TownMesh.box_shape(Vector3(2.2, 3.0, 1.1)), Transform3D(Basis(), Vector3(0, 1.5, 0)), "stone")
	tm.add_shape(TownMesh.box_shape(Vector3(1.0, 2.6, 0.8)), Transform3D(Basis(), Vector3(0, 4.2, -0.08)), "stone")
	tm.pop()
	# stairs to a floor that isn't there, with somebody's lamp on the last one
	for k in 5:
		Stones.block(tm, Kit.on(low, 3.25, 1.6 - k * 0.42, 0.1 + k * 0.11), Vector3(1.1, 0.24 + k * 0.22, 0.46), "ancient_cut", Vector3(0, r.randfn(0, 2), 0), 4, 0.05)
	F.lantern(tm, Kit.on(low, 3.3, -0.1, 0.72), "lantern", 0.8)
	tm.add_shape(TownMesh.box_shape(Vector3(1.1, 0.8, 1.2)), Transform3D(Basis(), Kit.on(low, 3.25, 0.4, 0.3)), "stone")
	# charred joists, fallen in
	for e: Array in [[-3.6, 1.2, -1.9, -1.6, 0.85, 0.1], [-2.4, 2.3, -0.8, 0.1, 0.12, 0.35], [1.9, -3.2, 2.5, 0.2, 1.05, 0.1]]:
		J.beam(tm, Kit.on(low, e[0], e[1], e[4]), Kit.on(low, e[2], e[3], e[5]), 0.2, 0.2, "coal" if e[0] > 0 else "timber_old", 8210 + int(e[0] * 3), {"arris": 0.05, "rough": 0.03})
	for k in 14:
		var p := Vector2(r.randf_range(-3.2, 2.4), r.randf_range(-1.6, 2.4))
		Stones.block(tm, Kit.on(low, p.x, p.y, 0.04), Vector3(r.randf_range(0.2, 0.45), 0.2, r.randf_range(0.2, 0.35)), "ancient_cut", Vector3(r.randf_range(-20, 20), r.randf() * 180, r.randf_range(-20, 20)), 3, 0.1)
	# the garden went on without them, and has moved in
	for k in 22:
		var a := r.randf() * TAU
		var p := Vector2(cos(a) * r.randf_range(1.0, 3.3), sin(a) * r.randf_range(0.6, 2.4) - 0.2) if k < 9 else Vector2([-4.7, 4.7, r.randf_range(-4, 4)][k % 3], r.randf_range(-3.5, 3.3) if k % 3 < 2 else 3.6)
		if absf(p.x + 0.3) < 0.9 and p.y > 0.0:
			continue
		tm.herb(["spikes", "daisy", "bush", "bells", "spikes"][k % 5], Kit.on(low, p.x, p.y), r.randf_range(0.8, 1.35), r.randf() * TAU, [Color(0.86, 0.5, 0.62), Color(0.95, 0.9, 0.7), Color(0.6, 0.5, 0.8)][k % 3])
	tm.herb("ivy", Kit.on(low, -0.4, -2.6, 0.1), 1.3, 0.0)


## Sky lanterns come down here, always here. Someone gathers them, mends them, and hangs them up again.
static func _where_they_land(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(8300)
	# a bare old thorn tree they get caught in
	var foot := Kit.on(low, -1.2, -1.4, -0.2)
	var trunk: Array = [foot, foot + Vector3(0.3, 1.2, 0.1), foot + Vector3(0.05, 2.4, 0.3), foot + Vector3(0.5, 3.6, 0.2), foot + Vector3(0.4, 4.7, -0.1)]
	Kit.limb(tm, trunk, 0.34, 0.08, "bark", 8310, 14, 0.2, 1.2, 0.7)
	tm.add_shape(TownMesh.cyl_shape(0.32, 2.6), Transform3D(Basis(), foot + Vector3(0.15, 1.3, 0.1)), "timber")
	var tips := []
	for k in 9:
		var a := k * 2.4
		var y := 1.7 + k * 0.33
		var base: Vector3 = (trunk[1 + int(k / 3.0)] as Vector3).lerp(trunk[2 + int(k / 3.0)], fmod(k / 3.0, 1.0))
		var d := Vector3(cos(a), 0, sin(a))
		var long := 2.5 - 0.14 * k
		var tip := base + d * long + Vector3(0, 0.7 + 0.25 * sin(k * 2.0), 0)
		Kit.limb(tm, [base, base + d * long * 0.4 + Vector3(0, 0.15, 0), base + d * long * 0.7 + Vector3(0.1, 0.55, -0.1), tip], 0.12 - 0.006 * k, 0.02, "bark", 8320 + k, 8, 0.2, 0.8)
		tips.append(tip)
		for q in 3:
			var t := base.lerp(tip, 0.45 + q * 0.2)
			var e := t + Vector3(cos(a + (q - 1) * 1.1), 0.5, sin(a + (q - 1) * 1.1)) * r.randf_range(0.5, 0.8)
			tm.tube([t, (t + e) * 0.5 + Vector3(0, 0.06, 0), e], [0.03, 0.02, 0.006], "bark", 5)
	var tints := ["lantern_paper", "parchment", "parchment", "lantern_paper"]
	for k in [0, 2, 3, 5, 6, 8]:
		var tip: Vector3 = tips[k]
		tm.tube([tip, tip - Vector3(0, 0.35, 0)], [0.006, 0.006], "rope", 4)
		_sky_lantern(tm, tip - Vector3(0, 1.0, 0), r, tints[k % 4], 0.0)
	# ones that nobody has fetched yet, lying as they fell
	for e: Array in [[2.6, -3.7, 70.0], [-4.9, 1.0, 82.0], [4.7, -1.2, -76.0], [-3.8, -4.1, 64.0]]:
		tm.push(Transform3D(Basis(Vector3.UP, float(e[0])) * Basis(Vector3.RIGHT, deg_to_rad(e[2])), Kit.on(low, e[0], e[1], 0.24)))
		_sky_lantern(tm, Vector3(0, -0.3, 0), r, "parchment", 0.35)
		tm.pop()
	# the mender's place: a bench under a scrap of awning, hoops, glue, paper
	tm.push_at(Kit.on(low, 2.9, 1.6), -14.0)
	for e: Array in [[-1.6, 1.0, 1.9], [1.6, 1.0, 1.95], [-1.6, -1.0, 2.45], [1.6, -1.0, 2.5]]:
		Kit.limb(tm, [Vector3(e[0], -0.35, e[1]), Vector3(float(e[0]) + 0.03, 1.1, e[1]), Vector3(e[0], e[2], e[1])], 0.065, 0.045, "bark", 8340 + int(e[0] * 2 + e[1]), 8, 0.08, 0.3)
	J.cloth(tm, 14, 9, "cloth_oat", 3, Vector2(3.5, 2.4), func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * 3.6, lerpf(2.5, 1.92, v) - 0.17 * sin(PI * v) * (0.6 + 0.4 * sin(PI * u)) - 0.05 * cos(TAU * u), lerpf(-1.15, 1.2, v)))
	F.table(tm, Vector3(0, 0.02, -0.1), 0, Vector2(2.1, 0.8))
	F.stool(tm, Vector3(0.1, 0.0, 0.75))
	_sky_lantern(tm, Vector3(-0.55, 0.88, -0.1), r, "parchment", 0.0)
	for k in 3:
		tm.tube(W._arc_v(Vector3.ZERO, 0.2 - k * 0.02, 18).map(func(v: Vector3) -> Vector3: return Vector3(0.6 + v.x, 0.86 + 0.016 * k, -0.05 + v.y)), W._radii(19, 0.009, 0.009), "wood", 5)
	tm.cyl(Vector3(0.2, 0.84, -0.25), 0.06, 0.1, "clay", 10)
	F.crate(tm, Vector3(1.25, 0, 0.3), 0.5, 12)
	tm.pop()
	# a line of the mended ones, out to the road
	var line := [Kit.on(low, 1.3, 3.4, 2.2), Kit.on(low, -2.0, 4.6, 2.3), Kit.on(low, -5.2, 5.6, 2.2)]
	for p: Vector3 in line:
		Kit.limb(tm, [p - Vector3(0, 2.6, 0), p - Vector3(0.06, 1.0, 0), p], 0.065, 0.045, "bark", 8350 + int(p.x), 8, 0.08, 0.3)
	for k in 2:
		var rope := Kit.rope(tm, line[k], line[k + 1], 0.3, 0.012)
		for q in 3:
			var p := rope[int((q + 0.7) / 3.4 * (rope.size() - 1))]
			_sky_lantern(tm, p - Vector3(0, 0.62, 0), r, tints[(k + q) % 4], 0.0, 0.8)
	for k in 12:
		var a := r.randf() * TAU
		tm.herb(["daisy", "bells", "meadow"][k % 3], Kit.on(low, cos(a) * r.randf_range(3.0, 6.0), sin(a) * r.randf_range(2.5, 4.8)), r.randf_range(0.8, 1.2), a, Color(0.95, 0.85, 0.6))


## A paper lantern on hoops, open below. crush flattens one that came down hard.
static func _sky_lantern(tm: TownMesh, at: Vector3, r: RandomNumberGenerator, key: String, crush: float, s := 1.0) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis.from_scale(Vector3(s, s, s * (1.0 - crush))), at))
	var side := func(v: float) -> float: return lerpf(0.02, 0.3, pow(sin(minf(v * 2.4, 1.0) * PI * 0.5), 0.7)) * (1.0 - 0.42 * smoothstep(0.38, 1.0, v))
	J.sheet(tm, 24, 10, key, Vector3.UP, Vector2(1.6, 0.8), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var rad: float = side.call(v)
		rad *= 1.0 - 0.07 * sqrt(absf(sin(a * 3.0))) + 0.05 * crush * sin(a * 5.0 + v * 6.0)
		return Vector3(cos(a) * rad, lerpf(0.72, 0.0, v), sin(a) * rad), true)
	for k in 6:      # split bamboo from the hoop to the crown
		var a := TAU * k / 6.0
		var rib := []
		for q in 7:
			var v := q / 6.0
			var rad: float = side.call(v)
			rib.append(Vector3(cos(a) * rad * 1.01, lerpf(0.72, 0.0, v), sin(a) * rad * 1.01))
		tm.tube(rib, W._radii(7, 0.007, 0.007), "wood", 4)
	tm.tube(W._arc_v(Vector3.ZERO, 0.178, 16).map(func(v: Vector3) -> Vector3: return Vector3(v.x, 0, v.y)), W._radii(17, 0.01, 0.01), "wood", 4)
	tm.tube([Vector3(-0.17, 0, 0), Vector3(0.17, 0, 0)], [0.006, 0.006], "iron_rust", 4)
	if key == "parchment":      # a painted band: birds, or what was left of them
		for k in 6:
			var a := TAU * (k + 0.5) / 6.0
			var d := Vector3(cos(a), 0, sin(a))
			var t := Vector3(-d.z, 0, d.x)
			var c := d * (side.call(0.5) as float) * 0.985 + Vector3(0, 0.36, 0)
			tm.tube([c - t * 0.06 + Vector3(0, 0.035, 0), c - t * 0.025 + Vector3(0, 0.03, 0), c - Vector3(0, 0.005, 0), c + t * 0.025 + Vector3(0, 0.03, 0), c + t * 0.06 + Vector3(0, 0.035, 0)], [0.002, 0.007, 0.007, 0.007, 0.002], "paint_red" if k % 2 else "paint_blue", 4)
	tm.cyl(Vector3(0, 0.0, 0), 0.04, 0.05, "bone", 8)
	tm.pop()


## A carpenter's house, cut and marked and lying down. He raises it next spring. He has said so for six.
static func _next_spring(tm: TownMesh, low: Callable) -> void:
	var r := J.dice(8400)
	# the front gable, pegged together flat on trestles of log, king post, collar and braces
	var g := func(x: float, y: float, up := 0.34) -> Vector3: return Kit.on(low, x - 0.4, 0.8 - y, up)
	var parts := [[-2.8, 0.0, 2.8, 0.0], [-2.8, 0.0, -2.8, 2.2], [2.8, 0.0, 2.8, 2.2], [-3.1, 2.2, 3.1, 2.2], [-3.0, 2.25, 0.0, 4.7], [3.0, 2.25, 0.0, 4.7], [0.0, 2.2, 0.0, 4.5], [-1.55, 3.4, 1.55, 3.4], [-2.8, 0.9, -1.7, 2.2], [2.8, 0.9, 1.7, 2.2]]
	for k in parts.size():
		var e: Array = parts[k]
		J.beam(tm, g.call(e[0], e[1], 0.4 + 0.03 * (k % 3)), g.call(e[2], e[3], 0.4 + 0.03 * (k % 3)), 0.21 if k < 6 else 0.16, 0.2, "timber" if k % 3 else "timber_old", 8410 + k, {"arris": 0.025, "up": Vector3.UP})
		for q: float in [0.06, 0.94]:
			var p: Vector3 = (g.call(e[0], e[1], 0.5) as Vector3).lerp(g.call(e[2], e[3], 0.5), q)
			tm.tube([p, p + Vector3(0.02, 0.13, 0.01)], [0.018, 0.014], "wood", 5)
	for y: float in [0.3, 2.0, 3.6]:
		Kit.limb(tm, [g.call(-2.6 + y * 0.35, y, 0.13), g.call(0, y, 0.12), g.call(2.6 - y * 0.35, y, 0.13)], 0.15, 0.13, "bark", 8425 + int(y * 2), 10, 0.05, 0.2)
	tm.add_shape(TownMesh.box_shape(Vector3(5.8, 0.6, 2.4)), Transform3D(Basis(), Kit.on(low, -0.4, -0.3, 0.2)), "timber")
	# the other posts, already carved, stacked to season under a turf of bark; saplings grow through it
	for row in 3:
		for k in 5 - row:
			var x := 3.7 + (k + row * 0.5) * 0.34
			J.beam(tm, Kit.on(low, x, -4.6, 0.2 + row * 0.3), Kit.on(low, x + r.randfn(0, 0.05), -1.4, 0.2 + row * 0.3), 0.25, 0.24, "timber_old" if row == 2 else "timber", 8430 + row * 5 + k, {"arris": 0.03})
	tm.add_shape(TownMesh.box_shape(Vector3(1.8, 0.9, 3.2)), Transform3D(Basis(), Kit.on(low, 4.4, -3.0, 0.4)), "timber")
	# saw trestles with a trunk half ripped into boards
	tm.push_at(Kit.on(low, 3.9, 2.0), 68.0)
	for s: float in [-0.9, 0.9]:
		for q: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(s, -0.15, q * 0.45), Vector3(s, 1.05, -q * 0.22), 0.11, 0.1, "timber_old", 8450 + int(s * 3 + q), {"arris": 0.02})
	Kit.limb(tm, [Vector3(-1.6, 0.98, 0), Vector3(0, 0.99, 0.02), Vector3(1.6, 0.97, 0)], 0.22, 0.2, "bark", 8455, 12, 0.05, 0.2)
	J.plank(tm, Vector3(0.75, 1.22, 0.02), Vector3(1.8, 0.05, 0.3), "wood", 8456, {"arris": 0.01})
	tm.box(Vector3(-0.2, 1.42, 0.02), Vector3(0.012, 0.72, 0.16), "steel", Vector3(0, 0, 14), false)
	tm.tube([Vector3(-0.42, 1.78, 0.02), Vector3(0.18, 1.8, 0.02)], [0.024, 0.024], "timber_old", 6)
	tm.pop()
	for k in 40:      # shavings and chips
		var c := Vector2(3.6, 2.2) if k % 2 else Vector2(-0.4, 1.4)
		var p := c + Vector2(r.randfn(0, 0.8), r.randfn(0, 0.5))
		var at := Kit.on(low, p.x, p.y, 0.02)
		var d := Vector3(cos(k * 1.7), 0, sin(k * 1.7)) * 0.07
		tm.tube([at - d, at + Vector3(0, 0.05, 0), at + d, at + d * 0.6 + Vector3(0, 0.04, 0.02)], [0.012, 0.018, 0.016, 0.004], "wood", 4)
	# where he sleeps meanwhile: a wagon cover over a ridge pole, lived in a long time
	tm.push_at(Kit.on(low, -4.6, 1.6), 58.0)
	for z: float in [-1.3, 1.3]:
		for s: float in [-1.0, 1.0]:
			Kit.limb(tm, [Vector3(s * 1.15, -0.2, z), Vector3(s * 0.5, 1.1, z), Vector3(-s * 0.13, 2.25, z)], 0.055, 0.04, "bark", 8460 + int(z * 2 + s), 8, 0.06, 0.3)
		Stall.lash(tm, Vector3(0, 1.98, z), Vector3.BACK, 0.09, r, 5)
	Kit.limb(tm, [Vector3(0, 2.03, -1.6), Vector3(0.02, 1.99, 0), Vector3(0, 2.03, 1.6)], 0.055, 0.045, "bark", 8466, 8, 0.05, 0.2)
	J.cloth(tm, 13, 16, "cloth_cream", 4, Vector2(3.0, 4.4), func(u: float, v: float) -> Vector3:
		var t := absf(v - 0.5) * 2.0
		return Vector3(signf(v - 0.5) * 1.22 * t, 2.09 - 1.95 * pow(t, 0.92) - 0.07 * sin(PI * t) * (1.0 + sin(u * 14.0)), (u - 0.5) * 2.9 + 0.05 * sin(v * 12.0)))
	F.rug(tm, Vector3(0, 0.05, 0), Vector2(1.3, 2.1), "rug_blue", 90)
	J.cushion(tm, Vector3(0.1, 0.16, -0.85), Vector3(0.6, 0.2, 0.36), "sackcloth", 8468)
	F.lantern(tm, Vector3(0, 1.85, 1.1), "lantern", 0.75)
	tm.add_shape(TownMesh.box_shape(Vector3(1.8, 1.4, 2.6)), Transform3D(Basis(), Vector3(0, 0.6, 0)), "cloth")
	tm.pop()
	# a model of it, finished, on a stump: chimney, porch and all
	var st := Kit.on(low, -2.6, 3.7)
	tm.cyl(st - Vector3(0, 0.15, 0), 0.4, 0.75, "log", 14)
	tm.push_at(st + Vector3(0, 0.6, 0), 14.0)
	tm.hewn(Vector3(0, 0.12, 0), Vector3(0.42, 0.24, 0.3), "boards", Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		tm.box(Vector3(0, 0.31, s * 0.09), Vector3(0.5, 0.018, 0.27), "shingle_wood", Vector3(s * 42.0, 0, 0), false)
	tm.box(Vector3(0, 0.235, 0), Vector3(0.418, 0.205, 0.205), "boards", Vector3(45, 0, 0), false)
	tm.box(Vector3(0.12, 0.42, -0.04), Vector3(0.06, 0.16, 0.06), "brick", Vector3.ZERO, false)
	tm.box(Vector3(-0.02, 0.08, 0.155), Vector3(0.07, 0.15, 0.012), "shutter_slate", Vector3.ZERO, false)
	tm.pop()
	W.axe(tm, Kit.on(low, 2.5, 3.4, 0.55), 40, Vector3(0, 0, 200), 0.85)
	tm.cyl(Kit.on(low, 2.45, 3.4, -0.15), 0.28, 0.5, "log", 12)
	for k in 9:
		var p := Vector2([-6.0, 6.0][k % 2], -5.0 + k * 1.1)
		tm.herb(["bush", "meadow", "daisy"][k % 3], Kit.on(low, p.x, p.y), r.randf_range(0.8, 1.2), r.randf() * TAU, Color(0.95, 0.85, 0.6))
