@tool
extends RefCounted
## The big pieces of a room, each made several ways: four hearths, four lights
## to hang from a beam, patchwork quilts, painted bed heads, tables with a
## runner. TownFurniture chooses; every piece is drawn once and stamped.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Art := preload("res://scripts/outpost/town/room_art.gd")


# ---------------------------------------------------------------- hearths

## Breast or hood: a rounded body against the wall that narrows on its way up.
## square: 2 is an ellipse, 6 nearly a box.
static func _hood(t: TownMesh, w0: float, w1: float, d0: float, d1: float, y0: float, y1: float, mat: String, square := 4.0, rows := 7) -> void:
	J.sheet(t, 22, rows, mat, Vector3.BACK, Vector2(w0 + d0 * 2.0, y1 - y0), func(u: float, v: float) -> Vector3:
		var e := smoothstep(0.0, 1.0, v)
		var a := PI * u
		var x := -signf(cos(a)) * pow(absf(cos(a)), 2.0 / square)
		var z := pow(maxf(sin(a), 0.0), 2.0 / square)
		var wander := 1.0 + 0.012 * sin(v * 9.0 + u * 7.0) + 0.01 * sin(u * 17.0 + v * 4.0)
		return Vector3(x * lerpf(w0, w1, e) * 0.5 * wander, lerpf(y0, y1, v), z * lerpf(d0, d1, e) * wander))


## Everything round the fire. The opening is open_w wide and 0.98 high, the
## mantel's top lies at 1.6. style: 0 field stones picked from the river,
## 1 carved stone, columns and all, 2 brick with a crane and a pot,
## 3 a rounded clay hearth, painted.
static func hearth(t: TownMesh, width: float, style: int) -> void:
	var open_w := width * 0.54
	var jamb := (width - open_w) * 0.5
	var high := 0.98
	t.box(Vector3(0, high * 0.5, 0.05), Vector3(open_w + 0.1, high + 0.1, 0.06), "stone_dark", Vector3.ZERO, false)
	t.box(Vector3(0, high - 0.02, 0.28), Vector3(open_w + 0.1, 0.04, 0.5), "void", Vector3.ZERO, false)
	match style:
		0: _field_stones(t, width, open_w, jamb, high)
		1: _carved(t, width, open_w, jamb, high)
		2: _brick(t, width, open_w, jamb, high)
		_: _clay(t, width, open_w, jamb, high)
	_fire(t, width, style)


static func _field(r: RandomNumberGenerator) -> String:
	return ["river_stone", "boulder", "slab_stone", "river_stone", "boulder"][r.randi() % 5]


static func _field_stones(t: TownMesh, width: float, open_w: float, jamb: float, high: float) -> void:
	var r := J.dice(611)
	for sx: float in [-1.0, 1.0]:
		t.box(Vector3(sx * (open_w + jamb) * 0.5, high * 0.5, 0.27), Vector3(jamb - 0.06, high, 0.48), "ancient_bed", Vector3.ZERO, false)
		for row in 7:
			var y := 0.07 + row * 0.141
			var twice := row % 2 == 0
			for k in (2 if twice else 1):
				var w := jamb * (0.52 if twice else 0.98)
				var x := sx * (open_w * 0.5 + (jamb * (0.27 + 0.48 * k) if twice else jamb * 0.5))
				t.blob(Vector3(x, y, 0.42), Vector3(w * 0.54, 0.082, 0.2 + r.randf_range(-0.015, 0.02)), _field(r), 9, 6)
			for z: float in [0.12, 0.30]:
				t.blob(Vector3(sx * (width * 0.5 - 0.09), y + r.randf_range(-0.01, 0.01), z), Vector3(0.115, 0.078, 0.105), _field(r), 7, 5)
	# the lintel: one long boulder, split
	J.beam(t, Vector3(-width * 0.5 - 0.03, high + 0.14, 0.33), Vector3(width * 0.5 + 0.03, high + 0.14, 0.33), 0.62, 0.30, "slab_stone", 7, {"arris": 0.07, "rough": 0.022, "parts": 6, "bow": Vector3(0, 0.03, 0)})
	for sx: float in [-1.0, 1.0]:
		t.blob(Vector3(sx * width * 0.36, high + 0.35, 0.36), Vector3(0.17, 0.085, 0.24), "river_stone", 10, 6)
		t.blob(Vector3(sx * width * 0.13, high + 0.35, 0.36), Vector3(0.16, 0.08, 0.23), "river_stone", 10, 6)
	t.box(Vector3(0, 2.7, 0.15), Vector3(width * 0.62, 2.3, 0.26), "ancient_bed", Vector3.ZERO, false)
	var row := 0
	var y := 1.68
	while y < 3.7:
		var w := lerpf(width * 0.84, width * 0.62, smoothstep(1.6, 2.6, y))
		var x := -w * 0.5
		var tall := 0.085 + 0.018 * sin(row * 2.3)
		while x < w * 0.5 - 0.05:
			var l := minf(r.randf_range(0.11, 0.42), w * 0.5 - x)
			var c := Vector3(x + l * 0.5, y + r.randf_range(-0.02, 0.02), 0.21 + 0.10 * smoothstep(2.4, 1.6, y) + r.randf_range(-0.015, 0.02))
			t.push(Transform3D(Basis(Vector3.BACK, r.randf_range(-0.16, 0.16)), c))
			t.blob(Vector3.ZERO, Vector3(l * 0.54, tall * r.randf_range(0.92, 1.18), 0.135), _field(r), 8, 5)
			t.pop()
			x += l
		for sx: float in [-1.0, 1.0]:
			t.blob(Vector3(sx * (w * 0.5 - 0.05), y, 0.12), Vector3(0.08, tall, 0.13), "river_stone", 8, 5)
		y += tall * 1.72
		row += 1
	_mantel(t, width, "wood", 0)


static func _carved(t: TownMesh, width: float, open_w: float, jamb: float, high: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := sx * (open_w + jamb) * 0.5
		J.plank(t, Vector3(x, high * 0.5, 0.22), Vector3(jamb, high, 0.44), "slab_stone", 3 + int(sx), {"arris": 0.018})
		# a clustered column, leaves for a capital
		J.turned(t, Vector3(x, 0.0, 0.50), [Vector2(0.115, 0), Vector2(0.125, 0.05), Vector2(0.095, 0.085), Vector2(0.105, 0.115), Vector2(0.074, 0.15), Vector2(0.071, 0.45), Vector2(0.074, 0.74), Vector2(0.088, 0.765), Vector2(0.074, 0.79)], 16, "slab_stone", sx * 3.0)
		t.lathe(Vector3(x, 0.78, 0.50), [Vector2(0.07, 0), Vector2(0.085, 0.06), Vector2(0.13, 0.15), Vector2(0.14, 0.2)], 14, "slab_stone")
		for k in 8:
			var d := Vector3.BACK.rotated(Vector3.UP, TAU * k / 8.0)
			t.tube([Vector3(x, 0.79, 0.50) + d * 0.072, Vector3(x, 0.85, 0.50) + d * 0.088, Vector3(x, 0.92, 0.50) + d * 0.125, Vector3(x, 0.935, 0.50) + d * 0.158, Vector3(x, 0.905, 0.50) + d * 0.166], [0.02, 0.029, 0.024, 0.016, 0.006], "slab_stone", 6)
	# the frieze stone, a vine cut out of it by somebody who had the winter for it
	J.plank(t, Vector3(0, high + 0.225, 0.32), Vector3(width + 0.06, 0.45, 0.62), "slab_stone", 9, {"arris": 0.02})
	var z := 0.632
	var stem := []
	var n := 6
	for i in n * 6 + 1:
		var v := float(i) / (n * 6)
		stem.append(Vector3(lerpf(-width * 0.45, width * 0.45, v), high + 0.23 + 0.075 * sin(v * n * PI), z))
	t.tube(stem, _same(stem.size(), 0.013), "slab_stone", 6)
	for k in n:
		var x := lerpf(-width * 0.45, width * 0.45, (k + 0.5) / n)
		var s := 1.0 if k % 2 == 0 else -1.0
		var c := Vector3(x, high + 0.23 - s * 0.028, z)
		if k % 2 == 0:
			for i in 5:
				var d := Vector2.from_angle(-PI * 0.5 * s + (i - 2) * 0.62)
				_carved_leaf(t, c, Vector3(d.x, d.y, 0), 0.105 - 0.012 * absf(i - 2), 0.024, "slab_stone")
		else:
			for i in 6:
				t.blob(c + Vector3((i % 3 - 1) * 0.030 * (1.0 - (i / 3) * 0.3), s * 0.05 * (0.4 - (i / 3)) , 0.004), Vector3(0.021, 0.021, 0.019), "slab_stone", 8, 5)
	for sx: float in [-1.0, 1.0]:
		J.sweep(t, PackedVector3Array([Vector3(sx * width * 0.48, high + 0.02, 0.5), Vector3(sx * width * 0.48, high + 0.2, 0.66), Vector3(sx * width * 0.48, high + 0.34, 0.70), Vector3(sx * width * 0.48, high + 0.43, 0.66)]), 0.09, 0.085, "slab_stone", 11 + int(sx), {"up": Vector3.BACK, "arris": 0.02})
	J.plank(t, Vector3(0, 1.52, 0.36), Vector3(width + 0.26, 0.16, 0.74), "slab_stone", 14, {"arris": 0.045})
	_hood(t, width * 0.86, width * 0.60, 0.56, 0.34, 1.6, 3.85, "limewash", 7.0)
	# a shield of plaster on the hood: the house's own sign
	var c := Vector2(0, 2.12)
	for i in 12:
		var d := Vector2.from_angle(TAU * i / 12.0)
		_carved_leaf(t, Vector3(c.x + d.x * 0.075, c.y + d.y * 0.075, 0.512 - 0.02 * d.y), Vector3(d.x, d.y, -0.12), 0.12, 0.022, "limewash")
	t.blob(Vector3(c.x, c.y, 0.50), Vector3(0.072, 0.072, 0.05), "limewash", 12, 7)


static func _same(n: int, r: float) -> Array:
	var out := []
	out.resize(n)
	out.fill(r)
	return out


static func _carved_leaf(t: TownMesh, at: Vector3, d: Vector3, l: float, w: float, mat: String) -> void:
	t.tube([at, at + d * l * 0.35, at + d * l * 0.7, at + d * l], [w * 0.35, w, w * 0.75, 0.002], mat, 6)


static func _brick(t: TownMesh, width: float, open_w: float, jamb: float, high: float) -> void:
	for sx: float in [-1.0, 1.0]:
		t.hewn(Vector3(sx * (open_w + jamb) * 0.5, high * 0.5, 0.31), Vector3(jamb, high, 0.62), "brick", Vector3.ZERO, false)
		# a warming hole for shoes and cats in each pier
		t.box(Vector3(sx * (open_w + jamb) * 0.5, 0.30, 0.617), Vector3(jamb * 0.5, 0.24, 0.02), "void", Vector3.ZERO, false)
		J.plank(t, Vector3(sx * (open_w + jamb) * 0.5, 0.445, 0.61), Vector3(jamb * 0.68, 0.05, 0.05), "slab_stone", 4)
	# the great oak over the opening, black underneath from forty years of fires
	J.beam(t, Vector3(-width * 0.5 - 0.1, high + 0.16, 0.36), Vector3(width * 0.5 + 0.1, high + 0.16, 0.36), 0.62, 0.34, "wood_dark", 17, {"arris": 0.04, "rough": 0.018, "parts": 7, "bow": Vector3(0, 0.045, 0)})
	t.hewn(Vector3(0, 1.46, 0.31), Vector3(width, 0.28, 0.6), "brick", Vector3.ZERO, false)
	_hood(t, width * 0.98, width * 0.56, 0.60, 0.36, 1.55, 2.5, "brick", 9.0, 5)
	_hood(t, width * 0.56, width * 0.55, 0.36, 0.35, 2.5, 3.85, "brick", 9.0, 3)
	J.plank(t, Vector3(0, 1.57, 0.36), Vector3(width + 0.16, 0.06, 0.68), "wood", 21, {"arris": 0.012})
	# the crane, its pot swung out of the heat
	var hinge := Vector3(-open_w * 0.5 + 0.03, 0, 0.5)
	t.tube([hinge + Vector3(0, 0.18, 0), hinge + Vector3(0, 0.86, 0)], [0.013, 0.013], "iron", 6)
	t.tube([hinge + Vector3(0, 0.80, 0), hinge + Vector3(0.25, 0.805, 0.05), hinge + Vector3(0.50, 0.80, 0.08), hinge + Vector3(0.52, 0.83, 0.08)], [0.012, 0.011, 0.010, 0.007], "iron", 6)
	t.tube([hinge + Vector3(0, 0.45, 0), hinge + Vector3(0.16, 0.52, 0.03), hinge + Vector3(0.28, 0.66, 0.05), hinge + Vector3(0.36, 0.80, 0.065)], [0.009, 0.009, 0.009, 0.008], "iron", 6)
	var hook := hinge + Vector3(0.46, 0.80, 0.078)
	t.tube([hook, hook - Vector3(0, 0.10, 0), hook - Vector3(0, 0.14, 0)], [0.006, 0.006, 0.006], "iron", 5)
	t.push(Transform3D(Basis.from_scale(Vector3.ONE * 0.82), hook - Vector3(0, 0.36, 0)))
	J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.10, 0.012), Vector2(0.155, 0.05), Vector2(0.175, 0.11), Vector2(0.160, 0.17), Vector2(0.150, 0.18), Vector2(0.172, 0.2), Vector2(0.155, 0.2), Vector2(0.13, 0.15), Vector2(0, 0.15)], 18, "iron")
	var bail := []
	for i in 9:
		bail.append(Vector3(cos(PI * i / 8.0) * 0.165, 0.19 + sin(PI * i / 8.0) * 0.09, 0))
	t.tube(bail, _same(9, 0.007), "iron", 5)
	t.pop()


static func _clay(t: TownMesh, width: float, open_w: float, jamb: float, high: float) -> void:
	# one body, rounded by hand, the opening an arch with a lip of tile
	for sx: float in [-1.0, 1.0]:
		J.plank(t, Vector3(sx * (open_w + jamb) * 0.5, high * 0.5, 0.31), Vector3(jamb + 0.03, high, 0.64), "limewash", 5 + int(sx), {"arris": 0.085, "rough": 0.02, "parts": 4})
	J.plank(t, Vector3(0, high + 0.22, 0.31), Vector3(width + 0.05, 0.50, 0.66), "limewash", 8, {"arris": 0.09, "rough": 0.02, "parts": 5})
	for sx: float in [-1.0, 1.0]:      # the shoulders of the arch
		var fan := []
		for i in 7:
			var a := PI * 0.5 * i / 6.0
			fan.append(Vector3(sx * (open_w * 0.5 - 0.17 + 0.17 * cos(a)), high - 0.17 + 0.17 * sin(a), 0.60))
		for i in 6:
			t.tri(Vector3(sx * (open_w * 0.5 + 0.01), high + 0.01, 0.60), fan[i], fan[i + 1], "limewash", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
			t.tri(Vector3(sx * (open_w * 0.5 + 0.01), high + 0.01, 0.60), fan[i + 1], fan[i], "limewash", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	# the painted round of the opening: leaves and dots, a bird on either side
	var face := 0.644
	for sx: float in [-1.0, 1.0]:
		var x := sx * (open_w * 0.5 + jamb * 0.52)
		var stem := Art.curve(Vector2(x, 0.12), Vector2(x + 0.05, 0.35), Vector2(x - 0.05, 0.55), Vector2(x, 0.80), 10)
		Art.stroke(t, stem, Vector3(0.012, 0.010, 0.005), "fresco_green", face)
		for i in range(1, 9):
			var e := 1.0 if i % 2 else -1.0
			Art.leaf(t, stem[i], Vector2(e * 0.8, 0.6).normalized(), 0.085 - 0.003 * i, 0.036, "fresco_green", face)
			if i % 3 == 0:
				Art.dot(t, stem[i] + Vector2(-e * 0.05, 0.02), 0.013, "fresco_red", face)
		for i in 7:
			Art.leaf(t, Vector2(x, 0.80), Vector2.from_angle(PI * i / 6.0), 0.075, 0.034, "fresco_red", face)
	var band := high + 0.24
	var steps := 7
	for k in steps:
		var x := lerpf(-width * 0.42, width * 0.42, float(k) / (steps - 1))
		if k % 2 == 0:
			for i in 6:
				Art.leaf(t, Vector2(x, band), Vector2.from_angle(TAU * i / 6.0 + 0.3), 0.075, 0.036, "fresco_blue" if k % 4 else "fresco_red", face)
			Art.dot(t, Vector2(x, band), 0.018, "fresco_ochre", face + 0.001)
		else:
			for e: float in [-1.0, 1.0]:
				Art.leaf(t, Vector2(x, band), Vector2(e, 0.45).normalized(), 0.10, 0.034, "fresco_green", face)
				Art.leaf(t, Vector2(x, band), Vector2(e, -0.45).normalized(), 0.10, 0.034, "fresco_green", face)
	_hood(t, width * 1.0, width * 0.44, 0.60, 0.36, 1.40, 2.55, "limewash", 3.0, 9)
	_hood(t, width * 0.44, width * 0.42, 0.36, 0.33, 2.55, 3.85, "limewash", 3.0, 3)
	_mantel(t, width - 0.1, "slab_stone", 2)


static func _mantel(t: TownMesh, width: float, mat: String, n: int) -> void:
	J.beam(t, Vector3(-width * 0.5 - 0.16, 1.515, 0.38), Vector3(width * 0.5 + 0.16, 1.515, 0.38), 0.56, 0.15, mat, 5 + n, {"arris": 0.04, "rough": 0.016, "parts": 7})


## Fire dogs, logs burnt through in the middle, embers, irons against the pier.
static func _fire(t: TownMesh, width: float, style: int) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := sx * 0.27
		t.tube([Vector3(x, 0.06, 0.12), Vector3(x, 0.15, 0.2), Vector3(x, 0.15, 0.6), Vector3(x, 0.17, 0.66)], [0.014, 0.014, 0.014, 0.014], "iron", 6)
		t.tube([Vector3(x - 0.07, 0.05, 0.67), Vector3(x - 0.03, 0.13, 0.665), Vector3(x + 0.03, 0.13, 0.665), Vector3(x + 0.07, 0.05, 0.67)], [0.013, 0.015, 0.015, 0.013], "iron", 6)
		# the front of each dog: a ram's neck and horn
		t.tube([Vector3(x, 0.13, 0.66), Vector3(x, 0.30, 0.655), Vector3(x, 0.40, 0.67), Vector3(x, 0.425, 0.71)], [0.015, 0.013, 0.017, 0.010], "iron", 7)
		t.tube([Vector3(x, 0.415, 0.665), Vector3(x + sx * 0.035, 0.43, 0.65), Vector3(x + sx * 0.055, 0.39, 0.66), Vector3(x + sx * 0.035, 0.365, 0.68), Vector3(x + sx * 0.022, 0.385, 0.69)], [0.009, 0.010, 0.008, 0.006, 0.003], "iron", 6)
	var r := J.dice(4 + style)
	for k in 5:
		var y := 0.215 + (0.1 if k > 2 else 0.0)
		var z := 0.26 + (k % 3) * 0.13 + (0.06 if k > 2 else 0.0)
		var lean := r.randf_range(-0.06, 0.06)
		var rad := r.randf_range(0.042, 0.06)
		t.tube([Vector3(-0.38 + r.randf_range(0, 0.06), y + lean * 0.4, z - lean), Vector3(-0.1, y, z), Vector3(0.12, y + 0.01, z), Vector3(0.37 - r.randf_range(0, 0.06), y - lean * 0.4, z + lean)], [rad, rad * 0.95, rad * 0.88, rad], "bark" if k % 2 else "coal", 8)
		for sx: float in [-1.0, 1.0]:
			t.push(Transform3D(Basis(Vector3.FORWARD, sx * PI / 2), Vector3(sx * 0.345, y, z + lean * sx)))
			t.cyl(Vector3(0, -0.01, 0), rad * 0.96, 0.012, "log", 8)
			t.pop()
	for k in 14:
		var q := Vector3(r.randf_range(-0.28, 0.28), 0.066, r.randf_range(0.2, 0.55))
		t.blob(q, Vector3(0.045, 0.032, 0.04) * r.randf_range(0.7, 1.3), "fire" if k % 3 == 0 else "coal", 6, 4)
	t.blob(Vector3(0, 0.045, 0.38), Vector3(0.42, 0.03, 0.27), "stone_dark", 12, 3)
	t.tube([Vector3(width * 0.44, 0.03, 0.86), Vector3(width * 0.45, 0.8, 0.70)], [0.009, 0.009], "iron", 5)
	t.tube([Vector3(width * 0.45, 0.8, 0.70), Vector3(width * 0.47, 0.86, 0.70), Vector3(width * 0.45, 0.91, 0.69), Vector3(width * 0.43, 0.86, 0.69)], [0.009, 0.009, 0.009, 0.008], "iron", 5)


# ---------------------------------------------------------------- lights

## style 0 is the cart wheel in TownFurniture. 1 a stag's antlers bound in a
## ring, 2 a driftwood branch with jars, 3 a hammered iron crown.
static func chandelier(t: TownMesh, radius: float, style: int, chain: Callable) -> void:
	match style:
		1:
			for k in 5:
				var a := TAU * k / 5.0
				var d := Vector3(cos(a), 0, sin(a))
				var s := Vector3(-sin(a), 0, cos(a))
				var beam := [d * radius * 0.16 + Vector3(0, 0.06, 0), d * radius * 0.5 + s * radius * 0.22 - Vector3(0, 0.03, 0), d * radius * 0.86 + s * radius * 0.42 + Vector3(0, 0.04, 0), d * radius * 0.92 + s * radius * 0.72 + Vector3(0, 0.22, 0)]
				t.tube(beam, [0.028, 0.024, 0.018, 0.004], "bone", 8)
				for i in 3:
					var q: Vector3 = (beam[0] as Vector3).lerp(beam[1], 0.75) if i == 0 else (beam[1] as Vector3).lerp(beam[2], 0.2 + 0.5 * (i - 1))
					var out := (d * 0.6 - s * (0.5 if i % 2 else -0.4)).normalized()
					t.tube([q, q + out * 0.09 + Vector3(0, 0.03, 0), q + out * 0.13 + Vector3(0, 0.13 + 0.03 * i, 0)], [0.016, 0.012, 0.003], "bone", 6)
				_cup(t, (beam[2] as Vector3) + Vector3(0, 0.012, 0), 0.09 + 0.04 * absf(sin(k * 2.1)))
			for k in 6:
				var y := 0.03 + k * 0.014
				t.lathe(Vector3(0, y, 0), [Vector2(radius * 0.17 - 0.012, 0), Vector2(radius * 0.17 + 0.008, 0.002), Vector2(radius * 0.17 + 0.008, 0.013), Vector2(radius * 0.17 - 0.012, 0.014)], 12, "rope")
		2:
			var l := radius * 1.25
			t.tube([Vector3(-l, 0.02, 0.04), Vector3(-l * 0.55, 0.06, -0.02), Vector3(-l * 0.1, 0.01, 0.03), Vector3(l * 0.4, 0.05, -0.03), Vector3(l * 0.8, 0.02, 0.05), Vector3(l, 0.07, 0.1)], [0.02, 0.043, 0.05, 0.042, 0.028, 0.010], "bark", 9)
			t.tube([Vector3(l * 0.25, 0.04, 0), Vector3(l * 0.5, 0.07, 0.16), Vector3(l * 0.62, 0.05, 0.31)], [0.026, 0.018, 0.006], "bark", 7)
			t.tube([Vector3(-l * 0.4, 0.05, 0), Vector3(-l * 0.56, 0.07, -0.18), Vector3(-l * 0.78, 0.10, -0.26)], [0.025, 0.016, 0.005], "bark", 7)
			for k in 5:
				var x := lerpf(-l * 0.85, l * 0.85, k / 4.0)
				var drop := 0.17 + 0.10 * absf(sin(k * 1.9 + 0.6))
				var c := Vector3(x, 0.04 - drop, 0.04 * sin(k * 2.0))
				t.tube([Vector3(x, 0.06, c.z), Vector3(x + 0.004, 0.06 - drop * 0.5, c.z), Vector3(x, 0.05 - drop + 0.01, c.z)], [0.005, 0.005, 0.005], "rope", 5)
				# a clay cup hung in a net of cord, the flame standing over its rim
				J.turned(t, c - Vector3(0, 0.10, 0), [Vector2(0, 0), Vector2(0.03, 0.003), Vector2(0.056, 0.03), Vector2(0.060, 0.06), Vector2(0.050, 0.085), Vector2(0.044, 0.08), Vector2(0, 0.06)], 12, "clay")
				for i in 3:
					var a := TAU * i / 3.0 + k
					var o := Vector3(cos(a), 0, sin(a))
					t.tube([c + Vector3(0, 0.02, 0), c + o * 0.058 - Vector3(0, 0.03, 0), c + o * 0.064 - Vector3(0, 0.06, 0), c + o * 0.02 - Vector3(0, 0.104, 0)], [0.003, 0.003, 0.003, 0.003], "rope", 4)
				t.lathe(c - Vector3(0, 0.03, 0), [Vector2(0, 0), Vector2(0.013, 0.014), Vector2(0.011, 0.03), Vector2(0, 0.062)], 6, "candle")
			for sx: float in [-1.0, 1.0]:
				chain.call(t, Vector3(sx * l * 0.5, 0.08, 0), Vector3(0, 0.62, 0))
		3:
			var points := 8
			for k in points:      # a hoop beaten into waves, a flower at each crest
				var a := TAU * k / points
				var pts := []
				for i in 7:
					var b := a + TAU / points * i / 6.0
					pts.append(Vector3(cos(b) * radius, 0.02 + 0.055 * sin(PI * i / 6.0), sin(b) * radius))
				t.tube(pts, _same(7, 0.0115), "iron", 6)
				var pts2 := []
				for i in 7:
					var b := a + TAU / points * i / 6.0
					pts2.append(Vector3(cos(b) * radius, 0.02 - 0.055 * sin(PI * i / 6.0), sin(b) * radius))
				t.tube(pts2, _same(7, 0.0095), "iron", 6)
				var d := Vector3(cos(a), 0, sin(a))
				t.blob(d * radius + Vector3(0, 0.02, 0), Vector3(0.024, 0.024, 0.024), "brass", 8, 5)
				if k % 2 == 0:
					t.tube([d * radius, d * (radius + 0.06) - Vector3(0, 0.03, 0), d * (radius + 0.10) + Vector3(0, 0.02, 0), d * (radius + 0.085) + Vector3(0, 0.06, 0)], [0.010, 0.010, 0.009, 0.008], "iron", 6)
					_cup(t, d * (radius + 0.085) + Vector3(0, 0.06, 0), 0.10 + 0.04 * absf(sin(k * 1.3)))
					t.tube([d * radius, d * radius * 0.55 + Vector3(0, 0.16, 0), Vector3(0, 0.46, 0)], [0.009, 0.008, 0.008], "iron", 6)
			J.turned(t, Vector3(0, 0.40, 0), [Vector2(0, 0), Vector2(0.02, 0.01), Vector2(0.045, 0.05), Vector2(0.02, 0.09), Vector2(0.03, 0.12), Vector2(0, 0.17)], 10, "brass")
			chain.call(t, Vector3(0, 0.56, 0), Vector3(0, 0.66, 0))
	chain.call(t, Vector3(0, 0.62, 0), Vector3(0, 0.98, 0))


## An iron cup, a candle that has run, its flame.
static func _cup(t: TownMesh, c: Vector3, tall: float) -> void:
	t.lathe(c, [Vector2(0, 0), Vector2(0.03, 0.0), Vector2(0.048, 0.02), Vector2(0.05, 0.026), Vector2(0.03, 0.018)], 10, "iron")
	t.lathe(c + Vector3(0, 0.01, 0), [Vector2(0.028, 0), Vector2(0.024, tall * 0.3), Vector2(0.021, tall * 0.82), Vector2(0.025, tall * 0.9), Vector2(0.017, tall), Vector2(0, tall)], 9, "wax")
	for k in 3:
		var a := c.x * 9.0 + k * 2.1
		var d := Vector3(cos(a), 0, sin(a)) * 0.024
		t.tube([c + d + Vector3(0, tall * 0.95, 0), c + d * 1.12 + Vector3(0, tall * 0.7, 0), c + d * 1.15 + Vector3(0, tall * (0.55 - 0.1 * k), 0)], [0.004, 0.006, 0.0045], "wax", 5)
	t.lathe(c + Vector3(0, 0.012 + tall, 0), [Vector2(0, 0), Vector2(0.013, 0.014), Vector2(0.011, 0.03), Vector2(0, 0.062)], 6, "candle")


# ---------------------------------------------------------------- beds

## Patchwork from whatever wore out: every patch its own cloth, thin ties at
## the corners. `lay` is where a point (across 0..1, along 0..1) of it lies.
static func quilt(t: TownMesh, across: float, along: float, seed_value: int, lay: Callable, worn := []) -> void:
	var r := J.dice(seed_value)
	var stuffs: Array = worn.slice(1) if not worn.is_empty() else Art.STUFFS
	var nu := roundi(across / 0.21)
	var nv := roundi(along / 0.21)
	var last := -1
	for j in nv:
		for i in nu:
			var pick := r.randi() % stuffs.size()
			if pick == last:
				pick = (pick + 1) % stuffs.size()
			last = pick
			var border := i == 0 or j == nv - 1 or i == nu - 1
			var stuff: String = (worn[0] if not worn.is_empty() else Art.STUFFS[seed_value % 3]) if border else stuffs[pick]
			var weave: int = 0 if border else [0, 1, 4, 0, 2, 0][r.randi() % 6]
			J.cloth(t, 3, 3, stuff, weave, Vector2(0.21, 0.21), func(u: float, v: float) -> Vector3:
				var p: Vector3 = lay.call((i + u) / nu, (j + v) / nv)
				return p + Vector3(0, 0.012 * sin(u * PI) * sin(v * PI), 0), "")


## A bed head cut from one wide board and painted: a tree with two birds.
static func painted_head(t: TownMesh, w: float, y0: float, tall: float, z: float, ground: String) -> void:
	var hw := w * 0.5
	var line := PackedVector2Array([Vector2(-hw, -y0)])
	for i in 25:
		var x := lerpf(-hw, hw, i / 24.0)
		var c := absf(x / hw)
		line.append(Vector2(x, -(tall - 0.15 + 0.15 * cos(c * PI) * (1.0 - c * 0.3) + 0.035 * cos(c * PI * 4.0))))
	line.append(Vector2(hw, -y0))
	t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, z)))
	J.slab(t, line, -0.022, 0.022, ground, 5, 0.012)
	t.pop()
	var face := z + 0.0235
	var base := Vector2(0, y0 + 0.12)
	var top := Vector2(0, tall - 0.08)
	Art.stroke(t, Art.curve(base, base + Vector2(0.02, 0.15), top + Vector2(-0.02, -0.15), top, 8), Vector3(0.022, 0.014, 0.006), "paint_cream", face)
	for k in 5:
		var y := lerpf(base.y + 0.1, top.y - 0.04, k / 4.0)
		var reach := hw * (0.62 - 0.09 * k)
		for e: float in [-1.0, 1.0]:
			var twig := Art.curve(Vector2(0, y), Vector2(e * reach * 0.4, y + 0.08), Vector2(e * reach * 0.8, y + 0.07), Vector2(e * reach, y - 0.01), 6)
			Art.stroke(t, twig, Vector3(0.010, 0.007, 0.004), "paint_cream", face)
			for i in range(2, 7):
				Art.leaf(t, twig[i], Vector2(e * 0.4, 1.0 if i % 2 else -1.0).normalized(), 0.045, 0.026, "paint_ochre" if (i + k) % 3 == 0 else "paint_cream", face)
	for e: float in [-1.0, 1.0]:
		var b := Vector2(e * hw * 0.72, y0 + 0.17)
		Art.leaf(t, b + Vector2(e * 0.09, 0.05), Vector2(-e, -0.25).normalized(), 0.16, 0.075, "paint_red", face)
		Art.dot(t, b + Vector2(-e * 0.055, 0.022), 0.028, "paint_red", face)
		Art.leaf(t, b + Vector2(-e * 0.075, 0.024), Vector2(-e, -0.1).normalized(), 0.04, 0.016, "paint_ochre", face)
		Art.leaf(t, b + Vector2(e * 0.03, 0.03), Vector2(e, 0.5).normalized(), 0.11, 0.04, "paint_ochre", face + 0.001)


# ---------------------------------------------------------------- tables

## How far a runner lies above the table's 0.8 m: its boards come up to 5 mm over that.
const RUNNER_LIFT := 0.008

## A woven runner down the middle of a table, its fringe over both ends.
## (weave + 8: laid on a table, see market_cloth.gdshader)
static func runner(t: TownMesh, hx: float, y: float, wide: float, stuff: String, weave: int) -> void:
	var drop := 0.21
	var l := hx + drop
	# a fold just past the ends of the boards, or the cloth cuts through their corners
	var bend := hx + 0.022
	var fall := 3
	var flat := ceili(2.0 * bend * fall / (l - bend))
	var n := flat + 2 * fall
	J.cloth(t, n, 5, stuff, weave + 8, Vector2(l * 2.0, wide), func(u: float, v: float) -> Vector3:
		var k := (u - 0.5) * n
		var out := absf(k) - flat * 0.5
		var s := k / (flat * 0.5) * bend if out <= 0.001 else signf(k) * (bend + out / fall * (l - bend))
		var over := maxf(absf(s) - bend, 0.0)
		var x := s if over <= 0.0 else signf(s) * (hx + 0.03 + 0.006 * sin(v * 9.0))
		return Vector3(x, y + RUNNER_LIFT + 0.0015 * sin(s * 7.0 + v * 4.0) - over, (v - 0.5) * wide + 0.012 * sin(s * 2.1)), "tb")
	for e: float in [-1.0, 1.0]:
		for k in 12:
			var z := (k - 5.5) / 12.0 * wide + 0.012 * sin(e * l * 2.1)
			var x := e * (hx + 0.031)
			t.tube([Vector3(x, y - drop + 0.03, z), Vector3(x + e * 0.004, y - drop - 0.015, z + 0.003), Vector3(x + e * 0.002, y - drop - 0.05, z - 0.002)], [0.004, 0.005, 0.002], "rope", 4)


# ---------------------------------------------------------------- the land in relief

## The Wall along the back of a map table, whittled out of a plank of lime wood
## and touched up with paint: buttresses, ledges, snow, the one dark cleft.
static func carved_wall(t: TownMesh) -> void:
	var high := func(x: float) -> float:
		var cleft := 1.0 - 0.86 * exp(-pow((x - 0.02) / 0.045, 2.0))
		return (0.20 + 0.055 * sin(x * 5.3 + 1.0) + 0.035 * absf(sin(x * 13.0 + 0.4)) + 0.014 * sin(x * 41.0)) * cleft * smoothstep(1.0, 0.9, absf(x))
	J.sheet(t, 84, 13, "wood", Vector3(0, 0.4, 1), Vector2(1.9, 0.5), func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.0, 1.0, u)
		var h: float = high.call(x)
		var ledge := v + 0.045 * sin(v * 22.0 + x * 3.0)
		var rib := absf(sin(x * 17.0 + 1.3 * sin(x * 7.0))) * (1.0 - v * 0.6) + 0.35 * absf(sin(x * 43.0)) * (1.0 - v)
		return Vector3(x + 0.006 * sin(v * 17.0 + x * 30.0), 0.918 + h * ledge, -0.52 + 0.085 * rib * (1.0 - v) + 0.055 * pow(1.0 - v, 2.0)))
	J.sheet(t, 84, 3, "wood", Vector3(0, 0.3, -1), Vector2(1.9, 0.3), func(u: float, v: float) -> Vector3:
		var x := lerpf(-1.0, 1.0, u)
		return Vector3(x, 0.918 + high.call(x) * (1.0 + 0.045 * sin(22.0 + x * 3.0)) * v, lerpf(-0.60, -0.52, v)))
	J.sheet(t, 84, 2, "paint_cream", Vector3(0, 0.6, 1), Vector2(1.9, 0.1), func(u: float, v: float) -> Vector3:      # snow
		var x := lerpf(-1.0, 1.0, u)
		var h: float = high.call(x)
		var low := 0.80 + 0.09 * sin(x * 29.0) + 0.05 * sin(x * 71.0)
		var w := lerpf(minf(low, 0.98), 1.0 + 0.045 * sin(22.0 + x * 3.0), v)
		var rib := absf(sin(x * 17.0 + 1.3 * sin(x * 7.0))) * (1.0 - w * 0.6) + 0.35 * absf(sin(x * 43.0)) * (1.0 - minf(w, 1.0))
		return Vector3(x + 0.006 * sin(w * 17.0 + x * 30.0), 0.921 + h * w, -0.515 + 0.085 * rib * maxf(1.0 - w, 0.0) + 0.055 * pow(maxf(1.0 - w, 0.0), 2.0)))
	# the town at its foot, no bigger than teeth, and a wood on either hand
	var r := J.dice(31)
	for k in 11:
		var q := Vector3(-0.30 + k * 0.026 + r.randf_range(-0.006, 0.006), 0.921, -0.375 + 0.018 * (k % 3))
		var s := r.randf_range(0.012, 0.018)
		t.box(q + Vector3(0, s * 0.6, 0), Vector3(s, s * 1.2, s), "paint_cream", Vector3(0, r.randf_range(-20, 20), 0), false)
		t.lathe(q + Vector3(0, s * 1.2, 0), [Vector2(s * 0.85, 0), Vector2(0, s * 1.1)], 4, "paint_red")
	for k in 34:
		var side := 1.0 if k % 2 else -1.0
		var q := Vector3(side * r.randf_range(0.42, 0.95), 0.921, r.randf_range(-0.36, -0.20))
		var s := r.randf_range(0.8, 1.3)
		t.lathe(q, [Vector2(0.004, 0), Vector2(0.015, 0.008), Vector2(0.010, 0.026), Vector2(0.012, 0.028), Vector2(0, 0.056 * s)], 6, "paint_green")


# ---------------------------------------------------------------- the mill

## The working heart of a windmill: the shaft down from the sails, the great
## toothed wheel, two stones in their tun, the hopper that feeds them and the
## spout where the flour comes out. Stands round its shaft, spout toward +Z.
static func mill(t: TownMesh) -> void:
	# hurst frame
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			J.beam(t, Vector3(sx * 0.66, 0, sz * 0.6), Vector3(sx * 0.62, 0.80, sz * 0.56), 0.15, 0.15, "wood_dark", 3 + int(sx * 2.0 + sz), {"up": Vector3.BACK, "arris": 0.025})
			J.beam(t, Vector3(sx * 0.64, 0.42, sz * 0.58), Vector3(sx * 0.30, 0.76, sz * 0.58), 0.07, 0.07, "wood_dark", 9)
		J.beam(t, Vector3(-0.8, 0.86, sx * 0.56), Vector3(0.8, 0.86, sx * 0.56), 0.15, 0.16, "wood_dark", 12 + int(sx), {"arris": 0.03})
		J.beam(t, Vector3(sx * 0.6, 0.84, -0.7), Vector3(sx * 0.6, 0.84, 0.7), 0.13, 0.12, "wood_dark", 15 + int(sx), {"arris": 0.025})
	for k in 6:
		J.plank(t, Vector3(0, 0.955, -0.62 + (k + 0.5) * 1.24 / 6.0), Vector3(1.5, 0.045, 1.24 / 6.0 - 0.006), "wood", 20 + k)
	# bed stone and runner, the furrows showing at the eye
	J.turned(t, Vector3(0, 0.98, 0), [Vector2(0.0, 0.0), Vector2(0.60, 0.0), Vector2(0.615, 0.03), Vector2(0.61, 0.13), Vector2(0.59, 0.15), Vector2(0.10, 0.15)], 30, "slab_stone")
	J.turned(t, Vector3(0, 1.142, 0), [Vector2(0.58, 0.0), Vector2(0.60, 0.02), Vector2(0.595, 0.16), Vector2(0.565, 0.19), Vector2(0.20, 0.215), Vector2(0.13, 0.20), Vector2(0.115, 0.10), Vector2(0, 0.10)], 30, "slab_stone")
	t.lathe(Vector3(0, 1.142, 0), [Vector2(0.603, 0.05), Vector2(0.612, 0.05), Vector2(0.612, 0.115), Vector2(0.603, 0.115)], 30, "iron")
	for k in 10:
		var a := TAU * k / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		var e := d.rotated(Vector3.UP, 0.3)
		t.tube([Vector3(0, 1.355, 0) + d * 0.21, Vector3(0, 1.336, 0) + (d + e).normalized() * 0.4, Vector3(0, 1.33, 0) + e * 0.56], [0.007, 0.007, 0.004], "stone_dark", 4)
	t.lathe(Vector3(0, 1.10, 0), [Vector2(0.64, 0.0), Vector2(0.70, 0.02), Vector2(0.66, 0.05)], 26, "flour")      # flour creeping out
	# hopper on its horse, grain heaped in it
	for sx: float in [-1.0, 1.0]:
		J.beam(t, Vector3(sx * 0.38, 1.30, -0.42), Vector3(sx * 0.32, 1.78, -0.34), 0.05, 0.05, "wood", 31)
		J.beam(t, Vector3(sx * 0.38, 1.30, 0.42), Vector3(sx * 0.32, 1.78, 0.34), 0.05, 0.05, "wood", 32)
		J.beam(t, Vector3(sx * 0.34, 1.76, -0.42), Vector3(sx * 0.34, 1.76, 0.42), 0.05, 0.06, "wood", 33)
	for k in 4:
		t.push_at(Vector3.ZERO, k * 90.0)
		var a := Vector3(-0.10, 1.44, 0.10)
		var b := Vector3(0.10, 1.44, 0.10)
		var c := Vector3(0.36, 2.02, 0.36)
		var d := Vector3(-0.36, 2.02, 0.36)
		var n := (b - a).cross(d - a).normalized()
		t.quad(a, b, c, d, "wood", [Vector2(6144.2, 0.1 + k), Vector2(6144.4, 0.1 + k), Vector2(6144.7, 0.7 + k), Vector2(6144.0, 0.7 + k)], [n, n, n, n])
		var s := Vector3(0, 0, -0.022)
		t.quad(d + s, c + s, b + s, a + s, "wood_dark", [], [-n, -n, -n, -n])
		J.beam(t, d + Vector3(0, 0, -0.01), c + Vector3(0, 0, -0.01), 0.04, 0.045, "wood_dark", 40 + k)
		t.pop()
	J.sheet(t, 12, 12, "straw", Vector3.UP, Vector2(0.7, 0.7), func(u: float, v: float) -> Vector3:
		var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
		return Vector3(q.x * 0.33, 1.965 + 0.075 * (1.0 - q.length() * 0.7) + 0.008 * sin(u * 40.0) * sin(v * 37.0), q.y * 0.33))
	# the shaft and the great spur wheel overhead, cogs of apple wood
	J.beam(t, Vector3(0, 2.0, 0), Vector3(0, 4.2, 0), 0.24, 0.24, "timber", 50, {"up": Vector3.BACK, "arris": 0.05, "rough": 0.012})
	var wheel := Vector3(0, 2.95, 0)
	J.turned(t, wheel, [Vector2(0.80, -0.07), Vector2(0.95, -0.07), Vector2(0.96, 0.0), Vector2(0.95, 0.07), Vector2(0.80, 0.07), Vector2(0.80, -0.07)], 32, "wood_dark")
	for k in 4:
		var d := Vector3.RIGHT.rotated(Vector3.UP, PI * k / 4.0)
		J.beam(t, wheel - d * 0.82, wheel + d * 0.82, 0.10, 0.09, "wood_dark", 52 + k)
	for k in 36:
		var d := Vector3.RIGHT.rotated(Vector3.UP, TAU * k / 36.0)
		t.push(Transform3D(Basis(d, Vector3.UP, d.cross(Vector3.UP)), wheel + d * 0.99))
		t.box(Vector3.ZERO, Vector3(0.11, 0.075, 0.055), "wood", Vector3.ZERO, false)
		t.pop()
	# a lantern pinion turned by it, its own spindle going down to the stones
	var side := Vector3(1.17, 0, 0).rotated(Vector3.UP, 0.7)
	for y: float in [-0.17, 0.17]:
		J.turned(t, wheel + side + Vector3(0, y - 0.025, 0), [Vector2(0, 0), Vector2(0.18, 0), Vector2(0.185, 0.025), Vector2(0.18, 0.05), Vector2(0, 0.05)], 14, "wood")
	for k in 8:
		var d := Vector3(0.14, 0, 0).rotated(Vector3.UP, TAU * k / 8.0)
		t.tube([wheel + side + d - Vector3(0, 0.17, 0), wheel + side + d + Vector3(0, 0.17, 0)], [0.018, 0.018], "wood_dark", 6)
	t.tube([wheel + side + Vector3(0, 1.2, 0), wheel + side - Vector3(0, 0.55, 0)], [0.026, 0.026], "iron", 8)
	# the spout, a sack hooked under it, flour everywhere
	for sx: float in [-1.0, 1.0]:
		J.beam(t, Vector3(sx * 0.09, 1.02, 0.60), Vector3(sx * 0.08, 0.72, 0.92), 0.025, 0.12, "wood", 60 + int(sx))
	J.beam(t, Vector3(0, 0.98, 0.58), Vector3(0, 0.67, 0.91), 0.17, 0.022, "wood", 62)
	J.beam(t, Vector3(0, 1.005, 0.60), Vector3(0, 0.70, 0.92), 0.13, 0.03, "flour", 63)
	for k in 3:
		var c := Vector3(0, 0.011 + k * 0.012, 0.98)
		t.lathe(c, [Vector2(0.52 - k * 0.15, 0.0), Vector2(0.36 - k * 0.12, 0.016), Vector2(0, 0.024)], 15, "flour")


# ---------------------------------------------------------------- on the wall

## Where notices are pinned: the waney slice of a burr, its bark left on, under
## a little roof of shakes, a row of pegs beneath. 1.2 x 0.8, back at z 0.
static func notice_board(t: TownMesh) -> void:
	var line := PackedVector2Array()
	for i in 34:
		var a := TAU * i / 34.0
		var r := 1.0 + 0.05 * sin(a * 3.0 + 1.0) + 0.035 * sin(a * 7.0)
		var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.55) * 0.60, signf(sin(a)) * pow(absf(sin(a)), 0.55) * 0.40)
		line.append(c * r)
	t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	J.slab(t, line, 0.0, 0.05, "wood", 77, 0.012)
	t.pop()
	var rim := []
	for i in 35:
		rim.append(Vector3(line[i % 34].x * 1.012, -line[i % 34].y * 1.012, 0.028))
	t.tube(rim, _same(35, 0.027), "bark", 7)
	for k in 9:      # shakes, split and lapped
		var x := (k - 4) * 0.142
		t.push(Transform3D(Basis(Vector3.RIGHT, 0.62) * Basis(Vector3.UP, 0.03 * sin(k * 3.0)), Vector3(x, 0.50 + 0.006 * sin(k * 2.0), 0.09)))
		J.plank(t, Vector3(0, 0, 0.01 * (k % 2)), Vector3(0.150, 0.016, 0.25 + 0.03 * sin(k * 1.7)), "wood_dark", 60 + k, {"arris": 0.004, "parts": 2})
		t.pop()
	for sx: float in [-1.0, 1.0]:
		J.sweep(t, PackedVector3Array([Vector3(sx * 0.5, 0.36, 0.05), Vector3(sx * 0.5, 0.42, 0.10), Vector3(sx * 0.5, 0.47, 0.17)]), 0.03, 0.03, "wood_dark", 3)
	for k in 4:
		var x := -0.36 + k * 0.24
		t.tube([Vector3(x, -0.47, 0.0), Vector3(x + 0.004, -0.468, 0.06), Vector3(x, -0.44, 0.10)], [0.015, 0.013, 0.011], "bark", 6)
	J.plank(t, Vector3(0, -0.47, 0.012), Vector3(0.98, 0.07, 0.024), "wood_dark", 8, {"arris": 0.008})


## A vine painted up the boards under a stair: from (0, 0) along `run` and up.
static func stair_vine(t: TownMesh, run: float, rise: float, z: float, out: float) -> void:
	t.push(Transform3D(Basis() if out > 0.0 else Basis(Vector3.UP, PI), Vector3(0, 0, z)))
	var s := 1.0 if out > 0.0 else -1.0
	var stem := []
	var n := 60
	for i in n + 1:
		var v := float(i) / n
		stem.append(Vector2(s * lerpf(1.0, run - 0.22, v), lerpf(0.16, rise - 0.62, v) + 0.12 * sin(v * 19.0)))
	Art.stroke(t, stem, Vector3(0.022, 0.017, 0.008), "paint_green", 0.0)
	for i in range(2, n + 1, 2):
		var e := 1.0 if i % 4 == 0 else -1.0
		var d := Vector2(s * 0.5, e).normalized()
		Art.leaf(t, stem[i], d, 0.115, 0.052, "paint_green", 0.0)
		if i % 10 == 0:
			var c: Vector2 = stem[i] + Vector2(-s * 0.02, -e * 0.10)
			for q in 6:
				Art.leaf(t, c, Vector2.from_angle(TAU * q / 6.0 + i), 0.062, 0.040, "paint_cream" if i % 20 else "paint_red", 0.001)
			Art.dot(t, c, 0.017, "paint_ochre", 0.002)
	t.pop()
