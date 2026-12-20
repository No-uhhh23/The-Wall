extends LoadingVignette
## A forgotten shrine inside the Wall: a relic sleeping in a ring of runes,
## lit by one shaft of daylight. Touch every rune to wake the relic.

var _runes: Array = []   # {ang, glyph: Array of PackedVector2Array, lit, glow}
var _dust: Array = []
var _awake := 0.0
var _spin := 0.0
var _center := Vector2.ZERO
var _radius := 0.0


func _init() -> void:
	super()
	title = "The Sleeping Relic"
	lore = pick([
		"Relics are not treasure. They are promises somebody made a very long time ago.",
		"The shrines in the shafts are older than the outpost, and older than its oldest story.",
		"Wake a relic and it remembers you. Whether that is good news depends on the relic.",
	])
	hint = "Touch each rune to wake the relic"
	tags = [&"outpost", &"any", &"title"]


func _shader() -> String:
	return """
uniform float awake = 0.0;
uniform float lit = 0.0;
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec2 c = vec2(asp * 0.5, 0.55);
	// carved stone wall
	float blocks = fbm(p * vec2(6.0, 9.0) + seed);
	vec3 stone = mix(vec3(0.06, 0.055, 0.07), vec3(0.15, 0.13, 0.14), blocks);
	vec2 bq = p * vec2(5.0, 11.0);
	float row = floor(bq.y);
	bq.x = bq.x * (0.8 + 0.5 * hash(vec2(row, seed))) + hash(vec2(row, 3.0));
	vec2 bf = fract(bq);
	float mortar = 1.0 - smoothstep(0.0, 0.05, min(min(bf.x, 1.0 - bf.x) * 0.6, min(bf.y, 1.0 - bf.y)));
	stone *= (0.82 + 0.3 * hash(floor(bq) + seed)) * (1.0 - mortar * 0.55);
	// concentric carved rings around the relic
	float r = length(p - c);
	float rings = smoothstep(0.35, 0.5, sin(r * 70.0)) * (1.0 - smoothstep(0.18, 0.42, r));
	float ring_glow = rings * (0.1 + lit * 0.6 + awake * 0.6);
	stone += vec3(1.0, 0.7, 0.3) * ring_glow * 0.35;
	stone -= vec3(0.03) * rings;
	// arch around the alcove
	float arch_r = length((p - vec2(c.x, 0.48)) * vec2(1.0, 0.8));
	float alcove = 1.0 - smoothstep(0.38, 0.385, arch_r);
	alcove = max(alcove * step(0.1, p.y), (1.0 - smoothstep(0.3, 0.305, abs(p.x - c.x) / 1.0)) * step(p.y, 0.48) * step(0.1, p.y));
	vec3 col = mix(stone * 0.55, stone, alcove);
	float arch_edge = (1.0 - smoothstep(0.0, 0.01, abs(arch_r - 0.385))) * step(0.48, p.y);
	col += vec3(0.35, 0.28, 0.22) * arch_edge * 0.5;
	// floor
	float fl = below(p.y, 0.12);
	col = mix(col, vec3(0.09, 0.08, 0.09) + vec3(0.2, 0.12, 0.05) * awake * exp(-abs(p.x - c.x) * 3.0), fl);
	// a shaft of daylight from the upper left
	vec2 sd = normalize(vec2(0.45, -1.0));
	float across = dot(p - vec2(asp * 0.3, 1.0), vec2(-sd.y, sd.x));
	float shaft = exp(-across * across * 90.0) * smoothstep(0.0, 0.8, p.y);
	col += vec3(0.9, 0.85, 0.65) * shaft * 0.25 * (0.85 + 0.15 * fbm(vec2(across * 30.0, t * 0.1)));
	// the relic's own light
	col += vec3(1.0, 0.75, 0.35) * exp(-r * mix(9.0, 3.5, awake)) * (0.15 + 0.5 * awake + 0.2 * lit);
	// rays when awake
	float a = atan(p.y - c.y, p.x - c.x);
	float rays = pow(0.5 + 0.5 * sin(a * 14.0 + t * 0.5), 8.0) * exp(-r * 2.5) * awake;
	col += vec3(1.0, 0.85, 0.5) * rays * 0.6;
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


func _setup() -> void:
	_center = art(0.5, 0.45)   # the painted arch
	_radius = art_rect.size.y * 0.27
	var n := rng.randi_range(6, 8)
	for i in n:
		var strokes: Array = []
		var count := rng.randi_range(2, 4)
		for s in count:
			var pts := PackedVector2Array()
			var segs := rng.randi_range(2, 3)
			var pt := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1))
			pts.append(pt)
			for k in segs:
				pt = (pt + Vector2(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.2, 1.2))).clamp(Vector2(-1, -1), Vector2(1, 1))
				pts.append(pt)
			strokes.append(pts)
		_runes.append({"ang": -PI * 0.5 + TAU * i / n, "glyph": strokes, "lit": false, "glow": 0.0, "hover": 0.0})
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
	_spin += delta * 0.25 * _awake
	bg_material.set_shader_parameter("awake", _awake)
	bg_material.set_shader_parameter("lit", float(lit_count) / float(_runes.size()))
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
			glow(ci, p, 70.0 * sc, Color(1.0, 0.7, 0.3, 0.12 * g + 0.08 * r.hover))
		# the relic
		var pulse := 0.8 + 0.2 * sin(t * 2.0)
		glow(ci, _center, (60.0 + 140.0 * _awake) * sc, Color(1.0, 0.8, 0.45, (0.25 + 0.5 * _awake) * pulse))
	else:
		for r in _runes:
			var p := _rune_pos(r)
			var g: float = r.glow
			var h: float = r.hover
			var base := Color(0.32, 0.27, 0.24).lerp(Color(1.0, 0.82, 0.45), g)
			base = base.lerp(Color(0.75, 0.62, 0.45), h * (1.0 - g) * 0.6)
			# stone disc
			ci.draw_circle(p, 30.0 * sc, Color(0.1, 0.09, 0.1, 0.9))
			ci.draw_arc(p, 30.0 * sc, 0, TAU, 40, base * Color(1, 1, 1, 0.8), 1.5, true)
			for stroke in r.glyph:
				var pts := PackedVector2Array()
				for q in stroke:
					pts.append(p + q * 15.0 * sc)
				ci.draw_polyline(pts, base, 2.4 * sc, true)
		# the relic: a faceted crystal
		var bob := sin(t * 1.2) * 6.0 * sc
		var c := _center + Vector2(0, bob)
		var w := 26.0 * sc
		var hgt := 48.0 * sc
		var a := Color(0.95, 0.75, 0.4).lerp(Color(1.0, 0.95, 0.8), _awake)
		var dark := Color(0.5, 0.32, 0.18).lerp(Color(1.0, 0.8, 0.5), _awake)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hgt), c + Vector2(w, -hgt * 0.15), c + Vector2(0, hgt * 0.7)]), dark)
		ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -hgt), c + Vector2(-w, -hgt * 0.15), c + Vector2(0, hgt * 0.7)]), a)
		ci.draw_polyline(PackedVector2Array([c + Vector2(0, -hgt), c + Vector2(w, -hgt * 0.15), c + Vector2(0, hgt * 0.7),
				c + Vector2(-w, -hgt * 0.15), c + Vector2(0, -hgt)]), Color(1.0, 0.95, 0.85, 0.7), 1.5, true)


func _on_press(pos: Vector2) -> void:
	if _awake > 0.9:
		# a second touch lets it sleep again, so the toy can be replayed
		for r in _runes:
			r.lit = false
		return
	for r in _runes:
		if _rune_pos(r).distance_to(pos) < 46.0 * size.y / 1080.0:
			r.lit = not r.lit
