extends "res://scripts/items/weapons/weapon_kit.gd"
## Shields, one design each. See weapon_kit.gd.
## The hand is at the origin and the face looks along -Z. Faces are drawn in
## their own space, where +Z points at the enemy, X is across and Y is up.

const FACE_Z := -0.06


## Runs `f` in the face's own space, then adds the straps and the marker.
func _shield(size: float, f: Callable, arm := true) -> float:
	at(Vector3(0, 0, FACE_Z), Basis(Y, PI), f)
	# Hand grip, and a padded strap for the forearm.
	tb("leather_dark", [Vector3(0, -0.075, FACE_Z + 0.014), Vector3(0, -0.055, -0.006), Vector3(0, 0, 0.002), Vector3(0, 0.055, -0.006), Vector3(0, 0.075, FACE_Z + 0.014)], [[0, 0.0095], [0.5, 0.0145], [1, 0.0095]], {"sides": 8})
	coil("leather", -0.04, 0.04, 0.0152, 8.0, 0.0026, {"sides": 4})
	for s: float in [-1.0, 1.0]:
		stud("iron", Vector3(0, s * 0.078, FACE_Z + 0.012), Z, 0.0095, 0.6, 8)
	if arm:
		for y: float in [0.135, 0.165]:
			tb("leather", [Vector3(-0.062, y, FACE_Z + 0.01), Vector3(-0.05, y, -0.006), Vector3(0, y, 0.014), Vector3(0.05, y, -0.006), Vector3(0.062, y, FACE_Z + 0.01)], 0.0078, {"sides": 6, "sq": Vector2(1.7, 0.35), "ref": Y})
			for s: float in [-1.0, 1.0]:
				stud("iron", Vector3(s * 0.064, y, FACE_Z + 0.012), Z, 0.0062, 0.6, 6)
	mark("Tip", Vector3(0, 0, FACE_Z - 0.05))
	return size


# --- curved faces ----------------------------------------------------------------------------

## A curved board: outline filled out over the surface z = bulge(point), th thick.
func shell(key: String, outline: PackedVector2Array, bulge: Callable, th: float, back := "", rings := 7) -> void:
	var c := Vector2.ZERO
	for p in outline:
		c += p
	c /= outline.size()
	var n := outline.size()
	var v := func(k: int, i: int) -> Vector3:
		var p := c + (outline[i % n] - c) * (float(k) / rings)
		return Vector3(p.x, p.y, bulge.call(p))
	var drop := Vector3(0, 0, th)
	for k in rings:
		for i in n:
			var q := [v.call(k, i), v.call(k, i + 1), v.call(k + 1, i + 1), v.call(k + 1, i)]
			b(key).quad(q[0], q[1], q[2], q[3], Z, MID)
			b(back if back != "" else key).quad(q[0] - drop, q[1] - drop, q[2] - drop, q[3] - drop, -Z, LOW)
	for i in n:
		var a: Vector3 = v.call(rings, i)
		var d: Vector3 = v.call(rings, i + 1)
		b(key).quad(a, d, d - drop, a - drop, Vector3((a.x + d.x) * 0.5 - c.x, (a.y + d.y) * 0.5 - c.y, 0), LOW)


## A flat cut-out draped over the face, standing `lift` proud of it.
func emboss(key: String, outline: PackedVector2Array, bulge: Callable, lift: float, o := {}) -> void:
	var step := float(o.get("step", 0.035))
	var pts := PackedVector2Array()
	for i in outline.size():
		var a := outline[i]
		var d := outline[(i + 1) % outline.size()]
		var m := maxi(1, int(ceil(a.distance_to(d) / step)))
		for k in m:
			pts.append(a.lerp(d, float(k) / m))
	pts = _oriented(pts, true)
	var tris := Geometry2D.triangulate_polygon(pts)
	if tris.is_empty():
		push_warning("weapon emboss: outline crosses itself")
	var tone: Color = o.get("col", MID)
	var on := func(p: Vector2, up: float) -> Vector3: return Vector3(p.x, p.y, float(bulge.call(p)) + up)
	var bb := b(key)
	for k in range(0, tris.size(), 3):
		_drape(bb, pts[tris[k]], pts[tris[k + 1]], pts[tris[k + 2]], on, lift, int(o.get("fine", 1)), tone)
	for i in pts.size():
		var a := pts[i]
		var d := pts[(i + 1) % pts.size()]
		var e := (d - a).normalized()
		bb.quad(on.call(a, lift), on.call(d, lift), on.call(d, -0.001), on.call(a, -0.001), Vector3(e.y, -e.x, 0), HI)


func _drape(bb: ItemMeshes.Buf, a: Vector2, c: Vector2, d: Vector2, on: Callable, lift: float, fine: int, tone: Color) -> void:
	if fine <= 0:
		bb.tri(on.call(a, lift), on.call(c, lift), on.call(d, lift), Z, tone, tone, tone)
		return
	var ac := (a + c) * 0.5
	var cd := (c + d) * 0.5
	var da := (d + a) * 0.5
	for t: Array in [[a, ac, da], [ac, c, cd], [da, cd, d], [ac, cd, da]]:
		_drape(bb, t[0], t[1], t[2], on, lift, fine - 1, tone)


## A rounded rim along the outline.
func rim(key: String, outline: PackedVector2Array, bulge: Callable, r: float, th: float, scale := 1.0) -> void:
	# Start and end halfway along an edge, so the join never falls on a corner.
	var walk := PackedVector2Array([(outline[0] + outline[1]) * 0.5])
	for i in outline.size():
		walk.append(outline[(i + 1) % outline.size()])
	walk.append(walk[0])
	var pts := PackedVector3Array()
	for q in walk:
		var p := q * scale
		pts.append(Vector3(p.x, p.y, float(bulge.call(p)) - th * 0.5))
	M.tube(b(key), pts, M.radii_taper(pts.size(), r, r), 7, true, false, MID, Vector2.ONE, Z)


## Studs evenly round the outline, pulled in to `scale`.
func studs(key: String, outline: PackedVector2Array, bulge: Callable, n: int, r: float, scale := 0.93) -> void:
	var total := 0.0
	for i in outline.size():
		total += outline[i].distance_to(outline[(i + 1) % outline.size()])
	var walk := 0.0
	var next := 0.0
	for i in outline.size():
		var a := outline[i]
		var d := outline[(i + 1) % outline.size()]
		var l := a.distance_to(d)
		while next < walk + l - 1e-5:
			var p := a.lerp(d, (next - walk) / l) * scale
			stud(key, Vector3(p.x, p.y, bulge.call(p)), Vector3(p.x, p.y, 0.6).normalized() * 0.4 + Z, r, 0.75, 7)
			next += total / n
		walk += l


## Turned work facing the enemy, centred at p.
func dome(key: String, p: Vector3, prof: Array, sides := 20) -> void:
	at(p, Basis(X, PI * 0.5), func(): turn(key, 0.0, prof, sides))


static func cut(a: PackedVector2Array, d: PackedVector2Array) -> Array:
	return Geometry2D.intersect_polygons(a, d)


static func star(c: Vector2, r: float, points: int, inner := 0.38, turned := PI * 0.5) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in points * 2:
		var a := turned + PI * i / points
		out.append(c + Vector2(cos(a), sin(a)) * (r if i % 2 == 0 else r * inner))
	return out


# --- the shields ---------------------------------------------------------------------------------

func buckler() -> float:
	# Beaten iron with a fluted face, a spiked boss, and the dents to show for it.
	return _shield(0.17, func():
		dome("iron", Vector3.ZERO, [[0.0, -0.008], [0.162, -0.01], [0.17, -0.006], [0.172, 0.002], [0.166, 0.007], [0.158, 0.004], [0.15, 0.003], [0.118, 0.014], [0.112, 0.02], [0.105, 0.016], [0.07, 0.024], [0.0, 0.03]], 32)
		orn("iron", "hammer", {"scale": 60.0})
		for i in 12:   # flutes swirling off the boss
			var a := TAU * i / 12.0
			var pts := []
			for k in 5:
				var t := k / 4.0
				var q := lerpf(0.066, 0.146, t)
				pts.append(Vector3(cos(a + t * 0.55) * q, sin(a + t * 0.55) * q, lerpf(0.0245, 0.0045, t)))
			tb("steel", pts, [[0, 0.0032], [0.5, 0.0052], [1, 0.0012]], {"sides": 5, "steps": 3, "sq": Vector2(1, 0.7)})
			if i % 2 == 0:
				stud("bronze", Vector3(cos(a) * 0.159, sin(a) * 0.159, 0.0045), Z, 0.0062, 0.8, 7)
		dome("steel", Vector3(0, 0, 0.02), [[0.063, 0.0], [0.065, 0.006], [0.056, 0.01], [0.05, 0.012], [0.044, 0.034], [0.026, 0.048], [0.016, 0.05], [0.014, 0.056], [0.0, 0.098]], 18)
		for i in 6:
			var a := TAU * (i + 0.5) / 6.0
			stud("bronze", Vector3(cos(a) * 0.0585, sin(a) * 0.0585, 0.0285), Z, 0.0045, 0.8, 6), false)


func painted_roundshield() -> float:
	# Seven planks that never quite matched, half a raven left of the paint,
	# an axe cut nobody filled, a rawhide edge sewn on.
	return _shield(0.36, func():
		var r := 0.36
		var bulge := func(p: Vector2) -> float: return 0.034 * (1.0 - p.length_squared() / (r * r))
		var rimmed := circle(Vector2.ZERO, r, 48)
		shell("darkwood", circle(Vector2.ZERO, r * 0.985, 40), bulge, 0.012, "oak", 5)
		var edges := [-0.36, -0.268, -0.158, -0.052, 0.046, 0.15, 0.262, 0.36]
		var bites := [   # where the paint is gone: scrapes, and the axe cut
			shape([Vector2(-0.38, 0.02), Vector2(-0.2, 0.06), Vector2(-0.13, 0.12), Vector2(-0.24, 0.16), Vector2(-0.38, 0.12)], 4),
			shape([Vector2(0.1, -0.4), Vector2(0.14, -0.26), Vector2(0.22, -0.2), Vector2(0.24, -0.3), Vector2(0.2, -0.4)], 4),
			shape([Vector2(0.4, 0.06), Vector2(0.28, 0.1), Vector2(0.21, 0.07), Vector2(0.3, 0.0), Vector2(0.4, -0.02)], 4)]
		for i in 7:
			var strip := PackedVector2Array([Vector2(edges[i] + 0.0022, -0.4), Vector2(edges[i + 1] - 0.0022, -0.4), Vector2(edges[i + 1] - 0.0022, 0.4), Vector2(edges[i] + 0.0022, 0.4)])
			for poly: PackedVector2Array in cut(strip, circle(Vector2.ZERO, r * 0.975, 48)):
				var lift := 0.0045 + 0.0016 * (i * 5 % 3)
				emboss("oak" if i % 3 else "ash", poly, bulge, lift, {"col": Color(1, 1, 1) * (0.72 + 0.09 * (i * 2 % 4)) + Color(0, 0, 0, 1)})
				# Quartered in crimson and ivory, one plank at a time.
				for q in 4:
					var sx := 0.5 if q in [0, 3] else -0.5
					var sy := 0.5 if q < 2 else -0.5
					var quad := PackedVector2Array([Vector2(0.004 * signf(sx), 0.004 * signf(sy)), Vector2(sx, 0.004 * signf(sy)), Vector2(sx, sy), Vector2(0.004 * signf(sx), sy)])
					var left: Array = []
					for piece in cut(poly, quad):
						for inside in cut(piece, circle(Vector2.ZERO, r * 0.915, 48)):
							left.append(inside)
					for bite in bites:
						var after: Array = []
						for piece in left:
							after.append_array(Geometry2D.clip_polygons(piece, bite))
						left = after
					for piece: PackedVector2Array in left:
						if piece.size() > 2:
							emboss("plain:cloth_crimson" if q % 2 == 0 else "plain:cloth_ivory", piece, bulge, lift + 0.0009, {"fine": 0})
		# A raven, painted black, flying round the boss.
		var bird := shape([Vector3(0.09, 0.205, 1), Vector2(0.055, 0.222), Vector2(0.018, 0.212), Vector2(-0.03, 0.262), Vector3(-0.11, 0.3, 1), Vector2(-0.092, 0.262), Vector3(-0.1, 0.252, 1), Vector2(-0.075, 0.232), Vector3(-0.082, 0.22, 1), Vector2(-0.055, 0.198), Vector2(-0.095, 0.17), Vector3(-0.152, 0.158, 1), Vector2(-0.09, 0.148), Vector2(-0.03, 0.156), Vector2(0.02, 0.14), Vector3(0.04, 0.128, 1), Vector2(0.05, 0.16), Vector2(0.045, 0.188)], 4)
		emboss("plain:dark", bird, bulge, 0.0098, {"fine": 0})
		for k in 2:   # the axe cut
			box("plain:dark", Vector3(0.2, -0.115 + k * 0.004, bulge.call(Vector2(0.2, -0.115)) + 0.0075), Vector3(0.1 - 0.03 * k, 0.0035, 0.0045), 0.0)
		rim("leather", rimmed, bulge, 0.0125, 0.004)
		for i in 30:
			var a := TAU * i / 30.0
			var d := Vector3(cos(a), sin(a), 0)
			tb("string", [d * (r - 0.026) + Z * 0.012, d * (r - 0.004) + Z * 0.0145, d * (r + 0.012) + Z * -0.002], 0.0019, {"sides": 4, "steps": 3})
		for i in 6:
			var a := TAU * (i + 0.5) / 6.0
			stud("iron", Vector3(cos(a) * 0.105, sin(a) * 0.105, 0.036), Z, 0.0085, 0.7, 7)
		dome("iron", Vector3(0, 0, 0.034), [[0.116, 0.0], [0.117, 0.007], [0.1, 0.0085], [0.077, 0.0095], [0.071, 0.014], [0.068, 0.036], [0.048, 0.06], [0.018, 0.071], [0.014, 0.078], [0.0, 0.082]], 22)
		orn("iron", "hammer", {"scale": 55.0}))


static func _heater(half_w: float, top_h: float, bottom_h: float) -> PackedVector2Array:
	return shape([Vector3(-half_w, top_h, 1), Vector2(0.0, top_h + 0.022), Vector3(half_w, top_h, 1), Vector2(half_w * 0.985, top_h * 0.2), Vector2(half_w * 0.78, -bottom_h * 0.42), Vector3(0, -bottom_h, 1), Vector2(-half_w * 0.78, -bottom_h * 0.42), Vector2(-half_w * 0.985, top_h * 0.2)], 7)


func heater_shield() -> float:
	# Night over day: a silver moon and three stars above an ivory chevron.
	return _shield(0.36, func():
		var outl := _heater(0.28, 0.24, 0.36)
		var bulge := func(p: Vector2) -> float: return 0.055 * (1.0 - pow(p.x / 0.28, 2.0))
		shell("plain:cloth_midnight", outl, bulge, 0.013, "oak")
		var inner := PackedVector2Array()
		for p in outl:
			inner.append(p * 0.93)
		var chev := PackedVector2Array([Vector2(-0.4, -0.2), Vector2(0, 0.025), Vector2(0.4, -0.2), Vector2(0.4, -0.295), Vector2(0, -0.07), Vector2(-0.4, -0.295)])
		for piece: PackedVector2Array in cut(chev, inner):
			emboss("plain:cloth_ivory", piece, bulge, 0.0035)
		for e: Array in [[0.034, 0.022], [-0.079, -0.091]]:   # piped edges
			var line2 := PackedVector2Array([Vector2(-0.4, e[0] - 0.225), Vector2(0, e[0]), Vector2(0.4, e[0] - 0.225), Vector2(0.4, e[1] - 0.225), Vector2(0, e[1]), Vector2(-0.4, e[1] - 0.225)])
			for piece: PackedVector2Array in cut(line2, inner):
				emboss("bronze", piece, bulge, 0.005)
		var moon := PackedVector2Array()
		for i in 21:
			var a := lerpf(0.55, TAU - 0.55, i / 20.0)
			moon.append(Vector2(0.01 + cos(a) * 0.062, 0.135 + sin(a) * 0.062))
		for i in range(1, 20):
			var a := lerpf(TAU - 0.85, 0.85, i / 20.0)
			moon.append(Vector2(0.026 + cos(a) * 0.0485, 0.135 + sin(a) * 0.0485))
		emboss("silver", moon, bulge, 0.007)
		for c: Vector2 in [Vector2(-0.165, 0.145), Vector2(0.165, 0.145), Vector2(0.0, -0.185)]:
			emboss("silver", star(c, 0.043, 4, 0.26), bulge, 0.006)
			emboss("silver", star(c, 0.026, 4, 0.3, PI * 0.25), bulge, 0.005)
		rim("steel", outl, bulge, 0.0135, 0.012)
		rim("steel", outl, bulge, 0.0032, -0.006, 0.925)
		studs("bronze", outl, bulge, 22, 0.0068, 0.957)
		for q: Array in [[Vector2(-0.1, 0.03), 0.5, 0.11], [Vector2(0.12, -0.05), -0.7, 0.08], [Vector2(0.17, 0.06), 0.9, 0.06]]:   # sword scars
			var c: Vector2 = q[0]
			var d := Vector2(cos(q[1]), sin(q[1]))
			var sl := PackedVector2Array([c - d * q[2] * 0.5, c + d.orthogonal() * 0.0024, c + d * q[2] * 0.5, c - d.orthogonal() * 0.0024])
			emboss("ash", sl, bulge, 0.0045, {"fine": 0}))


func wardens_kite_shield() -> float:
	# The wardens' crimson tower on blued steel, gate shut, lamp lit, over the
	# long gold spine that turns a lance.
	return _shield(0.6, func():
		var outl := shape([Vector3(-0.25, 0.235, 1), Vector2(-0.14, 0.292), Vector2(0.0, 0.312), Vector2(0.14, 0.292), Vector3(0.25, 0.235, 1), Vector2(0.246, 0.05), Vector2(0.185, -0.23), Vector2(0.09, -0.47), Vector3(0, -0.62, 1), Vector2(-0.09, -0.47), Vector2(-0.185, -0.23), Vector2(-0.246, 0.05)], 6)
		var bulge := func(p: Vector2) -> float: return 0.056 * (1.0 - pow(absf(p.x) / 0.25, 1.7)) - 0.012 * p.y * p.y
		shell("wallsteel", outl, bulge, 0.011, "darkwood")
		orn("wallsteel", "hammer", {"scale": 34.0})
		# Ivory field, so the tower reads from across a valley.
		var field := PackedVector2Array()
		for p in outl:
			field.append(Vector2(p.x * 0.8, (p.y + 0.09) * 0.84 - 0.09))
		emboss("plain:cloth_ivory", field, bulge, 0.0045, {"step": 0.03, "fine": 2})
		rim("gold", field, bulge, 0.0052, -0.008)
		var t := PackedVector2Array()
		for p: Vector2 in [Vector2(0.092, -0.2), Vector2(0.092, -0.165), Vector2(0.074, -0.15), Vector2(0.066, 0.075), Vector2(0.088, 0.095), Vector2(0.088, 0.155), Vector2(0.056, 0.155), Vector2(0.056, 0.128), Vector2(0.026, 0.128), Vector2(0.026, 0.155), Vector2(-0.026, 0.155), Vector2(-0.026, 0.128), Vector2(-0.056, 0.128), Vector2(-0.056, 0.155), Vector2(-0.088, 0.155), Vector2(-0.088, 0.095), Vector2(-0.066, 0.075), Vector2(-0.074, -0.15), Vector2(-0.092, -0.165), Vector2(-0.092, -0.2)]:
			t.append(p)
		emboss("plain:cloth_crimson", t, bulge, 0.0105, {"step": 0.025})
		emboss("gold", PackedVector2Array([Vector2(-0.072, 0.074), Vector2(0.072, 0.074), Vector2(0.07, 0.062), Vector2(-0.07, 0.062)]), bulge, 0.0125, {"fine": 0, "step": 0.02})
		# Gate with its bars, and a lit window.
		var gate := shape([Vector3(-0.034, -0.198, 1), Vector3(0.034, -0.198, 1), Vector3(0.034, -0.12, 1), Vector2(0.0, -0.078), Vector3(-0.034, -0.12, 1)], 5)
		emboss("plain:dark", gate, bulge, 0.0112, {"fine": 0, "step": 0.02})
		for i in 3:
			var x := -0.018 + i * 0.018
			tb("gold", [Vector3(x, -0.196, bulge.call(Vector2(x, 0)) + 0.012), Vector3(x, -0.095 - 0.012 * absf(i - 1.0), bulge.call(Vector2(x, 0)) + 0.012)], 0.0024, {"sides": 5})
		for y: float in [-0.17, -0.14]:
			tb("gold", [Vector3(-0.032, y, bulge.call(Vector2(0.032, y)) + 0.0125), Vector3(0, y, bulge.call(Vector2(0, y)) + 0.0135), Vector3(0.032, y, bulge.call(Vector2(0.032, y)) + 0.0125)], 0.002, {"sides": 5})
		emboss("gold", shape([Vector3(-0.017, -0.012, 1), Vector3(0.017, -0.012, 1), Vector3(0.017, 0.022, 1), Vector2(0, 0.042), Vector3(-0.017, 0.022, 1)], 4), bulge, 0.013, {"fine": 0, "step": 0.02})
		emboss("glow_holy", shape([Vector3(-0.0105, -0.006, 1), Vector3(0.0105, -0.006, 1), Vector3(0.0105, 0.019, 1), Vector2(0, 0.033), Vector3(-0.0105, 0.019, 1)], 4), bulge, 0.0142, {"fine": 0, "step": 0.02})
		# Spine below, fleur above.
		tb("gold", [Vector3(0, -0.225, bulge.call(Vector2(0, -0.225)) + 0.004), Vector3(0, -0.4, bulge.call(Vector2(0, -0.4)) + 0.007), Vector3(0, -0.6, bulge.call(Vector2(0, -0.6)) + 0.004)], [[0, 0.0135], [0.5, 0.01], [1, 0.004]], {"sides": 8})
		both_x(func():
			for i in 3:
				leaf("gold", Vector3(0.004, -0.25 - 0.07 * i, bulge.call(Vector2(0, -0.25 - 0.07 * i)) + 0.007), Vector3(0.7, 0.75, -0.18), Z, 0.075 - 0.014 * i, 0.021, {"curl": -0.1, "n": 5})
			tb("gold", [Vector3(0.0, 0.225, 0.062), Vector3(0.034, 0.232, 0.06), Vector3(0.048, 0.212, 0.057), Vector3(0.036, 0.2, 0.058)], [[0, 0.0065], [1, 0.002]], {"sides": 6}))
		leaf("gold", Vector3(0, 0.186, 0.062), Vector3(0, 1, 0), Z, 0.074, 0.028, {"curl": 0.0, "n": 5})
		rim("gold", outl, bulge, 0.0135, 0.01)
		studs("wallsteel", outl, bulge, 30, 0.0072, 0.925))


func wallstone_tower_shield() -> float:
	# A flake of the Wall, still faintly awake, chained and clawed into a frame.
	return _shield(0.58, func():
		var outl := PackedVector2Array([Vector2(-0.3, 0.46), Vector2(-0.22, 0.52), Vector2(-0.08, 0.545), Vector2(0.08, 0.545), Vector2(0.22, 0.52), Vector2(0.3, 0.46), Vector2(0.305, 0.2), Vector2(0.305, -0.2), Vector2(0.295, -0.48), Vector2(0.2, -0.545), Vector2(0.06, -0.57), Vector2(-0.06, -0.57), Vector2(-0.2, -0.545), Vector2(-0.295, -0.48), Vector2(-0.305, -0.2), Vector2(-0.305, 0.2)])
		var bulge := func(p: Vector2) -> float: return 0.07 * (1.0 - pow(p.x / 0.3, 2.0))
		shell("darksteel", outl, bulge, 0.016, "darkwood", 6)
		# The stone: strata of split slabs, no two alike, broken at the edges.
		var rng := RandomNumberGenerator.new()
		rng.seed = 41
		var cols := 6
		var rows := 11
		var g := []
		for j in rows + 1:
			var row := []
			for i in cols + 1:
				var u := float(i) / cols
				var v := float(j) / rows
				var p := Vector2(lerpf(-0.262, 0.262, u), lerpf(-0.505, 0.485, v))
				p.y -= 0.035 * pow(absf(p.x) / 0.26, 2.0) * signf(v - 0.45)
				var inside := i > 0 and i < cols and j > 0 and j < rows
				p += Vector2(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03)) * (1.0 if inside else 0.35)
				var hgt := rng.randf_range(0.012, 0.042) if inside else 0.002
				row.append(Vector3(p.x, p.y, bulge.call(p) + hgt))
			g.append(row)
		for j in rows:
			for i in cols:
				var q := [g[j][i], g[j][i + 1], g[j + 1][i + 1], g[j + 1][i]]
				var flip := rng.randf() < 0.5
				for t: Array in ([[q[0], q[1], q[2]], [q[0], q[2], q[3]]] if flip else [[q[0], q[1], q[3]], [q[1], q[2], q[3]]]):
					var tone := MID * rng.randf_range(0.7, 1.15)
					tone.a = 1.0
					# Split each face once more round a raised middle, like real scree.
					var m: Vector3 = (t[0] + t[1] + t[2]) / 3.0 + Z * rng.randf_range(-0.004, 0.012)
					for e in 3:
						var k := tone * rng.randf_range(0.9, 1.1)
						k.a = 1.0
						b("stone").tri(t[e], t[(e + 1) % 3], m, Z, k, k, k)
		# A vein of the Wall's own light, running through the cracks.
		for path: Array in [[[1, 2], [2, 2], [3, 3], [4, 3], [5, 3], [6, 4], [7, 4], [8, 3], [9, 4], [10, 4]], [[4, 3], [5, 2], [6, 2], [7, 1]], [[6, 4], [5, 5], [4, 5]], [[8, 3], [9, 2], [10, 2]]]:
			var pts := []
			for c: Array in path:
				pts.append(g[c[0]][c[1]] + Z * 0.0015)
			tb("glow_relic", pts, [[0, 0.001], [0.5, 0.0042], [1, 0.0008]], {"sides": 5, "steps": 1})
		rim("iron", outl, bulge, 0.018, 0.014)
		both_x(func():
			for sy: float in [1.0, -1.0]:   # corner claws
				var c := Vector2(0.235, 0.455 * sy - (0.02 if sy < 0.0 else 0.0))
				for k in 3:
					var d := Vector2(-0.95 + 0.42 * k, -sy * (0.35 + 0.42 * k)).normalized()
					var p1 := c + d * 0.055
					var p2 := c + d * 0.115
					tb("iron", [Vector3(c.x, c.y, bulge.call(c) + 0.012), Vector3(p1.x, p1.y, bulge.call(p1) + 0.044), Vector3(p2.x, p2.y, bulge.call(p2) + 0.022)], [[0, 0.0155], [0.6, 0.0095], [1, 0.0012]], {"sides": 6, "flat": true})
				stud("darksteel", Vector3(c.x, c.y, bulge.call(c) + 0.012), Vector3(0.4, 0, 1), 0.024, 0.8, 6)
			for s: float in [1.0, -1.0]:
				chain("iron", Vector3(0.292, 0.13 * s, 0.02), Vector3(0.17, 0.092 * s, 0.098), 6, 0.0165)
				chain("iron", Vector3(0.17, 0.092 * s, 0.098), Vector3(0.05, 0.045 * s, 0.12), 6, 0.0165)
			for y: float in [0.13, -0.13]:
				stud("darksteel", Vector3(0.297, y, 0.01), Vector3(1, 0, 0.7), 0.019, 0.8, 6))
		# The lock they all meet in: an iron plate with a keyhole nobody has filled.
		dome("darksteel", Vector3(0, 0, 0.098), [[0.074, -0.03], [0.074, 0.012], [0.066, 0.02], [0.05, 0.021], [0.046, 0.028], [0.0, 0.031]], 8)
		emboss("glow_relic", circle(Vector2(0, 0.012), 0.0125, 10), func(_p: Vector2) -> float: return 0.129, 0.0015, {"fine": 0})
		emboss("glow_relic", PackedVector2Array([Vector2(-0.0045, 0.006), Vector2(0.0045, 0.006), Vector2(0.0095, -0.028), Vector2(-0.0095, -0.028)]), func(_p: Vector2) -> float: return 0.129, 0.0014, {"fine": 0})
		studs("iron", outl, bulge, 20, 0.0098, 0.945))


func aegis_of_the_argent() -> float:
	# A mirror with the sun caught in it.
	return _shield(0.38, func():
		var r := 0.38
		var bulge := func(p: Vector2) -> float: return 0.062 * (1.0 - p.length_squared() / (r * r))
		var prof := [[0.0, -0.012], [r, -0.012]]
		for i in 11:
			var q := r * (1.0 - i / 10.0)
			prof.append([q, 0.062 * (1.0 - q * q / (r * r))])
		dome("silver", Vector3.ZERO, prof, 48)
		params["silver"] = {"reflect_strength": 1.35, "brush_strength": 0.0, "sky_color": Color(0.78, 0.92, 1.0), "ground_color": Color(0.2, 0.26, 0.4)}
		# Sixteen rays: straight for light, flickering for heat.
		for i in 16:
			var a := TAU * i / 16.0
			at(Vector3.ZERO, Basis(Z, a), func():
				if i % 2 == 0:
					emboss("gold", PackedVector2Array([Vector2(0.09, -0.021), Vector2(0.272, 0), Vector2(0.09, 0.021)]), bulge, 0.0062, {"step": 0.03, "fine": 1})
					tb("gold", [Vector3(0.09, 0, bulge.call(Vector2(0.09, 0)) + 0.007), Vector3(0.18, 0, bulge.call(Vector2(0.18, 0)) + 0.0075), Vector3(0.268, 0, bulge.call(Vector2(0.268, 0)) + 0.005)], [[0, 0.0055], [1, 0.0008]], {"sides": 5})
				else:
					var top := []
					var bot := []
					for k in 9:
						var t := k / 8.0
						var w := 0.0145 * (1.0 - t)
						var y := 0.0095 * sin(t * 9.0) * (0.3 + 0.7 * t)
						top.append(Vector2(lerpf(0.09, 0.225, t), y + w))
						bot.push_front(Vector2(lerpf(0.09, 0.225, t), y - w - 0.0004))
					emboss("gold", PackedVector2Array(top + bot), bulge, 0.005, {"step": 0.03, "fine": 0}))
		# Two rings with a vine of stars between them.
		for q: Array in [[0.29, 0.0048], [0.344, 0.0048]]:
			ring("gold", Vector3(0, 0, bulge.call(Vector2(q[0], 0)) + 0.002), Z, q[0], q[1], 6, 56)
		for i in 24:
			var a := TAU * i / 24.0
			var c := Vector2(cos(a), sin(a)) * 0.317
			if i % 2 == 0:
				emboss("gold", star(c, 0.0205, 4, 0.34, a), bulge, 0.0045, {"fine": 0})
			else:
				stud("glow_metal", Vector3(c.x, c.y, bulge.call(c)), Vector3(c.x, c.y, 1), 0.0068, 0.6, 8)
		rim("gold", circle(Vector2.ZERO, r, 56), bulge, 0.0148, 0.006)
		for i in 28:
			var a := TAU * i / 28.0
			ball("silver", Vector3(cos(a) * r, sin(a) * r, 0.0105), 0.0068, 7)
		# The sun itself.
		dome("gold", Vector3(0, 0, 0.05), [[0.098, 0.0], [0.099, 0.014], [0.09, 0.0175], [0.084, 0.013], [0.074, 0.0145], [0.067, 0.028], [0.052, 0.036], [0.044, 0.034]], 32)
		for i in 20:
			var a := TAU * i / 20.0
			ball("gold", Vector3(cos(a) * 0.0795, sin(a) * 0.0795, 0.066), 0.0046, 6)
		gem("metal", Vector3(0, 0, 0.084), Z, 0.042, "", 12, 1.1))
