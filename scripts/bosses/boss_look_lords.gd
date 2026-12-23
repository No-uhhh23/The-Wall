extends RefCounted
## Bodies of the two-legged bosses. Each build draws on a BossLookForge; layers
## "-2"/"-3" break off as that stage starts, "+2"/"+3" push out, "~" is detail
## that far cameras skip. Runs on a worker: no nodes, no shared state.

const P := preload("res://scripts/bosses/boss_look_parts.gd")
const RECIPES := {"rootwarden": 1, "hrimgar": 1, "hollow_king": 1, "varkhul": 1, "glasswarden": 1, "kharzul": 1, "sun_scorned": 1}
const GRIP := Vector3(0, -0.35, -1)


static func build(boss: String, f: RefCounted, shape: Dictionary) -> void:
	var s := P.biped(shape)
	if boss in ["hollow_king", "varkhul", "sun_scorned"]:
		s.hr *= 1.22      # helms, not heads
	match boss:
		"rootwarden": _rootwarden(f, s)
		"hrimgar": _hrimgar(f, s)
		"hollow_king": _hollow_king(f, s)
		"varkhul": _varkhul(f, s)
		"glasswarden": _glasswarden(f, s)
		"kharzul": _kharzul(f, s)
		"sun_scorned": _sun_scorned(f, s)


static func _v(T: Vector3, x: float, y: float, z: float) -> Vector3:
	return Vector3(T.x * x, T.y * y, T.z * z)


# The oldest tree of the grove, grown round the shrine people left at its foot:
# a stag's skull for a face, lanterns in the antlers, a seed burning where a
# heart would be. Stage 2 tears the bark off the seed, stage 3 wakes the roots
# folded on its back.
static func _rootwarden(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var bark := Color(0.30, 0.22, 0.165)
	var pale := Color(0.46, 0.36, 0.26)
	var moss := Color(0.30, 0.43, 0.17)
	var bone := Color(0.80, 0.75, 0.62)
	P.heart(f, "torso", _v(T, 0, 1.0, -0.15), T.x * 0.34, Color(0.75, 1.0, 0.6), 12)
	# Bark plates hide the seed until stage 2.
	f.crack = 0.12
	f.use("torso", "body", "-2")
	# Roots grown shut over it like fingers; the light leaks between them.
	for q: Array in [[-0.75, 1.75, 0.15, 0.55, 0.10], [-0.45, 1.80, -0.55, 0.45, 0.085], [-0.12, 1.75, -0.25, 0.30, 0.06], [0.15, 1.78, 0.50, 0.42, 0.08], [0.48, 1.80, 0.05, 0.35, 0.095], [0.78, 1.72, 0.45, 0.60, 0.10], [-0.85, 1.25, 0.60, 0.95, 0.07], [0.85, 1.05, -0.62, 0.72, 0.075]]:
		var x0: float = q[0]
		var y0: float = q[1]
		var x1: float = q[2]
		var y1: float = q[3]
		var mid := _v(T, lerpf(x0, x1, 0.45) + 0.10 * sin(x0 * 9.0), lerpf(y0, y1, 0.5), -1.12)
		f.tube([_v(T, x0, y0, -0.72), _v(T, lerpf(x0, x1, 0.15), lerpf(y0, y1, 0.2), -1.0), mid, _v(T, lerpf(x0, x1, 0.8), lerpf(y0, y1, 0.82), -1.05), _v(T, x1, y1, -0.78)], [T.x * q[4] * 1.3, T.x * q[4] * 1.1, T.x * q[4], T.x * q[4] * 0.7, T.x * q[4] * 0.35], bark.lightened(0.03 * sin(x0 * 20.0)), {"sides": 7, "smooth": 4, "rough": 0.16})
	f.crack = 0.0
	# Moss mantle, mushrooms, little standing stones on the shoulders.
	for e: Array in P.SIDES:
		var key: String = "arm_" + e[1]
		f.use(key)
		var c := Vector3(e[0] * s.ar * 0.3, s.ar * 0.35, 0)
		# One leaning stone of the old ring, still with its mark, and a stump of another.
		if e[0] < 0:
			f.plate(Transform3D(Basis(Vector3.BACK, 0.34) * Basis(Vector3.UP, PI), c + Vector3(-s.ar * 0.55, s.ar * 4.1, 0.03)), 0.045, 0.34, 0.03, Color(0.30, 0.30, 0.27), {"taper": 1.9, "thick": 0.07, "nick": 0.5, "rows": 6})
			f.use(key, "glow")
			f.tube([c + Vector3(-s.ar * 0.62, s.ar * 3.5, -0.035), c + Vector3(-s.ar * 0.50, s.ar * 3.15, -0.045), c + Vector3(-s.ar * 0.62, s.ar * 2.85, -0.045), c + Vector3(-s.ar * 0.40, s.ar * 2.55, -0.05)], [0.007, 0.008, 0.008, 0.005], Color.WHITE, {"sides": 4, "smooth": 1})
		else:
			f.plate(Transform3D(Basis(Vector3.BACK, -0.6) * Basis(Vector3.UP, PI + 0.4), c + Vector3(s.ar * 1.2, s.ar * 2.6, 0.05)), 0.07, 0.17, 0.03, Color(0.27, 0.27, 0.25), {"taper": 1.4, "thick": 0.07, "nick": 0.7, "rows": 4})
		f.use(key, "body", "~")
		f.scatter(c, Vector3.ONE * s.ar * 1.9, 11, func(p: Vector3, n: Vector3, _i: int) -> void:
			for j in 3:
				var h: float = f.rng.randf_range(0.022, 0.06)
				var off := Vector3(f.rng.randf_range(-1, 1), 0, f.rng.randf_range(-1, 1)) * 0.035
				f.tube([p + off, p + off + n * h * 0.6 + Vector3(0, h * 0.8, 0)], [h * 0.13, h * 0.10], Color(0.56, 0.50, 0.40), {"sides": 5, "smooth": 1})
				f.blob(p + off + n * h * 0.6 + Vector3(0, h * 0.85, 0), Vector3(h * 0.5, h * 0.34, h * 0.5), Color(0.42, 0.27, 0.17), {"seg": 7, "rings": 4}), 0.1)
	# Antlers on the sculpted skull.
	var hr: float = s.hr
	f.use("head")
	f.push(P.unit(hr))
	for e: Array in P.SIDES:
		var sx: float = e[0]
		var tips: Array = []
		f.horn(Vector3(sx * 0.35, 1.2, 0.0), Vector3(sx * 0.9, 1.0, 0.35), 2.7, 0.17, Vector3(0, 0, sx), 1.0, pale.lightened(0.16), {"steps": 8, "ridge": 0.1, "tip": bone})
		for k in 5:
			var q := 0.5 + k * 0.42
			var at := Vector3(sx * (0.35 + q * 0.62), 1.2 + q * 0.75 + 0.1 * k, 0.1 + q * 0.12)
			tips.append_array(f.branch(at, Vector3(sx * 0.15, 1.0, -0.55 if k % 2 else 0.35), 0.85 - k * 0.07, 0.09, pale.lightened(0.12), 1, {"lift": 0.25, "tip": bone}))
	f.pop()
	# Offerings hang from the antlers.
	var n := 0
	for q: Array in [[-1.55, 2.2, 0.5], [1.5, 2.1, 0.75], [-1.0, 1.75, 0.35], [1.95, 2.5, 0.4]]:
		var key := "offer%d" % n
		P.pendant(f, key, "head", Vector3(q[0], q[1], 0.25) * hr, q[2] * hr, 0.014, Color(0.32, 0.27, 0.2), func() -> void: P.lantern(f, key, hr * 0.17, Color(0.36, 0.30, 0.2)))
		n += 1
	# Stage 3: four great roots unfold from the back, tipped with thorns.
	for k in 4:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var up := k < 2
		var key := "root%d" % k
		f.pivot(key, "torso", _v(T, sx * 0.5, 1.55 if up else 1.0, 0.75), Vector3(0.9, 0, sx * -0.2), "limb", {"phase": 3, "open": Vector3(-0.25 if up else 0.3, 0, sx * (-0.55 if up else -1.35)), "wave": 0.14, "tele": Vector3(-0.5, 0, 0), "grow": true})
		f.use(key)
		f.crack = 0.7
		var L := 1.7 if up else 1.35
		f.tube([Vector3.ZERO, Vector3(0, L * 0.35, 0.22), Vector3(0, L * 0.75, 0.05), Vector3(0, L, -0.35), Vector3(0, L * 0.95, -0.8)], [0.1, 0.085, 0.06, 0.04, 0.0], bark, {"sides": 8, "smooth": 4, "rough": 0.14})
		f.crack = 0.0
		for j in 7:
			var v := 0.2 + j * 0.11
			f.spike(Vector3(0, L * v, 0.2 * sin(v * 3.0)), Vector3(1.0 if j % 2 else -1.0, 0.5, 0.4), 0.025, 0.15, pale)
		f.use(key, "glow")
		f.blob(Vector3(0, L * 0.98, -0.45), Vector3.ONE * 0.05, Color.WHITE, {"seg": 7, "rings": 5})
	f.use("torso", "crystal", "+3")
	f.scatter(_v(T, 0, 1.5, 0.1), T * Vector3(1.15, 0.6, 1.0), 12, func(p: Vector3, nn: Vector3, _i: int) -> void:
		for j in 5:
			var a := TAU * j / 5.0
			var b: Basis = f.aim(nn)
			f.spike(p, b * Vector3(cos(a), 0.5, sin(a)), 0.03, 0.1, Color(0.95, 0.72, 0.85), {"sides": 4}), 0.1)


# A king who would not stop climbing. The giant is only ice: the king himself
# still sits frozen in its chest, and looks out as it cracks.
static func _hrimgar(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var skin := Color(0.50, 0.58, 0.70)
	var ice := Color(0.47, 0.62, 0.72)
	var fur := Color(0.80, 0.80, 0.82)
	var iron := Color(0.15, 0.16, 0.18)
	var gold := Color(0.42, 0.35, 0.22)
	# The hole in its chest, and the king inside: he sits in there with his crown
	# on and his sword across his knees, and has not blinked since.
	f.use("torso")
	f.blob(_v(T, 0, 1.10, -0.70), T * Vector3(0.74, 0.74, 0.36), Color(0.035, 0.05, 0.075), {"seg": 16, "rings": 10})
	f.push(Transform3D(Basis.from_scale(Vector3.ONE * 1.55), _v(T, 0, 0.74, -1.04)))
	var small := Color(0.44, 0.47, 0.50)
	f.tube([Vector3(0, 0.0, 0), Vector3(0, 0.08, 0.012), Vector3(0, 0.15, 0.006), Vector3(0, 0.185, 0)], [0.046, 0.050, 0.060, 0.022], iron.lightened(0.05), {"sides": 9, "smooth": 3, "flatten": Vector2(1.15, 0.75)})
	f.blob(Vector3(0, 0.220, -0.012), Vector3(0.030, 0.040, 0.033), small, {"seg": 10, "rings": 7})
	f.tube([Vector3(0, 0.205, -0.036), Vector3(0, 0.17, -0.045), Vector3(0, 0.115, -0.040)], [0.022, 0.024, 0.0], Color(0.72, 0.75, 0.78), {"sides": 7, "smooth": 3, "flatten": Vector2(1.2, 0.6)})
	for e: Array in P.SIDES:
		f.tube([Vector3(e[0] * 0.062, 0.155, 0), Vector3(e[0] * 0.095, 0.08, -0.02), Vector3(e[0] * 0.055, 0.045, -0.075)], [0.024, 0.021, 0.014], iron.lightened(0.05), {"sides": 7, "smooth": 3})
		f.blob(Vector3(e[0] * 0.052, 0.042, -0.082), Vector3(0.016, 0.014, 0.018), small, {"seg": 7, "rings": 5})
		f.tube([Vector3(e[0] * 0.028, 0.012, 0), Vector3(e[0] * 0.052, 0.022, -0.085), Vector3(e[0] * 0.050, -0.075, -0.078), Vector3(e[0] * 0.052, -0.082, -0.11)], [0.032, 0.029, 0.020, 0.016], iron, {"sides": 7, "smooth": 3})
	f.use("torso", "metal")
	f.blade(Transform3D(Basis(Vector3.BACK, PI * 0.5 - 0.06), Vector3(0.17, 0.052, -0.088)), [[0.0, -0.011, 0.011], [0.27, -0.010, 0.010], [0.33, -0.001, 0.001]], 0.006, Color(0.36, 0.38, 0.40), Color(0.60, 0.63, 0.65))
	f.ring(Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 0.246, -0.008)), 0.032, 0.006, gold.lightened(0.15), {"seg": 14, "sides": 5, "flatten": Vector2(0.7, 1.7)})
	for k in 7:
		var a := TAU * k / 7.0
		f.spike(Vector3(sin(a) * 0.032, 0.250, -0.008 - cos(a) * 0.032), Vector3(sin(a) * 0.25, 1, -cos(a) * 0.25), 0.007, 0.036 if k % 2 else 0.026, gold.lightened(0.15), {"sides": 4})
	f.use("torso", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * 0.012, 0.226, -0.041), Vector3(0.0055, 0.004, 0.004), Color.WHITE, {"seg": 6, "rings": 4})
	f.pop()
	# Ice teeth all round the hole, pointing in; the bars across it go at stage 2.
	f.use("torso", "crystal")
	for k in 15:
		var a: float = TAU * k / 15.0 + f.rng.randf_range(-0.1, 0.1)
		f.crystal(_v(T, cos(a) * 0.80, 1.10 + sin(a) * 0.82, -0.80), Vector3(-cos(a) * 0.30, -sin(a) * 0.30, -0.9), T.x * f.rng.randf_range(0.10, 0.17), T.x * f.rng.randf_range(0.16, 0.36), ice.darkened(f.rng.randf() * 0.25), {"sides": 5})
	f.use("torso", "crystal", "-2")
	for q: Array in [[-0.52, 1.82, 0.62, 0.05], [-0.30, 1.86, 0.36, 0.04], [0.30, 1.86, 0.30, 0.04], [0.50, 1.80, 0.86, 0.055]]:
		f.crystal(_v(T, q[0], q[1], -1.12), Vector3(0, -1, 0.04), T.x * q[3] * 1.5, T.y * q[2], ice.lightened(0.12), {"sides": 6})
	_hrimgar_guard(f, s, ice, iron)
	P.tassets(f, s, iron, gold, 7, 0.75)
	P.limb_plates(f, s, iron, gold)
	# Glaciers for shoulders, leaning with the wind that made them; the right one
	# shatters at stage 2, the left at 3.
	for e: Array in P.SIDES:
		f.use("arm_" + e[1], "crystal", "-2" if e[0] > 0 else "-3")
		var big := 1.0 if e[0] < 0 else 0.78
		for q: Array in [[0.2, 0.0, 0.62, 3.9], [0.9, 0.5, 0.46, 2.9], [-0.35, 0.6, 0.40, 2.5], [0.95, -0.55, 0.36, 2.0], [0.1, -0.85, 0.32, 1.6], [-0.5, -0.4, 0.26, 1.5], [1.35, 0.0, 0.30, 1.7], [0.5, 1.0, 0.30, 1.9], [1.45, 0.75, 0.20, 1.0], [-0.1, 1.2, 0.18, 1.0]]:
			f.crystal(Vector3(e[0] * s.ar * q[0], s.ar * 0.35, s.ar * q[1]), Vector3(e[0] * (0.25 + 0.35 * q[0]), 1.0, 0.30 + 0.35 * q[1]), s.ar * q[2], s.ar * q[3] * big, ice.darkened(0.10 * f.rng.randf()), {"sides": 6, "tip": ice.lightened(0.35)})
		# Broken shackles.
		f.use("hand_" + e[1], "metal")
		f.ring(Transform3D(Basis.IDENTITY, Vector3(0, s.fist * 1.0, 0)), s.ar * 1.05, s.ar * 0.22, iron, {"seg": 12})
		P.pendant(f, "shackle_" + e[1], "hand_" + e[1], Vector3(0, s.fist * 0.9, s.ar * 1.0), 0.42, 0.034, iron, func() -> void: pass)
	# Head: an ice-bearded skull, the crown grown through the brow.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("jaw", "crystal")
	for k in 11:
		var u := (k - 5) / 5.0
		f.crystal(Vector3(u * 0.55, -0.15 - 0.12 * (1.0 - absf(u)), -0.35 - 0.45 * (1.0 - absf(u))), Vector3(u * 0.25, -1, -0.2 + 0.1 * absf(u)), 0.14, 1.5 - absf(u) * 0.8 + 0.2 * (k % 2), ice, {"sides": 5})
	# The giant's own crown is only ice that kept growing: a ragged row of blades.
	f.use("head", "crystal")
	for k in 13:
		var a := -2.0 + 4.0 * k / 12.0
		var h: float = [0.5, 0.9, 0.65, 1.3, 0.8, 1.7, 2.1, 1.2, 1.6, 0.7, 1.1, 0.55, 0.7][k]
		f.crystal(Vector3(sin(a) * 0.76, 1.12 - 0.10 * absf(sin(a)), -0.12 - cos(a) * 0.68), Vector3(sin(a) * 0.55, 1.0, 0.42 - cos(a) * 0.35), 0.17, h, ice.lightened(0.05 * (k % 3)), {"sides": 5, "tip": ice.lightened(0.4)})
	f.use("head")
	for e: Array in P.SIDES:
		f.horn(Vector3(e[0] * 0.72, 0.95, 0.15), Vector3(e[0], 0.15, 0.65), 2.5, 0.27, Vector3(0.25, e[0] * -0.4, e[0]), 1.7, Color(0.20, 0.215, 0.235), {"steps": 12, "tip": Color(0.50, 0.58, 0.64), "ridge": 0.13})
	f.pop()
	# Stage 2: the giant splits. Cold light runs out of the hole in its chest and
	# down over its belly, and spears of new ice break through its left side.
	f.use("torso", "glow", "+2")
	f.blob(_v(T, 0, 1.12, -0.88), T * Vector3(0.58, 0.60, 0.10), Color(0.42, 0.78, 1.0), {"seg": 14, "rings": 7})
	for q: Array in [[-0.55, 0.62, -0.92, 0.10], [-0.18, 0.40, -0.42, -0.30], [0.22, 0.42, 0.10, -0.25], [0.50, 0.60, 0.95, 0.20], [0.72, 1.00, 1.05, 0.70], [-0.72, 1.05, -1.08, 0.80], [-0.40, 1.75, -0.75, 1.98]]:
		var from := Vector2(q[0], q[1])
		var to := Vector2(q[2], q[3])
		var pts := []
		var wide := []
		for j in 7:
			var at: Vector2 = from.lerp(to, j / 6.0) + (to - from).orthogonal().normalized() * f.rng.randf_range(-0.09, 0.09) * (1.0 if j > 0 else 0.0)
			pts.append(_v(T, at.x, at.y, -1.10 * sqrt(maxf(1.0 - pow(at.x / 1.22, 2.0), 0.02))))
			wide.append(T.x * 0.055 * (1.0 - j / 6.2))
		f.tube(pts, wide, Color(0.72, 0.93, 1.0), {"sides": 4, "smooth": 1})
	f.use("arm_l", "crystal", "+2")
	for q: Array in [[0.4, 0.0, 0.50, 5.6], [1.2, 0.5, 0.40, 4.4], [1.3, -0.6, 0.36, 3.8], [0.5, 1.0, 0.36, 4.2], [1.9, 0.0, 0.32, 3.2]]:
		f.crystal(Vector3(-s.ar * q[0], s.ar * 0.2, s.ar * q[1]), Vector3(-(0.30 + 0.50 * q[0]), 1.0, 0.45 * q[1] - 0.1), s.ar * q[2], s.ar * q[3], ice.lightened(0.22), {"sides": 6, "tip": ice.lightened(0.55)})
	# Stage 3: a halo of ice blades rises behind the throne in its chest.
	f.use("torso", "crystal", "+3")
	for k in 13:
		var a := -1.45 + 2.9 * k / 12.0
		f.crystal(_v(T, sin(a) * 0.55, 1.45, 0.75), Vector3(sin(a), cos(a) * 1.05 + 0.15, 0.35), T.x * 0.14, T.x * (2.2 if k % 2 == 0 else 1.4), ice.lightened(0.15))


# His guard froze back to back with him: three men, a wall of painted shields
# and their spears, still facing whatever was coming up behind. When the ice
# splits at stage 2 their eyes open.
static func _hrimgar_guard(f: RefCounted, s: Dictionary, ice: Color, iron: Color) -> void:
	var T: Vector3 = s.T
	var wine := Color(0.36, 0.11, 0.10)
	var bone := Color(0.56, 0.53, 0.45)
	var wood := Color(0.27, 0.195, 0.13)
	# [x, y, z, radius, turn, tilt] of each shield; the lower two are kneeling.
	var men := [[-0.62, 0.84, 1.36, 0.42, 0.2, -0.10], [0.02, 1.00, 1.56, 0.46, 0.9, 0.04], [0.65, 0.80, 1.34, 0.42, 0.5, 0.12], [-0.32, 0.26, 1.46, 0.40, 1.3, -0.05], [0.38, 0.22, 1.44, 0.40, 0.1, 0.09]]
	for k in men.size():
		var m: Array = men[k]
		var at := _v(T, m[0], m[1], m[2])
		var out := Vector3(float(m[0]) * 0.45, 0.10, 1.0).normalized()
		var R: float = T.x * float(m[3])
		if k < 3:                            # helm, face plate, mail collar, shoulders
			f.push(Transform3D(f.face(out), at + Vector3(0, R * 1.15, -R * 0.35)))
			f.use("torso")
			f.blob(Vector3(0, -R * 0.42, -R * 0.12), Vector3(0.74, 0.40, 0.42) * R, iron.lightened(0.04), {"seg": 10, "rings": 6})
			f.blob(Vector3(0, 0.0, 0.02), Vector3(0.23, 0.30, 0.25) * R, Color(0.40, 0.44, 0.48), {"seg": 9, "rings": 6})
			f.use("torso", "metal")
			f.tube([Vector3(0, -R * 0.02, 0), Vector3(0, R * 0.22, 0), Vector3(0, R * 0.40, 0), Vector3(0, R * 0.58, -R * 0.02)], [R * 0.31, R * 0.29, R * 0.17, 0.0], iron.lightened(0.14), {"sides": 10, "smooth": 3})
			f.ring(Transform3D(Basis.IDENTITY, Vector3(0, R * 0.02, 0)), R * 0.30, R * 0.035, Color(0.40, 0.32, 0.19), {"seg": 12, "sides": 5})
			f.slab(Transform3D(Basis.IDENTITY, Vector3(0, -R * 0.08, R * 0.29)), Vector3(0.09, 0.28, 0.05) * R, iron.lightened(0.18))
			f.use("torso", "glow", "+2")
			for e: Array in P.SIDES:
				f.blob(Vector3(e[0] * R * 0.115, -R * 0.03, R * 0.245), Vector3(0.055, 0.034, 0.03) * R, Color(0.75, 0.93, 1.0), {"seg": 7, "rings": 4})
			f.pop()
			# A spear, no two at one slant; the left one lost its head to somebody.
			var lean := Vector3([-0.34, 0.10, 0.30][k], 1.0, [0.26, 0.42, 0.20][k])
			var foot := at + Vector3(R * [-0.6, 0.55, 0.7][k], -R * 0.9, -R * 0.15)
			var ln: float = T.y * [1.65, 2.25, 2.05][k]
			f.use("torso")
			f.tube([foot, foot + lean.normalized() * ln], [R * 0.055, R * 0.048], wood, {"sides": 6, "smooth": 2})
			if k > 0:
				f.use("torso", "metal")
				f.blade(Transform3D(f.aim(lean) * Basis(Vector3.UP, 0.4 * k), foot + lean.normalized() * ln), [[-0.04, -0.012, 0.012], [0.05, -0.052, 0.052], [0.24, -0.002, 0.002]], 0.022, iron.lightened(0.22), Color(0.58, 0.61, 0.64))
		# The shield: boards painted in quarters, an iron rim, a boss, frost in the paint.
		f.push(Transform3D(f.face(out + Vector3(0, float(m[5]), 0)) * Basis(Vector3.BACK, m[4]), at))
		f.use("torso")
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			var paint: Color = (wine if int(i / 4.0) % 2 == 0 else bone) if k % 2 == 0 else (iron.lightened(0.10) if i % 4 < 2 else bone.darkened(0.12))
			for j in 3:
				var r0 := R * j / 3.0
				var r1 := R * (j + 1) / 3.0
				var z0 := R * 0.20 * (1.0 - pow(j / 3.0, 2.0))
				var z1 := R * 0.20 * (1.0 - pow((j + 1) / 3.0, 2.0))
				var c: Color = paint.lerp(Color(0.70, 0.76, 0.80), 0.30 * f.rng.randf() * (j + 1) / 3.0)
				var q0 := Vector3(cos(a0) * r0, sin(a0) * r0, z0)
				var q1 := Vector3(cos(a0) * r1, sin(a0) * r1, z1)
				var q2 := Vector3(cos(a1) * r1, sin(a1) * r1, z1)
				var q3 := Vector3(cos(a1) * r0, sin(a1) * r0, z0)
				if j == 0:
					f.tri(q0, q2, q1, c)
				else:
					f.quad(q0, q3, q2, q1, c)
		f.use("torso", "metal")
		f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), R, R * 0.055, iron.lightened(0.10), {"seg": 20, "sides": 5})
		f.blob(Vector3(0, 0, R * 0.20), Vector3(0.21, 0.21, 0.15) * R, iron.lightened(0.16), {"seg": 10, "rings": 6})
		f.pop()
	# The ice they stand in: it climbs over the rims and hangs from them.
	f.use("torso", "crystal")
	for k in 24:
		var u: float = f.rng.randf_range(-1.0, 1.0)
		var low := k < 13
		if not low:
			u = signf(u) * f.rng.randf_range(0.85, 1.05)
		f.crystal(_v(T, u, -0.06 + 0.10 * f.rng.randf() if low else f.rng.randf_range(0.10, 0.90), 1.18 - 0.40 * u * u), Vector3(u * (0.5 if low else 1.3), f.rng.randf_range(0.3, 0.8), 0.75), T.x * f.rng.randf_range(0.07, 0.15), T.x * f.rng.randf_range(0.22, 0.42) * (1.0 if low else 1.6), ice.darkened(f.rng.randf() * 0.22), {"sides": 5})
	for k in 13:
		var u := (k - 6) / 6.0
		f.crystal(_v(T, u * 0.95, -0.02, 1.34 - 0.35 * u * u), Vector3(0, -1, 0.05), T.x * 0.065, T.x * f.rng.randf_range(0.25, 0.80), ice.lightened(0.12), {"sides": 4})
	# The slab that shut them in, gone at stage 2.
	f.use("torso", "crystal", "-2")
	for q: Array in [[-0.36, 0.30, 1.50, 0.22, 0.75, -0.55], [0.36, 0.05, 1.66, 0.20, 0.55, 0.30], [0.86, 0.30, 1.24, 0.24, 0.95, 0.45], [-0.98, 0.30, 1.12, 0.24, 0.90, -0.5]]:
		f.crystal(_v(T, q[0], q[1], q[2]), Vector3(q[5], 1.0, 0.42), T.x * q[3], T.y * q[4], ice.lightened(0.05), {"sides": 6})
	# What is left of the king's own cloak, dragged out of the ice behind them.
	for k in 2:
		var key := "cape%d" % k
		f.pivot(key, "torso", _v(T, -0.12 + 0.3 * k, 0.02 - 0.05 * k, 1.06 + 0.12 * k), Vector3(0.10, 0, 0), "swing", {"stiff": 16.0, "gain": 0.05, "damp": 2.6})
		f.use(key, "cloth")
		f.cloth(Transform3D.IDENTITY, T.x * (1.25 - 0.55 * k), T.x * (1.55 - 0.8 * k), s.ll * (1.0 - 0.25 * k), 9 - 4 * k, wine.darkened(0.22 - 0.12 * k), {"rows": 9, "curve": T.z * 0.10, "ragged": 0.5})


# A suit of armour that outlived its king: there is nobody inside, only the
# cold fire that still gives orders. Seven keys of the keep circle it.
static func _hollow_king(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var steel := Color(0.17, 0.18, 0.185)
	var tarnish := Color(0.24, 0.27, 0.235)
	var gold := Color(0.46, 0.37, 0.20)
	var bone := Color(0.62, 0.60, 0.50)
	var green := Color(0.085, 0.125, 0.105)
	# Bones only; light where the flesh was.
	P.heart(f, "torso", _v(T, 0, 1.15, 0.0), T.x * 0.28, Color(0.8, 1.0, 0.95), 9)
	f.use("torso", "glow")
	for k in 4:
		f.tube([_v(T, 0.12 * (k - 1.5), 0.1, 0.15), _v(T, 0.3 * (k - 1.5), 0.5, -0.1), _v(T, 0.1 * (k - 1.5), 0.95, 0.0)], [0.0, T.x * 0.05, 0.0], Color(0.55, 0.95, 0.82), {"sides": 4})
	for e: Array in P.SIDES:
		for q: Array in [["arm_", s.al * 0.5, s.ar * 0.42], ["elbow_", s.al * 0.5, s.ar * 0.36], ["thigh_", s.ll * 0.5, s.lr * 0.5], ["knee_", s.ll * 0.5, s.lr * 0.42]]:
			f.use(q[0] + e[1], "glow")
			f.tube([Vector3(0, -q[1] * 0.1, q[2] * 0.4), Vector3(q[2] * 0.9, -q[1] * 0.5, 0), Vector3(0, -q[1] * 0.9, q[2] * 0.4)], [0.0, q[2] * 0.2, 0.0], Color(0.55, 0.95, 0.82), {"sides": 4})
		P.pauldron(f, e, s.ar * 2.5, 4, steel, gold, "metal", "-3" if e[0] < 0 else "", {"nick": 0.3})
	P.breastplate(f, s, steel, gold, "-2", {"nick": 0.5})
	P.backplate(f, s, steel.darkened(0.1), gold)
	P.tassets(f, s, tarnish.darkened(0.25), gold, 8, 0.8)
	f.use("hips", "metal")
	f.ring(Transform3D(Basis.IDENTITY, Vector3(0, T.y * 0.18, 0)).scaled_local(Vector3(T.x * 0.82, 1, T.z * 0.9)), 1.0, 0.028, gold, {"seg": 18})
	P.cape(f, s, green, T.y * 4.4, {"wide": 1.35, "ragged": 0.6, "back": 1.02})
	f.pivot("tabard", "hips", Vector3(0, T.y * 0.15, -T.z * 0.95), Vector3.ZERO, "swing", {"stiff": 24.0, "gain": 0.04})
	f.use("tabard", "cloth")
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.42, T.x * 0.5, s.ll * 0.95, 4, green.lightened(0.08), {"rows": 8, "ragged": 0.5})
	# Helm: a tall crowned great helm, open and empty.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head", "glow")
	f.blob(Vector3(0, 0.5, -0.1), Vector3(0.48, 0.6, 0.5), Color(0.7, 1, 0.9), {"rough": 0.15})
	for k in 5:
		f.tube([Vector3((k - 2) * 0.18, 0.9, 0.1), Vector3((k - 2) * 0.24, 1.35, 0.12), Vector3((k - 2) * 0.16, 1.75 + 0.25 * (k % 2), 0.25)], [0.13, 0.08, 0.0], Color(0.55, 0.95, 0.82), {"sides": 5})
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * 0.27, 0.58, -0.78), Vector3(0.13, 0.06, 0.06), Color.WHITE, {"seg": 8, "rings": 5})
	# The crown: the seven keys of the keep, bits up, and the place where the
	# one he could not find should stand.
	f.use("head", "metal")
	f.ring(Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, 1.16, -0.06)), 0.98, 0.10, gold, {"seg": 24, "flatten": Vector2(0.55, 1.9)})
	f.ring(Transform3D(Basis(Vector3.RIGHT, 0.08), Vector3(0, 1.34, -0.06)), 0.985, 0.045, gold.lightened(0.1), {"seg": 24, "sides": 5})
	for k in 7:
		var a := TAU * k / 7.0
		var d := Vector3(sin(a), 0, -cos(a))
		f.push(Transform3D(f.face(d + Vector3(0, -0.10, 0)), Vector3(0, 1.22 - 0.08 * d.z, -0.06) + d * 1.0))
		if k == 5:
			f.tube([Vector3(0, 0, 0), Vector3(0.03, 0.22, 0)], [0.07, 0.05], gold, {"sides": 6, "smooth": 1})
			f.pop()
			continue
		var h := 1.45 if k == 0 else 1.1
		f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.02, 0.05)), 0.17, 0.05, gold.lightened(0.08), {"seg": 10, "sides": 5})
		f.tube([Vector3(0, 0.15, 0), Vector3(0, h, 0)], [0.07, 0.052], gold, {"sides": 7, "smooth": 1})
		f.ring(Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)), 0.075, 0.03, gold.lightened(0.1), {"seg": 8, "sides": 4})
		f.spike(Vector3(0, h, 0), Vector3.UP, 0.06, 0.16, gold.lightened(0.1), {"sides": 6})
		var way := -1.0 if k % 2 else 1.0
		f.slab(Transform3D.IDENTITY.translated(Vector3(way * 0.15, h - 0.09, 0)), Vector3(0.26, 0.12, 0.06), gold, 0.2)
		f.slab(Transform3D.IDENTITY.translated(Vector3(way * 0.12, h - 0.30, 0)), Vector3(0.20, 0.09, 0.06), gold, 0.2)
		if k == 0:
			f.slab(Transform3D.IDENTITY.translated(Vector3(-way * 0.13, h - 0.12, 0)), Vector3(0.22, 0.20, 0.06), gold, 0.2)
		f.pop()
	f.pop()
	# The greatsword: a grave marker with a split fuller.
	_greatsword(f, s, s.al * 1.4, 0.95, Color(0.40, 0.45, 0.45), Color(0.72, 0.80, 0.76), gold, true)
	# The bow of the keep's great ring still hangs at his hip, empty.
	P.pendant(f, "keyring", "hips", _v(T, 0.72, 0.12, -0.80), 0.10, 0.02, gold.darkened(0.2), func() -> void:
		f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -0.075, 0)), 0.075, 0.010, gold, {"seg": 16, "sides": 5}))
	# Stage 3: the fire grows hands of its own.
	for e: Array in P.SIDES:
		var key: String = "ghost_" + e[1]
		f.pivot(key, "torso", _v(T, e[0] * 0.5, 1.5, 0.6), Vector3(0, 0, e[0] * 0.3), "limb", {"phase": 3, "open": Vector3(-0.35, 0, e[0] * 1.05), "wave": 0.16, "tele": Vector3(0.9, 0, 0), "grow": true})
		f.use(key, "glow")
		f.tube([Vector3.ZERO, Vector3(0, 0.45, 0.12), Vector3(0, 0.78, -0.12)], [0.03, 0.055, 0.035], Color(0.55, 0.95, 0.82), {"sides": 6, "rough": 0.1})
		for k in 5:
			var u := (k - 2) * 0.3
			f.tube([Vector3(0, 0.78, -0.12), Vector3(sin(u) * 0.16, 0.95, -0.2), Vector3(sin(u) * 0.28, 1.02, -0.36), Vector3(sin(u) * 0.3, 0.96, -0.5)], [0.03, 0.022, 0.016, 0.0], Color(0.75, 1, 0.9), {"sides": 5})


static func _greatsword(f: RefCounted, s: Dictionary, length: float, w: float, col: Color, edge: Color, trim: Color, split: bool) -> void:
	var fist: float = s.fist
	f.use("hand_r", "metal")
	f.push(Transform3D(f.aim(GRIP), Vector3.ZERO))
	f.tube([Vector3(0, -fist * 2.2, 0), Vector3(0, fist * 0.9, 0)], [fist * 0.2, fist * 0.22], trim.darkened(0.5), {"ridge": 0.2, "smooth": 10})
	f.blob(Vector3(0, -fist * 2.35, 0), Vector3.ONE * fist * 0.36, trim, {"seg": 8, "rings": 5, "faceted": true})
	for sx: float in [-1.0, 1.0]:
		f.horn(Vector3(0, fist * 0.95, 0), Vector3(sx, 0.1, 0), fist * 2.0, fist * 0.26, Vector3(0, 0, sx), -0.9, trim, {"ridge": 0.12})
	var b0 := fist * 1.0
	if split:
		for sx: float in [-1.0, 1.0]:
			var a := fist * w * 0.18 * sx
			var b := fist * w * sx
			f.blade(Transform3D.IDENTITY, [[b0, minf(a, b), maxf(a, b)], [length * 0.35, minf(a, b * 0.85), maxf(a, b * 0.85)], [length * 0.8, minf(a, b * 0.8), maxf(a, b * 0.8)], [length * (1.08 if sx > 0 else 0.98), b * 0.4 - 0.001, b * 0.4 + 0.001]], fist * 0.28, col, edge)
		f.use("hand_r", "glow")
		f.blade(Transform3D.IDENTITY, [[b0, -fist * w * 0.16, fist * w * 0.16], [length * 0.8, -fist * w * 0.12, fist * w * 0.12], [length * 0.95, -0.001, 0.001]], fist * 0.1, Color.WHITE, Color.WHITE)
	else:
		f.blade(Transform3D.IDENTITY, [[b0, -fist * w * 0.7, fist * w * 0.7], [length * 0.25, -fist * w, fist * w], [length * 0.75, -fist * w * 0.85, fist * w * 0.85], [length * 1.08, -0.001, 0.001]], fist * 0.3, col, edge)
	f.pop()


# A knight who pulled every sword out of his fallen order and kept them, in his
# own back. At the last stage they spread like wings.
static func _varkhul(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var black := Color(0.115, 0.10, 0.11)
	var red := Color(0.27, 0.05, 0.05)
	var brass := Color(0.36, 0.25, 0.15)
	var char_c := Color(0.16, 0.11, 0.10)
	f.crack = 0.75
	P.heart(f, "torso", _v(T, 0, 1.12, -0.75), T.x * 0.22, Color(1, 0.85, 0.6), 8)
	f.crack = 0.55
	P.breastplate(f, s, black, brass, "-2", {"nick": 0.2})
	P.backplate(f, s, black, brass)
	P.gorget(f, s, black, brass)
	for e: Array in P.SIDES:
		P.pauldron(f, e, s.ar * 2.5, 5, black, brass, "metal", "", {"point": 0.4})
		f.use("arm_" + e[1], "metal", "-3" if e[0] > 0 else "")
		for k in 4:
			f.spike(Vector3(e[0] * s.ar * (0.7 + k * 0.55), s.ar * (2.3 - k * 0.42), 0), Vector3(e[0] * (0.2 + 0.3 * k), 1.0 - 0.15 * k, 0.25), s.ar * 0.36, s.ar * (2.3 - k * 0.3), black.lightened(0.04), {"bend": Vector3(-e[0] * s.ar * 0.5, 0, 0)})
	f.crack = 0.0
	# Burning chain round the left arm.
	f.use("elbow_l", "metal")
	for k in 5:
		f.ring(Transform3D(Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, 0.2 * (k % 2)), Vector3(0, -s.al * (0.08 + k * 0.075), 0)), s.ar * (1.7 - k * 0.12), s.ar * 0.16, brass.darkened(0.3), {"seg": 14, "sides": 4, "flatten": Vector2(1, 1.6)})
	P.pendant(f, "chain_l", "hand_l", Vector3(0, 0, 0), 0.55, 0.03, Color(0.3, 0.2, 0.16), func() -> void: P.lantern(f, "chain_l", 0.085, black.lightened(0.06)))
	P.tassets(f, s, black, brass, 8, 0.75)
	P.cape(f, s, red, T.y * 4.2, {"wide": 1.2, "ragged": 0.55, "back": 0.95})
	f.pivot("tabard", "hips", Vector3(0, T.y * 0.15, -T.z * 0.95), Vector3.ZERO, "swing", {"stiff": 24.0, "gain": 0.04})
	f.use("tabard", "cloth")
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.4, T.x * 0.42, s.ll * 0.9, 4, red.lightened(0.05), {"rows": 8, "ragged": 0.5})
	# Helm: a furnace door for a face.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head", "glow")
	f.blob(Vector3(0, 0.45, -0.25), Vector3(0.6, 0.62, 0.62), Color.WHITE, {"rough": 0.06})
	f.use("head", "metal")
	f.crack = 0.5
	f.blob(Vector3(0, 0.72, 0.08), Vector3(0.82, 0.86, 0.86), black, {"seg": 14, "rings": 9})
	for e: Array in P.SIDES:
		f.plate(Transform3D(f.face(Vector3(e[0], 0, -0.45)), Vector3(e[0] * 0.66, 0.85, -0.3)), 0.4, 1.15, 0.12, black, {"taper": 0.75, "trim": brass, "point": 0.2, "cols": 4})
		f.horn(Vector3(e[0] * 0.6, 1.05, 0.0), Vector3(e[0], 0.5, 0.25), 2.3 if e[0] > 0 else 1.1, 0.27, Vector3(-0.5, 0, e[0]), 1.35, Color(0.10, 0.085, 0.085), {"tip": Color(0.34, 0.20, 0.15), "ridge": 0.12})
	f.plate(Transform3D(f.face(Vector3(0, 0.45, -1)), Vector3(0, 1.42, -0.48)), 0.66, 0.75, 0.22, black, {"trim": brass, "point": 0.3, "ridge": 0.2})
	f.use("head", "metal", "-2")
	for k in 7:
		var u := (k - 3) / 3.0
		f.tube([Vector3(u * 0.52, 0.72, -0.92 + 0.18 * u * u), Vector3(u * 0.56, 0.3, -1.02 + 0.2 * u * u), Vector3(u * 0.4, -0.25, -0.9 + 0.2 * u * u)], [0.05, 0.06, 0.05], brass, {"sides": 5})
	for k in 3:
		f.tube([Vector3(-0.55, 0.55 - k * 0.32, -0.8), Vector3(0, 0.55 - k * 0.32, -1.05), Vector3(0.55, 0.55 - k * 0.32, -0.8)], [0.045, 0.05, 0.045], brass.darkened(0.2), {"sides": 5})
	f.use("jaw", "metal")
	f.plate(Transform3D(f.face(Vector3(0, -0.4, -1)), Vector3(0, -0.1, -0.55)), 0.5, 0.45, 0.22, black, {"taper": 0.5, "trim": brass, "point": 0.22})
	f.crack = 0.0
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * 0.28, 0.55, -0.85), Vector3(0.14, 0.07, 0.07), Color.WHITE, {"seg": 8, "rings": 5})
	f.pop()
	_greatsword(f, s, s.al * 1.5, 1.25, Color(0.19, 0.165, 0.165), Color(0.6, 0.32, 0.2), brass, true)
	# The swords in his back: a closed sheaf, opening at stage 3.
	for k in 8:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var j: float = k / 2
		var key := "sword%d" % k
		f.pivot(key, "torso", _v(T, sx * (0.14 + 0.1 * j), 1.45 - 0.16 * j, 0.95), Vector3(0.35 + 0.05 * j, 0, sx * -(0.12 + 0.12 * j)), "limb", {"phase": 3, "open": Vector3(0.3, 0, sx * -(0.45 + 0.36 * j)), "wave": 0.03, "tele": Vector3(-0.35, 0, 0)})
		f.use(key, "metal")
		# Point in, hilt out; no two of his order carried the same sword.
		var ln: float = [1.18, 1.02, 1.30, 0.86, 0.98, 1.12, 0.78, 0.92][k]
		var ww: float = [0.036, 0.055, 0.030, 0.048, 0.034, 0.044, 0.052, 0.032][k]
		var steel := Color(0.30, 0.29, 0.29).darkened(0.06 * (k % 4))
		var fit: Color = [brass, black.lightened(0.12), Color(0.40, 0.39, 0.38), brass.darkened(0.25)][k % 4]
		var y := ln * 0.76
		var wavy := k == 2
		var rows := []
		for j2 in 9:
			var v := j2 / 8.0
			var off := sin(v * 16.0) * 0.012 if wavy else 0.0
			rows.append([y * v, off - ww * (0.85 + 0.25 * v), off + ww * (0.85 + 0.25 * v)])
		f.blade(Transform3D.IDENTITY, rows, 0.020, steel, Color(0.55, 0.50, 0.46))
		f.blade(Transform3D.IDENTITY, [[y * 0.35, -ww * 0.22, ww * 0.22], [y * 0.98, -ww * 0.30, ww * 0.30]], 0.024, steel.darkened(0.35), steel.darkened(0.2))
		match k % 4:
			0:       # quillons that droop towards the blade
				for sd: float in [-1.0, 1.0]:
					f.tube([Vector3(0, y, 0), Vector3(sd * 0.09, y + 0.005, 0), Vector3(sd * 0.155, y - 0.05, 0)], [0.022, 0.018, 0.012], fit, {"sides": 6})
					f.blob(Vector3(sd * 0.155, y - 0.055, 0), Vector3.ONE * 0.022, fit, {"seg": 7, "rings": 5})
			1:       # a plain cross
				f.slab(Transform3D.IDENTITY.translated(Vector3(0, y, 0)), Vector3(0.27, 0.034, 0.04), fit, 0.25)
			2:       # side rings
				f.slab(Transform3D.IDENTITY.translated(Vector3(0, y, 0)), Vector3(0.34, 0.026, 0.032), fit, 0.25)
				f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, y, 0.0)), 0.055, 0.010, fit, {"seg": 12, "sides": 5})
			3:       # curled like a ram
				for sd: float in [-1.0, 1.0]:
					f.tube([Vector3(0, y, 0), Vector3(sd * 0.08, y + 0.02, 0), Vector3(sd * 0.12, y + 0.07, 0), Vector3(sd * 0.08, y + 0.10, 0)], [0.02, 0.017, 0.014, 0.009], fit, {"sides": 6})
		f.tube([Vector3(0, y, 0), Vector3(0, ln - 0.02, 0)], [0.018, 0.015], [red.darkened(0.3), Color(0.16, 0.12, 0.09), Color(0.10, 0.10, 0.12)][k % 3], {"ridge": 0.16, "smooth": 9, "sides": 7})
		if k % 3 == 1:
			f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, ln + 0.02, 0)), 0.032, 0.011, fit, {"seg": 10, "sides": 5})
		else:
			f.blob(Vector3(0, ln + 0.012, 0), Vector3(0.034, 0.03, 0.026), fit, {"seg": 8, "rings": 5})
	# Two short chimneys vent the furnace.
	f.use("torso", "metal")
	for e: Array in P.SIDES:
		f.tube([_v(T, e[0] * 0.72, 1.4, 0.7), _v(T, e[0] * 0.85, 2.0, 1.0), _v(T, e[0] * 0.9, 2.35, 1.05)], [T.x * 0.15, T.x * 0.13, T.x * 0.17], black.lightened(0.05), {"ridge": 0.15, "smooth": 4})
	f.use("torso", "glow")
	for e: Array in P.SIDES:
		f.blob(_v(T, e[0] * 0.9, 2.4, 1.05), Vector3.ONE * T.x * 0.12, Color.WHITE, {"seg": 8, "rings": 5})


# A chapel that learned to walk. Arches for shoulders, a rose window for a
# heart; the stone falls away until only the glass is left.
static func _glasswarden(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var stone := Color(0.355, 0.335, 0.355)
	var lead := Color(0.10, 0.095, 0.105)
	var glass := [Color(0.34, 0.20, 0.52), Color(0.15, 0.29, 0.56), Color(0.56, 0.15, 0.24), Color(0.14, 0.42, 0.36), Color(0.70, 0.45, 0.15)]
	# Rose window.
	f.push(Transform3D(f.face(Vector3(0, 0, -1)), _v(T, 0, 1.16, -0.90)))
	var R := T.x * 0.54
	f.use("torso", "glow")
	f.blob(Vector3(0, 0, -0.05), Vector3(R * 0.95, R * 0.95, 0.03), Color(0.75, 0.6, 1.0), {"seg": 16, "rings": 6, "basis": Basis(Vector3.RIGHT, PI * 0.5) if false else Basis.IDENTITY})
	f.use("torso", "crystal")
	for ring_i in 2:
		var n := 8 if ring_i == 0 else 16
		for k in n:
			var a := TAU * (k + 0.5 * ring_i) / n
			var r0 := R * (0.22 if ring_i == 0 else 0.62)
			var r1 := R * (0.56 if ring_i == 0 else 0.92)
			var da := TAU / n * 0.40
			var c: Color = glass[(k * (2 if ring_i else 1) + ring_i) % 5]
			var p0 := Vector3(cos(a - da) * r0, sin(a - da) * r0, 0.02)
			var p1 := Vector3(cos(a - da) * r1, sin(a - da) * r1, 0.02)
			var p2 := Vector3(cos(a + da) * r1, sin(a + da) * r1, 0.02)
			var p3 := Vector3(cos(a + da) * r0, sin(a + da) * r0, 0.02)
			var m := (p0 + p1 + p2 + p3) * 0.25 + Vector3(0, 0, 0.03)
			for q: Array in [[p0, p1], [p1, p2], [p2, p3], [p3, p0]]:
				f.tri(q[1], q[0], m, c)
	f.use("torso", "metal")
	for rr: float in [0.2, 0.59, 0.97]:
		f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.025)), R * rr, 0.014, lead, {"seg": 24, "sides": 5})
	for k in 8:
		var a := TAU * k / 8.0
		f.tube([Vector3(cos(a) * R * 0.2, sin(a) * R * 0.2, 0.025), Vector3(cos(a) * R * 0.97, sin(a) * R * 0.97, 0.025)], [0.01, 0.01], lead, {"sides": 4, "smooth": 1})
	f.use("torso", "eye")
	f.blob(Vector3(0, 0, 0.03), Vector3(R * 0.17, R * 0.17, 0.03), Color.WHITE, {"seg": 10, "rings": 6})
	f.pop()
	# The lower lights under the rose, boarded with stone; the boards go at stage 2.
	f.use("torso", "crystal")
	for k in 3:
		var x := (k - 1) * T.x * 0.40
		for j in 3:
			var c: Color = glass[(k * 2 + j) % 5]
			var y0 := T.y * (0.14 + 0.17 * j)
			var w := T.x * 0.16
			var a0 := Vector3(x - w, y0, -T.z * 0.93)
			var m := Vector3(x, y0 + T.y * 0.08, -T.z * 0.98)
			for q: Array in [[Vector3.ZERO, Vector3(2 * w, 0, 0)], [Vector3(2 * w, 0, 0), Vector3(2 * w, T.y * 0.155, 0)], [Vector3(2 * w, T.y * 0.155, 0), Vector3(0, T.y * 0.155, 0)], [Vector3(0, T.y * 0.155, 0), Vector3.ZERO]]:
				f.tri(a0 + q[0], a0 + q[1], m, c)
	f.use("torso", "body", "-2")
	for q: Array in [[-0.42, 0.52, 0.10], [0.05, 0.44, -0.16], [0.44, 0.55, 0.06]]:
		f.plate(Transform3D(f.face(Vector3(0, 0, -1)) * Basis(Vector3.BACK, q[2]), _v(T, q[0], q[1], -1.05)), T.x * 0.20, T.y * 0.36, T.z * 0.03, stone.darkened(0.15), {"taper": 1.0, "nick": 0.4, "thick": 0.03, "cols": 3, "rows": 3})
	# Behind the saint's head the choir window came along, lead and all: a halo of
	# old glass with two lights missing.
	f.push(Transform3D(f.face(Vector3(0, 0.05, -1)), Vector3(0, s.hr * 0.85, s.hr * 0.75)))
	f.use("head", "crystal")
	var H: float = s.hr * 2.55
	for ring_i in 2:
		var n := 10 if ring_i == 0 else 20
		for k in n:
			if ring_i == 1 and k in [3, 4, 13]:
				continue
			var a := TAU * (k + 0.5) / n
			var da := TAU / n * 0.44
			var r0 := H * (0.50 if ring_i == 0 else 0.74)
			var r1 := H * (0.71 if ring_i == 0 else 0.97)
			var c: Color = glass[(k * 3 + ring_i) % 5] if ring_i == 0 else glass[[1, 0, 2, 1, 4, 3][k % 6]]
			var pts := [Vector3(cos(a - da) * r0, sin(a - da) * r0, 0), Vector3(cos(a - da) * r1, sin(a - da) * r1, 0), Vector3(cos(a) * r1 * 1.04, sin(a) * r1 * 1.04, 0), Vector3(cos(a + da) * r1, sin(a + da) * r1, 0), Vector3(cos(a + da) * r0, sin(a + da) * r0, 0)]
			for z: float in [0.012, -0.012]:
				var m := Vector3(cos(a), sin(a), 0) * (r0 + r1) * 0.5 + Vector3(0, 0, z * 1.6)
				for j in 5:
					var p0: Vector3 = pts[j] + Vector3(0, 0, z * 0.5)
					var p1: Vector3 = pts[(j + 1) % 5] + Vector3(0, 0, z * 0.5)
					if z > 0.0:
						f.tri(p1, p0, m, c)
					else:
						f.tri(p0, p1, m, c)
	f.use("head", "metal")
	for rr: float in [0.48, 0.725, 0.99]:
		f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), H * rr, 0.012 if rr < 0.9 else 0.018, lead, {"seg": 30, "sides": 5})
	for k in 20:
		var a := TAU * k / 20.0
		f.tube([Vector3(cos(a), sin(a), 0) * H * (0.48 if k % 2 == 0 else 0.725), Vector3(cos(a), sin(a), 0) * H * 0.99], [0.009, 0.009], lead, {"sides": 4, "smooth": 1})
		if k % 2 == 0:
			f.spike(Vector3(cos(a), sin(a), 0) * H * 0.99, Vector3(cos(a), sin(a), 0), 0.014, 0.06, lead.lightened(0.1), {"sides": 4})
	f.pop()
	# One lost pinnacle more at stage 3.
	f.use("arm_l", "body", "-3")
	f.slab(Transform3D(Basis(Vector3.BACK, 0.2), Vector3(-s.ar * 1.3, s.ar * 1.5, 0)), Vector3(1.0, 0.9, 1.0) * s.ar, stone.darkened(0.1), 0.15, 0.12)
	# Shards of the missing windows circle it, two rings against each other.
	for q: Array in [["shards", 0.40, 8, 2.15, 0.75]]:
		f.pivot(q[0], "torso", _v(T, 0, q[4], 0), Vector3(0.1, 0, 0.08), "orbit", {"speed": q[1], "bob": 0.05})
		f.use(q[0], "crystal")
		for k in int(q[2]):
			var a := TAU * k / float(q[2])
			f.push(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0.18 * sin(a * 2.0), sin(a)) * T.x * float(q[3])))
			var h: float = f.rng.randf_range(0.05, 0.13)
			var c: Color = glass[k % 5]
			f.blade(Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, f.rng.randf_range(-0.5, 0.5)), Vector3.ZERO), [[-h, -0.001, 0.001], [-h * 0.2, -h * 0.38, h * 0.3], [h * 0.4, -h * 0.22, h * 0.42], [h, 0.0, 0.002]], 0.025, c, c.lightened(0.35))
			f.pop()
	# Stage 3: a nave of glass lances stands up behind it.
	for k in 8:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var j: float = k / 2
		var key := "lance%d" % k
		f.pivot(key, "torso", _v(T, sx * (0.3 + 0.16 * j), 1.3, 1.0), Vector3(0.5, 0, 0), "limb", {"phase": 3, "open": Vector3(0.2, 0, sx * -(0.2 + 0.34 * j)), "wave": 0.03, "tele": Vector3(-0.3, 0, 0), "grow": true})
		f.use(key, "crystal")
		var L := 1.75 - 0.24 * j
		f.blade(Transform3D.IDENTITY, [[0.1, -0.03, 0.03], [L * 0.55, -0.1, 0.1], [L * 0.8, -0.075, 0.075], [L, -0.001, 0.001]], 0.05, glass[int(j + (k % 2) * 2) % 5], Color(0.95, 0.9, 1.0))
		f.use(key, "metal")
		f.tube([Vector3(0, 0, 0), Vector3(0, L * 0.6, 0)], [0.02, 0.008], lead, {"sides": 5, "smooth": 1})


# The smith who was shackled to his own anvil. He broke the floor, not the
# chain. The oven door in his belly is the last thing to go.
static func _kharzul(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var slag := Color(0.15, 0.125, 0.11)
	var iron := Color(0.185, 0.175, 0.17)
	var rust := Color(0.215, 0.135, 0.095)
	var hot := Color(1, 0.8, 0.55)
	# The furnace.
	f.use("torso", "glow")
	f.blob(_v(T, 0, 0.78, -0.72), T * Vector3(0.5, 0.48, 0.28), hot, {"seg": 14, "rings": 8, "rough": 0.08})
	f.use("torso", "metal")
	f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), _v(T, 0, 0.78, -0.93)).scaled_local(Vector3(T.x * 0.6, 1, T.y * 0.6)), 1.0, 0.075, iron, {"seg": 18, "sides": 6})
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		f.stud(_v(T, cos(a) * 0.6, 0.78 + sin(a) * 0.6, -1.08), Vector3(0, 0, -1), 0.026, rust)
	for k in 5:
		f.tube([_v(T, (k - 2) * 0.2, 0.36, -0.96), _v(T, (k - 2) * 0.21, 0.78, -1.08), _v(T, (k - 2) * 0.2, 1.2, -0.96)], [0.016, 0.018, 0.016], iron.darkened(0.2), {"sides": 5})
	# The oven door; blown off at stage 2.
	f.use("torso", "metal", "-2")
	f.plate(Transform3D(f.face(Vector3(0, 0, -1)), _v(T, 0, 1.28, -1.02)), T.x * 0.52, T.y * 1.0, T.z * 0.2, iron, {"cols": 8, "rows": 5, "taper": 1.0, "trim": rust, "rivets": 5, "thick": 0.035})
	for k in 3:
		f.slab(Transform3D.IDENTITY.translated(_v(T, 0, 0.5 + k * 0.28, -1.24)), Vector3(T.x * 0.95, 0.035, 0.03), rust, 0.2)
	f.slab(Transform3D(Basis(Vector3.BACK, 0.3), _v(T, 0.3, 0.8, -1.3)), Vector3(0.05, 0.2, 0.05), rust.lightened(0.1), 0.2)
	# Anvils for shoulders, a chimney stack on the back.
	for e: Array in P.SIDES:
		f.use("arm_" + e[1], "metal", "-3" if e[0] < 0 else "")
		f.push(Transform3D(Basis(Vector3.BACK, e[0] * -0.3) * Basis(Vector3.UP, 0.0 if e[0] > 0 else PI), Vector3(e[0] * s.ar * 0.5, s.ar * 1.35, 0)))
		var u: float = s.ar * 0.92
		f.slab(Transform3D.IDENTITY.translated(Vector3(0, -u * 0.35, 0)), Vector3(2.1, 0.40, 1.7) * u, iron.darkened(0.12), 0.25, 0.03)
		f.tube([Vector3(0, -u * 0.25, 0), Vector3(0, u * 0.10, 0), Vector3(0, u * 0.45, 0), Vector3(0, u * 0.72, 0)], [u * 0.98, u * 0.68, u * 0.72, u * 1.02], iron, {"sides": 8, "smooth": 3, "flatten": Vector2(1.0, 0.82)})
		f.slab(Transform3D.IDENTITY.translated(Vector3(-u * 0.15, u * 0.98, 0)), Vector3(2.7, 0.58, 1.45) * u, iron.lightened(0.07), 0.12, 0.03)
		f.tube([Vector3(u * 1.0, u * 0.98, 0), Vector3(u * 1.7, u * 1.02, 0), Vector3(u * 2.35, u * 1.12, 0), Vector3(u * 2.9, u * 1.30, 0)], [u * 0.62, u * 0.50, u * 0.28, 0.0], iron.lightened(0.10), {"sides": 10, "smooth": 3, "flatten": Vector2(1.0, 0.72)})
		f.pop()
	f.use("torso", "metal")
	for q: Array in [[-0.42, 2.7, 0.2], [0.05, 3.1, 0.24], [0.5, 2.45, 0.17]]:
		f.tube([_v(T, q[0], 1.2, 0.85), _v(T, q[0] * 1.1, 1.9, 1.15), _v(T, q[0] * 1.2, q[1], 1.2)], [T.x * q[2] * 1.15, T.x * q[2], T.x * q[2]], iron.darkened(0.15), {"sides": 10, "smooth": 5, "ridge": 0.08})
		f.ring(Transform3D(Basis.IDENTITY, _v(T, q[0] * 1.2, q[1], 1.2)), T.x * q[2] * 1.1, T.x * 0.05, rust, {"seg": 12})
		f.use("torso", "glow")
		f.blob(_v(T, q[0] * 1.2, q[1] - 0.02, 1.2), Vector3(q[2], q[2] * 0.4, q[2]) * T.x * 0.9, hot, {"seg": 9, "rings": 5})
		f.use("torso", "metal")
	# Chains: collar, wrists, and the one he tore from the floor.
	f.ring(Transform3D(Basis(Vector3.RIGHT, -0.2), _v(T, 0, 1.86, -0.1)), T.x * 0.6, T.x * 0.1, rust, {"seg": 18, "flatten": Vector2(0.7, 1.4)})
	f.chain(_v(T, -0.5, 1.75, -0.75), _v(T, 0.5, 1.75, -0.75), T.y * 0.35, 0.05, iron)
	for e: Array in P.SIDES:
		f.use("hand_" + e[1], "metal")
		f.ring(Transform3D(Basis.IDENTITY, Vector3(0, s.fist * 1.05, 0)), s.ar * 1.15, s.ar * 0.26, rust, {"seg": 14, "flatten": Vector2(0.7, 1.5)})
		f.use("knee_" + e[1], "metal")
		f.plate(Transform3D(f.face(Vector3(0, 0, -1)), Vector3(0, s.lr * 0.3, -s.lr * 0.8)), s.lr * 1.1, s.ll * 0.45, s.lr * 0.6, iron, {"trim": rust, "rivets": 4, "taper": 0.85, "nick": 0.3})
		f.use("elbow_" + e[1], "metal")
		for k in 3:
			f.ring(Transform3D(Basis(Vector3.RIGHT, 0.1 * (k - 1)), Vector3(0, -s.al * (0.1 + 0.1 * k), 0)), s.ar * 1.55, s.ar * 0.16, iron.darkened(0.1 * k), {"seg": 14, "sides": 5, "flatten": Vector2(0.7, 1.7)})
	P.pendant(f, "chain_l", "hand_l", Vector3(0, s.fist * 0.9, s.ar), 0.75, 0.05, iron, func() -> void:
		f.slab(Transform3D.IDENTITY.translated(Vector3(0, -0.08, 0)), Vector3(0.2, 0.17, 0.16), Color(0.36, 0.33, 0.31), 0.2, 0.3))
	# Leather apron.
	f.pivot("apron", "hips", Vector3(0, T.y * 0.2, -T.z * 0.95), Vector3.ZERO, "swing", {"stiff": 30.0, "gain": 0.035})
	f.use("apron", "cloth")
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.75, T.x * 0.8, s.ll * 0.85, 5, Color(0.15, 0.095, 0.065), {"rows": 6, "ragged": 0.3, "curve": T.z * 0.5})
	# Head: a welder's mask bolted on, horns behind it.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head")
	for e: Array in P.SIDES:
		f.horn(Vector3(e[0] * 0.7, 0.95, 0.1), Vector3(e[0], 0.4, 0.2), 2.6, 0.32, Vector3(-0.6, 0.2, e[0]), 1.6, Color(0.11, 0.095, 0.09), {"steps": 12, "tip": Color(0.30, 0.17, 0.11), "ridge": 0.12})
	f.use("head", "metal")
	f.plate(Transform3D(f.face(Vector3(0, 0.1, -1)), Vector3(0, 1.45, -0.62)), 0.85, 1.5, 0.42, iron, {"cols": 8, "rows": 6, "taper": 0.72, "point": 0.35, "ridge": 0.14, "trim": rust, "rivets": 5, "thick": 0.1})
	f.use("head", "eye")
	f.tube([Vector3(-0.55, 0.78, -0.98), Vector3(0, 0.72, -1.22), Vector3(0.55, 0.78, -0.98)], [0.05, 0.1, 0.05], Color.WHITE, {"sides": 6, "smooth": 4, "flatten": Vector2(1, 0.8)})
	f.use("head", "glow")
	for k in 3:
		for e: Array in P.SIDES:
			f.tube([Vector3(e[0] * 0.16, 0.32 - k * 0.17, -1.17 + k * 0.05), Vector3(e[0] * 0.42, 0.36 - k * 0.17, -1.04 + k * 0.05)], [0.03, 0.03], hot, {"sides": 4, "smooth": 1})
	f.use("jaw", "metal")
	f.plate(Transform3D(f.face(Vector3(0, -0.5, -1)), Vector3(0, -0.15, -0.6)), 0.6, 0.5, 0.2, iron.darkened(0.15), {"taper": 0.6, "trim": rust})
	f.pop()
	# The hammer: an anvil on a pole, chained to his wrist.
	f.push(Transform3D(f.aim(GRIP), Vector3.ZERO))
	var fist: float = s.fist
	var L: float = s.al * 1.3
	f.use("hand_r", "metal")
	f.tube([Vector3(0, -fist * 1.8, 0), Vector3(0, L, 0)], [fist * 0.24, fist * 0.26], rust.darkened(0.35), {"ridge": 0.12, "smooth": 14})
	# The head: one round face mushroomed by blows, one long cross peen.
	f.tube([Vector3(-fist * 0.55, L, 0), Vector3(fist * 0.55, L, 0)], [fist * 1.02, fist * 1.02], iron.darkened(0.08), {"sides": 8, "smooth": 1})
	f.tube([Vector3(fist * 0.5, L, 0), Vector3(fist * 1.05, L, 0), Vector3(fist * 1.5, L, 0), Vector3(fist * 1.95, L, 0), Vector3(fist * 2.08, L, 0)], [fist * 0.86, fist * 0.80, fist * 1.0, fist * 1.28, fist * 1.10], iron.lightened(0.05), {"sides": 14, "smooth": 3, "rough": 0.025})
	f.tube([Vector3(-fist * 0.5, L, 0), Vector3(-fist * 1.0, L, 0), Vector3(-fist * 1.7, L, 0), Vector3(-fist * 2.5, L, 0)], [fist * 0.90, fist * 0.84, fist * 0.62, fist * 0.26], iron, {"sides": 8, "smooth": 3, "flatten": Vector2(1.45, 0.95)})
	for x: float in [-0.52, 0.52]:
		f.ring(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(fist * x, L, 0)), fist * 1.05, fist * 0.13, rust, {"seg": 16, "sides": 5, "flatten": Vector2(0.6, 1.6)})
	f.blob(Vector3(0, L + fist * 1.0, 0), Vector3(0.34, 0.30, 0.34) * fist, rust.darkened(0.2), {"seg": 8, "rings": 5})
	f.chain(Vector3(fist * 0.5, 0, 0), Vector3(fist * 0.35, L * 0.75, 0), -0.05, 0.04, iron.darkened(0.2))
	f.use("hand_r", "glow")
	for e: Array in P.SIDES:
		for k in 3:
			f.slab(Transform3D(Basis(Vector3.BACK, 0.5 * (k - 1)), Vector3(0, L + (k - 1) * fist * 0.42, e[0] * fist * 0.99)), Vector3(0.62, 0.09, 0.08) * fist, hot)
	f.pop()
	# Stage 3: the tongs and the bellows arm swing down from the stack.
	for e: Array in P.SIDES:
		var key: String = "tongs_" + e[1]
		f.pivot(key, "torso", _v(T, e[0] * 0.75, 1.7, 0.8), Vector3(0.6, 0, e[0] * -0.1), "limb", {"phase": 3, "open": Vector3(-0.45, 0, e[0] * -0.75), "wave": 0.1, "tele": Vector3(-0.9, 0, 0), "grow": true})
		f.use(key, "metal")
		f.tube([Vector3.ZERO, Vector3(0, 0.55, 0.1)], [0.07, 0.055], iron, {"ridge": 0.15, "smooth": 6, "sides": 8})
		f.blob(Vector3(0, 0.58, 0.1), Vector3.ONE * 0.1, rust, {"seg": 9, "rings": 6})
		f.tube([Vector3(0, 0.58, 0.1), Vector3(0, 0.95, -0.35)], [0.055, 0.05], iron, {"ridge": 0.15, "smooth": 6, "sides": 8})
		for sx: float in [-1.0, 1.0]:
			f.tube([Vector3(0, 0.95, -0.35), Vector3(sx * 0.17, 0.98, -0.52), Vector3(sx * 0.13, 0.9, -0.75), Vector3(sx * 0.02, 0.82, -0.88)], [0.05, 0.045, 0.04, 0.015], iron.lightened(0.08), {"sides": 6})
		f.use(key, "glow")
		f.blob(Vector3(0, 0.95, -0.4), Vector3.ONE * 0.055, hot, {"seg": 8, "rings": 5})


# The warlord stood in the sun for a year to prove it could not burn him. Half
# of him is still proud of that. The disc behind his head is the sun's answer.
static func _sun_scorned(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var wrap := Color(0.70, 0.60, 0.43)
	var ash := Color(0.13, 0.105, 0.10)
	var bronze := Color(0.36, 0.25, 0.145)
	var gold := Color(0.62, 0.45, 0.20)
	var cloth_c := Color(0.40, 0.185, 0.095)
	f.crack = 0.3
	P.breastplate(f, s, bronze, gold, "-3", {"nick": 0.15})
	f.crack = 0.0
	P.gorget(f, s, bronze, gold)
	P.heart(f, "torso", _v(T, 0, 1.2, -0.7), T.x * 0.24, Color(1, 0.95, 0.75), 8)
	# Scale skirt, sash, sun-bleached cape.
	P.tassets(f, s, bronze, gold, 9, 0.6)
	f.use("hips", "metal")
	for row in 2:
		for k in 18:
			var a := TAU * (k + 0.5 * row) / 18.0
			var d := Vector3(sin(a), 0, -cos(a))
			f.plate(Transform3D(f.face(d + Vector3(0, 0.2, 0)), Vector3(d.x * T.x * 0.84, T.y * (0.3 - row * 0.14), d.z * T.z * 0.92)), T.x * 0.15, T.y * 0.22, T.x * 0.04, gold.darkened(0.15 * row), {"cols": 2, "rows": 2, "point": T.y * 0.06, "taper": 0.8})
	P.cape(f, s, cloth_c, T.y * 4.0, {"wide": 1.25, "ragged": 0.5, "back": 1.0})
	f.pivot("tabard", "hips", Vector3(0, T.y * 0.15, -T.z * 1.0), Vector3.ZERO, "swing", {"stiff": 24.0, "gain": 0.04})
	f.use("tabard", "cloth")
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.4, T.x * 0.48, s.ll * 0.95, 4, cloth_c.lightened(0.1), {"rows": 8, "ragged": 0.4})
	P.pauldron(f, P.SIDES[1], s.ar * 2.5, 4, bronze, gold, "metal", "", {"point": 0.3})
	# The half mask: gold on one side, burnt skull on the other.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head", "metal", "-2")
	f.plate(Transform3D(f.face(Vector3(0.35, 0.05, -1)), Vector3(0.36, 1.18, -0.82)), 0.48, 1.2, 0.3, gold, {"cols": 6, "rows": 6, "taper": 0.7, "trim": bronze, "point": 0.1})
	f.use("head", "eye")
	f.slab(Transform3D(f.face(Vector3(0.3, 0, -1)), Vector3(0.38, 0.55, -1.2)), Vector3(0.28, 0.06, 0.05), Color.WHITE)
	f.use("head", "cloth")
	for e: Array in P.SIDES:
		f.cloth(Transform3D(f.face(Vector3(e[0], 0, 0.5)), Vector3(e[0] * 0.75, 1.2, 0.25)), 0.5, 0.6, 1.9, 4, cloth_c.darkened(0.2), {"rows": 6, "ragged": 0.4, "flare": 0.15})
	f.use("head", "metal")
	f.ring(Transform3D(Basis(Vector3.RIGHT, 0.1), Vector3(0, 1.1, -0.08)), 0.9, 0.12, gold, {"seg": 18, "flatten": Vector2(0.6, 1.8)})
	for k in 11:
		var a := (k - 5) * 0.33
		var d := Vector3(sin(a), 0, -cos(a))
		var side := Vector3(cos(a), 0, sin(a))
		var h: float = [0.45, 0.7, 0.5, 1.0, 0.72, 1.35, 0.8, 1.1, 0.5, 0.35, 0.2][k]
		f.tube([Vector3(0, 1.14, -0.08) + d * 0.88, Vector3(0, 1.14 + h * 0.4, -0.08) + d * 0.96 + side * 0.05, Vector3(0, 1.14 + h * 0.75, -0.08) + d * 1.0 - side * 0.04, Vector3(0, 1.14 + h, -0.08) + d * 1.02], [0.12, 0.085, 0.045, 0.0], gold, {"sides": 5, "smooth": 3, "flatten": Vector2(1.0, 0.55), "tip": gold.lightened(0.2)})
	f.pop()
	_greatsword_sun(f, s, bronze, gold)
	# What the sun left of his standard: the disc has run like wax. One side still
	# has its rays, the other hangs in drops and strings. It does not turn.
	f.pivot("disc", "torso", _v(T, 0, 1.98, 1.05), Vector3(PI * 0.5 - 0.10, 0, 0), "swing", {"stiff": 60.0, "gain": 0.012})
	f.use("disc", "metal")
	var R := T.x * 1.12
	var rim := []
	var rim_r := []
	for k in 41:
		var a := -PI * 0.5 + TAU * k / 40.0          # starts at his burnt shoulder
		var melt := smoothstep(0.10, 0.75, -cos(a)) * smoothstep(1.0, -0.2, sin(a) * -1.0 - 0.6)
		rim.append(Vector3(cos(a) * R * (1.0 - 0.05 * melt), sin(k * 1.7) * 0.01 * melt, sin(a) * R + melt * R * 0.16))
		rim_r.append(R * (0.085 - 0.035 * melt + 0.02 * sin(k * 2.3) * melt))
	f.tube(rim, rim_r, gold, {"sides": 7, "smooth": 1, "flatten": Vector2(1.0, 0.7)})
	f.ring(Transform3D.IDENTITY, R * 0.80, R * 0.030, bronze, {"seg": 32, "sides": 5})
	f.ring(Transform3D.IDENTITY, R * 0.42, R * 0.050, gold, {"seg": 24, "sides": 6})
	for k in 24:                                     # engraved spokes, thin as a halo
		var a := TAU * k / 24.0
		var d := Vector3(cos(a), 0, sin(a))
		f.tube([d * R * 0.42, d * R * (0.80 if k % 2 else 0.98)], [0.011, 0.006], bronze.lightened(0.05), {"sides": 4, "smooth": 1})
	for k in 15:                                     # rays: long and short, each beaten by itself
		var a := -0.62 * PI + 1.24 * PI * k / 14.0
		var d := Vector3(cos(a), 0, sin(a) )
		var whole := clampf((cos(a) + 0.45) * 1.6, 0.25, 1.0)
		var ln := R * (0.62 if k % 2 == 0 else 0.34) * whole
		var side := Vector3(-d.z, 0, d.x)
		if k % 2 == 0:
			f.tube([d * R, d * (R + ln * 0.35) + side * 0.014, d * (R + ln * 0.7) - side * 0.012, d * (R + ln)], [0.040, 0.030, 0.018, 0.0], gold, {"sides": 5, "smooth": 3, "flatten": Vector2(1.0, 0.5), "tip": gold.lightened(0.2)})
		else:
			f.spike(d * R, d, 0.034, ln, gold.darkened(0.12), {"sides": 4})
	for k in 9:                                      # and the side that ran
		var x := -R * (0.98 - 0.13 * k)
		var z := R * sqrt(maxf(0.0, 1.0 - pow(x / R, 2.0))) + R * 0.10
		var ln2: float = R * [0.30, 0.62, 0.22, 0.85, 0.40, 0.18, 0.52, 0.14, 0.24][k]
		f.tube([Vector3(x, 0, z - R * 0.1), Vector3(x + 0.006, 0, z + ln2 * 0.5), Vector3(x, 0, z + ln2 * 0.9), Vector3(x, 0, z + ln2)], [0.030, 0.010, 0.017, 0.0], gold.darkened(0.05), {"sides": 6, "smooth": 2})
	f.use("disc", "glow")
	f.ring(Transform3D.IDENTITY, R * 0.61, R * 0.018, Color.WHITE, {"seg": 32, "sides": 4})
	# Stage 2: the sun behind him comes up. The molten side runs white hot, and his
	# burnt shoulder starts to burn again.
	f.use("disc", "glow", "+2")
	f.ring(Transform3D.IDENTITY, R * 0.90, R * 0.070, Color(1, 0.86, 0.55), {"seg": 36, "sides": 5, "flatten": Vector2(1.0, 0.6)})
	f.blob(Vector3.ZERO, Vector3(R * 0.41, R * 0.05, R * 0.41), Color(1, 0.93, 0.72), {"seg": 20, "rings": 4})
	for k in 12:
		var a := TAU * k / 12.0
		var d := Vector3(cos(a), 0, sin(a))
		f.tube([d * R * 0.46, d * R * 0.62, d * R * 0.86], [R * 0.012, R * 0.045, R * 0.016], Color(1, 0.80, 0.45), {"sides": 4, "smooth": 1})
	# The whole wheel, rim and rays, so that he carries a sunrise you can read across a valley.
	f.ring(Transform3D.IDENTITY, R * 1.0, R * 0.105, Color(1.0, 0.66, 0.26), {"seg": 40, "sides": 6, "flatten": Vector2(1.0, 0.8)})
	for k in 26:
		var a := TAU * (k + 0.5) / 26.0
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		var far: float = [0.34, 0.60, 0.42, 0.78, 0.36, 0.52][k % 6]
		f.tube([d * R * 1.02, d * R * (1.0 + far * 0.4) + side * 0.03, d * R * (1.0 + far * 0.75) - side * 0.025, d * R * (1.0 + far)], [R * 0.075, R * 0.070, R * 0.035, 0.0], Color(1.0, 0.56, 0.18).lerp(Color(1, 0.84, 0.46), 0.5 * (k % 3)), {"sides": 5, "smooth": 3, "flatten": Vector2(1.0, 0.45)})
	f.use("arm_l", "glow", "+2")
	for k in 9:
		var a: float = TAU * k / 9.0
		var foot := Vector3(-s.ar * 0.5 + cos(a) * s.ar * 0.85, s.ar * 0.9, sin(a) * s.ar * 0.85)
		var h: float = s.ar * (3.6 + 2.2 * sin(k * 2.4))
		f.tube([foot, foot + Vector3(-0.06, h * 0.35, 0.05), foot + Vector3(0.03, h * 0.7, 0.10), foot + Vector3(-0.05, h, 0.20)], [s.ar * 0.24, s.ar * 0.34, s.ar * 0.17, 0.0], Color(1.0, 0.62, 0.22).lerp(Color(1, 0.86, 0.5), 0.5 * (k % 3)), {"sides": 5, "smooth": 3})
	# Stage 3: it catches fire.
	f.use("disc", "glow", "+3")
	for k in 18:
		var a := TAU * (k + 0.5) / 18.0
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		f.tube([d * R * 1.0, d * R * (1.45 + 0.1 * (k % 3)) + side * 0.09, d * R * (1.9 + 0.3 * (k % 2)) - side * 0.06], [0.055, 0.045, 0.0], Color(1, 0.9, 0.7), {"sides": 5})


static func _greatsword_sun(f: RefCounted, s: Dictionary, bronze: Color, gold: Color) -> void:
	var fist: float = s.fist
	var L: float = s.al * 1.35
	f.push(Transform3D(f.aim(GRIP) * Basis(Vector3.UP, PI * 0.5), Vector3.ZERO))
	f.use("hand_r", "metal")
	f.tube([Vector3(0, -fist * 2.0, 0), Vector3(0, L * 0.4, 0)], [fist * 0.2, fist * 0.2], bronze.darkened(0.4), {"ridge": 0.2, "smooth": 12})
	f.blob(Vector3(0, -fist * 2.1, 0), Vector3.ONE * fist * 0.34, gold, {"seg": 8, "rings": 5, "faceted": true})
	f.slab(Transform3D.IDENTITY.translated(Vector3(0, L * 0.36, 0)), Vector3(1.3, 0.35, 0.6) * fist, gold, 0.25)
	var rows := []
	for k in 13:
		var v := k / 12.0
		var bow := sin(v * PI) * fist * 2.2 - v * fist * 0.4
		var w := fist * (0.45 + 0.75 * sin(v * PI * 0.85)) * (1.0 if k < 12 else 0.01)
		rows.append([L * 0.36 + v * L * 0.75, bow - w * 0.6, bow + w * 0.6])
	f.blade(Transform3D.IDENTITY, rows, fist * 0.26, Color(0.40, 0.29, 0.17), Color(0.80, 0.66, 0.40))
	f.use("hand_r", "glow")
	var pts := []
	var rr := []
	for k in range(1, 12):
		var v := k / 12.0
		pts.append(Vector3(sin(v * PI) * fist * 2.2 - v * fist * 0.4, L * 0.36 + v * L * 0.75, 0))
		rr.append(fist * 0.15 * sin(v * PI) + 0.002)
	f.tube(pts, rr, Color.WHITE, {"sides": 4, "smooth": 1, "flatten": Vector2(1.0, 1.0)})
	f.pop()
