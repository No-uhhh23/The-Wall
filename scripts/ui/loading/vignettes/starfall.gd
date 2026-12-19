extends LoadingVignette
## Night over the Wall: the river of stars, bright stars you can join into
## your own constellations with the cursor, and falling stars on a click.

var _stars: Array = []      # bright stars: {pos, r, phase}
var _meteors: Array = []    # {pos, vel, life, trail}
var _dust: Array = []       # stardust left by the cursor
var _auto := 2.0


func _init() -> void:
	super()
	title = "Starfall over the Wall"
	lore = pick([
		"Old maps were drawn by these stars. Nobody has ever seen them from the other side.",
		"Shepherds on the ledge name a new constellation every year. The Wall keeps none of them.",
		"A falling star over the Wall is said to mark a relic waking somewhere beyond.",
	])
	hint = "Move to join the stars. Click for a falling star"
	tags = [&"outpost", &"title", &"stonehorn", &"any"]


func _shader() -> String:
	return """
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec3 col = mix(vec3(0.05, 0.13, 0.2), vec3(0.015, 0.02, 0.07), smoothstep(0.1, 0.95, uv.y));
	// the river of stars: a soft diagonal band with dark dust lanes
	vec2 dir = normalize(vec2(1.0, 0.55));
	vec2 q = p - vec2(asp * 0.5, 0.55);
	float across = dot(q, vec2(-dir.y, dir.x));
	float along = dot(q, dir);
	float band = exp(-across * across * 26.0);
	float cloud = fbm(vec2(along * 3.0, across * 6.0) + seed);
	float lanes = smoothstep(0.45, 0.75, fbm(vec2(along * 5.0 + 3.0, across * 14.0) + seed * 1.3));
	vec3 neb = mix(vec3(0.25, 0.22, 0.5), vec3(0.85, 0.6, 0.7), smoothstep(0.4, 0.8, cloud));
	neb = mix(neb, vec3(0.4, 0.7, 0.9), smoothstep(0.55, 0.9, fbm(vec2(along * 2.0, across * 3.0) + 7.0)) * 0.5);
	col += neb * band * cloud * 0.55 * (1.0 - lanes * 0.8);
	float dens = 0.05 + band * 0.25;
	col += vec3(0.85, 0.9, 1.0) * star_field(p, 220.0, dens);
	col += vec3(1.0, 0.92, 0.8) * star_field(p + 3.3, 110.0, 0.04 + band * 0.08) * 1.3;
	// horizon glow
	col += vec3(0.12, 0.25, 0.3) * exp(-uv.y * 6.0);
	// the Wall: a sheer cliff with a ragged crown, running the width of the sky
	float wh = 0.37 + 0.03 * ridged(vec2(p.x * 2.2, seed * 0.1)) + 0.02 * sin(p.x * 0.9 + seed);
	float wall = below(uv.y, wh);
	float fissure = smoothstep(0.75, 0.95, noise(vec2(p.x * 70.0, p.y * 1.5 + seed)));
	float ledges = smoothstep(0.8, 0.95, noise(vec2(p.x * 6.0, p.y * 60.0)));
	vec3 wall_c = mix(vec3(0.025, 0.035, 0.075), vec3(0.06, 0.09, 0.15), fbm(vec2(p.x * 8.0, p.y * 30.0)));
	wall_c *= 1.0 - fissure * 0.5;
	wall_c += vec3(0.08, 0.12, 0.2) * ledges * 0.5;
	wall_c += vec3(0.3, 0.42, 0.6) * exp(-(wh - uv.y) * 120.0) * 0.45;
	wall_c += vec3(0.05, 0.08, 0.14) * smoothstep(0.1, wh, uv.y);
	wall_c = mix(wall_c, vec3(0.08, 0.16, 0.22), (1.0 - smoothstep(0.08, 0.25, uv.y)) * 0.0 + (1.0 - smoothstep(0.08, 0.25, uv.y)) * 0.35);
	col = mix(col, wall_c, wall);
	// shaft lights at the Wall's foot
	float lamp = step(0.93, hash(vec2(floor(p.x * 60.0), seed))) * exp(-abs(uv.y - 0.12) * 160.0) * exp(-abs(fract(p.x * 60.0) - 0.5) * 12.0);
	col += vec3(1.0, 0.7, 0.4) * lamp * (0.7 + 0.3 * sin(t * 2.0 + p.x * 40.0));
	// foreground meadow
	float g = 0.08 + 0.03 * fbm(vec2(p.x * 3.0, seed + 9.0));
	col = mix(col, vec3(0.01, 0.015, 0.03), below(uv.y, g));
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	for i in 46:
		_stars.append({
			"pos": Vector2(rng.randf_range(0.03, 0.97) * size.x, rng.randf_range(0.04, 0.62) * size.y),
			"r": rng.randf_range(0.6, 1.5),
			"phase": rng.randf() * TAU,
			"tint": pick([Color(1, 0.92, 0.8), Color(0.8, 0.88, 1.0), Color(1.0, 0.8, 0.7)]),
		})


func _tick(delta: float) -> void:
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(2.5, 5.0)
		_spawn_meteor(Vector2(rng.randf_range(0.1, 0.9) * size.x, rng.randf_range(0.02, 0.3) * size.y))
	for m in _meteors:
		m.life -= delta
		m.pos += m.vel * delta
		m.trail.append(m.pos)
		if m.trail.size() > 26:
			m.trail.pop_front()
	_meteors = _meteors.filter(func(m): return m.life > 0.0)
	for d in _dust:
		d.life -= delta
		d.pos += d.vel * delta
		d.vel.y += 12.0 * delta
	_dust = _dust.filter(func(d): return d.life > 0.0)


func _spawn_meteor(at: Vector2) -> void:
	var ang := rng.randf_range(0.35, 0.7) * (1.0 if rng.randf() < 0.7 else -1.0)
	var spd := rng.randf_range(520.0, 820.0) * size.y / 1080.0
	_meteors.append({"pos": at, "vel": Vector2(cos(ang) * signf(ang), absf(sin(ang))) * spd,
			"life": rng.randf_range(0.7, 1.2), "max": 1.0, "trail": []})


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	var reach := 240.0 * size.y / 1080.0
	# constellation lines near the cursor
	var near: Array = []
	for s in _stars:
		var d: float = s.pos.distance_to(mouse)
		if d < reach:
			near.append(s)
	for i in near.size():
		for j in range(i + 1, near.size()):
			var a: Vector2 = near[i].pos
			var b: Vector2 = near[j].pos
			var dab := a.distance_to(b)
			if dab < reach * 0.85:
				var k := (1.0 - dab / (reach * 0.85)) * (1.0 - ((a + b) * 0.5).distance_to(mouse) / reach)
				if k > 0.0:
					ci.draw_line(a, b, Color(1.0, 0.82, 0.45, 0.55 * k), 1.4, true)
	for s in _stars:
		var tw := 0.75 + 0.25 * sin(t * 1.7 + s.phase)
		var d: float = s.pos.distance_to(mouse)
		var lit := clampf(1.0 - d / reach, 0.0, 1.0)
		var r: float = s.r * (1.0 + lit * 0.8)
		var c: Color = s.tint
		glow(ci, s.pos, 14.0 * r, Color(c.r, c.g, c.b, 0.35 * tw + lit * 0.3))
		ci.draw_line(s.pos - Vector2(9.0 * r, 0), s.pos + Vector2(9.0 * r, 0), Color(c.r, c.g, c.b, 0.25 * tw), 1.0, true)
		ci.draw_line(s.pos - Vector2(0, 9.0 * r), s.pos + Vector2(0, 9.0 * r), Color(c.r, c.g, c.b, 0.25 * tw), 1.0, true)
		glow(ci, s.pos, 3.0 * r, Color(1, 1, 1, 0.9))
	for d in _dust:
		var a: float = clampf(d.life / 1.4, 0.0, 1.0)
		glow(ci, d.pos, 5.0, Color(1.0, 0.85, 0.6, 0.6 * a))
	for m in _meteors:
		var a: float = clampf(m.life * 2.0, 0.0, 1.0)
		trail(ci, m.trail, Color(1.0, 0.9, 0.75, 0.9 * a), 3.0)
		glow(ci, m.pos, 22.0, Color(1.0, 0.85, 0.6, 0.7 * a))
		glow(ci, m.pos, 5.0, Color(1, 1, 1, a))


func _on_move(pos: Vector2, rel: Vector2) -> void:
	if rel.length() > 2.0 and _dust.size() < 200 and rng.randf() < 0.6:
		_dust.append({"pos": pos, "vel": Vector2(rng.randf_range(-12, 12), rng.randf_range(-10, 6)), "life": rng.randf_range(0.6, 1.4)})


func _on_press(pos: Vector2) -> void:
	_spawn_meteor(pos)
	for i in 14:
		_dust.append({"pos": pos, "vel": Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(20, 90), "life": rng.randf_range(0.5, 1.4)})
