extends LoadingVignette
## The Frostpeaks under the aurora: moonlit snow peaks and drifting snow.
## Draw on the sky and the northern lights hang where your hand went.

var _flakes: Array = []
var _folds: Array = []        # {pos, born, h, hue}: the lights you drew
var _flare := 0.0
var _gust := Vector2.ZERO
var _last := Vector2.ZERO
var _soft := 0.0
var _run := 0.0
var _drawn := 0
var _stroke := 0              # folds in the stroke under way

const FOLD_LIFE := 16.0
const MOST := 420


func _init() -> void:
	super()
	title = "The Frostpeaks"
	lore = pick([
		"Climbers say the lights over the peaks are the breath of something asleep under the ice.",
		"At Frostpeak Ledge the snow never melts, but the aurora keeps the dark from ever being total.",
		"Frost-tempered steel rings for a full minute when struck. Smiths at the outpost pay well for it.",
	])
	hint = "Hold and draw your own northern lights across the sky"
	tags = [&"frostpeaks", &"stonehorn", &"any"]


func _art_shader() -> String:
	return """
uniform float flare = 0.0;
void fragment() {
	vec2 uv = UV;
	float moon = smoothstep(0.05, 0.17, length((uv - vec2(0.8, 0.2)) * vec2(1.7778, 1.0)));
	float sky = (1.0 - smoothstep(0.40, 0.50, uv.y)) * moon;
	// the painted curtains sway: folds wander sideways, their foot rises and falls
	vec2 q = uv;
	q.x += (noise(vec2(uv.x * 5.0 - t * 0.06, t * 0.05)) - 0.5) * 0.030 * sky;
	q.y += (noise(vec2(uv.x * 3.0 + t * 0.05, 4.0 + t * 0.03)) - 0.5) * 0.15 * sky;
	vec3 still = texture(TEXTURE, uv).rgb;
	vec3 moved = texture(TEXTURE, q).rgb;
	float green = smoothstep(0.03, 0.22, max(moved.g - moved.r, still.g - still.r));
	vec3 col = mix(still, moved, green * sky);
	col = twinkle(TEXTURE, col, uv, (1.0 - smoothstep(0.5, 0.56, uv.y)) * moon * (1.0 - green));
	float fold = 0.55 + 0.9 * noise(vec2(uv.x * 26.0 + t * 0.35, 2.0)) * (0.6 + 0.8 * noise(vec2(uv.x * 6.0 - t * 0.14, 7.0)));
	fold = min(fold, 1.25);
	col *= mix(1.0, fold * (1.0 + flare * 0.8), green * sky);
	// its light lies on the snow
	float snow = smoothstep(0.25, 0.7, still.b) * smoothstep(0.52, 0.62, uv.y);
	col += vec3(0.05, 0.34, 0.20) * snow * (0.22 + 0.7 * flare) * noise(vec2(uv.x * 4.0 - t * 0.10, 1.0));
	// spindrift off the ridges
	float drift = fbm(vec2(uv.x * 8.0 - t * 0.16, uv.y * 22.0 + t * 0.03));
	col = mix(col, vec3(0.55, 0.66, 0.84), smoothstep(0.5, 0.85, drift) * 0.28 * within(uv, vec2(-0.2, 0.66), vec2(1.2, 0.96), vec2(0.1, 0.09)));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(0.35, 1.0, 0.72))
	for i in 220:
		_flakes.append({
			"pos": Vector2(rng.randf() * size.x, rng.randf() * size.y),
			"z": rng.randf_range(0.3, 1.0),
			"phase": rng.randf() * TAU,
			"vel": Vector2.ZERO,
		})


func _tick(delta: float) -> void:
	_flare = move_toward(_flare, 0.45 if mouse_down else 0.0, delta * 0.5)
	_gust = _gust.lerp(Vector2.ZERO, 1.0 - exp(-delta * 0.8))
	if art_material:
		art_material.set_shader_parameter("flare", _flare)
	set_lamp(mouse, 0.5 if mouse_down else 0.2, 6.0)
	_folds = _folds.filter(func(f): return t - f.born < FOLD_LIFE)
	var sc := size.y / 1080.0
	for f in _flakes:
		var z: float = f.z
		var drift := Vector2(18.0 + sin(t * 0.8 + f.phase) * 14.0, 34.0) * z * sc
		f.vel = f.vel.lerp(Vector2.ZERO, 1.0 - exp(-delta * 1.5))
		f.pos += (drift + _gust * z + f.vel) * delta
		if f.pos.y > size.y + 10: f.pos = Vector2(rng.randf() * size.x, -10)
		if f.pos.x > size.x + 10: f.pos.x = -10
		if f.pos.x < -10: f.pos.x = size.x + 10
		if f.pos.y < -20: f.pos.y = size.y + 5


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	var sc := size.y / 1080.0
	for f in _folds:
		var age: float = t - f.born
		var a := smoothstep(0.0, 1.2, age) * (1.0 - smoothstep(FOLD_LIFE - 6.0, FOLD_LIFE, age))
		var x: float = f.pos.x
		var sway := Vector2(sin(t * 0.45 + x * 0.006) * 16.0, sin(t * 0.33 + x * 0.009) * 9.0) * sc * smoothstep(0.0, 4.0, age)
		var fold := 0.45 + 0.55 * sin(x * 0.045 / sc + t * 0.7) * sin(x * 0.013 / sc - t * 0.31 + 1.0)
		var tall: float = f.h * (0.7 + 0.3 * smoothstep(0.0, 2.5, age)) * sc
		bit(ci, Bit.CURTAIN, f.pos + sway, 100.0 * sc, 0.0, Color(f.tint, 0.21 * a * f.k * (0.5 + fold)), true, Vector2(0.95, tall / (100.0 * sc)))
	if mouse_down:
		glow(ci, mouse, 60.0 * sc, Color(0.5, 1.0, 0.75, 0.35))
	for f in _flakes:
		var z: float = f.z
		glow(ci, f.pos, (2.5 + 5.5 * z) * sc, Color(0.82, 0.9, 1.0, 0.45 + 0.5 * z))


func _on_press(pos: Vector2) -> void:
	_last = pos
	_soft = pos.y
	_run = 0.0
	_stroke = 0
	_fold(pos)
	note("breath", 1, -24.0)
	note("bell", _step(pos), -21.0)
	# a breath of wind through the snow
	_gust = Vector2((1.0 if pos.x < size.x * 0.5 else -1.0) * 120.0, -20.0)


func _step(pos: Vector2) -> int:
	return int(lerpf(-1.0, 8.0, clampf(pos.x / maxf(size.x, 1.0), 0.0, 1.0)))


func _fold(pos: Vector2) -> void:
	if _folds.size() >= MOST:
		_folds.pop_front()
	var k := 0.5 + 0.5 * sin(_drawn * 0.02)
	_folds.append({"pos": Vector2(pos.x, minf(pos.y, size.y * 0.66)), "born": t, "h": rng.randf_range(250.0, 350.0), "k": smoothstep(0.0, 16.0, float(_stroke)),
			"tint": Color(0.75, 1.0, 0.85).lerp(Color(0.75, 0.72, 1.6), k)})
	_drawn += 1
	_stroke += 1


func _on_move(pos: Vector2, _rel: Vector2) -> void:
	if not mouse_down:
		return
	var gap := 13.0 * size.y / 1080.0
	while _last.distance_to(pos) > gap:
		# the foot of the lights follows the hand in soft bends, never a corner
		_last = _last.move_toward(pos, gap)
		_soft = lerpf(_soft, _last.y, 0.14)
		_fold(Vector2(_last.x, _soft))
		_run += gap
		if _run > size.x * 0.085:
			_run = 0.0
			note("bell", _step(_last), -22.0)
	if _drawn > 90:
		hint = "The lights hang a while, then fade. Draw as many as you like"


func _on_release(_pos: Vector2) -> void:
	for i in mini(16, mini(_stroke, _folds.size())):      # thins out where the hand left off
		_folds[-1 - i].k *= i / 16.0
