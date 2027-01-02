extends LoadingVignette
## The cliff's edge at golden hour: the sea of cloud rolling out to far
## peaks. Lead a long silk ribbon about the sky and let it fly off; the
## longer you hold, the more the wind gets up.

var _wind := 0.0
var _flow := 0.0
var _ribbons: Array = []     # {pts, vel, age, tint, free, w, phase}
var _mine := {}
var _auto := 2.0
var _flown := 0
var _run := 0.0

const LINKS := 44
const SILK := [Color(0.86, 0.20, 0.20), Color(0.97, 0.90, 0.78), Color(0.95, 0.62, 0.20), Color(0.26, 0.48, 0.72), Color(0.55, 0.30, 0.58)]


func _init() -> void:
	super()
	title = "The Edge of the World"
	lore = pick([
		"Below the outpost there is only cloud. Some days it parts, and nobody talks about what they saw.",
		"The wind off the cliff carries seeds from lands no map has a name for.",
		"Guides tie a ribbon to the railing for every climber they bring up. The railing is mostly ribbon now.",
	])
	hint = "Hold and lead a ribbon through the sky. Let go and the wind takes it"
	tags = [&"outpost", &"title", &"verdant", &"stonehorn", &"any"]


func _art_shader() -> String:
	return """
uniform float flow = 0.0;
uniform float wind = 0.0;
void fragment() {
	vec2 uv = UV;
	vec3 still = texture(TEXTURE, uv).rgb;
	// the cloud sea: near banks slide faster than far ones, and heave a little
	float sea = smoothstep(0.625, 0.68, uv.y);
	float cliff = 1.0 - smoothstep(0.0, 0.012, uv.x - 0.212 + max(uv.y - 0.74, 0.0) * 0.16);
	cliff *= smoothstep(0.70, 0.71, uv.y);
	sea *= 1.0 - max(cliff, (1.0 - smoothstep(0.205, 0.235, uv.x)) * smoothstep(0.685, 0.70, uv.y) * (1.0 - smoothstep(0.80, 0.84, uv.y)));
	float nearer = smoothstep(0.62, 1.0, uv.y);
	vec2 way = vec2(mix(0.010, 0.055, nearer), (noise(vec2(uv.x * 7.0, uv.y * 9.0)) - 0.5) * 0.014);
	vec3 rolling = stream(TEXTURE, uv, way, flow * 0.16);
	// high streaks of cloud
	float sky = 1.0 - smoothstep(0.40, 0.48, uv.y);
	vec3 high = stream(TEXTURE, uv, vec2(0.022, 0.0), flow * 0.10);
	vec3 col = mix(mix(still, high, sky), rolling, sea);
	// light travelling over the billows
	float shine = fbm(vec2(uv.x * 3.0 - flow * 0.10, uv.y * 8.0));
	col *= 1.0 + sea * (shine - 0.42) * 0.55;
	float sun = exp(-length((uv - vec2(0.625, 0.505)) * vec2(1.3, 2.0)) * 5.0);
	col += vec3(1.0, 0.62, 0.28) * sun * (0.10 + 0.05 * sin(t * 0.35)) * (1.0 - cliff);
	// wisps blown past in front
	float wisp = fbm(vec2(uv.x * 2.2 - flow * 0.42, uv.y * 7.0 + flow * 0.03));
	col = mix(col, vec3(1.0, 0.82, 0.70), smoothstep(0.55, 0.9, wisp) * (0.10 + 0.30 * wind) * smoothstep(0.45, 0.9, uv.y));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(1.0, 0.75, 0.45))


func _ribbon(at: Vector2, tint: Color) -> Dictionary:
	var pts := PackedVector2Array()
	for i in LINKS:
		pts.append(at - Vector2(i * 0.5, 0))
	return {"pts": pts, "vel": Vector2.ZERO, "age": 0.0, "tint": tint, "free": false, "w": rng.randf_range(9.0, 13.0), "phase": rng.randf() * TAU}


func _tick(delta: float) -> void:
	var sc := size.y / 1080.0
	_wind = lerpf(_wind, 1.0 if mouse_down else 0.0, 1.0 - exp(-delta * 0.5))
	_flow += delta * (0.35 + _wind * 1.1)
	if art_material:
		art_material.set_shader_parameter("flow", _flow)
		art_material.set_shader_parameter("wind", _wind)
	set_lamp(mouse, 0.18, 6.0)
	_auto -= delta
	if _auto <= 0.0 and _ribbons.size() < 7:
		_auto = rng.randf_range(5.0, 9.0)
		var r := _ribbon(Vector2(-30, size.y * rng.randf_range(0.2, 0.6)), pick(SILK))
		r.free = true
		r.w *= 0.6
		r.vel = Vector2(150.0 * sc, 0)
		_ribbons.append(r)
	if not _mine.is_empty():
		_follow(_mine, mouse, delta, sc)
	for r in _ribbons:
		# off on the wind: a slow wave, and now and then a loop
		var turn := sin(r.age * 0.7 + r.phase) * 0.9
		if fposmod(r.age + r.phase, 9.0) < 1.5:
			turn = -TAU / 1.5
		r.vel = r.vel.rotated(turn * delta).lerp(Vector2((190.0 + 120.0 * _wind) * sc, sin(r.age * 0.8 + r.phase) * 50.0 * sc), 1.0 - exp(-delta * 0.7))
		_follow(r, r.pts[0] + r.vel * delta, delta, sc)
	_ribbons = _ribbons.filter(func(r): return r.age < 40.0 and r.pts[LINKS - 1].x < size.x + 60.0 and r.pts[0].y > -size.y * 0.5)


## The head goes where it is led; each link trails the one before it and is stirred by the wind.
func _follow(r: Dictionary, to: Vector2, delta: float, sc: float) -> void:
	r.age += delta
	var pts: PackedVector2Array = r.pts
	pts[0] = pts[0].lerp(to, 1.0 if r.free else 1.0 - exp(-delta * 16.0))
	var gap := 13.0 * sc
	for i in range(1, LINKS):
		var k := float(i) / LINKS
		var p := pts[i] + Vector2(30.0 + 90.0 * _wind, 26.0 + sin(r.age * 2.3 - i * 0.28 + r.phase) * 70.0 * k) * sc * delta * (0.4 if r.free else 1.0)
		var d := p - pts[i - 1]
		if d.length() > gap:
			p = pts[i - 1] + d.normalized() * gap
		pts[i] = p
	r.pts = pts


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	if additive:
		return
	var sc := size.y / 1080.0
	for r in _ribbons:
		_silk(ci, r, sc)
	if not _mine.is_empty():
		_silk(ci, _mine, sc)


## Silk turning as it flies: it narrows to an edge, shows its shaded back, and comes round again.
func _silk(ci: CanvasItem, r: Dictionary, sc: float) -> void:
	var pts: PackedVector2Array = r.pts
	var last_a := Vector2.ZERO
	var last_b := Vector2.ZERO
	var last_c := Color.WHITE
	for i in LINKS:
		var k := float(i) / (LINKS - 1)
		var d := pts[mini(i + 1, LINKS - 1)] - pts[maxi(i - 1, 0)]
		var n := d.normalized().orthogonal() if d.length() > 0.01 else Vector2.UP
		var twist := sin(i * 0.23 - r.age * 1.9 + r.phase)
		var w: float = r.w * sc * (0.22 + 0.78 * absf(twist)) * smoothstep(0.03, 0.12, k) * (1.0 - 0.35 * k)
		var tint: Color = r.tint
		var c := tint.lightened(0.28 * twist) if twist > 0.0 else tint.darkened(-0.42 * twist)
		c = c.lerp(Color(1.0, 0.72, 0.5), 0.14)
		c.a = clampf(r.age * 2.0, 0.0, 1.0) * (1.0 - smoothstep(0.8, 1.0, k))
		var a := pts[i] + n * w
		var b := pts[i] - n * w
		if i > 0 and (a - last_a).length() + (b - last_b).length() > 0.5:
			# one edge in the sun, a fold of shade toward the other: cloth, not paper
			var sun := Color(1.0, 0.84, 0.60, c.a)
			var hi := c.lerp(sun, 0.42)
			var lo := c.darkened(0.34)
			for q in [[last_a, a, last_a.lerp(last_b, 0.45), a.lerp(b, 0.45), hi, c], [last_a.lerp(last_b, 0.45), a.lerp(b, 0.45), last_b, b, c, lo]]:
				ci.draw_primitive(PackedVector2Array([q[0], q[1], q[3]]), PackedColorArray([q[4], q[4], q[5]]), PackedVector2Array())
				ci.draw_primitive(PackedVector2Array([q[0], q[3], q[2]]), PackedColorArray([q[4], q[5], q[5]]), PackedVector2Array())
			ci.draw_line(last_a, a, Color(c.lightened(0.25), c.a * 0.7), 1.2, true)
			ci.draw_line(last_b, b, Color(c.darkened(0.34), c.a * 0.7), 1.2, true)
		last_a = a
		last_b = b
		last_c = c


func _on_press(pos: Vector2) -> void:
	_mine = _ribbon(pos, SILK[_flown % SILK.size()])
	_run = 0.0
	note("breath", 2, -20.0)
	note("bell", step_at(pos), -20.0)


func _on_move(pos: Vector2, rel: Vector2) -> void:
	if not mouse_down:
		return
	_run += rel.length()
	if _run > size.x * 0.11:
		_run = 0.0
		note("bell", step_at(pos), -23.0)


func _on_release(_pos: Vector2) -> void:
	if _mine.is_empty():
		return
	_mine.free = true
	_mine.vel = ((_mine.pts[0] - _mine.pts[3]) * 6.0).limit_length(420.0 * size.y / 1080.0)
	_ribbons.append(_mine)
	if _ribbons.size() > 10:
		_ribbons.pop_front()
	_mine = {}
	_flown += 1
	note("breath", 4, -22.0)
	if _flown == 2:
		hint = "Hold on longer and the wind gets up. Try a loop"
