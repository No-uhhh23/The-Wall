extends LoadingVignette
## Floating isles above a sea of cloud: grassy tops, hanging roots and a
## waterfall pouring into nothing. The view tilts with the cursor. Click to
## send a flock of birds across.

var _flocks: Array = []
var _par := Vector2.ZERO
var _auto := 3.0


func _init() -> void:
	super()
	title = "The Drifting Isles"
	lore = pick([
		"Nobody knows what holds the isles up. Everyone agrees not to find out by testing it.",
		"The waterfalls never reach the ground. The water simply becomes cloud on the way down.",
		"Rope-bridges between the isles are rebuilt every spring, by whom no one is sure.",
	])
	hint = "Look around with the cursor. Click to send birds"
	tags = [&"stonehorn", &"verdant", &"shimmer", &"any"]


func _shader() -> String:
	return """
uniform vec2 par = vec2(0.0);
// one isle: centre x, top y, half width, depth
vec4 isle(vec2 p, vec2 c, float w, float d, float s) {
	float x = (p.x - c.x) / w;
	float top = c.y + 0.012 * fbm(vec2(p.x * 20.0, s)) + 0.02 * (1.0 - x * x);
	float bottom = c.y - d * pow(max(1.0 - abs(x), 0.0), 0.7) * (0.75 + 0.35 * fbm(vec2(p.x * 12.0, s + 3.0)));
	float inside = step(abs(x), 1.0) * below(p.y, top) * (1.0 - below(p.y, bottom));
	float grass = smoothstep(top - 0.018, top - 0.008, p.y);
	return vec4(inside, grass, top, bottom);
}
vec3 clouds(vec2 p, float level, float s) {
	float n = fbm(vec2(p.x * 2.0 + t * 0.01 + s, p.y * 5.0));
	float top = level + 0.05 * n;
	float m = below(p.y, top);
	float shade = smoothstep(top - 0.12, top, p.y);
	return vec3(m, shade, n);
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p0 = vec2(uv.x * asp, uv.y);
	vec3 col = mix(vec3(0.95, 0.85, 0.7), vec3(0.3, 0.55, 0.9), smoothstep(0.2, 0.95, uv.y));
	vec2 sun = vec2(asp * 0.72, 0.78);
	col += vec3(1.0, 0.9, 0.7) * exp(-length(p0 - sun) * 3.0) * 0.5;
	// high wispy clouds
	col = mix(col, vec3(1.0), smoothstep(0.6, 0.85, fbm(vec2(p0.x * 1.5 + t * 0.005, p0.y * 6.0 + seed))) * 0.4 * uv.y);
	// isles, far to near
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float k = fi / 4.0;
		float s = seed + fi * 11.0;
		vec2 p = p0 + par * mix(0.01, 0.06, k);
		vec2 c = vec2(mix(0.12, 0.88, hash(vec2(s, 1.0))) * asp, mix(0.62, 0.42, k) + 0.12 * (hash(vec2(s, 2.0)) - 0.5));
		c.y += 0.008 * sin(t * 0.4 + fi * 1.7);
		float w = mix(0.07, 0.26, k) * (0.7 + 0.5 * hash(vec2(s, 3.0)));
		vec4 is = isle(p, c, w, w * 0.9, s);
		vec3 rock = mix(vec3(0.45, 0.38, 0.4), vec3(0.3, 0.22, 0.22), smoothstep(is.z, is.w, p.y));
		rock *= 0.8 + 0.3 * fbm(vec2(p.x * 30.0, p.y * 12.0));
		rock *= 0.9 + 0.12 * sin((p.y - is.z) * 160.0 + fbm(vec2(p.x * 8.0, s)) * 5.0);
		rock = mix(rock, rock * vec3(0.6, 0.62, 0.75), smoothstep(c.x - w * 0.2, c.x + w, p.x) * 0.5);
		vec3 grass = mix(vec3(0.35, 0.65, 0.3), vec3(0.6, 0.85, 0.4), smoothstep(is.z - 0.01, is.z, p.y));
		vec3 ic = mix(rock, grass, is.y);
		// trees on top
		float tx = fract(p.x * 30.0 + s);
		float tc = hash(vec2(floor(p.x * 30.0 + s), s));
		float tree = (1.0 - smoothstep(0.3, 0.36, length(vec2(tx - 0.5, (p.y - is.z - 0.012) * 30.0 * 1.4)))) * step(0.55, tc) * step(abs(p.x - c.x), w * 0.75);
		ic = mix(ic, vec3(0.2, 0.45, 0.25), tree);
		// waterfall from the biggest near isles
		float fall_x = c.x + w * 0.3;
		float fall = (1.0 - smoothstep(0.004, 0.008, abs(p.x - fall_x))) * step(p.y, is.z) * smoothstep(is.w - 0.25, is.w, p.y) * step(0.5, k);
		float streak = 0.6 + 0.4 * noise(vec2(p.x * 400.0, p.y * 40.0 + t * 3.0));
		// aerial haze
		float hz = (1.0 - k) * 0.65;
		ic = mix(ic, col, hz);
		col = mix(col, ic, max(is.x, tree * step(is.z - 0.01, p.y) * step(p.y, is.z + 0.03)));
		col = mix(col, mix(vec3(0.85, 0.92, 1.0), col, hz), fall * streak * (1.0 - is.x * 0.0));
		// a bank of cloud between ranks
		vec3 cl = clouds(p0 + par * mix(0.01, 0.06, k), mix(0.36, 0.12, k), s);
		vec3 cc = mix(vec3(0.75, 0.75, 0.85), vec3(1.0, 0.97, 0.92), cl.y);
		col = mix(col, cc, cl.x * smoothstep(0.35, 0.7, cl.z) * 0.6);
	}
	// the sea of cloud below everything
	vec3 sea = clouds(p0 + par * 0.08, 0.14, seed + 50.0);
	col = mix(col, mix(vec3(0.8, 0.8, 0.9), vec3(1.0, 0.98, 0.94), sea.y), sea.x);
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _tick(delta: float) -> void:
	var target := (uv_of(mouse) - Vector2(0.5, 0.5)) * Vector2(-1.0, -1.0)
	_par = _par.lerp(target, 1.0 - exp(-delta * 2.0))
	bg_material.set_shader_parameter("par", _par)
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(4.0, 8.0)
		_flock(Vector2(-40, size.y * rng.randf_range(0.2, 0.5)))
	for f in _flocks:
		f.age += delta
		for b in f.birds:
			b.pos += (f.vel + Vector2(0, sin(f.age * 1.5 + b.phase) * 8.0)) * delta
	_flocks = _flocks.filter(func(f): return f.age < 30.0)


func _flock(at: Vector2) -> void:
	var dir := 1.0 if at.x < size.x * 0.5 else -1.0
	var birds: Array = []
	var n := rng.randi_range(5, 11)
	for i in n:
		var row := (i + 1) / 2
		var side := 1.0 if i % 2 == 0 else -1.0
		birds.append({"pos": at + Vector2(-dir * row * 22.0, side * row * 14.0) + Vector2(rng.randf_range(-5, 5), rng.randf_range(-5, 5)),
				"phase": rng.randf() * TAU, "s": rng.randf_range(0.8, 1.2)})
	_flocks.append({"birds": birds, "vel": Vector2(dir * rng.randf_range(90, 140), rng.randf_range(-15, 10)), "age": 0.0})


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if additive:
		return
	for f in _flocks:
		for b in f.birds:
			var flap: float = sin(t * 9.0 + b.phase) * 6.0 * b.s
			var w: float = 12.0 * b.s
			var p: Vector2 = b.pos
			ci.draw_polyline(PackedVector2Array([p + Vector2(-w, -flap), p + Vector2(-w * 0.4, -flap * 0.2), p,
					p + Vector2(w * 0.4, -flap * 0.2), p + Vector2(w, -flap)]), Color(0.2, 0.22, 0.32, 0.9), 2.2, true)


func _on_press(pos: Vector2) -> void:
	_flock(pos)
