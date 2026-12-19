extends LoadingVignette
## The cliff's edge at golden hour: the sea of cloud rolling out to far
## peaks. Hold to raise the wind; click to loose a wind ribbon.

var _wind := 0.0
var _flow := 0.0
var _ribbons: Array = []
var _auto := 1.0


func _init() -> void:
	super()
	title = "The Edge of the World"
	lore = pick([
		"Below the outpost there is only cloud. Some days it parts, and nobody talks about what they saw.",
		"The wind off the cliff carries seeds from lands no map has a name for.",
		"Guides tie a ribbon to the railing for every climber they bring up. The railing is mostly ribbon now.",
	])
	hint = "Hold to call the wind. Click to loose a wind ribbon"
	tags = [&"outpost", &"title", &"verdant", &"stonehorn", &"any"]


func _shader() -> String:
	return """
uniform float flow = 0.0;
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec2 sun = vec2(asp * 0.62, 0.36);
	vec3 col = mix(vec3(1.0, 0.72, 0.42), vec3(0.32, 0.5, 0.72), smoothstep(0.3, 1.0, uv.y));
	col = mix(col, vec3(0.12, 0.2, 0.42), smoothstep(0.75, 1.1, uv.y));
	float sd = length((p - sun) * vec2(1.0, 1.3));
	col += vec3(1.0, 0.75, 0.4) * (exp(-sd * 3.5) * 0.7 + exp(-sd * 20.0) * 0.8);
	col = mix(col, vec3(1.0, 0.95, 0.85), 1.0 - smoothstep(0.03, 0.034, length(p - sun)));
	// long golden cloud streaks
	float cs = fbm(vec2(p.x * 1.3 - flow * 0.2, p.y * 7.0 + seed));
	col = mix(col, vec3(1.0, 0.8, 0.6), smoothstep(0.55, 0.8, cs) * (1.0 - smoothstep(0.45, 0.95, uv.y)) * 0.5);
	// far peaks in haze, sun-side faces warm
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float k = fi / 2.0;
		float s = seed + fi * 9.0;
		vec2 pk = peaks(p.x, s, mix(3.0, 1.8, k));
		float h = mix(0.4, 0.34, k) + mix(0.1, 0.17, k) * pk.x;
		float facing = (sun.x > p.x) ? pk.y : 1.0 - pk.y;
		vec3 pc = mix(vec3(0.48, 0.42, 0.62), vec3(1.0, 0.72, 0.55), facing * 0.7);
		pc += vec3(1.0, 0.85, 0.6) * (1.0 - smoothstep(0.0, 0.004, h - p.y)) * 0.3;
		pc = mix(pc, vec3(0.98, 0.74, 0.6), mix(0.55, 0.22, k));
		col = mix(col, pc, below(p.y, h));
	}
	// the sea of cloud: rounded billows in four rolling ranks
	for (int i = 0; i < 4; i++) {
		float fi = float(i);
		float k = fi / 3.0;
		float s = seed + 30.0 + fi * 13.0;
		float x = p.x - flow * mix(0.3, 1.6, k);
		float level = mix(0.33, 0.05, k);
		float top = level + billow(x, s, mix(22.0, 6.0, k)) * 0.9 + billow(x + 0.37, s + 3.0, mix(48.0, 13.0, k)) * 0.6 + 0.004 * fbm(vec2(x * 40.0, s));
		float depth = top - p.y;
		float lit = exp(-depth * mix(90.0, 30.0, k));
		vec3 shade = mix(vec3(0.58, 0.48, 0.66), vec3(0.42, 0.34, 0.52), k);
		vec3 cc = mix(shade, vec3(1.0, 0.84, 0.66), lit);
		cc += vec3(1.0, 0.65, 0.35) * exp(-abs(p.x - sun.x) * 2.5) * lit * 0.35;
		cc *= 0.94 + 0.06 * fbm(vec2(x * 20.0, p.y * 30.0));
		cc = mix(cc, col, (1.0 - k) * 0.3);
		col = mix(col, cc, below(p.y, top));
	}
	// the cliff edge in the lower left, with grass along its lip
	float lip = 0.27 + 0.01 * fbm(vec2(p.x * 12.0, 4.0)) + 0.008 * step(0.55, noise(vec2(p.x * 300.0, 2.0)));
	float edge_x = 0.36 + 0.04 * fbm(vec2(p.y * 9.0, seed)) - (0.27 - p.y) * 0.35;
	float cliff = below(p.y, lip) * below(p.x, edge_x);
	vec3 cc2 = mix(vec3(0.07, 0.05, 0.09), vec3(0.22, 0.13, 0.12), fbm(p * vec2(10.0, 30.0)));
	cc2 += vec3(1.0, 0.6, 0.3) * (1.0 - smoothstep(0.0, 0.01, edge_x - p.x)) * 0.25;
	col = mix(col, cc2, cliff);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _tick(delta: float) -> void:
	_wind = lerpf(_wind, 1.0 if mouse_down else 0.0, 1.0 - exp(-delta * 1.5))
	_flow += delta * (0.02 + _wind * 0.25)
	bg_material.set_shader_parameter("flow", _flow)
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(1.5, 3.2) / (1.0 + _wind * 2.0)
		_ribbon(Vector2(-20, size.y * rng.randf_range(0.2, 0.75)))
	for r in _ribbons:
		r.age += delta
		var a: float = r.age
		# drift right, with an occasional loop
		var v := Vector2(r.speed * (1.0 + _wind), sin(a * 1.4 + r.phase) * 40.0)
		if a > r.loop_at and a < r.loop_at + 1.2:
			var la: float = (a - r.loop_at) / 1.2 * TAU
			v = Vector2(cos(la), -sin(la)) * r.speed * 1.4
		r.head += v * delta
		r.pts.append(r.head)
		if r.pts.size() > 46:
			r.pts.pop_front()
	_ribbons = _ribbons.filter(func(r): return r.head.x < size.x + 400 and r.age < 20.0)


func _ribbon(at: Vector2) -> void:
	_ribbons.append({"head": at, "pts": [], "age": 0.0, "speed": rng.randf_range(160, 260),
			"phase": rng.randf() * TAU, "loop_at": rng.randf_range(1.0, 4.0) if rng.randf() < 0.6 else 99.0})


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	for r in _ribbons:
		var a := clampf(r.age * 2.0, 0.0, 1.0)
		trail(ci, r.pts, Color(1.0, 0.95, 0.85, 0.55 * a), 3.0)
		if r.pts.size() > 0:
			glow(ci, r.head, 10.0, Color(1.0, 0.9, 0.7, 0.4 * a))


func _on_press(pos: Vector2) -> void:
	_ribbon(pos)
