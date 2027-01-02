extends LoadingVignette
## Floating isles above a sea of cloud: grassy tops, hanging roots and a
## waterfall pouring into nothing. Click to send a flock of cranes across;
## hold, and every flock turns and follows your hand.

const Birds := preload("res://scripts/ui/loading/bird_shadows.gd")
const MAX_FLOCKS := 7

var _ink: Birds
var _flocks: Array = []
var _sent := 0
var _auto := 3.0


func _init() -> void:
	super()
	title = "The Drifting Isles"
	lore = pick([
		"Nobody knows what holds the isles up. Everyone agrees not to find out by testing it.",
		"The waterfalls never reach the ground. The water simply becomes cloud on the way down.",
		"Rope-bridges between the isles are rebuilt every spring, by whom no one is sure.",
	])
	hint = "Click to send up a flock. Hold, and they follow your hand"
	tags = [&"stonehorn", &"verdant", &"shimmer", &"any"]


func _art_shader() -> String:
	return """
// one painted waterfall: middle u, top v, bottom v, half width, lean per v
float fall(vec2 uv, float u, float top, float foot, float w, float lean) {
	float x = abs(uv.x - u - (uv.y - top) * lean);
	return (1.0 - smoothstep(w * 0.55, w, x)) * smoothstep(top, top + 0.012, uv.y) * (1.0 - smoothstep(foot - 0.06, foot, uv.y));
}
void fragment() {
	vec2 uv = UV;
	vec3 still = texture(TEXTURE, uv).rgb;
	vec3 col = still;
	// the sea of cloud rolls by, the near banks quicker; not where an isle or its roots hang
	float isle = max(within(uv, vec2(0.18, 0.2), vec2(0.495, 0.775), vec2(0.02)), within(uv, vec2(0.715, 0.3), vec2(0.965, 0.735), vec2(0.02)));
	float sea = smoothstep(0.60, 0.72, uv.y) * (1.0 - isle);
	col = mix(col, stream(TEXTURE, uv, vec2(mix(0.008, 0.045, smoothstep(0.6, 1.0, uv.y)), 0.0), t * 0.05), sea);
	// high thin cloud
	float high = (1.0 - smoothstep(0.16, 0.24, uv.y)) * smoothstep(0.03, 0.10, length((uv - vec2(0.717, 0.225)) * vec2(1.78, 1.0)));
	col = mix(col, stream(TEXTURE, uv, vec2(0.018, 0.0), t * 0.04), high);
	// the falls run
	float f = max(max(fall(uv, 0.385, 0.553, 0.87, 0.0125, 0.012), fall(uv, 0.572, 0.438, 0.70, 0.0075, 0.012)),
			max(fall(uv, 0.872, 0.548, 0.80, 0.0085, 0.022), fall(uv, 0.5085, 0.365, 0.41, 0.005, 0.0)));
	vec3 water = stream(TEXTURE, uv, vec2(0.0, 0.05), t * 0.9);
	float streak = noise(vec2(uv.x * 620.0, uv.y * 24.0 - t * 5.0));
	col = mix(col, water * (0.90 + 0.26 * streak), f);
	// spray where they meet the cloud
	float spray = exp(-length((uv - vec2(0.388, 0.865)) * vec2(1.78, 1.5)) * 24.0) + 0.8 * exp(-length((uv - vec2(0.577, 0.70)) * vec2(1.78, 1.5)) * 30.0)
			+ 0.8 * exp(-length((uv - vec2(0.877, 0.79)) * vec2(1.78, 1.5)) * 30.0);
	col = mix(col, vec3(1.0, 0.97, 0.92), clamp(spray * fbm(vec2(uv.x * 30.0, uv.y * 22.0 - t * 0.25)) * 1.0, 0.0, 0.6));
	// the sun breathes, and light crosses the banks
	float sun = length((uv - vec2(0.717, 0.225)) * vec2(1.78, 1.0));
	col += vec3(1.0, 0.82, 0.5) * exp(-sun * 4.2) * (0.07 + 0.04 * sin(t * 0.4));
	col *= 1.0 + sea * (fbm(vec2(uv.x * 3.0 - t * 0.03, uv.y * 7.0)) - 0.45) * 0.35;
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	_ink = Birds.new(Birds.CRANE)
	_fx_mix.add_child(_ink)


func _tick(delta: float) -> void:
	set_lamp(mouse, 0.10, 6.0)
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(4.0, 8.0)
		_flock(art(-0.04, rng.randf_range(0.14, 0.46)))
	for f in _flocks:
		f.age += delta
		if mouse_down and t - _down_at > 0.25:
			_lead(f, delta)
		f.pos += f.vel * delta
		# a stretch of wingbeats, then the whole line glides, front bird first
		for b in f.birds:
			var want := smoothstep(-0.55, -0.1, sin((f.age - b.lag) * 0.75 + f.mood))
			b.power = move_toward(b.power, want, delta * 0.9)
			b.beat += delta * b.rate * lerpf(0.75, 1.0, b.power)
	var gone := art_rect.grow(art_rect.size.y * 0.35)
	_flocks = _flocks.filter(func(f): return f.age < 60.0 and gone.has_point(f.pos))


var _down_at := 0.0


## Turns a flock toward the hand, as birds turn: round in a curve, never on the spot.
func _lead(f: Dictionary, delta: float) -> void:
	var to: Vector2 = mouse - f.pos
	if to.length() < f.span * 2.5:
		to = to.rotated(1.2)        # there already: it wheels round the hand
	var deep := signf(_ink.flat(Vector3(0, 0, 1)).y)
	f.yaw = rotate_toward(f.yaw, Vector2(to.x, to.y * deep * 0.8).angle(), delta * 1.15)
	var fwd := Vector3(cos(f.yaw), 0.0, sin(f.yaw))
	var v: Vector2 = _ink.flat(fwd) * f.span * f.speed
	v.y = move_toward(f.vel.y, clampf(to.y * 0.7, -90.0, 90.0) * size.y / 1080.0, delta * 90.0)
	f.vel = f.vel.lerp(v, 1.0 - exp(-delta * 3.0))
	f.age = minf(f.age, 30.0)       # kept as long as it is led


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
		var slot := Vector3(-2.1, 0.0, 1.7 if arm == 0 else -1.7) * row      # back, up, to the side
		slot += Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.22, 0.22), rng.randf_range(-0.3, 0.3))
		birds.append({"slot": slot * span, "beat": -row * 0.8 + rng.randf_range(-0.5, 0.5), "lag": row * 0.22,
				"rate": rng.randf_range(8.6, 9.8), "power": 1.0, "phase": rng.randf() * TAU, "s": rng.randf_range(0.92, 1.08)})
	# the far arm first, so nearer birds pass in front
	birds.sort_custom(func(a, b): return (fwd * a.slot.x + side * a.slot.z).z > (fwd * b.slot.x + side * b.slot.z).z)
	var rise := rng.randf_range(-0.02, 0.10)
	var speed := rng.randf_range(3.2, 4.0)
	var vel := _ink.flat(fwd + Vector3(0.0, rise, 0.0)) * span * speed
	vel.y *= 0.35
	_flocks.append({"birds": birds, "pos": at, "vel": vel, "age": 0.0, "yaw": yaw, "rise": rise, "speed": speed,
			"span": span, "mood": rng.randf_range(0.0, 1.5), "far": inverse_lerp(36.0, 20.0, span / sc)})


func _draw_fx(_ci: CanvasItem, additive: bool) -> void:
	if additive:
		return
	_ink.begin(Color(0.09, 0.09, 0.14), Color(0.60, 0.62, 0.70))
	var seen := Rect2(Vector2.ZERO, size).grow(size.y * 0.06)
	for f in _flocks:
		var ahead := Vector3(cos(f.yaw), 0.0, sin(f.yaw))
		var side := Vector3(-sin(f.yaw), 0.0, cos(f.yaw))
		for b in f.birds:
			var drift: Vector3 = Vector3(sin(f.age * 0.7 + b.phase) * 0.16, sin(f.age * 0.9 + b.phase * 2.0) * 0.14, 0.0) * f.span
			var p: Vector2 = f.pos + _ink.flat(ahead * b.slot.x + Vector3(0.0, b.slot.y, 0.0) + side * b.slot.z + drift)
			if seen.has_point(p):
				_ink.add(p, f.span * b.s, f.yaw + sin(f.age * 0.5 + b.phase) * 0.05, f.rise,
						sin(f.age * 0.6 + b.phase) * 0.08, b.beat, b.power, 0.04 + 0.16 * f.far, smoothstep(0.0, 0.6, f.age))
	_ink.flush()


func _on_press(pos: Vector2) -> void:
	_down_at = t
	_flock(pos)
	_sent += 1
	note("breath", 5, -24.0)
	note("bell", step_at(pos) + 2, -20.0)
	if _sent == 2:
		hint = "Hold and lead them round the isles"
