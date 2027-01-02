extends LoadingVignette
## Night over the Wall: the river of stars. Draw from star to star and the
## shape stays in the sky with a name of its own; click the dark between them
## for a falling star.

const NAMES := ["The Lantern", "The Old Heron", "The Climber", "The Broken Crown", "The Sleeping Hound", "The Ferryman",
	"The Hare", "The Long Ladder", "The Weaver", "The Two Sisters", "The Anvil", "The Fox's Errand", "The Lost Glove",
	"The Kettle", "The Queen's Thimble", "The Patient Fish", "The Gatekeeper", "The Little Plough"]

var _stars: Array = []      # bright stars: {pos, r, phase, lit}
var _meteors: Array = []    # {pos, vel, life, trail}
var _dust: Array = []
var _chain: Array = []      # star numbers joined so far
var _done: Array = []       # {stars, name, at, age}
var _names: Array = []
var _auto := 2.0
var _near := -1
var _font: Font


func _init() -> void:
	super()
	title = "Starfall over the Wall"
	lore = pick([
		"Old maps were drawn by these stars. Nobody has ever seen them from the other side.",
		"Shepherds on the ledge name a new constellation every year. The Wall keeps none of them.",
		"A falling star over the Wall is said to mark a relic waking somewhere beyond.",
	])
	hint = "Hold and draw from star to star to make a constellation"
	tags = [&"outpost", &"title", &"stonehorn", &"any"]


func _art_shader() -> String:
	return """
void fragment() {
	vec2 uv = UV;
	vec3 col = texture(TEXTURE, uv).rgb;
	float sky = 1.0 - smoothstep(0.58, 0.62, uv.y);
	col = twinkle(TEXTURE, col, uv, sky);
	// the river of stars glows and dims, very slowly
	float river = exp(-pow((uv.y - 0.60 + (uv.x - 0.28) * 0.85) * 4.6, 2.0)) * sky;
	col += vec3(0.20, 0.17, 0.34) * river * 0.34 * fbm(vec2(uv.x * 5.0 + t * 0.03, uv.y * 7.0 - t * 0.02));
	// watch fires at the Wall's foot
	float fire = exp(-length((uv - vec2(0.5865, 0.887)) * vec2(1.78, 1.0)) * 26.0) + exp(-length((uv - vec2(0.784, 0.887)) * vec2(1.78, 1.0)) * 26.0);
	col += vec3(1.0, 0.42, 0.14) * fire * (0.34 + 0.22 * noise(vec2(t * 3.0, uv.x * 30.0)));
	// ground mist sliding along the foot
	float m = fbm(vec2(uv.x * 5.0 + t * 0.03, uv.y * 20.0));
	col = mix(col, vec3(0.13, 0.19, 0.26), smoothstep(0.4, 0.8, m) * 0.55 * within(uv, vec2(-0.2, 0.83), vec2(1.2, 0.90), vec2(0.06)));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	_font = TitleTheme.font("heading")
	_names = NAMES.duplicate()
	_names.shuffle()
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(0.62, 0.72, 1.0))
	# spread out, never two on top of each other
	var tries := 0
	while _stars.size() < 44 and tries < 900:
		tries += 1
		var p := art(rng.randf_range(0.04, 0.96), rng.randf_range(0.10, 0.57))
		if _stars.any(func(s): return s.pos.distance_to(p) < size.y * 0.075):
			continue
		_stars.append({"pos": p, "r": rng.randf_range(0.6, 1.5), "phase": rng.randf() * TAU, "lit": 0.0,
				"tint": pick([Color(1, 0.92, 0.8), Color(0.8, 0.88, 1.0), Color(1.0, 0.84, 0.74)])})


func _star_at(pos: Vector2, reach: float) -> int:
	var best := -1
	var bd := reach * size.y / 1080.0
	for i in _stars.size():
		var d: float = _stars[i].pos.distance_to(pos)
		if d < bd:
			bd = d
			best = i
	return best


func _tick(delta: float) -> void:
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(4.0, 8.0)
		_spawn_meteor(Vector2(rng.randf_range(0.1, 0.9) * size.x, rng.randf_range(0.02, 0.3) * size.y))
	_near = _star_at(mouse, 60.0)
	for i in _stars.size():
		_stars[i].lit = lerpf(_stars[i].lit, 1.0 if i == _near else (0.45 if _chain.has(i) else 0.0), 1.0 - exp(-delta * 6.0))
	set_lamp(mouse, 0.35, 8.0)
	for d in _done:
		d.age += delta
	for m in _meteors:
		m.life -= delta
		m.pos += m.vel * delta
		m.trail.append(m.pos)
		if m.trail.size() > 30:
			m.trail.pop_front()
	_meteors = _meteors.filter(func(m): return m.life > 0.0)
	for d in _dust:
		d.life -= delta
		d.pos += d.vel * delta
		d.vel.y += 12.0 * delta
	_dust = _dust.filter(func(d): return d.life > 0.0)


func _spawn_meteor(at: Vector2) -> void:
	var ang := rng.randf_range(0.35, 0.7) * (1.0 if rng.randf() < 0.7 else -1.0)
	var spd := rng.randf_range(420.0, 640.0) * size.y / 1080.0
	_meteors.append({"pos": at, "vel": Vector2(cos(ang) * signf(ang), absf(sin(ang))) * spd,
			"life": rng.randf_range(0.9, 1.4), "trail": []})


func _line(ci: CanvasItem, a: Vector2, b: Vector2, k: float) -> void:
	# the line stops short of the stars, as on an old chart
	var d := (b - a).normalized() * minf(11.0 * size.y / 1080.0, a.distance_to(b) * 0.3)
	# a thread of light, thin in the middle, with the least of a bow
	var bow := (b - a).orthogonal() * 0.035
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var soft := PackedColorArray()
	for i in 13:
		var q := i / 12.0
		pts.append((a + d).lerp(b - d, q) + bow * 4.0 * q * (1.0 - q))
		var e := 0.38 + 0.62 * pow(absf(q * 2.0 - 1.0), 1.5)
		cols.append(Color(1.0, 0.88, 0.62, 0.85 * k * e))
		soft.append(Color(1.0, 0.80, 0.46, 0.17 * k * e))
	ci.draw_polyline_colors(pts, soft, 7.0, true)
	ci.draw_polyline_colors(pts, cols, 1.6, true)


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var sc := size.y / 1080.0
	if not additive:
		for d in _done:
			var px := int(34 * sc)
			var w := _font.get_string_size(d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			var at: Vector2 = d.at - Vector2(w * 0.5, 0)
			var a := clampf(d.age - 0.5, 0.0, 1.0)
			ci.draw_string_outline(_font, at, d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, int(6 * sc), Color(0.01, 0.02, 0.06, 0.55 * a))
			ci.draw_string(_font, at, d.name, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(1.0, 0.88, 0.66, 0.9 * a))
		return
	for d in _done:
		for i in range(1, d.stars.size()):
			_line(ci, _stars[d.stars[i - 1]].pos, _stars[d.stars[i]].pos, 0.75 + 0.5 * exp(-d.age * 1.5))
	for i in range(1, _chain.size()):
		_line(ci, _stars[_chain[i - 1]].pos, _stars[_chain[i]].pos, 1.0)
	if not _chain.is_empty():
		_line(ci, _stars[_chain[-1]].pos, mouse, 0.4)
	for i in _stars.size():
		var s: Dictionary = _stars[i]
		var tw := 0.75 + 0.25 * sin(t * 1.7 + s.phase)
		var r: float = s.r * (1.0 + s.lit * 0.9) * sc
		var c: Color = s.tint
		glow(ci, s.pos, 15.0 * r, Color(c, 0.35 * tw + s.lit * 0.35))
		for d in [Vector2(10, 0), Vector2(0, 10)]:
			ci.draw_line(s.pos - d * r, s.pos + d * r, Color(c, 0.28 * tw + 0.3 * s.lit), 1.1, true)
		glow(ci, s.pos, 3.4 * r, Color(1, 1, 1, 0.95))
		if i == _near and s.lit > 0.05:
			bit(ci, Bit.RING, s.pos, (62.0 - 16.0 * s.lit) * sc, 0.0, Color(1.0, 0.88, 0.62, 0.5 * s.lit))
	for d in _dust:
		glow(ci, d.pos, 6.0 * sc, Color(1.0, 0.85, 0.6, 0.6 * clampf(d.life / 1.4, 0.0, 1.0)))
	for m in _meteors:
		var a: float = clampf(m.life * 2.0, 0.0, 1.0)
		trail(ci, m.trail, Color(1.0, 0.9, 0.75, 0.9 * a), 3.0)
		glow(ci, m.pos, 22.0 * sc, Color(1.0, 0.85, 0.6, 0.7 * a))
		glow(ci, m.pos, 5.0 * sc, Color(1, 1, 1, a))


func _join(i: int) -> void:
	_chain.append(i)
	note("bell", step_at(_stars[i].pos) + 3)
	for k in 6:
		_sprinkle(_stars[i].pos, 50.0)


func _sprinkle(pos: Vector2, speed: float) -> void:
	if _dust.size() < 160:
		_dust.append({"pos": pos, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, speed), "life": rng.randf_range(0.5, 1.4)})


func _finish() -> void:
	if _chain.size() >= 3:
		var low := -INF
		var mid := 0.0
		for i in _chain:
			low = maxf(low, _stars[i].pos.y)
			mid += _stars[i].pos.x / _chain.size()
		if _names.is_empty():
			_names = NAMES.duplicate()
		_done.append({"stars": _chain.duplicate(), "name": _names.pop_back(), "at": Vector2(mid, low + 46.0 * size.y / 1080.0), "age": 0.0})
		if _done.size() > 8:
			_done.pop_front()
		note("bell", -2, -19.0)
		note("bell", 2, -21.0)
		hint = "It has a name now. Draw another, or click the dark for a falling star"
	_chain.clear()


func _on_move(pos: Vector2, rel: Vector2) -> void:
	if rel.length() > 2.0 and rng.randf() < 0.3:
		_sprinkle(pos, 14.0)
	if not mouse_down:
		return
	var i := _star_at(pos, 34.0)
	if i < 0 or (not _chain.is_empty() and _chain[-1] == i):
		return
	if _chain.size() >= 3 and _chain[0] == i:
		_join(i)         # closed
		_finish()
	elif not _chain.has(i):
		_join(i)


func _on_press(pos: Vector2) -> void:
	var i := _star_at(pos, 60.0)
	if i >= 0:
		_join(i)
		return
	_spawn_meteor(pos)
	note("breath", 4, -25.0)
	for k in 10:
		_sprinkle(pos, 70.0)


func _on_release(_pos: Vector2) -> void:
	_finish()
