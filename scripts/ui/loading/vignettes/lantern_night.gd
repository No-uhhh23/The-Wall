extends LoadingVignette
## Dusk over the outpost: the town glows on its ledge under the Wall, and
## sky lanterns rise into the first stars. Click to release your own.

var _lanterns: Array = []
var _auto := 0.0
var _ledge_y := 0.0


func _init() -> void:
	super()
	title = "Lantern Night"
	lore = pick([
		"Every traveller who comes home lights one. Every one who doesn't, gets one lit for them.",
		"From the ledge the lanterns climb past the Wall's shoulder, and for a moment the stone looks warm.",
		"The innkeeper swears the oldest lanterns never come down.",
	])
	hint = "Click to release a lantern"
	tags = [&"outpost", &"title", &"any"]


func _shader() -> String:
	return """
float wall_edge(float y) {
	return 1.02 + 0.05 * fbm(vec2(y * 7.0, seed)) + 0.12 * y * y;
}
float ledge(float x) {
	return 0.30 + 0.012 * fbm(vec2(x * 9.0, seed + 4.0));
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	// sky: indigo -> violet -> ember horizon
	vec3 top = vec3(0.05, 0.06, 0.17);
	vec3 mid = vec3(0.33, 0.19, 0.38);
	vec3 hor = vec3(1.0, 0.55, 0.33);
	vec3 col = mix(hor, mid, smoothstep(0.12, 0.5, uv.y));
	col = mix(col, top, smoothstep(0.45, 1.0, uv.y));
	// thin glowing cloud streaks
	float cl = fbm(vec2(p.x * 2.2 + t * 0.008, p.y * 9.0 + seed));
	float streak = smoothstep(0.55, 0.8, cl) * (1.0 - smoothstep(0.35, 0.75, uv.y)) * smoothstep(0.12, 0.3, uv.y);
	col = mix(col, vec3(1.0, 0.62, 0.55), streak * 0.45);
	// stars
	col += vec3(0.9, 0.9, 1.0) * star_field(p, 160.0, 0.08) * smoothstep(0.45, 0.85, uv.y);
	// low sun glow behind clouds
	float sg = exp(-length((p - vec2(asp * 0.22, 0.16)) * vec2(0.8, 2.2)) * 3.0);
	col += vec3(1.0, 0.55, 0.3) * sg * 0.55;
	// distant ridges across the sea of clouds
	float r1 = 0.2 + 0.06 * ridged(vec2(p.x * 1.6, seed));
	col = mix(col, mix(vec3(0.55, 0.36, 0.48), hor, 0.45), below(uv.y, r1) * 0.85);
	// sea of clouds
	float cs = 0.17 + 0.025 * fbm(vec2(p.x * 3.0 + t * 0.01, seed + 2.0));
	float sea = below(uv.y, cs);
	float tops = fbm(vec2(p.x * 6.0 + t * 0.02, p.y * 18.0));
	vec3 sea_c = mix(vec3(0.42, 0.3, 0.45), vec3(1.0, 0.7, 0.55), smoothstep(0.35, 0.8, tops) * smoothstep(0.0, cs, uv.y));
	col = mix(col, sea_c, sea);
	// the Wall, rising off the top of the frame on the right
	float we = wall_edge(uv.y) - 0.04 * (1.0 - uv.y);
	float wall = smoothstep(we - 0.003, we + 0.003, p.x);
	float strata = fbm(vec2(p.x * 2.0, p.y * 26.0 + seed)) * 0.6 + fbm(vec2(p.x * 30.0, p.y * 4.0)) * 0.4;
	vec3 wall_c = mix(vec3(0.07, 0.07, 0.14), vec3(0.2, 0.15, 0.24), strata);
	float rim = exp(-(p.x - we) * 40.0);
	wall_c += vec3(1.0, 0.5, 0.3) * rim * 0.35 * smoothstep(0.2, 0.6, uv.y);
	wall_c = mix(wall_c, mid * 0.6, (1.0 - uv.y) * 0.25);
	col = mix(col, wall_c, wall);
	// the ledge and its town
	float lx = p.x;
	float lh = ledge(lx);
	float cell = floor(lx * 46.0);
	float fx = fract(lx * 46.0);
	float hb = hash(vec2(cell, seed));
	float on = step(0.3, hb) * step(asp * 0.3, lx);
	float hh = (0.012 + 0.022 * hash(vec2(cell, 3.0))) * on;
	float roof = hh + (0.5 - abs(fx - 0.5)) * 0.025 * step(0.55, hb) * on;
	float town = below(uv.y, lh + roof) * step(0.08, fx) * step(fx, 0.92);
	float land = below(uv.y, lh);
	// cliff below the ledge, fading into the clouds
	vec3 cliff_c = mix(vec3(0.06, 0.05, 0.11), vec3(0.16, 0.1, 0.18), fbm(p * vec2(8.0, 30.0)));
	float cliff_x = asp * 0.24 + 0.04 * fbm(vec2(uv.y * 10.0, 7.0)) - (0.3 - uv.y) * 0.4;
	float cliff = land * smoothstep(cliff_x - 0.004, cliff_x + 0.004, p.x);
	col = mix(col, cliff_c, max(cliff, town * step(cliff_x, p.x)));
	// windows
	vec2 wg = vec2(lx * 46.0 * 4.0, uv.y * 140.0);
	float wh = hash(floor(wg) + seed);
	float win = step(0.72, wh) * town * step(lh + 0.003, uv.y) * step(cliff_x, p.x);
	vec2 wf = fract(wg);
	win *= step(0.25, wf.x) * step(wf.x, 0.75) * step(0.2, wf.y) * step(wf.y, 0.8);
	float flick = 0.75 + 0.25 * sin(t * (2.0 + wh * 4.0) + wh * 30.0);
	col += vec3(1.0, 0.68, 0.3) * win * flick * 1.4;
	// warm glow over the rooftops
	col += vec3(1.0, 0.55, 0.25) * exp(-abs(uv.y - lh - 0.02) * 30.0) * step(cliff_x, p.x) * 0.12 * (1.0 - wall);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	_ledge_y = art(0.0, 0.69).y   # the painted ledge
	for i in 26:
		var l := _make(Vector2(art(rng.randf_range(0.3, 0.85), 0.0).x, _ledge_y))
		l.pos.y -= rng.randf_range(0.0, size.y * 0.6)
		l.age = rng.randf_range(0.0, 20.0)
		_lanterns.append(l)


func _make(at: Vector2) -> Dictionary:
	return {
		"pos": at,
		"vy": -rng.randf_range(18.0, 34.0) * size.y / 1080.0,
		"phase": rng.randf() * TAU,
		"sway": rng.randf_range(6.0, 16.0),
		"age": 0.0,
		"hue": rng.randf_range(-0.04, 0.05),
		"size": rng.randf_range(1.3, 2.0),
	}


func _tick(delta: float) -> void:
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(0.5, 1.4)
		_lanterns.append(_make(Vector2(art(rng.randf_range(0.32, 0.82), 0.0).x, _ledge_y + rng.randf_range(-6.0, 6.0))))
	for l in _lanterns:
		l.age += delta
		l.pos.y += l.vy * delta
		l.pos.x += sin(l.age * 0.6 + l.phase) * l.sway * delta + 4.0 * delta
	_lanterns = _lanterns.filter(func(l): return l.pos.y > -60.0)
	if _lanterns.size() > 160:
		_lanterns = _lanterns.slice(_lanterns.size() - 160)


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	for l in _lanterns:
		# smaller and dimmer the higher they climb
		var h := clampf(l.pos.y / size.y, 0.0, 1.0)
		var s: float = l.size * lerpf(0.45, 1.1, h) * size.y / 1080.0
		var fl := 0.85 + 0.15 * sin(l.age * 9.0 + l.phase * 3.0)
		var fade := clampf(l.age * 1.5, 0.0, 1.0)
		var col := Color.from_hsv(0.07 + l.hue, 0.7, 1.0)
		if additive:
			glow(ci, l.pos, 46.0 * s, Color(col.r, col.g * 0.8, col.b * 0.6, 0.32 * fl * fade))
			glow(ci, l.pos, 12.0 * s, Color(1.0, 0.85, 0.6, 0.8 * fl * fade))
		else:
			var w := 7.0 * s
			var hgt := 9.5 * s
			var body := PackedVector2Array([
				l.pos + Vector2(-w * 0.5, -hgt * 0.5), l.pos + Vector2(w * 0.5, -hgt * 0.5),
				l.pos + Vector2(w * 0.38, hgt * 0.5), l.pos + Vector2(-w * 0.38, hgt * 0.5)])
			ci.draw_colored_polygon(body, Color(1.0, 0.62 + l.hue, 0.32, fade))
			ci.draw_rect(Rect2(l.pos + Vector2(-w * 0.3, hgt * 0.15), Vector2(w * 0.6, hgt * 0.3)), Color(1.0, 0.95, 0.75, fade))


func _on_press(pos: Vector2) -> void:
	for i in 3:
		var l := _make(pos + Vector2(rng.randf_range(-14.0, 14.0), rng.randf_range(-6.0, 6.0)))
		l.vy *= 1.25
		_lanterns.append(l)
