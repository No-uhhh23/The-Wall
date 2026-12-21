extends LoadingVignette
## Deepwood at dusk: ranks of old trunks in mist and slanting light, and
## fireflies that drift toward the cursor. Click to scatter them.

var _flies: Array = []


func _init() -> void:
	super()
	title = "The Deepwood"
	lore = pick([
		"The trees here are older than the Wall. Some say they remember what was before it.",
		"Follow the fireflies and you'll find water. Follow them too far and you won't find your way back.",
		"Deepwood moss glows faintly blue. Old hunters dry it for lantern wicks.",
	])
	hint = "The fireflies follow you. Click to scatter them"
	tags = [&"deepwood", &"verdant", &"any"]


func _shader() -> String:
	return """
float trunks(vec2 p, float freq, float s, float wmax) {
	float x = p.x * freq + s;
	float lean = (hash(vec2(floor(x), s)) - 0.5) * 0.35;
	x += p.y * lean * freq * 0.12;
	float c = floor(x);
	float f = fract(x);
	float h = hash(vec2(c, s + 1.0));
	float w = mix(0.06, wmax, hash(vec2(c, s + 2.0)));
	float cx = 0.25 + 0.5 * h;
	float present = step(0.25, hash(vec2(c, s + 3.0)));
	float d = abs(f - cx);
	// roots flare out near the ground
	w *= 1.0 + 1.6 * exp(-p.y * 14.0);
	float aa = freq * 1.5 / res.x;
	return smoothstep(w + aa, w - aa, d) * present;
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec2 m = vec2(mouse.x * asp, mouse.y);
	vec3 deep = vec3(0.01, 0.03, 0.035);
	vec3 far = vec3(0.36, 0.52, 0.42);
	// light pooled deep in the wood
	vec2 heart = vec2(asp * (0.4 + 0.2 * hash(vec2(seed, 1.0))), 0.42);
	float hl = exp(-length((p - heart) * vec2(0.7, 1.0)) * 2.2);
	vec3 col = mix(vec3(0.05, 0.13, 0.13), vec3(0.78, 0.86, 0.55), hl);
	// god rays from the upper left
	vec2 rd = normalize(vec2(0.55, -1.0));
	float ray = fbm3(vec2(dot(p, vec2(-rd.y, rd.x)) * 9.0 + seed, t * 0.05));
	float rays = smoothstep(0.5, 0.85, ray) * smoothstep(0.0, 0.9, uv.y) * 0.5;
	// six ranks of trunks, far to near
	for (int i = 0; i < 6; i++) {
		float fi = float(i);
		float k = fi / 5.0;
		float freq = mix(22.0, 2.0, k);
		vec2 pp = p + vec2((m.x - asp * 0.5) * 0.02 * (k + 0.1), 0.0);
		float tm = trunks(pp, freq, seed + fi * 13.0, mix(0.08, 0.2, k));
		vec3 tc = mix(far * (0.6 + 0.6 * hl), deep, pow(k, 0.5));
		tc += vec3(0.6, 0.75, 0.4) * rays * (1.0 - k) * 0.3;
		tc *= 0.85 + 0.3 * fbm(vec2(pp.x * freq * 6.0, pp.y * 18.0)) * k;
		// moss-lit edge on the near trunks
		col = mix(col, tc, tm);
		float mist = (1.0 - smoothstep(0.0, 0.5, uv.y)) * fbm(vec2(p.x * 2.0 + t * 0.015 * (fi + 1.0), p.y * 6.0 + fi)) * (1.0 - k);
		col = mix(col, vec3(0.55, 0.72, 0.6), mist * 0.4);
	}
	col += vec3(0.85, 0.9, 0.55) * rays * 0.3;
	// canopy closing in at the top
	float ctop = 0.8 + 0.12 * fbm(vec2(p.x * 3.0, seed)) - 0.06 * fbm(p * 14.0);
	col = mix(col, vec3(0.01, 0.035, 0.035), smoothstep(ctop - 0.04, ctop + 0.06, uv.y) * 0.95);
	// forest floor: ferns and glowing moss
	float g = 0.16 + 0.03 * fbm(vec2(p.x * 4.0, seed + 5.0)) + 0.025 * pow(noise(vec2(p.x * 38.0, seed)), 2.0) + 0.015 * pow(noise(vec2(p.x * 90.0, 3.0)), 3.0);
	float floor_m = below(uv.y, g);
	float moss = smoothstep(0.62, 0.8, fbm(p * vec2(30.0, 60.0) + seed)) * floor_m;
	col = mix(col, vec3(0.012, 0.03, 0.03), floor_m);
	col += vec3(0.2, 0.6, 0.75) * moss * (0.5 + 0.5 * sin(t * 1.3 + p.x * 9.0)) * 0.5;
	// the cursor's own soft light
	col += vec3(0.5, 0.65, 0.3) * exp(-length(p - m) * 5.0) * 0.12;
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	for i in 110:
		_flies.append({
			"pos": art(rng.randf(), rng.randf_range(0.25, 0.95)),
			"vel": Vector2.ZERO,
			"phase": rng.randf() * TAU,
			"blink": rng.randf_range(0.6, 1.6),
			"seed": rng.randf() * 100.0,
			"near": rng.randf() < 0.25,
		})


func _tick(delta: float) -> void:
	var reach := 320.0 * size.y / 1080.0
	for f in _flies:
		var s: float = f.seed
		var wander := Vector2(sin(t * 0.7 + s) + sin(t * 1.9 + s * 2.0) * 0.5,
				cos(t * 0.6 + s * 1.3) + sin(t * 1.4 + s * 0.7) * 0.5) * 22.0
		var to_m: Vector2 = mouse - f.pos
		var d := to_m.length()
		if d < reach and d > 1.0:
			# drift in, then circle
			wander += to_m / d * 45.0 * (1.0 - d / reach) + Vector2(-to_m.y, to_m.x) / d * 30.0 * (1.0 - d / reach)
		f.vel = f.vel.lerp(wander, 1.0 - exp(-delta * 1.2))
		f.pos += f.vel * delta
		if f.pos.x < -30: f.pos.x = size.x + 20
		if f.pos.x > size.x + 30: f.pos.x = -20
		# no hard ceiling or floor (they used to pile up along one line): a soft
		# pull back into the wood, and they dim as they rise into the canopy
		var top := size.y * 0.18
		var bottom := size.y * 0.96
		if f.pos.y < top:
			f.vel.y += (top - f.pos.y) * 2.0 * delta
		elif f.pos.y > bottom:
			f.vel.y -= (f.pos.y - bottom) * 2.0 * delta


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	for f in _flies:
		var b := pow(maxf(0.0, sin(t * f.blink + f.phase)), 2.0) * 0.85 + 0.15
		b *= smoothstep(-0.02, 0.2, f.pos.y / size.y)   # lost among the leaves up top
		var sc := 1.6 if f.near else 1.0
		glow(ci, f.pos, 26.0 * sc, Color(0.6, 0.95, 0.3, 0.28 * b))
		glow(ci, f.pos, 4.0 * sc, Color(1.0, 1.0, 0.7, 0.95 * b))


func _on_press(pos: Vector2) -> void:
	for f in _flies:
		var d: Vector2 = f.pos - pos
		var l := maxf(d.length(), 8.0)
		if l < 420.0:
			f.vel += d / l * 380.0 * (1.0 - l / 420.0)
			f.phase = -t * f.blink + PI * 0.5   # flash bright as they flee
