extends LoadingVignette
## The Frostpeaks under the aurora: moonlit snow peaks, curtains of light
## that lean toward the cursor, and drifting snow. Click for a gust.

var _flakes: Array = []
var _flare := 0.0
var _gust := Vector2.ZERO
var _lean := 0.5


func _init() -> void:
	super()
	title = "The Frostpeaks"
	lore = pick([
		"Climbers say the lights over the peaks are the breath of something asleep under the ice.",
		"At Frostpeak Ledge the snow never melts, but the aurora keeps the dark from ever being total.",
		"Frost-tempered steel rings for a full minute when struck. Smiths at the outpost pay well for it.",
	])
	hint = "The lights lean toward you. Click for a gust of wind"
	tags = [&"frostpeaks", &"stonehorn", &"any"]


func _shader() -> String:
	return """
uniform float flare = 0.0;
uniform float lean = 0.5;
vec3 aurora(vec2 p, float asp) {
	vec3 acc = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float x = p.x + fi * 0.37;
		float y0 = 0.56 + fi * 0.05 + 0.07 * sin(x * 1.7 + t * 0.12 + fi * 2.0 + (lean - 0.5) * 3.0)
				+ 0.05 * fbm(vec2(x * 1.3 + t * 0.03, fi + seed));
		float dy = p.y - y0;
		float curtain = smoothstep(-0.015, 0.02, dy) * exp(-max(dy, 0.0) * (5.0 + fi * 2.0));
		float streak = 0.55 + 0.45 * noise(vec2(x * 70.0 + t * 0.6, fi * 3.0));
		streak *= 0.6 + 0.4 * noise(vec2(x * 9.0 - t * 0.2, fi));
		vec3 c = mix(vec3(0.2, 1.0, 0.55), vec3(0.2, 0.75, 0.9), fi * 0.4);
		c = mix(c, vec3(0.85, 0.35, 0.8), smoothstep(0.05, 0.3, dy));
		acc += c * curtain * streak * (0.55 - fi * 0.12);
	}
	return acc * (1.0 + flare * 1.4);
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec3 col = mix(vec3(0.06, 0.12, 0.2), vec3(0.01, 0.02, 0.06), smoothstep(0.2, 1.0, uv.y));
	col += vec3(0.9, 0.95, 1.0) * star_field(p, 200.0, 0.07);
	col += aurora(p, asp);
	// moon
	vec2 mp = vec2(asp * 0.8, 0.8);
	float md = length(p - mp);
	col += vec3(0.75, 0.85, 1.0) * exp(-md * 9.0) * 0.35;
	col = mix(col, vec3(0.95, 0.96, 1.0), (1.0 - smoothstep(0.03, 0.034, md)));
	// three ranks of peaks; the moon (upper right) lights the right-hand faces
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float k = fi / 2.0;
		float s = seed + fi * 21.0;
		float base = mix(0.3, 0.04, k);
		float amp = mix(0.2, 0.32, k);
		vec2 pk = peaks(p.x, s, mix(2.2, 1.0, k));
		vec2 pk2 = peaks(p.x + 0.3, s + 5.0, mix(4.4, 2.3, k));
		if (pk2.x * 0.62 > pk.x) { pk = vec2(pk2.x * 0.62, pk2.y); }
		float h = base + amp * pk.x;
		float depth = h - p.y;
		float snow_alt = base + amp * (0.42 + 0.2 * fbm(vec2(p.x * 10.0, s)));
		float snow = smoothstep(snow_alt - 0.004, snow_alt + 0.004, p.y);
		// streaks of snow down the gullies
		float gully = step(0.62, fbm(vec2(p.x * 26.0 + p.y * (pk.y - 0.5) * 30.0, s)));
		snow = max(snow, gully * smoothstep(snow_alt - amp * 0.3, snow_alt, p.y));
		vec3 rock = mix(vec3(0.15, 0.18, 0.3), vec3(0.05, 0.06, 0.11), k);
		rock *= mix(0.55, 1.0, smoothstep(base, base + amp * 0.6, p.y));
		rock = mix(rock, rock * 1.5 + vec3(0.03, 0.05, 0.08), pk.y * 0.6);
		vec3 sn = mix(vec3(0.38, 0.46, 0.66), vec3(0.86, 0.91, 1.0), pk.y);
		sn *= 0.9 + 0.1 * fbm(p * 30.0);
		vec3 mc = mix(rock, sn, snow);
		mc += aurora(vec2(p.x, h + 0.1), asp) * 0.12 * snow;
		mc = mix(mc, vec3(0.1, 0.17, 0.27), (1.0 - k) * 0.5);
		// a fine bright rim along lit ridgelines
		mc += vec3(0.5, 0.6, 0.8) * (1.0 - smoothstep(0.0, 0.004, depth)) * pk.y * 0.4;
		col = mix(col, mc, below(p.y, h));
	}
	// snowfield
	float g = 0.07 + 0.02 * fbm(vec2(p.x * 3.0, seed));
	col = mix(col, vec3(0.55, 0.62, 0.8) + aurora(vec2(p.x, 0.62), asp) * 0.08, below(uv.y, g));
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	for i in 260:
		_flakes.append({
			"pos": Vector2(rng.randf() * size.x, rng.randf() * size.y),
			"z": rng.randf_range(0.3, 1.0),
			"phase": rng.randf() * TAU,
			"vel": Vector2.ZERO,
		})


func _tick(delta: float) -> void:
	_flare = maxf(0.0, _flare - delta * 0.6)
	_gust = _gust.lerp(Vector2.ZERO, 1.0 - exp(-delta * 0.8))
	_lean = lerpf(_lean, mouse.x / maxf(size.x, 1.0), 1.0 - exp(-delta * 0.7))
	bg_material.set_shader_parameter("flare", _flare)
	bg_material.set_shader_parameter("lean", _lean)
	var sc := size.y / 1080.0
	for f in _flakes:
		var z: float = f.z
		var drift := Vector2(18.0 + sin(t * 0.8 + f.phase) * 14.0, 40.0) * z * sc
		f.vel = f.vel.lerp(Vector2.ZERO, 1.0 - exp(-delta * 1.5))
		f.pos += (drift + _gust * z + f.vel) * delta
		if f.pos.y > size.y + 10: f.pos = Vector2(rng.randf() * size.x, -10)
		if f.pos.x > size.x + 10: f.pos.x = -10
		if f.pos.x < -10: f.pos.x = size.x + 10
		if f.pos.y < -20: f.pos.y = size.y + 5


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	if art_mode and _flare > 0.0:
		for k in 6:
			glow(ci, size * Vector2((k + 0.5) / 6.0, 0.22), size.x * 0.14, Color(0.3, 1.0, 0.6, 0.3 * _flare))
	for f in _flakes:
		var z: float = f.z
		ci.draw_circle(f.pos, 0.6 + 2.0 * z, Color(0.8, 0.88, 1.0, 0.35 + 0.45 * z))
		if z > 0.85:
			glow(ci, f.pos, 9.0 * z, Color(0.7, 0.8, 1.0, 0.18))


func _on_press(pos: Vector2) -> void:
	_flare = 1.0
	_gust = Vector2((1.0 if pos.x < size.x * 0.5 else -1.0) * 260.0, -40.0)
	for f in _flakes:
		var d: Vector2 = f.pos - pos
		var l := maxf(d.length(), 10.0)
		if l < 300.0:
			f.vel += d / l * 260.0 * (1.0 - l / 300.0)
