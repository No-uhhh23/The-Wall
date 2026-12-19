extends LoadingVignette
## The Verdant Vale in spring: rolling hills, a far-off keep, big slow
## clouds and petals on the wind. The cursor parts the petals; click for a
## bloom.

var _petals: Array = []
var _gust := 0.0


func _init() -> void:
	super()
	title = "The Verdant Vale"
	lore = pick([
		"The Vale looks gentle. That is exactly what the things living in it want you to think.",
		"Every spring the petals drift up over the Wall, and the outpost children try to catch them.",
		"Shepherds' cairns mark safe paths through the Vale. Count them; sometimes there's one too many.",
	])
	hint = "The petals part around you. Click for a bloom"
	tags = [&"verdant", &"deepwood", &"any"]


func _shader() -> String:
	return """
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec3 col = mix(vec3(0.85, 0.92, 0.95), vec3(0.35, 0.6, 0.92), smoothstep(0.3, 1.0, uv.y));
	// big soft clouds
	vec2 cq = vec2(p.x * 1.2 + t * 0.008, p.y * 2.2);
	float c = fbm(cq + seed);
	float cm = smoothstep(0.52, 0.66, c) * smoothstep(0.45, 0.7, uv.y);
	float cshade = smoothstep(0.52, 0.75, fbm(cq + vec2(0.0, -0.08) + seed));
	vec3 cc = mix(vec3(0.75, 0.8, 0.9), vec3(1.0, 1.0, 0.98), cshade);
	col = mix(col, cc, cm);
	// rolling hills, far to near
	vec3 haze = vec3(0.75, 0.85, 0.9);
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float k = fi / 4.0;
		float s = seed + fi * 7.0;
		float base = mix(0.45, 0.08, k);
		float h = base + mix(0.04, 0.1, k) * (sin(p.x * mix(3.0, 1.4, k) + s) * 0.5 + 0.5) + 0.04 * fbm(vec2(p.x * 2.0, s));
		vec3 g = mix(vec3(0.42, 0.62, 0.32), vec3(0.28, 0.55, 0.22), hash(vec2(fi, s)));
		g = mix(g, vec3(0.7, 0.8, 0.35), smoothstep(h - 0.04, h, p.y) * 0.5);     // sunlit crests
		g *= 0.9 + 0.2 * fbm(vec2(p.x * 20.0, p.y * 40.0));
		// groves of round trees scattered over the slopes
		float f = mix(45.0, 11.0, k);
		vec2 tq = vec2(p.x * f + s, p.y * f * 1.6);
		vec2 tcell = floor(tq);
		vec2 tc = tcell + 0.5 + vec2(0.3, 0.12) * (vec2(hash(tcell + s), hash(tcell + s + 3.0)) - 0.5);
		float tr = 0.2 + 0.09 * hash(tcell + 7.0);
		vec2 dq = (tq - tc) * vec2(1.0, 1.0 / 1.6);
		float grove = smoothstep(0.52, 0.62, fbm(vec2(p.x * 2.4, fi * 4.0 + seed)));
		float present = step(0.55, hash(tcell + s + 9.0)) * grove * step(tc.y / (f * 1.6), h - 0.004);
		float tree = (1.0 - smoothstep(tr * 0.9, tr, length(dq))) * present;
		float th = hash(tcell + 11.0);
		vec3 tcol = mix(vec3(0.16, 0.36, 0.18), vec3(0.3, 0.52, 0.24), smoothstep(-0.12, 0.15, dq.y));   // lit tops
		tcol = mix(tcol, vec3(0.95, 0.7, 0.78), step(0.93, th));
		g = mix(g, tcol, tree);
		g = mix(g, haze, (1.0 - k) * 0.55);
		col = mix(col, g, below(p.y, h + 0.02 * tree));
		// a distant keep on the second ridge
		if (i == 1) {
			float kx = asp * (0.25 + 0.5 * hash(vec2(seed, 4.0)));
			float kw = abs(p.x - kx);
			float keep = step(kw, 0.012) * below(p.y, h + 0.07) + step(abs(kw - 0.02), 0.005) * below(p.y, h + 0.09);
			keep *= step(h - 0.02, p.y);
			col = mix(col, mix(vec3(0.6, 0.62, 0.7), haze, 0.3), clamp(keep, 0.0, 1.0));
		}
	}
	// wildflowers in the foreground
	vec2 fg = vec2(p.x * 160.0, p.y * 260.0);
	float fh = hash(floor(fg) + seed);
	float fl = step(0.86, fh) * (1.0 - smoothstep(0.2, 0.32, length(fract(fg) - 0.5))) * (1.0 - smoothstep(0.06, 0.16, p.y));
	vec3 fc = mix(vec3(1.0, 0.95, 0.6), vec3(1.0, 0.6, 0.75), step(0.93, fh));
	fc = mix(fc, vec3(0.7, 0.75, 1.0), step(0.97, fh));
	col = mix(col, fc, fl);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	for i in 150:
		_petals.append(_petal(Vector2(rng.randf() * size.x, rng.randf() * size.y)))


func _petal(at: Vector2) -> Dictionary:
	return {"pos": at, "vel": Vector2.ZERO, "rot": rng.randf() * TAU, "spin": rng.randf_range(-3, 3),
			"flip": rng.randf() * TAU, "r": rng.randf_range(3.0, 7.0),
			"col": pick([Color(1.0, 0.78, 0.85), Color(1.0, 0.92, 0.95), Color(1.0, 0.68, 0.78), Color(0.98, 0.96, 0.85)])}


func _tick(delta: float) -> void:
	_gust = maxf(0.0, _gust - delta * 0.5)
	var wind := Vector2(70.0 + 50.0 * sin(t * 0.3) + _gust * 200.0, 18.0 + 10.0 * sin(t * 0.7))
	var reach := 150.0 * size.y / 1080.0
	for p in _petals:
		var d: Vector2 = p.pos - mouse
		var l := d.length()
		var push := Vector2.ZERO
		if l < reach and l > 1.0:
			push = d / l * 420.0 * (1.0 - l / reach)
		p.vel = p.vel.lerp(wind + Vector2(0, sin(t * 2.0 + p.flip) * 25.0) + push, 1.0 - exp(-delta * 2.0))
		p.pos += p.vel * delta
		p.rot += p.spin * delta
		p.flip += delta * 3.0
		if p.pos.x > size.x + 20 or p.pos.y > size.y + 20:
			p.pos = Vector2(-20, rng.randf() * size.y * 0.9)
		if p.pos.x < -40:
			p.pos.x = size.x + 10


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if additive:
		return
	for p in _petals:
		var r: float = p.r
		var sx := absf(cos(p.flip)) * 0.8 + 0.2
		var c: Color = p.col
		ci.draw_set_transform(p.pos, p.rot, Vector2(sx, 1.0))
		ci.draw_colored_polygon(PackedVector2Array([Vector2(0, -r), Vector2(r * 0.55, -r * 0.2), Vector2(r * 0.35, r * 0.6),
				Vector2(0, r * 0.8), Vector2(-r * 0.35, r * 0.6), Vector2(-r * 0.55, -r * 0.2)]), c)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _on_press(pos: Vector2) -> void:
	_gust = 1.0
	for i in 28:
		var p := _petal(pos)
		p.vel = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(80, 300)
		_petals.append(p)
	if _petals.size() > 320:
		_petals = _petals.slice(_petals.size() - 320)
