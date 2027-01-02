extends LoadingVignette
## The Ashen Reach at rest: lava threading the black plain, smoke turning
## over the crater, embers on the warm air. Draw with a fingertip of fire;
## hold over the mountain and it breathes with you.

var _embers: Array = []
var _strokes: Array = []      # {pos, vel, born, r, seed}: the fire you drew
var _breath := 0.0            # 0 rest .. 1 full
var _flow := 0.0
var _last := Vector2.ZERO
var _run := 0.0
var _breaths := 0
var _drawn := 0

const STROKE_LIFE := 7.0


func _init() -> void:
	super()
	title = "The Ashen Reach"
	lore = pick([
		"Nothing grows in the Reach, but everything that lives there is very, very hard to kill.",
		"Ember-forged blades keep a little of the mountain's heat. Sheathe them with care.",
		"When the mountain breathes out, the whole Reach goes quiet. Even the monsters.",
	])
	hint = "Hold and draw with embers. Hold over the crater to breathe with the mountain"
	tags = [&"ashen", &"any"]


func _art_shader() -> String:
	return """
uniform float breath = 0.0;
uniform float flow = 0.0;
void fragment() {
	vec2 uv = UV;
	vec3 still = texture(TEXTURE, uv).rgb;
	float hot = smoothstep(0.38, 0.72, still.r - still.b) * smoothstep(0.49, 0.53, uv.y);
	// smoke rolls up out of the crater and spreads
	float sky = 1.0 - smoothstep(0.42, 0.52, uv.y + 0.10 * smoothstep(0.10, 0.0, abs(uv.x - 0.5)));
	vec2 up = vec2((uv.x - 0.5) * 0.05, -0.035);
	vec3 smoke = stream(TEXTURE, uv, up, flow * 0.11);
	vec3 col = mix(still, smoke, sky);
	float roll = fbm(vec2(uv.x * 5.0, uv.y * 7.0 + flow * 0.22));
	col *= mix(1.0, 0.72 + 0.62 * roll, sky);
	// lava: the painted rivers slide along, brighter and darker in slow pulses
	float river = smoothstep(0.84, 0.86, uv.y);
	vec3 moved = stream(TEXTURE, uv, vec2(0.014, 0.002) * river + vec2(0.0, 0.016) * (1.0 - river), flow * 0.20);
	col = mix(col, max(moved, still * 0.72), hot);
	float pulse = noise(vec2(uv.x * 22.0 * (0.3 + river) - flow * 0.9 * river, uv.y * 26.0 * (1.0 - river) - flow * 0.7));
	col *= 1.0 + hot * (pulse * 0.9 - 0.30 + breath * 0.55);
	// cool night where the fire does not reach
	float away = smoothstep(0.25, 0.75, length((uv - vec2(0.5, 0.5)) * vec2(1.3, 1.0)));
	col = mix(col, vec3(0.16, 0.15, 0.27) * (0.45 + 1.9 * dot(col, vec3(0.3333))), away * sky * 0.75);
	// its glow on the land and under the smoke
	float d = length((uv - vec2(0.5, 0.475)) * vec2(1.5, 1.25));
	col += vec3(1.0, 0.36, 0.10) * exp(-d * 5.5) * (0.05 + 0.34 * breath) * (0.75 + 0.5 * roll);
	col += vec3(1.0, 0.32, 0.08) * exp(-abs(uv.y - 0.895 - (uv.x - 0.5) * 0.06) * 24.0) * 0.07 * (0.6 + 0.8 * pulse);
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _new_ember(at: Vector2) -> Dictionary:
	return {"pos": at, "vel": Vector2(rng.randf_range(-15, 15), -rng.randf_range(20, 60)), "life": rng.randf_range(3.0, 8.0),
			"r": rng.randf_range(0.8, 2.4), "seed": rng.randf() * 40.0}


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(1.0, 0.46, 0.18))
	for i in 130:
		var e := _new_ember(Vector2(rng.randf() * size.x, rng.randf_range(0.2, 1.0) * size.y))
		e.life = rng.randf_range(0.5, 7.0)
		_embers.append(e)


func _over_crater() -> bool:
	var d := art_uv(mouse) - Vector2(0.5, 0.46)
	return absf(d.x) < 0.09 and d.y > -0.2 and d.y < 0.18


func _tick(delta: float) -> void:
	var sc := size.y / 1080.0
	# left alone it breathes by itself, slowly enough to breathe along
	var own := 0.22 + 0.22 * sin(t * TAU / 9.0)
	var with_you := mouse_down and _over_crater()
	_breath = move_toward(_breath, 1.0 if with_you else own, delta * (0.28 if with_you else 0.22))
	_flow += delta * (1.0 + _breath * 0.8)
	if art_material:
		art_material.set_shader_parameter("breath", _breath)
		art_material.set_shader_parameter("flow", _flow)
	set_lamp(mouse, 0.7 if mouse_down else 0.3, 7.0)
	var reach := 260.0 * sc
	for e in _embers:
		e.life -= delta
		var s: float = e.seed
		var turb := Vector2(sin(t * 0.9 + s) * 26.0, cos(t * 0.8 + s * 1.7) * 10.0)
		var to_m: Vector2 = mouse - e.pos
		var d := to_m.length()
		if d < reach and d > 2.0:
			var k := 1.0 - d / reach
			turb += Vector2(-to_m.y, to_m.x) / d * 120.0 * k + to_m / d * 30.0 * k
		e.vel = e.vel.lerp(Vector2(0, -42) + turb, 1.0 - exp(-delta * 1.4))
		e.pos += e.vel * delta
	_embers = _embers.filter(func(e): return e.life > 0.0 and e.pos.y > -20)
	while _embers.size() < 130 + int(50.0 * _breath):
		var from_crater := rng.randf() < 0.25 + 0.5 * _breath
		_embers.append(_new_ember(art(0.5 + rng.randf_range(-0.018, 0.018), 0.48) if from_crater \
				else Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.82, 1.0))))
	# what you drew hangs a while, then loosens and rises
	_strokes = _strokes.filter(func(p): return t - p.born < STROKE_LIFE)
	for p in _strokes:
		var loose := smoothstep(1.6, 5.0, t - p.born)
		if loose > 0.0:
			p.pos += Vector2(sin(t * 1.1 + p.seed) * 22.0, -34.0 - 20.0 * sin(p.seed * 7.0)) * loose * delta


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	var sc := size.y / 1080.0
	for e in _embers:
		var a := clampf(e.life / 2.0, 0.0, 1.0)
		var heat := clampf(e.life / 5.0, 0.0, 1.0)
		glow(ci, e.pos, e.r * 7.0 * sc, Color(1.0, 0.25 + 0.35 * heat, 0.05 + 0.15 * heat, 0.35 * a))
		glow(ci, e.pos, e.r * 2.2 * sc, Color(1.0, 0.45 + 0.45 * heat, 0.15 + 0.4 * heat * heat, a))
	for p in _strokes:
		var age: float = t - p.born
		var a := 1.0 - smoothstep(STROKE_LIFE - 3.0, STROKE_LIFE, age)
		var fresh := exp(-age * 0.8)
		glow(ci, p.pos, p.r * (15.0 + 8.0 * fresh) * sc, Color(1.0, 0.34, 0.09, 0.20 * a))
		glow(ci, p.pos, p.r * 7.5 * sc, Color(1.0, 0.58 + 0.3 * fresh, 0.24 + 0.45 * fresh, 0.8 * a))


func _spark(at: Vector2) -> void:
	if _strokes.size() > 520:
		_strokes.pop_front()
	_strokes.append({"pos": at + Vector2(rng.randf_range(-2, 2), rng.randf_range(-2, 2)), "born": t, "r": rng.randf_range(0.8, 1.15), "seed": rng.randf() * 40.0})
	_drawn += 1


func _on_press(pos: Vector2) -> void:
	_last = pos
	_run = 0.0
	if _over_crater():
		note("hum", 0, -13.0)
		_breaths += 1
		if _breaths == 1:
			hint = "Breathe in while you hold. Breathe out as you let go"
		return
	_spark(pos)
	note("bell", step_at(pos) - 4, -22.0)


func _on_release(_pos: Vector2) -> void:
	if _over_crater() and _breath > 0.5:
		note("breath", -3, -18.0)
		for i in 26:
			var e := _new_ember(art(0.5 + rng.randf_range(-0.015, 0.015), 0.475))
			e.vel = Vector2(rng.randf_range(-70, 70), -rng.randf_range(90, 240))
			_embers.append(e)


func _on_move(pos: Vector2, _rel: Vector2) -> void:
	if not mouse_down:
		return
	var gap := 6.5 * size.y / 1080.0
	while _last.distance_to(pos) > gap:
		_last = _last.move_toward(pos, gap)
		_spark(_last)
		_run += gap
		if _run > size.x * 0.09:
			_run = 0.0
			note("bell", step_at(_last) - 4, -23.0)
