extends LoadingVignette
## Deepwood at dusk: old trunks in mist and slanting light. The fireflies
## follow you and light the wood as they go; hold still and they gather into
## the shape of something that lives there.

## Drawn by the fireflies, as lines in a box from -1 to 1 (y down).
const SHAPES := {
	"stag": [[[0, -0.13], [-0.14, -0.08], [-0.2, 0.16], [-0.11, 0.56], [0, 0.7], [0.11, 0.56], [0.2, 0.16], [0.14, -0.08], [0, -0.13]], [[-0.1, -0.12], [-0.2, -0.36], [-0.5, -0.52], [-0.6, -0.92]], [[0.1, -0.12], [0.2, -0.36], [0.5, -0.52], [0.6, -0.92]], [[-0.19, -0.34], [-0.2, -0.56], [-0.12, -0.78]], [[0.19, -0.34], [0.2, -0.56], [0.12, -0.78]], [[-0.4, -0.47], [-0.42, -0.66], [-0.36, -0.86]], [[0.4, -0.47], [0.42, -0.66], [0.36, -0.86]], [[-0.55, -0.6], [-0.72, -0.62], [-0.88, -0.76]], [[0.55, -0.6], [0.72, -0.62], [0.88, -0.76]], [[-0.17, 0.0], [-0.4, 0.04], [-0.56, -0.1], [-0.36, -0.16], [-0.14, -0.08]], [[0.17, 0.0], [0.4, 0.04], [0.56, -0.1], [0.36, -0.16], [0.14, -0.08]], [[-0.12, 0.16], [-0.07, 0.19]], [[0.12, 0.16], [0.07, 0.19]], [[-0.05, 0.55], [0, 0.6], [0.05, 0.55]]],
	"owl": [[[0, -0.62], [-0.22, -0.68], [-0.44, -0.86], [-0.46, -0.46], [-0.5, 0.0], [-0.44, 0.44], [-0.2, 0.76], [0, 0.8], [0.2, 0.76], [0.44, 0.44], [0.5, 0.0], [0.46, -0.46], [0.44, -0.86], [0.22, -0.68], [0, -0.62]], [[-0.05, -0.38], [-0.09, -0.27], [-0.2, -0.23], [-0.31, -0.27], [-0.35, -0.38], [-0.31, -0.49], [-0.2, -0.53], [-0.09, -0.49], [-0.05, -0.38]], [[0.35, -0.38], [0.31, -0.27], [0.2, -0.23], [0.09, -0.27], [0.05, -0.38], [0.09, -0.49], [0.2, -0.53], [0.31, -0.49], [0.35, -0.38]], [[-0.05, -0.24], [0, -0.12], [0.05, -0.24]], [[-0.44, -0.06], [-0.24, 0.26], [-0.3, 0.66]], [[0.44, -0.06], [0.24, 0.26], [0.3, 0.66]], [[-0.96, 0.9], [-0.4, 0.84], [0.3, 0.88], [0.96, 0.78]]],
	"hare": [[[-.72, .80], [-.80, .40], [-.52, .06], [-.10, -.02], [.14, -.14], [.20, -.34], [.06, -.90], [.24, -.84], [.34, -.44]],
		[[.34, -.44], [.46, -.92], [.60, -.82], [.52, -.38], [.74, -.16], [.66, .04], [.44, .12], [.42, .42], [.56, .74], [.50, .84], [.28, .82], [.20, .52]], [[.10, .56], [.04, .80], [-.30, .84], [-.66, .84], [-.72, .80]], [[-.18, .78], [-.10, .42], [-.38, .24], [-.60, .38]], [[-.80, .44], [-.94, .36], [-.90, .22], [-.74, .28]]],
	"moth": [[[0, -.50], [0, .60]], [[0, -.30], [-.50, -.78], [-.94, -.62], [-.84, -.12], [-.40, .06], [0, .0]], [[0, -.30], [.50, -.78], [.94, -.62], [.84, -.12], [.40, .06], [0, .0]],
		[[-.10, .06], [-.56, .24], [-.60, .66], [-.30, .76], [0, .34]], [[.10, .06], [.56, .24], [.60, .66], [.30, .76], [0, .34]], [[0, -.50], [-.18, -.80]], [[0, -.50], [.18, -.80]]],
}

var _flies: Array = []
var _spots: PackedVector2Array     # where the shape wants them
var _order: Array = []
var _form := 0.0                   # how much of the shape is there
var _whole := false
var _centre := Vector2.ZERO
var _still := 0.0


func _init() -> void:
	super()
	title = "The Deepwood"
	lore = pick([
		"The trees here are older than the Wall. Some say they remember what was before it.",
		"Follow the fireflies and you'll find water. Follow them too far and you won't find your way back.",
		"Deepwood moss glows faintly blue. Old hunters dry it for lantern wicks.",
	])
	hint = "The fireflies follow you. Hold still with them and watch"
	tags = [&"deepwood", &"verdant", &"any"]


func _art_shader() -> String:
	return """
uniform float hush = 0.0;       // the wood dims while the fireflies draw
void fragment() {
	vec2 uv = UV;
	float high = 1.0 - smoothstep(0.0, 0.5, uv.y);
	uv.x += sin(t * 0.5 + uv.x * 14.0 + uv.y * 5.0) * 0.0011 * high;      // the boughs stir
	vec3 col = texture(TEXTURE, uv).rgb;
	float light = smoothstep(0.12, 0.5, col.g);
	// slanting light, coming and going as leaves move far above
	float across = uv.x * 1.78 * 0.86 - uv.y * 0.5;
	float ray = noise(vec2(across * 9.0 + 3.0, t * 0.10)) * noise(vec2(across * 23.0, t * 0.16 + 9.0));
	col += vec3(0.50, 0.62, 0.30) * ray * (0.10 + 0.55 * light) * (1.0 - smoothstep(0.35, 0.9, uv.y));
	// mist winding between the trunks
	float m = fbm(vec2(uv.x * 4.0 + t * 0.025, uv.y * 9.0 - t * 0.012)) ;
	float band = smoothstep(0.50, 0.74, uv.y) * (1.0 - smoothstep(0.80, 0.94, uv.y));
	col = mix(col, vec3(0.42, 0.56, 0.42), smoothstep(0.38, 0.8, m) * band * 0.42);
	col *= 1.0 - hush * (0.32 + 0.34 * smoothstep(0.2, 0.7, col.g));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(0.95, 1.0, 0.42))
	for i in 130:
		_flies.append({
			"pos": art(rng.randf(), rng.randf_range(0.25, 0.95)),
			"vel": Vector2.ZERO,
			"phase": rng.randf() * TAU,
			"blink": rng.randf_range(0.5, 1.2),
			"seed": rng.randf() * 100.0,
			"near": rng.randf() < 0.25,
		})
	_order = SHAPES.keys()
	_order.shuffle()


## The corners of a line, rounded.
static func _round(l: Array) -> Array:
	if l.size() < 3:
		return l
	var at := func(i: int) -> Vector2: return Vector2(l[clampi(i, 0, l.size() - 1)][0], l[clampi(i, 0, l.size() - 1)][1])
	var out := [l[0]]
	for i in l.size() - 1:
		for k in range(1, 7):
			var p: Vector2 = at.call(i).cubic_interpolate(at.call(i + 1), at.call(i - 1), at.call(i + 2), k / 6.0)
			out.append([p.x, p.y])
	return out


## Even steps along the lines of a shape, one for each firefly that takes part.
func _along(sketch: Array, n: int) -> PackedVector2Array:
	var lines := sketch.map(_round)
	var total := 0.0
	for l in lines:
		for i in range(1, l.size()):
			total += Vector2(l[i - 1][0], l[i - 1][1]).distance_to(Vector2(l[i][0], l[i][1]))
	var out := PackedVector2Array()
	var step := total / n
	for l in lines:
		var left := 0.0
		for i in range(1, l.size()):
			var a := Vector2(l[i - 1][0], l[i - 1][1])
			var b := Vector2(l[i][0], l[i][1])
			var d := a.distance_to(b)
			while left < d:
				out.append(a.lerp(b, left / d))
				left += step
			left -= d
	return out


func _tick(delta: float) -> void:
	var sc := size.y / 1080.0
	var reach := 340.0 * sc
	var holding := mouse_down and not _spots.is_empty()
	if holding:
		var big := 250.0 * sc
		var to := mouse.clamp(Vector2(big, big * 0.9), Vector2(size.x - big, size.y * 0.74))
		_centre = _centre.lerp(to, 1.0 - exp(-delta * 2.0))
	_form = move_toward(_form, 1.0 if holding else 0.0, delta * (0.45 if holding else 0.9))
	var pull := smoothstep(0.0, 0.75, _form)
	for i in _flies.size():
		var f: Dictionary = _flies[i]
		var s: float = f.seed
		var wander := Vector2(sin(t * 0.7 + s) + sin(t * 1.9 + s * 2.0) * 0.5,
				cos(t * 0.6 + s * 1.3) + sin(t * 1.4 + s * 0.7) * 0.5) * 22.0
		if holding and i < _spots.size():
			var spot := _centre + _spots[i] * 235.0 * sc
			var d: Vector2 = spot - f.pos
			wander = wander.lerp(d * 2.6 + wander * 0.15, pull)
			f.vel = f.vel.lerp(wander.limit_length(620.0 * sc), 1.0 - exp(-delta * (1.2 + 5.0 * pull)))
		else:
			var to_m: Vector2 = mouse - f.pos
			var d := to_m.length()
			if d < reach and d > 1.0 and not holding:
				# drift in, then circle
				wander += to_m / d * 45.0 * (1.0 - d / reach) + Vector2(-to_m.y, to_m.x) / d * 30.0 * (1.0 - d / reach)
			f.vel = f.vel.lerp(wander, 1.0 - exp(-delta * 1.2))
		f.pos += f.vel * delta
		if f.pos.x < -30: f.pos.x = size.x + 20
		if f.pos.x > size.x + 30: f.pos.x = -20
		# no hard ceiling or floor (they used to pile up along one line): a soft
		# pull back into the wood, and they dim as they rise into the canopy
		var top := size.y * 0.18
		var bottom := size.y * 0.96
		if f.pos.y < top:
			f.vel.y += (top - f.pos.y) * 2.0 * delta
		elif f.pos.y > bottom:
			f.vel.y -= (f.pos.y - bottom) * 2.0 * delta
	if _form >= 1.0 and not _whole:
		_whole = true
		note("bell", 0, -19.0)
		note("bell", 2, -21.0)
		note("bell", 4, -23.0)
		hint = "Let go, and hold again somewhere else"
	set_lamp(_centre if _form > 0.3 else mouse, 0.4, 6.0)
	if art_material:
		art_material.set_shader_parameter("hush", pull)


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if not additive:
		return
	var sc := size.y / 1080.0
	for i in _flies.size():
		var f: Dictionary = _flies[i]
		var b := pow(maxf(0.0, sin(t * f.blink + f.phase)), 2.0) * 0.85 + 0.15
		if i < _spots.size():
			b = lerpf(b, 0.85 + 0.15 * sin(t * 2.0 + f.phase), _form)
		b *= smoothstep(-0.02, 0.2, f.pos.y / size.y)   # lost among the leaves up top
		var k := (1.6 if f.near else 1.0) * sc * lerpf(1.0, 0.7 + 0.3 * sin(f.seed), _form)
		glow(ci, f.pos, 26.0 * k, Color(0.6, 0.95, 0.3, 0.28 * b))
		glow(ci, f.pos, lerpf(4.5, 9.0, _form) * k, Color(1.0, 1.0, 0.7, 0.95 * b))


func _on_press(pos: Vector2) -> void:
	var kind: String = _order.pop_front()
	_order.append(kind)
	_spots = _along(SHAPES[kind], 104)
	_spots.resize(mini(_spots.size(), _flies.size()))
	for i in _spots.size():      # a swarm, not a string of beads
		_spots[i] += Vector2(rng.randfn(0.0, 0.008), rng.randfn(0.0, 0.008))
	_centre = pos
	_whole = false
	_form = 0.0
	note("breath", 0, -25.0)


func _on_release(_pos: Vector2) -> void:
	# they part softly, all at once aglow
	for f in _flies:
		var d: Vector2 = f.pos - _centre
		var l := maxf(d.length(), 8.0)
		if l < 420.0:
			f.vel += d / l * 130.0
			f.phase = -t * f.blink + PI * 0.5
