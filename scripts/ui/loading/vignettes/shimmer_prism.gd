extends LoadingVignette
## The Shimmerglass Wilds: crystal spires on a violet plain and a floating
## prism. The cursor is the light: move it and the rainbow swings.

var _motes: Array = []
var _light := Vector2(0.25, 0.7)


func _init() -> void:
	super()
	title = "The Shimmerglass Wilds"
	lore = pick([
		"The crystals grow a finger's width a century. Some of them are taller than the Wall.",
		"Break a shimmerglass shard and it sings. Break a big one and something answers.",
		"Wayfarers read the Wilds by colour: blue is water, gold is safe, red means run.",
	])
	hint = "You are the light. Move to bend the rainbow, click for crystal motes"
	tags = [&"shimmer", &"any"]


func _shader() -> String:
	return """
uniform vec2 light = vec2(0.25, 0.7);
vec3 spectrum(float x) {
	x = clamp(x, 0.0, 1.0);
	return clamp(vec3(
		abs(x * 6.0 - 3.0) - 1.0,
		2.0 - abs(x * 6.0 - 2.0),
		2.0 - abs(x * 6.0 - 4.0)), 0.0, 1.0);
}
float tri(vec2 p, vec2 c, float r, float rot) {
	vec2 q = p - c;
	float cs = cos(rot), sn = sin(rot);
	q = vec2(cs * q.x - sn * q.y, sn * q.x + cs * q.y);
	float k = sqrt(3.0);
	q.x = abs(q.x) - r;
	q.y = q.y + r / k;
	if (q.x + k * q.y > 0.0) q = vec2(q.x - k * q.y, -k * q.x - q.y) / 2.0;
	q.x -= clamp(q.x, -2.0 * r, 0.0);
	return -length(q) * sign(q.y);
}
float segd(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a, ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h);
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec2 L = vec2(light.x * asp, light.y);
	vec2 C = vec2(asp * 0.5, 0.56 + 0.012 * sin(t * 0.8));
	vec3 col = mix(vec3(0.55, 0.42, 0.7), vec3(0.08, 0.06, 0.2), smoothstep(0.15, 0.95, uv.y));
	col += vec3(0.9, 0.85, 1.0) * star_field(p, 170.0, 0.06) * smoothstep(0.5, 0.95, uv.y);
	// aurora-like sheen
	col += vec3(0.4, 0.3, 0.8) * smoothstep(0.5, 0.9, fbm(vec2(p.x * 2.0 + t * 0.02, p.y * 4.0 + seed))) * 0.2;
	// incoming beam
	float bd = segd(p, L, C);
	col += vec3(1.0, 0.97, 0.9) * exp(-bd * 140.0) * 0.8 + vec3(0.9, 0.85, 1.0) * exp(-bd * 25.0) * 0.12;
	// rainbow fan leaving the prism, away from the light
	vec2 dir = normalize(C - L);
	vec2 q = p - C;
	float along = dot(q, dir);
	float ang = atan(dot(q, vec2(-dir.y, dir.x)), along);
	float spread = 0.32;
	float fan = (1.0 - smoothstep(spread * 0.85, spread, abs(ang))) * step(0.0, along) * exp(-along * 0.9);
	vec3 rainbow = spectrum(ang / spread * 0.5 + 0.5) * fan * (0.75 + 0.25 * noise(vec2(along * 30.0 - t * 2.0, ang * 40.0)));
	col += rainbow * 0.65;
	// crystal spires on the plain
	for (int i = 0; i < 2; i++) {
		float fi = float(i);
		float freq = mix(6.0, 3.0, fi);
		float x = p.x * freq + seed + fi * 7.0;
		float c = floor(x);
		float f = fract(x);
		float h = (0.18 + 0.35 * hash(vec2(c, fi))) * mix(0.7, 1.0, fi) * step(0.35, hash(vec2(c, fi + 5.0)));
		float lean = (hash(vec2(c, 9.0)) - 0.5) * 0.4;
		float cx = 0.5 + lean * (p.y / max(h, 0.01)) * 0.3;
		float w = 0.22 * (1.0 - p.y / max(h, 0.001));
		float m = (1.0 - smoothstep(w - 0.02, w, abs(f - cx))) * step(p.y, h);
		float side = step(cx, f);
		vec3 cc = mix(vec3(0.35, 0.3, 0.7), vec3(0.65, 0.55, 0.95), side);
		cc = mix(cc, vec3(0.2, 0.15, 0.45), fi * 0.4);
		cc += spectrum(fract(p.y * 2.0 + c * 0.13)) * 0.12;
		// catch the rainbow
		cc += rainbow * 1.2;
		// edge highlight
		cc += vec3(0.9, 0.85, 1.0) * (1.0 - smoothstep(0.0, 0.025, abs(abs(f - cx) - w))) * 0.5;
		col = mix(col, cc, m * 0.92);
	}
	// ground
	float g = 0.07 + 0.02 * fbm(vec2(p.x * 3.0, seed));
	vec3 gc = vec3(0.1, 0.08, 0.2) + rainbow * 0.3;
	col = mix(col, gc, below(p.y, g));
	// the floating prism
	float pr = tri(p, C, 0.07, sin(t * 0.3) * 0.15);
	float inside = 1.0 - smoothstep(-0.002, 0.002, pr);
	vec3 prc = mix(vec3(0.75, 0.8, 1.0), vec3(0.35, 0.3, 0.75), smoothstep(-0.07, 0.0, pr));
	prc += vec3(1.0) * (1.0 - smoothstep(0.0, 0.004, abs(pr))) * 0.6;
	col = mix(col, prc, inside * 0.85);
	col += vec3(0.8, 0.85, 1.0) * exp(-max(pr, 0.0) * 40.0) * 0.25;
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	_light = Vector2(rng.randf_range(0.1, 0.3), rng.randf_range(0.55, 0.85))
	for i in 30:
		_motes.append(_mote(Vector2(rng.randf() * size.x, rng.randf_range(0.2, 0.9) * size.y)))


func _mote(at: Vector2) -> Dictionary:
	return {"pos": at, "vel": Vector2(rng.randf_range(-20, 20), rng.randf_range(-25, -5)),
			"hue": rng.randf(), "rot": rng.randf() * TAU, "spin": rng.randf_range(-2, 2),
			"r": rng.randf_range(4.0, 9.0), "life": rng.randf_range(6.0, 14.0)}


func _tick(delta: float) -> void:
	var target := uv_of(mouse)
	_light = _light.lerp(target, 1.0 - exp(-delta * 4.0))
	bg_material.set_shader_parameter("light", _light)
	for m in _motes:
		m.life -= delta
		m.pos += m.vel * delta
		m.vel = m.vel.lerp(Vector2(sin(t + m.hue * 9.0) * 12.0, -10.0), 1.0 - exp(-delta * 0.8))
		m.rot += m.spin * delta
		m.hue = fmod(m.hue + delta * 0.05, 1.0)
	_motes = _motes.filter(func(m): return m.life > 0.0 and m.pos.y > -20)
	while _motes.size() < 30:
		_motes.append(_mote(Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.8, 1.0))))


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if additive and art_mode:
		var c := size * Vector2(0.48, 0.43)   # the prism in the painting
		var l := Vector2(_light.x, 1.0 - _light.y) * size
		ci.draw_line(l, c, Color(1, 0.97, 0.9, 0.9), 3.0, true)
		glow(ci, c, 90.0, Color(0.8, 0.85, 1.0, 0.35))
		var dir := (c - l).normalized()
		for k in 7:
			var a := (float(k) / 6.0 - 0.5) * 0.5
			var col := Color.from_hsv(float(k) / 7.0 * 0.8, 0.8, 1.0, 0.22)
			var end := c + dir.rotated(a) * size.x * 0.7
			ci.draw_colored_polygon(PackedVector2Array([c, end + dir.rotated(a).orthogonal() * 40.0, end - dir.rotated(a).orthogonal() * 40.0]), col)
	for m in _motes:
		var a := clampf(m.life, 0.0, 1.0)
		var c := Color.from_hsv(m.hue, 0.45, 1.0)
		if additive:
			glow(ci, m.pos, m.r * 4.0, Color(c.r, c.g, c.b, 0.3 * a))
		else:
			var r: float = m.r
			var pts := PackedVector2Array()
			for k in 4:
				var ang: float = m.rot + k * PI * 0.5
				pts.append(m.pos + Vector2.from_angle(ang) * (r if k % 2 == 0 else r * 0.5))
			ci.draw_colored_polygon(pts, Color(c.r, c.g, c.b, 0.85 * a))


func _on_press(pos: Vector2) -> void:
	for i in 10:
		var m := _mote(pos)
		m.vel = Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(40, 140)
		_motes.append(m)
