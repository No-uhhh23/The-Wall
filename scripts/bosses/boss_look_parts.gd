extends RefCounted
## Shared anatomy for the boss recipes: limbs, hands, skulls, lames, scales.
## Everything here is pure data work on a BossLookForge (safe on a worker).
## Bodies face -Z; "l" is -X, "r" is +X. Sizes come from the mob's "shape".

const SIDES := [[-1.0, "l"], [1.0, "r"]]
const DARK := Color(0.05, 0.045, 0.055)


static func unit(s: float, at := Vector3.ZERO) -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ONE * s), at)


static func biped(shape: Dictionary) -> Dictionary:
	return {"T": shape.get("torso", Vector3(0.4, 0.4, 0.3)), "ll": float(shape.get("leg_len", 0.6)), "lr": float(shape.get("leg_r", 0.12)),
		"al": float(shape.get("arm_len", 0.8)), "ar": float(shape.get("arm_r", 0.1)), "fist": float(shape.get("fist", 0.14)), "hr": float(shape.get("head", 0.2))}


## Muscled legs with shins, ankles and clawed or booted feet.
static func legs(f: RefCounted, s: Dictionary, col: Color, claw: Color, o := {}) -> void:
	var ll: float = s.ll
	var lr: float = s.lr
	var rough: float = o.get("rough", 0.06)
	for e: Array in SIDES:
		var sx: float = e[0]
		f.use("thigh_" + e[1])
		f.tube([Vector3(0, lr * 0.5, 0), Vector3(sx * lr * 0.15, -ll * 0.2, -lr * 0.2), Vector3(0, -ll * 0.5, 0)], [lr * 1.35, lr * 1.45, lr * 0.85], col, {"rough": rough, "sides": 9, "smooth": 3})
		f.use("knee_" + e[1])
		f.blob(Vector3(0, 0, -lr * 0.35), Vector3(lr * 0.8, lr * 0.85, lr * 0.7), col.lightened(0.08), {"rough": rough, "seg": 8, "rings": 5})
		f.tube([Vector3.ZERO, Vector3(0, -ll * 0.2, lr * 0.35), Vector3(0, -ll * 0.46, 0)], [lr * 0.85, lr * 1.12, lr * 0.66], col, {"rough": rough, "sides": 9, "smooth": 3})
		f.blob(Vector3(0, -ll * 0.5 - lr * 0.35, -lr * 0.45), Vector3(lr * 0.95, lr * 0.62, lr * 1.5), col.darkened(0.1), {"rough": rough, "seg": 9, "rings": 5})
		for k in 3:
			f.spike(Vector3((k - 1) * lr * 0.62, -ll * 0.5 - lr * 0.45, -lr * 1.55), Vector3((k - 1) * 0.3, -0.2, -1), lr * 0.3, lr * 0.95, claw, {"bend": Vector3(0, -lr * 0.3, 0)})


## Arms; grip: "fist" closes round a weapon, "claw" spreads, "" nothing.
static func arms(f: RefCounted, s: Dictionary, col: Color, claw: Color, o := {}) -> void:
	var al: float = s.al
	var ar: float = s.ar
	var rough: float = o.get("rough", 0.06)
	var bulk: float = o.get("bulk", 1.0)
	for e: Array in SIDES:
		var sx: float = e[0]
		f.use("arm_" + e[1])
		f.blob(Vector3(0, -ar * 0.1, 0), Vector3(1.5, 1.6, 1.45) * ar * bulk, col, {"rough": rough})
		f.tube([Vector3.ZERO, Vector3(0, -al * 0.22, -ar * 0.25), Vector3(0, -al * 0.5, 0)], [ar * 1.25, ar * 1.35 * bulk, ar * 0.85], col, {"rough": rough, "sides": 9, "smooth": 3})
		f.use("elbow_" + e[1])
		f.tube([Vector3.ZERO, Vector3(sx * ar * 0.15, -al * 0.16, ar * 0.1), Vector3(0, -al * 0.5, 0)], [ar * 0.9, ar * 1.3 * bulk, ar * 0.72], col, {"rough": rough, "sides": 9, "smooth": 3})
		f.spike(Vector3(0, -al * 0.02, ar * 0.7), Vector3(0, 0.5, 1), ar * 0.35, ar * 1.1, claw)
		hand(f, e[1], sx, s.fist, o.get("palm", col.darkened(0.06)), claw, o.get("grip_" + e[1], "claw"))


static func hand(f: RefCounted, sk: String, sx: float, fist: float, col: Color, claw: Color, grip: String) -> void:
	f.use("hand_" + sk)
	f.push(unit(fist))
	if grip == "fist":
		f.blob(Vector3(sx * -0.1, 0.42, 0), Vector3(0.62, 0.6, 0.72), col, {"rough": 0.05, "seg": 10, "rings": 6})
		for k in 4:
			var z := -0.52 + k * 0.34
			f.tube([Vector3(sx * 0.25, 0.5, z), Vector3(sx * 0.66, 0.1, z), Vector3(sx * 0.45, -0.42, z), Vector3(sx * -0.15, -0.46, z)], [0.21, 0.22, 0.19, 0.12], col.lightened(0.06 * (k % 2)), {"sides": 6})
			f.spike(Vector3(sx * -0.12, -0.46, z), Vector3(-sx, 0.35, 0), 0.11, 0.32, claw, {"sides": 5})
		f.tube([Vector3(sx * -0.35, 0.35, -0.4), Vector3(sx * -0.55, -0.1, -0.5), Vector3(sx * -0.1, -0.35, -0.6)], [0.2, 0.2, 0.1], col, {"sides": 6})
	else:
		f.blob(Vector3(0, 0.2, 0), Vector3(0.6, 0.62, 0.46), col, {"rough": 0.05, "seg": 10, "rings": 6})
		for k in 4:
			var x := (k - 1.5) * 0.34
			var ln := 1.0 - absf(k - 1.3) * 0.1
			var tip := Vector3(x * 1.5, -0.85 * ln, -0.75 * ln)
			f.tube([Vector3(x, -0.15, -0.05), Vector3(x * 1.4, -0.6 * ln, -0.22), tip], [0.2, 0.17, 0.1], col, {"sides": 6})
			f.spike(tip, Vector3(x * 0.3, -0.75, -1), 0.11, 0.7, claw, {"bend": Vector3(0, -0.25, 0.05), "sides": 5})
		f.tube([Vector3(sx * -0.45, 0.15, -0.1), Vector3(sx * -0.8, -0.2, -0.4), Vector3(sx * -0.6, -0.55, -0.7)], [0.22, 0.18, 0.1], col, {"sides": 6})
		f.spike(Vector3(sx * -0.6, -0.55, -0.7), Vector3(sx * 0.3, -0.6, -1), 0.1, 0.5, claw, {"sides": 5})
	f.pop()


## Pelvis, waist, ribcage and neck. slim < 1 for starved or armoured bodies.
static func trunk(f: RefCounted, s: Dictionary, col: Color, belly: Color, o := {}) -> void:
	var T: Vector3 = s.T
	var slim: float = o.get("slim", 1.0)
	var rough: float = o.get("rough", 0.05)
	f.use("hips")
	f.blob(Vector3(0, 0, 0), T * Vector3(0.82, 0.45, 0.85) * slim, belly, {"rough": rough})
	f.use("torso")
	f.tube([Vector3(0, -T.y * 0.05, 0), Vector3(0, T.y * 0.5, -T.z * 0.05), Vector3(0, T.y * 1.15, 0), Vector3(0, T.y * 1.62, T.z * 0.05), Vector3(0, T.y * 1.85, -T.z * 0.1)],
		[T.x * 0.7 * slim, T.x * 0.78 * slim, T.x * 1.04 * slim, T.x * 0.92 * slim, T.x * 0.4], col,
		{"sides": 14, "smooth": 3, "rough": rough, "flatten": Vector2(1.0, T.z / T.x * 0.98)})
	for e: Array in SIDES:
		var sx: float = e[0]
		f.blob(Vector3(sx * T.x * 0.42, T.y * 1.3, -T.z * 0.62) , T * Vector3(0.46, 0.34, 0.36) * slim, col.lightened(0.05), {"rough": rough, "seg": 9, "rings": 5})
		f.tube([Vector3(sx * T.x * 0.85, T.y * 1.6, T.z * 0.1), Vector3(sx * T.x * 0.45, T.y * 1.85, T.z * 0.05), Vector3(0, T.y * 2.0, -T.z * 0.2)], [T.x * 0.3, T.x * 0.28, T.x * 0.16], col, {"rough": rough})
	for k in 3:
		for e: Array in SIDES:
			f.blob(Vector3(e[0] * T.x * 0.2, T.y * (0.32 + k * 0.24), -T.z * 0.7 * slim), T * Vector3(0.19, 0.12, 0.16), belly.lightened(0.04), {"seg": 8, "rings": 4})


## An open ribcage (a hollow chest) with a spine behind it.
static func ribcage(f: RefCounted, s: Dictionary, bone: Color, count := 6, o := {}) -> void:
	var T: Vector3 = s.T
	f.use("torso")
	var sp := []
	var sr := []
	for k in 8:
		sp.append(Vector3(0, T.y * (-0.05 + k * 0.27), T.z * (0.62 - 0.12 * sin(k * 0.45))))
		sr.append(T.x * (0.13 if k % 2 == 0 else 0.09))
	f.tube(sp, sr, bone, {"sides": 7, "ridge": 0.25})
	for k in count:
		var y := T.y * (0.6 + 1.05 * k / maxf(count - 1, 1))
		var w := T.x * (0.82 + 0.22 * sin(PI * (k + 0.5) / count))
		for e: Array in SIDES:
			f.rib(Vector3(e[0] * T.x * 0.05, y + T.y * 0.06, T.z * 0.6), Vector3(e[0] * T.x * (0.1 + 0.05 * (count - k)), y - T.y * 0.12, -T.z * 0.86), w * 1.15, e[0], T.x * float(o.get("r", 0.07)), bone.darkened(0.05 * (k % 2)), 0.6)
	f.tube([Vector3(0, T.y * 1.6, -T.z * 0.82), Vector3(0, T.y * 1.0, -T.z * 0.95), Vector3(0, T.y * 0.7, -T.z * 0.86)], [T.x * 0.1, T.x * 0.12, T.x * 0.05], bone, {"sides": 6})
	for e: Array in SIDES:
		f.tube([Vector3(0, T.y * 1.66, -T.z * 0.75), Vector3(e[0] * T.x * 0.55, T.y * 1.78, -T.z * 0.45), Vector3(e[0] * T.x * 1.05, T.y * 1.6, 0)], [T.x * 0.07, T.x * 0.07, T.x * 0.1], bone, {"sides": 6})
	f.tube([Vector3(0, T.y * 1.75, T.z * 0.4), Vector3(0, T.y * 1.95, -T.z * 0.2)], [T.x * 0.15, T.x * 0.12], bone, {"ridge": 0.2, "smooth": 4})


## A burning heart: a core with veins that reach for the ribs.
static func heart(f: RefCounted, pivot: String, at: Vector3, r: float, col: Color, veins := 7) -> void:
	f.use(pivot, "glow")
	f.blob(at, Vector3(r, r * 1.15, r * 0.9), col, {"rough": 0.12, "seg": 10, "rings": 7})
	for k in veins:
		var d := Vector3(f.rng.randf_range(-1, 1), f.rng.randf_range(-1, 1), f.rng.randf_range(-0.6, 0.8)).normalized()
		f.tube([at + d * r * 0.7, at + d * r * 1.5 + Vector3(0, r * 0.2, 0), at + d * r * 2.1], [r * 0.2, r * 0.11, 0.0], col, {"sides": 4})


## A skull (unit size 1 = head radius). eye: draws burning eyes.
static func skull(f: RefCounted, s: Dictionary, bone: Color, o := {}) -> void:
	var hr: float = s.hr
	var tooth: Color = o.get("tooth", bone.lightened(0.15))
	f.use("head")
	f.push(unit(hr))
	f.blob(Vector3(0, 0.72, -0.08), Vector3(0.82, 0.78, 0.95), bone, {"rough": 0.03, "seg": 14, "rings": 9})
	f.tube([Vector3(-0.78, 0.5, -0.45), Vector3(-0.42, 0.74, -0.93), Vector3(0, 0.62, -1.04), Vector3(0.42, 0.74, -0.93), Vector3(0.78, 0.5, -0.45)], [0.12, 0.17, 0.13, 0.17, 0.12], bone.lightened(0.05), {"sides": 7})
	f.tube([Vector3(0, 0.62, -1.02), Vector3(0, 0.36, -1.13), Vector3(0, 0.1, -1.08)], [0.12, 0.09, 0.12], bone, {"sides": 6})
	for e: Array in SIDES:
		var sx: float = e[0]
		f.tube([Vector3(sx * 0.75, 0.35, -0.3), Vector3(sx * 0.6, 0.22, -0.78), Vector3(sx * 0.2, 0.08, -1.0)], [0.1, 0.17, 0.12], bone, {"sides": 7})
		f.blob(Vector3(sx * 0.37, 0.45, -0.86), Vector3(0.23, 0.2, 0.14), DARK, {"seg": 9, "rings": 5})
		f.blob(Vector3(sx * 0.11, 0.2, -1.12), Vector3(0.06, 0.1, 0.05), DARK, {"seg": 6, "rings": 4})
	f.blob(Vector3(0, 0.0, -0.78), Vector3(0.44, 0.2, 0.36), bone.darkened(0.08), {"seg": 10, "rings": 5})
	f.teeth(Vector3(0, -0.1, -0.68), 0.4, 0.46, -1.35, 1.35, int(o.get("teeth", 10)), 0.065, float(o.get("fang", 0.2)), Vector3.DOWN, tooth)
	if o.get("eyes", true):
		f.use("head", "eye")
		for e: Array in SIDES:
			f.blob(Vector3(e[0] * 0.37, 0.45, -0.97), Vector3(0.105, 0.085, 0.06), Color.WHITE, {"seg": 8, "rings": 5})
	f.use("jaw")
	f.tube([Vector3(-0.66, 0.16, 0.05), Vector3(-0.5, -0.22, -0.35), Vector3(0, -0.34, -0.8), Vector3(0.5, -0.22, -0.35), Vector3(0.66, 0.16, 0.05)], [0.1, 0.14, 0.17, 0.14, 0.1], bone.darkened(0.06), {"sides": 7})
	f.teeth(Vector3(0, -0.22, -0.36), 0.38, 0.42, -1.2, 1.2, 8, 0.06, 0.17, Vector3.UP, tooth)
	f.pop()


## Overlapping shoulder lames that follow the arm.
static func pauldron(f: RefCounted, side: Array, r: float, n: int, col: Color, trim: Color, mat := "metal", layer := "", o := {}) -> void:
	var sx: float = side[0]
	f.use("arm_" + side[1], mat, layer)
	for k in range(n - 1, -1, -1):
		var a := 0.25 + 1.25 * k / maxf(n - 1, 1)
		var nn := Vector3(sx * sin(a), cos(a), 0)
		var down := Vector3(sx * cos(a), -sin(a), 0)
		var rr := r * (1.0 - 0.05 * k)
		f.plate(Transform3D(f.face(nn, -down), nn * rr * 0.74 - down * r * 0.35 + Vector3(-sx * r * 0.14, r * 0.04, 0)), rr * 0.95, r * 0.75, rr * 0.28, col.darkened(0.06 * k), {"taper": 1.12, "point": r * float(o.get("point", 0.18)), "trim": trim, "rivets": 2, "fine": "arm_%s|%s" % [side[1], mat], "nick": float(o.get("nick", 0.0)), "thick": r * 0.07})


## Bracers and greaves: curved plates down the forearm and the shin.
static func limb_plates(f: RefCounted, s: Dictionary, col: Color, trim: Color, o := {}) -> void:
	var al: float = s.al
	var ar: float = s.ar
	var ll: float = s.ll
	var lr: float = s.lr
	for e: Array in SIDES:
		f.use("elbow_" + e[1], "metal", o.get("arm_layer", ""))
		f.plate(Transform3D(f.face(Vector3(e[0], 0, -0.35)), Vector3(e[0] * ar * 0.65, al * 0.03, -ar * 0.25)), ar * 1.25, al * 0.44, ar * 0.75, col, {"taper": 0.68, "trim": trim, "ridge": ar * 0.15, "rivets": 3, "fine": "elbow_" + e[1] + "|metal"})
		f.use("elbow_" + e[1], "metal")
		f.spike(Vector3(0, al * 0.02, ar * 0.8), Vector3(e[0] * 0.2, 0.6, 1), ar * 0.5, ar * 1.6, col)
		f.use("knee_" + e[1], "metal")
		f.plate(Transform3D(f.face(Vector3(0, 0, -1)), Vector3(0, -ll * 0.04, -lr * 0.55)), lr * 1.1, ll * 0.42, lr * 0.75, col, {"taper": 0.7, "trim": trim, "ridge": lr * 0.2, "rivets": 3, "fine": "knee_" + e[1] + "|metal"})
		f.plate(Transform3D(f.face(Vector3(0, 0.25, -1)), Vector3(0, lr * 0.75, -lr * 0.85)), lr * 0.85, lr * 1.3, lr * 0.5, col.lightened(0.05), {"taper": 0.5, "point": lr * 0.5, "trim": trim, "ridge": lr * 0.22})
		f.use("thigh_" + e[1], "metal")
		f.plate(Transform3D(f.face(Vector3(e[0] * 0.55, 0.1, -1)), Vector3(e[0] * lr * 0.5, lr * 0.5, -lr * 0.85)), lr * 1.3, ll * 0.36, lr * 0.5, col.darkened(0.05), {"taper": 0.75, "point": ll * 0.05, "trim": trim})


## A breastplate of three lames over the chest.
static func breastplate(f: RefCounted, s: Dictionary, col: Color, trim: Color, layer := "", o := {}) -> void:
	var T: Vector3 = s.T
	f.use("torso", "metal", layer)
	for k in range(2, -1, -1):
		f.plate(Transform3D(f.face(Vector3(0, 0.12 - 0.12 * k, -1)), Vector3(0, T.y * (1.72 - k * 0.48), -T.z * (0.52 - 0.05 * k))), T.x * [0.80, 0.90, 0.72][k], T.y * 0.66, T.z * 0.62, col.darkened(0.05 * k),
			{"cols": 8, "taper": [1.16, 0.82, 0.92][k], "point": T.y * 0.16, "ridge": T.z * 0.14, "trim": trim, "rivets": 3, "fine": "torso|metal", "nick": float(o.get("nick", 0.0)), "thick": T.x * 0.045})


## Gorget: a standing collar of small lames that joins helm and chest.
static func gorget(f: RefCounted, s: Dictionary, col: Color, trim: Color) -> void:
	var T: Vector3 = s.T
	f.use("torso", "metal")
	for row in 2:
		for k in 9:
			var a := TAU * k / 9.0
			var d := Vector3(sin(a), 0, -cos(a))
			var rr := 0.44 + 0.2 * row
			f.plate(Transform3D(f.face(d + Vector3(0, 0.25 + 0.6 * row, 0)), Vector3(d.x * T.x * rr, T.y * (2.02 - 0.16 * row), d.z * T.z * rr * 1.15)), T.x * (0.21 + 0.1 * row), T.y * 0.28, T.x * 0.05, col.darkened(0.05 * row), {"cols": 3, "rows": 2, "taper": 1.2, "point": T.y * 0.05, "trim": trim})


static func backplate(f: RefCounted, s: Dictionary, col: Color, trim: Color, layer := "") -> void:
	var T: Vector3 = s.T
	f.use("torso", "metal", layer)
	for k in range(2, -1, -1):
		f.plate(Transform3D(f.face(Vector3(0, 0.1, 1)), Vector3(0, T.y * (1.75 - k * 0.5), T.z * (0.55 - 0.04 * k))), T.x * (0.95 - 0.12 * k), T.y * 0.66, T.z * 0.5, col.darkened(0.06 * k), {"taper": 0.88, "point": T.y * 0.12, "trim": trim})


## Hanging skirt plates round the hips (they swing as it walks).
static func tassets(f: RefCounted, s: Dictionary, col: Color, trim: Color, n := 7, length := 0.55, mat := "metal") -> void:
	var T: Vector3 = s.T
	for k in n:
		var a := TAU * (k + 0.5) / n
		var d := Vector3(sin(a), 0, -cos(a))
		var key := "tasset%d" % k
		f.pivot(key, "hips", Vector3(d.x * T.x * 0.78, T.y * 0.12, d.z * T.z * 0.85), Vector3.ZERO, "swing", {"stiff": 46.0, "gain": 0.025})
		f.use(key, mat)
		for j in 2:
			f.plate(Transform3D(f.face(d + Vector3(0, 0.22, 0)), Vector3(0, -T.y * length * 0.5 * j, 0) + d * T.z * 0.06 * j), T.x * 0.4, T.y * length * 0.62, T.x * 0.1, col.darkened(0.08 * j), {"cols": 4, "rows": 2, "taper": 0.9, "point": T.y * 0.08, "trim": trim})


## A cape or mantle of torn strips that lags behind the body.
static func cape(f: RefCounted, s: Dictionary, col: Color, length: float, o := {}) -> void:
	var T: Vector3 = s.T
	for k in 2:
		var key := "cape%d" % k
		f.pivot(key, "torso", Vector3(0, T.y * (1.75 - 0.04 * k), T.z * (float(o.get("back", 0.62)) + 0.16 * k)), Vector3(0.12, 0, 0), "swing", {"stiff": 16.0, "gain": 0.05, "damp": 2.6})
		f.use(key, "cloth")
		f.cloth(Transform3D.IDENTITY, T.x * (1.15 - 0.1 * k), T.x * (1.5 - 0.15 * k) * float(o.get("wide", 1.0)), length * (1.0 - 0.28 * k), 9 - 2 * k, col.lightened(0.1 * k), {"rows": 9, "curve": T.z * 0.7, "flare": length * 0.14, "ragged": float(o.get("ragged", 0.4))})


## Rows of hide plates or scales over an ellipsoid's back; they point to +Z.
static func scales(f: RefCounted, at: Vector3, r: Vector3, rows: int, cols: int, spread: float, size: Vector2, col: Color, o := {}) -> void:
	var z0: float = o.get("from", -0.85)
	var z1: float = o.get("to", 0.85)
	for j in range(rows - 1, -1, -1):
		var v := lerpf(z0, z1, float(j) / maxf(rows - 1, 1))
		var k0 := sqrt(maxf(1.0 - v * v, 0.02))
		for i in cols:
			var a := (float(i) + (0.5 if j % 2 else 0.0)) / maxf(cols - 0.5, 1) * 2.0 * spread - spread
			var n := (Vector3(sin(a) * k0, cos(a) * k0, v) / r).normalized()
			var p := at + Vector3(sin(a) * k0, cos(a) * k0, v) * r
			var sc: float = f.rng.randf_range(0.82, 1.15) * (0.55 + 0.45 * k0)
			f.plate(Transform3D(f.face(n + Vector3(0, 0, -0.28), Vector3(0, 0, -1)), p - Vector3(0, 0, size.y * 0.35 * sc)), size.x * sc, size.y * sc, size.x * 0.3, col.lightened(f.rng.randf_range(-0.04, 0.08)),
				{"cols": 2, "rows": 2, "taper": 0.8, "point": size.y * 0.4 * sc, "ridge": size.x * float(o.get("ridge", 0.16)), "thick": size.x * 0.12})


## A hanging thing on a short chain. make.call() draws it at the chain's end.
static func pendant(f: RefCounted, key: String, parent: String, at: Vector3, length: float, link: float, col: Color, make: Callable) -> void:
	f.pivot(key, parent, at, Vector3.ZERO, "swing", {"stiff": 22.0, "gain": 0.06, "damp": 1.8})
	f.use(key, "metal")
	f.chain(Vector3.ZERO, Vector3(0, -length, 0), 0.0, link, col)
	f.push(Transform3D(Basis.IDENTITY, Vector3(0, -length, 0)))
	make.call()
	f.pop()


## A lantern cage with a burning wick (for pendant()).
static func lantern(f: RefCounted, key: String, r: float, col: Color) -> void:
	f.use(key, "metal")
	f.spike(Vector3(0, -r * 0.3, 0), Vector3.UP, r * 0.9, r * 0.8, col)
	f.ring(Transform3D(Basis.IDENTITY, Vector3(0, -r * 0.35, 0)), r * 0.8, r * 0.12, col, {"seg": 8, "sides": 4})
	f.ring(Transform3D(Basis.IDENTITY, Vector3(0, -r * 1.9, 0)), r * 0.8, r * 0.14, col, {"seg": 8, "sides": 4})
	for k in 5:
		var a := TAU * k / 5
		f.tube([Vector3(cos(a) * r * 0.8, -r * 0.35, sin(a) * r * 0.8), Vector3(cos(a) * r * 0.95, -r * 1.1, sin(a) * r * 0.95), Vector3(cos(a) * r * 0.8, -r * 1.9, sin(a) * r * 0.8)], [r * 0.07, r * 0.07, r * 0.07], col, {"sides": 4, "smooth": 1})
	f.use(key, "glow")
	f.blob(Vector3(0, -r * 1.2, 0), Vector3(0.42, 0.6, 0.42) * r, Color.WHITE, {"seg": 7, "rings": 5})
