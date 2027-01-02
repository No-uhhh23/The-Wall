extends RefCounted
## A straw roof that has been mended on top of itself until it is a cushion: ridge along x, sagging, laid handful by
## handful in courses, its eaves ragged, moss where the wet sits, held down with ropes and stones against the wind off
## the cliff. Worker-safe, drawn into a TownMesh. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const OAT := Color(0.93, 0.92, 0.86)
const THICK := 0.30
const COURSES := 9


## How high the underside is over (x, z), for the top of a gable wall.
static func under(hz: float, eave: float, ridge: float, z: float, over := 0.42) -> float:
	var low := eave - (ridge - eave) * over / hz * 0.8
	var s := absf(z) / (hz + over)
	return lerpf(ridge, low, s) + 0.10 * sin(s * PI)


## hx, hz: half of the walls it covers. o: stones (false leaves the ropes out), over (how far past the walls), end (past
## the gables), poles (the mat of its rafters). Returns spot(x, s, side, lift): on it, s 0 at the ridge and 1 at the eaves.
static func lay(tm: TownMesh, hx: float, hz: float, eave: float, ridge: float, seed_value: int, o := {}) -> Callable:
	var r := J.dice(seed_value)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.5
	var over: float = o.get("over", 0.42)
	var ox: float = hx + float(o.get("end", 0.34))
	var oz := hz + over
	var low := eave - (ridge - eave) * over / hz * 0.8
	var slope := Vector2(oz, ridge - low).length()
	var spot := func(x: float, s: float, side: float, lift: float) -> Vector3:
		var t := x / ox
		var y := lerpf(ridge, low, s) + 0.10 * sin(s * PI) - 0.17 * (1.0 - t * t) * (1.0 - s * 0.6) + 0.05 * noise.get_noise_2d(x * 1.5, s * 3.0 + side * 9.0)
		var n := Vector3(0, oz, side * (ridge - low)).normalized()
		n = Vector3.UP.lerp(n, smoothstep(-0.02, 0.10, s)).normalized()      # over the ridge both sides are one
		return Vector3(x, y, side * oz * s) + n * lift
	var skin := func(x: float, s: float, side: float) -> float:
		return THICK * (0.72 + 0.28 * smoothstep(1.0, 0.90, absf(x / ox))) + 0.05 * noise.get_noise_2d(x * 4.0, s * 9.0 + side * 20.0)
	for side: float in [-1.0, 1.0]:
		var out := Vector3(0, 1, side)
		# what it has been laid on: the straw of other years
		J.sheet(tm, 30, 18, "hand_straw", out, Vector2(ox * 2.0, -1.0), func(u: float, v: float) -> Vector3:
			var x := lerpf(-ox, ox, u)
			if v <= 0.78:
				return spot.call(x, v / 0.78 * 0.985, side, float(skin.call(x, v / 0.78, side)) - 0.05)
			var a := (v - 0.78) / 0.22 * PI * 0.62      # round the edge and in under it
			return (spot.call(x, 0.985, side, (float(skin.call(x, 1.0, side)) - 0.05) * cos(a)) as Vector3) + Vector3(0, -0.05 * sin(a), side * 0.05 * sin(a) - side * 0.26 * maxf(0.0, a - 1.3)))
		for e: float in [-1.0, 1.0]:      # its ends, cut with a hay knife
			J.sheet(tm, 30, 3, "hand_straw", Vector3(e, 0, 0), Vector2(0.9, -1.0), func(u: float, v: float) -> Vector3:
				var t := 1.0 - v
				if u > 0.8:
					var a := (u - 0.8) / 0.2 * PI * 0.62
					var rim: Vector3 = (spot.call(e * ox, 0.985, side, (float(skin.call(e * ox, 1.0, side)) - 0.05) * cos(a)) as Vector3) + Vector3(0, -0.05 * sin(a), side * 0.05 * sin(a) - side * 0.26 * maxf(0.0, a - 1.3))
					return rim.lerp(spot.call(e * ox, 0.97, side, -0.03), v) + Vector3(e * 0.05 * sin(v * PI), 0, 0)
				u /= 0.8
				return (spot.call(e * ox, u, side, lerpf(-0.03, float(skin.call(e * ox, u, side)) - 0.05, t)) as Vector3) + Vector3(e * 0.05 * sin(v * PI), 0, 0))
		# handful over handful, from the eaves up
		var step := 1.0 / COURSES
		for k in range(COURSES, -1, -1):
			var tip := minf(k * step, 1.0)
			var n := int(ox * 2.0 / 0.125)
			for i in n:
				if k > 0 and r.randf() < 0.05:
					continue
				var x := lerpf(-ox, ox, (i + 0.5) / n) + r.randfn(0, 0.03)
				var wide := r.randf_range(0.17, 0.27)
				var s1 := tip + r.randf_range(-0.022, 0.016) + 0.012 * noise.get_noise_2d(x * 6.0, k * 5.0)
				var s0 := maxf(s1 - r.randf_range(0.44, 0.58) / slope - step * 0.2, -0.01)
				var droop := r.randf_range(0.02, 0.07) if k == COURSES else 0.0
				var slip := r.randfn(0, 0.030)
				if r.randf() < 0.035:      # one has slid
					s1 += 0.05
					slip *= 3.0
				var rise := r.randf_range(0.025, 0.065)
				_handful(tm, r, wide, func(u: float, v: float) -> Vector3:
					var s := lerpf(s0, s1, v)
					var q := clampf(x + (u - 0.5) * wide * (1.0 + 0.15 * v) + slip * v, -ox - 0.05, ox + 0.05)
					var p: Vector3 = spot.call(q, minf(s, 1.0), side, float(skin.call(clampf(q, -ox, ox), minf(s, 1.0), side)) - 0.045 + rise * v + 0.022 * (1.0 - absf(u - 0.5) * 2.0))
					if s > 1.0:
						p += Vector3(0, -0.8, side * 0.7) * (s - 1.0) * slope
					return p - Vector3(0, droop * v * v, 0), out)
		# the fringe: what hangs over the edge, in two rows
		for row in 2:
			var n := int(ox * 2.0 / 0.11)
			for i in n:
				var x := lerpf(-ox, ox, (i + 0.5) / n) + r.randfn(0, 0.03)
				var wide := r.randf_range(0.14, 0.24)
				var long := r.randf_range(0.20, 0.36)
				var from := 0.62 - row * 0.45
				var lean := r.randfn(0, 0.05)
				_handful(tm, r, wide, func(u: float, v: float) -> Vector3:
					var q := clampf(x + (u - 0.5) * wide + lean * v, -ox - 0.05, ox + 0.05)
					return (spot.call(q, 0.985, side, float(skin.call(clampf(q, -ox, ox), 1.0, side)) * from) as Vector3) + Vector3(0, -v * long * 0.86, side * (0.055 + 0.10 * sin(minf(v * 2.2, 1.5)) * (1.0 - row * 0.3) + 0.02 * (1.0 - absf(u - 0.5) * 2.0))), Vector3(0, 0.3, side))
		for e: float in [-1.0, 1.0]:      # and down the verges
			for k in 30:
				var s := (k + r.randf()) / 30.0
				var wide := r.randf_range(0.14, 0.24)
				var long := r.randf_range(0.14, 0.26)
				_handful(tm, r, wide, func(u: float, v: float) -> Vector3:
					var q := clampf(s + (u - 0.5) * wide / slope + v * 0.03, 0.0, 1.0)
					return (spot.call(e * ox, q, side, float(skin.call(e * ox, q, side)) - 0.04 - long * v * v * 0.9) as Vector3) + Vector3(e * (0.05 + 0.055 * sin(minf(v * 2.0, 1.5))), 0, 0), Vector3(e, 0.3, 0))
		# turf that has taken hold: a few cushions, most on the shady side
		for k in (7 if side < 0.0 else 4):
			var c := Vector2(r.randf_range(-ox * 0.9, ox * 0.9), r.randf_range(0.12, 0.95))
			var big := r.randf_range(0.3, 0.8)
			var ph := r.randf() * 9.0
			J.sheet(tm, 20, 5, "roof_moss", out, Vector2(big * 5.0, 1.0), func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var q := v * big * (0.75 + 0.35 * noise.get_noise_2d(cos(a) * 3.0 + ph, sin(a) * 3.0 + ph * 2.0) + 0.1 * sin(a * 5.0 + ph))
				var x := clampf(c.x + cos(a) * q, -ox, ox)
				var s := clampf(c.y + sin(a) * q * 0.22, 0.0, 1.0)
				return spot.call(x, s, side, float(skin.call(x, s, side)) + 0.045 * (1.0 - v * v * 1.3) + 0.018 * noise.get_noise_2d(x * 30.0, s * 90.0) + 0.012))
			for q in 5:
				tm.herb("tussock", spot.call(c.x + r.randfn(0, big * 0.3), c.y, side, float(skin.call(c.x, c.y, side)) + 0.02), r.randf_range(0.3, 0.7), r.randf() * TAU, OAT)
		# underneath: poles with the bark off, rods across them, the straw over that, black with smoke
		J.sheet(tm, 16, 8, "hand_straw_in", -out, Vector2(ox * 2.0, -1.0), func(u: float, v: float) -> Vector3: return spot.call(lerpf(-ox + 0.03, ox - 0.03, u), v * 0.98, side, -0.02 - 0.02 * noise.get_noise_2d(u * 60.0, v * 30.0)))
		for k in int(ox * 14.0):      # wisps that hang through the rods
			var x := r.randf_range(-ox * 0.95, ox * 0.95)
			var s := r.randf_range(0.03, 0.9)
			var wide := r.randf_range(0.05, 0.14)
			var long := r.randf_range(0.06, 0.16)
			_handful(tm, r, wide, func(u: float, v: float) -> Vector3: return (spot.call(x + (u - 0.5) * wide, s + v * 0.03, side, -0.02) as Vector3) - Vector3(0, v * long, 0), -out, "hand_straw_in")
		var poles := roundi(ox * 2.0 / 0.86)
		for k in poles:
			var x := lerpf(-ox + 0.12, ox - 0.12, float(k) / (poles - 1)) + r.randfn(0, 0.06)
			Kit.limb(tm, [spot.call(x, -0.02, side, -0.15), spot.call(x + r.randfn(0, 0.07), 0.3, side, -0.14), spot.call(x + r.randfn(0, 0.07), 0.66, side, -0.14), spot.call(x + r.randfn(0, 0.04), 0.90, side, -0.11)], r.randf_range(0.042, 0.06), r.randf_range(0.06, 0.082), o.get("poles", "timber"), seed_value + k * 3 + int(side), 8, 0.12, 0.6)
		for k in 8:
			var s := 0.06 + k * 0.122
			var pts := []
			for q in 9:
				pts.append(spot.call(lerpf(-ox + 0.05, ox - 0.05, q / 8.0), s + r.randfn(0, 0.009), side, -0.055 - r.randf() * 0.012))
			tm.tube(pts, [0.016, 0.02, 0.017, 0.019, 0.02, 0.016, 0.018, 0.015, 0.012], o.get("poles", "timber"), 5)
	# the ridge: a roll of turf laid over both sides, grass growing on it
	J.sheet(tm, 54, 8, "roof_moss", Vector3.UP, Vector2(ox * 2.0, -1.0), func(u: float, v: float) -> Vector3:
		var x := lerpf(-ox - 0.02, ox + 0.02, u)
		var q := (v - 0.5) * 2.0
		var side := 1.0 if q >= 0.0 else -1.0
		var s := absf(q) * (0.21 + 0.05 * noise.get_noise_2d(x * 5.0, side * 70.0) + 0.02 * noise.get_noise_2d(x * 22.0, side * 70.0))
		var p: Vector3 = spot.call(x, s, side, float(skin.call(x, s, side)) + 0.03 * (1.0 - pow(absf(q), 3.0)) - 0.012)
		p.y += 0.02 * (1.0 - absf(q)) + 0.02 * noise.get_noise_2d(x * 6.0, q * 3.0)
		return p)
	for k in int(ox * 9.0):
		var x := r.randf_range(-ox, ox)
		if noise.get_noise_2d(x * 2.0, 400.0) < -0.12:      # in tufts, with gaps
			continue
		var p: Vector3 = spot.call(x, 0.03, 1.0, float(skin.call(x, 0.03, 1.0)) + 0.05)
		p.z = r.randfn(0, 0.14)
		tm.herb(["tussock", "tussock", "meadow", "tussock", "plume"][r.randi() % 5], p, r.randf_range(0.35, 0.8), r.randf() * TAU, OAT)
	Kit.limb(tm, [spot.call(-ox + 0.05, 0.0, 1.0, -0.12), spot.call(0.0, 0.0, 1.0, -0.13), spot.call(ox - 0.05, 0.0, 1.0, -0.12)], 0.085, 0.07, o.get("poles", "timber"), seed_value + 77, 9, 0.1, 0.4)
	if o.get("stones", true):
		_ropes(tm, r, ox, spot, skin, o.get("gap", Vector2(0.55, 1.45)))
	for side: float in [-1.0, 1.0]:
		tm.add_shape(TownMesh.hull_shape(PackedVector3Array([spot.call(-ox, 0.0, side, 0.3), spot.call(ox, 0.0, side, 0.3), spot.call(-ox, 1.0, side, 0.3), spot.call(ox, 1.0, side, 0.3),
			spot.call(-ox, 0.0, side, 0.0), spot.call(ox, 0.0, side, 0.0), spot.call(-ox, 1.0, side, 0.0), spot.call(ox, 1.0, side, 0.0)])), Transform3D.IDENTITY, "straw")
	return spot


## One handful: a strip, hollow underneath, that the shader frays. at.call(u, v) with v toward the tips.
static func _handful(tm: TownMesh, r: RandomNumberGenerator, wide: float, at: Callable, face: Vector3, mat := "hand_straw") -> void:
	var from := (r.randi() % 200) * 1.37
	var p := []
	for j in 4:
		for i in 3:
			p.append(at.call(i * 0.5, j / 3.0))
	var n := []
	for j in 4:
		for i in 3:
			var du: Vector3 = p[j * 3 + mini(i + 1, 2)] - p[j * 3 + maxi(i - 1, 0)]
			var dv: Vector3 = p[mini(j + 1, 3) * 3 + i] - p[maxi(j - 1, 0) * 3 + i]
			var q := du.cross(dv).normalized()
			n.append(q if q.dot(face) > 0.0 else -q)
	for j in 3:
		for i in 2:
			var a := j * 3 + i
			tm.quad(p[a], p[a + 1], p[a + 4], p[a + 3], mat, [Vector2(from + i * 0.5 * wide, j / 3.0), Vector2(from + (i + 1) * 0.5 * wide, j / 3.0), Vector2(from + (i + 1) * 0.5 * wide, (j + 1) / 3.0), Vector2(from + i * 0.5 * wide, (j + 1) / 3.0)],
				[n[a], n[a + 1], n[a + 4], n[a + 3]])


## Straw rope over the ridge, a stone from the field at each end; two runs along to hold them. Some have been moved,
## some hang lower, one has lost its stone.
static func _ropes(tm: TownMesh, r: RandomNumberGenerator, ox: float, spot: Callable, skin: Callable, gap: Vector2) -> void:
	var x := -ox + r.randf_range(0.22, 0.4)
	while x < ox - 0.2:
		for side: float in [-1.0, 1.0]:
			var shift := r.randfn(0, 0.07)
			var ph := r.randf() * 6.0
			var pts := []
			for q in 29:
				var s := q / 28.0
				var px := clampf(x + (shift + 0.055 * sin(s * 5.0 + ph) + 0.02 * sin(s * 13.0 + ph * 2.0)) * minf(1.0, s * 4.0), -ox, ox)
				pts.append(spot.call(px, s, side, float(skin.call(px, s, side)) + (0.05 if s < 0.13 else 0.055) + (0.02 if s < 0.01 else 0.0)))
			# over the edge it bends under its own weight
			var way := ((pts[-1] as Vector3) - (pts[-3] as Vector3)).normalized()
			var end: Vector3 = pts[-1]
			for q in 7:
				var a := (q + 1) / 7.0
				end += way.lerp(Vector3.DOWN, smoothstep(0.0, 1.0, a)).normalized() * 0.034
				pts.append(end)
			var down := r.randf_range(0.06, 0.40)
			var sway := Vector3(r.randfn(0, 0.02), 0, r.randfn(0, 0.012))
			pts.append_array([end + sway * 0.4 - Vector3(0, down * 0.5, 0), end + sway - Vector3(0, down, 0)])
			end += sway
			var rad := []
			rad.resize(pts.size())
			rad.fill(0.015)
			tm.tube(pts, rad, "rope_old", 5)
			var big := r.randf_range(0.13, 0.30)
			var c := end - Vector3(0, down + big * 0.38, 0)
			Stones.block(tm, c, Vector3(big * r.randf_range(0.8, 1.25), big, big * r.randf_range(0.7, 0.9)), "boulder", Vector3(r.randfn(0, 14), r.randf() * 360.0, r.randfn(0, 14)), 5, 0.2)
			for a: float in [0.0, PI * 0.5]:      # the rope round it
				var loop := []
				var thin := []
				for q in 11:
					var f := TAU * q / 10.0
					loop.append(c + Basis(Vector3.UP, a) * Vector3(cos(f) * big * 0.55, sin(f) * big * 0.53, 0))
					thin.append(0.012)
				tm.tube(loop, thin, "rope_old", 4)
		x += r.randf_range(gap.x, gap.y)
	for side: float in [-1.0, 1.0]:
		for s0: float in [r.randf_range(0.34, 0.44), r.randf_range(0.72, 0.82)]:
			var pts := []
			var rad := []
			var ph := r.randf() * 6.0
			for q in 47:
				var px := lerpf(-ox, ox, q / 46.0)
				var s := s0 + 0.030 * sin(q * 0.31 + ph) + 0.022 * absf(sin(q * 0.22 + ph))
				pts.append(spot.call(px, s, side, float(skin.call(px, s, side)) + 0.055))
				rad.append(0.013)
			for e: float in [-1.0, 1.0]:      # round the verge and made fast to the last rafter
				var at := pts[0 if e < 0.0 else pts.size() - 1] as Vector3
				var s := s0 + 0.030 * sin((0.0 if e < 0.0 else 46.0) * 0.31 + ph) + 0.022 * absf(sin((0.0 if e < 0.0 else 46.0) * 0.22 + ph))
				var more := [at + Vector3(e * 0.085, -0.012, 0), at + Vector3(e * 0.122, -0.06, 0), at + Vector3(e * 0.115, -0.19, 0), at + Vector3(e * 0.01, -0.29, 0), spot.call(e * (ox - 0.12), s, side, -0.16)]
				if e < 0.0:
					more.reverse()
					pts = more + pts
				else:
					pts.append_array(more)
				rad.append_array([0.013, 0.013, 0.013, 0.013, 0.013])
			tm.tube(pts, rad, "rope_old", 4)
