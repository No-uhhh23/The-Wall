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


# ---------------------------------------------------------------- food and drink

static func tankard(tm: TownMesh, p: Vector3, yaw: float = 0.0, mat := "wood") -> void:
	_at(tm, p, yaw)
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.065, 0), Vector2(0.07, 0.03), Vector2(0.062, 0.15), Vector2(0.066, 0.17), Vector2(0, 0.17)], 10, mat)
	for y in [0.035, 0.13]:
		tm.cyl(Vector3(0, y, 0), 0.071, 0.012, "iron", 10, -1.0, false, false)
	tm.tube(_arc(Vector3(0.075, 0.09, 0), 0.045, -PI / 2, PI / 2, 6), _radii(7, 0.011, 0.011), mat, 5)
	tm.blob(Vector3(0, 0.165, 0), Vector3(0.058, 0.018, 0.058), "cloth_bed", 7, 3)   # froth
	tm.pop()


static func goblet(tm: TownMesh, p: Vector3, mat := "brass") -> void:
	J.turned(tm, p, [Vector2(0, 0), Vector2(0.044, 0), Vector2(0.045, 0.005), Vector2(0.026, 0.013), Vector2(0.01, 0.026), Vector2(0.009, 0.045), Vector2(0.016, 0.054), Vector2(0.009, 0.063), Vector2(0.012, 0.082), Vector2(0.034, 0.093), Vector2(0.047, 0.113), Vector2(0.049, 0.14), Vector2(0.046, 0.162), Vector2(0.041, 0.161), Vector2(0.042, 0.135), Vector2(0, 0.105)], 14, mat)


static func bottle(tm: TownMesh, p: Vector3, mat := "glass_green", tall := 1.0) -> void:
	var s := tall
	tm.lathe(p, [Vector2(0, 0), Vector2(0.055, 0), Vector2(0.058, 0.18 * s), Vector2(0.045, 0.23 * s), Vector2(0.018, 0.27 * s), Vector2(0.016, 0.33 * s), Vector2(0, 0.33 * s)], 9, mat)
	tm.cyl(p + Vector3(0, 0.33 * s, 0), 0.014, 0.025, "wood", 5)


## Round-bellied flask (potions, brews).
static func flask(tm: TownMesh, p: Vector3, mat := "potion_red", s := 1.0) -> void:
	tm.blob(p + Vector3(0, 0.07 * s, 0), Vector3(0.07, 0.07, 0.07) * s, mat, 14, 8)
	tm.cyl(p + Vector3(0, 0.12 * s, 0), 0.018 * s, 0.07 * s, "glass_clear", 6)
	tm.cyl(p + Vector3(0, 0.185 * s, 0), 0.02 * s, 0.03 * s, "wood", 5)


## A small storage jar, thrown by hand: three forms, none quite like its
## neighbour, with a rolled lip, turning lines and a tied cloth over the mouth.
static func jar(tm: TownMesh, p: Vector3, mat := "clay", s := 1.0, cloth_lid := true) -> void:
	var at := tm.xf * p
	var who := absi(hash(Vector3i((at * 50.0).round())))
	var fat := (0.9 + 0.2 * float(who % 17) / 16.0) * s
	var tall := (0.92 + 0.18 * float((who / 17) % 13) / 12.0) * s
	var form: Array = [
		[[0.062, 0], [0.07, 0.006], [0.074, 0.022], [0.097, 0.075], [0.102, 0.11], [0.095, 0.15], [0.078, 0.183], [0.058, 0.2], [0.056, 0.215], [0.068, 0.228], [0.069, 0.237], [0.058, 0.241]],
		[[0.07, 0], [0.079, 0.007], [0.083, 0.03], [0.086, 0.09], [0.084, 0.1], [0.087, 0.11], [0.085, 0.17], [0.072, 0.197], [0.065, 0.208], [0.075, 0.224], [0.074, 0.235], [0.063, 0.239]],
		[[0.05, 0], [0.057, 0.006], [0.056, 0.02], [0.073, 0.06], [0.098, 0.125], [0.104, 0.155], [0.094, 0.185], [0.066, 0.205], [0.06, 0.216], [0.07, 0.229], [0.07, 0.238], [0.058, 0.242]]][who % 3]
	var pts: Array = [Vector2.ZERO]
	for q: Array in form:
		pts.append(Vector2(q[0] * fat, q[1] * tall))
	var lip: float = form[-2][0] * fat
	var top: float = form[-1][1] * tall
	if not cloth_lid:     # open: you look down into it
		pts.append(Vector2(lip * 0.72, top - 0.03 * s))
		pts.append(Vector2(0, top - 0.06 * s))
	else:
		pts.append(Vector2(0, top))
	tm.lathe(p, pts, 12, mat)
	if cloth_lid:
		var cloth: String = ["cloth_cream", "cloth_cream", "cloth_red"][(who / 5) % 3]
		# pulled over the mouth, gathered by the string, its hem standing out
		tm.lathe(p + Vector3(0, top, 0), [Vector2(0, 0.016 * s), Vector2(lip * 0.6, 0.014 * s), Vector2(lip * 1.02, 0.004 * s), Vector2(lip * 1.08, -0.008 * s),
				Vector2(lip * 0.93, -0.024 * s), Vector2(lip * 1.2, -0.041 * s), Vector2(lip * 1.26, -0.05 * s)], 12, cloth)
		var ring: Array = []
		var thick: Array = []
		for k in 9:
			var a := TAU * k / 8.0
			ring.append(p + Vector3(cos(a) * lip * 0.96, top - 0.024 * s, sin(a) * lip * 0.96))
			thick.append(0.0045 * s)
		tm.tube(ring, thick, "straw", 4)


static func loaf(tm: TownMesh, p: Vector3, yaw: float = 0.0, s := 1.0) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "loaf", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		# risen and burst along three slashes, the crust curling back from each
		J.sheet(t, 20, 26, "bread", Vector3.UP, Vector2(0.4, 0.4), func(u: float, v: float) -> Vector3:
			var z := -0.16 * cos(v * PI)
			var fat := pow(maxf(sin(v * PI), 0.0), 0.62)
			var a := u * TAU - PI * 0.5
			var top := maxf(sin(a), 0.0)
			var burst := 0.0
			for k in 3:
				burst += exp(-pow((z - (k - 1) * 0.078 + cos(a) * 0.03) / 0.022, 2.0))
			return Vector3(cos(a) * 0.09 * fat, 0.05 + sin(a) * (0.068 if sin(a) > 0.0 else 0.05) * fat * (1.0 + 0.13 * burst * top), z))
		for k in 3:
			var z := (k - 1) * 0.078
			t.tube([Vector3(-0.058, 0.099, z + 0.012), Vector3(0, 0.127, z - 0.006), Vector3(0.058, 0.099, z - 0.03)], [0.004, 0.011, 0.004], "crust", 6))
	tm.pop()


static func round_loaf(tm: TownMesh, p: Vector3, s := 1.0) -> void:
	J.stamp(tm, "round_loaf", Transform3D(Basis.from_scale(Vector3.ONE * s), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, TownMesh._round_off([Vector2(0, 0), Vector2(0.08, 0.0), Vector2(0.108, 0.02), Vector2(0.118, 0.05), Vector2(0.108, 0.083), Vector2(0.078, 0.111), Vector2(0.04, 0.125), Vector2(0, 0.129)]), 26, "bread")
		for k in 2:      # a cross cut in the top before it went in
			var d := Vector3(1, 0, 0) if k == 0 else Vector3(0, 0, 1)
			t.tube([d * -0.085 + Vector3(0, 0.104, 0), d * -0.04 + Vector3(0, 0.125, 0), Vector3(0, 0.13, 0), d * 0.04 + Vector3(0, 0.125, 0), d * 0.085 + Vector3(0, 0.104, 0)], [0.003, 0.009, 0.01, 0.009, 0.003], "crust", 6))


static func pie(tm: TownMesh, p: Vector3, filling := "apple") -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.15, 0.05), Vector2(0.16, 0.055), Vector2(0, 0.05)], 12, "crust")
	tm.blob(p + Vector3(0, 0.055, 0), Vector3(0.13, 0.025, 0.13), "bread", 10, 3)
	for k in 4:
		var a := TAU * k / 4.0
		tm.blob(p + Vector3(cos(a) * 0.05, 0.08, sin(a) * 0.05), Vector3(0.012, 0.008, 0.03), filling, 4, 2)


static func cheese(tm: TownMesh, p: Vector3, r := 0.16, cut := false) -> void:
	J.turned(tm, p, [Vector2(0, 0), Vector2(r * 0.92, 0), Vector2(r * 0.98, r * 0.06), Vector2(r, r * 0.25), Vector2(r * 0.98, r * 0.44), Vector2(r * 0.92, r * 0.5), Vector2(0, r * 0.49)], 24, "cheese")
	if cut:      # and a wedge of it lying beside
		J.slab(tm, PackedVector2Array([Vector2(p.x + r * 1.15, p.z - r * 0.3), Vector2(p.x + r * 1.9, p.z - r * 0.42), Vector2(p.x + r * 1.98, p.z - r * 0.1), Vector2(p.x + r * 1.92, p.z + r * 0.2)]), p.y, p.y + r * 0.48, "cheese", 3, 0.004)


static func apple(tm: TownMesh, p: Vector3, mat := "apple") -> void:
	J.stamp(tm, "apple/" + mat, Transform3D(Basis(Vector3.UP, p.x * 40.0), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 16, 12, mat, Vector3.LEFT, Vector2(0.2, 0.1), func(u: float, v: float) -> Vector3:      # five shoulders, a hollow for the stalk
			var a := u * TAU
			var e := lerpf(-PI * 0.5, PI * 0.5, v)
			var five := 1.0 + 0.045 * cos(a * 5.0) * absf(sin(e))
			var w := 0.041 * pow(maxf(cos(e), 0.0), 0.8) * (1.0 + 0.1 * sin(e)) * five
			return Vector3(cos(a) * w, 0.036 + 0.036 * sin(e) - 0.014 * pow(v, 18.0) + 0.004 * pow(1.0 - v, 18.0) + 0.003 * cos(a), sin(a) * w))
		t.tube([Vector3(0, 0.058, 0), Vector3(0.004, 0.085, 0.002)], [0.003, 0.0035], "wood_dark", 4))


static func plate(tm: TownMesh, p: Vector3, food: String, rng: RandomNumberGenerator) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.1, 0), Vector2(0.15, 0.02), Vector2(0.155, 0.025), Vector2(0, 0.012)], 12, "clay")
	var q := p + Vector3(0, 0.015, 0)
	match food:
		"bread":
			loaf(tm, q, rng.randf_range(0, 180), 0.7)
		"cheese":
			cheese(tm, q, 0.08)
		"meat":
			ham_leg(tm, q + Vector3(0, 0.03, 0), rng.randf_range(0, 360), 0.45)
		_:
			for k in 3:
				apple(tm, q + Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.06, 0.06)), ["apple", "apple_green"][k % 2])


## A roast leg (lying), or a smoked ham when hung (see hanging_ham).
static func ham_leg(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	_at(tm, p, yaw)
	tm.blob(Vector3(0, 0, 0), Vector3(0.18, 0.12, 0.13) * s, "meat", 16, 10)
	tm.tube([Vector3(0.14 * s, 0, 0), Vector3(0.28 * s, 0.02 * s, 0), Vector3(0.34 * s, 0.03 * s, 0)], [0.04 * s, 0.025 * s, 0.02 * s], "bone", 6)
	tm.blob(Vector3(0.35 * s, 0.03 * s, 0), Vector3(0.03, 0.03, 0.03) * s, "bone", 6, 3)
	tm.pop()


static func hanging_ham(tm: TownMesh, top: Vector3, s := 1.0) -> void:
	tm.cyl(top + Vector3(0, -0.2, 0), 0.006, 0.2, "rope", 3, -1.0, false, false)
	tm.tube([top + Vector3(0, -0.2, 0), top + Vector3(0, -0.3 * s, 0)], [0.022 * s, 0.03 * s], "bone", 6)
	tm.lathe(top + Vector3(0, -0.75 * s, 0), [Vector2(0, 0), Vector2(0.1 * s, 0.03 * s), Vector2(0.15 * s, 0.18 * s), Vector2(0.12 * s, 0.35 * s), Vector2(0.05 * s, 0.46 * s), Vector2(0, 0.46 * s)], 16, "meat")


static func sausages(tm: TownMesh, a: Vector3, b: Vector3, n: int = 6) -> void:
	## A string of links sagging between two hooks.
	for i in n:
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		var p0 := a.lerp(b, t0) + Vector3(0, -sin(t0 * PI) * 0.25, 0)
		var p1 := a.lerp(b, t1) + Vector3(0, -sin(t1 * PI) * 0.25, 0)
		var mid := (p0 + p1) / 2 + Vector3(0, -0.04, 0)
		tm.tube([p0, p0.lerp(p1, 0.12) - Vector3(0, 0.022, 0), mid, p0.lerp(p1, 0.88) - Vector3(0, 0.022, 0), p1], [0.006, 0.024, 0.029, 0.024, 0.006], "meat", 6)


static func keg_tap(tm: TownMesh, p: Vector3, yaw: float) -> void:
	## A barrel lying on a cradle with a brass tap: behind a bar.
	_at(tm, p, yaw)
	for sx in [-0.28, 0.28]:
		tm.box(Vector3(sx, 0.12, 0), Vector3(0.08, 0.24, 0.6), "wood_dark", Vector3.ZERO, false)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0.46, -0.42)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.27, 0), Vector2(0.32, 0.42), Vector2(0.27, 0.84), Vector2(0, 0.84)], 12, "wood")
	for y in [0.12, 0.72]:
		tm.cyl(Vector3(0, y, 0), 0.3, 0.035, "iron", 12, -1.0, false, false)
	tm.pop()
	tm.tube([Vector3(0, 0.38, 0.42), Vector3(0, 0.38, 0.52), Vector3(0, 0.33, 0.56)], [0.02, 0.018, 0.015], "brass", 6)
	tm.cyl(Vector3(0, 0.42, 0.5), 0.012, 0.07, "brass", 5)
	tm.pop()


static func lute(tm: TownMesh, p: Vector3, yaw: float, lean := 15.0) -> void:
	## Leaning on a wall, foot at p.
	_at(tm, p, yaw, Vector3(-lean, 0, 0))
	_flat(tm, Vector3(0, 0.22, 0), Vector3.ZERO, 0.45)
	tm.blob(Vector3.ZERO, Vector3(0.18, 0.22, 0.18), "wood", 10, 6)
	tm.pop()
	tm.cyl(Vector3(0, 0.26, 0.085), 0.05, 0.005, "wood_dark", 10)
	tm.box(Vector3(0, 0.62, 0.04), Vector3(0.05, 0.42, 0.03), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.86, 0.0), Vector3(0.06, 0.12, 0.03), "wood_dark", Vector3(-35, 0, 0), false)
	tm.pop()


static func dice_game(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.05, 0.11), Vector2(0, 0.11)], 8, "leather")
	for k in 3:
		tm.box(p + Vector3(0.1 + k * 0.035, 0.012, rng.randf_range(-0.05, 0.05)), Vector3(0.022, 0.022, 0.022), "bone", Vector3(0, rng.randf_range(0, 90), 0), false)
	coins(tm, p + Vector3(-0.12, 0, 0.04), rng, 2)


# ---------------------------------------------------------------- baskets, sacks, kitchen

static func basket(tm: TownMesh, p: Vector3, contents: String, rng: RandomNumberGenerator, s := 1.0) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.16 * s, 0), Vector2(0.21 * s, 0.13 * s), Vector2(0.22 * s, 0.15 * s), Vector2(0.18 * s, 0.14 * s), Vector2(0, 0.08 * s)], 12, "wicker")
	tm.tube(_arc(p + Vector3(0, 0.14 * s, 0), 0.2 * s, 0.1, PI - 0.1, 8), _radii(9, 0.012 * s, 0.012 * s), "wicker", 5)
	var top := p + Vector3(0, 0.12 * s, 0)
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf()
		var r := (0.05 + 0.08 * (k % 2)) * s
		var q := top + Vector3(cos(a) * r, 0, sin(a) * r)
		match contents:
			"apples": apple(tm, q, ["apple", "apple", "apple_green"][k % 3])
			"bread": tm.blob(q + Vector3(0, 0.02, 0), Vector3(0.05, 0.04, 0.05) * s, "bread", 7, 4)
			"eggs": tm.blob(q + Vector3(0, 0.025, 0), Vector3(0.022, 0.03, 0.022), "bone", 6, 4)
			"herbs": tm.herb("bush", q, 0.18 * s, a)
			"mushrooms":
				tm.cyl(q, 0.012, 0.035, "mushroom_stem", 5)
				tm.blob(q + Vector3(0, 0.04, 0), Vector3(0.035, 0.018, 0.035), "mushroom_cap", 6, 3)
			"wool": tm.blob(q + Vector3(0, 0.03, 0), Vector3(0.06, 0.05, 0.06) * s, "fur_pale", 7, 4)
			"yarn": tm.blob(q + Vector3(0, 0.03, 0), Vector3(0.045, 0.045, 0.045) * s, ["cloth_red", "cloth_blue", "cloth_gold", "cloth_green"][k % 4], 7, 4)
			"scrolls": scroll(tm, q + Vector3(0, 0.05, 0), rng.randf_range(0, 180), 0.32, Vector3(rng.randf_range(40, 70), 0, 0))
			"coal": tm.blob(q + Vector3(0, 0.02, 0), Vector3(0.05, 0.04, 0.05), "coal", 5, 3)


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
	tm.lathe(p, [Vector2(0, 0), Vector2(0.14, 0), Vector2(0.17, 0.3), Vector2(0.15, 0.3), Vector2(0.12, 0.02)], 12, "wood")
	for y in [0.05, 0.24]:
		tm.cyl(p + Vector3(0, y, 0), 0.165 if y > 0.1 else 0.148, 0.025, "iron", 12, -1.0, false, false)
	if water:
		tm.cyl(p + Vector3(0, 0.24, 0), 0.155, 0.01, "water", 12)
	tm.tube(_arc(p + Vector3(0, 0.3, 0), 0.17, 0.15, PI - 0.15, 8), _radii(9, 0.008, 0.008), "iron", 4)


static func broom(tm: TownMesh, p: Vector3, yaw: float, lean := 14.0) -> void:
	_at(tm, p, yaw, Vector3(-lean, 0, 0))
	tm.tube([Vector3(0, 0.3, 0), Vector3(0.01, 0.9, 0), Vector3(0, 1.5, 0)], [0.018, 0.017, 0.016], "wood", 6)
	_flat(tm, Vector3.ZERO, Vector3.ZERO, 0.45)
	tm.lathe(Vector3.ZERO, [Vector2(0.17, 0), Vector2(0.12, 0.2), Vector2(0.03, 0.36)], 9, "straw")
	tm.pop()
	tm.cyl(Vector3(0, 0.24, 0), 0.06, 0.03, "rope", 7, -1.0, false, false)
	tm.pop()


static func pan(tm: TownMesh, hook: Vector3, yaw: float, r := 0.14) -> void:
	## Hanging by its handle from a hook on the wall.
	_at(tm, hook, yaw)
	tm.tube([Vector3(0, 0, 0), Vector3(0, -0.24, 0.0)], [0.012, 0.014], "iron", 5)
	tm.push(Transform3D(Basis(Vector3.RIGHT, -PI / 2), Vector3(0, -0.26 - r, 0.02)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(r * 0.8, 0), Vector2(r, 0.05), Vector2(r * 0.96, 0.05), Vector2(r * 0.78, 0.008)], 12, "iron")
	tm.pop()
	tm.pop()


static func ladle(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	_at(tm, hook, yaw)
	tm.tube([Vector3(0, 0, 0), Vector3(0, -0.3, 0.01), Vector3(0, -0.36, 0.04)], [0.007, 0.007, 0.007], "wood", 4)
	tm.lathe(Vector3(0, -0.42, 0.06), [Vector2(0, 0), Vector2(0.04, 0.01), Vector2(0.05, 0.05), Vector2(0.045, 0.05), Vector2(0.0, 0.012)], 8, "wood")
	tm.pop()


static func cooking_pot(tm: TownMesh, p: Vector3, brew := "stew") -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.13, 0.0), Vector2(0.2, 0.1), Vector2(0.18, 0.24), Vector2(0.19, 0.26), Vector2(0.17, 0.26)], 12, "iron")
	tm.cyl(p + Vector3(0, 0.22, 0), 0.175, 0.01, brew, 12)
	for sx in [-1, 1]:
		tm.tube(_arc(p + Vector3(sx * 0.2, 0.22, 0), 0.035, -PI / 2, PI / 2, 4) if sx > 0 else _arc(p + Vector3(-0.2, 0.22, 0), 0.035, PI / 2, PI * 1.5, 4), _radii(5, 0.008, 0.008), "iron", 4)


## The pole braids hang from, held out from a stall's front posts.
static func braid_pole(tm: TownMesh, w: float) -> void:
	tm.tube([Vector3(-w / 2 - 0.12, 2.51, 0.9), Vector3(0, 2.49, 0.9), Vector3(w / 2 + 0.12, 2.51, 0.9)], [0.022, 0.026, 0.022], "wood_dark", 6)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * w / 2, 2.40, 1.27), Vector3(sx * w / 2, 2.47, 0.84)], [0.03, 0.026], "wood_dark", 6)


static func herb_braid(tm: TownMesh, top: Vector3, rng: RandomNumberGenerator, garlic := false) -> void:
	tm.cyl(top + Vector3(0, -0.5, 0), 0.008, 0.5, "straw", 4, -1.0, false, false)
	if garlic:
		for k in 6:
			var q := top + Vector3((k % 2) * 0.05 - 0.025, -0.12 - k * 0.07, 0.02)
			tm.blob(q, Vector3(0.04, 0.035, 0.04), "garlic", 6, 4)
	else:
		tm.herb("bundle", top + Vector3(0, -0.08, 0.02), 1.0, rng.randf() * TAU, tm.Herbs.petal(rng))


static func cloak_on_peg(tm: TownMesh, peg: Vector3, yaw: float, cloth: String) -> void:
	## Hung by its collar: gathered at the peg, falling in soft folds.
	_at(tm, peg, yaw)
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0.02, 0.09)], [0.018, 0.014], "wood_dark", 5)
	var n := 28
	var rows := [[0.015, 0.07, 0.07], [-0.05, 0.1, 0.075], [-0.14, 0.17, 0.08], [-0.35, 0.21, 0.085], [-0.7, 0.25, 0.09], [-1.0, 0.285, 0.1], [-1.06, 0.29, 0.1]]   # y, half width, how far out
	for r in rows.size() - 1:
		for k in n:
			var q := []
			var nr := []
			var uv := []
			for c: Array in [[k, r + 1], [k + 1, r + 1], [k + 1, r], [k, r]]:
				var t: float = float(c[0]) / n
				var row: Array = rows[c[1]]
				var fall := float(c[1]) / (rows.size() - 1)
				var ph := t * 24.0 + sin(fall * 2.0) * 0.8
				var deep := 0.012 + 0.028 * fall
				var u := t * 2.0 - 1.0
				q.append(Vector3(u * float(row[1]), float(row[0]) + sin(t * 7.0) * 0.015 * fall, 0.015 + float(row[2]) * (1.0 - u * u * 0.75) + sin(ph) * deep))
				nr.append(Vector3(u * 0.7 - cos(ph) * 0.75, 0.15, 1.0).normalized())
				uv.append(Vector2(t * 2.0, fall * 0.97))
			tm.quad(q[0], q[1], q[2], q[3], cloth, uv, nr)
	tm.tube([Vector3(-0.07, 0.015, 0.06), Vector3(0, 0.035, 0.1), Vector3(0.07, 0.015, 0.06)], [0.018, 0.024, 0.018], cloth, 6)   # collar
	tm.lathe(Vector3(0.05, -0.03, 0.105), [Vector2(0.018, 0), Vector2(0.012, 0.012), Vector2(0, 0.014)], 7, "brass")
	tm.pop()


static func hat_on_peg(tm: TownMesh, peg: Vector3, yaw: float, mat := "leather") -> void:
	_at(tm, peg, yaw)
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0.02, 0.12)], [0.015, 0.015], "wood_dark", 5)
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(70)), Vector3(0, -0.03, 0.08)))
	tm.lathe(Vector3.ZERO, [Vector2(0, -0.01), Vector2(0.2, -0.01), Vector2(0.22, 0.01), Vector2(0.1, 0.02), Vector2(0.09, 0.12), Vector2(0.06, 0.15), Vector2(0, 0.15)], 18, mat)
	tm.pop()
	tm.pop()


static func boots(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	for sx: float in [-0.09, 0.09]:
		J.stamp(tm, "boot", Transform3D(Basis(Vector3.UP, sx * 2.0) * Basis.from_scale(Vector3(1, 1.0 - sx * 0.3, 1)), Vector3(sx, 0, 0)), 0, func(t: TownMesh) -> void:
			# the shaft, sagging at the ankle, its cuff turned down
			var rows := [[0.05, 0.047, -0.045], [0.1, 0.05, -0.05], [0.125, 0.056, -0.052], [0.15, 0.051, -0.054], [0.175, 0.057, -0.054], [0.2, 0.053, -0.054], [0.28, 0.06, -0.05], [0.33, 0.066, -0.048], [0.335, 0.073, -0.048], [0.29, 0.076, -0.05]]
			J.sheet(t, 16, rows.size() - 1, "leather", Vector3.LEFT, Vector2(0.4, 0.4), func(u: float, v: float) -> Vector3:
				var q: Array = rows[roundi(v * (rows.size() - 1))]
				return Vector3(cos(u * TAU) * q[1] * 0.92, q[0], sin(u * TAU) * q[1] + q[2]), true)
			J.sheet(t, 14, 10, "leather", Vector3.UP, Vector2(0.3, 0.3), func(u: float, v: float) -> Vector3:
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
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0.35, 0.13, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.11, 0.0), Vector2(0.13, 0.04), Vector2(0.13, 0.66), Vector2(0.11, 0.7), Vector2(0, 0.7)], 10, mat)
	for y in [0.16, 0.54]:
		tm.cyl(Vector3(0, y, 0), 0.135, 0.03, "leather", 10, -1.0, false, false)
	tm.pop()
	tm.pop()


static func backpack(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "backpack", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		J.cushion(t, Vector3(0, 0.22, 0), Vector3(0.38, 0.44, 0.24), "leather", 4, 0.34, 20, 12)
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

static func book(tm: TownMesh, p: Vector3, yaw: float, mat: String, size := Vector3(0.18, 0.04, 0.24)) -> void:
	_at(tm, p, yaw)
	tm.box(Vector3(0, size.y / 2, 0), Vector3(size.x - 0.01, size.y - 0.008, size.z - 0.012), "parchment", Vector3.ZERO, false)
	for y in [0.003, size.y - 0.003]:
		tm.box(Vector3(0, y, 0), Vector3(size.x, 0.006, size.z), mat, Vector3.ZERO, false)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(-size.x / 2, size.y / 2, 0)))
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	tm.lathe(Vector3(0, -size.z / 2, 0), [Vector2(size.y / 2, 0), Vector2(size.y / 2, size.z)], 6, mat, Vector3.ZERO, false, 1.0, PI / 2)
	tm.pop()
	tm.pop()
	tm.pop()


static func book_stack(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 4) -> void:
	var y := 0.0
	for k in n:
		var sz := Vector3(rng.randf_range(0.16, 0.24), rng.randf_range(0.03, 0.06), rng.randf_range(0.22, 0.3))
		book(tm, p + Vector3(rng.randf_range(-0.02, 0.02), y, rng.randf_range(-0.02, 0.02)), rng.randf_range(-20, 20), ["book_red", "book_blue", "book_green", "leather"][rng.randi() % 4] if absi(hash(sz)) % 5 < 3 else "leather_dark", sz)
		y += sz.y


static func open_book(tm: TownMesh, p: Vector3, yaw: float, s := 1.0, cover := "book_red") -> void:
	## Lying open: two curved page blocks on a cover.
	_at(tm, p, yaw)
	tm.box(Vector3(0, 0.005, 0), Vector3(0.44, 0.01, 0.3) * Vector3(s, 1, s), cover, Vector3.ZERO, false)
	for sx in [-1, 1]:
		var pts := []
		var rs := []
		for i in 5:
			var t := float(i) / 4.0
			pts.append(Vector3(sx * (0.01 + t * 0.2) * s, 0.012 + sin(t * PI * 0.5 + 0.4) * 0.02 * s, 0))
			rs.append(0.008)
		# pages as a sagging sheet
		for i in 4:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			if sx > 0:      # (its face up on both sides)
				var c := a
				a = b
				b = c
			tm.quad(a + Vector3(0, 0, -0.135 * s), b + Vector3(0, 0, -0.135 * s), b + Vector3(0, 0, 0.135 * s), a + Vector3(0, 0, 0.135 * s), "parchment")
			tm.quad(a + Vector3(0, -0.01, -0.135 * s), b + Vector3(0, -0.01, -0.135 * s), b + Vector3(0, 0, -0.135 * s), a + Vector3(0, 0, -0.135 * s), "parchment")
	# a few lines of ink
	for k in 4:
		tm.box(Vector3(-0.11 * s, 0.035 * s, (-0.07 + k * 0.045) * s), Vector3(0.13 * s, 0.002, 0.006), "ink", Vector3.ZERO, false)
		tm.box(Vector3(0.11 * s, 0.035 * s, (-0.07 + k * 0.045) * s), Vector3(0.12 * s, 0.002, 0.006), "ink", Vector3.ZERO, false)
	tm.pop()


static func scroll(tm: TownMesh, p: Vector3, yaw: float, length := 0.36, rot := Vector3.ZERO, tie := "cloth_red") -> void:
	_at(tm, p, yaw, rot)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(length / 2, 0.035, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.035, 0.01), Vector2(0.033, length * 0.5), Vector2(0.035, length - 0.01), Vector2(0.03, length), Vector2(0, length)], 9, "parchment")
	tm.cyl(Vector3(0, length * 0.5 - 0.01, 0), 0.037, 0.02, tie, 9, -1.0, false, false)
	tm.pop()
	tm.pop()


static func inkwell(tm: TownMesh, p: Vector3, yaw: float = 0.0) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.045, 0.03), Vector2(0.02, 0.06), Vector2(0.018, 0.07), Vector2(0, 0.068)], 8, "glass_dark")
	quill(tm, p + Vector3(0, 0.05, 0), yaw)


static func quill(tm: TownMesh, base: Vector3, yaw: float) -> void:
	_at(tm, base, yaw, Vector3(0, 0, 22))
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0.12, 0), Vector3(0.01, 0.26, 0)], [0.003, 0.004, 0.002], "feather", 4)
	_flat(tm, Vector3(0.004, 0.18, 0), Vector3.ZERO, 0.15)
	tm.lathe(Vector3.ZERO, [Vector2(0.0, -0.06), Vector2(0.025, -0.02), Vector2(0.02, 0.05), Vector2(0.0, 0.09)], 6, "feather")
	tm.pop()
	tm.pop()


static func candle(tm: TownMesh, p: Vector3, h := 0.16, holder := true) -> void:
	if holder:
		tm.lathe(p, [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.065, 0.01), Vector2(0.02, 0.02), Vector2(0.018, 0.05), Vector2(0.035, 0.055), Vector2(0.03, 0.06), Vector2(0, 0.06)], 8, "brass")
		p += Vector3(0, 0.055, 0)
	tm.lathe(p, [Vector2(0, 0), Vector2(0.022, 0), Vector2(0.022, h * 0.8), Vector2(0.025, h * 0.85), Vector2(0.018, h), Vector2(0, h)], 7, "wax")
	tm.blob(p + Vector3(0, h + 0.035, 0), Vector3(0.016, 0.03, 0.016), "candle", 5, 3)


static func candle_stand(tm: TownMesh, p: Vector3, h := 1.3) -> void:
	## A tall wrought-iron floor stand with a fat candle.
	for k in 3:
		var a := TAU * k / 3.0
		tm.tube([p + Vector3(cos(a) * 0.22, 0.0, sin(a) * 0.22), p + Vector3(cos(a) * 0.12, 0.1, sin(a) * 0.12), p + Vector3(0, 0.2, 0)], [0.015, 0.015, 0.02], "iron", 5)
	tm.tube([p + Vector3(0, 0.2, 0), p + Vector3(0, h * 0.6, 0), p + Vector3(0, h, 0)], [0.02, 0.018, 0.02], "iron", 6)
	tm.lathe(p + Vector3(0, h, 0), [Vector2(0, 0), Vector2(0.1, 0.02), Vector2(0.12, 0.05), Vector2(0.1, 0.04)], 9, "iron")
	tm.lathe(p + Vector3(0, h + 0.03, 0), [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.05, 0.22), Vector2(0.04, 0.25), Vector2(0, 0.24)], 9, "wax")
	tm.blob(p + Vector3(0, h + 0.3, 0), Vector3(0.022, 0.045, 0.022), "candle", 5, 3)


## A sheet pinned flat to a wall (map, notice, chart), facing +Z at p, gently curled.
static func wall_sheet(tm: TownMesh, p: Vector3, yaw: float, size: Vector2, mat := "parchment", ink := true, rng: RandomNumberGenerator = null) -> void:
	_at(tm, p, yaw)
	var nx := 6
	var ny := 4
	for i in nx:
		for j in ny:
			var c := []
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = float(q[0]) / nx
				var v: float = float(q[1]) / ny
				var curl := pow(absf(u - 0.5) * 2.0, 3.0) * 0.03 + pow(maxf(0.0, v - 0.8) * 5.0, 2.0) * 0.02
				c.append(Vector3((u - 0.5) * size.x, (v - 0.5) * size.y, 0.012 + curl))
			tm.quad(c[0], c[1], c[2], c[3], mat, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	if ink:
		var r := rng if rng else RandomNumberGenerator.new()
		# coast lines / writing
		for k in 5:
			var y := (-0.35 + k * 0.17) * size.y
			tm.box(Vector3(r.randf_range(-0.1, 0.1) * size.x, y, 0.02), Vector3(size.x * r.randf_range(0.3, 0.7), 0.008, 0.004), "ink", Vector3(0, 0, r.randf_range(-12, 12)), false)
	for sx in [-1, 1]:
		tm.blob(Vector3(sx * size.x * 0.44, size.y * 0.44, 0.02), Vector3(0.012, 0.012, 0.01), "brass", 5, 3)
	tm.pop()


static func dividers(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	for sx in [-1, 1]:
		tm.tube([Vector3(0, 0.012, 0), Vector3(sx * 0.07, 0.008, 0.16)], [0.006, 0.003], "brass", 4)
	tm.blob(Vector3(0, 0.014, 0), Vector3(0.015, 0.01, 0.015), "brass", 5, 3)
	tm.pop()


# ---------------------------------------------------------------- arms and armour

## A sword lying or hanging: hilt at p, blade along local +Y (rotate with rot).
static func sword(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 0.85, metal := "steel") -> void:
	_at(tm, p, yaw, rot)
	_flat(tm, Vector3.ZERO, Vector3.ZERO, 0.22)
	tm.lathe(Vector3(0, 0.0, 0), [Vector2(0, 0), Vector2(0.03, 0), Vector2(0.026, length * 0.8), Vector2(0, length)], 4, metal, Vector3.ZERO, false, 1.0, PI / 4)
	tm.pop()
	tm.tube([Vector3(-0.11, -0.02, 0), Vector3(-0.05, 0.0, 0), Vector3(0.05, 0.0, 0), Vector3(0.11, -0.02, 0)], [0.012, 0.016, 0.016, 0.012], "brass", 6)
	tm.cyl(Vector3(0, -0.17, 0), 0.016, 0.16, "leather", 6)
	tm.blob(Vector3(0, -0.19, 0), Vector3(0.026, 0.026, 0.026), "brass", 6, 3)
	tm.pop()


static func axe(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 0.8) -> void:
	## Foot of the haft at p, head at local +Y.
	_at(tm, p, yaw, rot)
	tm.tube([Vector3(0, 0, 0), Vector3(0.015, length * 0.5, 0), Vector3(0, length, 0)], [0.02, 0.018, 0.02], "wood", 6)
	_flat(tm, Vector3(0.0, length - 0.06, 0), Vector3.ZERO, 0.25)
	var blade := [Vector3(0.0, 0.0, 0), Vector3(0.08, 0.0, 0), Vector3(0.15, 0.02, 0), Vector3(0.19, 0.04, 0)]
	tm.tube(blade, [0.035, 0.045, 0.08, 0.1], "steel", 6)
	tm.pop()
	tm.pop()


static func hammer(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 0.4, head := 0.06) -> void:
	_at(tm, p, yaw, rot)
	tm.tube([Vector3(0, 0, 0), Vector3(0.0, length, 0)], [0.016, 0.014], "wood", 5)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(-head * 1.4, length - head * 0.9, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(head * 0.85, 0), Vector2(head, head * 0.3), Vector2(head, head * 2.2), Vector2(head * 0.6, head * 2.8), Vector2(0, head * 2.8)], 8, "iron")
	tm.pop()
	tm.pop()


static func tongs(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO) -> void:
	_at(tm, p, yaw, rot)
	for sx in [-1, 1]:
		tm.tube([Vector3(sx * 0.02, 0, 0), Vector3(-sx * 0.005, 0.3, 0), Vector3(-sx * 0.02, 0.4, 0), Vector3(-sx * 0.01, 0.46, 0)], [0.008, 0.009, 0.009, 0.01], "iron", 4)
	tm.blob(Vector3(0, 0.3, 0), Vector3(0.016, 0.016, 0.016), "iron", 5, 3)
	tm.pop()


static func horseshoe(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO) -> void:
	_at(tm, p, yaw, rot)
	tm.tube(_arc(Vector3.ZERO, 0.06, -0.35, PI + 0.35, 10), _radii(11, 0.012, 0.012), "iron", 5)
	tm.pop()


## A round wooden shield facing +Z with an iron rim and boss.
static func round_shield(tm: TownMesh, p: Vector3, yaw: float, paint: String, r := 0.38, tilt := 0.0) -> void:
	_at(tm, p, yaw, Vector3(tilt, 0, 0))
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0.0), Vector2(r * 0.95, 0.0), Vector2(r, 0.02), Vector2(r * 0.6, 0.05), Vector2(0, 0.06)], 24, paint)
	tm.lathe(Vector3.ZERO, [Vector2(r * 0.94, 0.0), Vector2(r + 0.012, 0.012), Vector2(r * 0.97, 0.03)], 24, "iron")
	tm.lathe(Vector3(0, 0.05, 0), [Vector2(r * 0.25, 0), Vector2(r * 0.22, 0.03), Vector2(r * 0.12, 0.07), Vector2(0, 0.08)], 10, "iron")
	tm.pop()
	tm.pop()


## Kite / heater shield facing +Z, point down.
static func heater_shield(tm: TownMesh, p: Vector3, yaw: float, paint: String, s := 1.0) -> void:
	_at(tm, p, yaw)
	var top := 0.32 * s
	var n := 10
	for i in n:
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		for j in 6:
			var v0 := float(j) / 6.0
			var v1 := float(j + 1) / 6.0
			var c := []
			for q in [[u0, v0], [u1, v0], [u1, v1], [u0, v1]]:
				var y: float = lerpf(-0.42 * s, top, q[1])
				var half := 0.28 * s * (1.0 if y > 0.0 else sqrt(maxf(0.0, 1.0 - pow(y / (-0.42 * s), 2.0))))
				var x: float = lerpf(-half, half, q[0])
				var bulge := (1.0 - pow((q[0] - 0.5) * 2.0, 2.0)) * 0.05 * s
				c.append(Vector3(x, y, bulge))
			tm.quad(c[0], c[1], c[2], c[3], paint, [Vector2(u0, v0 * 0.85), Vector2(u1, v0 * 0.85), Vector2(u1, v1 * 0.85), Vector2(u0, v1 * 0.85)])
	# a riveted rim, and a bar down the middle
	var rim := [Vector3(0, top, 0.05 * s)]
	for i in 13:
		var t := float(i) / 12.0
		var y := lerpf(top, -0.42 * s, t)
		rim.append(Vector3(0.28 * s * (1.0 if y > 0.0 else sqrt(maxf(0.0, 1.0 - pow(y / (-0.42 * s), 2.0)))), y, 0.004))
	for sx: float in [1.0, -1.0]:
		tm.tube(rim.map(func(q: Vector3) -> Vector3: return Vector3(q.x * sx, q.y, q.z)), _radii(rim.size(), 0.013 * s, 0.013 * s), "steel", 5)
	tm.tube([Vector3(0, top, 0.052 * s), Vector3(0, -0.40 * s, 0.05 * s)], [0.012 * s, 0.008 * s], "steel", 5)
	tm.lathe(Vector3(0, 0.0, 0.05 * s), [Vector2(0.05 * s, 0), Vector2(0, 0.02 * s)], 8, "brass", Vector3.ZERO, false, 1.0)
	tm.pop()


static func helmet(tm: TownMesh, p: Vector3, yaw: float, metal := "steel", crest := "") -> void:
	_at(tm, p, yaw)
	tm.lathe(Vector3.ZERO, [Vector2(0.13, 0), Vector2(0.15, 0.06), Vector2(0.14, 0.14), Vector2(0.11, 0.21), Vector2(0.05, 0.25), Vector2(0, 0.26)], 20, metal)
	tm.cyl(Vector3(0, 0.05, 0), 0.152, 0.025, "brass", 20, -1.0, false, false)
	tm.tube([Vector3(0, 0.1, 0.15), Vector3(0, 0.03, 0.163), Vector3(0, -0.02, 0.165)], [0.013, 0.016, 0.02], metal, 6)   # nasal
	for sx: float in [-1.0, 1.0]:
		tm.tube(_arc(Vector3(sx * 0.055, 0.052, 0.148), 0.04, PI, TAU, 5), _radii(6, 0.007, 0.007), "brass", 4)    # eye guards
	tm.tube(_arc(Vector3(0, 0.1, 0), 0.155, 0.15, PI - 0.15, 8).map(func(q: Vector3) -> Vector3: return Vector3(q.x, q.y, 0)), _radii(9, 0.01, 0.01), "brass", 4)   # comb
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		tm.blob(Vector3(cos(a) * 0.153, 0.062, sin(a) * 0.153), Vector3(0.008, 0.008, 0.008), metal, 5, 3)
	if crest != "":
		tm.tube(_arc(Vector3(0, 0.18, 0), 0.12, PI * 0.15, PI * 0.95, 6).map(func(v): return Vector3(0, v.y, v.x)), _radii(7, 0.02, 0.035), crest, 6)
	tm.pop()


static func mail_shirt(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	## Hanging on a T-bar from a wall hook.
	_at(tm, hook, yaw)
	tm.tube([Vector3(-0.36, 0.0, 0.1), Vector3(0.36, 0.0, 0.1)], [0.015, 0.015], "wood_dark", 7)
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0, 0.1)], [0.015, 0.015], "wood_dark", 6)
	J.stamp(tm, "mail_shirt", Transform3D.IDENTITY, 0, func(t: TownMesh) -> void:
		J.sheet(t, 26, 14, "mail", Vector3.FORWARD, Vector2(1.2, 0.8), func(u: float, v: float) -> Vector3:
			var a := u * TAU + PI * 0.5
			var wide := lerpf(0.25, 0.225, smoothstep(0.0, 0.5, v)) if v < 0.7 else lerpf(0.225, 0.13, pow((v - 0.7) / 0.3, 2.0))
			var deep := lerpf(0.085, 0.06, v) * (1.0 + 0.16 * sin(a * 7.0) * (1.0 - v))
			return Vector3(cos(a) * wide, -0.78 + v * 0.8 - 0.02 * absf(cos(a * 5.0)) * (1.0 - smoothstep(0.0, 0.1, v)), 0.1 + sin(a) * deep), true)
		for sx: float in [-1.0, 1.0]:      # short sleeves hanging off the ends of the bar
			J.sheet(t, 16, 6, "mail", Vector3.LEFT, Vector2(0.4, 0.3), func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var c := Vector3(sx * 0.17, -0.06, 0.1).lerp(Vector3(sx * 0.4, -0.27, 0.1), v)
				var side := Vector3(sx * 0.65, 0.75, 0.0)
				return c + side * cos(a) * lerpf(0.09, 0.075, v) + Vector3(0, 0, sin(a) * 0.055), true)
		t.tube(_arc(Vector3(0, 0.0, 0.16), 0.09, PI, TAU, 10), _radii(11, 0.009, 0.009), "brass", 5))
	tm.pop()


static func spear_bundle(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 5) -> void:
	## Spears and polearms standing in a barrel.
	TownFurniture.barrel(tm, p)
	for k in n:
		var a := TAU * k / n + rng.randf()
		var foot := p + Vector3(cos(a) * 0.14, 0.15, sin(a) * 0.14)
		var tip := foot + Vector3(cos(a) * 0.25, rng.randf_range(1.7, 2.1), sin(a) * 0.25)
		tm.tube([foot, tip], [0.018, 0.016], "wood", 5)
		_spearhead(tm, tip, (tip - foot).normalized())


static func _spearhead(tm: TownMesh, at: Vector3, dir: Vector3) -> void:
	var b := Basis.looking_at(dir, Vector3.FORWARD if absf(dir.y) < 0.99 else Vector3.RIGHT)
	b = b * Basis(Vector3.RIGHT, -PI / 2)
	tm.push(Transform3D(b.scaled(Vector3(1, 1, 0.3)), at))
	tm.lathe(Vector3.ZERO, [Vector2(0.02, 0), Vector2(0.045, 0.08), Vector2(0, 0.24)], 4, "steel", Vector3.ZERO, false, 1.0, PI / 4)
	tm.pop()


static func ingots(tm: TownMesh, p: Vector3, yaw: float, mat := "iron", n := 5) -> void:
	_at(tm, p, yaw)
	var k := 0
	for row in 3:
		for i in 3 - row:
			if k >= n:
				break
			var q := Vector3((i - (2 - row) * 0.5) * 0.13, row * 0.05, 0)
			tm.lathe(q, [Vector2(0.09, 0), Vector2(0.065, 0.05), Vector2(0, 0.05)], 4, mat, Vector3.ZERO, false, 1.0, PI / 4)
			k += 1
	tm.pop()


static func bellows(tm: TownMesh, p: Vector3, yaw: float) -> void:
	## Lying on a forge's edge, nozzle toward +Z.
	_at(tm, p, yaw)
	for y in [0.02, 0.2]:
		_flat(tm, Vector3(0, y, 0), Vector3(90, 0, 0), 1.0)
		tm.lathe(Vector3.ZERO, [Vector2(0, -0.02), Vector2(0.22, -0.02), Vector2(0.22, 0.0), Vector2(0, 0.0)], 3, "wood_dark", Vector3.ZERO, false, 1.0, PI / 2)
		tm.pop()
	tm.blob(Vector3(0, 0.11, -0.04), Vector3(0.18, 0.08, 0.2), "leather", 9, 5)
	tm.tube([Vector3(0, 0.1, 0.2), Vector3(0, 0.08, 0.42)], [0.035, 0.02], "brass", 6)
	tm.tube([Vector3(0, 0.12, -0.2), Vector3(0, 0.14, -0.5)], [0.02, 0.02], "wood", 5)
	tm.pop()


static func coal_pile(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, r := 0.35) -> void:
	for k in 12:
		var a := rng.randf() * TAU
		var d := sqrt(rng.randf()) * r
		var h := (1.0 - d / r) * r * 0.45
		tm.blob(p + Vector3(cos(a) * d, h, sin(a) * d), Vector3(0.07, 0.05, 0.06) * rng.randf_range(0.8, 1.4), "coal", 5, 3)


# ---------------------------------------------------------------- bows and arrows

## A bow hanging or lying: grip at p, limbs along local Y, string toward -X.
static func bow(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO, length := 1.4, recurve := false, mat := "wood") -> void:
	_at(tm, p, yaw, rot)
	var pts := []
	var rs := []
	var n := 12
	for i in n + 1:
		var t := float(i) / n * 2.0 - 1.0       # -1..1 along the bow
		var x := (1.0 - t * t) * 0.12 * length
		if recurve:
			x -= pow(absf(t), 6.0) * 0.08 * length
		pts.append(Vector3(x, t * length * 0.5, 0))
		rs.append(lerpf(0.022, 0.008, absf(t)))
	tm.tube(pts, rs, mat, 6)
	tm.cyl(Vector3(0.12 * length, -0.06, 0), 0.026, 0.12, "leather", 6)    # grip wrap
	tm.tube([pts[0], pts[n]], [0.003, 0.003], "rope", 3)
	tm.pop()


static func arrow(tm: TownMesh, nock: Vector3, dir: Vector3, length := 0.75, fletch := "feather") -> void:
	var tip := nock + dir * length
	tm.tube([nock, tip], [0.006, 0.006], "wood", 4)
	tm.blob(tip, Vector3(0.012, 0.012, 0.012), "iron", 4, 2)
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
	var up := side.cross(dir).normalized()
	for v in [side, up, -side]:
		var a := nock + dir * 0.03
		var b := nock + dir * 0.15
		tm.tri(a, b, a + dir * 0.02 + v * 0.03, fletch)
		tm.tri(a, a + dir * 0.02 + v * 0.03, b, fletch)


static func arrow_sheaf(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 14, fletch := "feather") -> void:
	## A sheaf of arrows standing in a barrel or a tall basket, fletching up.
	for k in n:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.14
		var foot := p + Vector3(cos(a) * r, 0.0, sin(a) * r)
		var dir := Vector3(cos(a) * 0.18 * r / 0.14, 1.0, sin(a) * 0.18 * r / 0.14).normalized()
		# nock at the top: draw head-down
		var nock := foot + dir * 0.75
		tm.tube([foot, nock], [0.006, 0.006], "wood", 4)
		var side := dir.cross(Vector3.FORWARD).normalized()
		var up := side.cross(dir).normalized()
		for v in [side, up, -side]:
			var q0 := nock - dir * 0.03
			var q1 := nock - dir * 0.15
			tm.tri(q0, q1, q0 - dir * 0.02 + v * 0.03, [fletch, "feather_red", "feather_dark"][k % 3])
			tm.tri(q0, q0 - dir * 0.02 + v * 0.03, q1, [fletch, "feather_red", "feather_dark"][k % 3])


static func quiver(tm: TownMesh, hook: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Hanging from a wall hook, tipped a little.
	_at(tm, hook, yaw, Vector3(0, 0, 12))
	tm.tube([Vector3(0, 0, 0), Vector3(0, -0.1, 0.06)], [0.01, 0.01], "leather_dark", 4)
	tm.lathe(Vector3(0, -0.7, 0.08), [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.07, 0.1), Vector2(0.075, 0.55), Vector2(0.08, 0.58), Vector2(0.07, 0.6)], 9, "leather")
	tm.cyl(Vector3(0, -0.2, 0.08), 0.077, 0.03, "brass", 9, -1.0, false, false)
	arrow_sheaf(tm, Vector3(0, -0.6, 0.08), rng, 6)
	tm.pop()


static func target_butt(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## A straw archery target on a tripod, face toward +Z, with a few arrows in it.
	_at(tm, p, yaw)
	for sx in [-1, 1]:
		tm.tube([Vector3(sx * 0.35, 0, 0.25), Vector3(sx * 0.2, 1.3, -0.02)], [0.03, 0.025], "wood", 5)
	tm.tube([Vector3(0, 0, -0.45), Vector3(0, 1.25, -0.08)], [0.03, 0.025], "wood", 5)
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(80)), Vector3(0, 0.95, 0.0)))
	tm.lathe(Vector3.ZERO, [Vector2(0, -0.06), Vector2(0.4, -0.06), Vector2(0.45, 0.0), Vector2(0.4, 0.06), Vector2(0, 0.08)], 16, "straw")
	var rings := ["cloth_cream", "cloth_red", "cloth_cream", "cloth_gold"]
	for k in 4:
		tm.cyl(Vector3(0, 0.07 + k * 0.002, 0), 0.34 - k * 0.08, 0.004, rings[k], 16, -1.0, false, true)
	tm.pop()
	for k in 3:
		var q := Vector3(rng.randf_range(-0.2, 0.2), 0.95 + rng.randf_range(-0.2, 0.2), 0.08)
		arrow(tm, q + Vector3(0, 0, 0.5), Vector3(rng.randf_range(-0.1, 0.1), -0.05, -1).normalized(), 0.55)
	tm.pop()


static func fletching_bench(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Work on a table top at p: shafts, a feather pile, glue pot, a knife.
	_at(tm, p, yaw)
	for k in 7:
		var z := -0.15 + k * 0.035
		tm.tube([Vector3(-0.35, 0.008, z + rng.randf_range(-0.01, 0.01)), Vector3(0.35, 0.008, z)], [0.006, 0.006], "wood", 4)
	for k in 9:
		var q := Vector3(0.45 + rng.randf_range(-0.08, 0.08), 0.004 + k * 0.003, 0.1 + rng.randf_range(-0.08, 0.08))
		_flat(tm, q, Vector3(90, rng.randf_range(0, 360), 0), 0.12)
		tm.lathe(Vector3.ZERO, [Vector2(0, -0.06), Vector2(0.025, -0.02), Vector2(0.02, 0.05), Vector2(0, 0.08)], 5, ["feather", "feather_red", "feather_dark"][k % 3])
		tm.pop()
	tm.lathe(Vector3(-0.5, 0, 0.12), [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.055, 0.08), Vector2(0.045, 0.08)], 8, "clay")
	tm.cyl(Vector3(-0.5, 0.07, 0.12), 0.047, 0.005, "glue", 8)
	tm.tube([Vector3(-0.15, 0.01, 0.22), Vector3(0.05, 0.01, 0.24)], [0.012, 0.012], "wood_dark", 5)
	tm.tube([Vector3(0.05, 0.008, 0.24), Vector3(0.2, 0.008, 0.25)], [0.01, 0.002], "steel", 4)
	tm.pop()


static func crossbow(tm: TownMesh, p: Vector3, yaw: float) -> void:
	## Lying on a surface, pointing local +Z.
	_at(tm, p, yaw)
	tm.tube([Vector3(0, 0.03, -0.35), Vector3(0, 0.04, 0.0), Vector3(0, 0.045, 0.3)], [0.03, 0.025, 0.022], "wood_dark", 6)
	tm.tube([Vector3(0, 0.02, -0.35), Vector3(0, -0.0, -0.5)], [0.035, 0.03], "wood_dark", 6)
	var limb := []
	for i in 9:
		var t := float(i) / 8.0 * 2.0 - 1.0
		limb.append(Vector3(t * 0.32, 0.05, 0.3 - (1.0 - t * t) * 0.0 - t * t * 0.08))
	tm.tube(limb, _radii(9, 0.016, 0.016), "steel", 5)
	tm.tube([limb[0], Vector3(0, 0.05, 0.02), limb[8]], [0.003, 0.003, 0.003], "rope", 3)
	tm.box(Vector3(0, 0.0, -0.05), Vector3(0.02, 0.06, 0.02), "iron", Vector3.ZERO, false)
	tm.pop()


# ---------------------------------------------------------------- money, gems, relics

static func coins(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, stacks := 3, mat := "gold") -> void:
	for k in stacks:
		var q := p + Vector3(rng.randf_range(-0.08, 0.08), 0, rng.randf_range(-0.06, 0.06))
		var n := rng.randi_range(3, 9)
		for i in n:
			tm.cyl(q + Vector3(rng.randf_range(-0.003, 0.003), i * 0.008, rng.randf_range(-0.003, 0.003)), 0.022, 0.008, mat, 9)


static func coin_heap(tm: TownMesh, p: Vector3, r: float, rng: RandomNumberGenerator, mat := "gold") -> void:
	tm.blob(p, Vector3(r, r * 0.35, r), mat, 20, 8)
	for k in 10:
		var a := rng.randf() * TAU
		var d := rng.randf_range(0.2, 1.1) * r
		tm.push_at(p + Vector3(cos(a) * d, maxf(0.0, (1.0 - d / r)) * r * 0.32 + 0.004, sin(a) * d), 0, Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)))
		tm.cyl(Vector3.ZERO, 0.022, 0.008, mat, 9)
		tm.pop()


static func coin_pouch(tm: TownMesh, p: Vector3, mat := "leather") -> void:
	J.turned(tm, p, [Vector2(0, 0), Vector2(0.06, 0.0), Vector2(0.09, 0.05), Vector2(0.07, 0.11), Vector2(0.025, 0.14), Vector2(0.034, 0.152), Vector2(0.047, 0.176), Vector2(0.03, 0.166), Vector2(0, 0.16)], 14, mat)
	J.turned(tm, p + Vector3(0, 0.131, 0), [Vector2(0.024, 0), Vector2(0.033, 0.007), Vector2(0.024, 0.014)], 10, "rope")


static func gems(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 6) -> void:
	## Cut stones on a little cloth.
	tm.blob(p + Vector3(0, 0.010, 0), Vector3(0.16, 0.010, 0.12), "cloth_purple", 8, 2)
	for k in n:
		var q := p + Vector3(rng.randf_range(-0.11, 0.11), 0.01, rng.randf_range(-0.08, 0.08))
		var r := rng.randf_range(0.015, 0.03)
		var m: String = ["gem_red", "gem_green", "gem_blue", "gem_violet", "crystal"][rng.randi() % 5]
		tm.lathe(q, [Vector2(0, 0), Vector2(r, r * 0.8), Vector2(r * 0.6, r * 1.2), Vector2(0, r * 1.25)], 6, m)


static func crystal_cluster(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, s := 1.0, mat := "crystal") -> void:
	for k in 5:
		var a := TAU * k / 5.0 + rng.randf()
		var tilt := Vector3(cos(a), 0, sin(a)) * (0.0 if k == 0 else 0.45)
		var h := (0.35 if k == 0 else rng.randf_range(0.14, 0.26)) * s
		var r := (0.06 if k == 0 else 0.035) * s
		tm.lathe(p + tilt * 0.06 * s, [Vector2(0, 0), Vector2(r, 0.0), Vector2(r, h * 0.75), Vector2(0, h)], 6, mat, tilt * h, false)


static func rough_ore(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, mat := "gem_violet") -> void:
	# a cracked nodule, lying open: rough rind, a pale band, crystals inside
	J.stamp(tm, "nodule", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.sheet(t, 24, 12, "slab_stone", Vector3.LEFT, Vector2(0.6, 0.25), func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var e := lerpf(-PI * 0.5, 0.42, v)
			var lump := 1.0 + 0.07 * sin(a * 3.0 + 1.0) * cos(e) + 0.05 * sin(a * 5.0 + e * 4.0) * cos(e)
			return Vector3(cos(a) * cos(e) * 0.12 * lump, 0.075 + sin(e) * 0.075 * lump + 0.006 * sin(a * 7.0) * v, sin(a) * cos(e) * 0.1 * lump))
		J.sheet(t, 24, 4, "bone", Vector3.UP, Vector2(0.6, 0.1), func(u: float, v: float) -> Vector3:
			var a := -u * TAU
			var w := lerpf(0.93, 0.0, v)
			return Vector3(cos(a) * 0.12 * w, 0.104 - 0.03 * smoothstep(0.0, 0.7, v) + 0.006 * sin(a * 7.0) * (1.0 - v), sin(a) * 0.1 * w)))
	for k in 3:
		var a := rng.randf() * TAU
		tm.lathe(p + Vector3(cos(a) * 0.05, 0.1, sin(a) * 0.05), [Vector2(0, 0), Vector2(0.02, 0.0), Vector2(0.02, 0.05), Vector2(0, 0.08)], 5, mat, Vector3(cos(a), 0, sin(a)) * 0.04)


static func skull(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	_at(tm, p, yaw)
	J.stamp(tm, "skull", Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO), 0, func(t: TownMesh) -> void:
		J.sheet(t, 30, 22, "bone", Vector3.BACK, Vector2(0.5, 0.4), func(u: float, v: float) -> Vector3:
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
			t.blob(Vector3(x, 0.031, 0.056 - x * x * 14.0), Vector3(0.0045, 0.0085, 0.004), "bone", 6, 4))
	tm.pop()


static func amulet_stand(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	## A small T-stand with charms and amulets hanging from it.
	tm.cyl(p, 0.07, 0.015, "wood_dark", 8)
	tm.tube([p, p + Vector3(0, 0.38, 0)], [0.008, 0.008], "wood_dark", 4)
	tm.tube([p + Vector3(-0.16, 0.38, 0), p + Vector3(0.16, 0.38, 0)], [0.007, 0.007], "wood_dark", 4)
	for k in 4:
		var x := -0.13 + k * 0.087
		var drop := rng.randf_range(0.1, 0.18)
		tm.tube([p + Vector3(x - 0.02, 0.38, 0), p + Vector3(x, 0.38 - drop, 0.005), p + Vector3(x + 0.02, 0.38, 0)], [0.002, 0.002, 0.002], "rope", 3)
		var m: String = ["gem_red", "gem_green", "crystal", "gem_violet"][k]
		tm.blob(p + Vector3(x, 0.38 - drop - 0.02, 0.005), Vector3(0.018, 0.024, 0.01), m, 6, 3)
		tm.cyl(p + Vector3(x, 0.38 - drop - 0.02, 0.0), 0.024, 0.008, "brass", 8)


# ---------------------------------------------------------------- tools and trades

static func rope_coil(tm: TownMesh, p: Vector3, r := 0.2, turns := 4) -> void:
	var pts := []
	var n := turns * 18
	for i in n + 1:
		var a := TAU * float(i) / 18.0
		var turn := float(i) / 18.0
		var rr := r * (0.93 + 0.05 * sin(turn * 5.3) + 0.03 * sin(a * 2.0 + turn))
		pts.append(p + Vector3(cos(a) * rr, 0.022 + turn * 0.034, sin(a) * rr))
	pts.append(p + Vector3(r * 0.6, turns * 0.034 + 0.02, r * 0.5))
	pts.append(p + Vector3(r * 1.1, turns * 0.02, r * 0.95))
	pts.append(p + Vector3(r * 1.35, 0.02, r * 1.0))
	tm.tube(pts, _radii(n + 4, 0.021, 0.019), "rope", 6)


static func hanging_coil(tm: TownMesh, hook: Vector3, r := 0.2) -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), hook + Vector3(0, -r * 1.25, 0.05)))
	var pts := []
	for i in 73:
		var a := TAU * float(i) / 18.0
		var turn := float(i) / 18.0
		pts.append(Vector3(cos(a) * r * (0.92 + 0.07 * sin(turn * 4.1)), 0.02 * sin(turn * 3.0) + turn * 0.012, sin(a) * r * (1.28 + 0.06 * cos(turn * 3.3))))
	tm.tube(pts, _radii(73, 0.018, 0.018), "rope", 6)
	tm.pop()


static func pickaxe(tm: TownMesh, p: Vector3, yaw: float, rot := Vector3.ZERO) -> void:
	_at(tm, p, yaw, rot)
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0.85, 0)], [0.02, 0.018], "wood", 5)
	tm.tube([Vector3(-0.3, 0.78, 0), Vector3(-0.12, 0.86, 0), Vector3(0, 0.88, 0), Vector3(0.12, 0.86, 0), Vector3(0.3, 0.78, 0)], [0.006, 0.025, 0.035, 0.025, 0.006], "iron", 6)
	tm.pop()


static func pitchfork(tm: TownMesh, p: Vector3, yaw: float, lean := 12.0) -> void:
	_at(tm, p, yaw, Vector3(-lean, 0, 0))
	tm.tube([Vector3(0, 0, 0), Vector3(0, 1.3, 0)], [0.018, 0.018], "wood", 5)
	tm.tube([Vector3(-0.1, 1.42, 0), Vector3(-0.1, 1.33, 0), Vector3(0, 1.3, 0), Vector3(0.1, 1.33, 0), Vector3(0.1, 1.42, 0)], [0.01, 0.01, 0.014, 0.01, 0.01], "iron", 4)
	for x in [-0.1, 0.0, 0.1]:
		tm.tube([Vector3(x, 1.4 if x != 0.0 else 1.3, 0), Vector3(x * 1.1, 1.72, 0.03)], [0.009, 0.004], "iron", 4)
	tm.pop()


static func saddle(tm: TownMesh, p: Vector3, yaw: float) -> void:
	## On a little sawhorse stand.
	_at(tm, p, yaw)
	for sx in [-0.35, 0.35]:
		for sz in [-1, 1]:
			tm.tube([Vector3(sx, 0, sz * 0.25), Vector3(sx, 0.75, 0)], [0.025, 0.025], "wood_dark", 5)
	tm.tube([Vector3(-0.45, 0.75, 0), Vector3(0.45, 0.75, 0)], [0.04, 0.04], "wood", 6)
	_flat(tm, Vector3(0, 0.78, 0), Vector3(0, 0, 0), 1.0)
	tm.blob(Vector3(0, 0.02, 0), Vector3(0.3, 0.08, 0.24), "leather", 20, 10)
	tm.blob(Vector3(-0.2, 0.08, 0), Vector3(0.08, 0.07, 0.1), "leather", 14, 8)   # cantle
	tm.blob(Vector3(0.24, 0.07, 0), Vector3(0.06, 0.06, 0.08), "leather", 14, 8)   # pommel
	tm.pop()
	for sz in [-1, 1]:
		# the flap: thick hide hanging from the seat, cut round at the bottom, a stitched edge
		J.stamp(tm, "saddle_flap", Transform3D(Basis(Vector3.UP, 0.0 if sz > 0 else PI), Vector3(0, 0, sz * 0.02)), 0, func(t: TownMesh) -> void:
			J.sheet(t, 14, 12, "leather_dark", Vector3.BACK, Vector2(0.3, 0.45), func(u: float, v: float) -> Vector3:
				var x := (u * 2.0 - 1.0)
				var low := sqrt(maxf(1.0 - pow(absf(x), 3.0), 0.0))
				return Vector3(x * lerpf(0.13, 0.155, v), lerpf(0.79, 0.52 - 0.15 * low, v), lerpf(0.19, 0.29, sqrt(v)) + 0.012 * (1.0 - x * x)), true)
			var seam := []
			for i in 13:
				var x := lerpf(-0.92, 0.92, i / 12.0)
				seam.append(Vector3(x * 0.145, 0.54 - 0.15 * sqrt(1.0 - pow(absf(x), 3.0)), 0.295 + 0.012 * (1.0 - x * x)))
			t.tube(seam, _radii(13, 0.004, 0.004), "rope", 4))
		tm.tube([Vector3(0.0, 0.7, sz * 0.27), Vector3(0.02, 0.4, sz * 0.32), Vector3(0.0, 0.25, sz * 0.3)], [0.008, 0.008, 0.008], "leather_dark", 4)
		tm.tube(_arc(Vector3(0, 0.2, 0), 0.045, 0.0, PI * 2.0, 8).map(func(v): return Vector3(v.x, v.y, sz * 0.3)), _radii(9, 0.008, 0.008), "iron", 4)
	tm.pop()


static func bridle(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	_at(tm, hook, yaw)
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0, 0.08)], [0.012, 0.012], "wood_dark", 4)
	var loop := []
	for i in 13:
		var a := PI * 0.5 + TAU * float(i) / 12.0
		loop.append(Vector3(cos(a) * 0.1, -0.22 + sin(a) * 0.22, 0.06))
	tm.tube(loop, _radii(13, 0.008, 0.008), "leather_dark", 4)
	tm.tube([Vector3(-0.1, -0.3, 0.07), Vector3(-0.05, -0.55, 0.08), Vector3(0.05, -0.6, 0.08), Vector3(0.1, -0.3, 0.07)], [0.006, 0.006, 0.006, 0.006], "leather_dark", 4)
	tm.cyl(Vector3(0, -0.44, 0.06), 0.03, 0.01, "brass", 6)
	tm.pop()


static func wheelbarrow(tm: TownMesh, p: Vector3, yaw: float, load := "hay") -> void:
	_at(tm, p, yaw)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(0, 0.2, 0.62)))
	tm.cyl(Vector3(0, -0.04, 0), 0.2, 0.08, "wood", 12)
	tm.cyl(Vector3(0, -0.045, 0), 0.205, 0.09, "iron", 12, -1.0, false, false)
	tm.pop()
	for sx in [-1, 1]:
		tm.tube([Vector3(sx * 0.2, 0.2, 0.62), Vector3(sx * 0.25, 0.4, 0.0), Vector3(sx * 0.3, 0.55, -0.7)], [0.025, 0.025, 0.02], "wood_dark", 5)
		tm.tube([Vector3(sx * 0.22, 0.3, -0.2), Vector3(sx * 0.22, 0.0, -0.25)], [0.02, 0.02], "wood_dark", 4)
	tm.lathe(Vector3(0, 0.3, 0.05), [Vector2(0.2, 0), Vector2(0.38, 0.28), Vector2(0.35, 0.28)], 4, "boards", Vector3.ZERO, false, 1.0, PI / 4)
	tm.box(Vector3(0, 0.31, 0.05), Vector3(0.3, 0.02, 0.3), "boards", Vector3(0, 45, 0), false)
	match load:
		"hay": tm.blob(Vector3(0, 0.55, 0.05), Vector3(0.33, 0.12, 0.33), "straw", 9, 4)
		"coal": tm.blob(Vector3(0, 0.52, 0.05), Vector3(0.3, 0.1, 0.3), "coal", 8, 4)
		"apples":
			tm.blob(Vector3(0, 0.5, 0.05), Vector3(0.3, 0.07, 0.3), "apple", 8, 3)
	tm.pop()


static func spinning_wheel(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	# slanted bench on three legs
	tm.box(Vector3(0, 0.42, 0), Vector3(0.8, 0.07, 0.24), "wood", Vector3(0, 0, -8), false)
	for q in [Vector3(-0.35, 0, -0.1), Vector3(-0.35, 0, 0.1), Vector3(0.35, 0, 0)]:
		tm.tube([q, q + Vector3(0, 0.4 + (0.06 if q.x < 0 else -0.06), 0)], [0.022, 0.018], "wood_dark", 5)
	# the wheel
	var c := Vector3(-0.22, 0.78, 0)
	tm.tube(_arc(c, 0.32, 0, TAU, 20).map(func(v): return Vector3(v.x, v.y, 0)), _radii(21, 0.022, 0.022), "wood", 6)
	for k in 8:
		var a := TAU * k / 8.0
		tm.tube([c, c + Vector3(cos(a), sin(a), 0) * 0.31], [0.009, 0.007], "wood_dark", 4)
	tm.blob(c, Vector3(0.04, 0.04, 0.05), "wood_dark", 6, 3)
	for sz in [-0.06, 0.06]:
		tm.tube([Vector3(-0.22, 0.44, sz), Vector3(-0.22, 0.8, sz)], [0.016, 0.014], "wood_dark", 4)
	# flyer and distaff with wool
	tm.tube([Vector3(0.25, 0.44, 0), Vector3(0.25, 0.75, 0)], [0.016, 0.014], "wood_dark", 4)
	tm.blob(Vector3(0.25, 0.82, 0), Vector3(0.06, 0.08, 0.06), "fur_pale", 7, 4)
	tm.tube([c + Vector3(0, -0.32, 0), Vector3(0.25, 0.72, 0)], [0.002, 0.002], "rope", 3)
	tm.pop()


static func spools(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 5) -> void:
	for k in n:
		var q := p + Vector3(-0.15 + k * 0.075, 0, rng.randf_range(-0.03, 0.03))
		var m: String = ["cloth_red", "cloth_blue", "cloth_gold", "cloth_green", "cloth_purple", "cloth_teal"][rng.randi() % 6]
		tm.lathe(q, [Vector2(0, 0), Vector2(0.028, 0), Vector2(0.028, 0.012), Vector2(0.02, 0.014), Vector2(0.02, 0.07), Vector2(0.028, 0.072), Vector2(0.028, 0.084), Vector2(0, 0.084)], 8, "wood")
		tm.cyl(q + Vector3(0, 0.014, 0), 0.025, 0.056, m, 8)


static func scissors(tm: TownMesh, p: Vector3, yaw: float) -> void:
	_at(tm, p, yaw)
	for sx in [-1, 1]:
		tm.tube([Vector3(sx * 0.03, 0.006, -0.08), Vector3(0, 0.006, 0.0), Vector3(-sx * 0.012, 0.006, 0.09)], [0.006, 0.006, 0.002], "steel", 4)
		tm.tube(_arc(Vector3(0, 0, 0), 0.02, 0, TAU, 8).map(func(v): return Vector3(sx * 0.03 + v.x, 0.006, -0.1 + v.y)), _radii(9, 0.004, 0.004), "brass", 4)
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


static func pelt(tm: TownMesh, p: Vector3, yaw: float, mat := "fur", s := 1.0, rng: RandomNumberGenerator = null) -> void:
	## A hide hung flat on a wall (facing +Z) with four legs and a tail.
	_at(tm, p, yaw)
	var r := rng if rng else RandomNumberGenerator.new()
	var n := 16
	var ring := []
	for i in n:
		var a := TAU * i / n
		var rr := 1.0 + r.randf_range(-0.08, 0.08)
		for leg in [PI * 0.25, PI * 0.75, PI * 1.25, PI * 1.75]:
			rr += 0.45 * exp(-pow(angle_difference(a, leg) * 5.0, 2.0))
		ring.append(Vector3(cos(a) * 0.26 * rr * s, sin(a) * 0.36 * rr * s, 0.02))
	for i in n:
		var a: Vector3 = ring[i]
		var b: Vector3 = ring[(i + 1) % n]
		tm.tri(Vector3(0, 0, 0.05 * s), a, b, mat, [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	tm.tube([Vector3(0, -0.36 * s, 0.03), Vector3(0.04, -0.5 * s, 0.04), Vector3(0.0, -0.6 * s, 0.035)], [0.04 * s, 0.03 * s, 0.01 * s], mat, 5)
	tm.pop()


static func pelt_pile(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n := 4) -> void:
	## Hides laid one over the other: ragged outlines, edges that droop and curl.
	var y := 0.0
	for k in n:
		var m: String = ["fur", "fur_pale", "fur_dark", "fur"][k % 4]
		var turn := rng.randf() * TAU
		var c := p + Vector3(rng.randf_range(-0.05, 0.05), y, rng.randf_range(-0.04, 0.04))
		var rim := []
		var mid := []
		for i in 18:
			var a := TAU * i / 18.0
			var rr := 1.0 + rng.randf_range(-0.1, 0.06)
			for leg: float in [0.6, 2.5, 3.8, 5.7]:
				rr += 0.28 * exp(-pow(angle_difference(a, leg) * 4.0, 2.0))
			var d := Vector3(cos(a + turn) * 0.3, 0, sin(a + turn) * 0.24) * rr
			mid.append(c + d * 0.72 + Vector3(0, 0.055 + rng.randf_range(-0.006, 0.01), 0))
			rim.append(c + d + Vector3(0, rng.randf_range(0.004, 0.03), 0))
		for i in 18:
			var i2 := (i + 1) % 18
			var out: Vector3 = ((rim[i] + rim[i2]) * 0.5 - c) * Vector3(1, 0, 1)
			var lean := (out.normalized() + Vector3.UP).normalized()
			tm.tri(c + Vector3(0, 0.065, 0), mid[i], mid[i2], m, [], [Vector3.UP, (Vector3.UP * 3.0 + lean).normalized(), (Vector3.UP * 3.0 + lean).normalized()])
			tm.quad(rim[i], rim[i2], mid[i2], mid[i], m, [], [lean, lean, (Vector3.UP * 3.0 + lean).normalized(), (Vector3.UP * 3.0 + lean).normalized()])
		y += 0.042


static func antlers(tm: TownMesh, p: Vector3, yaw: float) -> void:
	## A wall trophy: shield-shaped board and a pair of antlers, facing +Z.
	_at(tm, p, yaw)
	_flat(tm, Vector3(0, 0, 0.0), Vector3(90, 0, 0), 1.0)
	tm.lathe(Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.16, 0.0), Vector2(0.158, 0.02), Vector2(0.145, 0.032), Vector2(0.13, 0.034), Vector2(0.12, 0.045), Vector2(0, 0.05)], 26, "wood_dark")
	tm.pop()
	# the brow it was cut from: bare bone, two sockets for the antlers
	J.sheet(tm, 18, 12, "bone", Vector3.BACK, Vector2(0.2, 0.2), func(u: float, v: float) -> Vector3:
		var q := Vector2(u * 2.0 - 1.0, 1.0 - v * 2.0)
		var w := lerpf(0.03, 0.062, smoothstep(-1.0, 0.3, q.y)) * sqrt(maxf(1.0 - pow(absf(q.y), 4.0), 0.0))
		return Vector3(q.x * w, -0.045 + q.y * 0.095, 0.04 + 0.055 * sqrt(maxf(1.0 - q.x * q.x, 0.0)) * (1.0 - 0.3 * q.y * q.y)))
	for sx in [-1, 1]:
		var main := [Vector3(sx * 0.04, 0.03, 0.08), Vector3(sx * 0.16, 0.12, 0.12), Vector3(sx * 0.3, 0.3, 0.12), Vector3(sx * 0.34, 0.5, 0.08)]
		tm.tube(main, [0.024, 0.019, 0.013, 0.005], "bone", 9)
		tm.blob(Vector3(sx * 0.045, 0.035, 0.083), Vector3(0.032, 0.02, 0.03), "bone", 10, 5)
		for k in 3:
			var b: Vector3 = main[k + 1] if k < 2 else main[2].lerp(main[3], 0.5)
			tm.tube([b, b + Vector3(-sx * 0.04, 0.12, 0.03)], [0.01, 0.004], "bone", 4)
	tm.pop()


static func mortar(tm: TownMesh, p: Vector3) -> void:
	J.stamp(tm, "mortar", Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, TownMesh._round_off([Vector2(0, 0), Vector2(0.062, 0), Vector2(0.068, 0.008), Vector2(0.058, 0.02), Vector2(0.074, 0.042), Vector2(0.09, 0.075), Vector2(0.097, 0.104), Vector2(0.094, 0.111), Vector2(0.084, 0.109), Vector2(0.07, 0.07), Vector2(0.045, 0.045), Vector2(0, 0.036)]), 26, "slab_stone")
		t.tube([Vector3(-0.012, 0.048, 0.0), Vector3(0.0, 0.062, 0.004), Vector3(0.05, 0.145, 0.018), Vector3(0.066, 0.172, 0.022), Vector3(0.071, 0.18, 0.024)], [0.021, 0.022, 0.013, 0.017, 0.009], "slab_stone", 14))
	tm.blob(p + Vector3(0, 0.06, 0), Vector3(0.05, 0.01, 0.05), "leaf", 6, 2)


static func balance_scale(tm: TownMesh, p: Vector3, s := 1.0) -> void:
	tm.lathe(p, [Vector2(0, 0), Vector2(0.08 * s, 0), Vector2(0.06 * s, 0.03 * s), Vector2(0.015 * s, 0.04 * s), Vector2(0.012 * s, 0.4 * s), Vector2(0.02 * s, 0.42 * s), Vector2(0, 0.43 * s)], 8, "brass")
	tm.tube([p + Vector3(-0.2, 0.4, 0) * s, p + Vector3(0, 0.42, 0) * s, p + Vector3(0.2, 0.39, 0) * s], [0.007 * s, 0.008 * s, 0.007 * s], "brass", 4)
	for sx in [-1, 1]:
		var top := p + Vector3(sx * 0.2, 0.4 - sx * 0.01, 0) * s
		for k in 3:
			var a := TAU * k / 3.0
			tm.tube([top, top + Vector3(cos(a) * 0.06, -0.18, sin(a) * 0.06) * s], [0.002, 0.002], "brass", 3)
		tm.lathe(top + Vector3(0, -0.2, 0) * s, [Vector2(0, 0), Vector2(0.065 * s, 0.015 * s), Vector2(0.07 * s, 0.022 * s)], 10, "brass")


static func alembic(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator) -> void:
	## A still: round flask over a candle, copper tube to a receiver flask.
	tm.tube([p + Vector3(-0.12, 0, -0.08), p + Vector3(-0.12, 0.09, 0)], [0.006, 0.006], "iron", 3)
	tm.tube([p + Vector3(-0.12, 0, 0.08), p + Vector3(-0.12, 0.09, 0)], [0.006, 0.006], "iron", 3)
	tm.cyl(p + Vector3(-0.12, 0.0, 0), 0.02, 0.05, "wax", 6)
	tm.blob(p + Vector3(-0.12, 0.07, 0), Vector3(0.01, 0.018, 0.01), "candle", 4, 2)
	flask(tm, p + Vector3(-0.12, 0.09, 0), ["potion_green", "potion_blue", "potion_red"][rng.randi() % 3], 1.3)
	tm.tube([p + Vector3(-0.12, 0.33, 0), p + Vector3(-0.04, 0.38, 0), p + Vector3(0.1, 0.3, 0), p + Vector3(0.16, 0.17, 0)], [0.012, 0.01, 0.009, 0.008], "copper", 6)
	flask(tm, p + Vector3(0.17, 0.0, 0), "potion_blue", 0.9)


static func herb_rack(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Drying rack on a wall: a pole with bundles and a garlic braid.
	_at(tm, p, yaw)
	tm.tube([Vector3(-0.6, 0, 0.12), Vector3(0.6, 0, 0.12)], [0.02, 0.02], "wood", 5)
	for sx in [-0.55, 0.55]:
		tm.tube([Vector3(sx, 0, 0), Vector3(sx, 0, 0.14)], [0.015, 0.015], "iron", 4)
	for k in 5:
		var x := -0.45 + k * 0.22
		herb_braid(tm, Vector3(x, 0, 0.12), rng, k == 2)
	tm.pop()


static func wreath(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	_at(tm, p, yaw)
	tm.tube(_arc(Vector3(0, 0, 0.03), 0.18, 0, TAU, 22), _radii(23, 0.022, 0.022), "bark", 6)
	for k in 40:      # sprigs bound on all the way round, each lapping the last
		var a := TAU * k / 40.0
		var c := Vector3(cos(a), sin(a), 0)
		var along := Vector3(-sin(a), cos(a), 0)
		var q := c * 0.18 + Vector3(0, 0, 0.03 + 0.02 * (k % 2))
		var tip: Vector3 = q + along * 0.075 + c * float([0.04, -0.035, 0.012][k % 3]) + Vector3(0, 0, 0.02)
		var wide := along.cross(Vector3.BACK) * 0.017
		tm.tri(q, q + (tip - q) * 0.5 + wide, tip, "leaf_dark" if k % 3 else "leaf", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
		tm.tri(q, tip, q + (tip - q) * 0.5 - wide, "leaf_dark" if k % 3 else "leaf", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for k in 6:
		var a := TAU * k / 6.0
		tm.blob(Vector3(cos(a) * 0.18, sin(a) * 0.18, 0.06), Vector3(0.025, 0.025, 0.02), ["apple", "cloth_gold"][k % 2], 5, 3)
	tm.pop()


static func vase_flowers(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, mat := "clay") -> void:
	J.turned(tm, p, TownMesh._round_off([Vector2(0, 0), Vector2(0.056, 0), Vector2(0.06, 0.01), Vector2(0.083, 0.05), Vector2(0.09, 0.09), Vector2(0.078, 0.14), Vector2(0.054, 0.185), Vector2(0.049, 0.205), Vector2(0.06, 0.235), Vector2(0.062, 0.243), Vector2(0.047, 0.24), Vector2(0.04, 0.2)]), 24, mat)
	tm.herb("flowers", p + Vector3(0, 0.22, 0), 0.5, rng.randf() * TAU, tm.Herbs.petal(rng))


static func censer(tm: TownMesh, top: Vector3) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		tm.tube([top, top + Vector3(cos(a) * 0.08, -0.6, sin(a) * 0.08)], [0.003, 0.003], "brass", 3)
	tm.lathe(top + Vector3(0, -0.78, 0), [Vector2(0, 0), Vector2(0.05, 0.01), Vector2(0.1, 0.08), Vector2(0.09, 0.15), Vector2(0.06, 0.2), Vector2(0.02, 0.24), Vector2(0, 0.24)], 9, "brass")


static func ledger(tm: TownMesh, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	## Open account book, inkwell and a little stack of coins: any counter.
	open_book(tm, p, yaw, 1.0, "leather")
	_at(tm, p, yaw)
	inkwell(tm, Vector3(0.32, 0, -0.06), rng.randf_range(0, 360))
	tm.pop()


static func key_ring(tm: TownMesh, hook: Vector3, yaw: float) -> void:
	_at(tm, hook, yaw)
	tm.tube([Vector3(0, 0, 0), Vector3(0, 0, 0.06)], [0.008, 0.008], "iron", 4)
	var c := Vector3(0, -0.07, 0.05)
	tm.tube(_arc(c, 0.06, 0, TAU, 12), _radii(13, 0.005, 0.005), "iron", 4)
	for k in 4:
		var a := -PI * 0.5 + (k - 1.5) * 0.35
		var top := c + Vector3(cos(a), sin(a), 0) * 0.06
		var dir := Vector3(cos(a) * 0.3, -1, 0.05).normalized()
		tm.tube([top, top + dir * 0.13], [0.006, 0.006], "brass", 4)
		tm.box(top + dir * 0.12 + Vector3(0.012, 0, 0), Vector3(0.025, 0.02, 0.006), "brass", Vector3.ZERO, false)
	tm.pop()


static func strongbox(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	_at(tm, p, yaw)
	tm.box(Vector3(0, 0.1 * s, 0), Vector3(0.36, 0.2, 0.24) * s, "iron", Vector3.ZERO, false)
	tm.push(Transform3D(Basis(Vector3.FORWARD, PI / 2), Vector3(-0.18 * s, 0.2 * s, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.12 * s, 0), Vector2(0.12 * s, 0.36 * s), Vector2(0, 0.36 * s)], 18, "iron", Vector3.ZERO, false, 1.0)
	tm.pop()
	for x in [-0.11, 0.11]:
		tm.box(Vector3(x * s, 0.17 * s, 0), Vector3(0.03 * s, 0.36 * s, 0.25 * s), "brass", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.17 * s, 0.125 * s), Vector3(0.05, 0.06, 0.012) * s, "brass", Vector3.ZERO, false)
	tm.pop()


static func cushion_relic(tm: TownMesh, p: Vector3, relic: String, rng: RandomNumberGenerator) -> void:
	## A velvet cushion with a relic resting on it.
	tm.blob(p + Vector3(0, 0.04, 0), Vector3(0.18, 0.045, 0.18), "cloth_crimson", 8, 4)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4
		tm.blob(p + Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2), Vector3(0.02, 0.03, 0.02), "cloth_gold", 4, 2)
	var q := p + Vector3(0, 0.08, 0)
	match relic:
		"orb":
			tm.blob(q + Vector3(0, 0.07, 0), Vector3(0.07, 0.07, 0.07), "relic", 10, 6)
			tm.cyl(q, 0.05, 0.02, "gold", 8)
		"crown":
			tm.cyl(q, 0.09, 0.05, "gold", 12, -1.0, false, false)
			for k in 6:
				var a := TAU * k / 6.0
				tm.lathe(q + Vector3(cos(a) * 0.09, 0.05, sin(a) * 0.09), [Vector2(0.015, 0), Vector2(0, 0.05)], 4, "gold")
				tm.blob(q + Vector3(cos(a) * 0.092, 0.03, sin(a) * 0.092), Vector3(0.01, 0.01, 0.01), ["gem_red", "gem_blue"][k % 2], 4, 2)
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
	## A breastplate on a short stand.
	_at(tm, p, yaw)
	tm.cyl(Vector3.ZERO, 0.12, 0.02, "wood_dark", 8)
	tm.cyl(Vector3.ZERO, 0.02, 0.3, "wood_dark", 5)
	_flat(tm, Vector3(0, 0.26, 0), Vector3.ZERO, 0.65)
	tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.16, 0.0), Vector2(0.19, 0.1), Vector2(0.22, 0.24), Vector2(0.24, 0.32), Vector2(0.12, 0.38), Vector2(0, 0.39)], 12, metal)
	tm.cyl(Vector3(0, 0.02, 0), 0.165, 0.03, "brass", 12, -1.0, false, false)
	tm.pop()
	for sx in [-1, 1]:
		tm.blob(Vector3(sx * 0.2, 0.6, 0), Vector3(0.09, 0.06, 0.1), metal, 7, 4)
	tm.pop()


## The stall itself, and its own versions of a few wares (loaded late: it uses us too).
static func _market() -> GDScript:
	return load("res://scripts/outpost/town/market_stall.gd")


## What a market stall sells, laid out in the stall's frame (counter top at
## y 1.08, z 0.5..1.35; back wall face at z -0.95; shelves at y 1.53).
## Goods on a stall's counter are drawn this much larger than life, so a
## player walking the street can read them (a 2 cm gem is invisible at 3 m).
const J := preload("res://scripts/outpost/town/joinery.gd")
const STALL_DISPLAY := 1.3


## Draws what follows scaled by STALL_DISPLAY about its foot p (pair with tm.pop()).
static func _zoom(tm: TownMesh, p: Vector3) -> void:
	tm.push(Transform3D(Basis().scaled(Vector3.ONE * STALL_DISPLAY), p * (1.0 - STALL_DISPLAY)))


static func stall_wares(tm: TownMesh, kind: String, w: float, rng: RandomNumberGenerator) -> void:
	var top := 1.08
	var cz := 0.95
	var shelf := 1.53
	var back := -0.94
	var xs := [-w / 2 + 0.45, -w / 4, 0.0, w / 4, w / 2 - 0.45]
	match kind:
		"plate":
			_zoom(tm, Vector3(xs[0] + 0.1, top, cz))
			_market().cuirass(tm, Vector3(xs[0] + 0.1, top, cz), 10, "steel")
			tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.15, top, cz + 0.1))
			_market().helm(tm, Vector3(xs[1] + 0.15, top, cz + 0.1), -20, "steel", 1)
			tm.pop()
			_zoom(tm, Vector3(xs[3] - 0.1, top, cz - 0.05))
			_market().helm(tm, Vector3(xs[3] - 0.1, top, cz - 0.05), 25, "iron", 2)
			tm.pop()
			_zoom(tm, Vector3(xs[4] - 0.1, top, cz))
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
					_zoom(tm, Vector3(x, top + 0.155, cz + 0.05))
					sword(tm, Vector3(x, top + 0.155, cz + 0.05), 0, Vector3(-70, 0, 0), rng.randf_range(0.42, 0.5), ["steel", "steel", "iron"][k % 3])
					tm.pop()
				else:
					_zoom(tm, Vector3(x, top + 0.10, cz + 0.2))
					axe(tm, Vector3(x, top + 0.10, cz + 0.2), 0, Vector3(-70, 0, 0), 0.42)
					tm.pop()
			for sx in [-1, 1]:
				sword(tm, Vector3(sx * 0.95 - 0.25, 1.55, back + 0.03), 0, Vector3(0, 0, -40), 0.85)
				sword(tm, Vector3(sx * 0.95 + 0.25, 1.55, back + 0.035), 0, Vector3(0, 0, 40), 0.85)
				round_shield(tm, Vector3(sx * 0.95, 1.85, back + 0.06), 0, "boards_red", 0.25)
		"loot":
			_zoom(tm, Vector3(xs[0], top, cz))
			sack(tm, Vector3(xs[0], top, cz), 20, "sackcloth", 0.75, true)
			tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.1, top, cz))
			coin_heap(tm, Vector3(xs[1] + 0.1, top, cz), 0.16, rng)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, cz + 0.05))
			_market().helm(tm, Vector3(0.0, top, cz + 0.05), 40, "iron", 1)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz))
			gems(tm, Vector3(xs[3], top, cz), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz))
			strongbox(tm, Vector3(xs[4], top, cz), -15, 0.9)
			tm.pop()
			_market().hides(tm, Vector3(-1.1, shelf, -0.8), rng, 2)
			coin_pouch(tm, Vector3(0.0, shelf, -0.8))
			sword(tm, Vector3(0.95, shelf + 0.02, -0.8), 90, Vector3(-90, 0, 0), 0.55, "steel")
		"relics":
			_zoom(tm, Vector3(xs[1], top, cz))
			cushion_relic(tm, Vector3(xs[1], top, cz), "orb", rng)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz))
			cushion_relic(tm, Vector3(xs[3], top, cz), "crown", rng)
			tm.pop()
			_zoom(tm, Vector3(xs[0] + 0.05, top, cz))
			_market().skull(tm, Vector3(xs[0] + 0.05, top, cz), 20)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, cz + 0.2))
			candle(tm, Vector3(0.0, top, cz + 0.2), 0.18)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz))
			crystal_cluster(tm, Vector3(xs[4], top, cz), rng, 0.6, "relic")
			tm.pop()
			for x in [-1.1, 0.0, 1.1]:
				crystal_cluster(tm, Vector3(x, shelf, -0.82), rng, 0.45)
		"maps":
			_zoom(tm, Vector3(-0.4, top, cz))
			open_book(tm, Vector3(-0.4, top, cz), 6, 1.0, "leather")
			tm.pop()
			_zoom(tm, Vector3(0.2, top + 0.035, cz))
			dividers(tm, Vector3(0.2, top + 0.035, cz), 30)
			tm.pop()
			for k in 4:
				_zoom(tm, Vector3(xs[4] - 0.25, top + (k / 2) * 0.07, cz - 0.1 + (k % 2) * 0.09))
				scroll(tm, Vector3(xs[4] - 0.25, top + (k / 2) * 0.07, cz - 0.1 + (k % 2) * 0.09), 90 + rng.randf_range(-6, 6), 0.42)
				tm.pop()
			_zoom(tm, Vector3(xs[0], top, cz))
			basket(tm, Vector3(xs[0], top, cz), "scrolls", rng, 1.0)
			tm.pop()
			_market().chart(tm, Vector3(-0.8, 1.95, back), Vector2(0.9, 0.6), rng)
			_market().chart(tm, Vector3(0.85, 1.9, back), Vector2(0.7, 0.5), rng)
		"brews":
			for k in 9:
				var x := -w * 0.38 + k * w * 0.095
				if k % 3 == 1:
					_zoom(tm, Vector3(x, top, cz + rng.randf_range(-0.12, 0.12)))
					bottle(tm, Vector3(x, top, cz + rng.randf_range(-0.12, 0.12)), ["glass_green", "glass_amber"][k % 2])
					tm.pop()
				else:
					_zoom(tm, Vector3(x, top, cz + rng.randf_range(-0.15, 0.15)))
					flask(tm, Vector3(x, top, cz + rng.randf_range(-0.15, 0.15)), ["potion_red", "potion_green", "potion_blue"][k % 3], rng.randf_range(0.9, 1.3))
					tm.pop()
			alembic(tm, Vector3(0.0, shelf, -0.8), rng)
			for x in [-1.1, 1.1]:
				for k in 3:
					jar(tm, Vector3(x - 0.18 + k * 0.18, shelf, -0.82), ["clay", "glass_green", "stone_warm"][k], 0.7)
		"furs":
			_zoom(tm, Vector3(xs[1], top, cz))
			_market().hides(tm, Vector3(xs[1], top, cz), rng, 4)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz))
			_market().hides(tm, Vector3(xs[3], top, cz), rng, 3)
			tm.pop()
			for x in [-0.95, 0.95]:
				_market().hide(tm, Transform3D(Basis(), Vector3(x, 1.65, back)), 1.0, ["fur", "fur_dark", "fur_pale"][rng.randi() % 3], rng)
			antlers(tm, Vector3(0, 2.0, back), 0)
		"gems":
			_zoom(tm, Vector3(xs[1], top, cz))
			gems(tm, Vector3(xs[1], top, cz), rng, 7)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top, cz))
			gems(tm, Vector3(xs[3], top, cz), rng, 6)
			tm.pop()
			_zoom(tm, Vector3(0, top, cz - 0.1))
			balance_scale(tm, Vector3(0, top, cz - 0.1), 0.6)
			tm.pop()
			_zoom(tm, Vector3(xs[0], top, cz))
			rough_ore(tm, Vector3(xs[0], top, cz), rng)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz))
			crystal_cluster(tm, Vector3(xs[4], top, cz), rng, 0.6, "gem_green")
			tm.pop()
			for x in [-1.1, 0.0, 1.1]:
				rough_ore(tm, Vector3(x, shelf, -0.8), rng, ["gem_red", "gem_blue", "gem_violet"][rng.randi() % 3])
		"bolts":
			_zoom(tm, Vector3(-0.5, top, cz))
			crossbow(tm, Vector3(-0.5, top, cz), 75)
			tm.pop()
			_zoom(tm, Vector3(0.4, top, cz + 0.05))
			crossbow(tm, Vector3(0.4, top, cz + 0.05), 100)
			tm.pop()
			for x in [-0.95, 0.95]:
				bow(tm, Vector3(x, 1.75, back + 0.04), 0, Vector3(0, 0, 8.0 * signf(x)), 1.3, x > 0.0)
			quiver(tm, Vector3(0.0, 2.1, back), 0, rng)
			TownFurniture.barrel(tm, Vector3(w / 2 + 0.55, 0, 0.95))
			arrow_sheaf(tm, Vector3(w / 2 + 0.55, 0.6, 0.95), rng, 14)
		"charms":
			for k in 3:
				_zoom(tm, Vector3(-0.9 + k * 0.9, top, cz))
				amulet_stand(tm, Vector3(-0.9 + k * 0.9, top, cz), rng)
				tm.pop()
			_zoom(tm, Vector3(xs[0], top, cz + 0.15))
			candle(tm, Vector3(xs[0], top, cz + 0.15), 0.16)
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz + 0.15))
			candle(tm, Vector3(xs[4], top, cz + 0.15), 0.2)
			tm.pop()
			wreath(tm, Vector3(0, 1.95, back), 0, rng)
			for x in [-1.1, 1.1]:
				_market().skull(tm, Vector3(x, shelf, -0.82), 0, 0.9)
		"rations":
			for k in 3:
				_zoom(tm, Vector3(xs[0] + k * 0.16, top, cz))
				loaf(tm, Vector3(xs[0] + k * 0.16, top, cz), 90 + rng.randf_range(-15, 15))
				tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.1, top, cz))
			cheese(tm, Vector3(xs[1] + 0.1, top, cz), 0.15, true)
			tm.pop()
			_zoom(tm, Vector3(0.56, top, cz - 0.1))
			basket(tm, Vector3(0.56, top, cz - 0.1), "apples", rng)
			tm.pop()
			_zoom(tm, Vector3(xs[3] + 0.1, top + 0.1, cz + 0.18))
			tm.push(Transform3D(Basis.from_euler(Vector3(0, 0.5, PI * 0.5 - 0.06)), Vector3(xs[3] - 0.2, top + 0.10, cz + 0.20)))
			_market().ham(tm, Vector3.ZERO, 0.8, rng)
			tm.pop()
			tm.pop()
			_zoom(tm, Vector3(xs[4], top, cz))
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
			_zoom(tm, Vector3(xs[0] + 0.1, top, cz))
			rope_coil(tm, Vector3(xs[0] + 0.1, top, cz), 0.2)
			tm.pop()
			_zoom(tm, Vector3(xs[0] + 0.1, top + 0.12, cz))
			rope_coil(tm, Vector3(xs[0] + 0.1, top + 0.12, cz), 0.18)
			tm.pop()
			_zoom(tm, Vector3(xs[1] + 0.25, top, cz))
			rope_coil(tm, Vector3(xs[1] + 0.25, top, cz), 0.17)
			tm.pop()
			_zoom(tm, Vector3(0.1, top + 0.03, cz + 0.2))
			pickaxe(tm, Vector3(0.1, top + 0.03, cz + 0.2), 0, Vector3(-90, 0, 0))
			tm.pop()
			_zoom(tm, Vector3(xs[4] - 0.22, top, cz))
			backpack(tm, Vector3(xs[4] - 0.22, top, cz), -20, rng)
			tm.pop()
			for x in [-0.95, 0.95]:
				hanging_coil(tm, Vector3(x, 2.0, back), 0.2)
		"cloth":
			for k in 4:
				_zoom(tm, Vector3(-w * 0.35, top + (k / 2) * 0.13, cz - 0.15 + (k % 2) * 0.15))
				cloth_roll(tm, Vector3(-w * 0.35, top + (k / 2) * 0.13, cz - 0.15 + (k % 2) * 0.15), 0, ["cloth_red", "cloth_blue", "cloth_green", "cloth_purple"][k], 0.75)
				tm.pop()
			# (low in the middle: the keeper stands there)
			_zoom(tm, Vector3(-0.58, top, cz + 0.1))
			folded_cloth(tm, Vector3(-0.58, top, cz + 0.1), 6, rng, 3)
			tm.pop()
			_zoom(tm, Vector3(xs[4] - 0.05, top, cz))
			spools(tm, Vector3(xs[4] - 0.05, top, cz), rng, 5)
			tm.pop()
			for x in [-1.1, 0.0, 1.1]:
				folded_cloth(tm, Vector3(x, shelf, -0.82), 0, rng, 3)
		"shields":
			for k in 3:
				round_shield(tm, Vector3(-1.0 + k * 1.0, 1.85, back + 0.02), 0, ["boards_red", "boards_blue", "boards"][k], 0.32)
			_zoom(tm, Vector3(xs[0] + 0.1, top + 0.3, cz - 0.25))
			heater_shield(tm, Vector3(xs[0] + 0.1, top + 0.3, cz - 0.25), 0, "cloth_blue", 0.75)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top + 0.05, cz))
			round_shield(tm, Vector3(xs[3], top + 0.05, cz), 0, "boards_red", 0.3, -90)
			tm.pop()
			_zoom(tm, Vector3(xs[3], top + 0.12, cz))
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
	# [dye, weave, how much of the counter, where its middle is]
	var cloth: Array = {"plate": [Color(0.36, 0.10, 0.10), 5, 0.62, -0.1], "loot": [Color(0.50, 0.38, 0.20), 4, 0.5, 0.3], "relics": [Color(0.27, 0.12, 0.28), 5, 0.74, 0.0],
		"maps": [Color(0.18, 0.25, 0.35), 0, 0.56, -0.25], "gems": [Color(0.14, 0.16, 0.26), 5, 0.72, 0.05], "charms": [Color(0.30, 0.16, 0.32), 4, 0.66, 0.0],
		"brews": [Color(0.30, 0.34, 0.20), 2, 0.6, 0.1], "rations": [Color(0.72, 0.65, 0.50), 4, 0.66, 0.05], "bolts": [Color(0.36, 0.30, 0.20), 0, 0.45, 0.1],
		"cloth": [Color(0.66, 0.58, 0.44), 0, 0.5, 0.2]}.get(kind, [])
	if not cloth.is_empty():
		_market().runner(tm, w * 0.5 * float(cloth[2]), top + 0.002, cloth[0], cloth[1], w * 0.5 * float(cloth[3]), w)
	match kind:
		"plate":
			for x: float in [-0.36, 0.98]:
				_zoom(tm, Vector3(x, top, f - 0.02))
				_market().helm(tm, Vector3(x, top, f - 0.02), rng.randf_range(-25, 25), ["steel", "brass"][int(x > 0.0)], 2)
				tm.pop()
			for x: float in [-0.25, 0.1]:
				_zoom(tm, Vector3(x, top + 0.012, f + 0.03))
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
				_zoom(tm, Vector3(w * 0.26 + k * 0.2, top + 0.03, f))
				hammer(tm, Vector3(w * 0.26 + k * 0.2, top + 0.03, f), 0, Vector3(-90, 0, 0), 0.36)
				tm.pop()
			for k in 4:
				_zoom(tm, Vector3(-w * 0.43 + k * 0.09, top + 0.02, f + 0.05))
				sword(tm, Vector3(-w * 0.43 + k * 0.09, top + 0.02, f + 0.05), 0, Vector3(-90, 0, 0), 0.32)
				tm.pop()
			spear_bundle(tm, side, rng, 7)
			round_shield(tm, Vector3(w * 0.3, 0.36, 1.5), 0, "boards_red", 0.34, -12)
		"loot":
			_zoom(tm, Vector3(-w * 0.42, top, f))
			boots(tm, Vector3(-w * 0.42, top, f), 20)
			tm.pop()
			_zoom(tm, Vector3(0.28, top, f))
			goblet(tm, Vector3(0.28, top, f), "gold")
			tm.pop()
			_zoom(tm, Vector3(0.4, top, f - 0.12))
			goblet(tm, Vector3(0.4, top, f - 0.12), "brass")
			tm.pop()
			_zoom(tm, Vector3(0.1, top, f - 0.02))
			coins(tm, Vector3(0.1, top, f - 0.02), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(w * 0.1, top, b))
			book_stack(tm, Vector3(w * 0.1, top, b), rng, 4)
			tm.pop()
			_zoom(tm, Vector3(w * 0.36, top, f))
			_market().skull(tm, Vector3(w * 0.36, top, f), -20, 0.9)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.2, top, b))
			amulet_stand(tm, Vector3(-w * 0.2, top, b), rng)
			tm.pop()
			_zoom(tm, Vector3(w * 0.28, top, f - 0.05))
			tankard(tm, Vector3(w * 0.28, top, f - 0.05), 40)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.34, top + 0.03, f))
			scroll(tm, Vector3(-w * 0.34, top + 0.03, f), 80, 0.36)
			tm.pop()
			heater_shield(tm, Vector3(0.0, 1.95, back + 0.02), 0, "cloth_purple", 0.8)
			spear_bundle(tm, side, rng, 4)
		"relics":
			_zoom(tm, Vector3(-0.46, top, b))
			cushion_relic(tm, Vector3(-0.46, top, b), "orb", rng)
			tm.pop()
			_zoom(tm, Vector3(-0.42, top, f))
			open_book(tm, Vector3(-0.42, top, f), 12, 0.8, "leather_dark")
			tm.pop()
			for x: float in [-w * 0.38, w * 0.3, 0.3]:
				_zoom(tm, Vector3(x, top, f))
				candle(tm, Vector3(x, top, f), rng.randf_range(0.1, 0.24))
				tm.pop()
			_zoom(tm, Vector3(w * 0.13, top, b))
			amulet_stand(tm, Vector3(w * 0.13, top, b), rng)
			tm.pop()
			_zoom(tm, Vector3(0.48, top, f - 0.05))
			goblet(tm, Vector3(0.48, top, f - 0.05), "gold")
			tm.pop()
			_zoom(tm, Vector3(w * 0.4, top, f))
			goblet(tm, Vector3(w * 0.4, top, f), "brass")
			tm.pop()
			_market().pole(tm, Vector3(-w * 0.5 - 0.32, 2.445, 0.78), Vector3(w * 0.5 + 0.34, 2.45, 0.82), 0.034, 0.028, rng, "timber", 0.4)
			for sx: float in [-1.0, 1.0]:
				_market().lash(tm, Vector3(sx * (w * 0.5 + 0.18), 2.43, 0.8), Vector3.RIGHT, 0.042, rng, 3)
				censer(tm, Vector3(sx * 1.15, 2.45, 0.8))
			_market().chart(tm, Vector3(0.0, 1.95, back), Vector2(0.8, 0.55), rng)
		"maps":
			for k in 7:
				_zoom(tm, Vector3(-w * 0.2 + k * 0.1, top + 0.03, b + rng.randf_range(-0.02, 0.02)))
				scroll(tm, Vector3(-w * 0.2 + k * 0.1, top + 0.03, b + rng.randf_range(-0.02, 0.02)), rng.randf_range(-8, 8), rng.randf_range(0.26, 0.4), Vector3.ZERO, ["cloth_red", "cloth_blue", "cloth_gold"][k % 3])
				tm.pop()
			_zoom(tm, Vector3(w * 0.17, top, f - 0.1))
			book_stack(tm, Vector3(w * 0.17, top, f - 0.1), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, f + 0.05))
			inkwell(tm, Vector3(0.0, top, f + 0.05), 0)
			tm.pop()
			_zoom(tm, Vector3(0.0, top + 0.05, f + 0.05))
			quill(tm, Vector3(0.0, top + 0.05, f + 0.05), 30)
			tm.pop()
			_market().chart(tm, Vector3(0.05, 2.0, back), Vector2(0.55, 0.42), rng)
			for x: float in [-1.1, 0.0, 1.1]:
				for k in 3:
					scroll(tm, Vector3(x - 0.14 + k * 0.14, 1.57, -0.82), rng.randf_range(-6, 6), 0.3)
			basket(tm, side, "scrolls", rng, 1.5)
		"brews":
			for k in 8:
				_zoom(tm, Vector3(-w * 0.4 + k * w * 0.115, top, b - 0.05))
				bottle(tm, Vector3(-w * 0.4 + k * w * 0.115, top, b - 0.05), ["glass_green", "glass_amber", "glass_dark"][k % 3], rng.randf_range(0.85, 1.25))
				tm.pop()
			for k in 4:
				_zoom(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f + 0.04))
				flask(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f + 0.04), ["potion_blue", "potion_green", "potion_red"][k % 3], rng.randf_range(0.6, 0.8))
				tm.pop()
			_zoom(tm, Vector3(w * 0.42, top, f))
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
			_zoom(tm, Vector3(0.0, top, f - 0.05))
			boots(tm, Vector3(0.0, top, f - 0.05), -10)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.42, top, 0.95))
			boots(tm, Vector3(-w * 0.42, top, 0.95), 25)
			tm.pop()
			_zoom(tm, Vector3(0.0, top, b + 0.05))
			_market().hides(tm, Vector3(0.0, top, b + 0.05), rng, 2)
			tm.pop()
			for x: float in [-1.1, 0.0, 1.1]:
				_market().hides(tm, Vector3(x, 1.53, -0.82), rng, 2)
			_market().hides(tm, side + Vector3(0, 0.02, 0), rng, 6)
		"gems":
			for k in 4:
				_zoom(tm, Vector3(-w * 0.34 + k * w * 0.2, top, [f, b][k % 2]))
				gems(tm, Vector3(-w * 0.34 + k * w * 0.2, top, [f, b][k % 2]), rng, 6)
				tm.pop()
			for k in 3:
				_zoom(tm, Vector3(-w * 0.2 + k * w * 0.24, top, b))
				crystal_cluster(tm, Vector3(-w * 0.2 + k * w * 0.24, top, b), rng, rng.randf_range(0.5, 0.8), ["gem_blue", "gem_violet", "gem_red"][k])
				tm.pop()
			_zoom(tm, Vector3(0.25, top, f))
			coins(tm, Vector3(0.25, top, f), rng, 4)
			tm.pop()
			_zoom(tm, Vector3(w * 0.42, top, f))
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
				arrow(tm, Vector3(-w * 0.42 + rng.randf_range(0, 0.06), top + 0.02 + (k % 3) * 0.014, f - 0.09 + k * 0.017), Vector3(1, 0, rng.randf_range(-0.04, 0.04)), 0.7, ["feather", "cloth_red"][int(k > 5)])
			for k in 8:
				arrow(tm, Vector3(w * 0.22 + rng.randf_range(0, 0.04), top + 0.02, f - 0.1 + k * 0.022), Vector3(1, 0, rng.randf_range(-0.05, 0.05)), 0.4)
			_zoom(tm, Vector3(0.0, top, b))
			spools(tm, Vector3(0.0, top, b), rng, 5)
			tm.pop()
			_zoom(tm, Vector3(w * 0.36, top, b + 0.05))
			rope_coil(tm, Vector3(w * 0.36, top, b + 0.05), 0.12, 3)
			tm.pop()
			bow(tm, Vector3(side.x + 0.25, 0.78, 1.36), 0, Vector3(-8, 0, 6), 1.45, true)
		"charms":
			braid_pole(tm, w)
			for x: float in [-0.40, -0.31, -0.22, 0.22, 0.31, 0.40]:
				herb_braid(tm, Vector3(x * w, 2.5, 0.9), rng, x == -0.31)
			for k in 4:
				_zoom(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f))
				flask(tm, Vector3(-w * 0.3 + k * w * 0.2, top, f), ["potion_blue", "potion_red"][k % 2], 0.7)
				tm.pop()
			for k in 3:
				_zoom(tm, Vector3(-w * 0.22 + k * w * 0.2, top, b - 0.04))
				crystal_cluster(tm, Vector3(-w * 0.22 + k * w * 0.2, top, b - 0.04), rng, 0.45, ["relic", "crystal", "gem_green"][k])
				tm.pop()
			for x: float in [-0.75, 0.75]:
				wreath(tm, Vector3(x, 2.0, back), 0, rng)
			_market().skull(tm, Vector3(0.0, 1.53, -0.82), 10, 0.8)
			candle_stand(tm, side, 1.2)
		"rations":
			for k in 4:
				_zoom(tm, Vector3(-w * 0.4 + k * 0.23, top, b))
				round_loaf(tm, Vector3(-w * 0.4 + k * 0.23, top, b), rng.randf_range(0.8, 1.0))
				tm.pop()
			for k in 3:
				_zoom(tm, Vector3(-w * 0.16 + k * 0.3, top, f))
				pie(tm, Vector3(-w * 0.16 + k * 0.3, top, f), ["apple", "cherry", "apple"][k])
				tm.pop()
			for k in 2:
				_zoom(tm, Vector3(w * 0.14, top + k * 0.09, b + 0.02))
				cheese(tm, Vector3(w * 0.14, top + k * 0.09, b + 0.02), 0.17 - k * 0.03)
				tm.pop()
			for k in 5:
				_zoom(tm, Vector3(w * 0.22 + k * 0.14, top, b - 0.02))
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
			_zoom(tm, Vector3(w * 0.27, top, f - 0.04))
			boots(tm, Vector3(w * 0.27, top, f - 0.04), 15)
			tm.pop()
			_zoom(tm, Vector3(w * 0.16, top, b + 0.05))
			rope_coil(tm, Vector3(w * 0.16, top, b + 0.05), 0.15, 3)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.1, top, b))
			rope_coil(tm, Vector3(-w * 0.1, top, b), 0.13, 5)
			tm.pop()
			_zoom(tm, Vector3(w * 0.1, top + 0.02, f))
			tongs(tm, Vector3(w * 0.1, top + 0.02, f), 0, Vector3(-90, 0, 0))
			tm.pop()
			for k in 2:
				pickaxe(tm, side + Vector3(0.3, 0.02, -0.3 + k * 0.3), 90, Vector3(12, 0, 0))
			bucket(tm, side + Vector3(-0.1, 0, 0.4), false)
		"cloth":
			for k in 6:
				_zoom(tm, Vector3(0.84 + (k % 3) * 0.02, top + (k / 3) * 0.13, b - 0.02 + (k % 3) * 0.14))
				cloth_roll(tm, Vector3(0.84 + (k % 3) * 0.02, top + (k / 3) * 0.13, b - 0.02 + (k % 3) * 0.14), 0, ["cloth_rose", "cloth_teal", "cloth_gold", "cloth_orange", "cloth_crimson", "cloth_sky"][k], 0.5)
				tm.pop()
			for x: float in [-0.85, 0.0, 0.85]:
				cloak_on_peg(tm, Vector3(x, 2.1, back), 0, ["cloth_crimson", "cloth_green", "cloth_blue"][rng.randi() % 3])
			_zoom(tm, Vector3(w * 0.38, top, b + 0.05))
			folded_cloth(tm, Vector3(w * 0.38, top, b + 0.05), -8, rng, 6)
			tm.pop()
			_zoom(tm, Vector3(w * 0.22, top + 0.01, f + 0.05))
			scissors(tm, Vector3(w * 0.22, top + 0.01, f + 0.05), 20)
			tm.pop()
			hat_on_peg(tm, Vector3(0.45, 2.15, back), 0)
			basket(tm, side, "yarn", rng, 1.6)
		"shields":
			for k in 2:
				_zoom(tm, Vector3(-0.48 + k * 0.94, top, f - 0.1))
				_market().helm(tm, Vector3(-0.48 + k * 0.94, top, f - 0.1), rng.randf_range(-30, 30), ["iron", "steel"][k], 0)
				tm.pop()
			for k in 2:
				round_shield(tm, Vector3(-0.4 + k * 0.85, 0.36, 1.5), 0, ["boards_blue", "boards"][k], 0.34, -12)
			_zoom(tm, Vector3(w * 0.42, top + 0.3, 0.68))
			heater_shield(tm, Vector3(w * 0.42, top + 0.3, 0.68), 0, "cloth_green", 0.75)
			tm.pop()
			_zoom(tm, Vector3(-w * 0.17, top + 0.3, 0.72))
			heater_shield(tm, Vector3(-w * 0.17, top + 0.3, 0.72), 0, "cloth_crimson", 0.75)
			tm.pop()
