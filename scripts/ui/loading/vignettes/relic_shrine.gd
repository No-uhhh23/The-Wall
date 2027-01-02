extends LoadingVignette
## A forgotten shrine inside the Wall: a relic sleeping in a ring of runes,
## lit by one shaft of daylight. Every rune has its note; once all of them
## are lit the relic wakes and plays your tune back to you.

var _runes: Array = []   # {ang, glyph: Array of PackedVector2Array, lit, glow}
var _dust: Array = []
var _awake := 0.0
var _spin := 0.0
var _center := Vector2.ZERO
var _radius := 0.0
var _tune: Array = []      # the order you lit them in
var _next_note := 0.0
var _at_note := 0
var _woken := 0


## Cut with a straight chisel: strokes in a box from -1 to 1.
const GLYPHS := [
	[[[-.4, 1], [-.4, -1], [.5, -.4], [-.4, .2]]], [[[0, 1], [0, -1]], [[-.6, -.5], [0, -1], [.6, -.5]]],
	[[[-.5, 1], [-.5, -1], [.5, 1], [.5, -1]]], [[[0, 1], [0, -1]], [[-.6, .1], [.6, -.5]]],
	[[[-.5, 1], [-.5, -1]], [[-.5, -1], [.5, -.5]], [[-.5, -.2], [.5, .3]]], [[[-.6, -.9], [.6, .9]], [[.6, -.9], [-.6, .9]]],
	[[[0, -1], [.6, 0], [0, 1], [-.6, 0], [0, -1]]], [[[-.5, 1], [-.5, -.5], [0, -1], [.5, -.5], [.5, 1]], [[-.5, .1], [.5, .1]]],
	[[[-.2, 1], [-.2, -1]], [[-.2, -.3], [.5, -.9]], [[-.2, .2], [.5, .8]]]]


func _init() -> void:
	super()
	title = "The Sleeping Relic"
	lore = pick([
		"Relics are not treasure. They are promises somebody made a very long time ago.",
		"The shrines in the shafts are older than the outpost, and older than its oldest story.",
		"Wake a relic and it remembers you. Whether that is good news depends on the relic.",
	])
	hint = "Every rune has a note. Light them all, in any order you like"
	tags = [&"outpost", &"any", &"title"]


func _art_shader() -> String:
	return """
uniform float awake = 0.0;
uniform float sung = 0.0;        // how many runes are lit, 0..1
void fragment() {
	vec2 uv = UV;
	vec3 col = texture(TEXTURE, uv).rgb;
	// daylight through the broken roof, dust turning in it
	vec2 p = uv * vec2(1.7778, 1.0);
	float across = dot(p - vec2(0.50, 0.0), normalize(vec2(1.0, -0.34)));
	float shaft = exp(-across * across * 52.0) * (1.0 - smoothstep(0.1, 0.95, uv.y));
	float dust = fbm(vec2(across * 9.0 + t * 0.03, uv.y * 4.0 - t * 0.05));
	col *= 1.0 + shaft * (dust - 0.35) * 1.1;
	col += vec3(0.95, 0.84, 0.58) * shaft * (0.03 + 0.14 * dust * dust);
	// the relic's own light finds the carving
	float d = length((uv - vec2(0.5, 0.45)) * vec2(1.7778, 1.0));
	float beat = 0.93 + 0.07 * sin(t * 1.6);
	float l = (0.30 + 0.45 * sung + 1.1 * awake) * beat;
	col *= 1.0 + vec3(1.0, 0.66, 0.30) * l * exp(-d * mix(5.2, 2.6, awake));
	float ang = atan(uv.y - 0.45, (uv.x - 0.5) * 1.7778);
	float rays = noise(vec2(ang * 5.0 + t * 0.10, 3.0)) * noise(vec2(ang * 11.0 - t * 0.13, 8.0));
	col += vec3(1.0, 0.74, 0.38) * rays * exp(-d * 3.6) * awake * 0.55;
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(1.0, 0.8, 0.5))
	_center = art(0.5, 0.45)   # the painted arch
	_radius = art_rect.size.y * 0.27
	var n := rng.randi_range(6, 8)
	var glyphs := GLYPHS.duplicate()
	glyphs.shuffle()
	for i in n:
		var strokes: Array = glyphs[i]
		_runes.append({"i": i, "ring": -9.0, "ang": lerpf(-PI - 0.38, 0.38, float(i) / (n - 1)), "glyph": strokes, "lit": false, "glow": 0.0, "hover": 0.0})
	for i in 70:
		_dust.append({"pos": Vector2(rng.randf() * size.x, rng.randf() * size.y), "seed": rng.randf() * 30.0})


func _rune_pos(r: Dictionary) -> Vector2:
	var a: float = r.ang + _spin
	return _center + Vector2(cos(a), sin(a) * 0.92) * _radius


func _tick(delta: float) -> void:
	var lit_count := 0
	for r in _runes:
		var target := 1.0 if r.lit else 0.0
		r.glow = lerpf(r.glow, target, 1.0 - exp(-delta * 4.0))
		var hov := 1.0 if _rune_pos(r).distance_to(mouse) < 46.0 else 0.0
		r.hover = lerpf(r.hover, hov, 1.0 - exp(-delta * 8.0))
		if r.lit:
			lit_count += 1
	var all_lit := lit_count == _runes.size()
	_awake = lerpf(_awake, 1.0 if all_lit else 0.0, 1.0 - exp(-delta * (1.2 if all_lit else 3.0)))
	_spin = 0.035 * sin(t * 0.5) * _awake      # awake, the whole ring stirs in the arch
	if art_material:
		art_material.set_shader_parameter("awake", _awake)
		art_material.set_shader_parameter("sung", lerpf(0.0, float(lit_count) / _runes.size(), 1.0))
	set_lamp(mouse, 0.45, 7.0)
	# awake, it plays your tune back, twice, softly
	if all_lit and _at_note < _tune.size() * 2 and t > _next_note:
		var r: Dictionary = _runes[_tune[_at_note % _tune.size()]]
		r.ring = t
		note("bell", r.i, -22.0)
		_at_note += 1
		_next_note = t + (0.42 if _at_note % _tune.size() else 1.3)
	for d in _dust:
		var s: float = d.seed
		d.pos += Vector2(sin(t * 0.2 + s) * 6.0, -4.0 + cos(t * 0.3 + s) * 4.0) * delta
		if _awake > 0.1:
			var to_c: Vector2 = _center - d.pos
			d.pos += Vector2(-to_c.y, to_c.x).normalized() * 40.0 * _awake * delta
		if d.pos.y < -10:
			d.pos.y = size.y + 10


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var sc := size.y / 1080.0
	if additive:
		for d in _dust:
			# brighter inside the shaft of light
			var u := uv_of(d.pos)
			var asp := size.x / size.y
			var pp := Vector2(u.x * asp, u.y)
			var sd := Vector2(0.45, -1.0).normalized()
			var across := (pp - Vector2(asp * 0.3, 1.0)).dot(Vector2(-sd.y, sd.x))
			var inside := exp(-across * across * 90.0)
			glow(ci, d.pos, 4.0 * sc, Color(1.0, 0.92, 0.75, 0.15 + 0.6 * inside + 0.4 * _awake))
		for r in _runes:
			var p := _rune_pos(r)
			var g: float = r.glow
			glow(ci, p, 80.0 * sc, Color(1.0, 0.7, 0.3, 0.16 * g + 0.10 * r.hover))
			var age: float = t - r.ring
			if age < 1.5:
				bit(ci, Bit.RING, p, (74.0 + 110.0 * age / 1.5) * sc, 0.0, Color(1.0, 0.82, 0.5, 0.6 * pow(1.0 - age / 1.5, 2.0)))
			if g > 0.02:      # a thread of light to the relic
				ci.draw_line(p.lerp(_center, 0.17), _center, Color(1.0, 0.75, 0.38, 0.10 * g), 5.0 * sc, true)
				ci.draw_line(p.lerp(_center, 0.17), _center, Color(1.0, 0.86, 0.58, 0.22 * g), 1.4 * sc, true)
		# the relic
		var pulse := 0.8 + 0.2 * sin(t * 2.0)
		glow(ci, _center, (60.0 + 140.0 * _awake) * sc, Color(1.0, 0.8, 0.45, (0.25 + 0.5 * _awake) * pulse))
	else:
		for r in _runes:
			var p := _rune_pos(r)
			var g: float = r.glow
			var h: float = r.hover
			var base := Color(0.62, 0.53, 0.42).lerp(Color(1.0, 0.82, 0.45), g)
			base = base.lerp(Color(0.75, 0.62, 0.45), h * (1.0 - g) * 0.6)
			# a worn stone disc, raised: its upper left edge has the light, its lower right the shade
			var rad := 33.0 * sc
			ci.draw_circle(p + Vector2(3, 5) * sc, rad * 1.06, Color(0, 0, 0, 0.45), true, -1.0, true)
			ci.draw_circle(p, rad, Color(0.27, 0.235, 0.195).lerp(Color(0.24, 0.17, 0.10), g), true, -1.0, true)
			ci.draw_circle(p + Vector2(1.5, 1.5) * sc, rad * 0.86, Color(0.17, 0.148, 0.125).lerp(Color(0.17, 0.11, 0.06), g), true, -1.0, true)
			ci.draw_arc(p, rad - 1.0 * sc, PI * 0.95, PI * 1.75, 24, Color(0.46, 0.41, 0.33, 0.8), 1.8 * sc, true)
			ci.draw_arc(p, rad - 1.0 * sc, PI * 0.0, PI * 0.7, 24, Color(0.02, 0.02, 0.02, 0.8), 2.2 * sc, true)
			if g < 0.5:      # unlit ones catch a slow gleam, one after another: touch me
				var gleam := pow(maxf(0.0, sin(t * 1.1 - float(r.i) * 0.8)), 6.0) * (1.0 - g * 2.0)
				ci.draw_arc(p, rad + 3.0 * sc, 0.0, TAU, 44, Color(1.0, 0.86, 0.6, 0.12 + 0.4 * gleam), 2.0 * sc, true)
			if g > 0.02:      # lit ones also carry a bright rim: told by shape, not only by colour
				ci.draw_arc(p, rad + 5.0 * sc, -PI * 0.5, -PI * 0.5 + TAU * g, 44, Color(1.0, 0.84, 0.52, 0.9 * g), 2.2 * sc, true)
			for stroke in r.glyph:
				var pts := PackedVector2Array()
				for q in stroke:
					pts.append(p + Vector2(q[0], q[1]) * 15.0 * sc)
				for q in pts.size():
					pts[q] += Vector2(1.2, 1.6) * sc
				ci.draw_polyline(pts, Color(0, 0, 0, 0.6), 3.4 * sc, true)
				for q in pts.size():
					pts[q] -= Vector2(1.2, 1.6) * sc
				ci.draw_polyline(pts, base, 3.3 * sc, true)
		# the relic: a cut crystal, turning a little as it hangs
		var c := _center + Vector2(0, sin(t * 1.2) * 6.0 * sc)
		var a := Color(0.62, 0.52, 0.46).lerp(Color.WHITE, clampf(_awake + 0.35 * _song(), 0.0, 1.0))
		bit(ci, Bit.CRYSTAL, c, 150.0 * sc, sin(t * 0.5) * 0.04, a, false, Vector2(0.94 + 0.06 * sin(t * 0.8), 1.0))


func _song() -> float:
	var n := 0.0
	for r in _runes:
		n += r.glow
	return n / _runes.size()


func _touch(pos: Vector2, take_back: bool) -> void:
	for r in _runes:
		if _rune_pos(r).distance_to(pos) < 46.0 * size.y / 1080.0:
			if r.lit:
				if take_back:
					r.lit = false
					_tune.erase(r.i)
					note("bell", r.i - 5, -24.0)
				return
			r.lit = true
			r.ring = t
			_tune.append(r.i)
			note("bell", r.i, -16.0)
			if _tune.size() == _runes.size():
				_at_note = 0
				_next_note = t + 1.6
				_woken += 1
				note("hum", 2, -14.0)
				hint = "It remembers your tune. Touch again to let it sleep"
			return


func _on_press(pos: Vector2) -> void:
	if _awake > 0.9:
		# a second touch lets it sleep again, so the toy can be replayed
		for r in _runes:
			r.lit = false
		_tune.clear()
		note("breath", -2, -20.0)
		hint = "Light them in another order for another tune"
		return
	_touch(pos, true)


func _on_move(pos: Vector2, _rel: Vector2) -> void:
	if mouse_down and _awake < 0.5:
		_touch(pos, false)
