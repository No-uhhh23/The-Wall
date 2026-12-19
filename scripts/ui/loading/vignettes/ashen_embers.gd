extends LoadingVignette
## The Ashen Reach: a smouldering volcano, lava threading the black plain,
## and embers that swirl around the cursor. Click to make the mountain roar.

var _embers: Array = []
var _flare := 0.0


func _init() -> void:
	super()
	title = "The Ashen Reach"
	lore = pick([
		"Nothing grows in the Reach, but everything that lives there is very, very hard to kill.",
		"Ember-forged blades keep a little of the mountain's heat. Sheathe them with care.",
		"When the mountain breathes out, the whole Reach goes quiet. Even the monsters.",
	])
	hint = "Embers swirl around you. Click to wake the mountain"
	tags = [&"ashen", &"any"]


func _shader() -> String:
	return """
uniform float flare = 0.0;
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec2 crater = vec2(asp * 0.5, 0.52);
	float boom = flare;
	// smoke-filled sky lit from below
	vec3 col = mix(vec3(0.35, 0.1, 0.06), vec3(0.05, 0.03, 0.04), smoothstep(0.1, 0.9, uv.y));
	vec2 sm = vec2(p.x * 1.4, p.y * 1.8 - t * 0.03);
	float smoke = fbm(sm + fbm(sm * 1.5 + t * 0.02) + seed);
	float plume = exp(-abs(p.x - crater.x - (p.y - crater.y) * 0.25) * 2.5) * smoothstep(crater.y - 0.02, crater.y + 0.1, p.y);
	vec3 smc = mix(vec3(0.08, 0.05, 0.05), vec3(0.75, 0.3, 0.1), (1.0 - smoothstep(0.2, 0.9, p.y - crater.y)) * plume);
	col = mix(col, smc, smoothstep(0.35, 0.75, smoke) * (0.55 + plume * 0.4));
	col += vec3(1.0, 0.4, 0.1) * exp(-length((p - crater) * vec2(1.0, 1.6)) * 4.0) * (0.5 + boom * 1.5);
	// the volcano: concave slopes, a broken crater lip, lava runnels
	float vx = abs(p.x - crater.x);
	float vxo = max(vx - 0.045, 0.0);
	float vh = 0.16 + (crater.y - 0.16) * exp(-vxo * 3.4) + 0.012 * fbm(vec2(p.x * 14.0, seed)) - 0.012 * (1.0 - smoothstep(0.0, 0.04, vx));
	float volc = below(p.y, vh);
	float down = crater.y - p.y;
	float ang = (p.x - crater.x) / max(down + 0.08, 0.02);
	float runnel = pow(abs(sin(ang * 9.0 + fbm(vec2(ang * 2.0, p.y * 4.0 + seed)) * 3.0)), 60.0);
	runnel *= smoothstep(0.35, 0.6, fbm(vec2(ang * 3.0, p.y * 10.0) + seed)) * exp(-down * 3.0);
	vec3 vc = mix(vec3(0.05, 0.035, 0.045), vec3(0.15, 0.08, 0.07), fbm(p * vec2(10.0, 24.0)));
	vc *= 0.75 + 0.5 * step(crater.x, p.x);          // the lit flank faces the glow of the river
	vc += vec3(1.0, 0.38, 0.06) * runnel * (1.2 + boom);
	vc += vec3(1.0, 0.45, 0.1) * exp(-(vh - p.y) * 45.0) * 0.35 * (1.0 - smoothstep(0.0, 0.2, vx));
	col = mix(col, vc, volc);
	// obsidian spires
	float sx = p.x * 7.0 + seed;
	float sc = floor(sx);
	float sf = fract(sx) - 0.5;
	float sp_h = (0.18 + 0.2 * hash(vec2(sc, 1.0))) * step(0.55, hash(vec2(sc, 2.0)));
	float spire = step(abs(sf), 0.12 * (1.0 - p.y / max(sp_h, 0.001))) * step(p.y, sp_h);
	col = mix(col, vec3(0.03, 0.02, 0.04) + vec3(0.3, 0.1, 0.05) * step(0.0, sf) * 0.4, spire);
	// black plain with a glowing lava river
	float g = 0.16 + 0.02 * fbm(vec2(p.x * 3.0, seed + 3.0));
	float plain = below(p.y, g);
	vec3 pc = mix(vec3(0.05, 0.035, 0.04), vec3(0.12, 0.06, 0.05), fbm(p * vec2(12.0, 40.0)));
	float riv = 0.09 + 0.035 * sin(p.x * 2.6 + seed) + 0.02 * fbm(vec2(p.x * 5.0, 1.0));
	float rd = abs(p.y - riv);
	float flow = fbm(vec2(p.x * 14.0 - t * 0.4, p.y * 30.0));
	vec3 lava = mix(vec3(1.0, 0.25, 0.02), vec3(1.0, 0.85, 0.3), smoothstep(0.4, 0.8, flow));
	pc = mix(pc, lava, 1.0 - smoothstep(0.004, 0.009, rd));
	pc += vec3(1.0, 0.35, 0.05) * exp(-rd * 60.0) * 0.5;
	col = mix(col, pc, plain);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _new_ember(at: Vector2, burst := false) -> Dictionary:
	var v := Vector2(rng.randf_range(-15, 15), -rng.randf_range(30, 90))
	if burst:
		v = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(60, 320)
	return {"pos": at, "vel": v, "life": rng.randf_range(2.5, 7.0), "max": 7.0,
			"r": rng.randf_range(1.0, 2.6), "seed": rng.randf() * 40.0}


func _setup() -> void:
	for i in 170:
		var e := _new_ember(Vector2(rng.randf() * size.x, rng.randf_range(0.2, 1.0) * size.y))
		e.life = rng.randf_range(0.5, 7.0)
		_embers.append(e)


func _tick(delta: float) -> void:
	_flare = maxf(0.0, _flare - delta * 0.5)
	bg_material.set_shader_parameter("flare", _flare)
	var reach := 260.0 * size.y / 1080.0
	for e in _embers:
		e.life -= delta
		var s: float = e.seed
		var turb := Vector2(sin(t * 1.3 + s) * 30.0, cos(t * 1.1 + s * 1.7) * 10.0)
		var to_m: Vector2 = mouse - e.pos
		var d := to_m.length()
		if d < reach and d > 2.0:
			var k := 1.0 - d / reach
			turb += Vector2(-to_m.y, to_m.x) / d * 160.0 * k + to_m / d * 40.0 * k
		e.vel = e.vel.lerp(Vector2(0, -55) + turb, 1.0 - exp(-delta * 1.4))
		e.pos += e.vel * delta
	_embers = _embers.filter(func(e): return e.life > 0.0 and e.pos.y > -20)
	while _embers.size() < 170:
		var from_crater := rng.randf() < 0.35
		var at := Vector2(size.x * 0.5 + rng.randf_range(-40, 40), size.y * 0.5) if from_crater \
				else Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.82, 1.0))
		_embers.append(_new_ember(at))


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	if art_mode and _flare > 0.0:
		glow(ci, size * Vector2(0.5, 0.48), 380.0, Color(1.0, 0.45, 0.1, 0.6 * _flare))
	for e in _embers:
		var a := clampf(e.life / 2.0, 0.0, 1.0)
		var heat := clampf(e.life / 5.0, 0.0, 1.0)
		var c := Color(1.0, 0.35 + 0.5 * heat, 0.1 + 0.3 * heat * heat, a)
		glow(ci, e.pos, e.r * 7.0, Color(c.r, c.g * 0.7, c.b * 0.5, 0.35 * a))
		ci.draw_circle(e.pos, e.r, c)


func _on_press(pos: Vector2) -> void:
	_flare = 1.0
	for i in 50:
		_embers.append(_new_ember(pos, true))
	for i in 40:
		_embers.append(_new_ember(Vector2(size.x * 0.5, size.y * 0.48), true))
