extends RefCounted
## The houses people give directions by: what makes each of them itself from the far end of its street.
## Called by TownCharacter, in the house's own frame (door on +Z, floor at 0). b.tm is the shell, which
## casts shadows; b.trade is for what is too small to.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const W := preload("res://scripts/outpost/town/town_wares.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const Details := preload("res://scripts/outpost/town/town_details.gd")


## Angle round a house to a direction, 0 at the door.
static func _way(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))


## A ring of laid stones. skip: [angle, half width] left open.
static func _ring(tm: TownMesh, y: float, rad: float, size: Vector3, key: String, r: RandomNumberGenerator, skip := [], pitch := 0.0, c := Vector3.ZERO) -> void:
	var n := int(TAU * rad / size.x)
	for k in n:
		var a := TAU * (k + 0.5) / n
		if skip.any(func(s: Array) -> bool: return absf(angle_difference(a, s[0])) < float(s[1])):
			continue
		Stones.block(tm, c + _way(a) * rad + Vector3(0, y, 0), Vector3(TAU * rad / n - 0.015, size.y * r.randf_range(0.94, 1.04), size.z * r.randf_range(0.92, 1.08)), key, Vector3(pitch, rad_to_deg(a), r.randfn(0, 0.5)), 2, 0.035)


# ---------------------------------------------------------------- the house under a mushroom

## A parasol mushroom that came up under an ordinary round cottage and was left where it stopped.
static func mushroom(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var rr := b.hw
	var top := b.top_y
	var rim := rr + 2.05
	var bend := Vector3(-0.35, 0, -0.25)
	var at := func(a: float, v: float) -> Vector3: return cap(a, v, rim, top, bend)
	J.sheet(tm, 60, 26, "mushroom_parasol", Vector3.UP, Vector2(TAU * rim, 9.0), func(u: float, v: float) -> Vector3: return at.call(TAU * u, v * 0.8))
	# from the hem back in to the wall: the gills
	J.sheet(tm, 60, 6, "mushroom_parasol", Vector3.DOWN, Vector2(TAU * rim, 3.0), func(u: float, v: float) -> Vector3: return at.call(TAU * u, lerpf(0.8, 1.0, v)))
	for k in 72:
		var a := TAU * k / 72.0
		J.sheet(tm, 5, 1, "mushroom_parasol", _way(a + PI / 2), Vector2(0.02, 0.4), func(u: float, v: float) -> Vector3:
			var q: Vector3 = at.call(a, lerpf(0.83, 0.995, u))
			return q - Vector3(0, v * (0.34 * sin(PI * minf(u * 1.15 + 0.08, 1.0)) + 0.03), 0), true)
	# where the skin split as it opened: plates that lift at their lower edge, thick round the crown
	for k in 96:
		var a := k * 2.39996 + r.randfn(0, 0.1)
		var v := 0.07 + 0.6 * pow((k + 0.5) / 96.0, 0.72)
		var s := lerpf(0.52, 0.2, (k + 0.5) / 96.0) * r.randf_range(0.8, 1.2)
		var c: Vector3 = at.call(a, v)
		var du := ((at.call(a + 0.02, v) as Vector3) - c).normalized()
		var dv := ((at.call(a, v + 0.01) as Vector3) - c).normalized()
		var n := dv.cross(du).normalized()
		if n.y < 0:
			n = -n
		var ph := r.randf() * TAU
		J.sheet(tm, 9, 3, "mushroom_cap", n, Vector2(s, s), func(u: float, w: float) -> Vector3:
			var q := TAU * u
			var rad := s * w * (0.72 + 0.16 * sin(q * 3.0 + ph) + 0.1 * sin(q * 5.0 + ph * 2.0))
			var x := cos(q) * rad
			var y := sin(q) * rad
			return c + du * x + dv * y + n * (0.05 + 0.12 * maxf(y / s, 0.0) * w - 0.075 * w * w * (1.0 if y < 0 else 0.35)))
	# the ring it wore: torn, hanging, fallen to one side
	J.sheet(tm, 44, 6, "mushroom_stem", Vector3.UP, Vector2(TAU * rr, 1.0), func(u: float, v: float) -> Vector3:
		var a := TAU * u
		var tear := maxf(0.0, sin(a * 4.0 + 1.0) * sin(a * 9.0)) * 0.32
		var out := rr + 0.02 + (0.62 - tear) * sin(v * PI * 0.5)
		return _way(a) * out + Vector3(0, top - 0.62 + 0.12 * sin(a + 1.0) - 0.06 * sin(PI * v) - (0.5 - tear * 0.6) * v * v + 0.05 * sin(a * 11.0) * v, 0), true)
	# its foot: the stem swells where it goes into the ground, and splits into cords
	J.sheet(tm, 40, 7, "mushroom_stem", Vector3.UP, Vector2(TAU * rr, 1.4), func(u: float, v: float) -> Vector3:
		var a := lerpf(0.52, TAU - 0.52, u)
		var edge := minf(smoothstep(0.0, 0.06, u), smoothstep(1.0, 0.94, u))
		var fat := (0.62 + 0.13 * sin(a * 5.0) + 0.09 * sin(a * 11.0 + 2.0)) * edge
		return _way(a) * (rr + 0.1 + fat * pow(1.0 - v, 1.7)) + Vector3(0, lerpf(-0.45, 0.95 + 0.16 * sin(a * 7.0), v), 0))
	for k in 13:
		var a := 0.75 + k * (TAU - 1.5) / 12.0 + r.randfn(0, 0.05)
		var d := _way(a)
		var side := _way(a + PI / 2)
		var e := r.randf_range(-0.5, 0.5)
		p.tube([d * (rr + 0.06) + Vector3(0, 1.4 + r.randf(), 0), d * (rr + 0.2) + Vector3(0, 0.7, 0), d * (rr + 0.75) + side * e * 0.4 + Vector3(0, 0.12, 0), d * (rr + 1.35) + side * e + Vector3(0, -0.12, 0)], [0.03, 0.09, 0.12, 0.04], "mushroom_stem", 7)
	# a snail has been on its way over the top since before the present tenant
	var sa := 0.55
	var c: Vector3 = at.call(sa, 0.43)
	var d2 := ((at.call(sa + 0.05, 0.42) as Vector3) - c).normalized()
	var up := (((at.call(sa, 0.45) as Vector3) - c).normalized().cross(d2)).normalized()
	if up.y < 0:
		up = -up
	tm.push(Transform3D(Basis(up.cross(d2), up, d2).scaled(Vector3.ONE * 1.25), c + up * 0.02))
	_snail(tm)
	tm.pop()
	# young ones, in families
	for f: Array in [[0.95, 2.1, 1.75, 5], [1.95, 1.5, 1.05, 6], [-1.0, 1.7, 1.35, 5], [2.9, 1.9, 2.15, 4], [-2.2, 1.3, 0.8, 7]]:
		var foot := _way(f[0]) * (rr + float(f[1]))
		for k in int(f[3]):
			var q := k * 2.4 + float(f[0])
			var tall: float = float(f[2]) * (1.0 if k == 0 else r.randf_range(0.22, 0.66))
			var lean := Vector3(cos(q), 0, sin(q)) * 0.14
			toadstool(tm, foot + Vector3(cos(q), 0, sin(q)) * (0.0 if k == 0 else 0.3 + 0.13 * k) - Vector3(0, 0.12, 0), tall, lean, r)
	# lamps on cords from under the hem, and a rope to ring by the door
	for a: float in [-0.62, 0.62, 1.9]:
		var q: Vector3 = at.call(a, 0.86)
		p.tube([q, q - Vector3(0, 0.75, 0)], [0.011, 0.011], "rope", 4)
		F.lantern(p, q - Vector3(0, 0.75, 0), "lantern", 0.85)


## A point on the big cap: v 0 at the crown, 0.8 at the hem, 1 where the gills meet the stem.
static func cap(a: float, v: float, rim: float, top: float, bend: Vector3) -> Vector3:
	const P := [[0.0, 0.0, 3.45], [0.05, 0.09, 3.42], [0.11, 0.2, 3.18], [0.2, 0.36, 2.82], [0.35, 0.58, 2.2], [0.5, 0.78, 1.42], [0.63, 0.915, 0.6], [0.73, 0.98, -0.12], [0.79, 0.985, -0.5], [0.82, 0.95, -0.52], [0.88, 0.85, -0.12], [1.0, 0.6, 0.16]]
	var i := 0
	while i < P.size() - 2 and v > float(P[i + 1][0]):
		i += 1
	var t := clampf((v - float(P[i][0])) / (float(P[i + 1][0]) - float(P[i][0])), 0.0, 1.0)
	var q0: Array = P[maxi(i - 1, 0)]
	var q3: Array = P[mini(i + 2, P.size() - 1)]
	var rad := clampf(cubic_interpolate(P[i][1], P[i + 1][1], q0[1], q3[1], t), 0.0, 1.0)
	var y := cubic_interpolate(P[i][2], P[i + 1][2], q0[2], q3[2], t)
	var hem := smoothstep(0.35, 0.8, v) * (1.0 - smoothstep(0.86, 1.0, v))
	# it droops where it is heavy, lifts over the door, and has one old split
	var lift := 0.42 * exp(-pow(angle_difference(a, 0.0) * 1.5, 2.0))
	y += hem * (0.26 * sin(a * 3.0 + 0.6) + 0.13 * sin(a * 7.0 + 2.0) + 0.05 * sin(a * 17.0) + lift - 0.12)
	rad *= 1.0 + hem * (0.05 * sin(a * 2.0 + 1.0) + 0.03 * sin(a * 9.0) - 0.16 * exp(-pow(angle_difference(a, -1.35) / 0.07, 2.0)))
	var high := clampf(y / 3.45, 0.0, 1.0)
	return _way(a) * rad * rim + Vector3(0, top + y, 0) + bend * high * high


static func toadstool(tm: TownMesh, foot: Vector3, tall: float, lean: Vector3, r: RandomNumberGenerator) -> void:
	var top := foot + Vector3(lean.x * tall, tall, lean.z * tall)
	var fat := tall * r.randf_range(0.07, 0.1) + 0.02
	tm.tube([foot - Vector3(0, 0.1, 0), foot + Vector3(0, tall * 0.08, 0), foot + Vector3(lean.x * tall * 0.7, tall * 0.5, lean.z * tall * 0.7), top], [fat * 1.8, fat * 1.4, fat, fat * 0.85], "mushroom_stem", 9)
	var wide := tall * r.randf_range(0.36, 0.5)
	var ph := r.randf() * TAU
	tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3.UP + lean * 1.2).normalized())), top))
	J.sheet(tm, 22, 12, "mushroom_parasol", Vector3.UP, Vector2(TAU * wide, wide * 2.0), func(u: float, v: float) -> Vector3:
		var q := cap(TAU * u + ph, v, 1.0, 0.0, Vector3.ZERO)
		q.y /= 3.45
		q.x *= 1.0 - 0.75 * smoothstep(0.88, 1.0, v)
		q.z *= 1.0 - 0.75 * smoothstep(0.88, 1.0, v)
		return Vector3(q.x, q.y * 0.72 - 0.02, q.z) * wide)
	if tall > 0.9:
		var y := -tall * 0.27
		tm.lathe(Vector3(0, y, 0), [Vector2(fat * 0.8, 0.05 * tall), Vector2(fat * 2.0, -0.03 * tall), Vector2(fat * 1.8, -0.05 * tall), Vector2(fat * 0.8, 0.0)], 11, "mushroom_stem")
	tm.pop()


static func _snail(tm: TownMesh) -> void:
	tm.tube([Vector3(0, 0.03, -0.85), Vector3(0, 0.08, -0.45), Vector3(0, 0.12, 0.1), Vector3(0, 0.15, 0.5), Vector3(0, 0.33, 0.78), Vector3(0, 0.44, 0.92)], [0.02, 0.12, 0.17, 0.15, 0.115, 0.07], "clay", 10)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(s * 0.04, 0.46, 0.92), Vector3(s * 0.1, 0.66, 1.02), Vector3(s * 0.13, 0.74, 1.08)], [0.022, 0.015, 0.012], "clay", 5)
		tm.blob(Vector3(s * 0.13, 0.76, 1.085), Vector3(0.026, 0.026, 0.026), "coal", 7, 5)
	var pts := []
	var rad := []
	for k in 44:
		var t := k / 43.0
		var a := t * TAU * 2.7
		var q := 0.36 * pow(1.0 - t, 1.25) + 0.012
		pts.append(Vector3(0.05 + 0.17 * t, 0.52 - cos(a) * q, -0.08 - sin(a) * q))
		rad.append(0.235 * pow(1.0 - t, 1.1) + 0.02)
	tm.tube(pts, rad, "paint_ochre", 12)


# ---------------------------------------------------------------- the stash house

## A bank that looks like one: a chain round the whole house, and the lock that closes it.
static func strongroom(b: TownBuilding, r: RandomNumberGenerator, chain: Callable) -> void:
	var tm := b.tm
	var p := b.trade
	# rough boulders laid against the foot of every wall
	for f: Array in [[Vector3(0, 0, b.hd), 0.0, b.hw], [Vector3(0, 0, -b.hd), 180.0, b.hw], [Vector3(b.hw, 0, 0), 90.0, b.hd], [Vector3(-b.hw, 0, 0), -90.0, b.hd]]:
		tm.push_at(f[0], f[1])
		var half: float = f[2]
		var x := -half
		while x < half - 0.2:
			var w := minf(r.randf_range(0.7, 1.3), half - x)
			var m := x + w * 0.5
			x += w
			if f[1] == 0.0 and absf(m - b.door_x) < 1.5:
				continue
			var tall := r.randf_range(0.65, 1.0)
			Stones.block(tm, Vector3(m, tall * 0.5 - 0.15, 0.14), Vector3(w - 0.02, tall, 0.66), "stone_dark_cut", Vector3(-9, 0, r.randfn(0, 1.0)), 3, 0.08)
		tm.pop()
	# the chain: links as long as a forearm, over iron saddles at the corners, all the way round
	var y := 2.42
	var o := 0.3
	var hx := b.hw + o
	var hz := b.hd + o
	var lock_x := b.door_x - 2.4      # (the sign stands on the other side)
	var run := [Vector3(lock_x - 0.25, y - 0.1, hz + 0.75), Vector3(-b.hw + 0.4, y + 0.1, hz + 0.75), Vector3(-hx - 0.75, y + 0.15, b.hd * 0.75), Vector3(-hx - 0.75, y + 0.15, -b.hd * 0.75), Vector3(-hx, y + 0.1, -hz),
		Vector3(0, y + 0.12, -hz), Vector3(hx, y + 0.1, -hz), Vector3(hx + 0.75, y + 0.15, -b.hd * 0.75), Vector3(hx + 0.75, y + 0.15, b.hd * 0.75), Vector3(b.hw - 0.4, y + 0.1, hz + 0.75), Vector3(b.door_x + 1.75, y + 0.2, hz + 0.45)]
	for k in run.size() - 1:
		chain.call(p, run[k], run[k + 1], 0.13, 4, 0.13, "iron_rust")
	for v: Vector3 in run.slice(1):
		tm.box(v - Vector3(signf(v.x) * 0.1, 0.02, signf(v.z) * 0.1), Vector3(0.3, 0.34, 0.3), "iron_rust", Vector3(0, 45, 0), false)
	# both ends meet in a padlock no one has a key for: it is only for show, and says so to thieves
	tm.push_at(Vector3(lock_x, 1.42, b.hd + 0.98), 7.0)
	var body := []
	for k in 25:
		var a := TAU * k / 24.0
		body.append(Vector2(0.52 * signf(cos(a)) * pow(absf(cos(a)), 0.6), 0.5 * signf(sin(a)) * pow(absf(sin(a)), 0.72)))
	for e: Array in [[1.0, 0.0, 0.3, "iron_rust"], [0.88, 0.3, 0.36, "verdigris"]]:
		J.sheet(tm, 24, 5, e[3], Vector3.BACK, Vector2(1, 1), func(u: float, v: float) -> Vector3:
			var q: Vector2 = body[roundi(u * 24.0) % 24] * float(e[0])
			var rim := [[1.0, 0.0], [1.03, 0.05], [1.03, 0.86], [0.95, 1.0], [0.4, 1.06], [0.0, 1.06]][roundi(v * 5.0)] as Array
			return Vector3(q.x * float(rim[0]), q.y * float(rim[0]), lerpf(e[1], e[2], rim[1])))
	tm.tube([Vector3(-0.3, 0.3, 0.15), Vector3(-0.32, 0.72, 0.15), Vector3(-0.2, 0.95, 0.15), Vector3(0, 1.03, 0.15), Vector3(0.2, 0.95, 0.15), Vector3(0.32, 0.72, 0.15), Vector3(0.3, 0.3, 0.15)], [0.085, 0.085, 0.085, 0.09, 0.085, 0.085, 0.085], "steel", 10)
	for k in 10:
		var a := TAU * k / 10.0 + 0.3
		tm.blob(Vector3(cos(a) * 0.43, sin(a) * 0.42, 0.365), Vector3(0.035, 0.035, 0.025), "iron_rust", 7, 4)
	# a face, worn into the keyhole plate by the hands of a hundred years: two rivets, and the hole its mouth
	tm.tube([Vector3(0, 0.0, 0.385), Vector3(0, -0.12, 0.385), Vector3(0, -0.24, 0.385)], [0.085, 0.045, 0.065], "coal", 9)
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(s * 0.26, 0.2, 0.38), Vector3(s * 0.17, 0.24, 0.4), Vector3(s * 0.09, 0.18, 0.385)], [0.02, 0.032, 0.02], "iron_rust", 6)
		tm.blob(Vector3(s * 0.17, 0.14, 0.375), Vector3(0.045, 0.04, 0.03), "brass", 9, 6)
	tm.add_shape(TownMesh.box_shape(Vector3(1.05, 1.6, 0.4)), Transform3D(Basis(), Vector3(0, 0, 0.15)), "iron")
	tm.pop()
	# what it stands on, or it would pull the wall down
	Stones.block(tm, Vector3(lock_x, 0.4, b.hd + 1.1), Vector3(1.15, 1.0, 0.7), "ancient_cut", Vector3(0, 7, 0), 4, 0.05)
	# spikes along the eaves, for whoever thought of the roof
	for f: Array in [[Vector3(0, b.top_y + 0.02, b.hd + 0.35), 0.0, b.hw], [Vector3(0, b.top_y + 0.02, -b.hd - 0.35), 180.0, b.hw], [Vector3(b.hw + 0.35, b.top_y + 0.02, 0), 90.0, b.hd], [Vector3(-b.hw - 0.35, b.top_y + 0.02, 0), -90.0, b.hd]]:
		p.push_at(f[0], f[1])
		var half: float = f[2] + 0.3
		p.tube([Vector3(-half, 0, 0.1), Vector3(half, 0, 0.1)], [0.032, 0.032], "iron_rust", 5)
		for k in int(half * 2.0 / 0.42):
			var x := -half + 0.2 + k * 0.42
			p.tube([Vector3(x, -0.05, 0.1), Vector3(x + r.randfn(0, 0.015), 0.2, 0.26), Vector3(x + r.randfn(0, 0.03), 0.36, 0.42)], [0.026, 0.024, 0.003], "iron_rust", 5)
		p.pop()


# ---------------------------------------------------------------- the armoury

## Two real towers grown out of the front corners, one finished, one never; between them a gallery on brackets.
static func keep(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var p := b.trade
	var top := b.top_y
	for s: float in [-1.0, 1.0]:
		var c := Vector3(s * (b.hw + 0.72), 0, b.hd + 0.5)
		var rad := 1.42
		var high := top + (3.1 if s > 0 else 1.0)
		# from the inside corner nothing shows; the shaft leans in as it goes up
		tm.lathe(c - Vector3(0, 0.6, 0), [Vector2(0, 0), Vector2(rad + 0.34, 0), Vector2(rad + 0.26, 1.1), Vector2(rad + 0.03, 2.0), Vector2(rad - 0.05, high + 0.6), Vector2(0, high + 0.6)], 18, "stone_keep", Vector3.ZERO, true, 1.0)
		_ring(tm, 0.18, rad + 0.27, Vector3(0.66, 0.62, 0.42), "stone_keep_cut", r, [], -8.0, c)
		_ring(tm, 0.76, rad + 0.17, Vector3(0.58, 0.5, 0.36), "stone_keep_cut", r, [], -10.0, c)
		_ring(tm, b.h1 + 0.1, rad + 0.04, Vector3(0.62, 0.22, 0.3), "stone_warm_cut", r, [], 0.0, c)
		# brackets, and the wall walk they carry
		for k in 11:
			var a := TAU * k / 11.0
			var d := _way(a)
			Stones.block(tm, c + d * (rad + 0.1) + Vector3(0, high - 0.42, 0), Vector3(0.24, 0.3, 0.5), "stone_keep_cut", Vector3(0, rad_to_deg(a), 0), 2, 0.05)
			Stones.block(tm, c + d * (rad + 0.2) + Vector3(0, high - 0.16, 0), Vector3(0.26, 0.26, 0.74), "stone_keep_cut", Vector3(0, rad_to_deg(a), 0), 2, 0.05)
		tm.lathe(c + Vector3(0, high - 0.03, 0), [Vector2(rad - 0.2, 0), Vector2(rad + 0.52, 0), Vector2(rad + 0.54, 0.22), Vector2(0, 0.22)], 18, "stone_keep")
		for k in 10:      # the crown: some gaps wider, one stone gone
			if s < 0 and k in [1, 2]:
				continue
			var a := TAU * (k + 0.5) / 10.0
			Stones.block(tm, c + _way(a) * (rad + 0.34) + Vector3(0, high + 0.6 + r.randfn(0, 0.03), 0), Vector3(0.62, 0.86, 0.34), "stone_keep_cut", Vector3(0, rad_to_deg(a), r.randfn(0, 1.0)), 3, 0.05)
			Stones.block(tm, c + _way(a) * (rad + 0.34) + Vector3(0, high + 1.07, 0), Vector3(0.7, 0.14, 0.44), "stone_dark_cut", Vector3(0, rad_to_deg(a), r.randfn(0, 1.0)), 2, 0.05)
		for e: Array in [[0.5 * s, 1.9], [1.5 * s, b.h1 + 1.5], [0.2 * s, b.h1 + 1.9]]:      # arrow slits
			var d := _way(e[0])
			var yaw := rad_to_deg(float(e[0]))
			tm.box(c + d * (rad - 0.02) + Vector3(0, e[1], 0), Vector3(0.12, 0.95, 0.1), "ancient_dark", Vector3(0, yaw, 0), false)
			tm.box(c + d * (rad - 0.02) + Vector3(0, float(e[1]) + 0.05, 0), Vector3(0.38, 0.12, 0.1), "ancient_dark", Vector3(0, yaw, 0), false)
			for q: float in [-1.0, 1.0]:
				Stones.block(tm, c + d * rad + _way(float(e[0]) + PI / 2) * q * 0.27 + Vector3(0, e[1], 0), Vector3(0.24, 1.25, 0.14), "stone_warm_cut", Vector3(0, yaw, 0), 3, 0.04)
		if s > 0:
			# the finished one: a tall hat of slates, a flag, a lamp behind the shutters
			tm.cyl(c + Vector3(0, high + 0.2, 0), rad - 0.12, 1.7, "timber_old", 12)
			for k in 12:
				var a := TAU * k / 12.0
				J.beam(tm, c + _way(a) * (rad - 0.08) + Vector3(0, high + 0.2, 0), c + _way(a) * (rad - 0.08) + Vector3(0, high + 1.95, 0), 0.13, 0.12, "timber", 9800 + k, {"arris": 0.02})
			tm.cone_roof(c + Vector3(0, high + 1.85, 0), rad + 0.55, 3.7, "slate", 16, Vector3(0.3, 0, 0.12), 0.34)
			var tip := c + Vector3(0.3, high + 5.5, 0.12)
			tm.tube([tip - Vector3(0, 0.3, 0), tip + Vector3(0.03, 0.8, 0), tip + Vector3(-0.02, 2.0, 0)], [0.05, 0.036, 0.02], "timber_old", 6)
			J.cloth(p, 12, 5, "cloth_wine", 0, Vector2(2.0, 0.8), func(u: float, v: float) -> Vector3:
				return tip + Vector3(u * 2.0, 1.95 - 0.35 * u - 0.8 * v * (1.0 - 0.55 * u) - 0.14 * u * u, 0.2 * sin(u * 6.0) * u), "rtb")
		else:
			# the other: open to the sky, an engine on it under a cover, and a fire basket
			tm.push_at(c + Vector3(0, high + 0.2, 0), 25.0)
			_ballista(tm)
			tm.pop()
	# the wall between them comes forward on brackets under its battlements
	var x := -b.hw + 1.1
	while x < b.hw - 0.9:
		Stones.block(tm, Vector3(x, top - 0.62, b.hd + b.jetty + 0.14), Vector3(0.26, 0.28, 0.36), "stone_keep_cut", Vector3.ZERO, 2, 0.05)
		Stones.block(tm, Vector3(x, top - 0.34, b.hd + b.jetty + 0.24), Vector3(0.28, 0.28, 0.6), "stone_keep_cut", Vector3.ZERO, 2, 0.05)
		x += 0.78
	Stones.solid(tm, Vector3(0, top - 0.07, b.hd + b.jetty + 0.27), Vector3(b.hw * 2.0 - 1.0, 0.3, 0.7), "stone_keep", Vector3.ZERO, false)
	# arch stones over the gate, and round the back two stepped buttresses with a drain between
	for k in 9:
		var a := PI * (k + 0.5) / 9.0
		Stones.block(tm, Vector3(b.door_x + cos(a) * 1.28, 2.62 + sin(a) * 0.86, b.hd + 0.16), Vector3(0.44, 0.52, 0.36), "stone_warm_cut", Vector3(0, 0, rad_to_deg(a) - 90.0), 3, 0.05)
	# a giant's shield, taken in some war before the Wall: cleft, chained up, too heavy to sell
	tm.push(Transform3D(Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, -0.13), Vector3(b.hw + 1.02, 1.72, b.hd - 2.2)) * Transform3D(Basis(Vector3.UP, 1.1), Vector3.ZERO))
	_giant_shield(tm, r)
	tm.pop()


static func _ballista(tm: TownMesh) -> void:
	for k in 3:
		var a := TAU * k / 3.0
		J.beam(tm, _way(a) * 0.75, Vector3(0, 0.95, 0), 0.13, 0.12, "timber_old", 9820 + k, {"arris": 0.02})
	J.beam(tm, Vector3(0, 0.95, -0.95), Vector3(0, 1.32, 1.25), 0.2, 0.18, "timber_old", 9824, {"arris": 0.03})
	for s: float in [-1.0, 1.0]:
		tm.tube([Vector3(0, 1.24, 0.95), Vector3(s * 0.55, 1.29, 1.1), Vector3(s * 1.15, 1.2, 0.78), Vector3(s * 1.36, 1.17, 0.5)], [0.09, 0.075, 0.05, 0.028], "wood_dark", 8)
		tm.tube([Vector3(s * 1.36, 1.17, 0.5), Vector3(0, 1.06, -0.5)], [0.013, 0.013], "rope", 4)
	tm.tube([Vector3(0, 1.12, -0.55), Vector3(0, 1.48, 1.6)], [0.03, 0.03], "wood", 6)
	tm.tube([Vector3(0, 1.47, 1.55), Vector3(0, 1.49, 1.66), Vector3(0, 1.54, 1.9)], [0.035, 0.075, 0.004], "iron_rust", 5)


## Lying back against the wall on its rim, face up and out. Radius 1.6.
static func _giant_shield(tm: TownMesh, r: RandomNumberGenerator) -> void:
	var rad := 1.6
	for k in 9:
		var x := -rad + (k + 0.5) * rad * 2.0 / 9.0
		var half := sqrt(maxf(rad * rad - x * x, 0.05))
		if k == 6:      # cleft half way down
			J.plank(tm, Vector3(x, -half * 0.42, 0), Vector3(0.35, half * 1.14, 0.1), "timber_old", 9840 + k, {"arris": 0.02, "rough": 0.02})
			continue
		J.plank(tm, Vector3(x, 0, 0), Vector3(0.35, half * 2.0, 0.1), "shutter_clay" if k in [2, 3, 4] else "timber_old", 9840 + k, {"arris": 0.02, "rough": 0.012})
	var ring := []
	for k in 41:
		var a := lerpf(1.25, 1.25 + TAU * 0.955, k / 40.0)
		ring.append(Vector3(cos(a), sin(a), 0) * (rad + 0.02))
	tm.tube(ring, W._radii(41, 0.09, 0.09), "iron_rust", 8)
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(0, 0, 0.05)))
	tm.lathe(Vector3.ZERO, [Vector2(0.62, 0), Vector2(0.6, 0.05), Vector2(0.44, 0.07), Vector2(0.4, 0.2), Vector2(0.25, 0.36), Vector2(0.09, 0.42), Vector2(0.05, 0.62), Vector2(0, 0.63)], 20, "iron_rust")
	tm.pop()
	for k in 16:
		var a := TAU * k / 16.0
		tm.blob(Vector3(cos(a), sin(a), 0) * 1.36 + Vector3(0, 0, 0.07), Vector3(0.055, 0.055, 0.04), "verdigris", 7, 4)
	for k in 7:      # what it stopped
		var a := r.randf() * TAU
		var q := Vector3(cos(a), sin(a), 0) * r.randf_range(0.7, 1.2) + Vector3(0, 0, 0.06)
		var d := Vector3(r.randfn(0, 1), r.randfn(0, 1), 0).normalized() * 0.2
		tm.tube([q - d, q, q + d], [0.004, 0.02, 0.004], "coal", 4)
	for e: Vector3 in [Vector3(-0.8, 0.75, 0.05), Vector3(0.35, 1.1, 0.05), Vector3(1.0, -0.2, 0.05)]:
		W.arrow(tm, e, Vector3(0.1, -0.12, -1).normalized(), 1.5, "feather_dark")
	tm.add_shape(TownMesh.box_shape(Vector3(2.9, 3.1, 0.3)), Transform3D(), "timber")


# ---------------------------------------------------------------- the windmill

static func mill(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var rr := b.hw
	var top := b.top_y
	# boulders round its foot, bigger where the wind comes from
	for row in 3:
		_ring(tm, 0.12 + row * 0.46, rr + 0.44 - row * 0.15, Vector3(0.78 - row * 0.08, 0.52, 0.72 - row * 0.1), "ancient_cut", r, [[0.0, 0.44]], -9.0)
	# the cap turns on the tower like a boat on its keel: bow over the sails, stern to the tail pole
	tm.cyl(Vector3(0, top + 0.12, 0), rr + 0.08, 0.42, "timber_old", 22)
	_ring(tm, top + 0.3, rr + 0.1, Vector3(0.4, 0.16, 0.16), "timber_old", r)
	var hull := func(u: float, v: float) -> Vector3:      # u stern to bow, v over the ridge
		var z := lerpf(-rr - 1.0, rr + 0.95, u)
		var t := u * 2.0 - 1.0
		var half := (rr + 0.42) * pow(maxf(1.0 - pow(absf(t), 3.2), 0.0), 0.62) + 0.1
		var ridge := 2.75 + 0.5 * t * t + 0.35 * maxf(t, 0.0)
		var a := (v - 0.5) * PI
		var s := sin(a)
		var x := half * signf(s) * pow(absf(s), 0.8)
		var y := ridge * pow(maxf(cos(a), 0.0), 0.72)
		return Vector3(x, top + 0.42 + y - 0.1 * (1.0 - absf(cos(a))), z)
	J.sheet(tm, 26, 24, "shingle_wood", Vector3.UP, Vector2(8.6, 9.5), hull, true)
	# keel along the ridge, a carved end each way
	var keel := []
	for k in 13:
		keel.append((hull.call(k / 12.0, 0.5) as Vector3) + Vector3(0, 0.06, 0))
	tm.tube(keel, W._radii(13, 0.13, 0.13), "timber_old", 8)
	var bow: Vector3 = keel[12]
	tm.tube([bow, bow + Vector3(0, 0.45, 0.4), bow + Vector3(0, 1.05, 0.5), bow + Vector3(0, 1.4, 0.25), bow + Vector3(0, 1.25, -0.02), bow + Vector3(0, 1.05, 0.1)], [0.15, 0.13, 0.11, 0.09, 0.07, 0.04], "timber_old", 8)
	for s: float in [-1.0, 1.0]:
		var gun := []
		for k in 13:
			gun.append((hull.call(k / 12.0, 0.5 + s * 0.485) as Vector3) + Vector3(s * 0.05, 0.02, 0))
		tm.tube(gun, W._radii(13, 0.1, 0.1), "timber_old", 7)
	# the breast: boards round the windshaft
	J.sheet(tm, 12, 6, "boards_grey", Vector3.BACK, Vector2(4.0, 3.0), func(u: float, v: float) -> Vector3:
		var q: Vector3 = hull.call(0.93, lerpf(0.03, 0.97, u))
		return Vector3(q.x * 0.97, lerpf(top + 0.3, q.y - 0.03, v), q.z - 0.05), true)
	Kit.limb(tm, [Vector3(0, 9.6, 1.4), Vector3(0, 9.6, 4.9)], 0.27, 0.24, "timber_old", 9860, 12, 0.02, 0.1)
	# tail pole: how the miller turns his house to the wind. Two braces, a winch, posts to haul it to
	var hook := Vector3(0, top + 0.75, -rr - 0.7)
	var foot := Vector3(0.0, 1.05, -rr - 4.0)
	Kit.limb(tm, [hook, hook.lerp(foot, 0.5) - Vector3(0, 0.25, 0), foot, foot + Vector3(0, -0.15, -0.6)], 0.15, 0.12, "timber_old", 9861, 10, 0.05, 0.2)
	for s: float in [-1.0, 1.0]:
		Kit.limb(tm, [Vector3(s * (rr + 0.1), top + 0.5, -0.8), Vector3(s * rr * 0.62, lerpf(top, foot.y, 0.52), -rr - 1.6), foot + Vector3(s * 0.05, 0.1, 0.1)], 0.1, 0.085, "timber_old", 9863 + int(s), 9, 0.05, 0.2)
	for s: float in [-1.0, 1.0]:
		J.beam(tm, foot + Vector3(s * 0.38, 0.35, 0.1), foot + Vector3(s * 0.55, -1.35, 0.1), 0.12, 0.12, "timber_old", 9866 + int(s), {"arris": 0.02})
	tm.tube([foot + Vector3(-0.65, 0.05, 0.1), foot + Vector3(0.65, 0.05, 0.1)], [0.13, 0.13], "log", 10)
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		tm.tube([foot + Vector3(0.72, 0.05, 0.1), foot + Vector3(0.74, 0.05 + cos(a) * 0.6, 0.1 + sin(a) * 0.6)], [0.03, 0.024], "timber_old", 6)
	for k in 6:
		tm.tube(W._arc_v(Vector3.ZERO, 0.145, 12).map(func(v: Vector3) -> Vector3: return foot + Vector3(-0.22 + k * 0.05, 0.05 + v.x, 0.1 + v.y)), W._radii(13, 0.022, 0.022), "rope", 5)
	tm.add_shape(TownMesh.box_shape(Vector3(1.2, 1.7, 0.5)), Transform3D(Basis(), foot + Vector3(0, -0.4, 0.1)), "timber")
	for k in 7:      # the ring of posts, the rope made fast to one of them
		var a := PI + (k - 3) * 0.42
		var q := _way(a) * (rr + 4.4)
		if k == 3:
			continue
		Kit.limb(tm, [q - Vector3(0, 0.6, 0), q + Vector3(0, 0.35, 0), q + Vector3(0.02, 0.75, 0)], 0.12, 0.1, "timber_old", 9870 + k, 8, 0.06, 0.2)
		if k == 4:
			Kit.rope(tm, foot + Vector3(0, 0.05, 0.1), q + Vector3(0, 0.5, 0), 0.12, 0.022)
	# the hoist: a beam out of the bin floor over the gallery, a sack on its way up
	var hx := _way(1.35)
	var hy := top - 0.7
	J.beam(tm, hx * (rr - 0.3) + Vector3(0, hy, 0), hx * (rr + 1.75) + Vector3(0, hy + 0.1, 0), 0.2, 0.2, "timber_old", 9880, {"arris": 0.03})
	J.beam(tm, hx * (rr + 0.02) + Vector3(0, hy - 1.0, 0), hx * (rr + 1.1) + Vector3(0, hy, 0), 0.13, 0.12, "timber_old", 9881, {"arris": 0.02})
	var drop := hx * (rr + 1.6) + Vector3(0, hy, 0)
	tm.tube([drop, drop - Vector3(0, 5.4, 0)], [0.018, 0.018], "rope", 5)
	W.sack(tm, drop - Vector3(0, 6.15, 0), 20, "sackcloth", 1.35)


# ---------------------------------------------------------------- the map tower

## The oldest thing in the north quarter, and every keeper has built on it: boulders, then squared
## stone, then a bay of oak stuck on the side, and a stair up the outside that starts too high to use.
static func map_tower(b: TownBuilding, r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var rr := b.hw
	var top := b.top_y
	for row in 5:
		_ring(tm, 0.1 + row * 0.5, rr + 0.5 - row * 0.115, Vector3(0.95 - row * 0.07, 0.56, 0.7 - row * 0.07), "ancient_cut", r, [[0.0, 0.5 if row < 5 else 0.0]], -13.0)
	# string courses at each floor, the last with teeth under it
	for k in 3:
		var y := b.h1 + k * b.hu + 0.05
		_ring(tm, y, rr + 0.1, Vector3(0.62, 0.24, 0.34), "stone_warm_cut", r)
	for k in 30:
		var a := TAU * k / 30.0
		Stones.block(tm, _way(a) * (rr + 0.1) + Vector3(0, b.h1 + 2 * b.hu - 0.2, 0), Vector3(0.2, 0.26, 0.26), "stone_warm_cut", Vector3(0, rad_to_deg(a), 0), 2, 0.05)
	# the skyline as one sees it from the roof, let into the wall in copper all the way round:
	# whoever comes home can check it against the real one
	var line := []
	var low := []
	var yy := b.h1 + b.hu + 0.75
	for k in 97:
		var a := TAU * k / 96.0
		var peak := 0.0
		for e: Array in [[0.4, 0.55, 0.16], [0.75, 0.9, 0.12], [1.2, 0.4, 0.2], [1.75, 0.7, 0.1], [2.1, 1.05, 0.14], [2.6, 0.5, 0.2], [3.2, 0.35, 0.3], [3.9, 0.8, 0.11], [4.2, 0.62, 0.13], [4.9, 0.95, 0.15], [5.4, 0.45, 0.2], [5.85, 0.75, 0.1]]:
			peak = maxf(peak, float(e[1]) * (1.0 - absf(angle_difference(a, e[0])) / (float(e[2]) * 1.6)))
		line.append(_way(a) * (rr + 0.05) + Vector3(0, yy + peak + 0.03 * sin(k * 2.7), 0))
		low.append(_way(a) * (rr + 0.05) + Vector3(0, yy - 0.14, 0))
	tm.tube(line, W._radii(97, 0.036, 0.036), "verdigris", 5)
	tm.tube(low, W._radii(97, 0.026, 0.026), "verdigris", 5)
	# the outside stair, one long turn from over the door to the gallery; the bottom of it is gone
	var y0 := b.h1 + 1.0
	var n := 34
	var rail := []
	for k in n:
		var t := k / float(n - 1)
		var a := 2.2 + t * TAU * 0.98
		var y := lerpf(y0, top - 1.35, t)
		var short := k in [0, 5]
		Stones.block(tm, _way(a) * (rr + (0.25 if short else 0.45)) + Vector3(0, y, 0), Vector3(0.52, 0.17, 0.5 if short else 1.05), "ancient_cut", Vector3(0, rad_to_deg(a), r.randfn(0, 1.0)), 3, 0.05)
		if k % 3 == 1:
			var q := _way(a) * (rr + 0.88) + Vector3(0, y, 0)
			tm.tube([q, q + Vector3(0, 0.85, 0)], [0.028, 0.022], "iron_rust", 5)
			rail.append(q + Vector3(0, 0.82, 0))
	for k in rail.size() - 1:
		Kit.rope(tm, rail[k], rail[k + 1], 0.09, 0.016, "rope", 5)
	# the bay where the big maps are drawn, for the light: oak on brackets, leaded glass on three sides
	tm.push_at(_way(-0.95) * (rr - 0.25) + Vector3(0, b.h1 + b.hu * 2.0 + 0.25, 0), rad_to_deg(-0.95))
	_bay(b, tm)
	tm.pop()


static func _bay(b: TownBuilding, tm: TownMesh) -> void:
	var pts := [Vector2(-1.35, 0), Vector2(-0.85, 1.15), Vector2(0.85, 1.15), Vector2(1.35, 0)]
	for s: float in [-1.0, 1.0]:
		J.sweep(tm, PackedVector3Array([Vector3(s * 0.7, -1.7, 0.2), Vector3(s * 0.74, -0.95, 0.42), Vector3(s * 0.78, -0.3, 0.95)]), 0.2, 0.18, "timber_old", 9900 + int(s), {"arris": 0.03})
	for e: Array in [[-0.12, 0.2, 0.09], [0.95, 0.13, 0.03], [2.1, 0.22, 0.08]]:
		for k in 3:
			var p0: Vector2 = pts[k] * (1.0 + float(e[2]))
			var p1: Vector2 = pts[k + 1] * (1.0 + float(e[2]))
			J.beam(tm, Vector3(p0.x, e[0], p0.y), Vector3(p1.x, e[0], p1.y), float(e[1]), 0.22, "timber_old", 9904 + k + int(float(e[0]) * 10.0), {"arris": 0.025, "up": Vector3.UP})
	for q: Vector2 in pts:
		J.beam(tm, Vector3(q.x, -0.15, q.y), Vector3(q.x, 2.2, q.y), 0.16, 0.16, "timber_old", 9930 + int(q.x * 10.0), {"arris": 0.025})
	tm.box(Vector3(0, -0.06, 0.5), Vector3(2.0, 0.1, 1.2), "timber_old", Vector3.ZERO, false)
	for k in 3:
		var p0: Vector2 = pts[k]
		var p1: Vector2 = pts[k + 1]
		var m := (p0 + p1) * 0.5
		var d := (p1 - p0).normalized()
		var long := p0.distance_to(p1)
		tm.push_at(Vector3(m.x, 0, m.y), rad_to_deg(atan2(-d.y, d.x)))
		tm.box(Vector3(0, 0.42, 0), Vector3(long - 0.1, 0.95, 0.07), "boards_blue", Vector3.ZERO, false)
		b.light_window(false)
		tm.box(Vector3(0, 1.52, 0), Vector3(long - 0.14, 1.05, 0.04), "pane", Vector3.ZERO, false)
		for q in 4:
			var x := (q + 0.5) / 4.0 * long - long * 0.5
			tm.box(Vector3(x, 1.52, 0.03), Vector3(0.035, 1.05, 0.03), "timber_old", Vector3.ZERO, false)
		for y: float in [1.27, 1.77]:
			tm.box(Vector3(0, y, 0.03), Vector3(long - 0.12, 0.03, 0.025), "timber_old", Vector3.ZERO, false)
		tm.pop()
	# its own little roof, a bell of blue shingles
	J.sheet(tm, 12, 8, "shingle_blue", Vector3.UP, Vector2(4.0, 1.9), func(u: float, v: float) -> Vector3:
		var t := u * 3.0
		var i := mini(int(t), 2)
		var q: Vector2 = (pts[i] as Vector2).lerp(pts[i + 1], t - i) * lerpf(0.05, 1.28, v)
		return Vector3(q.x, 2.16 + 1.5 * pow(1.0 - v, 1.7) + 0.02 * sin(v * 24.0), q.y + 0.05), true)


# ---------------------------------------------------------------- the stargazer's roof

## A dome of copper ribs with a slot in it, on a drum the size of the attic, and the glass run out.
static func observatory(b: TownBuilding, _r: RandomNumberGenerator) -> void:
	var tm := b.tm
	var ridge: float = (b.markers._ridge as Vector3).y
	var rad := 2.0
	var c := Vector3(-signf(b._stack_at.x) * b.top_hw * 0.3, ridge - 1.75, 0)
	var face := 0.35      # where the slot looks: out over the street and up
	tm.cyl(c, rad, 2.35, "boards_blue", 24)
	for k in 12:
		var a := TAU * k / 12.0
		J.beam(tm, c + _way(a) * (rad + 0.02) + Vector3(0, 0.3, 0), c + _way(a) * (rad + 0.02) + Vector3(0, 2.4, 0), 0.15, 0.12, "timber_old", 9950 + k, {"arris": 0.02})
	var base := c + Vector3(0, 2.42, 0)
	tm.lathe(base - Vector3(0, 0.12, 0), [Vector2(rad - 0.2, 0), Vector2(rad + 0.26, 0), Vector2(rad + 0.3, 0.1), Vector2(rad + 0.22, 0.2), Vector2(rad - 0.2, 0.2)], 28, "timber_old")
	# a rail it runs on, with rollers
	for k in 16:
		var a := TAU * k / 16.0
		tm.push(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2), base + _way(a) * (rad + 0.05) + Vector3(0, 0.13, 0)))
		tm.cyl(Vector3(0, -0.06, 0), 0.075, 0.14, "brass", 9)
		tm.pop()
	var skin := func(a: float, e: float, out: float) -> Vector3:
		return base + Vector3(0, 0.18, 0) + _way(a) * (rad + 0.1 + out) * cos(e) + Vector3(0, (rad + 0.22 + out) * sin(e), 0)
	var gap := 0.3
	for k in 18:      # sheets between the ribs; the slot stays open to just past the top
		var a0 := face + gap + (TAU - 2.0 * gap) * k / 18.0
		var a1 := face + gap + (TAU - 2.0 * gap) * (k + 1) / 18.0
		J.sheet(tm, 3, 10, "copper_old", Vector3.UP, Vector2(0.7, 3.2), func(u: float, v: float) -> Vector3:
			return skin.call(lerpf(a0, a1, u), v * PI * 0.5, 0.012 * sin(k * 2.0)), true)
		var rib := []
		for q in 9:
			rib.append(skin.call(a0, q / 8.0 * PI * 0.5, 0.03))
		tm.tube(rib, W._radii(9, 0.045, 0.045), "verdigris", 6)
	for s: float in [-1.0, 1.0]:      # the slot's edges, and its two shutters slid back
		var edge := []
		for q in 9:
			edge.append(skin.call(face + s * gap, q / 8.0 * PI * 0.49, 0.05))
		tm.tube(edge, W._radii(9, 0.07, 0.07), "timber_old", 7)
		J.sheet(tm, 3, 9, "verdigris", Vector3.UP, Vector2(0.6, 2.6), func(u: float, v: float) -> Vector3:
			return skin.call(face + s * (gap + 0.06 + 0.3 * u), lerpf(0.05, 1.25, v), 0.1), true)
	tm.cyl(base, rad - 0.05, 0.05, "ancient_dark", 20)
	tm.lathe(base + Vector3(0, rad + 0.36, 0), [Vector2(0.2, 0), Vector2(0.24, 0.06), Vector2(0.08, 0.2), Vector2(0.11, 0.3), Vector2(0, 0.42)], 12, "brass")
	# the glass: four draws of brass on an oak cradle
	tm.push(Transform3D(Basis(Vector3.UP, face) * Basis(Vector3.RIGHT, -0.62), base + Vector3(0, 0.75, 0)))
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
	J.turned(tm, Vector3(0, -0.6, 0), [Vector2(0.12, 0), Vector2(0.13, 0.7), Vector2(0.17, 0.74), Vector2(0.17, 1.5), Vector2(0.21, 1.54), Vector2(0.21, 2.5), Vector2(0.26, 2.55), Vector2(0.26, 3.35), Vector2(0.33, 3.42), Vector2(0.33, 3.56), Vector2(0.27, 3.58), Vector2(0.25, 3.5), Vector2(0, 3.5)], 18, "brass")
	tm.cyl(Vector3(0, 2.92, 0), 0.24, 0.02, "gem_blue", 14)
	tm.pop()
	tm.pop()
	for s: float in [-1.0, 1.0]:
		J.beam(tm, base + _way(face + s * 0.5) * 0.5, base + _way(face) * 0.5 + _way(face + PI / 2) * s * 0.24 + Vector3(0, 1.15, 0), 0.14, 0.12, "timber_old", 9980 + int(s), {"arris": 0.02})
	# a hoop of the twelve signs round the drum, each a small plate: he can only see six of them from bed
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var q := c + _way(a) * (rad + 0.04) + Vector3(0, 1.9, 0)
		tm.push_at(q, rad_to_deg(a))
		tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3.ZERO))
		tm.lathe(Vector3.ZERO, [Vector2(0.23, 0), Vector2(0.23, 0.03), Vector2(0.19, 0.045), Vector2(0, 0.045)], 14, "timber_old")
		tm.pop()
		for j in 3 + k % 4:
			var w := j * 2.2 + k
			var e := Vector3(cos(w) * 0.12, sin(w) * 0.12, 0.05)
			tm.blob(e, Vector3(0.022, 0.022, 0.012), "brass", 6, 3)
			var w2 := (j + 1) * 2.2 + k
			if j < 2 + k % 4:
				tm.tube([e, Vector3(cos(w2) * 0.12, sin(w2) * 0.12, 0.05)], [0.006, 0.006], "brass", 4)
		tm.pop()


# ---------------------------------------------------------------- behind the bunkhouses

## Forty travellers a week have one wall between them and a bath. kind 0: the wash yard; 1: the long evening.
static func bunk_back(b: TownBuilding, r: RandomNumberGenerator, kind: int) -> void:
	var tm := b.tm
	var p := b.trade
	tm.push_at(Vector3(0, 0, -b.hd), 180.0)
	p.push_at(Vector3(0, 0, -b.hd), 180.0)
	var hw := b.hw
	if kind == 0:
		# a lean-to over the tubs
		for x: float in [-hw + 0.6, -hw + 3.4, -hw + 6.2]:
			J.beam(tm, Vector3(x, -0.3, 2.0), Vector3(x, 2.15, 2.0), 0.16, 0.16, "timber_old", 9990 + int(x * 3.0), {"arris": 0.03})
			J.beam(tm, Vector3(x, 1.55, 2.0), Vector3(x + 0.45, 2.12, 2.0), 0.1, 0.1, "timber_old", 10010 + int(x * 3.0), {"arris": 0.02})
			tm.add_shape(TownMesh.box_shape(Vector3(0.2, 2.2, 0.2)), Transform3D(Basis(), Vector3(x, 1.1, 2.0)), "timber")
		J.beam(tm, Vector3(-hw + 0.3, 2.18, 2.0), Vector3(-hw + 6.6, 2.18, 2.0), 0.15, 0.16, "timber_old", 10030, {"arris": 0.03})
		J.sheet(tm, 18, 8, "shingle_wood", Vector3.UP, Vector2(6.8, 2.6), func(u: float, v: float) -> Vector3:
			return Vector3(lerpf(-hw + 0.1, -hw + 6.8, u), lerpf(2.66, 2.16, v) + 0.045 * sin(u * 7.0) * sin(PI * v) + 0.016 * sin(v * 24.0), lerpf(0.02, 2.42, v)), true)
		for k in 2:      # two baths, one with somebody's duck and one with somebody's back brush
			var c := Vector3(-hw + 1.95 + k * 2.75, 0, 1.05)
			J.turned(tm, c, [Vector2(0.58, 0), Vector2(0.64, 0.05), Vector2(0.74, 0.72), Vector2(0.7, 0.73), Vector2(0.66, 0.6), Vector2(0, 0.6)], 22, "timber")
			for y: float in [0.16, 0.55]:
				tm.tube(W._arc_v(Vector3.ZERO, 0.665 + y * 0.12, 22).map(func(v: Vector3) -> Vector3: return c + Vector3(v.x, y, v.y)), W._radii(23, 0.022, 0.022), "iron_rust", 5)
			tm.cyl(c + Vector3(0, 0.6, 0), 0.655, 0.015, "water", 20)
			F.stool(p, c + Vector3(1.1, 0, 0.35))
			tm.add_shape(TownMesh.cyl_shape(0.72, 0.75), Transform3D(Basis(), c + Vector3(0, 0.37, 0)), "timber")
			J.cloth(p, 4, 7, ["cloth_cream", "cloth_slate"][k], 1, Vector2(0.5, 0.9), func(u: float, v: float) -> Vector3:
				return c + Vector3(1.4 + (u - 0.5) * 0.45, 2.0 - 0.85 * v, 0.96 + 0.05 * sin(u * 8.0) * v))
		# the copper, and the wood that feeds it
		tm.hewn(Vector3(-hw + 7.7, 0.4, 0.75), Vector3(1.15, 0.95, 1.1), "stone_dark", Vector3.ZERO, true)
		F.cauldron(tm, Vector3(-hw + 7.7, 0.55, 0.75), "water")
		tm.box(Vector3(-hw + 7.7, 0.32, 1.31), Vector3(0.42, 0.36, 0.03), "coal", Vector3.ZERO, false)
		woodpile(tm, Vector3(hw - 3.2, 0, 0.25), 11, 6, 0.8, r)
		tm.add_shape(TownMesh.box_shape(Vector3(2.4, 1.2, 0.9)), Transform3D(Basis(), Vector3(hw - 2.1, 0.6, 0.65)), "timber")
		F.barrel(tm, Vector3(-hw + 9.1, 0, 0.6), true)
	else:
		# a table as long as the wall it stands by, set with what people had on them
		for x: float in [-3.4, 0.0, 3.4]:
			for z: float in [1.75, 2.35]:
				J.beam(tm, Vector3(x, -0.3, z), Vector3(x, 0.74, 2.05), 0.13, 0.12, "timber_old", 10050 + int(x * 4.0 + z), {"arris": 0.02})
		for k in 3:
			J.plank(tm, Vector3(0.05 * k, 0.79, 1.74 + k * 0.31), Vector3(8.4 - 0.2 * k, 0.09, 0.29), "timber_old", 10060 + k, {"arris": 0.02, "rough": 0.012})
		tm.add_shape(TownMesh.box_shape(Vector3(8.4, 0.85, 0.95)), Transform3D(Basis(), Vector3(0, 0.42, 2.05)), "timber")
		for x: float in [-2.6, 0.1, 2.7]:
			F.bench(tm, Vector3(x, 0, 1.12), 0, 2.4)
			F.bench(tm, Vector3(x, 0, 2.95), 180, 2.4)
		for k in 9:
			var q := Vector3(-3.7 + k * 0.92, 0.835, 1.88 + 0.32 * (k % 2))
			if k % 3 == 0:
				tm.lathe(q, [Vector2(0.05, 0), Vector2(0.06, 0.02), Vector2(0.055, 0.12), Vector2(0.045, 0.12), Vector2(0.04, 0.03), Vector2(0, 0.03)], 10, "timber")
			elif k % 3 == 1:
				tm.lathe(q, [Vector2(0.07, 0), Vector2(0.15, 0.05), Vector2(0.14, 0.055), Vector2(0, 0.02)], 14, "clay")
			else:
				tm.tube([q, q + Vector3(0, 0.12, 0)], [0.035, 0.028], "wax", 8)
		# a string of lamps from the eaves to two crooked poles
		var ends := [Vector3(-hw + 0.8, 2.75, 0.4), Vector3(-hw + 1.4, 2.9, 3.3), Vector3(hw - 1.4, 2.95, 3.3), Vector3(hw - 0.8, 2.75, 0.4)]
		for q: Vector3 in [ends[1], ends[2]]:
			Kit.limb(tm, [q - Vector3(0, 3.2, 0), q - Vector3(0.1, 1.4, 0), q], 0.085, 0.055, "bark", 10070 + int(q.x), 9, 0.08, 0.3)
		for k in 3:
			var rope := Kit.rope(p, ends[k], ends[k + 1], 0.35 if k == 1 else 0.12, 0.012)
			for j in ([2, 4, 6] if k == 1 else [4]):
				F.lantern(p, rope[j], "lantern", 0.6)
	# both: everybody who stays a week cuts their height in the doorpost and their name in the wall
	var hx := hw - 0.55 if kind == 1 else 1.0
	J.beam(tm, Vector3(hx, 0, 0.08), Vector3(hx, 2.35, 0.08), 0.2, 0.12, "timber_old", 10080, {"arris": 0.02})
	for k in 14:
		var y := 0.95 + k * 0.083 + r.randfn(0, 0.01)
		p.tube([Vector3(hx - 0.08, y, 0.145), Vector3(hx + (0.02 if k % 3 else 0.08), y + 0.008, 0.145)], [0.007, 0.007], "ancient_dark", 4)
	# a dartboard that was a barrel head, worn through at one number
	var bx := -0.4 if kind == 0 else -hw + 2.2
	var board := Vector3(bx, 1.62, 0.06)
	p.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), board))
	p.lathe(Vector3.ZERO, [Vector2(0.36, 0), Vector2(0.36, 0.07), Vector2(0.33, 0.08), Vector2(0, 0.08)], 20, "timber")
	p.lathe(Vector3(0, 0.081, 0), [Vector2(0.24, 0), Vector2(0.24, 0.004), Vector2(0.14, 0.004), Vector2(0.14, 0)], 20, "paint_cream")
	p.lathe(Vector3(0, 0.081, 0), [Vector2(0.07, 0), Vector2(0.07, 0.006), Vector2(0, 0.006)], 12, "paint_red")
	p.pop()
	for k in 5:
		var q := board + Vector3(r.randfn(0.03, 0.09), r.randfn(0.02, 0.09), 0.08)
		p.tube([q, q + Vector3(0.0, -0.01, 0.13)], [0.004, 0.009], "iron", 4)
		p.box(q + Vector3(0, -0.01, 0.15), Vector3(0.045, 0.045, 0.05), ["feather", "feather_red", "feather_dark"][k % 3], Vector3(0, 0, 45), false)
	p.pop()
	tm.pop()


## Split wood stacked by somebody who cares: along +X from its foot, cut ends to +Z.
static func woodpile(tm: TownMesh, at: Vector3, wide: int, high: int, long: float, r: RandomNumberGenerator, slope := true) -> void:
	for row in high:
		var n := wide - (row / 2 * 2 if slope else 0)
		for k in n:
			var s := r.randf_range(0.088, 0.122)
			var q := at + Vector3((row / 2 if slope else 0) * 0.215 + k * 0.215 + 0.107 * (row % 2), 0.1 + row * 0.193, r.randf_range(-0.04, 0.04))
			tm.tube([q, q + Vector3(0, 0, long)], [s, s], "bark", 7)
			tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), q + Vector3(0, 0, long)))
			tm.cyl(Vector3.ZERO, s * 0.88, 0.012, "log", 7)
			tm.pop()
