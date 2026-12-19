extends LoadingVignette
## The Sunscar Badlands: banded mesas, dunes and heat shimmer. Hold and
## drag to move the sun across the sky; the whole land changes colour.

var _sun := Vector2(0.7, 0.3)      # uv, y up
var _target := Vector2(0.7, 0.3)
var _sand: Array = []
var _birds: Array = []


func _init() -> void:
	super()
	title = "The Sunscar Badlands"
	lore = pick([
		"The mesas are the stumps of mountains the sun wore down. The sun is not finished.",
		"Carry water, wear white, and never sleep in a dry riverbed.",
		"Sunscar glass forms where lightning hits the dunes. Relic hunters sell it as 'storm-tears'.",
	])
	hint = "Hold and drag to move the sun"
	tags = [&"sunscar", &"any"]
	_sun = Vector2(rng.randf_range(0.2, 0.8), rng.randf_range(0.18, 0.45))
	_target = _sun


func _shader() -> String:
	return """
uniform vec2 sun = vec2(0.7, 0.3);
float mesa(float x, float s, float base, float amp, float freq) {
	float cx = x * freq;
	float c = floor(cx);
	float best = 0.0;
	for (int k = -1; k <= 1; k++) {
		float cc = c + float(k);
		float present = step(0.3, hash(vec2(cc, s + 4.0)));
		float w = 0.12 + 0.28 * hash(vec2(cc, s));
		float hgt = 0.45 + 0.55 * hash(vec2(cc, s + 1.0));
		float ctr = cc + 0.5 + (hash(vec2(cc, s + 2.0)) - 0.5) * 0.4;
		float d = abs(cx - ctr);
		float cliff = clamp((w - d) * 9.0, 0.0, 1.0);
		float skirt = clamp((w + 0.3 - d) * 1.6, 0.0, 1.0);
		best = max(best, present * hgt * max(cliff, skirt * skirt * 0.38));
	}
	return base + amp * best + 0.006 * fbm(vec2(x * freq * 10.0, s));
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec2 sp = vec2(sun.x * asp, sun.y);
	float sh = clamp(sun.y, 0.0, 1.0);          // how high the sun is
	float dusk = 1.0 - smoothstep(0.08, 0.45, sh);
	float night = 1.0 - smoothstep(-0.02, 0.12, sh);
	vec3 zen = mix(vec3(0.25, 0.5, 0.85), vec3(0.2, 0.15, 0.4), dusk);
	vec3 hor = mix(vec3(1.0, 0.85, 0.6), vec3(1.0, 0.38, 0.2), dusk);
	zen = mix(zen, vec3(0.03, 0.03, 0.1), night);
	hor = mix(hor, vec3(0.25, 0.1, 0.2), night);
	vec3 col = mix(hor, zen, smoothstep(0.1, 0.85, uv.y));
	float sd = length(p - sp);
	col += mix(vec3(1.0, 0.85, 0.5), vec3(1.0, 0.45, 0.2), dusk) * (exp(-sd * 4.0) * 0.6 + exp(-sd * 18.0) * 0.6);
	col = mix(col, vec3(1.0, 0.95, 0.8), 1.0 - smoothstep(0.035, 0.04, sd));
	col += vec3(0.9) * star_field(p, 180.0, 0.07) * night * smoothstep(0.3, 0.9, uv.y);
	// heat shimmer near the ground
	float shim = sin(uv.y * 320.0 + t * 4.0) * 0.0012 * (1.0 - smoothstep(0.15, 0.45, uv.y)) * (1.0 - dusk);
	// three ranks of mesas
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float k = fi / 2.0;
		float x = p.x + shim;
		float s = seed + fi * 17.0;
		float base = mix(0.26, 0.1, k);
		float amp = mix(0.12, 0.26, k);
		float freq = mix(5.0, 2.4, k);
		float h = mesa(x, s, base, amp, freq);
		float hr = mesa(x + 0.004, s, base, amp, freq);
		// which way the cliff face leans versus the sun
		float face = clamp((hr - h) * 400.0 * sign(sp.x - p.x + 0.0001), -1.0, 1.0);
		float bands = 0.5 + 0.5 * sin(p.y * 140.0 + fbm(vec2(p.x * 4.0, p.y * 10.0 + s)) * 6.0);
		vec3 rock = mix(vec3(0.62, 0.28, 0.16), vec3(0.85, 0.48, 0.28), bands);
		rock *= mix(vec3(0.6, 0.5, 0.7), vec3(1.15, 1.0, 0.85), 0.5 + 0.5 * face);
		rock = mix(rock, rock * vec3(1.0, 0.7, 0.6), dusk * 0.5);
		rock = mix(rock, vec3(0.08, 0.05, 0.1), night * 0.8);
		rock = mix(rock, hor, (1.0 - k) * 0.5);
		col = mix(col, rock, below(p.y, h));
	}
	// dunes
	float dn = 0.06 + 0.03 * sin(p.x * 3.0 + seed) + 0.02 * sin(p.x * 7.3 + seed * 2.0);
	float crest = abs(fract(p.x * 1.8 + seed) - 0.5);
	vec3 dc = mix(vec3(0.95, 0.68, 0.4), vec3(0.6, 0.35, 0.3), step(0.5, fract(p.x * 1.8 + seed + (sp.x - p.x) * 0.1)));
	dc = mix(dc, vec3(0.1, 0.07, 0.12), night * 0.8);
	dc = mix(dc, dc * vec3(1.0, 0.7, 0.6), dusk * 0.4);
	col = mix(col, dc, below(p.y, dn));
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	for i in 90:
		_sand.append({"pos": Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.7, 1.0)),
				"v": rng.randf_range(60.0, 160.0), "phase": rng.randf() * TAU})
	for i in 3:
		_birds.append({"c": Vector2(size.x * rng.randf_range(0.2, 0.8), size.y * rng.randf_range(0.15, 0.35)),
				"r": rng.randf_range(40.0, 110.0), "phase": rng.randf() * TAU, "sp": rng.randf_range(0.3, 0.6)})


func _tick(delta: float) -> void:
	if mouse_down:
		_target = uv_of(mouse)
		_target.y = clampf(_target.y, -0.05, 0.92)
	_sun = _sun.lerp(_target, 1.0 - exp(-delta * 3.0))
	bg_material.set_shader_parameter("sun", _sun)
	for s in _sand:
		s.pos.x += s.v * delta
		s.pos.y += sin(t * 2.0 + s.phase) * 8.0 * delta
		if s.pos.x > size.x + 20:
			s.pos = Vector2(-20, size.y * rng.randf_range(0.7, 1.0))


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var night := 1.0 - smoothstep(-0.02, 0.12, _sun.y)
	if additive and art_mode:
		var sp := Vector2(_sun.x, 1.0 - _sun.y) * size
		glow(ci, sp, 420.0, Color(1.0, 0.6, 0.3, 0.35))
		glow(ci, sp, 60.0, Color(1.0, 0.95, 0.8, 0.9))
	if additive:
		for s in _sand:
			ci.draw_line(s.pos, s.pos - Vector2(26, 0), Color(1.0, 0.8, 0.55, 0.12 * (1.0 - night)), 1.5, true)
	else:
		for b in _birds:
			var a: float = t * b.sp + b.phase
			var p: Vector2 = b.c + Vector2(cos(a) * b.r, sin(a) * b.r * 0.35)
			var flap := sin(t * 5.0 + b.phase) * 4.0
			var col := Color(0.12, 0.06, 0.08, 0.85)
			ci.draw_polyline(PackedVector2Array([p + Vector2(-11, -flap), p + Vector2(-4, 0), p, p + Vector2(4, 0), p + Vector2(11, -flap)]), col, 2.0, true)


func _on_press(pos: Vector2) -> void:
	_target = uv_of(pos)
