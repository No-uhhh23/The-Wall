@tool
extends RefCounted
## The big things of a trade: a smith's forge and grindstone, an armourer's
## stands, a tailor's dummies, the baker's oven, straw bales, a bathing pool,
## a globe. Drawn into a TownMesh at p, like TownFurniture.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")


## A stone hearth waist high, a well of live coals in it, a hood on iron
## straps. top: how high the flue has to reach.
static func forge(tm: TownMesh, p: Vector3, top: float) -> void:
	tm.push_at(p)
	for f: Array in [[Vector3(0, 0.46, 0.72), Vector3(2.4, 0.92, 0.36)], [Vector3(0, 0.46, -0.72), Vector3(2.4, 0.92, 0.36)], [Vector3(-1.0, 0.46, 0), Vector3(0.4, 0.92, 1.08)], [Vector3(1.0, 0.46, 0), Vector3(0.4, 0.92, 1.08)]]:
		tm.hewn(f[0], f[1], "stone", Vector3.ZERO, false)
	# the rim, worn by a thousand tongs
	for f: Array in [[Vector3(-0.62, 0.97, 0.7), Vector3(1.2, 0.13, 0.46)], [Vector3(0.62, 0.97, 0.7), Vector3(1.2, 0.13, 0.46)], [Vector3(-0.62, 0.97, -0.7), Vector3(1.2, 0.13, 0.46)], [Vector3(0.62, 0.97, -0.7), Vector3(1.2, 0.13, 0.46)],
			[Vector3(-1.0, 0.97, 0), Vector3(0.44, 0.13, 0.92)], [Vector3(1.0, 0.97, 0), Vector3(0.44, 0.13, 0.92)]]:
		tm.hewn(f[0], f[1], "stone_dark", Vector3.ZERO, false)
	var r := J.dice(3)
	tm.blob(Vector3(0, 0.8, 0), Vector3(0.82, 0.1, 0.52), "coal", 14, 4)
	for k in 46:
		var a := r.randf() * TAU
		var d := sqrt(r.randf())
		var hot := d < 0.62 and k % 4 != 0
		tm.blob(Vector3(cos(a) * d * 0.76, 0.93 - d * d * 0.1 + r.randf_range(-0.01, 0.02), sin(a) * d * 0.46), Vector3(0.075, 0.05, 0.065) * r.randf_range(0.7, 1.25), "fire" if hot and k % 3 == 0 else "coal", 6, 3)
	tm.flame(Vector3(0.05, 0.95, 0.0), 0.7, 0.5)
	tm.flame(Vector3(-0.22, 0.93, 0.08), 0.4, 0.34)
	tm.flame(Vector3(0.3, 0.93, -0.06), 0.38, 0.3)
	# a blade heating in the coals
	W.sword(tm, Vector3(0.5, 1.06, 0.45), 0.0, Vector3(-100, 25, 0), 0.6, "iron")
	# hood: iron plates, riveted at the seams, on four posts
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			tm.tube([Vector3(sx * 1.08, 1.02, sz * 0.8), Vector3(sx * 1.08, 1.98, sz * 0.8)], [0.028, 0.024], "iron", 7)
	var rows := [[1.96, 1.16, 0.88], [2.08, 1.16, 0.88], [2.45, 0.8, 0.62], [2.85, 0.46, 0.4], [3.15, 0.33, 0.33], [top, 0.31, 0.31]]
	for k in rows.size() - 1:
		var a: Array = rows[k]
		var b: Array = rows[k + 1]
		for q in 4:
			var c0: Vector2 = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][q]
			var c1: Vector2 = [Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)][q]
			var mat := "iron" if k < 4 else "stone"
			tm.quad(Vector3(c1.x * a[1], a[0], c1.y * a[2]), Vector3(c0.x * a[1], a[0], c0.y * a[2]), Vector3(c0.x * b[1], b[0], c0.y * b[2]), Vector3(c1.x * b[1], b[0], c1.y * b[2]), mat)
			if k < 4:
				tm.tube([Vector3(c0.x * a[1], a[0], c0.y * a[2]), Vector3(c0.x * b[1], b[0], c0.y * b[2])], [0.02, 0.02], "iron", 5)
				for e in 3:
					tm.blob(Vector3(c0.x * a[1], a[0], c0.y * a[2]).lerp(Vector3(c1.x * a[1], a[0], c1.y * a[2]), (e + 0.5) / 3.0), Vector3(0.018, 0.018, 0.018), "iron", 6, 3)
	tm.quad(Vector3(-1.16, 1.962, 0.88), Vector3(1.16, 1.962, 0.88), Vector3(1.16, 1.962, -0.88), Vector3(-1.16, 1.962, -0.88), "void", [], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	# tools along the front rail
	tm.tube([Vector3(-1.05, 1.5, 0.84), Vector3(1.05, 1.5, 0.84)], [0.014, 0.014], "iron", 6)
	for k in 3:
		W.tongs(tm, Vector3(-0.8 + k * 0.24, 1.03, 0.86), 0.0)
	var s := BoxShape3D.new()
	s.size = Vector3(2.4, 1.0, 1.8)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.5, 0)), "stone")
	tm.pop()


## A wheel of sandstone in a wooden trestle, a crank, a trough of water.
static func grindstone(tm: TownMesh, p: Vector3, yaw: float) -> void:
	tm.push_at(p, yaw)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(-0.09, 0.74, 0)))
	J.turned(tm, Vector3.ZERO, [Vector2(0.03, 0), Vector2(0.4, 0.0), Vector2(0.43, 0.02), Vector2(0.435, 0.09), Vector2(0.43, 0.16), Vector2(0.4, 0.18), Vector2(0.03, 0.18)], 26, "slab_stone")
	tm.pop()
	tm.tube([Vector3(-0.32, 0.74, 0), Vector3(0.36, 0.74, 0)], [0.024, 0.024], "iron", 8)
	tm.tube([Vector3(0.36, 0.74, 0), Vector3(0.38, 0.92, 0.0), Vector3(0.38, 0.93, 0)], [0.016, 0.016, 0.016], "iron", 6)
	tm.tube([Vector3(0.38, 0.92, 0), Vector3(0.54, 0.92, 0)], [0.022, 0.026], "wood", 7)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(sx * 0.24, 0, sz * 0.42), Vector3(sx * 0.21, 0.78, sz * 0.05), 0.07, 0.06, "wood_dark", 5 + int(sx + sz * 3.0), {"up": Vector3.RIGHT})
		J.plank(tm, Vector3(sx * 0.23, 0.36, 0), Vector3(0.05, 0.07, 0.62), "wood_dark", 11)
	J.plank(tm, Vector3(0, 0.26, 0), Vector3(0.36, 0.05, 0.72), "wood", 12)
	for sz: float in [-1.0, 1.0]:
		J.plank(tm, Vector3(0, 0.33, sz * 0.35), Vector3(0.36, 0.12, 0.03), "wood", 13)
	tm.box(Vector3(0, 0.33, 0), Vector3(0.34, 0.01, 0.68), "still_water", Vector3.ZERO, false)
	var s := BoxShape3D.new()
	s.size = Vector3(0.5, 1.1, 0.9)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.55, 0)), "wood")
	tm.pop()


## A full harness on its stand. style: 0 steel, 1 dark iron with a tabard,
## 2 brass, 3 steel with a tabard.
static func armour_stand(tm: TownMesh, p: Vector3, yaw: float, style: int, cloth: String) -> void:
	tm.push_at(p, yaw)
	J.stamp(tm, "armour/%d/%s" % [style % 4, cloth], Transform3D.IDENTITY, style, _draw_armour.bind(["steel", "iron", "brass", "steel"][style % 4], cloth if style % 2 else ""))
	tm.pop()


static func _draw_armour(t: TownMesh, metal: String, cloth: String) -> void:
	J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.27, 0), Vector2(0.28, 0.03), Vector2(0.25, 0.055), Vector2(0.1, 0.075), Vector2(0.04, 0.11), Vector2(0.032, 0.5), Vector2(0.032, 1.6)], 14, "wood_dark")
	J.beam(t, Vector3(-0.27, 1.38, 0), Vector3(0.27, 1.38, 0), 0.05, 0.05, "wood_dark", 3)
	# breast and back plate, with a keel down the front and a narrow waist
	var rows := [[0.92, 0.175], [0.97, 0.17], [1.04, 0.162], [1.12, 0.178], [1.22, 0.208], [1.31, 0.222], [1.39, 0.208], [1.45, 0.16], [1.49, 0.1]]
	J.sheet(t, 24, rows.size() - 1, metal, Vector3.RIGHT, Vector2(1.2, 0.6), func(u: float, v: float) -> Vector3:
		var row: Array = rows[roundi(v * (rows.size() - 1))]
		var a := u * TAU + PI
		var keel := pow(maxf(sin(a), 0.0), 6.0) * 0.028 * sin(v * PI)
		return Vector3(cos(a) * row[1], row[0], sin(a) * row[1] * 0.7 + keel))
	var ring := func(y: float, r: float, thick: float, mat: String) -> void:
		var pts := []
		var rad := []
		for k in 21:
			var a := TAU * k / 20.0
			pts.append(Vector3(cos(a) * r, y, sin(a) * r * 0.72))
			rad.append(thick)
		t.tube(pts, rad, mat, 6)
	ring.call(1.49, 0.1, 0.012, "brass" if metal != "brass" else "iron")
	ring.call(0.925, 0.178, 0.011, "brass" if metal != "brass" else "iron")
	ring.call(1.0, 0.172, 0.014, "leather")
	t.box(Vector3(0, 1.0, 0.128), Vector3(0.05, 0.05, 0.012), "brass", Vector3.ZERO, false)
	# gorget, then the skirt of lames, each lapping the one above
	J.turned(t, Vector3(0, 1.47, 0), [Vector2(0.115, 0), Vector2(0.085, 0.03), Vector2(0.075, 0.09), Vector2(0.082, 0.1), Vector2(0.074, 0.1), Vector2(0.066, 0.05), Vector2(0, 0.05)], 14, metal)
	for k in 3:
		t.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.76)), Vector3(0, 0.93 - k * 0.062, 0)))
		J.turned(t, Vector3.ZERO, [Vector2(0.195 + k * 0.014, -0.075), Vector2(0.196 + k * 0.014, -0.068), Vector2(0.18 + k * 0.014, 0.0)], 20, metal)
		if k == 2:      # no light through it from below
			J.turned(t, Vector3.ZERO, [Vector2(0, -0.03), Vector2(0.17, -0.03), Vector2(0.223, -0.075)], 20, "leather_dark")
		t.pop()
	for sx: float in [-1.0, 1.0]:
		# tasset over the thigh
		J.sheet(t, 6, 6, metal, Vector3.BACK, Vector2(0.2, 0.25), func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * (0.17 - 0.05 * v * v)
			return Vector3(sx * 0.1 + x, 0.79 - v * 0.22 - 0.02 * sin(u * PI), 0.165 + 0.03 * v - x * x * 2.6), true)
		# pauldron: three lames down the shoulder
		for k in 3:
			t.push(Transform3D(Basis(Vector3.BACK, sx * (-0.55 - k * 0.3)), Vector3(sx * (0.235 + k * 0.03), 1.415 - k * 0.052, 0)))
			J.turned(t, Vector3.ZERO, [Vector2(0.105 - k * 0.012, -0.045), Vector2(0.107 - k * 0.012, -0.035), Vector2(0.092 - k * 0.012, 0.012), Vector2(0.055, 0.045), Vector2(0, 0.058)], 14, metal)
			t.pop()
		# the upper arm hangs from it; gauntlets and greaves stand on the foot board
		t.tube([Vector3(sx * 0.29, 1.34, 0), Vector3(sx * 0.31, 1.22, 0.0), Vector3(sx * 0.315, 1.1, 0.01)], [0.056, 0.053, 0.058], metal, 12)
		J.turned(t, Vector3(sx * 0.17, 0.03, 0.06), [Vector2(0.05, 0), Vector2(0.046, 0.06), Vector2(0.062, 0.2), Vector2(0.066, 0.27), Vector2(0.074, 0.31), Vector2(0.066, 0.315), Vector2(0.056, 0.26), Vector2(0, 0.24)], 12, metal)
		t.blob(Vector3(sx * 0.17, 0.05, 0.13), Vector3(0.046, 0.035, 0.09), metal, 10, 5)
	W.helmet(t, Vector3(0, 1.6, 0.01), 0.0, metal, "feather_red" if cloth != "" else "")
	if cloth != "":
		J.sheet(t, 12, 12, cloth, Vector3.BACK, Vector2(1.0, 1.0), func(u: float, v: float) -> Vector3:
			var y := 1.4 - v * 0.95
			var body := 0.166 if y > 0.95 else 0.19 + (0.95 - y) * 0.06
			return Vector3((u - 0.5) * (0.22 + 0.06 * v), y, body - pow(u - 0.5, 2.0) * 0.18 + 0.012 * sin(u * 16.0) * v))


## A tailor's dummy with a gown half made on it.
static func dummy(tm: TownMesh, p: Vector3, yaw: float, cloth: String, trim: String) -> void:
	tm.push_at(p, yaw)
	J.stamp(tm, "dummy/%s/%s" % [cloth, trim], Transform3D.IDENTITY, 0, _draw_dummy.bind(cloth, trim))
	tm.pop()


static func _draw_dummy(t: TownMesh, cloth: String, trim: String) -> void:
	for k in 3:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 3.0 + 0.5)
		J.sweep(t, PackedVector3Array([Vector3(0, 0.2, 0) + d * 0.03, d * 0.13 + Vector3(0, 0.15, 0), d * 0.23 + Vector3(0, 0.05, 0), d * 0.29 + Vector3(0, 0.02, 0)]), 0.045, 0.04, "wood_dark", 4 + k)
	J.turned(t, Vector3.ZERO, [Vector2(0.02, 0.1), Vector2(0.045, 0.14), Vector2(0.045, 0.22), Vector2(0.026, 0.27), Vector2(0.035, 0.33), Vector2(0.024, 0.4), Vector2(0.024, 0.85)], 10, "wood_dark")
	# the stuffed linen body: hips, waist, chest, sloping shoulders, neck
	var rows := [Vector2(0.03, 0.82), Vector2(0.15, 0.83), Vector2(0.168, 0.88), Vector2(0.165, 0.95), Vector2(0.135, 1.05), Vector2(0.125, 1.11), Vector2(0.145, 1.2), Vector2(0.175, 1.3), Vector2(0.183, 1.36), Vector2(0.17, 1.43), Vector2(0.12, 1.48), Vector2(0.062, 1.51), Vector2(0.052, 1.56), Vector2(0.055, 1.585)]
	t.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.74)), Vector3.ZERO))
	J.turned(t, Vector3.ZERO, rows, 20, "sackcloth")
	J.turned(t, Vector3.ZERO, [Vector2(0.058, 1.582), Vector2(0.06, 1.6), Vector2(0.04, 1.62), Vector2(0.018, 1.635), Vector2(0.028, 1.665), Vector2(0, 1.685)], 12, "wood_dark")
	# bodice laid over it, open at the neck
	var bodice := []
	for k in range(4, 10):
		bodice.append(Vector2(rows[k].x + 0.008, rows[k].y))
	J.turned(t, Vector3.ZERO, bodice, 20, cloth)
	t.pop()
	# the skirt, gathered at the waist into deep folds
	J.sheet(t, 60, 9, cloth, Vector3.RIGHT, Vector2(2.4, 0.95), func(u: float, v: float) -> Vector3:
		var a := u * TAU + PI
		var fall := pow(v, 0.8)
		var r := 0.134 + 0.17 * fall + 0.022 * sin(a * 11.0 + sin(a * 2.0)) * smoothstep(0.02, 0.5, v)
		return Vector3(cos(a) * r, 1.08 - v * 0.72 + 0.015 * sin(a * 3.0) * v, sin(a) * r * lerpf(0.78, 0.95, v)))
	var belt := []
	var rad := []
	for k in 21:
		var a := TAU * k / 20.0
		belt.append(Vector3(cos(a) * 0.141, 1.085, sin(a) * 0.108))
		rad.append(0.013)
	t.tube(belt, rad, trim, 6)
	# pins, and a tape round the neck
	t.tube([Vector3(-0.07, 1.2, 0.122), Vector3(-0.078, 1.3, 0.14), Vector3(-0.075, 1.4, 0.134), Vector3(-0.06, 1.5, 0.05), Vector3(0.0, 1.525, -0.055), Vector3(0.06, 1.5, 0.05), Vector3(0.078, 1.38, 0.137), Vector3(0.078, 1.3, 0.14), Vector3(0.07, 1.16, 0.115)], [0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008, 0.008], "parchment", 4)


## Shelves of rolled cloth, `count` bolts to a row. Against a wall like shelf().
static func bolt_shelf(tm: TownMesh, p: Vector3, width: float, cloths: Array) -> void:
	tm.push_at(p)
	var n := J.seed_at(tm, Vector3.ZERO)
	J.stamp(tm, "shelf/%.2f/%d" % [width, 2], Transform3D(Basis.from_scale(Vector3(1, 1, 1.25)), Vector3.ZERO), n, TownFurniture._draw_shelf.bind(width, 2.2, 2))
	tm.tall.append(tm.xf * Vector3(0, 1.1, 0))
	var r := J.dice(n)
	var at := 0
	for row in 4:
		for k in 5:
			for up in 2:
				if up == 1 and (k == 4 or r.randf() < 0.45):
					continue
				var rad := r.randf_range(0.062, 0.078)
				var x := -width * 0.5 + 0.2 + k * 0.29 + up * 0.145
				var y := 0.125 + row * 0.55 + 0.078 + up * 0.13
				var mat: String = cloths[(at * 5 + n) % cloths.size()]
				at += 1
				tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, y, 0.1)))
				J.turned(tm, Vector3.ZERO, [Vector2(0.018, 0.0), Vector2(rad * 0.94, 0.0), Vector2(rad, 0.02), Vector2(rad, 0.4), Vector2(rad * 0.94, 0.42), Vector2(rad * 0.7, 0.412), Vector2(rad * 0.68, 0.42), Vector2(rad * 0.42, 0.412), Vector2(rad * 0.4, 0.42), Vector2(0.018, 0.415)], 14, mat)
				J.turned(tm, Vector3.ZERO, [Vector2(0.018, 0.4), Vector2(0.018, 0.44), Vector2(0, 0.44)], 8, "wood")
				tm.pop()
	var s := BoxShape3D.new()
	s.size = Vector3(width, 2.2, 0.5)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 1.1, 0.25)), "wood")
	tm.pop()


## The oven's brick dome, open in front where the mouth goes in. The edge of the
## opening follows the arch, a little inside the cut stones that cover it.
static func _dome(tm: TownMesh, c: Vector3) -> void:
	var prof := [Vector2(0.98, 0), Vector2(0.98, 0.1), Vector2(0.97, 0.2), Vector2(0.955, 0.32), Vector2(0.94, 0.42), Vector2(0.92, 0.49), Vector2(0.9, 0.545), Vector2(0.885, 0.575)]
	J.sheet(tm, 30, prof.size() - 1, "brick", Vector3.FORWARD, Vector2(5.6, 0.62), func(u: float, v: float) -> Vector3:
		var ring: Vector2 = prof[roundi(v * (prof.size() - 1))]
		var up := clampf((ring.y - 0.2) / 0.37, 0.0, 1.0)
		var gap := asin(clampf(0.43 * sqrt(1.0 - up * up) / ring.x, 0.0, 1.0))
		var a := lerpf(gap, TAU - gap, u)
		return c + Vector3(sin(a) * ring.x, ring.y, cos(a) * ring.x))
	tm.lathe(c, [Vector2(0.885, 0.575), Vector2(0.84, 0.64), Vector2(0.66, 0.83), Vector2(0.42, 0.96), Vector2(0.18, 1.02), Vector2(0, 1.03)], 26, "brick")


## A baker's oven: a brick dome on a stone foot, an arched mouth with the fire
## and the loaves seen inside, a ledge to work on, wood stacked beneath.
static func oven(tm: TownMesh, p: Vector3) -> void:
	tm.push_at(p)
	for sx: float in [-1.0, 1.0]:
		tm.hewn(Vector3(sx * 0.83, 0.42, 0), Vector3(0.54, 0.84, 2.2), "stone", Vector3.ZERO, false)
	tm.hewn(Vector3(0, 0.42, -0.6), Vector3(1.14, 0.84, 1.0), "stone", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.42, -0.08), Vector3(1.14, 0.84, 0.04), "void", Vector3.ZERO, false)
	var r := J.dice(8)
	for k in 13:      # split logs under the ledge
		var row := k / 5
		var x := -0.42 + (k % 5) * 0.2 + (row % 2) * 0.09
		if x > 0.5:
			continue
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, 0.09 + row * 0.165, 0.1 + r.randf_range(-0.03, 0.03))))
		var rad := r.randf_range(0.075, 0.095)
		tm.cyl(Vector3.ZERO, rad, 0.84, "wood_dark", 9, -1.0, false, false)
		tm.cyl(Vector3(0, 0.835, 0), rad, 0.008, "log", 9)
		tm.pop()
	for k in 2:
		tm.hewn(Vector3(-0.56 + k * 1.12, 0.89, 0.62), Vector3(1.1, 0.12, 1.02), "stone_dark", Vector3.ZERO, false)
	tm.hewn(Vector3(0, 0.89, -0.5), Vector3(1.22, 0.12, 1.2), "stone_dark", Vector3.ZERO, false)
	_dome(tm, Vector3(0, 0.94, -0.12))
	tm.lathe(Vector3(0, 1.85, -0.35), [Vector2(0.24, 0), Vector2(0.22, 0.4), Vector2(0.2, 2.1)], 14, "brick")
	# the mouth: a tunnel of cut stones out of the dome
	for k in 9:
		var a := PI * k / 8.0
		tm.push_at(Vector3(cos(a) * 0.43, 1.16 + sin(a) * 0.36, 0.86), 0.0, Vector3(0, 0, rad_to_deg(a)))
		tm.hewn(Vector3.ZERO, Vector3(0.15, 0.16, 0.34), "stone", Vector3.ZERO, false)
		tm.pop()
	for sx: float in [-1.0, 1.0]:
		tm.hewn(Vector3(sx * 0.43, 1.04, 0.86), Vector3(0.15, 0.2, 0.34), "stone", Vector3.ZERO, false)
	J.sheet(tm, 16, 5, "stone_dark", Vector3.DOWN, Vector2(1.5, 0.8), func(u: float, v: float) -> Vector3:      # the vault and the walls it stands on
		var k := u * 16.0 - 1.0
		var a := PI * clampf(k / 14.0, 0.0, 1.0)
		return Vector3(cos(a) * 0.37, 0.94 if k < -0.5 or k > 14.5 else 1.13 + sin(a) * 0.31, lerpf(1.0, 0.15, v)))
	var back := J.disc(0.37, 18)
	for k in 18:
		tm.tri(Vector3(0, 1.13, 0.16), Vector3(back[k].x, 1.13 + back[k].y * 0.85, 0.16), Vector3(back[(k + 1) % 18].x, 1.13 + back[(k + 1) % 18].y * 0.85, 0.16), "void", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for k in 12:
		tm.blob(Vector3(r.randf_range(-0.3, 0.3), 0.975, r.randf_range(0.22, 0.42)), Vector3(0.06, 0.04, 0.05) * r.randf_range(0.8, 1.2), "fire" if k % 2 else "coal", 6, 3)
	tm.flame(Vector3(-0.12, 0.98, 0.3), 0.4, 0.34)
	tm.flame(Vector3(0.14, 0.98, 0.27), 0.36, 0.3)
	W.loaf(tm, Vector3(-0.16, 0.955, 0.68), 80, 0.95)
	W.loaf(tm, Vector3(0.14, 0.955, 0.7), 95, 0.95)
	var s := BoxShape3D.new()
	s.size = Vector3(2.2, 1.9, 2.2)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.95, 0)), "stone")
	tm.pop()


## A bale of straw bound with two cords, stalks sticking out of it.
static func bale(tm: TownMesh, p: Vector3, yaw: float, size := Vector3(1.0, 0.55, 0.62)) -> void:
	tm.push_at(p, yaw)
	J.stamp(tm, "bale/%.2f/%.2f" % [size.x, size.z], Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		J.cushion(t, Vector3(0, size.y * 0.5, 0), size, "straw", 5, 0.17, 34, 14)
		var r := J.dice(6)
		for k in 230:
			var u := r.randf_range(-0.5, 0.5)
			var q: Vector3
			var out: Vector3
			match k % 4:
				0: q = Vector3(size.x * 0.49, size.y * r.randf_range(0.12, 0.88), u * size.z * 0.85); out = Vector3(1, r.randf_range(-0.5, 0.4), r.randf_range(-0.5, 0.5))
				1: q = Vector3(-size.x * 0.49, size.y * r.randf_range(0.12, 0.88), u * size.z * 0.85); out = Vector3(-1, r.randf_range(-0.5, 0.4), r.randf_range(-0.5, 0.5))
				2: q = Vector3(u * size.x * 0.9, size.y * 0.97, r.randf_range(-0.4, 0.4) * size.z); out = Vector3(r.randf_range(-1, 1), 0.35, r.randf_range(-1, 1))
				_: q = Vector3(u * size.x * 0.9, size.y * r.randf_range(0.05, 0.9), size.z * 0.485 * (1.0 if r.randf() < 0.5 else -1.0)); out = Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 0.3), signf(q.z) * 0.5)
			t.tube([q, q + out.normalized() * r.randf_range(0.04, 0.12)], [0.004, 0.002], "straw", 3)
		for x: float in [-0.27, 0.27]:
			var loop := []
			for k in 25:
				var a := TAU * k / 24.0
				loop.append(Vector3(x * size.x, size.y * 0.5 + signf(sin(a)) * pow(absf(sin(a)), 0.3) * size.y * 0.505, signf(cos(a)) * pow(absf(cos(a)), 0.3) * size.z * 0.505))
			var rad := []
			rad.resize(25)
			rad.fill(0.008)
			t.tube(loop, rad, "rope", 5))
	var s := BoxShape3D.new()
	s.size = size
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)), "straw")
	tm.pop()


## Loose straw: a low heap with stalks lying every way round it (heap 0: only the stalks, trodden flat).
static func litter(tm: TownMesh, p: Vector3, size: Vector2, seed_value: int, heap := 0.12) -> void:
	tm.push_at(p)
	var r := J.dice(seed_value)
	# armfuls thrown down one over the other, none of them round
	var armfuls := 0 if heap <= 0.0 else (5 if heap > 0.1 else 8)
	for n in armfuls:
		var at := Vector2(r.randf_range(-0.31, 0.31) * size.x, r.randf_range(-0.27, 0.27) * size.y)
		var spread := Vector2(size.x * r.randf_range(0.20, 0.32), size.y * r.randf_range(0.24, 0.36))
		var tall := heap * r.randf_range(0.7, 1.15)
		var turn := r.randf() * TAU
		J.sheet(tm, 16, 5, "straw", Vector3.UP, size * 0.6, func(u: float, v: float) -> Vector3:
			var a := u * TAU + turn
			var ragged := 1.0 + 0.20 * sin(a * 3.0 + n) + 0.13 * sin(a * 7.0 + n * 2.0)
			var d := (1.0 - v) * ragged
			return Vector3(at.x + cos(a) * d * spread.x, tall * (1.0 - pow(1.0 - v, 1.6)) - 0.006 + 0.012 * sin(a * 5.0 + v * 7.0) * v * (1.0 - v) * 4.0, at.y - sin(a) * d * spread.y))
	for k in 260 if heap > 0.0 else 170:
		var a := r.randf() * TAU
		var d := pow(r.randf(), 0.62) * 1.12
		var q := Vector3(cos(a) * d * size.x * 0.5, 0.010 + heap * maxf(1.0 - d * d, 0.0) * 0.9, sin(a) * d * size.y * 0.5)
		var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.05, 0.3) * minf(heap * 6.0, 1.0), r.randf_range(-1, 1)).normalized()
		var l := r.randf_range(0.10, 0.28)
		var bend := Vector3(r.randf_range(-1, 1), 0.4, r.randf_range(-1, 1)) * l * 0.10
		tm.tube([q, q + dir * l * 0.5 + bend, q + dir * l], [0.0045, 0.004, 0.002], "straw", 3)
	tm.pop()


## A bathing pool: a kerb of worn stones with a step inside and out, warm
## water. Its middle is at p; w x d is the water.
static func pool(tm: TownMesh, p: Vector3, w: float, d: float) -> void:
	tm.push_at(p)
	var r := J.dice(int(w * 100.0))
	for side: Array in [[Vector3(w * 0.5 + 0.2, 0, 0), 90.0, d + 0.8], [Vector3(-w * 0.5 - 0.2, 0, 0), 90.0, d + 0.8], [Vector3(0, 0, d * 0.5 + 0.2), 0.0, w], [Vector3(0, 0, -d * 0.5 - 0.2), 0.0, w]]:
		tm.push_at(side[0], side[1])
		var x: float = -side[2] * 0.5
		tm.box(Vector3(0, 0.22, 0), Vector3(side[2], 0.44, 0.34), "stone_warm", Vector3.ZERO, false)
		while x < side[2] * 0.5 - 0.05:      # coping stones, rounded by wet hands
			var l := minf(r.randf_range(0.6, 0.95), side[2] * 0.5 - x)
			if side[2] * 0.5 - x - l < 0.3:
				l = side[2] * 0.5 - x
			tm.hewn(Vector3(x + l * 0.5, 0.52 + r.randf_range(-0.006, 0.006), 0), Vector3(l - 0.012, 0.16, 0.46), "stone_warm", Vector3.ZERO, false)
			x += l
		var s := BoxShape3D.new()
		s.size = Vector3(side[2], 0.6, 0.4)
		tm.add_shape(s, Transform3D(Basis(), Vector3(0, 0.3, 0)), "stone_warm")
		tm.pop()
	for k in 3:      # a step up to it from the door side
		tm.hewn(Vector3(-0.72 + k * 0.72, 0.13, d * 0.5 + 0.62), Vector3(0.7, 0.26, 0.42), "stone_warm")
	# clear water; the tiled basin under it is the shader's
	var half := Vector2(w, d) * 0.5
	(TownMats.get_mat("bath_water") as ShaderMaterial).set_shader_parameter("half_pool", half)
	tm.quad(Vector3(-half.x, 0.47, -half.y), Vector3(half.x, 0.47, -half.y), Vector3(half.x, 0.47, half.y), Vector3(-half.x, 0.47, half.y), "bath_water",
		[-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	# a spout in the far kerb: a stone lion worn to a snout, water falling from it
	tm.hewn(Vector3(0, 0.86, -d * 0.5 - 0.24), Vector3(0.62, 0.56, 0.3), "stone_warm", Vector3.ZERO, false)
	tm.blob(Vector3(0, 0.9, -d * 0.5 - 0.06), Vector3(0.15, 0.16, 0.13), "slab_stone", 14, 8)
	tm.blob(Vector3(0, 0.85, -d * 0.5 + 0.05), Vector3(0.075, 0.065, 0.09), "slab_stone", 12, 6)
	for sx: float in [-1.0, 1.0]:
		tm.blob(Vector3(sx * 0.1, 1.03, -d * 0.5 - 0.06), Vector3(0.045, 0.05, 0.03), "slab_stone", 8, 5)
		tm.blob(Vector3(sx * 0.055, 0.935, -d * 0.5 + 0.06), Vector3(0.017, 0.014, 0.012), "void", 6, 3)
	tm.tube([Vector3(0, 0.83, -d * 0.5 + 0.12), Vector3(0, 0.81, -d * 0.5 + 0.2), Vector3(0, 0.7, -d * 0.5 + 0.27), Vector3(0, 0.47, -d * 0.5 + 0.31)], [0.026, 0.024, 0.02, 0.028], "still_water", 8)
	tm.pop()


## Two towels over a peg rail, facing +Z from the wall at p.
static func towel_rail(tm: TownMesh, p: Vector3, width: float, cloths: Array) -> void:
	tm.push_at(p)
	J.plank(tm, Vector3(0, 0, 0.02), Vector3(width, 0.1, 0.035), "wood_dark", 4)
	tm.tube([Vector3(-width * 0.5 + 0.05, -0.02, 0.1), Vector3(width * 0.5 - 0.05, -0.02, 0.1)], [0.014, 0.014], "wood", 7)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * (width * 0.5 - 0.05), -0.01, 0.02), Vector3(sx * (width * 0.5 - 0.05), -0.02, 0.1)], [0.015, 0.015], "wood_dark", 6)
	for k in cloths.size():
		var x := -width * 0.5 + (k + 0.5) * width / cloths.size()
		J.sheet(tm, 14, 14, cloths[k], Vector3.BACK, Vector2(1.0, 0.95), func(u: float, v: float) -> Vector3:
			var s := v * 1.15 - 0.3       # over the rail: a short end behind, the long one in front
			var fold := 0.012 * sin(u * 13.0 + k) * clampf(absf(s) * 3.0, 0.0, 1.0)
			var across := (u - 0.5) * (width / cloths.size() * 0.72)
			if absf(s) < 0.03:
				return Vector3(x + across, 0.0, 0.1 + s * 0.6)
			return Vector3(x + across, -absf(s) + 0.03, 0.1 + signf(s) * 0.018 + fold), true)
	tm.pop()


## The known world on a ball, in a brass ring on a turned stand. Foot at p.
static func globe(tm: TownMesh, p: Vector3) -> void:
	J.stamp(tm, "globe", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.24, 0), Vector2(0.25, 0.03), Vector2(0.21, 0.06), Vector2(0.07, 0.09), Vector2(0.04, 0.13), Vector2(0.065, 0.3), Vector2(0.05, 0.42), Vector2(0.028, 0.48), Vector2(0.05, 0.53), Vector2(0.035, 0.6), Vector2(0.03, 0.78)], 14, "wood_dark")
		var c := Vector3(0, 1.17, 0)
		var tilt := Basis(Vector3.BACK, 0.4)
		t.push(Transform3D(tilt, c))
		J.sheet(t, 28, 16, "paint_blue", Vector3.LEFT, Vector2(2, 1), func(u: float, v: float) -> Vector3:
			var e := (v - 0.5) * PI
			return Vector3(cos(e) * cos(u * TAU), sin(e), cos(e) * sin(u * TAU)) * 0.3)
		for land: Array in [[0.4, 0.3, 0.55, 5.0], [2.3, -0.2, 0.62, 4.0], [4.0, 0.45, 0.5, 6.0], [5.3, -0.5, 0.42, 3.0], [3.3, 0.95, 0.35, 5.0]]:
			var m := Vector3(cos(land[1]) * cos(land[0]), sin(land[1]), cos(land[1]) * sin(land[0]))
			var s := m.cross(Vector3.UP).normalized()
			var up := s.cross(m)
			var rim := []
			for k in 18:
				var a := TAU * k / 18.0
				var q: float = land[2] * (0.72 + 0.2 * sin(a * 3.0 + land[3]) + 0.14 * sin(a * 7.0 + land[0]))
				rim.append(((m + s * cos(a) * q + up * sin(a) * q * 0.7).normalized()))
			for k in 18:
				var a: Vector3 = rim[k]
				var b: Vector3 = rim[(k + 1) % 18]
				var a2 := (a + m).normalized()
				var b2 := (b + m).normalized()
				t.tri(m * 0.304, a2 * 0.304, b2 * 0.304, "parchment", [], [m, a2, b2])
				t.quad(a2 * 0.304, b2 * 0.304, b * 0.3035, a * 0.3035, "parchment", [], [a2, b2, b, a])
		for y: float in [-1.0, 1.0]:
			t.cyl(Vector3(0, y * 0.33 - 0.03, 0), 0.012, 0.06, "brass", 8)
		t.pop()
		for lie: Basis in [tilt * Basis(Vector3.RIGHT, PI / 2), Basis()]:
			t.push(Transform3D(lie, c))
			t.lathe(Vector3.ZERO, [Vector2(0.325, -0.012), Vector2(0.348, -0.012), Vector2(0.348, 0.012), Vector2(0.325, 0.012), Vector2(0.325, -0.012)], 32, "brass")
			t.pop()
		for k in 4:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 4.0 + 0.4)
			t.tube([Vector3(0, 0.76, 0), d * 0.2 + Vector3(0, 0.84, 0), d * 0.32 + Vector3(0, 0.99, 0), d * 0.338 + Vector3(0, 1.17, 0)], [0.022, 0.018, 0.015, 0.013], "wood_dark", 6))


## A waisted pedestal for something precious; its top is 1 m up.
static func pedestal(tm: TownMesh, p: Vector3) -> void:
	J.stamp(tm, "pedestal", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.42, 0), Vector2(0.43, 0.09), Vector2(0.36, 0.13), Vector2(0.34, 0.19), Vector2(0.27, 0.23), Vector2(0.235, 0.3), Vector2(0.215, 0.6), Vector2(0.225, 0.76), Vector2(0.28, 0.83), Vector2(0.29, 0.86), Vector2(0.36, 0.9), Vector2(0.38, 0.93), Vector2(0.38, 0.985), Vector2(0.36, 1.0), Vector2(0, 1.0)], 22, "slab_stone"))
	var s := CylinderShape3D.new()
	s.radius = 0.4
	s.height = 1.0
	tm.add_shape(s, Transform3D(Basis(), p + Vector3(0, 0.5, 0)), "stone")


## A stone post with a crystal gripped in iron claws.
static func crystal_post(tm: TownMesh, p: Vector3, yaw: float) -> void:
	J.stamp(tm, "crystal_post", Transform3D(Basis(Vector3.UP, yaw), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.19, 0), Vector2(0.2, 0.06), Vector2(0.15, 0.11), Vector2(0.12, 0.16), Vector2(0.115, 0.6), Vector2(0.15, 0.68), Vector2(0.16, 0.74), Vector2(0.13, 0.78), Vector2(0, 0.79)], 10, "slab_stone")
		for k in 4:
			var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 4.0)
			t.tube([d * 0.06 + Vector3(0, 0.77, 0), d * 0.13 + Vector3(0, 0.85, 0), d * 0.12 + Vector3(0, 0.95, 0), d * 0.08 + Vector3(0, 1.0, 0)], [0.018, 0.016, 0.012, 0.005], "iron", 6)
		t.lathe(Vector3(0, 0.79, 0), [Vector2(0, 0), Vector2(0.085, 0.10), Vector2(0.074, 0.33), Vector2(0.02, 0.46), Vector2(0, 0.465)], 6, "gem_lit")
		t.push_at(Vector3(0.05, 0.78, 0.04), 0.0, Vector3(20, 0, -26))
		t.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.04, 0.05), Vector2(0.035, 0.13), Vector2(0, 0.2)], 5, "gem_lit")
		t.pop())


## A small counter bell to ring for service.
static func bell(tm: TownMesh, p: Vector3) -> void:
	J.turned(tm, p, [Vector2(0, 0), Vector2(0.075, 0), Vector2(0.078, 0.012), Vector2(0.03, 0.02), Vector2(0.012, 0.03)], 14, "wood_dark")
	J.turned(tm, p, [Vector2(0.066, 0.026), Vector2(0.06, 0.036), Vector2(0.05, 0.062), Vector2(0.03, 0.08), Vector2(0.008, 0.086), Vector2(0.008, 0.096), Vector2(0.014, 0.102), Vector2(0, 0.112)], 16, "brass")
