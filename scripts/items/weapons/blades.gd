extends "res://scripts/items/weapons/weapon_kit.gd"
## Daggers and swords, one design per weapon. See weapon_kit.gd.

const FLAT := Vector2(1.0, 0.62)


## Feathers fanned along a swept arm, for winged guards. +X side only.
func _wing(key: String, y: float, reach: float, rise: float, n: int, key2 := "") -> void:
	tb(key, [Vector3(0, y, 0), Vector3(reach * 0.45, y + rise * 0.05, 0), Vector3(reach * 0.85, y + rise * 0.45, 0), Vector3(reach * 0.95, y + rise * 0.9, 0)],
		[[0, 0.009], [0.6, 0.007], [1, 0.003]], {"sides": 8})
	both_z(func():
		for layer in 2:
			for i in n:
				var t := float(i) / (n - 1)
				var p := Vector3(reach * lerpf(0.22, 0.93, t), y + rise * lerpf(0.02, 0.72, t * t), 0.004 + 0.002 * (1 - layer))
				var d := Vector3(lerpf(0.25, 0.75, t), lerpf(1.0, 0.75, t), 0)
				leaf(key if layer == 0 or key2 == "" else key2, p, d, Z, rise * lerpf(0.55, 0.95, t) * (0.62 if layer == 0 else 1.0), reach * 0.17,
					{"curl": 0.06, "fold": 0.14, "n": 4, "w": [[0, 0.5], [0.5, 1.0], [0.85, 0.75], [1, 0.05]]}))


# --- daggers ------------------------------------------------------------------------

func skinning_knife() -> float:
	# A drop-point skinner with a gut hook, antler handle and a lanyard.
	blade("iron", {"y": 0.05, "L": 0.18, "ht": 0.0032, "spine": 0.9, "bev": 0.42,
		"r": [[0, 0.012], [0.15, 0.017], [0.6, 0.021], [0.85, 0.014], [1, 0.0]],
		"l": [[0, 0.011], [0.7, 0.011], [1, 0.0]], "cx": [[0, 0], [0.6, 0], [1, 0.002]],
		"el": func(t: float) -> float: return -0.006 * exp(-pow((t - 0.74) * 26.0, 2.0))})
	orn("iron", "hammer", {"scale": 170.0, "u0": 0.05})
	for i in 5:
		box("iron", Vector3(-0.0112, 0.062 + i * 0.006, 0), Vector3(0.002, 0.0025, 0.006), 0.0)
	loft("bone", [[-0.066, 0.004, 0, 0.012, 0.010], [-0.055, 0.003, 0, 0.018, 0.014], [-0.03, 0, 0, 0.014, 0.0115], [0.0, -0.002, 0, 0.0155, 0.0125],
		[0.03, 0, 0, 0.0135, 0.011], [0.046, 0, 0, 0.0145, 0.0105]], 11, 2.2)
	for i in 6:
		var a := i * 2.2
		tb("plain:leather", [Vector3(cos(a) * 0.0145, -0.045 + i * 0.012, sin(a) * 0.0112), Vector3(cos(a + 0.3) * 0.0155, -0.033 + i * 0.012, sin(a + 0.3) * 0.0122), Vector3(cos(a + 0.2) * 0.0142, -0.018 + i * 0.012, sin(a + 0.2) * 0.011)], [[0, 0.0004], [0.5, 0.0013], [1, 0.0004]], {"sides": 4, "steps": 3})
	collar("bronze", 0.047, 0.0135, 0.01, Vector2(1.0, 0.8))
	ring("leather_dark", Vector3(0.004, -0.068, 0), Z, 0.007, 0.0016, 5, 10)
	tb("leather_dark", [Vector3(0.004, -0.075, 0), Vector3(0.012, -0.10, 0.004), Vector3(0.006, -0.13, 0.002)], 0.0016, {"sides": 5})
	stud("bone", Vector3(0.006, -0.132, 0.002), -Y, 0.005, 1.6)
	runes("iron", 0.07, 0.16, 0.006, 0.013)
	mark("Tip", Vector3(0, 0.23, 0))
	return 0.23


func rondel_dagger() -> float:
	# A three-sided spike between two engraved roundels.
	at(Vector3(0, 0.072, 0), Basis(), func():
		turn("steel", 0.0, [[0.0095, -0.01], [0.0095, 0.025], [0.0075, 0.03], [0.0055, 0.17], [0.0, 0.255]], 4, Vector2(1.0, 0.8), true, HI)
		both_z(func(): tb("steel", [Vector3(0, 0.03, 0.0035), Vector3(0, 0.15, 0.0022)], [[0, 0.0022], [1, 0.0008]], {"sides": 5, "col": LOW})))
	for y: float in [0.06, -0.062]:
		turn("iron", y, [[0.012, -0.007], [0.031, -0.004], [0.034, -0.0015], [0.034, 0.0015], [0.031, 0.004], [0.012, 0.007]], 22)
		for i in 10:
			stud("bronze", Vector3(cos(TAU * i / 10.0) * 0.027, y + 0.004 * signf(y), sin(TAU * i / 10.0) * 0.027), Y * signf(y), 0.0024, 0.7, 6)
	grip("wire", -0.056, 0.054, 0.0145, "leather_dark", "bronze", Vector2(1, 0.92))
	stud("bronze", Vector3(0, -0.069, 0), -Y, 0.011, 0.9, 12)
	runes("leather_dark", -0.04, 0.04, 0.01, 0.02, true)
	mark("Tip", Vector3(0, 0.327, 0))
	return 0.327


func parrying_dagger() -> float:
	# Main gauche: a pierced sail guard over the knuckles, sawtoothed catch.
	blade("steel", {"y": 0.066, "L": 0.27, "ht": 0.0052, "bev": 0.4, "fw": [[0, 0.24], [0.45, 0.16], [0.52, 0.04]], "fd": [[0, 0.5], [0.45, 0.35], [0.52, 0.0]],
		"r": [[0, 0.012], [0.1, 0.0155], [0.7, 0.011], [1, 0]],
		"el": func(t: float) -> float: return -0.0042 * maxf(0.0, sin(t * 95.0)) if t > 0.12 and t < 0.5 else 0.0, "n": 44})
	cross("bronze", 0.058, 0.062, 0.0065, 0.03, "ball")
	at(Vector3(0.012, 0, 0), Basis(Y, PI * 0.5), func():
		var sail := shape([Vector3(-0.034, 0.052, 1), Vector2(-0.03, 0.005), Vector3(0, -0.058, 1), Vector2(0.03, 0.005), Vector3(0.034, 0.052, 1)])
		var holes := []
		for h: Vector3 in [Vector3(-0.0135, 0.03, 0.0062), Vector3(0.0135, 0.03, 0.0062), Vector3(0, 0.006, 0.0075), Vector3(0, -0.021, 0.0045)]:
			holes.append(circle(Vector2(h.x, h.y), h.z, 8, 1.3))
		at(Vector3(0, 0, 0.024), Basis(X, 0.22), func(): plate("bronze", sail, 0.0014, {"bev": 0.0016, "holes": holes})))
	grip("wire", -0.05, 0.05, 0.0145, "leather", "silver")
	pommel("bronze", -0.05, "scent", 0.85)
	collar("bronze", 0.05, 0.0135)
	runes("steel", 0.21, 0.29, 0.0045, 0.012)
	mark("Tip", Vector3(0, 0.336, 0))
	return 0.336


func ghostfang() -> float:
	# A hooked obsidian fang growing out of smoke-wisps, light in its cracks.
	blade("obsidian#blade", {"y": 0.066, "L": 0.29, "ht": 0.0065, "bev": 0.36, "fw": 0.06, "fd": -0.05, "cz": 0.9,
		"r": [[0, 0.013], [0.12, 0.021], [0.45, 0.0165], [0.8, 0.008], [1, 0]], "l": [[0, 0.012], [0.3, 0.015], [0.7, 0.01], [1, 0]],
		"cx": [[0, 0], [0.3, -0.006], [0.7, 0.004], [1, 0.034]],
		"er": func(t: float) -> float: return 0.0022 * sin(t * 40.0) * (1.0 - t)})
	orn("obsidian#blade", "cracks", {"scale": 75.0, "color": glow_col("shadow"), "energy": 1.7, "u0": 0.07, "u1": 0.27})
	both_x(func():
		tb("darksteel", [Vector3(0, 0.06, 0), Vector3(0.026, 0.056, 0), Vector3(0.044, 0.072, 0), Vector3(0.036, 0.096, 0), Vector3(0.028, 0.088, 0)], [[0, 0.0075], [0.6, 0.005], [1, 0.001]])
		tb("darksteel", [Vector3(0.012, 0.058, 0), Vector3(0.032, 0.044, 0), Vector3(0.05, 0.05, 0), Vector3(0.058, 0.064, 0)], [[0, 0.005], [1, 0.0008]])
		tb("darksteel", [Vector3(0.008, 0.066, 0.004), Vector3(0.019, 0.09, 0.005), Vector3(0.012, 0.115, 0.004), Vector3(0.018, 0.135, 0.002)], [[0, 0.004], [1, 0.0006]], {"sides": 5}))
	loft("darksteel", [[0.046, 0, 0, 0.013, 0.011], [0.058, 0, 0, 0.018, 0.0135], [0.072, 0, 0, 0.012, 0.009]], 10)
	both_z(func(): gem("shadow", Vector3(0, 0.059, 0.0125), Z, 0.0058, "darksteel"))
	grip("diamond", -0.052, 0.047, 0.0145, "plain:dark", "cloth_violet")
	loft("darksteel", [[-0.052, 0, 0, 0.014, 0.012], [-0.062, 0, 0, 0.015, 0.012], [-0.078, 0.004, 0, 0.009, 0.008], [-0.102, 0.014, 0, 0.0008, 0.0008]], 8)
	mark("Tip", Vector3(0.034, 0.356, 0))
	return 0.356


func widows_kiss() -> float:
	# A black stiletto; a gold spider holds it, eight legs for a guard.
	blade("obsidian", {"y": 0.07, "L": 0.31, "ht": [[0, 0.0065], [1, 0.003]], "bev": 0.4, "fw": [[0, 0.3], [0.7, 0.2], [0.8, 0.03]], "fd": [[0, 0.6], [0.7, 0.5], [0.8, 0]], "kf": "glow_blood",
		"r": [[0, 0.0085], [0.08, 0.0125], [0.5, 0.0085], [1, 0]]})
	ball("gold", Vector3(0, 0.058, 0), 0.0135, 14, Vector3(1.0, 1.25, 0.95))
	ball("gold", Vector3(0, 0.078, 0), 0.0085, 10, Vector3(1.0, 1.0, 1.0))
	both_z(func():
		both_x(func():
			for i in 4:
				var a := lerpf(-0.75, 1.15, i / 3.0)
				var d := Vector3(cos(a), sin(a), 0)
				var o := Vector3(0.006, 0.064 + i * 0.004, 0.006)
				tb("gold", [o, o + d * 0.026 + Vector3(0, 0.012, 0.006), o + d * 0.05 + Vector3(0, -0.002 + 0.006 * i, 0.001)], [[0, 0.0028], [0.5, 0.0024], [1, 0.0006]], {"sides": 5})
				stud("gold", o + d * 0.026 + Vector3(0, 0.0125, 0.006), Vector3(0, 1, 0.5), 0.0032, 0.8, 6))
		for e: Vector2 in [Vector2(0.0028, 0.081), Vector2(-0.0028, 0.081)]:
			ball("glow_blood", Vector3(e.x, e.y, 0.0075), 0.0016, 6, Vector3.ONE, HI))
	# The hourglass on its belly.
	both_z(func():
		plate("glow_blood", PackedVector2Array([Vector2(-0.0045, 0.05), Vector2(0.0045, 0.05), Vector2(0.001, 0.058), Vector2(0.0045, 0.066), Vector2(-0.0045, 0.066), Vector2(-0.001, 0.058)]), 0.0138))
	grip("wire", -0.055, 0.045, 0.0135, "cloth_crimson", "gold")
	pommel("gold", -0.055, "pear", 0.62)
	gem("blood", Vector3(0, -0.088, 0), -Y, 0.007, "gold")
	runes("obsidian", 0.1, 0.29, 0.0055, 0.016)
	mark("Tip", Vector3(0, 0.38, 0))
	return 0.38


# --- shortswords --------------------------------------------------------------------

func rusted_shortsword() -> float:
	# Bitten, notched, the tip snapped off slantwise, rags for a grip.
	var nick := func(t: float) -> float:
		var v := 0.0015 * sin(t * 61.0) * sin(t * 23.0)
		for q: Vector2 in [Vector2(0.22, 0.007), Vector2(0.47, 0.004), Vector2(0.63, 0.010), Vector2(0.86, 0.005)]:
			v -= q.y * exp(-pow((t - q.x) * 55.0, 2.0))
		return v
	blade("rust", {"y": 0.074, "L": 0.52, "n": 54, "ht": 0.0055, "bev": 0.3, "fw": [[0, 0.3], [0.7, 0.2], [0.8, 0.03]], "fd": [[0, 0.45], [0.7, 0.3], [0.8, 0]],
		"r": [[0, 0.026], [0.9, 0.024], [1, 0.0225]], "l": [[0, 0.026], [0.86, 0.024], [0.93, 0.012], [1, -0.014]],
		"er": nick, "el": func(t: float) -> float: return float(nick.call(1.07 - t)) * 0.8 if t < 0.85 else 0.0})
	cross("iron", 0.064, 0.074, 0.0085, 0.0, "")
	at(Vector3(-0.045, 0.064, 0), Basis(Z, -0.3), func(): tb("rust", [Vector3(0.01, 0, 0), Vector3(-0.034, 0.004, 0)], [[0, 0.0095], [1, 0.007]], {"flat": true, "sides": 6}))
	grip("wrap", -0.06, 0.055, 0.0165, "leather")
	coil("plain:cloth_ivory", -0.02, 0.045, 0.0178, 3.4, [[0, 0.002], [0.5, 0.004], [1, 0.002]], {"sq": Vector2(1, 0.82), "sides": 4})
	ribbon("plain:cloth_ivory", [Vector3(0.015, -0.015, 0.008), Vector3(0.03, -0.04, 0.012), Vector3(0.026, -0.075, 0.008), Vector3(0.034, -0.1, 0.01)], 0.013)
	pommel("rust", -0.06, "nut", 0.85)
	orn("iron", "hammer", {"scale": 130.0})
	runes("rust", 0.11, 0.45, 0.011, 0.034)
	mark("Tip", Vector3(0.01, 0.594, 0))
	return 0.594


func wardens_shortsword() -> float:
	# Garrison issue: broad fuller, tower stamp, a peaked crossguard.
	blade("steel", {"y": 0.075, "L": 0.57, "ht": 0.0056, "fw": [[0, 0.3], [0.55, 0.26], [0.66, 0.03]], "fd": [[0, 0.55], [0.55, 0.45], [0.66, 0]],
		"r": [[0, 0.029], [0.75, 0.0255], [0.9, 0.016], [1, 0]]})
	plate("iron", shape([Vector3(-0.076, 0.058, 1), Vector2(-0.03, 0.054), Vector2(0.03, 0.054), Vector3(0.076, 0.058, 1), Vector3(0.076, 0.072, 1), Vector3(0.02, 0.07, 1), Vector3(0, 0.094, 1), Vector3(-0.02, 0.07, 1), Vector3(-0.076, 0.072, 1)]),
		0.0115, {"bev": 0.0035, "e": 0.006})
	both_z(func(): plate("bronze", _tower(Vector2(0, 0.058), 0.021), 0.0126, {"bev": 0.0005}))
	both_x(func(): stud("bronze", Vector3(0.064, 0.065, 0.0095), Z, 0.0035))
	grip("strap", -0.06, 0.055, 0.0165, "leather_red", "leather_dark")
	collar("iron", 0.055, 0.0155)
	pommel("iron", -0.06, "wheel", 0.95)
	runes("steel", 0.11, 0.42, 0.010, 0.034)
	mark("Tip", Vector3(0, 0.645, 0))
	return 0.645


func _tower(c: Vector2, h: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.36, 0), Vector2(0.36, 0), Vector2(0.27, 0.62), Vector2(0.4, 0.68), Vector2(0.4, 1.0), Vector2(0.2, 1.0), Vector2(0.2, 0.84), Vector2(0.09, 0.84), Vector2(0.09, 1.0),
			Vector2(-0.09, 1.0), Vector2(-0.09, 0.84), Vector2(-0.2, 0.84), Vector2(-0.2, 1.0), Vector2(-0.4, 1.0), Vector2(-0.4, 0.68), Vector2(-0.27, 0.62)]:
		o.append(c + p * h)
	return o


func gatewarden_gladius() -> float:
	# Wasp-waisted Roman lines, a bronze half-moon guard like the Gate's arch.
	blade("wallsteel", {"y": 0.09, "L": 0.55, "ht": 0.0065, "bev": 0.3, "fw": 0.045, "fd": -0.12, "cz": 0.88,
		"r": [[0, 0.036], [0.35, 0.0285], [0.68, 0.036], [0.78, 0.034], [1, 0]]})
	loft("bronze", [[0.055, 0, 0, 0.026, 0.015], [0.068, 0, 0, 0.046, 0.023], [0.082, 0, 0, 0.052, 0.024], [0.092, 0, 0, 0.044, 0.018], [0.096, 0, 0, 0.034, 0.008]], 18, 2.6)
	both_z(func():
		plate("darkwood", shape([Vector3(-0.03, 0.068, 1), Vector2(0, 0.063), Vector3(0.03, 0.068, 1), Vector2(0.022, 0.083), Vector2(0, 0.088), Vector2(-0.022, 0.083)]), 0.0245, {"bev": 0.001})
		for i in 5:
			stud("bronze", Vector3(-0.024 + i * 0.012, 0.074, 0.0243), Z, 0.0026, 0.8, 6))
	turn("leather_red", -0.055, [[0.014, 0], [0.0175, 0.01], [0.0175, 0.02], [0.0145, 0.027], [0.0178, 0.038], [0.0178, 0.05], [0.0145, 0.057], [0.0178, 0.068], [0.0178, 0.08], [0.0145, 0.087], [0.0165, 0.098], [0.0155, 0.11]], 12, Vector2(1, 0.85))
	for i in 3:
		coil("bronze", -0.0288 + i * 0.03, -0.0272 + i * 0.03, 0.0152, 2.0, 0.0012, {"sq": Vector2(1, 0.86)})
	ball("bronze", Vector3(0, -0.076, 0), 0.0245, 16, Vector3(1, 0.86, 0.9))
	stud("bronze", Vector3(0, -0.096, 0), -Y, 0.008, 1.1)
	runes("wallsteel", 0.14, 0.46, 0.012, 0.036)
	mark("Tip", Vector3(0, 0.64, 0))
	return 0.64


func wallsong() -> float:
	# Folded from a nail of the First Gate: the nail's square head is the
	# pommel, its shank runs up the blade, and tuning-fork tines make it hum.
	blade("silver", {"y": 0.075, "L": 0.61, "ht": 0.0062, "bev": 0.3, "fw": [[0, 0.34], [0.62, 0.24], [0.7, 0.03]], "fd": [[0, 0.7], [0.62, 0.55], [0.7, 0]], "kf": "wallsteel",
		"r": [[0, 0.02], [0.06, 0.03], [0.14, 0.031], [0.8, 0.026], [0.93, 0.015], [1, 0]],
		"er": func(t: float) -> float: return -0.006 * exp(-pow((t - 0.1) * 40.0, 2.0)), "el": func(t: float) -> float: return -0.006 * exp(-pow((t - 0.1) * 40.0, 2.0))})
	at(Vector3(0, 0.075, 0), Basis(), func(): turn("darksteel", 0.0, [[0.012, 0.0], [0.0105, 0.12], [0.007, 0.26], [0.0, 0.38]], 4, Vector2(0.8, 0.62), true, HI))
	both_x(func():
		tb("gold", [Vector3(0.0, 0.064, 0), Vector3(0.036, 0.058, 0), Vector3(0.062, 0.066, 0), Vector3(0.066, 0.1, 0), Vector3(0.056, 0.17, 0)], [[0, 0.0095], [0.4, 0.0065], [0.6, 0.0055], [1, 0.0035]], {"sides": 8})
		ball("gold", Vector3(0.056, 0.174, 0), 0.0058, 8)
		ring("gold", Vector3(0.036, 0.0585, 0), X, 0.0085, 0.0022, 5, 12))
	loft("gold", [[0.05, 0, 0, 0.015, 0.013], [0.06, 0, 0, 0.022, 0.0165], [0.07, 0, 0, 0.022, 0.0165], [0.08, 0, 0, 0.015, 0.0115]], 12, 3)
	both_z(func(): gem("relic", Vector3(0, 0.065, 0.0155), Z, 0.0085, "gold"))
	grip("wire", -0.06, 0.052, 0.0158, "cloth_midnight", "gold")
	at(Vector3(0, -0.062, 0), Basis(Y, PI / 4), func(): turn("darksteel", 0.0, [[0.0, -0.026], [0.02, -0.025], [0.03, -0.018], [0.03, -0.01], [0.015, 0.0], [0.014, 0.004]], 4, Vector2.ONE, true))
	runes("silver", 0.17, 0.52, 0.02, 0.038)
	mark("Tip", Vector3(0, 0.685, 0))
	return 0.685


# --- longswords -----------------------------------------------------------------------

func arming_sword() -> float:
	# The honest knight's sword: long fuller, ringed wheel pommel, chappe.
	blade("steel", {"y": 0.095, "L": 0.86, "n": 30, "ht": 0.0058, "fw": [[0, 0.3], [0.6, 0.24], [0.7, 0.03]], "fd": [[0, 0.6], [0.6, 0.5], [0.7, 0]],
		"r": [[0, 0.03], [0.7, 0.0235], [0.9, 0.0145], [1, 0]]})
	cross("steel#hilt", 0.088, 0.1, 0.0078, 0.012, "flare")
	grip("strap", -0.085, 0.08, 0.0165, "leather_dark", "leather")
	coil("leather", 0.0, 0.006, 0.0172, 3.0, 0.0018, {"sq": Vector2(1, 0.8)})
	collar("steel#hilt", 0.079, 0.0152)
	pommel("steel#hilt", -0.085, "wheel", 1.12)
	both_z(func():
		at(Vector3(0, -0.122, 0.0165), Basis(), func():
			for i in 4:
				at(Vector3.ZERO, Basis(Z, PI * 0.5 * i), func(): plate("bronze", shape([Vector3(0, 0, 1), Vector2(0.005, 0.007), Vector3(0, 0.0125, 1), Vector2(-0.005, 0.007)], 3), 0.0012, {"bev": 0.0008})))
		leaf("leather_dark", Vector3(0, 0.094, 0.006), Y, Z, 0.034, 0.05, {"fold": 0.1, "curl": 0.0, "w": [[0, 1], [0.6, 0.8], [1, 0.1]]}))
	runes("steel", 0.14, 0.62, 0.010, 0.036)
	mark("Tip", Vector3(0, 0.955, 0))
	return 0.955


func climbers_bastard_sword() -> float:
	# A mountaineer's hand-and-a-half: piton quillons, rope grip, a karabiner ring.
	blade("steel", {"y": 0.135, "L": 0.97, "n": 30, "ht": 0.0066, "bev": 0.34, "fw": [[0, 0.16], [0.35, 0.12], [0.42, 0.04]], "fd": [[0, 0.5], [0.35, 0.4], [0.42, -0.08]], "cz": 0.92,
		"r": [[0, 0.021], [0.14, 0.021], [0.17, 0.031], [0.7, 0.024], [0.92, 0.012], [1, 0]]})
	both_x(func():
		tb("iron", [Vector3(0, 0.124, 0), Vector3(0.05, 0.124, 0), Vector3(0.09, 0.119, 0), Vector3(0.115, 0.104, 0)], [[0, 0.0095], [0.7, 0.007], [1, 0.0012]], {"sides": 4, "flat": true})
		ring("iron", Vector3(0.052, 0.1235, 0), Z, 0.0115, 0.0032, 6, 14)
		plate("steel", shape([Vector3(0.018, 0.262, 1), Vector2(0.03, 0.272), Vector3(0.046, 0.296, 1), Vector3(0.028, 0.302, 1), Vector3(0.018, 0.298, 1)]), 0.0035, {"bev": 0.003}))
	loft("iron", [[0.108, 0, 0, 0.0145, 0.012], [0.12, 0, 0, 0.02, 0.0145], [0.132, 0, 0, 0.019, 0.013], [0.146, 0, 0, 0.0225, 0.0075]], 10, 3.2)
	grip("cord", -0.12, 0.108, 0.0162, "leather", "string")
	turn("leather_dark", -0.02, [[0.0165, 0], [0.0195, 0.003], [0.0195, 0.022], [0.0165, 0.025]], 12, Vector2(1, 0.82))
	turn("iron", -0.12, [[0.0, -0.045], [0.011, -0.043], [0.02, -0.03], [0.02, -0.018], [0.0145, -0.006], [0.016, 0.0]], 8, Vector2.ONE, true)
	ring("steel", Vector3(0, -0.176, 0), Z, 0.0125, 0.0026, 6, 16)
	tb("string", [Vector3(0.01, -0.186, 0), Vector3(0.028, -0.21, 0.006), Vector3(0.02, -0.25, 0.004), Vector3(0.026, -0.275, 0.0)], 0.0026, {"sides": 5})
	runes("steel", 0.32, 0.86, 0.010, 0.036)
	mark("Tip", Vector3(0, 1.105, 0))
	mark("OffGrip", Vector3(0, -0.085, 0))
	return 1.105


func wallsteel_longsword() -> float:
	# Blue folded steel with a gold knotwork spine and spade quillons.
	blade("wallsteel", {"y": 0.095, "L": 0.87, "n": 30, "ht": 0.006, "fw": [[0, 0.42], [0.55, 0.38], [0.66, 0.04]], "fd": [[0, 0.45], [0.55, 0.4], [0.66, 0]], "kf": "wallsteel#fuller",
		"r": [[0, 0.033], [0.05, 0.0305], [0.75, 0.0255], [0.92, 0.0145], [1, 0]]})
	orn("wallsteel#fuller", "knot", {"scale": 52.0, "u0": 0.12, "u1": 0.55, "half_w": 0.0082, "fill": 0.95, "color": Color(0.95, 0.74, 0.34)})
	cross("gold", 0.086, 0.088, 0.0075, 0.014, "spade")
	both_z(func():
		plate("gold", shape([Vector3(-0.014, 0.09, 1), Vector3(0.014, 0.09, 1), Vector2(0.012, 0.112), Vector3(0, 0.135, 1), Vector2(-0.012, 0.112)]), 0.0068, {"bev": 0.003})
		plate("cloth_midnight", shape([Vector3(0, 0.076, 1), Vector2(0.008, 0.086), Vector3(0, 0.096, 1), Vector2(-0.008, 0.086)]), 0.0125, {"bev": 0.001}))
	grip("wire", -0.085, 0.076, 0.0165, "cloth_midnight", "gold")
	pommel("gold", -0.085, "wheel", 1.05)
	both_z(func(): plate("wallsteel", circle(Vector2(0, -0.1197), 0.0088, 14), 0.0165, {"bev": 0.001}))
	runes("wallsteel", 0.60, 0.86, 0.010, 0.032)
	mark("Tip", Vector3(0, 0.965, 0))
	return 0.965


func argent_oath() -> float:
	# White wings folded round a sky-stone; a feather is cut down the blade.
	blade("silver", {"y": 0.1, "L": 0.9, "n": 30, "ht": 0.006, "bev": 0.3, "fw": [[0, 0.1], [0.2, 0.2], [0.55, 0.16], [0.75, 0.03]], "fd": [[0, 0.3], [0.2, 0.55], [0.75, 0]],
		"r": [[0, 0.022], [0.08, 0.0345], [0.2, 0.029], [0.8, 0.026], [0.93, 0.0145], [1, 0]]})
	orn("silver", "scroll", {"scale": 38.0, "u0": 0.17, "u1": 0.42, "half_w": 0.0155, "dark": 0.0, "fill": 0.8, "color": Color(0.93, 0.74, 0.38)})
	both_x(func(): _wing("gold", 0.086, 0.115, 0.075, 6, "silver"))
	loft("gold", [[0.07, 0, 0, 0.0145, 0.012], [0.085, 0, 0, 0.021, 0.0165], [0.102, 0, 0, 0.016, 0.012], [0.128, 0, 0, 0.002, 0.0072]], 12, 2.4)
	both_z(func(): gem("metal", Vector3(0, 0.087, 0.0155), Z, 0.0092, "gold", 8))
	grip("wire", -0.085, 0.072, 0.0162, "cloth_ivory", "gold")
	turn("gold", -0.085, [[0.0, -0.052], [0.006, -0.05], [0.012, -0.043], [0.0215, -0.034], [0.0225, -0.026], [0.014, -0.012], [0.0165, -0.005], [0.0145, 0.0]], 16)
	both_x(func(): both_z(func(): leaf("silver", Vector3(0.008, -0.092, 0.012), Vector3(0.3, -1, 0.05), Vector3(0.4, 0, 1), 0.036, 0.018, {"curl": -0.18, "n": 4})))
	gem("metal", Vector3(0, -0.137, 0), -Y, 0.0065, "gold")
	runes("silver", 0.46, 0.84, 0.0105, 0.034)
	mark("Tip", Vector3(0, 1.0, 0))
	return 1.0


func edge_of_the_hollow() -> float:
	# Mostly not there: the middle of the blade is missing, two dark edges
	# lean together over a hanging splinter of night.
	var full := shape([Vector3(-0.03, 0.1, 1), Vector2(-0.034, 0.3), Vector2(-0.030, 0.62), Vector2(-0.024, 0.86), Vector3(0, 1.045, 1), Vector2(0.024, 0.86), Vector2(0.030, 0.62), Vector2(0.034, 0.3), Vector3(0.03, 0.1, 1)], 6)
	var h1 := shape([Vector3(0, 0.17, 1), Vector2(0.0145, 0.27), Vector2(0.013, 0.42), Vector3(0, 0.52, 1), Vector2(-0.013, 0.42), Vector2(-0.0145, 0.27)], 4)
	var h2 := shape([Vector3(0, 0.56, 1), Vector2(0.012, 0.64), Vector2(0.0105, 0.75), Vector3(0, 0.84, 1), Vector2(-0.0105, 0.75), Vector2(-0.012, 0.64)], 4)
	plate("obsidian#blade", full, 0.0052, {"bev": 0.0105, "e": 0.0004, "holes": [h1, h2], "kh": "glow_shadow", "ke": "gleam_shadow"})
	orn("obsidian#blade", "stars", {"scale": 95.0, "energy": 2.6, "dark": 0.0, "color": Color(0.8, 0.7, 1.0)})
	for s: Array in [[0.345, 0.115, 0.0062], [0.70, 0.085, 0.0052]]:
		at(Vector3(0, s[0], 0), Basis(Y, 0.6), func():
			turn("obsidian", 0.0, [[0.0, -float(s[1])], [s[2], 0.0], [0.0, s[1]]], 4, Vector2.ONE, true, HI))
	for i in 7:
		var sx := 1.0 if i % 2 == 0 else -1.0
		crystal("obsidian" if i % 3 else "glow_shadow", Vector3(sx * (0.036 + 0.004 * (i % 3)), 0.5 + i * 0.075, 0.004 * sx), Vector3(sx * 0.35, 1, 0.1), 0.03 + 0.006 * (i % 3), 0.0042, 4, i)
	both_x(func():
		tb("obsidian", [Vector3(0, 0.086, 0), Vector3(0.05, 0.075, 0), Vector3(0.1, 0.094, 0), Vector3(0.118, 0.15, 0), Vector3(0.1, 0.19, 0)], [[0, 0.011], [0.5, 0.008], [1, 0.0008]], {"sides": 5, "flat": true})
		tb("obsidian", [Vector3(0.07, 0.078, 0), Vector3(0.098, 0.062, 0), Vector3(0.12, 0.04, 0)], [[0, 0.006], [1, 0.0006]], {"sides": 5, "flat": true}))
	loft("obsidian", [[0.07, 0, 0, 0.015, 0.013], [0.088, 0, 0, 0.026, 0.018], [0.108, 0, 0, 0.018, 0.009]], 8, 2.0, true)
	both_z(func(): gem("shadow", Vector3(0, 0.089, 0.0165), Z, 0.0105, "darksteel", 6))
	grip("diamond", -0.088, 0.072, 0.0162, "plain:dark", "cloth_violet")
	for i in 5:
		var a := TAU * i / 5.0
		tb("obsidian", [Vector3(cos(a) * 0.013, -0.088, sin(a) * 0.013), Vector3(cos(a) * 0.026, -0.108, sin(a) * 0.026), Vector3(cos(a) * 0.007, -0.142, sin(a) * 0.007)], [[0, 0.005], [1, 0.0008]], {"sides": 5})
	ball("glow_shadow", Vector3(0, -0.113, 0), 0.0125, 10, Vector3.ONE, HI)
	mark("Tip", Vector3(0, 1.045, 0))
	return 1.045


func holts_masterwork() -> float:
	# No gem, no glow. Three fullers, a compound hilt, everything exactly right.
	blade("wallsteel", {"y": 0.1, "L": 0.93, "n": 34, "ht": 0.0064, "bev": 0.26, "fw": [[0, 0.13], [0.72, 0.09], [0.78, 0.03]], "fd": [[0, 0.6], [0.72, 0.5], [0.78, -0.05]],
		"r": [[0, 0.022], [0.075, 0.022], [0.085, 0.0325], [0.75, 0.0255], [0.93, 0.0135], [1, 0]]})
	both_z(func(): both_x(func():
		tb("wallsteel", [Vector3(0.0115, 0.2, 0.0046), Vector3(0.0105, 0.42, 0.0042), Vector3(0.009, 0.56, 0.0032)], [[0, 0.0003], [0.1, 0.0016], [0.9, 0.0013], [1, 0.0002]], {"sides": 5, "col": DEEP})))
	both_x(func():
		tb("gold", [Vector3(0, 0.09, 0), Vector3(0.055, 0.089, 0), Vector3(0.1, 0.1, 0), Vector3(0.118, 0.118, 0)], [[0, 0.0085], [0.5, 0.006], [1, 0.007]], {"sides": 10})
		loft("gold", [[0.111, 0.1175, 0, 0.0065, 0.0065], [0.119, 0.119, 0, 0.0115, 0.009], [0.128, 0.121, 0, 0.0085, 0.007], [0.134, 0.122, 0, 0.002, 0.002]], 10)
		ring("gold", Vector3(0.056, 0.089, 0), X, 0.0074, 0.0017, 5, 14)
		tb("gold", [Vector3(0.012, 0.094, 0), Vector3(0.036, 0.112, 0), Vector3(0.036, 0.14, 0), Vector3(0.022, 0.152, 0)], [[0, 0.004], [1, 0.0032]]))
	both_z(func():
		tb("gold", [Vector3(-0.045, 0.09, 0.002), Vector3(-0.03, 0.1, 0.028), Vector3(0, 0.104, 0.037), Vector3(0.03, 0.1, 0.028), Vector3(0.045, 0.09, 0.002)], 0.0036)
		plate("gold", shape([Vector3(-0.011, 0.094, 1), Vector3(0.011, 0.094, 1), Vector2(0.0095, 0.13), Vector3(0, 0.165, 1), Vector2(-0.0095, 0.13)]), 0.0072, {"bev": 0.003})
		plate("wallsteel", _hammer_mark(Vector2(0, 0.112), 0.011), 0.0078))
	loft("gold", [[0.076, 0, 0, 0.0145, 0.012], [0.086, 0, 0, 0.0195, 0.015], [0.098, 0, 0, 0.0165, 0.011]], 12, 3)
	grip("wire", -0.092, 0.078, 0.0165, "leather_dark", "gold")
	turn("gold", -0.02, [[0.0162, 0], [0.018, 0.002], [0.0162, 0.004], [0.018, 0.006], [0.0162, 0.008]], 14, Vector2(1, 0.8))
	pommel("gold", -0.092, "scent", 1.05)
	runes("wallsteel", 0.66, 0.90, 0.010, 0.03)
	mark("Tip", Vector3(0, 1.03, 0))
	return 1.03


func _hammer_mark(c: Vector2, h: float) -> PackedVector2Array:
	var o := PackedVector2Array()
	for p: Vector2 in [Vector2(-0.1, -0.5), Vector2(0.1, -0.5), Vector2(0.1, 0.12), Vector2(0.42, 0.12), Vector2(0.42, 0.5), Vector2(-0.3, 0.5), Vector2(-0.5, 0.3), Vector2(-0.3, 0.12), Vector2(-0.1, 0.12)]:
		o.append(c + p * h)
	return o


func vels_last_dawn() -> float:
	# A king's sword: the sun comes up behind the guard and runs up the fuller.
	blade("silver", {"y": 0.1, "L": 0.95, "n": 32, "ht": 0.0064, "bev": 0.28, "fw": [[0, 0.3], [0.8, 0.16], [0.9, 0.03]], "fd": [[0, 0.5], [0.8, 0.4], [0.9, 0]], "kf": "gleam_holy",
		"r": [[0, 0.025], [0.1, 0.036], [0.3, 0.029], [0.75, 0.0265], [0.85, 0.0285], [1, 0]]})
	both_z(func():
		at(Vector3(0, 0.1, 0.0068), Basis(), func():
			for i in 9:
				var a := lerpf(0.0, PI, i / 8.0)
				var long := i % 2 == 0
				at(Vector3.ZERO, Basis(Z, a - PI * 0.5), func():
					plate("gold", shape([Vector3(-0.0052, 0.016, 1), Vector2(-0.0055, 0.03), Vector3(0, 0.082 if long else 0.055, 1), Vector2(0.0055, 0.03), Vector3(0.0052, 0.016, 1)], 3), 0.0022, {"bev": 0.0024}))
			plate("gold", circle(Vector2.ZERO, 0.0215, 20), 0.0058, {"bev": 0.003})
			gem("holy", Vector3(0, 0, 0.0055), Z, 0.0125, "gold", 10)))
	both_x(func():
		tb("gold", [Vector3(0, 0.086, 0), Vector3(0.05, 0.082, 0), Vector3(0.095, 0.07, 0), Vector3(0.115, 0.078, 0), Vector3(0.11, 0.094, 0)], [[0, 0.01], [0.5, 0.007], [1, 0.0035]], {"sides": 8})
		stud("glow_holy", Vector3(0.107, 0.081, 0), Y, 0.0055, 1.0))
	grip("wire", -0.09, 0.08, 0.0165, "cloth_crimson", "gold")
	# A crown for a pommel.
	turn("gold", -0.09, [[0.0, -0.024], [0.021, -0.023], [0.024, -0.018], [0.0215, -0.012], [0.015, -0.004], [0.015, 0.0]], 16)
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("gold", [d * 0.021 + Vector3(0, -0.11, 0), d * 0.024 + Vector3(0, -0.125, 0), d * 0.019 + Vector3(0, -0.138, 0)], [[0, 0.0055], [1, 0.0008]], {"sides": 5})
		stud("gold", d * 0.019 + Vector3(0, -0.138, 0), -Y, 0.003, 1.2, 6)
	ball("cloth_crimson", Vector3(0, -0.116, 0), 0.0165, 12)
	runes("gleam_holy", 0.24, 0.8, 0.0075, 0.026)
	mark("Tip", Vector3(0, 1.05, 0))
	return 1.05


func last_gale() -> float:
	# Windhallow's sword: feathers of a storm bird for a guard, a gust caught in the fuller.
	blade("silver", {"y": 0.1, "L": 0.95, "n": 32, "ht": 0.0064, "bev": 0.28, "fw": [[0, 0.3], [0.8, 0.16], [0.9, 0.03]], "fd": [[0, 0.5], [0.8, 0.4], [0.9, 0]], "kf": "gleam_water",
		"r": [[0, 0.025], [0.1, 0.036], [0.3, 0.029], [0.75, 0.0265], [0.85, 0.0285], [1, 0]]})
	both_z(func():
		at(Vector3(0, 0.1, 0.0068), Basis(), func():
			for i in 9:
				var a := lerpf(0.0, PI, i / 8.0)
				var long := i % 2 == 0
				at(Vector3.ZERO, Basis(Z, a - PI * 0.5), func():
					plate("silver", shape([Vector3(-0.0052, 0.016, 1), Vector2(-0.0055, 0.03), Vector3(0, 0.082 if long else 0.055, 1), Vector2(0.0055, 0.03), Vector3(0.0052, 0.016, 1)], 3), 0.0022, {"bev": 0.0024}))
			plate("silver", circle(Vector2.ZERO, 0.0215, 20), 0.0058, {"bev": 0.003})
			gem("storm", Vector3(0, 0, 0.0055), Z, 0.0125, "silver", 10)))
	both_x(func():
		for i in 5:      # long feathers, swept up and out
			var y := 0.074 + i * 0.006
			var far := 0.128 - i * 0.017
			tb("silver", [Vector3(0.012, y, 0), Vector3(far * 0.55, y + 0.004 + i * 0.005, 0), Vector3(far, y + 0.03 + i * 0.013, 0)], [[0, 0.0075], [0.6, 0.0062], [1, 0.0008]], {"sides": 6, "sq": Vector2(1.0, 0.6)})
		stud("glow_storm", Vector3(0.03, 0.082, 0.006), Z, 0.0045, 1.0))
	grip("wire", -0.09, 0.08, 0.0165, "cloth_midnight", "silver")
	# A crown for a pommel.
	turn("silver", -0.09, [[0.0, -0.024], [0.021, -0.023], [0.024, -0.018], [0.0215, -0.012], [0.015, -0.004], [0.015, 0.0]], 16)
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("silver", [d * 0.021 + Vector3(0, -0.11, 0), d * 0.024 + Vector3(0, -0.125, 0), d * 0.019 + Vector3(0, -0.138, 0)], [[0, 0.0055], [1, 0.0008]], {"sides": 5})
		stud("silver", d * 0.019 + Vector3(0, -0.138, 0), -Y, 0.003, 1.2, 6)
	ball("cloth_midnight", Vector3(0, -0.116, 0), 0.0165, 12)
	runes("gleam_water", 0.24, 0.8, 0.0075, 0.026)
	mark("Tip", Vector3(0, 1.05, 0))
	return 1.05


# --- sabers ------------------------------------------------------------------------------

func _saber_curve(k: float, L: float) -> Array:
	return [[0, 0.0], [0.25, -k * L * 0.03], [0.5, -k * L * 0.19], [0.75, -k * L * 0.5], [1, -k * L]]


func cavalry_saber() -> float:
	# Officer's sabre: pierced brass shell, knuckle bow, a red sword knot.
	blade("steel", {"y": 0.082, "L": 0.82, "n": 30, "ht": 0.0052, "spine": 0.85, "bev": 0.32, "fw": [[0, 0.42], [0.72, 0.36], [0.8, 0.05]], "fd": [[0, 0.45], [0.72, 0.4], [0.8, 0]],
		"r": [[0, 0.0155], [0.8, 0.015], [0.93, 0.012], [1, 0]], "l": [[0, 0.0155], [0.76, 0.014], [0.8, 0.0165], [1, 0]], "cx": _saber_curve(0.09, 0.82)})
	at(Vector3(0.008, 0.075, 0), Basis(X, PI * 0.5), func():
		var hole := []
		for a: float in [-0.9, 0.0, 0.9]:
			hole.append(circle(Vector2(0.012 + cos(a) * 0.018, sin(a) * 0.024), 0.0058, 8))
		plate("bronze", shape([Vector2(-0.034, 0), Vector2(-0.016, 0.022), Vector2(0.018, 0.038), Vector2(0.046, 0.018), Vector2(0.046, -0.018), Vector2(0.018, -0.038), Vector2(-0.016, -0.022)]), 0.0022, {"bev": 0.002, "holes": hole}))
	tb("bronze", [Vector3(0.048, 0.076, 0), Vector3(0.07, 0.045, 0), Vector3(0.068, -0.01, 0), Vector3(0.045, -0.055, 0), Vector3(0.006, -0.077, 0)], [[0, 0.006], [0.5, 0.0045], [1, 0.0045]], {"sq": Vector2(1.5, 0.8)})
	both_z(func(): tb("bronze", [Vector3(0.03, 0.076, 0.03), Vector3(0.058, 0.04, 0.02), Vector3(0.064, 0.0, 0.004)], [[0, 0.004], [1, 0.0025]]))
	tb("bronze", [Vector3(-0.02, 0.077, 0), Vector3(-0.045, 0.076, 0), Vector3(-0.052, 0.062, 0)], [[0, 0.0055], [1, 0.004]])
	ball("bronze", Vector3(-0.053, 0.06, 0), 0.0068, 9)
	grip("wire", -0.068, 0.072, 0.0158, "leather_dark", "bronze")
	loft("bronze", [[-0.084, 0.004, 0, 0.007, 0.007], [-0.078, 0.0, 0, 0.0165, 0.0135], [-0.066, -0.003, 0, 0.0165, 0.0135], [-0.02, -0.0125, 0, 0.004, 0.008], [0.06, -0.0125, 0, 0.0035, 0.007]], 12)
	tb("plain:cloth_crimson", [Vector3(0.055, -0.045, 0), Vector3(0.075, -0.08, 0.004), Vector3(0.072, -0.11, 0)], 0.0024, {"sides": 5})
	at(Vector3(0.072, -0.11, 0), Basis(), func(): turn("plain:cloth_crimson", 0.0, [[0.0085, -0.042], [0.0095, -0.03], [0.005, -0.008], [0.0075, 0.0], [0.0, 0.006]], 9))
	runes("steel", 0.13, 0.46, 0.0085, 0.032)
	mark("Tip", Vector3(-0.074, 0.902, 0))
	return 0.902


func verdant_thornblade() -> float:
	# Grown: a heartwood sabre, bark peeled back from a green edge, thorns
	# down the spine and a briar rose where a guard would be.
	var L := 0.82
	var cx := _saber_curve(0.09, L)
	blade("bark", {"y": 0.08, "L": L, "n": 34, "ht": 0.0078, "spine": 0.7, "bev": 0.42, "ke": "plain:leaf", "fw": 0.1, "fd": -0.1, "cz": 0.9,
		"r": [[0, 0.018], [0.2, 0.0215], [0.75, 0.0225], [0.92, 0.0145], [1, 0]], "l": [[0, 0.015], [0.6, 0.013], [1, 0]], "cx": cx,
		"er": func(t: float) -> float: return 0.0022 * sin(t * 44.0), "el": func(t: float) -> float: return 0.0018 * sin(t * 27.0 + 1.0)})
	orn("bark", "cracks", {"scale": 48.0, "color": glow_col("life"), "energy": 1.1, "u0": 0.1})
	for i in 7:
		var t := 0.1 + i * 0.12
		var p := Vector3(kf(cx, t) - 0.013, 0.08 + t * L, 0)
		tb("bark", [p + Vector3(0.004, -0.012, 0), p + Vector3(-0.012, 0.004, 0), p + Vector3(-0.022 + 0.0015 * i, 0.028, 0)], [[0, 0.0065], [1, 0.0004]], {"sides": 5})
	coil("plain:leaf", 0.045, 0.34, [[0, 0.02], [0.3, 0.023], [1, 0.02]], 3.2, [[0, 0.004], [1, 0.0012]], {"sq": Vector2(1.05, 0.55), "sides": 5})
	for i in 6:
		var y := 0.12 + i * 0.036
		var s := 1.0 if i % 2 == 0 else -1.0
		leaf("leaf", Vector3(s * 0.017, y, 0.007 * s), Vector3(s, 0.9, 0.35 * s), Vector3(0, 0, s), 0.034, 0.018, {"curl": 0.25})
	both_z(func():
		for r in 2:
			for i in 5:
				var a := TAU * (i + 0.5 * r) / 5.0
				leaf("plain:cloth_ivory", Vector3(0, 0.072, 0.013 + r * 0.002), Vector3(cos(a), sin(a), 0.35 + 0.5 * r), Z, 0.022 - r * 0.006, 0.019 - r * 0.004, {"curl": -0.15, "fold": 0.35, "n": 4, "w": [[0, 0.3], [0.6, 1.0], [0.9, 0.8], [1, 0.4]]})
		stud("glow_life", Vector3(0, 0.072, 0.0155), Z, 0.0055, 0.9))
	both_x(func():
		tb("bark", [Vector3(0, 0.064, 0), Vector3(0.032, 0.056, 0.004), Vector3(0.058, 0.07, -0.002), Vector3(0.07, 0.096, 0.002)], [[0, 0.01], [0.6, 0.006], [1, 0.0006]])
		spike("bark", Vector3(0.036, 0.058, 0), Vector3(0.5, -1, 0), 0.018, 0.0035, 5))
	haft("bark", -0.075, 0.06, 0.0155, {"wob": 0.0014, "sides": 9})
	coil("cloth_green", -0.058, 0.044, 0.0162, 6.0, 0.0034, {"sides": 4})
	for i in 5:
		var a := TAU * i / 5.0
		tb("bark", [Vector3(0, -0.07, 0), Vector3(cos(a) * 0.017, -0.088, sin(a) * 0.017), Vector3(cos(a) * 0.006, -0.114, sin(a) * 0.006), Vector3(cos(a + 1.0) * 0.014, -0.13, sin(a + 1.0) * 0.014)], [[0, 0.007], [1, 0.0008]], {"sides": 5})
	ball("glow_life", Vector3(0, -0.095, 0), 0.0095, 8, Vector3.ONE, HI)
	mark("Tip", Vector3(-0.074, 0.9, 0))
	return 0.9


func sunscar_scimitar() -> float:
	# Broad mesa scimitar with a clipped yelman, rings on the spine, a horned grip.
	var L := 0.8
	var cx := [[0, 0.0], [0.3, 0.006], [0.55, -0.012], [0.8, -0.066], [1, -0.135]]
	blade("steel", {"y": 0.08, "L": L, "n": 34, "ht": 0.0056, "spine": 0.8, "bev": 0.3, "fw": [[0, 0.3], [0.58, 0.3], [0.66, 0.04]], "fd": [[0, 0.4], [0.58, 0.35], [0.66, 0]],
		"r": [[0, 0.018], [0.4, 0.0215], [0.72, 0.036], [0.86, 0.031], [1, 0]], "l": [[0, 0.016], [0.6, 0.0175], [0.66, 0.0165], [0.68, 0.027], [0.85, 0.018], [1, 0]], "cx": cx})
	orn("steel", "scroll", {"scale": 30.0, "u0": 0.12, "u1": 0.40, "half_w": 0.0095, "x": 0.004, "fill": 0.9, "color": Color(0.95, 0.72, 0.32)})
	for t: float in [0.72, 0.79, 0.86]:
		ring("gold", Vector3(kf(cx, t) - kf([[0.68, 0.029], [0.85, 0.021], [1, 0]], t), 0.08 + t * L, 0), Z, 0.0085, 0.0016, 5, 14)
	both_x(func():
		tb("gold", [Vector3(0, 0.07, 0), Vector3(0.04, 0.068, 0), Vector3(0.078, 0.058, 0)], [[0, 0.0085], [0.7, 0.0055], [1, 0.0065]], {"sides": 8})
		loft("gold", [[0.047, 0.081, 0, 0.0025, 0.0025], [0.056, 0.0815, 0, 0.0095, 0.008], [0.065, 0.082, 0, 0.0025, 0.0025]], 8))
	both_z(func():
		plate("gold", shape([Vector3(-0.013, 0.07, 1), Vector2(-0.009, 0.05), Vector3(0, 0.03, 1), Vector2(0.009, 0.05), Vector3(0.013, 0.07, 1), Vector2(0.01, 0.095), Vector3(0, 0.125, 1), Vector2(-0.01, 0.095)]), 0.0128, {"bev": 0.005, "e": 0.005})
		stud("plain:cloth_crimson", Vector3(0, 0.074, 0.0125), Z, 0.0065, 0.7, 10))
	loft("leather_red", [[0.055, 0, 0, 0.0145, 0.0115], [0.0, 0.001, 0, 0.0165, 0.013], [-0.045, 0.004, 0, 0.0155, 0.0125], [-0.066, 0.012, 0, 0.0165, 0.013], [-0.08, 0.025, 0, 0.0135, 0.012]], 12)
	coil("gold", -0.045, 0.045, 0.0172, 5.0, 0.0011, {"sq": Vector2(1, 0.8)})
	loft("gold", [[-0.07, 0.016, 0, 0.0165, 0.014], [-0.084, 0.028, 0, 0.0155, 0.0135], [-0.094, 0.044, 0, 0.0105, 0.0105], [-0.095, 0.056, 0, 0.003, 0.004]], 12)
	ring("gold", Vector3(0.046, -0.088, 0), Z, 0.01, 0.0015, 5, 12)
	for i in 3:
		ribbon("plain:cloth_crimson", [Vector3(0.046, -0.096, 0), Vector3(0.056 + i * 0.012, -0.12, 0.004 * i), Vector3(0.05 + i * 0.018, -0.15 + 0.006 * i, 0.002)], 0.008)
	mark("Tip", Vector3(-0.135, 0.88, 0))
	runes("steel", 0.42, 0.72, 0.012, 0.034)
	return 0.88


func stormcut_saber() -> float:
	# The blade is stepped like a lightning fork; the guard is a silver cloud.
	var L := 0.83
	var cx := [[0, 0.0], [0.3, -0.004], [0.34, 0.006], [0.62, -0.02], [0.66, -0.008], [1, -0.075]]
	blade("wallsteel", {"y": 0.084, "L": L, "n": 36, "ht": 0.0054, "spine": 0.7, "bev": 0.34, "fw": [[0, 0.2], [0.9, 0.12], [0.95, 0.03]], "fd": [[0, 0.6], [0.95, 0.2]], "kf": "glow_storm",
		"r": [[0, 0.016], [0.29, 0.0165], [0.31, 0.024], [0.6, 0.0145], [0.63, 0.0215], [0.93, 0.011], [1, 0]], "l": [[0, 0.0155], [0.33, 0.012], [0.36, 0.021], [0.64, 0.011], [0.67, 0.018], [0.93, 0.009], [1, 0]], "cx": cx})
	both_z(func():
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			ball("silver", Vector3(cos(a) * 0.019, 0.073 + sin(a) * 0.009, 0.013), 0.0098, 9, Vector3(1, 0.9, 0.75)))
	tb("silver", [Vector3(0.024, 0.07, 0), Vector3(0.055, 0.058, 0), Vector3(0.047, 0.028, 0), Vector3(0.068, 0.022, 0), Vector3(0.05, -0.022, 0), Vector3(0.056, -0.034, 0), Vector3(0.012, -0.072, 0)], [[0, 0.0075], [0.5, 0.0048], [1, 0.0035]], {"steps": 1, "sides": 6, "flat": true})
	tb("silver", [Vector3(-0.02, 0.074, 0), Vector3(-0.042, 0.082, 0), Vector3(-0.048, 0.072, 0), Vector3(-0.076, 0.088, 0)], [[0, 0.0065], [1, 0.0008]], {"steps": 1, "flat": true, "sides": 6})
	both_z(func(): gem("storm", Vector3(0, 0.074, 0.0205), Z, 0.0078, "silver"))
	grip("wire", -0.068, 0.062, 0.0158, "cloth_midnight", "silver")
	turn("silver", -0.066, [[0.0, -0.032], [0.007, -0.03], [0.017, -0.02], [0.0185, -0.012], [0.014, -0.003], [0.0145, 0.0]], 12)
	gem("storm", Vector3(0, -0.096, 0), -Y, 0.006, "silver")
	runes("wallsteel", 0.13, 0.32, 0.0085, 0.028)
	mark("Tip", Vector3(-0.075, 0.914, 0))
	return 0.914


func dawnwind_saber() -> float:
	# One long feather of light: barbs cut into the back, a sunrise at the hilt.
	var L := 0.86
	var cx := [[0, 0.0], [0.3, 0.004], [0.6, -0.022], [1, -0.12]]
	blade("silver", {"y": 0.084, "L": L, "n": 64, "ht": 0.0052, "bev": 0.4, "fw": 0.05, "fd": -0.35, "cz": 0.85,
		"r": [[0, 0.013], [0.15, 0.019], [0.7, 0.0215], [0.9, 0.014], [1, 0]], "l": [[0, 0.014], [0.2, 0.021], [0.7, 0.024], [0.9, 0.012], [1, 0]], "cx": cx,
		"el": func(t: float) -> float: return -0.012 * pow(fposmod(t * 9.0, 1.0), 3.0) if t > 0.12 and t < 0.92 else 0.0})
	both_z(func():
		tb("gold", [Vector3(0, 0.1, 0.0052), Vector3(kf(cx, 0.3), 0.084 + 0.3 * L, 0.005), Vector3(kf(cx, 0.6), 0.084 + 0.6 * L, 0.0045), Vector3(kf(cx, 0.9), 0.084 + 0.9 * L, 0.003)], [[0, 0.0032], [1, 0.0008]], {"sides": 5})
		at(Vector3(0, 0.076, 0.007), Basis(), func():
			for i in 7:
				var a := lerpf(-0.2, PI + 0.2, i / 6.0)
				at(Vector3.ZERO, Basis(Z, a - PI * 0.5), func(): plate("gold", shape([Vector3(-0.004, 0.01, 1), Vector2(-0.006, 0.026), Vector3(0.004, 0.056 - 0.012 * (i % 2), 1), Vector2(0.0045, 0.024), Vector3(0.004, 0.01, 1)], 3), 0.0022, {"bev": 0.002}))
			gem("holy", Vector3(0, 0, 0.003), Z, 0.0115, "gold", 10)))
	tb("gold", [Vector3(0.012, 0.07, 0), Vector3(0.056, 0.064, 0), Vector3(0.066, 0.02, 0), Vector3(0.05, -0.035, 0), Vector3(0.03, -0.055, 0)], [[0, 0.0075], [1, 0.0012]])
	tb("gold", [Vector3(-0.012, 0.07, 0), Vector3(-0.042, 0.072, 0), Vector3(-0.066, 0.09, 0)], [[0, 0.007], [1, 0.0008]])
	grip("wire", -0.066, 0.064, 0.0156, "cloth_ivory", "gold")
	for i in 4:
		leaf("gold" if i % 2 else "silver", Vector3(0.006 * (i - 1.5), -0.062, 0.003 * (i % 2)), Vector3(0.35 * (i - 1.2), -1, 0), Z, 0.062 - 0.008 * absf(i - 1.5), 0.017, {"curl": 0.0, "fold": 0.2, "rib": "gold"})
	turn("gold", -0.066, [[0.0, -0.014], [0.014, -0.012], [0.0165, -0.005], [0.0145, 0.0]], 12, Vector2(1, 0.8))
	runes("silver", 0.14, 0.5, 0.0095, 0.032)
	mark("Tip", Vector3(-0.12, 0.944, 0))
	return 0.944


# --- rapiers -------------------------------------------------------------------------------

func _swept(key: String, y: float, r: float) -> void:
	# Real swept hilt: quillons, knuckle bow, side rings crossing over the fist.
	tb(key, [Vector3(0.0, y, 0), Vector3(0.06, y + 0.002, 0), Vector3(0.082, y + 0.018, 0)], [[0, r * 1.2], [1, r * 0.8]])
	ball(key, Vector3(0.083, y + 0.021, 0), r * 1.6, 8)
	tb(key, [Vector3(0.0, y, 0), Vector3(-0.07, y - 0.004, 0), Vector3(-0.092, y - 0.022, 0)], [[0, r * 1.2], [1, r * 0.8]])
	ball(key, Vector3(-0.093, y - 0.025, 0), r * 1.6, 8)
	tb(key, [Vector3(0.03, y, 0), Vector3(0.066, y - 0.04, 0), Vector3(0.062, y - 0.1, 0), Vector3(0.012, y - 0.146, 0)], [[0, r], [0.5, r * 0.8], [1, r * 0.8]])
	both_z(func():
		tb(key, [Vector3(0.036, y, 0.002), Vector3(0.026, y + 0.03, 0.026), Vector3(-0.012, y + 0.036, 0.036), Vector3(-0.036, y + 0.012, 0.02), Vector3(-0.04, y, 0.0)], r * 0.75, {"sides": 6})
		tb(key, [Vector3(0.056, y - 0.03, 0.0), Vector3(0.044, y - 0.004, 0.03), Vector3(0.002, y + 0.012, 0.046), Vector3(-0.034, y + 0.0, 0.026), Vector3(-0.044, y - 0.002, 0.002)], r * 0.75, {"sides": 6})
		tb(key, [Vector3(0.016, y, 0), Vector3(0.018, y + 0.026, 0.004), Vector3(0.006, y + 0.04, 0.003)], r * 0.8, {"sides": 6}))


func duelists_rapier() -> float:
	blade("steel", {"y": 0.09, "L": 1.0, "n": 28, "ht": 0.0052, "bev": 0.45, "fw": [[0, 0.4], [0.28, 0.35], [0.36, 0.04]], "fd": [[0, 0.5], [0.28, 0.4], [0.36, 0]],
		"r": [[0, 0.0085], [0.05, 0.0085], [0.06, 0.012], [0.8, 0.007], [1, 0]]})
	_swept("steel#hilt", 0.082, 0.0042)
	loft("steel#hilt", [[0.07, 0, 0, 0.0125, 0.011], [0.082, 0, 0, 0.0145, 0.012], [0.098, 0, 0, 0.011, 0.0085]], 10, 3.0)
	grip("wire", -0.066, 0.07, 0.0142, "leather_dark", "steel")
	turn("steel#hilt", -0.066, [[0.0, -0.048], [0.005, -0.046], [0.0055, -0.041], [0.013, -0.036], [0.0195, -0.024], [0.0165, -0.013], [0.008, -0.007], [0.0125, -0.003], [0.012, 0.0]], 8, Vector2.ONE, true)
	runes("steel", 0.16, 0.36, 0.0055, 0.02)
	mark("Tip", Vector3(0, 1.09, 0))
	return 1.09


func silverthorn() -> float:
	# The swept hilt has gone to briar: silver canes, thorns, a rose in bloom.
	blade("silver", {"y": 0.09, "L": 1.02, "n": 40, "ht": 0.0054, "bev": 0.42, "fw": 0.07, "fd": -0.25, "cz": 0.85,
		"r": [[0, 0.008], [0.06, 0.013], [0.8, 0.0072], [1, 0]],
		"er": func(t: float) -> float: return 0.0055 * pow(maxf(0.0, sin(t * 52.0)), 6.0) if t > 0.1 and t < 0.75 else 0.0,
		"el": func(t: float) -> float: return 0.0055 * pow(maxf(0.0, sin(t * 52.0 + PI)), 6.0) if t > 0.1 and t < 0.75 else 0.0})
	_swept("gold", 0.082, 0.0036)
	coil("bark", 0.05, 0.3, [[0, 0.03], [0.3, 0.02], [1, 0.012]], 4.0, [[0, 0.0034], [1, 0.0008]], {"sides": 5})
	for i in 7:
		var a := i * 2.1
		var q := lerpf(0.026, 0.013, i / 6.0)
		var p := Vector3(cos(a) * q, 0.066 + i * 0.032, sin(a) * q)
		if i % 2:
			spike("bark", p, Vector3(cos(a), 0.5, sin(a)), 0.012, 0.0022, 5)
		leaf("leaf", p, Vector3(cos(a), 0.6, sin(a)), Vector3(-sin(a), 0.4, cos(a)), 0.026, 0.014, {"curl": 0.2, "n": 4})
	at(Vector3(0.05, 0.055, 0.0), along(Vector3(0.8, 0.5, 0)), func():
		for r in 3:
			for i in 5:
				var a := TAU * (i + 0.5 * r) / 5.0
				leaf("plain:cloth_crimson", Vector3(cos(a), 0, sin(a)) * 0.002, Vector3(cos(a) * (1.0 - r * 0.3), 0.35 + r * 0.55, sin(a) * (1.0 - r * 0.3)), Y, 0.022 - r * 0.004, 0.02 - r * 0.004, {"curl": 0.2, "fold": 0.35, "n": 4, "w": [[0, 0.35], [0.6, 1.0], [0.9, 0.8], [1, 0.35]]})
		stud("glow_life", Vector3(0, 0.008, 0), Y, 0.004, 1.2, 7))
	loft("gold", [[0.07, 0, 0, 0.0125, 0.011], [0.082, 0, 0, 0.0145, 0.012], [0.098, 0, 0, 0.011, 0.0085]], 10, 3.0)
	grip("wire", -0.066, 0.07, 0.0142, "cloth_green", "gold")
	turn("gold", -0.066, [[0.009, -0.016], [0.0155, -0.012], [0.011, -0.004], [0.012, 0.0]], 12)
	for i in 5:
		var a := TAU * i / 5.0
		leaf("gold", Vector3(cos(a) * 0.009, -0.076, sin(a) * 0.009), Vector3(cos(a) * 0.35, -1, sin(a) * 0.35), Vector3(cos(a), 0, sin(a)), 0.032, 0.016, {"curl": -0.3, "n": 4})
	ball("glow_life", Vector3(0, -0.094, 0), 0.0085, 9, Vector3(1, 1.3, 1), HI)
	runes("silver", 0.62, 0.92, 0.005, 0.02)
	mark("Tip", Vector3(0, 1.11, 0))
	return 1.11


# --- falchions ---------------------------------------------------------------------------------

func butchers_falchion() -> float:
	# A shop cleaver somebody took to war: hanging hole, riveted scales, chips.
	var outl := shape([Vector3(-0.02, 0.075, 1), Vector2(-0.024, 0.3), Vector2(-0.027, 0.55), Vector3(-0.03, 0.71, 1), Vector3(-0.004, 0.735, 1), Vector2(0.046, 0.675), Vector2(0.056, 0.56),
		Vector3(0.05, 0.47, 1), Vector3(0.046, 0.462, 1), Vector3(0.0475, 0.45, 1), Vector2(0.036, 0.3), Vector3(0.031, 0.215, 1), Vector3(0.027, 0.208, 1), Vector3(0.0295, 0.2, 1), Vector2(0.025, 0.13), Vector3(0.021, 0.075, 1)], 5)
	plate("iron", outl, 0.0052, {"bev": 0.0016, "e": 0.0038, "hone": Vector2(1, 0.12), "hw": 0.013, "holes": [circle(Vector2(-0.005, 0.685), 0.0085, 12)]})
	orn("iron", "hammer", {"scale": 95.0, "u0": 0.1})
	both_z(func(): tb("iron", [Vector3(-0.018, 0.12, 0.005), Vector3(-0.0185, 0.4, 0.005), Vector3(-0.021, 0.62, 0.005)], [[0, 0.0004], [0.06, 0.002], [0.94, 0.002], [1, 0.0004]], {"sides": 5, "col": DEEP}))
	box("iron", Vector3(0, 0.07, 0), Vector3(0.105, 0.013, 0.02), 0.004, 1)
	tb("iron", [Vector3(0.05, 0.07, 0), Vector3(0.056, 0.05, 0), Vector3(0.05, 0.03, 0)], [[0, 0.0055], [1, 0.004]])
	grip("slab", -0.07, 0.064, 0.0178, "oak", "bronze")
	loft("iron", [[-0.066, 0, 0, 0.019, 0.0135], [-0.08, 0.005, 0, 0.021, 0.0145], [-0.09, 0.014, 0, 0.0145, 0.012]], 10, 3)
	ring("leather_dark", Vector3(0.012, -0.094, 0), Z, 0.012, 0.002, 5, 12)
	runes("iron", 0.14, 0.5, 0.011, 0.036)
	mark("Tip", Vector3(0.02, 0.73, 0))
	return 0.73


func ember_cleaver() -> float:
	# Dragon-tempered: flame-licked spine, coals showing through the flat.
	var L := 0.68
	blade("darksteel#blade", {"y": 0.08, "L": L, "n": 44, "ht": 0.0068, "spine": 0.8, "bev": 0.27, "ke": "steel",
		"r": [[0, 0.02], [0.3, 0.026], [0.72, 0.048], [0.86, 0.043], [1, 0]], "l": [[0, 0.02], [0.72, 0.025], [0.85, 0.018], [1, 0]], "cx": [[0, 0], [0.8, 0], [1, 0.02]], "fw": 0.2, "fd": 0.1,
		"el": func(t: float) -> float: return 0.012 * pow(fposmod(t * 6.0, 1.0), 2.0) if t > 0.12 and t < 0.86 else 0.0})
	orn("darksteel#blade", "cracks", {"scale": 40.0, "color": glow_col("dragon"), "energy": 2.6, "u0": 0.12, "u1": 0.72})
	both_x(func():
		tb("bronze", [Vector3(0, 0.07, 0), Vector3(0.036, 0.066, 0), Vector3(0.064, 0.082, 0), Vector3(0.066, 0.104, 0)], [[0, 0.0095], [0.6, 0.0065], [1, 0.0008]], {"sides": 8})
		for i in 3:
			spike("bronze", Vector3(0.026 + i * 0.015, 0.064 + i * 0.004, 0), Vector3(0.4, -1, 0), 0.016 - i * 0.003, 0.0034, 5))
	loft("bronze", [[0.056, 0, 0, 0.015, 0.012], [0.07, 0, 0, 0.022, 0.016], [0.088, 0, 0, 0.02, 0.01]], 12, 2.6)
	both_z(func(): gem("dragon", Vector3(0, 0.071, 0.015), Z, 0.0085, "bronze"))
	grip("strap", -0.068, 0.06, 0.0168, "leather_red", "leather_dark")
	at(Vector3(0, -0.066, 0), along(-Y), func():
		turn("bronze", 0.0, [[0.0155, -0.004], [0.018, 0.004], [0.012, 0.014], [0.0, 0.016]], 10)
		tb("bronze", [Vector3(-0.004, 0.006, 0), Vector3(-0.006, 0.026, 0), Vector3(0.012, 0.045, 0), Vector3(0.03, 0.044, 0)], [[0, 0.0105], [1, 0.0008]], {"sides": 8}))
	runes("darksteel#blade", 0.14, 0.5, 0.013, 0.036)
	mark("Tip", Vector3(0.02, 0.76, 0))
	return 0.76


func cinderwake() -> float:
	# Three overlapping blades of black steel, like a burning log splitting,
	# with fire in the gaps between them.
	for i in 3:
		var y := 0.085 + i * 0.17
		var w := 0.036 + i * 0.0085
		var L := 0.29 if i < 2 else 0.36
		var last := i == 2
		plate("darksteel", shape([Vector3(-0.02, y, 1), Vector2(-0.024, y + L * 0.5), Vector3(-0.034 if not last else -0.012, y + L * (0.84 if not last else 1.0), 1),
			Vector2(w * 0.5, y + L * (0.98 if not last else 0.9)), Vector3(w * 1.02, y + L * (0.8 if not last else 0.62), 1), Vector2(w * 0.86, y + L * 0.35), Vector3(w * 0.62, y, 1)], 6),
			0.0076 - i * 0.0014, {"bev": 0.003, "hone": Vector2(1, 0.15), "hw": 0.012, "ke": "steel" if last else "darksteel"})
		if i > 0:
			plate("glow_dragon", shape([Vector3(-0.0245, y - 0.006, 1), Vector2(-0.027, y + L * 0.14), Vector3(-0.034, y + L * 0.72 * 0.6, 1), Vector2(0, y + L * 0.24), Vector3(w * 0.78, y + L * 0.3, 1), Vector3(w * 0.66, y - 0.006, 1)], 4), 0.0067 - i * 0.0012)
	for i in 6:
		var y := 0.2 + i * 0.075
		leaf("glow_dragon" if i % 2 else "darksteel", Vector3(-0.024, y, 0), Vector3(-0.6, 1, 0), Z, 0.034 + 0.006 * (i % 3), 0.012, {"curl": 0.0, "fold": 0.0, "th": 0.002, "n": 5, "w": [[0, 0.8], [0.3, 1], [0.7, 0.4], [1, 0.02]]})
	both_x(func():
		tb("gold", [Vector3(0, 0.074, 0), Vector3(0.034, 0.078, 0), Vector3(0.058, 0.064, 0), Vector3(0.078, 0.07, 0)], [[0, 0.0092], [1, 0.0008]], {"sides": 8})
		tb("gold", [Vector3(0.02, 0.078, 0), Vector3(0.042, 0.096, 0), Vector3(0.036, 0.12, 0)], [[0, 0.006], [1, 0.0006]]))
	loft("gold", [[0.058, 0, 0, 0.0145, 0.012], [0.074, 0, 0, 0.021, 0.0155], [0.09, 0, 0, 0.018, 0.0105]], 8, 2.0, true)
	both_z(func(): gem("dragon", Vector3(0, 0.074, 0.0148), Z, 0.0082, "gold", 6))
	grip("diamond", -0.066, 0.06, 0.0162, "plain:cloth_crimson", "leather_dark")
	turn("gold", -0.066, [[0.0, -0.03], [0.012, -0.024], [0.02, -0.012], [0.0145, 0.0]], 6, Vector2.ONE, true)
	gem("dragon", Vector3(0, -0.092, 0), -Y, 0.0065)
	runes("darksteel", 0.13, 0.34, 0.012, 0.036)
	mark("Tip", Vector3(0.0, 0.785, 0))
	return 0.785


# --- greatswords ---------------------------------------------------------------------------------

func iron_greatsword() -> float:
	# A slab of raw iron: forge scale, a bolted fuller, chain round the grip.
	var outl := shape([Vector3(-0.034, 0.185, 1), Vector3(-0.034, 0.27, 1), Vector3(-0.052, 0.3, 1), Vector3(-0.05, 1.22, 1), Vector3(-0.02, 1.36, 1), Vector3(0.03, 1.4, 1), Vector3(0.052, 1.22, 1), Vector3(0.052, 0.3, 1), Vector3(0.034, 0.27, 1), Vector3(0.034, 0.185, 1)])
	plate("iron#blade", outl, 0.0105, {"bev": 0.0155, "e": 0.0006, "ke": "iron"})
	orn("iron#blade", "hammer", {"scale": 42.0})
	both_z(func():
		plate("iron", shape([Vector3(-0.017, 0.2, 1), Vector3(-0.015, 0.94, 1), Vector3(0, 0.985, 1), Vector3(0.015, 0.94, 1), Vector3(0.017, 0.2, 1)]), 0.0138, {"bev": 0.003})
		for i in 6:
			stud("iron", Vector3(0, 0.24 + i * 0.135, 0.0138), Z, 0.0075, 0.6, 6))
	box("iron", Vector3(0, 0.178, 0), Vector3(0.29, 0.028, 0.036), 0.009, 0)
	both_x(func():
		box("iron", Vector3(0.138, 0.178, 0), Vector3(0.026, 0.044, 0.046), 0.008, 0)
		ring("iron", Vector3(0.09, 0.178, 0), X, 0.0215, 0.0045, 6, 14))
	box("iron", Vector3(0, 0.18, 0), Vector3(0.085, 0.05, 0.05), 0.012, 1)
	grip("wrap", -0.175, 0.158, 0.0195, "leather", "", Vector2(1, 0.9))
	coil("leather_dark", -0.03, 0.03, 0.0208, 5.0, 0.0045, {"sq": Vector2(1, 0.9), "sides": 5})
	turn("iron", -0.175, [[0.0, -0.062], [0.018, -0.06], [0.031, -0.046], [0.031, -0.024], [0.02, -0.008], [0.021, 0.0]], 6, Vector2.ONE, true)
	chain("iron", Vector3(0.02, -0.215, 0.0), Vector3(0.045, -0.33, 0.0), 6, 0.013)
	runes("iron#blade", 1.0, 1.25, 0.03, 0.05)
	mark("Tip", Vector3(0.02, 1.4, 0))
	mark("OffGrip", Vector3(0, -0.115, 0))
	return 1.4


func highland_claymore() -> float:
	# Down-swept quillons to open quatrefoils, langets, thistle pommel, tartan.
	blade("steel", {"y": 0.19, "L": 1.2, "n": 34, "ht": 0.0076, "bev": 0.3, "fw": [[0, 0.18], [0.3, 0.15], [0.36, 0.03]], "fd": [[0, 0.6], [0.3, 0.5], [0.36, -0.06]], "cz": 0.93,
		"r": [[0, 0.036], [0.7, 0.031], [0.92, 0.0175], [1, 0]]})
	both_x(func():
		tb("steel#hilt", [Vector3(0, 0.182, 0), Vector3(0.075, 0.2, 0), Vector3(0.15, 0.236, 0)], [[0, 0.012], [0.4, 0.008], [1, 0.0075]], {"sides": 4, "flat": true, "sq": Vector2(1, 1.15)})
		at(Vector3(0.168, 0.2455, 0), Basis(Z, 0.45), func():
			for i in 4:
				var a := PI * 0.5 * i
				ring("steel#hilt", Vector3(cos(a), sin(a), 0) * 0.0135, Z, 0.0105, 0.0036, 6, 14)))
	both_z(func():
		plate("steel#hilt", shape([Vector3(-0.019, 0.17, 1), Vector3(0.019, 0.17, 1), Vector2(0.016, 0.24), Vector3(0, 0.3, 1), Vector2(-0.016, 0.24)]), 0.0125, {"bev": 0.005})
		plate("bronze", shape([Vector3(0, 0.19, 1), Vector2(0.006, 0.205), Vector3(0, 0.235, 1), Vector2(-0.006, 0.205)]), 0.0135, {"bev": 0.001}))
	grip("cord", -0.17, 0.165, 0.0185, "leather_dark", "leather", Vector2(1, 0.9))
	collar("steel#hilt", -0.01, 0.0185, 0.016)
	coil("plain:cloth_green", 0.02, 0.05, 0.021, 4.0, 0.0045, {"sides": 4})
	coil("plain:cloth_crimson", 0.022, 0.048, 0.0225, 2.0, 0.0028, {"sides": 4})
	ribbon("plain:cloth_green", [Vector3(0.018, 0.03, 0.008), Vector3(0.045, 0.005, 0.014), Vector3(0.04, -0.05, 0.01), Vector3(0.056, -0.095, 0.012)], 0.02)
	# Thistle pommel.
	turn("steel#hilt", -0.17, [[0.013, -0.052], [0.026, -0.044], [0.031, -0.03], [0.026, -0.014], [0.016, -0.005], [0.018, 0.0]], 14)
	orn("steel#hilt", "scales", {"scale": 95.0, "u0": -0.23, "u1": -0.17})
	for i in 11:
		var a := TAU * i / 11.0
		leaf("plain:cloth_violet", Vector3(cos(a) * 0.009, -0.218, sin(a) * 0.009), Vector3(cos(a) * 0.45, -1, sin(a) * 0.45), Vector3(cos(a), 0, sin(a)), 0.034, 0.01, {"curl": 0.15, "n": 3})
	runes("steel", 0.36, 0.95, 0.013, 0.046)
	mark("Tip", Vector3(0, 1.39, 0))
	mark("OffGrip", Vector3(0, -0.11, 0))
	return 1.39


func flamberge() -> float:
	# The waved blade, with parrying hooks, a red-wrapped ricasso, flame quillons.
	var wv := func(t: float) -> float: return 0.0072 * sin(t * 50.0) * smoothstep(0.17, 0.24, t) * (1.0 - smoothstep(0.86, 0.98, t))
	blade("wallsteel", {"y": 0.19, "L": 1.23, "n": 72, "ht": 0.0076, "bev": 0.36, "fw": 0.05, "fd": -0.2, "cz": 0.86,
		"r": [[0, 0.0235], [0.15, 0.0235], [0.19, 0.035], [0.8, 0.031], [0.93, 0.018], [1, 0]], "er": wv, "el": func(t: float) -> float: return -float(wv.call(t)),
		"cx": 0.0})
	turn("cloth_crimson", 0.215, [[0.0245, 0], [0.0265, 0.005], [0.0265, 0.115], [0.0245, 0.12]], 14, Vector2(1, 0.42))
	both_x(func():
		plate("wallsteel", shape([Vector3(0.02, 0.355, 1), Vector2(0.04, 0.362), Vector3(0.075, 0.41, 1), Vector2(0.048, 0.4), Vector3(0.024, 0.405, 1)]), 0.006, {"bev": 0.0045, "e": 0.0006})
		var pts := []
		for i in 9:
			pts.append(Vector3(0.018 * i, 0.176 + 0.011 * sin(i * 1.35) + 0.0035 * i, 0))
		tb("gold", pts, [[0, 0.013], [0.7, 0.0085], [1, 0.0008]], {"sides": 8})
		for i in 3:
			var x := 0.035 + i * 0.036
			tb("gold", [Vector3(x, 0.18, 0), Vector3(x + 0.014, 0.198 + i * 0.004, 0), Vector3(x + 0.008, 0.222 + i * 0.006, 0)], [[0, 0.007], [1, 0.0006]]))
	both_z(func(): tb("gold", [Vector3(-0.04, 0.178, 0.004), Vector3(-0.026, 0.186, 0.034), Vector3(0.026, 0.186, 0.034), Vector3(0.04, 0.178, 0.004)], 0.0045))
	loft("gold", [[0.155, 0, 0, 0.018, 0.0155], [0.172, 0, 0, 0.029, 0.021], [0.19, 0, 0, 0.028, 0.019], [0.21, 0, 0, 0.025, 0.0095]], 12, 2.8)
	both_z(func(): stud("plain:cloth_crimson", Vector3(0, 0.18, 0.02), Z, 0.0095, 0.7, 10))
	grip("wire", -0.175, 0.155, 0.0188, "cloth_crimson", "gold", Vector2(1, 0.9))
	collar("gold", -0.015, 0.0188, 0.02)
	turn("gold", -0.175, [[0.0, -0.066], [0.007, -0.062], [0.009, -0.055], [0.022, -0.046], [0.03, -0.032], [0.026, -0.018], [0.015, -0.009], [0.019, -0.004], [0.018, 0.0]], 12, Vector2.ONE, true)
	runes("wallsteel", 0.46, 1.12, 0.012, 0.046)
	mark("Tip", Vector3(0, 1.42, 0))
	mark("OffGrip", Vector3(0, -0.115, 0))
	return 1.42


func tidebreaker() -> float:
	# A slab of sea ice breaking over its own guard like a wave.
	var outl := shape([Vector3(-0.044, 0.2, 1), Vector2(-0.058, 0.34), Vector3(-0.05, 0.52, 1), Vector3(-0.062, 0.56, 1), Vector2(-0.052, 0.8), Vector3(-0.046, 0.95, 1), Vector3(-0.055, 0.985, 1), Vector2(-0.04, 1.22), Vector3(-0.006, 1.47, 1),
		Vector2(0.034, 1.3), Vector3(0.046, 1.13, 1), Vector3(0.057, 1.1, 1), Vector2(0.052, 0.9), Vector3(0.05, 0.74, 1), Vector3(0.062, 0.7, 1), Vector2(0.056, 0.42), Vector3(0.044, 0.2, 1)], 4)
	plate("ice#blade", outl, 0.0115, {"bev": 0.02, "e": 0.0006, "ke": "ice"})
	orn("ice#blade", "cracks", {"scale": 21.0, "color": Color(0.9, 1.0, 1.0), "energy": 0.55, "dark": 0.0})
	both_z(func():
		tb("glow_water", [Vector3(0.0, 0.26, 0.0106), Vector3(0.012, 0.42, 0.0108), Vector3(-0.012, 0.62, 0.0106), Vector3(0.01, 0.84, 0.0104), Vector3(-0.004, 1.06, 0.0104), Vector3(0.0, 1.2, 0.01)], [[0, 0.0012], [0.3, 0.0034], [1, 0.0006]], {"sides": 5})
		for i in 5:
			crystal("ice", Vector3(-0.03 + i * 0.015, 0.2, 0.008), Vector3(-0.35 + i * 0.17, 1, 0.22), 0.075 + 0.035 * (i % 2) + 0.02 * absf(i - 2.0), 0.0085, 6, i))
	both_x(func():
		# Breaking crests either side, each with a curl of spray.
		for k in 2:
			var s := 1.0 - k * 0.32
			var o := Vector3(0.012, 0.176 + k * 0.012, 0)
			var pts := []
			for i in 13:
				var a := -0.9 + i * 0.42
				var q := 0.05 * s * (1.0 - i * 0.055)
				pts.append(o + Vector3(0.085 * s + cos(a) * q, 0.036 * s + sin(a) * q, 0))
			pts.insert(0, o + Vector3(0.04 * s, -0.004, 0))
			pts.insert(0, o)
			tb("silver", pts, [[0, 0.0135 * s], [0.4, 0.0085 * s], [1, 0.0008]], {"steps": 3, "sides": 8})
		for i in 4:
			var a := 0.3 + i * 0.5
			crystal("ice", Vector3(0.098 + cos(a) * 0.046, 0.214 + sin(a) * 0.046, 0), Vector3(cos(a), sin(a), 0), 0.026 + 0.006 * (i % 2), 0.005, 5, i))
	loft("silver", [[0.155, 0, 0, 0.0185, 0.016], [0.178, 0, 0, 0.033, 0.023], [0.2, 0, 0, 0.042, 0.02], [0.222, 0, 0, 0.032, 0.011]], 14, 2.4)
	both_z(func(): gem("water", Vector3(0, 0.186, 0.0215), Z, 0.0135, "silver", 10))
	grip("wire", -0.178, 0.156, 0.0188, "cloth_teal", "silver", Vector2(1, 0.9))
	for i in 3:
		tb("silver", [Vector3(0, -0.176, 0) + Vector3(cos(TAU * i / 3.0), 0, sin(TAU * i / 3.0)) * 0.014, Vector3(cos(TAU * i / 3.0 + 0.8) * 0.031, -0.205, sin(TAU * i / 3.0 + 0.8) * 0.031), Vector3(cos(TAU * i / 3.0 + 1.6) * 0.012, -0.242, sin(TAU * i / 3.0 + 1.6) * 0.012)], [[0, 0.0075], [1, 0.002]])
	ball("glow_water", Vector3(0, -0.21, 0), 0.018, 12, Vector3.ONE, HI)
	turn("silver", -0.178, [[0.013, -0.012], [0.021, -0.006], [0.018, 0.0]], 12)
	mark("Tip", Vector3(-0.006, 1.47, 0))
	mark("OffGrip", Vector3(0, -0.115, 0))
	return 1.47


func eventide() -> float:
	# The hour of dusk: a crescent moon for a guard, stars coming out up the blade.
	blade("obsidian#blade", {"y": 0.2, "L": 1.26, "n": 44, "ht": 0.0078, "bev": 0.3, "ke": "gleam_shadow", "fw": 0.05, "fd": -0.15, "cz": 0.88,
		"r": [[0, 0.026], [0.1, 0.041], [0.3, 0.03], [0.62, 0.0335], [0.8, 0.041], [0.92, 0.024], [1, 0]]})
	orn("obsidian#blade", "stars", {"scale": 60.0, "energy": 3.0, "dark": 0.0, "color": Color(1.0, 0.86, 0.6)})
	at(Vector3(0, 0.2, 0), Basis(), func():
		var moon := PackedVector2Array()
		for i in 25:
			var a := lerpf(-PI - 0.42, 0.42, i / 24.0)
			moon.append(Vector2(cos(a), sin(a)) * 0.112 + Vector2(0, 0.055))
		for i in range(1, 24):
			var a := lerpf(0.62, -PI - 0.62, i / 24.0)
			moon.append(Vector2(cos(a), sin(a)) * 0.092 + Vector2(0, 0.079))
		plate("gold", moon, 0.0095, {"bev": 0.0045, "e": 0.002}))
	both_x(func():
		for i in 3:
			var a := -0.35 - i * 0.42
			var p := Vector3(cos(a) * 0.112, 0.255 + sin(a) * 0.112, 0)
			spike("obsidian", p, Vector3(cos(a), sin(a), 0), 0.05 - i * 0.012, 0.0065, 4)
		chain("gold", Vector3(0.098, 0.2, 0), Vector3(0.108, 0.135, 0), 4, 0.0095)
		crystal("glow_shadow", Vector3(0.108, 0.134, 0), -Y, 0.026, 0.0052))
	loft("obsidian", [[0.155, 0, 0, 0.019, 0.016], [0.182, 0, 0, 0.034, 0.024], [0.212, 0, 0, 0.026, 0.0105]], 8, 2.0, true)
	both_z(func(): gem("shadow", Vector3(0, 0.183, 0.0225), Z, 0.0135, "gold", 8))
	grip("diamond", -0.178, 0.156, 0.0186, "plain:dark", "cloth_violet", Vector2(1, 0.9))
	# A dead lantern hangs where the pommel should be.
	turn("gold", -0.178, [[0.008, -0.014], [0.019, -0.01], [0.022, -0.004], [0.018, 0.0]], 12)
	for i in 5:
		var a := TAU * i / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("gold", [d * 0.012 - Y * 0.188, d * 0.023 - Y * 0.208, d * 0.02 - Y * 0.232, d * 0.006 - Y * 0.248], 0.0026, {"sides": 5})
	ball("glow_shadow", Vector3(0, -0.214, 0), 0.0105, 9, Vector3(1, 1.5, 1), HI)
	spike("gold", Vector3(0, -0.246, 0), -Y, 0.022, 0.0065)
	mark("Tip", Vector3(0, 1.46, 0))
	mark("OffGrip", Vector3(0, -0.115, 0))
	return 1.46


# --- greatblades -------------------------------------------------------------------------------------

func glasswind_greatblade() -> float:
	# Steppe greatblade: a wind-pierced disc guard, temper line, blue braid.
	var L := 1.16
	var cx := _saber_curve(0.1, L)
	blade("steel", {"y": 0.175, "L": L, "n": 34, "ht": 0.0068, "spine": 0.75, "bev": 0.44, "ke": "silver", "fw": 0.08, "fd": 0.0, "cz": 1.0,
		"r": [[0, 0.0195], [0.9, 0.0165], [0.955, 0.013], [1, 0]], "l": [[0, 0.018], [0.94, 0.013], [1, 0]], "cx": cx})
	both_z(func():
		var ham := []
		for i in 24:
			var t := 0.02 + i * 0.041
			ham.append(Vector3(kf(cx, t) + 0.0085 + 0.0024 * sin(i * 1.9) + 0.0012 * sin(i * 4.1), 0.175 + t * L, 0.0056 - 0.0014 * t))
		tb("silver", ham, [[0, 0.0014], [1, 0.0008]], {"sides": 4, "steps": 2, "col": HI}))
	at(Vector3(0, 0.166, 0), Basis(X, PI * 0.5), func():
		var hs := []
		for i in 4:
			var a := PI * 0.5 * i + 0.4
			hs.append(shape([Vector2(cos(a), sin(a)) * 0.03, Vector2(cos(a + 0.5), sin(a + 0.5)) * 0.036, Vector2(cos(a + 0.9), sin(a + 0.9)) * 0.029, Vector2(cos(a + 0.45), sin(a + 0.45)) * 0.024], 3))
		plate("bronze", circle(Vector2.ZERO, 0.046, 28), 0.0036, {"bev": 0.0022, "holes": hs}))
	loft("bronze", [[0.17, 0, 0, 0.0215, 0.0125], [0.196, 0, 0, 0.0205, 0.0095]], 12, 2.6)
	turn("bronze", 0.152, [[0.018, 0], [0.0205, 0.002], [0.0205, 0.008], [0.018, 0.01]], 14, Vector2(1, 0.85))
	grip("diamond", -0.16, 0.154, 0.0178, "plain:cloth_ivory", "cloth_midnight", Vector2(1, 0.82))
	loft("bronze", [[-0.156, 0, 0, 0.0195, 0.0158], [-0.176, 0, 0, 0.0205, 0.0165], [-0.184, 0, 0, 0.0145, 0.011]], 14, 2.8)
	tb("plain:cloth_midnight", [Vector3(0.018, -0.168, 0), Vector3(0.04, -0.19, 0.004), Vector3(0.042, -0.23, 0)], 0.0022, {"sides": 5})
	at(Vector3(0.042, -0.23, 0), Basis(), func(): turn("plain:cloth_midnight", 0.0, [[0.0085, -0.055], [0.0095, -0.04], [0.005, -0.01], [0.008, 0.0], [0.0, 0.007]], 9))
	runes("steel", 0.25, 0.62, 0.0085, 0.034)
	mark("Tip", Vector3(-0.116, 1.335, 0))
	mark("OffGrip", Vector3(0, -0.1, 0))
	return 1.335


func nightreaver() -> float:
	# A black sickle-backed cleaver with teeth on the spine and a hollow eye.
	var L := 1.18
	var cx := [[0, 0.0], [0.35, 0.01], [0.7, -0.025], [1, -0.15]]
	blade("obsidian", {"y": 0.18, "L": L, "n": 60, "ht": 0.007, "spine": 0.55, "bev": 0.34, "ke": "darksteel", "fw": [[0, 0.26], [0.72, 0.18], [0.8, 0.03]], "fd": [[0, 0.6], [0.8, 0.0]], "kf": "glow_shadow",
		"r": [[0, 0.02], [0.5, 0.0225], [0.8, 0.034], [0.92, 0.024], [1, 0]], "l": [[0, 0.018], [0.7, 0.02], [0.9, 0.014], [1, 0]], "cx": cx,
		"el": func(t: float) -> float: return 0.013 * pow(1.0 - fposmod(t * 11.0, 1.0), 2.5) if t > 0.42 and t < 0.86 else 0.0})
	both_x(func():
		plate("darksteel", shape([Vector3(0.0, 0.158, 1), Vector2(0.034, 0.152), Vector3(0.078, 0.128, 1), Vector2(0.064, 0.162), Vector3(0.07, 0.2, 1), Vector2(0.036, 0.182), Vector3(0.0, 0.19, 1)]), 0.0072, {"bev": 0.005, "e": 0.001}))
	loft("darksteel", [[0.15, 0, 0, 0.0185, 0.0155], [0.172, 0, 0, 0.0265, 0.0195], [0.2, 0, 0, 0.0215, 0.0105]], 10, 2.2)
	both_z(func():
		at(Vector3(0, 0.174, 0.0175), Basis(), func():
			plate("glow_shadow", shape([Vector3(-0.0165, 0, 1), Vector2(0, 0.0082), Vector3(0.0165, 0, 1), Vector2(0, -0.0082)]), 0.0022)
			plate("plain:dark", shape([Vector3(0, -0.0072, 1), Vector2(0.0028, 0), Vector3(0, 0.0072, 1), Vector2(-0.0028, 0)]), 0.0034)))
	grip("strap", -0.165, 0.15, 0.018, "cloth_violet", "leather_dark", Vector2(1, 0.85))
	at(Vector3(0, -0.163, 0), along(-Y), func():
		turn("darksteel", 0.0, [[0.018, -0.002], [0.0205, 0.006], [0.0145, 0.016]], 10)
		tb("darksteel", [Vector3(0, 0.01, 0), Vector3(-0.002, 0.034, 0), Vector3(0.018, 0.06, 0), Vector3(0.05, 0.062, 0)], [[0, 0.0135], [1, 0.0008]], {"sides": 6, "flat": true}))
	for i in 3:
		ribbon("plain:cloth_violet", [Vector3(-0.014, -0.15, 0.004 * i), Vector3(-0.034 - i * 0.01, -0.185, 0.008), Vector3(-0.026 - i * 0.016, -0.235 + i * 0.012, 0.004)], 0.012)
	runes("darksteel", 0.3, 0.9, 0.02, 0.04)
	mark("Tip", Vector3(-0.15, 1.36, 0))
	mark("OffGrip", Vector3(0, -0.1, 0))
	return 1.36


func wyrmfang() -> float:
	# A single wyrm tooth, ridged and charred at the root, bitten by the
	# dragon's own jawbone. Scaled grip, fire still in the nerve.
	var L := 1.18
	var cx := [[0, 0.0], [0.4, 0.014], [0.7, -0.012], [1, -0.165]]
	var rows := []
	for i in 27:
		var t := i / 26.0
		var w := kf([[0, 0.034], [0.1, 0.05], [0.45, 0.042], [0.8, 0.023], [1, 0.0006]], t) * (1.0 + 0.035 * sin(t * 60.0) * (1.0 - t))
		rows.append([0.19 + t * L, kf(cx, t), 0.0, w, w * kf([[0, 0.55], [0.3, 0.36], [1, 0.4]], t)])
	loft("wyrmbone", rows, 14, 1.75)
	orn("wyrmbone", "cracks", {"scale": 26.0, "color": glow_col("dragon"), "energy": 1.9, "u0": 0.2, "u1": 0.62})
	blade("steel", {"y": 0.3, "L": L * 0.86, "n": 40, "ht": 0.004, "bev": 0.5, "l": 0.004, "r": [[0, 0.0], [0.08, 0.012], [0.8, 0.0085], [1, 0]],
		"cx": [[0, kf(cx, 0.093) + 0.046], [0.3, kf(cx, 0.35) + 0.041], [0.6, kf(cx, 0.61) + 0.031], [0.85, kf(cx, 0.83) + 0.019], [1, kf(cx, 0.954) + 0.006]],
		"er": func(t: float) -> float: return 0.006 * pow(fposmod(t * 15.0, 1.0), 2.0) * (1.0 - t)})
	both_x(func():
		tb("bone", [Vector3(0.012, 0.165, 0), Vector3(0.056, 0.178, 0), Vector3(0.082, 0.225, 0), Vector3(0.07, 0.29, 0)], [[0, 0.018], [0.5, 0.0125], [1, 0.0008]], {"sides": 8})
		for i in 3:
			spike("bone", Vector3(0.064 + 0.006 * i, 0.19 + i * 0.022, 0), Vector3(-1, 0.55, 0), 0.03 - i * 0.004, 0.005, 5)
			spike("bone", Vector3(0.05 + 0.014 * i, 0.172 + i * 0.016, 0), Vector3(1, -0.3 + 0.2 * i, 0), 0.022, 0.0046, 5))
	loft("scale_red", [[0.145, 0, 0, 0.0185, 0.0165], [0.17, 0, 0, 0.034, 0.028], [0.2, 0, 0, 0.044, 0.028], [0.225, 0, 0, 0.038, 0.02]], 14, 2.2)
	both_z(func():
		for r in 3:
			for i in 5 - r % 2:
				var x := (i - (4 - r % 2) * 0.5) * 0.0165
				leaf("plain:scale_red", Vector3(x, 0.176 + r * 0.015, 0.0245 + 0.002 * (r % 2)), Vector3(x * 4.0, 1, 0.12), Z, 0.024, 0.019, {"curl": -0.1, "fold": -0.25, "n": 3, "w": [[0, 0.8], [0.5, 1], [1, 0.1]]})
		gem("dragon", Vector3(0, 0.172, 0.0275), Z, 0.011, "gold"))
	grip("strap", -0.16, 0.148, 0.0182, "leather_red", "leather_dark", Vector2(1, 0.88))
	loft("bone", [[-0.156, 0, 0, 0.02, 0.0175], [-0.175, 0, 0, 0.027, 0.0215], [-0.192, 0.002, 0, 0.0245, 0.0195], [-0.204, 0.004, 0, 0.011, 0.009]], 10)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		spike("bone", Vector3(cos(a) * 0.018, -0.185, sin(a) * 0.014), Vector3(cos(a), -1.3, sin(a)), 0.028, 0.0052, 5)
	mark("Tip", Vector3(-0.165, 1.37, 0))
	mark("OffGrip", Vector3(0, -0.1, 0))
	return 1.37
