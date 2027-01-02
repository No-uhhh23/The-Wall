extends LoadingVignette
## The Verdant Vale in spring: rolling hills under slow cloud shadows and
## petals on the wind. Touch the near grass and a flower comes up there;
## sweep the air and the petals go with your hand.

var _petals: Array = []
var _flowers: Array = []     # {at, kind, born, px, lean}
var _sweep := Vector2.ZERO
var _planted := 0
var _last := Vector2.ZERO

const KINDS := [Bit.DAISY, Bit.POPPY, Bit.BELLFLOWER, Bit.SUNFLOWER]
const MEADOW := 0.72         # from here down the painting is near grass
const MOST := 130


func _init() -> void:
	super()
	title = "The Verdant Vale"
	lore = pick([
		"The Vale looks gentle. That is exactly what the things living in it want you to think.",
		"Every spring the petals drift up over the Wall, and the outpost children try to catch them.",
		"Shepherds' cairns mark safe paths through the Vale. Count them; sometimes there's one too many.",
	])
	hint = "Touch the near grass to plant flowers. Sweep the air to lead the petals"
	tags = [&"verdant", &"deepwood", &"any"]


func _art_shader() -> String:
	return """
void fragment() {
	vec2 uv = UV;
	vec3 still = texture(TEXTURE, uv).rgb;
	float green = smoothstep(0.0, 0.05, still.g - still.b) * smoothstep(0.44, 0.50, uv.y);
	float sky = (1.0 - green) * (1.0 - smoothstep(0.38, 0.46, uv.y));
	// the painted cloud drifts and unravels; soft ones of the same paint come along
	vec3 col = mix(still, stream(TEXTURE, uv, vec2(0.020, 0.0), t * 0.05), sky);
	float c = fbm(vec2(uv.x * 2.6 - t * 0.010, uv.y * 6.5 + 3.0)) * 0.65 + fbm(vec2(uv.x * 7.0 - t * 0.014, uv.y * 15.0)) * 0.35;
	float puff = smoothstep(0.50, 0.72, c) * sky * smoothstep(0.0, 0.16, uv.y);
	float lit_top = smoothstep(0.42, 0.72, fbm(vec2(uv.x * 2.6 - t * 0.010 + 0.05, uv.y * 6.5 + 3.35)));
	col = mix(col, mix(vec3(0.98, 0.99, 1.0), vec3(0.74, 0.83, 0.94), lit_top), puff * 0.72);
	// their shadows cross the hills, bigger and quicker the nearer
	float land = green;
	float far = clamp((uv.y - 0.44) / 0.56, 0.0, 1.0);
	float s = fbm(vec2((uv.x - 0.5) * mix(5.0, 1.8, far) - t * 0.035, mix(9.0, 1.0, sqrt(far)) ));
	col *= 1.0 - land * smoothstep(0.46, 0.66, s) * 0.34;
	// wind running through the near grass
	float gust = noise(vec2(uv.x * 7.0 - t * 0.75 - uv.y * 3.0, uv.y * 20.0 + sin(t * 0.3)));
	float blades = noise(vec2(uv.x * 260.0 - t * 1.6, uv.y * 90.0));
	col *= 1.0 + smoothstep(0.66, 0.85, uv.y) * (smoothstep(0.45, 0.95, gust) * (0.20 + 0.22 * blades) - 0.03);
	// late afternoon: the sun low behind the castle, its light lying along the hills and in the air
	vec2 to_sun = (uv - vec2(0.60, 0.40)) * vec2(1.7778, 1.0);
	float near_sun = exp(-length(to_sun * vec2(0.8, 1.5)) * 2.6);
	float off = length(to_sun);
	vec2 way = to_sun / max(off, 0.001);
	float beams = noise(way * 4.5 + vec2(t * 0.03, 7.0)) * noise(way * 9.0 + vec2(3.0, -t * 0.04)) * smoothstep(0.03, 0.30, off);
	float bright = dot(col, vec3(0.3333));
	col = mix(col, col * vec3(1.20, 0.98, 0.70), 0.62 * land + 0.30 * near_sun);
	col *= 1.0 + land * (smoothstep(0.34, 0.60, bright) * 0.42 - 0.17);
	col = mix(col, vec3(1.0, 0.86, 0.60), near_sun * (sky * 0.72 + land * 0.34));
	col += vec3(1.0, 0.80, 0.46) * beams * exp(-off * 2.4) * 0.24;
	col = mix(col, vec3(1.0, 0.94, 0.78), (exp(-off * 9.0) * 0.55 + 0.85 * (1.0 - smoothstep(0.018, 0.058, off))) * (1.0 - land));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(1.0, 0.95, 0.7))
	for i in 110:
		_petals.append(_petal(Vector2(rng.randf() * size.x, rng.randf() * size.y)))
	for i in 5:       # a few are up already
		_clump(art(rng.randf_range(0.3, 0.64), rng.randf_range(0.80, 0.94)))
	for f in _flowers:
		f.born = -9.0
	_planted = 0


func _petal(at: Vector2) -> Dictionary:
	return {"pos": at, "vel": Vector2.ZERO, "rot": rng.randf() * TAU, "spin": rng.randf_range(-1.6, 1.6),
			"flip": rng.randf() * TAU, "r": rng.randf_range(0.6, 1.25) * (1.0 if rng.randf() < 0.85 else 1.9),
			"col": pick([Color(1.0, 0.92, 0.95), Color.WHITE, Color(1.0, 0.84, 0.90), Color(1.0, 0.97, 0.88)])}


func _tick(delta: float) -> void:
	_sweep *= exp(-delta * 1.6)
	set_lamp(mouse, 0.12, 6.0)
	var sc := size.y / 1080.0
	var wind := Vector2(52.0 + 34.0 * sin(t * 0.3), 15.0 + 9.0 * sin(t * 0.7)) * sc
	var reach := 300.0 * sc
	for p in _petals:
		var l: float = p.pos.distance_to(mouse)
		var want := wind + Vector2(0, sin(t * 1.6 + p.flip) * 24.0) * sc
		if l < reach:
			var k := 1.0 - l / reach
			want += _sweep * k
			if mouse_down:        # they gather round a resting hand
				var to: Vector2 = (mouse - p.pos) / maxf(l, 1.0)
				want = want.lerp(to.orthogonal() * 190.0 * sc + to * (l - 90.0 * sc) * 1.2, k * 0.9)
		p.vel = p.vel.lerp(want, 1.0 - exp(-delta * 1.8))
		p.pos += p.vel * delta
		p.rot += p.spin * delta
		p.flip += delta * 2.2
		if p.pos.x > size.x + 20 or p.pos.y > size.y + 20:
			p.pos = Vector2(-20, rng.randf() * size.y * 0.9)
			p.vel = wind
		elif p.pos.x < -40:
			p.pos.x = size.x + 10
		elif p.pos.y < -60:
			p.pos.y = -20


## One touch: a flower where the hand was and a few smaller ones of the same kind about it, a beat later.
func _clump(at: Vector2) -> void:
	var kind: Bit = KINDS[rng.randi() % KINDS.size()]
	var near := smoothstep(MEADOW, 1.0, art_uv(at).y)
	_plant(at, kind, 1.0, 0.0)
	for i in rng.randi_range(2, 4):
		var off := Vector2(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.45, 0.45)) * lerpf(34.0, 105.0, near) * size.y / 1080.0
		_plant(at + off, kind, rng.randf_range(0.5, 0.85), 0.15 + 0.14 * i)
	_planted += 1


func _plant(at: Vector2, kind: Bit, big: float, late: float) -> void:
	var near := smoothstep(MEADOW, 1.0, art_uv(at).y)
	_flowers.append({"at": at, "kind": kind, "born": t + late, "px": lerpf(17.0, 58.0, near) * rng.randf_range(0.85, 1.15) * big,
			"lean": rng.randf_range(-0.22, 0.22), "phase": rng.randf() * TAU})
	if _flowers.size() > MOST:
		_flowers.pop_front()
	_flowers.sort_custom(func(a, b): return a.at.y < b.at.y)


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var sc := size.y / 1080.0
	if additive:
		for f in _flowers:
			var age: float = t - f.born
			if age > 0.0 and age < 1.4:
				glow(ci, f.at - Vector2(0, f.px * sc), f.px * 2.0 * sc, Color(1.0, 0.95, 0.7, 0.30 * (1.0 - age / 1.4)))
		return
	for f in _flowers:
		_flower(ci, f, sc)
	for p in _petals:
		bit(ci, Bit.PETAL, p.pos, 15.0 * p.r * sc, p.rot, p.col, false, Vector2(absf(cos(p.flip)) * 0.75 + 0.25, 1.0))


## Stem and leaves first, then the head opens with a little overshoot.
func _flower(ci: CanvasItem, f: Dictionary, sc: float) -> void:
	var age: float = t - f.born
	if age < 0.0:
		return
	var up := ease(clampf(age / 0.9, 0.0, 1.0), 0.35)
	var px: float = f.px * sc
	var sway: float = f.lean + 0.07 * sin(t * 1.1 + f.phase + f.at.x * 0.004) + clampf(_sweep.x * 0.0005, -0.25, 0.25)
	var tall := px * 1.55 * up
	var head: Vector2 = f.at + Vector2(sin(sway) * tall, -cos(sway) * tall)
	var mid: Vector2 = f.at + Vector2(sin(sway) * tall * 0.3, -tall * 0.55)
	ci.draw_set_transform(f.at, 0.0, Vector2(1.0, 0.28))
	ci.draw_circle(Vector2.ZERO, px * 0.5 * up, Color(0.03, 0.10, 0.02, 0.30))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	bit(ci, Bit.TUFT, f.at + Vector2(0, px * 0.06), px * 0.95 * up, sway * 0.4, Color(0.78, 0.86, 0.66), true)
	var stem := Color(0.20, 0.38, 0.13)
	ci.draw_polyline(PackedVector2Array([f.at, f.at.lerp(mid, 0.55) + Vector2(0.5, 0), mid, mid.lerp(head, 0.5), head]), stem, maxf(px * 0.06, 1.5), true)
	var o := clampf((age - 0.5) / 0.7, 0.0, 1.0)
	if o <= 0.0:
		return
	var open := 1.0 + 1.9 * pow(o - 1.0, 3.0) + 0.9 * pow(o - 1.0, 2.0)
	bit(ci, f.kind, head + Vector2(0, px * 0.03), px * open, sway + f.phase, Color(0.10, 0.18, 0.06, 0.35), false, Vector2(1.0, 0.86))
	bit(ci, f.kind, head, px * open, sway + f.phase, Color(0.98, 0.90, 0.76), false, Vector2(1.0, 0.86))


func _touch(pos: Vector2) -> bool:
	if art_uv(pos).y < MEADOW:
		return false
	_clump(pos)
	note("bell", int(lerpf(-1.0, 8.0, pos.x / maxf(size.x, 1.0))), -19.0)
	if _planted == 4:
		hint = "Draw along the grass to sow a whole row. Hold in the air and the petals circle you"
	return true


func _on_press(pos: Vector2) -> void:
	_last = pos
	if not _touch(pos):
		note("breath", 4, -22.0)


func _on_move(pos: Vector2, rel: Vector2) -> void:
	_sweep = (_sweep + rel * 3.5).limit_length(620.0 * size.y / 1080.0)
	if mouse_down and pos.distance_to(_last) > 64.0 * size.y / 1080.0:
		_last = pos
		_touch(pos)
