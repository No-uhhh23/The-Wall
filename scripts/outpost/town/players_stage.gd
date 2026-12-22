extends RefCounted
## The Players' Stand: a round stage the town's musicians put up themselves, in
## the market's way of building (MarketStall): field stone, planks sawn to
## length by eye, barked poles and a patched tent cloth, their things left lying
## about. TownBuilder builds it with the town; PlayersStand adds the words, the
## light and what you can do there. The open side is +Z.

const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")

const AT := Vector2(6, -80)          # by the end of Lantern Way, clear of the lines people walk
const YAW := -90.0                   # degrees; the open side faces the street
const ROOM := Vector2(3.4, 3.9)      # half size of what the stage and its listeners take up,
const ROOM_AT := Vector2(4.8, -80)   # round this middle
const R := 2.3
const FLOOR := 0.42
const POSTS := R - 0.16
const EAVE := FLOOR + 2.34           # where the cloth leaves the ring of beams
const OUT := R + 0.30
const TIP := EAVE + 1.45
const MADDER := Color(0.41, 0.17, 0.13)
const FLAX := Color(0.70, 0.62, 0.46)
const SIGN := Transform3D(Basis(Vector3(0.9998, -0.0192, 0), Vector3(0.0192, 0.9998, 0), Vector3.BACK), Vector3(0.03, EAVE - 0.36, R + 0.62))


static func build(tm: TownMesh, pos: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 80
	tm.push_at(pos, YAW)
	var was := tm.fine
	tm.fine = 1.6
	_floor(tm, rng)
	_frame(tm, rng)
	_canopy(tm, rng)
	_sign(tm, rng)
	_instruments(tm, rng)
	_lived_in(tm, rng)
	tm.fine = was
	tm.pop()
	tm.mottle_goods()


## What throws the stage's shadow (see MarketStall.shade).
static func shade(tm: TownMesh, pos: Vector3) -> void:
	tm.push_at(pos, YAW)
	var noise := FastNoiseLite.new()
	noise.seed = 81
	noise.frequency = 1.0
	var under := Vector3(0, -0.07, 0)
	for i in 24:
		var a := TAU * i / 24.0
		var b := TAU * (i + 1) / 24.0
		for j in 5:
			Stall.sheet_quad(tm, _cloth_at(noise, a, j / 5.0) + under, _cloth_at(noise, b, j / 5.0) + under, _cloth_at(noise, b, (j + 1) / 5.0) + under, _cloth_at(noise, a, (j + 1) / 5.0) + under)
	for i in 6:
		tm.tube([_ring(i, POSTS, 0.0), _ring(i, POSTS - 0.05, EAVE)], [0.066, 0.05], "timber", 4)
	tm.cyl(Vector3(0, -0.2, 0), R - 0.14, FLOOR + 0.12, "timber", 16)
	tm.box(SIGN.origin, Vector3(2.3, 0.36, 0.03), "timber", Vector3.ZERO, false)
	tm.pop()


static func _ring(i: float, r: float, y: float) -> Vector3:
	var a := TAU * (i + 0.5) / 6.0 - PI / 2.0       # posts either side of the open front
	return Vector3(cos(a) * r, y, sin(a) * r)


static func _floor(tm: TownMesh, rng: RandomNumberGenerator) -> void:
	var sh := CylinderShape3D.new()
	sh.radius = R + 0.02
	sh.height = FLOOR + 0.5
	tm.add_shape(sh, Transform3D(Basis(), Vector3(0, (FLOOR - 0.5) * 0.5, 0)))
	tm.cyl(Vector3(0, -0.5, 0), R - 0.12, 0.5 + FLOOR - 0.07, "void", 20)
	# field stones, no two alike, laid dry in two courses with small ones wedged in
	for course in 3:
		var a := rng.randf()
		var end := a + TAU
		while a < end - 0.05:
			var l := rng.randf_range(0.24, 0.52) if course < 2 else rng.randf_range(0.08, 0.15)
			l = minf(l, (end - a) * R)
			var mid := a + l * 0.5 / R
			var h: float = [0.17, 0.15, 0.06][course]
			var y: float = [0.02, 0.24, 0.13][course] + rng.randf_range(-0.02, 0.02)
			tm.push(Transform3D(Basis(Vector3.UP, -mid + PI / 2.0), Vector3(cos(mid) * (R - 0.02), y, sin(mid) * (R - 0.02))))
			if course < 2:
				tm.hewn(Vector3.ZERO, Vector3(l * 1.0 - 0.012, h * 1.42 * rng.randf_range(0.88, 1.06), rng.randf_range(0.24, 0.36)), "stone_warm" if rng.randf() < 0.7 else "stone",
					Vector3(rng.randf_range(-3, 3), rng.randf_range(-4, 4), rng.randf_range(-3, 3)), false, rng.randf_range(0.1, 0.35))
			else:
				tm.blob(Vector3(0, 0, 0.05), Vector3(l * 0.54, h, 0.12), "boulder", 6, 3)
			tm.pop()
			a += l / R if course < 2 else rng.randf_range(0.3, 0.7)
	# planks across, cut to the round by eye
	var z := -R
	while z < R - 0.04:
		var d := minf(rng.randf_range(0.16, 0.29), R - z)
		var m := z + d * 0.5
		var half := sqrt(maxf(R * R - m * m, 0.03)) + 0.05
		var joints := [-half - rng.randf_range(-0.03, 0.05)]
		if half > 1.3:
			joints.append(rng.randf_range(-0.8, 0.8))
		joints.append(half + rng.randf_range(-0.03, 0.05))
		for k in joints.size() - 1:
			var lift := rng.randf_range(-0.005, 0.004)
			Stall.plank(tm, Vector3(joints[k] + 0.004, FLOOR - 0.03 + lift, m), Vector3(joints[k + 1] - 0.004, FLOOR - 0.03 + lift, m), Vector3.UP, d - rng.randf_range(0.006, 0.016), 0.06,
				["boards", "boards", "boards_grey", "timber"][rng.randi() % 4], rng, 0.5)
			for x: float in [joints[k] + 0.08, joints[k + 1] - 0.08]:
				tm.blob(Vector3(x, FLOOR + 0.001 + lift, m + rng.randf_range(-0.03, 0.03)), Vector3(0.011, 0.005, 0.011), "iron", 5, 2)
		z += d
	# one worn stone to step up by, a smaller one beside it
	tm.hewn(Vector3(0.05, 0.08, R + 0.32), Vector3(1.35, 0.24, 0.5), "stone_warm", Vector3(0, 2.5, 0.8))
	tm.blob(Vector3(0.92, 0.03, R + 0.24), Vector3(0.2, 0.12, 0.16), "boulder", 7, 4)


static func _frame(tm: TownMesh, rng: RandomNumberGenerator) -> void:
	for i in 6:
		var foot := _ring(i, POSTS, -0.1)
		var top := _ring(i, POSTS - 0.05, EAVE + 0.14)
		Stall.pole(tm, foot, top, 0.088, 0.062, rng, "timber", 2.4)
		var c := CylinderShape3D.new()
		c.radius = 0.08
		c.height = EAVE
		tm.add_shape(c, Transform3D(Basis(), _ring(i, POSTS, EAVE * 0.5)))
		# ring beams, each longer than it need be and lashed over the last
		var a := _ring(i, POSTS - 0.02, EAVE - 0.05)
		var b := _ring(i + 1, POSTS - 0.02, EAVE - 0.03)
		var past := (b - a).normalized() * rng.randf_range(0.10, 0.16)
		Stall.pole(tm, a - past, b + past, 0.05, 0.042, rng, "timber", 1.5)
		Stall.lash(tm, _ring(i, POSTS - 0.04, EAVE - 0.05), Vector3.UP, 0.085, rng, 5)
		# rafters up to where they are all tied together
		Stall.pole(tm, _ring(i, OUT - 0.10, EAVE - 0.01), _ring(i + 0.12, 0.05, TIP + rng.randf_range(0.10, 0.24)), 0.04, 0.03, rng, "timber", 0.5)
		# a rope to lean on everywhere but the front, with a cross pole at the back
		if i != 2:
			var lo := _ring(i, POSTS, FLOOR + 0.86)
			var hi := _ring(i + 1, POSTS, FLOOR + 0.84)
			if i in [4, 5]:
				Stall.pole(tm, lo, hi, 0.036, 0.03, rng)
			else:
				Stall.line(tm, lo, hi, 0.07, 0.017)
			Stall.lash(tm, lo, Vector3.UP, 0.088, rng, 3)
		if i in [2, 3]:
			Stall.lash(tm, _ring(i, POSTS, FLOOR + 0.86), Vector3.UP, 0.088, rng, 3)
		# stones wedged against the foot
		for k in 3:
			var s := rng.randf_range(0.05, 0.09)
			tm.blob(_ring(i, POSTS, FLOOR) + Vector3(cos(k * 2.1 + i), 0.02 / 0.13, sin(k * 2.1 + i)) * 0.13, Vector3(s, s * 0.7, s), "boulder", 5, 3)
	Stall.lash(tm, Vector3(0, TIP + 0.05, 0), Vector3.UP, 0.10, rng, 6, 0.014)
	# a streamer, bleached by every fair since it was new
	var grid := []
	for i in 9:
		var u := i / 8.0
		var col := []
		for j in 3:
			var hgt := lerpf(0.20, 0.05, u)
			col.append([Vector3(u * 0.62, TIP + 0.30 - u * 0.13 + (0.5 - j * 0.5) * hgt, 0.05 * sin(u * 6.0)), j * 0.5 * hgt, minf(minf(j, 2 - j) * hgt * 0.5 + 0.006, (1.0 - u) * 0.62 + 0.004)])
		grid.append(col)
	tm.tube([Vector3(0, TIP, 0), Vector3(0.01, TIP + 0.44, 0)], [0.022, 0.014], "timber", 5)
	Stall.Sheet.sew(tm, grid, 3.0, MADDER, 0, 0.62)


## A point on the tent cloth: a the angle, t from the tip (0) to the eave (1).
static func _cloth_at(noise: FastNoiseLite, a: float, t: float) -> Vector3:
	var f := fposmod((a + PI / 2.0) / TAU * 6.0 - 0.5, 1.0)      # 0 at one post, 1 at the next
	var between := 1.0 - pow(absf(f * 2.0 - 1.0), 1.7)
	var d := Vector3(cos(a), 0, sin(a))
	var r := lerpf(0.10, OUT, t)
	var y := lerpf(TIP + 0.02, EAVE + 0.05, pow(t, 0.86))
	y -= between * 0.20 * pow(t, 1.3) * (0.8 + 0.6 * noise.get_noise_2d(d.x * 1.3, d.z * 1.3))
	y += noise.get_noise_3d(d.x * r * 1.6, t, d.z * r * 1.6) * 0.045 * sin(PI * t)
	r -= between * 0.13 * t                                       # pulled in where nothing holds it out
	y += 0.012 * pow(t, 3.0) * sin(a * 40.0 + d.x * 3.0)
	return Vector3(d.x * r, y, d.z * r)


static func _canopy(tm: TownMesh, rng: RandomNumberGenerator) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 81
	noise.frequency = 1.0
	const GORES := 12
	const NX := 14
	const TOP := 12
	const HANG := 7
	for g in GORES:
		var grid := []
		var wide := TAU * OUT / GORES
		for i in NX + 1:
			var a := TAU * (g + float(i) / NX) / GORES
			var d := Vector3(cos(a), 0, sin(a))
			var col := []
			var run := 0.0
			var last := Vector3.INF
			for j in TOP + 1:
				var p := _cloth_at(noise, a, float(j) / TOP)
				if last != Vector3.INF:
					run += p.distance_to(last)
				last = p
				col.append([p, run])
			# what hangs over the edge: round tongues, cut by eye, some torn short
			var c := a / TAU * 48.0
			var tongue := sqrt(maxf(0.0, 1.0 - pow(absf(fposmod(c, 1.0) * 2.0 - 1.0), 2.6)))
			var long := 0.16 + 0.03 * noise.get_noise_2d(d.x * 2.0, d.z * 2.0) + tongue * (0.13 + 0.09 * noise.get_noise_1d(floorf(c) * 13.7))
			for sx: float in [-1.0, 1.0]:      # slit where the poles that carry the sign come through
				long *= 0.12 + 0.88 * smoothstep(0.02, 0.09, absf(d.x * OUT - sx * POSTS * 0.5) + (9.0 if d.z < 0.0 else 0.0))
			var edge := last
			for j in range(1, HANG + 1):
				var dn := float(j) / HANG * long
				var fold := smoothstep(0.02, 0.18, dn)
				var o := 0.05 * (1.0 - exp(-dn * 22.0)) + fold * (0.022 * sin(a * 36.0 + noise.get_noise_2d(d.x * 2.0, d.z * 2.0) * 4.0) + 0.012 * sin(a * 84.0)) + dn * 0.05
				var p := edge + d * o + Vector3(0, -dn, 0)
				run += p.distance_to(last)
				last = p
				col.append([p, run])
			var across := (float(i) / NX) * wide
			for q: Array in col:
				var r := Vector2(q[0].x, q[0].z).length()
				# sewn, not frayed, where two gores meet
				var side := minf(float(i), float(NX - i)) / NX * TAU * r / GORES + 0.022
				q.append(minf(side, run - float(q[1])))
				q.append(across * r / OUT)
			grid.append(col)
		var dye := (MADDER if g % 2 == 0 else FLAX) * rng.randf_range(0.88, 1.12)
		if g == 9:                     # one gore was replaced, with what there was
			dye = Color(0.30, 0.33, 0.27)
		grid.reverse()                 # (its good side up)
		Stall.Sheet.sew(tm, grid, g * 5.3, dye, 0, wide)
	# patches over the holes
	for k in 9:
		var a := TAU * (k + rng.randf_range(0.1, 0.9)) / 9.0
		var t := rng.randf_range(0.40, 0.86)
		var size := Vector2(rng.randf_range(0.2, 0.42), rng.randf_range(0.18, 0.34))
		var turn := rng.randf_range(-0.3, 0.3)
		var grid := []
		for i in 7:
			var col := []
			for j in 7:
				var o := (Vector2(0.5 - i / 6.0, j / 6.0 - 0.5) * size).rotated(turn)
				var pa := a + o.x / (OUT * t)
				var pt := t + o.y / 3.0
				var p := _cloth_at(noise, pa, pt)
				var n := (_cloth_at(noise, pa, pt - 0.02) - p).cross(_cloth_at(noise, pa + 0.02, pt) - p).normalized()
				col.append([p + (n if n.y > 0.0 else -n) * 0.014, size.y * j / 6.0, minf(minf(i, 6 - i) * size.x, minf(j, 6 - j) * size.y) / 6.0 + 0.004])
			grid.append(col)
		Stall.Sheet.sew(tm, grid, rng.randf() * 40.0, [Color(0.62, 0.53, 0.38), Color(0.36, 0.28, 0.20), Color(0.25, 0.32, 0.30), Color(0.46, 0.36, 0.16)][k % 4], 3, size.x)
	# tied down at every post
	for i in 6:
		Stall.lash(tm, _ring(i, OUT - 0.16, EAVE + 0.02), _ring(i, 1.0, 0.0), 0.062, rng, 2, 0.009)


## The board, hung in front of the cloth from two poles that reach out for it.
static func _sign(tm: TownMesh, rng: RandomNumberGenerator) -> void:
	for sx: float in [-1.0, 1.0]:
		var x := sx * POSTS * 0.5
		Stall.pole(tm, Vector3(x, EAVE - 0.02, POSTS * 0.7), Vector3(x, EAVE + 0.02, SIGN.origin.z + 0.10), 0.04, 0.032, rng, "timber", 0.6)
		Stall.pole(tm, Vector3(x, EAVE - 0.55, POSTS * 0.87), Vector3(x, EAVE - 0.01, SIGN.origin.z - 0.22), 0.03, 0.026, rng, "timber", 0.5)
		for y: float in [0.13]:
			var hook := Vector3(x, EAVE + 0.02, SIGN.origin.z)
			Stall.lash(tm, hook, Vector3.BACK, 0.04, rng, 3, 0.010)
			var hole := SIGN * Vector3(sx * 1.04, y, 0.045)
			tm.tube([hook, hole + Vector3(0, 0.05, 0.004), hole, SIGN * Vector3(sx * 1.04, y, -0.05), hook], [0.011, 0.011, 0.011, 0.011, 0.011], "rope", 4)
	Stall.slab(tm, SIGN, Vector2(1.20, 0.20), rng)


static func _drum(tm: TownMesh, at: Vector3, rad: float, h: float, mat: String, rng: RandomNumberGenerator) -> void:
	tm.lathe(at, [Vector2(rad * 0.94, 0), Vector2(rad, 0.03), Vector2(rad * 1.05, h * 0.5), Vector2(rad, h - 0.03), Vector2(rad * 0.94, h)], 14, mat)
	tm.lathe(at + Vector3(0, h - 0.012, 0), [Vector2(rad * 1.0, 0), Vector2(rad * 0.98, 0.016), Vector2(rad * 0.7, 0.014), Vector2(0, 0.010)], 14, "parchment")
	for y: float in [0.04, h - 0.05]:
		var ring := []
		for k in 23:
			ring.append(at + Vector3(cos(TAU * k / 22.0) * (rad + 0.012), y + rng.randf_range(-0.003, 0.003), sin(TAU * k / 22.0) * (rad + 0.012)))
		var radii := []
		radii.resize(23)
		radii.fill(0.02)
		tm.tube(ring, radii, "wood_dark", 4)
	# the cord that keeps it tight, zigzag from hoop to hoop, leather ears on it
	var cord := []
	var thick := []
	for k in 21:
		var a := TAU * k / 20.0
		cord.append(at + Vector3(cos(a), 0, sin(a)) * (rad * 1.05 + 0.014) + Vector3(0, 0.05 if k % 2 else h - 0.06, 0))
		thick.append(0.006)
	tm.tube(cord, thick, "rope", 3)
	for k in 10:
		var a := TAU * (k * 2 + 0.5) / 20.0
		tm.blob(at + Vector3(cos(a) * (rad * 1.05 + 0.014), h * 0.42, sin(a) * (rad * 1.05 + 0.014)), Vector3(0.014, 0.034, 0.014), "leather", 5, 3)


## A knee-high folk harp, carved from one crooked bough, strings and all.
static func _harp(tm: TownMesh, at: Vector3, rng: RandomNumberGenerator) -> void:
	tm.push_at(at, 35)
	var foot := Vector3(-0.28, 0.07, 0)
	var top := Vector3(0.30, 1.14, 0)
	var neck := [top, Vector3(0.22, 1.21, 0), Vector3(0.06, 1.20, 0), Vector3(-0.10, 1.11, 0), Vector3(-0.27, 1.08, 0), Vector3(-0.42, 1.16, 0), Vector3(-0.52, 1.28, 0), Vector3(-0.60, 1.32, 0), Vector3(-0.65, 1.27, 0), Vector3(-0.62, 1.21, 0)]
	tm.tube([foot + Vector3(-0.03, -0.03, 0), foot, foot.lerp(top, 0.3) + Vector3(0.02, 0, 0), foot.lerp(top, 0.65) + Vector3(0.015, 0, 0), top, top + Vector3(0.02, 0.05, 0)], [0.07, 0.112, 0.10, 0.08, 0.052, 0.03], "wood", 7)
	tm.tube(neck, [0.045, 0.046, 0.048, 0.044, 0.042, 0.044, 0.042, 0.036, 0.026, 0.012], "wood_dark", 6)
	tm.tube([Vector3(-0.52, 1.26, 0), Vector3(-0.60, 1.05, 0), Vector3(-0.645, 0.78, 0), Vector3(-0.60, 0.45, 0), Vector3(-0.46, 0.20, 0), foot + Vector3(-0.02, -0.02, 0)], [0.038, 0.044, 0.052, 0.050, 0.046, 0.05], "wood_dark", 6)
	for k in 13:
		var t := (k + 1) / 14.0
		var lo := foot.lerp(top, t * 0.92) + Vector3(0, 0, 0.0)
		var x := lerpf(-0.47, 0.24, t)
		var hi := Vector3(x, 1.12 + 0.05 * sin((x + 0.1) * 5.0), 0.02)
		tm.tube([lo, hi], [0.0035, 0.0035], "rope" if k % 4 else "brass", 3)
		tm.tube([hi + Vector3(0, 0.02, 0.02), hi + Vector3(0, 0.025, 0.055)], [0.008, 0.006], "bone", 4)
	for k in 5:                        # what someone cut into the soundbox
		var c := foot.lerp(top, 0.22 + k * 0.14)
		tm.blob(c + Vector3(-0.02, 0.02, 0.098 - k * 0.010), Vector3(0.020, 0.020, 0.008), "wood_dark", 7, 3)
	for sx: float in [-1.0, 1.0]:
		tm.tube([foot + Vector3(-0.12, -0.05, sx * 0.05), foot + Vector3(0.02, -0.035, sx * 0.15), foot + Vector3(0.14, -0.055, sx * 0.17)], [0.022, 0.028, 0.018], "wood_dark", 5)
	tm.pop()


static func _instruments(tm: TownMesh, rng: RandomNumberGenerator) -> void:
	# a rug that has been to every fair
	var grid := []
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 1.0
	for i in 23:
		var col := []
		for j in 17:
			var p := Vector2((i / 22.0 - 0.5) * 2.2, (j / 16.0 - 0.5) * 1.5)
			var e := minf(minf(i, 22 - i) * 0.1, minf(j, 16 - j) * 0.094) + 0.003
			var q := p.rotated(0.12)
			col.append([Vector3(q.x - 0.1, FLOOR + 0.014 + maxf(0.0, noise.get_noise_2d(p.x * 2.4, p.y * 2.4)) * 0.022, q.y - 0.25), j * 0.094, e])
		grid.append(col)
	Stall.Sheet.sew(tm, grid, 2.0, Color(0.36, 0.15, 0.13), 5, 2.2)
	F.stool(tm, Vector3(-0.98, FLOOR, -0.62))
	F.stool(tm, Vector3(0.78, FLOOR, -0.98))
	W.lute(tm, Vector3(-1.42, FLOOR + 0.02, -1.02), 55, 14)
	_drum(tm, Vector3(0.05, FLOOR, -1.38), 0.36, 0.5, "leather", rng)
	_drum(tm, Vector3(1.42, FLOOR, -0.42), 0.24, 0.62, "wood", rng)
	for k in 2:      # its sticks, laid across
		var s := Vector3(0.02 + k * 0.07, FLOOR + 0.525, -1.38)
		tm.tube([s + Vector3(-0.2, 0, 0.05 - k * 0.1), s + Vector3(0.2, 0.004, 0.02 + k * 0.06)], [0.008, 0.011], "wood", 4)
		tm.blob(s + Vector3(0.21, 0.006, 0.02 + k * 0.06), Vector3(0.022, 0.016, 0.018), "leather_dark", 6, 3)
	_harp(tm, Vector3(-0.32, FLOOR + 0.02, -0.32), rng)
	# pipes on the stool, a tambourine against the drum
	for k in 6:
		tm.tube([Vector3(0.70 + k * 0.028, FLOOR + 0.47, -1.08), Vector3(0.71 + k * 0.028, FLOOR + 0.47, -0.88 - k * 0.018)], [0.012, 0.012], "straw", 5)
	tm.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(68)), Vector3(0.24, FLOOR + 0.17, -0.90)))
	tm.lathe(Vector3.ZERO, [Vector2(0.15, 0), Vector2(0.165, 0.01), Vector2(0.165, 0.05), Vector2(0.15, 0.06), Vector2(0.0, 0.055)], 12, "wood")
	for k in 7:
		var a := TAU * k / 7.0
		tm.cyl(Vector3(cos(a) * 0.166, 0.018, sin(a) * 0.166), 0.022, 0.022, "brass", 7)
	tm.pop()
	W.candle_stand(tm, Vector3(1.02, FLOOR, 0.86), 1.2)
	# the songbook, open on its lectern beside the step: a forked bough
	var l := Vector3(-1.05, FLOOR, 1.35)
	for k in 3:
		var a := k * TAU / 3.0 + 0.4
		Stall.pole(tm, l + Vector3(0, 0.22, 0), l + Vector3(cos(a) * 0.24, 0.0, sin(a) * 0.24), 0.024, 0.02, rng, "wood_dark", 0.6)
	Stall.pole(tm, l + Vector3(0, 0.08, 0), l + Vector3(0, 1.02, 0), 0.044, 0.034, rng, "wood_dark", 1.2)
	Stall.lash(tm, l + Vector3(0, 0.20, 0), Vector3.UP, 0.05, rng, 4)
	tm.push_at(l + Vector3(0, 1.05, 0), 0.0, Vector3(28, 0, 0))
	for k in 2:
		Stall.plank(tm, Vector3(-0.30, 0, -0.11 + k * 0.215), Vector3(0.30, 0, -0.11 + k * 0.215), Vector3.UP, 0.21, 0.03, "wood", rng, 0.7)
	Stall.plank(tm, Vector3(-0.29, 0.022, 0.215), Vector3(0.29, 0.022, 0.215), Vector3.BACK, 0.05, 0.022, "wood_dark", rng, 0.7)
	W.open_book(tm, Vector3(0, 0.02, 0), 0, 1.1, "book_red")
	tm.pop()


static func _lived_in(tm: TownMesh, rng: RandomNumberGenerator) -> void:
	# lanterns under the beams either side of the front and at the back
	for i: float in [2.02, 2.98, 5.5]:
		var hook := _ring(i, POSTS - 0.14, EAVE - 0.10)
		if i == 5.5:
			hook = _ring(5.0, POSTS * 0.62, EAVE + 0.30).lerp(_ring(6.0, POSTS * 0.62, EAVE + 0.30), 0.5) * Vector3(1, 0, 1) + Vector3(0, EAVE - 0.06, 0)
			Stall.line(tm, _ring(5, POSTS, EAVE - 0.02), _ring(6, POSTS, EAVE - 0.02), -0.0, 0.010)
			hook = (_ring(5, POSTS, EAVE - 0.03) + _ring(6, POSTS, EAVE - 0.03)) * 0.5
		else:
			hook = _ring(roundf(i), POSTS, EAVE - 0.06).lerp(_ring(roundf(i) + (1.0 if i < 2.5 else -1.0), POSTS, EAVE - 0.06), 0.13)
		var at := hook - Vector3(0, 0.12, 0)
		tm.tube([hook, at + Vector3(0, 0.02, 0)], [0.006, 0.006], "iron", 3)
		tm.fine = 1.0
		F.lantern(tm, at, "lantern", 0.8)
		tm.fine = 1.6
	# ribbons, feathers and dried flowers strung between the posts
	for i in 6:
		if i == 2:
			continue
		var a := _ring(i, POSTS - 0.08, EAVE - 0.12)
		var b := _ring(i + 1, POSTS - 0.08, EAVE - 0.12)
		Stall.line(tm, a, b, 0.16)
		for k in 6:
			var t := (k + 1) / 7.0 + rng.randf_range(-0.03, 0.03)
			tm.push(Transform3D(Basis(Vector3.UP, atan2(-(b - a).z, (b - a).x)), a.lerp(b, t) - Vector3(0, 4.0 * t * (1.0 - t) * 0.16, 0)))
			Stall._strand(tm, Vector3.ZERO, ["ribbons", "herbs", "ribbons", "feathers", "ribbons", "charms"][(k + i) % 6], rng)
			tm.pop()
	# the hat, turned up for coins, on the edge of the boards
	var hat := Vector3(0.62, FLOOR + 0.005, 1.82)
	tm.lathe(hat, [Vector2(0, 0), Vector2(0.075, 0.004), Vector2(0.092, 0.05), Vector2(0.10, 0.10), Vector2(0.15, 0.118), Vector2(0.20, 0.108), Vector2(0.15, 0.126), Vector2(0.092, 0.108), Vector2(0.08, 0.03), Vector2(0, 0.02)], 12, "leather")
	for k in 9:
		var a := k * 2.4
		tm.cyl(hat + Vector3(cos(a) * 0.012 * sqrt(k) * 1.7, 0.024 + k * 0.003, sin(a) * 0.012 * sqrt(k) * 1.7), 0.014, 0.004, "brass" if k % 3 else "gold", 7)
	tm.cyl(hat + Vector3(0.26, 0.0, 0.03), 0.014, 0.004, "brass", 7)
	# between songs: something to drink, a cloak over the rail, loose sheets, a lute case of sacking
	W.tankard(tm, Vector3(-0.72, FLOOR + 0.0, -1.62), 40)
	W.tankard(tm, Vector3(1.25, FLOOR + 0.0, 0.50), -60)
	W.scroll(tm, Vector3(-1.45, FLOOR + 0.03, 0.62), 35, 0.34)
	for k in 4:
		W._at(tm, Vector3(-1.30 + k * 0.13, FLOOR + 0.017 + k * 0.002, 0.86 + rng.randf_range(-0.12, 0.12)), rng.randf_range(-50, 50))
		tm.box(Vector3.ZERO, Vector3(0.17, 0.003, 0.24), "parchment", Vector3(0, 0, rng.randf_range(-2, 2)), false)
		for r in 5:
			tm.box(Vector3(rng.randf_range(-0.008, 0.008), 0.0026, -0.08 + r * 0.038), Vector3(0.12, 0.001, 0.004), "ink", Vector3.ZERO, false)
		tm.pop()
	W.sack(tm, Vector3(1.55, FLOOR, -1.0), 20, "sackcloth", 0.7)
	# weeds along the foot of the stones, but not where people step up
	for k in 13:
		var a := TAU * (k + rng.randf_range(0.1, 0.9)) / 13.0
		if sin(a) < 0.72:
			tm.herb("bush", Vector3(cos(a) * (R + 0.16), -0.02, sin(a) * (R + 0.16)), rng.randf_range(0.22, 0.44), rng.randf() * TAU)
	Stall.cask(tm, Vector3(-2.72, 0, -1.25), 0.27, 0.74, rng)
