extends "res://scripts/items/weapons/weapon_kit.gd"
## Staves and wands, one design per weapon. See weapon_kit.gd.


func _staff_marks(head: Vector3, lift := 0.05) -> float:
	mark("Tip", head)
	mark("Muzzle", head + Vector3(0, lift, 0))
	mark("OffGrip", Vector3(0, 0.38, 0))
	return head.y


func _wand_marks(tip: Vector3) -> float:
	mark("Tip", tip)
	mark("Muzzle", tip + Vector3(0, 0.02, 0))
	return tip.y


# --- staves ----------------------------------------------------------------------------

func apprentice_staff() -> float:
	# A student's work: whittled spiral, mended crack, a glass chip in a
	# bent-wire cradle, study notes tied on.
	haft("ash", -0.76, 0.98, 0.0185, {"wob": 0.0022, "knots": 4, "sides": 9, "n": 26})
	coil("darkwood", 0.42, 0.92, 0.0186, 4.0, 0.0034, {"sides": 4, "res": 14})
	loft("ash", [[0.95, 0, 0, 0.0185, 0.0185], [0.985, 0, 0, 0.027, 0.027], [1.005, 0, 0, 0.0245, 0.0245]], 9, 2.0, true)
	for i in 3:
		var a := TAU * i / 3.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("bronze", [d * 0.02 + Y * 0.97, d * 0.036 + Y * 1.03, d * 0.05 + Y * 1.09, d * 0.03 + Y * 1.15, d * 0.024 + Y * 1.185, d * 0.036 + Y * 1.2], [[0, 0.0052], [1, 0.0028]], {"sides": 6})
	coil("bronze", 0.955, 0.985, 0.0265, 4.0, 0.0028, {"sides": 5})
	at(Vector3(0, 1.1, 0), Basis(Z, 0.22) * Basis(Y, 0.4), func(): turn("glow_relic", 0.0, [[0.0, -0.056], [0.021, -0.022], [0.0265, 0.008], [0.015, 0.034], [0.0, 0.052]], 5, Vector2(1, 0.8), true, MID))
	for i in 2:
		ring("string", Vector3(0, 1.075 + i * 0.045, 0), Vector3(0.2, 1, 0.1 * i), 0.034, 0.0015, 4, 14)
	_lash("string", 0.31, 0.0195, 6)
	for i in 3:
		tb("string", [Vector3(0.016, 0.31, 0.006 * (i - 1)), Vector3(0.036 + 0.004 * i, 0.285, 0.01 * (i - 1))], 0.0011, {"sides": 4})
		at(Vector3(0.042 + 0.004 * i, 0.245 - 0.008 * i, 0.013 * (i - 1)), Basis(Z, 0.12 * i) * Basis(Y, 0.5 * i), func():
			plate("plain:cloth_ivory", shape([Vector3(-0.012, -0.036, 1), Vector3(0.012, -0.034, 1), Vector3(0.012, 0.036, 1), Vector3(0, 0.044, 1), Vector3(-0.012, 0.036, 1)]), 0.0008)
			both_z(func():
				for k in 4:
					box("darkwood", Vector3(-0.001, 0.02 - k * 0.013, 0.001), Vector3(0.015 - 0.003 * (k % 2), 0.0018, 0.0004), 0.0)))
	grip("cord", -0.1, 0.14, 0.0196, "leather", "leather_dark", Vector2.ONE)
	turn("bronze", -0.76, [[0.0, -0.05], [0.014, -0.042], [0.0215, -0.012], [0.0215, 0.016], [0.0185, 0.022]], 10)
	runes("ash", 0.46, 0.9, 0.012, 0.045, true)
	return _staff_marks(Vector3(0, 1.1, 0), 0.07)


func _lash(key: String, y: float, r: float, n: int, wr := 0.0026) -> void:
	coil(key, y - n * wr, y + n * wr, r + wr * 0.4, n, wr, {"sides": 4})


func gnarled_oak_staff() -> float:
	# Wallwood oak grown shut round a humming stone: four roots, moss, acorns.
	haft("oak", -0.76, 0.96, 0.0205, {"wob": 0.0095, "knots": 9, "sides": 9, "n": 30, "swell": [[0, 0.8], [0.6, 1.0], [1, 1.35]]})
	var o := Vector3(sin(14.0) * 0.0095, 0, cos(9.0) * 0.0066)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		var pts := []
		for k in 8:
			var t := k / 7.0
			var q := kf([[0, 0.014], [0.45, 0.066], [0.75, 0.05], [1, 0.016 + 0.018 * (i % 2)]], t)
			pts.append(o + Vector3(cos(a + t * 1.9) * q, 0.92 + t * (0.27 + 0.03 * (i % 3)), sin(a + t * 1.9) * q))
		tb("oak", pts, [[0, 0.0165], [0.5, 0.0115], [1, 0.0025]], {"sides": 8, "steps": 3})
		tb("oak", [pts[4], pts[4] + Vector3(cos(a + 1.3) * 0.04, 0.03, sin(a + 1.3) * 0.04), pts[4] + Vector3(cos(a + 1.6) * 0.055, 0.075, sin(a + 1.6) * 0.055)], [[0, 0.0075], [1, 0.0008]], {"sides": 6})
		var q: Vector3 = pts[4] + Vector3(cos(a + 1.6) * 0.055, 0.075, sin(a + 1.6) * 0.055)
		for k in 2:
			leaf("leaf", q, Vector3(cos(a + 1.6 + k), 0.7 - 0.5 * k, sin(a + 1.6 + k)), Vector3(0, 0.5, 0.6), 0.055, 0.032, {"curl": 0.2, "w": [[0, 0.2], [0.25, 0.8], [0.4, 0.6], [0.6, 1.0], [0.75, 0.65], [1, 0.1]]})
		stud("plain:leaf", o + Vector3(cos(a) * 0.02, 0.86 - 0.1 * i, sin(a) * 0.02), Vector3(cos(a), 0.4, sin(a)), 0.0155, 0.5, 7)
	rock("glow_life", o + Y * 1.055, Vector3(0.036, 0.046, 0.034), 3, 0.1, 5, 7, 2.4)
	for i in 2:
		at(o + Vector3(0.05 - 0.09 * i, 0.93 - 0.03 * i, 0.028), Basis(Z, 0.3), func():
			tb("bark", [Vector3(0, 0.03, 0), Vector3(-0.012, 0.055, -0.01)], 0.0018, {"sides": 4})
			turn("ash", 0.0, [[0.0, -0.022], [0.0085, -0.008], [0.0095, 0.01]], 9)
			turn("bark", 0.0, [[0.0115, 0.008], [0.0125, 0.014], [0.0085, 0.024], [0.0, 0.028]], 9))
	coil("plain:leaf", 0.2, 0.9, 0.0245, 3.0, [[0, 0.0018], [1, 0.0038]], {"res": 14})
	grip("strap", -0.1, 0.14, 0.022, "leather_dark", "leather", Vector2.ONE)
	for i in 3:
		tb("oak", [Vector3(0, -0.74, 0), Vector3(cos(i * 2.1) * 0.02, -0.775, sin(i * 2.1) * 0.02), Vector3(cos(i * 2.1) * 0.03, -0.81, sin(i * 2.1) * 0.03)], [[0, 0.012], [1, 0.002]], {"sides": 6})
	runes("oak", 0.3, 0.85, 0.012, 0.045, true)
	return _staff_marks(o + Y * 1.055, 0.1)


func staff_of_mirrors() -> float:
	# A ring of tilted looking-glasses turning round one clear facet.
	_rod("silver", "gold", 1.0)
	turn("gold", 0.96, [[0.018, 0], [0.027, 0.01], [0.022, 0.024], [0.034, 0.042], [0.03, 0.05], [0.012, 0.056], [0.0, 0.058]], 8, Vector2.ONE, true)
	for i in 4:
		var a := TAU * i / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("gold", [d * 0.026 + Y * 1.0, d * 0.075 + Y * 1.02, d * 0.095 + Y * 1.075], [[0, 0.0062], [1, 0.0025]], {"sides": 6})
	ring("gold", Vector3(0, 1.08, 0), Y, 0.095, 0.0042, 6, 32)
	for i in 6:
		var a := TAU * i / 6.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a))
		at(d * 0.095 + Y * (1.13 + 0.012 * (i % 2)), Basis(Y, -a + PI * 0.5) * Basis(X, -0.28 + 0.12 * (i % 3)), func():
			var hex := shape([Vector3(0, -0.044, 1), Vector3(0.022, -0.024, 1), Vector3(0.024, 0.024, 1), Vector3(0, 0.058, 1), Vector3(-0.024, 0.024, 1), Vector3(-0.022, -0.024, 1)])
			plate("gold", hex, 0.0034, {"bev": 0.0016})
			var ins := PackedVector2Array()
			for p in hex:
				ins.append(p * 0.8)
			plate("silver#glass", ins, 0.0046, {"bev": 0.0045, "e": 0.0034, "col": HI}))
	params["silver#glass"] = {"reflect_strength": 1.5, "brush_strength": 0.0, "sky_color": Color(0.75, 0.95, 1.0), "ground_color": Color(0.12, 0.2, 0.34)}
	at(Vector3(0, 1.13, 0), Basis(), func():
		turn("glow_metal", 0.0, [[0.0, -0.058], [0.027, -0.008], [0.027, 0.012], [0.0, 0.066]], 6, Vector2.ONE, true, MID))
	return _staff_marks(Vector3(0, 1.13, 0), 0.08)


func _rod(key: String, trim: String, top: float, r := 0.0165) -> void:
	# A slim metal staff with turned knots, a wrapped grip and a spiked foot.
	var prof := []
	for i in 61:
		var t := i / 60.0
		var y := lerpf(-0.74, top, t)
		var knot := 0.0 if y > -0.15 and y < 0.2 else pow(absf(sin(t * PI * 5.0)), 14.0)
		prof.append([r + 0.0055 * knot, y])
	turn(key, 0.0, prof, 10)
	for y: float in [0.165, -0.125, 0.28]:
		turn(trim, y, [[r, -0.014], [r + 0.006, -0.009], [r + 0.009, 0.0], [r + 0.006, 0.009], [r, 0.014]], 14)
	grip("wire", -0.11, 0.15, r + 0.003, "leather_dark", trim, Vector2.ONE)
	turn(trim, -0.74, [[0.0, -0.09], [0.006, -0.05], [r + 0.007, -0.016], [r + 0.007, 0.0], [r, 0.014]], 10)
	runes(key, 0.32, top - 0.1, 0.012, 0.045, true)


func vells_last_rune() -> float:
	# Forty years, forty runes, and the last one floats: a carved tablet of
	# storm-glass inside broken stone rings.
	_rod("silver", "gold", 0.98)
	loft("gold", [[0.93, 0, 0, 0.018, 0.018], [0.95, 0, 0, 0.028, 0.028], [0.975, 0, 0, 0.02, 0.02], [1.0, 0, 0, 0.032, 0.032], [1.012, 0, 0, 0.014, 0.014]], 8, 2.0, true)
	both_x(func():
		tb("gold", [Vector3(0.018, 0.99, 0), Vector3(0.07, 1.02, 0), Vector3(0.088, 1.1, 0), Vector3(0.062, 1.185, 0), Vector3(0.07, 1.225, 0)], [[0, 0.0105], [1, 0.0015]], {"sides": 8})
		for i in 3:
			spike("gold", Vector3(0.083 - 0.004 * i, 1.05 + i * 0.045, 0), Vector3(1, 0.4, 0), 0.026, 0.0042, 5))
	for i in 7:   # stone segments orbiting, each with its own rune
		var a := TAU * i / 7.0
		at(Vector3(0, 1.125, 0), Basis(X, 0.38) * Basis(Y, a), func():
			box("stone", Vector3(0.066, 0, 0), Vector3(0.014, 0.024, 0.044), 0.004, 1)
			box("glow_storm", Vector3(0.0735, 0, 0), Vector3(0.001, 0.0145, 0.0022), 0.0)
			box("glow_storm", Vector3(0.0735, 0.003 * (i % 3 - 1), 0.005), Vector3(0.001, 0.0022, 0.0095), 0.0))
	at(Vector3(0, 1.13, 0), Basis(Y, 0.3), func():
		plate("darksteel", shape([Vector3(-0.024, -0.06, 1), Vector3(0.022, -0.064, 1), Vector3(0.03, 0.0, 1), Vector3(0.018, 0.066, 1), Vector3(-0.02, 0.058, 1), Vector3(-0.03, -0.004, 1)]), 0.0085, {"bev": 0.0045})
		both_z(func():
			for s: Array in [[Vector2(0, -0.042), Vector2(0, 0.044)], [Vector2(0, 0.042), Vector2(0.015, 0.024)], [Vector2(0, 0.042), Vector2(-0.015, 0.024)], [Vector2(0, 0.008), Vector2(0.016, -0.01)], [Vector2(0, 0.008), Vector2(-0.016, -0.01)], [Vector2(-0.012, -0.034), Vector2(0.012, -0.034)]]:
				tb("glow_storm", [Vector3(s[0].x, s[0].y, 0.0086), Vector3(s[1].x, s[1].y, 0.0086)], 0.0024, {"sides": 4})))
	return _staff_marks(Vector3(0, 1.13, 0), 0.08)


func tidecaller_staff() -> float:
	# Sea-worn driftwood curling over a hanging drop of still water.
	haft("ash", -0.76, 0.94, 0.0185, {"wob": 0.005, "knots": 5, "sides": 9, "n": 28, "swell": [[0, 0.75], [1, 1.1]]})
	var o := Vector3(sin(14.0) * 0.005, 0, cos(9.0) * 0.0035)
	var curl := []
	for i in 17:
		var t := i / 16.0
		var a := PI + t * 5.6
		var q := 0.105 * (1.0 - 0.62 * t)
		curl.append(o + Vector3(0.028 * t + 0.085 + cos(a) * q - 0.075, 1.05 - sin(a) * q * 1.08, 0.012 * sin(t * 6.0)))
	curl.insert(0, o + Vector3(-0.012, 0.97, 0))
	curl.insert(0, o + Vector3(0, 0.92, 0))
	tb("ash", curl, [[0, 0.0205], [0.5, 0.0155], [1, 0.005]], {"sides": 9, "steps": 3})
	for i in 4:
		var p: Vector3 = curl[4 + i * 2]
		var d := (p - (o + Vector3(0.02, 1.05, 0))).normalized()
		tb("coral", [p, p + d * 0.022 + Z * 0.01 * (i % 2 * 2 - 1), p + d * 0.05 + Vector3(0.008, 0.012, 0.016 * (i % 2 * 2 - 1))], [[0, 0.0065], [1, 0.0028]], {"sides": 6})
		stud("plain:cloth_ivory", p + Z * 0.013, Z, 0.0065, 0.8, 7)
	var head := o + Vector3(0.024, 1.055, 0)
	ball("glow_water", head, 0.029, 14, Vector3.ONE, MID)
	spike("glow_water", head + Y * 0.02, Y, 0.032, 0.0115, 9)
	ring("silver", head, Vector3(0.3, 1, 0.2), 0.036, 0.0024, 5, 24)
	ring("silver", head, Vector3(1, 0.4, -0.3), 0.038, 0.0024, 5, 24)
	for i in 3:
		tb("string", [o + Vector3(0.012, 0.9, 0.012 * (i - 1)), o + Vector3(0.036, 0.86 - 0.02 * i, 0.016 * (i - 1)), o + Vector3(0.034, 0.81 - 0.04 * i, 0.016 * (i - 1))], 0.0014, {"sides": 4})
		stud("coral" if i % 2 else "plain:cloth_ivory", o + Vector3(0.034, 0.805 - 0.04 * i, 0.016 * (i - 1)), -Y, 0.0085, 1.3, 7)
	_lash("string", 0.9, 0.0205, 7)
	coil("plain:cloth_teal", 0.24, 0.84, 0.021, 3.0, 0.0042, {"res": 14, "sides": 5})
	grip("cord", -0.1, 0.14, 0.0198, "leather_dark", "cloth_teal", Vector2.ONE)
	turn("coral", -0.74, [[0.0, -0.06], [0.011, -0.04], [0.02, -0.01], [0.0165, 0.012]], 8, Vector2.ONE, true)
	runes("ash", 0.28, 0.82, 0.012, 0.045, true)
	return _staff_marks(head, 0.06)


func staff_of_the_hollow_star() -> float:
	# Six obsidian claws clenched on a dark that eats its own light.
	_rod("obsidian", "darksteel", 0.98)
	loft("darksteel", [[0.93, 0, 0, 0.018, 0.018], [0.955, 0, 0, 0.031, 0.031], [0.985, 0, 0, 0.022, 0.022], [1.01, 0, 0, 0.034, 0.034], [1.02, 0, 0, 0.012, 0.012]], 6, 2.0, true)
	var c := Vector3(0, 1.12, 0)
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		var h := 1.0 if i % 2 == 0 else 0.78
		tb("obsidian", [d * 0.02 + Y * 0.99, d * 0.075 * h + Y * 1.04, d * 0.088 * h + Y * 1.12, d * 0.06 * h + Y * (1.19 if i % 2 == 0 else 1.17), d * 0.012 + Y * (1.235 if i % 2 == 0 else 1.18)], [[0, 0.0125], [0.4, 0.0095], [1, 0.0008]], {"sides": 5, "flat": true})
		spike("obsidian", d * 0.082 * h + Y * 1.07, d - Y * 0.5, 0.036 * h, 0.0055, 4)
		crystal("obsidian", d * 0.11 + Y * (1.2 + 0.02 * (i % 3)), d * 0.3 + Y, 0.03, 0.0055, 4, a)
	ball("plain:dark", c, 0.031, 14)
	ring("glow_shadow", c, Vector3(0.35, 1, 0.1), 0.044, 0.0042, 6, 28)
	ring("glow_shadow", c, Vector3(0.35, 1, 0.1), 0.0545, 0.0018, 4, 28)
	both_z(func(): stud("glow_shadow", c + Z * 0.0305, Z, 0.0065, 0.5, 8))
	return _staff_marks(c, 0.12)


func emberwyrm_staff() -> float:
	# The skull rides the staff looking forward, horns swept, a coal in its jaw.
	haft("darkwood", -0.76, 0.98, 0.0195, {"wob": 0.0018, "sides": 8, "flat": true, "n": 26})
	for i in 5:   # its spine runs down the haft
		var y := 0.94 - i * 0.052
		loft("wyrmbone", [[y - 0.02, 0, 0, 0.0215, 0.0215], [y - 0.006, 0, 0, 0.0285 - 0.0012 * i, 0.027 - 0.0012 * i], [y + 0.012, 0, 0, 0.022, 0.022]], 8)
		spike("wyrmbone", Vector3(0, y, 0.022), Vector3(0, -0.35, 1), 0.036 - 0.004 * i, 0.0075, 5)
		both_x(func(): spike("wyrmbone", Vector3(0.022, y, 0), Vector3(1, -0.5, 0.2), 0.022 - 0.002 * i, 0.0055, 5))
	# Looks along -Z (the way it casts), crown up.
	wyrm_head(Vector3(0, 1.06, 0.05), Basis(-Y, -Z, X), 0.205, {"bone": "wyrmbone", "horn": "bone", "teeth": "bone", "eye": "dragon", "open": 0.5})
	ball("glow_dragon", Vector3(0, 1.022, -0.07), 0.0155, 10, Vector3.ONE, HI)
	loft("bronze", [[0.95, 0, 0, 0.022, 0.022], [0.975, 0, 0, 0.033, 0.033], [1.0, 0, 0, 0.028, 0.03], [1.04, 0, 0.012, 0.024, 0.034]], 12)
	for i in 3:
		leaf("glow_dragon", Vector3(0.0, 1.115, 0.05 + 0.018 * i), Vector3(0.12 * (i - 1), 1, 0.5), X, 0.07 - 0.012 * absf(i - 1.0), 0.024, {"curl": 0.0, "fold": 0.0, "th": 0.002, "w": [[0, 0.7], [0.3, 1], [0.7, 0.4], [1, 0.02]]})
	chain("bronze", Vector3(0.028, 0.97, 0), Vector3(0.042, 0.88, 0), 5, 0.0088)
	spike("bone", Vector3(0.042, 0.875, 0), -Y, 0.034, 0.0062)
	for y: float in [0.165, -0.125, 0.64]:
		collar("bronze", y, 0.0202, 0.02, Vector2.ONE)
	grip("strap", -0.11, 0.15, 0.0208, "leather_red", "leather_dark", Vector2.ONE)
	turn("bronze", -0.76, [[0.0, -0.07], [0.012, -0.04], [0.024, -0.016], [0.024, 0.004], [0.02, 0.014]], 8, Vector2.ONE, true)
	runes("darkwood", 0.2, 0.62, 0.012, 0.045, true)
	return _staff_marks(Vector3(0, 1.08, 0.0), 0.12)


func wallwatchers_staff() -> float:
	# An eye that opens: gold lids, a relic iris, lashes of light round a halo.
	haft("darkwood", -0.76, 0.97, 0.0192, {"n": 24})
	turn("gold", 0.88, [[0.0192, 0], [0.0255, 0.006], [0.0225, 0.03], [0.029, 0.052], [0.022, 0.066], [0.034, 0.09], [0.013, 0.108], [0.011, 0.125]], 14)
	var c := Vector3(0, 1.115, 0)
	ring("gold", c, Z, 0.108, 0.0068, 8, 44)
	ring("gold", c, Z, 0.092, 0.0026, 5, 44)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var d := Vector3(cos(a), sin(a), 0)
		var big := i % 2 == 0
		at(c + d * 0.108, Basis(Z, a - PI * 0.5), func():
			plate("gold", shape([Vector3(-0.0075, 0.0, 1), Vector2(-0.0048, 0.02), Vector3(0, 0.06 if big else 0.034, 1), Vector2(0.0048, 0.02), Vector3(0.0075, 0.0, 1)], 3), 0.0032, {"bev": 0.0026}))
	# The eye itself.
	at(c, Basis(), func():
		ball("plain:cloth_ivory", Vector3.ZERO, 0.041, 18, Vector3(1, 1, 0.72))
		both_z(func():
			at(Vector3(0, 0, 0.0265), Basis(X, PI * 0.5), func():
				turn("glow_relic", 0.0, [[0.0225, -0.001], [0.0215, 0.0025], [0.0095, 0.0045]], 20, Vector2.ONE, false, MID)
				turn("plain:dark", 0.0, [[0.0095, 0.004], [0.008, 0.0062], [0.0, 0.007]], 12, Vector2(0.55, 1.35)))
			for s: float in [1.0, -1.0]:
				tb("gold", [Vector3(-0.092, 0, 0), Vector3(-0.045, s * 0.03, 0.021), Vector3(0, s * 0.041, 0.027), Vector3(0.045, s * 0.03, 0.021), Vector3(0.092, 0, 0)], [[0, 0.003], [0.5, 0.0085], [1, 0.003]], {"sides": 7}))
		both_x(func(): gem("relic", Vector3(0.108, 0, 0), X, 0.0085, "gold")))
	chain("gold", Vector3(-0.07, 1.03, 0), Vector3(0.07, 1.03, 0), 11, 0.0088, 0.045)
	stud("glow_relic", Vector3(0, 0.982, 0.0), -Y, 0.0068, 1.6)
	for y: float in [0.8, 0.165, -0.125]:
		turn("gold", y, [[0.019, -0.016], [0.0245, -0.01], [0.0275, 0.0], [0.0245, 0.01], [0.019, 0.016]], 14)
	grip("wire", -0.11, 0.15, 0.0204, "cloth_midnight", "gold", Vector2.ONE)
	turn("gold", -0.76, [[0.0, -0.09], [0.007, -0.05], [0.0245, -0.018], [0.0245, 0.0], [0.02, 0.014]], 12)
	runes("darkwood", 0.2, 0.78, 0.012, 0.045, true)
	return _staff_marks(c, 0.17)


func eye_of_the_sun_king() -> float:
	# The king's own lens: a burning glass in a sun-wheel, falcon wings below,
	# lapis inlaid down a gold rod.
	_rod("gold", "darksteel", 0.96, 0.0172)
	params["gold"] = {}
	var c := Vector3(0, 1.15, 0)
	both_x(func():
		for r in 2:
			for i in 6:
				var t := i / 5.0
				both_z(func(): leaf("gold" if r == 0 else "plain:cloth_midnight", Vector3(0.014 + 0.07 * t, 0.985 + 0.028 * t, 0.004 + 0.002 * (1 - r)), Vector3(0.75 + 0.25 * t, 0.75 - 0.75 * t + 0.25, 0), Z, (0.05 if r == 0 else 0.085) + 0.02 * t, 0.02, {"curl": 0.05, "fold": 0.12, "n": 4, "w": [[0, 0.5], [0.6, 1], [0.9, 0.7], [1, 0.1]]}))
		tb("gold", [Vector3(0.0, 0.98, 0), Vector3(0.05, 0.985, 0), Vector3(0.092, 1.015, 0)], [[0, 0.012], [1, 0.0035]], {"sides": 8}))
	turn("gold", 0.92, [[0.0175, 0], [0.026, 0.01], [0.021, 0.028], [0.03, 0.05], [0.026, 0.075], [0.012, 0.09]], 14)
	ring("gold", c, Z, 0.088, 0.0088, 8, 40)
	ring("plain:cloth_midnight", c, Z, 0.077, 0.004, 6, 40)
	at(c, Basis(X, PI * 0.5), func():   # the lens
		turn("glow_holy", 0.0, [[0.0, -0.014], [0.04, -0.0085], [0.056, 0.0], [0.04, 0.0085], [0.0, 0.014]], 28, Vector2.ONE, false, MID))
	both_z(func():
		for i in 6:
			at(c, Basis(Z, TAU * i / 6.0), func(): tb("gold", [Vector3(0.018, 0, 0.0135), Vector3(0.045, 0, 0.0105), Vector3(0.076, 0, 0.004)], [[0, 0.0022], [1, 0.0042]], {"sides": 5}))
		at(c + Z * 0.0125, Basis(X, PI * 0.5), func(): turn("gold", 0.0, [[0.0215, 0], [0.0225, 0.0035], [0.0165, 0.0035], [0.0165, 0.0]], 20)))
	for i in 12:
		var a := TAU * i / 12.0
		if i == 9:
			continue
		at(c + Vector3(cos(a), sin(a), 0) * 0.09, Basis(Z, a - PI * 0.5), func():
			if i % 2 == 0:
				plate("gold", shape([Vector3(-0.0135, 0.0, 1), Vector2(-0.0085, 0.026), Vector3(0, 0.074, 1), Vector2(0.0085, 0.026), Vector3(0.0135, 0.0, 1)], 4), 0.0045, {"bev": 0.0042})
			else:
				tb("gold", [Vector3(0, 0, 0), Vector3(0.009, 0.018, 0), Vector3(-0.007, 0.036, 0), Vector3(0.004, 0.054, 0)], [[0, 0.0058], [1, 0.0008]], {"sides": 6}))
	for i in 3:
		stud("plain:cloth_midnight", Vector3(0, 0.6 + i * 0.1, 0.0185), Z, 0.0075, 0.5, 10)
	return _staff_marks(c, 0.17)


# --- wands ---------------------------------------------------------------------------------

func birch_wand() -> float:
	# White bark still on, dark nicks, a twig fork holding the glass.
	tb("plain:cloth_ivory", [Vector3(0, -0.085, 0), Vector3(0.003, 0.0, 0.002), Vector3(-0.003, 0.12, -0.002), Vector3(0.002, 0.27, 0)], [[0, 0.0118], [1, 0.0058]], {"sides": 9})
	for i in 11:
		var a := i * 2.1
		var y := 0.075 + i * 0.0165
		var q := lerpf(0.0092, 0.0062, i / 10.0)
		at(Vector3(-0.001, y, 0), Basis(Y, a), func(): tb("plain:dark", [Vector3(-0.0035, 0, q * 0.86), Vector3(0, 0.0004, q * 1.02), Vector3(0.0035, 0, q * 0.86)], [[0, 0.0003], [0.5, 0.001], [1, 0.0003]], {"sides": 4, "steps": 2}))
	for i in 3:
		var a := TAU * i / 3.0
		tb("plain:cloth_ivory", [Vector3(0.002, 0.262, 0), Vector3(cos(a) * 0.012, 0.285, sin(a) * 0.012), Vector3(cos(a) * 0.0115, 0.312, sin(a) * 0.0115)], [[0, 0.0046], [1, 0.0012]], {"sides": 5})
	crystal("glow_relic", Vector3(0.001, 0.276, 0), Vector3(0.12, 1, 0), 0.052, 0.0088, 5)
	tb("plain:cloth_ivory", [Vector3(0.004, 0.17, 0), Vector3(0.016, 0.186, 0.004), Vector3(0.022, 0.204, 0.006)], [[0, 0.0032], [1, 0.0012]], {"sides": 5})
	leaf("leaf", Vector3(0.022, 0.204, 0.006), Vector3(0.6, 1, 0.1), Z, 0.026, 0.016, {"curl": 0.2})
	grip("cord", -0.076, 0.056, 0.0122, "leather", "leather_dark", Vector2.ONE)
	turn("bronze", -0.085, [[0.0, -0.02], [0.009, -0.016], [0.0135, -0.006], [0.0125, 0.006]], 10)
	collar("bronze", 0.064, 0.0112, 0.01, Vector2.ONE)
	runes("plain:cloth_ivory", 0.085, 0.24, 0.006, 0.02, true)
	return _wand_marks(Vector3(0.003, 0.318, 0))


func bone_wand() -> float:
	# A long finger, jointed, still pointing; a ring on it nobody took off.
	var joints := [-0.085, 0.035, 0.135, 0.215]
	for i in 4:
		var y0: float = joints[i]
		var y1: float = joints[i + 1] if i < 3 else 0.275
		var r := 0.0128 - i * 0.0016
		var x := 0.0012 * i * i
		loft("bone", [[y0, x, 0, r * 0.75, r * 0.7], [y0 + 0.007, x, 0, r * 1.2, r * 1.05], [y0 + 0.02, x, 0, r * 0.85, r * 0.78], [(y0 + y1) * 0.5, x + 0.0015, 0, r * 0.66, r * 0.62], [y1 - 0.018, x + 0.001, 0, r * 0.82, r * 0.78], [y1 - 0.005, x + 0.001, 0, r * 1.05, r * 0.98], [y1, x + 0.001, 0, r * 0.7, r * 0.7]], 10)
		if i > 0:
			coil("leather_dark", y0 - 0.008, y0 + 0.004, r * 0.95, 3.0, 0.0011, {"sides": 4})
	tb("darksteel", [Vector3(0.0115, 0.268, 0), Vector3(0.016, 0.29, 0), Vector3(0.028, 0.316, 0)], [[0, 0.0072], [1, 0.0005]], {"sides": 6, "flat": true})
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		tb("darksteel", [Vector3(0.011, 0.262, 0), Vector3(0.011 + cos(a) * 0.014, 0.284, sin(a) * 0.014), Vector3(0.012 + cos(a) * 0.005, 0.308, sin(a) * 0.005)], [[0, 0.0032], [1, 0.0005]], {"sides": 5})
	ball("glow_shadow", Vector3(0.012, 0.29, 0), 0.0088, 9, Vector3.ONE, HI)
	turn("gold", 0.166, [[0.0072, -0.0035], [0.0088, -0.002], [0.0088, 0.002], [0.0072, 0.0035]], 14)
	gem("blood", Vector3(0.004, 0.166, 0.0088), Z, 0.0036, "gold", 6)
	coil("cloth_violet", -0.066, 0.02, 0.0108, 9.0, 0.0024, {"sides": 4})
	turn("darksteel", -0.085, [[0.0, -0.018], [0.01, -0.014], [0.0135, -0.002], [0.011, 0.005]], 6, Vector2.ONE, true)
	runes("bone", 0.05, 0.25, 0.006, 0.02, true)
	return _wand_marks(Vector3(0.012, 0.3, 0))


func glimmer_wand() -> float:
	# A drill of glimmerglass twisting up out of a silver flower.
	tb("darkwood", [Vector3(0, -0.085, 0), Vector3(0, 0.08, 0)], [[0, 0.0118], [1, 0.0095]], {"sides": 8})
	for k in 3:
		coil("glow_relic" if k == 0 else "silver", 0.075, 0.325, [[0, 0.0088], [0.7, 0.0055], [1, 0.0008]], 5.0, [[0, 0.0058], [1, 0.0012]], {"a": TAU * k / 3.0, "res": 12, "sides": 5})
	for i in 6:
		var a := TAU * i / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		leaf("silver", d * 0.007 + Y * 0.07, d * 0.5 + Y, d, 0.044, 0.016, {"curl": 0.3, "n": 5})
	for i in 4:
		crystal("glow_relic", Vector3(cos(i * 1.7) * 0.02, 0.17 + i * 0.03, sin(i * 1.7) * 0.02), Vector3(cos(i * 1.7) * 0.4, 1, sin(i * 1.7) * 0.4), 0.017, 0.0032, 4)
	grip("wire", -0.076, 0.056, 0.0128, "cloth_midnight", "silver", Vector2.ONE)
	turn("silver", 0.058, [[0.0125, 0], [0.0155, 0.005], [0.0125, 0.01], [0.0145, 0.016], [0.008, 0.02]], 12)
	turn("silver", -0.085, [[0.0, -0.028], [0.004, -0.024], [0.0125, -0.012], [0.0145, -0.002], [0.0125, 0.007]], 12)
	return _wand_marks(Vector3(0, 0.325, 0))


func coral_wand() -> float:
	tb("coral", [Vector3(0, -0.085, 0), Vector3(0.004, 0.02, 0), Vector3(-0.005, 0.13, 0.003), Vector3(0.002, 0.25, 0)], [[0, 0.0125], [1, 0.0068]], {"sides": 9})
	var ends := []
	for i in 7:
		var a := i * 2.4
		var y := 0.09 + i * 0.026
		var d := Vector3(cos(a), 0, sin(a))
		var s := 1.0 - 0.07 * i
		var e := d * 0.036 * s + Y * (y + 0.05)
		tb("coral", [Vector3(0, y, 0), d * 0.022 * s + Y * (y + 0.015), e], [[0, 0.0055], [1, 0.0026]], {"sides": 6})
		tb("coral", [d * 0.024 * s + Y * (y + 0.018), d.rotated(Y, 0.7) * 0.04 * s + Y * (y + 0.028)], [[0, 0.0032], [1, 0.0018]], {"sides": 5})
		ball("plain:cloth_ivory", e, 0.0034, 7)
	for i in 4:   # an open hand of coral round the pearl
		var a := TAU * i / 4.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("coral", [Vector3(0.002, 0.245, 0), d * 0.019 + Y * 0.27, d * 0.0185 + Y * 0.298, d * 0.008 + Y * 0.316], [[0, 0.0052], [1, 0.0016]], {"sides": 6})
	ball("glow_water", Vector3(0.001, 0.287, 0), 0.0145, 12, Vector3.ONE, MID)
	grip("cord", -0.074, 0.052, 0.0132, "leather_dark", "cloth_teal", Vector2.ONE)
	collar("silver", 0.06, 0.0125, 0.012, Vector2.ONE)
	at(Vector3(0, -0.092, 0), Basis(), func():
		for i in 7:
			var a := (i - 3) * 0.36
			both_z(func(): leaf("silver", Vector3(0, 0.006, 0.0015), Vector3(sin(a), -cos(a), 0), Z, 0.032, 0.0105, {"curl": -0.12, "n": 4, "w": [[0, 0.3], [0.8, 1], [1, 0.6]]})))
	return _wand_marks(Vector3(0.001, 0.31, 0))


func cinder_wand() -> float:
	# Burnt through: alligatored char with fire in the cracks, split at the tip.
	loft("darkwood#char", [[-0.03, 0, 0, 0.0105, 0.0105], [0.05, 0.001, 0, 0.0115, 0.0108], [0.1, -0.002, 0.001, 0.0105, 0.0115], [0.16, 0.002, -0.001, 0.0098, 0.009], [0.22, 0.0, 0.001, 0.0088, 0.0092], [0.255, 0.001, 0, 0.0075, 0.0075]], 8, 2.0, true)
	orn("darkwood#char", "cracks", {"scale": 95.0, "wrap": true, "color": glow_col("dragon"), "energy": 3.4, "u0": 0.07})
	for i in 5:
		var a := TAU * i / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		tb("darkwood#char", [d * 0.004 + Y * 0.245, d * 0.0135 + Y * 0.27, d * (0.0145 + 0.004 * (i % 2)) + Y * (0.3 + 0.012 * (i % 3))], [[0, 0.0055], [1, 0.0006]], {"sides": 5, "flat": true})
	rock("glow_dragon", Vector3(0, 0.281, 0), Vector3(0.0105, 0.0145, 0.0105), 9, 0.15, 5, 7, 2.2)
	for i in 3:
		leaf("glow_dragon", Vector3(0, 0.29, 0), Vector3(cos(i * 2.1) * 0.25, 1, sin(i * 2.1) * 0.25), Vector3(cos(i * 2.1), 0, sin(i * 2.1)), 0.036 + 0.007 * i, 0.011, {"curl": -0.2, "w": [[0, 0.7], [0.3, 1], [0.7, 0.4], [1, 0.02]]})
	tb("darkwood", [Vector3(0, -0.085, 0), Vector3(0, 0.0, 0)], 0.0112, {"sides": 8})
	grip("strap", -0.074, 0.05, 0.0126, "leather_red", "leather_dark", Vector2.ONE)
	turn("bronze", 0.052, [[0.012, 0], [0.0158, 0.004], [0.0158, 0.01], [0.012, 0.014]], 10)
	for i in 6:
		var a := TAU * i / 6.0
		tb("bronze", [Vector3(cos(a) * 0.0135, 0.062, sin(a) * 0.0135), Vector3(cos(a) * 0.0155, 0.076, sin(a) * 0.0155), Vector3(cos(a) * 0.0112, 0.092, sin(a) * 0.0112)], [[0, 0.0028], [1, 0.0005]], {"sides": 5})
	turn("bronze", -0.085, [[0.0, -0.022], [0.012, -0.012], [0.0145, 0.0], [0.012, 0.007]], 6, Vector2.ONE, true)
	return _wand_marks(Vector3(0, 0.3, 0))


func thornwhisper() -> float:
	# Three briars plaited, still budding; it leans toward whatever it hears.
	for k in 3:
		var pts := []
		for i in 12:
			var t := i / 11.0
			var a := TAU * k / 3.0 + t * 9.0
			var q := kf([[0, 0.0065], [0.75, 0.0065], [0.9, 0.0175], [1, 0.012 - 0.003 * k]], t)
			pts.append(Vector3(cos(a) * q + 0.018 * t * t, lerpf(-0.09, 0.31, t), sin(a) * q))
		tb("bark", pts, [[0, 0.0072], [0.7, 0.005], [1, 0.0008]], {"sides": 7, "steps": 3})
	for i in 10:
		var a := i * 2.4
		var y := 0.075 + i * 0.019
		var d := Vector3(cos(a), 0.45, sin(a))
		var x := 0.018 * pow((y + 0.09) / 0.4, 2.0)
		if i % 3 == 2:
			leaf("leaf", Vector3(x + cos(a) * 0.01, y, sin(a) * 0.01), d, Vector3(0, 0.6, 0.6), 0.03, 0.017, {"curl": 0.25})
		else:
			spike("bark", Vector3(x + cos(a) * 0.0095, y, sin(a) * 0.0095), d, 0.0135, 0.0024, 5)
	var c := Vector3(0.017, 0.283, 0)
	for i in 5:
		var a := TAU * i / 5.0
		var d := Vector3(cos(a), 0, sin(a))
		leaf("plain:cloth_violet", c + d * 0.004 - Y * 0.004, d * 0.6 + Y, d, 0.036, 0.018, {"curl": 0.25, "fold": 0.35, "n": 5})
	ball("glow_life", c + Y * 0.012, 0.0098, 10, Vector3.ONE, HI)
	coil("cloth_green", -0.06, 0.045, 0.0132, 11.0, 0.0026, {"sides": 4})
	for i in 3:
		var a := TAU * i / 3.0
		tb("bark", [Vector3(0, -0.085, 0), Vector3(cos(a) * 0.012, -0.1, sin(a) * 0.012), Vector3(cos(a + 0.8) * 0.017, -0.118, sin(a + 0.8) * 0.017)], [[0, 0.0055], [1, 0.0006]], {"sides": 5})
	return _wand_marks(c + Y * 0.012)


func starfall_wand() -> float:
	# A captured star in an armillary of gold, a comet's tail down silver.
	turn("silver", 0.0, [[0.0105, -0.085], [0.0105, 0.065], [0.0088, 0.075], [0.0078, 0.13], [0.0098, 0.134], [0.0074, 0.14], [0.0064, 0.19], [0.0084, 0.194], [0.006, 0.2], [0.0052, 0.245]], 12)
	coil("gold", 0.078, 0.24, [[0, 0.0105], [1, 0.0065]], 3.5, [[0, 0.0032], [1, 0.0012]], {"res": 14})
	var c := Vector3(0, 0.288, 0)
	for i in 5:   # a five pointed star, thick at the heart
		at(c, Basis(Z, TAU * i / 5.0), func():
			at(Vector3.ZERO, Basis(), func(): turn("glow_holy", 0.0, [[0.0098, 0.0], [0.0088, 0.006], [0.0, 0.034]], 4, Vector2(1.0, 0.62), true, HI)))
	ring("gold", c, Vector3(0.25, 1, 0.1), 0.0385, 0.0021, 5, 30)
	ring("gold", c, Vector3(1, 0.3, 0.25), 0.041, 0.0021, 5, 30)
	ring("silver", c, Vector3(0.3, 0.25, 1), 0.0435, 0.0024, 5, 30)
	turn("gold", 0.234, [[0.0058, 0], [0.0095, 0.004], [0.0068, 0.01], [0.0025, 0.014]], 10)
	for i in 4:
		var a := i * 2.0
		stud("glow_holy", c + Vector3(0.25, 1, 0.1).normalized().cross(X).rotated(Vector3(0.25, 1, 0.1).normalized(), a) * 0.0385, Y, 0.0036, 1.0, 6)
	grip("wire", -0.074, 0.054, 0.0126, "cloth_ivory", "gold", Vector2.ONE)
	turn("gold", 0.055, [[0.0125, 0], [0.0165, 0.005], [0.0125, 0.01], [0.015, 0.016], [0.0092, 0.021]], 14)
	turn("gold", -0.085, [[0.0, -0.03], [0.0035, -0.027], [0.0045, -0.022], [0.0135, -0.013], [0.0155, -0.003], [0.012, 0.007]], 14)
	runes("silver", 0.08, 0.23, 0.006, 0.02, true)
	return _wand_marks(c)
