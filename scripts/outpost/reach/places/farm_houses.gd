extends RefCounted
## The outbuildings of the western farms (steading.gd, kinds "barn" and "byre"). The barn is an open frame of crooked
## trunks under a straw roof, where bonegrain hangs head down to dry and the wickgourds wait for the graves that need
## them. The byre is a low house of field stones with turf on it. Origin: middle of the floor, +Z where one goes in.

const S := preload("res://scripts/outpost/reach/places/steading.gd")
const Crops := preload("res://scripts/outpost/reach/places/west_crops.gd")
const Kit := S.Kit
const J := S.J
const W := S.W
const StrawRoof := S.StrawRoof

const BARN := {"hx": 3.6, "hz": 2.5, "eave": 2.75, "ridge": 5.0}
const BAYS := [-3.25, -1.05, 1.15, 3.25]
const BYRE := {"hx": 2.55, "hz": 1.95, "eave": 2.24, "ridge": 3.50, "door": 0.35}


# ---------------------------------------------------------------- the barn

static func barn(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value * 41 + 5)
	var hx: float = BARN.hx
	var hz: float = BARN.hz
	var eave: float = BARN.eave
	var ridge: float = BARN.ridge
	var pz := hz - 0.16
	# trodden earth, higher than the field round it, and a threshing floor of old boards in the middle bay
	var n := FastNoiseLite.new()
	n.seed = seed_value
	J.sheet(tm, 40, 30, "earth_floor", Vector3.UP, Vector2(hx * 2.4, hz * 2.4), func(u: float, v: float) -> Vector3:
		var x := lerpf(-hx - 0.5, hx + 0.5, u)
		var z := lerpf(-hz - 0.45, hz + 0.45, v)
		var edge := minf(hx + 0.5 - absf(x), hz + 0.45 - absf(z)) + 0.35 * n.get_noise_2d(x * 60.0, z * 60.0)
		return Vector3(x, lerpf(-0.24, 0.0, smoothstep(-0.05, 0.55, edge)) + 0.05 * n.get_noise_2d(x * 70.0, z * 70.0), z))
	tm.add_shape(TownMesh.box_shape(Vector3(hx * 2.0, 0.5, hz * 2.0)), Transform3D(Basis(), Vector3(0, -0.26, 0)), "earth")
	var x := -0.92
	while x < 1.0:
		var w := r.randf_range(0.17, 0.27)
		J.plank(tm, Vector3(x + w * 0.5, 0.012 + r.randfn(0, 0.004), r.randfn(0, 0.05)), Vector3(w - 0.012, 0.05, hz * 1.72 + r.randfn(0, 0.06)), "house_wood" if r.randf() < 0.7 else "house_wood_dark", seed_value * 3 + int(x * 50.0), {"rot": Vector3(r.randfn(0, 0.15), r.randfn(0, 0.5), r.randfn(0, 0.5))})
		x += w
	tm.weather()
	var posts := {}
	# four frames of trees as they grew, each foot on a stone so that it does not rot
	for k in BAYS.size():
		var bx: float = BAYS[k]
		for sz: float in [-1.0, 1.0]:
			var lean := Vector3(r.randfn(0, 0.05), 0, r.randfn(0, 0.03))
			var bend := Vector3(r.randfn(0, 0.07), 0, r.randfn(0, 0.05))
			S._stone(tm, Vector3(bx + lean.x, -0.06, sz * pz + lean.z), Vector3(0.48, 0.30, 0.44), Vector3(r.randfn(0, 3), r.randf() * 90.0, r.randfn(0, 3)), 5)
			posts[[k, sz]] = Kit.limb(tm, [Vector3(bx, 0.07, sz * pz) + lean, Vector3(bx, 1.3, sz * pz) + bend, Vector3(bx, eave + 0.05, sz * pz)], r.randf_range(0.135, 0.165), 0.115, ["weathered_new", "weathered"][int(k == 1 and sz > 0.0 or k == 2 and sz < 0.0)], seed_value * 7 + k * 2 + int(sz), 12, 0.24, 0.8)
			tm.add_shape(TownMesh.cyl_shape(0.15, eave), Transform3D(Basis(), Vector3(bx, eave * 0.5, sz * pz)), "wood")
			# a knee from the post to the beam, grown bent
			Kit.limb(tm, [_on(posts[[k, sz]], eave - 1.0), Vector3(bx + 0.02, eave - 0.42, sz * (pz - 0.20)), Vector3(bx, eave + 0.05, sz * (pz - 0.85))], 0.062, 0.05, "timber_old", seed_value * 7 + k * 5 + int(sz) + 40, 8, 0.14, 0.5)
		tm.weather(true)
	for k in 3:
		var bx: float = BAYS[k]
		for sz: float in [-1.0, 1.0]:
			if true:
				var nx: float = BAYS[k + 1]
				for way: float in [0.0, 1.0]:
					var px := lerpf(bx, nx, way)
					var to := lerpf(bx, nx, 0.30 if way == 0.0 else 0.70)
					Kit.limb(tm, [_on(posts[[k + int(way), sz]], eave - 0.86), Vector3(lerpf(px, to, 0.32), eave - 0.30, sz * pz), Vector3(to, eave + 0.13, sz * pz)], 0.055, 0.045, "timber_old", seed_value + k * 11 + int(way * 3.0 + sz), 8, 0.14, 0.5)
	for k in BAYS.size():
		var bx: float = BAYS[k]
		# the beam across, the post on it that carries the ridge, and two rafters as thick as an arm
		Kit.limb(tm, [Vector3(bx, eave + 0.02, -pz - 0.30), Vector3(bx + r.randfn(0, 0.05), eave + 0.10, 0), Vector3(bx, eave + 0.02, pz + 0.30)], 0.125, 0.105, "timber_old", seed_value * 5 + k + 60, 11, 0.16, 0.5)
		Kit.limb(tm, [Vector3(bx, eave + 0.16, 0), Vector3(bx + r.randfn(0, 0.03), (eave + ridge) * 0.5, 0.02), Vector3(bx, ridge - 0.22, 0)], 0.085, 0.07, "timber_old", seed_value * 5 + k + 70, 9, 0.14, 0.5)
		for sz: float in [-1.0, 1.0]:
			Kit.limb(tm, [Vector3(bx, eave + 0.55, sz * 0.05), Vector3(bx, eave + 0.95, sz * 0.48), Vector3(bx, StrawRoof.under(hz, eave, ridge, 1.05) - 0.20, sz * 1.05)], 0.05, 0.04, "timber_old", seed_value * 5 + k + 80 + int(sz), 7, 0.14, 0.5)
	for sz: float in [-1.0, 1.0]:
		Kit.limb(tm, [Vector3(-hx - 0.25, eave + 0.14, sz * pz), Vector3(-1.0, eave + 0.17, sz * pz + 0.02), Vector3(1.2, eave + 0.13, sz * pz - 0.03), Vector3(hx + 0.25, eave + 0.15, sz * pz)], 0.10, 0.085, "timber_old", seed_value * 5 + 90 + int(sz), 10, 0.16, 0.5)
	tm.weather(false)
	StrawRoof.lay(tm, hx, hz, eave + 0.16, ridge, seed_value * 17 + 9, {"poles": "timber_old", "gap": Vector2(0.8, 2.3)})
	# hurdles keep the wind off: all along the back and round the west end
	for k in 3:
		_hurdle(tm, Vector3(BAYS[k] + 0.16, 0, -pz + 0.02), Vector3(BAYS[k + 1] - 0.16, 0, -pz + 0.02), [1.75, 1.35, 1.85][k], seed_value * 3 + k)
	_hurdle(tm, Vector3(BAYS[0] + 0.02, 0, -pz + 0.16), Vector3(BAYS[0] + 0.02, 0, 0.15), 1.62, seed_value * 3 + 5)
	_hurdle(tm, Vector3(BAYS[3], 0, -pz + 0.16), Vector3(BAYS[3], 0, -0.55), 1.15, seed_value * 3 + 6)
	# poles over the beams in two bays, for what has to dry
	for e: Array in _rails():
		Kit.limb(tm, [e[0], ((e[0] as Vector3) + e[1]) * 0.5 - Vector3(0, 0.04, 0), e[1]], 0.036, 0.03, "timber_old", seed_value + int((e[0] as Vector3).z * 31.0), 7, 0.12, 0.5)
	# what one works with
	W.pitchfork(tm, Vector3(-0.72, 0.03, -pz + 0.34), 8)
	W.broom(tm, Vector3(1.48, 0.02, -pz + 0.30), 5, 12)
	_flail(tm, Vector3(1.02, 1.62, pz - 0.16), r)
	_ladder(tm, Vector3(-1.28, 0.0, 0.85), Vector3(-1.16, 2.92, 0.30), seed_value)
	_sieve(tm, Vector3(0.62, 0.05, 0.55), 0.36, Vector3(3, 20, -2), r)
	_sieve(tm, Vector3(0.95, 0.34, -1.72), 0.33, Vector3(74, 0, 0), r)
	W.wheelbarrow(tm, Vector3(2.15, 0.0, 1.05), 205, "")
	for e: Array in [[2.85, -1.75, 30.0, 1.15, false], [2.45, -1.95, 110.0, 1.0, false], [2.88, -1.28, 200.0, 0.95, true]]:
		W.sack(tm, Vector3(e[0], 0.02, e[1]), e[2], "hessian", e[3], e[4])
	W.rope_coil(tm, Vector3(1.9, 0.03, -1.85), 0.19, 4)
	_litter(tm, r, Vector3(0, 0.05, 0), 1.3, 150)
	_litter(tm, r, Vector3(-2.2, 0.02, 0.5), 1.1, 110)
	_litter(tm, r, Vector3(0.2, 0.01, hz - 0.45), 0.6, 60)
	for sx: float in [-1.0, 1.0]:      # grass where no foot goes
		for k in 12:
			var p := Vector3(sx * (hx + r.randf_range(0.0, 0.4)), -S.UP - 0.03, r.randf_range(-hz - 0.3, hz + 0.2))
			tm.herb(["tussock", "meadow", "plume"][k % 3], p, r.randf_range(0.5, 0.95), r.randf() * TAU, S.OAT)
	for k in 18:
		tm.herb(["tussock", "meadow", "plume"][k % 3], Vector3(r.randf_range(-hx, hx), -S.UP - 0.03, -hz - r.randf_range(0.05, 0.5)), r.randf_range(0.5, 1.0), r.randf() * TAU, S.OAT)


## Where a post is at this height: what leans on it begins inside it.
static func _on(path: PackedVector3Array, y: float) -> Vector3:
	for k in path.size() - 1:
		if path[k + 1].y >= y:
			return path[k].lerp(path[k + 1], clampf(inverse_lerp(path[k].y, path[k + 1].y, y), 0.0, 1.0))
	return path[-1]


static func _rails() -> Array:
	var y: float = BARN.eave + 0.20
	return [[Vector3(-3.5, y, -1.25), Vector3(-0.8, y, -1.2)], [Vector3(-3.5, y, -0.35), Vector3(-0.8, y, -0.40)], [Vector3(-3.5, y, 0.55), Vector3(-0.8, y, 0.60)],
		[Vector3(0.9, y, -1.1), Vector3(3.5, y, -1.15)], [Vector3(0.9, y, 0.7), Vector3(3.5, y, 0.62)]]


## Hazel rods woven through stakes, some of them sprung loose.
static func _hurdle(tm: TownMesh, a: Vector3, b: Vector3, high: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var along := b - a
	var long := along.length()
	along /= long
	var out := along.cross(Vector3.UP)
	var stakes := maxi(4, roundi(long / 0.30))
	for k in stakes:
		var p := a + along * long * (k + 0.5) / stakes
		tm.tube([p - Vector3(0, 0.1, 0), p + Vector3(0, high * 0.5, 0) + along * r.randfn(0, 0.012), p + Vector3(0, high + r.randf_range(0.03, 0.17), 0) + along * r.randfn(0, 0.02)], [0.021, 0.019, 0.014], "timber_old", 6)
	var y := 0.05
	var row := 0
	while y < high:
		var thick := r.randf_range(0.010, 0.0165)
		if r.randf() > 0.035:
			var loose := r.randf() < 0.07
			var pts := []
			var radii := []
			for k in stakes * 2 + 1:
				var t := float(k) / (stakes * 2)
				var s := sin(k * PI * 0.5) * (1.0 if row % 2 else -1.0)      # before one stake and behind the next
				var p := a + along * (t * (long + 0.06) - 0.03) + out * s * 0.024 + Vector3(0, y + 0.012 * sin(t * 5.0 + row) + r.randfn(0, 0.003), 0)
				if loose:
					p += out * 0.16 * pow(maxf(0.0, t - 0.7) / 0.3, 2.0) + Vector3(0, 0.05 * pow(maxf(0.0, t - 0.7) / 0.3, 2.0), 0)
				pts.append(p)
				radii.append(thick * (1.0 - 0.35 * (t if row % 2 else 1.0 - t)))
			tm.tube(pts, radii, ["bark", "timber_old", "bark_pale", "weathered"][r.randi() % 4], 5)
		y += thick * 2.0 + 0.002
		row += 1
	tm.add_shape(TownMesh.box_shape(Vector3(long, high, 0.06)), Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), (a + b) * 0.5 + Vector3(0, high * 0.5, 0)), "wood")


static func _ladder(tm: TownMesh, a: Vector3, b: Vector3, seed_value: int) -> void:
	var r := J.dice(seed_value)
	for s: float in [-1.0, 1.0]:
		var o := Vector3(0.21 * s, 0, 0)
		Kit.limb(tm, [a + o * 1.1, (a + b) * 0.5 + o + Vector3(r.randfn(0, 0.015), 0, 0), b + o * 0.85], 0.034, 0.026, "timber_old", seed_value + int(s), 7, 0.08, 0.4)
	for k in 9:
		var t := (k + 0.7) / 9.4
		var p := a.lerp(b, t)
		var w := lerpf(0.25, 0.20, t)
		var dip := 0.012 * sin(t * PI)
		tm.tube([p + Vector3(-w, r.randfn(0, 0.008), 0), p - Vector3(0, dip, 0), p + Vector3(w, r.randfn(0, 0.008), 0)], [0.015, 0.0125, 0.015], "house_wood", 7)


## Two staves and a thong: it hangs from a peg in the post.
static func _flail(tm: TownMesh, hook: Vector3, r: RandomNumberGenerator) -> void:
	tm.tube([hook + Vector3(0, -0.02, 0.10), hook + Vector3(0, 0.03, -0.05)], [0.012, 0.015], "timber_old", 6)
	tm.tube([hook + Vector3(0.03, -0.05, -0.02), hook + Vector3(0.05, -0.7, -0.01), hook + Vector3(0.06, -1.42, -0.03)], [0.017, 0.0155, 0.017], "house_wood", 8)
	tm.tube([hook + Vector3(-0.05, -0.10, -0.03), hook + Vector3(-0.055, -0.42, -0.02), hook + Vector3(-0.06, -0.74, -0.03)], [0.021, 0.026, 0.023], "house_wood_dark", 8)
	tm.tube([hook + Vector3(0.03, -0.07, -0.02), hook + Vector3(0.02, -0.01, -0.02), hook + Vector3(-0.02, 0.025, -0.025), hook + Vector3(-0.05, -0.03, -0.03), hook + Vector3(-0.05, -0.12, -0.03)], [0.007, 0.006, 0.006, 0.006, 0.007], "leather", 6)
	r.randf()


## A winnowing tray of bent wood and split willow, kernels left in it.
static func _sieve(tm: TownMesh, c: Vector3, rad: float, rot: Vector3, r: RandomNumberGenerator) -> void:
	tm.push(Transform3D(Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z))), c))
	J.sheet(tm, 32, 3, "house_wood", Vector3.UP, Vector2(rad * 6.2, 0.1), func(u: float, v: float) -> Vector3:      # the hoop: up outside, over, down inside
		var a := u * TAU
		var o: Vector2 = [Vector2(rad, 0.0), Vector2(rad, 0.095), Vector2(rad - 0.013, 0.095), Vector2(rad - 0.013, 0.01)][roundi(v * 3.0)]
		return Vector3(cos(a) * o.x, o.y + 0.006 * sin(a * 2.0), sin(a) * o.x), true)
	var n := 15
	for k in n:
		for way in 2:
			var q := (float(k) + 0.5) / n * 2.0 - 1.0
			var half := sqrt(maxf(0.0, 1.0 - q * q)) * (rad - 0.008)
			var at := q * (rad - 0.008)
			var y := 0.014 + 0.004 * way
			var p := Vector3(at, y, -half) if way == 0 else Vector3(-half, y, at)
			var e := Vector3(at, y, half) if way == 0 else Vector3(half, y, at)
			tm.tube([p, (p + e) * 0.5 - Vector3(0, 0.012, 0), e], [0.007, 0.0085, 0.007], "straw" if r.randf() < 0.7 else "timber_old", 4)
	if absf(rot.x) < 30.0:
		for k in 46:
			var q := Vector2.from_angle(r.randf() * TAU) * absf(r.randfn(0, rad * 0.42))
			if q.length() < rad - 0.05:
				tm.blob(Vector3(q.x, 0.030 + r.randf() * 0.022 * (1.0 - q.length() / rad), q.y), Vector3(0.012, 0.008, 0.009) * r.randf_range(0.8, 1.2), "bone", 5, 3)
	tm.pop()


static func _litter(tm: TownMesh, r: RandomNumberGenerator, c: Vector3, wide: float, n: int) -> void:
	for k in n:
		var p := c + Vector3(r.randfn(0, wide * 0.5), r.randf() * 0.008, r.randfn(0, wide * 0.5))
		var d := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * r.randf_range(0.03, 0.15)
		tm.tube([p - d, p + Vector3(d.z * 0.25, 0.010, -d.x * 0.25), p + d], [0.0028, 0.0028, 0.0018], "straw", 3)


static func barn_finish(home: Node3D, seed_value: int) -> void:
	var r := J.dice(seed_value * 13 + 1)
	var hung := []      # sheaves, head down
	for e: Array in _rails():
		var a: Vector3 = e[0]
		var b: Vector3 = e[1]
		if a.x > 0.0:
			continue
		var t := 0.10
		while t < 0.95:
			if r.randf() > 0.10:
				hung.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.RIGHT, PI + r.randfn(0, 0.06)) * Basis.from_scale(Vector3.ONE * r.randf_range(0.88, 1.08)), a.lerp(b, t) + Vector3(0, r.randf_range(0.02, 0.10), r.randfn(0, 0.02))))
			t += r.randf_range(0.125, 0.165)
	for k in 9:      # and those that are dry, stood against the west hurdle
		var z := -1.95 + 0.26 * k if k < 7 else -1.6 + (k - 7) * 0.5
		var out := 0.30 if k < 7 else 0.72
		hung.append(Transform3D(Basis(Vector3.UP, r.randfn(0, 0.25)) * Basis(Vector3.BACK, 0.22 + r.randfn(0, 0.05)) * Basis(Vector3.UP, r.randf() * TAU), Vector3(-3.18 + out, 0.0, z)))
	Crops.sheaves(home, hung, seed_value)
	for e: Array in _rails():
		if (e[0] as Vector3).x > 0.0:
			Crops.garland(home, e[0], e[1], seed_value + int((e[0] as Vector3).z * 10.0))
	TownFx.light(home, Vector3(2.2, 2.0, -0.2), Color(1.0, 0.66, 0.36), 0.35, 4.0)


# ---------------------------------------------------------------- the byre

static func byre(tm: TownMesh, seed_value: int) -> void:
	var r := J.dice(seed_value * 43 + 3)
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.5
	var was := {}
	for key: String in ["byre_wash", "clay_daub", "earth_floor"]:
		was[key] = tm._surf(key).v.size()
	var hx: float = BYRE.hx
	var hz: float = BYRE.hz
	var eave: float = BYRE.eave
	var ridge: float = BYRE.ridge
	var door: float = BYRE.door
	var ix := hx - S.T
	var iz := hz - S.T
	var over := 0.26
	var top := func(x: float, z: float) -> float:      # of the turf
		var s := absf(z) / (hz + over)
		return lerpf(ridge, eave + 0.02, pow(s, 1.25)) - 0.13 * (1.0 - pow(x / hx, 2.0)) + 0.16 * n.get_noise_2d(x * 1.6, z * 1.6) + 0.07 * n.get_noise_2d(x * 5.0, z * 5.0)
	var flat := func(_x: float) -> float: return eave + 0.02
	var gable := func(z: float) -> float: return lerpf(ridge, eave + 0.02, pow(absf(z) / (hz + over), 1.25)) - 0.22
	var front := [[door - 0.58, door + 0.58, -0.06, 2.10]]
	tm.push_at(Vector3(0, 0, hz), 0)
	S._wall(tm, hx, ix, flat, front, seed_value * 11 + 1, "byre_wash")
	tm.weather()
	for sx: float in [-1.0, 1.0]:
		J.beam(tm, Vector3(door + sx * 0.57, -0.12, -0.16), Vector3(door + sx * 0.56, 1.70, -0.17), 0.15, 0.24, "timber_old", seed_value + 6 + int(sx), {"up": Vector3.BACK})
	J.beam(tm, Vector3(door - 0.98, 1.76, -0.18), Vector3(door + 0.98, 1.79, -0.18), 0.38, 0.19, "timber_old", seed_value + 3)
	J.beam(tm, Vector3(door - 0.9, 1.99, -0.30), Vector3(door + 0.9, 2.00, -0.30), 0.52, 0.25, "timber_old", seed_value + 4)
	tm.weather(false)
	S._stone(tm, Vector3(door + 0.05, 1.83, 0.0), Vector3(1.95, 0.32, 0.36), Vector3(-2, 0, 1.4), 7)      # one long stone over the door
	S._stone(tm, Vector3(door, -0.11, 0.24), Vector3(1.25, 0.15, 0.55), Vector3(1.0, -3, 0.6), 6)
	S._stone(tm, Vector3(door, -0.055, -0.36), Vector3(1.2, 0.14, 0.62), Vector3(0.5, 2, 0), 5, "house_stone")
	_half_door(tm, Vector3(door - 0.49, 0, -0.10), seed_value)
	tm.pop()
	tm.push_at(Vector3(0, 0, -hz), 180)
	S._wall(tm, hx, ix, flat, [[-0.35, 0.10, 0.95, 1.32]], seed_value * 11 + 2, "byre_wash")
	tm.pop()
	for s: float in [-1.0, 1.0]:
		tm.push_at(Vector3(s * hx, 0, 0), 90.0 * s)
		S._wall(tm, hz, iz, gable, [], seed_value * 11 + 5 + int(s), "byre_wash")
		tm.pop()
	# the roof: poles, brush, bark, and a foot of turf that hangs over the walls
	var ox := hx + 0.16
	var oz := hz + over
	for side: float in [-1.0, 1.0]:
		J.sheet(tm, 44, 24, "mound_turf", Vector3(0, 1, side * 0.4), Vector2(5.4, 0), func(u: float, v: float) -> Vector3:
			var x := lerpf(-ox, ox, u)
			var ragged := 0.10 * n.get_noise_2d(x * 3.0, side * 20.0)
			var end := 1.0 - smoothstep(0.90, 1.0, absf(x) / ox)
			if v <= 0.8:
				var z := (oz + ragged) * v / 0.8
				return Vector3(x, float(top.call(x, side * z)) - 0.10 * (1.0 - end), side * z)
			var a := (v - 0.8) / 0.2      # and down over its edge
			return Vector3(x, float(top.call(x, side * (oz + ragged))) - 0.24 * a - 0.10 * (1.0 - end), side * (oz + ragged + 0.05 * sin(a * PI) - 0.07 * a)))
		J.sheet(tm, 30, 8, "bark", Vector3(0, -1, 0), Vector2(5, 2), func(u: float, v: float) -> Vector3:      # its underside
			var x := lerpf(-ox + 0.02, ox - 0.02, u)
			var z := lerpf(0.0, oz - 0.03, v)
			return Vector3(x, float(top.call(x, side * z)) - 0.24, side * z))
		for e: float in [-1.0, 1.0]:      # the cut ends of the sods, a board against them so that they stay
			J.sheet(tm, 20, 3, "mound_turf", Vector3(e, 0, 0), Vector2(2.2, 0), func(u: float, v: float) -> Vector3:
				var z := oz * u
				return Vector3(e * (ox + 0.03 * sin(v * PI)), lerpf(float(top.call(e * ox, side * z)) - 0.10, lerpf(ridge, eave + 0.02, pow(z / oz, 1.25)) - 0.24, v), side * z))
			tm.weather()
			J.beam(tm, Vector3(e * (ox + 0.05), ridge - 0.20, side * -0.10), Vector3(e * (ox + 0.05), eave - 0.17, side * (oz + 0.06)), 0.13, 0.045, "timber_old", seed_value + int(e * 3.0 + side), {"up": Vector3(e, 0, 0)})
			tm.weather(false)
		for k in 34:      # brushwood, laid close
			var z := lerpf(0.03, oz - 0.17, k / 33.0) + r.randfn(0, 0.012)
			var pts := []
			for q in 9:
				var x := lerpf(-ox + 0.05, ox - 0.05, q / 8.0)
				pts.append(Vector3(x, float(top.call(x, side * z)) - 0.265 + r.randfn(0, 0.008), side * (z + r.randfn(0, 0.014))))
			tm.tube(pts, W._radii(9, r.randf_range(0.022, 0.034), r.randf_range(0.016, 0.026)), ["bark", "bark_felled", "timber_old"][r.randi() % 3], 6)
		for k in 9:
			var x := lerpf(-ox + 0.14, ox - 0.14, k / 8.0) + r.randfn(0, 0.05)
			Kit.limb(tm, [Vector3(x, float(top.call(x, 0.0)) - 0.33, side * -0.08), Vector3(x + r.randfn(0, 0.03), float(top.call(x, side * oz * 0.5)) - 0.34, side * oz * 0.5), Vector3(x, minf(eave - 0.17, float(top.call(x, side * (oz - 0.45))) - 0.33), side * (oz - 0.45))], r.randf_range(0.045, 0.06), 0.04, "timber_old", seed_value * 3 + k * 2 + int(side), 7, 0.14, 0.5)
		var pts := PackedVector3Array()
		for x: float in [-ox, ox]:
			pts.append_array([Vector3(x, ridge, 0), Vector3(x, ridge - 0.25, 0), Vector3(x, eave, side * oz), Vector3(x, eave - 0.2, side * oz)])
		tm.add_shape(TownMesh.hull_shape(pts), Transform3D.IDENTITY, "dirt")
	Kit.limb(tm, [Vector3(-ox + 0.05, ridge - 0.33, 0), Vector3(0, ridge - 0.45, 0.02), Vector3(ox - 0.05, ridge - 0.33, 0)], 0.085, 0.075, "timber_old", seed_value + 77, 10, 0.16, 0.5)
	Kit.limb(tm, [Vector3(-0.55, 0.0, 0.0), Vector3(-0.50, 1.1, 0.04), Vector3(-0.56, ridge - 0.50, 0)], 0.095, 0.075, "timber_old", seed_value + 78, 10, 0.2, 0.6)
	tm.add_shape(TownMesh.cyl_shape(0.1, 2.4), Transform3D(Basis(), Vector3(-0.55, 1.2, 0)), "wood")
	for k in 420:      # hay stands on it
		var p := Vector3(r.randf_range(-ox, ox), 0, r.randf_range(-oz, oz))
		if n.get_noise_2d(p.x * 2.4, p.z * 2.4 + 50.0) < -0.15 + 0.35 * r.randf():
			continue
		p.y = float(top.call(p.x, p.z)) - 0.04
		tm.herb(["meadow", "tussock", "plume", "daisy", "tussock", "meadow"][r.randi() % 6], p, r.randf_range(0.42, 0.85), r.randf() * TAU, [S.OAT, Color(0.72, 0.60, 0.84), Color(0.95, 0.82, 0.48)][r.randi() % 3])
	# inside: deep litter, a hollowed log to eat from, a rail with a worn halter
	S._floor(tm, ix, iz, seed_value, [])
	_bedding(tm, Vector3(-1.15, 0.0, -0.1), Vector2(0.95, 1.35), seed_value)
	_trough(tm, Vector3(-1.05, 0.16, -iz + 0.27), seed_value)
	Kit.limb(tm, [Vector3(-0.55, 0.82, 0.05), Vector3(-0.80, 0.80, 0.7), Vector3(-1.05, 0.83, iz + 0.32)], 0.045, 0.04, "timber_old", seed_value + 31, 8, 0.16, 0.5)
	W.bridle(tm, Vector3(-0.52, 1.52, 0.12), 90)
	W.bucket(tm, Vector3(1.55, 0.0, -0.9), true)
	W.pitchfork(tm, Vector3(1.78, 0.0, 0.35), -90)
	for e: Array in [[Vector3(-ix, 1.45, 0.35), 90.0, 0.40], [Vector3(-0.95, 0.55, -iz), 0.0, 0.34], [Vector3(1.35, 1.35, -iz), 0.0, 0.42], [Vector3(ix, 0.75, -0.5), -90.0, 0.36]]:      # where the lime and the mud have gone
		tm.push_at(e[0], e[1])
		S._scar(tm, Vector3.ZERO, e[2], seed_value * 7 + int((e[0] as Vector3).y * 10.0), "byre_wash")
		tm.pop()
	S.F.stool(tm, Vector3(0.72, 0, -0.95))
	_litter(tm, r, Vector3(0.6, 0.03, 0.2), 0.9, 90)
	S._settle(tm, was, -99.0)
	# outside: dung heap's corner, a stone to sit on, weeds that like it here
	S._stone(tm, Vector3(-1.35, 0.02, hz + 0.42), Vector3(0.95, 0.44, 0.40), Vector3(1, 4, -1), 6)
	W.bucket(tm, Vector3(-0.62, -S.UP + 0.02, hz + 0.40), false)
	for k in 46:
		var a := r.randf() * TAU
		var p := Vector3(cos(a) * (hx + 0.25 + r.randf() * 0.3), -S.UP - 0.03, sin(a) * (hz + 0.22 + r.randf() * 0.35))
		if absf(p.x - door) < 0.95 and p.z > 0.0 or absf(p.x) < hx - 0.05 and absf(p.z) < hz:
			continue
		tm.herb(["tussock", "meadow", "plume", "spikes"][k % 4], p, r.randf_range(0.5, 1.0), r.randf() * TAU, S.OAT)


## A door in two halves on strap hinges: the upper is open, the lower stands ajar.
static func _half_door(tm: TownMesh, hinge: Vector3, seed_value: int) -> void:
	for e: Array in [[0.10, 0.90, 24.0], [0.94, 1.64, 104.0]]:
		tm.push_at(hinge, -float(e[2]))
		var x := 0.02
		var k := 0
		while x < 0.94:
			var w: float = [0.20, 0.17, 0.23, 0.19, 0.16][k % 5]
			w = minf(w, 0.97 - x)
			J.plank(tm, Vector3(x + w * 0.5, (e[0] + e[1]) * 0.5, 0), Vector3(w - 0.008, e[1] - e[0], 0.035), "weathered_new" if k % 2 else "weathered_dark", seed_value * 5 + k + int(e[1] * 10.0), {"arris": 0.010, "rough": 0.010, "rot": Vector3(0, 0, [0.2, -0.3, 0.1, 0.4, -0.2][k % 5])})
			x += w
			k += 1
		for y: float in [e[0] + 0.15, e[1] - 0.15]:
			J.beam(tm, Vector3(0.05, y, -0.035), Vector3(0.92, y + 0.01, -0.035), 0.10, 0.035, "weathered_dark", seed_value + int(y * 20.0), {"up": Vector3.BACK})
			J.beam(tm, Vector3(-0.03, y, 0.024), Vector3(0.52, y, 0.024), 0.045, 0.010, "iron", seed_value + int(y * 30.0), {"up": Vector3.BACK})
			for q in 3:
				tm.blob(Vector3(0.09 + q * 0.19, y, 0.032), Vector3(0.013, 0.013, 0.008), "iron", 7, 4)
		if e[0] < 0.5:      # a latch of bent iron, and the wood worn pale under it
			tm.tube([Vector3(0.80, 0.70, 0.03), Vector3(0.84, 0.705, 0.055), Vector3(0.90, 0.70, 0.05), Vector3(1.03, 0.69, 0.035)], [0.007, 0.008, 0.007, 0.006], "iron", 6)
			tm.tube(W._arc(Vector3(0.86, 0.60, 0.045), 0.045, 0.0, TAU, 12), W._radii(13, 0.006, 0.006), "iron", 5)
		tm.add_shape(TownMesh.box_shape(Vector3(0.92, e[1] - e[0], 0.05)), Transform3D(Basis(), Vector3(0.48, (e[0] + e[1]) * 0.5, 0)), "wood")
		tm.pop()


static func _bedding(tm: TownMesh, c: Vector3, half: Vector2, seed_value: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = seed_value + 5
	var high := func(p: Vector2) -> float:      # thrown down in the corner, trodden flat where it lies
		var edge := 1.0 - p.length() * lerpf(1.0, 0.82, absf(p.x * p.y)) + 0.30 * n.get_noise_2d(p.x * 90.0, p.y * 90.0)
		return -0.05 + 0.20 * smoothstep(0.0, 0.5, edge) + 0.06 * n.get_noise_2d(p.x * 170.0, p.y * 170.0) * smoothstep(0.0, 0.3, edge) - 0.10 * exp(-(p - Vector2(0.15, 0.05)).length_squared() * 5.5)
	J.sheet(tm, 30, 30, "clay_daub", Vector3.UP, Vector2(half.x * 2.0, half.y * 2.0), func(u: float, v: float) -> Vector3:
		var p := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
		return c + Vector3(p.x * half.x, high.call(p), p.y * half.y))
	var r := J.dice(seed_value + 9)
	for k in 1500:
		var p := Vector2.from_angle(r.randf() * TAU) * pow(r.randf(), 0.62) * 1.16
		var at := c + Vector3(p.x * half.x, maxf(0.012, float(high.call(p))) + r.randf() * 0.022, p.y * half.y)
		if absf(at.x) > BYRE.hx - S.T - 0.04 or absf(at.z) > BYRE.hz - S.T - 0.04:
			continue
		_stalk(tm, r, at, r.randf_range(0.06, 0.19), 0.35)


static func _stalk(tm: TownMesh, r: RandomNumberGenerator, at: Vector3, long: float, tilt: float) -> void:
	var d := Vector3(r.randf_range(-1, 1), r.randfn(0, tilt * 0.5), r.randf_range(-1, 1)).normalized() * long
	var kink := Vector3(d.z, 0.0, -d.x) * r.randfn(0, 0.22) + Vector3(0, r.randf_range(0.0, 0.018), 0)
	tm.tube([at - d, at + kink, at + d], [0.0030, 0.0032, 0.0022], ["straw", "straw", "rope_old", "rope"][r.randi() % 4], 3)


## Loose fodder, heaped.
static func _stalks(tm: TownMesh, r: RandomNumberGenerator, c: Vector3, half: Vector2, tall: float, many: int, long: float) -> void:
	for k in many:
		var p := Vector2(r.randfn(0, 0.45), r.randfn(0, 0.45)).limit_length(1.0)
		_stalk(tm, r, c + Vector3(p.x * half.x, tall * (1.0 - p.length_squared()) + r.randf() * 0.03, p.y * half.y), long * r.randf_range(0.5, 1.1), 0.5)


## A log split and hollowed with an adze, on two stones.
static func _trough(tm: TownMesh, c: Vector3, seed_value: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	tm.push_at(c, 0)
	const L := 0.78
	J.sheet(tm, 24, 18, "timber_old", Vector3.DOWN, Vector2(0.9, L * 2.0), func(u: float, v: float) -> Vector3:      # its back, the bark long gone
		var a := lerpf(PI, TAU, u)
		var z := lerpf(-L, L, v)
		var q := 0.215 * (1.0 + 0.12 * n.get_noise_2d(u * 90.0, z * 60.0)) * (1.0 - 0.10 * smoothstep(0.85, 1.0, absf(z) / L))
		return Vector3(z, 0.14 + sin(a) * q, cos(a) * q))
	J.sheet(tm, 24, 24, "house_wood", Vector3.UP, Vector2(0.9, L * 2.0), func(u: float, v: float) -> Vector3:      # its hollow
		var q := lerpf(-1.0, 1.0, u)
		var z := lerpf(-L, L, v)
		var deep := (0.17 + 0.0) * smoothstep(0.78, 0.50, absf(q) + 0.05 * sin(z * 17.0)) * smoothstep(L, L - 0.16, absf(z))
		return Vector3(z, 0.14 - deep - 0.022 * absf(n.get_noise_2d(z * 160.0, signf(q) * 50.0)) + 0.008 * n.get_noise_2d(q * 130.0, z * 130.0), q * 0.215))
	var r := J.dice(seed_value + 4)
	_stalks(tm, r, Vector3(-0.12, 0.05, 0), Vector2(0.52, 0.085), 0.05, 190, 0.11)
	for s: float in [-1.0, 1.0]:
		J.sheet(tm, 12, 4, "log_end", Vector3(s, 0, 0), Vector2(0.38, 0.19), func(u: float, v: float) -> Vector3:
			var a := lerpf(PI, TAU, u)
			return Vector3(s * L, 0.14 + sin(a) * 0.194 * v, cos(a) * 0.194 * v))
		S._stone(tm, Vector3(s * 0.5, -0.10, 0), Vector3(0.24, 0.16, 0.42), Vector3(2, 5 * s, 1), 4, "house_stone")
	tm.add_shape(TownMesh.box_shape(Vector3(L * 2.0, 0.34, 0.38)), Transform3D(), "wood")
	tm.pop()


static func byre_finish(home: Node3D, _seed_value: int) -> void:
	TownFx.light(home, Vector3(0.5, 1.2, 0.1), Color(1.0, 0.80, 0.55), 0.22, 3.0)
