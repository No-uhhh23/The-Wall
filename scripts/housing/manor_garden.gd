extends RefCounted
## The land round a manor that is yours: a flagged walk between flower beds, shrubs under the windows, and on
## the lawn the one thing that tells where one is. The lawn itself is the town's own grass, mown by its shaders
## (manor_lawn in turf_paint.gdshaderinc). Frame: the middle of the plot, road on +Z. No class_name: preload it.

const J := preload("res://scripts/outpost/town/joinery.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Stories := preload("res://scripts/housing/plot_stories.gd")
const BED := Vector2(1.05, 2.0)      # from and to: metres to either side of the walk
const PETALS := [Color(0.95, 0.62, 0.72), Color(0.98, 0.86, 0.5), Color(0.72, 0.62, 0.95), Color(0.95, 0.5, 0.42), Color(0.95, 0.93, 0.9)]
const TOKEN := Vector2(6.4, 10.3)


## low(x, z, up) is a spot on the ground in the plot's frame.
static func draw(tm: TownMesh, i: int, frame: Transform3D, h: Callable) -> void:
	tm.push(frame)
	var back := frame.affine_inverse()
	var low := func(x: float, z: float, up := 0.0) -> Vector3:
		return back * (h.call(x, z, up) as Vector3)
	var r := J.dice(700 + i)
	var z0 := Homestead.HOUSE_AT + 9.5
	walk(tm, low, r, z0, Homestead.HALF - 1.0)
	beds(tm, low, r, i, z0 + 1.3, Homestead.HALF - 2.0)
	for x: float in [-10.1, -4.5, 4.5, 10.1]:      # under the front windows
		for k in 2:
			tm.herb("bush", low.call(x + (k - 0.5) * 0.9, Homestead.HOUSE_AT + 9.0 + 0.2 * k, -0.02), 1.5 + 0.3 * r.randf(), r.randf() * TAU)
			tm.herb("flowers", low.call(x + (k - 0.5) * 1.1, Homestead.HOUSE_AT + 9.55, -0.02), 1.0, r.randf() * TAU, PETALS[(i + k) % 5])
	var at: Vector3 = low.call(TOKEN.x, TOKEN.y)
	tm.push_at(at)
	match String(Homestead.PLOTS[i].id):
		"stormlee": _storm_rod(tm)
		"bellhollow": _bell_cote(tm)
		"embercrest": _ember_seat(tm)
		"oathstone": _oath_ring(tm, r)
		"lanternfall": _lanterns(tm, r)
		"galewatch": _whirligig(tm)
		"dawnreach": _sundial(tm)
	tm.pop()
	tm.pop()


## Big flags in two rows with a joint of moss between them.
static func walk(tm: TownMesh, low: Callable, r: RandomNumberGenerator, z0: float, z1: float) -> void:
	for side: float in [-1.0, 1.0]:
		var z := z0 + (0.3 if side > 0.0 else 0.0)
		while z < z1:
			var l := minf(r.randf_range(0.62, 1.0), z1 + 0.2 - z)
			tm.hewn(low.call(side * 0.41, z + l * 0.5, 0.0), Vector3(0.80 + r.randf_range(-0.04, 0.02), 0.12, l - 0.03), "flagstone", Vector3(0, r.randf_range(-1.5, 1.5), 0), false)
			z += l


static func beds(tm: TownMesh, low: Callable, r: RandomNumberGenerator, i: int, z0: float, z1: float) -> void:
	var step := 0.8
	var n := int((z1 - z0) / step)
	for side: float in [-1.0, 1.0]:
		for k in n:
			var z := z0 + (k + 0.5) * step
			var m := side * (BED.x + BED.y) * 0.5
			var c: Vector3 = low.call(m, z)
			tm.box(c + Vector3(0, 0.0, 0), Vector3(BED.y - BED.x, 0.16, step + 0.02), "earth", Vector3.ZERO, false)
			for e: float in [BED.x, BED.y]:      # a kerb of small stones
				tm.hewn(low.call(side * e, z, 0.03), Vector3(0.15, 0.2, step - 0.02), "stone_warm", Vector3(0, r.randf_range(-3, 3), 0), false)
			# tall at the back, low by the walk
			tm.herb("bush" if k % 3 == 1 else "pot", c + Vector3(side * 0.22, 0.07, r.randf_range(-0.1, 0.1)), r.randf_range(1.0, 1.35), r.randf() * TAU, PETALS[(k + i) % 5])
			tm.herb("flowers", c + Vector3(side * -0.18, 0.07, -0.18), r.randf_range(0.9, 1.15), r.randf() * TAU, PETALS[(k + i + 1) % 5])
			tm.herb("flowers", c + Vector3(side * -0.1, 0.07, 0.22), r.randf_range(0.8, 1.1), r.randf() * TAU, PETALS[(k * 2 + i) % 5])
		for z: float in [z0, z0 + n * step]:
			tm.hewn(low.call(side * (BED.x + BED.y) * 0.5, z, 0.03), Vector3(BED.y - BED.x + 0.14, 0.2, 0.15), "stone_warm", Vector3.ZERO, false)


# ---------------------------------------------------------------- one thing for every plot

## Stormlee: the storm goes over the roof, and here is where it comes down. The stones have run like wax.
static func _storm_rod(tm: TownMesh) -> void:
	for k in 9:
		var a := TAU * k / 9.0
		tm.blob(Vector3(cos(a) * 0.72, 0.07, sin(a) * 0.72), Vector3(0.24, 0.15 + 0.04 * sin(k * 2.0), 0.2), "stone_dark", 9, 6)
	J.turned(tm, Vector3(0, -0.1, 0), [Vector2(0.52, 0), Vector2(0.5, 0.2), Vector2(0.34, 0.34), Vector2(0.27, 0.62), Vector2(0.2, 0.8), Vector2(0, 0.82)], 16, "stone_dark")
	tm.tube([Vector3(0, 0.6, 0), Vector3(0.02, 2.4, 0.01), Vector3(-0.01, 4.4, 0), Vector3(0, 5.6, 0)], [0.05, 0.045, 0.032, 0.006], "copper", 9)
	for k in 4:      # hoops, smaller as they climb
		var y := 1.7 + k * 0.72
		var q := 0.4 - k * 0.07
		tm.lathe(Vector3(0, y, 0), [Vector2(q - 0.018, 0), Vector2(q + 0.018, 0), Vector2(q + 0.018, 0.03), Vector2(q - 0.018, 0.03), Vector2(q - 0.018, 0)], 22, "verdigris")
		for s: float in [0.0, PI / 2]:
			tm.push(Transform3D(Basis(Vector3.UP, s + k * 0.5), Vector3(0, y + 0.015, 0)))
			tm.tube([Vector3(-q, 0, 0), Vector3(q, 0, 0)], [0.011, 0.011], "copper", 5)
			tm.pop()
	W.crystal_cluster(tm, Vector3(0.62, 0.08, 0.35), J.dice(3), 0.9, "gem_blue")
	W.crystal_cluster(tm, Vector3(-0.5, 0.08, -0.5), J.dice(4), 0.6, "gem_blue")
	tm.add_shape(TownMesh.cyl_shape(0.55, 1.4), Transform3D(Basis(), Vector3(0, 0.6, 0)), "stone")


## Bellhollow: a small bell of one's own, that hums when the great ones are rung.
static func _bell_cote(tm: TownMesh) -> void:
	for s: float in [-1.0, 1.0]:
		tm.hewn(Vector3(s * 0.72, 0.08, 0), Vector3(0.4, 0.36, 0.4), "stone_big", Vector3.ZERO, false)
		J.beam(tm, Vector3(s * 0.72, 0.2, 0), Vector3(s * 0.66, 2.62, 0), 0.17, 0.17, "timber", 3 + int(s), {"arris": 0.02})
		J.beam(tm, Vector3(s * 0.68, 1.85, 0), Vector3(s * 0.2, 2.5, 0), 0.1, 0.11, "timber", 6 + int(s), {"arris": 0.014})
		tm.add_shape(TownMesh.box_shape(Vector3(0.3, 2.7, 0.3)), Transform3D(Basis(), Vector3(s * 0.7, 1.35, 0)), "timber")
		for k in 5:      # shingles laid on both slopes
			tm.push(Transform3D(Basis(Vector3.RIGHT, s * 0.72), Vector3(0, 3.06 - 0.115 * k, s * (0.09 + k * 0.13))))
			tm.box(Vector3.ZERO, Vector3(2.1, 0.035, 0.24), "shingle_moss", Vector3.ZERO, false)
			tm.pop()
	J.beam(tm, Vector3(-1.0, 2.6, 0), Vector3(1.0, 2.6, 0), 0.18, 0.2, "timber", 9, {"arris": 0.024})
	J.beam(tm, Vector3(-1.08, 3.1, 0), Vector3(1.08, 3.1, 0), 0.12, 0.09, "timber", 10, {"arris": 0.02})
	J.turned(tm, Vector3(0, 1.72, 0), [Vector2(0.24, 0.05), Vector2(0.34, 0), Vector2(0.35, 0.05), Vector2(0.29, 0.14), Vector2(0.235, 0.32), Vector2(0.2, 0.5), Vector2(0.13, 0.62), Vector2(0.05, 0.67), Vector2(0.045, 0.78), Vector2(0, 0.8)], 24, "brass")
	tm.tube([Vector3(0, 2.2, 0), Vector3(0.02, 1.62, 0), Vector3(0.05, 1.05, 0.02)], [0.016, 0.018, 0.013], "rope", 6)
	tm.blob(Vector3(0.02, 1.68, 0), Vector3(0.06, 0.07, 0.06), "iron", 9, 6)
	F.bench(tm, Vector3(0, 0, -1.2), 0.0, 1.4)


## Embercrest: a bowl of coals from the forges below, and a seat that has the clouds over them in view.
static func _ember_seat(tm: TownMesh) -> void:
	for k in 10:
		var a := TAU * k / 10.0
		tm.hewn(Vector3(cos(a) * 1.05, -0.02, sin(a) * 1.05), Vector3(0.58, 0.14, 0.5), "stone_warm", Vector3(0, 90.0 - rad_to_deg(a), 0), false)
	TownProps.fire_bowl(tm, Vector3.ZERO, 5)
	F.bench(tm, Vector3(0, 0, -1.75), 0.0, 1.7)
	F.anvil(tm, Vector3(1.55, 0, 0.5), 30.0)


## Oathstone: swords given up in a ring of low stones. Whoever quarrels here sits down first.
static func _oath_ring(tm: TownMesh, r: RandomNumberGenerator) -> void:
	for k in 7:
		var a := TAU * (k + 0.5) / 7.0
		tm.hewn(Vector3(cos(a) * 1.55, 0.16, sin(a) * 1.55), Vector3(0.8, 0.52 + r.randf_range(-0.06, 0.08), 0.5), "stone_big", Vector3(r.randf_range(-3, 3), 90.0 - rad_to_deg(a), r.randf_range(-3, 3)))
	tm.hewn(Vector3(0, 0.12, 0), Vector3(0.95, 0.5, 0.8), "ancient_cut", Vector3(0, 14, 0), true)
	for k in 3:
		tm.push(Transform3D(Basis.from_euler(Vector3([0.12, -0.09, 0.05][k], k * 1.9, [-0.1, 0.14, 0.05][k])), Vector3([-0.24, 0.2, 0.02][k], 1.22, [0.1, 0.12, -0.18][k])))
		W.sword(tm, Vector3.ZERO, 0.0, Vector3(180, 0, 0), 0.95)
		tm.pop()


## Lanternfall: last night's, two on the grass and one that a pole caught.
static func _lanterns(tm: TownMesh, r: RandomNumberGenerator) -> void:
	J.beam(tm, Vector3(0, -0.2, 0), Vector3(0.1, 2.7, 0), 0.1, 0.1, "timber_old", 3, {"arris": 0.02})
	tm.tube([Vector3(0.1, 2.55, 0), Vector3(0.3, 2.85, 0.05), Vector3(0.62, 2.9, 0.1), Vector3(0.8, 2.72, 0.12)], [0.03, 0.028, 0.022, 0.014], "bark", 7)
	Stories._sky_lantern(tm, Vector3(0.8, 1.72, 0.12), r, "cloth_orange", 0.0)
	Stories._sky_lantern(tm, Vector3(-1.1, 0.02, 0.7), r, "parchment", 0.0)
	Stories._sky_lantern(tm, Vector3(-0.5, 0.02, -1.0), r, "cloth_rose", 0.0, 0.85)
	W.basket(tm, Vector3(0.55, 0, -0.5), "wood", r, 1.2)
	tm.add_shape(TownMesh.cyl_shape(0.12, 2.6), Transform3D(Basis(), Vector3(0.05, 1.3, 0)), "timber")


## Galewatch: a mast with a brass arrow and four sails, for the wind that comes round the mill.
static func _whirligig(tm: TownMesh) -> void:
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		J.beam(tm, Vector3(cos(a) * 0.75, -0.1, sin(a) * 0.75), Vector3(cos(a) * 0.04, 1.35, sin(a) * 0.04), 0.09, 0.09, "timber", 3 + k, {"arris": 0.014})
	J.beam(tm, Vector3(0, -0.2, 0), Vector3(0, 3.7, 0), 0.13, 0.13, "timber", 8, {"arris": 0.022})
	tm.push(Transform3D(Basis(Vector3.UP, 0.7), Vector3(0, 3.78, 0)))
	J.beam(tm, Vector3(-0.85, 0, 0), Vector3(0.75, 0, 0), 0.05, 0.05, "wood_dark", 9)
	J.turned(tm, Vector3(0, -0.1, 0), [Vector2(0.03, 0), Vector2(0.09, 0.05), Vector2(0.06, 0.16), Vector2(0, 0.24)], 12, "brass")
	J.plank(tm, Vector3(-0.92, 0.02, 0), Vector3(0.5, 0.42, 0.02), "shutter_slate", 10, {"arris": 0.006})
	tm.push(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3(0.78, 0, 0)))
	J.turned_flat(tm, Vector3.ZERO, 0.06, 0.05, "brass")
	for k in 4:
		tm.push(Transform3D(Basis(Vector3.RIGHT, TAU * k / 4.0), Vector3(0.03, 0, 0)))
		J.beam(tm, Vector3.ZERO, Vector3(0, 0.78, 0), 0.03, 0.03, "wood_dark", 12 + k)
		J.sheet(tm, 5, 6, "sailcloth" if TownMats.CLOTHS.has("sailcloth") else "cloth_cream", Vector3.RIGHT, Vector2(0.3, 0.6), func(u: float, v: float) -> Vector3:
			return Vector3(0.02 + 0.09 * u + 0.03 * sin(v * PI), 0.2 + v * 0.56, u * 0.27 * (0.7 + 0.3 * v)), true)
		tm.pop()
	tm.pop()
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.35, 2.4), Transform3D(Basis(), Vector3(0, 1.2, 0)), "timber")


## Dawnreach: a dial that has the sun before anybody else's.
static func _sundial(tm: TownMesh) -> void:
	for k in 12:      # the hours, laid in the grass
		var a := TAU * k / 12.0
		tm.hewn(Vector3(cos(a) * 1.45, -0.01, sin(a) * 1.45), Vector3(0.46, 0.12, 0.3), "minster_step" if k % 3 == 0 else "flagstone", Vector3(0, 90.0 - rad_to_deg(a), 0), false)
	J.turned(tm, Vector3(0, -0.05, 0), [Vector2(0, 0), Vector2(0.52, 0), Vector2(0.52, 0.12), Vector2(0.38, 0.17), Vector2(0.36, 0.26), Vector2(0.22, 0.32), Vector2(0.17, 0.5), Vector2(0.21, 0.72), Vector2(0.18, 0.86), Vector2(0.3, 0.96), Vector2(0.46, 1.02), Vector2(0.47, 1.1), Vector2(0, 1.11)], 24, "minster_step")
	tm.push_at(Vector3(0, 1.065, 0))
	J.turned(tm, Vector3.ZERO, [Vector2(0.4, 0), Vector2(0.4, 0.014), Vector2(0.36, 0.02), Vector2(0, 0.02)], 32, "brass")
	for k in 12:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 12.0)
		tm.tube([d * 0.26 + Vector3(0, 0.021, 0), d * 0.35 + Vector3(0, 0.021, 0)], [0.007, 0.011], "coal", 4)
	tm.push(Transform3D(Basis(Vector3.UP, PI / 2), Vector3.ZERO))      # the hand of shadow
	for f: float in [-0.006, 0.006]:
		var a := Vector3(-0.2, 0.02, f)
		var b := Vector3(0.22, 0.02, f)
		var c := Vector3(0.22, 0.36, f)
		if f > 0.0:
			tm.tri(a, b, c, "brass")
		else:
			tm.tri(b, a, c, "brass")
	tm.tube([Vector3(-0.2, 0.02, 0), Vector3(0.22, 0.36, 0)], [0.009, 0.009], "brass", 5)
	tm.pop()
	tm.pop()
	tm.add_shape(TownMesh.cyl_shape(0.42, 1.1), Transform3D(Basis(), Vector3(0, 0.55, 0)), "stone")
