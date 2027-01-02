extends LoadingVignette
## The Shimmerglass Wilds: crystal spires on a violet plain and a floating
## prism. The cursor is the light: move it and the rainbow swings. Every
## crystal rings when it is touched, or when the rainbow's edge finds it.

var _motes: Array = []
var _light := Vector2.ZERO       # stage position of the light (the cursor, or wandering on its own)
var _moved_at := -99.0           # t of the last cursor move
var _wander := 0.0
var _flash := 0.0
var _rung := 0
var _crystals: Array = []        # {glow, hit, seen}

## The painted crystals: tip, foot, half width at the shoulder, step of the scale (long ones sound low).
const CRYSTALS := [
	[Vector2(0.2315, 0.300), Vector2(0.2290, 0.770), 0.0240, 0], [Vector2(0.7465, 0.205), Vector2(0.7460, 0.780), 0.0265, -2],
	[Vector2(0.0945, 0.460), Vector2(0.0920, 0.800), 0.0145, 3], [Vector2(0.1575, 0.598), Vector2(0.1800, 0.835), 0.0140, 6],
	[Vector2(0.3070, 0.626), Vector2(0.2740, 0.840), 0.0140, 7], [Vector2(0.3715, 0.525), Vector2(0.3710, 0.815), 0.0110, 4],
	[Vector2(0.6160, 0.530), Vector2(0.6110, 0.800), 0.0125, 5], [Vector2(0.6785, 0.635), Vector2(0.7060, 0.845), 0.0140, 8],
	[Vector2(0.8160, 0.595), Vector2(0.7920, 0.835), 0.0155, 6], [Vector2(0.9345, 0.388), Vector2(0.9370, 0.800), 0.0200, 1],
	[Vector2(0.8715, 0.548), Vector2(0.8720, 0.780), 0.0100, 9], [Vector2(0.4665, 0.665), Vector2(0.4680, 0.815), 0.0080, 10]]

## The painted prism's corners (apex, lower left, lower right) on the painting.
const PRISM := [Vector2(0.5013, 0.3513), Vector2(0.4609, 0.4722), Vector2(0.5388, 0.4755)]
const BANDS := 30           # slices of the spectrum, red to violet
const SPREAD := 0.2        # radians between red and violet
const BEND := 0.32          # how far the light turns toward the prism's base


func _init() -> void:
	super()
	title = "The Shimmerglass Wilds"
	lore = pick([
		"The crystals grow a finger's width a century. Some of them are taller than the Wall.",
		"Break a shimmerglass shard and it sings. Break a big one and something answers.",
		"Wayfarers read the Wilds by colour: blue is water, gold is safe, red means run.",
	])
	hint = "You are the light. Lead the rainbow onto the crystals, or touch them"
	tags = [&"shimmer", &"any"]


func _art_shader() -> String:
	return """
void fragment() {
	vec2 uv = UV;
	vec3 col = texture(TEXTURE, uv).rgb;
	float l = dot(col, vec3(0.3333));
	float glass = smoothstep(0.40, 0.72, l) * smoothstep(0.18, 0.24, uv.y);
	col = twinkle(TEXTURE, col, uv, (1.0 - smoothstep(0.38, 0.5, uv.y)) * (1.0 - smoothstep(0.34, 0.42, max(max(col.r, col.g), 0.0)) * smoothstep(0.19, 0.22, uv.y)));
	// sheen wandering up the facets
	float sheen = noise(vec2(uv.x * 34.0 + uv.y * 12.0, uv.y * 9.0 + t * 0.35));
	col *= 1.0 + glass * (sheen - 0.42) * 0.75;
	// the nebula turns over in its sleep
	float neb = fbm(vec2(uv.x * 4.0 - t * 0.018, uv.y * 6.0 + t * 0.012));
	col += vec3(0.26, 0.10, 0.36) * neb * neb * (1.0 - smoothstep(0.2, 0.75, uv.y)) * 0.55 * (1.0 - glass);
	// low mist on the plain
	float m = fbm(vec2(uv.x * 5.0 + t * 0.03, uv.y * 18.0));
	col = mix(col, vec3(0.44, 0.30, 0.60), smoothstep(0.4, 0.8, m) * 0.40 * within(uv, vec2(-0.2, 0.80), vec2(1.2, 0.88), vec2(0.1, 0.05)) * (1.0 - glass * 0.6));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(0.95, 0.85, 1.0))
	for c in CRYSTALS:
		_crystals.append({"glow": 0.0, "hit": -9.0, "seen": false})
	_wander = rng.randf() * TAU
	_light = _auto_light()
	for i in 26:
		_motes.append(_mote(art(rng.randf(), rng.randf_range(0.25, 0.95))))


func _corners() -> Array:
	return PRISM.map(func(c: Vector2) -> Vector2: return art(c.x, c.y))


func _centre() -> Vector2:
	var c := _corners()
	return (c[0] + c[1] + c[2]) / 3.0


## Where the light wanders when nobody leads it: a slow loop round the prism.
func _auto_light() -> Vector2:
	var a := _wander + t * 0.13
	return _centre() + Vector2(cos(a) * 0.3, 0.06 + sin(a * 2.0) * 0.07) * art_rect.size


func _mote(at: Vector2) -> Dictionary:
	return {"pos": at, "vel": Vector2(rng.randf_range(-20, 20), rng.randf_range(-25, -5)),
			"hue": rng.randf(), "rot": rng.randf() * TAU, "spin": rng.randf_range(-2, 2),
			"r": rng.randf_range(3.0, 7.0), "life": rng.randf_range(5.0, 12.0), "age": 0.0}


func _on_move(_pos: Vector2, _rel: Vector2) -> void:
	_moved_at = t
	if mouse_down:       # a hand drawn along them plays them like a harp
		var i := _crystal_at(_pos)
		if i >= 0:
			_ring(i, -18.0)


func _tick(delta: float) -> void:
	var target := mouse if t - _moved_at < 3.0 else _auto_light()
	_light = _light.lerp(target, 1.0 - exp(-delta * (3.2 if t - _moved_at < 3.0 else 1.5)))
	_flash = maxf(0.0, _flash - delta * 1.5)
	set_lamp(_light, 0.2, 5.0)
	for m in _motes:
		m.life -= delta
		m.age += delta
		m.pos += m.vel * delta
		m.vel = m.vel.lerp(Vector2(sin(t * 0.7 + m.hue * 9.0) * 12.0, -12.0), 1.0 - exp(-delta * 0.8))
		m.rot += m.spin * delta
	_motes = _motes.filter(func(m): return m.life > 0.0 and m.pos.y > art_rect.position.y - 20.0)
	while _motes.size() < 26:
		_motes.append(_mote(art(rng.randf(), rng.randf_range(0.8, 1.0))))
	# now and then a mote shakes loose from the rainbow
	var beam := _beam()
	for i in _crystals.size():
		var c: Dictionary = _crystals[i]
		var want := 1.0 if t - c.hit < 0.35 else (0.45 if c.seen else 0.0)      # swells and dies away, never blinks
		c.glow = move_toward(c.glow, want, delta * (3.0 if want > c.glow else 0.6))
		var was: bool = c.seen
		c.seen = false
		if not beam.is_empty():
			var to := art(CRYSTALS[i][0].x, lerpf(CRYSTALS[i][0].y, CRYSTALS[i][1].y, 0.25)) - (beam.exit as Vector2)
			var mid: float = (beam.angles[0] + beam.angles[BANDS]) * 0.5
			c.seen = absf(angle_difference(to.angle(), mid)) < absf(beam.angles[BANDS] - beam.angles[0]) * 0.5
		if c.seen and not was and t - _moved_at < 1.0:
			_ring(i, -25.0)
	if not beam.is_empty() and rng.randf() < delta * 2.5:
		var along := rng.randf_range(0.1, 0.7) * art_rect.size.x
		var k := rng.randi() % BANDS
		var m := _mote(beam.exit + Vector2.from_angle(beam.angles[k]) * along)
		m.hue = beam.hues[k]
		m.vel = Vector2.from_angle(beam.angles[k]) * 30.0
		m.life = rng.randf_range(2.0, 4.0)
		m.r *= 0.6
		_motes.append(m)


## The light's path: where it meets the prism, where it leaves, and the angle
## and hue of every band of the spectrum. Empty while the light is inside.
func _beam() -> Dictionary:
	var c := _corners()
	var mid := _centre()
	var d := mid - _light
	if d.length() < art_rect.size.y * 0.06 or Geometry2D.is_point_in_polygon(_light, PackedVector2Array(c)):
		return {}
	d = d.normalized()
	var entry: Variant = _hit(_light, d, c)
	if entry == null:
		return {}
	var side := signf(d.x) if absf(d.x) > 0.01 else 1.0   # bends toward the base, whichever way it goes
	var a0 := d.angle() + BEND * side
	var exit: Variant = _hit(mid + Vector2.from_angle(a0) * art_rect.size.x, -Vector2.from_angle(a0), c)
	if exit == null:
		exit = mid
	var angles := PackedFloat32Array()
	var hues := PackedFloat32Array()
	for i in BANDS + 1:
		var k := float(i) / BANDS
		angles.append(a0 + side * SPREAD * (k - 0.35))
		hues.append(k * 0.8)
	return {"entry": entry, "exit": exit, "angles": angles, "hues": hues}


## First point where the ray from `o` along `d` meets the triangle's edges.
static func _hit(o: Vector2, d: Vector2, c: Array) -> Variant:
	var best: Variant = null
	var best_d := INF
	for i in 3:
		var p: Variant = Geometry2D.segment_intersects_segment(o, o + d * 100000.0, c[i], c[(i + 1) % 3])
		if p != null and o.distance_to(p) < best_d:
			best_d = o.distance_to(p)
			best = p
	return best


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var sc := art_rect.size.y / 1080.0
	var mid := _centre()
	var beam := _beam()
	if additive:
		_draw_crystals(ci, sc)
		# the light itself
		glow(ci, _light, 120.0 * sc, Color(1.0, 0.95, 0.85, 0.18))
		glow(ci, _light, 34.0 * sc, Color(1.0, 0.97, 0.9, 0.55))
		glow(ci, _light, 9.0 * sc, Color(1, 1, 1, 0.95))
		if not beam.is_empty():
			_draw_spectrum(ci, beam, sc)
			# the white beam in: a soft halo round a bright thread, thinning toward the glass
			var e: Vector2 = beam.entry
			for w in [[22.0, 0.05], [9.0, 0.12], [3.2, 0.5], [1.4, 0.9]]:
				ci.draw_polygon(_taper(_light, e, w[0] * sc * 1.6, w[0] * sc), PackedColorArray([
						Color(1, 0.97, 0.9, w[1] * 0.4), Color(1, 0.97, 0.9, w[1] * 0.4), Color(1, 1, 1, w[1]), Color(1, 1, 1, w[1])]))
			glow(ci, e, 26.0 * sc, Color(1, 1, 1, 0.6))
			glow(ci, beam.exit, 34.0 * sc, Color(1.0, 0.95, 1.0, 0.55))
		# the prism holds the light
		var lit := 0.55 if not beam.is_empty() else 0.25
		var pulse := 0.85 + 0.15 * sin(t * 2.2)
		glow(ci, mid, 150.0 * sc, Color(0.75, 0.8, 1.0, (0.16 + 0.25 * _flash) * pulse * (0.6 + lit)))
		glow(ci, mid, 46.0 * sc, Color(1.0, 0.95, 1.0, lit * pulse))
		for k in 3:   # glints on the corners
			var tw := maxf(0.0, sin(t * 1.3 + k * 2.1))
			_star(ci, _corners()[k], 16.0 * sc * (0.5 + tw), Color(1, 1, 1, 0.75 * tw))
	for m in _motes:
		var a := clampf(m.life, 0.0, 1.0) * clampf(m.age * 2.0, 0.0, 1.0)
		var c := Color.from_hsv(m.hue, 0.45, 1.0)
		if additive:
			glow(ci, m.pos, m.r * 4.0 * sc, Color(c.r, c.g, c.b, 0.3 * a))
		else:
			var r: float = m.r * sc
			var pts := PackedVector2Array()
			for k in 4:
				var ang: float = m.rot + k * PI * 0.5
				pts.append(m.pos + Vector2.from_angle(ang) * (r if k % 2 == 0 else r * 0.5))
			ci.draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.85 * a))


## The spectrum: a smooth fan of colour, white where it leaves the glass,
## parting into bands and fading out across the plain.
func _draw_spectrum(ci: CanvasItem, beam: Dictionary, sc: float) -> void:
	var x: Vector2 = beam.exit
	var reach := art_rect.size.x * 0.95
	var near := reach * 0.22
	var angles: PackedFloat32Array = beam.angles
	var hues: PackedFloat32Array = beam.hues
	var shimmer := 0.85 + 0.15 * sin(t * 1.7)
	for i in BANDS:
		var c0 := _band_colour(hues[i], i)
		var c1 := _band_colour(hues[i + 1], i + 1)
		var d0 := Vector2.from_angle(angles[i])
		var d1 := Vector2.from_angle(angles[i + 1])
		var a := 0.5 * shimmer * pow(sin(PI * (i + 0.5) / BANDS), 0.8)      # no hard edge to the fan
		var white := Color(1, 0.98, 1, 0.3 * shimmer * sin(PI * (i + 0.5) / BANDS))
		# near the glass: from one white point into the colours
		ci.draw_polygon(PackedVector2Array([x, x + d1 * near, x + d0 * near]),
				PackedColorArray([white, Color(c1, a), Color(c0, a)]))
		# out across the land, fading
		ci.draw_polygon(PackedVector2Array([x + d0 * near, x + d1 * near, x + d1 * reach, x + d0 * reach]),
				PackedColorArray([Color(c0, a), Color(c1, a), Color(c1, 0.0), Color(c0, 0.0)]))
	# a soft bloom over the middle of the fan
	var mid_dir := Vector2.from_angle(angles[BANDS / 2])
	for k in 4:
		var p := x + mid_dir * near * (0.6 + k * 0.9)
		glow(ci, p, (60.0 + k * 40.0) * sc, Color(1.0, 0.9, 1.0, 0.07 * shimmer))


func _band_colour(h: float, i: int) -> Color:
	var c := Color.from_hsv(h, 0.78, 1.0)
	var flick := 0.9 + 0.1 * sin(t * 3.0 + i * 0.7)
	return Color(c.r * flick, c.g * flick, c.b * flick)


## A quad from a (half-width wa) to b (half-width wb).
static func _taper(a: Vector2, b: Vector2, wa: float, wb: float) -> PackedVector2Array:
	var n := (b - a).normalized().orthogonal()
	return PackedVector2Array([a + n * wa, a - n * wa, b - n * wb, b + n * wb])


func _star(ci: CanvasItem, p: Vector2, r: float, col: Color) -> void:
	ci.draw_line(p - Vector2(r, 0), p + Vector2(r, 0), col, 1.5, true)
	ci.draw_line(p - Vector2(0, r), p + Vector2(0, r), col, 1.5, true)
	glow(ci, p, r * 0.6, col)


## A crystal that rings is filled with light from foot to tip, and a ring goes out from it.
func _draw_crystals(ci: CanvasItem, sc: float) -> void:
	for i in _crystals.size():
		var g: float = _crystals[i].glow
		if g <= 0.01:
			continue
		var c: Array = CRYSTALS[i]
		var tip := art(c[0].x, c[0].y)
		var foot := art(c[1].x, c[1].y)
		var w: float = c[2] * art_rect.size.x
		var n := (foot - tip).normalized().orthogonal() * w
		var neck := tip.lerp(foot, 0.14)
		var col := Color.from_hsv(fposmod(i * 0.083 + 0.5, 1.0), 0.25, 1.0)
		ci.draw_polygon(PackedVector2Array([tip, neck + n * 0.8, foot + n, foot - n, neck - n * 0.8]),
				PackedColorArray([Color(1, 1, 1, 0.34 * g), Color(col, 0.22 * g), Color(col, 0.0), Color(col, 0.0), Color(col, 0.22 * g)]))
		glow(ci, tip.lerp(foot, 0.3), w * 7.0, Color(col, 0.16 * g))
		_star(ci, tip, 18.0 * sc * g, Color(1, 1, 1, 0.55 * g))
		var age: float = t - _crystals[i].hit
		if age < 1.6:
			var k := age / 1.6
			bit(ci, Bit.RING, tip.lerp(foot, 0.12), (40.0 + 230.0 * k) * sc, 0.0, Color(col, 0.5 * (1.0 - k) * (1.0 - k)))


func _ring(i: int, db: float) -> void:
	var c: Dictionary = _crystals[i]
	if t - c.hit < 0.8:
		return
	c.hit = t
	note("bell", CRYSTALS[i][3], db)
	_rung += 1
	if _rung == 6:
		hint = "Each crystal has its own note. Play them a tune"
	for k in 3:
		var m := _mote(art(CRYSTALS[i][0].x, CRYSTALS[i][0].y))
		m.vel = Vector2(rng.randf_range(-30, 30), rng.randf_range(-50, -15))
		m.life = rng.randf_range(2.0, 4.0)
		_motes.append(m)


func _crystal_at(pos: Vector2) -> int:
	for i in CRYSTALS.size():
		var tip := art(CRYSTALS[i][0].x, CRYSTALS[i][0].y)
		var foot := art(CRYSTALS[i][1].x, CRYSTALS[i][1].y)
		if Geometry2D.get_closest_point_to_segment(pos, tip, foot).distance_to(pos) < maxf(CRYSTALS[i][2] * art_rect.size.x * 1.15, 16.0):
			return i
	return -1


func _on_press(pos: Vector2) -> void:
	var i := _crystal_at(pos)
	if i >= 0:
		_ring(i, -16.0)
		return
	_flash = 1.0
	note("bell", step_at(pos) + 2, -24.0)
	for k in 8:
		var m := _mote(pos)
		m.vel = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(30, 90)
		_motes.append(m)
