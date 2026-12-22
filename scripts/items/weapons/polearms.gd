extends "res://scripts/items/weapons/weapon_kit.gd"
## Spears and halberds, one design per weapon. See weapon_kit.gd.


func _marks(tip: Vector3) -> float:
	mark("Tip", tip)
	mark("OffGrip", Vector3(0, 0.5, 0))
	return tip.y


## Socket that grows out of the haft into a blade's neck.
func _socket(key: String, y0: float, y1: float, r: float, neck: float, rings := 2) -> void:
	var p := [[r * 1.02, 0.0], [r * 1.22, 0.006], [r * 1.22, 0.016], [r * 1.06, 0.022]]
	for i in rings:
		var y := (y1 - y0) * (0.3 + 0.24 * i)
		var q := lerpf(r * 1.06, neck, y / (y1 - y0))
		p.append_array([[q, y - 0.006], [q * 1.16, y], [q, y + 0.006]])
	p.append([neck, y1 - y0])
	turn(key, y0, p, 12)


func hunting_spear() -> float:
	# Bark left on the grip, a knapped-looking iron leaf bound on with sinew,
	# feathers and a tooth for luck.
	haft("ash", -0.6, 1.36, 0.0182, {"wob": 0.0028, "knots": 6, "sides": 9, "n": 26, "swell": [[0, 0.85], [0.3, 1.0], [1, 0.95]]})
	blade("iron", {"y": 1.36, "L": 0.29, "ht": 0.0062, "bev": 0.36, "fw": 0.05, "fd": -0.3, "cz": 0.85, "r": [[0, 0.01], [0.12, 0.014], [0.34, 0.034], [0.6, 0.026], [1, 0]],
		"er": func(t: float) -> float: return 0.0016 * sin(t * 47.0) * (1.0 - t), "el": func(t: float) -> float: return 0.0016 * sin(t * 41.0 + 2.0) * (1.0 - t)})
	orn("iron", "hammer", {"scale": 75.0})
	turn("iron", 1.3, [[0.0175, 0], [0.0205, 0.004], [0.017, 0.05], [0.011, 0.085]], 9, Vector2.ONE, true)
	coil("string", 1.275, 1.335, [[0, 0.0195], [1, 0.0198]], 9.0, 0.0034, {"sides": 4})
	for i in 3:
		tb("string", [Vector3(0.012, 1.28, 0.012), Vector3(0.03 + 0.006 * i, 1.25, 0.016 - i * 0.012), Vector3(0.03 + 0.012 * i, 1.215, 0.016 - 0.014 * i)], 0.0014, {"sides": 4})
		leaf(["plain:cloth_ivory", "plain:cloth_brown", "plain:cloth_crimson"][i], Vector3(0.03 + 0.012 * i, 1.218, 0.016 - 0.014 * i), Vector3(0.12 * (i - 1), -1, 0.05), Vector3(0.4, 0, 1), 0.105, 0.026, {"curl": 0.12, "fold": 0.12, "rib": "bone", "w": [[0, 0.25], [0.3, 1], [0.8, 0.8], [1, 0.05]]})
	spike("bone", Vector3(-0.022, 1.265, 0.008), Vector3(-0.2, -1, 0), 0.04, 0.0055)
	turn("bark", 0.17, [[0.0185, 0], [0.0212, 0.006], [0.0206, 0.1], [0.0214, 0.2], [0.0186, 0.206]], 9, Vector2.ONE, true)
	coil("leather", -0.1, 0.13, 0.0192, 15.0, 0.0038, {"sides": 4})
	spike("bark", Vector3(0, -0.59, 0), -Y, 0.05, 0.0155)
	runes("ash", 0.5, 1.2, 0.01, 0.045, true)
	return _marks(Vector3(0, 1.65, 0))


func boar_spear() -> float:
	# Winged: a broad ribbed blade, up-swept lugs, crossed leather down the haft.
	haft("oak", -0.55, 1.3, 0.0195, {"sides": 8, "flat": true, "n": 22})
	_socket("steel", 1.24, 1.42, 0.0195, 0.0125, 2)
	blade("steel", {"y": 1.4, "L": 0.31, "ht": 0.0085, "bev": 0.32, "fw": 0.1, "fd": -0.45, "cz": 0.72, "bz": 0.42, "r": [[0, 0.013], [0.1, 0.018], [0.24, 0.046], [0.6, 0.034], [1, 0]]})
	both_x(func():
		plate("steel", shape([Vector3(0.012, 1.335, 1), Vector2(0.04, 1.33), Vector3(0.092, 1.352, 1), Vector3(0.104, 1.376, 1), Vector3(0.082, 1.378, 1), Vector2(0.05, 1.362), Vector3(0.012, 1.368, 1)]), 0.0085, {"bev": 0.004})
		stud("bronze", Vector3(0.05, 1.347, 0.0085), Z, 0.0045)
		stud("bronze", Vector3(0.05, 1.347, -0.0085), -Z, 0.0045))
	both_z(func(): plate("iron", shape([Vector3(-0.006, 1.26, 1), Vector3(0.006, 1.26, 1), Vector3(0.006, 1.0, 1), Vector3(0, 0.98, 1), Vector3(-0.006, 1.0, 1)]), 0.0215, {"bev": 0.0015}))
	for a: float in [0.0, PI]:
		coil("leather", 0.18, 0.95, 0.0206, 6.0, 0.0034, {"a": a, "sides": 4, "res": 12})
		coil("leather", 0.18, 0.95, 0.021, -6.0, 0.0034, {"a": a, "sides": 4, "res": 12})
	for y: float in [0.97, 0.16, -0.13]:
		collar("iron", y, 0.0202, 0.02, Vector2.ONE)
	grip("cord", -0.115, 0.145, 0.0208, "leather_dark", "leather", Vector2.ONE)
	turn("iron", -0.55, [[0.0, -0.1], [0.012, -0.07], [0.021, -0.02], [0.0235, -0.01], [0.0235, 0.01], [0.02, 0.016]], 8, Vector2.ONE, true)
	runes("oak", 0.2, 0.92, 0.012, 0.045, true)
	return _marks(Vector3(0, 1.71, 0))


func deepwater_trident() -> float:
	# Living coral: branching tines, barnacles, net-cord and a shell hung on it.
	haft("cloth_teal", -0.55, 1.3, 0.0195, {"n": 22})
	loft("silver", [[1.24, 0, 0, 0.0205, 0.0205], [1.26, 0, 0, 0.029, 0.029], [1.3, 0, 0, 0.025, 0.025], [1.36, 0, 0, 0.034, 0.027], [1.4, 0, 0, 0.02, 0.018]], 12)
	tb("coral", [Vector3(0, 1.34, 0), Vector3(0.006, 1.46, 0), Vector3(-0.004, 1.58, 0), Vector3(0, 1.66, 0)], [[0, 0.0175], [1, 0.0095]], {"sides": 9})
	blade("coral", {"y": 1.64, "L": 0.13, "ht": 0.009, "bev": 0.5, "r": [[0, 0.01], [0.25, 0.024], [1, 0]]})
	both_x(func():
		tb("coral", [Vector3(0, 1.35, 0), Vector3(0.055, 1.366, 0), Vector3(0.094, 1.41, 0), Vector3(0.092, 1.5, 0), Vector3(0.082, 1.575, 0)], [[0, 0.0175], [0.5, 0.0135], [1, 0.0085]], {"sides": 9})
		blade("coral", {"y": 1.56, "L": 0.115, "ht": 0.008, "bev": 0.5, "cx": [[0, 0.082], [1, 0.078]], "r": [[0, 0.009], [0.25, 0.021], [1, 0]]})
		for q: Array in [[Vector3(0.094, 1.42, 0), Vector3(0.12, 1.44, 0.012), Vector3(0.128, 1.482, 0.014)], [Vector3(0.09, 1.5, 0), Vector3(0.113, 1.52, -0.012), Vector3(0.116, 1.552, -0.014)], [Vector3(0.045, 1.362, 0), Vector3(0.05, 1.4, 0.014), Vector3(0.036, 1.432, 0.02)], [Vector3(0.07, 1.378, 0), Vector3(0.082, 1.352, -0.014), Vector3(0.1, 1.344, -0.022)]]:
			tb("coral", q, [[0, 0.0082], [1, 0.0042]], {"sides": 7})
			ball("plain:cloth_ivory", q[2], 0.0052, 7)
		for i in 4:
			var p := Vector3(0.03 + i * 0.018, 1.352 + i * i * 0.006, 0.014)
			stud("plain:cloth_ivory", p, Vector3(0.2 * i, -0.2, 1), 0.0068, 0.9, 6))
	both_z(func():
		gem("water", Vector3(0, 1.352, 0.0265), Z, 0.0165, "silver", 10)
		for i in 5:   # a scallop fan under the stone
			var a := (i - 2) * 0.42
			leaf("silver", Vector3(0, 1.345, 0.022), Vector3(sin(a), -cos(a), 0.12), Z, 0.056, 0.019, {"curl": -0.1, "n": 4, "w": [[0, 0.3], [0.8, 1], [1, 0.6]]}))
	for a: float in [0.0, PI]:
		coil("string", 0.72, 1.22, 0.0208, 4.0, 0.0028, {"a": a, "sides": 4, "res": 12})
		coil("string", 0.72, 1.22, 0.0212, -4.0, 0.0028, {"a": a, "sides": 4, "res": 12})
	tb("string", [Vector3(0.02, 0.73, 0), Vector3(0.036, 0.69, 0.006), Vector3(0.032, 0.65, 0.004)], 0.0022, {"sides": 5})
	at(Vector3(0.032, 0.6, 0.004), Basis(), func(): turn("plain:cloth_ivory", 0.0, [[0.0, 0.0], [0.005, 0.01], [0.0105, 0.032], [0.0075, 0.037], [0.0088, 0.044], [0.0, 0.054]], 9))
	for y: float in [0.7, 0.16, -0.13]:
		turn("silver", y, [[0.0195, -0.014], [0.024, -0.01], [0.0265, 0.0], [0.024, 0.01], [0.0195, 0.014]], 14)
	grip("wire", -0.115, 0.145, 0.0206, "leather_dark", "silver", Vector2.ONE)
	turn("silver", -0.55, [[0.0, -0.1], [0.007, -0.06], [0.021, -0.022], [0.025, -0.008], [0.0205, 0.012]], 10)
	runes("cloth_teal", 0.2, 0.66, 0.012, 0.045, true)
	return _marks(Vector3(0, 1.77, 0))


func merekings_trident() -> float:
	# A drowned crown on a pole: three long silver tines, water still caught
	# between them, chains of pearl.
	haft("darkwood", -0.58, 1.34, 0.02, {"sides": 8, "flat": true, "n": 22})
	loft("silver", [[1.24, 0, 0, 0.022, 0.022], [1.265, 0, 0, 0.032, 0.032], [1.31, 0, 0, 0.026, 0.026], [1.37, 0, 0, 0.044, 0.034], [1.4, 0, 0, 0.05, 0.036], [1.425, 0, 0, 0.03, 0.022]], 14)
	for i in 8:   # the crown
		var a := TAU * i / 8.0
		var d := Vector3(cos(a), 0, sin(a) * 0.74)
		tb("silver", [d * 0.047 + Y * 1.395, d * 0.058 + Y * 1.42, d * 0.054 + Y * 1.445], [[0, 0.0062], [1, 0.001]], {"sides": 5})
		ball("plain:cloth_ivory", d * 0.054 + Y * 1.449, 0.0055, 8)
	blade("silver", {"y": 1.4, "L": 0.46, "ht": 0.009, "bev": 0.34, "ke": "gleam_water", "fw": [[0, 0.3], [0.7, 0.2], [0.8, 0.04]], "fd": [[0, 0.5], [0.7, 0.4], [0.8, 0]], "r": [[0, 0.015], [0.5, 0.0125], [0.62, 0.027], [0.7, 0.024], [1, 0]]})
	both_x(func():
		tb("silver", [Vector3(0.0, 1.385, 0), Vector3(0.07, 1.392, 0), Vector3(0.118, 1.43, 0), Vector3(0.12, 1.5, 0)], [[0, 0.018], [0.6, 0.0125], [1, 0.01]], {"sides": 9})
		tb("silver", [Vector3(0.09, 1.402, 0), Vector3(0.128, 1.378, 0), Vector3(0.158, 1.392, 0), Vector3(0.156, 1.416, 0), Vector3(0.143, 1.414, 0)], [[0, 0.01], [1, 0.002]])
		blade("silver", {"y": 1.49, "L": 0.29, "ht": 0.0078, "bev": 0.36, "ke": "gleam_water", "cx": [[0, 0.12], [0.5, 0.116], [1, 0.098]], "l": [[0, 0.0095], [0.45, 0.0095], [0.6, 0.012], [1, 0]], "r": [[0, 0.0095], [0.4, 0.01], [0.52, 0.027], [1, 0]]})
		both_z(func(): tb("glow_water", [Vector3(0.014, 1.44, 0.004), Vector3(0.05, 1.475, 0.005), Vector3(0.088, 1.45, 0.004), Vector3(0.108, 1.476, 0.002)], [[0, 0.0012], [0.5, 0.0045], [1, 0.0008]], {"sides": 6}))
		plate("glow_water", shape([Vector3(0.015, 1.425, 1), Vector2(0.05, 1.462), Vector2(0.085, 1.44), Vector3(0.108, 1.462, 1), Vector2(0.098, 1.418), Vector3(0.05, 1.405, 1)]), 0.0016)
		chain("silver", Vector3(0.14, 1.376, 0), Vector3(0.03, 1.262, 0), 9, 0.0085, 0.03)
		ball("plain:cloth_ivory", Vector3(0.156, 1.366, 0), 0.0085, 9))
	both_z(func(): gem("water", Vector3(0, 1.388, 0.034), Z, 0.0185, "silver", 10))
	both_z(func(): both_x(func(): tb("silver", [Vector3(0, 1.24, 0.021), Vector3(0.013, 1.17, 0.017), Vector3(0.0, 1.1, 0.022), Vector3(0.013, 1.03, 0.017), Vector3(0, 0.97, 0.021)], [[0, 0.0045], [1, 0.0008]], {"sides": 5})))
	for y: float in [0.74, 0.16, -0.13]:
		turn("silver", y, [[0.02, -0.018], [0.026, -0.012], [0.026, -0.004], [0.0295, 0.0], [0.026, 0.004], [0.026, 0.012], [0.02, 0.018]], 14)
	grip("wire", -0.112, 0.142, 0.0212, "cloth_teal", "silver", Vector2.ONE)
	turn("silver", -0.58, [[0.0, -0.09], [0.009, -0.06], [0.026, -0.03], [0.028, -0.01], [0.021, 0.012]], 12)
	runes("darkwood", 0.2, 0.7, 0.012, 0.045, true)
	return _marks(Vector3(0, 1.86, 0))


func wyrmlance() -> float:
	# A dragon's head spits the blade: barbed black steel, coals in the core.
	haft("scale_red", -0.55, 1.26, 0.02, {"sides": 12, "n": 22})
	loft("gold", [[1.16, 0, 0, 0.0215, 0.0215], [1.18, 0, 0, 0.029, 0.029], [1.24, 0, 0, 0.026, 0.026], [1.27, 0, 0, 0.034, 0.031]], 12)
	wyrm_head(Vector3(-0.004, 1.275, 0), Basis(), 0.185, {"bone": "darksteel", "horn": "gold", "teeth": "bone", "eye": "dragon", "open": 0.5})
	blade("darksteel#blade", {"y": 1.36, "L": 0.46, "n": 48, "ht": 0.009, "bev": 0.3, "ke": "steel", "cx": 0.014, "fw": [[0, 0.24], [0.8, 0.2], [0.88, 0.03]], "fd": [[0, 0.5], [0.88, 0]], "kf": "glow_dragon",
		"r": [[0, 0.015], [0.2, 0.02], [0.3, 0.034], [0.7, 0.026], [1, 0]],
		"er": func(t: float) -> float: return 0.013 * pow(1.0 - fposmod(t * 7.0, 1.0), 2.2) if t > 0.28 and t < 0.9 else 0.0,
		"el": func(t: float) -> float: return 0.013 * pow(1.0 - fposmod(t * 7.0 + 0.5, 1.0), 2.2) if t > 0.28 and t < 0.9 else 0.0})
	ribbon("plain:cloth_crimson", [Vector3(0.02, 1.17, 0.01), Vector3(0.052, 1.13, 0.016), Vector3(0.046, 1.05, 0.01), Vector3(0.07, 0.96, 0.014)], 0.026)
	ribbon("plain:cloth_crimson", [Vector3(0.016, 1.17, -0.012), Vector3(0.036, 1.11, -0.022), Vector3(0.024, 1.03, -0.016)], 0.02)
	_beads("gold", 1.15, 0.021)
	for y: float in [0.62, 0.16, -0.13]:
		collar("gold", y, 0.0208, 0.022, Vector2.ONE)
	grip("strap", -0.115, 0.145, 0.0212, "leather_dark", "leather_red", Vector2.ONE)
	turn("gold", -0.55, [[0.0, -0.1], [0.009, -0.05], [0.024, -0.024], [0.024, 0.0], [0.021, 0.012]], 8, Vector2.ONE, true)
	return _marks(Vector3(0.014, 1.82, 0))


func _beads(key: String, y: float, r: float, n := 8) -> void:
	for i in n:
		var a := TAU * i / n
		stud(key, Vector3(cos(a) * r, y, sin(a) * r), Vector3(cos(a), 0, sin(a)), 0.0055, 0.8, 7)


func skypiercer() -> float:
	# A silver leaf thinned until it sings, veined, between two swept wings; sky
	# showing through it.
	haft("darkwood", -0.55, 1.28, 0.0192, {"n": 22})
	_socket("gold", 1.2, 1.36, 0.0192, 0.012, 2)
	var outl := shape([Vector3(-0.012, 1.34, 1), Vector2(-0.032, 1.42), Vector2(-0.046, 1.52), Vector2(-0.026, 1.68), Vector3(0, 1.84, 1), Vector2(0.026, 1.68), Vector2(0.046, 1.52), Vector2(0.032, 1.42), Vector3(0.012, 1.34, 1)], 7)
	var holes := []
	for s: float in [-1.0, 1.0]:
		holes.append(shape([Vector3(s * 0.007, 1.435, 1), Vector2(s * 0.024, 1.495), Vector3(s * 0.024, 1.545, 1), Vector2(s * 0.011, 1.5)], 4))
		holes.append(shape([Vector3(s * 0.007, 1.535, 1), Vector2(s * 0.0185, 1.59), Vector3(s * 0.0165, 1.645, 1), Vector2(s * 0.008, 1.595)], 4))
	plate("silver", outl, 0.0062, {"bev": 0.008, "e": 0.0004, "holes": holes, "kh": "glow_frost"})
	both_z(func(): tb("gold", [Vector3(0, 1.35, 0.0065), Vector3(0, 1.55, 0.0065), Vector3(0, 1.76, 0.0052)], [[0, 0.0048], [1, 0.0008]], {"sides": 6}))
	both_x(func():
		tb("gold", [Vector3(0.0, 1.31, 0), Vector3(0.045, 1.302, 0), Vector3(0.09, 1.335, 0), Vector3(0.105, 1.39, 0)], [[0, 0.0105], [1, 0.0015]], {"sides": 8})
		both_z(func():
			for i in 5:
				var t := i / 4.0
				leaf("silver", Vector3(0.03 + t * 0.062, 1.305 + t * t * 0.055, 0.004), Vector3(0.3 + t * 0.5, 1.0 - 0.25 * t, 0), Z, 0.056 + 0.026 * t, 0.018, {"curl": 0.05, "fold": 0.14, "n": 4, "w": [[0, 0.5], [0.5, 1], [0.85, 0.7], [1, 0.05]]})))
	both_z(func(): gem("frost", Vector3(0, 1.315, 0.0145), Z, 0.012, "gold"))
	_beads("silver", 1.19, 0.0195)
	both_z(func(): tb("silver", [Vector3(0, 1.18, 0.0195), Vector3(0.009, 1.1, 0.0178), Vector3(-0.009, 1.02, 0.0178), Vector3(0.006, 0.95, 0.0182), Vector3(0, 0.88, 0.0195)], [[0, 0.0045], [1, 0.0008]], {"sides": 5}))
	for y: float in [0.82, 0.16, -0.13]:
		turn("gold", y, [[0.019, -0.016], [0.0245, -0.01], [0.0275, 0.0], [0.0245, 0.01], [0.019, 0.016]], 14)
	grip("wire", -0.115, 0.145, 0.0204, "cloth_ivory", "silver", Vector2.ONE)
	turn("gold", -0.55, [[0.0, -0.11], [0.006, -0.07], [0.015, -0.03], [0.0235, -0.012], [0.02, 0.012]], 12)
	runes("darkwood", 0.2, 0.78, 0.012, 0.045, true)
	return _marks(Vector3(0, 1.84, 0))


# --- halberds ---------------------------------------------------------------------------

func _pole(key: String, trim: String, top: float, r: float) -> void:
	haft(key, -0.55, top, r, {"sides": 8, "flat": true, "n": 22})
	for y: float in [0.72, 0.16, -0.13]:
		collar(trim, y, r * 1.04, 0.024, Vector2.ONE)


func _strips(key: String, y0: float, y1: float, r: float) -> void:
	both_z(func():
		plate(key, shape([Vector3(-0.008, y1, 1), Vector3(0.008, y1, 1), Vector3(0.008, y0 + 0.012, 1), Vector3(0, y0, 1), Vector3(-0.008, y0 + 0.012, 1)]), r + 0.002, {"bev": 0.0016})
		for i in 5:
			stud(key, Vector3(0, lerpf(y0 + 0.03, y1 - 0.02, i / 4.0), r + 0.002), Z, 0.0045, 0.7, 6))


func wardens_halberd() -> float:
	# Guard issue: square axe with the tower pierced through it, beak, long spike.
	_pole("oak", "iron", 1.46, 0.0205)
	var tower := PackedVector2Array()
	for p: Vector2 in [Vector2(0.075, 1.385), Vector2(0.115, 1.385), Vector2(0.11, 1.425), Vector2(0.12, 1.43), Vector2(0.12, 1.452), Vector2(0.107, 1.452), Vector2(0.107, 1.442), Vector2(0.101, 1.442), Vector2(0.101, 1.452), Vector2(0.089, 1.452), Vector2(0.089, 1.442), Vector2(0.083, 1.442), Vector2(0.083, 1.452), Vector2(0.07, 1.452), Vector2(0.07, 1.43), Vector2(0.08, 1.425)]:
		tower.append(p)
	plate("steel", shape([Vector3(0.0, 1.475, 1), Vector3(0.05, 1.49, 1), Vector3(0.165, 1.545, 1), Vector2(0.186, 1.43), Vector3(0.15, 1.29, 1), Vector3(0.05, 1.365, 1), Vector3(0.0, 1.375, 1)], 6), 0.0125, {"bev": 0.003, "e": 0.009, "thin": [0.03, 0.17, 0.0035], "hone": Vector2(1, -0.1), "hw": 0.021, "holes": [tower]})
	plate("steel", shape([Vector3(0.0, 1.47, 1), Vector2(-0.05, 1.468), Vector3(-0.142, 1.395, 1), Vector2(-0.085, 1.42), Vector3(-0.05, 1.402, 1), Vector3(0.0, 1.38, 1)]), 0.0115, {"bev": 0.007, "e": 0.001})
	loft("steel", [[1.35, 0, 0, 0.0245, 0.0245], [1.365, 0, 0, 0.029, 0.029], [1.485, 0, 0, 0.029, 0.029], [1.5, 0, 0, 0.022, 0.022], [1.52, 0, 0, 0.014, 0.014]], 8, 2.0, true)
	blade("steel", {"y": 1.51, "L": 0.33, "ht": 0.0105, "bev": 0.4, "fw": 0.06, "fd": -0.2, "cz": 0.88, "r": [[0, 0.011], [0.08, 0.021], [0.3, 0.0165], [1, 0]]})
	_strips("iron", 1.02, 1.36, 0.0205)
	turn("plain:cloth_crimson", 0.915, [[0.036, 0.0], [0.038, 0.02], [0.028, 0.065], [0.022, 0.085], [0.024, 0.094], [0.0205, 0.1]], 14)
	turn("bronze", 1.0, [[0.021, 0], [0.0255, 0.004], [0.0255, 0.014], [0.021, 0.018]], 10)
	grip("cord", -0.112, 0.142, 0.0216, "leather_dark", "leather", Vector2.ONE)
	turn("iron", -0.55, [[0.0, -0.09], [0.018, -0.03], [0.0255, -0.018], [0.0255, 0.01], [0.0215, 0.016]], 8, Vector2.ONE, true)
	runes("oak", 0.2, 0.68, 0.012, 0.045, true)
	return _marks(Vector3(0, 1.84, 0))


func moonglaive() -> float:
	# The waxing moon on a pole, the dark side cut away, stars on silver thread.
	_pole("darkwood", "silver", 1.42, 0.02)
	var moon := PackedVector2Array()
	var c := Vector2(-0.075, 1.66)
	for i in 23:
		var a := lerpf(-1.5, 1.35, i / 22.0)
		moon.append(c + Vector2(cos(a) * 0.19, sin(a) * 0.265))
	for i in range(1, 22):
		var a := lerpf(1.2, -1.38, i / 22.0)
		moon.append(c + Vector2(-0.032 + cos(a) * 0.146, 0.012 + sin(a) * 0.222))
	plate("silver", moon, 0.0082, {"bev": 0.0035, "e": 0.0035, "hone": Vector2(1, 0.1), "hw": 0.0185})
	both_z(func():
		tb("silver", [Vector3(0.0, 1.44, 0.004), Vector3(0.012, 1.5, 0.0085), Vector3(0.04, 1.56, 0.0075)], [[0, 0.009], [1, 0.001]])
		for i in 5:
			var a := lerpf(-0.75, 0.95, i / 4.0)
			stud("glow_frost", Vector3(c.x + cos(a) * 0.158, c.y + sin(a) * 0.243, 0.0082), Z, 0.0052 - 0.0007 * absf(i - 2.0), 0.7, 8))
	both_x(func(): tb("silver", [Vector3(0, 1.4, 0), Vector3(0.04, 1.392, 0), Vector3(0.06, 1.42, 0), Vector3(0.048, 1.446, 0), Vector3(0.036, 1.434, 0)], [[0, 0.0105], [1, 0.0015]]))
	tb("silver", [Vector3(-0.005, 1.43, 0), Vector3(-0.05, 1.47, 0), Vector3(-0.075, 1.54, 0), Vector3(-0.055, 1.6, 0)], [[0, 0.011], [1, 0.0008]])
	loft("silver", [[1.34, 0, 0, 0.0215, 0.0215], [1.36, 0, 0, 0.029, 0.029], [1.41, 0, 0, 0.032, 0.026], [1.46, 0, 0, 0.018, 0.013]], 12)
	both_z(func(): gem("frost", Vector3(0, 1.402, 0.0258), Z, 0.0145, "silver", 10))
	for i in 3:
		var q := Vector3(-0.055 + i * 0.012, 1.44 - i * 0.02, 0.012 * (i - 1))
		tb("silver", [q, q - Y * (0.09 + 0.03 * i)], 0.0009, {"sides": 4})
		at(q - Y * (0.1 + 0.03 * i), Basis(), func():
			for k in 2:
				at(Vector3.ZERO, Basis(Z, k * PI * 0.25), func(): plate("silver", shape([Vector3(0, 0.012, 1), Vector3(0.003, 0.003, 1), Vector3(0.012, 0, 1), Vector3(0.003, -0.003, 1), Vector3(0, -0.012, 1), Vector3(-0.003, -0.003, 1), Vector3(-0.012, 0, 1), Vector3(-0.003, 0.003, 1)]), 0.0013)))
	for a: float in [0.0, PI]:
		coil("silver", 0.76, 1.33, 0.0205, 3.0, 0.0028, {"a": a, "sides": 5, "res": 16})
	grip("wire", -0.112, 0.142, 0.021, "cloth_midnight", "silver", Vector2.ONE)
	at(Vector3(0, -0.6, 0), Basis(), func():
		plate("silver", shape([Vector3(-0.034, 0.03, 1), Vector2(-0.03, -0.012), Vector2(0, -0.034), Vector2(0.03, -0.012), Vector3(0.034, 0.03, 1), Vector2(0.018, 0.0), Vector2(0, -0.008), Vector2(-0.018, 0.0)]), 0.006, {"bev": 0.003}))
	turn("silver", -0.55, [[0.012, -0.045], [0.024, -0.02], [0.024, 0.0], [0.021, 0.012]], 10)
	runes("darkwood", 0.2, 0.68, 0.012, 0.045, true)
	return _marks(Vector3(0.04, 1.92, 0))


func the_snuffer() -> float:
	# The tool that kept the Long Candle: a snuffer's cone on a curled arm, a
	# wick-knife as long as a forearm across from it, and at the top the last
	# finger of the first candle, still lit. Three hundred years of wax run
	# down the iron.
	haft("iron", -0.55, 1.42, 0.0185, {"sides": 8, "flat": true, "n": 22})
	for y: float in [0.72, 0.16, -0.13]:
		collar("bronze", y, 0.0195, 0.022, Vector2.ONE)
	loft("iron", [[1.28, 0, 0, 0.021, 0.021], [1.30, 0, 0, 0.032, 0.032], [1.325, 0, 0, 0.034, 0.034], [1.40, 0, 0, 0.026, 0.026], [1.44, 0, 0, 0.034, 0.034], [1.455, 0, 0, 0.034, 0.034]], 8, 2.0, true)
	# The wick-knife.
	plate("darksteel", shape([Vector3(0.012, 1.425, 1), Vector2(0.075, 1.452), Vector2(0.138, 1.545), Vector3(0.168, 1.665, 1), Vector2(0.202, 1.53), Vector2(0.196, 1.385), Vector2(0.150, 1.262), Vector3(0.078, 1.170, 1), Vector2(0.088, 1.262), Vector2(0.07, 1.318), Vector3(0.012, 1.325, 1)], 7), 0.0105,
		{"bev": 0.003, "e": 0.0075, "hone": Vector2(1, 0.0), "hw": 0.018, "ke": "steel", "thin": [0.04, 0.2, 0.0035], "holes": [shape([Vector3(0.080, 1.362, 1), Vector2(0.112, 1.388), Vector3(0.124, 1.455, 1), Vector2(0.092, 1.425)], 4)]})
	# The arm, and the cone it carries.
	tb("iron", [Vector3(-0.012, 1.40, 0), Vector3(-0.07, 1.455, 0), Vector3(-0.145, 1.468, 0), Vector3(-0.185, 1.425, 0), Vector3(-0.172, 1.385, 0)], [[0, 0.0145], [0.6, 0.0105], [1, 0.0085]], {"sides": 8})
	tb("iron", [Vector3(-0.07, 1.455, 0), Vector3(-0.092, 1.418, 0), Vector3(-0.072, 1.392, 0), Vector3(-0.052, 1.408, 0)], [[0, 0.0085], [1, 0.004]], {"sides": 7})
	at(Vector3(-0.172, 1.385, 0), Basis(Z, -0.16), func():
		turn("bronze", -0.165, [[0.0595, 0.002], [0.064, 0.0], [0.067, 0.006], [0.0605, 0.014], [0.054, 0.035], [0.040, 0.082], [0.026, 0.12], [0.015, 0.142], [0.0125, 0.15], [0.0165, 0.156], [0.0125, 0.165], [0.0, 0.17]], 20)
		turn("dark", -0.163, [[0.0, 0.09], [0.028, 0.08], [0.0585, 0.004]], 16)
		for y: float in [0.022, 0.030]:
			ring("darksteel", Vector3(0, -0.165 + y, 0), Y, 0.0585 - (y - 0.022) * 0.4, 0.0016, 5, 24)
		for k in 6:
			var a := k * TAU / 6.0
			stud("bronze", Vector3(cos(a) * 0.0575, -0.142, sin(a) * 0.0575), Vector3(cos(a), 0.3, sin(a)), 0.0042, 0.8, 7))
	# The candle that never went out.
	turn("plain:string", 1.452, [[0.0265, 0.0], [0.0275, 0.004], [0.0255, 0.02], [0.0245, 0.075], [0.0262, 0.086], [0.021, 0.090], [0.013, 0.084], [0.0, 0.082]], 14, Vector2.ONE, false, HI)
	tb("dark", [Vector3(0, 1.53, 0), Vector3(0.002, 1.556, 0)], 0.0022, {"sides": 5})
	for k in 4:
		leaf("glow_dragon", Vector3(0, 1.543, 0), Vector3(sin(k * 1.57) * 0.10, 1, cos(k * 1.57) * 0.10), Vector3(sin(k * 1.57), 0.1, cos(k * 1.57)), 0.088 - 0.012 * (k % 2), 0.021, {"curl": 0.55, "fold": 0.35, "n": 7, "w": [[0, 0.25], [0.3, 1.0], [0.7, 0.55], [1, 0.0]]})
	# Wax: down the socket, over the back of the blade, down the haft.
	for k in 11:
		var a := k * 0.571 + 0.2
		var r := 0.0265
		var l: float = [0.09, 0.15, 0.06, 0.2, 0.11, 0.17, 0.08, 0.24, 0.12, 0.07, 0.19][k]
		var d := Vector3(cos(a), 0, sin(a))
		tb("plain:string", [d * r + Y * 1.532, d * 0.0295 + Y * 1.47, d * (0.033 if l < 0.12 else 0.030) + Y * (1.45 - l * 0.4), d * (0.036 if l < 0.12 else 0.026) + Y * (1.45 - l), d * (0.035 if l < 0.12 else 0.024) + Y * (1.443 - l)], [[0, 0.003], [0.3, 0.0062], [0.85, 0.0052], [0.95, 0.0075], [1, 0.001]], {"sides": 7})
	for k in 5:
		var y := 1.12 - k * 0.075
		var a := k * 1.9
		var d := Vector3(cos(a), 0, sin(a)) * 0.0185
		tb("plain:string", [d + Y * (y + 0.06), d * 1.08 + Y * (y + 0.02), d * 1.05 + Y * y], [[0, 0.001], [0.7, 0.0045], [1, 0.0012]], {"sides": 6})
	grip("cord", -0.112, 0.142, 0.0205, "leather_dark", "string", Vector2.ONE)
	turn("bronze", -0.55, [[0.0, -0.062], [0.012, -0.05], [0.03, -0.034], [0.034, -0.012], [0.026, 0.006], [0.0195, 0.014]], 14)
	runes("iron", 0.2, 0.68, 0.012, 0.045, true)
	return _marks(Vector3(0.0, 1.63, 0))


func oathkeeper() -> float:
	# The first Warden's own: a gold keep holds three blades, oath-ribbons
	# with a seal, the hook that pulled knights down.
	_pole("darkwood", "gold", 1.42, 0.021)
	# The keep: a square tower with battlements for a socket.
	loft("gold", [[1.3, 0, 0, 0.023, 0.023], [1.32, 0, 0, 0.034, 0.034], [1.34, 0, 0, 0.03, 0.03], [1.475, 0, 0, 0.03, 0.03], [1.49, 0, 0, 0.038, 0.038], [1.51, 0, 0, 0.038, 0.038]], 4, 2.0, true)
	for i in 8:
		var a := TAU * i / 8.0 + PI / 8.0
		box("gold", Vector3(cos(a) * 0.026, 1.518, sin(a) * 0.026), Vector3(0.012, 0.018, 0.012), 0.0)
	plate("wallsteel", shape([Vector3(0.0, 1.47, 1), Vector2(0.045, 1.48), Vector2(0.105, 1.53), Vector3(0.15, 1.625, 1), Vector2(0.208, 1.52), Vector2(0.21, 1.38), Vector3(0.158, 1.235, 1), Vector2(0.11, 1.325), Vector2(0.05, 1.36), Vector3(0.0, 1.37, 1)], 7), 0.0135, {"bev": 0.003, "e": 0.01, "thin": [0.03, 0.19, 0.0035], "hone": Vector2(1, 0), "hw": 0.024, "holes": [
		shape([Vector3(0.07, 1.42, 1), Vector2(0.09, 1.452), Vector3(0.125, 1.47, 1), Vector2(0.137, 1.42), Vector3(0.125, 1.37, 1), Vector2(0.09, 1.39)], 4)]})
	both_z(func(): plate("gold", shape([Vector3(0.085, 1.42, 1), Vector3(0.1, 1.432, 1), Vector3(0.128, 1.42, 1), Vector3(0.1, 1.408, 1)]), 0.0095, {"bev": 0.003}))
	plate("wallsteel", shape([Vector3(0.0, 1.46, 1), Vector2(-0.06, 1.472), Vector2(-0.122, 1.448), Vector2(-0.148, 1.385), Vector3(-0.125, 1.325, 1), Vector2(-0.118, 1.385), Vector2(-0.095, 1.418), Vector2(-0.05, 1.42), Vector3(0.0, 1.4, 1)], 6), 0.0115, {"bev": 0.006, "e": 0.0015})
	spike("wallsteel", Vector3(-0.09, 1.462, 0), Vector3(-0.5, 1, 0), 0.05, 0.0075, 4)
	blade("wallsteel", {"y": 1.505, "L": 0.42, "ht": 0.0105, "bev": 0.34, "fw": [[0, 0.3], [0.6, 0.22], [0.7, 0.04]], "fd": [[0, 0.5], [0.6, 0.4], [0.7, 0]], "kf": "gold", "r": [[0, 0.012], [0.08, 0.026], [0.2, 0.0185], [0.45, 0.022], [1, 0]]})
	both_z(func():
		gem("metal", Vector3(0, 1.41, 0.0225), Z, 0.0165, "gold", 10)
		both_x(func(): tb("gold", [Vector3(0.002, 1.37, 0.024), Vector3(0.016, 1.41, 0.022), Vector3(0.002, 1.455, 0.024)], 0.003)))
	_strips("gold", 1.0, 1.31, 0.021)
	for k in 2:
		var s := 1.0 if k == 0 else -1.0
		ribbon("plain:cloth_ivory" if k else "plain:cloth_crimson", [Vector3(0.018, 1.29, 0.012 * s), Vector3(0.052, 1.25, 0.022 * s), Vector3(0.042, 1.16, 0.014 * s), Vector3(0.064, 1.07 - 0.03 * k, 0.02 * s)], 0.024)
	at(Vector3(0.05, 1.215, 0.022), Basis(X, PI * 0.5) * Basis(Z, 0.2), func(): turn("plain:cloth_crimson", 0.0, [[0.0, -0.003], [0.0125, -0.003], [0.014, 0.0], [0.0125, 0.0035], [0.008, 0.0025], [0.0, 0.0025]], 12))
	grip("wire", -0.112, 0.142, 0.0222, "cloth_midnight", "gold", Vector2.ONE)
	turn("gold", -0.55, [[0.0, -0.12], [0.012, -0.05], [0.028, -0.03], [0.028, -0.004], [0.022, 0.014]], 4, Vector2.ONE, true)
	runes("darkwood", 0.2, 0.68, 0.012, 0.045, true)
	return _marks(Vector3(0, 1.92, 0))
