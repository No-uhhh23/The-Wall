extends RefCounted
## Bodies of the bosses that are not two-legged: the drake, the boar, the two
## wyrms and the Bog Mother. Same rules as boss_look_lords.gd.

const P := preload("res://scripts/bosses/boss_look_parts.gd")
const RECIPES := {"ashmaw": 1, "old_gnasher": 1, "sandmaw": 1, "rimecoil": 1, "bog_mother": 1}


static func build(boss: String, f: RefCounted, shape: Dictionary) -> void:
	match boss:
		"ashmaw": _ashmaw(f, _quad(shape))
		"old_gnasher": _old_gnasher(f, _quad(shape))
		"sandmaw": _sandmaw(f, _worm(shape))
		"rimecoil": _rimecoil(f, _worm(shape))
		"bog_mother": _bog_mother(f, float(shape.get("radius", 0.8)))


static func _v(T: Vector3, x: float, y: float, z: float) -> Vector3:
	return Vector3(T.x * x, T.y * y, T.z * z)


static func _quad(shape: Dictionary) -> Dictionary:
	var B: Vector3 = shape.get("body", Vector3(0.4, 0.4, 0.7))
	var ll: float = shape.get("leg_len", 0.4)
	var lr: float = shape.get("leg_r", 0.08)
	var neck: float = shape.get("neck", 0.2)
	var hip := ll + B.y * 0.25
	var tail: float = shape.get("tail", 0.4)
	var tn := 4 if tail > 0.8 else 3
	return {"B": B, "lr": lr, "up": hip * 0.52, "lo": hip * 0.48 - lr * 0.5, "neck": Vector3(0, neck * 0.55, -neck * 0.85),
		"H": shape.get("head", Vector3(0.2, 0.2, 0.28)), "snout": float(shape.get("snout", 0.2)), "tn": tn, "ts": tail / tn}


static func _quad_legs(f: RefCounted, s: Dictionary, col: Color, claw: Color, rough: float, hoof := false) -> void:
	var lr: float = s.lr
	var up: float = s.up
	var lo: float = s.lo
	for i in 4:
		var front := i < 2
		var sx := -1.0 if i % 2 == 0 else 1.0
		f.use("leg%d_u" % i)
		f.tube([Vector3(sx * -lr * 0.4, up * 0.45, 0), Vector3(sx * lr * 0.35, up * 0.05, 0), Vector3(0, -up * 0.6, lr * (0.3 if front else -0.4)), Vector3(0, -up, 0)],
			[lr * 1.7, lr * (2.3 if front else 2.7), lr * 1.6, lr * 1.0], col, {"rough": rough, "sides": 10, "smooth": 3, "flatten": Vector2(0.8, 1.15)})
		f.use("leg%d_l" % i)
		f.tube([Vector3.ZERO, Vector3(0, -lo * 0.4, lr * 0.3), Vector3(0, -lo, 0)], [lr * 1.05, lr * 0.9, lr * 0.85], col, {"rough": rough, "sides": 9, "smooth": 3})
		f.spike(Vector3(0, 0, lr * 0.7), Vector3(0, 0.6, 1), lr * 0.4, lr * 1.4, claw)
		if hoof:
			for sd: float in [-1.0, 1.0]:
				f.slab(Transform3D(Basis(Vector3.UP, sd * -0.15), Vector3(sd * lr * 0.5, -lo - lr * 0.15, -lr * 0.35)), Vector3(0.9, 0.95, 1.8) * lr, claw, 0.28, 0.05)
		else:
			f.blob(Vector3(0, -lo - lr * 0.05, -lr * 0.4), Vector3(1.35, 0.65, 1.5) * lr, col, {"rough": rough, "seg": 9, "rings": 5})
			for k in 4:
				var x := (k - 1.5) * 0.65
				f.tube([Vector3(x * lr, -lo + lr * 0.1, -lr * 1.0), Vector3(x * lr * 1.3, -lo, -lr * 2.0)], [lr * 0.42, lr * 0.3], col, {"sides": 6, "smooth": 1})
				f.spike(Vector3(x * lr * 1.3, -lo, -lr * 2.0), Vector3(x * 0.2, 0.1, -1), lr * 0.26, lr * 1.5, claw, {"bend": Vector3(0, -lr * 0.55, 0)})


# A drake that swallowed a volcano vent. Its hide is cooled lava: the plates
# split and drop as it heats, and at the end its ribs stand open like a grate.
static func _ashmaw(f: RefCounted, s: Dictionary) -> void:
	var B: Vector3 = s.B
	var hide := Color(0.20, 0.105, 0.10)
	var plate := Color(0.125, 0.115, 0.125)
	var belly := Color(0.46, 0.24, 0.14)
	var horn := Color(0.22, 0.19, 0.18)
	var hot := Color(1, 0.85, 0.6)
	f.crack = 0.9
	_quad_legs(f, s, hide, horn, 0.08)
	f.use("body")
	f.tube([_v(B, 0, 0.1, 1.05), _v(B, 0, 0.1, 0.6), _v(B, 0, -0.05, 0.0), _v(B, 0, 0.05, -0.55), _v(B, 0, 0.35, -0.98)],
		[B.x * 0.42, B.x * 0.88, B.x * 0.9, B.x * 1.12, B.x * 0.55], hide, {"sides": 16, "smooth": 4, "rough": 0.04, "flatten": Vector2(1, B.y / B.x * 1.02)})
	f.crack = 0.0
	# Belly bands, glowing between them.
	for k in 9:
		var z := -0.78 + k * 0.19
		f.tube([_v(B, -0.62, -0.5, z), _v(B, -0.3, -0.92, z), _v(B, 0.3, -0.92, z), _v(B, 0.62, -0.5, z)], [B.z * 0.05, B.z * 0.075, B.z * 0.075, B.z * 0.05], belly.darkened(0.06 * (k % 2)), {"sides": 6, "smooth": 3})
	f.use("body", "glow")
	f.blob(_v(B, 0, -0.35, -0.1), B * Vector3(0.66, 0.52, 0.72), hot, {"rough": 0.05})
	# Side plates: the first coat falls at stage 2, the second at 3.
	f.crack = 0.5
	for layer: Array in [["", 3, -0.15, 0.85, 0.85], ["-2", 3, -0.9, -0.2, 1.1], ["-3", 2, 0.2, 0.6, 1.3]]:
		f.use("body", "body", layer[0])
		P.scales(f, Vector3(0, 0, 0.02), B * Vector3(1.04, 1.04, 1.02), layer[1], 6, layer[4], Vector2(B.x * 0.3, B.z * 0.26), plate, {"from": layer[2], "to": layer[3], "ridge": 0.3})
	f.crack = 0.0
	# Grate of ribs behind the shoulder.
	f.use("body", "body", "+3")
	for k in 5:
		for e: Array in P.SIDES:
			f.rib(_v(B, e[0] * 0.15, 0.95, -0.25 + k * 0.2), _v(B, e[0] * 0.35, -0.85, -0.3 + k * 0.2), B.x * 1.25, e[0], 0.022, horn.lightened(0.15), 0.5)
	f.use("body", "glow", "+3")
	for e: Array in P.SIDES:
		f.blob(_v(B, e[0] * 0.62, 0.0, 0.1), B * Vector3(0.42, 0.55, 0.45), hot, {"rough": 0.14})
	# Spine of slag chimneys.
	f.use("body")
	for k in 9:
		var v := -0.75 + k * 0.2
		var h: float = B.y * (0.62 + 0.5 * sin((k + 1) * 0.35)) * (1.15 if k % 2 == 0 else 0.75)
		f.spike(_v(B, 0, 0.92 - 0.25 * absf(v), v), Vector3(0, 1, 0.45), 0.05, h, plate.lightened(0.05), {"bend": Vector3(0, 0, h * 0.35), "tip": Color(0.8, 0.35, 0.12), "sides": 5})
	for e: Array in P.SIDES:
		for k in 6:
			f.spike(_v(B, e[0] * 0.42, 0.85 - 0.2 * absf(k - 2) * 0.2, -0.6 + k * 0.26), Vector3(e[0] * 0.7, 1, 0.6), 0.032, B.y * 0.42, plate.lightened(0.04), {"tip": Color(0.7, 0.3, 0.1), "sides": 5})
	# Neck: ringed, with a furnace throat.
	var ne: Vector3 = s.neck
	f.use("neck")
	f.crack = 0.8
	f.tube([Vector3(0, -B.y * 0.15, B.z * 0.2), ne * 0.35, ne * 0.75, ne * 1.02], [B.x * 0.62, B.x * 0.47, B.x * 0.38, B.x * 0.4], hide, {"sides": 12, "smooth": 4, "rough": 0.05})
	f.crack = 0.3
	for k in 5:
		var at := ne * (0.08 + k * 0.2)
		for j in 5:
			var a := (j - 2) * 0.55
			var r: float = B.x * (0.56 - 0.045 * k)
			f.plate(Transform3D(f.face(Vector3(sin(a), cos(a), -0.1), Vector3(0, 0.5, -1)), at + Vector3(sin(a) * r, cos(a) * r * 0.9 + 0.01, -0.06)), 0.07, 0.15, 0.022, plate.lightened(0.03 * (j % 2)), {"cols": 2, "rows": 2, "point": 0.05, "ridge": 0.015, "taper": 0.75})
	f.crack = 0.0
	f.use("neck", "glow")
	for k in 4:
		f.tube([ne * (0.2 + k * 0.2) + Vector3(-B.x * 0.2, -B.x * 0.36, 0), ne * (0.2 + k * 0.2) + Vector3(0, -B.x * 0.46, 0), ne * (0.2 + k * 0.2) + Vector3(B.x * 0.2, -B.x * 0.36, 0)], [0.0, 0.022, 0.0], hot, {"sides": 5})
	# Head.
	var H: Vector3 = s.H
	var sn: float = s.snout
	f.use("head")
	f.crack = 0.5
	f.tube([Vector3(0, H.y * 0.2, H.z * 0.9), Vector3(0, H.y * 0.25, H.z * 0.1), Vector3(0, H.y * 0.02, -H.z * 0.8), Vector3(0, -H.y * 0.12, -H.z - sn * 0.7), Vector3(0, -H.y * 0.2, -H.z - sn * 1.1)], [H.x * 0.75, H.x * 1.02, H.x * 0.66, H.x * 0.5, H.x * 0.3], hide, {"sides": 12, "smooth": 4, "rough": 0.04, "flatten": Vector2(1, 0.72)})
	f.crack = 0.0
	for e: Array in P.SIDES:
		var sx: float = e[0]
		f.tube([Vector3(sx * H.x * 0.45, H.y * 0.35, -H.z * 1.1), Vector3(sx * H.x * 0.75, H.y * 0.72, -H.z * 0.5), Vector3(sx * H.x * 0.85, H.y * 0.75, H.z * 0.15)], [0.025, 0.05, 0.03], plate.lightened(0.04), {"sides": 6})
		f.blob(Vector3(sx * H.x * 0.25, H.y * 0.08, -H.z - sn * 0.95), Vector3(0.035, 0.03, 0.04), hide.darkened(0.2), {"seg": 8, "rings": 5})
		# A crown of five horns a side, the first two long.
		f.horn(Vector3(sx * H.x * 0.5, H.y * 0.75, H.z * 0.3), Vector3(sx * 0.4, 0.55, 1), 0.62, 0.055, Vector3(1, 0, 0), -0.75, horn, {"tip": Color(0.85, 0.4, 0.15)})
		f.horn(Vector3(sx * H.x * 0.8, H.y * 0.35, H.z * 0.4), Vector3(sx * 0.8, 0.2, 1), 0.42, 0.045, Vector3(0, sx, 0), 0.8, horn, {"tip": Color(0.85, 0.4, 0.15)})
		for k in 3:
			f.spike(Vector3(sx * H.x * 0.85, -H.y * (0.1 + k * 0.28), H.z * (0.35 - k * 0.2)), Vector3(sx, -0.2 * k, 0.9), 0.026, 0.19 - k * 0.03, horn, {"bend": Vector3(0, 0.03, 0.02)})
		for k in 6:
			f.spike(Vector3(sx * H.x * (0.58 - k * 0.055), -H.y * 0.3, -H.z * 0.45 - k * 0.075), Vector3(sx * 0.12, -1, -0.15), 0.016, 0.06 + 0.045 * float(k % 3 == 1) + 0.04 * float(k == 5), Color(0.88, 0.8, 0.66), {"sides": 5})
	f.spike(Vector3(0, H.y * 0.12, -H.z - sn * 0.8), Vector3(0, 1, 0.25), 0.035, 0.13, horn)
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * H.x * 0.72, H.y * 0.45, -H.z * 0.62), Vector3(0.022, 0.028, 0.045), Color.WHITE, {"seg": 8, "rings": 5})
	f.use("jaw")
	var jl := H.z * 0.75 + sn * 0.95
	f.tube([Vector3(0, 0.02, 0.05), Vector3(0, -H.y * 0.12, -jl * 0.5), Vector3(0, 0.0, -jl)], [H.x * 0.62, H.x * 0.5, H.x * 0.26], hide.darkened(0.08), {"sides": 10, "smooth": 4, "flatten": Vector2(1, 0.42)})
	for e: Array in P.SIDES:
		for k in 6:
			f.spike(Vector3(e[0] * H.x * (0.5 - k * 0.05), H.y * 0.05, -jl * (0.35 + k * 0.12)), Vector3(e[0] * 0.15, 1, -0.1), 0.014, 0.06 + 0.04 * float(k % 2), Color(0.88, 0.8, 0.66), {"sides": 5})
		for k in 4:
			f.spike(Vector3(e[0] * H.x * 0.3, -H.y * 0.2, -jl * (0.25 + k * 0.2)), Vector3(e[0] * 0.5, -1, 0.5), 0.02, 0.1, horn)
	f.use("jaw", "glow")
	f.blob(Vector3(0, H.y * 0.06, -jl * 0.45), Vector3(H.x * 0.36, 0.02, jl * 0.36), hot, {"seg": 10, "rings": 5})
	# Tail, ending in a split ember mace.
	for i in int(s.tn):
		var r: float = B.x * 0.45 * (1.0 - float(i) / int(s.tn) * 0.7)
		var r1: float = B.x * 0.45 * (1.0 - float(i + 1) / int(s.tn) * 0.7)
		f.use("tail%d" % i)
		f.crack = 0.7
		f.tube([Vector3(0, 0, -s.ts * 0.1), Vector3(0, 0, s.ts * 0.5), Vector3(0, 0, s.ts * 1.05)], [r, (r + r1) * 0.5, r1], hide, {"sides": 10, "smooth": 3, "rough": 0.05})
		f.crack = 0.0
		for k in 3:
			f.spike(Vector3(0, r * 0.8, s.ts * (0.15 + k * 0.3)), Vector3(0, 1, 0.8), r * 0.25, r * 1.0, plate.lightened(0.05), {"sides": 5, "tip": Color(0.75, 0.32, 0.1)})
			for e: Array in P.SIDES:
				f.plate(Transform3D(f.face(Vector3(e[0], 0.7, -0.2), Vector3(0, 0, -1)), Vector3(e[0] * r * 0.72, r * 0.62, s.ts * (0.05 + k * 0.3))), r * 0.5, s.ts * 0.32, r * 0.14, plate, {"cols": 2, "rows": 2, "point": 0.03, "ridge": 0.01})
	f.use("tail%d" % (int(s.tn) - 1))
	for k in 7:
		var a := TAU * k / 7.0
		f.spike(Vector3(0, 0, s.ts), Vector3(cos(a), sin(a), 1.0), 0.04, 0.24, plate.lightened(0.06), {"tip": Color(0.9, 0.4, 0.12)})
	f.use("tail%d" % (int(s.tn) - 1), "glow")
	f.blob(Vector3(0, 0, s.ts * 1.05), Vector3.ONE * 0.055, hot, {"seg": 8, "rings": 5})
	# Wings: burnt membranes on long fingers.
	var span := B.z * 2.4
	for e: Array in P.SIDES:
		var sx: float = e[0]
		var elbow := Vector3(sx * span * 0.5, 0.05, -span * 0.08)
		f.use("wing_" + e[1])
		f.crack = 0.6
		f.tube([Vector3.ZERO, Vector3(sx * span * 0.2, 0.1, 0.02), elbow], [B.x * 0.24, B.x * 0.17, B.x * 0.12], hide, {"sides": 8, "smooth": 4, "rough": 0.06})
		f.crack = 0.0
		f.spike(elbow, Vector3(sx * 0.2, 0.5, -1), 0.035, 0.22, horn, {"bend": Vector3(0, -0.05, 0)})
		f.use("wing_" + e[1], "cloth")
		_web(f, [Vector3(0, 0, 0), elbow], [Vector3(0, -0.03, B.z * 0.75), Vector3(elbow.x * 0.95, -0.08, span * 0.46)], 7, hide.lightened(0.14), belly.lightened(0.05))
		var key: String = "wing_" + e[1] + "_tip"
		var fingers := []
		for k in 4:
			var a := -0.3 + k * 0.46
			fingers.append(Vector3(sx * span * (0.62 - 0.03 * k) * cos(a * 0.8), -0.04 - k * 0.04, span * 0.5 * sin(a) + span * 0.1))
		for k in 4:
			f.use(key)
			f.tube([Vector3.ZERO, fingers[k] * 0.5 + Vector3(0, 0.05, 0), fingers[k]], [0.04 - 0.005 * k, 0.026, 0.008], hide.lightened(0.05), {"sides": 6, "smooth": 3})
			f.spike(fingers[k], fingers[k], 0.014, 0.1, horn, {"sides": 4})
			f.use(key, "cloth")
			if k > 0:
				_web(f, [Vector3.ZERO, fingers[k - 1]], [Vector3.ZERO, fingers[k]], 6, hide.lightened(0.14), belly.lightened(0.05))
		f.use(key, "cloth")
		_web(f, [Vector3.ZERO, fingers[3]], [Vector3.ZERO, Vector3(sx * -span * 0.03, -0.1, span * 0.42)], 6, hide.lightened(0.14), belly.lightened(0.05))


## Wing skin between two bones, with a scalloped burnt hem.
static func _web(f: RefCounted, a: Array, b: Array, n: int, c0: Color, c1: Color) -> void:
	var l0 := c0.srgb_to_linear()
	var l1 := c1.srgb_to_linear()
	var i0: int = f._b.v.size()
	for i in n + 1:
		var u := float(i) / n
		var p: Vector3 = (a[0] as Vector3).lerp(a[1], u)
		var q: Vector3 = (b[0] as Vector3).lerp(b[1], u)
		for j in n + 1:
			var v := float(j) / n
			var at := p.lerp(q, v) + Vector3(0, -0.05 * sin(v * PI) * u, 0)
			# Pull the far edge in: membranes hang slack between the fingers.
			at -= (a[1] as Vector3 - a[0]).normalized() * sin(v * PI) * 0.14 * u * u * (a[1] as Vector3).distance_to(a[0])
			var c := l0.lerp(l1, 0.35 + 0.3 * sin(u * 7.0 + v * 3.0)) * (1.0 - 0.6 * smoothstep(0.82, 1.0, u))
			f._vert(at, Vector3.UP, c, Vector2(v, u * 0.4))
	# Upper side out on both wings, whichever way round the bones run.
	var along: Vector3 = a[1] - a[0]
	var across: Vector3 = b[1] - a[1]
	f._grid(i0, n + 1, n + 1, along.cross(across).y < 0.0)


# The boar no one finished killing. Every hunt left its iron in him; he grew
# over the spears and the plates of the men who threw them.
static func _old_gnasher(f: RefCounted, s: Dictionary) -> void:
	var B: Vector3 = s.B
	var hide := Color(0.27, 0.195, 0.16)
	var bristle := Color(0.13, 0.095, 0.085)
	var iron := Color(0.33, 0.33, 0.35)
	var rust := Color(0.45, 0.25, 0.14)
	var ivory := Color(0.86, 0.79, 0.62)
	var wood := Color(0.40, 0.28, 0.17)
	_quad_legs(f, s, hide, Color(0.12, 0.10, 0.10), 0.1, true)
	f.crack = 0.35
	f.use("body")
	f.tube([_v(B, 0, -0.05, 1.1), _v(B, 0, 0.0, 0.7), _v(B, 0, -0.02, 0.1), _v(B, 0, 0.28, -0.5), _v(B, 0, 0.22, -0.95)],
		[B.x * 0.5, B.x * 0.92, B.x * 0.98, B.x * 1.2, B.x * 0.8], hide, {"sides": 16, "smooth": 4, "rough": 0.05, "flatten": Vector2(1, B.y / B.x * 1.05)})
	f.crack = 0.0
	# Bristles: a thick mane along the hump, thinner down the flanks.
	for k in 120:
		var z: float = f.rng.randf_range(-0.95, 0.8)
		var a: float = f.rng.randfn(0.0, 0.42)
		if absf(a) > 1.5:
			continue
		var hump := 1.15 + 0.28 * exp(-pow((z + 0.5) * 2.2, 2.0))
		var p := _v(B, sin(a) * (0.95 + 0.2 * float(z < 0.0)), cos(a) * hump * 0.92, z)
		var ln: float = B.y * f.rng.randf_range(0.35, 0.7) * (1.0 - absf(a) * 0.35) * (1.25 - 0.5 * (z + 0.5))
		f.spike(p - Vector3(0, 0.03, 0), Vector3(sin(a) * 0.8, cos(a), 0.75), 0.022, ln, bristle.lightened(f.rng.randf() * 0.1), {"bend": Vector3(0, -ln * 0.12, ln * 0.2), "sides": 4, "tip": Color(0.42, 0.30, 0.22)})
	# Plates of dead knights, hammered into the hide.
	for q: Array in [["-2", 0.95, 0.35, -0.55, 0.95, 0.15], ["", -0.95, 0.4, -0.5, 0.9, -0.2], ["-2", -0.95, 0.1, 0.25, 0.8, 0.25], ["-3", 0.95, 0.15, 0.3, 0.85, -0.1], ["-3", 0.5, 0.9, 0.1, 0.7, 0.4]]:
		f.use("body", "metal", q[0])
		var n := Vector3(q[1], q[2], 0.0).normalized()
		var fat := 1.22 if q[3] < -0.2 else 1.05
		f.plate(Transform3D(f.face(n) * Basis(Vector3.BACK, q[5]), Vector3(n.x * B.x * fat, n.y * B.y * fat + B.y * 0.4, q[3] * B.z)), B.z * 0.36 * q[4], B.y * 0.95 * q[4], 0.07, iron, {"cols": 6, "rows": 5, "nick": 0.45, "trim": rust, "rivets": 4, "ridge": 0.02, "thick": 0.022})
	# Spears, arrows, and one good sword.
	for q: Array in [[0.5, 0.95, -0.25, 0.5, 1.0, 0.5, 0.95], [-0.6, 0.85, 0.05, -0.7, 0.9, 0.55, 0.8], [-0.3, 1.0, 0.45, -0.25, 1.0, 0.9, 0.7], [0.75, 0.55, 0.35, 1.0, 0.6, 0.6, 0.6]]:
		var at := _v(B, q[0], q[1], q[2])
		var d := Vector3(q[3], q[4], q[5]).normalized()
		f.use("body")
		f.tube([at - d * 0.05, at + d * float(q[6]) * 0.5, at + d * float(q[6])], [0.017, 0.016, 0.015], wood, {"sides": 6, "smooth": 1})
		f.spike(at + d * float(q[6]), d + Vector3(0.2, 0, 0.1), 0.015, 0.05, wood.lightened(0.25), {"sides": 4})
		f.use("body", "metal", "~")
		f.ring(Transform3D(f.aim(d), at + d * 0.1), 0.02, 0.006, rust, {"seg": 8, "sides": 4})
	f.use("body", "cloth")
	f.cloth(Transform3D(Basis.IDENTITY, _v(B, 0.5, 0.95, -0.25) + Vector3(0.5, 1.0, 0.5).normalized() * 0.82), 0.08, 0.07, 0.34, 3, Color(0.52, 0.12, 0.10), {"rows": 5, "ragged": 0.5})
	f.use("body", "body", "~")
	for k in 9:
		var a: float = f.rng.randf_range(-1.2, 1.2)
		var z: float = f.rng.randf_range(-0.3, 0.8)
		var at := _v(B, sin(a), cos(a), z)
		var d := Vector3(sin(a), cos(a), f.rng.randf_range(0.2, 1.0)).normalized()
		f.tube([at, at + d * 0.24], [0.007, 0.006], wood, {"sides": 4, "smooth": 1})
		for j in 3:
			var b: Basis = f.aim(d) * Basis(Vector3.UP, TAU * j / 3.0)
			f.tri(at + d * 0.16, at + d * 0.24 + b.x * 0.03, at + d * 0.26, Color(0.85, 0.82, 0.75))
			f.tri(at + d * 0.16, at + d * 0.26, at + d * 0.24 + b.x * 0.03, Color(0.85, 0.82, 0.75))
	f.use("body", "metal")
	f.push(Transform3D(f.aim(Vector3(-0.5, 1, 0.1)), _v(B, -0.45, 1.15, -0.45)))
	f.blade(Transform3D.IDENTITY, [[-0.05, -0.035, 0.035], [0.32, -0.04, 0.04]], 0.016, iron.lightened(0.2), iron.lightened(0.4))
	f.slab(Transform3D.IDENTITY.translated(Vector3(0, 0.33, 0)), Vector3(0.2, 0.03, 0.035), rust, 0.2)
	f.tube([Vector3(0, 0.33, 0), Vector3(0, 0.48, 0)], [0.014, 0.014], bristle, {"sides": 6, "ridge": 0.2, "smooth": 5})
	f.blob(Vector3(0, 0.5, 0), Vector3.ONE * 0.026, rust, {"seg": 7, "rings": 5})
	f.pop()
	# Neck: collar and the chain he broke.
	var H: Vector3 = s.H
	f.use("neck")
	f.tube([Vector3(0, -B.y * 0.12, B.z * 0.16), s.neck * 0.5, s.neck], [B.x * 1.0, H.x * 1.25, H.x * 1.05], hide, {"sides": 12, "smooth": 3, "rough": 0.06})
	f.use("neck", "metal")
	f.ring(Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.4), Vector3(0, 0.0, 0.0)), H.x * 1.42, 0.035, iron, {"seg": 20, "flatten": Vector2(0.7, 1.8)})
	for k in 10:
		var a := TAU * k / 10.0
		f.spike(Basis(Vector3.RIGHT, -0.4) * Vector3(cos(a) * H.x * 1.42, sin(a) * H.x * 1.42, 0), Basis(Vector3.RIGHT, -0.4) * Vector3(cos(a), sin(a), 0), 0.03, 0.13, iron.lightened(0.05))
	P.pendant(f, "leash", "neck", Vector3(H.x * 0.8, -H.x * 1.0, 0), 0.5, 0.035, rust, func() -> void: pass)
	# Head: a wedge of bone, small furious eyes, tusks of two ages.
	var sn: float = s.snout
	f.use("head")
	f.crack = 0.3
	f.tube([Vector3(0, H.y * 0.15, H.z * 0.8), Vector3(0, H.y * 0.2, 0), Vector3(0, -H.y * 0.05, -H.z * 0.8), Vector3(0, -H.y * 0.25, -H.z - sn * 0.75)], [H.x * 0.95, H.x * 1.02, H.x * 0.7, H.x * 0.5], hide, {"sides": 12, "smooth": 4, "rough": 0.06, "flatten": Vector2(1, 0.95)})
	f.crack = 0.0
	f.blob(Vector3(0, -H.y * 0.25, -H.z - sn * 0.9), Vector3(H.x * 0.52, H.x * 0.42, 0.05), Color(0.42, 0.25, 0.22), {"seg": 12, "rings": 6})
	for e: Array in P.SIDES:
		var sx: float = e[0]
		f.blob(Vector3(sx * H.x * 0.2, -H.y * 0.22, -H.z - sn * 0.9 - 0.045), Vector3(0.035, 0.045, 0.02), P.DARK, {"seg": 8, "rings": 4})
		f.tube([Vector3(sx * H.x * 0.3, H.y * 0.55, -H.z * 0.85), Vector3(sx * H.x * 0.72, H.y * 0.62, -H.z * 0.4), Vector3(sx * H.x * 0.9, H.y * 0.35, 0)], [0.03, 0.055, 0.03], hide.darkened(0.25), {"sides": 6, "rough": 0.1})
		f.plate(Transform3D(f.face(Vector3(sx * 0.4, 0.4, -1), Vector3(sx * -0.8, -1, 0)), Vector3(sx * H.x * 0.7, H.y * 0.75, H.z * 0.3)), 0.09, 0.3, 0.04, hide.darkened(0.1), {"cols": 4, "rows": 4, "taper": 0.4, "point": 0.06, "nick": 0.5})
	for k in 18:
		var u := (k % 6 - 2.5) / 2.5
		f.spike(Vector3(u * H.x * 0.5, H.y * (1.0 - 0.2 * absf(u)), H.z * (0.5 - 0.35 * (k / 6))), Vector3(u * 0.5, 1, 0.5), 0.02, 0.2, bristle, {"bend": Vector3(0, -0.03, 0.06), "sides": 4})
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * H.x * 0.66, H.y * 0.38, -H.z * 0.6), Vector3(0.028, 0.026, 0.028), Color.WHITE, {"seg": 8, "rings": 5})
	# A war helm's visor rusted to the brow; knocked off at stage 2.
	f.use("head", "metal", "-2")
	f.plate(Transform3D(f.face(Vector3(0, 0.8, -1)), Vector3(0, H.y * 0.98, -H.z * 0.15)), H.x * 0.62, H.z * 1.15, 0.07, iron, {"cols": 6, "rows": 5, "taper": 0.55, "point": 0.05, "trim": rust, "rivets": 4, "ridge": 0.035, "nick": 0.3})
	f.use("jaw")
	var jl := H.z * 0.4 + sn * 0.9
	f.tube([Vector3(0, 0, 0.08), Vector3(0, -H.y * 0.08, -jl * 0.5), Vector3(0, 0, -jl * 1.25)], [H.x * 0.62, H.x * 0.5, H.x * 0.3], hide.darkened(0.1), {"sides": 9, "smooth": 3, "flatten": Vector2(1, 0.5)})
	for e: Array in P.SIDES:
		var sx: float = e[0]
		f.horn(Vector3(sx * H.x * 0.4, 0.02, -jl * 0.95), Vector3(sx * 0.9, 0.35, -0.75), 0.62, 0.062, Vector3(-0.4, 0, sx), 1.9, ivory, {"ridge": 0.05, "tip": Color(0.95, 0.92, 0.82), "steps": 12})
		f.horn(Vector3(sx * H.x * 0.45, 0.02, -jl * 0.55), Vector3(sx, 0.4, -0.35), 0.36, 0.042, Vector3(-0.3, 0, sx), 1.5, ivory.darkened(0.15), {"ridge": 0.05, "tip": ivory})
		for k in 4:
			f.spike(Vector3(sx * H.x * 0.36, 0.03, -jl * (0.3 + 0.25 * k)), Vector3(sx * 0.2, 1, 0), 0.02, 0.06, ivory.darkened(0.2), {"sides": 5})
		f.use("jaw", "metal")
		f.ring(Transform3D(f.aim(Vector3(sx * 0.9, 0.5, -0.7)), Vector3(sx * H.x * 0.62, 0.05, -jl * 1.08)), 0.064, 0.014, iron, {"seg": 12, "flatten": Vector2(0.7, 2.0)})
		f.use("jaw")
	# Tail and, at stage 3, every blade he ever swallowed stands up.
	for i in int(s.tn):
		f.use("tail%d" % i)
		f.tube([Vector3.ZERO, Vector3(0, 0, s.ts * 1.05)], [0.045 - i * 0.01, 0.036 - i * 0.01], hide.darkened(0.1), {"sides": 6, "smooth": 1})
	f.use("tail%d" % (int(s.tn) - 1))
	for k in 8:
		f.spike(Vector3(0, 0, s.ts), Vector3(f.rng.randf_range(-0.5, 0.5), f.rng.randf_range(-0.8, 0.2), 1), 0.012, 0.17, bristle, {"sides": 4})
	f.use("body", "metal", "+3")
	for k in 11:
		var z := -0.8 + k * 0.15
		var side := -0.28 if k % 2 == 0 else 0.28
		f.push(Transform3D(f.aim(Vector3(side * 1.6, 1, 0.35)) * Basis(Vector3.UP, 1.2), _v(B, side, 1.0, z)))
		var h: float = 0.35 + 0.22 * sin(k * 0.6)
		f.blade(Transform3D.IDENTITY, [[-0.05, -0.04, 0.04], [h * 0.7, -0.036, 0.036], [h, -0.001, 0.012]], 0.018, iron.lightened(0.1), iron.lightened(0.45))
		f.pop()


static func _worm(shape: Dictionary) -> Dictionary:
	return {"n": int(shape.get("segments", 10)), "r": float(shape.get("radius", 0.2)), "sp": float(shape.get("spacing", 0.4))}


## [pivot, radius, next radius, index along the body from the head] per segment.
static func _worm_parts(s: Dictionary) -> Array:
	var out := []
	var r: float = s.r
	for i in [2, 1, 0]:
		out.append(["f%d" % i, r * (1.0 - i * 0.06), out.size()])
	out.append(["mid", r, 3])
	var nb: int = s.n - 4
	for i in nb:
		out.append(["b%d" % i, r * (1.0 - float(i + 1) / (nb + 1) * 0.85), 4 + i])
	return out


# The wyrm under the colossus. It wears the city it ate: columns and lintels
# stuck in the rings. The whole head opens, six petals lined with teeth.
static func _sandmaw(f: RefCounted, s: Dictionary) -> void:
	var r: float = s.r
	var sp: float = s.sp
	var hide := Color(0.50, 0.32, 0.19)
	var belly := Color(0.74, 0.58, 0.38)
	var chitin := Color(0.29, 0.165, 0.115)
	var sandstone := Color(0.76, 0.64, 0.46)
	var gum := Color(0.55, 0.16, 0.15)
	var tooth := Color(0.92, 0.85, 0.68)
	for q: Array in _worm_parts(s):
		var rr: float = q[1]
		var i: int = q[2]
		f.use(q[0])
		f.crack = 0.35
		f.tube([Vector3(0, 0, sp * 0.8), Vector3(0, 0, sp * 0.35), Vector3(0, 0, -sp * 0.1), Vector3(0, 0, -sp * 0.6)], [rr * 0.74, rr * 0.93, rr * 1.06, rr * 0.86], hide, {"sides": 14, "smooth": 2, "rough": 0.03, "flatten": Vector2(1, 0.93)})
		f.crack = 0.0
		# Belly: sliding grip pads.
		for k in 2:
			f.tube([Vector3(-rr * 0.6, -rr * 0.68, sp * (0.22 - 0.42 * k)), Vector3(0, -rr * 0.99, sp * (0.26 - 0.42 * k)), Vector3(rr * 0.6, -rr * 0.68, sp * (0.22 - 0.42 * k))], [rr * 0.12, rr * 0.2, rr * 0.12], belly, {"sides": 6, "smooth": 3})
		# A collar of lapped chitin; every third ring loses it at stage 2.
		f.crack = 0.45
		f.use(q[0], "body", "-2" if i % 3 == 1 else "")
		for k in 7:
			var a := (k - 3) * 0.5
			var n := Vector3(sin(a), cos(a), -0.15)
			f.plate(Transform3D(f.face(n, Vector3(0, 0, -1)), Vector3(sin(a) * rr * 1.02, cos(a) * rr * 0.97, -sp * 0.42)), rr * 0.33, sp * 0.62, rr * 0.1, chitin.lightened(0.05 * (k % 2)), {"cols": 3, "rows": 3, "taper": 0.82, "point": sp * 0.16, "ridge": rr * 0.07, "thick": rr * 0.05})
		f.crack = 0.0
		f.use(q[0])
		for e: Array in P.SIDES:
			f.spike(Vector3(e[0] * rr * 0.95, -rr * 0.1, 0), Vector3(e[0], 0.1, 0.9), rr * 0.16, rr * 0.75, chitin, {"bend": Vector3(0, -rr * 0.1, rr * 0.25), "tip": tooth})
		f.spike(Vector3(0, rr * 0.95, -sp * 0.1), Vector3(0, 1, 0.7), rr * 0.17, rr * 0.95, chitin, {"bend": Vector3(0, -rr * 0.1, rr * 0.35), "tip": tooth.darkened(0.2)})
		# The swallowed city.
		if i in [1, 3, 5, 7]:
			var sx := -1.0 if i % 4 == 1 else 1.0
			f.push(Transform3D(Basis(Vector3.BACK, -sx * (0.5 + 0.1 * i)) * Basis(Vector3.RIGHT, 0.35), Vector3(sx * rr * 0.45, rr * 0.75, sp * 0.1)))
			if i != 5:
				f.tube([Vector3(0, -0.05, 0), Vector3(0, rr * 1.7, 0)], [rr * 0.24, rr * 0.2], sandstone, {"sides": 10, "smooth": 6, "ridge": 0.07})
				f.slab(Transform3D.IDENTITY.translated(Vector3(0, rr * 1.75, 0)), Vector3(0.62, 0.2, 0.62) * rr, sandstone.lightened(0.06), 0.2, 0.1)
				f.slab(Transform3D(Basis(Vector3.BACK, 0.3), Vector3(rr * 0.05, rr * 1.95, 0)), Vector3(0.45, 0.22, 0.4) * rr, sandstone.darkened(0.08), 0.3, 0.4)
			else:
				# The colossus' hand.
				f.blob(Vector3(0, rr * 0.5, 0), Vector3(0.4, 0.55, 0.22) * rr, sandstone, {"rough": 0.04})
				for k in 4:
					f.tube([Vector3((k - 1.5) * rr * 0.2, rr * 0.9, 0), Vector3((k - 1.5) * rr * 0.25, rr * 1.35, -0.02), Vector3((k - 1.5) * rr * 0.24, rr * (1.6 - 0.1 * absf(k - 1.5)), -rr * 0.2)], [rr * 0.1, rr * 0.09, rr * 0.075], sandstone, {"sides": 6})
				f.tube([Vector3(-rr * 0.35, rr * 0.5, 0), Vector3(-rr * 0.62, rr * 0.85, -0.02)], [rr * 0.1, rr * 0.08], sandstone, {"sides": 6, "smooth": 1})
			f.pop()
	# Tail fork.
	var last := "b%d" % (int(s.n) - 5)
	f.use(last)
	for e: Array in P.SIDES:
		f.horn(Vector3(0, 0, sp * 0.5), Vector3(e[0] * 0.5, 0.1, 1), sp * 1.2, r * 0.13, Vector3(0, e[0], 0), -0.7, chitin, {"tip": tooth})
	# Head: gullet, then petals.
	f.use("head")
	f.crack = 0.3
	f.tube([Vector3(0, 0, sp * 0.5), Vector3(0, 0, 0), Vector3(0, 0, -r * 0.55)], [r * 0.85, r * 1.12, r * 1.02], hide, {"sides": 14, "smooth": 3, "rough": 0.04})
	f.crack = 0.0
	f.blob(Vector3(0, 0, -r * 0.6), Vector3(r * 0.86, r * 0.86, r * 0.2), Color(0.12, 0.03, 0.035), {"seg": 14, "rings": 6})
	for ring_i in 3:
		var n := 16 - ring_i * 4
		for k in n:
			var a := TAU * (k + 0.5 * (ring_i % 2)) / n
			var q := Vector3(cos(a), sin(a), 0)
			f.spike(q * r * (0.86 - ring_i * 0.2) + Vector3(0, 0, -r * (0.66 + 0.05 * ring_i)), -q * 0.75 + Vector3(0, 0, -0.7), r * 0.07, r * (0.36 - ring_i * 0.05), tooth, {"sides": 5})
	f.use("head", "eye")
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		f.blob(Vector3(cos(a) * r * 1.1, sin(a) * r * 1.1, -r * 0.15), Vector3(0.085, 0.085, 0.085) * r, Color.WHITE, {"seg": 7, "rings": 5})
	for k in 6:
		var a := TAU * k / 6.0
		var fix := "petal%d" % k
		var key := "lip%d" % k
		f.pivot(fix, "head", Vector3(0, 0, -r * 0.5), Vector3(0, 0, a))
		f.pivot(key, fix, Vector3(0, r * 0.98, 0), Vector3(0.12, 0, 0), "limb", {"phase": 1, "open": Vector3(0.12, 0, 0), "tele": Vector3(1.35, 0, 0), "wave": 0.05})
		var L := r * 2.1
		f.use(key)
		f.crack = 0.4
		# Outer shell, inner gum, a hooked tip.
		f.plate(Transform3D(f.face(Vector3(0, 1, -0.05), Vector3(0, 0, 1)), Vector3(0, 0, 0)), r * 0.60, L * 0.8, r * 0.2, chitin, {"cols": 6, "rows": 6, "taper": 0.32, "point": L * 0.16, "ridge": r * 0.12, "curl": -r * 0.55, "thick": r * 0.07, "trim": chitin.lightened(0.12)})
		f.crack = 0.0
		f.plate(Transform3D(f.face(Vector3(0, -1, -0.05), Vector3(0, 0, 1)), Vector3(0, -r * 0.1, -r * 0.05)), r * 0.52, L * 0.74, -r * 0.06, gum, {"cols": 5, "rows": 6, "taper": 0.32, "point": L * 0.12, "curl": r * 0.5, "thick": r * 0.02})
		f.spike(Vector3(0, -r * 0.5, -L * 0.88), Vector3(0, -0.7, -1), r * 0.13, r * 0.6, tooth, {"bend": Vector3(0, -r * 0.25, 0)})
		for j in 5:
			var v := (j + 0.6) / 5.4
			for sd: float in [-1.0, 1.0]:
				f.spike(Vector3(sd * r * 0.5 * lerpf(1.0, 0.32, v), -r * (0.1 + 0.5 * v * v), -L * 0.8 * v), Vector3(sd * -0.15, -1, -0.35), r * 0.06, r * 0.34 * (1.15 - 0.4 * v), tooth, {"sides": 5})
	f.use("jaw", "glow")
	f.blob(Vector3(0, r * 0.35, -r * 0.3), Vector3(0.3, 0.3, 0.12) * r, Color(1, 0.7, 0.35), {"seg": 9, "rings": 5})
	# Stage 3: long feelers whip out between the petals.
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var fix := "fix_w%d" % k
		var key := "whip%d" % k
		f.pivot(fix, "head", Vector3(0, 0, -r * 0.3), Vector3(0, 0, a))
		f.pivot(key, fix, Vector3(0, r * 0.95, 0), Vector3(0.3, 0, 0), "limb", {"phase": 3, "open": Vector3(0.75, 0, 0), "tele": Vector3(0.6, 0, 0), "wave": 0.25, "grow": true})
		f.use(key)
		f.tube([Vector3.ZERO, Vector3(0, r * 0.5, -r * 1.2), Vector3(0, r * 0.2, -r * 2.6), Vector3(0, -r * 0.5, -r * 3.6)], [r * 0.14, r * 0.1, r * 0.07, 0.0], gum.darkened(0.15), {"sides": 7, "smooth": 4, "ridge": 0.12, "tip": tooth})


# The waterfall froze with the wyrm inside, and then the waterfall moved.
# Icicles hang where spray was; antlers of rime; a body you can half see through.
static func _rimecoil(f: RefCounted, s: Dictionary) -> void:
	var r: float = s.r
	var sp: float = s.sp
	var hide := Color(0.30, 0.43, 0.58)
	var belly := Color(0.78, 0.87, 0.94)
	var ice := Color(0.60, 0.82, 0.96)
	var deep := Color(0.17, 0.27, 0.42)
	for q: Array in _worm_parts(s):
		var rr: float = q[1]
		var i: int = q[2]
		f.use(q[0])
		f.crack = 0.5
		f.tube([Vector3(0, 0, sp * 0.8), Vector3(0, 0, sp * 0.3), Vector3(0, 0, -sp * 0.2), Vector3(0, 0, -sp * 0.65)], [rr * 0.78, rr * 0.95, rr * 0.98, rr * 0.82], hide, {"sides": 13, "smooth": 2, "rough": 0.025, "flatten": Vector2(0.92, 1.0)})
		f.crack = 0.0
		for k in 3:
			f.tube([Vector3(-rr * 0.55, -rr * 0.72, sp * (0.3 - 0.3 * k)), Vector3(0, -rr * 1.0, sp * (0.34 - 0.3 * k)), Vector3(rr * 0.55, -rr * 0.72, sp * (0.3 - 0.3 * k))], [rr * 0.08, rr * 0.15, rr * 0.08], belly, {"sides": 6, "smooth": 3})
		# Fish-scale rows.
		for j in 2:
			for k in 6:
				var a := (k - 2.5 + 0.5 * j) * 0.52
				f.plate(Transform3D(f.face(Vector3(sin(a), cos(a), -0.2), Vector3(0, 0, -1)), Vector3(sin(a) * rr * 0.93, cos(a) * rr, sp * (-0.45 + 0.42 * j))), rr * 0.27, sp * 0.4, rr * 0.06, deep.lerp(hide, 0.5 * (k % 2)), {"cols": 2, "rows": 2, "point": sp * 0.12, "taper": 0.85, "ridge": rr * 0.04, "thick": rr * 0.03})
		# Frozen spray: a crest swept back, icicles below the flank.
		f.use(q[0], "crystal", "-2" if i % 3 == 0 else "")
		for k in 3:
			f.crystal(Vector3((k - 1) * rr * 0.28, rr * 0.82, sp * 0.1 * (k - 1)), Vector3((k - 1) * 0.45, 1, 0.85), rr * 0.15, rr * (1.5 if k == 1 else 0.95) * (1.0 + 0.25 * sin(i * 1.7)), ice, {"sides": 5})
		f.use(q[0], "crystal")
		for e: Array in P.SIDES:
			for k in 3:
				f.crystal(Vector3(e[0] * rr * 0.82, -rr * 0.22, sp * (-0.35 + 0.32 * k)), Vector3(e[0] * 0.35, -1, 0.25), rr * 0.085, rr * f.rng.randf_range(0.4, 0.85), ice.lightened(0.15), {"sides": 4})
		# Side fins every other ring.
		if i % 2 == 0 and i < 9:
			f.use(q[0], "cloth")
			for e: Array in P.SIDES:
				f.cloth(Transform3D(f.face(Vector3(e[0] * 0.3, 1, 0), Vector3(-e[0], 0.3, -0.35)), Vector3(e[0] * rr * 0.85, rr * 0.15, 0)), sp * 0.38, sp * 0.5, rr * 1.7, 5, Color(0.45, 0.66, 0.86), {"rows": 5, "curve": 0.0, "flare": -rr * 0.3, "ragged": 0.35})
	var last := "b%d" % (int(s.n) - 5)
	f.use(last, "crystal")
	for k in 7:
		var u := (k - 3) / 3.0
		f.crystal(Vector3(0, 0, sp * 0.35), Vector3(u * 0.9, 0.15, 1.2 - absf(u) * 0.4), r * 0.1, sp * (1.5 - 0.6 * absf(u)), ice)
	# Head: a long dragon skull under clear ice.
	f.use("head")
	f.crack = 0.4
	f.tube([Vector3(0, 0, sp * 0.45), Vector3(0, r * 0.15, 0), Vector3(0, r * 0.1, -r * 0.9), Vector3(0, -r * 0.08, -r * 1.9), Vector3(0, -r * 0.18, -r * 2.5)], [r * 0.8, r * 1.02, r * 0.85, r * 0.52, r * 0.3], hide, {"sides": 13, "smooth": 4, "rough": 0.03, "flatten": Vector2(1, 0.74)})
	f.crack = 0.0
	for e: Array in P.SIDES:
		var sx: float = e[0]
		f.tube([Vector3(sx * r * 0.28, r * 0.35, -r * 1.9), Vector3(sx * r * 0.65, r * 0.66, -r * 1.05), Vector3(sx * r * 0.85, r * 0.5, -r * 0.2)], [r * 0.09, r * 0.17, r * 0.1], deep, {"sides": 6})
		f.blob(Vector3(sx * r * 0.16, r * 0.1, -r * 2.42), Vector3(0.09, 0.07, 0.1) * r, deep.darkened(0.3), {"seg": 7, "rings": 4})
		for k in 8:
			f.spike(Vector3(sx * r * (0.72 - k * 0.06), -r * 0.28, -r * (0.75 + k * 0.23)), Vector3(sx * 0.12, -1, 0.05), r * 0.06, r * (0.26 + 0.2 * float(k % 3 == 2) + 0.12 * float(k == 7)), belly, {"sides": 5})
		# Catfish whiskers of frozen water.
		f.tube([Vector3(sx * r * 0.35, -r * 0.1, -r * 2.2), Vector3(sx * r * 1.3, r * 0.1, -r * 2.5), Vector3(sx * r * 2.1, -r * 0.25, -r * 1.9), Vector3(sx * r * 2.6, 0, -r * 0.9)], [r * 0.08, r * 0.06, r * 0.04, 0.0], ice.darkened(0.15), {"sides": 6, "smooth": 5})
	f.use("head", "crystal")
	for e: Array in P.SIDES:
		var sx: float = e[0]
		f.horn(Vector3(sx * r * 0.5, r * 0.75, -r * 0.1), Vector3(sx * 0.7, 0.9, 0.7), r * 3.2, r * 0.17, Vector3(1, 0, sx * 0.4), -0.6, ice.darkened(0.1), {"tip": Color(0.96, 1, 1), "ridge": 0.12})
		for k in 5:
			var v := 0.5 + 0.45 * k
			f.branch(Vector3(sx * r * (0.5 + v * 0.5), r * (0.75 + v * 0.62), r * (-0.1 + v * 0.55)), Vector3(sx * (1.0 if k % 2 else 0.1), 1.0, -0.7 if k % 2 else 0.1), r * (1.05 - 0.1 * k), r * 0.085, ice, 1, {"lift": 0.1, "tip": Color(0.95, 1, 1), "rough": 0.0})
		# Beard of icicles at the cheek.
		for k in 5:
			f.crystal(Vector3(sx * r * (0.9 - 0.06 * k), -r * 0.1, r * (0.2 - 0.25 * k)), Vector3(sx * 0.5, -0.6, 0.9), r * 0.11, r * (1.35 - 0.15 * k), ice, {"sides": 5})
	f.crystal(Vector3(0, r * 0.3, -r * 2.0), Vector3(0, 1, 0.5), r * 0.12, r * 0.6, ice)
	f.use("head", "eye")
	for e: Array in P.SIDES:
		f.blob(Vector3(e[0] * r * 0.72, r * 0.36, -r * 1.0), Vector3(0.1, 0.1, 0.17) * r, Color.WHITE, {"seg": 8, "rings": 5})
	f.use("jaw")
	f.tube([Vector3(0, 0, r * 0.2), Vector3(0, -r * 0.12, -r * 1.0), Vector3(0, 0.0, -r * 2.2)], [r * 0.7, r * 0.55, r * 0.26], deep, {"sides": 10, "smooth": 4, "flatten": Vector2(1, 0.42)})
	for e: Array in P.SIDES:
		for k in 7:
			f.spike(Vector3(e[0] * r * (0.56 - k * 0.05), r * 0.08, -r * (0.7 + k * 0.23)), Vector3(e[0] * 0.15, 1, 0), r * 0.055, r * (0.24 + 0.16 * float(k % 2)), belly, {"sides": 5})
	f.use("jaw", "crystal")
	for k in 9:
		f.crystal(Vector3(((k % 3) - 1) * r * 0.22, -r * 0.2, -r * (0.5 + 0.19 * k)), Vector3(((k % 3) - 1) * 0.2, -1, 0.35), r * 0.09, r * (1.15 - 0.07 * k), ice.lightened(0.1), {"sides": 4})
	f.use("jaw", "glow")
	f.blob(Vector3(0, r * 0.06, -r * 0.9), Vector3(0.36, 0.05, 0.8) * r, Color(0.8, 0.97, 1), {"seg": 9, "rings": 5})
	# Frill: two fans of ice blades. At stage 3 a third opens above.
	for e: Array in P.SIDES:
		f.use("frill_" + e[1], "crystal")
		for k in 7:
			var a := -0.9 + k * 0.36
			f.crystal(Vector3.ZERO, Vector3(e[0] * cos(a), sin(a), 0.45), r * 0.11, r * (2.1 if k % 2 == 0 else 1.5), ice)
		f.use("frill_" + e[1], "cloth")
		for k in 6:
			var a := -0.72 + k * 0.36
			f.cloth(Transform3D(f.face(Vector3(0, 0, -1), Vector3(-e[0] * cos(a), -sin(a), -0.4)), Vector3.ZERO), r * 0.1, r * 0.42, r * 1.5, 1, Color(0.40, 0.60, 0.84), {"rows": 4, "curve": 0.0, "flare": 0.0, "ragged": 0.2})
	f.use("head", "crystal", "+3")
	for k in 11:
		var a := (k - 5) * 0.26
		f.crystal(Vector3(sin(a) * r * 0.5, r * 0.55, r * 0.35), Vector3(sin(a) * 1.2, 1, 0.75), r * 0.12, r * (2.6 if k % 2 else 1.9), ice.lightened(0.2))


# She was the pond. The temple sank into her and its dead kept reaching up,
# so now she carries all of it: roof, bell, candles, hands.
static func _bog_mother(f: RefCounted, R: float) -> void:
	var E := Vector3(R, R * 0.9, R)
	var mud := Color(0.17, 0.20, 0.115)
	var slime := Color(0.33, 0.41, 0.17)
	var stone := Color(0.42, 0.45, 0.38)
	var dead := Color(0.50, 0.55, 0.42)
	var lily := Color(0.24, 0.42, 0.18)
	var wood := Color(0.24, 0.17, 0.11)
	var pale := Color(0.80, 0.82, 0.62)
	f.use("body")
	f.crack = 0.55
	f.blob(Vector3(0, 0, 0), E * 0.98, mud, {"rough": 0.05, "seg": 26, "rings": 16})
	f.blob(_v(E, 0, -0.5, 0.0), E * Vector3(1.14, 0.48, 1.12), mud.darkened(0.15), {"rough": 0.07, "seg": 24, "rings": 9})
	f.crack = 0.0
	# Folds and drips.
	for k in 18:
		var a := TAU * k / 18.0 + 0.1
		var d := Vector3(sin(a), 0, cos(a))
		if d.z < -0.72:
			continue
		f.tube([d * R * 0.72 + Vector3(0, E.y * 0.62, 0), d * R * 0.97 + Vector3(0, E.y * 0.25, 0), d * R * 1.05 + Vector3(0, -E.y * 0.2, 0), d * R * (1.12 + 0.08 * sin(k * 2.0)) + Vector3(0, -E.y * 0.82, 0)], [0.03, 0.055, 0.07, 0.11], slime.darkened(0.12 * (k % 3)), {"sides": 7, "smooth": 3, "rough": 0.15})
	# The mouth: a wide wet grin of grave slabs, over a smaller face of eyes.
	f.use("mouth")
	f.blob(Vector3(0, -R * 0.02, 0.02), Vector3(R * 0.56, R * 0.2, R * 0.2), Color(0.09, 0.03, 0.035), {"seg": 16, "rings": 8})
	f.tube([Vector3(-R * 0.6, R * 0.06, R * 0.06), Vector3(-R * 0.3, R * 0.17, -R * 0.12), Vector3(0, R * 0.2, -R * 0.17), Vector3(R * 0.3, R * 0.17, -R * 0.12), Vector3(R * 0.6, R * 0.06, R * 0.06)], [0.04, 0.055, 0.06, 0.055, 0.04], slime.darkened(0.1), {"sides": 8, "smooth": 4, "rough": 0.1})
	f.tube([Vector3(-R * 0.6, R * 0.04, R * 0.06), Vector3(-R * 0.32, -R * 0.17, -R * 0.12), Vector3(0, -R * 0.23, -R * 0.18), Vector3(R * 0.32, -R * 0.17, -R * 0.12), Vector3(R * 0.6, R * 0.04, R * 0.06)], [0.04, 0.07, 0.08, 0.07, 0.04], slime.darkened(0.2), {"sides": 8, "smooth": 4, "rough": 0.1})
	for k in 11:
		var u := (k - 5) / 5.0
		var z := -R * (0.16 - 0.2 * u * u)
		f.slab(Transform3D(Basis(Vector3.BACK, f.rng.randf_range(-0.2, 0.2)), Vector3(u * R * 0.5, R * (0.1 - 0.06 * u * u), z)), Vector3(R * 0.075, R * f.rng.randf_range(0.13, 0.22), R * 0.04), stone.lightened(f.rng.randf() * 0.12), 0.3, 0.3)
		if k % 2 == 0:
			f.slab(Transform3D(Basis(Vector3.BACK, f.rng.randf_range(-0.25, 0.25)), Vector3(u * R * 0.46 + 0.03, -R * (0.12 - 0.08 * u * u), z)), Vector3(R * 0.08, R * f.rng.randf_range(0.12, 0.2), R * 0.04), stone.darkened(0.05), 0.3, 0.3)
	# Eyes: a cluster, lidded, no two the same size.
	for q: Array in [[-0.3, 0.3, 0.13], [0.26, 0.36, 0.16], [-0.06, 0.52, 0.1], [-0.52, 0.5, 0.075], [0.5, 0.6, 0.085], [0.1, 0.22, 0.06], [-0.32, 0.68, 0.06], [0.22, 0.75, 0.065]]:
		var p := Vector3(q[0] * R, q[1] * R, 0)
		# Rest on the body's surface (face pivot sits at 0.1R, -0.82R).
		var y := (p.y + R * 0.1) / E.y
		p.z = -R * sqrt(maxf(1.0 - y * y - q[0] * q[0], 0.02)) + R * 0.82
		var e: float = q[2] * R
		f.use("face")
		f.blob(p + Vector3(0, 0, e * 0.25), Vector3.ONE * e * 1.35, slime, {"rough": 0.08, "seg": 10, "rings": 7})
		f.blob(p + Vector3(0, e * 0.62, -e * 0.2), Vector3(1.35, 0.6, 1.2) * e, slime.darkened(0.15), {"seg": 10, "rings": 6, "basis": Basis(Vector3.RIGHT, 0.4)})
		f.use("face", "eye")
		f.blob(p + Vector3(0, 0, -e * 0.45), Vector3.ONE * e * 0.82, Color.WHITE, {"seg": 12, "rings": 8})
		f.use("face")
		f.blob(p + Vector3(0, -e * 0.05, -e * 1.2), Vector3(0.14, 0.45, 0.12) * e, P.DARK, {"seg": 7, "rings": 5})
	# The sunken shrine on her back: steps, four pillars, a broken roof, a bell.
	f.push(Transform3D(Basis(Vector3.BACK, -0.14) * Basis(Vector3.RIGHT, 0.2), _v(E, 0.1, 0.86, 0.28)))
	f.use("body")
	for k in 3:
		f.slab(Transform3D.IDENTITY.translated(Vector3(0, -0.02 + k * 0.055, 0)), Vector3(0.82 - k * 0.12, 0.07, 0.72 - k * 0.12), stone.darkened(0.12 - k * 0.03), 0.2, 0.15)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var broken := sx > 0 and sz < 0
			var h := 0.28 if broken else 0.58
			f.tube([Vector3(sx * 0.21, 0.13, sz * 0.17), Vector3(sx * 0.21, 0.13 + h, sz * 0.17)], [0.05, 0.042], stone, {"sides": 9, "smooth": 6, "ridge": 0.06})
			if not broken:
				f.slab(Transform3D.IDENTITY.translated(Vector3(sx * 0.21, 0.72, sz * 0.17)), Vector3(0.14, 0.04, 0.14), stone.lightened(0.05), 0.2)
	f.slab(Transform3D.IDENTITY.translated(Vector3(-0.02, 0.77, 0.02)), Vector3(0.64, 0.06, 0.52), stone, 0.2, 0.2)
	for e: Array in P.SIDES:
		f.slab(Transform3D(Basis(Vector3.BACK, -e[0] * 0.62), Vector3(e[0] * 0.17 - 0.02, 0.9, 0.02)), Vector3(0.46, 0.05, 0.6), wood.lightened(0.05), 0.2, 0.2)
		for k in 5:
			f.slab(Transform3D(Basis(Vector3.BACK, -e[0] * 0.62), Vector3(e[0] * 0.18 - 0.02, 0.935, -0.22 + k * 0.12)), Vector3(0.48, 0.025, 0.09), Color(0.30, 0.36, 0.20).darkened(0.12 * (k % 2)), 0.3, 0.3)
	f.spike(Vector3(-0.02, 1.02, -0.26), Vector3(0, 1, -0.5), 0.03, 0.2, wood, {"bend": Vector3(0, 0.05, 0.05)})
	f.spike(Vector3(-0.02, 1.02, 0.3), Vector3(0, 1, 0.5), 0.03, 0.2, wood, {"bend": Vector3(0, 0.05, -0.05)})
	for k in 9:
		f.tube([Vector3(-0.32 + k * 0.08, 0.74, -0.25), Vector3(-0.32 + k * 0.08, 0.58, -0.27), Vector3(-0.3 + k * 0.08, 0.46 - 0.1 * (k % 3), -0.25)], [0.012, 0.011, 0.0], lily, {"sides": 4})
	f.pop()
	var bell_at := _v(E, 0.1, 0.86, 0.28) + Basis(Vector3.BACK, -0.14) * Basis(Vector3.RIGHT, 0.2) * Vector3(0, 0.74, 0)
	var bronze := Color(0.30, 0.40, 0.30)
	P.pendant(f, "bell", "body", bell_at, 0.1, 0.03, bronze, func() -> void:
		f.tube([Vector3(0, 0, 0), Vector3(0, -0.04, 0), Vector3(0, -0.15, 0), Vector3(0, -0.22, 0)], [0.03, 0.075, 0.095, 0.13], bronze, {"sides": 12, "smooth": 3, "ridge": 0.03})
		f.use("bell", "glow")
		f.blob(Vector3(0, -0.25, 0), Vector3(0.035, 0.05, 0.035), Color(1, 1, 0.75), {"seg": 8, "rings": 5}))
	# Lily pads, reeds, candles the drowned still keep lit.
	f.use("body")
	f.scatter(Vector3.ZERO, E * 1.0, 12, func(p: Vector3, n: Vector3, i: int) -> void:
		var w: float = f.rng.randf_range(0.08, 0.16)
		var b: Basis = f.aim(n) * Basis(Vector3.UP, f.rng.randf() * TAU)
		for k in 9:
			var a0 := TAU * 0.92 * k / 9.0
			var a1 := TAU * 0.92 * (k + 1) / 9.0
			f.tri(p + n * 0.025, p + n * 0.035 + b * Vector3(cos(a0) * w, 0, sin(a0) * w), p + n * 0.035 + b * Vector3(cos(a1) * w, 0, sin(a1) * w), lily.lightened(0.07 * (k % 2)))
		if i % 3 == 0:
			for k in 10:
				var a := TAU * k / 10.0
				f.spike(p + n * 0.03, b * Vector3(cos(a), 0.7 + 0.8 * float(k % 2), sin(a)), 0.018, 0.08, Color(0.90, 0.80, 0.86), {"sides": 4}), 0.05, 0.75)
	f.scatter(Vector3.ZERO, E * 0.98, 26, func(p: Vector3, n: Vector3, i: int) -> void:
		var h: float = f.rng.randf_range(0.3, 0.62)
		var up := (n * 0.5 + Vector3(f.rng.randf_range(-0.2, 0.2), 1.2, f.rng.randf_range(-0.2, 0.2))).normalized()
		f.tube([p, p + up * h * 0.6, p + up * h + n * h * 0.2], [0.011, 0.009, 0.003], Color(0.40, 0.46, 0.22), {"sides": 4})
		if i % 2 == 0:
			f.tube([p + up * h * 0.72, p + up * h * 0.95], [0.02, 0.02], Color(0.32, 0.20, 0.11), {"sides": 6, "smooth": 1}), 0.25, 1.0)
	for k in 9:
		var a := -1.9 + k * 0.47
		var d := Vector3(sin(a), 0, cos(a))
		var p := d * R * 0.82 + Vector3(0, E.y * 0.56, 0)
		f.use("body")
		f.tube([p, p + Vector3(0, 0.07 + 0.03 * (k % 3), 0)], [0.024, 0.02], pale, {"sides": 7, "smooth": 1})
		f.use("body", "glow")
		f.spike(p + Vector3(0, 0.08 + 0.03 * (k % 3), 0), Vector3.UP, 0.014, 0.055, Color(1, 0.95, 0.6), {"sides": 5})
	# Boils; they burst at stage 2 and leave pits of light.
	f.use("body", "body", "-2")
	for q: Array in [[0.9, 0.2, -0.45, 0.17], [-0.92, 0.05, -0.4, 0.2], [0.8, 0.5, 0.3, 0.14], [-0.75, 0.55, 0.2, 0.15], [0.95, -0.25, 0.1, 0.2], [-0.97, -0.2, 0.25, 0.17]]:
		f.blob(Vector3(q[0], q[1], q[2]) * E * 0.97, Vector3.ONE * R * q[3], Color(0.52, 0.56, 0.24), {"rough": 0.05, "seg": 12, "rings": 8})
	f.use("body", "glow")
	for q: Array in [[0.9, 0.2, -0.45, 0.17], [-0.92, 0.05, -0.4, 0.2], [0.8, 0.5, 0.3, 0.14], [-0.75, 0.55, 0.2, 0.15], [0.95, -0.25, 0.1, 0.2], [-0.97, -0.2, 0.25, 0.17]]:
		f.blob(Vector3(q[0], q[1], q[2]) * E * 0.96, Vector3.ONE * R * q[3] * 0.72, Color(0.9, 1, 0.5), {"rough": 0.1, "seg": 9, "rings": 6})
	# The drowned: two arms always reach, four more come at stage 3.
	for k in 6:
		var sx := -1.0 if k % 2 == 0 else 1.0
		var late := k >= 2
		var a := sx * (0.95 if not late else (1.45 + 0.5 * (k / 2 - 1)))
		var key := "drowned%d" % k
		var at := Vector3(sin(a) * R * 0.95, E.y * (0.12 if not late else 0.35 - 0.15 * (k / 2 - 1)), -cos(a) * R * 0.95)
		f.pivot(key + "_f", "body", at, Vector3(0, -a, 0))
		f.pivot(key, key + "_f", Vector3.ZERO, Vector3(-1.1, 0, 0) if not late else Vector3(-1.9, 0, 0), "limb", {"phase": 3 if late else 1, "open": Vector3(-1.1, 0, 0) if not late else Vector3(-0.75, 0, sx * 0.2), "wave": 0.22, "tele": Vector3(0.85, 0, 0), "grow": late})
		f.use(key)
		f.tube([Vector3(0, -0.12, 0), Vector3(0, 0.25, 0.05), Vector3(0, 0.5, 0.0), Vector3(0, 0.82, -0.12)], [0.1, 0.07, 0.062, 0.042], dead, {"sides": 8, "smooth": 4, "rough": 0.08})
		for j in 5:
			var u := (j - 2) * 0.3
			f.tube([Vector3(sin(u) * 0.04, 0.8, -0.11), Vector3(sin(u) * 0.14, 0.95, -0.17), Vector3(sin(u) * 0.2, 1.0, -0.3)], [0.028, 0.02, 0.013], dead.lightened(0.05), {"sides": 6})
			f.spike(Vector3(sin(u) * 0.2, 1.0, -0.3), Vector3(sin(u) * 0.2, -0.3, -1), 0.012, 0.07, wood, {"sides": 4})
		for j in 4:
			f.tube([Vector3(0.05, 0.25 + j * 0.14, 0), Vector3(0.07, 0.12 + j * 0.14, 0.03), Vector3(0.06, -0.06 + j * 0.16, 0.02)], [0.014, 0.012, 0.0], lily.darkened(0.15), {"sides": 4})
		f.use(key, "metal")
		f.ring(Transform3D(Basis(Vector3.RIGHT, 0.15), Vector3(0, 0.72, -0.07)), 0.055, 0.012, Color(0.50, 0.42, 0.22), {"seg": 10, "sides": 5})
