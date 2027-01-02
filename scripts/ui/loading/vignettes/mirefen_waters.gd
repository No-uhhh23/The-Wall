extends LoadingVignette
## Mirefen at twilight: a mirror-still fen, reeds and drifting wisps. Touch
## the water and rings bend the reflection; touch a lily pad and it flowers.

const MAX_RIPPLES := 8
const WATERLINE := 0.58      # on the painting
## The painted lily pads (u, v).
const PADS := [Vector2(0.093, 0.717), Vector2(0.218, 0.716), Vector2(0.406, 0.716), Vector2(0.468, 0.716), Vector2(0.969, 0.717), Vector2(0.156, 0.749), Vector2(0.28, 0.782), Vector2(0.593, 0.782), Vector2(0.342, 0.851), Vector2(0.844, 0.849), Vector2(0.343, 0.883), Vector2(0.781, 0.882), Vector2(0.281, 0.883), Vector2(0.719, 0.883), Vector2(0.968, 0.916), Vector2(0.218, 0.917), Vector2(0.594, 0.916), Vector2(0.781, 0.917), Vector2(0.906, 0.95)]

var _ripples: Array = []    # Vector4(u, v, start_time, strength)
var _wisps: Array = []
var _reeds: Array = []
var _lilies: Array = []     # {at (u, v), open 0..1, want, pop}
var _auto := 1.5
var _last := Vector2.ZERO
var _opened := 0


func _init() -> void:
	super()
	title = "The Mirefen"
	lore = pick([
		"The fen is so still at dusk that travellers have walked straight into the sky.",
		"Wisps over the Mirefen lead to two things: drowned treasure, or drowned travellers.",
		"Fen-lilies close when something large moves beneath them. Watch the lilies.",
	])
	hint = "Touch the water. Touch the lily pads, too"
	tags = [&"mirefen", &"verdant", &"any"]


## The rings lie flat on the painted water: each pixel below the waterline is a spot on a level
## surface (Z away, X to the side), so a round ring there is flatter and smaller the farther off it
## is and can't reach the shore. They bend what is mirrored, as real ones do.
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
void fragment() {
	vec2 uv = UV;
	float depth = uv.y - waterline;
	float near = smoothstep(0.0, 0.30, depth);
	float wave = 0.0;
	if (depth > 0.0) {
		vec2 here = spot(uv);
		for (int i = 0; i < 8; i++) {
			vec4 r = ripples[i];
			float age = t - r.z;
			if (r.w > 0.0 && age > 0.0 && age < 5.0) {
				float dist = length(here - spot(r.xy));
				float front = 0.02 + age * 0.17;
				float lag = front - dist;
				float train = smoothstep(-0.03, 0.01, lag) * exp(-max(lag, 0.0) * 5.5);
				wave += sin(lag * 62.0) * train * r.w * (1.0 - age / 5.0) * exp(-age * 0.25);
			}
		}
		// a swell so slight it only shows in the moon's path
		vec2 w = vec2(uv.x * 26.0, 0.9 / (depth + 0.05));
		float swell = noise(w + vec2(t * 0.25, -t * 0.55)) - 0.5;
		float chop = noise(w * vec2(3.1, 4.0) + vec2(-t * 0.5, -t * 1.1)) - 0.5;
		float k = smoothstep(0.0, 0.05, depth);
		uv.x += (swell * 0.0030 + chop * 0.0016) * k * (0.4 + near);
		uv.y += (wave * 0.0095 * (0.35 + near) + swell * 0.0012) * k;
		uv.y = max(uv.y, waterline + 0.002);
	}
	vec3 col = texture(TEXTURE, uv).rgb;
	col = twinkle(TEXTURE, col, uv, 1.0 - smoothstep(0.22, 0.3, uv.y));
	if (depth > 0.0) {
		float shore = smoothstep(0.004, 0.06, depth);
		// each fleck of the moon's path lights and goes out
		// its hard flecks melt into one another, as light on moving water does
		float path = 1.0 - smoothstep(0.06, 0.24, abs(uv.x - 0.33));
		float s = (noise(vec2(uv.x * 40.0, uv.y * 120.0 - t * 0.9)) - 0.5) * 0.006;
		vec3 melt = (texture(TEXTURE, uv + vec2(0.0045 + s, 0.0)).rgb + texture(TEXTURE, uv - vec2(0.0045 - s, 0.0)).rgb
				+ texture(TEXTURE, uv + vec2(0.0100, 0.0018)).rgb + texture(TEXTURE, uv - vec2(0.0100, 0.0018)).rgb
				+ texture(TEXTURE, uv + vec2(s, 0.0035)).rgb + texture(TEXTURE, uv + vec2(s, -0.0035)).rgb) / 6.0;
		float pad = smoothstep(-20.0, -11.0, (col.g - max(col.r, col.b)) * 255.0) * (1.0 - smoothstep(0.5, 0.6, col.g));
		col = mix(col, melt, mix(0.95, 0.78, smoothstep(0.03, 0.12, depth)) * smoothstep(0.0, 0.5, path) * (1.0 - pad));
		float fleck = smoothstep(0.42, 0.66, dot(col, vec3(0.3333))) * (1.0 - smoothstep(0.14, 0.24, abs(uv.x - 0.33)));
		col *= 1.0 + fleck * (noise(vec2(uv.x * 60.0, uv.y * 150.0 - t * 1.3)) - 0.45) * 0.9;
		col += vec3(1.0, 0.86, 0.80) * max(wave, 0.0) * 0.27 * shore;
		col *= 1.0 - max(-wave, 0.0) * 0.14 * shore;
	}
	// mist along the far shore
	float m = fbm(vec2(uv.x * 4.0 - t * 0.02, UV.y * 24.0));
	col = mix(col, vec3(0.70, 0.56, 0.68), smoothstep(0.3, 0.8, m) * 0.42 * exp(-abs(UV.y - 0.575) * 42.0));
	COLOR = vec4(lit(col, uv), 1.0);
}
"""


func _setup() -> void:
	if art_material:
		art_material.set_shader_parameter("lamp_color", Vector3(0.7, 0.9, 1.0))
	for i in MAX_RIPPLES:
		_ripples.append(Vector4(0, 0, -99.0, 0.0))
	for i in 14:
		_wisps.append(_wisp(Vector2(rng.randf() * size.x, size.y * rng.randf_range(0.25, 0.55))))
	for p in PADS:
		_lilies.append({"at": p, "open": 0.0, "want": 0.0, "lean": rng.randf_range(-0.2, 0.2), "big": rng.randf_range(0.74, 1.08), "pale": rng.randf(), "wide": rng.randf_range(0.9, 1.15) * (1.0 if rng.randf() < 0.5 else -1.0)})
	# reeds clustered at both sides of the foreground
	for side in [0.0, 1.0]:
		for i in 26:
			var x: float = size.x * (side + (rng.randf_range(0.0, 0.2) if side == 0.0 else -rng.randf_range(0.0, 0.2)))
			_reeds.append({"x": x, "h": rng.randf_range(0.12, 0.34) * size.y, "phase": rng.randf() * TAU,
					"bend": rng.randf_range(-0.15, 0.15), "w": rng.randf_range(2.0, 4.5), "cat": rng.randf() < 0.28})


func _wisp(at: Vector2) -> Dictionary:
	return {"pos": at, "seed": rng.randf() * 50.0, "hue": rng.randf_range(0.42, 0.55)}


func _ripple(pos: Vector2, strength: float) -> void:
	var at := art_uv(pos)
	if at.y < WATERLINE + 0.02:
		return
	_ripples.pop_front()
	_ripples.append(Vector4(at.x, at.y, t, strength))


func _tick(delta: float) -> void:
	_auto -= delta
	if _auto <= 0.0:
		_auto = rng.randf_range(2.5, 4.5)
		_ripple(art(rng.randf_range(0.15, 0.85), rng.randf_range(0.68, 0.95)), 0.35)
	if art_material:
		art_material.set_shader_parameter("ripples", _ripples)
	set_lamp(mouse, 0.25, 7.0)
	for l in _lilies:
		l.open = move_toward(l.open, l.want, delta * 0.7)
	var hi := size.y * 0.2
	var lo := art(0.0, WATERLINE).y - 20.0
	for w in _wisps:
		var s: float = w.seed
		w.pos += Vector2(sin(t * 0.3 + s) * 14.0 + 6.0, sin(t * 0.5 + s * 2.0) * 6.0) * delta
		var d: Vector2 = w.pos - mouse
		if d.length() < 120.0:
			w.pos += d.normalized() * 60.0 * delta
		if w.pos.x > size.x + 30: w.pos.x = -30
		# kept over the water by a soft hand, not a hard line they bunch against
		if w.pos.y < hi:
			w.pos.y += (hi - w.pos.y) * 1.5 * delta
		elif w.pos.y > lo:
			w.pos.y -= (w.pos.y - lo) * 1.5 * delta


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var sc := size.y / 1080.0
	var water_y := art(0.0, WATERLINE).y
	if additive:
		for w in _wisps:
			var pulse := 0.7 + 0.3 * sin(t * 2.0 + w.seed)
			var c := Color.from_hsv(w.hue, 0.5, 1.0)
			glow(ci, w.pos, 30.0 * sc, Color(c, 0.3 * pulse))
			glow(ci, w.pos, 5.0 * sc, Color(0.9, 1.0, 1.0, 0.9 * pulse))
			# reflection, stretched and dimmer
			var ry: float = water_y + (water_y - w.pos.y)
			if ry < size.y:
				ci.draw_texture_rect(glow_texture(), Rect2(Vector2(w.pos.x - 10 * sc, ry - 22 * sc), Vector2(20, 44) * sc), false, Color(c, 0.22 * pulse))
		for l in _lilies:
			if l.open > 0.0:
				glow(ci, art(l.at.x, l.at.y) - Vector2(0, 20 * sc), 90.0 * sc * l.open, Color(1.0, 0.6, 0.78, 0.12 * l.open))
				glow(ci, art(l.at.x, l.at.y) - Vector2(0, 20 * sc), 12.0 * sc * l.open, Color(1.0, 0.85, 0.6, 0.28 * l.open))
		return
	for l in _lilies:
		_lily(ci, l, sc)
	for r in _reeds:
		_reed(ci, r, sc)


## A blade that bends more toward its tip, or a stem with a rounded brown head; the sky catches one side.
func _reed(ci: CanvasItem, r: Dictionary, sc: float) -> void:
	var lean: float = r.bend * 1.5 + sin(t * 0.8 + r.phase) * 0.05 + sin(t * 0.37 + r.x * 0.01) * 0.05
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var mid := PackedVector2Array()
	for i in 7:
		var k := i / 6.0
		var p := Vector2(r.x + lean * r.h * k * k, size.y + 6.0 - r.h * k * (1.0 - 0.10 * absf(lean) * k))
		var w: float = r.w * sc * (0.45 if r.cat else 1.25 * (1.0 - k * k) + 0.05)
		mid.append(p)
		left.append(p - Vector2(w, 0))
		right.append(p + Vector2(w, 0))
	right.reverse()
	ci.draw_colored_polygon(left + right, Color(0.055, 0.050, 0.085))
	ci.draw_polyline(left, Color(0.36, 0.25, 0.40, 0.5), 1.2 * sc, true)
	if r.cat:
		var top := mid[6]
		var dir := (mid[6] - mid[5]).normalized()
		var a := top - dir * 34.0 * sc
		var w: float = r.w * 2.5 * sc
		ci.draw_line(a, top, Color(0.10, 0.065, 0.085), w, true)
		ci.draw_circle(a, w * 0.5, Color(0.10, 0.065, 0.085), true, -1.0, true)
		ci.draw_circle(top, w * 0.5, Color(0.10, 0.065, 0.085), true, -1.0, true)
		ci.draw_line(a - Vector2(w * 0.28, 0), top - Vector2(w * 0.28, 0), Color(0.42, 0.28, 0.36, 0.5), w * 0.2, true)
		ci.draw_line(top, top + dir * 16.0 * sc, Color(0.055, 0.05, 0.085), 1.5 * sc, true)


## Bud, half open, open: each melts into the next while the flower swells.
func _lily(ci: CanvasItem, l: Dictionary, sc: float) -> void:
	if l.open <= 0.0:
		return
	var k := ease(l.open, -1.8)
	var p := art(l.at.x, l.at.y) + Vector2(0, 7.0 + sin(t * 0.9 + l.at.x * 40.0) * 1.2) * sc
	var px: float = lerpf(36.0, 86.0, k) * sc * l.big * lerpf(0.78, 1.12, clampf((l.at.y - 0.7) / 0.25, 0.0, 1.0))
	var shape := Vector2(l.wide, 0.86)
	var rock: float = l.lean + 0.03 * sin(t * 0.7 + l.at.x * 30.0)
	var evening := Color(0.70, 0.56, 0.78).lerp(Color(0.80, 0.84, 0.96), l.pale * 0.75)      # dusk light, and every one its own shade
	# what the water gives back under it
	bit(ci, Bit.LOTUS if k > 0.66 else Bit.LOTUS_HALF, p + Vector2(0, px * 0.02), px, -rock, Color(0.52, 0.42, 0.72, 0.28 * k), true, Vector2(1.0, -0.55))
	var a := k * 2.0
	if a < 1.0:
		bit(ci, Bit.BUD, p, px * 1.1, rock, Color(evening, clampf(l.open * 5.0, 0.0, 1.0)), true, shape)
		bit(ci, Bit.LOTUS_HALF, p, px, rock, Color(evening, a), true, shape)
	else:
		bit(ci, Bit.LOTUS_HALF, p, px, rock, evening, true, shape)
		bit(ci, Bit.LOTUS, p, px, rock, Color(evening, a - 1.0), true, shape)


func _pad_at(pos: Vector2) -> int:
	var best := -1
	var bd := 1.0
	for i in _lilies.size():
		var d := (pos - art(_lilies[i].at.x, _lilies[i].at.y)) / (size.y / 1080.0) / Vector2(56.0, 36.0)
		if d.length() < bd:
			bd = d.length()
			best = i
	return best


func _touch(pos: Vector2) -> bool:
	var i := _pad_at(pos)
	if i < 0 or _lilies[i].want > 0.0:
		return false
	_lilies[i].want = 1.0
	_opened += 1
	_ripple(art(_lilies[i].at.x, _lilies[i].at.y), 0.7)
	note("bell", _opened % 8)
	if _opened == _lilies.size():
		hint = "The whole fen is in flower. Touch one to close it again"
	elif _opened == 3:
		hint = "Hold and draw a hand through the water"
	return true


func _on_press(pos: Vector2) -> void:
	_last = pos
	var i := _pad_at(pos)
	if i >= 0 and _lilies[i].want > 0.0:
		_lilies[i].want = 0.0
		_opened -= 1
		note("drop", 0, -21.0)
		return
	if _touch(pos):
		return
	if art_uv(pos).y > WATERLINE + 0.02:
		_ripple(pos, 1.0)
		note("drop", step_at(pos) + 1, -19.0)
	else:
		_wisps.append(_wisp(pos))
		note("bell", 6, -26.0)
		if _wisps.size() > 36:
			_wisps.pop_front()


func _on_move(pos: Vector2, _rel: Vector2) -> void:
	if mouse_down and not _touch(pos) and pos.distance_to(_last) > 110.0 * size.y / 1080.0:
		_last = pos
		_ripple(pos, 0.6)
