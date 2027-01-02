extends "res://scripts/items/weapons/weapon_kit.gd"
## Axes, hammers, mauls and maces, one design per weapon. See weapon_kit.gd.

const X2 := Vector2(1, 0)   # the way an axe edge faces


## The metal strips that run down a haft from the head.
func _langets(key: String, y0: float, y1: float, r: float, studs := 3, w := 0.012) -> void:
	both_z(func():
		at(Vector3(0, 0, r * 0.95), Basis(), func():
			plate(key, shape([Vector3(-w * 0.5, y1, 1), Vector3(w * 0.5, y1, 1), Vector3(w * 0.5, y0 + w, 1), Vector3(0, y0, 1), Vector3(-w * 0.5, y0 + w, 1)]), 0.0028, {"bev": 0.0014})
			for i in studs:
				stud(key, Vector3(0, lerpf(y0 + w * 1.2, y1, (i + 0.4) / studs), 0.0028), Z, w * 0.24, 0.6, 6)))


## Head wedge and eye: the oval socket an axe head sits on.
func _eye(key: String, y: float, h: float, rx: float, rz: float) -> void:
	loft(key, [[y - h * 0.5, 0, 0, rx * 0.9, rz * 0.88], [y - h * 0.42, 0, 0, rx * 1.05, rz * 1.06], [y - h * 0.3, 0, 0, rx, rz], [y + h * 0.3, 0, 0, rx, rz], [y + h * 0.42, 0, 0, rx * 1.05, rz * 1.06], [y + h * 0.5, 0, 0, rx * 0.9, rz * 0.88]], 12, 2.6)


## A lashing of cord crossing over a head.
func _lash(key: String, y: float, r: float, n: int, wr: float) -> void:
	for i in n:
		var t := (float(i) / maxf(n - 1, 1) - 0.5) * 2.0
		ring(key, Vector3(0, y + t * wr * n * 0.75, 0), Vector3(0.12 * (1 if i % 2 else -1), 1, 0.08), r, wr, 5, 12)


# --- axes ---------------------------------------------------------------------------

func woodsmans_hatchet() -> float:
	# A camp hatchet: fawn-foot handle, chipped edge, a maker's notch, twine.
	loft("ash", [[-0.135, 0.016, 0, 0.012, 0.012], [-0.125, 0.013, 0, 0.0245, 0.0145], [-0.1, 0.004, 0, 0.0175, 0.013], [-0.03, 0, 0, 0.0175, 0.0135], [0.06, -0.003, 0, 0.016, 0.0125],
		[0.25, 0.004, 0, 0.0165, 0.0125], [0.42, 0.003, 0, 0.0175, 0.0125], [0.53, 0, 0, 0.0205, 0.012], [0.612, 0, 0, 0.0205, 0.0115]], 12, 2.4)
	plate("iron", shape([Vector3(-0.05, 0.585, 1), Vector3(-0.052, 0.532, 1), Vector2(-0.02, 0.525), Vector2(0.03, 0.522), Vector3(0.108, 0.488, 1), Vector2(0.122, 0.53), Vector3(0.121, 0.553, 1), Vector3(0.115, 0.557, 1), Vector3(0.121, 0.563, 1), Vector2(0.118, 0.6),
		Vector3(0.106, 0.622, 1), Vector2(0.03, 0.598), Vector2(-0.02, 0.592)]), 0.0185, {"bev": 0.004, "e": 0.0135, "thin": [0.02, 0.12, 0.0035], "hone": X2, "hw": 0.02})
	orn("iron", "hammer", {"scale": 85.0})
	box("oak", Vector3(0, 0.614, 0), Vector3(0.034, 0.008, 0.005), 0.0)
	_lash("string", 0.49, 0.0165, 6, 0.0026)
	tb("string", [Vector3(0.012, 0.475, 0.01), Vector3(0.03, 0.44, 0.014), Vector3(0.022, 0.4, 0.01)], 0.0019, {"sides": 5})
	coil("leather_dark", -0.075, 0.055, [[0, 0.0168], [1, 0.0162]], 9.0, 0.0034, {"sq": Vector2(1.06, 0.86), "sides": 4})
	tb("leather_dark", [Vector3(0.018, -0.125, 0), Vector3(0.04, -0.14, 0), Vector3(0.036, -0.175, 0), Vector3(0.012, -0.165, 0), Vector3(0.016, -0.13, 0)], 0.0018, {"sides": 5})
	runes("ash", 0.12, 0.42, 0.01, 0.034, true)
	mark("Tip", Vector3(0.118, 0.55, 0))
	return 0.62


func bearded_axe() -> float:
	# Northern beard: a long hook under the edge, knotwork cut into the cheek.
	haft("oak", -0.13, 0.62, 0.0178, {"sq": Vector2(1.15, 0.85), "swell": [[0, 1.12], [0.15, 0.95], [0.8, 0.95], [1, 1.1]]})
	var head := shape([Vector3(-0.034, 0.6, 1), Vector3(-0.036, 0.548, 1), Vector2(0.0, 0.54), Vector2(0.034, 0.528), Vector2(0.055, 0.49), Vector3(0.062, 0.408, 1), Vector3(0.138, 0.392, 1), Vector2(0.162, 0.48), Vector2(0.166, 0.57),
		Vector3(0.148, 0.668, 1), Vector2(0.09, 0.618), Vector2(0.03, 0.602)], 6)
	plate("steel#head", head, 0.0165, {"bev": 0.0035, "e": 0.012, "thin": [0.02, 0.14, 0.0035], "hone": X2, "hw": 0.017, "ke": "steel", "holes": [shape([Vector3(0.078, 0.522, 1), Vector2(0.092, 0.534), Vector3(0.106, 0.522, 1), Vector2(0.092, 0.51)], 3)]})
	orn("steel#head", "knot", {"scale": 34.0, "x": 0.082, "half_w": 0.024, "u0": 0.43, "u1": 0.62, "dark": 0.75})
	_eye("steel", 0.572, 0.07, 0.027, 0.0205)
	box("steel", Vector3(-0.042, 0.573, 0), Vector3(0.028, 0.042, 0.03), 0.006, 0)
	_langets("steel", 0.42, 0.55, 0.0152, 3)
	turn("iron", 0.606, [[0.022, 0], [0.0225, 0.008], [0.012, 0.018], [0, 0.02]], 12, Vector2(1.1, 0.85))
	grip("strap", -0.095, 0.085, 0.0185, "leather_dark", "leather", Vector2(1.1, 0.88))
	turn("iron", -0.13, [[0.0, -0.022], [0.015, -0.018], [0.0215, -0.006], [0.0205, 0.014], [0.0185, 0.018]], 12, Vector2(1.1, 0.88))
	ring("iron", Vector3(0, -0.158, 0), Z, 0.0095, 0.0022, 5, 12)
	runes("oak", 0.12, 0.40, 0.01, 0.036, true)
	mark("Tip", Vector3(0.163, 0.54, 0))
	return 0.63


func twinbit_axe() -> float:
	# Two butterfly bits, each pierced, on a bronze-bound darkwood haft.
	haft("darkwood", -0.13, 0.63, 0.0178, {"sides": 8, "flat": true})
	both_x(func():
		var hole := shape([Vector3(0.05, 0.565, 1), Vector2(0.085, 0.605), Vector3(0.118, 0.6, 1), Vector2(0.098, 0.565), Vector3(0.118, 0.53, 1), Vector2(0.085, 0.525)], 3)
		plate("wallsteel", shape([Vector3(0.0, 0.588, 1), Vector2(0.045, 0.6), Vector2(0.09, 0.632), Vector3(0.132, 0.69, 1), Vector2(0.156, 0.62), Vector2(0.16, 0.565), Vector2(0.156, 0.51), Vector3(0.132, 0.44, 1), Vector2(0.09, 0.498), Vector2(0.045, 0.53), Vector3(0.0, 0.542, 1)], 5),
			0.0125, {"bev": 0.003, "e": 0.008, "thin": [0.02, 0.14, 0.003], "hone": X2, "hw": 0.016, "holes": [hole]})
		both_z(func(): tb("bronze", [Vector3(0.026, 0.565, 0.0125), Vector3(0.05, 0.6, 0.0105), Vector3(0.09, 0.628, 0.0068), Vector3(0.118, 0.655, 0.0048)], [[0, 0.0034], [1, 0.0008]], {"sides": 5})))
	_eye("bronze", 0.565, 0.082, 0.0275, 0.0225)
	both_z(func(): stud("bronze", Vector3(0, 0.565, 0.0225), Z, 0.011, 0.6, 12))
	at(Vector3(0, 0.605, 0), Basis(), func(): turn("bronze", 0.0, [[0.018, 0.0], [0.02, 0.012], [0.009, 0.026], [0.011, 0.034], [0.0, 0.066]], 8, Vector2.ONE, true))
	for y: float in [0.5, 0.14, -0.115]:
		collar("bronze", y, 0.0182, 0.016, Vector2.ONE)
	_langets("bronze", 0.36, 0.52, 0.0165, 3)
	grip("cord", -0.1, 0.12, 0.0185, "leather_dark", "leather", Vector2.ONE)
	turn("bronze", -0.13, [[0.0, -0.03], [0.02, -0.018], [0.0235, -0.006], [0.019, 0.004]], 8, Vector2.ONE, true)
	runes("darkwood", 0.16, 0.35, 0.01, 0.036, true)
	mark("Tip", Vector3(0.158, 0.565, 0))
	return 0.67


func reavers_axe() -> float:
	# Torn from the Gate: a jagged raider's bit, trophies on a chain, blood stone.
	haft("darkwood", -0.13, 0.62, 0.018, {"wob": 0.0014, "knots": 3})
	plate("wallsteel", shape([Vector3(-0.02, 0.598, 1), Vector3(-0.02, 0.548, 1), Vector2(0.032, 0.535), Vector2(0.05, 0.488), Vector3(0.04, 0.415, 1), Vector2(0.07, 0.44), Vector3(0.082, 0.395, 1), Vector2(0.105, 0.43), Vector3(0.132, 0.372, 1), Vector2(0.162, 0.47),
		Vector3(0.166, 0.545, 1), Vector3(0.152, 0.556, 1), Vector3(0.169, 0.572, 1), Vector2(0.168, 0.62), Vector3(0.186, 0.712, 1), Vector2(0.118, 0.662), Vector3(0.085, 0.668, 1), Vector2(0.075, 0.625), Vector2(0.03, 0.602)], 4),
		0.0155, {"bev": 0.0032, "e": 0.01, "thin": [0.02, 0.15, 0.0032], "hone": X2, "hw": 0.0165})
	# The back: a gold beast's head with a bone fang.
	loft("gold", [[0.54, -0.014, 0, 0.02, 0.0185], [0.555, -0.026, 0, 0.03, 0.0225], [0.59, -0.026, 0, 0.03, 0.0225], [0.606, -0.016, 0, 0.022, 0.019]], 10, 2.8)
	tb("bone", [Vector3(-0.045, 0.585, 0), Vector3(-0.09, 0.59, 0), Vector3(-0.122, 0.555, 0), Vector3(-0.125, 0.51, 0)], [[0, 0.0135], [0.5, 0.0095], [1, 0.0006]], {"sides": 8})
	ring("gold", Vector3(-0.068, 0.59, 0), Vector3(1, -0.05, 0), 0.0125, 0.0032, 6, 12)
	both_z(func(): gem("blood", Vector3(-0.004, 0.573, 0.0215), Z, 0.0115, "gold"))
	turn("gold", 0.604, [[0.021, 0], [0.022, 0.008], [0.008, 0.02], [0.0, 0.05]], 8, Vector2.ONE, true)
	chain("iron", Vector3(0.012, 0.47, 0.016), Vector3(0.026, 0.36, 0.022), 6, 0.0105)
	for i in 3:
		tb("bone", [Vector3(0.026 + (i - 1) * 0.012, 0.356, 0.022), Vector3(0.028 + (i - 1) * 0.02, 0.335, 0.024), Vector3(0.022 + (i - 1) * 0.022, 0.315, 0.022)], [[0, 0.0048], [1, 0.0005]], {"sides": 6})
	_lash("cloth_crimson", 0.5, 0.0188, 5, 0.0036)
	grip("strap", -0.1, 0.1, 0.0188, "leather_red", "leather_dark", Vector2.ONE)
	ribbon("plain:cloth_crimson", [Vector3(0.016, -0.09, 0.004), Vector3(0.04, -0.13, 0.01), Vector3(0.034, -0.19, 0.004), Vector3(0.05, -0.24, 0.006)], 0.015)
	turn("gold", -0.13, [[0.0, -0.045], [0.007, -0.03], [0.017, -0.02], [0.022, -0.004], [0.019, 0.004]], 8, Vector2.ONE, true)
	runes("darkwood", 0.12, 0.34, 0.01, 0.036, true)
	mark("Tip", Vector3(0.168, 0.55, 0))
	return 0.65


func emberbite() -> float:
	# A dragon bites down on its own blade: gold head for a socket, coals in
	# the steel, scales on the haft.
	haft("scale_red", -0.13, 0.56, 0.0185, {"sides": 12})
	plate("darksteel#head", shape([Vector3(0.0, 0.602, 1), Vector3(0.0, 0.54, 1), Vector2(0.05, 0.525), Vector2(0.066, 0.485), Vector3(0.062, 0.385, 1), Vector2(0.1, 0.395), Vector3(0.142, 0.368, 1), Vector2(0.172, 0.46), Vector2(0.178, 0.56), Vector2(0.172, 0.64), Vector3(0.192, 0.72, 1), Vector2(0.125, 0.678), Vector2(0.06, 0.612)], 6),
		0.013, {"bev": 0.003, "e": 0.009, "thin": [0.03, 0.16, 0.003], "hone": X2, "hw": 0.019, "ke": "gleam_dragon"})
	orn("darksteel#head", "cracks", {"scale": 44.0, "color": glow_col("dragon"), "energy": 3.0})
	wyrm_head(Vector3(-0.038, 0.578, 0), Basis(Z, -PI * 0.5), 0.142, {"bone": "gold", "horn": "gold", "teeth": "bone", "eye": "dragon", "open": 0.55})
	loft("gold", [[0.5, 0, 0, 0.02, 0.02], [0.52, 0, 0, 0.0235, 0.0225], [0.56, -0.004, 0, 0.026, 0.022], [0.598, -0.004, 0, 0.022, 0.019], [0.612, -0.004, 0, 0.012, 0.012]], 12)
	tb("gold", [Vector3(0, 0.6, 0), Vector3(-0.012, 0.635, 0), Vector3(0.004, 0.672, 0)], [[0, 0.0115], [1, 0.0006]])
	for y: float in [0.12, -0.115]:
		collar("gold", y, 0.0192, 0.016, Vector2.ONE)
	grip("strap", -0.1, 0.105, 0.0188, "leather_dark", "leather_red", Vector2.ONE)
	at(Vector3(0, -0.13, 0), along(-Y), func():
		for i in 3:
			var a := TAU * i / 3.0
			var d := Vector3(cos(a), 0, sin(a))
			tb("gold", [d * 0.016, d * 0.026 + Y * 0.02, d * 0.02 + Y * 0.042, d * 0.006 + Y * 0.05], [[0, 0.0065], [1, 0.0008]], {"sides": 6})
		ball("glow_dragon", Vector3(0, 0.02, 0), 0.0155, 10, Vector3.ONE, HI))
	mark("Tip", Vector3(0.175, 0.55, 0))
	return 0.66


# --- greataxes ----------------------------------------------------------------------------

func headsmans_greataxe() -> float:
	# A grim broad crescent, a notch for every neck, hood-cloth tied below.
	haft("darkwood", -0.34, 1.16, 0.0225, {"sq": Vector2(1.12, 0.9), "swell": [[0, 1.1], [0.1, 0.95], [1, 1.0]], "n": 20})
	plate("darksteel", shape([Vector3(-0.02, 1.135, 1), Vector3(-0.02, 1.045, 1), Vector2(0.05, 1.03), Vector2(0.1, 0.97), Vector3(0.13, 0.822, 1), Vector2(0.2, 0.87), Vector2(0.252, 0.98), Vector2(0.264, 1.09), Vector2(0.25, 1.2), Vector2(0.196, 1.31), Vector3(0.122, 1.37, 1), Vector2(0.1, 1.215), Vector2(0.05, 1.15)], 7),
		0.02, {"bev": 0.0045, "e": 0.014, "thin": [0.02, 0.22, 0.004], "hone": X2, "hw": 0.032, "ke": "steel", "holes": [
			shape([Vector3(0.085, 1.09, 1), Vector2(0.125, 1.15), Vector3(0.135, 1.23, 1), Vector2(0.158, 1.16), Vector3(0.165, 1.09, 1), Vector2(0.158, 1.02), Vector3(0.135, 0.95, 1), Vector2(0.125, 1.03)], 3)]})
	orn("darksteel", "hammer", {"scale": 38.0})
	plate("darksteel", shape([Vector3(-0.02, 1.12, 1), Vector2(-0.06, 1.11), Vector3(-0.155, 1.16, 1), Vector2(-0.085, 1.075), Vector3(-0.02, 1.055, 1)]), 0.014, {"bev": 0.008, "e": 0.001})
	_eye("iron", 1.09, 0.13, 0.036, 0.029)
	for i in 7:   # the tally
		both_z(func(): box("iron", Vector3(0.026 + 0.0085 * i, 1.09, 0.0185 - 0.0012 * i), Vector3(0.0026, 0.036, 0.004), 0.0))
	_langets("iron", 0.78, 1.03, 0.0205, 4, 0.016)
	turn("iron", 1.15, [[0.026, 0], [0.028, 0.012], [0.014, 0.03], [0.0, 0.034]], 8, Vector2.ONE, true)
	ribbon("plain:cloth_crimson", [Vector3(0.02, 0.77, 0.012), Vector3(0.05, 0.71, 0.02), Vector3(0.04, 0.62, 0.012), Vector3(0.06, 0.54, 0.016)], 0.032)
	ribbon("plain:cloth_crimson", [Vector3(0.016, 0.765, -0.012), Vector3(0.034, 0.69, -0.022), Vector3(0.022, 0.61, -0.016)], 0.026)
	_lash("cloth_crimson", 0.77, 0.0235, 5, 0.0042)
	grip("strap", -0.28, -0.13, 0.0235, "leather_dark", "leather", Vector2(1.1, 0.9))
	grip("strap", -0.08, 0.12, 0.0235, "leather_dark", "leather", Vector2(1.1, 0.9))
	turn("iron", -0.34, [[0.0, -0.045], [0.02, -0.036], [0.0285, -0.016], [0.0265, 0.01], [0.023, 0.016]], 8, Vector2.ONE, true)
	runes("darkwood", 0.16, 0.72, 0.012, 0.045, true)
	mark("Tip", Vector3(0.26, 1.09, 0))
	mark("OffGrip", Vector3(0, -0.22, 0))
	return 1.18


func wallbreaker() -> float:
	# Made to cut a door: two pick-toothed bits, gate studs, a broken stone of
	# the Wall still wedged in the head.
	haft("darkwood", -0.34, 1.17, 0.0235, {"sides": 8, "flat": true, "n": 20})
	both_x(func():
		plate("wallsteel", shape([Vector3(0.0, 1.14, 1), Vector3(0.07, 1.165, 1), Vector3(0.12, 1.29, 1), Vector2(0.205, 1.245), Vector3(0.232, 1.16, 1), Vector3(0.212, 1.142, 1), Vector3(0.238, 1.118, 1), Vector3(0.238, 1.062, 1), Vector3(0.212, 1.038, 1), Vector3(0.232, 1.02, 1), Vector2(0.205, 0.935), Vector3(0.12, 0.89, 1), Vector3(0.07, 1.015, 1), Vector3(0.0, 1.04, 1)], 5),
			0.0185, {"bev": 0.004, "e": 0.013, "thin": [0.03, 0.2, 0.0045], "hone": X2, "hw": 0.025})
		both_z(func():
			plate("gold", shape([Vector3(0.03, 1.13, 1), Vector3(0.075, 1.145, 1), Vector3(0.128, 1.248, 1), Vector3(0.118, 1.165, 1), Vector3(0.1, 1.09, 1), Vector3(0.118, 1.015, 1), Vector3(0.128, 0.932, 1), Vector3(0.075, 1.035, 1), Vector3(0.03, 1.05, 1)]), 0.0196, {"bev": 0.004, "e": 0.012})
			for i in 4:
				stud("wallsteel", Vector3(0.05 + 0.018 * (i % 2), 1.06 + i * 0.02, 0.0192), Z, 0.0062, 0.7, 6)))
	rock("stone", Vector3(0, 1.13, 0), Vector3(0.042, 0.085, 0.046), 11, 0.14, 6, 8)
	for y: float in [1.07, 1.155]:
		loft("gold", [[y - 0.011, 0, 0, 0.044, 0.045], [y - 0.006, 0, 0, 0.05, 0.05], [y + 0.006, 0, 0, 0.05, 0.05], [y + 0.011, 0, 0, 0.044, 0.045]], 8, 4.0, true)
	both_z(func(): gem("relic", Vector3(0, 1.112, 0.046), Z, 0.0165, "gold"))
	_langets("gold", 0.72, 1.05, 0.0222, 5, 0.018)
	for y: float in [0.66, 0.16, -0.11]:
		collar("gold", y, 0.0238, 0.022, Vector2.ONE)
	grip("cord", -0.3, -0.13, 0.0245, "leather_dark", "leather", Vector2.ONE)
	grip("cord", -0.09, 0.14, 0.0245, "leather_dark", "leather", Vector2.ONE)
	turn("gold", -0.34, [[0.0, -0.06], [0.013, -0.045], [0.03, -0.028], [0.03, -0.008], [0.025, 0.008]], 8, Vector2.ONE, true)
	runes("darkwood", 0.19, 0.64, 0.012, 0.045, true)
	mark("Tip", Vector3(0.236, 1.09, 0))
	mark("OffGrip", Vector3(0, -0.22, 0))
	return 1.21


func worldsplitter() -> float:
	# One vast crescent, cracked through and held open by light.
	haft("darkwood", -0.34, 1.13, 0.0225, {"n": 20})
	var up := shape([Vector3(0.0, 1.14, 1), Vector3(0.0, 1.098, 1), Vector3(0.09, 1.11, 1), Vector3(0.12, 1.092, 1), Vector3(0.18, 1.118, 1), Vector3(0.292, 1.1, 1), Vector2(0.286, 1.2), Vector2(0.24, 1.32), Vector3(0.115, 1.44, 1), Vector2(0.155, 1.29), Vector2(0.115, 1.19), Vector2(0.05, 1.155)], 6)
	var lo := shape([Vector3(0.0, 1.082, 1), Vector3(0.0, 1.02, 1), Vector2(0.05, 1.015), Vector2(0.115, 0.985), Vector2(0.155, 0.89), Vector3(0.115, 0.74, 1), Vector2(0.24, 0.855), Vector2(0.286, 0.97), Vector3(0.292, 1.074, 1), Vector3(0.184, 1.094, 1), Vector3(0.122, 1.068, 1), Vector3(0.088, 1.088, 1)], 6)
	for half: PackedVector2Array in [up, lo]:
		plate("wallsteel", half, 0.018, {"bev": 0.004, "e": 0.012, "thin": [0.03, 0.26, 0.004], "hone": X2, "hw": 0.028})
	plate("glow_relic", shape([Vector3(0.01, 1.105, 1), Vector3(0.09, 1.117, 1), Vector3(0.12, 1.1, 1), Vector3(0.18, 1.124, 1), Vector3(0.27, 1.108, 1), Vector3(0.27, 1.07, 1), Vector3(0.184, 1.087, 1), Vector3(0.122, 1.06, 1), Vector3(0.088, 1.08, 1), Vector3(0.01, 1.075, 1)]), 0.0032)
	both_z(func():
		tb("gold", [Vector3(0.03, 1.15, 0.0165), Vector3(0.11, 1.2, 0.0125), Vector3(0.165, 1.29, 0.009), Vector3(0.145, 1.37, 0.006)], [[0, 0.0055], [1, 0.001]], {"sides": 6})
		tb("gold", [Vector3(0.03, 1.022, 0.0165), Vector3(0.11, 0.975, 0.0125), Vector3(0.165, 0.89, 0.009), Vector3(0.145, 0.81, 0.006)], [[0, 0.0055], [1, 0.001]], {"sides": 6})
		for x: float in [0.075, 0.15, 0.215]:   # gold staples holding the halves
			tb("gold", [Vector3(x, 1.135, 0.011 - x * 0.02), Vector3(x + 0.004, 1.125, 0.021 - x * 0.03), Vector3(x + 0.004, 1.07, 0.021 - x * 0.03), Vector3(x, 1.06, 0.011 - x * 0.02)], 0.0045, {"sides": 6, "steps": 2}))
	plate("gold", shape([Vector3(-0.01, 1.14, 1), Vector2(-0.07, 1.15), Vector3(-0.16, 1.24, 1), Vector2(-0.125, 1.13), Vector3(-0.165, 1.09, 1), Vector2(-0.125, 1.05), Vector3(-0.16, 0.94, 1), Vector2(-0.07, 1.03), Vector3(-0.01, 1.04, 1)], 5), 0.013, {"bev": 0.009, "e": 0.001})
	_eye("gold", 1.09, 0.16, 0.035, 0.031)
	both_z(func(): gem("relic", Vector3(0, 1.09, 0.031), Z, 0.0195, "gold", 10))
	turn("gold", 1.165, [[0.03, 0], [0.028, 0.01], [0.014, 0.022], [0.016, 0.032], [0.0, 0.09]], 8, Vector2.ONE, true)
	_langets("gold", 0.66, 1.02, 0.0212, 5, 0.017)
	for y: float in [0.6, 0.14, -0.105]:
		collar("gold", y, 0.0228, 0.022, Vector2.ONE)
	grip("wire", -0.3, -0.125, 0.0238, "cloth_midnight", "gold", Vector2.ONE)
	grip("wire", -0.085, 0.12, 0.0238, "cloth_midnight", "gold", Vector2.ONE)
	turn("gold", -0.34, [[0.0, -0.085], [0.008, -0.06], [0.027, -0.034], [0.03, -0.014], [0.0235, 0.004]], 8, Vector2.ONE, true)
	runes("darkwood", 0.17, 0.58, 0.012, 0.045, true)
	mark("Tip", Vector3(0.29, 1.09, 0))
	mark("OffGrip", Vector3(0, -0.22, 0))
	return 1.25


func first_crescent() -> float:
	# What is left of Ulune (scripts/beyond/places/moonfall.gd): the tip of a horn that had grown nearly round,
	# tied to one of its own long bones with the cord it hung by. A splinter of its heart hangs in the middle and touches nothing.
	haft("plain:bone", -0.34, 1.02, 0.0205, {"wob": 0.0025, "n": 24, "swell": [[0, 1.55], [0.07, 1.0], [0.45, 0.88], [0.86, 1.05], [1, 1.5]]})
	var c := Vector2(0.055, 1.185)
	var moon := PackedVector2Array()
	for i in 41:
		var a := lerpf(-4.25, 1.02, i / 40.0)
		moon.append(c + Vector2(cos(a), sin(a)) * (0.222 + 0.004 * sin(i * 2.1)))
	for i in range(1, 40):
		var t := 1.0 - i / 40.0
		var a := lerpf(-4.25, 1.02, t)
		moon.append(c + Vector2(cos(a), sin(a)) * (0.222 - 0.088 * pow(sin(PI * clampf(t, 0.0, 1.0)), 0.62)))
	plate("plain:bone", moon, 0.021, {"bev": 0.007, "e": 0.010, "hone": X2, "hw": 0.030})
	orn("plain:bone", "hammer", {"scale": 30.0})
	for i in 15:          # the rings it grew by, closer toward the points
		var t := 0.07 + 0.86 * i / 14.0
		var a := lerpf(-4.25, 1.02, t)
		var w := 0.088 * pow(sin(PI * t), 0.62)
		var d := Vector2(cos(a), sin(a))
		both_z(func():
			tb("plain:bone", [Vector3(c.x + d.x * (0.222 - w * 0.96), c.y + d.y * (0.222 - w * 0.96), 0.0165), Vector3(c.x + d.x * (0.222 - w * 0.6), c.y + d.y * (0.222 - w * 0.6), 0.0225), Vector3(c.x + d.x * (0.222 - w * 0.30), c.y + d.y * (0.222 - w * 0.30), 0.0165)], [[0, 0.0012], [0.5, 0.0052], [1, 0.0010]], {"sides": 6}))
	# The splinter of its heart.
	loft("glow_frost", [[1.125, c.x, 0, 0.001, 0.001], [1.155, c.x, 0, 0.021, 0.017], [1.190, c.x, 0, 0.031, 0.025], [1.222, c.x, 0, 0.019, 0.016], [1.262, c.x, 0, 0.001, 0.001]], 6, 2.0, true)
	for k in 4:           # strings that went with it
		var a: float = [0.55, -0.62, -2.45, -3.72][k]
		var d := Vector3(cos(a), sin(a), 0)
		var far := 0.226 - 0.088 * pow(sin(PI * (a + 4.25) / 5.27), 0.62)
		tb("silver", [Vector3(c.x, c.y + 0.004, 0) + d * 0.036, Vector3(c.x, c.y, 0.006 * (k % 2 * 2 - 1)) + d * far * 0.6, Vector3(c.x, c.y, 0) + d * far], [[0, 0.0007], [1, 0.0022]], {"sides": 5})
	# Its cord, wound over horn and bone.
	for k in 2:
		coil("cloth_midnight", 0.80, 1.035, 0.0265, 7.0, 0.0062, {"a": k * PI, "sides": 6, "res": 18})
	for q: Array in [[0.0, 0.012], [0.9, 0.0], [-0.8, -0.01]]:
		tb("cloth_midnight", [Vector3(-0.030, 0.965, 0.016), Vector3(0.02 + q[1], 0.985, 0.034), Vector3(0.075, 1.0 + 0.02 * q[0], 0.022), Vector3(0.06, 1.03, -0.022), Vector3(-0.01, 1.0, -0.032), Vector3(-0.032, 0.97, -0.008)], 0.0058, {"sides": 6})
	for i in 3:
		var z := 0.012 * (i - 1)
		tb("cloth_midnight", [Vector3(-0.026, 0.83, z), Vector3(-0.045 - 0.006 * i, 0.77, z * 1.6), Vector3(-0.036, 0.69 - 0.03 * i, z * 2.2)], [[0, 0.005], [1, 0.0014]], {"sides": 5})
	grip("strap", -0.28, -0.13, 0.0225, "cloth_midnight", "silver", Vector2.ONE)
	grip("strap", -0.08, 0.12, 0.0215, "cloth_midnight", "silver", Vector2.ONE)
	both_x(func(): ball("plain:bone", Vector3(0.0145, -0.345, 0), 0.0225, 10, Vector3(0.95, 1.1, 0.9)))
	mark("Tip", Vector3(0.276, 1.17, 0))
	mark("OffGrip", Vector3(0, -0.22, 0))
	return 1.20


func winters_jaw() -> float:
	# Two crescents of old ice closing like jaws, silver gums, teeth inside.
	haft("darkwood", -0.34, 1.12, 0.0225, {"wob": 0.0015, "n": 20})
	both_x(func():
		plate("ice#head", shape([Vector3(0.03, 1.16, 1), Vector2(0.09, 1.2), Vector3(0.125, 1.34, 1), Vector2(0.21, 1.27), Vector3(0.238, 1.185, 1), Vector3(0.226, 1.165, 1), Vector2(0.256, 1.1), Vector3(0.24, 1.02, 1), Vector3(0.252, 1.0, 1), Vector2(0.205, 0.9), Vector3(0.1, 0.8, 1), Vector2(0.09, 0.98), Vector3(0.03, 1.02, 1)], 5),
			0.0205, {"bev": 0.006, "e": 0.012, "thin": [0.04, 0.24, 0.005], "hone": X2, "hw": 0.032, "ke": "ice"})
		for i in 6:
			var y := 0.88 + i * 0.075
			crystal("ice", Vector3(0.105 - 0.022 * absf(i - 2.5), y, 0), Vector3(-0.8, 0.5 * (2.5 - i) * 0.4, 0), 0.05 - 0.004 * absf(i - 2.5), 0.0085, 5, i)
		for i in 4:
			crystal("ice", Vector3(0.05 + i * 0.012, 1.15 + 0.012 * i, 0.012 * (1 if i % 2 else -1)), Vector3(0.45 + 0.1 * i, 1, 0.35 * (1 if i % 2 else -1)), 0.07 + 0.012 * i, 0.0105, 6, i)
		tb("silver", [Vector3(0.0, 1.16, 0), Vector3(0.05, 1.185, 0), Vector3(0.09, 1.25, 0), Vector3(0.108, 1.33, 0)], [[0, 0.018], [1, 0.0015]], {"sides": 8})
		tb("silver", [Vector3(0.0, 1.03, 0), Vector3(0.05, 1.005, 0), Vector3(0.082, 0.93, 0), Vector3(0.088, 0.82, 0)], [[0, 0.018], [1, 0.0015]], {"sides": 8}))
	orn("ice#head", "cracks", {"scale": 26.0, "color": Color(0.92, 1, 1), "energy": 0.5, "dark": 0.0})
	loft("silver", [[0.985, 0, 0, 0.025, 0.025], [1.01, 0, 0, 0.036, 0.034], [1.095, 0, 0, 0.032, 0.031], [1.18, 0, 0, 0.036, 0.034], [1.2, 0, 0, 0.022, 0.022]], 12, 2.4)
	both_z(func(): gem("frost", Vector3(0, 1.095, 0.0315), Z, 0.021, "silver", 6))
	for i in 5:
		crystal("ice", Vector3(0, 1.19, 0), Vector3(cos(TAU * i / 5.0) * 0.35, 1, sin(TAU * i / 5.0) * 0.35), 0.06 + 0.02 * (i % 2), 0.009, 6, i)
	_langets("silver", 0.7, 0.99, 0.0212, 4, 0.017)
	for i in 6:   # icicles off the collar
		var a := TAU * i / 6.0
		crystal("ice", Vector3(cos(a) * 0.024, 0.69, sin(a) * 0.024), -Y, 0.03 + 0.02 * (i % 3), 0.005, 5, a)
	for y: float in [0.695, 0.14, -0.105]:
		collar("silver", y, 0.0228, 0.022, Vector2.ONE)
	grip("cord", -0.3, -0.125, 0.0238, "leather_dark", "cloth_ivory", Vector2.ONE)
	grip("cord", -0.085, 0.12, 0.0238, "leather_dark", "cloth_ivory", Vector2.ONE)
	turn("silver", -0.34, [[0.0, -0.03], [0.024, -0.024], [0.029, -0.01], [0.0235, 0.004]], 10)
	crystal("ice", Vector3(0, -0.36, 0), -Y, 0.075, 0.0165)
	runes("darkwood", 0.17, 0.62, 0.012, 0.045, true)
	mark("Tip", Vector3(0.25, 1.09, 0))
	mark("OffGrip", Vector3(0, -0.22, 0))
	return 1.24


# --- hammers ------------------------------------------------------------------------------

func smiths_hammer() -> float:
	# A cross-peen from the Emberforge: mushroomed face, scorched handle, H for Holt.
	loft("oak", [[-0.13, 0, 0, 0.0155, 0.012], [-0.12, 0, 0, 0.021, 0.0165], [-0.06, 0, 0, 0.0175, 0.0145], [0.03, 0, 0, 0.0195, 0.0155], [0.14, 0, 0, 0.0155, 0.0125], [0.4, 0, 0, 0.016, 0.0125], [0.52, 0, 0, 0.0185, 0.0135], [0.592, 0, 0, 0.0185, 0.0135]], 12, 2.4)
	at(Vector3(0, 0.548, 0), Basis(Z, -PI * 0.5), func():
		loft("iron", [[-0.03, 0, 0, 0.03, 0.03], [-0.018, 0, 0, 0.0335, 0.0335], [0.018, 0, 0, 0.0335, 0.0335], [0.034, 0, 0, 0.026, 0.026], [0.062, 0, 0, 0.0275, 0.0275], [0.078, 0, 0, 0.0325, 0.0325], [0.094, 0, 0, 0.037, 0.037], [0.103, 0, 0, 0.0355, 0.0355], [0.107, 0, 0, 0.027, 0.027]], 8, 3.6, true)
		loft("iron", [[-0.03, 0, 0, 0.0285, 0.0285], [-0.06, 0, 0, 0.0235, 0.028], [-0.096, 0, 0, 0.0075, 0.031], [-0.102, 0, 0, 0.003, 0.03]], 8, 3.6, true))
	orn("iron", "hammer", {"scale": 100.0})
	both_z(func():
		at(Vector3(0, 0.548, 0.0335), Basis(), func():
			for x: float in [-0.007, 0.007]:
				box("darksteel", Vector3(x, 0, 0), Vector3(0.0035, 0.022, 0.002), 0.0)
			box("darksteel", Vector3.ZERO, Vector3(0.014, 0.0035, 0.002), 0.0)))
	box("iron", Vector3(0, 0.594, 0), Vector3(0.026, 0.005, 0.0045), 0.0)
	turn("darkwood", 0.46, [[0.0168, 0], [0.0178, 0.004], [0.0178, 0.02], [0.0168, 0.024]], 12, Vector2(1.03, 0.8))
	coil("leather_dark", -0.09, 0.06, 0.0186, 10.0, 0.0032, {"sq": Vector2(1, 0.82), "sides": 4})
	ring("leather_dark", Vector3(0, -0.142, 0), Z, 0.014, 0.002, 5, 12)
	runes("oak", 0.12, 0.44, 0.01, 0.036, true)
	mark("Tip", Vector3(0.106, 0.548, 0))
	return 0.6


func _war_head(key: String, y: float, s: float) -> void:
	# Fluted neck, waffled face toward +X.
	at(Vector3(0, y, 0), Basis(Z, -PI * 0.5), func():
		loft(key, [[-0.026 * s, 0, 0, 0.026 * s, 0.026 * s], [-0.02 * s, 0, 0, 0.0325 * s, 0.0325 * s], [0.02 * s, 0, 0, 0.0325 * s, 0.0325 * s], [0.03 * s, 0, 0, 0.022 * s, 0.022 * s], [0.048 * s, 0, 0, 0.0205 * s, 0.0205 * s], [0.064 * s, 0, 0, 0.03 * s, 0.03 * s], [0.082 * s, 0, 0, 0.034 * s, 0.034 * s], [0.09 * s, 0, 0, 0.0335 * s, 0.0335 * s]], 8, 3.4, true)
		for i in 9:
			at(Vector3((i % 3 - 1) * 0.0195 * s, 0.09 * s, (i / 3 - 1) * 0.0195 * s), Basis(), func():
				turn(key, 0.0, [[0.0125 * s, -0.001], [0.0, 0.013 * s]], 4, Vector2.ONE, true, HI)))


func war_hammer() -> float:
	# Horseman's hammer: waffle face, raven's beak, langets down the haft.
	haft("darkwood", -0.12, 0.56, 0.0172, {"sides": 8, "flat": true})
	_war_head("steel", 0.55, 1.0)
	plate("steel", shape([Vector3(-0.024, 0.576, 1), Vector2(-0.07, 0.578), Vector2(-0.12, 0.552), Vector3(-0.158, 0.496, 1), Vector2(-0.112, 0.528), Vector2(-0.07, 0.536), Vector3(-0.024, 0.526, 1)]), 0.0135, {"bev": 0.009, "e": 0.001})
	at(Vector3(0, 0.575, 0), Basis(), func(): turn("steel", 0.0, [[0.02, 0.0], [0.013, 0.012], [0.0145, 0.022], [0.0, 0.1]], 4, Vector2.ONE, true, HI))
	_langets("iron", 0.33, 0.53, 0.0162, 4)
	collar("iron", 0.32, 0.0175, 0.014, Vector2.ONE)
	turn("iron", 0.112, [[0.018, 0], [0.034, 0.003], [0.036, 0.006], [0.018, 0.012]], 16)
	grip("strap", -0.095, 0.105, 0.0182, "leather_dark", "leather", Vector2.ONE)
	turn("iron", -0.12, [[0.0, -0.034], [0.012, -0.028], [0.0235, -0.016], [0.0235, -0.004], [0.018, 0.004]], 8, Vector2.ONE, true)
	runes("darkwood", 0.135, 0.31, 0.01, 0.034, true)
	mark("Tip", Vector3(0.1, 0.55, 0))
	return 0.62


func runehammer() -> float:
	# A carved standing stone on a haft: three bronze bands, runes on each face.
	haft("darkwood", -0.12, 0.57, 0.018, {"n": 14})
	at(Vector3(0, 0.548, 0), Basis(Z, -PI * 0.5), func():
		loft("darksteel#head", [[-0.108, 0, 0, 0.034, 0.03], [-0.098, 0, 0, 0.042, 0.038], [-0.05, 0, 0, 0.037, 0.034], [0.05, 0, 0, 0.037, 0.034], [0.098, 0, 0, 0.042, 0.038], [0.108, 0, 0, 0.034, 0.03]], 8, 4.0, true)
		for y: float in [-0.078, 0.0, 0.078]:
			loft("bronze", [[y - 0.009, 0, 0, 0.041, 0.038], [y - 0.006, 0, 0, 0.0445, 0.041], [y + 0.006, 0, 0, 0.0445, 0.041], [y + 0.009, 0, 0, 0.041, 0.038]], 8, 4.0, true))
	both_z(func():
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 0.039, 0.548, 0.0346), Basis(), func():
				tb("glow_relic", [Vector3(0, -0.022, 0), Vector3(0, 0.022, 0)], 0.0022, {"sides": 4})
				tb("glow_relic", [Vector3(0, 0.02, 0), Vector3(s * 0.013, 0.007, 0)], 0.002, {"sides": 4})
				tb("glow_relic", [Vector3(0, 0.002, 0), Vector3(-s * 0.013, -0.012, 0)], 0.002, {"sides": 4})
				tb("glow_relic", [Vector3(0, -0.006, 0), Vector3(s * 0.011, -0.018, 0)], 0.002, {"sides": 4}))
		gem("relic", Vector3(0, 0.548, 0.0405), Z, 0.0125, "bronze"))
	turn("bronze", 0.588, [[0.027, 0], [0.025, 0.008], [0.012, 0.018], [0.0, 0.02]], 8, Vector2.ONE, true)
	for y: float in [0.48, 0.13, -0.105]:
		collar("bronze", y, 0.0184, 0.016, Vector2.ONE)
	grip("diamond", -0.092, 0.115, 0.018, "plain:leather", "leather_dark", Vector2.ONE)
	turn("bronze", -0.12, [[0.0, -0.036], [0.018, -0.03], [0.024, -0.016], [0.018, 0.002]], 6, Vector2.ONE, true)
	ribbon("leather_dark", [Vector3(0.01, -0.15, 0), Vector3(0.028, -0.18, 0.006), Vector3(0.022, -0.23, 0.002)], 0.008)
	runes("darkwood", 0.16, 0.46, 0.011, 0.038, true)
	mark("Tip", Vector3(0.108, 0.548, 0))
	return 0.6


func lucerne_hammer() -> float:
	# Four-pronged claw, long beak, blade-like top spike, on a studded pole.
	haft("ash", -0.12, 0.72, 0.017, {"sides": 8, "flat": true})
	at(Vector3(0, 0.7, 0), Basis(Z, -PI * 0.5), func():
		loft("steel", [[-0.028, 0, 0, 0.024, 0.022], [-0.018, 0, 0, 0.029, 0.027], [0.018, 0, 0, 0.029, 0.027], [0.034, 0, 0, 0.0225, 0.0225], [0.046, 0, 0, 0.027, 0.027]], 8, 3.4, true)
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				tb("steel", [Vector3(sx * 0.013, 0.04, sz * 0.013), Vector3(sx * 0.022, 0.066, sz * 0.022), Vector3(sx * 0.02, 0.105, sz * 0.02)], [[0, 0.0115], [1, 0.0006]], {"sides": 4, "flat": true, "col": HI}))
	plate("steel", shape([Vector3(-0.02, 0.722, 1), Vector2(-0.06, 0.72), Vector3(-0.172, 0.678, 1), Vector2(-0.07, 0.69), Vector3(-0.02, 0.676, 1)]), 0.0115, {"bev": 0.008, "e": 0.001})
	at(Vector3(0, 0.725, 0), Basis(), func():
		turn("steel", 0.0, [[0.022, 0], [0.013, 0.012], [0.015, 0.02], [0.011, 0.03]], 8, Vector2.ONE, true)
		blade("steel", {"y": 0.028, "L": 0.23, "r": [[0, 0.008], [0.12, 0.0185], [0.6, 0.0095], [1, 0]], "ht": 0.0075, "fw": 0.06, "fd": -0.2, "cz": 0.88}))
	_langets("steel", 0.42, 0.68, 0.0162, 5)
	for i in 5:
		for k in 2:
			stud("bronze", Vector3(cos(PI * k + i) * 0.0165, 0.17 + i * 0.045, sin(PI * k + i) * 0.0165), Vector3(cos(PI * k + i), 0, sin(PI * k + i)), 0.0045, 0.7, 6)
	turn("steel", 0.118, [[0.018, 0], [0.038, 0.002], [0.04, 0.005], [0.018, 0.012]], 8, Vector2.ONE, true)
	grip("cord", -0.095, 0.112, 0.018, "leather_dark", "leather", Vector2.ONE)
	turn("steel", -0.12, [[0.0, -0.06], [0.008, -0.04], [0.02, -0.014], [0.018, 0.004]], 8, Vector2.ONE, true)
	runes("ash", 0.15, 0.4, 0.01, 0.034, true)
	mark("Tip", Vector3(0.105, 0.7, 0))
	return 0.78


func sovereigns_gavel() -> float:
	# A judge's gavel for giants: turned gold drums, an ivory haft, scales of justice.
	haft("plain:cloth_ivory", -0.12, 0.54, 0.0165, {"n": 10})
	at(Vector3(0, 0.548, 0), Basis(Z, -PI * 0.5), func():
		both_x_y(func():
			turn("gold", 0.0, [[0.036, 0.0], [0.036, 0.012], [0.041, 0.016], [0.041, 0.022], [0.034, 0.028], [0.031, 0.04], [0.033, 0.058], [0.042, 0.068], [0.05, 0.074], [0.053, 0.082], [0.053, 0.1], [0.049, 0.108], [0.0, 0.112]], 24)
			turn("silver", 0.0, [[0.0545, 0.086], [0.056, 0.089], [0.056, 0.094], [0.0545, 0.097]], 24)
			for i in 12:
				var a := TAU * i / 12.0
				stud("silver", Vector3(cos(a) * 0.0365, 0.006, sin(a) * 0.0365), Vector3(cos(a), 0, sin(a)), 0.0036, 0.7, 6)
				leaf("gold", Vector3(cos(a) * 0.033, 0.035, sin(a) * 0.033), Vector3(cos(a) * 0.35, 1, sin(a) * 0.35), Vector3(cos(a), 0, sin(a)), 0.036, 0.016, {"curl": 0.08, "n": 4})
			gem("holy", Vector3(0, 0.111, 0), Y, 0.0145, "silver", 10)))
	loft("gold", [[0.485, 0, 0, 0.018, 0.018], [0.5, 0, 0, 0.026, 0.026], [0.53, 0, 0, 0.031, 0.031], [0.575, 0, 0, 0.03, 0.03], [0.592, 0, 0, 0.018, 0.018]], 14)
	# Crown and orb on top.
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		leaf("gold", d * 0.017 + Y * 0.588, d * 0.35 + Y, d, 0.028, 0.0145, {"curl": 0.15, "n": 4})
	ball("silver", Vector3(0, 0.6, 0), 0.0135, 12)
	both_z(func(): gem("holy", Vector3(0, 0.55, 0.0305), Z, 0.0125, "silver"))
	for y: float in [0.46, 0.3, 0.125, -0.105]:
		turn("gold", y, [[0.0165, -0.01], [0.02, -0.007], [0.02, -0.003], [0.0225, 0.0], [0.02, 0.003], [0.02, 0.007], [0.0165, 0.01]], 14)
	coil("gold", 0.31, 0.45, 0.0168, 2.5, 0.0024, {"res": 14})
	grip("wire", -0.095, 0.115, 0.0175, "cloth_crimson", "gold", Vector2.ONE)
	turn("gold", -0.12, [[0.0, -0.045], [0.008, -0.042], [0.009, -0.036], [0.021, -0.026], [0.0245, -0.014], [0.018, 0.002]], 14)
	runes("plain:cloth_ivory", 0.14, 0.29, 0.01, 0.032, true)
	mark("Tip", Vector3(0.112, 0.548, 0))
	return 0.62


## Both ends of a head lying along Y.
func both_x_y(f: Callable) -> void:
	at(Vector3.ZERO, Basis(), f)
	at(Vector3.ZERO, Basis(X, -Y, Z), f)


func thunderclap() -> float:
	# A bell of storm-glass between silver jaws; the strike rings it.
	haft("darkwood", -0.12, 0.52, 0.0175)
	at(Vector3(0, 0.552, 0), Basis(Z, -PI * 0.5), func():
		both_x_y(func():
			turn("silver", 0.0, [[0.03, 0.036], [0.044, 0.042], [0.05, 0.052], [0.05, 0.062], [0.044, 0.07], [0.046, 0.082], [0.054, 0.096], [0.055, 0.106], [0.048, 0.114], [0.03, 0.117], [0.0, 0.118]], 8, Vector2.ONE, true)
			for i in 8:
				var a := TAU * (i + 0.5) / 8.0
				var d := Vector3(cos(a), 0, sin(a))
				tb("gold", [d * 0.045 + Y * 0.044, d * 0.052 + Y * 0.022, d * 0.044 + Y * 0.012, d * 0.05 - Y * 0.001], [[0, 0.0045], [1, 0.0025]], {"steps": 1, "sides": 5, "flat": true}))
		turn("glow_storm", 0.0, [[0.024, -0.038], [0.035, -0.02], [0.038, 0.0], [0.035, 0.02], [0.024, 0.038]], 12, Vector2.ONE, false, MID))
	# Lightning crest over the top, both ways.
	both_x(func():
		both_z(func():
			plate("gold", shape([Vector3(0.0, 0.612, 1), Vector3(0.034, 0.66, 1), Vector3(0.022, 0.662, 1), Vector3(0.055, 0.722, 1), Vector3(0.006, 0.672, 1), Vector3(0.018, 0.668, 1), Vector3(-0.004, 0.64, 1)]), 0.005, {"bev": 0.002})))
	loft("gold", [[0.47, 0, 0, 0.0185, 0.0185], [0.492, 0, 0, 0.026, 0.026], [0.505, 0, 0, 0.02, 0.02]], 12)
	loft("gold", [[0.59, 0, 0, 0.018, 0.018], [0.605, 0, 0, 0.024, 0.024], [0.618, 0, 0, 0.012, 0.012]], 12)
	both_z(func(): tb("gold", [Vector3(0, 0.496, 0.022), Vector3(0, 0.52, 0.046), Vector3(0, 0.584, 0.046), Vector3(0, 0.606, 0.02)], 0.0062, {"sides": 6}))
	for y: float in [0.44, 0.13, -0.105]:
		collar("gold", y, 0.018, 0.016, Vector2.ONE)
	both_z(func(): tb("gold", [Vector3(0.0, 0.43, 0.017), Vector3(0.006, 0.36, 0.0165), Vector3(-0.006, 0.352, 0.0165), Vector3(0.004, 0.27, 0.017), Vector3(-0.004, 0.262, 0.017), Vector3(0.0, 0.19, 0.017)], [[0, 0.004], [1, 0.0008]], {"steps": 1, "sides": 5}))
	grip("wire", -0.092, 0.118, 0.0182, "cloth_midnight", "gold", Vector2.ONE)
	turn("silver", -0.12, [[0.0, -0.03], [0.016, -0.026], [0.024, -0.014], [0.018, 0.002]], 8, Vector2.ONE, true)
	gem("storm", Vector3(0, -0.148, 0), -Y, 0.011, "gold")
	runes("darkwood", 0.15, 0.42, 0.011, 0.038, true)
	mark("Tip", Vector3(0.118, 0.552, 0))
	return 0.66


# --- mauls ---------------------------------------------------------------------------------

func stone_maul() -> float:
	# A lump of the Wall lashed into a split post with rawhide and rope.
	haft("oak", -0.38, 0.92, 0.0245, {"wob": 0.003, "knots": 5, "sides": 9, "swell": [[0, 0.95], [0.8, 1.0], [1, 1.25]], "n": 18})
	rock("stone", Vector3(0.0, 0.965, 0), Vector3(0.155, 0.088, 0.086), 4, 0.1, 7, 10, 3.6)
	both_z(func():   # the two halves of the split post clasp the stone
		tb("oak", [Vector3(0, 0.84, 0.016), Vector3(-0.004, 0.89, 0.07), Vector3(0.002, 0.97, 0.094), Vector3(0, 1.05, 0.074), Vector3(0.004, 1.085, 0.03)], [[0, 0.017], [1, 0.012]], {"sides": 7}))
	for i in 5:
		var x := -0.05 + i * 0.025
		ring("leather", Vector3(x, 0.965, 0), Vector3(1, 0.18 * (i % 2 - 0.5), 0), 0.101, 0.0085, 6, 14)
	_lash("string", 0.845, 0.032, 6, 0.0065)
	_lash("string", 1.085, 0.026, 3, 0.0055)
	for i in 5:
		stud("plain:leaf", Vector3(-0.09 + i * 0.045, 1.03 + 0.008 * (i % 2), 0.03 * (1 if i % 2 else -1)), Vector3(0, 1, 0.3 * (1 if i % 2 else -1)), 0.02, 0.35, 7)
	tb("string", [Vector3(0.03, 0.85, 0.01), Vector3(0.055, 0.8, 0.016), Vector3(0.045, 0.72, 0.01)], 0.005, {"sides": 5})
	grip("strap", -0.33, -0.16, 0.0258, "leather", "leather_dark", Vector2.ONE)
	grip("strap", -0.1, 0.12, 0.0262, "leather", "leather_dark", Vector2.ONE)
	runes("oak", 0.16, 0.76, 0.012, 0.045, true)
	mark("Tip", Vector3(0.155, 0.965, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.06


func iron_maul() -> float:
	# A foundry block with banded ends, rivets, and wedges through the eye.
	haft("darkwood", -0.38, 1.07, 0.024, {"sides": 8, "flat": true, "n": 18})
	at(Vector3(0, 0.965, 0), Basis(Z, -PI * 0.5), func():
		loft("iron#head", [[-0.15, 0, 0, 0.06, 0.06], [-0.138, 0, 0, 0.074, 0.074], [-0.1, 0, 0, 0.0745, 0.0745], [-0.09, 0, 0, 0.063, 0.063], [0.09, 0, 0, 0.063, 0.063], [0.1, 0, 0, 0.0745, 0.0745], [0.138, 0, 0, 0.074, 0.074], [0.15, 0, 0, 0.06, 0.06]], 8, 5.0, true)
		for y: float in [-0.052, 0.052]:
			loft("iron", [[y - 0.016, 0, 0, 0.065, 0.065], [y - 0.012, 0, 0, 0.07, 0.07], [y + 0.012, 0, 0, 0.07, 0.07], [y + 0.016, 0, 0, 0.065, 0.065]], 8, 5.0, true)
			for f: Vector3 in [X, -X, Z, -Z]:
				for q: float in [-0.04, 0.0, 0.04]:
					var side := Y.cross(f)
					stud("iron", f * 0.07 + side * q + Y * y, f, 0.0085, 0.7, 6))
	orn("iron#head", "hammer", {"scale": 32.0})
	loft("iron", [[0.86, 0, 0, 0.028, 0.028], [0.875, 0, 0, 0.036, 0.036], [0.905, 0, 0, 0.036, 0.036]], 8, 4.0, true)
	loft("iron", [[1.025, 0, 0, 0.036, 0.036], [1.05, 0, 0, 0.034, 0.034], [1.062, 0, 0, 0.027, 0.027]], 8, 4.0, true)
	for a: float in [0.0, 0.9]:
		at(Vector3(0, 1.066, 0), Basis(Y, a), func(): box("steel", Vector3.ZERO, Vector3(0.036, 0.016, 0.006), 0.0))
	_langets("iron", 0.62, 0.87, 0.0225, 4, 0.02)
	for y: float in [0.6, 0.16, -0.125]:
		collar("iron", y, 0.0245, 0.026, Vector2.ONE)
	grip("wrap", -0.34, -0.15, 0.0255, "leather_dark", "", Vector2.ONE)
	grip("wrap", -0.1, 0.135, 0.0255, "leather_dark", "", Vector2.ONE)
	turn("iron", -0.38, [[0.0, -0.036], [0.022, -0.032], [0.031, -0.018], [0.031, 0.006], [0.025, 0.012]], 8, Vector2.ONE, true)
	ring("iron", Vector3(0, -0.432, 0), Z, 0.018, 0.0045, 6, 14)
	runes("darkwood", 0.19, 0.58, 0.012, 0.045, true)
	mark("Tip", Vector3(0.15, 0.965, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.07


func the_kedge() -> float:
	# The Patience's kedge anchor, the small one you row out and throw to pull
	# a stuck ship free. A hundred and ten years in dry sand, and the coral on
	# it is still growing.
	haft("iron", -0.36, 0.93, 0.0215, {"sides": 8, "flat": true, "n": 18, "swell": [[0, 0.9], [0.75, 1.0], [1, 1.5]]})
	# The crown and the two arms.
	both_x(func():
		tb("iron", [Vector3(-0.004, 0.965, 0), Vector3(0.075, 0.952, 0), Vector3(0.158, 0.898, 0), Vector3(0.212, 0.812, 0), Vector3(0.226, 0.742, 0)], [[0, 0.036], [0.35, 0.029], [0.75, 0.0195], [1, 0.0125]], {"sides": 8, "flat": true, "steps": 6})
		# A fluke: a spade of plate set across the arm's end, its bill out past it.
		at(Vector3(0.205, 0.806, 0), Basis(Z, 0.20) * Basis(Y, PI * 0.5), func():
			plate("iron", shape([Vector3(0, 0.058, 1), Vector2(0.044, 0.030), Vector2(0.062, -0.022), Vector2(0.046, -0.062), Vector3(0.0, -0.115, 1), Vector2(-0.046, -0.062), Vector2(-0.062, -0.022), Vector2(-0.044, 0.030)], 5), 0.0095, {"bev": 0.007, "e": 0.0012, "ke": "steel"}))
		for i in 3:
			stud("iron", Vector3(0.196 + i * 0.011, 0.836 - i * 0.034, 0.012), Vector3(-0.3, 0.1, 1), 0.0062, 0.7, 7)
			stud("iron", Vector3(0.196 + i * 0.011, 0.836 - i * 0.034, -0.012), Vector3(-0.3, 0.1, -1), 0.0062, 0.7, 7))
	loft("iron", [[0.905, 0, 0, 0.037, 0.037], [0.93, 0, 0, 0.052, 0.046], [0.975, 0, 0, 0.056, 0.048], [1.012, 0, 0, 0.04, 0.038], [1.022, 0, 0, 0.024, 0.024]], 8, 2.6, true)
	# The stock: a wooden bar with iron bands, below the head.
	at(Vector3(0, 0.575, 0), Basis(X, PI * 0.5), func():
		loft("darkwood", [[-0.135, 0, 0, 0.0145, 0.0145], [-0.125, 0, 0, 0.0185, 0.0185], [0.0, 0, 0, 0.029, 0.027], [0.125, 0, 0, 0.0185, 0.0185], [0.135, 0, 0, 0.0145, 0.0145]], 8, 3.2, true)
		for y: float in [-0.098, -0.045, 0.045, 0.098]:
			loft("bronze", [[y - 0.008, 0, 0, 0.0235, 0.0235], [y - 0.006, 0, 0, 0.0262, 0.0262] if absf(y) > 0.06 else [y - 0.006, 0, 0, 0.0305, 0.0295], [y + 0.006, 0, 0, 0.0262, 0.0262] if absf(y) > 0.06 else [y + 0.006, 0, 0, 0.0305, 0.0295], [y + 0.008, 0, 0, 0.0235, 0.0235]], 8, 3.2, true))
	# Ring and chain.
	ring("iron", Vector3(0, -0.408, 0), Z, 0.036, 0.0072, 8, 22)
	chain("chain", Vector3(0.036, -0.408, 0.0), Vector3(0.018, 0.50, 0.026), 26, 0.0115, 0.0)
	for a: float in [0.0, 0.5]:
		ring("chain", Vector3(0, 0.52 + a * 0.03, 0), Vector3(0.18 - a * 0.6, 1, 0.1), 0.030, 0.0052, 6, 16)
	# Rope round the throat, a rag of blue sailcloth, coral and barnacles.
	_lash("string", 0.86, 0.036, 6, 0.0056)
	ribbon("plain:cloth_teal", [Vector3(0.03, 0.855, 0.02), Vector3(0.07, 0.81, 0.045), Vector3(0.075, 0.74, 0.04), Vector3(0.10, 0.66, 0.055)], 0.05, Vector3(0.4, 0.1, 1))
	for c: Array in [[Vector3(-0.045, 0.985, 0.03), Vector3(-0.3, 1, 0.5), 5, 0.075], [Vector3(0.10, 0.955, -0.02), Vector3(0.3, 1, -0.4), 4, 0.06], [Vector3(-0.15, 0.925, 0.012), Vector3(-0.5, 1, 0.3), 4, 0.05]]:
		for i in int(c[2]):
			var a := i * 2.4
			var d: Vector3 = (c[1] as Vector3).normalized() + Vector3(cos(a), 0.1, sin(a)) * 0.55
			var l: float = float(c[3]) * (1.0 - 0.12 * i)
			var p: Vector3 = c[0]
			tb("coral", [p, p + d * l * 0.5 + Vector3(0, 0.006, 0), p + d * l], [[0, 0.0085], [0.6, 0.0062], [0.94, 0.0072], [1, 0.002]], {"sides": 6})
			tb("coral", [p + d * l * 0.45, p + d * l * 0.6 + Vector3(sin(a), 0.6, cos(a)) * l * 0.35], [[0, 0.0058], [0.85, 0.005], [1, 0.0015]], {"sides": 5})
	for i in 13:
		var a := i * 1.31
		var x: float = [-0.19, -0.11, 0.05, 0.13, 0.18, -0.06, 0.02, -0.21, 0.2, 0.08, -0.13, 0.155, -0.03][i]
		var y := 0.965 - x * x * 3.0
		var out := Vector3(0, sin(a), cos(a)).normalized()
		at(Vector3(x, y, 0) + out * (0.034 - absf(x) * 0.09), along(out), func():
			turn("plain:bone", -0.004, [[0.0095, 0.0], [0.0085, 0.006], [0.0052, 0.0125], [0.0036, 0.012], [0.0, 0.006]], 8, Vector2.ONE, true))
	both_z(func(): gem("water", Vector3(0, 0.962, 0.046), Z, 0.0175, "bronze", 10))
	grip("strap", -0.32, -0.15, 0.0235, "leather_dark", "string", Vector2.ONE)
	grip("strap", -0.1, 0.12, 0.0235, "leather_dark", "string", Vector2.ONE)
	runes("iron", 0.16, 0.5, 0.012, 0.045, true)
	mark("Tip", Vector3(0.2, 0.9, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.05


func mothers_heart() -> float:
	# What the Leafmother leaves you (scripts/beyond/places/leafmother.gd): a seed of her own heart, still lit,
	# held in a fist of her roots at the end of the branch it grew on. The last three leaves have not let go.
	haft("bark", -0.34, 0.74, 0.0195, {"wob": 0.003, "sides": 9, "n": 22, "swell": [[0, 1.05], [0.5, 0.95], [1, 1.7]]})
	loft("bark", [[0.70, 0, 0, 0.026, 0.026], [0.755, 0, 0, 0.040, 0.044], [0.80, 0, 0, 0.030, 0.036], [0.81, 0, 0, 0.012, 0.014]], 10, 2.0, true)
	for k in 3:
		var a := k * TAU / 3.0
		var pts: Array = []
		for i in 15:
			var t := i / 14.0
			var w := a + t * 5.2
			var r := 0.019 + 0.007 * sin(t * 9.0 + k)
			pts.append(Vector3(cos(w) * r, lerpf(-0.36, 0.76, t), sin(w) * r))
		tb("bark", pts, [[0, 0.003], [0.12, 0.008], [0.85, 0.0095], [1, 0.012]], {"sides": 6, "steps": 2})
	# The seed, ribbed and alight.
	loft("gleam_dragon", [[0.775, 0, 0, 0.012, 0.012], [0.80, 0, 0, 0.040, 0.046], [0.86, 0, 0, 0.066, 0.078], [0.92, 0, 0, 0.065, 0.077], [0.985, 0, 0, 0.044, 0.044], [1.03, 0, 0, 0.008, 0.008]], 14)
	orn("gleam_dragon", "cracks", {"scale": 30.0, "dark": 0.8})
	for i in 9:
		var a := i * TAU / 9.0
		var pts: Array = []
		for j in 7:
			var t := j / 6.0
			var w := a + t * 0.9
			var r := 0.077 * pow(sin(PI * clampf(0.08 + t * 0.86, 0.0, 1.0)), 0.62)
			pts.append(Vector3(cos(w) * r, lerpf(0.785, 1.02, t), sin(w) * r))
		tb("bark", pts, [[0, 0.007], [0.5, 0.0085], [1, 0.003]], {"sides": 5, "steps": 2})
	# Her fist: four roots a side, wound out of the haft and shut over it; where they cross they make the striking faces.
	both_x(func():
		for k in 4:
			var z := (k - 1.5) * 0.030
			var q := 1.0 - absf(k - 1.5) * 0.16
			tb("bark", [Vector3(0.012, 0.70 - 0.02 * (k % 2), z * 0.35), Vector3(0.062 * q + 0.014, 0.755, z * 0.9), Vector3(0.128 * q, 0.835 + 0.012 * (k % 2), z * 1.25), Vector3(0.137 * q, 0.915, z * 1.3), Vector3(0.092 * q, 0.995 + 0.01 * k, z * 1.05), Vector3(0.022, 1.045 + 0.006 * k, z * 0.7), Vector3(-0.030, 1.052 - 0.01 * k, z * 0.5)],
				[[0, 0.016], [0.35, 0.0215], [0.55, 0.0235], [0.8, 0.0165], [1, 0.003]], {"sides": 8, "steps": 5})
			ball("bark", Vector3(0.140 * q, 0.872 + 0.02 * (k % 2), z * 1.3), 0.0245, 8, Vector3(0.85, 1.15, 0.95))
		# The stump of a limb on either side: what it strikes with, its rings worn smooth.
		at(Vector3(0.088, 0.885, 0), along(X), func():
			loft("bark", [[0.0, 0, 0, 0.066, 0.060], [0.05, 0, 0, 0.070, 0.063], [0.10, 0, 0, 0.076, 0.069], [0.128, 0, 0, 0.079, 0.071], [0.136, 0, 0, 0.073, 0.066]], 14, 2.2, true)
			turn("darkwood", 0.132, [[0.070, 0.0], [0.069, 0.006], [0.058, 0.0075], [0.056, 0.0055], [0.044, 0.0085], [0.042, 0.006], [0.028, 0.0095], [0.026, 0.007], [0.011, 0.010], [0.0, 0.0095]], 16, Vector2(1.0, 0.92), true)
			for q in 7:
				var w := q * TAU / 7.0
				tb("bark", [Vector3(cos(w) * 0.062, -0.02, sin(w) * 0.056), Vector3(cos(w + 0.15) * 0.074, 0.05, sin(w + 0.15) * 0.067), Vector3(cos(w + 0.3) * 0.083, 0.125, sin(w + 0.3) * 0.075)], [[0, 0.004], [0.5, 0.0085], [1, 0.006]], {"sides": 5}))
		spike("bark", Vector3(0.085, 0.79, 0.030), Vector3(0.9, -0.55, 0.3), 0.060, 0.008, 6)
		spike("bark", Vector3(0.060, 1.02, -0.022), Vector3(0.55, 1, -0.2), 0.072, 0.008, 6))
	for k in 5:          # splinters standing up out of the top, like her crown
		var a := k * 1.37 + 0.4
		spike("bark", Vector3(cos(a) * 0.016, 1.03, sin(a) * 0.016), Vector3(cos(a) * 0.38, 1, sin(a) * 0.38), 0.075 + 0.018 * (k % 3), 0.0085, 6)
	for q: Array in [[Vector3(0.045, 1.075, 0.012), Vector3(0.7, 0.55, 0.3), 0.070], [Vector3(-0.036, 1.085, -0.018), Vector3(-0.75, 0.45, -0.25), 0.062], [Vector3(0.016, 0.70, 0.028), Vector3(0.3, -0.75, 0.7), 0.066]]:
		leaf("plain:cloth_crimson", q[0], q[1], Vector3(0.1, 0.5, 1).normalized(), q[2], float(q[2]) * 0.62, {"curl": 0.25, "fold": 0.3})
	grip("strap", -0.30, -0.13, 0.026, "leather_dark", "string", Vector2.ONE)
	grip("strap", -0.08, 0.14, 0.026, "leather_dark", "string", Vector2.ONE)
	for i in 5:
		var a := TAU * i / 5.0
		tb("bark", [Vector3(0, -0.335, 0), Vector3(cos(a) * 0.026, -0.365, sin(a) * 0.026), Vector3(cos(a) * 0.010, -0.405, sin(a) * 0.010), Vector3(cos(a + 1.0) * 0.022, -0.435, sin(a + 1.0) * 0.022)], [[0, 0.011], [1, 0.0012]], {"sides": 5})
	mark("Tip", Vector3(0.15, 0.87, 0))
	mark("OffGrip", Vector3(0, -0.22, 0))
	return 1.12


func glacier_hammer() -> float:
	# Berg ice in a silver cage, the heart lit inside, icicles off the bars.
	haft("ash", -0.38, 0.9, 0.0238, {"n": 18})
	rock("ice", Vector3(0, 0.965, 0), Vector3(0.135, 0.075, 0.075), 21, 0.12, 6, 8, 3.2)
	for i in 10:
		var s := 1.0 if i % 2 == 0 else -1.0
		var a := i * 1.3
		crystal("ice", Vector3(s * 0.075, 0.965 + sin(a) * 0.035, cos(a) * 0.035), Vector3(s, sin(a) * 0.55, cos(a) * 0.55), 0.09 + 0.018 * (i % 3), 0.026 - 0.002 * (i % 3), 6, i)
	both_x(func():
		both_z(func():
			for q: float in [-1.0, 1.0]:
				tb("silver", [Vector3(0, 0.965 + q * 0.082, 0.012), Vector3(0.05, 0.965 + q * 0.078, 0.052), Vector3(0.105, 0.965 + q * 0.045, 0.062), Vector3(0.128, 0.965 + q * 0.006, 0.066)], [[0, 0.0098], [1, 0.0062]], {"sides": 7})
			crystal("ice", Vector3(0.05, 0.878, 0.05), -Y, 0.05, 0.007, 5)
			crystal("ice", Vector3(0.09, 0.902, 0.058), -Y, 0.032, 0.0055, 5))
		ring("silver", Vector3(0.128, 0.965, 0), X, 0.068, 0.008, 6, 18))
	both_z(func(): gem("frost", Vector3(0, 0.965, 0.078), Z, 0.026, "silver", 6))
	loft("silver", [[0.835, 0, 0, 0.026, 0.026], [0.86, 0, 0, 0.034, 0.034], [0.895, 0, 0, 0.026, 0.026]], 12)
	turn("silver", 1.038, [[0.026, 0], [0.028, 0.012], [0.012, 0.028], [0.0, 0.03]], 10)
	crystal("ice", Vector3(0, 1.055, 0), Y, 0.085, 0.018)
	for y: float in [0.68, 0.16, -0.125]:
		collar("silver", y, 0.0245, 0.024, Vector2.ONE)
	both_z(func(): tb("silver", [Vector3(0, 0.84, 0.026), Vector3(0.005, 0.78, 0.024), Vector3(-0.005, 0.73, 0.024), Vector3(0, 0.69, 0.024)], [[0, 0.006], [1, 0.003]]))
	grip("cord", -0.34, -0.15, 0.0252, "leather_dark", "cloth_ivory", Vector2.ONE)
	grip("cord", -0.1, 0.135, 0.0252, "leather_dark", "cloth_ivory", Vector2.ONE)
	turn("silver", -0.38, [[0.0, -0.02], [0.024, -0.016], [0.03, -0.004], [0.025, 0.01]], 10)
	crystal("ice", Vector3(0, -0.392, 0), -Y, 0.06, 0.0165)
	runes("ash", 0.19, 0.66, 0.012, 0.045, true)
	mark("Tip", Vector3(0.165, 0.965, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.1


func stormcaller_maul() -> float:
	# Two dark drums around a caged thunderhead, gold rods like a lightning mast.
	haft("darkwood", -0.38, 0.9, 0.0238, {"n": 18})
	at(Vector3(0, 0.965, 0), Basis(Z, -PI * 0.5), func():
		both_x_y(func():
			turn("darksteel", 0.0, [[0.05, 0.044], [0.07, 0.05], [0.074, 0.062], [0.07, 0.074], [0.07, 0.112], [0.08, 0.124], [0.084, 0.14], [0.076, 0.152], [0.05, 0.155], [0.046, 0.149], [0.0, 0.149]], 10, Vector2.ONE, true)
			turn("gold", 0.0, [[0.0715, 0.08], [0.0765, 0.084], [0.0765, 0.102], [0.0715, 0.106]], 10, Vector2.ONE, true)
			for i in 5:
				var a := TAU * i / 5.0
				at(Vector3(0, 0.0935, 0), Basis(Y, a), func():
					at(Vector3(0, 0, 0.0765), Basis(), func(): plate("glow_storm", shape([Vector3(-0.002, 0.009, 1), Vector3(0.006, 0.009, 1), Vector3(0.001, 0.002, 1), Vector3(0.006, 0.002, 1), Vector3(-0.004, -0.009, 1), Vector3(-0.001, -0.001, 1), Vector3(-0.006, -0.001, 1)]), 0.001))))
		ball("glow_storm", Vector3.ZERO, 0.041, 14, Vector3.ONE, MID)
		for i in 6:
			var a := TAU * i / 6.0
			var d := Vector3(cos(a), 0, sin(a))
			tb("gold", [d * 0.062 - Y * 0.05, d * 0.056 - Y * 0.016, d * 0.064 + Y * 0.012, d * 0.062 + Y * 0.05], 0.0058, {"steps": 1, "sides": 6}))
	loft("gold", [[0.8, 0, 0, 0.0255, 0.0255], [0.83, 0, 0, 0.036, 0.036], [0.88, 0, 0, 0.032, 0.032], [0.915, 0, 0, 0.045, 0.045]], 10, 2.0, true)
	loft("gold", [[1.018, 0, 0, 0.045, 0.045], [1.04, 0, 0, 0.026, 0.026], [1.055, 0, 0, 0.03, 0.03], [1.066, 0, 0, 0.012, 0.012]], 10, 2.0, true)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("gold", [d * 0.016 + Y * 1.055, d * 0.034 + Y * 1.09, d * 0.018 + Y * 1.105, d * 0.034 + Y * 1.16], [[0, 0.0075], [1, 0.0008]], {"steps": 1, "sides": 5, "flat": true})
	spike("gold", Vector3(0, 1.06, 0), Y, 0.13, 0.0085)
	for y: float in [0.64, 0.16, -0.125]:
		collar("gold", y, 0.0245, 0.024, Vector2.ONE)
	_langets("gold", 0.66, 0.81, 0.0225, 3, 0.016)
	grip("wire", -0.34, -0.15, 0.0252, "cloth_midnight", "gold", Vector2.ONE)
	grip("wire", -0.1, 0.135, 0.0252, "cloth_midnight", "gold", Vector2.ONE)
	turn("darksteel", -0.38, [[0.0, -0.06], [0.012, -0.045], [0.03, -0.026], [0.03, -0.006], [0.025, 0.01]], 8, Vector2.ONE, true)
	runes("darkwood", 0.19, 0.62, 0.012, 0.045, true)
	mark("Tip", Vector3(0.155, 0.965, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.1


func anvilfall() -> float:
	# A star-iron anvil, true to form: horn, step, hardy hole, gold inlay, comet
	# tails flowing back from the horn.
	haft("silver", -0.38, 0.88, 0.0235, {"n": 18})
	var body := shape([Vector3(-0.115, 0.902, 1), Vector2(-0.075, 0.925), Vector2(-0.056, 0.955), Vector2(-0.07, 0.985), Vector3(-0.135, 1.0, 1), Vector3(-0.15, 1.05, 1), Vector3(0.105, 1.05, 1), Vector3(0.108, 1.038, 1), Vector2(0.17, 1.034), Vector3(0.255, 1.022, 1),
		Vector2(0.175, 0.99), Vector2(0.095, 0.982), Vector2(0.056, 0.955), Vector2(0.075, 0.925), Vector3(0.115, 0.902, 1), Vector3(0.115, 0.872, 1), Vector3(-0.115, 0.872, 1)], 6)
	plate("silver", body, 0.062, {"bev": 0.011, "e": 0.046, "thin": [0.12, 0.25, 0.008]})
	box("gold", Vector3(-0.022, 1.052, 0), Vector3(0.25, 0.008, 0.116), 0.003, 1)
	box("darksteel", Vector3(-0.11, 1.0565, 0), Vector3(0.02, 0.002, 0.02), 0.0)
	both_z(func():
		plate("gold", shape([Vector3(-0.1, 0.878, 1), Vector3(-0.1, 0.888, 1), Vector3(0.1, 0.888, 1), Vector3(0.1, 0.878, 1)]), 0.0635, {"bev": 0.0015})
		at(Vector3(0, 0.957, 0.0615), Basis(), func():
			gem("metal", Vector3.ZERO, Z, 0.0235, "gold", 8)
			for i in 8:
				var a := TAU * i / 8.0
				at(Vector3.ZERO, Basis(Z, a), func(): plate("gold", shape([Vector3(-0.0045, 0.03, 1), Vector3(0, 0.058 if i % 2 == 0 else 0.044, 1), Vector3(0.0045, 0.03, 1)]), 0.0022, {"bev": 0.0012})))
		for i in 3:
			tb("gold", [Vector3(0.2 - i * 0.02, 1.018 - i * 0.008, 0.022 + 0.008 * i), Vector3(0.1, 1.018 - i * 0.012, 0.0595), Vector3(0.0, 1.03 - i * 0.009, 0.0625), Vector3(-0.1, 1.034 - i * 0.012, 0.0625)], [[0, 0.0036], [1, 0.0008]], {"sides": 5}))
	loft("gold", [[0.79, 0, 0, 0.0255, 0.0255], [0.815, 0, 0, 0.034, 0.034], [0.85, 0, 0, 0.034, 0.034], [0.876, 0, 0, 0.056, 0.05]], 12, 2.8)
	for y: float in [0.62, 0.16, -0.125]:
		turn("gold", y, [[0.0235, -0.018], [0.028, -0.014], [0.028, -0.006], [0.031, 0.0], [0.028, 0.006], [0.028, 0.014], [0.0235, 0.018]], 14)
	coil("gold", 0.64, 0.79, 0.024, 2.0, 0.0036, {"res": 14})
	grip("wire", -0.34, -0.15, 0.025, "cloth_midnight", "gold", Vector2.ONE)
	grip("wire", -0.1, 0.135, 0.025, "cloth_midnight", "gold", Vector2.ONE)
	turn("gold", -0.38, [[0.0, -0.048], [0.02, -0.042], [0.031, -0.026], [0.031, -0.008], [0.025, 0.01]], 14)
	gem("metal", Vector3(0, -0.424, 0), -Y, 0.0135, "gold")
	runes("silver", 0.19, 0.59, 0.012, 0.045, true)
	mark("Tip", Vector3(0.25, 1.02, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.06


func embermaw_maul() -> float:
	# The first heart of the Emberforge: a riveted furnace with a grate for a
	# mouth, chimney on top, still lit.
	haft("darkwood", -0.38, 0.88, 0.0238, {"n": 18})
	at(Vector3(0, 0.965, 0), Basis(Z, -PI * 0.5), func():
		loft("darksteel#head", [[-0.13, 0, 0, 0.055, 0.055], [-0.118, 0, 0, 0.07, 0.07], [-0.07, 0, 0, 0.08, 0.08], [0.06, 0, 0, 0.08, 0.08], [0.1, 0, 0, 0.072, 0.072], [0.112, 0, 0, 0.064, 0.064]], 12, 2.8)
		ball("glow_dragon", Vector3(0, 0.085, 0), 0.052, 12, Vector3(1, 0.7, 1), MID)
		# The mouth: a ring of iron teeth clenched over the coals.
		ring("darksteel", Vector3(0, 0.116, 0), Y, 0.063, 0.0135, 8, 18)
		for i in 9:
			var a := TAU * i / 9.0
			var d := Vector3(cos(a), 0, sin(a))
			tb("darksteel", [d * 0.06 + Y * 0.115, d * 0.045 + Y * 0.148, d * 0.018 + Y * 0.156], [[0, 0.0125], [1, 0.0015]], {"sides": 6})
		for y: float in [-0.09, -0.02, 0.05]:
			var q := 0.079 if y > -0.05 else 0.0755
			ring("gold", Vector3(0, y, 0), Y, q, 0.0065, 6, 20)
			for i in 10:
				var a := TAU * i / 10.0
				stud("gold", Vector3(cos(a) * (q + 0.002), y + 0.022, sin(a) * (q + 0.002)), Vector3(cos(a), 0, sin(a)), 0.0056, 0.7, 6))
	orn("darksteel#head", "cracks", {"scale": 17.0, "color": glow_col("dragon"), "energy": 2.6})
	both_z(func():
		plate("glow_dragon", shape([Vector3(-0.034, 0.94, 1), Vector3(0.022, 0.94, 1), Vector2(0.018, 0.985), Vector2(-0.006, 1.0), Vector2(-0.03, 0.985)]), 0.0815)
		for i in 4:
			box("darksteel", Vector3(-0.026 + i * 0.0135, 0.966, 0.083), Vector3(0.0045, 0.066, 0.005), 0.0))
	turn("darksteel", 1.03, [[0.03, 0.0], [0.024, 0.02], [0.022, 0.05], [0.03, 0.056], [0.03, 0.066], [0.02, 0.066], [0.018, 0.05]], 10, Vector2.ONE, true)
	for i in 4:
		leaf("glow_dragon", Vector3(cos(i * 1.6) * 0.006, 1.085, sin(i * 1.6) * 0.006), Vector3(cos(i * 1.6) * 0.22, 1, sin(i * 1.6) * 0.22), Vector3(cos(i * 1.6), 0, sin(i * 1.6)), 0.04 + 0.014 * (i % 2), 0.017, {"curl": -0.2, "w": [[0, 0.8], [0.3, 1], [0.7, 0.4], [1, 0.02]]})
	loft("gold", [[0.8, 0, 0, 0.0255, 0.0255], [0.825, 0, 0, 0.035, 0.035], [0.885, 0, 0, 0.044, 0.044]], 10, 2.0, true)
	for y: float in [0.62, 0.16, -0.125]:
		collar("gold", y, 0.0245, 0.024, Vector2.ONE)
	_langets("gold", 0.64, 0.81, 0.0225, 3, 0.016)
	grip("strap", -0.34, -0.15, 0.0252, "leather_red", "leather_dark", Vector2.ONE)
	grip("strap", -0.1, 0.135, 0.0252, "leather_red", "leather_dark", Vector2.ONE)
	turn("gold", -0.38, [[0.0, -0.05], [0.02, -0.04], [0.03, -0.024], [0.03, -0.006], [0.025, 0.01]], 6, Vector2.ONE, true)
	runes("darkwood", 0.19, 0.6, 0.012, 0.045, true)
	mark("Tip", Vector3(0.155, 0.965, 0))
	mark("OffGrip", Vector3(0, -0.25, 0))
	return 1.08


# --- maces ----------------------------------------------------------------------------------

func knotted_cudgel() -> float:
	# A root club: burls, a split bound with rope, nails, one stubborn leaf.
	loft("oak", [[-0.13, 0.004, 0, 0.014, 0.014], [-0.118, 0.003, 0, 0.023, 0.021], [-0.09, 0, 0, 0.018, 0.017], [0.03, 0, 0, 0.018, 0.017], [0.16, -0.004, 0.002, 0.02, 0.0195], [0.28, 0.002, -0.002, 0.026, 0.025], [0.38, 0.008, 0, 0.036, 0.034],
		[0.46, 0.006, 0.004, 0.046, 0.044], [0.53, 0.012, 0, 0.058, 0.052], [0.59, 0.01, -0.003, 0.055, 0.052], [0.635, 0.008, 0, 0.034, 0.034], [0.65, 0.008, 0, 0.012, 0.012]], 11)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 9:
		var a := i * 2.4
		var y := 0.3 + i * 0.034
		var q := kf([[0.28, 0.022], [0.4, 0.034], [0.53, 0.052], [0.62, 0.046]], y)
		var d := Vector3(cos(a), rng.randf_range(-0.2, 0.5), sin(a))
		stud("oak", Vector3(0.008 + cos(a) * q, y, sin(a) * q), d, rng.randf_range(0.014, 0.022), 0.9, 8)
		stud("bark", Vector3(0.008 + cos(a) * q, y, sin(a) * q) + d * 0.014, d, 0.0062, 0.4, 7)
	for i in 6:
		var a := i * 1.9 + 0.7
		spike("iron", Vector3(0.01 + cos(a) * 0.05, 0.47 + i * 0.026, sin(a) * 0.046), Vector3(cos(a), 0.1, sin(a)), 0.03, 0.0032, 5)
	tb("oak", [Vector3(0.01, 0.4, 0.02), Vector3(0.03, 0.42, 0.05), Vector3(0.036, 0.45, 0.066)], [[0, 0.012], [1, 0.0045]])
	leaf("leaf", Vector3(0.036, 0.45, 0.066), Vector3(0.3, 1, 0.4), Vector3(0, 0, 1), 0.05, 0.026, {"curl": 0.3})
	coil("string", 0.215, 0.275, [[0, 0.0235], [1, 0.0275]], 6.0, 0.0038, {"sides": 5})
	coil("leather_dark", -0.09, 0.09, [[0, 0.0188], [1, 0.0192]], 11.0, 0.0038, {"sides": 4})
	runes("oak", 0.12, 0.5, 0.012, 0.04, true)
	mark("Tip", Vector3(0.065, 0.55, 0))
	return 0.65


func flanged_mace() -> float:
	# Seven pierced flanges, each a small axe, round a fluted core.
	haft("darkwood", -0.12, 0.44, 0.0168, {"n": 10})
	turn("steel#core", 0.42, [[0.0175, 0.0], [0.024, 0.006], [0.02, 0.016], [0.024, 0.026], [0.024, 0.15], [0.02, 0.158], [0.026, 0.166], [0.018, 0.178], [0.012, 0.184], [0.014, 0.192], [0.0, 0.232]], 14)
	for i in 7:
		at(Vector3(0, 0.52, 0), Basis(Y, TAU * i / 7.0), func():
			plate("steel", shape([Vector3(0.014, -0.066, 1), Vector3(0.03, -0.052, 1), Vector3(0.056, -0.036, 1), Vector3(0.08, 0.004, 1), Vector3(0.07, 0.036, 1), Vector3(0.036, 0.056, 1), Vector3(0.014, 0.068, 1)]), 0.0048,
				{"bev": 0.0014, "e": 0.0032, "hone": Vector2(1, -0.1), "hw": 0.011, "holes": [circle(Vector2(0.042, 0.004), 0.0085, 9, 1.4)]}))
	_langets("iron", 0.29, 0.43, 0.0158, 3)
	for y: float in [0.27, 0.125, -0.1]:
		collar("iron", y, 0.0172, 0.014, Vector2.ONE)
	coil("iron", 0.14, 0.26, 0.0172, 3.0, 0.0022, {"res": 14})
	grip("strap", -0.088, 0.115, 0.0178, "leather_dark", "leather", Vector2.ONE)
	pommel("iron", -0.12, "scent", 0.72)
	tb("leather", [Vector3(0.012, -0.15, 0), Vector3(0.04, -0.18, 0.006), Vector3(0.022, -0.225, 0), Vector3(0.0, -0.18, -0.004), Vector3(-0.006, -0.15, 0)], 0.0022, {"sides": 5})
	runes("darkwood", 0.13, 0.42, 0.01, 0.034, true)
	mark("Tip", Vector3(0.078, 0.525, 0))
	return 0.65


func morning_star() -> float:
	# A riveted iron ball, long and short spikes, a rusted chain wound below it.
	haft("oak", -0.12, 0.47, 0.0178, {"sides": 9, "wob": 0.0008})
	var c := Vector3(0, 0.535, 0)
	ball("iron#ball", c, 0.058, 18)
	orn("iron#ball", "hammer", {"scale": 70.0})
	ring("iron", c, Y, 0.058, 0.005, 6, 24)
	ring("iron", c, X, 0.058, 0.005, 6, 24)
	for i in 26:
		var y := 1.0 - (i / 25.0) * 1.86
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var d := Vector3(cos(i * 2.39996) * q, y, sin(i * 2.39996) * q)
		at(c + d * 0.054, along(d), func():
			turn("iron", 0.0, [[0.0135, 0.0], [0.0125, 0.006], [0.0085, 0.0075]], 8)
			turn("steel", 0.0, [[0.0082, 0.006], [0.0, 0.05 if i % 2 == 0 else 0.032]], 4, Vector2.ONE, true, HI))
	turn("iron", 0.45, [[0.0185, 0], [0.026, 0.005], [0.026, 0.014], [0.021, 0.02], [0.028, 0.034]], 10)
	for k in 3:
		for i in 6:
			var a := TAU * (i + k * 0.33) / 6.0
			at(Vector3(cos(a) * 0.0215, 0.4 + k * 0.012 + i * 0.002, sin(a) * 0.0215), Basis(Y, -a) * Basis(X, PI * 0.5) * Basis(Y, 0.7 * (i % 2)), func(): ring("rust", Vector3.ZERO, X, 0.0085, 0.0024, 5, 8))
	for y: float in [0.3, 0.12, -0.1]:
		collar("iron", y, 0.0182, 0.014, Vector2.ONE)
	grip("wrap", -0.09, 0.11, 0.0188, "leather_dark", "", Vector2.ONE)
	turn("iron", -0.12, [[0.0, -0.05], [0.006, -0.03], [0.02, -0.022], [0.0235, -0.01], [0.018, 0.004]], 8, Vector2.ONE, true)
	runes("oak", 0.135, 0.38, 0.01, 0.036, true)
	mark("Tip", Vector3(0.09, 0.535, 0))
	return 0.64


func bloomcrusher() -> float:
	# A stone bud half open, petals of rock and leaf, pollen light at its heart.
	haft("bark", -0.13, 0.46, 0.0178, {"wob": 0.0025, "knots": 4, "sides": 9})
	var c := Vector3(0, 0.5, 0)
	for r in 3:
		var n: int = [6, 5, 4][r]
		for i in n:
			var a := TAU * (i + 0.5 * r) / n
			var d := Vector3(cos(a), 0, sin(a))
			leaf("stone", c + d * (0.018 - r * 0.004) - Y * 0.03, d * (0.55 - r * 0.2) + Y, d, 0.125 + r * 0.012, 0.074 - r * 0.012, {"curl": -0.32, "fold": -0.42, "th": 0.0085, "n": 8, "w": [[0, 0.45], [0.45, 1.0], [0.8, 0.7], [1, 0.05]]})
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		leaf("leaf", c + d * 0.014 - Y * 0.045, d * 1.1 + Y * 0.8, d * 0.3 - Y * 0.2, 0.09, 0.034, {"curl": 0.35, "n": 6, "rib": "plain:leaf"})
	ball("glow_life", c + Y * 0.052, 0.0235, 12, Vector3(1, 1.3, 1), HI)
	for i in 7:
		var a := TAU * i / 7.0
		tb("plain:leaf", [c + Y * 0.05, c + Vector3(cos(a) * 0.02, 0.098, sin(a) * 0.02), c + Vector3(cos(a) * 0.03, 0.125, sin(a) * 0.03)], 0.0014, {"sides": 4, "steps": 3})
		ball("glow_life", c + Vector3(cos(a) * 0.03, 0.127, sin(a) * 0.03), 0.0038, 6, Vector3.ONE, HI)
	coil("plain:leaf", 0.1, 0.46, 0.0205, 4.0, [[0, 0.0022], [1, 0.0055]], {"res": 12})
	coil("bark", 0.13, 0.47, 0.0208, -3.0, [[0, 0.0016], [1, 0.0042]], {"res": 12, "a": 1.0})
	for i in 8:
		var a := i * 2.3
		var p := Vector3(cos(a) * 0.022, 0.15 + i * 0.038, sin(a) * 0.022)
		if i % 2:
			spike("bark", p, Vector3(cos(a), 0.5, sin(a)), 0.016, 0.0032, 5)
		else:
			leaf("leaf", p, Vector3(cos(a), 0.7, sin(a)), Vector3(0, 0.4, 1), 0.036, 0.02, {"curl": 0.25, "n": 4})
	coil("cloth_green", -0.095, 0.095, 0.0186, 10.0, 0.0042, {"sides": 4})
	for i in 5:
		var a := TAU * i / 5.0
		tb("bark", [Vector3(0, -0.11, 0), Vector3(cos(a) * 0.024, -0.135, sin(a) * 0.024), Vector3(cos(a + 0.5) * 0.014, -0.168, sin(a + 0.5) * 0.014)], [[0, 0.0085], [1, 0.0008]], {"sides": 6})
	mark("Tip", Vector3(0.075, 0.54, 0))
	return 0.62


func gloommorn() -> float:
	# A shattered night: obsidian shards hung round a black star, not touching.
	haft("darksteel", -0.12, 0.42, 0.0165, {"sides": 6, "flat": true})
	var c := Vector3(0, 0.535, 0)
	ball("glow_shadow", c, 0.0235, 12, Vector3.ONE, HI)
	for i in 20:
		var y := 1.0 - (i / 19.0) * 1.9
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		var d := Vector3(cos(i * 2.39996) * q, y, sin(i * 2.39996) * q)
		at(c + d * 0.03, along(d, i * 1.1), func():
			turn("obsidian#shard", 0.0, [[0.0, -0.002], [0.0175, 0.014], [0.0145, 0.026], [0.0, 0.082 if i % 3 == 0 else 0.056]], 5, Vector2(1.0, 0.72), true, HI))
	orn("obsidian#shard", "stars", {"scale": 110.0, "energy": 2.4, "dark": 0.0, "color": Color(0.85, 0.75, 1.0)})
	for i in 4:
		var a := TAU * i / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("darksteel", [d * 0.01 + Y * 0.4, d * 0.034 + Y * 0.436, d * 0.045 + Y * 0.476, d * 0.03 + Y * 0.505], [[0, 0.0085], [1, 0.0008]], {"sides": 6})
	loft("darksteel", [[0.37, 0, 0, 0.0175, 0.0175], [0.39, 0, 0, 0.026, 0.026], [0.415, 0, 0, 0.02, 0.02]], 6, 2.0, true)
	ring("glow_shadow", Vector3(0, 0.392, 0), Y, 0.0262, 0.0022, 5, 18)
	for y: float in [0.29, 0.125, -0.1]:
		turn("darksteel", y, [[0.016, -0.01], [0.022, -0.002], [0.022, 0.002], [0.016, 0.01]], 6, Vector2.ONE, true)
	grip("diamond", -0.09, 0.115, 0.0172, "plain:dark", "cloth_violet", Vector2.ONE)
	turn("obsidian", -0.12, [[0.0, -0.062], [0.018, -0.022], [0.0145, 0.002]], 5, Vector2.ONE, true, HI)
	runes("darksteel", 0.14, 0.28, 0.01, 0.034, true)
	mark("Tip", Vector3(0.085, 0.535, 0))
	return 0.65


func dawnbringer() -> float:
	# A sun caught in eight gold flames, rays breaking out over the top.
	haft("plain:cloth_ivory", -0.12, 0.44, 0.0165, {"n": 10})
	var c := Vector3(0, 0.525, 0)
	ball("glow_holy", c, 0.036, 16, Vector3.ONE, MID)
	for i in 8:
		at(c, Basis(Y, TAU * i / 8.0), func():
			plate("gold", shape([Vector3(0.012, -0.082, 1), Vector2(0.044, -0.055), Vector3(0.078, -0.012, 1), Vector2(0.072, 0.012), Vector3(0.086, 0.05, 1), Vector2(0.056, 0.05), Vector3(0.04, 0.1, 1), Vector2(0.034, 0.052), Vector2(0.043, 0.0), Vector2(0.032, -0.044)], 5), 0.0046, {"bev": 0.0034, "e": 0.0008}))
	turn("gold", 0.42, [[0.0175, 0.0], [0.026, 0.006], [0.026, 0.014], [0.019, 0.022], [0.012, 0.03]], 16)
	turn("gold", 0.575, [[0.024, 0.0], [0.03, 0.006], [0.022, 0.014], [0.009, 0.022], [0.0105, 0.03], [0.0, 0.075]], 12)
	ring("silver", c, Y, 0.0465, 0.0035, 6, 24)
	for y: float in [0.4, 0.27, 0.125, -0.1]:
		turn("silver", y, [[0.0165, -0.01], [0.0205, -0.006], [0.0225, 0.0], [0.0205, 0.006], [0.0165, 0.01]], 14)
	coil("gold", 0.28, 0.39, 0.0168, 2.0, 0.0026, {"res": 14})
	grip("wire", -0.088, 0.115, 0.0175, "cloth_ivory", "gold", Vector2.ONE)
	turn("silver", -0.12, [[0.0, -0.04], [0.012, -0.036], [0.0225, -0.024], [0.0235, -0.012], [0.017, 0.002]], 14)
	gem("holy", Vector3(0, -0.157, 0), -Y, 0.0095, "gold")
	runes("plain:cloth_ivory", 0.14, 0.26, 0.01, 0.034, true)
	mark("Tip", Vector3(0.085, 0.545, 0))
	return 0.67
