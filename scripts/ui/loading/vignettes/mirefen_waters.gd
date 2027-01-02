extends LoadingVignette
## Mirefen at twilight: a mirror-still fen, reeds, lily lights and drifting
## wisps. Click the water to send ripples through the reflection.

const MAX_RIPPLES := 8

var _ripples: Array = []    # Vector4(x_p, y_uv, start_time, strength)
var _wisps: Array = []
var _reeds: Array = []
var _auto := 1.5
var _horizon := 0.42         # the shader's own, and the painting's (its waterline is at v 0.58)


func _init() -> void:
	super()
	title = "The Mirefen"
	lore = pick([
		"The fen is so still at dusk that travellers have walked straight into the sky.",
		"Wisps over the Mirefen lead to two things: drowned treasure, or drowned travellers.",
		"Fen-lilies close when something large moves beneath them. Watch the lilies.",
	])
	hint = "Click the water to make ripples"
	tags = [&"mirefen", &"verdant", &"any"]


func _shader() -> String:
	return """
uniform vec4 ripples[8];
uniform float horizon = 0.42;
vec3 sky(vec2 p, float asp) {
	float y = (p.y - horizon) / (1.0 - horizon);
	vec3 col = mix(vec3(1.0, 0.72, 0.55), vec3(0.55, 0.42, 0.65), smoothstep(0.0, 0.45, y));
	col = mix(col, vec3(0.1, 0.12, 0.3), smoothstep(0.35, 1.0, y));
	float cl = fbm(vec2(p.x * 1.6 + t * 0.006, y * 5.0 + seed));
	col = mix(col, vec3(1.0, 0.65, 0.6), smoothstep(0.55, 0.85, cl) * (1.0 - y) * 0.5);
	col += vec3(0.95) * star_field(p, 180.0, 0.06) * smoothstep(0.45, 0.9, y);
	// moon
	vec2 mp = vec2(asp * 0.33, horizon + 0.3);
	float md = length(p - mp);
	col += vec3(1.0, 0.9, 0.8) * exp(-md * 8.0) * 0.3;
	col = mix(col, vec3(1.0, 0.97, 0.9), 1.0 - smoothstep(0.026, 0.03, md));
	// far tree line, tufted, with a few taller crowns
	float tl = horizon + 0.03 + 0.03 * fbm(vec2(p.x * 3.0, seed))
			+ 0.025 * pow(noise(vec2(p.x * 22.0, seed)), 1.5) + 0.012 * pow(noise(vec2(p.x * 70.0, seed + 1.0)), 2.0)
			+ 0.06 * pow(max(noise(vec2(p.x * 4.0, seed + 2.0)) - 0.55, 0.0) * 2.2, 1.5);
	col = mix(col, mix(vec3(0.14, 0.12, 0.22), col, 0.15), below(p.y, tl));
	return col;
}
void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y);
	float asp = res.x / res.y;
	vec2 p = vec2(uv.x * asp, uv.y);
	vec3 col;
	if (p.y >= horizon) {
		col = sky(p, asp);
	} else {
		float depth = (horizon - p.y) / horizon;          // 0 at horizon, 1 at bottom
		vec2 off = vec2(0.0);
		// slow swell
		off.x += (fbm(vec2(p.x * 3.0, p.y * 40.0 / (depth + 0.05) * 0.05 + t * 0.15)) - 0.5) * 0.01 * depth;
		float ring_light = 0.0;
		for (int i = 0; i < 8; i++) {
			vec4 r = ripples[i];
			float age = t - r.z;
			if (r.w <= 0.0 || age < 0.0 || age > 5.0) { continue; }
			vec2 d = p - r.xy;
			d.y *= 3.2;
			float dist = length(d);
			float front = age * 0.11;
			float wave = sin((dist - front) * 110.0) * exp(-pow((dist - front) * 14.0, 2.0)) * exp(-age * 0.8) * r.w;
			off.y += wave * 0.012;
			ring_light += max(wave, 0.0);
		}
		vec2 rp = vec2(p.x + off.x, 2.0 * horizon - p.y + off.y);
		col = sky(rp, asp) * vec3(0.72, 0.74, 0.86);
		// moon glitter column
		float gl = exp(-abs(p.x - asp * 0.33 - off.x * 4.0) * 14.0) * step(0.7, noise(vec2(p.x * 90.0, p.y * 260.0 + t)));
		col += vec3(1.0, 0.9, 0.75) * gl * 0.5;
		col += vec3(1.0, 0.85, 0.7) * ring_light * 0.25;
		// lily pads
		vec2 lg = vec2(p.x * 9.0, p.y * 30.0);
		vec2 lc = floor(lg);
		float lh = hash(lc + seed);
		vec2 lf = fract(lg) - 0.5;
		float pad = (1.0 - smoothstep(0.22, 0.27, length(lf * vec2(1.0, 1.1)))) * step(0.82, lh) * smoothstep(0.08, 0.3, depth);
		col = mix(col, vec3(0.08, 0.2, 0.15), pad);
		float bloom = (1.0 - smoothstep(0.05, 0.09, length(lf - vec2(0.05, 0.04)))) * step(0.9, lh) * step(0.82, lh);
		col += vec3(1.0, 0.55, 0.75) * bloom * smoothstep(0.08, 0.3, depth) * 0.8;
		col = mix(col, col * 0.6, depth * 0.4);
		// shoreline mist
		col = mix(col, vec3(0.7, 0.6, 0.7), exp(-depth * 18.0) * 0.35);
	}
	COLOR = vec4(finish(col, uv), 1.0);
}
"""


## The rings lie flat on the painted water: each pixel below the waterline is a spot on a level
## surface (Z away, X to the side), so a round ring there is flatter and smaller the farther off it
## is and can't reach the shore. The lily pads, the only green on the water, lie over them.
func _art_shader() -> String:
	return """
uniform vec4 ripples[8];
uniform float waterline = 0.58;
const float ASPECT = 16.0 / 9.0;
const float LENS = 1.35;        // how flat: more is seen from lower down
vec2 spot(vec2 uv) {
	float z = 1.0 / max(uv.y - waterline, 0.0008);
	return vec2((uv.x - 0.5) * ASPECT * z / LENS, z);
}
float ring(float dist, float radius, float one_px, float wide) {
	return 1.0 - smoothstep(wide * 0.5, wide * 0.5 + 1.2, abs(dist - radius) / one_px);
}
void fragment() {
	vec3 col = texture(TEXTURE, UV).rgb;
	float px = max(fwidth(UV.y), 1e-5);
	float depth = UV.y - waterline;
	vec2 here = spot(UV);
	float light = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 r = ripples[i];
		float age = t - r.z;
		float dist = length(here - spot(r.xy));
		float one_px = max(fwidth(dist), 1e-5);
		if (r.w > 0.0 && age > 0.0 && age < 4.0) {
			float wide = (0.6 + 4.5 * depth) * 0.00093 / px;
			float rad = 0.02 + age * 0.13;
			light += (ring(dist, rad, one_px, wide) * 0.45 + ring(dist, rad * 0.7, one_px, wide * 0.7) * 0.28)
					* r.w * (1.0 - age / 4.0);
		}
	}
	// green, not as bright as the moon's glitter, and nearer than the hills' reflection, which is grey in places
	float pad = smoothstep(-20.0, -11.0, (col.g - max(col.r, col.b)) * 255.0)
			* (1.0 - smoothstep(0.5, 0.6, col.g)) * smoothstep(0.67, 0.68, UV.y);
	light *= smoothstep(0.004, 0.06, depth) * (1.0 - pad);
	COLOR = vec4(col + vec3(1.0, 0.9, 0.8) * light, COLOR.a);
}
"""


func _setup() -> void:
	for i in MAX_RIPPLES:
		_ripples.append(Vector4(0, 0, -99.0, 0.0))
	for i in 16:
		_wisps.append({"pos": Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.25, 0.55)),
				"seed": rng.randf() * 50.0, "hue": rng.randf_range(0.42, 0.55)})
	# reeds clustered at both sides of the foreground
	for side in [0.0, 1.0]:
		for i in 26:
			var x: float = size.x * (side + (rng.randf_range(0.0, 0.2) if side == 0.0 else -rng.randf_range(0.0, 0.2)))
			_reeds.append({"x": x, "h": rng.randf_range(0.12, 0.34) * size.y, "phase": rng.randf() * TAU,
					"bend": rng.randf_range(-0.15, 0.15), "w": rng.randf_range(2.0, 4.5), "cat": rng.randf() < 0.4})


func _ripple(pos: Vector2, strength: float) -> void:
	var asp := size.x / maxf(size.y, 1.0)
	var u := uv_of(pos)
	var at := art_uv(pos) if art_mode else Vector2(u.x * asp, u.y)
	_ripples.pop_front()
	_ripples.append(Vector4(at.x, at.y, t, strength))


func _tick(delta: float) -> void:
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(1.8, 3.5)
		_ripple(art(rng.randf_range(0.15, 0.85), rng.randf_range(0.65, 0.95)), 0.6)
	bg_material.set_shader_parameter("ripples", _ripples)
	bg_material.set_shader_parameter("horizon", _horizon)
	if art_material:
		art_material.set_shader_parameter("ripples", _ripples)
	for w in _wisps:
		var s: float = w.seed
		w.pos += Vector2(sin(t * 0.3 + s) * 14.0 + 6.0, sin(t * 0.5 + s * 2.0) * 6.0) * delta
		var d: Vector2 = w.pos - mouse
		if d.length() < 120.0:
			w.pos += d.normalized() * 60.0 * delta
		if w.pos.x > size.x + 30: w.pos.x = -30
		# kept over the water by a soft hand, not a hard line they bunch against
		var hi := size.y * 0.2
		var lo := art(0.0, 1.0 - _horizon).y - 20.0
		if w.pos.y < hi:
			w.pos.y += (hi - w.pos.y) * 1.5 * delta
		elif w.pos.y > lo:
			w.pos.y -= (w.pos.y - lo) * 1.5 * delta


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var water_y := art(0.0, 1.0 - _horizon).y
	if additive:
		for w in _wisps:
			var pulse := 0.7 + 0.3 * sin(t * 2.0 + w.seed)
			var c := Color.from_hsv(w.hue, 0.5, 1.0)
			glow(ci, w.pos, 30.0, Color(c.r, c.g, c.b, 0.3 * pulse))
			glow(ci, w.pos, 5.0, Color(0.9, 1.0, 1.0, 0.9 * pulse))
			# reflection, stretched and dimmer
			var ry: float = water_y + (water_y - w.pos.y)
			if ry < size.y:
				ci.draw_texture_rect(glow_texture(), Rect2(Vector2(w.pos.x - 10, ry - 22), Vector2(20, 44)), false, Color(c.r, c.g, c.b, 0.22 * pulse))
	else:
		for r in _reeds:
			var sway: float = sin(t * 1.1 + r.phase) * 0.04 + r.bend
			var base := Vector2(r.x, size.y + 4)
			var tip: Vector2 = base + Vector2(sway * r.h, -r.h)
			var mid: Vector2 = base.lerp(tip, 0.5) + Vector2(sway * r.h * 0.3, 0)
			var col := Color(0.04, 0.05, 0.08)
			ci.draw_colored_polygon(PackedVector2Array([base - Vector2(r.w, 0), mid - Vector2(r.w * 0.6, 0), tip, mid + Vector2(r.w * 0.6, 0), base + Vector2(r.w, 0)]), col)
			if r.cat:
				var cp: Vector2 = base.lerp(tip, 0.82) + Vector2(sway * r.h * 0.15, 0)
				ci.draw_line(cp, cp + (tip - base).normalized() * 18.0, Color(0.06, 0.04, 0.05), r.w * 2.2, true)


func _on_press(pos: Vector2) -> void:
	if pos.y > art(0.0, 1.0 - _horizon).y + 4.0:
		_ripple(pos, 1.0)
	else:
		_wisps.append({"pos": pos, "seed": rng.randf() * 50.0, "hue": rng.randf_range(0.42, 0.55)})
		if _wisps.size() > 40:
			_wisps.pop_front()
