extends LoadingVignette
## Dusk over the outpost: the town glows on its ledge under the Wall, and
## sky lanterns rise into the first stars. Hold to fill a lantern of your own
## and let it go; one that climbs to the top of the sky stays there as a star.

const WARM := Vector3(1.0, 0.56, 0.24)
const MOST := 90

var _lanterns: Array = []
var _stars: Array = []       # lanterns that made it up: {pos, age}
var _auto := 0.0
var _ledge_y := 0.0
var _held := {}              # the one in your hand
var _sent := 0


func _init() -> void:
	super()
	title = "Lantern Night"
	lore = pick([
		"Every traveller who comes home lights one. Every one who doesn't, gets one lit for them.",
		"From the ledge the lanterns climb past the Wall's shoulder, and for a moment the stone looks warm.",
		"The innkeeper swears the oldest lanterns never come down.",
	])
	hint = "Hold to light a lantern, then let it go"
	tags = [&"outpost", &"title", &"any"]


func _art_shader() -> String:
	return """
void fragment() {
	vec2 uv = UV;
	vec3 col = texture(TEXTURE, uv).rgb;
	col = twinkle(TEXTURE, col, uv, (1.0 - smoothstep(0.42, 0.52, uv.y)) * (1.0 - smoothstep(0.59, 0.61, uv.x)));
	// every window and street lamp has a flame of its own
	float flame = smoothstep(0.14, 0.30, col.g - col.b) * smoothstep(0.50, 0.66, col.g) * within(uv, vec2(0.29, 0.655), vec2(1.1, 0.712), vec2(0.004));
	col *= 1.0 + flame * (0.7 * noise(vec2(uv.x * 170.0, t * 1.4)) - 0.12);
	col += vec3(1.0, 0.45, 0.16) * 0.10 * within(uv, vec2(0.56, 0.68), vec2(1.2, 0.70), vec2(0.06, 0.03)) * (0.8 + 0.2 * noise(vec2(t * 0.9, uv.x * 9.0)));
	// smoke and evening haze among the houses, so they sink into the air
	float haze = fbm(vec2(uv.x * 16.0 + t * 0.03, uv.y * 30.0 - t * 0.05));
	col = mix(col, vec3(0.62, 0.34, 0.34), haze * 0.55 * within(uv, vec2(0.30, 0.655), vec2(1.2, 0.705), vec2(0.03, 0.014)) * (1.0 - flame));
	// mist breathing at the cliff's foot
	float mist = fbm(vec2(uv.x * 7.0 - t * 0.035, uv.y * 13.0 + t * 0.02));
	col = mix(col, vec3(0.62, 0.42, 0.50), smoothstep(0.42, 0.85, mist) * 0.42 * smoothstep(0.80, 1.0, uv.y) * (1.0 - smoothstep(0.16, 0.5, uv.x)));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	_ledge_y = art(0.0, 0.69).y   # the painted ledge
	if art_material:
		art_material.set_shader_parameter("lamp_color", WARM)
	for i in 22:
		var l := _make(Vector2(art(rng.randf_range(0.3, 0.85), 0.0).x, _ledge_y))
		l.pos.y -= rng.randf_range(0.0, size.y * 0.6)
		l.age = rng.randf_range(4.0, 20.0)
		_lanterns.append(l)


func _make(at: Vector2, fill := 0.0) -> Dictionary:
	return {
		"pos": at,
		"vel": Vector2.ZERO,
		"vy": -rng.randf_range(18.0, 34.0) * size.y / 1080.0,
		"phase": rng.randf() * TAU,
		"sway": rng.randf_range(6.0, 16.0),
		"age": 0.0,
		"size": fill if fill > 0.0 else rng.randf_range(0.32, 0.6),
		"mine": fill > 0.0,
	}


func _tick(delta: float) -> void:
	var sc := size.y / 1080.0
	_auto -= delta
	if _auto <= 0.0 and _lanterns.size() < MOST:
		_auto = rng.randf_range(0.9, 2.0)
		_lanterns.append(_make(Vector2(art(rng.randf_range(0.32, 0.82), 0.0).x, _ledge_y + rng.randf_range(-6.0, 6.0))))
	if not _held.is_empty():
		_held.size = minf(_held.size + delta * 0.75, 1.9)
		_held.age += delta
		_held.vel = (mouse - _held.pos) * 7.0
		_held.pos += _held.vel * minf(delta, 0.05)
	for l in _lanterns:
		l.age += delta
		l.vel *= exp(-delta * 1.1)
		l.pos += (l.vel + Vector2(sin(l.age * 0.6 + l.phase) * l.sway + 4.0, l.vy * smoothstep(0.0, 2.0, l.age + 0.4))) * delta
		if l.pos.y < size.y * 0.07 and l.mine:
			_stars.append({"pos": l.pos, "age": 0.0})
			l.pos.y = -999.0
			note("bell", 9 + _stars.size() % 3, -27.0)
	_lanterns = _lanterns.filter(func(l): return l.pos.y > -60.0)
	if _stars.size() > 40:
		_stars.pop_front()
	for s in _stars:
		s.age += delta
	if _held.is_empty():
		set_lamp(mouse, 0.25, 7.0)
	else:
		set_lamp(_held.pos, (0.34 + 0.2 * _held.size) * (0.94 + 0.06 * sin(t * 9.0)), 6.0 - _held.size)


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var sc := size.y / 1080.0
	for l in (_lanterns + [_held] if not _held.is_empty() else _lanterns):
		# the town's own get smaller and dimmer the higher they climb
		var h := clampf(l.pos.y / size.y, 0.0, 1.0)
		var px: float = 78.0 * l.size * lerpf(0.5, 1.0, h) * sc
		var fl := 0.9 + 0.1 * sin(l.age * 7.0 + l.phase * 3.0) * sin(l.age * 3.1)
		var fade := clampf(l.age * 1.5 + (0.6 if l.mine else 0.0), 0.0, 1.0)
		if additive:
			glow(ci, l.pos, px * 4.2, Color(1.0, 0.50, 0.22, 0.13 * fl * fade))      # its light on the rock and the air
			glow(ci, l.pos, px * 1.7, Color(1.0, 0.46, 0.18, 0.34 * fl * fade))
			glow(ci, l.pos + Vector2(0, px * 0.18), px * 0.62, Color(1.0, 0.72, 0.38, 0.42 * fl * fade))
		else:
			var tilt := clampf(l.vel.x * 0.0012, -0.35, 0.35) + 0.05 * sin(l.age * 0.9 + l.phase)
			bit(ci, Bit.LANTERN, l.pos, px, tilt, Color(fl, fl, fl, fade))
	if additive:
		for s in _stars:
			var k := clampf(s.age, 0.0, 1.0) * (0.75 + 0.25 * sin(t * 1.6 + s.pos.x))
			var r := (1.0 + 2.5 * exp(-s.age * 1.5)) * sc
			glow(ci, s.pos, 26.0 * r, Color(1.0, 0.78, 0.5, 0.45 * k))
			glow(ci, s.pos, 6.0 * r, Color(1, 0.97, 0.9, k))
			for d in [Vector2(17, 0), Vector2(0, 17)]:
				ci.draw_line(s.pos - d * r, s.pos + d * r, Color(1.0, 0.86, 0.62, 0.35 * k), 1.2, true)


func _on_press(pos: Vector2) -> void:
	_held = _make(pos, 0.55)
	note("breath", 0, -24.0)


func _on_release(_pos: Vector2) -> void:
	if _held.is_empty():
		return
	_held.vel = _held.vel.limit_length(240.0 * size.y / 1080.0)
	_held.vy = -lerpf(64.0, 44.0, _held.size / 1.9) * size.y / 1080.0
	_held.age = 0.0
	note("bell", int(lerpf(6.0, -2.0, _held.size / 1.9)))
	_lanterns.append(_held)
	_held = {}
	_sent += 1
	if _sent == 2:
		hint = "Hold longer for a bigger one. Sweep past them to send them drifting"
	elif _sent == 5:
		hint = "Each of yours that reaches the top becomes a star"


func _on_move(pos: Vector2, rel: Vector2) -> void:
	var reach := 130.0 * size.y / 1080.0
	for l in _lanterns:
		var d: float = l.pos.distance_to(pos)
		if d < reach:
			l.vel += rel * 0.9 * (1.0 - d / reach)
			l.vel = l.vel.limit_length(160.0)
