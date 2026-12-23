extends LoadingVignette
## Floating isles above a sea of cloud: grassy tops, hanging roots and a
## waterfall pouring into nothing. The view tilts with the cursor. Click to
## send a flock of cranes across.

const Birds := preload("res://scripts/ui/loading/bird_shadows.gd")
const MAX_FLOCKS := 7

var _ink: Birds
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


func _setup() -> void:
	_ink = Birds.new(Birds.CRANE)
	_fx_mix.add_child(_ink)


func _tick(delta: float) -> void:
	# The cloud layers drift on their own: following the mouse shifted the whole
	# sky with every click, in jerks while the world built behind it.
	_par = Vector2(sin(t * 0.03), cos(t * 0.023)) * 0.3
	bg_material.set_shader_parameter("par", _par)
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(4.0, 8.0)
		_flock(art(-0.04, rng.randf_range(0.14, 0.46)))
	for f in _flocks:
		f.age += delta
		f.pos += f.vel * delta
		# a stretch of wingbeats, then the whole line glides, front bird first
		for b in f.birds:
			var want := smoothstep(-0.55, -0.1, sin((f.age - b.lag) * 0.75 + f.mood))
			b.power = move_toward(b.power, want, delta * 0.9)
			b.beat += delta * b.rate * lerpf(0.75, 1.0, b.power)
	var gone := art_rect.grow(art_rect.size.y * 0.35)
	_flocks = _flocks.filter(func(f): return f.age < 60.0 and gone.has_point(f.pos))


## A loose, uneven V. The birds keep their places in level flight and the whole
## V is seen from below, so it lies back in the sky like a real one.
func _flock(at: Vector2) -> void:
	if _flocks.size() >= MAX_FLOCKS:
		_flocks.pop_front()
	var sc := art_rect.size.y / 1080.0
	var right := at.x < size.x * 0.5
	var veer := rng.randf_range(-0.55, 0.55)       # toward us or away from us
	var yaw := veer if right else PI - veer
	var span := rng.randf_range(20.0, 36.0) * sc   # near and far flocks
	var fwd := Vector3(cos(yaw), 0.0, sin(yaw))
	var side := Vector3(-sin(yaw), 0.0, cos(yaw))
	var birds: Array = []
	var arms := [0, 0]
	for i in rng.randi_range(5, 11):
		var arm := 0 if rng.randf() < 0.6 else 1
		var row := 0
		if i > 0:
			arms[arm] += 1
			row = arms[arm]
		var slot := (-fwd * 2.1 + side * (1.7 if arm == 0 else -1.7)) * row
		slot += Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.3, 0.3))
		birds.append({"slot": slot * span, "beat": -row * 0.8 + rng.randf_range(-0.5, 0.5), "lag": row * 0.22,
				"rate": rng.randf_range(8.6, 9.8), "power": 1.0, "phase": rng.randf() * TAU, "s": rng.randf_range(0.92, 1.08)})
	# the far arm first, so nearer birds pass in front
	birds.sort_custom(func(a, b): return a.slot.z > b.slot.z)
	var rise := rng.randf_range(-0.02, 0.10)
	var vel := _ink.flat(fwd + Vector3(0.0, rise, 0.0)) * span * rng.randf_range(3.2, 4.0)
	vel.y *= 0.35
	_flocks.append({"birds": birds, "pos": at, "vel": vel, "age": 0.0, "yaw": yaw, "rise": rise,
			"span": span, "mood": rng.randf_range(0.0, 1.5), "far": inverse_lerp(36.0, 20.0, span / sc)})


func _draw_fx(_ci: CanvasItem, additive: bool) -> void:
	if additive:
		return
	_ink.begin(Color(0.09, 0.09, 0.14), Color(0.60, 0.62, 0.70))
	var seen := Rect2(Vector2.ZERO, size).grow(size.y * 0.06)
	for f in _flocks:
		for b in f.birds:
			var drift: Vector3 = Vector3(sin(f.age * 0.7 + b.phase) * 0.16, sin(f.age * 0.9 + b.phase * 2.0) * 0.14, 0.0) * f.span
			var p: Vector2 = f.pos + _ink.flat(b.slot + drift)
			if seen.has_point(p):
				_ink.add(p, f.span * b.s, f.yaw + sin(f.age * 0.5 + b.phase) * 0.05, f.rise,
						sin(f.age * 0.6 + b.phase) * 0.08, b.beat, b.power, 0.04 + 0.16 * f.far, smoothstep(0.0, 0.6, f.age))
	_ink.flush()


func _on_press(pos: Vector2) -> void:
	_flock(pos)
