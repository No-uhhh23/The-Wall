@tool
extends RefCounted
## Small hand-made things that say what a place is for: loaves and pies in the
## bakery, bows and arrow sheaves at the fletcher, tongs and horseshoes by the
## forge, ledgers and coin stacks at the exchange... Drawn into a TownMesh in
## its current frame, with round, curved shapes (lathes, tubes, blobs) rather
## than boxes. None of them collide: they sit on furniture or hang on walls.
##
## Every function takes the point under the object's foot (or, for things
## that hang, the point where they hang from) and, where it matters, a yaw.
## TownDressing places them per building kind; TownProps.stall() uses them
## for market wares.


# ---------------------------------------------------------------- helpers

static func _at(tm: TownMesh, p: Vector3, yaw: float = 0.0, rot := Vector3.ZERO) -> void:
	tm.push_at(p, yaw, rot)


## Points along a circular arc in the XY plane (centre c, radius r, angles in radians).
static func _arc(c: Vector3, r: float, a0: float, a1: float, n: int) -> Array:
	var pts := []
	for i in n + 1:
		var a := lerpf(a0, a1, float(i) / n)
		pts.append(c + Vector3(cos(a) * r, sin(a) * r, 0))
	return pts


static func _radii(n: int, r0: float, r1: float) -> Array:
	var rs := []
	for i in n:
		rs.append(lerpf(r0, r1, float(i) / maxf(1.0, n - 1.0)))
	return rs


## Flattened object: draws in a frame squashed along local Z.
static func _flat(tm: TownMesh, p: Vector3, rot: Vector3, squash: float) -> void:
	var b := Basis.from_euler(rot * (PI / 180.0)) * Basis().scaled(Vector3(1, 1, squash))
	tm.push(Transform3D(b, p))


## Struck coins: some stacked crooked, some slid off, one on its edge against the
## stack.
static func _coin(tm: TownMesh, at: Transform3D, mat: String) -> void:
	J.stamp(tm, "coin/" + mat, at, 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0.0205, 0), Vector2(0.0225, 0.003), Vector2(0.0205, 0.006), Vector2(0.0165, 0.0044), Vector2(0, 0.0044)], 8, mat)
		# the head struck on it: a brow, a nose and a beard, no more
		t.blob(Vector3(0.001, 0.0044, 0), Vector3(0.0085, 0.0022, 0.011), mat, 6, 2))


static func _hoop(tm: TownMesh, p: Vector3, r: float, high: float, mat := "iron", sides := 14) -> void:
	J.turned(tm, p, [Vector2(r - 0.002, 0), Vector2(r + high * 0.22, high * 0.2), Vector2(r + high * 0.22, high * 0.8), Vector2(r - 0.002, high)], sides, mat)


## String wound round something upright and tied, two ends hanging.
static func _bound(tm: TownMesh, p: Vector3, r: float, turns := 2, mat := "rope", thick := 0.004) -> void:
	for k in turns:
		J.turned(tm, p + Vector3(0, k * thick * 1.7, 0), [Vector2(r, 0), Vector2(r + thick, thick * 0.5), Vector2(r + thick, thick * 1.2), Vector2(r, thick * 1.7)], 10, mat)
	tm.tube([p + Vector3(0, thick, r + thick * 0.6), p + Vector3(thick * 3.0, -thick * 2.0, r + thick * 2.2), p + Vector3(thick * 4.0, -thick * 8.0, r + thick * 1.2)], [thick * 0.8, thick * 0.7, thick * 0.4], mat, 4)
	tm.tube([p + Vector3(0, thick, r + thick * 0.6), p + Vector3(-thick * 2.5, -thick, r + thick * 2.2), p + Vector3(-thick * 4.5, -thick * 6.0, r + thick)], [thick * 0.8, thick * 0.7, thick * 0.4], mat, 4)


## Which of n kinds the thing standing at p is (the same one every time).
static func _which(tm: TownMesh, p: Vector3, n: int) -> int:
	return J.seed_at(tm, p) % n


# ---------------------------------------------------------------- food and drink

## wood: coopered from staves, bound with split willow. clay: a potter's mug with
## a waist. brass: a lidded one, the thumb-piece worn.
static func tankard(tm: TownMesh, p: Vector3, yaw: float = 0.0, mat := "wood") -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "tankard/" + mat, Transform3D.IDENTITY, _which(tm, Vector3.ZERO, 97), func(t: TownMesh) -> void:
		if mat == "brass":
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.072, 0), Vector2(0.074, 0.008), Vector2(0.062, 0.018), Vector2(0.06, 0.03), Vector2(0.063, 0.036), Vector2(0.06, 0.042), Vector2(0.053, 0.15), Vector2(0.057, 0.158), Vector2(0.057, 0.166)], 16, mat)
			J.turned(t, Vector3(0, 0.166, 0), [Vector2(0.061, 0), Vector2(0.061, 0.005), Vector2(0.045, 0.014), Vector2(0.02, 0.021), Vector2(0.009, 0.026), Vector2(0.012, 0.035), Vector2(0, 0.041)], 14, mat)
			t.tube([Vector3(0.054, 0.15, 0), Vector3(0.09, 0.158, 0), Vector3(0.104, 0.12, 0), Vector3(0.092, 0.07, 0), Vector3(0.062, 0.046, 0), Vector3(0.078, 0.034, 0)], [0.007, 0.008, 0.008, 0.007, 0.006, 0.003], mat, 6)
			t.tube([Vector3(0.058, 0.171, 0), Vector3(0.076, 0.176, 0), Vector3(0.084, 0.202, 0)], [0.006, 0.006, 0.009], mat, 6)
			return
		if mat == "clay":
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.056, 0.006), Vector2(0.063, 0.035), Vector2(0.064, 0.062), Vector2(0.054, 0.1), Vector2(0.052, 0.115), Vector2(0.06, 0.148), Vector2(0.063, 0.153), Vector2(0.058, 0.156), Vector2(0.05, 0.13), Vector2(0, 0.128)], 16, mat)
			t.tube([Vector3(0.052, 0.128, 0), Vector3(0.082, 0.132, 0), Vector3(0.096, 0.1, 0), Vector3(0.086, 0.06, 0), Vector3(0.06, 0.044, 0)], [0.009, 0.0085, 0.008, 0.0075, 0.010], mat, 6)
			t.lathe(Vector3(0, 0.134, 0), [Vector2(0.053, 0), Vector2(0, 0.002)], 12, "glass_amber")
			return
		var n := 11
		for k in n:      # staves, each with its own shoulders
			var a0 := TAU * k / n + 0.03
			var a1 := TAU * (k + 1) / n - 0.03
			var rows := [[0.0, 0.068], [0.05, 0.066], [0.155 + 0.004 * sin(k * 2.3), 0.058]]
			for i in 2:
				var q0 := Vector3(cos(a0) * rows[i][1], rows[i][0], sin(a0) * rows[i][1])
				var q1 := Vector3(cos(a1) * rows[i][1], rows[i][0], sin(a1) * rows[i][1])
				var q2 := Vector3(cos(a1) * rows[i + 1][1], rows[i + 1][0], sin(a1) * rows[i + 1][1])
				var q3 := Vector3(cos(a0) * rows[i + 1][1], rows[i + 1][0], sin(a0) * rows[i + 1][1])
				var n0 := Vector3(cos(a0 - 0.12), 0.06, sin(a0 - 0.12))
				var n1 := Vector3(cos(a1 + 0.12), 0.06, sin(a1 + 0.12))
				var g := J.SOLID + k * 1.7
				t.quad(q0, q1, q2, q3, mat, [Vector2(g + rows[i][0], 0), Vector2(g + rows[i][0], 0.035), Vector2(g + rows[i + 1][0], 0.035), Vector2(g + rows[i + 1][0], 0)], [n0, n1, n1, n0])
		t.cyl(Vector3(0, 0.002, 0), 0.0625, 0.148, "wood_dark", 11, 0.0535)
		_hoop(t, Vector3(0, 0.018, 0), 0.0675, 0.012, "wicker", 12)
		_hoop(t, Vector3(0, 0.112, 0), 0.0615, 0.012, "wicker", 12)
		t.tube([Vector3(0.056, 0.128, 0), Vector3(0.094, 0.134, 0), Vector3(0.106, 0.095, 0), Vector3(0.095, 0.05, 0), Vector3(0.062, 0.028, 0)], [0.011, 0.010, 0.009, 0.010, 0.012], "wood_dark", 6)
		# froth, some of it over the side
		for k in 7:
			var a := TAU * k / 7.0
			t.blob(Vector3(cos(a) * 0.03, 0.156 + 0.005 * sin(k * 2.7), sin(a) * 0.03), Vector3(0.024, 0.015, 0.024), "flour", 7, 4)
		t.tube([Vector3(0.018, 0.158, 0.055), Vector3(0.02, 0.148, 0.062), Vector3(0.021, 0.118, 0.064)], [0.011, 0.008, 0.006], "flour", 6))
	tm.pop()


static func goblet(tm: TownMesh, p: Vector3, mat := "brass") -> void:
	J.stamp(tm, "goblet/" + mat, Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.041, 0), Vector2(0.043, 0.005), Vector2(0.026, 0.013), Vector2(0.01, 0.024), Vector2(0.008, 0.04), Vector2(0.008, 0.06), Vector2(0.012, 0.074), Vector2(0.034, 0.087), Vector2(0.045, 0.107), Vector2(0.046, 0.13), Vector2(0.042, 0.152), Vector2(0.038, 0.151), Vector2(0.04, 0.128), Vector2(0, 0.12)], 16, mat)
		J.turned(t, Vector3(0, 0.043, 0), [Vector2(0.008, 0), Vector2(0.015, 0.006), Vector2(0.015, 0.012), Vector2(0.008, 0.018)], 10, mat)
		for k in 8:      # gadroons round the bowl
			var a := TAU * k / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([d * 0.014 + Vector3(0, 0.077, 0), d * 0.037 + Vector3(0, 0.09, 0), d * 0.047 + Vector3(0, 0.112, 0)], [0.003, 0.005, 0.002], mat, 5)
		t.lathe(Vector3(0, 0.136, 0), [Vector2(0.0395, 0), Vector2(0, 0.001)], 12, "potion_red"))


## Hand-blown, none quite upright. Four shapes: squat rum, tall wine, a shouldered
## one in a straw jacket, a ribbed medicine bottle. Corked, some sealed with wax.
static func bottle(tm: TownMesh, p: Vector3, mat := "glass_green", tall := 1.0) -> void:
	var who := J.seed_at(tm, p)
	var form := who % 4
	var top: float = [0.27, 0.35, 0.32, 0.25][form]
	J.stamp(tm, "bottle/%s/%d" % [mat, form], Transform3D(Basis(Vector3.UP, who % 63 * 0.1) * Basis.from_scale(Vector3(1, tall, 1)), p), 0, func(t: TownMesh) -> void:
		var lean := Vector3(0.006, 0, 0.003)
		match form:
			0: t.lathe(Vector3.ZERO, [Vector2(0, 0.004), Vector2(0.05, 0), Vector2(0.061, 0.008), Vector2(0.066, 0.05), Vector2(0.065, 0.11), Vector2(0.056, 0.148), Vector2(0.034, 0.172), Vector2(0.02, 0.19), Vector2(0.0165, 0.24)], 14, mat, lean)
			1: t.lathe(Vector3.ZERO, [Vector2(0, 0.006), Vector2(0.034, 0), Vector2(0.042, 0.006), Vector2(0.044, 0.15), Vector2(0.041, 0.19), Vector2(0.027, 0.227), Vector2(0.0165, 0.255), Vector2(0.0145, 0.32)], 14, mat, lean)
			2:
				t.lathe(Vector3(0, 0, 0), [Vector2(0.05, 0.12), Vector2(0.053, 0.16), Vector2(0.042, 0.2), Vector2(0.022, 0.23), Vector2(0.016, 0.29)], 14, mat, lean)
				J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.058, 0.012), Vector2(0.062, 0.06), Vector2(0.061, 0.12), Vector2(0.055, 0.142), Vector2(0.05, 0.141)], 14, "wicker")
				for a: float in [0.6, 3.7]:
					t.tube([Vector3(cos(a) * 0.058, 0.125, sin(a) * 0.058), Vector3(cos(a) * 0.066, 0.19, sin(a) * 0.066), Vector3(cos(a) * 0.024, 0.25, sin(a) * 0.024)], [0.005, 0.004, 0.004], "rope", 4)
			3:
				t.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.046, 0), Vector2(0.051, 0.01), Vector2(0.05, 0.13), Vector2(0.041, 0.155), Vector2(0.021, 0.17), Vector2(0.018, 0.22)], 12, mat, lean)
				for k in 6:
					var a := TAU * (k + 0.5) / 6.0
					t.tube([Vector3(cos(a) * 0.049, 0.012, sin(a) * 0.049), Vector3(cos(a) * 0.05, 0.13, sin(a) * 0.05)], [0.006, 0.004], mat, 5)
		_hoop(t, lean + Vector3(0, top - 0.042, 0), 0.0165, 0.011, mat, 10)
		if form % 2 == 0:
			t.lathe(lean + Vector3(0, top - 0.03, 0), [Vector2(0.0145, 0), Vector2(0.0135, 0.02), Vector2(0, 0.022)], 8, "wood")
		else:      # dipped in wax, which ran
			t.lathe(lean + Vector3(0, top - 0.036, 0), [Vector2(0.019, 0), Vector2(0.0195, 0.022), Vector2(0.016, 0.031), Vector2(0, 0.034)], 10, "paint_red")
			for k in 3:
				var a := k * 2.2
				t.tube([lean + Vector3(cos(a) * 0.018, top - 0.03, sin(a) * 0.018), lean + Vector3(cos(a) * 0.019, top - 0.05 - 0.012 * k, sin(a) * 0.019)], [0.005, 0.0035], "paint_red", 5)
		if form == 1 or form == 3:      # a label somebody wrote on, one corner lifting
			J.sheet(t, 6, 3, "parchment", Vector3.BACK, Vector2(0.07, 0.06), func(u: float, v: float) -> Vector3:
				var a := lerpf(2.25, 0.9, u)
				var r := (0.0455 if form == 1 else 0.0575) + 0.012 * maxf(u - 0.75, 0.0) * 4.0 * (1.0 - v)
				return Vector3(cos(a) * r, 0.05 + v * 0.058, sin(a) * r)))


## Round-bellied flask (potions, brews): the drink stands at its own height, a
## flared lip, a cork tied down with string and a tag. Three shapes.
static func flask(tm: TownMesh, p: Vector3, mat := "potion_red", s := 1.0) -> void:
	var who := J.seed_at(tm, p)
	var form := who % 3
	J.stamp(tm, "flask/%s/%d" % [mat, form], Transform3D(Basis(Vector3.UP, who % 63 * 0.1) * Basis.from_scale(Vector3.ONE * s), p), 0, func(t: TownMesh) -> void:
		var wet := []
		var dry := []
		var neck := 0.2
		match form:
			0:
				wet = [Vector2(0, 0.003), Vector2(0.03, 0), Vector2(0.056, 0.02), Vector2(0.069, 0.05), Vector2(0.0695, 0.078)]
				dry = [Vector2(0.0695, 0.078), Vector2(0.06, 0.107), Vector2(0.038, 0.13), Vector2(0.02, 0.145), Vector2(0.0165, 0.19), Vector2(0.024, 0.2), Vector2(0.018, 0.203)]
			1:      # a cone, as glassmakers like them
				wet = [Vector2(0, 0.002), Vector2(0.066, 0), Vector2(0.073, 0.008), Vector2(0.068, 0.026), Vector2(0.049, 0.075)]
				dry = [Vector2(0.049, 0.075), Vector2(0.034, 0.112), Vector2(0.02, 0.145), Vector2(0.0175, 0.195), Vector2(0.026, 0.207), Vector2(0.019, 0.21)]
				neck = 0.207
			2:      # a gourd: two bellies
				wet = [Vector2(0, 0.003), Vector2(0.036, 0), Vector2(0.058, 0.018), Vector2(0.062, 0.045), Vector2(0.05, 0.075), Vector2(0.034, 0.092)]
				dry = [Vector2(0.034, 0.092), Vector2(0.036, 0.108), Vector2(0.041, 0.125), Vector2(0.034, 0.146), Vector2(0.018, 0.16), Vector2(0.0155, 0.2), Vector2(0.023, 0.21), Vector2(0.017, 0.213)]
				neck = 0.21
		J.turned(t, Vector3.ZERO, wet, 16, mat)
		J.turned(t, Vector3.ZERO, dry, 16, "glass_clear")
		_hoop(t, Vector3(0, float(wet[-1].y) - 0.0035, 0), float(wet[-1].x) - 0.001, 0.004, "glass_clear", 16)
		t.lathe(Vector3(0, neck - 0.012, 0), [Vector2(0.016, 0), Vector2(0.019, 0.026), Vector2(0.015, 0.031), Vector2(0, 0.032)], 9, "wood")
		_bound(t, Vector3(0, neck - 0.028, 0), 0.0185, 2, "rope", 0.0028)
		t.push_at(Vector3(0.022, neck - 0.066, 0.03), 35, Vector3(-14, 0, 8))
		J.slab(t, PackedVector2Array([Vector2(-0.012, -0.018), Vector2(0.012, -0.017), Vector2(0.013, 0.012), Vector2(0.0, 0.021), Vector2(-0.012, 0.012)]), -0.001, 0.001, "parchment", 1, 0.0006)
		t.pop())


## A small storage jar, thrown by hand: three forms, none quite like its
## neighbour, with a rolled lip, turning lines and a tied cloth over the mouth.
static func jar(tm: TownMesh, p: Vector3, mat := "clay", s := 1.0, cloth_lid := true) -> void:
	if mat.begins_with("stone"):
		mat = "clay"
	var who := J.seed_at(tm, p)
	var fat := (0.9 + 0.2 * float(who % 17) / 16.0) * s
	var tall := (0.92 + 0.18 * float((who / 17) % 13) / 12.0) * s
	var form := who % 3
	var lid := (who / 5) % 4 if cloth_lid else -1
	J.stamp(tm, "jar/%s/%d/%d" % [mat, form, lid], Transform3D(Basis(Vector3.UP, who % 63 * 0.1) * Basis.from_scale(Vector3(fat, tall, fat)), p), 0, func(t: TownMesh) -> void:
		var pts: Array = [
			[Vector2(0, 0), Vector2(0.062, 0), Vector2(0.07, 0.006), Vector2(0.074, 0.022), Vector2(0.097, 0.075), Vector2(0.102, 0.11), Vector2(0.095, 0.15), Vector2(0.078, 0.183), Vector2(0.058, 0.2), Vector2(0.056, 0.215), Vector2(0.068, 0.228), Vector2(0.069, 0.237), Vector2(0.058, 0.241)],
			[Vector2(0, 0), Vector2(0.07, 0), Vector2(0.079, 0.007), Vector2(0.083, 0.03), Vector2(0.086, 0.09), Vector2(0.082, 0.097), Vector2(0.087, 0.104), Vector2(0.085, 0.17), Vector2(0.072, 0.197), Vector2(0.065, 0.208), Vector2(0.075, 0.224), Vector2(0.074, 0.235), Vector2(0.063, 0.239)],
			[Vector2(0, 0), Vector2(0.05, 0), Vector2(0.057, 0.006), Vector2(0.056, 0.02), Vector2(0.073, 0.06), Vector2(0.098, 0.125), Vector2(0.104, 0.155), Vector2(0.094, 0.185), Vector2(0.066, 0.205), Vector2(0.06, 0.216), Vector2(0.07, 0.229), Vector2(0.07, 0.238), Vector2(0.058, 0.242)]][form]
		var lip: float = pts[-2].x
		var top: float = pts[-1].y
		if lid < 0:      # open: you look down into it
			pts.append(Vector2(lip * 0.72, top - 0.03))
			pts.append(Vector2(0, top - 0.06))
		J.turned(t, Vector3.ZERO, pts, 14, mat)
		if form == 0:      # dipped to the shoulder in a dark glaze, which ran
			var edge := func(a: float) -> float: return 0.128 + 0.012 * sin(a * 3.0) + 0.008 * sin(a * 7.0 + 1.0)
			J.sheet(t, 16, 3, "glass_dark" if mat == "clay" else mat, Vector3.LEFT, Vector2(0.6, 0.1), func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var y := lerpf(edge.call(a), 0.2, v)
				var r := 0.1025
				for k in pts.size() - 1:
					if y >= pts[k].y and y <= pts[k + 1].y and k < 9:
						r = lerpf(pts[k].x, pts[k + 1].x, (y - pts[k].y) / maxf(pts[k + 1].y - pts[k].y, 0.001))
				return Vector3(cos(a) * (r + 0.0015), y, sin(a) * (r + 0.0015)))
		if lid == 3:      # a turned lid with a knob
			J.turned(t, Vector3(0, top - 0.004, 0), [Vector2(lip * 1.12, 0), Vector2(lip * 1.14, 0.008), Vector2(lip * 0.9, 0.018), Vector2(0.018, 0.026), Vector2(0.012, 0.034), Vector2(0.02, 0.046), Vector2(0.014, 0.056), Vector2(0, 0.058)], 14, "wood")
		elif lid >= 0:
			var dye: String = ["cloth_cream", "cloth_red", "cloth_blue"][lid]
			# pulled over the mouth, gathered by the string, its hem standing out in folds
			J.sheet(t, 32, 6, dye, Vector3.UP, Vector2(0.5, 0.14), func(u: float, v: float) -> Vector3:
				var row: Array = [[1.42, -0.052], [1.22, -0.040], [0.97, -0.025], [1.10, -0.010], [1.02, 0.004], [0.6, 0.012], [0.0, 0.014]][roundi(v * 6.0)]
				var a := -u * TAU
				var loose := 1.0 - smoothstep(0.0, 0.34, v)
				var r: float = lip * row[0] * (1.0 + 0.09 * loose * sin(a * 8.0) + 0.05 * loose * sin(a * 3.0 + 1.0))
				return Vector3(cos(a) * r, top + row[1] + 0.006 * loose * cos(a * 8.0), sin(a) * r))
			_bound(t, Vector3(0, top - 0.029, 0), lip * 0.97, 2, "rope", 0.0036))


static func loaf(tm: TownMesh, p: Vector3, yaw: float = 0.0, s := 1.0) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "loaf", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		# risen and burst along three slashes: a pale crumb showing in each, one lip
		# of crust curling up over it
		var slash := func(x: float, z: float) -> float:
			var near := 1e9
			for k in 3:
				near = minf(near, absf(z - (k - 1) * 0.08 + x * 0.42))
			return near
		J.sheet(t, 20, 34, "bread", Vector3.UP, Vector2(0.4, 0.4), func(u: float, v: float) -> Vector3:
			var z := -0.165 * cos(v * PI)
			var fat := pow(maxf(sin(v * PI), 0.0), 0.55)
			var a := u * TAU - PI * 0.5
			var x := cos(a) * 0.082 * fat
			var up := maxf(sin(a), 0.0)
			var d: float = slash.call(x, z)
			var open := (1.0 - smoothstep(0.004, 0.015, d)) * smoothstep(0.35, 0.8, up)
			var lip := exp(-pow((d - 0.02) / 0.009, 2.0)) * smoothstep(0.35, 0.8, up)
			return Vector3(x, 0.042 + sin(a) * (0.066 if sin(a) > 0.0 else 0.042) * fat - 0.010 * open + 0.007 * lip, z))
		for k in 3:
			var z := (k - 1) * 0.08
			J.sheet(t, 8, 2, "flour", Vector3.UP, Vector2(0.1, 0.02), func(u: float, v: float) -> Vector3:
				var x := lerpf(-0.044, 0.044, u)
				var w := (v - 0.5) * 0.017 * sqrt(maxf(1.0 - pow(u * 2.0 - 1.0, 2.0), 0.0))
				return Vector3(x, 0.042 + 0.066 * sqrt(1.0 - pow(x / 0.083, 2.0)) - 0.0055 - 9.0 * w * w, z - x * 0.42 + w)))
	tm.pop()


static func round_loaf(tm: TownMesh, p: Vector3, s := 1.0) -> void:
	J.stamp(tm, "round_loaf", Transform3D(Basis.from_scale(Vector3.ONE * s), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 34, 13, "bread", Vector3.UP, Vector2(0.7, 0.2), func(u: float, v: float) -> Vector3:
			var a := -u * TAU
			var e := lerpf(-0.75, PI * 0.5, v)
			var r := 0.118 * cos(e) * (1.0 + 0.025 * sin(a * 3.0))
			var x := cos(a) * r
			var z := sin(a) * r
			var cut := minf(absf(x), absf(z))      # a cross cut in it before it went in
			var up := smoothstep(0.1, 0.5, sin(e)) * (1.0 - smoothstep(0.075, 0.1, maxf(absf(x), absf(z))))
			return Vector3(x, maxf(0.045 + 0.082 * sin(e), 0.0) - 0.013 * (1.0 - smoothstep(0.003, 0.013, cut)) * up + 0.006 * exp(-pow((cut - 0.018) / 0.009, 2.0)) * up, z)))


## A deep pie in its tin-high crust: crimped rim, a lattice on top or a lid with
## pastry leaves, the filling bubbled up through it.
static func pie(tm: TownMesh, p: Vector3, filling := "apple") -> void:
	var form := _which(tm, p, 2)
	J.stamp(tm, "pie/%s/%d" % [filling, form], Transform3D(Basis(Vector3.UP, p.x * 9.0), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.112, 0), Vector2(0.12, 0.008), Vector2(0.141, 0.052)], 24, "crust")
		J.sheet(t, 60, 4, "bread", Vector3.UP, Vector2(0.9, 0.05), func(u: float, v: float) -> Vector3:      # the rim, pinched all round by a thumb
			var a := -u * TAU
			var pinch := absf(sin(a * 10.0))
			var r := lerpf(0.152 - 0.010 * pinch, 0.118, v)
			return Vector3(cos(a) * r, 0.05 + sin(v * PI) * (0.010 + 0.007 * pinch), sin(a) * r))
		if form == 0:
			J.sheet(t, 20, 4, "stew" if filling == "crust" else filling, Vector3.UP, Vector2(0.4, 0.2), func(u: float, v: float) -> Vector3:
				var a := -u * TAU
				var r := lerpf(0.124, 0.0, v)
				return Vector3(cos(a) * r, 0.049 + 0.009 * v + 0.003 * sin(a * 5.0 + v * 9.0), sin(a) * r))
			for way in 2:
				for k in 5:
					var off := (k - 2) * 0.046
					var half := sqrt(0.125 * 0.125 - off * off)
					var line := PackedVector3Array()
					for i in 7:
						var x := lerpf(-half, half, i / 6.0)
						var y := 0.058 + 0.008 * (1.0 - pow(x / 0.125, 2.0)) + 0.0028 * (1.0 if (roundi(x / 0.046) + k + way) % 2 == 0 else -1.0)
						line.append(Vector3(x, y, off) if way == 0 else Vector3(off, y, x))
					J.sweep(t, line, 0.018, 0.005, "bread", k + way * 7, {"arris": 0.002, "rough": 0.001})
		else:
			J.sheet(t, 24, 6, "bread", Vector3.UP, Vector2(0.4, 0.2), func(u: float, v: float) -> Vector3:
				var a := -u * TAU
				var r := lerpf(0.126, 0.0, v)
				return Vector3(cos(a) * r, 0.05 + 0.028 * sin(v * PI * 0.5) - 0.010 * smoothstep(0.88, 1.0, v), sin(a) * r))
			for k in 5:      # pastry leaves round the hole the steam comes out of
				var a := TAU * k / 5.0
				t.push_at(Vector3(0, 0.077, 0), rad_to_deg(a), Vector3.ZERO)
				J.sheet(t, 4, 5, "crust", Vector3.UP, Vector2(0.03, 0.05), func(u: float, v: float) -> Vector3:
					var w := 0.017 * sin(pow(v, 0.8) * PI)
					var x := (u * 2.0 - 1.0) * w
					return Vector3(x, 0.004 - 0.018 * v * v - absf(x) * 0.25, 0.018 + v * 0.062))
				t.pop())


## A wheel in its bandage of cloth, waxed; or cut, with a wedge out of it.
static func cheese(tm: TownMesh, p: Vector3, r := 0.16, cut := false) -> void:
	var at := Transform3D(Basis(Vector3.UP, p.x * 7.0) * Basis.from_scale(Vector3.ONE * r / 0.16), p)
	J.stamp(tm, "cheese/%s" % cut, at, 0, func(t: TownMesh) -> void:
		var gone := 0.72 if cut else 0.0
		var rim := [Vector2(0, 0), Vector2(0.146, 0), Vector2(0.157, 0.008), Vector2(0.161, 0.04), Vector2(0.158, 0.071), Vector2(0.147, 0.08), Vector2(0, 0.079)]
		var n := 28
		for i in n:
			var a0 := lerpf(gone, TAU, float(i) / n)
			var a1 := lerpf(gone, TAU, float(i + 1) / n)
			for k in rim.size() - 1:
				var q0: Vector2 = rim[k]
				var q1: Vector2 = rim[k + 1]
				var nr := Vector2(q1.y - q0.y, -(q1.x - q0.x)).normalized()
				var pt := func(a: float, q: Vector2) -> Vector3: return Vector3(cos(a) * q.x * (1.0 + 0.012 * sin(a * 4.0)), q.y + 0.003 * sin(a * 3.0) * (q.x / 0.16), sin(a) * q.x)
				var no := func(a: float) -> Vector3: return Vector3(cos(a) * nr.x, nr.y, sin(a) * nr.x)
				t.quad(pt.call(a0, q0), pt.call(a1, q0), pt.call(a1, q1), pt.call(a0, q1), "crust" if k in [1, 2, 3, 4] else "cheese", [], [no.call(a0), no.call(a1), no.call(a1), no.call(a0)])
		if cut:
			for a: float in [0.0, gone]:
				var d := Vector3(cos(a), 0, sin(a))
				var face := [Vector3.ZERO, d * 0.158, d * 0.158 + Vector3(0, 0.077, 0), Vector3(0, 0.079, 0)]
				if a > 0.0:
					face.reverse()
				t.quad(face[0], face[1], face[2], face[3], "cheese")
			var w := PackedVector2Array([Vector2(0.03, 0.0)])      # the wedge, left on the board
			for k in 5:
				var a := lerpf(-0.32, 0.32, k / 4.0)
				w.append(Vector2(0.03 + cos(a) * 0.15, sin(a) * 0.15))
			t.push_at(Vector3(0.15, 0, 0.05), -48)
			J.slab(t, w, 0.0, 0.077, "cheese", 3, 0.003)
			for k in 4:
				var a0 := lerpf(-0.32, 0.32, k / 4.0)
				var a1 := lerpf(-0.32, 0.32, (k + 1) / 4.0)
				var d0 := Vector3(0.03 + cos(a0) * 0.152, 0, sin(a0) * 0.152)
				var d1 := Vector3(0.03 + cos(a1) * 0.152, 0, sin(a1) * 0.152)
				t.quad(d1, d0, d0 + Vector3(0, 0.074, 0), d1 + Vector3(0, 0.074, 0), "crust")
			t.pop()
			# the knife that did it
			t.tube([Vector3(0.02, 0.09, 0.02), Vector3(-0.075, 0.09, 0.075)], [0.009, 0.0075], "wood_dark", 6)
			J.sheet(t, 5, 2, "steel", Vector3.UP, Vector2(0.13, 0.02), func(u: float, v: float) -> Vector3:
				var along := Vector3(0.866, 0, -0.5)
				var side := Vector3(0.5, 0, 0.866)
				return Vector3(0.02, 0.0885, 0.02) + along * u * 0.13 + side * (v - 0.5) * 0.026 * (1.0 - pow(u, 5.0)), true)
		else:      # a maker's mark pressed into the top
			J.turned(t, Vector3(0, 0.078, 0), [Vector2(0.05, 0), Vector2(0.053, 0.003), Vector2(0.056, 0)], 20, "cheese")
			for k in 3:
				var a := TAU * k / 3.0
				t.tube([Vector3(cos(a) * 0.012, 0.08, sin(a) * 0.012), Vector3(cos(a) * 0.04, 0.08, sin(a) * 0.04)], [0.004, 0.002], "cheese", 4))


static func apple(tm: TownMesh, p: Vector3, mat := "apple") -> void:
	J.stamp(tm, "apple/" + mat, Transform3D(Basis(Vector3.UP, p.x * 40.0) * Basis(Vector3.RIGHT, 0.35 * sin(p.z * 70.0)), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 10, 6, mat, Vector3.LEFT, Vector2(0.2, 0.1), func(u: float, v: float) -> Vector3:      # five shoulders, a hollow for the stalk
			var a := u * TAU
			var e := lerpf(-PI * 0.5, PI * 0.5, v)
			var five := 1.0 + 0.045 * cos(a * 5.0) * absf(sin(e))
			var w := 0.041 * pow(maxf(cos(e), 0.0), 0.8) * (1.0 + 0.1 * sin(e)) * five
			return Vector3(cos(a) * w, 0.036 + 0.036 * sin(e) - 0.014 * pow(v, 18.0) + 0.004 * pow(1.0 - v, 18.0) + 0.003 * cos(a), sin(a) * w))
		t.tube([Vector3(0, 0.056, 0), Vector3(0.003, 0.07, 0.001), Vector3(0.008, 0.084, 0.002)], [0.0022, 0.002, 0.003], "wood_dark", 4)
		if mat == "apple_green":
			J.sheet(t, 3, 4, "leaf_dark", Vector3.UP, Vector2(0.02, 0.03), func(u: float, v: float) -> Vector3:
				return Vector3(0.006 + v * 0.036, 0.075 + 0.008 * sin(v * 3.0), (u - 0.5) * 0.022 * sin(v * PI)), true))


## On a turned trencher or a clay dish, with what is left of the meal.
static func plate(tm: TownMesh, p: Vector3, food: String, rng: RandomNumberGenerator) -> void:
	var wood := rng.randf() < 0.5
	J.stamp(tm, "plate/%s" % wood, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), rng.randi() % 50, func(t: TownMesh) -> void:
		if wood:
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.138, 0.012), Vector2(0.148, 0.019), Vector2(0.146, 0.024), Vector2(0.118, 0.017), Vector2(0.108, 0.013), Vector2(0, 0.012)], 22, "wood")
		else:
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.074, 0.006), Vector2(0.12, 0.014), Vector2(0.152, 0.026), Vector2(0.151, 0.031), Vector2(0.116, 0.02), Vector2(0.09, 0.013), Vector2(0, 0.011)], 22, "clay"))
	var q := p + Vector3(0, 0.012, 0)
	match food:
		"bread":
			loaf(tm, q + Vector3(-0.015, 0, 0.01), rng.randf_range(0, 180), 0.62)
			for k in 5:
				tm.blob(q + Vector3(rng.randf_range(-0.09, 0.09), 0.002, rng.randf_range(-0.09, 0.09)), Vector3(0.006, 0.004, 0.005), "bread", 4, 3)
		"cheese":
			cheese(tm, q + Vector3(-0.02, 0, 0), 0.07, true)
		"meat":
			ham_leg(tm, q + Vector3(-0.02, 0.045, 0), rng.randf_range(0, 360), 0.42)
			for k in 4:      # roast roots
				var a := rng.randf() * TAU
				var d := Vector3(cos(a), 0, sin(a))
				var s := d.cross(Vector3.UP)
				tm.tube([q + d * 0.085 - s * 0.03 + Vector3(0, 0.012, 0), q + d * 0.09 + Vector3(0, 0.013, 0), q + d * 0.085 + s * 0.035 + Vector3(0, 0.008, 0)], [0.011, 0.009, 0.003], ["paint_ochre", "crust"][k % 2], 6)
		_:
			for k in 3:
				apple(tm, q + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.05, ["apple", "apple_green"][k % 2])


## A roast leg (lying), or a smoked ham when hung (see hanging_ham).
static func ham_leg(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "ham_leg", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		J.sheet(t, 18, 14, "meat", Vector3.UP, Vector2(0.5, 0.5), func(u: float, v: float) -> Vector3:      # the thigh, drawn in to the shank
			var a := u * TAU - PI * 0.5
			var w := lerpf(1.0, 0.27, smoothstep(0.45, 0.93, v)) * sqrt(maxf(1.0 - pow(1.0 - minf(v * 3.4, 1.0), 2.0), 0.0)) * (1.0 - smoothstep(0.96, 1.0, v) * 0.5)
			return Vector3(-0.17 + v * 0.37, sin(a) * 0.105 * w * (0.9 if sin(a) < 0.0 else 1.0) + 0.02 * v + 0.004 * sin(v * 21.0), cos(a) * 0.12 * w * (1.0 + 0.06 * sin(a * 2.0 + 1.0))))
		t.tube([Vector3(0.17, 0.02, 0), Vector3(0.28, 0.026, 0), Vector3(0.33, 0.03, 0)], [0.019, 0.015, 0.018], "bone", 8)
		for sz: float in [-1.0, 1.0]:
			t.blob(Vector3(0.34, 0.032, sz * 0.013), Vector3(0.018, 0.018, 0.018), "bone", 8, 5)
		# two slices already off it
		for k in 2:
			t.push_at(Vector3(-0.185 - k * 0.035, -0.03 - k * 0.03, 0.01 * k), 0, Vector3(0, 0, 62 + k * 16))
			J.slab(t, J.disc(0.082 - k * 0.006, 14, 0.006, k + 3), -0.004, 0.004, "meat", k, 0.003)
			t.pop())
	tm.pop()


static func hanging_ham(tm: TownMesh, top: Vector3, s := 1.0) -> void:
	_market().ham(tm, top, s, J.dice(J.seed_at(tm, top)))


## A string of links sagging between two hooks, tied off between one and the next.
static func sausages(tm: TownMesh, a: Vector3, b: Vector3, n: int = 6) -> void:
	var drop := 0.14 + a.distance_to(b) * 0.16
	var at := func(t: float) -> Vector3: return a.lerp(b, t) + Vector3(0, -sin(t * PI) * drop, 0)
	for i in n:
		var p0: Vector3 = at.call(float(i) / n)
		var p1: Vector3 = at.call(float(i + 1) / n)
		var d := p1 - p0
		var sag := Vector3(0, -0.02, 0.006 * (i % 3 - 1))
		tm.tube([p0, p0 + d * 0.07, p0 + d * 0.2 + sag * 0.6, p0 + d * 0.5 + sag, p0 + d * 0.8 + sag * 0.6, p0 + d * 0.93, p1], [0.003, 0.012, 0.024, 0.027, 0.024, 0.012, 0.003], ["meat", "meat_dark"][(i * 7 / 3) % 2], 9)
		tm.blob(p1, Vector3(0.007, 0.006, 0.007), "rope", 5, 3)
		tm.tube([p1, p1 + Vector3(0.006, -0.025, 0.006)], [0.002, 0.001], "rope", 3)
	for q: Vector3 in [a, b]:
		tm.tube([q + Vector3(0, 0.05, 0), q + Vector3(0, 0.0, 0.012), q + Vector3(0, -0.012, 0)], [0.004, 0.004, 0.002], "iron", 5)


## A cask on its cradle behind a bar: staves, four hoops, chalk marks on the head,
## a bung on top, a brass tap with a drip bowl under it.
static func keg_tap(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "keg_tap", Transform3D.IDENTITY, _which(tm, Vector3.ZERO, 61), func(t: TownMesh) -> void:
		for sz: float in [-0.26, 0.26]:      # two cradle boards hollowed to take it, on runners
			J.beam(t, Vector3(-0.31, 0.12, sz), Vector3(0.31, 0.12, sz), 0.07, 0.2, "wood_dark", 4)
			for sx: float in [-1.0, 1.0]:
				t.push_at(Vector3(sx * 0.235, 0.25, sz), 0, Vector3(0, 0, sx * 38.0))
				J.plank(t, Vector3.ZERO, Vector3(0.17, 0.06, 0.07), "wood_dark", 9 + int(sx))
				t.pop()
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.47, -0.42)))
		_market().cask(t, Vector3.ZERO, 0.31, 0.84, J.dice(12))
		t.pop()
		# the tap, driven in with a mallet
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.29, 0.39)))
		J.turned(t, Vector3.ZERO, [Vector2(0.03, 0), Vector2(0.03, 0.012), Vector2(0.017, 0.02), Vector2(0.016, 0.06), Vector2(0.023, 0.066), Vector2(0.023, 0.086), Vector2(0.014, 0.092), Vector2(0.013, 0.14), Vector2(0, 0.142)], 12, "brass")
		t.pop()
		t.tube([Vector3(0, 0.29, 0.51), Vector3(0, 0.27, 0.528), Vector3(0, 0.235, 0.53)], [0.013, 0.013, 0.011], "brass", 8)
		t.tube([Vector3(0, 0.3, 0.466), Vector3(0, 0.348, 0.466)], [0.009, 0.009], "brass", 6)
		t.tube([Vector3(-0.034, 0.352, 0.466), Vector3(0, 0.348, 0.466), Vector3(0.034, 0.352, 0.466)], [0.009, 0.006, 0.009], "brass", 6)
		J.turned(t, Vector3(0, 0.0, 0.53), [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.09, 0.05), Vector2(0.095, 0.075), Vector2(0.086, 0.075), Vector2(0.06, 0.02), Vector2(0, 0.016)], 16, "clay"))
	tm.pop()


## A lute leaning on a wall, foot at p: a bowl of ribs, a carved rose, a neck with
## gut frets, the pegbox bent right back.
static func lute(tm: TownMesh, p: Vector3, yaw: float, lean := 15.0) -> void:
	_at(tm, p, yaw, Vector3(-lean, 0, 0))
	J.stamp(tm, "lute", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		# half its width at each height: a pear
		var wide := func(v: float) -> float: return 0.165 * pow(sin(pow(v, 0.72) * PI), 0.62) * lerpf(1.0, 0.72, v) if v > 0.001 and v < 0.999 else 0.0
		J.sheet(t, 14, 14, "wood_dark", Vector3.FORWARD, Vector2(0.5, 0.5), func(u: float, v: float) -> Vector3:
			var a := u * PI
			var w: float = wide.call(v)
			var rib := 1.0 + 0.03 * absf(sin(a * 5.0))
			return Vector3(cos(a) * w, 0.03 + v * 0.46, -sin(a) * w * 0.8 * rib))
		J.sheet(t, 8, 14, "wood", Vector3.BACK, Vector2(0.3, 0.46), func(u: float, v: float) -> Vector3:
			return Vector3((u * 2.0 - 1.0) * float(wide.call(v)), 0.03 + v * 0.46, 0.004))
		for sx: float in [-1.0, 1.0]:      # a dark binding round the edge
			var line := []
			for k in 15:
				line.append(Vector3(sx * float(wide.call(k / 14.0)), 0.03 + k / 14.0 * 0.46, 0.004))
			t.tube(line, _radii(15, 0.005, 0.005), "wood_dark", 5)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.3, 0.005)))
		J.turned(t, Vector3.ZERO, [Vector2(0.045, 0), Vector2(0.043, 0.004), Vector2(0.037, 0.002), Vector2(0, -0.001)], 20, "wood_dark")
		t.pop()
		for k in 6:      # the rose
			var a := TAU * k / 6.0
			t.tube(_arc(Vector3(cos(a) * 0.019, 0.3 + sin(a) * 0.019, 0.008), 0.017, 0, TAU, 10), _radii(11, 0.002, 0.002), "wood", 4)
		J.beam(t, Vector3(-0.055, 0.12, 0.01), Vector3(0.055, 0.12, 0.01), 0.012, 0.012, "wood_dark", 3)
		J.beam(t, Vector3(0, 0.46, -0.004), Vector3(0, 0.8, -0.002), 0.046, 0.026, "wood_dark", 6, {"taper": 0.8, "up": Vector3.BACK})
		for k in 6:
			t.tube([Vector3(-0.024, 0.5 + k * 0.045, 0.012), Vector3(0, 0.5 + k * 0.045, 0.0135), Vector3(0.024, 0.5 + k * 0.045, 0.012)], [0.0016, 0.0016, 0.0016], "bone", 4)
		J.beam(t, Vector3(0, 0.79, -0.004), Vector3(0, 0.835, -0.15), 0.044, 0.024, "wood", 8, {"taper": 0.7})
		for k in 6:
			var q := Vector3(0, 0.796, -0.02).lerp(Vector3(0, 0.83, -0.14), k / 5.0)
			var sx := 1.0 if k % 2 == 0 else -1.0
			t.tube([q, q + Vector3(sx * 0.03, 0, 0), q + Vector3(sx * 0.044, 0, 0)], [0.004, 0.0035, 0.008], "bone", 5)
		for k in 5:
			t.tube([Vector3((k - 2) * 0.017, 0.12, 0.018), Vector3((k - 2) * 0.0075, 0.795, 0.016)], [0.0008, 0.0008], "bone", 3))
	tm.pop()


static func dice_game(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	# a stitched leather cup tipped over, bone dice with their pips, the stakes
	tm.push_at(p + Vector3(0, 0.042, 0), rng.randf_range(-30, 30), Vector3(0, 0, -84))
	J.stamp(tm, "dice_cup", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3(0, -0.05, 0), [Vector2(0, 0), Vector2(0.035, 0), Vector2(0.038, 0.006), Vector2(0.036, 0.05), Vector2(0.042, 0.1), Vector2(0.045, 0.104), Vector2(0.038, 0.103), Vector2(0.03, 0.03), Vector2(0, 0.024)], 16, "leather")
		_hoop(t, Vector3(0, -0.038, 0), 0.0375, 0.007, "leather_dark")
		for k in 9:
			t.tube([Vector3(0.0375 + k * 0.0006, -0.04 + k * 0.01, 0.0), Vector3(0.0385 + k * 0.0006, -0.035 + k * 0.01, 0.004)], [0.0012, 0.0012], "rope", 3))
	tm.pop()
	for k in 3:
		_at(tm, p + Vector3(0.1 + k * 0.034, 0.011, rng.randf_range(-0.04, 0.04)), rng.randf_range(0, 90), Vector3(90 * (k % 2), 0, 90 * (k / 2)))
		J.stamp(tm, "die", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
			J.cushion(t, Vector3.ZERO, Vector3(0.0225, 0.0225, 0.0225), "bone", 0, 0.16, 12, 6)
			for q: Vector3 in [Vector3(0, 1, 0), Vector3(1, 0.4, 0.4), Vector3(1, -0.4, -0.4), Vector3(0.4, 0.4, 1), Vector3(-0.4, -0.4, 1), Vector3(0, 0, 1), Vector3(-1, 0.4, 0.4), Vector3(-1, -0.4, -0.4), Vector3(-1, 0.4, -0.4), Vector3(-1, -0.4, 0.4)]:
				t.blob(q * 0.0108, Vector3(0.0021, 0.0021, 0.0021), "ink", 5, 3))
		tm.pop()
	coins(tm, p + Vector3(-0.12, 0, 0.04), rng, 2)


# ---------------------------------------------------------------- baskets, sacks, kitchen

## Woven of split cane over stakes, a plaited rim, a hooped handle bound where it
## goes in. Round for the kitchen, long for loaves and scrolls.
static func basket(tm: TownMesh, p: Vector3, contents: String, rng: RandomNumberGenerator, s := 1.0) -> void:
	var long := 1.25 if contents in ["bread", "scrolls"] else 1.0
	_at(tm, p, rng.randf_range(0, 180))
	J.stamp(tm, "basket/%.2f" % long, Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var rows := [[0.0, 0.135], [0.012, 0.15], [0.05, 0.172], [0.1, 0.19], [0.145, 0.197]]
		J.sheet(t, 20, 4, "wicker", Vector3.LEFT, Vector2(1.08, 0.15), func(u: float, v: float) -> Vector3:
			var q: Array = rows[roundi(v * 4)]
			var a := u * TAU
			return Vector3(cos(a) * q[1] * long, q[0] + 0.012 * v * cos(a * 2.0), sin(a) * q[1] / sqrt(long)))
		J.sheet(t, 12, 2, "wicker", Vector3.UP, Vector2(1.0, 0.18), func(u: float, v: float) -> Vector3:
			var a := -u * TAU
			var r := lerpf(0.195, 0.0, v)
			return Vector3(cos(a) * r * long, lerpf(0.147, 0.075, minf(v * 2.0, 1.0)), sin(a) * r / sqrt(long)))
		for strand in 2:      # the rim: two canes wound round each other
			var line := []
			for k in 41:
				var a := TAU * k / 40.0
				var tw := a * 10.0 + strand * PI
				var r := 0.198 + 0.006 * cos(tw)
				line.append(Vector3(cos(a) * r * long, 0.147 + 0.012 * cos(a * 2.0) + 0.006 * sin(tw), sin(a) * r / sqrt(long)))
			t.tube(line, _radii(41, 0.0075, 0.0075), "wicker", 3)
		for strand in 2:
			var line := []
			for k in 15:
				var a := PI * k / 14.0
				var tw := a * 7.0 + strand * PI
				line.append(Vector3(cos(a) * 0.197 * long, 0.12 + sin(a) * 0.2 + 0.005 * cos(tw), 0.007 * sin(tw)))
			t.tube(line, _radii(15, 0.0085, 0.0085), "wicker", 5)
		for sx: float in [-1.0, 1.0]:
			t.tube([Vector3(sx * 0.193 * long, 0.125, -0.012), Vector3(sx * 0.208 * long, 0.158, 0.0), Vector3(sx * 0.193 * long, 0.125, 0.012)], [0.004, 0.004, 0.004], "rope", 4))
	var top := Vector3(0, 0.105 * s, 0)
	if contents == "scrolls":
		for k in 5:
			scroll(tm, top + Vector3((k - 2) * 0.06 * s, 0.05, rng.randf_range(-0.04, 0.04)), rng.randf_range(60, 120), 0.32, Vector3(rng.randf_range(35, 70), 0, 0))
		tm.pop()
		return
	if contents == "bread":
		for k in 3:
			loaf(tm, top + Vector3((k - 1) * 0.11 * s, 0.0, 0), 80 + k * 15, 0.72 * s)
		tm.pop()
		return
	for k in 9:
		var a := TAU * k / 6.0 + rng.randf() * 0.4
		var r := (0.105 if k < 6 else 0.035) * s
		var q := top + Vector3(cos(a) * r, 0.0 if k < 6 else 0.036 * s, sin(a) * r)
		match contents:
			"apples": apple(tm, q, ["apple", "apple", "apple_green"][k % 3])
			"eggs":
				_at(tm, q + Vector3(0, 0.02, 0), rng.randf() * 360.0, Vector3(70 + rng.randf_range(-20, 20), 0, 0))
				J.stamp(tm, "egg/%d" % (k % 3), Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
					J.turned(t, Vector3(0, -0.028, 0), [Vector2(0, 0), Vector2(0.012, 0.003), Vector2(0.02, 0.013), Vector2(0.022, 0.024), Vector2(0.018, 0.04), Vector2(0.009, 0.053), Vector2(0, 0.057)], 12, ["garlic", "bone", "bread"][k % 3]))
				tm.pop()
			"herbs": tm.herb("bush", q, 0.18 * s, a)
			"mushrooms":
				_at(tm, q, a * 57.0, Vector3(rng.randf_range(-25, 25), 0, rng.randf_range(-25, 25)))
				J.stamp(tm, "cep", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
					J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.014, 0.002), Vector2(0.016, 0.012), Vector2(0.011, 0.036)], 10, "garlic")
					J.turned(t, Vector3(0, 0.032, 0), [Vector2(0.011, 0), Vector2(0.034, -0.004), Vector2(0.039, 0.003), Vector2(0.034, 0.018), Vector2(0.018, 0.028), Vector2(0, 0.03)], 14, "crust"))
				tm.pop()
			"wool": _tuft(tm, q + Vector3(0, 0.03, 0), 0.058 * s, "fur_pale", a)
			"yarn": _yarn(tm, q + Vector3(0, 0.03, 0), 0.044 * s, ["cloth_red", "cloth_blue", "cloth_gold", "cloth_green", "cloth_cream"][k % 5], a)
			"coal": _lump(tm, q + Vector3(0, 0.015, 0), 0.05, a, k)
	tm.pop()


## A handful of raw fleece: curls, not a ball.
static func _tuft(tm: TownMesh, p: Vector3, r: float, mat: String, turn: float) -> void:
	J.stamp(tm, "tuft/" + mat, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, turn * 0.7) * Basis.from_scale(Vector3.ONE * r), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 16, 9, mat, Vector3.LEFT, Vector2(0.2, 0.12), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var e := lerpf(-PI * 0.5, PI * 0.5, v)
			var lump := 1.0 + (0.17 * sin(a * 3.0 + e * 2.0) + 0.12 * sin(a * 5.0 - e * 4.0)) * cos(e)
			return Vector3(cos(a) * cos(e), sin(e) * 0.8, sin(a) * cos(e)) * lump)
		for k in 5:
			var a := k * 1.4
			var o := Vector3(cos(a), sin(k * 2.0) * 0.4, sin(a))
			t.tube([o * 0.9, o * 1.18 + Vector3(0, 0.12, 0), o * 1.22 + Vector3(-sin(a), 0.2, cos(a)) * 0.24], [0.17, 0.12, 0.02], mat, 5))


## A ball wound of yarn, its end trailing.
static func _yarn(tm: TownMesh, p: Vector3, r: float, mat: String, turn: float) -> void:
	J.stamp(tm, "yarn/" + mat, Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, turn) * Basis.from_scale(Vector3.ONE * r), p), 0, func(t: TownMesh) -> void:
		t.blob(Vector3.ZERO, Vector3(0.93, 0.93, 0.93), mat, 12, 7)
		for k in 7:
			var b := Basis(Vector3.UP, k * 0.9) * Basis(Vector3.RIGHT, 0.5 + k * 0.37)
			var line := []
			for i in 15:
				var a := TAU * i / 14.0
				line.append(b * Vector3(cos(a), 0.22 * sin(k * 1.9), sin(a)) * 0.97)
			t.tube(line, _radii(15, 0.075, 0.075), mat, 4))


## A piece of coal, broken along its own planes.
static func _lump(tm: TownMesh, p: Vector3, r: float, turn: float, kind: int, mat := "coal") -> void:
	J.stamp(tm, "lump/%s/%d" % [mat, kind % 4], Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, turn * 1.7) * Basis.from_scale(Vector3.ONE * r), p), 0, func(t: TownMesh) -> void:
		var d := J.dice(kind % 4 + 60)
		var pts := []
		for j in 5:
			var ring := []
			for i in 7:
				var a := TAU * (i + 0.5 * (j % 2)) / 7.0
				var e := lerpf(-1.25, 1.25, j / 4.0)
				ring.append(Vector3(cos(a) * cos(e), sin(e) * 0.72, sin(a) * cos(e) * 0.85) * d.randf_range(0.74, 1.14))
			pts.append(ring)
		for j in 4:
			for i in 7:
				var i2 := (i + 1) % 7
				if j % 2 == 0:
					t.tri(pts[j][i2], pts[j][i], pts[j + 1][i], mat)
					t.tri(pts[j + 1][i2], pts[j][i2], pts[j + 1][i], mat)
				else:
					t.tri(pts[j][i2], pts[j][i], pts[j + 1][i2], mat)
					t.tri(pts[j + 1][i2], pts[j][i], pts[j + 1][i], mat)
		for i in 7:
			t.tri(pts[4][(i + 1) % 7], pts[4][i], Vector3(0, 0.74, 0), mat)
			t.tri(pts[0][i], pts[0][(i + 1) % 7], Vector3(0, -0.74, 0), mat))


static func sack(tm: TownMesh, p: Vector3, yaw: float, mat := "sackcloth", s := 1.0, open := false) -> void:
	_at(tm, p, yaw, Vector3(0, 0, 0))
	J.stamp(tm, "sack/%s/%s" % [mat, open], Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		# how wide it is at each height; gathered: how deep the folds are there
		var form := [[0.0, 0.0, 0.0], [0.17, 0.0, 0.0], [0.215, 0.025, 0.0], [0.243, 0.1, 0.0], [0.24, 0.2, 0.02], [0.215, 0.31, 0.03], [0.16, 0.41, 0.08], [0.085, 0.47, 0.2], [0.048, 0.495, 0.25], [0.062, 0.53, 0.3], [0.092, 0.59, 0.32], [0.04, 0.565, 0.3], [0.0, 0.53, 0.0]]
		if open:
			form = [[0.0, 0.0, 0.0], [0.17, 0.0, 0.0], [0.215, 0.025, 0.0], [0.243, 0.1, 0.0], [0.238, 0.22, 0.02], [0.225, 0.34, 0.02], [0.238, 0.385, 0.03], [0.256, 0.36, 0.05], [0.268, 0.375, 0.05], [0.255, 0.415, 0.03], [0.222, 0.41, 0.03], [0.2, 0.36, 0.0]]
		J.sheet(t, 34, form.size() - 1, mat, Vector3.LEFT, Vector2(1.5, 0.7), func(u: float, v: float) -> Vector3:
			var f: Array = form[roundi(v * (form.size() - 1))]
			var a := u * TAU
			var w: float = f[0] * (1.0 + f[2] * sin(a * 9.0) + 0.05 * sin(a * 2.0 + 1.0) * minf(f[0] * 6.0, 1.0))
			var slump := 0.03 * sin(a + 0.6) * smoothstep(0.1, 0.5, f[1])
			return Vector3(cos(a) * w + 0.02 * smoothstep(0.3, 0.55, f[1]) * (0.0 if open else 1.0), f[1] + slump, sin(a) * w * 0.9))
		if open:
			t.blob(Vector3(0, 0.36, 0), Vector3(0.208, 0.05, 0.188), "flour", 18, 6)
		else:
			for k in 2:
				J.turned(t, Vector3(0.015, 0.486 + k * 0.014, 0), [Vector2(0.046, 0), Vector2(0.06, 0.008), Vector2(0.046, 0.016)], 12, "rope")
			t.tube([Vector3(0.06, 0.495, 0.03), Vector3(0.1, 0.46, 0.06), Vector3(0.105, 0.38, 0.1)], [0.006, 0.006, 0.005], "rope", 5))
	tm.pop()


static func bucket(tm: TownMesh, p: Vector3, water := true) -> void:
	J.stamp(tm, "bucket/%s" % water, Transform3D(Basis(Vector3.UP, p.x * 13.0 + p.z * 7.0), p), _which(tm, p, 41), func(t: TownMesh) -> void:
		var n := 12
		for k in n:      # staves; two stand taller, with a hole for the bail
			var a0 := TAU * k / n + 0.018
			var a1 := TAU * (k + 1) / n - 0.018
			var tall := 0.355 if k in [0, 6] else 0.292 + 0.006 * sin(k * 2.1)
			var g := J.SOLID + k * 2.3
			for i in 2:      # outside and inside
				var r0 := 0.138 - i * 0.017
				var r1 := 0.168 - i * 0.017
				var q := [Vector3(cos(a0) * r0, 0, sin(a0) * r0), Vector3(cos(a1) * r0, 0, sin(a1) * r0), Vector3(cos(a1) * r1, tall, sin(a1) * r1), Vector3(cos(a0) * r1, tall, sin(a0) * r1)]
				var o := (1.0 if i == 0 else -1.0)
				var n0 := Vector3(cos(a0 - 0.1), -0.1, sin(a0 - 0.1)) * o
				var n1 := Vector3(cos(a1 + 0.1), -0.1, sin(a1 + 0.1)) * o
				t.quad(q[0], q[1], q[2], q[3], "wood", [Vector2(g, 0), Vector2(g, 0.08), Vector2(g + tall, 0.08), Vector2(g + tall, 0)], [n0, n1, n1, n0])
			var e := Vector3(0, tall, 0)
			t.quad(Vector3(cos(a0) * 0.151, 0, sin(a0) * 0.151) + e, Vector3(cos(a1) * 0.151, 0, sin(a1) * 0.151) + e, Vector3(cos(a1) * 0.168, 0, sin(a1) * 0.168) + e, Vector3(cos(a0) * 0.168, 0, sin(a0) * 0.168) + e, "wood")
		_hoop(t, Vector3(0, 0.035, 0), 0.1415, 0.024, "iron", 16)
		_hoop(t, Vector3(0, 0.215, 0), 0.16, 0.024, "iron", 16)
		t.lathe(Vector3(0, 0.225 if water else 0.03, 0), [Vector2(0.146 if water else 0.125, 0), Vector2(0, 0.0)], 14, "glass_dark" if water else "wood")
		var mid := TAU * 0.5 / n
		var d := Vector3(cos(mid), 0, sin(mid))
		t.tube([d * 0.176 + Vector3(0, 0.325, 0), d * 0.15 + Vector3(0, 0.43, 0), d * 0.06 + Vector3(0, 0.492, 0), d * -0.06 + Vector3(0, 0.492, 0), d * -0.15 + Vector3(0, 0.43, 0), d * -0.176 + Vector3(0, 0.325, 0)], [0.008, 0.008, 0.008, 0.008, 0.008, 0.008], "rope", 6)
		for sx: float in [-1.0, 1.0]:
			t.blob(d * sx * 0.176 + Vector3(0, 0.318, 0), Vector3(0.013, 0.014, 0.013), "rope", 7, 4))


## A besom: birch twigs bound twice round a crooked stick.
static func broom(tm: TownMesh, p: Vector3, yaw: float, lean := 14.0) -> void:
	_at(tm, p, yaw, Vector3(-lean, 0, 0))
	J.stamp(tm, "broom", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, 0.3, 0), Vector3(0.016, 0.62, 0.006), Vector3(-0.008, 1.0, 0), Vector3(0.012, 1.3, -0.006), Vector3(0.002, 1.5, 0)], [0.018, 0.016, 0.0175, 0.015, 0.012], "bark", 7)
		t.blob(Vector3(0.018, 0.74, 0.008), Vector3(0.012, 0.012, 0.012), "bark", 6, 4)
		var d := J.dice(3)
		for k in 34:
			var a := TAU * k / 34.0 * 3.0
			var r := 0.33 + 0.67 * float(k) / 34.0
			var foot := Vector3(cos(a) * 0.17 * r, d.randf_range(0.0, 0.05), sin(a) * 0.085 * r)
			var neck := Vector3(cos(a) * 0.026 * r, 0.33, sin(a) * 0.026 * r)
			t.tube([neck + Vector3(0, d.randf_range(0.03, 0.1), 0), neck, neck.lerp(foot, 0.5) + Vector3(cos(a), 0, sin(a)) * 0.012, foot], [0.004, 0.006, 0.005, 0.0018], ["wood", "wicker", "straw", "wood_dark"][k % 4], 4)
		_bound(t, Vector3(0, 0.3, 0), 0.03, 4, "rope", 0.0055)
		_bound(t, Vector3(0, 0.37, 0), 0.024, 3, "rope", 0.0055)
		t.tube(_arc(Vector3(0, 1.525, 0), 0.028, -0.4, PI + 0.4, 8), _radii(9, 0.0032, 0.0032), "rope", 4))
	tm.pop()


## Hanging by its handle from a hook on the wall, its black bottom to the wall.
static func pan(tm: TownMesh, hook: Vector3, yaw: float, r := 0.14) -> void:
	_at(tm, hook, yaw)
	var mat: String = "copper" if _which(tm, Vector3.ZERO, 3) == 0 else "iron"
	J.stamp(tm, "pan/%s/%.2f" % [mat, r], Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, 0.02, 0), Vector3(0, 0.018, 0.035), Vector3(0, -0.004, 0.045), Vector3(0, 0.006, 0.058)], [0.006, 0.006, 0.005, 0.002], "iron", 5)
		t.tube(_arc(Vector3(0, -0.014, 0.042), 0.017, 0, TAU, 12), _radii(13, 0.0045, 0.0045), "iron", 5)
		J.sweep(t, PackedVector3Array([Vector3(0, -0.03, 0.042), Vector3(0, -0.1, 0.046), Vector3(0, -0.21, 0.052), Vector3(0, -0.26, 0.06)]), 0.024, 0.009, "iron", 2, {"up": Vector3.BACK, "taper": 1.5})
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.25 - r, 0.022)))
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(r * 0.78, 0.0), Vector2(r * 0.84, 0.006), Vector2(r, 0.044), Vector2(r * 1.03, 0.05), Vector2(r * 0.97, 0.049), Vector2(r * 0.8, 0.011), Vector2(0, 0.007)], 24, mat)
		t.pop()
		for sx: float in [-1.0, 1.0]:
			t.blob(Vector3(sx * 0.008, -0.262, 0.062), Vector3(0.005, 0.005, 0.004), "iron", 6, 3))
	tm.pop()


static func ladle(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	_at(tm, hook, yaw)
	J.stamp(tm, "ladle", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, 0.018, 0), Vector3(0, 0.016, 0.03), Vector3(0, -0.004, 0.038), Vector3(0, 0.006, 0.05)], [0.005, 0.005, 0.004, 0.002], "iron", 5)
		t.tube([Vector3(0, 0.012, 0.035), Vector3(0.004, -0.01, 0.034), Vector3(0, -0.03, 0.034)], [0.0025, 0.0025, 0.0025], "rope", 4)
		t.tube([Vector3(0, -0.02, 0.034), Vector3(0.003, -0.12, 0.034), Vector3(-0.002, -0.24, 0.035), Vector3(0, -0.33, 0.05), Vector3(0, -0.365, 0.07)], [0.010, 0.0065, 0.006, 0.007, 0.010], "wood", 7)
		J.turned(t, Vector3(0, -0.41, 0.09), [Vector2(0, 0), Vector2(0.024, 0.004), Vector2(0.04, 0.02), Vector2(0.046, 0.045), Vector2(0.043, 0.048), Vector2(0.034, 0.022), Vector2(0, 0.01)], 16, "wood"))
	tm.pop()


## A cauldron on three feet: thick lip, two ears, a bail lying over, something on
## the simmer with bits in it.
static func cooking_pot(tm: TownMesh, p: Vector3, brew := "stew") -> void:
	J.stamp(tm, "cooking_pot/" + brew, Transform3D(Basis(Vector3.UP, p.x * 5.0 + p.z), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3(0, 0.05, 0), [Vector2(0, 0), Vector2(0.09, 0.008), Vector2(0.155, 0.04), Vector2(0.194, 0.095), Vector2(0.196, 0.14), Vector2(0.172, 0.19), Vector2(0.165, 0.205), Vector2(0.186, 0.22), Vector2(0.187, 0.23), Vector2(0.168, 0.23), Vector2(0.158, 0.2), Vector2(0.17, 0.17)], 18, "iron")
		_hoop(t, Vector3(0, 0.168, 0), 0.193, 0.01, "iron", 18)
		for k in 3:
			var a := TAU * k / 3.0
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([d * 0.115 + Vector3(0, 0.085, 0), d * 0.145 + Vector3(0, 0.035, 0), d * 0.15], [0.024, 0.016, 0.019], "iron", 6)
		for sx: float in [-1.0, 1.0]:
			t.tube(_arc(Vector3(sx * 0.18, 0.285, 0), 0.026, -0.5, PI + 0.5, 8), _radii(9, 0.0075, 0.0075), "iron", 5)
		t.tube([Vector3(0.19, 0.305, 0), Vector3(0.17, 0.33, 0.06), Vector3(0.1, 0.322, 0.155), Vector3(0, 0.312, 0.196), Vector3(-0.1, 0.322, 0.155), Vector3(-0.17, 0.33, 0.06), Vector3(-0.19, 0.305, 0)], _radii(7, 0.007, 0.007), "iron", 5)
		J.sheet(t, 16, 3, brew, Vector3.UP, Vector2(0.5, 0.2), func(u: float, v: float) -> Vector3:
			var a := -u * TAU
			var r := lerpf(0.166, 0.0, v)
			return Vector3(cos(a) * r, 0.243 + 0.005 * sin(a * 4.0 + r * 60.0) * (1.0 - v), sin(a) * r))
		var d := J.dice(8)
		for k in 11:
			var a := d.randf() * TAU
			var r := sqrt(d.randf()) * 0.14
			t.blob(Vector3(cos(a) * r, 0.246, sin(a) * r), Vector3(d.randf_range(0.01, 0.02), 0.008, d.randf_range(0.01, 0.018)), ["paint_ochre", "crust", "meat", "apple_green", "garlic"][k % 5], 6, 3))


## The pole braids hang from, held out from a stall's front posts.
static func braid_pole(tm: TownMesh, w: float) -> void:
	var d := J.dice(int(w * 100.0))
	_market().pole(tm, Vector3(-w / 2 - 0.16, 2.52, 0.9), Vector3(w / 2 + 0.16, 2.5, 0.9), 0.026, 0.02, d, "bark")
	for sx: float in [-1.0, 1.0]:
		_market().pole(tm, Vector3(sx * w / 2, 2.38, 1.29), Vector3(sx * w / 2, 2.48, 0.82), 0.026, 0.022, d, "bark")
		_market().lash(tm, Vector3(sx * w / 2, 2.49, 0.9), Vector3(sx, 0, 0), 0.028, d, 4)


static func herb_braid(tm: TownMesh, top: Vector3, rng: RandomNumberGenerator, garlic := false) -> void:
	if not garlic:
		tm.tube([top, top + Vector3(0.006, -0.09, 0.02)], [0.004, 0.004], "rope", 4)
		tm.herb("bundle", top + Vector3(0, -0.08, 0.02), 1.0, rng.randf() * TAU, tm.Herbs.petal(rng))
		return
	J.stamp(tm, "garlic_braid", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.4, 0.4)), top), 0, func(t: TownMesh) -> void:
		t.tube(_arc(Vector3(0, -0.02, 0.02), 0.02, 0, TAU, 10), _radii(11, 0.004, 0.004), "rope", 4)
		for strand in 3:      # the dry leaves, plaited
			var line := []
			for k in 25:
				var y := -0.035 - k * 0.0235
				var a := k * 0.9 + strand * TAU / 3.0
				line.append(Vector3(sin(a) * 0.014, y, 0.024 + sin(a * 2.0) * 0.007))
			t.tube(line, _radii(25, 0.009, 0.006), "straw", 5)
		for k in 9:      # bulbs, big ones at the bottom, skins flaking
			var sx := (k % 3 - 1) * 0.034
			var q := Vector3(sx, -0.13 - k * 0.052, 0.045 + (0.016 if k % 3 == 1 else 0.0))
			var s := 0.8 + k * 0.045
			t.push_at(q, k * 50.0, Vector3(0, 0, sx * -900.0))
			J.sheet(t, 14, 6, "garlic", Vector3.LEFT, Vector2(0.15, 0.06), func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var r: float = [0.012, 0.032, 0.037, 0.031, 0.015, 0.006, 0.004][roundi(v * 6.0)] * s
				r *= 1.0 + 0.09 * absf(sin(a * 3.5)) * sin(v * PI)
				return Vector3(cos(a) * r, (v - 0.4) * 0.078 * s, sin(a) * r))
			t.pop())


## Hung by its hood from the peg: a yoke of folds, the sides falling open over a
## lining, a hem that has met some mud. Clasp and chain at the neck.
static func cloak_on_peg(tm: TownMesh, peg: Vector3, yaw: float, cloth: String) -> void:
	_at(tm, peg, yaw)
	var style: int = [0, 5, 0, 2][_which(tm, Vector3.ZERO, 4)]
	J.stamp(tm, "cloak/%s/%d" % [cloth, style], Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, -0.01, 0), Vector3(0, 0.0, 0.07), Vector3(0, 0.03, 0.1)], [0.017, 0.014, 0.016], "wood_dark", 7)
		J.cloth(t, 30, 7, cloth, style, Vector2(1.6, 1.12), func(u: float, v: float) -> Vector3:
			var x := u * 2.0 - 1.0
			var wide := lerpf(0.05, 0.27, pow(v, 0.42))
			var ph := x * 13.0 + 0.7 * sin(v * 3.0) + 0.5 * sin(x * 5.0)
			var deep := 0.006 + 0.036 * smoothstep(0.0, 0.6, v)
			return Vector3(x * wide, -0.005 - v * 1.08 + 0.016 * v * cos(x * 6.0 + 0.6) - 0.05 * v * x * x, 0.03 + (0.052 + 0.05 * v) * (1.0 - pow(absf(x), 2.4) * 0.85) + sin(ph) * deep)))
	J.stamp(tm, "hood/" + cloth, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		# the hood, empty, fallen forward over the peg
		J.cloth(t, 12, 6, cloth, 0, Vector2(0.5, 0.3), func(u: float, v: float) -> Vector3:
			var a := lerpf(-0.15, PI + 0.15, u)
			var w := 0.028 + 0.088 * sin(minf(v * 1.25, 1.0) * PI * 0.5)
			return Vector3(cos(a) * w, 0.03 - v * 0.2 + 0.012 * sin(a * 4.0) * v, 0.055 + sin(a) * w * 0.55 + 0.028 * v), "b")
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.03, -0.17, 0.128)))
		J.turned(t, Vector3.ZERO, [Vector2(0.019, 0), Vector2(0.02, 0.004), Vector2(0.013, 0.006), Vector2(0.008, 0.012), Vector2(0, 0.013)], 12, "brass")
		J.turned(t, Vector3(0.062, 0, 0.006), [Vector2(0.019, 0), Vector2(0.02, 0.004), Vector2(0.013, 0.006), Vector2(0.008, 0.012), Vector2(0, 0.013)], 12, "brass")
		t.pop()
		t.tube([Vector3(-0.03, -0.18, 0.138), Vector3(0.001, -0.202, 0.142), Vector3(0.032, -0.176, 0.138)], [0.0035, 0.0035, 0.0035], "brass", 5))
	tm.pop()


## A wide felt hat gone out of shape, a band and a feather in it.
static func hat_on_peg(tm: TownMesh, peg: Vector3, yaw: float, mat := "leather") -> void:
	_at(tm, peg, yaw)
	J.stamp(tm, "hat/" + mat, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, -0.01, 0), Vector3(0, 0.0, 0.07), Vector3(0, 0.03, 0.1)], [0.017, 0.014, 0.016], "wood_dark", 7)
		t.push(Transform3D(Basis(Vector3.BACK, 0.22) * Basis(Vector3.RIGHT, deg_to_rad(68)), Vector3(0, -0.05, 0.075)))
		var rows := [[0.012, 0.215], [0.0, 0.222], [-0.006, 0.2], [0.004, 0.13], [0.012, 0.097], [0.05, 0.094], [0.1, 0.087], [0.13, 0.068], [0.128, 0.035], [0.112, 0.0]]
		J.sheet(t, 30, rows.size() - 1, mat, Vector3.UP, Vector2(0.9, 0.4), func(u: float, v: float) -> Vector3:
			var q: Array = rows[roundi(v * (rows.size() - 1))]
			var a := -u * TAU
			var brim := smoothstep(0.11, 0.22, q[1])
			var pinch := 1.0 - 0.28 * smoothstep(0.08, 0.13, q[0]) * absf(sin(a)) * (1.0 if sin(a) > 0.0 else 0.4)
			return Vector3(cos(a) * q[1] * 1.04, q[0] + brim * (0.035 * cos(a * 2.0) + 0.012 * sin(a * 3.0 + 0.6)) - 0.018 * smoothstep(0.1, 0.13, q[0]) * absf(sin(a)), sin(a) * q[1] * pinch), true)
		_hoop(t, Vector3(0, 0.014, 0), 0.097, 0.02, "leather_dark" if mat != "leather_dark" else "leather", 24)
		t.push_at(Vector3(0.095, 0.02, 0.02), 20, Vector3(38, 0, -20))
		feather(t, Vector3.ZERO, 0.2, "feather_dark" if mat != "fur_dark" else "feather")
		t.pop()
		t.pop())
	tm.pop()


## One quill feather standing on its point at p, along +Y, seen from both sides:
## a curved shaft, vanes that split, down at the foot.
static func feather(tm: TownMesh, p: Vector3, length := 0.2, mat := "feather") -> void:
	J.stamp(tm, "feather/" + mat, Transform3D(Basis.from_scale(Vector3.ONE * length), p), 0, func(t: TownMesh) -> void:
		var bend := func(v: float) -> Vector3: return Vector3(0.10 * v * v, v, 0.05 * sin(v * 3.0))
		t.tube([bend.call(0.0), bend.call(0.35), bend.call(0.7), bend.call(1.0)], [0.013, 0.011, 0.007, 0.002], "bone", 4)
		for sx: float in [-1.0, 1.0]:
			J.sheet(t, 2, 14, mat, Vector3.BACK, Vector2(0.03, 0.2), func(u: float, v: float) -> Vector3:
				var y := lerpf(0.2, 1.01, v)
				var w := (0.105 if sx > 0.0 else 0.07) * pow(sin(pow(v, 0.62) * PI), 0.55)
				if roundi(v * 14.0) in [5, 9]:      # where the vane has parted
					w *= 0.62
				var c: Vector3 = bend.call(y)
				return c + Vector3(sx * w * u, 0.075 * u * u + 0.03 * u, 0.028 * u * u), true))


static func boots(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	for sx: float in [-0.09, 0.09]:
		J.stamp(tm, "boot", Transform3D(Basis(Vector3.UP, sx * 2.0) * Basis.from_scale(Vector3(1, 1.0 - sx * 0.3, 1)), Vector3(sx, 0, 0)), 0, func(t: TownMesh) -> void:
			# the shaft, sagging at the ankle, its cuff turned down
			var rows := [[0.05, 0.047, -0.045], [0.1, 0.05, -0.05], [0.125, 0.056, -0.052], [0.15, 0.051, -0.054], [0.175, 0.057, -0.054], [0.2, 0.053, -0.054], [0.28, 0.06, -0.05], [0.33, 0.066, -0.048], [0.335, 0.073, -0.048], [0.29, 0.076, -0.05]]
			J.sheet(t, 12, rows.size() - 1, "leather", Vector3.LEFT, Vector2(0.4, 0.4), func(u: float, v: float) -> Vector3:
				var q: Array = rows[roundi(v * (rows.size() - 1))]
				return Vector3(cos(u * TAU) * q[1] * 0.92, q[0], sin(u * TAU) * q[1] + q[2]), true)
			J.sheet(t, 10, 6, "leather", Vector3.UP, Vector2(0.3, 0.3), func(u: float, v: float) -> Vector3:
				var z := lerpf(-0.105, 0.15, v)
				var a := u * TAU - PI * 0.5
				var w := (0.044 + 0.008 * sin(v * 5.0 - 1.6)) * pow(maxf(1.0 - pow(absf(v * 2.0 - 1.0), 5.0), 0.0), 0.5)
				var h := lerpf(0.1, 0.05, smoothstep(0.15, 0.75, v)) * pow(maxf(1.0 - pow(absf(v * 2.0 - 1.0), 6.0), 0.0), 0.5)
				return Vector3(cos(a) * w, 0.022 + maxf(sin(a), 0.0) * h, z))
			for e: Array in [[-0.055, 0.045, 0.03], [0.07, 0.085, 0.016]]:      # heel and sole
				var o := J.disc(1.0, 14)
				var line := PackedVector2Array()
				for q in o:
					line.append(Vector2(q.x * 0.05, float(e[0]) + q.y * float(e[1])))
				J.slab(t, line, 0.0, e[2], "leather_dark", 2, 0.003))
	tm.pop()


static func bedroll(tm: TownMesh, p: Vector3, yaw: float, mat := "cloth_green") -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "bedroll/" + mat, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		# a blanket and the fleece in it rolled together: the end shows the turns
		for part in 2:
			var spiral := func(a: float) -> float: return 0.018 + 0.0165 * a / TAU + 0.0045 * part
			var turns := 5.6 * TAU
			var x0 := 0.33 - part * 0.012
			J.cloth(t, 1 if part else 5, 44, mat if part == 0 else "cloth_cream", 5 if part == 0 else 0, Vector2(0.68, 3.0), func(u: float, v: float) -> Vector3:
				var a := v * turns
				var x := lerpf(-x0, x0, u)
				var squeeze := 1.0 - 0.13 * (exp(-pow((absf(x) - 0.18) / 0.03, 2.0))) * smoothstep(0.7, 0.9, v)
				var r: float = spiral.call(a) * squeeze
				return Vector3(x + 0.006 * sin(a * 0.8), 0.118 + sin(a - 1.2) * r - 0.014 * maxf(-sin(a - 1.2), 0.0) * v, cos(a - 1.2) * r), "lr")
		for sx: float in [-0.18, 0.18]:
			t.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(sx + 0.0125, 0.118, 0)))
			J.turned(t, Vector3.ZERO, [Vector2(0.099, 0), Vector2(0.104, 0.003), Vector2(0.104, 0.022), Vector2(0.099, 0.025)], 18, "leather")
			t.pop()
			t.box(Vector3(sx, 0.17, 0.092), Vector3(0.036, 0.03, 0.006), "brass", Vector3(-35, 0, 0), false)
			t.tube([Vector3(sx, 0.16, 0.1), Vector3(sx + 0.004, 0.12, 0.112), Vector3(sx, 0.08, 0.103)], [0.009, 0.009, 0.006], "leather", 5))
	tm.pop()


static func backpack(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "backpack", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		J.cushion(t, Vector3(0, 0.22, 0), Vector3(0.38, 0.44, 0.24), "leather", 4, 0.34, 14, 8)
		J.sheet(t, 12, 10, "leather_dark", Vector3.BACK, Vector2(0.4, 0.4), func(u: float, v: float) -> Vector3:      # the flap, over the top and down the front
			var a := lerpf(-0.5, 2.3, v)
			var x := (u - 0.5) * lerpf(0.36, 0.3, v)
			var y := 0.34 + 0.115 * cos(minf(a, PI * 0.5)) - maxf(a - PI * 0.5, 0.0) * 0.16
			return Vector3(x, y - x * x * 0.8 + (0.02 * cos(u * TAU) if v > 0.95 else 0.0), 0.138 * sin(minf(a, PI * 0.5))), true)
		J.cushion(t, Vector3(0, 0.12, 0.125), Vector3(0.23, 0.15, 0.08), "leather_dark", 7, 0.4, 14, 8)
		for sx: float in [-0.08, 0.08]:      # straps and buckles
			t.tube([Vector3(sx, 0.31, 0.143), Vector3(sx, 0.2, 0.158), Vector3(sx, 0.13, 0.17)], [0.009, 0.009, 0.007], "leather", 5)
			t.box(Vector3(sx, 0.225, 0.16), Vector3(0.03, 0.03, 0.008), "brass", Vector3.ZERO, false)
			t.tube([Vector3(sx, 0.42, -0.1), Vector3(sx * 1.5, 0.36, -0.19), Vector3(sx * 1.6, 0.14, -0.17), Vector3(sx * 1.2, 0.04, -0.1)], [0.012, 0.013, 0.012, 0.01], "leather", 6)
		t.tube(_arc(Vector3(0, 0.44, 0), 0.045, 0.0, PI, 8), _radii(9, 0.008, 0.008), "leather", 5))
	# the blanket roll strapped across the top
	tm.push(Transform3D(Basis.from_scale(Vector3(0.62, 0.62, 0.62)), Vector3(-0.434, 0.42, -0.03)))
	bedroll(tm, Vector3.ZERO, 0, ["cloth_green", "cloth_red", "cloth_blue"][rng.randi() % 3])
	tm.pop()
	tm.pop()


# ---------------------------------------------------------------- books, letters, maps

## Boards wrapped in hide, a rounded spine with raised bands, brass at the
## corners, a clasp, a ribbon; the pages inside sit a little back and not square.
static func book(tm: TownMesh, p: Vector3, yaw: float, mat: String, size := Vector3(0.18, 0.04, 0.24)) -> void:
	_at(tm, p, yaw)
	var who := absi(hash(size)) % 3
	J.stamp(tm, "tome/%s/%d" % [mat, who], Transform3D(Basis.from_scale(size / Vector3(0.18, 0.04, 0.24)), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var hx := 0.09
		var hz := 0.12
		var hy := 0.04
		# the leaves: a hollow fore-edge, ruffled
		for side in 3:
			J.sheet(t, 4, 3, "parchment", [Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD][side], Vector2(0.2, 0.034), func(u: float, v: float) -> Vector3:
				var y := lerpf(0.004, hy - 0.004, v)
				var ruff := 0.0012 * (1.0 if roundi(v * 6.0) % 2 == 0 else -1.0)
				if side == 0:
					return Vector3(hx - 0.008 - 0.007 * sin(v * PI) + ruff, y, lerpf(hz - 0.007, -hz + 0.007, u))
				var sz := 1.0 if side == 1 else -1.0
				return Vector3(lerpf(-hx + 0.004, hx - 0.008 - 0.007 * sin(v * PI), u), y, sz * (hz - 0.007) + ruff))
		for k in 2:      # the boards
			t.push_at(Vector3(0.003, 0.0 if k == 0 else hy - 0.0045, 0))
			J.slab(t, PackedVector2Array([Vector2(-hx, -hz), Vector2(hx - 0.006, -hz), Vector2(hx, -hz + 0.006), Vector2(hx, hz - 0.006), Vector2(hx - 0.006, hz), Vector2(-hx, hz)]), 0.0, 0.0045, mat, k, 0.0014)
			t.pop()
		J.sheet(t, 6, 1, mat, Vector3.LEFT, Vector2(0.06, 0.24), func(u: float, v: float) -> Vector3:
			var a := lerpf(-PI / 2, PI / 2, u)
			return Vector3(-hx + 0.004 - cos(a) * 0.012, hy * 0.5 + sin(a) * hy * 0.5, lerpf(hz, -hz, v)))
		for sz: float in [-1.0, 1.0]:      # the leaves sewn into the spine, seen from head and tail
			for i in 6:
				var a0 := lerpf(-PI / 2, PI / 2, i / 6.0)
				var a1 := lerpf(-PI / 2, PI / 2, (i + 1) / 6.0)
				var z := sz * (hz - 0.006)
				t.tri(Vector3(-hx + 0.005, hy * 0.5, z), Vector3(-hx + 0.004 - cos(a0) * 0.012, hy * 0.5 + sin(a0) * hy * 0.5, z),
					Vector3(-hx + 0.004 - cos(a1) * 0.012, hy * 0.5 + sin(a1) * hy * 0.5, z), "parchment", [Vector2(0.1, 0), Vector2(0, 0), Vector2(0, 0.02)],
					[Vector3(0, 0, sz), Vector3(0, 0, sz), Vector3(0, 0, sz)])
		for k in 4:      # raised bands
			var z := lerpf(-0.08, 0.08, k / 3.0)
			var line := []
			for i in 7:
				var a := lerpf(-PI / 2, PI / 2, i / 6.0)
				line.append(Vector3(-hx + 0.004 - cos(a) * 0.0135, hy * 0.5 + sin(a) * (hy * 0.5 + 0.0012), z))
			t.tube(line, _radii(7, 0.0026, 0.0026), mat, 4)
		if who != 1:
			for sz: float in [-1.0, 1.0]:      # corner pieces
				t.push_at(Vector3(hx - 0.011, hy, sz * (hz - 0.013)))
				J.slab(t, PackedVector2Array([Vector2(0.0155, -0.0145 * sz), Vector2(0.0155, 0.0145 * sz), Vector2(-0.014, 0.0145 * sz), Vector2(-0.002, 0.002 * sz)]), -0.002, 0.0018, "brass", 1, 0.0008)
				t.pop()
				t.box(Vector3(hx + 0.004, hy * 0.5, sz * 0.05), Vector3(0.003, hy + 0.002, 0.014), "leather_dark" if who == 0 else "brass", Vector3.ZERO, false)
		# what it is, stamped in the middle of the cover
		t.push_at(Vector3(0.004, hy, 0))
		if who == 0:
			J.turned(t, Vector3.ZERO, [Vector2(0.026, 0), Vector2(0.026, 0.002), Vector2(0.021, 0.0025), Vector2(0.014, 0.001), Vector2(0, 0.004)], 14, "brass")
		elif who == 1:
			for k in 4:
				var a := TAU * k / 4.0
				t.tube([Vector3(cos(a) * 0.006, 0, sin(a) * 0.009), Vector3(cos(a) * 0.03, 0, sin(a) * 0.045)], [0.0028, 0.0012], "gold", 4)
			for q: Vector2 in [Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1)]:
				t.tube([Vector3(q.x * 0.07, 0, q.y * 0.1), Vector3(q.y * 0.07, 0, -q.x * 0.1)], [0.0012, 0.0012], "gold", 3)
		else:
			t.lathe(Vector3.ZERO, [Vector2(0.014, 0), Vector2(0.011, 0.005), Vector2(0, 0.0055)], 6, "gem_red")
			J.turned(t, Vector3.ZERO, [Vector2(0.021, 0), Vector2(0.019, 0.003), Vector2(0.0135, 0.003)], 14, "brass")
		t.pop()
		J.cloth(t, 1, 5, ["cloth_red", "cloth_gold", "cloth_blue"][who], 0, Vector2(0.008, 0.07), func(u: float, v: float) -> Vector3:
			return Vector3(-0.02 + u * 0.008 + 0.006 * sin(v * 3.0), hy * 0.5 - 0.016 * v * v, hz - 0.008 + v * 0.05), ""))
	tm.pop()


static func book_stack(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 4) -> void:
	var y := 0.0
	for k in n:
		var big := 1.0 - 0.35 * float(k) / maxf(n, 1.0)
		var sz := Vector3(rng.randf_range(0.17, 0.22) * big + 0.02, rng.randf_range(0.028, 0.062), rng.randf_range(0.23, 0.3) * big + 0.02)
		book(tm, p + Vector3(rng.randf_range(-0.025, 0.025), y, rng.randf_range(-0.02, 0.02)), rng.randf_range(-28, 28) + 180 * (rng.randi() % 2), ["book_red", "book_blue", "book_green", "leather", "leather_dark"][rng.randi() % 5], sz)
		y += sz.y
	if n >= 4 and rng.randf() < 0.5:      # a pair of spectacles left on top
		var q := p + Vector3(0, y + 0.004, 0.02)
		for sx: float in [-1.0, 1.0]:
			tm.tube(_arc(Vector3.ZERO, 0.021, 0, TAU, 12).map(func(v: Vector3) -> Vector3: return q + Vector3(sx * 0.026 + v.x, 0, v.y)), _radii(13, 0.002, 0.002), "brass", 4)
			tm.lathe(q + Vector3(sx * 0.026, -0.001, 0), [Vector2(0.02, 0), Vector2(0, 0.001)], 12, "glass_clear")


## Lying open: two swelling halves of leaves, the top one lifting, lines of
## writing, a big painted letter, a ribbon down the middle.
static func open_book(tm: TownMesh, p: Vector3, yaw: float, s := 1.0, cover := "book_red") -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "open_book/" + cover, Transform3D(Basis.from_scale(Vector3(s, s, s)), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var swell := func(x: float) -> float: return 0.009 + 0.030 * pow(sin(clampf(x / 0.2, 0.0, 1.0) * PI * 0.5 + 0.12), 1.0) * exp(-x * 2.2) - 0.012 * smoothstep(0.0, 0.03, 0.03 - x)
		for sx: float in [-1.0, 1.0]:
			t.push_at(Vector3(sx * 0.113, 0, 0))
			J.slab(t, PackedVector2Array([Vector2(-0.113, -0.152), Vector2(0.113, -0.152), Vector2(0.113, 0.152), Vector2(-0.113, 0.152)]), 0.0, 0.006, cover, 2, 0.002)
			t.pop()
			J.sheet(t, 10, 1, "parchment", Vector3.UP, Vector2(0.2, 0.28), func(u: float, v: float) -> Vector3:
				var x := u * 0.208
				return Vector3(sx * x, float(swell.call(x)), lerpf(-0.14, 0.14, v)))
			for sz: float in [-1.0, 1.0]:      # the block of leaves seen from its ends
				J.sheet(t, 10, 2, "parchment", Vector3(0, 0, sz), Vector2(0.2, 0.03), func(u: float, v: float) -> Vector3:
					var x := u * 0.208
					return Vector3(sx * x, lerpf(0.006, float(swell.call(x)), v), sz * (0.14 + 0.0015 * (roundi(v * 2.0) % 2))))
			J.sheet(t, 6, 2, "parchment", Vector3(sx, 0.2, 0), Vector2(0.28, 0.03), func(u: float, v: float) -> Vector3:
				return Vector3(sx * (0.208 + 0.0018 * (roundi(v * 2.0) % 2)), lerpf(0.006, float(swell.call(0.208)), v), lerpf(-0.14, 0.14, u)))
			var d := J.dice(5 + int(sx))
			for k in 9:      # writing: words, not bars
				var z := -0.095 + k * 0.0235
				var x := 0.034 if sx > 0.0 else 0.186
				if sx < 0.0 and k < 3:
					x -= 0.047
				var end := 0.186 if sx > 0.0 else 0.034
				while absf(end - x) > 0.018:
					var w := minf(d.randf_range(0.010, 0.030), absf(end - x))
					var x1 := x + sx * w
					var q0 := Vector3(sx * x, float(swell.call(x)) + 0.0009, z)
					var q1 := Vector3(sx * x1, float(swell.call(x1)) + 0.0009, z + d.randf_range(-0.001, 0.001))
					var o := Vector3(0, 0, 0.0022)
					t.quad(q0 - o, q1 - o, q1 + o, q0 + o, "ink", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
					x = x1 + sx * 0.007
					if k == 8 and d.randf() < 0.4:
						break
			if sx < 0.0:      # the painted capital
				var x := -0.163
				t.box(Vector3(x, float(swell.call(0.163)) + 0.0008, -0.073), Vector3(0.036, 0.0012, 0.042), "paint_blue", Vector3(0, 0, -5), false)
				t.tube(_arc(Vector3.ZERO, 0.011, 0.6, TAU - 0.6, 9).map(func(v: Vector3) -> Vector3: return Vector3(x + v.x, float(swell.call(0.163)) + 0.002, -0.073 + v.y)), _radii(10, 0.0022, 0.0022), "gold", 4)
		# one leaf half turned
		J.sheet(t, 7, 3, "parchment", Vector3.UP, Vector2(0.2, 0.28), func(u: float, v: float) -> Vector3:
			var a := u * 1.0
			return Vector3(0.004 + sin(a) * 0.17, float(swell.call(0.0)) + 0.002 + (1.0 - cos(a)) * 0.13 + u * 0.03 + 0.012 * v * u, lerpf(-0.137, 0.137, v)), true)
		J.cloth(t, 1, 8, "cloth_red", 0, Vector2(0.009, 0.36), func(u: float, v: float) -> Vector3:
			var z := lerpf(-0.14, 0.2, v)
			return Vector3((u - 0.5) * 0.009 + 0.004 * sin(v * 9.0), 0.012 if z < 0.14 else 0.012 - 0.011 * smoothstep(0.14, 0.18, z), z), ""))
	tm.pop()


## Rolled, its outer end lifting, the spiral showing at both ends, tied with tape
## and closed with a wax seal.
static func scroll(tm: TownMesh, p: Vector3, yaw: float, length := 0.36, rot := Vector3.ZERO, tie := "cloth_red") -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "scroll/" + tie, Transform3D(Basis.from_scale(Vector3(length / 0.36, 1, 1)), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		J.sheet(t, 2, 26, "parchment", Vector3.UP, Vector2(0.36, 0.7), func(u: float, v: float) -> Vector3:
			var a := v * 3.4 * TAU
			var r := 0.010 + 0.0062 * a / TAU + 0.010 * smoothstep(0.93, 1.0, v)
			var end := 0.18 + 0.004 * sin(a * 0.7)
			return Vector3(lerpf(-end, end, u), 0.034 + sin(a + 0.6) * r, cos(a + 0.6) * r), true)
		t.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.01, 0.034, 0)))
		J.turned(t, Vector3.ZERO, [Vector2(0.031, 0), Vector2(0.0325, 0.002), Vector2(0.0325, 0.016), Vector2(0.031, 0.018)], 14, "paint_red" if tie == "cloth_red" else "paint_blue" if tie == "cloth_blue" else "paint_ochre")
		t.pop()
		t.push(Transform3D(Basis(Vector3.RIGHT, 0.7), Vector3(0.001, 0.06, 0.02)))
		J.turned(t, Vector3.ZERO, [Vector2(0.0165, 0), Vector2(0.018, 0.003), Vector2(0.014, 0.0055), Vector2(0.0125, 0.004), Vector2(0, 0.0045)], 11, "paint_red")
		t.tube([Vector3(-0.006, 0.0055, 0), Vector3(0.006, 0.0055, 0)], [0.0018, 0.0018], "paint_red", 4)
		t.tube([Vector3(0, 0.0055, -0.006), Vector3(0, 0.0055, 0.006)], [0.0018, 0.0018], "paint_red", 4)
		t.pop())
	tm.pop()


static func inkwell(tm: TownMesh, p: Vector3, yaw: float = 0.0) -> void:
	J.stamp(tm, "inkwell", Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), p), 0, func(t: TownMesh) -> void:
		# a squat pot of dark glass in a leaden foot, a ring of dried ink
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.046, 0), Vector2(0.048, 0.004), Vector2(0.038, 0.009)], 16, "iron")
		J.turned(t, Vector3(0, 0.007, 0), [Vector2(0.036, 0), Vector2(0.043, 0.012), Vector2(0.041, 0.028), Vector2(0.026, 0.042), Vector2(0.019, 0.048), Vector2(0.0235, 0.056), Vector2(0.021, 0.06), Vector2(0.015, 0.056), Vector2(0.015, 0.04), Vector2(0, 0.04)], 16, "glass_dark")
		for k in 3:
			t.lathe(Vector3([0.06, 0.068, -0.055][k], 0, [0.02, 0.03, 0.03][k]), [Vector2([0.008, 0.004, 0.005][k], 0), Vector2(0, 0.001)], 9, "ink"))
	quill(tm, p + Vector3(0, 0.045, 0), yaw)


static func quill(tm: TownMesh, base: Vector3, yaw: float) -> void:
	_at(tm, base, yaw, Vector3(0, 0, -24))
	feather(tm, Vector3.ZERO, 0.26, "feather")
	tm.tube([Vector3(0, -0.018, 0), Vector3(0, 0.02, 0)], [0.0008, 0.0033], "ink", 4)
	tm.pop()


## A tallow candle that has been burning: a hollow at the wick, runs down the
## side, a dish with a finger ring, and a living flame.
static func candle(tm: TownMesh, p: Vector3, h := 0.16, holder := true) -> void:
	if holder:
		J.stamp(tm, "chamberstick", Transform3D(Basis(Vector3.UP, p.x * 11.0 + p.z * 5.0), p), 0, func(t: TownMesh) -> void:
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.062, 0.012), Vector2(0.066, 0.02), Vector2(0.061, 0.021), Vector2(0.045, 0.007), Vector2(0.019, 0.006), Vector2(0.016, 0.018), Vector2(0.021, 0.03), Vector2(0.026, 0.053), Vector2(0.034, 0.057), Vector2(0.022, 0.06)], 18, "brass")
			t.tube(_arc(Vector3(0.083, 0.02, 0), 0.02, 0.0, TAU, 12), _radii(13, 0.004, 0.004), "brass", 5))
		p += Vector3(0, 0.05, 0)
	J.stamp(tm, "candle", Transform3D(Basis(Vector3.UP, p.x * 9.0) * Basis.from_scale(Vector3(1, h / 0.16, 1)), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 9, 6, "wax", Vector3.LEFT, Vector2(0.13, 0.16), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var row: Array = [[0.0, 0.0225], [0.05, 0.021], [0.1, 0.0205], [0.142, 0.021], [0.157, 0.0205], [0.153, 0.013], [0.147, 0.0]][roundi(v * 6.0)]
			var dip := 0.010 * smoothstep(0.12, 0.155, row[0]) * maxf(cos(a - 0.6), 0.0)
			return Vector3(cos(a) * row[1], row[0] - dip, sin(a) * row[1]))
		for k in 5:      # wax that got away, a bead at the end of each run
			var a: float = [0.6, 0.95, 2.6, 4.1, 5.3][k]
			var d := Vector3(cos(a), 0, sin(a)) * 0.0205
			var low: float = [0.03, 0.075, 0.1, 0.05, 0.085][k]
			t.tube([d + Vector3(0, 0.146, 0), d * 1.06 + Vector3(0, low + 0.02, 0), d * 1.1 + Vector3(0, low, 0), d * 1.0 + Vector3(0, low - 0.006, 0)], [0.004, 0.0035, 0.0055, 0.002], "wax", 5))
	tm.tube([p + Vector3(0, h * 0.9, 0), p + Vector3(0.001, h + 0.004, 0), p + Vector3(0.004, h + 0.012, 0)], [0.0016, 0.0016, 0.0012], "ink", 4)
	tm.flame(p + Vector3(0.002, h - 0.002, 0), 0.034, 0.062)


## A smith's floor stand: three legs scrolled at the foot, a twisted stem, a drip
## tray with a row of points, a fat candle on it.
static func candle_stand(tm: TownMesh, p: Vector3, h := 1.3) -> void:
	J.stamp(tm, "candle_stand/%.2f" % h, Transform3D(Basis(Vector3.UP, p.x * 3.0), p), 0, func(t: TownMesh) -> void:
		for k in 3:
			var a := TAU * k / 3.0
			var d := Vector3(cos(a), 0, sin(a))
			var pts := [Vector3(0, 0.26, 0) + d * 0.012, Vector3(0, 0.22, 0) + d * 0.07, Vector3(0, 0.12, 0) + d * 0.13, Vector3(0, 0.025, 0) + d * 0.19]
			for i in 7:
				var c := i / 6.0 * 4.6 - 0.9
				pts.append(d * (0.205 + cos(c) * 0.024 * (1.0 - i * 0.09)) + Vector3(0, 0.035 + sin(c) * 0.026 * (1.0 - i * 0.09), 0))
			t.tube(pts, [0.012, 0.012, 0.011, 0.010, 0.009, 0.009, 0.008, 0.008, 0.007, 0.007, 0.009], "iron", 5)
		for strand in 2:      # two bars twisted hot
			var line := []
			for k in 33:
				var v := k / 32.0
				var tw := v * 15.0 + strand * PI
				var r := 0.0085 + 0.011 * exp(-pow((v - 0.5) / 0.06, 2.0))
				line.append(Vector3(cos(tw) * r, 0.24 + v * (h - 0.24), sin(tw) * r))
			t.tube(line, _radii(33, 0.0085, 0.0085), "iron", 5)
		for y: float in [0.24, h - 0.05]:
			J.turned(t, Vector3(0, y, 0), [Vector2(0.012, 0), Vector2(0.025, 0.01), Vector2(0.025, 0.022), Vector2(0.012, 0.032)], 10, "iron")
		J.turned(t, Vector3(0, h, 0), [Vector2(0, -0.006), Vector2(0.07, 0), Vector2(0.105, 0.02), Vector2(0.11, 0.032), Vector2(0.103, 0.031), Vector2(0.066, 0.01), Vector2(0, 0.007)], 20, "iron")
		for k in 9:
			var a := TAU * k / 9.0
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([d * 0.106 + Vector3(0, h + 0.03, 0), d * 0.12 + Vector3(0, h + 0.056, 0), d * 0.112 + Vector3(0, h + 0.072, 0)], [0.006, 0.005, 0.001], "iron", 4)
		J.sheet(t, 16, 6, "wax", Vector3.LEFT, Vector2(0.3, 0.22), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var row: Array = [[0.0, 0.066], [0.02, 0.054], [0.1, 0.049], [0.19, 0.048], [0.215, 0.046], [0.205, 0.03], [0.195, 0.0]][roundi(v * 6.0)]
			var lump := 1.0 + 0.07 * sin(a * 3.0) * smoothstep(0.1, 0.0, row[0]) + 0.03 * sin(a * 5.0 + 1.0)
			return Vector3(cos(a) * row[1] * lump, h + 0.008 + row[0] - 0.022 * smoothstep(0.15, 0.21, row[0]) * maxf(sin(a), 0.0), sin(a) * row[1] * lump))
		for k in 7:
			var a := k * 0.93
			var d := Vector3(cos(a), 0, sin(a)) * 0.048
			var low := 0.03 + 0.12 * absf(sin(k * 2.3))
			t.tube([d + Vector3(0, h + 0.19, 0), d * 1.05 + Vector3(0, h + low + 0.03, 0), d * 1.1 + Vector3(0, h + low, 0)], [0.008, 0.007, 0.009], "wax", 5))
	tm.tube([p + Vector3(0, h + 0.2, 0), p + Vector3(0.002, h + 0.228, 0)], [0.002, 0.0015], "ink", 4)
	tm.flame(p + Vector3(0.002, h + 0.212, 0), 0.05, 0.1)


## A sheet pinned flat to a wall (map, notice, chart), facing +Z at p, gently
## curled, a corner torn off. Without ink: a bare one.
static func wall_sheet(tm: TownMesh, p: Vector3, yaw: float, size: Vector2, mat := "parchment", ink := true, rng: RandomNumberGenerator = null) -> void:
	_at(tm, p, yaw)
	var r := rng if rng else J.dice(_which(tm, Vector3.ZERO, 9999))
	var form := r.randi() % 3 if ink and size.x > 0.34 else 3
	if form == 0:      # a chart, with coast, hills and somebody's cross on it
		_market().chart(tm, Vector3(0, 0, 0.004), size, r)
		tm.pop()
		return
	var off := r.randf() * 9.0
	var curl := func(u: float, v: float) -> float: return 0.006 + 0.022 * pow(absf(u - 0.5) * 2.0, 4.0) * (1.0 - v * 0.7) + 0.034 * pow(maxf(0.0, 0.32 - v) * 3.1, 2.0) * (0.5 + 0.5 * sin(u * 3.0 + off))
	var at := func(u: float, v: float) -> Vector3:
		var frayed := 0.012 * sin(u * 31.0 + off) * sin(u * 13.0) * smoothstep(0.1, 0.0, v)
		return Vector3((u - 0.5) * size.x * (1.0 + 0.012 * sin(v * 11.0 + off)), (v - 0.5) * size.y + frayed, float(curl.call(u, v)))
	J.sheet(tm, 10, 8, mat, Vector3.BACK, size, at)
	var spot := func(u: float, v: float) -> Vector3: return at.call(u, v) + Vector3(0, 0, 0.0018)
	if ink and form < 3:
		var pen := func(u0: float, u1: float, v: float, thick: float, key: String) -> void:
			var n := maxi(1, ceili((u1 - u0) * 6.0))
			for i in n:
				var a: Vector3 = spot.call(lerpf(u0, u1, float(i) / n), v)
				var b: Vector3 = spot.call(lerpf(u0, u1, float(i + 1) / n), v)
				var o := Vector3(0, thick, 0)
				tm.quad(a - o, b - o, b + o, a + o, key, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
		if form == 1:      # a notice: a heading, words, a red seal on a ribbon
			pen.call(0.3, 0.7, 0.86, 0.008, "ink")
			for k in 7:
				var v := 0.74 - k * 0.072
				var u := 0.12
				var end := 0.88 if k < 6 else 0.5
				while u < end - 0.03:
					var w := minf(r.randf_range(0.04, 0.13), end - u)
					pen.call(u, u + w, v, 0.0032, "ink")
					u += w + 0.028
			for sx: float in [-1.0, 1.0]:
				J.cloth(tm, 1, 3, "cloth_red", 0, Vector2(0.016, 0.09), func(u: float, v: float) -> Vector3:
					return spot.call(0.76, 0.2) + Vector3((u - 0.5) * 0.016 + sx * v * 0.022, -v * 0.085, 0.004), "")
			J.turned_flat(tm, spot.call(0.76, 0.2) + Vector3(0, 0, 0.004), 0.022, 0.006, "paint_red")
		else:      # a study: a plant or a tool drawn large, with small remarks
			var stem := []
			for k in 9:
				var v := 0.16 + k * 0.078
				stem.append(spot.call(0.42 + 0.03 * sin(v * 6.0 + off), v))
			tm.tube(stem, _radii(9, 0.0028, 0.0014), "ink", 4)
			for k in 7:
				var c: Vector3 = stem[k + 1]
				var sx := 1.0 if k % 2 == 0 else -1.0
				var l := size.x * (0.19 - k * 0.016)
				for edge: float in [-1.0, 1.0]:
					tm.tube([c, c + Vector3(sx * l * 0.5, l * 0.38 + edge * l * 0.17, 0.002), c + Vector3(sx * l, l * 0.42, 0.0)], [0.0014, 0.0014, 0.0008], "ink", 3)
				tm.tri(c, c + Vector3(sx * l * 0.5, l * 0.21, 0.001), c + Vector3(sx * l, l * 0.42, 0.0), "paint_green", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
				tm.tri(c, c + Vector3(sx * l * 0.5, l * 0.55, 0.001), c + Vector3(sx * l, l * 0.42, 0.0), "paint_green", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
			for k in 6:
				var a := TAU * k / 6.0
				tm.blob(stem[8] + Vector3(cos(a), sin(a), 0) * 0.017, Vector3(0.011, 0.011, 0.0015), "paint_red", 6, 3)
			for k in 4:
				pen.call(0.72, 0.72 + r.randf_range(0.1, 0.18), 0.8 - k * 0.05 - (0.3 if k > 1 else 0.0), 0.0026, "ink")
	for q: Vector2 in [Vector2(0.06, 0.95), Vector2(0.94, 0.94)]:
		var c: Vector3 = at.call(q.x, q.y)
		tm.push_at(c, 0, Vector3(80, 0, r.randf_range(-15, 15)))
		tm.lathe(Vector3.ZERO, [Vector2(0.004, 0), Vector2(0.011, 0.004), Vector2(0.007, 0.009), Vector2(0, 0.01)], 7, "iron")
		tm.pop()
	tm.pop()


static func dividers(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "dividers", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		for sx: float in [-1.0, 1.0]:
			t.tube([Vector3(sx * 0.004, 0.012, 0), Vector3(sx * 0.026, 0.012, 0.045), Vector3(sx * 0.046, 0.01, 0.1)], [0.005, 0.0065, 0.004], "brass", 6)
			t.tube([Vector3(sx * 0.046, 0.01, 0.1), Vector3(sx * 0.062, 0.006, 0.155)], [0.0035, 0.0008], "steel", 5)
		J.turned(t, Vector3(0, 0.004, 0), [Vector2(0, 0), Vector2(0.012, 0), Vector2(0.0135, 0.008), Vector2(0.012, 0.016), Vector2(0.004, 0.018), Vector2(0, 0.02)], 12, "brass")
		t.tube(_arc(Vector3.ZERO, 0.05, 1.13, 2.01, 6).map(func(v: Vector3) -> Vector3: return Vector3(v.x, 0.012, v.y)), _radii(7, 0.0028, 0.0028), "brass", 4)
		t.tube([Vector3(0, 0.012, -0.01), Vector3(0, 0.014, -0.032)], [0.004, 0.0055], "brass", 6))
	tm.pop()


# ---------------------------------------------------------------- arms and armour

## A sword lying or hanging: hilt at p, blade along local +Y (rotate with rot).
## A fullered blade with real edges, a cross that droops to its tips, a grip
## bound in cord, a wheel pommel.
static func sword(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 0.85, metal := "steel") -> void:
	_at(tm, p, yaw, rot)
	var short := length < 0.6
	J.stamp(tm, "sword/%s/%s" % [metal, short], Transform3D(Basis.from_scale(Vector3(1, length / 0.85, 1)), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var wide := func(y: float) -> float: return lerpf(0.029, 0.021, y / 0.85) * (1.0 - smoothstep(0.70, 0.852, y)) * (1.4 if short else 1.0) + 0.0008
		for sz: float in [-1.0, 1.0]:      # each face: edge, bevel, fuller, bevel, edge
			for k in 8:
				var y0 := 0.85 * k / 8.0
				var y1 := 0.85 * (k + 1) / 8.0
				var w0: float = wide.call(y0)
				var w1: float = wide.call(y1)
				for sx: float in [-1.0, 1.0]:
					var ridge0 := Vector3(sx * w0 * 0.38, y0, sz * 0.0052 * (1.0 - y0 * 0.5))
					var ridge1 := Vector3(sx * w1 * 0.38, y1, sz * 0.0052 * (1.0 - y1 * 0.5))
					t.quad(Vector3(sx * w0, y0, 0), Vector3(sx * w1, y1, 0), ridge1, ridge0, metal, [], [Vector3(sx * 0.42, 0, sz), Vector3(sx * 0.42, 0, sz), Vector3(sx * 0.42, 0, sz), Vector3(sx * 0.42, 0, sz)])
					var deep := 0.0018 if k < 6 else 0.0045
					t.quad(ridge0, ridge1, Vector3(0, y1, sz * deep), Vector3(0, y0, sz * deep), metal, [], [Vector3(-sx * 0.5, 0, sz), Vector3(-sx * 0.5, 0, sz), Vector3(0, 0, sz), Vector3(0, 0, sz)]))
	J.stamp(tm, "hilt", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(-0.115, -0.026, 0), Vector3(-0.108, -0.014, 0), Vector3(-0.05, 0.0, 0), Vector3(0, 0.004, 0), Vector3(0.05, 0.0, 0), Vector3(0.108, -0.014, 0), Vector3(0.115, -0.026, 0)], [0.007, 0.0125, 0.0085, 0.0125, 0.0085, 0.0125, 0.007], "brass", 8)
		J.turned(t, Vector3(0, -0.152, 0), [Vector2(0.011, 0), Vector2(0.0135, 0.02), Vector2(0.0165, 0.07), Vector2(0.014, 0.12), Vector2(0.0125, 0.148)], 10, "leather_dark")
		var cord := []
		for k in 41:
			var v := k / 40.0
			var a := v * TAU * 8.0
			var r := lerpf(0.0125, 0.017, sin(v * PI))
			cord.append(Vector3(cos(a) * r, -0.148 + v * 0.138, sin(a) * r))
		t.tube(cord, _radii(41, 0.0022, 0.0022), "rope", 4)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, -0.177, -0.013)))
		J.turned(t, Vector3.ZERO, [Vector2(0, -0.002), Vector2(0.012, 0), Vector2(0.021, 0.003), Vector2(0.028, 0.008), Vector2(0.028, 0.018), Vector2(0.021, 0.023), Vector2(0.012, 0.026), Vector2(0, 0.028)], 16, "brass")
		t.pop())
	tm.pop()


## Foot of the haft at p, head at local +Y: a bearded axe, the haft curved, wedge
## in its eye.
static func axe(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 0.8) -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "haft/axe", Transform3D(Basis.from_scale(Vector3(1, length / 0.8, 1)), Vector3.ZERO), J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		t.push(Transform3D(Basis.from_scale(Vector3(1.25, 1, 0.8)), Vector3.ZERO))
		t.tube([Vector3(-0.022, 0.0, 0), Vector3(-0.012, 0.03, 0), Vector3(0.004, 0.16, 0), Vector3(0.014, 0.4, 0), Vector3(0.003, 0.65, 0), Vector3(0, 0.8, 0)], [0.021, 0.0205, 0.016, 0.017, 0.018, 0.0185], "wood", 8)
		t.pop())
	J.stamp(tm, "axe_head", Transform3D(Basis(), Vector3(0, length - 0.055, 0)), 0, func(t: TownMesh) -> void:
		# outline from the poll round the bit; thick at the eye, nothing at the edge
		var top := [Vector2(-0.045, 0.028), Vector2(0.025, 0.034), Vector2(0.07, 0.03), Vector2(0.12, 0.052), Vector2(0.158, 0.078)]
		var low := [Vector2(-0.045, -0.028), Vector2(0.025, -0.036), Vector2(0.06, -0.034), Vector2(0.095, -0.075), Vector2(0.135, -0.118)]
		var thick := [0.021, 0.024, 0.014, 0.007, 0.0006]
		for sz: float in [-1.0, 1.0]:
			J.sheet(t, 12, 6, "steel", Vector3(0, 0, sz), Vector2(0.2, 0.15), func(u: float, v: float) -> Vector3:
				var f := u * 4.0
				var i := mini(int(f), 3)
				var s := f - i
				var q := (low[i] as Vector2).lerp(low[i + 1], s).lerp((top[i] as Vector2).lerp(top[i + 1], s), v)
				q.x += 0.026 * sin(v * PI) * smoothstep(0.6, 1.0, u)
				return Vector3(q.x, q.y, sz * lerpf(thick[i], thick[i + 1], s) * (1.0 - 0.25 * pow(absf(v - 0.5) * 2.0, 3.0))))
		for line: Array in [top, low]:
			for i in 4:
				var a := Vector3(line[i].x, line[i].y, 0)
				var b := Vector3(line[i + 1].x, line[i + 1].y, 0)
				var ta := Vector3(0, 0, thick[i] * 0.75)
				var tb := Vector3(0, 0, thick[i + 1] * 0.75)
				if line == top:      # the upper edge faces up, the lower one down
					t.quad(a + ta, b + tb, b - tb, a - ta, "steel")
				else:
					t.quad(a - ta, b - tb, b + tb, a + ta, "steel")
		t.box(Vector3(-0.045, 0, 0), Vector3(0.008, 0.056, 0.032), "iron", Vector3.ZERO, false)
		t.box(Vector3(0, 0.06, 0), Vector3(0.028, 0.012, 0.006), "wood_dark", Vector3(0, 0, 4), false))
	tm.pop()


static func hammer(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 0.4, head := 0.06) -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "haft/hammer", Transform3D(Basis.from_scale(Vector3(1, length / 0.4, 1)), Vector3.ZERO), J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		t.push(Transform3D(Basis.from_scale(Vector3(1.0, 1, 0.8)), Vector3.ZERO))
		t.tube([Vector3(0, 0, 0), Vector3(0, 0.012, 0), Vector3(0, 0.1, 0), Vector3(0.002, 0.22, 0), Vector3(0, 0.4, 0)], [0.012, 0.0175, 0.0175, 0.012, 0.014], "wood", 8)
		t.pop())
	J.stamp(tm, "hammer_head", Transform3D(Basis.from_scale(Vector3.ONE * head / 0.06), Vector3(0, length - head * 0.75, 0)), 0, func(t: TownMesh) -> void:
		# a square face, a waist, a cross peen drawn thin; the face mushroomed by use
		var rows := [[-0.088, 0.0, 0.0], [-0.088, 0.036, 0.036], [-0.082, 0.041, 0.041], [-0.072, 0.036, 0.036], [-0.045, 0.029, 0.03], [-0.022, 0.034, 0.034], [0.022, 0.034, 0.034], [0.045, 0.027, 0.031], [0.085, 0.007, 0.033], [0.09, 0.0, 0.0]]
		J.sheet(t, 24, rows.size() - 1, "iron", Vector3.UP, Vector2(0.24, 0.2), func(u: float, v: float) -> Vector3:
			var q: Array = rows[roundi(v * (rows.size() - 1))]
			var a := u * TAU
			var sq := func(x: float) -> float: return signf(x) * pow(absf(x), 0.45)
			return Vector3(q[0], sin(a) * 0.0 + float(sq.call(sin(a))) * q[1], float(sq.call(cos(a))) * q[2]))
		t.box(Vector3(0, 0.036, 0), Vector3(0.018, 0.006, 0.024), "wood_dark", Vector3(0, 8, 0), false))
	tm.pop()


static func tongs(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO) -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "tongs", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		for sx: float in [-1.0, 1.0]:
			t.tube([Vector3(sx * 0.034, -0.01, 0), Vector3(sx * 0.03, 0.02, 0), Vector3(sx * 0.024, 0.16, 0), Vector3(sx * 0.013, 0.29, sx * 0.003), Vector3(-sx * 0.012, 0.335, sx * 0.004), Vector3(-sx * 0.032, 0.375, 0), Vector3(-sx * 0.026, 0.415, 0), Vector3(-sx * 0.006, 0.44, 0), Vector3(-sx * 0.005, 0.485, 0)],
				[0.0055, 0.0065, 0.007, 0.0095, 0.0095, 0.0085, 0.0095, 0.0105, 0.0085], "iron", 6)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.312, -0.016)))
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.009, 0.001), Vector2(0.012, 0.006), Vector2(0.0125, 0.026), Vector2(0.009, 0.031), Vector2(0, 0.033)], 10, "iron")
		t.pop())
	tm.pop()


## Flat iron bent round, a groove with nail holes in it, heels turned down, a clip
## at the toe. It stands on its heels at p (or lies: rot).
static func horseshoe(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO) -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "horseshoe", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		var rows := [[0.0, 0.0], [0.004, 0.007], [0.012, 0.008], [0.015, 0.0045], [0.018, 0.008], [0.026, 0.007], [0.029, 0.0], [0.026, -0.006], [0.004, -0.006], [0.0, 0.0]]
		J.sheet(t, 24, 9, "iron", Vector3.BACK, Vector2(0.28, 0.06), func(u: float, v: float) -> Vector3:
			var a := lerpf(-0.62, PI + 0.62, u)
			var q: Array = rows[roundi(v * 9.0)]
			var heel := smoothstep(0.75, 1.0, absf(u * 2.0 - 1.0))
			var r: float = 0.05 + float(q[0]) * (1.0 - 0.25 * heel)
			return Vector3(cos(a) * r, sin(a) * r * 1.12, q[1] * (1.0 + 0.7 * heel)))
		for sx: float in [-1.0, 1.0]:
			var a := -0.62
			t.blob(Vector3(sx * cos(a) * 0.062, sin(a) * 0.069, 0.0), Vector3(0.0135, 0.008, 0.0125), "iron", 8, 4)
			for k in 4:
				var b := 0.05 + k * 0.34
				t.box(Vector3(sx * cos(b) * 0.065, sin(b) * 0.0728, 0.0048), Vector3(0.0032, 0.0055, 0.0024), "ink", Vector3(0, 0, rad_to_deg(b) * sx), false)
		t.tri(Vector3(-0.011, 0.088, 0.003), Vector3(0.011, 0.088, 0.003), Vector3(0, 0.098, 0.018), "iron")
		t.tri(Vector3(0.011, 0.088, -0.001), Vector3(-0.011, 0.088, -0.001), Vector3(0, 0.098, 0.018), "iron"))
	tm.pop()


## A round shield facing +Z: planks under paint, a device in a second colour (sun,
## wheel, quarters, wave or star), a hide rim laced on, a domed boss, sword cuts.
static func round_shield(tm: TownMesh, p: Vector3, yaw: float, paint: String, r := 0.38, tilt := 0.0) -> void:
	_at(tm, p, yaw, Vector3(tilt, 0, 0))
	var field := _heraldry(paint)
	var device := _which(tm, Vector3.ZERO, 5)
	J.stamp(tm, "round_shield/%s/%d" % [field[0], device], Transform3D(Basis.from_scale(Vector3.ONE * r / 0.38), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var bulge := func(q: Vector2) -> float: return 0.052 * (1.0 - pow(q.length() / 0.37, 2.0)) + 0.014
		var inside := func(q: Vector2) -> bool:
			var a := atan2(q.y, q.x)
			var l := q.length() / 0.37
			match device:
				0: return l < 0.42 + 0.44 * pow(absf(cos(a * 6.0)), 3.0)       # a sun
				1: return posmod(roundi((a + l * 2.4) / TAU * 12.0), 2) == 0        # a turning wheel
				2: return (q.x > 0.0) == (q.y > 0.0)        # quarters
				3: return absf(q.y - 0.055 * sin(q.x * 17.0)) < 0.075 or absf(q.y - 0.055 * sin(q.x * 17.0) - 0.17) < 0.028 or absf(q.y - 0.055 * sin(q.x * 17.0) + 0.17) < 0.028
				_: return l > 0.62 and l < 0.78 or l < 0.56 * cos(PI / 5.0) / cos(fposmod(a - PI / 2 + PI / 5.0, TAU / 2.5) - PI / 5.0) * 0.8
		const N := 40
		const M := 9
		for j in M:
			for i in N:
				var at := []
				var nr := []
				var mid := Vector2.ZERO
				for e: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					var a := TAU * e.x / N
					var q := Vector2(cos(a), sin(a)) * 0.365 * e.y / M
					mid += q * 0.25
					var board := absf(fposmod(q.x + 0.045, 0.09) - 0.045)
					at.append(Vector3(q.x, q.y, float(bulge.call(q)) - 0.0025 * (1.0 - smoothstep(0.0, 0.012, 0.045 - board))))
					nr.append(Vector3(q.x * 0.9, q.y * 0.9, 1.0).normalized())
				t.quad(at[0], at[1], at[2], at[3], field[1] if inside.call(mid) else field[0], [], nr)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		J.turned(t, Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.36, 0.0)], 24, "wood_dark")
		J.turned(t, Vector3.ZERO, [Vector2(0.362, -0.002), Vector2(0.379, 0.004), Vector2(0.382, 0.012), Vector2(0.376, 0.022), Vector2(0.348, 0.0245), Vector2(0.346, 0.018)], 36, "leather_dark")
		J.turned(t, Vector3(0, 0.055, 0), [Vector2(0.105, -0.001), Vector2(0.105, 0.004), Vector2(0.078, 0.009), Vector2(0.07, 0.014), Vector2(0.066, 0.034), Vector2(0.046, 0.054), Vector2(0.014, 0.064), Vector2(0.01, 0.074), Vector2(0, 0.077)], 20, "iron")
		t.pop()
		for k in 24:
			var a := TAU * k / 24.0
			t.tube([Vector3(cos(a) * 0.346, sin(a) * 0.346, 0.0245), Vector3(cos(a + 0.05) * 0.362, sin(a + 0.05) * 0.362, 0.028), Vector3(cos(a + 0.08) * 0.378, sin(a + 0.08) * 0.378, 0.021)], [0.0028, 0.0028, 0.0028], "rope", 4)
		for k in 6:
			var a := TAU * k / 6.0 + 0.2
			t.blob(Vector3(cos(a) * 0.092, sin(a) * 0.092, 0.064), Vector3(0.008, 0.008, 0.006), "brass", 7, 4)
		for k in 3:      # old cuts
			var a: float = [0.9, 2.5, 4.4][k]
			var c := Vector3(cos(a) * 0.23, sin(a) * 0.23, 0)
			c.z = float(bulge.call(Vector2(c.x, c.y))) + 0.001
			t.push_at(c, 0, Vector3(0, 0, 35 + k * 62))
			t.tri(Vector3(-0.045, 0, 0), Vector3(0.05, 0.001, -0.004), Vector3(0, 0.005, 0.0), "wood_dark", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
			t.pop())
	tm.pop()


## [field, device] of a painted shield, whatever key the caller uses.
static func _heraldry(paint: String) -> Array:
	for q: Array in [["red", "paint_red", "paint_cream"], ["crimson", "paint_red", "paint_ochre"], ["blue", "paint_blue", "paint_cream"], ["teal", "paint_blue", "paint_ochre"],
			["green", "paint_green", "paint_cream"], ["gold", "paint_ochre", "paint_black"], ["cream", "paint_cream", "paint_red"], ["purple", "paint_black", "paint_red"]]:
		if q[0] in paint:
			return [q[1], q[2]]
	return ["paint_ochre", "paint_black"]


## Kite / heater shield facing +Z, point down: a device painted across it, a
## riveted steel rim, dents along the top.
static func heater_shield(tm: TownMesh, p: Vector3, yaw: float, paint: String, s := 1.0) -> void:
	_at(tm, p, yaw)
	var field := _heraldry(paint)
	var device := _which(tm, Vector3.ZERO, 4)
	J.stamp(tm, "heater/%s/%d" % [field[0], device], Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var half := func(y: float) -> float: return 0.27 * (1.0 if y > 0.02 else pow(maxf(0.0, 1.0 - pow((0.02 - y) / 0.44, 1.75)), 0.72))
		var top := func(x: float) -> float: return 0.31 + 0.018 * cos(x / 0.27 * PI)
		var at := func(u: float, v: float) -> Vector3:
			var y := lerpf(-0.42, 0.3, v)
			var x: float = (u * 2.0 - 1.0) * float(half.call(y))
			y += (float(top.call(x)) - 0.3) * smoothstep(0.75, 1.0, v)
			return Vector3(x, y, 0.062 * (1.0 - pow(absf(x) / 0.29, 2.0)) + 0.01)
		var inside := func(q: Vector2) -> bool:
			match device:
				0: return absf(q.y + 0.03 + absf(q.x) * 0.9 - 0.12) < 0.05        # a chevron
				1: return absf(q.x) < 0.045 or absf(q.y - 0.07) < 0.045       # a cross
				2: return q.y > -q.x * 0.9 and q.y < -q.x * 0.9 + 0.12       # a bend
				_:      # a tower with three points
					var tower := absf(q.x) < 0.075 and q.y > -0.16 and q.y < 0.12
					var door := absf(q.x) < 0.022 and q.y < -0.07
					var teeth := q.y >= 0.12 and q.y < 0.165 and (absf(q.x) < 0.02 or absf(absf(q.x) - 0.066) < 0.022)
					return (tower and not door) or teeth
		const NU := 22
		const NV := 26
		for i in NU:
			for j in NV:
				var q := []
				for e: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					q.append(at.call(float(e.x) / NU, float(e.y) / NV))
				var c: Vector3 = (q[0] + q[2]) * 0.5
				var nr := []
				for e: Vector3 in q:
					nr.append(Vector3(e.x * 1.5, 0, 1).normalized())
				t.quad(q[0], q[1], q[2], q[3], field[1] if inside.call(Vector2(c.x, c.y)) else field[0], [], nr)
		for i in 8:      # its bare wooden back
			for j in 10:
				var q := []
				for e: Vector2i in [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]:
					q.append((at.call(e.x / 8.0, e.y / 10.0) as Vector3) - Vector3(0, 0, 0.012))
				t.quad(q[0], q[1], q[2], q[3], "wood_dark", q.map(func(v: Vector3) -> Vector2: return Vector2(J.SOLID + v.y, v.x)), [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])
		var rim := []
		for k in 13:
			rim.append(at.call(k / 12.0, 1.0))
		for k in 13:
			rim.append(at.call(1.0, 1.0 - (k + 1) / 13.0))
		for k in 13:
			rim.append(at.call(0.0, (k + 1) / 13.0))
		t.tube(rim, _radii(rim.size(), 0.0125, 0.0125), "steel", 6)
		for k in range(1, rim.size(), 3):
			t.blob((rim[k] as Vector3) + Vector3(0, 0, 0.012), Vector3(0.006, 0.006, 0.005), "brass", 6, 3))
	tm.pop()


static func helmet(tm: TownMesh, p: Vector3, yaw: float, metal := "steel", crest := "") -> void:
	if crest == "":
		_market().helm(tm, p + Vector3(0, 0.002, 0), yaw, metal, _which(tm, p, 3))
		return
	_at(tm, p, yaw)
	_market().helm(tm, Vector3.ZERO, 0, metal, 1)
	# a brush of horsehair along the comb, falling behind
	for k in 22:
		var a := lerpf(0.35, 2.75, k / 21.0)
		var foot := Vector3(0.005 * sin(k * 2.0), 0.16 + sin(a) * 0.165, cos(a) * 0.155)
		var out := Vector3(0.012 * sin(k * 5.0), sin(a), cos(a) - 0.25).normalized()
		tm.tube([foot, foot + out * 0.05, foot + out * 0.085 + Vector3(0, -0.01, -0.03)], [0.012, 0.014, 0.003], "fur_dark" if crest.begins_with("fur") else "feather_red", 5)
	tm.pop()


static func mail_shirt(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	## Hanging on a T-bar from a wall hook.
	_at(tm, hook, yaw)
	J.stamp(tm, "mail_shirt", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(-0.38, -0.012, 0.1), Vector3(0, 0.014, 0.1), Vector3(0.38, -0.012, 0.1)], [0.016, 0.018, 0.016], "wood_dark", 7)
		t.tube([Vector3(0, 0.05, 0.01), Vector3(0, 0.055, 0.09), Vector3(0, 0.02, 0.115), Vector3(0, 0.03, 0.13)], [0.008, 0.008, 0.007, 0.004], "iron", 6)
		J.sheet(t, 36, 16, "mail", Vector3.FORWARD, Vector2(1.25, 0.86), func(u: float, v: float) -> Vector3:
			var a := u * TAU + PI * 0.5
			var wide := lerpf(0.255, 0.222, smoothstep(0.0, 0.5, v)) if v < 0.72 else lerpf(0.222, 0.085, pow((v - 0.72) / 0.28, 1.6))
			var fold := 0.17 * sin(a * 6.0 + 1.2 * sin(a)) * (1.0 - v)
			var deep := lerpf(0.095, 0.055, v) * (1.0 + fold)
			var hem := 0.028 * (roundi(u * 36.0) % 4) / 3.0 * (1.0 - smoothstep(0.0, 0.07, v))      # cut in steps
			return Vector3(cos(a) * wide * (1.0 + fold * 0.18), -0.84 + v * 0.85 + hem - 0.035 * smoothstep(0.93, 1.0, v) * maxf(-sin(a), -0.3), 0.1 + sin(a) * deep), true)
		for sx: float in [-1.0, 1.0]:
			J.sheet(t, 16, 8, "mail", Vector3.LEFT, Vector2(0.5, 0.38), func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var path := Vector3(sx * 0.15, -0.075, 0.1).lerp(Vector3(sx * 0.29, -0.17, 0.105), minf(v * 2.0, 1.0)).lerp(Vector3(sx * 0.335, -0.40, 0.11), maxf(v * 2.0 - 1.0, 0.0))
				var along := Vector3(sx * lerpf(0.8, 0.15, v), -lerpf(0.5, 1.0, v), 0).normalized()
				var side := Vector3(along.y, -along.x, 0)
				return path + side * cos(a) * lerpf(0.082, 0.07, v) + Vector3(0, 0, sin(a) * 0.05 * (1.0 + 0.12 * sin(v * 17.0))), true)
		# a leather collar, laced
		t.tube([Vector3(-0.085, 0.012, 0.1), Vector3(-0.06, -0.01, 0.148), Vector3(0, -0.045, 0.165), Vector3(0.06, -0.01, 0.148), Vector3(0.085, 0.012, 0.1)], [0.010, 0.010, 0.010, 0.010, 0.010], "leather", 6)
		for k in 3:
			t.tube([Vector3(-0.012, -0.06 - k * 0.022, 0.158), Vector3(0.012, -0.072 - k * 0.022, 0.158)], [0.003, 0.003], "leather", 4))
	tm.pop()


static func spear_bundle(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 5) -> void:
	## Spears and polearms standing in a barrel, each head another shape.
	TownFurniture.barrel(tm, p)
	for k in n:
		var a := TAU * k / n + rng.randf()
		var foot := p + Vector3(cos(a) * 0.12, 0.35, sin(a) * 0.12)
		var tip := foot + Vector3(cos(a) * 0.25, rng.randf_range(1.45, 1.9), sin(a) * 0.25)
		var mid := foot.lerp(tip, 0.5) + Vector3(0.012, 0, -0.008)
		tm.tube([foot, mid, tip], [0.0175, 0.0165, 0.0145], "wood_dark" if k % 2 else "wood", 7)
		tm.push(_along(tip, (tip - mid).normalized()))
		tm.lathe(Vector3(0, -0.07, 0), [Vector2(0.0165, 0), Vector2(0.018, 0.012), Vector2(0.015, 0.09)], 8, "iron")
		J.turned(tm, Vector3(0, -0.105, 0), [Vector2(0.015, 0), Vector2(0.021, 0.008), Vector2(0.02, 0.026), Vector2(0.015, 0.034)], 8, ["leather", "rope", "cloth_red"][k % 3])
		_spearhead(tm, k % 3)
		tm.pop()


## A frame at p with its Y along dir.
static func _along(p: Vector3, dir: Vector3) -> Transform3D:
	var x := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
	return Transform3D(Basis(x, dir, x.cross(dir)), p)


## In a frame whose Y is the shaft: 0 leaf, 1 winged, 2 a glaive.
static func _spearhead(tm: TownMesh, form: int) -> void:
	J.stamp(tm, "spearhead/%d" % form, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		var out: Array = [
			[[0.0, 0.011], [0.05, 0.016], [0.1, 0.036], [0.15, 0.034], [0.22, 0.02], [0.29, 0.0005]],
			[[0.0, 0.012], [0.06, 0.014], [0.09, 0.03], [0.2, 0.024], [0.28, 0.014], [0.34, 0.0005]],
			[[0.0, 0.014], [0.05, 0.02], [0.12, 0.04], [0.24, 0.05], [0.34, 0.04], [0.43, 0.0005]]][form]
		var bend := 0.05 if form == 2 else 0.0
		for sz: float in [-1.0, 1.0]:
			for sx: float in [-1.0, 1.0]:
				for k in out.size() - 1:
					var y0: float = out[k][0]
					var y1: float = out[k + 1][0]
					var w0: float = out[k][1] * (0.35 if form == 2 and sx < 0.0 else 1.0)
					var w1: float = out[k + 1][1] * (0.35 if form == 2 and sx < 0.0 else 1.0)
					var c0 := bend * pow(y0 / 0.43, 2.0)
					var c1 := bend * pow(y1 / 0.43, 2.0)
					var h0 := sz * 0.0085 * (1.0 - y0 * 1.6)
					var h1 := sz * 0.0085 * (1.0 - y1 * 1.6)
					var n := Vector3(sx * 0.4, 0, sz).normalized()
					t.quad(Vector3(c0 + sx * w0, y0, 0), Vector3(c1 + sx * w1, y1, 0), Vector3(c1, y1, h1), Vector3(c0, y0, h0), "steel", [], [n, n, n, n])
		if form == 1:
			t.tube([Vector3(-0.075, 0.03, 0), Vector3(-0.05, 0.012, 0), Vector3(0, 0.02, 0), Vector3(0.05, 0.012, 0), Vector3(0.075, 0.03, 0)], [0.003, 0.0075, 0.009, 0.0075, 0.003], "steel", 6))


## Cast in an open mould: rough on top, a stamp in each, stacked crosswise.
static func ingots(tm: TownMesh, p: Vector3, yaw: float, mat := "iron", n := 5) -> void:
	_at(tm, p, yaw)
	var d := J.dice(_which(tm, Vector3.ZERO, 999))
	var k := 0
	for row in 4:
		for i in 2:
			if k >= n:
				break
			var off := (i - 0.5) * 0.105
			var q := Vector3(off, row * 0.046, d.randf_range(-0.012, 0.012))
			var turn := 0.0
			if row % 2 == 1:
				q = Vector3(q.z, q.y, off)
				turn = 90.0
			tm.push_at(q, turn + d.randf_range(-5, 5))
			J.stamp(tm, "ingot/" + mat, Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
				J.sheet(t, 20, 6, mat, Vector3.UP, Vector2(0.4, 0.1), func(u: float, v: float) -> Vector3:
					var a := -u * TAU
					var row_: Array = [[0.0, 0.03, 0.075], [0.004, 0.034, 0.08], [0.038, 0.043, 0.095], [0.044, 0.041, 0.092], [0.043, 0.035, 0.085], [0.041, 0.018, 0.05], [0.04, 0.0, 0.0]][roundi(v * 6.0)]
					var sq := func(x: float) -> float: return signf(x) * pow(absf(x), 0.4)
					return Vector3(float(sq.call(cos(a))) * row_[1], row_[0] + 0.0015 * sin(a * 5.0) * v, float(sq.call(sin(a))) * row_[2]))
				t.push_at(Vector3(0, 0.0405, 0))
				J.turned(t, Vector3.ZERO, [Vector2(0.017, 0.002), Vector2(0.014, 0.004), Vector2(0.0115, 0.001), Vector2(0.004, 0.001), Vector2(0, 0.003)], 12, mat)
				t.pop())
			tm.pop()
			k += 1
	tm.pop()


## Lying on a forge's edge, nozzle toward +Z: two pear-shaped boards, the lung of
## pleated hide between them nailed all round, a valve in the top.
static func bellows(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "bellows", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		var wide := func(v: float) -> float: return 0.17 * pow(sin(pow(clampf(v, 0.0, 1.0), 0.62) * PI * 0.94 + 0.06), 0.7) * lerpf(1.0, 0.55, v) + 0.012
		var board := PackedVector2Array()
		for k in 15:
			board.append(Vector2(float(wide.call(k / 14.0)), lerpf(-0.24, 0.24, k / 14.0)))
		for k in 15:
			board.append(Vector2(-float(wide.call(1.0 - k / 14.0)), lerpf(0.24, -0.24, k / 14.0)))
		J.slab(t, board, 0.0, 0.022, "wood_dark", 3, 0.004)
		t.push_at(Vector3(0, 0.155, -0.01), 0, Vector3(9, 0, 0))
		J.slab(t, board, 0.0, 0.022, "wood_dark", 8, 0.004)
		J.turned(t, Vector3(0, 0.021, -0.05), [Vector2(0.036, 0), Vector2(0.038, 0.006), Vector2(0.03, 0.008), Vector2(0, 0.004)], 14, "leather")
		J.beam(t, Vector3(0, 0.03, -0.16), Vector3(0, 0.055, -0.42), 0.03, 0.026, "wood", 4)
		t.pop()
		J.beam(t, Vector3(0, 0.012, -0.2), Vector3(0, 0.012, -0.42), 0.034, 0.024, "wood", 5)
		J.sheet(t, 34, 8, "leather", Vector3.BACK, Vector2(1.0, 0.2), func(u: float, v: float) -> Vector3:
			var i := u * 2.0
			var z := lerpf(-0.24, 0.24, i) if i <= 1.0 else lerpf(0.24, -0.24, i - 1.0)
			var sx := 1.0 if i <= 1.0 else -1.0
			var w: float = float(wide.call((z + 0.24) / 0.48)) * (0.98 if roundi(v * 8.0) % 2 == 0 else 1.13)
			return Vector3(sx * w, lerpf(0.016, 0.16 - (z + 0.01) * 0.158, v), z))
		for k in 13:
			var z := lerpf(-0.21, 0.2, k / 12.0)
			for sx: float in [-1.0, 1.0]:
				var w: float = wide.call((z + 0.24) / 0.48)
				t.blob(Vector3(sx * (w + 0.001), 0.166 - (z + 0.01) * 0.158, z), Vector3(0.005, 0.005, 0.005), "brass", 6, 3)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2 + 0.1), Vector3(0, 0.07, 0.2)))
		J.turned(t, Vector3.ZERO, [Vector2(0.046, 0), Vector2(0.045, 0.03), Vector2(0.026, 0.055), Vector2(0.021, 0.07), Vector2(0.025, 0.076), Vector2(0.015, 0.19), Vector2(0.018, 0.2), Vector2(0.01, 0.2)], 14, "copper")
		t.pop())
	tm.pop()


static func coal_pile(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, r := 0.35) -> void:
	J.sheet(tm, 18, 4, "coal", Vector3.UP, Vector2(1, 0.4), func(u: float, v: float) -> Vector3:
		var a := -u * TAU
		var w := r * lerpf(0.92, 0.0, v) * (1.0 + 0.1 * sin(a * 3.0) + 0.07 * sin(a * 7.0))
		return p + Vector3(cos(a) * w, r * 0.4 * smoothstep(0.0, 1.0, v), sin(a) * w))
	for k in 34:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * 1.06
		var h := r * 0.4 * smoothstep(0.0, 1.0, 1.0 - d)
		_lump(tm, p + Vector3(cos(a) * d * r, h + 0.012, sin(a) * d * r), r * rng.randf_range(0.09, 0.2), rng.randf() * TAU, rng.randi())


# ---------------------------------------------------------------- bows and arrows

## A bow hanging or lying: grip at p, limbs along local Y, string toward -X. Belly
## flat, back round; horn nocks, a bound grip, whipping on the limbs.
static func bow(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 1.4, recurve := false, mat := "wood") -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "bow/%s/%s" % [recurve, mat], Transform3D(Basis.from_scale(Vector3(length / 1.4, length / 1.4, 1)), Vector3.ZERO), J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		var curve := func(v: float) -> Vector3:      # -1..1
			var x := (1.0 - pow(absf(v), 1.8)) * 0.17 - 0.03 * exp(-pow(v / 0.13, 2.0))
			if recurve:
				x -= 0.17 * smoothstep(0.62, 1.0, absf(v)) - 0.17 * 1.45 * smoothstep(0.74, 1.05, absf(v))
			return Vector3(x, v * 0.7, 0)
		var pts := PackedVector3Array()
		for k in 29:
			pts.append(curve.call(k / 14.0 - 1.0))
		var rs := []
		for k in 29:
			var v := absf(k / 14.0 - 1.0)
			rs.append(lerpf(0.0175, 0.0075, pow(v, 0.8)))
		t.tube(Array(pts), rs, mat, 8)
		J.turned(t, Vector3(0.14, -0.075, 0), [Vector2(0.017, 0), Vector2(0.0225, 0.006), Vector2(0.0245, 0.05), Vector2(0.021, 0.1), Vector2(0.0225, 0.144), Vector2(0.017, 0.15)], 12, "leather")
		for y: float in [-0.08, 0.062]:
			_bound(t, Vector3(0.143, y, 0), 0.0195, 3, "rope", 0.0036)
		for sy: float in [-1.0, 1.0]:
			for q: float in [0.36, 0.41, 0.72]:
				var c: Vector3 = curve.call(sy * q)
				var d: Vector3 = (curve.call(sy * q + 0.01) - curve.call(sy * q - 0.01) as Vector3).normalized()
				t.push(_along(c, d))
				J.turned(t, Vector3(0, -0.012, 0), [Vector2(0.0125, 0), Vector2(0.0165, 0.003), Vector2(0.0165, 0.021), Vector2(0.0125, 0.024)], 10, "feather_red")
				t.pop()
			var tip: Vector3 = curve.call(sy)
			var out: Vector3 = (tip - (curve.call(sy * 0.94) as Vector3)).normalized()
			t.tube([tip - out * 0.015, tip + out * 0.012, tip + out * 0.03 + Vector3(0.012, 0, 0)], [0.0095, 0.008, 0.002], "bone", 7)
		var a: Vector3 = curve.call(-0.985)
		var b: Vector3 = curve.call(0.985)
		if recurve:
			a.x -= 0.004
			b.x -= 0.004
		t.tube([a, a.lerp(b, 0.5), b], [0.0019, 0.0019, 0.0019], "bone", 4)
		t.tube([a.lerp(b, 0.46), a.lerp(b, 0.54)], [0.0032, 0.0032], "feather_red", 5))
	tm.pop()


## One arrow: shaft, a bodkin or a broad head, three curved vanes, thread where
## they are tied down, a painted band.
static func arrow(tm: TownMesh, nock: Vector3, dir: Vector3, length := 0.75, fletch := "feather") -> void:
	J.stamp(tm, "arrow/" + fletch, _along(nock, dir.normalized()) * Transform3D(Basis.from_scale(Vector3(1, length / 0.75, 1)), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, 0, 0), Vector3(0, 0.36, 0.001), Vector3(0, 0.72, 0)], [0.0052, 0.0056, 0.005], "wood", 5)
		t.tube([Vector3(0, -0.004, 0), Vector3(0, 0.016, 0)], [0.0068, 0.0055], "bone", 5)
		t.tube([Vector3(0, 0.155, 0), Vector3(0, 0.185, 0)], [0.0062, 0.0062], {"feather": "paint_red", "feather_red": "paint_cream", "feather_dark": "paint_ochre"}.get(fletch, "paint_red"), 5)
		for y: float in [0.022, 0.144]:
			t.tube([Vector3(0, y, 0), Vector3(0, y + 0.01, 0)], [0.0068, 0.0068], "rope", 5)
		for k in 3:
			var a := TAU * k / 3.0
			var o := Vector3(cos(a), 0, sin(a))
			var line := [[0.03, 0.006], [0.045, 0.024], [0.075, 0.023], [0.11, 0.016], [0.142, 0.006]]
			for i in 4:
				for turn in 2:
					var n := o.cross(Vector3.UP) * (1.0 if turn == 0 else -1.0)
					t.quad(Vector3(0, line[i][0], 0), Vector3(0, line[i + 1][0], 0), Vector3(0, line[i + 1][0], 0) + o * line[i + 1][1], Vector3(0, line[i][0], 0) + o * line[i][1], fletch if k else "feather", [Vector2(0, line[i][0]), Vector2(0, line[i + 1][0]), Vector2(line[i + 1][1], line[i + 1][0]), Vector2(line[i][1], line[i][0])], [n, n, n, n])
		t.push(Transform3D(Basis.from_scale(Vector3(1, 1, 0.34)), Vector3(0, 0.705, 0)))
		t.lathe(Vector3.ZERO, [Vector2(0.0065, 0), Vector2(0.007, 0.02), Vector2(0.0155, 0.032), Vector2(0.0, 0.078)], 4, "steel")
		t.pop())


static func arrow_sheaf(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 14, fletch := "feather") -> void:
	## A sheaf of arrows standing in a barrel or a tall basket, fletching up.
	for k in n:
		var a := k * 2.4 + rng.randf() * 0.5
		var r := sqrt((k + 0.5) / n) * 0.13
		var foot := p + Vector3(cos(a) * r * 0.7, rng.randf_range(-0.03, 0.02), sin(a) * r * 0.7)
		var up := Vector3(cos(a) * 1.3 * r + rng.randf_range(-0.03, 0.03), 1.0, sin(a) * 1.3 * r + rng.randf_range(-0.03, 0.03)).normalized()
		arrow(tm, foot + up * 0.75, -up, 0.75, [fletch, "feather_red", "feather_dark"][k % 3])


static func quiver(tm: TownMesh, hook: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Hanging from a wall hook by its strap, tipped a little; fur at the mouth.
	_at(tm, hook, yaw, Vector3(0, 0, 12))
	J.stamp(tm, "quiver", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, 0.0, -0.01), Vector3(0, 0.004, 0.05), Vector3(0, 0.03, 0.065)], [0.009, 0.008, 0.006], "iron", 6)
		J.turned(t, Vector3(0, -0.72, 0.085), [Vector2(0, 0), Vector2(0.044, 0.002), Vector2(0.054, 0.014), Vector2(0.056, 0.05), Vector2(0.062, 0.3), Vector2(0.071, 0.55), Vector2(0.075, 0.585), Vector2(0.066, 0.585), Vector2(0.06, 0.5), Vector2(0, 0.45)], 16, "leather")
		for q: Array in [[-0.7, 0.058, 0.05], [-0.46, 0.064, 0.022], [-0.2, 0.0735, 0.022]]:
			_hoop(t, Vector3(0, q[0], 0.085), q[1], q[2], "leather_dark", 16)
		for k in 13:      # the seam up its front
			var y := -0.63 + k * 0.032
			var r := lerpf(0.056, 0.069, k / 12.0)
			t.tube([Vector3(-0.007, y, 0.086 + r), Vector3(0.007, y + 0.012, 0.086 + r)], [0.0022, 0.0022], "rope", 4)
		for k in 12:
			var a := TAU * k / 12.0
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([Vector3(0, -0.13, 0.085) + d * 0.066, Vector3(0, -0.125, 0.085) + d * 0.082, Vector3(0, -0.17 - 0.012 * (k % 3), 0.085) + d * 0.087], [0.012, 0.017, 0.005], "fur_pale", 5)
		t.tube([Vector3(0.066, -0.2, 0.085), Vector3(0.05, -0.05, 0.075), Vector3(0, 0.024, 0.056), Vector3(-0.05, -0.1, 0.06), Vector3(-0.085, -0.4, 0.06), Vector3(-0.058, -0.64, 0.085)], [0.009, 0.008, 0.008, 0.008, 0.008, 0.009], "leather_dark", 5))
	arrow_sheaf(tm, Vector3(0, -0.62, 0.085), rng, 7)
	tm.pop()


static func target_butt(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Coiled straw rope sewn into a round, a painted cloth on it, on a lashed tripod.
	_at(tm, p, yaw)
	J.stamp(tm, "target_butt", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		var d := J.dice(6)
		for sx: float in [-1.0, 1.0]:
			_market().pole(t, Vector3(sx * 0.42, 0, 0.2), Vector3(sx * 0.05, 1.62, -0.14), 0.031, 0.022, d, "bark")
		_market().pole(t, Vector3(0, 0, -0.62), Vector3(0.02, 1.6, -0.12), 0.031, 0.022, d, "bark")
		_market().lash(t, Vector3(0, 1.5, -0.11), Vector3.UP, 0.055, d, 5, 0.009)
		_market().pole(t, Vector3(-0.45, 0.5, 0.12), Vector3(0.45, 0.52, 0.12), 0.024, 0.02, d, "bark")
		t.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(80)), Vector3(0, 0.95, 0.0)))
		var coil := []
		for k in 15 * 9 + 1:
			var a := k * TAU / 15.0
			var r := 0.03 + 0.0535 * a / TAU
			coil.append(Vector3(cos(a) * r, 0.0 + 0.008 * sin(k * 1.7), sin(a) * r))
		t.tube(coil, _radii(coil.size(), 0.036, 0.036), "straw", 6)
		J.turned(t, Vector3(0, -0.05, 0), [Vector2(0, 0), Vector2(0.44, 0.0)], 20, "straw")
		for k in 14:
			var a := TAU * k / 14.0
			t.tube([Vector3(cos(a) * 0.37, 0.036, sin(a) * 0.37), Vector3(cos(a) * 0.44, 0.04, sin(a) * 0.44), Vector3(cos(a) * 0.51, 0.0, sin(a) * 0.51)], [0.0045, 0.0045, 0.0045], "rope", 4)
		# painted rings that somebody drew round a string
		var ring := func(r: float, y: float, dye: String) -> void:
			J.cloth(t, 30, 2, dye, 0, Vector2(2.0, 0.3), func(u: float, v: float) -> Vector3:
				var a := -u * TAU
				var w := r * (1.0 - v) * (1.0 + 0.012 * sin(a * 3.0 + r * 40.0) + 0.008 * sin(a * 8.0))
				return Vector3(cos(a) * w, y + 0.004 * sin(a * 5.0 + r * 9.0), sin(a) * w), "")
		ring.call(0.345, 0.046, "cloth_cream")
		ring.call(0.265, 0.049, "cloth_blue")
		ring.call(0.185, 0.052, "cloth_red")
		ring.call(0.085, 0.055, "cloth_gold")
		t.pop())
	for k in 4:
		var q := Vector3(rng.randf_range(-0.17, 0.17), 0.95 + rng.randf_range(-0.17, 0.17), 0.05)
		var into := Vector3(rng.randf_range(-0.12, 0.12), -0.08, -1).normalized()
		arrow(tm, q - into * 0.6, into, 0.68, ["feather", "feather_red", "feather_dark"][k % 3])
	tm.pop()


static func fletching_bench(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Work on a table top at p: a cradle of shafts, half-made arrows, feathers,
	## a glue pot, thread on its bobbin, a knife and its shavings.
	_at(tm, p, yaw)
	for sx: float in [-0.24, 0.2]:
		J.plank(tm, Vector3(sx, 0.018, -0.1), Vector3(0.028, 0.036, 0.26), "wood_dark", 5 + int(sx * 10.0))
	for k in 8:
		var z := -0.2 + k * 0.028
		tm.tube([Vector3(-0.38 + rng.randf_range(-0.03, 0.03), 0.042, z + rng.randf_range(-0.006, 0.006)), Vector3(0.34 + rng.randf_range(-0.03, 0.03), 0.042, z)], [0.0055, 0.0052], "wood", 5)
	for k in 2:
		arrow(tm, Vector3(-0.34, 0.012, 0.09 + k * 0.045), Vector3(1, 0, 0.06 * k), 0.72, ["feather_red", "feather_dark"][k])
	for k in 9:
		var a := rng.randf() * 360.0
		tm.push_at(Vector3(0.42 + rng.randf_range(-0.07, 0.07), 0.004 + k * 0.0035, 0.0 + rng.randf_range(-0.09, 0.05)), a, Vector3(-86, 0, 0))
		feather(tm, Vector3(0, -0.08, 0), rng.randf_range(0.15, 0.2), ["feather", "feather_red", "feather_dark"][k % 3])
		tm.pop()
	J.turned(tm, Vector3(-0.5, 0, 0.08), [Vector2(0, 0), Vector2(0.036, 0), Vector2(0.05, 0.02), Vector2(0.054, 0.05), Vector2(0.045, 0.074), Vector2(0.05, 0.082), Vector2(0.041, 0.082), Vector2(0.04, 0.066), Vector2(0, 0.064)], 16, "clay")
	tm.tube([Vector3(-0.51, 0.055, 0.08), Vector3(-0.47, 0.13, 0.1), Vector3(-0.455, 0.165, 0.108)], [0.008, 0.005, 0.0045], "wood", 6)
	spools(tm, Vector3(0.46, 0, 0.2), rng, 1)
	J.stamp(tm, "work_knife", Transform3D(Basis(Vector3.UP, 0.12), Vector3(0.0, 0.009, 0.24)), 0, func(t: TownMesh) -> void:
		t.tube([Vector3(-0.11, 0, 0), Vector3(-0.06, 0.002, 0.002), Vector3(0, 0, 0)], [0.010, 0.0115, 0.0085], "bone", 7)
		t.tube([Vector3(-0.002, 0, 0), Vector3(0.006, 0, 0)], [0.0105, 0.0105], "brass", 7)
		J.sheet(t, 6, 2, "steel", Vector3.UP, Vector2(0.12, 0.02), func(u: float, v: float) -> Vector3:
			return Vector3(0.006 + u * 0.12, 0.0015, (v - 0.35) * 0.02 * (1.0 - pow(u, 4.0)) - 0.004 * u * u), true))
	for k in 8:      # curled shavings
		var c := Vector3(0.05 + rng.randf_range(-0.12, 0.14), 0.008, 0.2 + rng.randf_range(-0.05, 0.07))
		var a := rng.randf() * TAU
		tm.tube(_arc(Vector3.ZERO, 0.009, a, a + 4.6, 6).map(func(v: Vector3) -> Vector3: return c + Vector3(v.x, v.y, v.x * 0.4 * sin(a))), [0.0035, 0.004, 0.004, 0.004, 0.0035, 0.003, 0.001], "wood", 3)
	tm.pop()


static func crossbow(tm: TownMesh, p: Vector3, yaw: float) -> void:
	## Lying on a surface, pointing local +Z: a carved stock with bone let in, a
	## steel prod lashed on, a turning nut, trigger bar, stirrup, a bolt in place.
	_at(tm, p, yaw)
	J.stamp(tm, "crossbow", Transform3D.IDENTITY, _which(tm, Vector3.ZERO, 31), func(t: TownMesh) -> void:
		J.sweep(t, PackedVector3Array([Vector3(0, 0.026, -0.5), Vector3(0, 0.03, -0.4), Vector3(0, 0.042, -0.24), Vector3(0, 0.05, -0.05), Vector3(0, 0.05, 0.16), Vector3(0, 0.048, 0.34)]), 0.044, 0.052, "wood_dark", 4, {"taper": 0.8, "arris": 0.010})
		J.sweep(t, PackedVector3Array([Vector3(0, 0.022, -0.5), Vector3(0, 0.02, -0.4), Vector3(0, 0.03, -0.3)]), 0.05, 0.034, "wood_dark", 6, {"arris": 0.01})
		t.box(Vector3(0, 0.0725, 0.14), Vector3(0.012, 0.004, 0.36), "bone", Vector3(-0.8, 0, 0), false)
		for sx: float in [-1.0, 1.0]:
			t.push(Transform3D(Basis(Vector3.BACK, PI / 2 * -sx), Vector3(sx * 0.021, 0.045, -0.04)))
			J.turned(t, Vector3.ZERO, [Vector2(0.018, 0), Vector2(0.018, 0.002), Vector2(0.011, 0.0035), Vector2(0, 0.003)], 12, "bone")
			t.pop()
		var limb := []
		var r := []
		for i in 15:
			var v := i / 7.0 - 1.0
			limb.append(Vector3(v * 0.33, 0.052, 0.32 - pow(absf(v), 2.2) * 0.13))
			r.append(lerpf(0.0155, 0.0075, absf(v)))
		t.tube(limb, r, "steel", 7)
		for k in 5:      # the lashing
			var x := (k - 2) * 0.011
			t.tube([Vector3(x, 0.08, 0.3), Vector3(x * 1.4, 0.07, 0.338), Vector3(x, 0.034, 0.342), Vector3(-x, 0.022, 0.3), Vector3(-x * 1.2, 0.05, 0.268), Vector3(x, 0.08, 0.3)], _radii(6, 0.0048, 0.0048), "rope", 5)
		t.tube([limb[0], Vector3(-0.012, 0.074, -0.02), Vector3(0.012, 0.074, -0.02), limb[14]], [0.0024, 0.0032, 0.0032, 0.0024], "bone", 5)
		t.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0.012, 0.07, -0.032)))
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.015, 0), Vector2(0.0165, 0.004), Vector2(0.0165, 0.02), Vector2(0.015, 0.024), Vector2(0, 0.024)], 12, "bone")
		t.pop()
		t.tube([Vector3(0, 0.03, -0.06), Vector3(0, 0.0, -0.1), Vector3(0, -0.004, -0.2), Vector3(0, 0.004, -0.27)], [0.006, 0.006, 0.0055, 0.004], "iron", 6)
		t.tube([Vector3(-0.022, 0.05, 0.35), Vector3(-0.045, 0.05, 0.385), Vector3(-0.032, 0.05, 0.43), Vector3(0.032, 0.05, 0.43), Vector3(0.045, 0.05, 0.385), Vector3(0.022, 0.05, 0.35)], _radii(6, 0.0065, 0.0065), "iron", 6)
		t.tube([Vector3(0, 0.079, -0.01), Vector3(0, 0.081, 0.27)], [0.0058, 0.0058], "wood", 6)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.081, 0.26)))
		t.lathe(Vector3.ZERO, [Vector2(0.0065, 0), Vector2(0.01, 0.014), Vector2(0, 0.055)], 4, "steel")
		t.pop()
		for sx: float in [-1.0, 1.0]:
			t.tri(Vector3(0, 0.082, 0.0), Vector3(sx * 0.022, 0.084, 0.006), Vector3(0, 0.082, 0.07), "feather_red", [], [Vector3.UP, Vector3.UP, Vector3.UP]))
	tm.pop()


# ---------------------------------------------------------------- money, gems, relics

static func coins(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, stacks := 3, mat := "gold") -> void:
	for k in stacks:
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a) * 0.055 * k, 0, sin(a) * 0.045 * k)
		var n := rng.randi_range(2, 8)
		var lean := Vector3(rng.randfn(0, 0.0014), 0, rng.randfn(0, 0.0014))
		for i in n:
			_coin(tm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), q + lean * i * i * 0.4 + Vector3(rng.randfn(0, 0.0012), i * 0.0058, rng.randfn(0, 0.0012))), mat)
		if k == 0:
			var side := Basis(Vector3.UP, rng.randf() * TAU)
			_coin(tm, Transform3D(side * Basis(Vector3.RIGHT, 0.95), q + side * Vector3(0, 0.0175, 0.036)), mat)
	for k in 2:
		_coin(tm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(rng.randf_range(-0.11, 0.11), 0.0002 * k, rng.randf_range(-0.09, 0.09))), mat)


## A slope of coins, every one of them lying its own way, a few run off the foot.
static func coin_heap(tm: TownMesh, p: Vector3, r: float, rng: RandomNumberGenerator, mat := "gold") -> void:
	var high := func(d: float) -> float: return r * 0.36 * (1.0 - smoothstep(0.0, 1.0, d))
	J.turned(tm, p, [Vector2(0, 0), Vector2(r * 0.9, 0), Vector2(r * 0.7, float(high.call(0.7)) * 0.9), Vector2(r * 0.4, float(high.call(0.4)) * 0.93), Vector2(r * 0.15, float(high.call(0.15)) * 0.95), Vector2(0, r * 0.34)], 14, "brass")
	var n := clampi(int(r * r * 1500.0), 26, 90)
	for k in n:
		var d := sqrt((k + 0.5) / n) * 1.06
		var a := k * 2.39996 + rng.randf() * 0.4
		var slope := atan(0.36 * 6.0 * d * maxf(1.0 - d, 0.0))
		var b := Basis(Vector3(-sin(a), 0, cos(a)), -slope + rng.randfn(0, 0.22)) * Basis(Vector3.UP, rng.randf() * TAU)
		if d > 0.97:
			b = Basis(Vector3.UP, rng.randf() * TAU)
		var big := clampf(r * 4.0, 1.0, 1.9)
		_coin(tm, Transform3D(b.scaled(Vector3.ONE * big), p + Vector3(cos(a) * d * r, float(high.call(d)) + 0.002, sin(a) * d * r)), mat)


## A drawstring bag, full and leaning, the neck gathered in folds.
static func coin_pouch(tm: TownMesh, p: Vector3, mat := "leather") -> void:
	var turn := J.seed_at(tm, p) % 628 / 100.0
	J.stamp(tm, "pouch/" + mat, Transform3D(Basis(Vector3.UP, turn), p), 0, func(t: TownMesh) -> void:
		var rows := [Vector2(0.0, 0.0), Vector2(0.055, 0.002), Vector2(0.078, 0.02), Vector2(0.084, 0.05), Vector2(0.07, 0.085), Vector2(0.044, 0.114), Vector2(0.027, 0.13), Vector2(0.026, 0.139), Vector2(0.038, 0.155), Vector2(0.052, 0.176), Vector2(0.047, 0.18), Vector2(0.022, 0.15), Vector2(0.0, 0.14)]
		J.sheet(t, 20, 12, mat, Vector3.UP, Vector2(0.45, 0.3), func(u: float, v: float) -> Vector3:
			var q: Vector2 = rows[roundi(v * 12.0)]
			var a := -u * TAU
			var pleat := sin(a * 9.0) * 0.12 * smoothstep(0.3, 0.6, v) + 0.05 * sin(a * 2.0 + 1.0) * (1.0 - v)
			var r := q.x * (1.0 + pleat)
			return Vector3(cos(a) * r + 0.012 * v, q.y + (0.006 * sin(a * 9.0 + 1.0) if v > 0.7 else 0.0), sin(a) * r))
		_bound(t, Vector3(0.008, 0.128, 0), 0.027, 2, "rope", 0.0035)
		t.blob(Vector3(0.02, 0.09, 0.034), Vector3(0.005, 0.007, 0.005), "wood_dark", 6, 4))


## One cut stone, table up: 0 brilliant, 1 step cut, 2 drop.
static func _cut_stone(tm: TownMesh, at: Transform3D, r: float, mat: String, cut: int) -> void:
	J.stamp(tm, "cut/%s/%d" % [mat, cut], at * Transform3D(Basis.from_scale(Vector3.ONE * r), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		var long := [1.0, 1.35, 1.0][cut] as float
		var sides := [8, 8, 10][cut] as int
		var ring := func(k: float, rr: float, y: float) -> Vector3:
			var a := TAU * k / sides
			var c := Vector2(cos(a), sin(a))
			if cut == 1:       # an oblong with its corners taken off
				c = Vector2(signf(roundf(c.x * 100.0)) * minf(absf(c.x) * 1.15, 0.9), signf(roundf(c.y * 100.0)) * minf(absf(c.y) * 1.15, 0.9))
			var tail := 1.0 + (0.75 * pow(maxf(c.y, 0.0), 3.0) if cut == 2 else 0.0)
			return Vector3(c.x * rr, y, c.y * rr * long * tail)
		for k in sides:
			t.tri(Vector3(0, 0.0, 0), ring.call(k, 1.0, 0.62), ring.call(k + 1, 1.0, 0.62), mat)
			t.quad(ring.call(k, 1.0, 0.62), ring.call(k, 1.0, 0.70), ring.call(k + 1, 1.0, 0.70), ring.call(k + 1, 1.0, 0.62), mat)
			t.tri(ring.call(k, 1.0, 0.70), ring.call(k + 0.5, 0.78, 0.92), ring.call(k + 1, 1.0, 0.70), mat)
			t.tri(ring.call(k + 0.5, 0.78, 0.92), ring.call(k + 1, 0.58, 1.05), ring.call(k + 1, 1.0, 0.70), mat)
			t.tri(ring.call(k + 1, 1.0, 0.70), ring.call(k + 1, 0.58, 1.05), ring.call(k + 1.5, 0.78, 0.92), mat)
			t.tri(ring.call(k, 0.58, 1.05), ring.call(k + 1, 0.58, 1.05), ring.call(k + 0.5, 0.78, 0.92), mat)
			t.tri(Vector3(0, 1.05, 0), ring.call(k + 1, 0.58, 1.05), ring.call(k, 0.58, 1.05), mat))


## Cut stones on a square of velvet, no two the same cut and size.
static func gems(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 6) -> void:
	var turn := rng.randf_range(-0.3, 0.3)
	var dye: String = ["cloth_purple", "cloth_crimson", "cloth_blue"][rng.randi() % 3]
	J.stamp(tm, "velvet/" + dye, Transform3D(Basis(Vector3.UP, turn), p), 0, func(t: TownMesh) -> void:
		J.cloth(t, 12, 9, dye, 0, Vector2(0.34, 0.26), func(u: float, v: float) -> Vector3:
			var q := Vector2(u - 0.5, v - 0.5)
			return Vector3(q.x * 0.34, 0.004 + 0.012 * pow(absf(sin(q.x * 11.0 + q.y * 7.0)), 3.0) * smoothstep(0.1, 0.5, q.length()), q.y * 0.26), "lrtb"))
	for k in n:
		var a := k * 2.4 + rng.randf() * 0.5
		var d := 0.030 + 0.026 * sqrt(k) + rng.randf() * 0.012
		var r := rng.randf_range(0.011, 0.021)
		var m: String = ["gem_red", "gem_green", "gem_blue", "gem_violet", "gem_clear", "gem_red"][(k + rng.randi() % 2) % 6]
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(22, 40)) if k % 3 else PI)
		_cut_stone(tm, Transform3D(b, p + Vector3(cos(a) * d, 0.008 + (r if k % 3 == 0 else 0.0), sin(a) * d * 0.8)), r, m, k % 3)


## Crystals grown out of a crust of rock: six-sided, faces of uneven width, the
## points cut off slantwise, small ones crowding the foot.
static func crystal_cluster(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, s := 1.0, mat := "crystal") -> void:
	var stone: String = {"crystal": "gem_clear", "crystal_violet": "gem_violet", "relic": "gem_violet", "rune": "gem_blue"}.get(mat, mat)
	_lump(tm, p + Vector3(0, 0.01 * s, 0), 0.075 * s, rng.randf() * TAU, 1, "slab_stone")
	for k in 9:
		var a := k * 2.4 + rng.randf() * 0.7
		var out := 0.0 if k == 0 else rng.randf_range(0.25, 0.62)
		var h: float = (0.33 if k == 0 else rng.randf_range(0.13, 0.25) if k < 5 else rng.randf_range(0.05, 0.10)) * s
		var foot := Vector3(cos(a), 0, sin(a)) * (0.012 + 0.05 * out + (0.03 if k > 4 else 0.0)) * s
		var b := Basis(Vector3(sin(a), 0, -cos(a)).normalized(), out) * Basis(Vector3.UP, rng.randf() * TAU)
		J.stamp(tm, "prism/%s/%d" % [stone, k % 3], Transform3D(b.scaled_local(Vector3(h * 0.62, h, h * 0.62)), p + foot), 0, func(t: TownMesh) -> void:
			var ang := [[0.0, 0.8, 2.1, 3.0, 4.3, 5.2], [0.2, 1.4, 2.2, 3.5, 4.1, 5.5], [0.0, 1.1, 1.9, 3.3, 4.4, 5.0]][k % 3] as Array
			var tip := Vector3([0.06, -0.08, 0.02][k % 3], 1.0, [0.05, 0.03, -0.09][k % 3])
			for i in 6:
				var c0 := Vector3(cos(ang[i]), 0, sin(ang[i]))
				var c1 := Vector3(cos(ang[(i + 1) % 6]), 0, sin(ang[(i + 1) % 6]))
				var y0 := 0.72 + 0.10 * sin(float(ang[i]) * 2.0 + k)
				var y1 := 0.72 + 0.10 * sin(float(ang[(i + 1) % 6]) * 2.0 + k)
				t.quad(c0 * 0.15 + Vector3(0, -0.1, 0), c0 * 0.18 + Vector3(0, y0, 0), c1 * 0.18 + Vector3(0, y1, 0), c1 * 0.15 + Vector3(0, -0.1, 0), stone)
				t.tri(c0 * 0.18 + Vector3(0, y0, 0), tip, c1 * 0.18 + Vector3(0, y1, 0), stone))


## A cracked nodule, lying open: rough rind, a pale band, a floor of points.
static func rough_ore(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, mat := "gem_violet") -> void:
	var stone: String = {"crystal": "gem_clear", "crystal_violet": "gem_violet"}.get(mat, mat)
	J.stamp(tm, "nodule/" + stone, Transform3D(Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, 0.55), p + Vector3(0, 0.026, 0)), 0, func(t: TownMesh) -> void:
		J.sheet(t, 24, 12, "slab_stone", Vector3.LEFT, Vector2(0.6, 0.25), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var e := lerpf(-PI * 0.5, 0.42, v)
			var lump := 1.0 + 0.07 * sin(a * 3.0 + 1.0) * cos(e) + 0.05 * sin(a * 5.0 + e * 4.0) * cos(e)
			return Vector3(cos(a) * cos(e) * 0.12 * lump, 0.075 + sin(e) * 0.075 * lump + 0.006 * sin(a * 7.0) * v, sin(a) * cos(e) * 0.1 * lump))
		J.sheet(t, 24, 4, "bone", Vector3.UP, Vector2(0.6, 0.1), func(u: float, v: float) -> Vector3:
			var a := -u * TAU
			var w := lerpf(0.93, 0.0, v)
			return Vector3(cos(a) * 0.12 * w, 0.104 - 0.045 * smoothstep(0.0, 0.7, v) + 0.006 * sin(a * 7.0) * (1.0 - v), sin(a) * 0.1 * w))
		for k in 26:
			var d := sqrt((k + 0.5) / 26.0) * 0.78
			var a := k * 2.39996
			var c := Vector3(cos(a) * 0.115 * d, 0.062 + 0.03 * d * d, sin(a) * 0.095 * d)
			var up := (Vector3(0, 1.0, 0) - Vector3(c.x, 0, c.z) * 7.0 + Vector3(sin(k * 1.7), 0, cos(k * 2.3)) * 0.25).normalized()
			var side := up.cross(Vector3(0.3, 0.1, 1.0)).normalized()
			var fore := up.cross(side)
			var r := 0.011 + 0.004 * sin(k * 3.1)
			var tip := c + up * (0.026 + 0.012 * sin(k * 5.3))
			for i in 5:
				var a0 := TAU * i / 5.0
				var a1 := TAU * (i + 1) / 5.0
				t.tri(c + (side * cos(a1) + fore * sin(a1)) * r, tip, c + (side * cos(a0) + fore * sin(a0)) * r, stone))


static func skull(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "skull", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		J.sheet(t, 24, 16, "bone", Vector3.BACK, Vector2(0.5, 0.4), func(u: float, v: float) -> Vector3:
			var a := (u * 2.0 - 1.0)
			a = PI * (0.6 * a + 0.4 * a * a * a)
			var e := lerpf(-PI * 0.5, PI * 0.5, v)
			var q := Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))
			var o := Vector3(q.x * 0.07, 0.093 + q.y * 0.062, q.z * 0.088 - 0.008)
			var front := maxf(q.z, 0.0)
			if q.y < -0.1:      # cheeks draw in to the teeth
				o.x *= 1.0 - 0.45 * smoothstep(-0.1, -0.75, q.y) * front
				o.y -= 0.034 * smoothstep(-0.2, -0.8, q.y) * front
				o.z += 0.012 * smoothstep(-0.2, -0.8, q.y) * front
			for sx: float in [-1.0, 1.0]:      # orbits, brow above and cheekbone beneath
				var d := Vector2((q.x - sx * 0.4) / 0.27, (q.y + 0.1) / 0.27).length()
				o.z -= 0.034 * front * exp(-pow(d, 4.0))
				o.z += 0.007 * front * exp(-pow((d - 1.35) / 0.25, 2.0))
			o.z -= 0.022 * front * exp(-pow(q.x / 0.1, 2.0) - pow((q.y + 0.48) / 0.14, 2.0))
			return o)
		for sx: float in [-1.0, 1.0]:
			t.blob(Vector3(sx * 0.0275, 0.086, 0.052), Vector3(0.0165, 0.0155, 0.007), "void", 10, 5)
		t.blob(Vector3(0, 0.063, 0.067), Vector3(0.0065, 0.009, 0.006), "void", 7, 4)
		for k in 7:
			var x := (k - 3) * 0.0095
			t.blob(Vector3(x, 0.031, 0.056 - x * x * 14.0), Vector3(0.0045, 0.0085, 0.004), "bone", 5, 3))
	tm.pop()


## A branch in a block of wood with charms hung on its twigs: a set stone, a coin
## with a hole, a feather, a carved tooth.
static func amulet_stand(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	J.stamp(tm, "amulet_tree", Transform3D(Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)), p), J.seed_at(tm, p), func(t: TownMesh) -> void:
		J.slab(t, J.disc(0.078, 14, 0.008, 4), 0.0, 0.03, "wood_dark", 3, 0.008)
		t.tube([Vector3(0, 0.02, 0), Vector3(0.008, 0.12, 0.004), Vector3(-0.006, 0.24, 0), Vector3(0.006, 0.34, -0.004), Vector3(0.022, 0.43, 0)], [0.015, 0.011, 0.0095, 0.007, 0.004], "bark", 7)
		var hooks := [[Vector3(0.002, 0.21, 0), Vector3(0.075, 0.27, 0.012), Vector3(0.125, 0.3, 0.018)], [Vector3(-0.004, 0.25, 0), Vector3(-0.07, 0.32, 0.01), Vector3(-0.135, 0.33, 0.02)], [Vector3(0.006, 0.34, 0), Vector3(0.05, 0.385, -0.01), Vector3(0.082, 0.42, 0.012)], [Vector3(0.004, 0.33, 0), Vector3(-0.03, 0.39, 0.014), Vector3(-0.062, 0.43, 0.02)]]
		for k in 4:
			var h: Array = hooks[k]
			t.tube(h, [0.0075, 0.0055, 0.0035], "bark", 6)
			var top: Vector3 = (h[1] as Vector3).lerp(h[2], 0.55)
			var drop := [0.13, 0.17, 0.2, 0.12][k] as float
			var at := top + Vector3(0, -drop, 0.004)
			for sx: float in [-1.0, 1.0]:
				t.tube([top + Vector3(0, 0.004, 0), top + Vector3(sx * 0.009, -drop * 0.4, 0.004), at], [0.0016, 0.0016, 0.0016], "leather_dark", 4)
			if k == 0:
				t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(0, -0.026, -0.004)))
				J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.024, 0), Vector2(0.027, 0.003), Vector2(0.024, 0.008), Vector2(0.018, 0.006), Vector2(0.0165, 0.009), Vector2(0, 0.007)], 16, "gold")
				t.pop()
				_cut_stone(t, Transform3D(Basis(Vector3.RIGHT, PI / 2), at + Vector3(0, -0.026, -0.005)), 0.0145, "gem_red", 0)
			elif k == 1:
				t.tube(_arc_v(at + Vector3(0, -0.024, 0), 0.02, 18), _radii(19, 0.0045, 0.0045), "gem_green", 6)
			elif k == 2:
				feather(t, at + Vector3(0, -0.10, 0), 0.10)
				t.blob(at + Vector3(0, -0.004, 0), Vector3(0.006, 0.007, 0.006), "gem_blue", 7, 4)
			else:
				t.tube([at, at + Vector3(0.002, -0.022, 0.002), at + Vector3(0.012, -0.046, 0.004), at + Vector3(0.026, -0.058, 0.004)], [0.007, 0.0085, 0.0055, 0.0008], "bone", 7)
				_bound(t, at + Vector3(0, -0.008, 0), 0.007, 2, "brass", 0.002))


## Points of an upright ring.
static func _arc_v(c: Vector3, r: float, n: int) -> Array:
	var out := []
	for i in n + 1:
		out.append(c + Vector3(cos(TAU * i / n), sin(TAU * i / n), 0) * r)
	return out


# ---------------------------------------------------------------- tools and trades

## Rope flaked down in rounds that lie into each other, the end whipped with
## twine and trailing.
static func rope_coil(tm: TownMesh, p: Vector3, r := 0.2, turns := 4) -> void:
	J.stamp(tm, "coil/%d" % turns, Transform3D(Basis(Vector3.UP, J.seed_at(tm, p) % 628 / 100.0).scaled(Vector3.ONE * r / 0.2), p), 0, func(t: TownMesh) -> void:
		var pts := []
		var n := turns * 20
		for i in n + 1:
			var a := TAU * float(i) / 20.0
			var turn := float(i) / 20.0
			var rr := 0.2 * (0.90 + 0.10 * absf(fposmod(turn, 2.0) - 1.0) + 0.02 * sin(a * 3.0 + turn))
			pts.append(Vector3(cos(a) * rr, 0.019 + turn * 0.0235 + 0.003 * sin(a * 2.0 + turn * 2.0), sin(a) * rr))
		var y: float = pts[-1].y
		pts.append_array([Vector3(0.2, y + 0.004, 0.09), Vector3(0.235, y * 0.55, 0.17), Vector3(0.24, 0.024, 0.225), Vector3(0.2, 0.019, 0.29), Vector3(0.13, 0.019, 0.31)])
		t.tube(pts, _radii(pts.size(), 0.019, 0.019), "rope", 7)
		t.tube([Vector3(0.155, 0.019, 0.306), Vector3(0.128, 0.019, 0.3105)], [0.0215, 0.0215], "leather_dark", 8))


static func hanging_coil(tm: TownMesh, hook: Vector3, r := 0.2) -> void:
	J.stamp(tm, "hung_coil", Transform3D(Basis.from_scale(Vector3.ONE * r / 0.2), hook), 0, func(t: TownMesh) -> void:
		var pts := []
		for i in 101:
			var turn := i / 20.0
			var a := PI * 0.5 + TAU * turn
			var k := absf(fposmod(turn * 1.3, 2.0) - 1.0)
			pts.append(Vector3(cos(a) * 0.2 * (0.72 + 0.16 * k), -0.255 + sin(a) * (0.235 + 0.02 * k) - 0.012 * turn * (1.0 - sin(a)) * 0.5, 0.03 + 0.016 * turn * 0.7 + 0.008 * sin(turn * 7.0)))
		t.tube(pts, _radii(101, 0.0165, 0.0165), "rope", 6)
		# the last of it wound round the waist and tucked through
		var wrap := []
		for i in 41:
			var a := TAU * i / 10.0
			wrap.append(Vector3(cos(a) * 0.19, -0.12 - i * 0.0014 + 0.006 * sin(a), 0.055 + sin(a) * 0.055))
		wrap.append_array([Vector3(0.1, -0.2, 0.115), Vector3(0.075, -0.33, 0.105), Vector3(0.085, -0.46, 0.09)])
		t.tube(wrap, _radii(wrap.size(), 0.0155, 0.0155), "rope", 6))


static func pickaxe(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO) -> void:
	_at(tm, p, yaw, rot)
	J.stamp(tm, "pickaxe", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		t.push(Transform3D(Basis.from_scale(Vector3(1.2, 1, 0.85)), Vector3.ZERO))
		t.tube([Vector3(0, 0, 0), Vector3(0, 0.02, 0), Vector3(0.002, 0.3, 0), Vector3(0, 0.6, 0), Vector3(0, 0.8, 0), Vector3(0, 0.93, 0)], [0.019, 0.022, 0.0175, 0.0185, 0.023, 0.027], "wood", 9)
		t.pop()
		# forged in one curve: square at the eye, a point one end, a chisel the other
		J.sheet(t, 12, 24, "iron", Vector3.UP, Vector2(0.18, 0.7), func(u: float, v: float) -> Vector3:
			var x := v * 2.0 - 1.0
			var a := u * TAU
			var body := 1.0 - smoothstep(0.1, 1.0, absf(x))
			var h := lerpf(0.004 if x < 0.0 else 0.005, 0.032, body) + 0.006 * smoothstep(0.25, 0.0, absf(x))
			var w := lerpf(0.004 if x < 0.0 else 0.026, 0.028, body) + 0.01 * smoothstep(0.2, 0.0, absf(x))
			var sq := func(q: float) -> float: return signf(q) * pow(absf(q), 0.5)
			if v < 0.001 or v > 0.999:
				h = 0.0
				w = 0.0
			return Vector3(x * 0.34, 0.86 - 0.13 * x * x + float(sq.call(sin(a))) * h, -float(sq.call(cos(a))) * w))
		t.box(Vector3(0, 0.932, 0), Vector3(0.03, 0.008, 0.007), "iron", Vector3(0, 12, 0), false))
	tm.pop()


## Four forged tines sprung from a socket, one a little bent, the ash handle worn
## to a waist.
static func pitchfork(tm: TownMesh, p: Vector3, yaw: float, lean := 12.0) -> void:
	_at(tm, p, yaw, Vector3(-lean, 0, 0))
	J.stamp(tm, "pitchfork", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		t.tube([Vector3(0, 0, 0), Vector3(0, 0.015, 0), Vector3(0.004, 0.4, 0), Vector3(-0.004, 0.8, 0.004), Vector3(0, 1.32, 0)], [0.015, 0.0195, 0.016, 0.0165, 0.018], "wood", 8)
		J.turned(t, Vector3(0, 1.2, 0), [Vector2(0.0185, 0), Vector2(0.0225, 0.004), Vector2(0.021, 0.1), Vector2(0.013, 0.15), Vector2(0.01, 0.17)], 10, "iron")
		for k in 4:
			var x := (k - 1.5) / 1.5
			var bend := 0.016 if k == 2 else 0.0
			t.tube([Vector3(0, 1.36, 0), Vector3(x * 0.045, 1.375, 0.004), Vector3(x * 0.088, 1.41, 0.012), Vector3(x * 0.1, 1.5, 0.03), Vector3(x * 0.104 + bend, 1.62, 0.03), Vector3(x * 0.105 + bend * 1.5, 1.72, 0.006)], [0.009, 0.0085, 0.008, 0.007, 0.0055, 0.0015], "iron", 6))
	tm.pop()


## A stock saddle on its trestle: seat dished between pommel and cantle, skirts
## with a stitched edge, a rolled blanket behind, stirrups on their straps.
static func saddle(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "saddle", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		for sx: float in [-0.36, 0.36]:
			for sz: float in [-1.0, 1.0]:
				J.beam(t, Vector3(sx * 1.08, 0, sz * 0.27), Vector3(sx, 0.74, sz * 0.02), 0.05, 0.05, "wood_dark", int(sx * 10 + sz * 3) + 20, {"arris": 0.01, "taper": 0.8})
			J.beam(t, Vector3(sx * 1.04, 0.3, -0.18), Vector3(sx * 1.04, 0.3, 0.18), 0.04, 0.022, "wood", 31 + int(sx * 10), {"arris": 0.006})
		t.tube([Vector3(-0.47, 0.75, 0), Vector3(0, 0.757, 0), Vector3(0.47, 0.75, 0)], [0.043, 0.046, 0.042], "bark", 9)
		# the blanket under it, folded over the rail
		J.cloth(t, 16, 18, "cloth_red", 5, Vector2(0.62, 0.86), func(u: float, v: float) -> Vector3:
			var x := (u - 0.5) * 0.62
			var s := (v - 0.5) * 2.0
			var a := clampf(s * 2.6, -1.0, 1.0) * PI * 0.40
			var fall := maxf(absf(s) - 0.385, 0.0) * 0.6
			return Vector3(x, 0.80 - (1.0 - cos(a)) * 0.12 - fall, sin(a) * 0.125 + signf(s) * fall * 0.22 + 0.008 * sin(x * 21.0) * absf(s)), "lrtb")
		# tree and seat in one skin
		J.sheet(t, 26, 18, "leather", Vector3.UP, Vector2(0.55, 0.42), func(u: float, v: float) -> Vector3:
			var x := lerpf(-0.27, 0.27, u)
			var s := v * 2.0 - 1.0
			var k := x / 0.27
			var ridge := 0.835 + 0.075 * pow(smoothstep(0.35, 1.0, -k), 1.6) + 0.085 * pow(smoothstep(0.45, 1.0, k), 1.4)
			var wide := lerpf(0.145, 0.105, smoothstep(0.1, 1.0, k)) * (1.0 - 0.2 * smoothstep(0.7, 1.0, -k))
			var a := s * 1.45
			return Vector3(x, ridge - (1.0 - cos(a)) * (ridge - 0.755), sin(a) * wide))
		t.tube([Vector3(-0.27, 0.80, -0.115), Vector3(-0.285, 0.885, -0.075), Vector3(-0.29, 0.914, 0), Vector3(-0.285, 0.885, 0.075), Vector3(-0.27, 0.80, 0.115)], [0.008, 0.014, 0.017, 0.014, 0.008], "leather_dark", 8)
		t.tube([Vector3(0.262, 0.80, -0.095), Vector3(0.275, 0.885, -0.055), Vector3(0.278, 0.922, 0), Vector3(0.275, 0.885, 0.055), Vector3(0.262, 0.80, 0.095)], [0.008, 0.015, 0.018, 0.015, 0.008], "leather_dark", 8)
		J.turned(t, Vector3(0.278, 0.925, 0), [Vector2(0.012, 0), Vector2(0.012, 0.03), Vector2(0.026, 0.042), Vector2(0.026, 0.05), Vector2(0, 0.056)], 12, "brass")
		for sz: float in [-1.0, 1.0]:
			t.push(Transform3D(Basis(Vector3.UP, 0.0 if sz > 0 else PI), Vector3.ZERO))
			J.sheet(t, 16, 12, "leather_dark", Vector3.BACK, Vector2(0.34, 0.45), func(u: float, v: float) -> Vector3:
				var x := u * 2.0 - 1.0
				var low := sqrt(maxf(1.0 - pow(absf(x), 3.0), 0.0))
				return Vector3(x * lerpf(0.17, 0.19, v), lerpf(0.815, 0.56 - 0.17 * low, v), lerpf(0.135, 0.235, sqrt(v)) + 0.012 * (1.0 - x * x)), true)
			for ring: float in [0.9, 0.82]:
				var seam := []
				for i in 15:
					var x := lerpf(-0.94, 0.94, i / 14.0)
					seam.append(Vector3(x * 0.188 * ring, 0.56 + (1.0 - ring) * 0.35 - 0.17 * sqrt(1.0 - pow(absf(x), 3.0)) * ring, 0.238 + 0.012 * (1.0 - x * x)))
				t.tube(seam, _radii(15, 0.0032, 0.0032), "rope", 4)
			# strap, buckle, stirrup
			J.sheet(t, 2, 6, "leather", Vector3.BACK, Vector2(0.04, 0.5), func(u: float, v: float) -> Vector3:
				return Vector3(0.03 + (u - 0.5) * 0.034, lerpf(0.76, 0.30, v), lerpf(0.185, 0.268, smoothstep(0.0, 0.5, v)) + 0.006), true)
			t.tube([Vector3(0.008, 0.6, 0.258), Vector3(0.052, 0.6, 0.258), Vector3(0.052, 0.565, 0.262), Vector3(0.008, 0.565, 0.262), Vector3(0.008, 0.6, 0.258)], _radii(5, 0.004, 0.004), "brass", 5)
			t.tube([Vector3(0.03, 0.315, 0.274), Vector3(0.0, 0.285, 0.274), Vector3(-0.024, 0.225, 0.274), Vector3(-0.028, 0.18, 0.274), Vector3(0.03, 0.172, 0.274), Vector3(0.088, 0.18, 0.274), Vector3(0.084, 0.225, 0.274), Vector3(0.06, 0.285, 0.274), Vector3(0.03, 0.315, 0.274)], [0.007, 0.007, 0.0075, 0.009, 0.011, 0.009, 0.0075, 0.007, 0.007], "iron", 7)
			t.pop()
		# the blanket roll strapped behind the cantle
		t.tube([Vector3(-0.355, 0.815, -0.24), Vector3(-0.355, 0.86, -0.12), Vector3(-0.355, 0.872, 0), Vector3(-0.355, 0.86, 0.12), Vector3(-0.355, 0.815, 0.24)], [0.05, 0.056, 0.058, 0.056, 0.05], "cloth_brown", 12)
		for sz: float in [-0.1, 0.1]:
			t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(-0.355, 0.866, sz - 0.012)))
			J.turned(t, Vector3.ZERO, [Vector2(0.057, 0), Vector2(0.061, 0.002), Vector2(0.061, 0.022), Vector2(0.057, 0.024)], 14, "leather_dark")
			t.pop())
	tm.pop()


## Headstall, brow band, bit and reins, hanging the way they fall from a peg.
static func bridle(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	_at(tm, hook, yaw)
	J.stamp(tm, "bridle", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, -0.01, -0.02), Vector3(0, 0.0, 0.05), Vector3(0, 0.014, 0.085)], [0.013, 0.0125, 0.015], "wood_dark", 8)
		var strap := func(pts: Array, wide: float, mat := "leather") -> void:
			var c := Curve3D.new()
			for i in pts.size():
				var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) * 0.17
				c.add_point(pts[i], -d, d)
			var l := c.get_baked_length()
			J.sheet(t, 2, 20, mat, Vector3.BACK, Vector2(wide, l), func(u: float, v: float) -> Vector3:
				var q := c.sample_baked(v * l, true)
				var d := (c.sample_baked(minf(v * l + 0.01, l), true) - c.sample_baked(maxf(v * l - 0.01, 0.0), true)).normalized()
				return q + d.cross(Vector3.BACK).normalized() * (u - 0.5) * wide + Vector3(0, 0, 0.002 * sin(u * PI)), true)
		strap.call([Vector3(-0.105, -0.36, 0.06), Vector3(-0.1, -0.2, 0.05), Vector3(-0.05, -0.04, 0.052), Vector3(0, 0.014, 0.06), Vector3(0.05, -0.04, 0.052), Vector3(0.1, -0.2, 0.05), Vector3(0.105, -0.36, 0.06)], 0.02)
		strap.call([Vector3(-0.097, -0.17, 0.052), Vector3(0, -0.15, 0.09), Vector3(0.097, -0.17, 0.052)], 0.024, "leather_dark")
		strap.call([Vector3(-0.104, -0.30, 0.058), Vector3(0, -0.285, 0.1), Vector3(0.104, -0.30, 0.058)], 0.022, "leather_dark")
		strap.call([Vector3(-0.112, -0.40, 0.06), Vector3(-0.13, -0.62, 0.05), Vector3(-0.05, -0.8, 0.055), Vector3(0.07, -0.78, 0.06), Vector3(0.13, -0.6, 0.055), Vector3(0.112, -0.40, 0.06)], 0.017)
		for sx: float in [-1.0, 1.0]:
			t.tube(_arc_v(Vector3(sx * 0.108, -0.385, 0.06), 0.026, 14), _radii(15, 0.0045, 0.0045), "iron", 6)
			t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(sx * 0.098, -0.168, 0.05)))
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.017, 0.002), Vector2(0.017, 0.006), Vector2(0.007, 0.011), Vector2(0, 0.012)], 12, "brass")
			t.pop()
		t.tube([Vector3(-0.1, -0.385, 0.062), Vector3(-0.04, -0.392, 0.07), Vector3(0, -0.386, 0.073), Vector3(0.04, -0.392, 0.07), Vector3(0.1, -0.385, 0.062)], [0.006, 0.0085, 0.006, 0.0085, 0.006], "steel", 7))
	tm.pop()


## A plank barrow: spoked wheel with an iron tyre, splayed sides, legs, handles
## worn thin, a load that heaps.
static func wheelbarrow(tm: TownMesh, p: Vector3, yaw: float, load := "hay") -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "barrow", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		var hub := Vector3(0, 0.21, 0.64)
		t.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), hub))
		for ring: Array in [["wood", [Vector2(0.15, -0.022), Vector2(0.2, -0.024), Vector2(0.2, 0.024), Vector2(0.15, 0.022), Vector2(0.15, -0.022)]], ["iron", [Vector2(0.2, -0.026), Vector2(0.208, -0.024), Vector2(0.208, 0.024), Vector2(0.2, 0.026)]]]:
			J.turned(t, Vector3.ZERO, ring[1], 24, ring[0])
		J.turned(t, Vector3(0, -0.05, 0), [Vector2(0, 0), Vector2(0.028, 0), Vector2(0.044, 0.02), Vector2(0.044, 0.08), Vector2(0.028, 0.1), Vector2(0, 0.1)], 12, "wood_dark")
		for k in 6:
			var a := TAU * k / 6.0
			t.tube([Vector3(cos(a), 0, sin(a)) * 0.035, Vector3(cos(a), 0, sin(a)) * 0.158], [0.014, 0.0115], "wood", 6)
		t.pop()
		t.tube([hub + Vector3(-0.19, 0, 0), hub + Vector3(0.19, 0, 0)], [0.011, 0.011], "iron", 7)
		for sx: float in [-1.0, 1.0]:
			J.sweep(t, PackedVector3Array([Vector3(sx * 0.15, 0.21, 0.70), Vector3(sx * 0.19, 0.30, 0.25), Vector3(sx * 0.24, 0.36, -0.25), Vector3(sx * 0.285, 0.50, -0.62)]), 0.045, 0.045, "wood_dark", 40 + int(sx), {"arris": 0.01})
			t.tube([Vector3(sx * 0.283, 0.492, -0.60), Vector3(sx * 0.295, 0.54, -0.74), Vector3(sx * 0.298, 0.552, -0.80)], [0.019, 0.0165, 0.019], "wood", 8)
			J.beam(t, Vector3(sx * 0.245, 0.37, -0.22), Vector3(sx * 0.27, 0.0, -0.27), 0.045, 0.04, "wood_dark", 50 + int(sx), {"arris": 0.008, "taper": 0.8})
			for k in 2:       # sides, two boards each
				var y := 0.41 + k * 0.125
				J.plank(t, Vector3(sx * (0.265 + k * 0.045), y, 0.02), Vector3(0.022, 0.118, 0.72), "boards", 60 + k * 2 + int(sx), {"arris": 0.006})
		J.plank(t, Vector3(0, 0.345, 0.02), Vector3(0.44, 0.022, 0.70), "boards", 71, {"arris": 0.005})
		for k in 2:
			J.plank(t, Vector3(0, 0.41 + k * 0.125, 0.385 + k * 0.02), Vector3(0.52 + k * 0.08, 0.118, 0.022), "boards", 73 + k, {"arris": 0.006})
		J.plank(t, Vector3(0, 0.405, -0.34), Vector3(0.52, 0.105, 0.022), "boards", 77, {"arris": 0.006}))
	match load:
		"hay":
			J.cushion(tm, Vector3(0, 0.54, 0.02), Vector3(0.58, 0.3, 0.72), "straw", 5, 0.75, 18, 10)
			for k in 26:
				var a := k * 2.4
				var q := Vector3(cos(a) * 0.25, 0.58 + 0.05 * sin(k * 1.3), 0.02 + sin(a) * 0.31)
				tm.tube([q, q + Vector3(cos(a) * 0.09, 0.05 + 0.05 * sin(k * 2.7), sin(a + 0.7) * 0.1), q + Vector3(cos(a) * 0.15, -0.01 + 0.05 * sin(k * 1.9), sin(a + 1.0) * 0.17)], [0.003, 0.0026, 0.001], "straw", 3)
		"coal", "apples":
			for k in 46:
				var d := sqrt((k + 0.5) / 46.0)
				var a := k * 2.39996
				var q := Vector3(cos(a) * d * 0.24, 0.44 + 0.19 * (1.0 - d * d), 0.02 + sin(a) * d * 0.31)
				if load == "coal":
					_lump(tm, q, 0.05 + 0.012 * sin(k * 2.1), a, k % 3)
				else:
					apple(tm, q, ["apple", "apple", "apple_green"][k % 3] if TownMats.WARES.has("apple_green") else "apple")
	tm.pop()


## A great wheel of turned parts: grooved rim, bobbin and flyer, treadle, and
## fleece on the distaff with the yarn running from it.
static func spinning_wheel(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "spinning_wheel", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		var spindle := func(a: Vector3, b: Vector3, r: float, mat := "wood_dark") -> void:
			var pts := []
			var rad := []
			for i in 13:
				var v := i / 12.0
				pts.append(a.lerp(b, v))
				rad.append(r * (1.0 + 0.32 * sin(v * PI * 5.0) * sin(v * PI)) * (0.8 + 0.3 * sin(v * PI)))
			t.tube(pts, rad, mat, 9)
		J.beam(t, Vector3(-0.42, 0.47, 0), Vector3(0.4, 0.355, 0), 0.2, 0.05, "wood", 5, {"arris": 0.012})
		for q: Vector3 in [Vector3(-0.4, 0, -0.17), Vector3(-0.4, 0, 0.17), Vector3(0.38, 0, 0)]:
			spindle.call(q, Vector3(q.x * 0.82, 0.45 if q.x < 0.0 else 0.37, q.z * 0.45), 0.021)
		var c := Vector3(-0.2, 0.86, 0)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c))
		J.turned(t, Vector3.ZERO, [Vector2(0.285, -0.022), Vector2(0.322, -0.024), Vector2(0.332, -0.014), Vector2(0.324, 0.0), Vector2(0.332, 0.014), Vector2(0.322, 0.024), Vector2(0.285, 0.022), Vector2(0.278, 0.0), Vector2(0.285, -0.022)], 32, "wood")
		J.turned(t, Vector3(0, -0.055, 0), [Vector2(0, 0), Vector2(0.02, 0.002), Vector2(0.038, 0.03), Vector2(0.044, 0.055), Vector2(0.038, 0.08), Vector2(0.02, 0.108), Vector2(0, 0.11)], 14, "wood_dark")
		t.pop()
		for k in 10:
			var a := TAU * k / 10.0
			var d := Vector3(cos(a), sin(a), 0)
			spindle.call(c + d * 0.036, c + d * 0.285, 0.0095)
		for sz: float in [-0.07, 0.07]:
			spindle.call(Vector3(-0.2, 0.44, sz), Vector3(-0.2, 0.9, sz), 0.017)
		# the flyer between its maidens, a bobbin half full
		for x: float in [0.17, 0.33]:
			spindle.call(Vector3(x, 0.38, 0), Vector3(x, 0.71, 0), 0.0135)
		t.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.18, 0.67, 0)))
		J.turned(t, Vector3.ZERO, [Vector2(0.004, 0), Vector2(0.03, 0.004), Vector2(0.03, 0.01), Vector2(0.012, 0.014), Vector2(0.024, 0.03), Vector2(0.027, 0.06), Vector2(0.022, 0.09), Vector2(0.012, 0.104), Vector2(0.026, 0.108), Vector2(0.026, 0.114), Vector2(0.004, 0.118)], 14, "sackcloth")
		t.pop()
		t.tube([Vector3(0.18, 0.72, 0), Vector3(0.24, 0.728, 0), Vector3(0.30, 0.71, 0), Vector3(0.31, 0.67, 0), Vector3(0.30, 0.63, 0), Vector3(0.24, 0.612, 0), Vector3(0.18, 0.62, 0)], _radii(7, 0.006, 0.006), "wood_dark", 6)
		# drive band, crank and treadle
		for sy: float in [-1.0, 1.0]:
			t.tube([c + Vector3(0.05, sy * 0.323, 0), Vector3(0.186, 0.67 + sy * 0.028, 0)], [0.0025, 0.0025], "rope", 4)
		t.tube([c + Vector3(0, 0, 0.07), c + Vector3(0.03, -0.05, 0.085), Vector3(-0.12, 0.45, 0.1), Vector3(-0.08, 0.1, 0.06)], [0.006, 0.006, 0.005, 0.005], "iron", 6)
		J.plank(t, Vector3(-0.05, 0.085, 0), Vector3(0.36, 0.018, 0.13), "wood", 9, {"arris": 0.006})
		# distaff and fleece
		spindle.call(Vector3(0.36, 0.36, 0.05), Vector3(0.40, 1.12, 0.06), 0.0115)
		for k in 9:
			var a := k * 2.4
			var v := k / 8.0
			t.blob(Vector3(0.392 + cos(a) * 0.026, 0.88 + v * 0.17, 0.057 + sin(a) * 0.026), Vector3(0.048, 0.05, 0.046) * (1.0 - 0.35 * absf(v - 0.4)), "fur_pale", 9, 6)
		_hoop(t, Vector3(0.394, 0.955, 0.058), 0.066, 0.008, "cloth_red", 12)
		t.tube([Vector3(0.36, 0.9, 0.06), Vector3(0.335, 0.8, 0.03), Vector3(0.305, 0.72, 0)], [0.009, 0.003, 0.002], "fur_pale", 5))
	tm.pop()


## Reels of thread, each wound its own way and not all full.
static func spools(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 5) -> void:
	for k in n:
		var q := p + Vector3((k - (n - 1) * 0.5) * 0.075 + rng.randfn(0, 0.006), 0, rng.randf_range(-0.035, 0.035))
		var m: String = ["cloth_red", "cloth_blue", "cloth_gold", "cloth_green", "cloth_purple", "cloth_cream"][rng.randi() % 6]
		var full := rng.randi() % 3
		var lying := k == n - 1 and n > 2
		var b := Basis(Vector3.UP, rng.randf() * TAU) * (Basis(Vector3.RIGHT, PI / 2) if lying else Basis())
		J.stamp(tm, "reel/%s/%d" % [m, full], Transform3D(b, q + Vector3(0, 0.028 if lying else 0.0, 0)), 0, func(t: TownMesh) -> void:
			J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(0.026, 0), Vector2(0.028, 0.003), Vector2(0.027, 0.009), Vector2(0.013, 0.015), Vector2(0.012, 0.069), Vector2(0.027, 0.075), Vector2(0.028, 0.081), Vector2(0.026, 0.084), Vector2(0.007, 0.084), Vector2(0, 0.08)], 12, "wood")
			var pts := []
			var r := [0.0155, 0.0195, 0.0225][full] as float
			var l := 11
			for i in l * 9 + 1:
				var a := TAU * i / 9.0
				var v := i / (l * 9.0)
				pts.append(Vector3(cos(a), 0, sin(a)) * r * (1.0 - 0.12 * pow(absf(v * 2.0 - 1.0), 3.0)) + Vector3(0, 0.0165 + v * 0.051, 0))
			pts.append(Vector3(0.03, 0.05, 0.02))
			pts.append(Vector3(0.042, 0.004, 0.03))
			t.tube(pts, _radii(pts.size(), 0.0031, 0.0031), m, 4))


## Spring shears, or scissors with bowed handles: blades that really cross.
static func scissors(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "scissors", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		for sx: float in [-1.0, 1.0]:
			t.push(Transform3D(Basis(Vector3.UP, sx * 0.16), Vector3(0, 0.0045 + sx * 0.0022, 0)))
			t.tri(Vector3(-0.008 * sx, 0.0024, 0.0), Vector3(0, 0.0005, 0.125), Vector3(0.006 * sx, 0.001, 0.0), "steel", [], [Vector3.UP, Vector3.UP, Vector3(sx * 0.7, 1, 0).normalized()])
			t.tri(Vector3(0.006 * sx, 0.001, 0.0), Vector3(0, 0.0005, 0.125), Vector3(-0.008 * sx, 0.0024, 0.0), "steel", [], [Vector3(sx * 0.7, 1, 0).normalized(), Vector3.UP, Vector3.UP])
			t.tube([Vector3(0, 0.001, 0.004), Vector3(-sx * 0.002, 0.001, -0.03), Vector3(-sx * 0.006, 0.001, -0.052)], [0.0065, 0.0042, 0.0038], "steel", 6)
			var bow := []
			for i in 15:
				var a := PI * 0.5 + TAU * i / 14.0
				bow.append(Vector3(-sx * 0.012 + cos(a) * 0.0155, 0.001, -0.072 + sin(a) * 0.022))
			t.tube(bow, _radii(15, 0.0036, 0.0036), "brass", 6)
			t.pop()
		J.turned(t, Vector3(0, 0.004, 0.0), [Vector2(0.006, 0), Vector2(0.006, 0.0045), Vector2(0.0035, 0.0065), Vector2(0, 0.007)], 10, "brass"))
	tm.pop()


static func folded_cloth(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator, n := 4) -> void:
	## A stack of folded lengths, none quite the size of the next.
	var y := 0.0
	var last := -1
	for k in n:
		var pick := rng.randi() % 8
		if pick == last:
			pick = (pick + 3) % 8
		last = pick
		var m: String = ["cloth_red", "cloth_blue", "cloth_green", "cloth_cream", "cloth_purple", "cloth_gold", "cloth_teal", "cloth_rose"][pick]
		_at(tm, p + Vector3(rng.randf_range(-0.012, 0.012), y, rng.randf_range(-0.01, 0.01)), yaw + rng.randf_range(-7, 7))
		y += _folded(tm, Vector2(rng.randf_range(0.17, 0.205), rng.randf_range(0.125, 0.15)), rng.randf_range(0.045, 0.062), m, rng) - 0.004
		tm.pop()


## One folded length on the ground plane: soft corners, the folds showing as
## creases all round, a top that sinks a little. Returns how high it is.
static func _folded(tm: TownMesh, half: Vector2, h: float, mat: String, rng: RandomNumberGenerator) -> float:
	const N := 16
	const LEVELS := [[0.0, -0.012], [0.12, 0.0], [0.34, -0.011], [0.41, 0.0], [0.60, 0.0], [0.66, -0.012], [0.73, 0.0], [1.0, -0.015]]
	var wob := PackedFloat32Array()
	for i in N:
		wob.append(rng.randf_range(-0.004, 0.005))
	var tilt := rng.randf_range(-0.006, 0.006)
	var rows := []
	for l: Array in LEVELS:
		var row := []
		for i in N:
			var a := TAU * (i + 0.5) / N
			var c := cos(a)
			var s := sin(a)
			var out := Vector2(signf(c) * pow(absf(c), 0.32), signf(s) * pow(absf(s), 0.32))
			var r := Vector2(half.x + float(l[1]) + wob[i], half.y + float(l[1]) + wob[(i + 5) % N])
			row.append(Vector3(out.x * r.x, h * float(l[0]) + tilt * out.x * float(l[0]), out.y * r.y))
		rows.append(row)
	for l in rows.size() - 1:
		for i in N:
			var i2 := (i + 1) % N
			tm.quad(rows[l][i], rows[l + 1][i], rows[l + 1][i2], rows[l][i2], mat)
	var top: Array = rows[-1]
	var mid := []
	for v: Vector3 in top:
		mid.append(Vector3(v.x * 0.62, v.y + 0.002, v.z * 0.62))
	for i in N:
		var i2 := (i + 1) % N
		tm.quad(top[i], mid[i], mid[i2], top[i2], mat)
		tm.tri(mid[i], Vector3(0, h - 0.004, 0), mid[i2], mat)
	return h


## A hide hung flat on a wall (facing +Z): legs, tail, neck, real fur edges.
static func pelt(tm: TownMesh, p: Vector3, yaw: float, mat := "fur", s := 1.0, rng: RandomNumberGenerator = null) -> void:
	var r := rng if rng else J.dice(J.seed_at(tm, p))
	_at(tm, p, yaw)
	_market().hide(tm, Transform3D(Basis(), Vector3(0, 0, 0.006)), s, mat, r)
	for q: Vector2 in [Vector2(-0.24, 0.27), Vector2(0.24, 0.27), Vector2(0, 0.42)]:
		tm.blob(Vector3(q.x * s, q.y * s, 0.026), Vector3(0.008, 0.008, 0.006), "iron", 6, 4)
	tm.pop()


static func pelt_pile(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 4) -> void:
	_market().hides(tm, p, rng, n)


## A trophy: a carved oak shield, the bare brow, and antlers with a burr, tines
## that sweep, and the tips worn white.
static func antlers(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "antlers", Transform3D.IDENTITY, J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		for layer: Array in [[1.0, 0.0, 0.022, "wood_dark"], [0.8, 0.02, 0.034, "wood"]]:
			var line := PackedVector2Array()
			for i in 28:
				var a := TAU * i / 28.0
				var x := cos(a)
				var y := sin(a)
				var k: float = layer[0]
				line.append(Vector2(x * 0.135 * k * (1.0 + 0.10 * absf(sin(a * 2.0))), -(y * 0.165 * k + (0.03 * k * absf(x) if y > 0.0 else -0.035 * k * (1.0 - absf(x))))))
			t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
			J.slab(t, line, layer[1], layer[2], layer[3], 12, 0.008)
			t.pop()
		J.sheet(t, 12, 8, "bone", Vector3.BACK, Vector2(0.2, 0.2), func(u: float, v: float) -> Vector3:
			var q := Vector2(u * 2.0 - 1.0, 1.0 - v * 2.0)
			var w := lerpf(0.03, 0.062, smoothstep(-1.0, 0.3, q.y)) * sqrt(maxf(1.0 - pow(absf(q.y), 4.0), 0.0))
			return Vector3(q.x * w, -0.045 + q.y * 0.095, 0.034 + 0.055 * sqrt(maxf(1.0 - q.x * q.x, 0.0)) * (1.0 - 0.3 * q.y * q.y)))
		for sx: float in [-1.0, 1.0]:
			t.push(Transform3D(Basis.from_scale(Vector3(sx, 1, 1)), Vector3.ZERO) if sx > 0.0 else Transform3D.IDENTITY)
			var m := func(v: Vector3) -> Vector3: return Vector3(v.x * sx, v.y, v.z) if sx < 0.0 else v
			var main := [Vector3(0.038, 0.03, 0.07), Vector3(0.075, 0.075, 0.095), Vector3(0.15, 0.13, 0.11), Vector3(0.235, 0.2, 0.12), Vector3(0.30, 0.30, 0.125), Vector3(0.325, 0.41, 0.115), Vector3(0.305, 0.50, 0.09), Vector3(0.28, 0.545, 0.075)]
			t.tube(main.map(m), [0.021, 0.0195, 0.0175, 0.016, 0.0145, 0.012, 0.0075, 0.0015], "bone", 6)
			for k in 7:      # the burr
				var a := TAU * k / 7.0
				t.blob(m.call(Vector3(0.042 + cos(a) * 0.021, 0.036 + sin(a) * 0.016, 0.074 + sin(a) * 0.012)), Vector3(0.0085, 0.008, 0.008), "bone", 6, 4)
			for tine: Array in [[1, Vector3(0.012, 0.06, 0.075), Vector3(-0.008, 0.11, 0.115)], [3, Vector3(-0.005, 0.085, 0.045), Vector3(-0.035, 0.155, 0.055)], [4, Vector3(-0.045, 0.075, 0.02), Vector3(-0.09, 0.15, 0.015)], [5, Vector3(0.04, 0.055, 0.0), Vector3(0.055, 0.12, -0.012)]]:
				var b: Vector3 = main[tine[0]]
				t.tube([m.call(b), m.call(b + tine[1]), m.call(b + tine[2])], [0.013, 0.0095, 0.0015], "bone", 7)
			t.pop())
	tm.pop()


static func mortar(tm: TownMesh, p: Vector3) -> void:
	J.stamp(tm, "mortar", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, TownMesh._round_off([Vector2(0, 0), Vector2(0.062, 0), Vector2(0.068, 0.008), Vector2(0.058, 0.02), Vector2(0.074, 0.042), Vector2(0.09, 0.075), Vector2(0.097, 0.104), Vector2(0.094, 0.111), Vector2(0.084, 0.109), Vector2(0.07, 0.07), Vector2(0.045, 0.045), Vector2(0, 0.036)]), 26, "slab_stone")
		t.tube([Vector3(-0.012, 0.048, 0.0), Vector3(0.0, 0.062, 0.004), Vector3(0.05, 0.145, 0.018), Vector3(0.066, 0.172, 0.022), Vector3(0.071, 0.18, 0.024)], [0.021, 0.022, 0.013, 0.017, 0.009], "slab_stone", 14))
	tm.blob(p + Vector3(0, 0.06, 0), Vector3(0.05, 0.01, 0.05), "leaf", 6, 2)


## Assayer's scales: a fluted column on a drawer base, knife-edge beam with
## swan-neck ends, dished pans on three chains, a row of weights.
static func balance_scale(tm: TownMesh, p: Vector3, s := 1.0) -> void:
	J.stamp(tm, "scales", Transform3D(Basis.from_scale(Vector3.ONE * s), p), 0, func(t: TownMesh) -> void:
		J.plank(t, Vector3(0, 0.022, 0), Vector3(0.30, 0.044, 0.15), "wood_dark", 4, {"arris": 0.006})
		J.plank(t, Vector3(0, 0.022, 0.074), Vector3(0.2, 0.026, 0.006), "wood", 6, {"arris": 0.002})
		t.blob(Vector3(0, 0.022, 0.08), Vector3(0.006, 0.006, 0.006), "brass", 8, 5)
		J.turned(t, Vector3(0, 0.044, 0), [Vector2(0.036, 0), Vector2(0.038, 0.005), Vector2(0.026, 0.014), Vector2(0.013, 0.026), Vector2(0.010, 0.05), Vector2(0.015, 0.06), Vector2(0.010, 0.07), Vector2(0.0085, 0.2), Vector2(0.007, 0.32), Vector2(0.013, 0.334), Vector2(0.007, 0.346), Vector2(0.006, 0.37), Vector2(0.011, 0.383), Vector2(0.0085, 0.396), Vector2(0, 0.404)], 14, "brass")
		var tilt := 0.07
		t.push(Transform3D(Basis(Vector3.BACK, tilt), Vector3(0, 0.392, 0.006)))
		t.tube([Vector3(-0.2, 0.002, 0), Vector3(-0.193, 0.012, 0), Vector3(-0.18, 0.004, 0), Vector3(-0.1, 0.008, 0), Vector3(0, 0.014, 0), Vector3(0.1, 0.008, 0), Vector3(0.18, 0.004, 0), Vector3(0.193, 0.012, 0), Vector3(0.2, 0.002, 0)], [0.003, 0.0042, 0.0045, 0.006, 0.009, 0.006, 0.0045, 0.0042, 0.003], "brass", 7)
		t.pop()
		t.tube([Vector3(0, 0.4, 0.008), Vector3(-0.004, 0.33, 0.011)], [0.0026, 0.0008], "steel", 5)      # the tongue
		for sx: float in [-1.0, 1.0]:
			var top := Vector3(sx * 0.2 * cos(tilt), 0.394 + sx * 0.2 * sin(tilt), 0.006)
			var pan := top + Vector3(0, -0.225, 0)
			for k in 3:
				var a := TAU * k / 3.0 + 0.5
				var e := pan + Vector3(cos(a) * 0.063, 0.017, sin(a) * 0.063)
				var link := []
				for i in 19:
					link.append(top.lerp(e, i / 18.0) + Vector3(0.0009 if i % 2 else -0.0009, 0, 0.0009 if i % 2 else -0.0009))
				t.tube(link, _radii(19, 0.0014, 0.0014), "brass", 3)
			J.turned(t, pan, [Vector2(0, 0), Vector2(0.03, 0.002), Vector2(0.055, 0.010), Vector2(0.066, 0.02), Vector2(0.069, 0.021), Vector2(0.066, 0.0175), Vector2(0.054, 0.0075), Vector2(0, -0.0015)], 18, "brass")
			if sx < 0.0:
				_weight(t, pan + Vector3(0.004, 0.001, 0), 0.02)
			else:
				_lump(t, pan + Vector3(0, 0.014, 0), 0.018, 1.0, 1, "gold")
		for k in 3:
			_weight(t, Vector3(0.06 + k * 0.034, 0.044, 0.035 - k * 0.004), 0.0155 - k * 0.003))


static func _weight(tm: TownMesh, p: Vector3, r: float) -> void:
	J.turned(tm, p, [Vector2(0, 0), Vector2(r, 0), Vector2(r, r * 1.5), Vector2(r * 0.8, r * 1.75), Vector2(r * 0.3, r * 1.85), Vector2(r * 0.28, r * 2.2), Vector2(r * 0.5, r * 2.5), Vector2(r * 0.42, r * 2.85), Vector2(0, r * 3.0)], 12, "brass")


## A still: copper pot in an iron trivet over a spirit flame, a swan neck down
## through a cooling tub, one drop at a time into the flask.
static func alembic(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	J.stamp(tm, "still", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		var c := Vector3(-0.13, 0, 0)
		for k in 3:
			var a := TAU * k / 3.0 + 0.3
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([c + d * 0.095, c + d * 0.082 + Vector3(0, 0.012, 0), c + d * 0.066 + Vector3(0, 0.09, 0), c + d * 0.062 + Vector3(0, 0.12, 0)], [0.009, 0.006, 0.0055, 0.0055], "iron", 6)
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), c + Vector3(0, 0.118, 0)))
		t.tube(_arc_v(Vector3.ZERO, 0.063, 18), _radii(19, 0.006, 0.006), "iron", 6)
		t.pop()
		J.turned(t, c + Vector3(0, 0.118, 0), [Vector2(0, 0), Vector2(0.045, 0.003), Vector2(0.078, 0.022), Vector2(0.088, 0.052), Vector2(0.078, 0.084), Vector2(0.048, 0.106), Vector2(0.034, 0.114), Vector2(0.040, 0.120), Vector2(0.040, 0.128), Vector2(0.034, 0.134), Vector2(0.050, 0.155), Vector2(0.054, 0.178), Vector2(0.042, 0.205), Vector2(0.02, 0.225), Vector2(0.012, 0.24)], 20, "copper")
		for k in 8:
			var a := TAU * k / 8.0
			t.blob(c + Vector3(cos(a) * 0.080, 0.202, sin(a) * 0.080), Vector3(0.004, 0.004, 0.004), "brass", 6, 3)
		t.tube([c + Vector3(0, 0.355, 0), c + Vector3(0.012, 0.392, 0), c + Vector3(0.05, 0.405, 0), c + Vector3(0.10, 0.375, 0), c + Vector3(0.155, 0.31, 0), c + Vector3(0.18, 0.27, 0)], [0.012, 0.0115, 0.0105, 0.0095, 0.0085, 0.008], "copper", 8)
		# worm tub: staves, water, the end of the coil out near its foot
		J.turned(t, Vector3(0.06, 0.12, 0), [Vector2(0, 0), Vector2(0.056, 0), Vector2(0.064, 0.13), Vector2(0.058, 0.13), Vector2(0.056, 0.115), Vector2(0, 0.114)], 14, "wood")
		_hoop(t, Vector3(0.06, 0.135, 0), 0.0575, 0.01, "iron")
		_hoop(t, Vector3(0.06, 0.215, 0), 0.0615, 0.01, "iron")
		J.turned(t, Vector3(0.06, 0.0, 0), [Vector2(0.05, 0), Vector2(0.05, 0.02), Vector2(0.042, 0.03), Vector2(0.042, 0.1), Vector2(0.052, 0.12)], 10, "wood_dark")
		t.tube([Vector3(0.115, 0.15, 0), Vector3(0.15, 0.145, 0), Vector3(0.166, 0.128, 0), Vector3(0.168, 0.112, 0)], [0.007, 0.007, 0.0065, 0.0055], "copper", 7)
		J.turned(t, c, [Vector2(0, 0), Vector2(0.034, 0), Vector2(0.038, 0.01), Vector2(0.034, 0.028), Vector2(0.012, 0.038), Vector2(0.010, 0.05)], 12, "brass"))
	tm.flame(p + Vector3(-0.13, 0.048, 0), 0.034, 0.062)
	flask(tm, p + Vector3(0.17, 0.0, 0), ["potion_green", "potion_blue", "potion_amber", "potion_red"][rng.randi() % 4], 0.78)


## A pole on forged brackets, bundles of herbs tied head down, garlic between.
static func herb_rack(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	_at(tm, p, yaw)
	tm.tube([Vector3(-0.66, 0.004, 0.12), Vector3(-0.2, -0.008, 0.122), Vector3(0.25, 0.004, 0.118), Vector3(0.66, -0.004, 0.12)], [0.017, 0.02, 0.018, 0.015], "bark", 8)
	for sx: float in [-0.55, 0.55]:
		J.stamp(tm, "rack_bracket", Transform3D(Basis(), Vector3(sx, 0, 0)), 0, func(t: TownMesh) -> void:
			t.box(Vector3(0, -0.035, 0.005), Vector3(0.028, 0.14, 0.009), "iron", Vector3.ZERO, false)
			t.tube([Vector3(0, -0.09, 0.008), Vector3(0, -0.075, 0.05), Vector3(0, -0.03, 0.09), Vector3(0, -0.026, 0.125), Vector3(0, -0.008, 0.146), Vector3(0, 0.014, 0.14)], [0.006, 0.0065, 0.007, 0.0075, 0.007, 0.004], "iron", 6))
	for k in 5:
		herb_braid(tm, Vector3(-0.45 + k * 0.22 + rng.randf_range(-0.03, 0.03), 0, 0.12), rng, k == 2)
	tm.pop()


## Willow twisted round, evergreen and dried heads bound in on one side, a ribbon.
static func wreath(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	_at(tm, p, yaw)
	for strand in 3:
		var pts := []
		for i in 41:
			var a := TAU * i / 40.0
			var w := a * 5.0 + TAU * strand / 3.0
			pts.append(Vector3(cos(a), sin(a), 0) * (0.18 + 0.013 * cos(w)) + Vector3(0, 0, 0.03 + 0.013 * sin(w)))
		tm.tube(pts, _radii(41, 0.009, 0.009), "bark", 5)
	for k in 64:      # sprigs bound on, thick at the foot and thinning toward the top
		var a := -PI * 0.5 + (1.0 if k % 2 else -1.0) * pow(k / 64.0, 1.15) * 2.75 + rng.randf_range(-0.05, 0.05)
		var way := 1.0 if k % 2 else -1.0
		var c := Vector3(cos(a), sin(a), 0)
		var along := Vector3(-sin(a), cos(a), 0) * way
		var q := c * 0.18 + Vector3(0, 0, 0.036 + 0.014 * (k % 3))
		var tip: Vector3 = q + along * rng.randf_range(0.055, 0.085) + c * rng.randf_range(-0.045, 0.055) + Vector3(0, 0, rng.randf_range(0.0, 0.035))
		var wide := (tip - q).cross(Vector3.BACK).normalized() * 0.013
		var mid := q.lerp(tip, 0.45) + Vector3(0, 0, 0.008)
		var m: String = ["leaf_dark", "leaf", "leaf_dark"][k % 3]
		var n0 := (Vector3.BACK * 2.0 + wide.normalized()).normalized()
		var n1 := (Vector3.BACK * 2.0 - wide.normalized()).normalized()
		tm.tri(q, mid + wide, tip, m, [], [n0, n0, n0])
		tm.tri(q, tip, mid - wide, m, [], [n1, n1, n1])
	for k in 9:
		var a := -PI * 0.5 + (k - 4) * 0.21 + rng.randf_range(-0.05, 0.05)
		var q := Vector3(cos(a), sin(a), 0) * rng.randf_range(0.155, 0.205) + Vector3(0, 0, 0.066)
		if k % 3 == 0:
			for i in 6:       # a dried flower head
				var b := TAU * i / 6.0
				tm.blob(q + Vector3(cos(b), sin(b), 0) * 0.013, Vector3(0.010, 0.010, 0.006), "paint_ochre", 6, 3)
			tm.blob(q + Vector3(0, 0, 0.005), Vector3(0.008, 0.008, 0.006), "wood_dark", 6, 3)
		else:
			for i in 3:
				tm.blob(q + Vector3(cos(i * 2.1 + k), sin(i * 2.1 + k), 0.2) * 0.011, Vector3(0.0075, 0.0075, 0.0075), "apple", 7, 5)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(0, 0.185, 0.045), Vector3(sx * 0.035, 0.21, 0.055), Vector3(sx * 0.05, 0.19, 0.055), Vector3(0, 0.183, 0.05)], [0.004, 0.009, 0.009, 0.004], "cloth_crimson", 5)
		tm.tube([Vector3(0, 0.183, 0.05), Vector3(sx * 0.018, 0.13, 0.055), Vector3(sx * 0.03, 0.075, 0.045)], [0.004, 0.008, 0.007], "cloth_crimson", 5)
	tm.pop()


static func vase_flowers(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, mat := "clay") -> void:
	J.turned(tm, p, TownMesh._round_off([Vector2(0, 0), Vector2(0.056, 0), Vector2(0.06, 0.01), Vector2(0.083, 0.05), Vector2(0.09, 0.09), Vector2(0.078, 0.14), Vector2(0.054, 0.185), Vector2(0.049, 0.205), Vector2(0.06, 0.235), Vector2(0.062, 0.243), Vector2(0.047, 0.24), Vector2(0.04, 0.2)]), 24, mat)
	tm.herb("flowers", p + Vector3(0, 0.22, 0), 0.5, rng.randf() * TAU, tm.Herbs.petal(rng))


## Pierced brass on three chains, smouldering inside.
static func censer(tm: TownMesh, top: Vector3) -> void:
	J.stamp(tm, "censer", Transform3D(Basis(), top), 0, func(t: TownMesh) -> void:
		var c := Vector3(0, -0.80, 0)
		for k in 3:
			var a := TAU * k / 3.0
			var e := c + Vector3(cos(a) * 0.098, 0.105, sin(a) * 0.098)
			var link := []
			for i in 45:
				link.append(Vector3(0, -0.02, 0).lerp(e, i / 44.0) + Vector3(0.0022 if i % 2 else -0.0022, 0, 0.0022 if i % 2 else -0.0022))
			t.tube(link, _radii(45, 0.0024, 0.0024), "brass", 3)
			t.blob(e, Vector3(0.008, 0.008, 0.008), "brass", 7, 4)
		J.turned(t, c, [Vector2(0, -0.012), Vector2(0.012, -0.006), Vector2(0.008, 0.002), Vector2(0.03, 0.004), Vector2(0.034, 0.012), Vector2(0.02, 0.022), Vector2(0.018, 0.03), Vector2(0.06, 0.046), Vector2(0.088, 0.075), Vector2(0.096, 0.1), Vector2(0.1, 0.105), Vector2(0.096, 0.111), Vector2(0.086, 0.111)], 20, "brass")
		J.turned(t, c + Vector3(0, 0.105, 0), [Vector2(0, 0.002), Vector2(0.085, 0.001)], 14, "coal")
		for k in 12:     # the lid is ribs with gaps for the smoke
			var a := TAU * k / 12.0
			var d := Vector3(cos(a), 0, sin(a))
			t.tube([c + d * 0.09 + Vector3(0, 0.11, 0), c + d * 0.083 + Vector3(0, 0.145, 0), c + d * 0.055 + Vector3(0, 0.185, 0), c + d * 0.02 + Vector3(0, 0.208, 0)], [0.007, 0.0085, 0.007, 0.006], "brass", 5)
		_hoop(t, c + Vector3(0, 0.148, 0), 0.079, 0.008, "brass", 20)
		J.turned(t, c + Vector3(0, 0.2, 0), [Vector2(0.026, 0), Vector2(0.026, 0.01), Vector2(0.012, 0.02), Vector2(0.016, 0.03), Vector2(0.01, 0.042), Vector2(0, 0.052)], 12, "brass")
		t.tube(_arc_v(Vector3(0, -0.012, 0), 0.014, 10), _radii(11, 0.0035, 0.0035), "brass", 5))


static func ledger(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Open account book, inkwell and a little stack of coins: any counter.
	open_book(tm, p, yaw, 1.0, "leather")
	_at(tm, p, yaw)
	inkwell(tm, Vector3(0.32, 0, -0.06), rng.randf_range(0, 360))
	tm.pop()


## Four different keys on a forged ring.
static func key_ring(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	_at(tm, hook, yaw)
	J.stamp(tm, "key_ring", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		t.tube([Vector3(0, -0.004, -0.01), Vector3(0, -0.008, 0.045), Vector3(0, 0.0, 0.06), Vector3(0, 0.014, 0.062)], [0.007, 0.0065, 0.006, 0.0035], "iron", 6)
		var c := Vector3(0, -0.062, 0.05)
		t.tube(_arc_v(c, 0.057, 22), _radii(23, 0.0042, 0.0042), "iron", 6)
		for k in 4:
			var a := -PI * 0.5 + (k - 1.5) * 0.32
			var top := c + Vector3(cos(a), sin(a), 0) * 0.057 + Vector3(0, -0.012, (k % 2) * 0.008 - 0.004)
			var l := [0.10, 0.13, 0.085, 0.115][k] as float
			var m := ["iron", "brass", "brass", "iron"][k] as String
			t.push(Transform3D(Basis(Vector3.BACK, (k - 1.5) * 0.10) * Basis(Vector3.UP, (k - 1.5) * 0.5), top))
			if k % 2:
				for i in 3:      # a trefoil bow
					var b := PI * 0.5 + TAU * i / 3.0
					t.tube(_arc_v(Vector3(cos(b) * 0.009, sin(b) * 0.009, 0), 0.0085, 10), _radii(11, 0.0026, 0.0026), m, 5)
			else:
				t.tube(_arc_v(Vector3.ZERO, 0.0155, 12), _radii(13, 0.0032, 0.0032), m, 5)
			t.tube([Vector3(0, -0.015, 0), Vector3(0, -0.02, 0), Vector3(0, -0.026, 0), Vector3(0, -l, 0)], [0.0055, 0.0065, 0.004, 0.0038], m, 7)
			for i in 2 + k % 2:
				var w := [0.017, 0.012, 0.015][i] as float
				t.box(Vector3(w * 0.5, -l + 0.006 + i * 0.0085, 0), Vector3(w, 0.0055, 0.004), m, Vector3.ZERO, false)
			t.pop())
	tm.pop()


## A paymaster's coffer: oak under lapped iron straps with dome-headed nails, a
## coped lid, drop handles and a lock plate cut like a leaf.
static func strongbox(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "strongbox", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), J.seed_at(tm, Vector3.ZERO), func(t: TownMesh) -> void:
		for k in 2:
			J.plank(t, Vector3(0, 0.058 + k * 0.088, 0.112), Vector3(0.36, 0.086, 0.02), "wood_dark", 3 + k, {"arris": 0.004})
			J.plank(t, Vector3(0, 0.058 + k * 0.088, -0.112), Vector3(0.36, 0.086, 0.02), "wood_dark", 5 + k, {"arris": 0.004})
			for sx: float in [-1.0, 1.0]:
				J.plank(t, Vector3(sx * 0.17, 0.058 + k * 0.088, 0), Vector3(0.02, 0.086, 0.206), "wood_dark", 7 + k, {"arris": 0.004})
		t.box(Vector3(0, 0.02, 0), Vector3(0.35, 0.02, 0.23), "wood_dark", Vector3.ZERO, false)
		var arch := func(a: float, r: float) -> Vector3: return Vector3(0, 0.192 + sin(a) * 0.085 * r, cos(a) * 0.122 * r)
		J.sheet(t, 10, 14, "wood_dark", Vector3.UP, Vector2(0.38, 0.32), func(u: float, v: float) -> Vector3:
			return arch.call(PI * v, 1.0) + Vector3((u - 0.5) * 0.37, 0, 0))
		for sx: float in [-1.0, 1.0]:
			for i in 12:
				var a0 := PI * i / 12.0
				var a1 := PI * (i + 1) / 12.0
				var o := Vector3(sx * 0.185, 0, 0)
				var pts := [o + Vector3(0, 0.192, 0), o + arch.call(a0, 1.0), o + arch.call(a1, 1.0)]
				if sx > 0.0:
					pts.reverse()
				t.tri(pts[0], pts[1], pts[2], "wood_dark")
		for x: float in [-0.165, -0.055, 0.055, 0.165]:      # straps over everything
			J.sheet(t, 2, 16, "iron", Vector3.UP, Vector2(0.03, 0.34), func(u: float, v: float) -> Vector3:
				return arch.call(PI * v, 1.035) + Vector3(x + (u - 0.5) * 0.03, 0, 0))
			for sz: float in [-1.0, 1.0]:
				t.box(Vector3(x, 0.098, sz * 0.1235), Vector3(0.03, 0.186, 0.005), "iron", Vector3.ZERO, false)
				for y: float in [0.03, 0.098, 0.166]:
					t.blob(Vector3(x, y, sz * 0.126), Vector3(0.0062, 0.0062, 0.0045), "iron", 7, 4)
			for i in 4:
				var a := PI * (i + 0.7) / 4.4
				t.blob(arch.call(a, 1.04) + Vector3(x, 0, 0), Vector3(0.0062, 0.0055, 0.0062), "iron", 7, 4)
		for y: float in [0.016, 0.182]:
			t.box(Vector3(0, y, 0), Vector3(0.376, 0.016, 0.253), "iron", Vector3.ZERO, false)
		for sx: float in [-1.0, 1.0]:
			t.tube([Vector3(sx * 0.186, 0.13, -0.045), Vector3(sx * 0.198, 0.125, -0.045), Vector3(sx * 0.202, 0.095, -0.035), Vector3(sx * 0.202, 0.088, 0), Vector3(sx * 0.202, 0.095, 0.035), Vector3(sx * 0.198, 0.125, 0.045), Vector3(sx * 0.186, 0.13, 0.045)], [0.006, 0.006, 0.006, 0.008, 0.006, 0.006, 0.006], "iron", 7)
		var leaf := PackedVector2Array()
		for i in 24:
			var a := TAU * i / 24.0
			leaf.append(Vector2(cos(a) * (0.028 + 0.004 * cos(a * 6.0)), sin(a) * (0.036 + 0.006 * cos(a * 6.0))))
		t.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.146, 0.1235)))
		J.slab(t, leaf, 0.0, 0.006, "brass", 3, 0.002)
		t.pop()
		t.blob(Vector3(0, 0.15, 0.130), Vector3(0.0055, 0.0055, 0.001), "ink", 8, 4)
		t.box(Vector3(0, 0.138, 0.1302), Vector3(0.004, 0.02, 0.001), "ink", Vector3.ZERO, false)
		t.box(Vector3(0, 0.188, 0.132), Vector3(0.022, 0.045, 0.007), "iron", Vector3.ZERO, false))
	tm.pop()


## A tasselled velvet cushion, dented by what lies on it.
static func cushion_relic(tm: TownMesh, p: Vector3, relic: String, rng: RandomNumberGenerator) -> void:
	J.stamp(tm, "velvet_cushion", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 24, 14, "cloth_crimson", Vector3.UP, Vector2(0.4, 0.4), func(u: float, v: float) -> Vector3:
			var a := -u * TAU
			var c := Vector2(cos(a), sin(a))
			var sq := Vector2(signf(c.x) * pow(absf(c.x), 0.55), signf(c.y) * pow(absf(c.y), 0.55)) * (0.175 + 0.02 * pow(absf(sin(a * 2.0)), 6.0))
			var e := PI * (v - 0.5)
			var top := maxf(sin(e), 0.0)
			var dent := 0.022 * exp(-pow((cos(e)) * 2.2, 2.0)) * top
			return Vector3(sq.x * pow(cos(e), 0.55), 0.045 + sin(e) * 0.045 - dent + 0.003 * sin(a * 8.0) * cos(e), sq.y * pow(cos(e), 0.55)))
		var cord := []
		for i in 61:
			var a := TAU * i / 60.0
			var c := Vector2(cos(a), sin(a))
			var sq := Vector2(signf(c.x) * pow(absf(c.x), 0.55), signf(c.y) * pow(absf(c.y), 0.55)) * (0.177 + 0.02 * pow(absf(sin(a * 2.0)), 6.0))
			cord.append(Vector3(sq.x, 0.045, sq.y))
		t.tube(cord, _radii(61, 0.0055, 0.0055), "gold", 5)
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4
			var d := Vector3(cos(a), 0, sin(a))
			t.blob(d * 0.225 + Vector3(0, 0.04, 0), Vector3(0.010, 0.010, 0.010), "gold", 8, 5)
			for i in 5:
				var o := Vector3(-d.z, 0, d.x) * (i - 2) * 0.004
				t.tube([d * 0.228 + Vector3(0, 0.036, 0), d * 0.245 + o + Vector3(0, 0.014, 0), d * 0.262 + o * 1.8 + Vector3(0, 0.004, 0)], [0.004, 0.0035, 0.002], "gold", 4))
	var q := p + Vector3(0, 0.068, 0)
	match relic:
		"orb":
			J.stamp(tm, "relic_orb", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), q), 0, func(t: TownMesh) -> void:
				t.blob(Vector3(0, 0.072, 0), Vector3(0.064, 0.064, 0.064), "gem_violet", 22, 14)
				for k in 3:
					t.push(Transform3D(Basis(Vector3.UP, TAU * k / 6.0) * Basis(Vector3.BACK, 0.22), Vector3(0, 0.072, 0)))
					t.tube(_arc_v(Vector3.ZERO, 0.067, 26), _radii(27, 0.0042, 0.0042), "gold", 6)
					t.pop()
				J.turned(t, Vector3.ZERO, [Vector2(0.05, 0), Vector2(0.052, 0.006), Vector2(0.036, 0.014), Vector2(0.040, 0.022)], 18, "gold")
				J.turned(t, Vector3(0, 0.134, 0), [Vector2(0.018, 0), Vector2(0.016, 0.006), Vector2(0.006, 0.012), Vector2(0.010, 0.02), Vector2(0, 0.03)], 12, "gold"))
		"crown":
			J.stamp(tm, "relic_crown", Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, 0.13), q + Vector3(0, 0.006, 0)), 0, func(t: TownMesh) -> void:
				# beaten out of one sheet: leaf points, tall and short by turns, one bent
				for side: float in [1.0, -1.0]:
					J.sheet(t, 80, 6, "gold", Vector3.LEFT * side, Vector2(0.56, 0.09), func(u: float, v: float) -> Vector3:
						var a := u * TAU * side
						var w := fposmod(u * side * 8.0, 2.0)
						var x := absf(fposmod(w, 1.0) * 2.0 - 1.0)      # 0 at a point, 1 between
						var tall := 0.058 if w < 1.0 else 0.03
						var top := 0.034 + tall * pow(1.0 - x, 1.6) + 0.012 * exp(-pow((x - 0.42) * 7.0, 2.0))
						var y := v * top
						var r := 0.088 + 0.012 * v + (0.01 * maxf(v - 0.5, 0.0) if w < 1.0 else 0.0) - (0.0025 if side < 0.0 else 0.0)
						return Vector3(cos(a) * r, y, sin(a) * r))
				_hoop(t, Vector3(0, 0.0, 0), 0.0885, 0.008, "gold", 32)
				_hoop(t, Vector3(0, 0.026, 0), 0.0915, 0.007, "gold", 32)
				for k in 8:
					var a := TAU * (k + 0.5) / 8.0
					var out := Vector3(cos(a), 0, sin(a))
					_cut_stone(t, Transform3D(Basis(Vector3(out.z, 0, -out.x), PI / 2), out * 0.0885 + Vector3(0, 0.0165, 0)), 0.0085 if k % 2 else 0.0105, ["gem_red", "gem_blue", "gem_green", "gem_blue"][k % 4], k % 2)
					if k % 2 == 0:
						t.blob(out * 0.103 + Vector3(0, 0.094, 0), Vector3(0.0062, 0.0062, 0.0062), "bone", 8, 6))
		"dagger":
			sword(tm, q + Vector3(-0.08, 0.02, 0), 0, Vector3(0, 0, -90), 0.25, "gold")
		_:
			crystal_cluster(tm, q, rng, 0.6, "relic")


# ---------------------------------------------------------------- market stalls

static func cloth_roll(tm: TownMesh, p: Vector3, yaw: float, mat: String, length := 0.7) -> void:
	## A bolt lying along X, its middle at p: wound unevenly on a wooden core,
	## the loose end trailing over the front.
	_at(tm, p, yaw)
	var seed_at := absf(p.x * 7.3 + p.y * 31.0 + p.z * 17.0)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(-length / 2, 0.07, 0)))
	var profile := [Vector2(0, 0.012), Vector2(0.022, 0.012), Vector2(0.028, 0.003), Vector2(0.036, 0.012), Vector2(0.044, 0.002), Vector2(0.052, 0.01), Vector2(0.06, 0.0)]
	for k in 7:
		var t := k / 6.0
		profile.append(Vector2(0.069 + 0.0022 * sin(seed_at + t * 8.0), 0.008 + t * (length - 0.016)))
	for k in 7:
		var e: Vector2 = profile[6 - k]
		profile.append(Vector2(e.x, length - e.y))
	tm.lathe(Vector3.ZERO, profile, 14, mat)
	tm.cyl(Vector3(0, -0.03, 0), 0.018, length + 0.06, "wood", 6)
	tm.pop()
	var line := [Vector2(0.075, 60.0), Vector2(0.080, 38.0), Vector2(0.081, 15.0), Vector2(0.081, -8.0), Vector2(0.079, -30.0)]
	var rows := []
	for q: Vector2 in line:
		rows.append(Vector2(0.07 + q.x * sin(deg_to_rad(q.y)), q.x * cos(deg_to_rad(q.y))))
	var cols := 6
	var grid := []
	for r in rows.size():
		var row := []
		for c in cols + 1:
			var u := float(c) / cols
			var sag := 0.004 * sin(seed_at * 3.0 + u * 9.0) * r / 4.0
			row.append(Vector3((u - 0.5) * length * (0.985 - 0.01 * r), rows[r].x + (sag if r == rows.size() - 1 else 0.0), rows[r].y + sag))
		grid.append(row)
	for r in grid.size() - 1:
		for c in cols:
			var uvs := []
			var ns := []
			for g: Vector2i in [Vector2i(r, c), Vector2i(r + 1, c), Vector2i(r + 1, c + 1), Vector2i(r, c + 1)]:
				var a := deg_to_rad((line[g.x] as Vector2).y)
				uvs.append(Vector2(seed_at + grid[g.x][g.y].x, -0.08 * a))
				ns.append(Vector3(0, sin(a), cos(a)))
			tm.quad(grid[r][c], grid[r + 1][c], grid[r + 1][c + 1], grid[r][c + 1], mat, uvs, ns)
	tm.pop()


static func cuirass(tm: TownMesh, p: Vector3, yaw: float, metal := "steel") -> void:
	## A breastplate on a short stand: the market's.
	_market().cuirass(tm, p, yaw, metal)


## The stall itself, and its own versions of a few wares (loaded late: it uses us too).
static func _market() -> GDScript:
	return load("res://scripts/outpost/town/market_stall.gd")


## What a market stall sells, laid out in the stall's frame (counter top at
## y 1.08, z 0.5..1.35; back wall face at z -0.95; shelves at y 1.53).
## Goods on a stall's counter are drawn this much larger than life, so a
## player walking the street can read them (a 2 cm gem is invisible at 3 m).
const J := preload("res://scripts/outpost/town/joinery.gd")
const STALL_DISPLAY := 1.3


## The cloths over the stalls' counters: [dye, weave, how much of the counter, where its middle is]
const COUNTER_CLOTHS := {"plate": [Color(0.36, 0.10, 0.10), 5, 0.62, -0.1], "loot": [Color(0.50, 0.38, 0.20), 4, 0.5, 0.3], "relics": [Color(0.27, 0.12, 0.28), 5, 0.74, 0.0],
	"maps": [Color(0.18, 0.25, 0.35), 0, 0.56, -0.25], "gems": [Color(0.14, 0.16, 0.26), 5, 0.72, 0.05], "charms": [Color(0.30, 0.16, 0.32), 4, 0.66, 0.0],
	"brews": [Color(0.30, 0.34, 0.20), 2, 0.6, 0.1], "rations": [Color(0.72, 0.65, 0.50), 4, 0.66, 0.05], "bolts": [Color(0.36, 0.30, 0.20), 0, 0.45, 0.1],
	"cloth": [Color(0.66, 0.58, 0.44), 0, 0.5, 0.2]}
## How far the cloth (MarketStall.CLOTH_Y) lies above the bare counter's 1.08 m.
const CLOTH_LIFT := 0.013


## p, a place on the counter of a stall w wide, raised onto the cloth if there is cloth there.
static func on_cloth(kind: String, w: float, p: Vector3) -> Vector3:
	var cloth: Array = COUNTER_CLOTHS.get(kind, [])
	if cloth.is_empty() or absf(p.x - w * 0.5 * float(cloth[3])) > w * 0.5 * float(cloth[2]):
		return p
	return p + Vector3(0, CLOTH_LIFT, 0)


## Draws what follows scaled by STALL_DISPLAY about its foot p, and on the cloth if
## it stands on one (pair with tm.pop()).
static func _zoom(tm: TownMesh, p: Vector3, kind := "", w := 0.0) -> void:
	tm.push(Transform3D(Basis().scaled(Vector3.ONE * STALL_DISPLAY), on_cloth(kind, w, p) - p * STALL_DISPLAY))


static func stall_wares(tm: TownMesh, kind: String, w: float, rng: RandomNumberGenerator) -> void:
	var top := 1.08
	var cz := 0.95
	var shelf := 1.53
	var back := -0.94
	var xs := [-w / 2 + 0.45, -w / 4, 0.0, w / 4, w / 2 - 0.45]
	match kind:
		"plate":
			_zoom(tm, Vector3(xs[0] + 0.1, top, cz), kind, w)
			_market().cuirass(tm, Vector3(xs[0] + 0.1, top, cz), 10, "steel")
			tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.15, top, cz + 0.1), kind, w)
			_market().helm(tm, Vector3(xs[1] + 0.15, top, cz + 0.1), -20, "steel", 1)
			tm.pop()
			_zoom(tm, Vector3(xs[3] - 0.1, top, cz - 0.05), kind, w)
			_market().helm(tm, Vector3(xs[3] - 0.1, top, cz - 0.05), 25, "iron", 2)
			tm.pop()
			_zoom(tm, Vector3(xs[4] - 0.1, top, cz), kind, w)
			_market().cuirass(tm, Vector3(xs[4] - 0.1, top, cz), -15, "iron")
			tm.pop()
			_market().hauberk(tm, Vector3(-0.9, 2.05, back))
			heater_shield(tm, Vector3(0.9, 1.75, back + 0.02), 0, "cloth_red", 0.9)
			for x in [-1.1, 1.1]:
				_market().helm(tm, Vector3(x, shelf, -0.82), rng.randf_range(-30, 30), "brass", 0)
		"blades":
			# a slanted display board, so the blades face the street instead of lying flat
			tm.box(Vector3(0, top + 0.13, cz - 0.02), Vector3(w * 0.72, 0.03, 0.52), "wood_dark", Vector3(20, 0, 0), false)
			tm.box(Vector3(0, top + 0.145, cz - 0.02), Vector3(w * 0.7, 0.012, 0.5), "cloth_crimson", Vector3(20, 0, 0), false)
			for sx in [-1, 1]:
				tm.box(Vector3(sx * w * 0.34, top + 0.09, cz - 0.17), Vector3(0.04, 0.18, 0.04), "wood_dark", Vector3.ZERO, false)
			for k in 5:
				var x := -w * 0.3 + k * w * 0.15
				if k % 2 == 0:
					_zoom(tm, Vector3(x, top + 0.155, cz + 0.05), kind, w)
					sword(tm, Vector3(x, top + 0.155, cz + 0.05), 0, Vector3(-70, 0, 0), rng.randf_range(0.42, 0.5), ["steel", "steel", "iron"][k % 3])
					tm.pop()
				else:
					_zoom(tm, Vector3(x, top + 0.10, cz + 0.2), kind, w)
					axe(tm, Vector3(x, top + 0.10, cz + 0.2), 0, Vector3(-70, 0, 0), 0.42)
					tm.pop()
			for sx in [-1, 1]:
				sword(tm, Vector3(sx * 0.95 - 0.25, 1.55, back + 0.03), 0, Vector3(0, 0, -40), 0.85)
				sword(tm, Vector3(sx * 0.95 + 0.25, 1.55, back + 0.035), 0, Vector3(0, 0, 40), 0.85)
				round_shield(tm, Vector3(sx * 0.95, 1.85, back + 0.06), 0, "boards_red", 0.25)
		"loot":
			_zoom(tm, Vector3(xs[0], top, cz), kind, w)
			sack(tm, Vector3(xs[0], top, cz), 20, "sackcloth", 0.75, true)
			tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.1, top, cz), kind, w)
			coin_heap(tm, Vector3(xs[1] + 0.1, top, cz), 0.16, rng)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, cz + 0.05), kind, w)
			_market().helm(tm, Vector3(0.0, top, cz + 0.05), 40, "iron", 1)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz), kind, w)
			gems(tm, Vector3(xs[3], top, cz), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz), kind, w)
			strongbox(tm, Vector3(xs[4], top, cz), -15, 0.9)
			tm.pop()
			_market().hides(tm, Vector3(-1.1, shelf, -0.8), rng, 2)
			coin_pouch(tm, Vector3(0.0, shelf, -0.8))
			sword(tm, Vector3(0.95, shelf + 0.02, -0.8), 90, Vector3(-90, 0, 0), 0.55, "steel")
		"relics":
			_zoom(tm, Vector3(xs[1], top, cz), kind, w)
			cushion_relic(tm, Vector3(xs[1], top, cz), "orb", rng)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz), kind, w)
			cushion_relic(tm, Vector3(xs[3], top, cz), "crown", rng)
			tm.pop()
			_zoom(tm, Vector3(xs[0] + 0.05, top, cz), kind, w)
			_market().skull(tm, Vector3(xs[0] + 0.05, top, cz), 20)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, cz + 0.2), kind, w)
			candle(tm, Vector3(0.0, top, cz + 0.2), 0.18)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz), kind, w)
			crystal_cluster(tm, Vector3(xs[4], top, cz), rng, 0.6, "relic")
			tm.pop()
			for x in [-1.1, 0.0, 1.1]:
				crystal_cluster(tm, Vector3(x, shelf, -0.82), rng, 0.45)
		"maps":
			_zoom(tm, Vector3(-0.4, top, cz), kind, w)
			open_book(tm, Vector3(-0.4, top, cz), 6, 1.0, "leather")
			tm.pop()
			_zoom(tm, Vector3(0.2, top + 0.035, cz), kind, w)
			dividers(tm, Vector3(0.2, top + 0.035, cz), 30)
			tm.pop()
			for k in 4:
				_zoom(tm, Vector3(xs[4] - 0.25, top + (k / 2) * 0.07, cz - 0.1 + (k % 2) * 0.09), kind, w)
				scroll(tm, Vector3(xs[4] - 0.25, top + (k / 2) * 0.07, cz - 0.1 + (k % 2) * 0.09), 90 + rng.randf_range(-6, 6), 0.42)
				tm.pop()
			_zoom(tm, Vector3(xs[0], top, cz), kind, w)
			basket(tm, Vector3(xs[0], top, cz), "scrolls", rng, 1.0)
			tm.pop()
			_market().chart(tm, Vector3(-0.8, 1.95, back), Vector2(0.9, 0.6), rng)
			_market().chart(tm, Vector3(0.85, 1.9, back), Vector2(0.7, 0.5), rng)
		"brews":
			for k in 9:
				var x := -w * 0.38 + k * w * 0.095
				if k % 3 == 1:
					_zoom(tm, Vector3(x, top, cz + rng.randf_range(-0.12, 0.12)), kind, w)
					bottle(tm, Vector3(x, top, cz + rng.randf_range(-0.12, 0.12)), ["glass_green", "glass_amber"][k % 2])
					tm.pop()
				else:
					_zoom(tm, Vector3(x, top, cz + rng.randf_range(-0.15, 0.15)), kind, w)
					flask(tm, Vector3(x, top, cz + rng.randf_range(-0.15, 0.15)), ["potion_red", "potion_green", "potion_blue"][k % 3], rng.randf_range(0.9, 1.3))
					tm.pop()
			alembic(tm, Vector3(0.0, shelf, -0.8), rng)
			for x in [-1.1, 1.1]:
				for k in 3:
					jar(tm, Vector3(x - 0.18 + k * 0.18, shelf, -0.82), ["clay", "glass_green", "stone_warm"][k], 0.7)
		"furs":
			_zoom(tm, Vector3(xs[1], top, cz), kind, w)
			_market().hides(tm, Vector3(xs[1], top, cz), rng, 4)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz), kind, w)
			_market().hides(tm, Vector3(xs[3], top, cz), rng, 3)
			tm.pop()
			for x in [-0.95, 0.95]:
				_market().hide(tm, Transform3D(Basis(), Vector3(x, 1.65, back)), 1.0, ["fur", "fur_dark", "fur_pale"][rng.randi() % 3], rng)
			antlers(tm, Vector3(0, 2.0, back), 0)
		"gems":
			_zoom(tm, Vector3(xs[1], top, cz), kind, w)
			gems(tm, Vector3(xs[1], top, cz), rng, 7)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz), kind, w)
			gems(tm, Vector3(xs[3], top, cz), rng, 6)
			tm.pop()
			_zoom(tm, Vector3(0, top, cz - 0.1), kind, w)
			balance_scale(tm, Vector3(0, top, cz - 0.1), 0.6)
			tm.pop()
			_zoom(tm, Vector3(xs[0], top, cz), kind, w)
			rough_ore(tm, Vector3(xs[0], top, cz), rng)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz), kind, w)
			crystal_cluster(tm, Vector3(xs[4], top, cz), rng, 0.6, "gem_green")
			tm.pop()
			for x in [-1.1, 0.0, 1.1]:
				rough_ore(tm, Vector3(x, shelf, -0.8), rng, ["gem_red", "gem_blue", "gem_violet"][rng.randi() % 3])
		"bolts":
			_zoom(tm, Vector3(-0.5, top, cz), kind, w)
			crossbow(tm, Vector3(-0.5, top, cz), 75)
			tm.pop()
			_zoom(tm, Vector3(0.4, top, cz + 0.05), kind, w)
			crossbow(tm, Vector3(0.4, top, cz + 0.05), 100)
			tm.pop()
			for x in [-0.95, 0.95]:
				bow(tm, Vector3(x, 1.75, back + 0.04), 0, Vector3(0, 0, 8.0 * signf(x)), 1.3, x > 0.0)
			quiver(tm, Vector3(0.0, 2.1, back), 0, rng)
			TownFurniture.barrel(tm, Vector3(w / 2 + 0.55, 0, 0.95))
			arrow_sheaf(tm, Vector3(w / 2 + 0.55, 0.6, 0.95), rng, 14)
		"charms":
			for k in 3:
				_zoom(tm, Vector3(-0.9 + k * 0.9, top, cz), kind, w)
				amulet_stand(tm, Vector3(-0.9 + k * 0.9, top, cz), rng)
				tm.pop()
			_zoom(tm, Vector3(xs[0], top, cz + 0.15), kind, w)
			candle(tm, Vector3(xs[0], top, cz + 0.15), 0.16)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz + 0.15), kind, w)
			candle(tm, Vector3(xs[4], top, cz + 0.15), 0.2)
			tm.pop()
			wreath(tm, Vector3(0, 1.95, back), 0, rng)
			for x in [-1.1, 1.1]:
				_market().skull(tm, Vector3(x, shelf, -0.82), 0, 0.9)
		"rations":
			for k in 3:
				_zoom(tm, Vector3(xs[0] + k * 0.16, top, cz), kind, w)
				loaf(tm, Vector3(xs[0] + k * 0.16, top, cz), 90 + rng.randf_range(-15, 15))
				tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.1, top, cz), kind, w)
			cheese(tm, Vector3(xs[1] + 0.1, top, cz), 0.15, true)
			tm.pop()
			_zoom(tm, Vector3(0.56, top, cz - 0.1), kind, w)
			basket(tm, Vector3(0.56, top, cz - 0.1), "apples", rng)
			tm.pop()
			_zoom(tm, Vector3(xs[3] + 0.1, top + 0.1, cz + 0.18), kind, w)
			tm.push(Transform3D(Basis.from_euler(Vector3(0, 0.5, PI * 0.5 - 0.06)), Vector3(xs[3] - 0.2, top + 0.10, cz + 0.20)))
			_market().ham(tm, Vector3.ZERO, 0.8, rng)
			tm.pop()
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz), kind, w)
			sack(tm, Vector3(xs[4], top, cz), 0, "sackcloth", 0.7)
			tm.pop()
			for x: float in [-1.45, -0.98]:
				_market().ham(tm, Vector3(x, 2.6, 0.2), 0.75 + 0.1 * absf(x), rng)
			sausages(tm, Vector3(0.75, 2.58, 0.22), Vector3(1.2, 2.58, 0.22), 6)
			sausages(tm, Vector3(1.2, 2.58, 0.22), Vector3(1.62, 2.58, 0.22), 5)
			# the pole they hang from, tied up under the awning
			tm.tube([Vector3(-w * 0.42, 2.62, 0.2), Vector3(0, 2.60, 0.2), Vector3(w * 0.42, 2.62, 0.2)], [0.022, 0.026, 0.022], "wood_dark", 6)
			for sx: float in [-1.0, 1.0]:
				tm.cyl(Vector3(sx * w * 0.38, 2.6, 0.2), 0.01, 0.40, "rope", 4, -1.0, false, false)
		"rope":
			_zoom(tm, Vector3(xs[0] + 0.1, top, cz), kind, w)
			rope_coil(tm, Vector3(xs[0] + 0.1, top, cz), 0.2)
			tm.pop()
			_zoom(tm, Vector3(xs[0] + 0.1, top + 0.12, cz), kind, w)
			rope_coil(tm, Vector3(xs[0] + 0.1, top + 0.12, cz), 0.18)
			tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.25, top, cz), kind, w)
			rope_coil(tm, Vector3(xs[1] + 0.25, top, cz), 0.17)
			tm.pop()
			_zoom(tm, Vector3(0.1, top + 0.03, cz + 0.2), kind, w)
			pickaxe(tm, Vector3(0.1, top + 0.03, cz + 0.2), 0, Vector3(-90, 0, 0))
			tm.pop()
			_zoom(tm, Vector3(xs[4] - 0.22, top, cz), kind, w)
			backpack(tm, Vector3(xs[4] - 0.22, top, cz), -20, rng)
			tm.pop()
			for x in [-0.95, 0.95]:
				hanging_coil(tm, Vector3(x, 2.0, back), 0.2)
		"cloth":
			for k in 4:
				_zoom(tm, Vector3(-w * 0.35, top + (k / 2) * 0.13, cz - 0.15 + (k % 2) * 0.15), kind, w)
				cloth_roll(tm, Vector3(-w * 0.35, top + (k / 2) * 0.13, cz - 0.15 + (k % 2) * 0.15), 0, ["cloth_red", "cloth_blue", "cloth_green", "cloth_purple"][k], 0.75)
				tm.pop()
			# (low in the middle: the keeper stands there)
			_zoom(tm, Vector3(-0.58, top, cz + 0.1), kind, w)
			folded_cloth(tm, Vector3(-0.58, top, cz + 0.1), 6, rng, 3)
			tm.pop()
			_zoom(tm, Vector3(xs[4] - 0.05, top, cz), kind, w)
			spools(tm, Vector3(xs[4] - 0.05, top, cz), rng, 5)
			tm.pop()
			for x in [-1.1, 0.0, 1.1]:
				folded_cloth(tm, Vector3(x, shelf, -0.82), 0, rng, 3)
		"shields":
			for k in 3:
				round_shield(tm, Vector3(-1.0 + k * 1.0, 1.85, back + 0.02), 0, ["boards_red", "boards_blue", "boards"][k], 0.32)
			_zoom(tm, Vector3(xs[0] + 0.1, top + 0.3, cz - 0.25), kind, w)
			heater_shield(tm, Vector3(xs[0] + 0.1, top + 0.3, cz - 0.25), 0, "cloth_blue", 0.75)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top + 0.05, cz), kind, w)
			round_shield(tm, Vector3(xs[3], top + 0.05, cz), 0, "boards_red", 0.3, -90)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top + 0.12, cz), kind, w)
			round_shield(tm, Vector3(xs[3], top + 0.12, cz), 30, "boards_blue", 0.28, -90)
			tm.pop()
			for sx in [-1, 1]:
				round_shield(tm, Vector3(sx * (w / 2 + 0.05), 0.38, 1.4), sx * 75.0, ["boards", "boards_red"][(sx + 1) / 2], 0.35, -12)


## What stands on a vault pedestal: each one a different find, on a stand of its own.
static func pedestal_relic(tm: TownMesh, p: Vector3, n: int, rng: RandomNumberGenerator) -> void:
	match n % 6:
		0: cushion_relic(tm, p, "orb", rng)
		1:
			tm.cyl(p, 0.16, 0.04, "wood_dark", 12)
			crystal_cluster(tm, p + Vector3(0, 0.03, 0), rng, 1.1, "crystal")
		2: cushion_relic(tm, p, "crown", rng)
		3:
			tm.cyl(p, 0.16, 0.04, "wood_dark", 12)
			skull(tm, p + Vector3(0, 0.04, 0), rng.randf_range(-30, 30), 1.2)
			candle(tm, p + Vector3(0.16, 0.04, 0.1), 0.12)
		4:
			tm.cyl(p, 0.17, 0.05, "wood_dark", 12)
			goblet(tm, p + Vector3(0, 0.05, 0), "gold")
			coin_heap(tm, p + Vector3(0.02, 0.04, 0.02), 0.13, rng)
		5:
			tm.cyl(p, 0.16, 0.04, "wood_dark", 12)
			crystal_cluster(tm, p + Vector3(0, 0.03, 0), rng, 1.0, "relic")


## The rest of a stall's stock, round the pieces stall_wares sets out: a cloth
## over the counter, a row in front and one behind, things hung under the
## awning and stood beside the stall. Counter top 1.08 m, z 0.5 to 1.4.
static func stall_stock(tm: TownMesh, kind: String, w: float, rng: RandomNumberGenerator) -> void:
	var top := 1.085
	var f := 1.24                      # front row
	var b := 0.64                      # back row
	var back := -0.94
	var side := Vector3(-w / 2 - 0.55, 0, 1.1)
	var cloth: Array = COUNTER_CLOTHS.get(kind, [])
	if not cloth.is_empty():
		_market().runner(tm, w * 0.5 * float(cloth[2]), cloth[0], cloth[1], w * 0.5 * float(cloth[3]), w)
	match kind:
		"plate":
			for x: float in [-0.36, 0.98]:
				_zoom(tm, Vector3(x, top, f - 0.02), kind, w)
				_market().helm(tm, Vector3(x, top, f - 0.02), rng.randf_range(-25, 25), ["steel", "brass"][int(x > 0.0)], 2)
				tm.pop()
			for x: float in [-0.25, 0.1]:
				_zoom(tm, Vector3(x, top + 0.012, f + 0.03), kind, w)
				horseshoe(tm, Vector3(x, top + 0.012, f + 0.03), 0, Vector3(-90, rng.randf_range(-30, 30), 0))
				tm.pop()
			round_shield(tm, Vector3(-w * 0.28, 0.36, 1.5), 0, "boards_blue", 0.34, -12)
			heater_shield(tm, Vector3(w * 0.28, 0.42, 1.46), 0, "cloth_gold", 0.8)
			_market().hauberk(tm, Vector3(0.1, 2.05, back))
			spear_bundle(tm, side, rng, 6)
		"blades":
			for k in 4:
				sword(tm, Vector3(-0.45 + k * 0.3, 1.34, back + 0.03), 0, Vector3.ZERO, 0.75 - 0.05 * (k % 2), ["steel", "iron"][k % 2])
			for k in 3:
				_zoom(tm, Vector3(w * 0.26 + k * 0.2, top + 0.03, f), kind, w)
				hammer(tm, Vector3(w * 0.26 + k * 0.2, top + 0.03, f), 0, Vector3(-90, 0, 0), 0.36)
				tm.pop()
			for k in 4:
				_zoom(tm, Vector3(-w * 0.43 + k * 0.09, top + 0.02, f + 0.05), kind, w)
				sword(tm, Vector3(-w * 0.43 + k * 0.09, top + 0.02, f + 0.05), 0, Vector3(-90, 0, 0), 0.32)
				tm.pop()
			spear_bundle(tm, side, rng, 7)
			round_shield(tm, Vector3(w * 0.3, 0.36, 1.5), 0, "boards_red", 0.34, -12)
		"loot":
			_zoom(tm, Vector3(-w * 0.42, top, f), kind, w)
			boots(tm, Vector3(-w * 0.42, top, f), 20)
			tm.pop()
			_zoom(tm, Vector3(0.28, top, f), kind, w)
			goblet(tm, Vector3(0.28, top, f), "gold")
			tm.pop()
			_zoom(tm, Vector3(0.4, top, f - 0.12), kind, w)
			goblet(tm, Vector3(0.4, top, f - 0.12), "brass")
			tm.pop()
			_zoom(tm, Vector3(0.1, top, f - 0.02), kind, w)
			coins(tm, Vector3(0.1, top, f - 0.02), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(w * 0.1, top, b), kind, w)
			book_stack(tm, Vector3(w * 0.1, top, b), rng, 4)
			tm.pop()
			_zoom(tm, Vector3(w * 0.36, top, f), kind, w)
			_market().skull(tm, Vector3(w * 0.36, top, f), -20, 0.9)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.2, top, b), kind, w)
			amulet_stand(tm, Vector3(-w * 0.2, top, b), rng)
			tm.pop()
			_zoom(tm, Vector3(w * 0.28, top, f - 0.05), kind, w)
			tankard(tm, Vector3(w * 0.28, top, f - 0.05), 40)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.34, top + 0.03, f), kind, w)
			scroll(tm, Vector3(-w * 0.34, top + 0.03, f), 80, 0.36)
			tm.pop()
			heater_shield(tm, Vector3(0.0, 1.95, back + 0.02), 0, "cloth_purple", 0.8)
			spear_bundle(tm, side, rng, 4)
		"relics":
			_zoom(tm, Vector3(-0.46, top, b), kind, w)
			cushion_relic(tm, Vector3(-0.46, top, b), "orb", rng)
			tm.pop()
			_zoom(tm, Vector3(-0.42, top, f), kind, w)
			open_book(tm, Vector3(-0.42, top, f), 12, 0.8, "leather_dark")
			tm.pop()
			for x: float in [-w * 0.38, w * 0.3, 0.3]:
				_zoom(tm, Vector3(x, top, f), kind, w)
				candle(tm, Vector3(x, top, f), rng.randf_range(0.1, 0.24))
				tm.pop()
			_zoom(tm, Vector3(w * 0.13, top, b), kind, w)
			amulet_stand(tm, Vector3(w * 0.13, top, b), rng)
			tm.pop()
			_zoom(tm, Vector3(0.48, top, f - 0.05), kind, w)
			goblet(tm, Vector3(0.48, top, f - 0.05), "gold")
			tm.pop()
			_zoom(tm, Vector3(w * 0.4, top, f), kind, w)
			goblet(tm, Vector3(w * 0.4, top, f), "brass")
			tm.pop()
			_market().pole(tm, Vector3(-w * 0.5 - 0.32, 2.445, 0.78), Vector3(w * 0.5 + 0.34, 2.45, 0.82), 0.034, 0.028, rng, "timber", 0.4)
			for sx: float in [-1.0, 1.0]:
				_market().lash(tm, Vector3(sx * (w * 0.5 + 0.18), 2.43, 0.8), Vector3.RIGHT, 0.042, rng, 3)
				censer(tm, Vector3(sx * 1.15, 2.45, 0.8))
			_market().chart(tm, Vector3(0.0, 1.95, back), Vector2(0.8, 0.55), rng)
		"maps":
			for k in 7:
				_zoom(tm, Vector3(-w * 0.2 + k * 0.1, top + 0.03, b + rng.randf_range(-0.02, 0.02)), kind, w)
				scroll(tm, Vector3(-w * 0.2 + k * 0.1, top + 0.03, b + rng.randf_range(-0.02, 0.02)), rng.randf_range(-8, 8), rng.randf_range(0.26, 0.4), Vector3.ZERO, ["cloth_red", "cloth_blue", "cloth_gold"][k % 3])
				tm.pop()
			_zoom(tm, Vector3(w * 0.17, top, f - 0.1), kind, w)
			book_stack(tm, Vector3(w * 0.17, top, f - 0.1), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, f + 0.05), kind, w)
			inkwell(tm, Vector3(0.0, top, f + 0.05), 0)
			tm.pop()
			_zoom(tm, Vector3(0.0, top + 0.05, f + 0.05), kind, w)
			quill(tm, Vector3(0.0, top + 0.05, f + 0.05), 30)
			tm.pop()
			_market().chart(tm, Vector3(0.05, 2.0, back), Vector2(0.55, 0.42), rng)
			for x: float in [-1.1, 0.0, 1.1]:
				for k in 3:
					scroll(tm, Vector3(x - 0.14 + k * 0.14, 1.57, -0.82), rng.randf_range(-6, 6), 0.3)
			basket(tm, side, "scrolls", rng, 1.5)
		"brews":
			for k in 8:
				_zoom(tm, Vector3(-w * 0.4 + k * w * 0.115, top, b - 0.05), kind, w)
				bottle(tm, Vector3(-w * 0.4 + k * w * 0.115, top, b - 0.05), ["glass_green", "glass_amber", "glass_dark"][k % 3], rng.randf_range(0.85, 1.25))
				tm.pop()
			for k in 4:
				_zoom(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f + 0.04), kind, w)
				flask(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f + 0.04), ["potion_blue", "potion_green", "potion_red"][k % 3], rng.randf_range(0.6, 0.8))
				tm.pop()
			_zoom(tm, Vector3(w * 0.42, top, f), kind, w)
			mortar(tm, Vector3(w * 0.42, top, f))
			tm.pop()
			braid_pole(tm, w)
			for x: float in [-0.40, -0.31, -0.21, 0.21, 0.31, 0.40]:      # none before the keeper's face
				herb_braid(tm, Vector3(x * w, 2.5, 0.9), rng, absf(x) > 0.25 and absf(x) < 0.35)
			cooking_pot(tm, side, "brew_green")
		"furs":
			for k in 3:
				_market().hide(tm, Transform3D(Basis(), Vector3(-w * 0.3 + k * w * 0.3, 0.68, 1.36)), 0.85, ["fur_pale", "fur", "fur_dark"][k], rng)
			for k in 2:
				hat_on_peg(tm, Vector3(-0.35 + k * 0.7, 1.95, back), 0, "fur")
			_zoom(tm, Vector3(0.0, top, f - 0.05), kind, w)
			boots(tm, Vector3(0.0, top, f - 0.05), -10)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.42, top, 0.95), kind, w)
			boots(tm, Vector3(-w * 0.42, top, 0.95), 25)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, b + 0.05), kind, w)
			_market().hides(tm, Vector3(0.0, top, b + 0.05), rng, 2)
			tm.pop()
			for x: float in [-1.1, 0.0, 1.1]:
				_market().hides(tm, Vector3(x, 1.53, -0.82), rng, 2)
			_market().hides(tm, side + Vector3(0, 0.02, 0), rng, 6)
		"gems":
			for k in 4:
				_zoom(tm, Vector3(-w * 0.34 + k * w * 0.2, top, [f, b][k % 2]), kind, w)
				gems(tm, Vector3(-w * 0.34 + k * w * 0.2, top, [f, b][k % 2]), rng, 6)
				tm.pop()
			for k in 3:
				_zoom(tm, Vector3(-w * 0.2 + k * w * 0.24, top, b), kind, w)
				crystal_cluster(tm, Vector3(-w * 0.2 + k * w * 0.24, top, b), rng, rng.randf_range(0.5, 0.8), ["gem_blue", "gem_violet", "gem_red"][k])
				tm.pop()
			_zoom(tm, Vector3(0.25, top, f), kind, w)
			coins(tm, Vector3(0.25, top, f), rng, 4)
			tm.pop()
			_zoom(tm, Vector3(w * 0.42, top, f), kind, w)
			candle(tm, Vector3(w * 0.42, top, f), 0.16)
			tm.pop()
			for x: float in [-0.85, 0.0, 0.85]:
				crystal_cluster(tm, Vector3(x, 1.53, -0.82), rng, 0.6, ["gem_violet", "crystal", "gem_green"][rng.randi() % 3])
			rough_ore(tm, side, rng, "gem_violet")
			rough_ore(tm, side + Vector3(0.1, 0, 0.35), rng, "gem_blue")
		"bolts":
			for x: float in [-0.55, 0.5]:
				quiver(tm, Vector3(x, 2.1, back), 0, rng)
			for k in 12:
				arrow(tm, on_cloth(kind, w, Vector3(-w * 0.42 + rng.randf_range(0, 0.06), top + 0.02 + (k % 3) * 0.014, f - 0.09 + k * 0.017)), Vector3(1, 0, rng.randf_range(-0.04, 0.04)), 0.7, ["feather", "cloth_red"][int(k > 5)])
			for k in 8:
				arrow(tm, on_cloth(kind, w, Vector3(w * 0.22 + rng.randf_range(0, 0.04), top + 0.02, f - 0.1 + k * 0.022)), Vector3(1, 0, rng.randf_range(-0.05, 0.05)), 0.4)
			_zoom(tm, Vector3(0.0, top, b), kind, w)
			spools(tm, Vector3(0.0, top, b), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(w * 0.36, top, b + 0.05), kind, w)
			rope_coil(tm, Vector3(w * 0.36, top, b + 0.05), 0.12, 3)
			tm.pop()
			bow(tm, Vector3(side.x + 0.25, 0.78, 1.36), 0, Vector3(-8, 0, 6), 1.45, true)
		"charms":
			braid_pole(tm, w)
			for x: float in [-0.40, -0.31, -0.22, 0.22, 0.31, 0.40]:
				herb_braid(tm, Vector3(x * w, 2.5, 0.9), rng, x == -0.31)
			for k in 4:
				_zoom(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f), kind, w)
				flask(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f), ["potion_blue", "potion_red"][k % 2], 0.7)
				tm.pop()
			for k in 3:
				_zoom(tm, Vector3(-w * 0.22 + k * w * 0.2, top, b - 0.04), kind, w)
				crystal_cluster(tm, Vector3(-w * 0.22 + k * w * 0.2, top, b - 0.04), rng, 0.45, ["relic", "crystal", "gem_green"][k])
				tm.pop()
			for x: float in [-0.75, 0.75]:
				wreath(tm, Vector3(x, 2.0, back), 0, rng)
			_market().skull(tm, Vector3(0.0, 1.53, -0.82), 10, 0.8)
			candle_stand(tm, side, 1.2)
		"rations":
			for k in 4:
				_zoom(tm, Vector3(-w * 0.4 + k * 0.23, top, b), kind, w)
				round_loaf(tm, Vector3(-w * 0.4 + k * 0.23, top, b), rng.randf_range(0.8, 1.0))
				tm.pop()
			for k in 3:
				_zoom(tm, Vector3(-w * 0.16 + k * 0.3, top, f), kind, w)
				pie(tm, Vector3(-w * 0.16 + k * 0.3, top, f), ["apple", "cherry", "apple"][k])
				tm.pop()
			for k in 2:
				_zoom(tm, Vector3(w * 0.14, top + k * 0.09, b + 0.02), kind, w)
				cheese(tm, Vector3(w * 0.14, top + k * 0.09, b + 0.02), 0.17 - k * 0.03)
				tm.pop()
			for k in 5:
				_zoom(tm, Vector3(w * 0.22 + k * 0.14, top, b - 0.02), kind, w)
				jar(tm, Vector3(w * 0.22 + k * 0.14, top, b - 0.02), ["clay", "glass_amber"][k % 2], 0.8)
				tm.pop()
			for x: float in [-1.1, 0.0, 1.1]:
				for k in 3:
					round_loaf(tm, Vector3(x - 0.18 + k * 0.18, 1.53, -0.82), 0.75)
			braid_pole(tm, w)
			for x: float in [-w * 0.36, w * 0.36]:
				herb_braid(tm, Vector3(x, 2.5, 0.9), rng, true)
			basket(tm, side, "apples", rng, 1.6)
			sack(tm, side + Vector3(-0.1, 0, 0.6), 30, "sackcloth", 0.9, true)
		"rope":
			for x: float in [-0.45, 0.0, 0.45]:
				hanging_coil(tm, Vector3(x, 2.1, back), 0.17)
			for x: float in [-1.1, 0.0, 1.1]:
				bedroll(tm, Vector3(x, 1.62, -0.82), 0, ["cloth_blue", "cloth_green", "cloth_red"][rng.randi() % 3])
			_zoom(tm, Vector3(w * 0.27, top, f - 0.04), kind, w)
			boots(tm, Vector3(w * 0.27, top, f - 0.04), 15)
			tm.pop()
			_zoom(tm, Vector3(w * 0.16, top, b + 0.05), kind, w)
			rope_coil(tm, Vector3(w * 0.16, top, b + 0.05), 0.15, 3)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.1, top, b), kind, w)
			rope_coil(tm, Vector3(-w * 0.1, top, b), 0.13, 5)
			tm.pop()
			_zoom(tm, Vector3(w * 0.1, top + 0.02, f), kind, w)
			tongs(tm, Vector3(w * 0.1, top + 0.02, f), 0, Vector3(-90, 0, 0))
			tm.pop()
			for k in 2:
				pickaxe(tm, side + Vector3(0.3, 0.02, -0.3 + k * 0.3), 90, Vector3(12, 0, 0))
			bucket(tm, side + Vector3(-0.1, 0, 0.4), false)
		"cloth":
			for k in 6:
				_zoom(tm, Vector3(0.84 + (k % 3) * 0.02, top + (k / 3) * 0.13, b - 0.02 + (k % 3) * 0.14), kind, w)
				cloth_roll(tm, Vector3(0.84 + (k % 3) * 0.02, top + (k / 3) * 0.13, b - 0.02 + (k % 3) * 0.14), 0, ["cloth_rose", "cloth_teal", "cloth_gold", "cloth_orange", "cloth_crimson", "cloth_sky"][k], 0.5)
				tm.pop()
			for x: float in [-0.85, 0.0, 0.85]:
				cloak_on_peg(tm, Vector3(x, 2.1, back), 0, ["cloth_crimson", "cloth_green", "cloth_blue"][rng.randi() % 3])
			_zoom(tm, Vector3(w * 0.38, top, b + 0.05), kind, w)
			folded_cloth(tm, Vector3(w * 0.38, top, b + 0.05), -8, rng, 6)
			tm.pop()
			_zoom(tm, Vector3(w * 0.22, top + 0.01, f + 0.05), kind, w)
			scissors(tm, Vector3(w * 0.22, top + 0.01, f + 0.05), 20)
			tm.pop()
			hat_on_peg(tm, Vector3(0.45, 2.15, back), 0)
			basket(tm, side, "yarn", rng, 1.6)
		"shields":
			for k in 2:
				_zoom(tm, Vector3(-0.48 + k * 0.94, top, f - 0.1), kind, w)
				_market().helm(tm, Vector3(-0.48 + k * 0.94, top, f - 0.1), rng.randf_range(-30, 30), ["iron", "steel"][k], 0)
				tm.pop()
			for k in 2:
				round_shield(tm, Vector3(-0.4 + k * 0.85, 0.36, 1.5), 0, ["boards_blue", "boards"][k], 0.34, -12)
			_zoom(tm, Vector3(w * 0.42, top + 0.3, 0.68), kind, w)
			heater_shield(tm, Vector3(w * 0.42, top + 0.3, 0.68), 0, "cloth_green", 0.75)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.17, top + 0.3, 0.72), kind, w)
			heater_shield(tm, Vector3(-w * 0.17, top + 0.3, 0.72), 0, "cloth_crimson", 0.75)
			tm.pop()
