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
	f.crack = 0.5
	P.legs(f, s, bark, pale, {"rough": 0.14})
	P.arms(f, s, bark, pale, {"rough": 0.14, "palm": pale.darkened(0.2)})
	# The trunk is a cage of braided roots, not a solid chest.
	f.use("hips")
	f.blob(Vector3.ZERO, T * Vector3(0.8, 0.5, 0.8), bark, {"rough": 0.12})
	f.use("torso")
	f.crack = 0.35
	for k in 15:
		var a := TAU * k / 15.0
		var tw := 0.75 if k % 2 == 0 else -0.6
		var pts := []
		var rr := []
		for j in 6:
			var v := j / 5.0
			var b := a + tw * v
			var wide := 0.62 + 0.55 * sin(clampf(v * 1.15, 0, 1) * PI * 0.62)
			pts.append(Vector3(sin(b) * T.x * wide, T.y * (-0.05 + v * 1.75), cos(b) * T.z * wide * 0.95))
			rr.append(T.x * (0.15 - 0.03 * v) * f.rng.randf_range(0.8, 1.25))
		f.tube(pts, rr, bark.lerp(pale, f.rng.randf() * 0.5), {"sides": 6, "smooth": 2, "rough": 0.15})
	f.blob(_v(T, 0, 1.72, 0.12), T * Vector3(1.0, 0.3, 0.8), bark, {"rough": 0.14})
	P.heart(f, "torso", _v(T, 0, 1.0, -0.15), T.x * 0.34, Color(0.75, 1.0, 0.6), 12)
	# Bark plates hide the seed until stage 2.
	f.crack = 0.8
	f.use("torso", "body", "-2")
	for q: Array in [[-0.42, 1.62, 0.5, 0.1], [0.44, 1.58, 0.48, -0.15], [0.02, 1.2, 0.5, 0.05], [-0.36, 0.86, 0.4, -0.2], [0.4, 0.8, 0.38, 0.2]]:
		f.plate(Transform3D(f.face(Vector3(q[0] * 0.9, 0.05, -1)) * Basis(Vector3.BACK, q[3]), _v(T, q[0], q[1], -0.98)), T.x * q[2], T.y * 0.6, T.z * 0.2, pale.darkened(0.22), {"nick": 0.9, "taper": 0.7, "ridge": T.z * 0.1, "thick": T.x * 0.09, "rows": 5})
	f.crack = 0.0
	# Moss mantle, mushrooms, little standing stones on the shoulders.
	f.use("torso", "cloth")
	for e: Array in P.SIDES:
		f.cloth(Transform3D(f.face(Vector3(e[0] * 0.5, 0.3, 1)), _v(T, e[0] * 0.55, 1.85, 0.55)), T.x * 0.6, T.x * 0.75, T.y * 2.1, 6, moss, {"rows": 7, "curve": 0.1, "flare": T.z * 0.5, "ragged": 0.6})
		f.cloth(Transform3D(f.face(Vector3(e[0], 0.4, -0.4)), _v(T, e[0] * 0.85, 1.9, -0.2)), T.x * 0.4, T.x * 0.45, T.y * 1.1, 5, moss.lightened(0.08), {"rows": 5, "curve": 0.1, "flare": T.z * 0.3, "ragged": 0.7})
	for e: Array in P.SIDES:
		var key: String = "arm_" + e[1]
		f.use(key)
		var c := Vector3(e[0] * s.ar * 0.3, s.ar * 0.35, 0)
		f.blob(c, Vector3.ONE * s.ar * 1.9, moss.darkened(0.12), {"rough": 0.18, "seg": 14, "rings": 8})
		f.slab(Transform3D(Basis(Vector3.BACK, e[0] * -0.25), c + Vector3(e[0] * s.ar * 0.4, s.ar * 2.1, 0)), Vector3(0.11, 0.3 if e[0] < 0 else 0.22, 0.07), Color(0.48, 0.48, 0.45), 0.18, 0.25)
		f.slab(Transform3D(Basis(Vector3.BACK, e[0] * -0.5), c + Vector3(e[0] * s.ar * 1.3, s.ar * 1.65, -s.ar * 0.4)), Vector3(0.08, 0.17, 0.06), Color(0.42, 0.42, 0.40), 0.18, 0.25)
		f.use(key, "glow")
		f.slab(Transform3D(Basis(Vector3.BACK, e[0] * -0.25), c + Vector3(e[0] * s.ar * 0.4, s.ar * 2.15, -0.034)), Vector3(0.02, 0.15, 0.012), Color.WHITE)
		f.use(key, "body", "~")
		f.scatter(c, Vector3.ONE * s.ar * 1.9, 9, func(p: Vector3, n: Vector3, _i: int) -> void:
			var h: float = f.rng.randf_range(0.03, 0.075)
			f.tube([p, p + n * h * 0.5 + Vector3(0, h * 0.5, 0)], [h * 0.16, h * 0.13], Color(0.86, 0.80, 0.68), {"sides": 5, "smooth": 1})
			f.blob(p + n * h * 0.5 + Vector3(0, h * 0.6, 0), Vector3(h * 0.6, h * 0.3, h * 0.6), Color(0.72, 0.34, 0.22), {"seg": 7, "rings": 4}), 0.1)
		# Roots wind down the arms and let go at the wrist.
		f.use("elbow_" + e[1])
		for k in 5:
			var a := TAU * k / 5.0
			f.tube([Vector3(cos(a) * s.ar, 0, sin(a) * s.ar), Vector3(cos(a + 0.9) * s.ar * 1.35, -s.al * 0.22, sin(a + 0.9) * s.ar * 1.35), Vector3(cos(a + 1.7) * s.ar * 1.0, -s.al * 0.42, sin(a + 1.7) * s.ar), Vector3(cos(a + 2.0) * s.ar * 2.0, -s.al * 0.52, sin(a + 2.0) * s.ar * 2.0)], [0.03, 0.035, 0.024, 0.0], pale, {"sides": 5, "rough": 0.1})
		f.use("knee_" + e[1])
		for k in 5:
			var a := TAU * k / 5.0 + 0.3
			f.tube([Vector3(cos(a) * s.lr * 0.7, -s.ll * 0.28, sin(a) * s.lr * 0.7), Vector3(cos(a) * s.lr * 1.3, -s.ll * 0.5, sin(a) * s.lr * 1.3), Vector3(cos(a) * s.lr * 2.6, -s.ll * 0.5 - s.lr * 0.75, sin(a) * s.lr * 2.6)], [0.035, 0.045, 0.0], pale.darkened(0.15), {"sides": 5, "rough": 0.12})
	# The stag skull.
	var hr: float = s.hr
	f.use("head")
	f.push(P.unit(hr))
	f.tube([Vector3(0, 0.75, 0.35), Vector3(0, 0.75, -0.25), Vector3(0, 0.42, -0.95), Vector3(0, 0.08, -1.7), Vector3(0, -0.05, -1.95)], [0.5, 0.66, 0.46, 0.27, 0.18], bone, {"sides": 12, "smooth": 3, "flatten": Vector2(1.0, 0.82)})
	f.blob(Vector3(0, 0.6, 0.35), Vector3(0.75, 0.8, 0.6), bark, {"rough": 0.15})
	for e: Array in P.SIDES:
		var sx: float = e[0]
		f.tube([Vector3(sx * 0.35, 0.85, -0.75), Vector3(sx * 0.62, 0.78, -0.35), Vector3(sx * 0.6, 0.45, 0.0)], [0.1, 0.15, 0.1], bone.lightened(0.06))
		f.blob(Vector3(sx * 0.48, 0.6, -0.5), Vector3(0.18, 0.19, 0.2), P.DARK, {"seg": 9, "rings": 5})
		f.tube([Vector3(sx * 0.14, 0.28, -1.6), Vector3(sx * 0.16, 0.22, -1.3)], [0.07, 0.04], P.DARK, {"sides": 5})
		f.teeth(Vector3(sx * 0.2, -0.02, -1.0), 0.06, 0.55, 0.0, 0.1, 1, 0.05, 0.16, Vector3.DOWN, bone)
		# Roots grip the skull like fingers.
		for k in 3:
			f.tube([Vector3(sx * 0.5, 0.2 + k * 0.35, 0.5), Vector3(sx * 0.78, 0.35 + k * 0.3, -0.05), Vector3(sx * (0.55 - k * 0.12), 0.4 + k * 0.28, -0.5 - 0.12 * k)], [0.12, 0.1, 0.0], bark.lightened(0.05), {"sides": 5, "rough": 0.12})
		var tips: Array = []
		f.horn(Vector3(sx * 0.35, 1.2, 0.0), Vector3(sx * 0.9, 1.0, 0.35), 2.7, 0.17, Vector3(0, 0, sx), 1.0, pale.lightened(0.16), {"steps": 8, "ridge": 0.1, "tip": bone})
		for k in 5:
			var q := 0.5 + k * 0.42
			var at := Vector3(sx * (0.35 + q * 0.62), 1.2 + q * 0.75 + 0.1 * k, 0.1 + q * 0.12)
			tips.append_array(f.branch(at, Vector3(sx * 0.15, 1.0, -0.55 if k % 2 else 0.35), 0.85 - k * 0.07, 0.09, pale.lightened(0.12), 1, {"lift": 0.25, "tip": bone}))
		f.teeth(Vector3(0, 0.0, -1.25), 0.16, 0.6, sx * 0.3, sx * 1.4, 5, 0.05, 0.14, Vector3.DOWN, bone)
	f.pop()
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * 0.56, 0.6, -0.54) * hr, Vector3(0.1, 0.1, 0.1) * hr, Color.WHITE, {"seg": 8, "rings": 5})
	f.use("jaw")
	f.push(P.unit(hr))
	f.tube([Vector3(-0.4, 0.2, 0.0), Vector3(-0.22, -0.16, -0.8), Vector3(0, -0.22, -1.4), Vector3(0.22, -0.16, -0.8), Vector3(0.4, 0.2, 0.0)], [0.09, 0.1, 0.09, 0.1, 0.09], bone.darkened(0.08))
	for k in 7:
		f.tube([Vector3((k - 3) * 0.1, -0.2, -1.0 + absf(k - 3) * 0.12), Vector3((k - 3) * 0.13, -0.8, -1.0), Vector3((k - 3) * 0.08, -1.3 - 0.2 * (k % 3), -0.8)], [0.06, 0.045, 0.0], moss.lightened(0.05), {"sides": 4})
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
	var ice := Color(0.60, 0.80, 0.95)
	var fur := Color(0.80, 0.80, 0.82)
	var iron := Color(0.26, 0.28, 0.34)
	var gold := Color(0.62, 0.52, 0.32)
	f.crack = 0.45
	P.legs(f, s, skin.darkened(0.1), ice, {"rough": 0.07})
	P.arms(f, s, skin, ice, {"rough": 0.08, "bulk": 1.12})
	P.trunk(f, s, skin, skin.darkened(0.12), {"rough": 0.06})
	f.crack = 0.0
	# The window of ice in the chest, the king inside.
	f.use("torso")
	f.blob(_v(T, 0, 1.12, -0.72), T * Vector3(0.5, 0.52, 0.3), Color(0.07, 0.10, 0.17), {"seg": 14})
	f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5), _v(T, 0, 1.12, -0.88)).scaled_local(Vector3(T.x * 0.56, 1, T.y * 0.58)), 1.0, 0.06, ice.darkened(0.2), {"seg": 14, "sides": 5})
	f.push(Transform3D(Basis.IDENTITY, _v(T, 0, 0.82, -1.0)))
	var small := Color(0.62, 0.66, 0.72)
	f.tube([Vector3(0, 0.02, 0), Vector3(0, 0.1, 0.01), Vector3(0, 0.17, 0)], [0.05, 0.065, 0.03], iron)
	f.blob(Vector3(0, 0.215, -0.01), Vector3(0.035, 0.042, 0.037), small, {"seg": 8, "rings": 5})
	for e: Array in P.SIDES:
		f.tube([Vector3(e[0] * 0.06, 0.15, 0), Vector3(e[0] * 0.1, 0.07, -0.03), Vector3(e[0] * 0.06, 0.02, -0.06)], [0.022, 0.02, 0.016], iron, {"sides": 5})
		f.tube([Vector3(e[0] * 0.03, 0.02, 0), Vector3(e[0] * 0.05, 0.02, -0.08), Vector3(e[0] * 0.05, -0.08, -0.08)], [0.028, 0.026, 0.02], iron, {"sides": 5})
	f.pop()
	f.use("torso", "metal")
	f.teeth(_v(T, 0, 0.82, -1.0) + Vector3(0, 0.245, -0.01), 0.034, 0.036, -PI, PI * 0.8, 8, 0.009, 0.04, Vector3.UP, gold)
	f.use("torso", "eye")
	for e: Array in P.SIDES:
		f.blob(_v(T, 0, 0.82, -1.0) + Vector3(e[0] * 0.014, 0.222, -0.046), Vector3.ONE * 0.007, Color.WHITE, {"seg": 6, "rings": 4})
	# Ice shell over the window; gone at stage 2.
	f.use("torso", "crystal", "-2")
	for q: Array in [[-0.3, 1.5, 0.3], [0.28, 1.48, -0.25], [0.0, 1.15, 0.1], [-0.28, 0.95, -0.2], [0.3, 0.92, 0.3]]:
		f.plate(Transform3D(f.face(Vector3(q[0], 0.1, -1)) * Basis(Vector3.BACK, q[2]), _v(T, q[0], q[1], -1.08)), T.x * 0.4, T.y * 0.55, T.z * 0.2, ice, {"cols": 3, "rows": 2, "nick": 0.8, "ridge": T.z * 0.14, "thick": T.x * 0.08, "taper": 0.6})
	# Fur mantle: hundreds of tufts.
	f.use("torso")
	for ring_i in 6:
		for k in 34:
			var a: float = TAU * (k + 0.5 * (ring_i % 2) + f.rng.randf_range(-0.2, 0.2)) / 34.0
			var rr := 0.72 + ring_i * 0.115
			var p := _v(T, sin(a) * rr, 1.97 - ring_i * 0.12, cos(a) * rr * 1.05)
			if p.z < -T.z * 0.55 and absf(p.x) < T.x * 0.3:
				continue
			f.spike(p, Vector3(sin(a) * 0.9, -0.55 - ring_i * 0.15, cos(a) * 0.9), T.x * 0.085, T.x * f.rng.randf_range(0.34, 0.66), fur.darkened(0.12 + f.rng.randf() * 0.3), {"bend": Vector3(f.rng.randf_range(-0.04, 0.04), -T.x * 0.2, 0), "sides": 4, "tip": Color(0.90, 0.92, 0.96)})
	P.cape(f, s, Color(0.24, 0.30, 0.42), T.y * 3.0, {"ragged": 0.5})
	P.tassets(f, s, iron, gold, 7, 0.75)
	P.limb_plates(f, s, iron, gold)
	# Glaciers for shoulders; the right one shatters at stage 2, the left at 3.
	for e: Array in P.SIDES:
		f.use("arm_" + e[1], "crystal", "-2" if e[0] > 0 else "-3")
		for k in 8:
			var a := TAU * k / 8.0
			f.crystal(Vector3(e[0] * s.ar * 0.4 + cos(a) * s.ar * 0.8, s.ar * 0.5, sin(a) * s.ar * 0.9), Vector3(e[0] * 0.55 + cos(a) * 0.6, 1.0, sin(a) * 0.7), s.ar * 0.5, s.ar * f.rng.randf_range(1.7, 3.6), ice)
		f.use("arm_" + e[1], "crystal")
		for k in 4:
			f.crystal(Vector3(e[0] * s.ar * 0.5, s.ar * 0.2, (k - 1.5) * s.ar * 0.7), Vector3(e[0], 0.4, (k - 1.5) * 0.3), s.ar * 0.3, s.ar * 1.3, ice.darkened(0.15))
		f.use("hand_" + e[1], "crystal")
		for k in 4:
			f.crystal(Vector3((k - 1.5) * s.fist * 0.4, s.fist * 0.1, -s.fist * 0.4), Vector3((k - 1.5) * 0.25, 0.1, -1), s.fist * 0.18, s.fist * 0.85, ice)
		# Broken shackles.
		f.use("hand_" + e[1], "metal")
		f.ring(Transform3D(Basis.IDENTITY, Vector3(0, s.fist * 1.0, 0)), s.ar * 1.05, s.ar * 0.22, iron, {"seg": 12})
		P.pendant(f, "shackle_" + e[1], "hand_" + e[1], Vector3(0, s.fist * 0.9, s.ar * 1.0), 0.42, 0.034, iron, func() -> void: pass)
	# Head: an ice-bearded skull, the crown grown through the brow.
	P.skull(f, s, Color(0.72, 0.78, 0.86), {"fang": 0.3})
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("jaw", "crystal")
	for k in 11:
		var u := (k - 5) / 5.0
		f.crystal(Vector3(u * 0.55, -0.15 - 0.12 * (1.0 - absf(u)), -0.35 - 0.45 * (1.0 - absf(u))), Vector3(u * 0.25, -1, -0.2 + 0.1 * absf(u)), 0.14, 1.5 - absf(u) * 0.8 + 0.2 * (k % 2), ice, {"sides": 5})
	f.use("head", "metal")
	f.ring(Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 1.12, -0.1)), 0.86, 0.13, gold, {"seg": 20, "flatten": Vector2(0.6, 1.6)})
	for k in 9:
		var a := TAU * k / 9.0
		f.spike(Vector3(sin(a) * 0.86, 1.2, -0.1 - cos(a) * 0.86), Vector3(sin(a) * 0.3, 1, -cos(a) * 0.3), 0.15, 0.95 if k % 3 == 0 else 0.55, gold, {"sides": 4})
	f.use("head", "crystal")
	for e: Array in P.SIDES:
		f.horn(Vector3(e[0] * 0.6, 1.0, 0.1), Vector3(e[0], 0.35, 0.3), 2.2, 0.26, Vector3(0, 0, e[0]), 1.3, ice.darkened(0.2), {"tip": Color(0.95, 1, 1), "ridge": 0.2})
	f.use("head")
	for k in 16:
		var a := PI * 0.5 + PI * (k - 7.5) / 9.0
		f.spike(Vector3(cos(a) * 0.7, 0.75, 0.35 + absf(sin(a)) * 0.35), Vector3(cos(a) * 0.4, -0.8, 1.0), 0.16, 1.1, fur, {"bend": Vector3(0, -0.5, 0)})
	f.pop()
	# Stage 3: a halo of ice blades rises behind the throne in its chest.
	f.use("torso", "crystal", "+3")
	for k in 13:
		var a := -1.45 + 2.9 * k / 12.0
		f.crystal(_v(T, sin(a) * 0.55, 1.45, 0.75), Vector3(sin(a), cos(a) * 1.05 + 0.15, 0.35), T.x * 0.14, T.x * (2.2 if k % 2 == 0 else 1.4), ice.lightened(0.15))


# A suit of armour that outlived its king: there is nobody inside, only the
# cold fire that still gives orders. Seven keys of the keep circle it.
static func _hollow_king(f: RefCounted, s: Dictionary) -> void:
	var T: Vector3 = s.T
	var steel := Color(0.24, 0.27, 0.28)
	var tarnish := Color(0.36, 0.42, 0.35)
	var gold := Color(0.58, 0.47, 0.24)
	var bone := Color(0.62, 0.60, 0.50)
	var green := Color(0.14, 0.22, 0.17)
	# Bones only; light where the flesh was.
	P.ribcage(f, s, bone, 7)
	P.heart(f, "torso", _v(T, 0, 1.15, 0.0), T.x * 0.28, Color(0.8, 1.0, 0.95), 9)
	f.use("hips")
	f.blob(Vector3.ZERO, T * Vector3(0.6, 0.32, 0.6), bone.darkened(0.2), {"rough": 0.1})
	f.use("torso", "glow")
	for k in 4:
		f.tube([_v(T, 0.12 * (k - 1.5), 0.1, 0.15), _v(T, 0.3 * (k - 1.5), 0.5, -0.1), _v(T, 0.1 * (k - 1.5), 0.95, 0.0)], [0.0, T.x * 0.05, 0.0], Color(0.6, 1, 0.85), {"sides": 4})
	for e: Array in P.SIDES:
		for q: Array in [["arm_", s.al * 0.5, s.ar * 0.42], ["elbow_", s.al * 0.5, s.ar * 0.36], ["thigh_", s.ll * 0.5, s.lr * 0.5], ["knee_", s.ll * 0.5, s.lr * 0.42]]:
			f.use(q[0] + e[1])
			f.tube([Vector3.ZERO, Vector3(0, -q[1] * 0.15, 0), Vector3(0, -q[1] * 0.85, 0), Vector3(0, -q[1], 0)], [q[2] * 1.4, q[2] * 0.75, q[2] * 0.7, q[2] * 1.3], bone, {"sides": 7})
			f.use(q[0] + e[1], "glow")
			f.tube([Vector3(0, -q[1] * 0.1, q[2] * 0.4), Vector3(q[2] * 0.9, -q[1] * 0.5, 0), Vector3(0, -q[1] * 0.9, q[2] * 0.4)], [0.0, q[2] * 0.2, 0.0], Color(0.6, 1, 0.85), {"sides": 4})
		f.use("knee_" + e[1], "metal")
		for k in 4:
			f.plate(Transform3D(f.face(Vector3(0, 1.0 - k * 0.1, -0.9)), Vector3(0, -s.ll * 0.5 + s.lr * (0.35 - k * 0.12), -s.lr * (0.1 + k * 0.55))), s.lr * (1.0 - k * 0.12), s.lr * 0.85, s.lr * 0.35, steel.darkened(0.04 * k), {"cols": 4, "rows": 2, "trim": gold})
		P.hand(f, e[1], e[0], s.fist, bone, bone.darkened(0.3), "fist" if e[0] > 0 else "claw")
		f.use("hand_" + e[1], "metal")
		f.plate(Transform3D(f.face(Vector3(e[0], 0.4, 0)), Vector3(e[0] * s.fist * 0.45, s.fist * 1.05, 0)), s.fist * 0.8, s.fist * 1.1, s.fist * 0.3, steel, {"trim": gold, "point": s.fist * 0.3})
		P.pauldron(f, e, s.ar * 2.5, 4, steel, gold, "metal", "-3" if e[0] < 0 else "", {"nick": 0.3})
	# A lion's mouth on the standing shoulder.
	f.use("arm_r", "metal")
	f.push(Transform3D(f.face(Vector3(1, 0.55, -0.35)) * Basis.from_scale(Vector3.ONE * s.ar * 1.3), Vector3(s.ar * 1.9, s.ar * 1.5, -s.ar * 0.4)))
	f.blob(Vector3.ZERO, Vector3(0.8, 0.75, 0.6), gold, {"rough": 0.08})
	f.blob(Vector3(0, -0.2, 0.5), Vector3(0.4, 0.3, 0.3), gold.lightened(0.08), {"seg": 8, "rings": 5})
	for k in 11:
		var a := TAU * k / 11.0
		f.spike(Vector3(cos(a) * 0.7, sin(a) * 0.65, -0.1), Vector3(cos(a), sin(a), 0.25), 0.22, 0.7, gold.darkened(0.15), {"bend": Vector3(0, -0.12, 0)})
	f.pop()
	P.limb_plates(f, s, steel, gold)
	P.breastplate(f, s, steel, gold, "-2", {"nick": 0.5})
	P.backplate(f, s, steel.darkened(0.1), gold)
	P.gorget(f, s, steel, gold)
	P.tassets(f, s, tarnish.darkened(0.25), gold, 8, 0.8)
	f.use("hips", "metal")
	f.ring(Transform3D(Basis.IDENTITY, Vector3(0, T.y * 0.18, 0)).scaled_local(Vector3(T.x * 0.82, 1, T.z * 0.9)), 1.0, 0.028, gold, {"seg": 18})
	P.cape(f, s, green, T.y * 4.4, {"wide": 1.35, "ragged": 0.6})
	f.pivot("tabard", "hips", Vector3(0, T.y * 0.15, -T.z * 0.95), Vector3.ZERO, "swing", {"stiff": 24.0, "gain": 0.04})
	f.use("tabard", "cloth")
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.42, T.x * 0.5, s.ll * 0.95, 4, green.lightened(0.08), {"rows": 8, "ragged": 0.5})
	# Helm: a tall crowned great helm, open and empty.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head", "glow")
	f.blob(Vector3(0, 0.5, -0.1), Vector3(0.48, 0.6, 0.5), Color(0.7, 1, 0.9), {"rough": 0.15})
	for k in 5:
		f.tube([Vector3((k - 2) * 0.18, 0.9, 0.1), Vector3((k - 2) * 0.3, 1.5, 0.3), Vector3((k - 2) * 0.22, 2.1 + 0.3 * (k % 2), 0.6)], [0.16, 0.1, 0.0], Color(0.6, 1, 0.85), {"sides": 5})
	f.use("head", "metal")
	for k in 9:
		# Vertical staves leave a T-shaped gap at the front.
		var a := PI + (k - 4) * 0.62
		var d := Vector3(sin(a), 0, -cos(a))
		f.plate(Transform3D(f.face(d), Vector3(0, 1.15, -0.05) + d * 0.72), 0.32, 1.35, 0.12, steel, {"cols": 3, "rows": 3, "taper": 0.9, "trim": gold})
	for e: Array in P.SIDES:
		f.plate(Transform3D(f.face(Vector3(e[0] * 0.6, -0.05, -1)), Vector3(e[0] * 0.43, 0.42, -0.82)), 0.28, 0.75, 0.1, steel.lightened(0.04), {"cols": 3, "rows": 3, "taper": 0.5, "trim": gold, "point": 0.2})
	f.plate(Transform3D(f.face(Vector3(0, 0.2, -1)), Vector3(0, 1.2, -0.75)), 0.7, 0.5, 0.2, steel, {"cols": 6, "trim": gold, "point": 0.35, "ridge": 0.12})
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * 0.27, 0.58, -0.78), Vector3(0.13, 0.06, 0.06), Color.WHITE, {"seg": 8, "rings": 5})
	# Crown of seven towers, one of them broken off.
	f.use("head", "metal")
	f.ring(Transform3D(Basis.IDENTITY, Vector3(0, 1.2, -0.05)), 0.8, 0.12, gold, {"seg": 21, "flatten": Vector2(0.6, 1.5)})
	for k in 7:
		var a := TAU * k / 7.0
		var d := Vector3(sin(a), 0, -cos(a))
		var h := 1.15 if k != 2 else 0.35
		f.slab(Transform3D(f.face(d), Vector3(0, 1.25 + h * 0.4, -0.05) + d * 0.84), Vector3(0.26, h * 0.8, 0.16), gold, 0.15, 0.06)
		if k != 2:
			f.spike(Vector3(0, 1.25 + h * 0.8, -0.05) + d * 0.84, Vector3(d.x * 0.15, 1, d.z * 0.15), 0.17, 0.5, gold.lightened(0.1), {"sides": 4})
			f.use("head", "glow", "~")
			f.slab(Transform3D(f.face(d), Vector3(0, 1.25 + h * 0.45, -0.05) + d * 0.93), Vector3(0.07, 0.28, 0.03), Color.WHITE)
			f.use("head", "metal")
	f.pop()
	# The greatsword: a grave marker with a split fuller.
	_greatsword(f, s, s.al * 1.4, 0.95, Color(0.40, 0.45, 0.45), Color(0.72, 0.80, 0.76), gold, true)
	# Seven keys.
	f.pivot("keys", "torso", _v(T, 0, 0.95, 0), Vector3(0.12, 0, 0.1), "orbit", {"speed": 0.5, "bob": 0.03})
	f.use("keys", "metal")
	for k in 7:
		var a := TAU * k / 7.0
		f.push(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.25), Vector3(cos(a), 0.12 * sin(a * 3.0), sin(a)) * T.x * 2.7))
		f.ring(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.09, 0)), 0.035, 0.009, gold, {"seg": 9, "sides": 4})
		f.tube([Vector3(0, 0.055, 0), Vector3(0, -0.1, 0)], [0.009, 0.009], gold, {"sides": 5, "smooth": 1})
		f.slab(Transform3D(Basis.IDENTITY, Vector3(0, -0.08, 0.022)), Vector3(0.011, 0.018, 0.04), gold)
		f.slab(Transform3D(Basis.IDENTITY, Vector3(0, -0.05, 0.017)), Vector3(0.011, 0.014, 0.03), gold)
		f.pop()
	# Stage 3: the fire grows hands of its own.
	for e: Array in P.SIDES:
		var key: String = "ghost_" + e[1]
		f.pivot(key, "torso", _v(T, e[0] * 0.5, 1.5, 0.6), Vector3(0, 0, e[0] * 0.3), "limb", {"phase": 3, "open": Vector3(-0.35, 0, e[0] * 1.05), "wave": 0.16, "tele": Vector3(0.9, 0, 0), "grow": true})
		f.use(key, "glow")
		f.tube([Vector3.ZERO, Vector3(0, 0.45, 0.12), Vector3(0, 0.78, -0.12)], [0.03, 0.055, 0.035], Color(0.6, 1, 0.85), {"sides": 6, "rough": 0.1})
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
	var red := Color(0.40, 0.07, 0.07)
	var brass := Color(0.50, 0.31, 0.15)
	var char_c := Color(0.16, 0.11, 0.10)
	f.crack = 0.75
	P.legs(f, s, char_c, black, {"rough": 0.05})
	P.arms(f, s, char_c, black, {"rough": 0.05, "grip_r": "fist"})
	P.trunk(f, s, char_c, char_c, {"slim": 0.88})
	P.heart(f, "torso", _v(T, 0, 1.12, -0.75), T.x * 0.22, Color(1, 0.85, 0.6), 8)
	f.crack = 0.55
	P.breastplate(f, s, black, brass, "-2", {"nick": 0.2})
	P.backplate(f, s, black, brass)
	P.gorget(f, s, black, brass)
	P.limb_plates(f, s, black, brass)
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
	P.cape(f, s, red, T.y * 4.2, {"wide": 1.2, "ragged": 0.55})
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
		f.horn(Vector3(e[0] * 0.6, 1.05, 0.0), Vector3(e[0], 0.5, 0.25), 2.3 if e[0] > 0 else 1.1, 0.27, Vector3(-0.5, 0, e[0]), 1.35, Color(0.2, 0.14, 0.12), {"tip": Color(0.75, 0.3, 0.1), "ridge": 0.16})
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
	for k in 10:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var j: float = k / 2
		var key := "sword%d" % k
		f.pivot(key, "torso", _v(T, sx * (0.14 + 0.1 * j), 1.45 - 0.16 * j, 0.95), Vector3(0.35 + 0.05 * j, 0, sx * -(0.12 + 0.12 * j)), "limb", {"phase": 3, "open": Vector3(0.3, 0, sx * -(0.45 + 0.36 * j)), "wave": 0.03, "tele": Vector3(-0.35, 0, 0)})
		f.use(key, "metal")
		var ln: float = [0.95, 1.1, 1.02, 0.86, 0.7][int(j)]
		var ww: float = [0.04, 0.05, 0.034, 0.045, 0.038][int(j)]
		# Point in, hilt out.
		f.blade(Transform3D.IDENTITY, [[0.0, -ww, ww], [ln * 0.8, -ww * 1.1, ww * 1.1]], 0.02, Color(0.34, 0.31, 0.31).darkened(0.08 * j), Color(0.62, 0.5, 0.42))
		f.slab(Transform3D(Basis.IDENTITY, Vector3(0, ln * 0.8, 0)), Vector3(ww * 6.0, 0.035, 0.045), [brass, black.lightened(0.1), Color(0.45, 0.42, 0.4)][k % 3], 0.2)
		f.tube([Vector3(0, ln * 0.8, 0), Vector3(0, ln, 0)], [0.016, 0.016], red.darkened(0.2), {"ridge": 0.25, "smooth": 6, "sides": 6})
		f.blob(Vector3(0, ln + 0.02, 0), Vector3.ONE * 0.03, brass, {"seg": 7, "rings": 5})
		f.use(key, "glow")
		f.blade(Transform3D(Basis.IDENTITY, Vector3.ZERO), [[0.0, -ww * 0.25, ww * 0.25], [ln * 0.55, -0.001, 0.001]], 0.026, Color.WHITE, Color.WHITE)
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
	var stone := Color(0.52, 0.49, 0.56)
	var dark := Color(0.30, 0.27, 0.36)
	var lead := Color(0.20, 0.18, 0.24)
	var glass := [Color(0.62, 0.42, 1.0), Color(0.35, 0.62, 1.0), Color(1.0, 0.50, 0.78), Color(0.45, 0.95, 0.85), Color(1.0, 0.80, 0.42)]
	f.crack = 0.65
	# Masonry limbs: stacked drums with mortar gaps of light.
	for e: Array in P.SIDES:
		for q: Array in [["arm_", s.al * 0.5, s.ar], ["elbow_", s.al * 0.5, s.ar * 1.12], ["thigh_", s.ll * 0.5, s.lr], ["knee_", s.ll * 0.5, s.lr * 1.05]]:
			for k in 3:
				f.use(q[0] + e[1])
				f.slab(Transform3D(Basis(Vector3.UP, f.rng.randf_range(-0.35, 0.35)), Vector3(0, -q[1] * (0.17 + k * 0.33), 0)), Vector3(q[2] * 1.85, q[1] * 0.29, q[2] * 1.85) * f.rng.randf_range(0.92, 1.1), stone.darkened(f.rng.randf() * 0.18), 0.2, 0.12)
			f.use(q[0] + e[1], "glow")
			f.tube([Vector3.ZERO, Vector3(0, -q[1], 0)], [q[2] * 0.62, q[2] * 0.62], Color(0.85, 0.75, 1), {"sides": 8, "smooth": 1})
		f.use("knee_" + e[1])
		f.slab(Transform3D(Basis.IDENTITY, Vector3(0, -s.ll * 0.5 - s.lr * 0.3, -s.lr * 0.35)), Vector3(s.lr * 2.3, s.lr * 0.95, s.lr * 3.0), dark, 0.25, 0.1)
		f.use("hand_" + e[1])
		f.slab(Transform3D.IDENTITY, Vector3(1.5, 1.35, 1.5) * s.fist, stone, 0.22, 0.1)
		for k in 4:
			f.slab(Transform3D(Basis(Vector3.RIGHT, 0.35), Vector3((k - 1.5) * s.fist * 0.38, -s.fist * 0.55, -s.fist * 0.72)), Vector3(0.33, 0.85, 0.45) * s.fist, dark.lightened(0.05 * (k % 2)), 0.25, 0.1)
		f.use("hand_" + e[1], "crystal")
		for k in 3:
			f.crystal(Vector3((k - 1) * s.fist * 0.45, s.fist * 0.3, s.fist * 0.5), Vector3((k - 1) * 0.3, 0.5, 1), s.fist * 0.22, s.fist * 1.1, glass[(k + (2 if e[0] > 0 else 0)) % 5])
	f.use("hips")
	f.slab(Transform3D.IDENTITY, T * Vector3(1.6, 0.75, 1.5), dark, 0.22, 0.08)
	# The body: two pillars, an arch, and the window between them.
	f.use("torso")
	for e: Array in P.SIDES:
		for k in 4:
			f.slab(Transform3D(Basis(Vector3.UP, f.rng.randf_range(-0.12, 0.12)), _v(T, e[0] * (0.78 + 0.06 * k), 0.25 + k * 0.4, 0)), Vector3(T.x * 0.62, T.y * 0.38, T.z * 1.7), stone.darkened(f.rng.randf() * 0.16), 0.16, 0.08)
	f.slab(Transform3D.IDENTITY.translated(_v(T, 0, 0.2, 0.15)), T * Vector3(1.1, 0.5, 1.4), dark, 0.2, 0.06)
	f.slab(Transform3D.IDENTITY.translated(_v(T, 0, 1.1, 0.75)), T * Vector3(1.3, 1.6, 0.5), dark, 0.2, 0.06)
	for k in 9:
		var a := PI * (k + 0.5) / 9.0
		f.slab(Transform3D(Basis(Vector3.BACK, a - PI * 0.5), _v(T, cos(a) * 0.85, 1.3 + sin(a) * 0.62, -0.35)), Vector3(T.x * 0.3, T.y * 0.3, T.z * 1.1), stone.lightened(0.05 * (k % 2)), 0.18, 0.06)
	f.crack = 0.0
	# Rose window.
	f.push(Transform3D(f.face(Vector3(0, 0, -1)), _v(T, 0, 1.2, -0.62)))
	var R := T.x * 0.62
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
	# Shutters of stone tracery; gone at stage 2.
	f.use("torso", "body", "-2")
	for e: Array in P.SIDES:
		for k in 3:
			f.slab(Transform3D(Basis(Vector3.UP, e[0] * 0.25) * Basis(Vector3.BACK, e[0] * 0.08), _v(T, e[0] * (0.25 + 0.2 * (k % 2)), 0.72 + k * 0.42, -1.02)), Vector3(T.x * 0.44, T.y * 0.38, T.z * 0.22), stone.darkened(0.08 * k), 0.2, 0.12)
	# Buttresses, pinnacles and gargoyle spouts on the shoulders.
	for e: Array in P.SIDES:
		f.use("arm_" + e[1])
		f.crack = 0.5
		f.slab(Transform3D(Basis(Vector3.BACK, e[0] * -0.12), Vector3(e[0] * s.ar * 0.25, s.ar * 0.45, 0)), Vector3(3.3, 1.9, 3.1) * s.ar, stone, 0.2, 0.08)
		f.slab(Transform3D(Basis(Vector3.BACK, e[0] * -0.12), Vector3(e[0] * s.ar * 0.3, s.ar * 1.55, 0)), Vector3(2.5, 0.5, 2.4) * s.ar, dark, 0.3, 0.04)
		f.crack = 0.0
		f.use("arm_" + e[1], "body", "-3")
		for q: Array in [[0.0, 0.0, 1.0], [0.9, 0.8, 0.6], [0.9, -0.8, 0.6], [-0.7, 0.8, 0.5], [-0.7, -0.8, 0.5]]:
			var at := Vector3(e[0] * s.ar * (0.3 + q[0]), s.ar * 1.8, q[1] * s.ar)
			f.slab(Transform3D(Basis.IDENTITY, at + Vector3(0, q[2] * s.ar * 0.7, 0)), Vector3(0.5, 1.5 * q[2], 0.5) * s.ar, stone.lightened(0.05), 0.15)
			f.spike(at + Vector3(0, q[2] * s.ar * 1.4, 0), Vector3.UP, s.ar * 0.42, s.ar * 1.9 * q[2], dark, {"sides": 4})
			for k in 3:
				f.spike(at + Vector3(0, s.ar * q[2] * (1.6 + k * 0.45), 0), Vector3(1 if k % 2 else -1, 0.5, 0.3), s.ar * 0.09, s.ar * 0.3, stone)
		f.use("arm_" + e[1], "crystal")
		f.crystal(Vector3(e[0] * s.ar * 1.6, s.ar * 0.9, 0), Vector3(e[0], 0.7, 0), s.ar * 0.55, s.ar * 2.2, glass[0 if e[0] < 0 else 2])
		f.crystal(Vector3(e[0] * s.ar * 1.5, s.ar * 0.5, s.ar * 0.8), Vector3(e[0], 0.3, 0.6), s.ar * 0.4, s.ar * 1.6, glass[1 if e[0] < 0 else 3])
	# Head: a bell-cote with a prism where the bell was.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head")
	f.slab(Transform3D.IDENTITY.translated(Vector3(0, -0.1, 0)), Vector3(1.7, 0.4, 1.5), dark, 0.25)
	for e: Array in P.SIDES:
		f.slab(Transform3D.IDENTITY.translated(Vector3(e[0] * 0.72, 0.6, 0)), Vector3(0.3, 1.1, 1.1), stone, 0.18, 0.05)
	f.slab(Transform3D.IDENTITY.translated(Vector3(0, 0.55, 0.5)), Vector3(1.3, 1.1, 0.25), dark, 0.18)
	for e: Array in P.SIDES:
		f.slab(Transform3D(Basis(Vector3.BACK, e[0] * -0.75), Vector3(e[0] * 0.48, 1.45, 0)), Vector3(1.4, 0.2, 1.5), dark, 0.25)
	f.spike(Vector3(0, 1.8, 0), Vector3.UP, 0.25, 1.4, stone, {"sides": 4})
	f.use("head", "crystal")
	f.crystal(Vector3(0, 0.1, -0.15), Vector3.UP, 0.42, 1.1, glass[0])
	f.use("head", "eye")
	f.blob(Vector3(0, 0.6, -0.56), Vector3(0.3, 0.13, 0.08), Color.WHITE, {"seg": 10, "rings": 6})
	f.use("jaw")
	f.slab(Transform3D.IDENTITY.translated(Vector3(0, -0.1, -0.35)), Vector3(1.3, 0.3, 0.6), stone, 0.25)
	f.pop()
	# Shards of the missing windows circle it, two rings against each other.
	for q: Array in [["shards", 0.55, 9, 2.35, 0.9], ["shards2", -0.35, 7, 2.9, 1.7]]:
		f.pivot(q[0], "torso", _v(T, 0, q[4], 0), Vector3(0.1, 0, 0.08), "orbit", {"speed": q[1], "bob": 0.05})
		f.use(q[0], "crystal")
		for k in int(q[2]):
			var a := TAU * k / float(q[2])
			f.push(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0.18 * sin(a * 2.0), sin(a)) * T.x * float(q[3])))
			var h: float = f.rng.randf_range(0.09, 0.2)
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
	var slag := Color(0.17, 0.145, 0.14)
	var iron := Color(0.27, 0.25, 0.25)
	var rust := Color(0.42, 0.24, 0.15)
	var hot := Color(1, 0.8, 0.55)
	f.crack = 0.75
	P.legs(f, s, slag, iron, {"rough": 0.12})
	P.arms(f, s, slag, iron, {"rough": 0.12, "bulk": 1.25, "grip_r": "fist"})
	P.trunk(f, s, slag, slag.lightened(0.04), {"rough": 0.09, "slim": 1.05})
	f.use("torso", "body")
	f.scatter(_v(T, 0, 1.2, 0.1), T * Vector3(1.1, 0.95, 1.0), 22, func(p: Vector3, n: Vector3, _i: int) -> void:
		f.slab(Transform3D(f.aim(n) * Basis(Vector3.UP, f.rng.randf() * 3.0), p), Vector3(f.rng.randf_range(0.12, 0.24), 0.08, f.rng.randf_range(0.1, 0.2)), slag.lightened(f.rng.randf() * 0.07), 0.25, 0.4), -0.5, 0.95)
	f.crack = 0.0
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
		f.slab(Transform3D.IDENTITY, Vector3(1.5, 0.8, 1.3) * s.ar, iron, 0.2)
		f.slab(Transform3D.IDENTITY.translated(Vector3(0, s.ar * 0.75, 0)), Vector3(2.9, 0.85, 1.9) * s.ar, iron.lightened(0.05), 0.15, 0.03)
		f.spike(Vector3(s.ar * 1.35, s.ar * 0.85, 0), Vector3(1, 0.12, 0), s.ar * 0.62, s.ar * 1.7, iron.lightened(0.1), {"sides": 8})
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
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.75, T.x * 0.8, s.ll * 0.85, 5, Color(0.25, 0.15, 0.10), {"rows": 6, "ragged": 0.3, "curve": T.z * 0.5})
	# Head: a welder's mask bolted on, horns behind it.
	var hr: float = s.hr
	f.push(P.unit(hr))
	f.use("head")
	f.crack = 0.9
	f.blob(Vector3(0, 0.6, 0.0), Vector3(0.95, 0.95, 0.95), slag, {"rough": 0.1})
	f.crack = 0.0
	for e: Array in P.SIDES:
		f.horn(Vector3(e[0] * 0.7, 0.95, 0.1), Vector3(e[0], 0.4, 0.2), 2.6, 0.32, Vector3(-0.6, 0.2, e[0]), 1.6, Color(0.24, 0.20, 0.19), {"tip": Color(0.95, 0.45, 0.15), "ridge": 0.18})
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
	f.slab(Transform3D.IDENTITY.translated(Vector3(0, L, 0)), Vector3(2.0, 1.9, 1.9) * fist, iron, 0.12, 0.03)
	for e: Array in P.SIDES:
		f.slab(Transform3D.IDENTITY.translated(Vector3(e[0] * fist * 1.35, L, 0)), Vector3(0.9, 2.3, 2.3) * fist, iron.lightened(0.06), 0.16, 0.04)
		f.slab(Transform3D.IDENTITY.translated(Vector3(e[0] * fist * 1.0, L, 0)), Vector3(0.24, 2.0, 2.05) * fist, rust, 0.2)
	f.spike(Vector3(0, L + fist * 0.9, 0), Vector3.UP, fist * 0.5, fist * 1.3, iron, {"sides": 4})
	f.chain(Vector3(fist * 0.5, 0, 0), Vector3(fist * 0.35, L * 0.75, 0), -0.05, 0.04, iron.darkened(0.2))
	f.use("hand_r", "glow")
	for e: Array in P.SIDES:
		for k in 3:
			f.slab(Transform3D(Basis(Vector3.BACK, 0.5 * (k - 1)), Vector3(0, L + (k - 1) * fist * 0.5, e[0] * fist * 0.96)), Vector3(0.9, 0.12, 0.06) * fist, hot)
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
	var bronze := Color(0.56, 0.38, 0.18)
	var gold := Color(0.86, 0.65, 0.28)
	var cloth_c := Color(0.66, 0.30, 0.12)
	P.legs(f, s, wrap.darkened(0.15), bronze, {"rough": 0.04})
	P.trunk(f, s, wrap, wrap.darkened(0.15), {"slim": 0.85})
	# Bandage turns on the living side, bare char with fire under it on the other.
	for e: Array in P.SIDES:
		var burnt: bool = e[0] < 0
		f.crack = 1.0 if burnt else 0.0
		var c := ash if burnt else wrap
		f.use("arm_" + e[1])
		f.blob(Vector3(0, -s.ar * 0.1, 0), Vector3(1.4, 1.5, 1.35) * s.ar, c, {"rough": 0.06})
		f.tube([Vector3.ZERO, Vector3(0, -s.al * 0.22, -s.ar * 0.2), Vector3(0, -s.al * 0.5, 0)], [s.ar * 1.2, s.ar * 1.25, s.ar * 0.8], c, {"rough": 0.06, "sides": 9, "smooth": 3})
		f.use("elbow_" + e[1])
		f.tube([Vector3.ZERO, Vector3(0, -s.al * 0.16, 0), Vector3(0, -s.al * 0.5, 0)], [s.ar * 0.85, s.ar * 1.15, s.ar * 0.68], c, {"rough": 0.06, "sides": 9, "smooth": 3})
		if not burnt:
			for k in 8:
				f.ring(Transform3D(Basis(Vector3.BACK, f.rng.randf_range(-0.35, 0.35)), Vector3(0, -s.al * (0.04 + k * 0.055), 0)), s.ar * (1.12 - 0.05 * k), s.ar * 0.12, wrap.darkened(0.12 * (k % 2)), {"seg": 11, "sides": 4, "flatten": Vector2(0.6, 1.9)})
		P.hand(f, e[1], e[0], s.fist, c, ash if burnt else bronze, "fist" if e[0] > 0 else "claw")
		f.use("thigh_" + e[1])
		for k in 5:
			f.ring(Transform3D(Basis(Vector3.BACK, f.rng.randf_range(-0.25, 0.25)), Vector3(0, -s.ll * (0.12 + k * 0.08), -s.lr * 0.1)), s.lr * (1.42 - 0.07 * k), s.lr * 0.1, wrap.darkened(0.2 + 0.1 * (k % 2)), {"seg": 11, "sides": 4, "flatten": Vector2(0.6, 1.9)})
	f.crack = 0.0
	P.limb_plates(f, s, bronze, gold)
	f.crack = 0.3
	P.breastplate(f, s, bronze, gold, "-3", {"nick": 0.15})
	f.crack = 0.0
	P.gorget(f, s, bronze, gold)
	# A sun in relief on the breastplate.
	f.use("torso", "metal", "-3")
	f.push(Transform3D(f.face(Vector3(0, 0.1, -1)), _v(T, 0, 1.3, -1.28)))
	f.blob(Vector3.ZERO, Vector3(0.075, 0.075, 0.03), gold, {"seg": 12, "rings": 6})
	for k in 12:
		var a := TAU * k / 12.0
		f.spike(Vector3(cos(a), sin(a), 0) * 0.08, Vector3(cos(a), sin(a), 0), 0.02, 0.11 if k % 2 == 0 else 0.07, gold, {"sides": 4})
	f.pop()
	P.heart(f, "torso", _v(T, 0, 1.2, -0.7), T.x * 0.24, Color(1, 0.95, 0.75), 8)
	# Scale skirt, sash, sun-bleached cape.
	P.tassets(f, s, bronze, gold, 9, 0.6)
	f.use("hips", "metal")
	for row in 2:
		for k in 18:
			var a := TAU * (k + 0.5 * row) / 18.0
			var d := Vector3(sin(a), 0, -cos(a))
			f.plate(Transform3D(f.face(d + Vector3(0, 0.2, 0)), Vector3(d.x * T.x * 0.84, T.y * (0.3 - row * 0.14), d.z * T.z * 0.92)), T.x * 0.15, T.y * 0.22, T.x * 0.04, gold.darkened(0.15 * row), {"cols": 2, "rows": 2, "point": T.y * 0.06, "taper": 0.8})
	P.cape(f, s, cloth_c, T.y * 4.0, {"wide": 1.25, "ragged": 0.5})
	f.pivot("tabard", "hips", Vector3(0, T.y * 0.15, -T.z * 1.0), Vector3.ZERO, "swing", {"stiff": 24.0, "gain": 0.04})
	f.use("tabard", "cloth")
	f.cloth(Transform3D(f.face(Vector3(0, 0, -1)), Vector3.ZERO), T.x * 0.4, T.x * 0.48, s.ll * 0.95, 4, cloth_c.lightened(0.1), {"rows": 8, "ragged": 0.4})
	P.pauldron(f, P.SIDES[1], s.ar * 2.5, 4, bronze, gold, "metal", "", {"point": 0.3})
	f.use("arm_r", "metal")
	for k in 5:
		var a := 0.2 + k * 0.32
		f.spike(Vector3(sin(a) * s.ar * 2.3, cos(a) * s.ar * 2.3 + s.ar * 0.2, 0), Vector3(sin(a), cos(a), 0), s.ar * 0.3, s.ar * 1.5, gold, {"sides": 4})
	# The half mask: gold on one side, burnt skull on the other.
	P.skull(f, s, ash.lightened(0.1), {"tooth": Color(0.8, 0.74, 0.6)})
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
	for k in 9:
		var a := (k - 4) * 0.4
		f.blade(Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.1), Vector3(sin(a) * 0.86, 1.15, -0.08 - cos(a) * 0.86)), [[0.0, -0.13, 0.13], [0.3, -0.1, 0.1], [1.3 - absf(k - 4) * 0.16, -0.005, 0.005]], 0.09, gold, gold.lightened(0.25))
	f.pop()
	_greatsword_sun(f, s, bronze, gold)
	# The sun disc, turning slowly behind him.
	f.pivot("disc_mount", "torso", _v(T, 0, 1.95, 1.15), Vector3(PI * 0.5, 0, 0), "fixed")
	f.pivot("disc", "disc_mount", Vector3.ZERO, Vector3.ZERO, "orbit", {"speed": 0.22})
	f.use("disc", "metal")
	var R := T.x * 1.35
	for rr: float in [0.45, 0.72, 1.0]:
		f.ring(Transform3D.IDENTITY, R * rr, R * (0.05 if rr < 1.0 else 0.075), gold if rr != 0.72 else bronze, {"seg": 32, "sides": 6, "flatten": Vector2(1.3, 0.8)})
	for k in 16:
		var a := TAU * k / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		f.tube([d * R * 0.45, d * R], [0.012, 0.016], bronze, {"sides": 5, "smooth": 1})
		f.push(Transform3D(Basis(Vector3.UP.cross(d), Vector3.UP, d).orthonormalized() * Basis(Vector3.RIGHT, PI * 0.5), d * R))
		f.blade(Transform3D.IDENTITY, [[0.0, -0.035, 0.035], [0.08, -0.045, 0.045], [0.36 if k % 2 == 0 else 0.2, -0.001, 0.001]], 0.03, gold, gold.lightened(0.25))
		f.pop()
	f.use("disc", "glow")
	f.ring(Transform3D.IDENTITY, R * 0.58, R * 0.025, Color.WHITE, {"seg": 32, "sides": 4})
	# Stage 3: the disc catches fire.
	f.use("disc", "glow", "+3")
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-d.z, 0, d.x)
		f.tube([d * R * 1.0, d * R * 1.3 + side * 0.07, d * R * 1.62 - side * 0.05], [0.04, 0.03, 0.0], Color(1, 0.9, 0.7), {"sides": 5})
	f.blob(Vector3.ZERO, Vector3(R * 0.4, 0.04, R * 0.4), Color(1, 0.9, 0.7), {"seg": 16, "rings": 5})


## A khopesh: the blade hooks forward like a sickle.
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
	f.blade(Transform3D.IDENTITY, rows, fist * 0.26, Color(0.72, 0.56, 0.30), Color(0.98, 0.86, 0.58))
	f.use("hand_r", "glow")
	var pts := []
	var rr := []
	for k in range(1, 12):
		var v := k / 12.0
		pts.append(Vector3(sin(v * PI) * fist * 2.2 - v * fist * 0.4, L * 0.36 + v * L * 0.75, 0))
		rr.append(fist * 0.15 * sin(v * PI) + 0.002)
	f.tube(pts, rr, Color.WHITE, {"sides": 4, "smooth": 1, "flatten": Vector2(1.0, 1.0)})
	f.pop()
