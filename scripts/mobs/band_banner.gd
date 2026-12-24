class_name BandBanner
## The standard a warband's leader carries on its back: a spear shaft, a crossbar, a torn
## cloth with the band's own sign painted on it by hand, and what they hang from the ends.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const WIDE := 0.40                  # half
const HIGH := 1.15
const COLUMNS := 22
const ROWS := 26
const DOTS := Vector2i(84, 208)     # of the painted cloth

## What a band paints on its cloth, and what it hangs from the bar. Any other band gets chevrons.
const SIGNS := {
	"The Tusk Takers": ["tusks", "tusk"], "Ysolde's Far Watch": ["eye", "feather"], "The Egg Tax": ["egg", "egg"],
	"The Dry Sailors": ["anchor", "float"], "The Glass Drovers": ["jar", "jar"], "The Reeve's Rent": ["tally", "coin"],
	"The Coal Choir": ["flames", "coal"], "The Borrowed Lights": ["lamp", "jar"],
}

static var _made := {}


static func raise(m: Mob, band: String, col: Color) -> void:
	var said: Array = SIGNS.get(band, ["", "feather"])
	if not _made.has(band):
		var made := []      # some 40 ms of work: not in the middle of a frame
		await Pace.on_worker(func() -> void: made.append_array([_cloth(hash(band)), _wood(String(said[1]), col), _dye(String(said[0]), col, hash(band))]), "a warband's banner")
		made.append(ImageTexture.create_from_image(made[2]))
		_made[band] = made
		if not is_instance_valid(m):
			return
	var pole := MeshInstance3D.new()
	pole.name = "Standard"
	pole.mesh = _made[band][1]
	pole.material_override = ArtStyle.creature(Color.WHITE, {"use_vertex_color": true, "specular_strength": 0.25})
	pole.visibility_range_end = 140.0
	pole.position = Vector3(0.12, m.collision_size().y * 0.55, 0.30)
	pole.rotation_degrees = Vector3(7, 0, -4)
	var cloth := MeshInstance3D.new()
	cloth.mesh = _made[band][0]
	cloth.material_override = ArtStyle.creature_cloth(Color(0.85, 0.85, 0.85), Color.WHITE, {"albedo_texture": _made[band][3], "trim_width": 0.0,
		"inner_color": Color(0.72, 0.70, 0.68), "flutter": 0.07, "flutter_speed": 3.1, "flutter_frequency": 4.0, "darkest": 0.05})
	cloth.position = Vector3(0, 2.06, -0.035)
	cloth.visibility_range_end = 140.0
	pole.add_child(cloth)
	m.add_child(pole)


## Is there paint at `p`? x -1..1 across, y -1 (low) .. 1 (high), one unit the same length both ways.
static func _paint(sign_: String, p: Vector2) -> bool:
	var a := Vector2(absf(p.x), p.y)
	match sign_:
		"tusks":        # two, crossed
			for s: float in [-1.0, 1.0]:
				var q := Vector2(p.x * s, p.y) - Vector2(0.22, 0.34)
				var along := (q.angle() + 3.1) / 2.75
				if along > 0.0 and along < 1.0 and absf(q.length() - 0.80) < 0.16 * sqrt(1.0 - along):
					return true
			return false
		"eye":
			var lid := Vector2(p.x, absf(p.y - 0.05) + 0.62).length()
			return (absf(lid - 1.0) < 0.09 and a.x < 0.86) or absf(p.distance_to(Vector2(0, 0.05)) - 0.20) < 0.07 \
				or (p.y < -0.42 and p.y > -0.95 and absf(fposmod(p.x + 0.17, 0.34) - 0.17) < 0.055 and a.x < 0.6)
		"egg":          # and what is owed on it
			var e := Vector2(p.x / (0.52 - 0.16 * p.y), p.y / 0.74).length()
			var crack := absf(p.y - 0.10 - 0.16 * (absf(fposmod(p.x * 3.4, 2.0) - 1.0) * 2.0 - 1.0)) < 0.055
			return e < 1.0 and not crack
		"anchor":
			var fluke := Vector2(p.x, p.y + 0.15).length()
			return (a.x < 0.085 and p.y > -0.85 and p.y < 0.55) or absf(p.distance_to(Vector2(0, 0.72)) - 0.17) < 0.065 \
				or (a.x < 0.40 and absf(p.y - 0.34) < 0.07) or (absf(fluke - 0.66) < 0.09 and p.y < -0.28) \
				or (a.distance_to(Vector2(0.62, -0.26)) < 0.17 and a.y + a.x * 0.6 < 0.22)
		"jar":          # with a sun in it
			var wall := maxf(a.x / 0.56, absf(p.y + 0.12) / 0.72)
			var ray := p - Vector2(0, -0.14)
			return (wall < 1.0 and wall > 0.84) or (a.x < 0.34 and absf(p.y - 0.78) < 0.09) or ray.length() < 0.17 \
				or (ray.length() < 0.40 and ray.length() > 0.24 and absf(fposmod(ray.angle(), PI / 4.0) - PI / 8.0) < 0.17)
		"tally":        # a coin with a square hole, and the days it is late
			var c := p - Vector2(0, 0.42)
			return (c.length() < 0.44 and maxf(absf(c.x), absf(c.y)) > 0.13 and absf(c.length() - 0.33) > 0.03) \
				or (p.y < -0.24 and p.y > -0.92 and a.x < 0.62 and absf(fposmod(p.x + 0.165, 0.33) - 0.165) < 0.055) \
				or (absf(p.y + 0.58 - p.x * 0.55) < 0.055 and a.x < 0.76)
		"lamp":         # somebody else's
			var frame := maxf(a.x / (0.40 + 0.10 * p.y), absf(p.y + 0.12) / 0.56)
			var fire := (p - Vector2(0, -0.22)) / Vector2(0.17, 0.30 if p.y > -0.22 else 0.17)
			return (frame < 1.0 and frame > 0.80) or absf(p.distance_to(Vector2(0, 0.66)) - 0.20) < 0.06 or fire.length() < 1.0 \
				or (a.x > 0.62 and a.x < 0.90 and absf(p.y + 0.12 - (a.x - 0.76) * signf(0.5 - fposmod(p.y * 1.6, 1.0)) * 0.5) < 0.05)
		"flames":       # three, singing
			for f: Array in [[-0.52, 0.72, -0.25], [0.0, 1.05, 0.0], [0.52, 0.78, -0.2]]:
				var q := (p - Vector2(f[0], float(f[2]) - 0.35)) / float(f[1])
				var w := 0.34 * sqrt(clampf(q.y + 0.28, 0.0, 1.0)) * clampf(1.05 - q.y, 0.0, 1.0)
				if q.y > -0.28 and absf(q.x - 0.10 * sin(q.y * 4.0)) < w and q.distance_to(Vector2(0, 0.0)) > 0.11:
					return true
			return false
	return absf(fposmod(p.y + a.x * 0.7, 0.62) - 0.31) < 0.10 and a.x < 0.72


## The cloth as it was dyed and painted, and as the weather left it.
static func _dye(sign_: String, col: Color, seed_: int) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var grey := col.get_luminance()
	var cloth := col.lerp(Color(grey, grey * 0.95, grey * 0.86), 0.30).darkened(0.34)
	var pale := Color(0.80, 0.74, 0.62) if grey < 0.62 else Color(0.17, 0.11, 0.09)
	var worn := FastNoiseLite.new()
	worn.seed = seed_
	worn.frequency = 0.045
	var im := Image.create(DOTS.x, DOTS.y, true, Image.FORMAT_RGB8)
	for y in DOTS.y:
		for x in DOTS.x:
			var at := Vector2(x * 2.0 / DOTS.x - 1.0, 1.18 - float(y) / DOTS.y * HIGH / WIDE)
			var n := worn.get_noise_2d(x, y)
			var here := cloth * (1.0 + 0.35 * n + 0.10 * float((x + y) % 2) + 0.06 * float(x % 3 == 0))
			here = here.lerp(cloth.darkened(0.55), 0.7 * smoothstep(-0.7, -1.5, at.y + n * 0.5))      # mud from the road
			if absf(at.x) > 0.91 or at.y > 1.10:
				here = cloth.darkened(0.5) * (0.8 + 0.4 * float((x + y) % 4 < 2))      # the hem and its stitches
			elif _paint(sign_, (at + Vector2(0.035 * sin(at.y * 9.0) + 0.05 * n, 0.12 + 0.03 * sin(at.x * 7.0))) * 1.2) and n < 0.42:
				here = here.lerp(pale * (0.88 + 0.35 * n), 0.90 if rng.randf() > 0.12 else 0.45)
			im.set_pixel(x, y, here)
	im.generate_mipmaps()
	return im


static func _cloth(seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var ends: Array = range(COLUMNS + 1).map(func(_i: int) -> float: return rng.randf_range(0.80, 1.0))      # torn off, not cut
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for j in ROWS + 1:
		for i in COLUMNS + 1:
			var x := i * 2.0 / COLUMNS - 1.0
			var y := float(j) / ROWS
			var tail := 1.0 - 0.10 * (1.0 - absf(x)) - 0.7 * (1.0 - float(ends[i])) * smoothstep(0.7, 1.0, y)
			v.append(Vector3(x * WIDE * (1.0 - 0.04 * sin(y * 7.0)), -y * tail * HIGH, 0.035 * sin(x * 8.0 + y * 2.0) * (0.3 + y) - 0.05 * sin(y * PI)))
			n.append(Vector3(-0.28 * cos(x * 8.0 + y * 2.0), 0.0, -1.0).normalized())
			uv.append(Vector2(float(i) / COLUMNS, y * tail))
	for j in ROWS:
		for i in COLUMNS:
			var a := j * (COLUMNS + 1) + i
			if j > ROWS - 5 and float(ends[i]) < 0.83:      # a rent from the hem up
				continue
			idx.append_array([a, a + COLUMNS + 1, a + 1, a + 1, a + COLUMNS + 1, a + COLUMNS + 2])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


static func _wood(hangs: String, col: Color) -> ArrayMesh:
	var k := SpellArt.Clay.new()
	var oak := func(t: float, s: int) -> Color: return Color(0.20, 0.135, 0.085) * (0.8 + 0.3 * float((s * 5 + int(t * 9.0)) % 3) * 0.5)
	var rope := func(_t: float, s: int) -> Color: return Color(0.42, 0.34, 0.22) * (0.8 + 0.2 * float(s % 2))
	k.limb([[Vector3(0, -0.1, 0), 0.02], [Vector3(0.012, 0.6, 0.01), 0.031], [Vector3(-0.008, 1.4, 0), 0.027], [Vector3(0, 2.28, 0), 0.022]], 7, oak)
	k.limb([[Vector3(-0.53, 2.05, -0.03), 0.008], [Vector3(-0.50, 2.055, -0.03), 0.021], [Vector3(0, 2.09, -0.035), 0.024], [Vector3(0.50, 2.05, -0.03), 0.019], [Vector3(0.55, 2.045, -0.03), 0.006]], 6, oak)
	for y: float in [2.045, 2.08, 2.115]:
		k.limb([[Vector3(-0.045, y - 0.02, -0.055), 0.010], [Vector3(0.0, y, 0.034), 0.012], [Vector3(0.045, y + 0.02, -0.055), 0.010]], 5, rope)
	k.limb([[Vector3(0, 2.24, 0), 0.035], [Vector3(0, 2.29, 0), 0.030], [Vector3(0, 2.36, 0), 0.052], [Vector3(0, 2.62, 0), 0.001]], 4,
		func(_t: float, s: int) -> Color: return Color(0.34, 0.33, 0.32) * (0.75 + 0.35 * float(s % 2)), true)      # the spear it was
	for side: float in [-1.0, 1.0]:
		var top := Vector3(side * 0.485, 2.04, -0.03)
		var low := top + Vector3(side * 0.03, -0.26 if side < 0.0 else -0.36, 0.0)
		k.limb([[top + Vector3(0, 0.03, 0), 0.007], [low, 0.006]], 4, rope)
		_charm(k, hangs, low, side, col)
	for i in k.c.size():
		k.c[i] = k.c[i].srgb_to_linear()
	return k.mesh()


static func _charm(k: SpellArt.Clay, what: String, at: Vector3, side: float, col: Color) -> void:
	match what:
		"tusk":
			k.limb([[at + Vector3(0, 0.02, 0), 0.02], [at + Vector3(0, -0.02, 0), 0.036], [at + Vector3(side * 0.03, -0.17, 0), 0.028], [at + Vector3(side * 0.11, -0.30, 0), 0.001]], 7,
				func(t: float, _s: int) -> Color: return Color(0.30, 0.20, 0.12).lerp(Color(0.80, 0.72, 0.56), minf(t * 4.0, 1.0)))
		"feather":
			for i in 3:
				var o := Vector3(0.02 * (i - 1), -0.02 * i, 0.012 * (i - 1))
				k.limb([[at + o, 0.004], [at + o + Vector3(0.012 * (i - 1), -0.10, 0), 0.024], [at + o + Vector3(0.03 * (i - 1), -0.24, 0), 0.001]], 3,
					func(t: float, _s: int) -> Color: return Color(0.72, 0.75, 0.80) if t < 0.6 else Color(0.10, 0.12, 0.16))
		"egg":
			k.limb([[at + Vector3(0, 0.015, 0), 0.004], [at + Vector3(0, -0.02, 0), 0.040], [at + Vector3(0, -0.07, 0), 0.062], [at + Vector3(0, -0.12, 0), 0.052], [at + Vector3(0, -0.15, 0), 0.004]], 9,
				func(t: float, s: int) -> Color: return Color(0.36, 0.42, 0.40) if (s * 7 + int(t * 11.0)) % 5 == 0 else Color(0.66, 0.70, 0.64))
		"float":        # glass, from a net
			k.limb([[at + Vector3(0, 0.0, 0), 0.006], [at + Vector3(0, -0.03, 0), 0.050], [at + Vector3(0, -0.08, 0), 0.066], [at + Vector3(0, -0.13, 0), 0.048], [at + Vector3(0, -0.155, 0), 0.006]], 9,
				func(_t: float, s: int) -> Color: return Color(0.42, 0.34, 0.22) if s % 3 == 0 else Color(0.10, 0.34, 0.32))
		"jar":
			k.limb([[at, 0.030], [at + Vector3(0, -0.02, 0), 0.032], [at + Vector3(0, -0.035, 0), 0.050], [at + Vector3(0, -0.13, 0), 0.050], [at + Vector3(0, -0.145, 0), 0.004]], 9,
				func(t: float, _s: int) -> Color: return Color(0.30, 0.18, 0.09) if t < 0.3 else Color(0.95, 0.62, 0.18, 1.0))
		"coin":
			for i in 5:
				var y := -0.02 - 0.034 * i
				k.limb([[at + Vector3(-0.007, y, 0.01 * (i % 2)), 0.002], [at + Vector3(-0.005, y, 0.01 * (i % 2)), 0.030], [at + Vector3(0.005, y - 0.004, 0.01 * (i % 2)), 0.030], [at + Vector3(0.007, y - 0.004, 0.01 * (i % 2)), 0.002]], 9,
					func(_t: float, s: int) -> Color: return Color(0.62, 0.46, 0.16) * (0.8 + 0.2 * float(s % 2)))
		"coal":
			for i in 3:
				var y := -0.03 - 0.06 * i
				k.limb([[at + Vector3(0, y + 0.03, 0), 0.004], [at + Vector3(0.006, y, 0), 0.036], [at + Vector3(0, y - 0.03, 0), 0.004]], 5,
					func(_t: float, s: int) -> Color: return Color(0.95, 0.34, 0.08) if (s + i) % 4 == 0 else Color(0.07, 0.06, 0.06), true)
		_:
			k.limb([[at, 0.02], [at + Vector3(0, -0.12, 0), 0.001]], 5, func(_t: float, _s: int) -> Color: return col)
