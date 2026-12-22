extends "res://scripts/items/weapons/weapon_kit.gd"
## Bows and crossbows, one design per weapon. See weapon_kit.gd.
## They shoot along -Z with +Y up; a bow's belly and string are on +Z.


# --- bows ------------------------------------------------------------------------------

## Runs `f` for the upper limb and again, mirrored, for the lower one.
func _both_limbs(f: Callable) -> void:
	at(Vector3.ZERO, Basis(), f)
	at(Vector3.ZERO, Basis(X, -Y, Z), f)


## String and markers. The string is a part of its own ("#line"), because it is
## swapped for a moving one while the bow is drawn (BowString). `rest` is where a recurve's string lifts off its limb.
func _strung(half: float, tip: Vector3, rest: Vector3, key := "string", r := 0.0024) -> float:
	var flip := Vector3(1, -1, 1)
	var pts := PackedVector3Array([tip * flip, rest * flip, rest, tip])
	if rest == tip:
		pts = PackedVector3Array([tip * flip, tip])
	M.tube(b(key + "#line"), pts, M.radii_taper(pts.size(), r, r), 5, true, true)
	at(Vector3(0, 0, rest.z), Basis(), func():
		coil("leather_dark#line", -0.045, 0.045, r * 1.1, 14.0, r * 0.5, {"sides": 4, "res": 6}))
	mark("Tip", tip)
	mark("Muzzle", Vector3(0, 0.03, -0.03))
	mark("String", Vector3(0, 0, rest.z))
	return half


func _limb_runes(key: String, half: float) -> void:
	runes(key, 0.12, half * 0.72, 0.012, 0.026)
	rune_spot["mirror"] = true


## Whipping: a tight band of thread wound round a limb at p, square to d.
func _whip(key: String, p: Vector3, d: Vector3, r: float, n := 5, wr := 0.0017, sq := Vector2.ONE) -> void:
	at(p, along(d), func(): coil(key, -n * wr, n * wr, r, n, wr, {"sides": 4, "res": 9, "sq": sq}))


func hunters_shortbow() -> float:
	# One season's stave: a peeled branch with its knots, bark left in the
	# middle, sinew where it split, a rabbit's foot for luck.
	var half := 0.496
	var tip := Vector3(0, half, 0.13)
	_both_limbs(func():
		tb("yew", [Vector3(0, 0.0, -0.004), Vector3(0.003, 0.1, 0.004), Vector3(-0.005, 0.2, 0.012), Vector3(0.006, 0.3, 0.04), Vector3(-0.003, 0.4, 0.084), tip], [[0, 0.0185], [0.2, 0.0165], [0.7, 0.0115], [1, 0.0065]], {"sides": 8, "sq": Vector2(1.0, 0.85), "ref": X})
		ball("yew", Vector3(0.009, 0.215, 0.012), 0.0095, 7)
		ball("yew", Vector3(-0.007, 0.345, 0.055), 0.0075, 7)
		_whip("string", Vector3(0.0, 0.265, 0.026), Vector3(0, 1, 0.24), 0.0148, 7)
		_whip("string", Vector3(0, half - 0.035, 0.113), Vector3(0, 1, 0.45), 0.0088, 4)
		spike("yew", Vector3(0, half - 0.005, 0.127), Vector3(0, 1, 0.4), 0.032, 0.0066, 6))
	spike("yew", Vector3(0.012, 0.2, 0.01), Vector3(1, 0.8, 0), 0.026, 0.0048, 6)
	turn("bark", 0.066, [[0.018, 0], [0.0225, 0.004], [0.0212, 0.03], [0.0222, 0.055], [0.0176, 0.062]], 9, Vector2(1, 0.9), true)
	turn("bark", -0.128, [[0.0176, 0], [0.0222, 0.007], [0.0212, 0.03], [0.0225, 0.058], [0.018, 0.062]], 9, Vector2(1, 0.9), true)
	grip("cord", -0.062, 0.062, 0.0208, "leather", "leather_dark", Vector2(0.95, 1.1))
	tb("string", [Vector3(0.018, -0.13, 0), Vector3(0.028, -0.155, 0.004), Vector3(0.026, -0.18, 0.002)], 0.0013, {"sides": 4})
	loft("plain:cloth_ivory", [[-0.235, 0.026, 0.004, 0.003, 0.003], [-0.222, 0.026, 0.004, 0.0095, 0.0085], [-0.2, 0.027, 0.002, 0.0085, 0.008], [-0.184, 0.026, 0.002, 0.0055, 0.0055], [-0.178, 0.026, 0.002, 0.003, 0.003]], 8, 2.0, true)
	for i in 2:
		tb("string", [Vector3(-0.016, 0.126, 0.0), Vector3(-0.026, 0.1 - i * 0.01, 0.006 * i)], 0.0011, {"sides": 4})
		leaf("plain:cloth_brown" if i else "plain:cloth_ivory", Vector3(-0.026, 0.1 - i * 0.01, 0.006 * i), Vector3(-0.15 - 0.2 * i, -1, 0.1), Vector3(0.4, 0, 1), 0.07, 0.019, {"curl": 0.12, "fold": 0.12, "w": [[0, 0.25], [0.3, 1], [0.8, 0.8], [1, 0.05]]})
	_limb_runes("yew", half)
	return _strung(half, tip, tip)


func yew_longbow() -> float:
	# Pale sapwood back, red heartwood belly, horn nocks, a village's worth of
	# notches cut by the grip.
	var half := 0.744
	var tip := Vector3(0, half, 0.13)
	_both_limbs(func():
		var p := []
		var q := []
		for i in 9:
			var t := i / 8.0
			var c := Vector3(0, t * half, 0.13 * t * t - 0.004)
			p.append(c + Vector3(0, 0, 0.0035 * (1.0 - t * 0.6)))
			q.append(c - Vector3(0, 0, 0.0055 * (1.0 - t * 0.6)))
		tb("yew", p, [[0, 0.0185], [0.5, 0.0158], [1, 0.0068]], {"sides": 10, "steps": 3, "ref": X})
		tb("ash", q, [[0, 0.0172], [0.5, 0.0147], [1, 0.0062]], {"sides": 10, "steps": 3, "ref": X})
		for i in 3:
			var t := 0.3 + 0.22 * i
			_whip("cloth_crimson", Vector3(0, t * half, 0.13 * t * t - 0.004), Vector3(0, half, 0.26 * t), 0.0195 - 0.0055 * t, 4, 0.0016, Vector2(1, 1.12))
		at(tip - Vector3(0, 0.03, 0.01), along(Vector3(0, 1, 0.33)), func():
			turn("bone", 0.0, [[0.0072, -0.012], [0.0098, -0.006], [0.0085, 0.01], [0.0105, 0.022], [0.0068, 0.028], [0.0088, 0.035], [0.0045, 0.055], [0.0, 0.066]], 10)
			tb("bone", [Vector3(0, 0.045, 0), Vector3(0, 0.066, -0.006), Vector3(0, 0.07, -0.019)], [[0, 0.0055], [1, 0.001]], {"sides": 6})))
	grip("cord", -0.062, 0.062, 0.0215, "leather_dark", "leather", Vector2(0.92, 1.12))
	for y: float in [-0.066, 0.066]:
		turn("bronze", y, [[0.018, -0.006], [0.0222, -0.003], [0.0222, 0.003], [0.018, 0.006]], 12, Vector2(0.95, 1.12))
	both_x(func():
		plate_side("bone", shape([Vector3(-0.007, 0.075, 1), Vector3(0.007, 0.075, 1), Vector3(0.007, 0.1, 1), Vector2(0, 0.118), Vector3(-0.007, 0.1, 1)]), 0.0176, 0.0022)
		for i in 7:
			box("plain:dark", Vector3(0.0176, -0.085 - i * 0.0075, -0.001), Vector3(0.0012, 0.0016, 0.012 if i % 5 != 4 else 0.018), 0.0))
	_limb_runes("yew", half)
	return _strung(half, tip, tip)


## A thin plate lying on the +X side at distance x, drawn in the ZY plane.
func plate_side(key: String, outline: PackedVector2Array, x: float, ht: float, o := {}) -> void:
	at(Vector3(x, 0, 0), Basis(-Z, Y, X), func(): plate(key, outline, ht, o.merged({"bev": ht * 0.8})))


func steppe_recurve() -> float:
	# Horn on the belly, sinew on the back, stiff bone ears, lacquer bands and
	# a horsehair tassel.
	var half := 0.62
	var tip := Vector3(0, 0.6, 0.072)
	var rest := Vector3(0, 0.485, 0.142)
	_both_limbs(func():
		var p := [Vector3(0, 0.03, -0.002), Vector3(0, 0.09, -0.012), Vector3(0, 0.18, 0.004), Vector3(0, 0.3, 0.056), Vector3(0, 0.41, 0.114), Vector3(0, 0.485, 0.13)]
		var belly := []
		for q: Vector3 in p:
			belly.append(q + Vector3(0, 0, 0.0065))
		tb("darkwood", p, [[0, 0.0165], [0.35, 0.0205], [0.8, 0.0165], [1, 0.0115]], {"sides": 10, "sq": Vector2(1.0, 0.45), "ref": X})
		tb("plain:bone", belly, [[0, 0.012], [0.35, 0.0165], [0.8, 0.0135], [1, 0.009]], {"sides": 8, "sq": Vector2(1.0, 0.38), "ref": X})
		# The ear.
		plate_side("bone", shape([Vector3(-0.142, 0.462, 1), Vector2(-0.137, 0.51), Vector2(-0.106, 0.565), Vector2(-0.075, 0.622), Vector3(-0.052, 0.628, 1), Vector3(-0.062, 0.6, 1), Vector2(-0.083, 0.553), Vector2(-0.111, 0.5), Vector3(-0.119, 0.46, 1)]), 0.0, 0.0068, {"bev": 0.004})
		for k in 3:
			var y: float = [0.13, 0.3, 0.455][k]
			var z: float = [-0.01, 0.058, 0.128][k]
			var d: Vector3 = [Vector3(0, 1, 0.1), Vector3(0, 1, 0.5), Vector3(0, 1, 0.3)][k]
			at(Vector3(0, y, z), along(d), func():
				turn("plain:cloth_crimson", 0.0, [[0.018, -0.014], [0.0205, -0.012], [0.0205, 0.012], [0.018, 0.014]], 12, Vector2([0.96, 1.02, 0.74][k], [0.82, 0.72, 0.62][k]))
				for s: float in [-0.013, 0.013]:
					turn("gold", s, [[0.019, -0.0018], [0.0215, 0.0], [0.019, 0.0018]], 12, Vector2([0.96, 1.02, 0.74][k], [0.82, 0.72, 0.62][k])))
		# Gilded steppe flowers on the back of the limb.
		for i in 5:
			var a := (i - 2) * 0.55
			leaf("gold", Vector3(0, 0.2, 0.0015), Vector3(sin(a), cos(a), 0.32 * cos(a)), Vector3(0, 0.3, -1), 0.05 - 0.008 * absf(i - 2.0), 0.012, {"curl": -0.12, "fold": 0.1, "n": 4}))
	grip("wrap", -0.062, 0.062, 0.0205, "leather_red", "", Vector2(0.95, 1.1))
	for y: float in [-0.066, 0.066]:
		turn("gold", y, [[0.0175, -0.007], [0.022, -0.003], [0.022, 0.003], [0.0175, 0.007]], 12, Vector2(0.95, 1.05))
	at(Vector3(0, -0.606, 0.066), Basis(), func():
		tb("string", [Vector3(0, 0.0, 0), Vector3(0.006, -0.03, 0.004)], 0.0016, {"sides": 4})
		ball("gold", Vector3(0.006, -0.034, 0.004), 0.0062, 8)
		at(Vector3(0.006, -0.036, 0.004), Basis(), func(): turn("plain:cloth_crimson", 0.0, [[0.0095, -0.075], [0.0088, -0.03], [0.0062, -0.006], [0.0, 0.0]], 9)))
	_limb_runes("darkwood", half)
	return _strung(half, tip, rest)


func wyrmbone_bow() -> float:
	# Two ribs, knuckled and spurred, clutched in a gold claw round a live coal.
	var half := 0.62
	var tip := Vector3(0, 0.605, 0.078)
	var rest := Vector3(0, 0.5, 0.14)
	_both_limbs(func():
		tb("wyrmbone", [Vector3(0, 0.05, -0.002), Vector3(0, 0.12, -0.022), Vector3(0, 0.23, -0.004), Vector3(0, 0.36, 0.068), Vector3(0, 0.48, 0.126), Vector3(0, 0.555, 0.118), tip], [[0, 0.0195], [0.12, 0.0235], [0.3, 0.0172], [0.75, 0.0125], [1, 0.005]], {"sides": 10, "sq": Vector2(0.78, 1.0), "ref": X})
		for i in 7:   # spurs down the back, longest at the shoulder
			var t := i / 6.0
			var p := Vector3(0, lerpf(0.12, 0.46, t), kf([[0, -0.036], [0.3, -0.02], [0.7, 0.045], [1, 0.105]], t))
			spike("bone", p, Vector3(0, 0.75, -1), 0.05 * (1.0 - 0.6 * t), 0.0085 * (1.0 - 0.45 * t), 5)
		for i in 3:   # marrow glowing through the splits
			both_x(func():
				var y := 0.17 + i * 0.075
				var z := kf([[0, -0.018], [0.5, 0.012], [1, 0.05]], i / 2.0)
				tb("glow_dragon", [Vector3(0.0125, y - 0.02, z - 0.008), Vector3(0.0148 - 0.001 * i, y, z + 0.002), Vector3(0.0118, y + 0.022, z + 0.008)], [[0, 0.0004], [0.5, 0.003], [1, 0.0004]], {"sides": 5}))
		at(tip, along(Vector3(0, 1, -0.75)), func(): turn("gold", 0.0, [[0.0068, -0.032], [0.0095, -0.026], [0.0072, -0.012], [0.0088, -0.004], [0.004, 0.016], [0.0, 0.03]], 8))
		# Gold talons folding over the rib's root.
		for i in 4:
			var a := TAU * (i + 0.5) / 4.0
			var d := Vector3(cos(a) * 0.8, 0, sin(a))
			tb("gold", [d * 0.0185 + Y * 0.055, d * 0.029 + Vector3(0, 0.085, -0.008), d * 0.022 + Vector3(0, 0.125, -0.021)], [[0, 0.0078], [1, 0.0008]], {"sides": 6}))
	turn("gold", 0.0, [[0.0185, -0.068], [0.024, -0.06], [0.0195, -0.045], [0.0205, 0.0], [0.0195, 0.045], [0.024, 0.06], [0.0185, 0.068]], 14, Vector2(0.92, 1.1))
	for a: float in [0.0, PI]:
		coil("leather_dark", -0.042, 0.042, 0.021, 4.0, 0.0034, {"a": a, "sq": Vector2(0.92, 1.1), "res": 12})
	gem("dragon", Vector3(0, 0.077, -0.0275), Vector3(0, 0.25, -1), 0.0135, "gold")
	_limb_runes("wyrmbone", half)
	return _strung(half, tip, rest, "string", 0.0026)


func stormstring() -> float:
	# Limbs split like a struck tree, gold run into the wound, and the string
	# is the lightning.
	var half := 0.651
	var tip := Vector3(0, 0.636, 0.07)
	var rest := Vector3(0, 0.52, 0.138)
	_both_limbs(func():
		tb("darkwood", [Vector3(0, 0.04, -0.002), Vector3(0, 0.13, -0.026), Vector3(0, 0.26, 0.004), Vector3(0, 0.4, 0.08), Vector3(0, 0.51, 0.128), Vector3(0, 0.585, 0.112), tip], [[0, 0.0185], [0.15, 0.022], [0.7, 0.0135], [1, 0.0055]], {"sides": 7, "flat": true, "sq": Vector2(0.9, 1.0), "ref": X})
		# A second, thinner limb torn away in front of the first.
		tb("darkwood", [Vector3(0, 0.12, -0.034), Vector3(0, 0.22, -0.048), Vector3(0, 0.33, -0.02), Vector3(0, 0.42, 0.018), Vector3(0, 0.475, 0.022)], [[0, 0.0135], [1, 0.0012]], {"sides": 6, "flat": true, "ref": X})
		both_x(func():   # the gold bolt inlaid along each side
			plate_side("gold", shape([Vector3(0.03, 0.09, 1), Vector3(0.018, 0.165, 1), Vector3(0.03, 0.17, 1), Vector3(0.008, 0.25, 1), Vector3(0.018, 0.256, 1), Vector3(-0.045, 0.38, 1), Vector3(-0.012, 0.245, 1), Vector3(-0.003, 0.242, 1), Vector3(0.008, 0.172, 1), Vector3(0.002, 0.168, 1), Vector3(0.012, 0.09, 1)]), 0.0142, 0.0042))
		for i in 3:   # sparks jumping between the two limbs
			var y := 0.27 + i * 0.055
			var z0 := kf([[0, -0.034], [1, 0.002]], i / 2.0)
			var z1 := kf([[0, 0.002], [1, 0.062]], i / 2.0)
			tb("glow_storm", [Vector3(0, y, z0), Vector3(0.006, y + 0.012, lerpf(z0, z1, 0.35)), Vector3(-0.006, y - 0.004, lerpf(z0, z1, 0.65)), Vector3(0, y + 0.01, z1)], 0.0016, {"sides": 4, "steps": 1})
		# Thunderbird heads for nocks: brow, hooked beak, crest.
		at(tip, along(Vector3(0, 1, -0.7)), func():
			loft("gold", [[-0.034, 0, 0, 0.0065, 0.0075], [-0.014, 0, 0, 0.0095, 0.0115], [0.004, 0, 0, 0.0095, 0.0125], [0.018, 0, -0.003, 0.006, 0.0085], [0.034, 0, -0.01, 0.0025, 0.0035], [0.036, 0, -0.018, 0.0008, 0.0012]], 9)
			both_x(func(): ball("glow_storm", Vector3(0.0085, 0.006, -0.003), 0.0026, 6))
			for i in 3:
				leaf("gold", Vector3(0, -0.002 - i * 0.009, 0.01), Vector3(0, -0.25 - 0.3 * i, 1), X, 0.032 - 0.004 * i, 0.0095, {"curl": 0.0, "n": 3})))
	# The bolt itself: a straight core with crackle round it.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in 2:
		var pts := []
		for i in 24:
			var t := i / 23.0
			var w := 0.008 * sin(t * PI)
			pts.append(Vector3(rng.randf_range(-w, w), lerpf(-0.52, 0.52, t), 0.138 + rng.randf_range(-w, w)))
		tb("glow_storm#line", pts, 0.0011, {"sides": 4, "steps": 1})
	grip("wire", -0.06, 0.06, 0.0205, "cloth_midnight", "gold", Vector2(0.95, 1.1))
	for y: float in [-0.066, 0.066]:
		turn("gold", y, [[0.0175, -0.009], [0.0235, -0.004], [0.0235, 0.004], [0.0175, 0.009]], 8, Vector2(0.95, 1.05), true)
	gem("storm", Vector3(0, 0.094, -0.0325), Vector3(0, 0.2, -1), 0.0135, "gold")
	_limb_runes("darkwood", half)
	return _strung(half, tip, rest, "glow_storm", 0.0021)


func greywing() -> float:
	# Two grey wings, every feather silver, and the goose's own head at the
	# grip watching where you shoot.
	var half := 0.713
	var tip := Vector3(0, 0.697, 0.082)
	var rest := Vector3(0, 0.585, 0.142)
	_both_limbs(func():
		var spine := [Vector3(0, 0.05, -0.002), Vector3(0, 0.15, -0.02), Vector3(0, 0.29, 0.004), Vector3(0, 0.44, 0.08), Vector3(0, 0.57, 0.132), Vector3(0, 0.64, 0.12), tip]
		tb("yew", spine, [[0, 0.0185], [0.15, 0.0195], [0.7, 0.0128], [1, 0.0055]], {"sides": 10, "sq": Vector2(0.9, 1.0), "ref": X})
		var path := line(spine, 5)
		both_x(func():
			for r in 2:   # coverts over long primaries, swept to the tip
				for i in 9:
					var t := i / 8.0
					var k := int(lerpf(4 + r * 2, path.size() - 5, t))
					var d := (path[k + 1] - path[k]).normalized()
					var back := Vector3(0, d.z, -d.y)
					leaf("silver" if r == 0 else "steel", path[k] + Vector3(0.011 - 0.003 * t + 0.0016 * r, 0, 0) + back * (0.006 - 0.004 * r), d + back * (0.34 - 0.12 * r - 0.16 * t), Vector3(1, 0, 0), (0.135 if r == 0 else 0.07) * (1.0 - 0.32 * t), 0.024 if r == 0 else 0.019, {"curl": -0.03, "fold": 0.14, "n": 4, "rib": "silver", "w": [[0, 0.5], [0.4, 1], [0.85, 0.75], [1, 0.05]]}))
		at(tip, along(Vector3(0, 1, -0.55)), func(): turn("silver", 0.0, [[0.0065, -0.03], [0.009, -0.024], [0.007, -0.01], [0.0085, -0.002], [0.003, 0.02], [0.0, 0.034]], 9)))
	# Neck and head, leaning out over the arrow hand.
	tb("silver", [Vector3(0, 0.07, -0.012), Vector3(0, 0.105, -0.036), Vector3(0, 0.14, -0.046), Vector3(0, 0.165, -0.062)], [[0, 0.0145], [0.5, 0.0098], [1, 0.0105]], {"sides": 10})
	at(Vector3(0, 0.168, -0.06), along(Vector3(0, -0.12, -1)), func():
		loft("silver", [[-0.014, 0, 0, 0.004, 0.004], [-0.006, 0, 0, 0.0105, 0.0112], [0.008, 0, 0, 0.011, 0.0118], [0.02, 0, 0, 0.0078, 0.0078]], 10)
		loft("darksteel", [[0.018, 0, 0, 0.0078, 0.0076], [0.034, 0, 0, 0.0062, 0.0042], [0.05, 0, 0, 0.0056, 0.0026], [0.056, 0, 0, 0.001, 0.001]], 8)
		both_x(func(): stud("glow_frost", Vector3(0.0098, 0.008, -0.003), X, 0.0028, 0.7, 7)))
	grip("cord", -0.06, 0.06, 0.0208, "leather_dark", "cloth_ivory", Vector2(0.95, 1.1))
	for y: float in [-0.066, 0.066]:
		turn("silver", y, [[0.0175, -0.009], [0.023, -0.004], [0.023, 0.004], [0.0175, 0.009]], 14, Vector2(0.95, 1.05))
	gem("frost", Vector3(0, -0.092, -0.0185), Vector3(0, -0.2, -1), 0.0125, "silver")
	_limb_runes("yew", half)
	return _strung(half, tip, rest)


func briar_vigil() -> float:
	# Still growing: two canes plaited to a bow, thorns out, roses that open
	# when something steps into the meadow.
	var half := 0.694
	var tip := Vector3(0, 0.676, 0.078)
	var rest := Vector3(0, 0.565, 0.142)
	_both_limbs(func():
		var spine := line([Vector3(0, 0.03, -0.002), Vector3(0, 0.14, -0.024), Vector3(0, 0.28, 0.002), Vector3(0, 0.43, 0.08), Vector3(0, 0.55, 0.13), Vector3(0, 0.62, 0.118), tip], 4)
		var n := spine.size()
		for k in 3:
			var pts := []
			for i in n:
				var t := float(i) / (n - 1)
				var a := TAU * k / 3.0 + t * 11.0
				var q := 0.0098 * (1.0 - 0.75 * t)
				pts.append(spine[i] + Vector3(cos(a) * q, 0, sin(a) * q))
			tb("bark", pts, [[0, 0.0112], [0.7, 0.0068], [1, 0.0026]], {"sides": 7, "steps": 2})
		for i in 13:
			var t := 0.12 + 0.8 * i / 12.0
			var p := spine[int(t * (n - 1))]
			var a := i * 2.4
			var d := Vector3(cos(a), 0.4, sin(a))
			if i % 4 == 3:
				leaf("leaf", p + d * 0.012, d, Vector3(0.3, 0.6, 0.6), 0.05, 0.028, {"curl": 0.25})
				leaf("leaf", p + d * 0.012, d.rotated(Y, 1.1), Vector3(0.3, 0.6, 0.6), 0.038, 0.022, {"curl": 0.2})
			else:
				spike("bark", p + Vector3(cos(a), 0, sin(a)) * 0.0145 * (1.0 - 0.6 * t), d, 0.027 * (1.0 - 0.4 * t), 0.0042, 5)
		_rose(Vector3(0, 0.655, 0.066), Vector3(0, 0.6, -1), 0.03)
		tb("bark", [Vector3(0, 0.2, -0.02), Vector3(0.02, 0.24, -0.045), Vector3(0.012, 0.285, -0.055)], [[0, 0.0048], [1, 0.0022]], {"sides": 5})
		_rose(Vector3(0.012, 0.287, -0.057), Vector3(0.1, 0.6, -1), 0.022))
	grip("strap", -0.058, 0.058, 0.0212, "leather_dark", "cloth_green", Vector2(0.95, 1.1))
	for y: float in [-0.066, 0.066]:
		turn("gold", y, [[0.0185, -0.009], [0.0245, -0.004], [0.0245, 0.004], [0.0185, 0.009]], 14, Vector2(0.95, 1.05))
	for i in 5:   # a gold calyx holding the bud that never sleeps
		var a := TAU * i / 5.0
		leaf("gold", Vector3(0, 0.092, -0.028), Vector3(cos(a) * 0.8, sin(a) * 0.8, -0.7), Vector3(cos(a), sin(a), 0.4), 0.026, 0.0125, {"curl": 0.2, "n": 4})
	ball("glow_life", Vector3(0, 0.092, -0.038), 0.0115, 10, Vector3.ONE, HI)
	_limb_runes("bark", half)
	_strung(half, tip, rest, "plain:leaf", 0.0026)
	at(Vector3(0, 0, rest.z), Basis(), func():
		coil("glow_life#line", -0.5, 0.5, 0.0034, 14.0, 0.0008, {"sides": 3, "res": 8}))
	return half


func merrows_rope() -> float:
	# Two willow poles from the Empty Belfry, lashed along the back with the
	# rope of the bell: three red strands, combed out at the ends. A bell with
	# no tongue hangs from the lower tip. Reeds keep the string from singing.
	var half := 0.72
	var tip := Vector3(0, 0.7, 0.098)
	var rest := Vector3(0, 0.62, 0.128)
	_both_limbs(func():
		var p := [Vector3(0, 0.02, 0.0), Vector3(0, 0.12, -0.012), Vector3(0, 0.26, -0.002), Vector3(0, 0.42, 0.045), Vector3(0, 0.56, 0.104), Vector3(0, 0.65, 0.112), Vector3(0, 0.705, 0.086)]
		tb("ash", p, [[0, 0.0175], [0.3, 0.0185], [0.75, 0.0125], [0.95, 0.0085], [1, 0.0065]], {"sides": 10, "sq": Vector2(1.0, 0.62), "ref": X, "steps": 6})
		# The bell rope laid along the back.
		for k in 3:
			var strand := []
			for i in 34:
				var t := i / 33.0
				var q := line(p, 6)
				var f := t * 0.80 * (q.size() - 1)
				var j := int(f)
				var c: Vector3 = q[j].lerp(q[mini(j + 1, q.size() - 1)], f - j)
				var d: Vector3 = (q[mini(j + 1, q.size() - 1)] - q[j]).normalized()
				var side := d.cross(X).normalized()
				var a := t * 62.0 + k * TAU / 3.0
				strand.append(c + (side if side.z < 0.0 else -side) * 0.0165 + (X * cos(a) + side * sin(a)) * 0.0056)
			tb("plain:cloth_crimson", strand, [[0, 0.0052], [0.9, 0.0046], [1, 0.002]], {"sides": 5, "steps": 1, "col": [HI, MID, LOW][k]})
		# Frayed end.
		for i in 9:
			var a := i * TAU / 9.0
			tb("plain:cloth_crimson", [Vector3(0, 0.575, 0.094), Vector3(cos(a) * 0.012, 0.602, 0.090 + sin(a) * 0.010), Vector3(cos(a) * 0.026, 0.628, 0.076 + sin(a) * 0.020)], [[0, 0.0026], [1, 0.0005]], {"sides": 4})
		for y: float in [0.085, 0.2, 0.33, 0.46]:
			var z: float = {0.085: -0.013, 0.2: -0.013, 0.33: 0.012, 0.46: 0.056}[y]
			_whip("leaf", Vector3(0, y, z), Vector3(0, 1, 0.0 if y < 0.3 else 0.36), 0.0235, 6, 0.0021, Vector2(0.95, 1.0))
		_whip("string", Vector3(0, 0.572, 0.098), Vector3(0, 1, 0.3), 0.0155, 8, 0.0018)
		# Reeds under the string where it lies on the limb.
		for i in 4:
			leaf("plain:leaf", Vector3((i - 1.5) * 0.004, 0.585, 0.117), Vector3((i - 1.5) * 0.18, 1, 0.12), Z, 0.085 - 0.012 * absf(i - 1.5), 0.006, {"curl": 0.2, "n": 5}))
	grip("cord", -0.07, 0.07, 0.0215, "leaf", "string", Vector2(0.92, 1.1))
	for y: float in [-0.074, 0.074]:
		_whip("plain:cloth_crimson", Vector3(0, y, 0), Y, 0.0225, 4, 0.0028)
	# The bell.
	at(Vector3(0, -0.755, 0.075), Basis(X, 0.12), func():
		tb("string", [Vector3(0, 0.055, 0.004), Vector3(0.002, 0.03, 0), Vector3(0, 0.0, 0)], 0.0018, {"sides": 5})
		ring("bronze", Vector3(0, 0.0, 0), X, 0.0065, 0.0018, 5, 12)
		turn("bronze", -0.062, [[0.0255, 0.001], [0.0275, 0.0], [0.0295, 0.003], [0.0265, 0.012], [0.0205, 0.028], [0.0175, 0.042], [0.0145, 0.05], [0.006, 0.055], [0.0, 0.056]], 18)
		turn("dark", -0.0615, [[0.0, 0.03], [0.0165, 0.026], [0.0245, 0.002]], 14)
		for y: float in [0.013, 0.043]:
			ring("bronze", Vector3(0, -0.062 + y, 0), Y, 0.0262 if y < 0.02 else 0.0175, 0.0011, 5, 18))
	_limb_runes("ash", half)
	return _strung(half, tip, rest, "plain:cloth_crimson", 0.0026)


func _rose(p: Vector3, d: Vector3, r: float) -> void:
	at(p, along(d), func():
		for k in 3:
			var n: int = [5, 5, 4][k]
			for i in n:
				var a := TAU * (i + 0.5 * (k % 2)) / n + k * 0.3
				var o := Vector3(cos(a), 0, sin(a))
				var open: float = [1.1, 0.6, 0.2][k]
				leaf("plain:cloth_crimson", o * r * 0.12 + Y * r * 0.12 * k, o * open + Y, -o + Y * open, r * [1.25, 1.1, 0.95][k], r * [1.05, 0.9, 0.7][k], {"curl": -0.25, "fold": 0.45, "n": 4, "col": Color(1, 1, 1) * [1.0, 0.86, 0.7][k] + Color(0, 0, 0, 1), "w": [[0, 0.35], [0.6, 1], [0.88, 0.75], [1, 0.2]]})
		for i in 5:
			var a := TAU * i / 5.0
			leaf("leaf", Vector3.ZERO, Vector3(cos(a), 0.15, sin(a)), Y, r * 0.95, r * 0.34, {"curl": -0.2, "n": 4}))


# --- crossbows -----------------------------------------------------------------------------
# Built in their own space: local +X is where the bolt flies, +Y up, Z across.

## The parts every crossbow needs. o: wood, metal, trim, s (size), half (stock
## half width), prod (Callable drawing one +Z arm), end (where the string ties),
## stock (outline), bolt (head key), string key, stirrup (key or "").
func _crossbow(o: Dictionary, dress: Callable) -> float:
	var s := float(o.get("s", 1.0))
	at(Vector3.ZERO, Basis(-Z, Y, X), func():
		at(Vector3.ZERO, Basis().scaled(Vector3.ONE * s), func():
			var half := float(o.get("half", 0.0225))
			plate(o.wood, o.stock, half, {"bev": 0.007, "e": half * 0.62})
			# Bolt groove, nut and its socket.
			for z: float in [-0.0078, 0.0078]:
				box(o.get("track", "bone"), Vector3(0.24, 0.0712, z), Vector3(0.47, 0.0042, 0.0062), 0.001)
			at(Vector3(0.02, 0.069, 0), Basis(X, PI * 0.5), func(): turn(o.metal, 0.0, [[0.0145, -0.0135], [0.0155, -0.012], [0.0155, 0.012], [0.0145, 0.0135]], 12))
			box(o.trim, Vector3(0.02, 0.066, 0), Vector3(0.052, 0.012, 0.034), 0.003)
			both_z(o.prod)
			var e: Vector3 = o.end
			var nk: String = o.get("string", "string")
			tb(nk, [e, Vector3(0.012, 0.0765, 0.008)], 0.0031, {"sides": 5})
			tb(nk, [e * Vector3(1, 1, -1), Vector3(0.012, 0.0765, -0.008)], 0.0031, {"sides": 5})
			tb(nk, [Vector3(0.012, 0.0765, 0.009), Vector3(0.012, 0.0765, -0.009)], 0.0036, {"sides": 5})
			# The loaded bolt.
			tb("ash", [Vector3(0.016, 0.0815, 0), Vector3(0.485, 0.0815, 0)], 0.0048, {"sides": 7})
			for i in 3:
				at(Vector3(0.0, 0.0815, 0), Basis(X, TAU * i / 3.0 + PI * 0.5), func():
					plate("plain:" + str(o.get("fletch", "cloth_ivory")), shape([Vector3(0.04, 0.004, 1), Vector3(0.028, 0.0165, 1), Vector2(0.07, 0.0155), Vector3(0.11, 0.004, 1)], 3), 0.0008))
			at(Vector3(0.485, 0.0815, 0), Basis(Z, -PI * 0.5), func(): turn(o.get("bolt", o.metal), 0.0, [[0.0058, -0.022], [0.0068, -0.004], [0.0105, 0.004], [0.004, 0.03], [0.0, 0.05]], 4, Vector2.ONE, true, HI))
			dress.call()))
	grain = Z
	runes(o.wood, 0.06, 0.42 * s, 0.018, 0.028, false, Y)
	mark("Tip", Vector3(0, 0.08 * s, -0.48 * s - 0.06))
	mark("Muzzle", Vector3(0, 0.083 * s, -0.48 * s - 0.06))
	mark("OffGrip", Vector3(0, 0.0, -0.22 * s))
	return 0.84 * s


func _lever(key: String, pts: Array, r := 0.0052) -> void:
	tb(key, pts, [[0, r], [0.8, r * 0.9], [1, r * 1.25]], {"sides": 7, "sq": Vector2(1.5, 0.8), "ref": Z})


func _stirrup(key: String, w := 0.044, d := 0.075, r := 0.0058) -> void:
	tb(key, [Vector3(0.478, 0.034, w * 0.5), Vector3(0.505, 0.036, w), Vector3(0.505 + d * 0.8, 0.038, w * 0.9), Vector3(0.51 + d, 0.038, 0), Vector3(0.505 + d * 0.8, 0.038, -w * 0.9), Vector3(0.505, 0.036, -w), Vector3(0.478, 0.034, -w * 0.5)], r, {"sides": 7})


func light_crossbow() -> float:
	# A village smith's work: oak tiller with a carved hound's-foot butt, steel
	# prod tied on with cord, the maker's scratched tally on the cheek.
	return _crossbow({"wood": "oak", "metal": "steel", "trim": "iron", "end": Vector3(0.408, 0.062, 0.352),
		"stock": shape([Vector3(-0.355, 0.052, 1), Vector2(-0.25, 0.064), Vector3(-0.12, 0.069, 1), Vector3(0.5, 0.069, 1), Vector3(0.508, 0.05, 1), Vector2(0.49, 0.012), Vector2(0.4, 0.004), Vector2(0.2, 0.012), Vector2(0.03, 0.0), Vector2(-0.03, -0.02), Vector2(-0.085, -0.075), Vector3(-0.115, -0.082, 1), Vector2(-0.12, -0.03), Vector2(-0.2, -0.002), Vector2(-0.3, -0.026), Vector3(-0.362, -0.034, 1)], 4),
		"prod": func():
			tb("steel", [Vector3(0.476, 0.06, 0), Vector3(0.476, 0.06, 0.1), Vector3(0.458, 0.06, 0.22), Vector3(0.425, 0.06, 0.32), Vector3(0.404, 0.06, 0.36)], [[0, 0.0155], [0.7, 0.0112], [1, 0.0072]], {"sides": 8, "sq": Vector2(1.15, 0.5), "ref": Y})
			tb("steel", [Vector3(0.404, 0.06, 0.358), Vector3(0.414, 0.06, 0.372), Vector3(0.428, 0.06, 0.374)], [[0, 0.0068], [1, 0.002]], {"sides": 6})
			_whip("string", Vector3(0.408, 0.061, 0.352), Vector3(-0.4, 0, 1), 0.0086, 3, 0.0016)
			# Cord bridle over the prod and through the stock.
			for i in 3:
				tb("leather_dark", [Vector3(0.44 - i * 0.007, 0.03, 0.02), Vector3(0.462 - i * 0.004, 0.08, 0.026 + i * 0.006), Vector3(0.492 - i * 0.003, 0.074, 0.027 + i * 0.006), Vector3(0.49 - i * 0.004, 0.042, 0.027 + i * 0.006), Vector3(0.45 - i * 0.007, 0.03, 0.02)], 0.0036, {"sides": 5})},
		func():
			_stirrup("iron")
			_lever("iron", [Vector3(0.015, 0.02, 0), Vector3(-0.02, -0.018, 0), Vector3(-0.1, -0.026, 0), Vector3(-0.15, -0.048, 0)])
			both_z(func():
				plate_flat("iron", shape([Vector3(-0.02, 0.045, 1), Vector2(0.02, 0.05), Vector3(0.06, 0.045, 1), Vector3(0.05, 0.026, 1), Vector2(0.02, 0.022), Vector3(-0.012, 0.028, 1)]), 0.0225, 0.0016)
				for x: float in [0.0, 0.04]:
					stud("iron", Vector3(x, 0.037, 0.0238), Z, 0.0042, 0.7, 6)
				for i in 6:
					box("plain:dark", Vector3(-0.2 - i * 0.012, 0.034, 0.0226), Vector3(0.0016, 0.02, 0.0008), 0.0)
				box("plain:dark", Vector3(-0.212, 0.034, 0.0227), Vector3(0.06, 0.0016, 0.0008), 0.0)
				# A leaf carved forward of the hand.
				for i in 7:
					var a := (i - 3) * 0.32
					leaf("oak", Vector3(0.2, 0.034, 0.0218), Vector3(cos(a), sin(a) * 0.5, 0.02), Z, 0.085 - 0.012 * absf(i - 3.0), 0.013, {"curl": 0.0, "fold": 0.2, "n": 4}))
			# Carrying strap.
			tb("leather", [Vector3(-0.27, -0.016, 0), Vector3(-0.2, -0.09, 0.02), Vector3(0.0, -0.115, 0.03), Vector3(0.2, -0.075, 0.018), Vector3(0.36, 0.004, 0)], 0.0062, {"sides": 6, "sq": Vector2(1.7, 0.4), "ref": Z})
			for p: Vector3 in [Vector3(-0.27, -0.016, 0), Vector3(0.36, 0.004, 0)]:
				ring("iron", p, Z, 0.008, 0.0022, 5, 12))


## A thin plate on the +Z side at height z.
func plate_flat(key: String, outline: PackedVector2Array, z: float, ht: float, o := {}) -> void:
	at(Vector3(0, 0, z), Basis(), func(): plate(key, outline, ht, {"bev": ht * 0.8}.merged(o, true)))


## The square, deep stock of the big ones.
func _heavy_stock() -> PackedVector2Array:
	return shape([Vector3(-0.36, 0.062, 1), Vector2(-0.24, 0.05), Vector3(-0.13, 0.069, 1), Vector3(0.505, 0.069, 1), Vector3(0.515, 0.03, 1), Vector3(0.49, -0.004, 1), Vector2(0.3, 0.004), Vector2(0.1, 0.0), Vector2(0.0, -0.004), Vector2(-0.045, -0.04), Vector2(-0.075, -0.095), Vector3(-0.112, -0.098, 1), Vector2(-0.112, -0.04), Vector2(-0.18, -0.012), Vector2(-0.27, -0.036), Vector3(-0.365, -0.052, 1)], 4)


func arbalest() -> float:
	# A siege engine you can carry: three-leaf steel prod, windlass with its
	# ropes and pulleys, straps bolted right through.
	return _crossbow({"wood": "darkwood", "metal": "wallsteel", "trim": "iron", "track": "iron", "s": 1.15, "half": 0.0245, "fletch": "cloth_crimson", "stock": _heavy_stock(), "end": Vector3(0.4, 0.062, 0.348),
		"prod": func():
			for i in 3:   # laminated leaves, each shorter than the last
				var L := 1.0 - 0.27 * i
				tb("wallsteel", [Vector3(0.468 + i * 0.012, 0.06, 0), Vector3(0.464 + i * 0.012, 0.06, 0.12 * L), Vector3(0.44 + i * 0.0165, 0.06, 0.25 * L), Vector3(0.394 + i * 0.0255, 0.06, 0.362 * L)], [[0, 0.0195], [0.75, 0.0155], [1, 0.0095]], {"sides": 8, "sq": Vector2(1.05, 0.32), "ref": Y})
			for q: Array in [[0.464, 0.13, 0.032], [0.448, 0.22, 0.026]]:
				box("iron", Vector3(q[0] + 0.008, 0.06, q[1]), Vector3(q[2] + 0.012, 0.046, 0.016), 0.004)
				stud("iron", Vector3(q[0] + 0.008, 0.083, q[1]), Y, 0.0058, 0.8, 6)
			tb("wallsteel", [Vector3(0.394, 0.06, 0.358), Vector3(0.404, 0.06, 0.374), Vector3(0.422, 0.06, 0.377)], [[0, 0.0092], [1, 0.003]], {"sides": 6})
			_whip("string", Vector3(0.4, 0.061, 0.348), Vector3(-0.4, 0, 1), 0.0112, 3, 0.002)},
		func():
			_stirrup("iron", 0.05, 0.08, 0.0072)
			box("iron", Vector3(0.478, 0.036, 0), Vector3(0.05, 0.082, 0.066), 0.006)
			for z: float in [-0.02, 0.02]:
				stud("iron", Vector3(0.478, 0.077, z), Y, 0.0065, 0.8, 6)
			both_z(func():
				for x: float in [0.36, 0.14]:
					plate_flat("iron", shape([Vector3(x - 0.012, 0.071, 1), Vector3(x + 0.012, 0.071, 1), Vector3(x + 0.012, 0.0, 1), Vector3(x, -0.006, 1), Vector3(x - 0.012, 0.0, 1)]), 0.0245, 0.0026)
					stud("iron", Vector3(x, 0.052, 0.0268), Z, 0.0052, 0.8, 6)
					stud("iron", Vector3(x, 0.016, 0.0268), Z, 0.0052, 0.8, 6)
				plate_flat("iron", shape([Vector3(-0.03, 0.055, 1), Vector2(0.02, 0.062), Vector3(0.075, 0.055, 1), Vector3(0.062, 0.022, 1), Vector2(0.02, 0.012), Vector3(-0.02, 0.022, 1)]), 0.0245, 0.0022)
				stud("wallsteel", Vector3(0.02, 0.04, 0.0265), Z, 0.0088, 0.6, 6)
				# Windlass: pulley, two falls of rope, crank and handle.
				at(Vector3(-0.3, 0.012, 0.04), Basis(X, PI * 0.5), func():
					turn("iron", 0.0, [[0.022, -0.01], [0.022, -0.006], [0.0145, -0.004], [0.0145, 0.004], [0.022, 0.006], [0.022, 0.01]], 14)
					turn("bronze", 0.0, [[0.0, -0.05], [0.0072, -0.05], [0.0072, 0.022], [0.0, 0.022]], 10))
				coil_z("string", Vector3(-0.3, 0.012, 0.04), 0.0158, 3)
				tb("string", [Vector3(-0.3, 0.028, 0.042), Vector3(0.0, 0.074, 0.03)], 0.0026, {"sides": 5})
				tb("string", [Vector3(-0.3, -0.003, 0.038), Vector3(-0.1, 0.048, 0.034), Vector3(0.0, 0.066, 0.03)], 0.0026, {"sides": 5}))
			tb("iron", [Vector3(0.004, 0.074, 0.03), Vector3(0.022, 0.09, 0.014), Vector3(0.022, 0.09, -0.014), Vector3(0.004, 0.074, -0.03)], 0.0046, {"sides": 6})
			for z: float in [-1.0, 1.0]:
				tb("iron", [Vector3(-0.3, 0.012, z * 0.06), Vector3(-0.3 + 0.0, 0.012 + z * 0.058, z * 0.066)], 0.0062, {"sides": 6, "sq": Vector2(1.3, 0.7)})
				at(Vector3(-0.3, 0.012 + z * 0.058, z * 0.066), Basis(X, PI * 0.5 * z), func(): turn("oak", 0.0, [[0.0, -0.004], [0.0072, -0.002], [0.0098, 0.014], [0.0085, 0.03], [0.0105, 0.04], [0.0, 0.046]], 10))
			_lever("iron", [Vector3(0.015, 0.012, 0), Vector3(-0.03, -0.03, 0), Vector3(-0.13, -0.036, 0), Vector3(-0.21, -0.07, 0)], 0.0062))


## Rope wound round a drum lying across the stock.
func coil_z(key: String, p: Vector3, r: float, n: int) -> void:
	at(p, Basis(X, PI * 0.5), func(): coil(key, -0.0035, 0.0035, r, n, 0.0024, {"sides": 5, "res": 12}))


func gatewatch_arbalest() -> float:
	# One of three: a gilded gatehouse on the nose, portcullis under it, the
	# watch's lamp for a sight. Three stars on the plate, and the third is hers.
	return _crossbow({"wood": "darkwood", "metal": "darksteel", "trim": "gold", "track": "gold", "s": 1.15, "half": 0.0245, "fletch": "cloth_midnight", "stock": _heavy_stock(), "end": Vector3(0.4, 0.062, 0.35),
		"prod": func():
			tb("darksteel", [Vector3(0.474, 0.06, 0), Vector3(0.478, 0.06, 0.12), Vector3(0.452, 0.06, 0.25), Vector3(0.396, 0.06, 0.362)], [[0, 0.0215], [0.7, 0.0165], [1, 0.0098]], {"sides": 8, "sq": Vector2(1.1, 0.5), "ref": Y})
			tb("gold", [Vector3(0.492, 0.06, 0.05), Vector3(0.489, 0.06, 0.14), Vector3(0.461, 0.06, 0.25), Vector3(0.418, 0.06, 0.335)], [[0, 0.0052], [1, 0.0028]], {"sides": 6})
			for i in 5:   # merlons along the back of the bow
				var t := i / 4.0
				box("gold", Vector3(kf([[0, 0.496], [0.5, 0.483], [1, 0.45]], t), 0.06, 0.09 + 0.17 * t), Vector3(0.014, 0.022, 0.014), 0.002)
			tb("gold", [Vector3(0.397, 0.06, 0.352), Vector3(0.406, 0.06, 0.376), Vector3(0.43, 0.06, 0.386), Vector3(0.438, 0.06, 0.37)], [[0, 0.0112], [1, 0.0022]], {"sides": 7})
			_whip("string", Vector3(0.4, 0.061, 0.35), Vector3(-0.4, 0, 1), 0.0118, 3, 0.002)},
		func():
			# The gatehouse: two towers either side of the bolt, bars below.
			box("darksteel", Vector3(0.478, 0.033, 0), Vector3(0.05, 0.074, 0.07), 0.005)
			both_z(func():
				at(Vector3(0.488, 0.0, 0.03), Basis(), func():
					turn("gold", 0.0, [[0.0145, -0.012], [0.0175, -0.006], [0.0145, 0.004], [0.0138, 0.092], [0.0178, 0.1], [0.0178, 0.108]], 8, Vector2.ONE, true)
					for i in 4:
						var a := TAU * (i + 0.5) / 4.0
						box("gold", Vector3(cos(a) * 0.0125, 0.113, sin(a) * 0.0125), Vector3(0.0085, 0.012, 0.0085), 0.0)
					box("glow_relic", Vector3(0.0138, 0.07, 0), Vector3(0.002, 0.016, 0.0042), 0.0)))
			for i in 4:
				tb("gold", [Vector3(0.506, 0.06, -0.0135 + 0.009 * i), Vector3(0.506, -0.006, -0.0135 + 0.009 * i)], [[0, 0.0022], [0.8, 0.0022], [1, 0.0004]], {"sides": 5})
			for y: float in [0.045, 0.026, 0.008]:
				tb("gold", [Vector3(0.506, y, -0.018), Vector3(0.506, y, 0.018)], 0.0018, {"sides": 5})
			_stirrup("darksteel", 0.052, 0.082, 0.0068)
			both_z(func():
				plate_flat("gold", shape([Vector3(-0.04, 0.058, 1), Vector2(0.03, 0.064), Vector2(0.15, 0.055), Vector3(0.33, 0.056, 1), Vector3(0.345, 0.036, 1), Vector3(0.33, 0.016, 1), Vector2(0.15, 0.018), Vector2(0.03, 0.006), Vector3(-0.03, 0.016, 1)], 5), 0.0245, 0.0022, {"holes": [
					shape([Vector3(0.1, 0.037, 1), Vector2(0.16, 0.047), Vector2(0.24, 0.047), Vector3(0.31, 0.037, 1), Vector2(0.24, 0.026), Vector2(0.16, 0.026)])]})
				for i in 3:   # three stars, one set with the lamp's own light
					stud("gold" if i < 2 else "glow_relic", Vector3(0.155 + i * 0.05, 0.0365, 0.0248), Z, 0.0088, 0.45, 4)
				stud("darksteel", Vector3(0.02, 0.036, 0.0262), Z, 0.0098, 0.6, 6)
				both_y_scroll("gold"))
			# Lamp sight over the nut.
			tb("gold", [Vector3(-0.05, 0.066, 0), Vector3(-0.066, 0.1, 0), Vector3(-0.05, 0.128, 0)], [[0, 0.0068], [1, 0.0042]], {"sides": 7})
			ring("gold", Vector3(-0.05, 0.138, 0), X, 0.0155, 0.0032, 6, 20)
			stud("glow_relic", Vector3(-0.05, 0.1225, 0), Y, 0.0042, 1.4, 6)
			_lever("gold", [Vector3(0.015, 0.012, 0), Vector3(-0.03, -0.03, 0), Vector3(-0.13, -0.036, 0), Vector3(-0.2, -0.066, 0), Vector3(-0.222, -0.05, 0)], 0.0058)
			plate("gold", shape([Vector3(-0.352, 0.066, 1), Vector3(-0.372, 0.066, 1), Vector2(-0.378, 0.0), Vector3(-0.374, -0.056, 1), Vector3(-0.354, -0.056, 1)]), 0.026, {"bev": 0.004}))


## Scrollwork on the butt of a stock.
func both_y_scroll(key: String) -> void:
	for s: float in [1.0, -1.0]:
		tb(key, [Vector3(-0.14, 0.012, 0.0235), Vector3(-0.2, 0.012 + s * 0.02, 0.0235), Vector3(-0.27, 0.01 + s * 0.026, 0.0235), Vector3(-0.31, 0.008 + s * 0.008, 0.0235), Vector3(-0.28, 0.008 + s * 0.004, 0.0235)], [[0, 0.004], [1, 0.0014]], {"sides": 5})


func dragonmaw() -> float:
	# The jaw is the bow. The bolt goes out between its teeth.
	return _crossbow({"wood": "darkwood", "metal": "darksteel", "trim": "gold", "track": "gold", "s": 1.15, "half": 0.0245, "fletch": "cloth_crimson", "bolt": "glow_dragon", "stock": _heavy_stock(), "end": Vector3(0.398, 0.062, 0.35),
		"prod": func():
			# Half a mandible: thick at the hinge, teeth forward, hooked end.
			tb("wyrmbone", [Vector3(0.45, 0.052, 0.0), Vector3(0.472, 0.052, 0.07), Vector3(0.476, 0.056, 0.16), Vector3(0.448, 0.06, 0.27), Vector3(0.396, 0.062, 0.362)], [[0, 0.0235], [0.25, 0.0265], [0.7, 0.0172], [1, 0.0095]], {"sides": 10, "sq": Vector2(1.15, 0.72), "ref": Y})
			for i in 8:
				var t := i / 7.0
				var p := Vector3(kf([[0, 0.486], [0.4, 0.488], [1, 0.422]], t), 0.064, 0.07 + 0.25 * t)
				spike("bone", p, Vector3(1.0 - 0.1 * t, 0.42, 0.12 + 0.35 * t), (0.05 if i % 3 == 1 else 0.032) * (1.0 - 0.3 * t), 0.0068, 5)
			tb("gold", [Vector3(0.397, 0.062, 0.348), Vector3(0.404, 0.064, 0.38), Vector3(0.432, 0.07, 0.4), Vector3(0.452, 0.076, 0.386)], [[0, 0.0125], [0.4, 0.0085], [1, 0.001]], {"sides": 8})
			for q: Array in [[0.476, 0.105, 0.03], [0.457, 0.235, 0.0215]]:
				at(Vector3(q[0], 0.056, q[1]), along(Vector3(-0.18 if q[1] > 0.2 else 0.0, 0, 1)), func(): turn("gold", 0.0, [[q[2] * 0.92, -0.007], [q[2], -0.004], [q[2], 0.004], [q[2] * 0.92, 0.007]], 12, Vector2(0.85, 1.05)))
			_whip("leather_dark", Vector3(0.401, 0.062, 0.348), Vector3(-0.4, 0, 1), 0.0122, 3, 0.002)},
		func():
			wyrm_head(Vector3(0.335, 0.113, 0), Basis(-Y, X, Z), 0.235, {"bone": "darksteel", "horn": "gold", "teeth": "bone", "eye": "dragon", "open": 0.34})
			ball("glow_dragon", Vector3(0.41, 0.074, 0), 0.0165, 9, Vector3.ONE, HI)
			both_z(func():
				# Scales lapped down the stock.
				for r in 2:
					for i in 11 - r:
						leaf("scale_red" if (i + r) % 3 else "gold", Vector3(0.355 - i * 0.03 - r * 0.015, 0.05 - r * 0.021, 0.0235 + 0.002 * r), Vector3(-1, -0.12, 0.12), Z, 0.044, 0.029, {"curl": 0.0, "fold": 0.0, "n": 4, "rib": "gold", "w": [[0, 0.7], [0.45, 1], [0.8, 0.65], [1, 0.05]]})
				gem("dragon", Vector3(-0.245, 0.008, 0.0255), Z, 0.0125, "gold")
				both_y_scroll("gold"))
			_lever("gold", [Vector3(0.015, 0.012, 0), Vector3(-0.03, -0.03, 0), Vector3(-0.13, -0.034, 0), Vector3(-0.21, -0.075, 0), Vector3(-0.235, -0.115, 0)], 0.0062)
			plate("gold", shape([Vector3(-0.35, 0.066, 1), Vector2(-0.385, 0.075), Vector2(-0.378, 0.0), Vector2(-0.39, -0.07), Vector3(-0.35, -0.058, 1)]), 0.026, {"bev": 0.005}))
