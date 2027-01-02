extends LoadingVignette
## The Sunscar Badlands: banded mesas, dunes and heat shimmer. Hold and
## drag to move the sun across the sky; the whole land changes colour. Bring
## on the night and light camp fires on the sand.

var _sun := Vector2(0.62, 0.5)     # on the painting (u, v from the top left)
var _target := Vector2(0.62, 0.5)
var _held_at := -99.0              # t when the sun was last dragged
var _sand: Array = []
var _birds: Array = []           # vultures riding the warm air
var _ink: Birds
var _fires: Array = []           # {at, born, seed}
var _leading := false            # the hand has the sun, not the sand
var _hour := 0                   # which fifth of the sky the sun was in, for its note

const Birds := preload("res://scripts/ui/loading/bird_shadows.gd")
const HORIZON := 0.70              # where the land meets the sky on the painting


func _init() -> void:
	super()
	title = "The Sunscar Badlands"
	lore = pick([
		"The mesas are the stumps of mountains the sun wore down. The sun is not finished.",
		"Carry water, wear white, and never sleep in a dry riverbed.",
		"Sunscar glass forms where lightning hits the dunes. Relic hunters sell it as 'storm-tears'.",
	])
	hint = "Hold and drag the sun. Take it down past the mesas for the night"
	tags = [&"sunscar", &"any"]
	_sun = Vector2(rng.randf_range(0.25, 0.75), rng.randf_range(0.42, 0.6))
	_target = _sun


## The painting relit by the sun you drag: the sky changes with its height,
## the sun sets behind the mesas (it is only drawn where the sky is), the
## faces turned toward it catch the light, the rims glow when it is low, and
## each mesa throws a shadow across the plain away from it, long at sunset.
## sunscar_mesas_mask.png (tools: made from the painting, see HANDOFF): r sky,
## g sky blurred wide (for the rims), b on standing rock: the row its foot
## stands on (0 elsewhere).
func _art_shader() -> String:
	return """
uniform sampler2D mask : filter_linear, repeat_disable;
uniform vec2 sun = vec2(0.62, 0.5);
uniform float aspect = 1.7778;
uniform float horizon = 0.70;
void fragment() {
	vec2 uv = UV;
	float e = clamp((horizon - sun.y) / 0.62, -0.3, 1.0);   // the sun's height
	float day = smoothstep(0.05, 0.6, e);
	float dusk = 1.0 - smoothstep(0.04, 0.5, e);
	float night = 1.0 - smoothstep(-0.16, 0.02, e);
	vec4 m0 = texture(mask, uv);
	// heat shimmer low over the plain on a hot day
	float low = smoothstep(0.62, 0.8, uv.y) * (1.0 - m0.r);
	uv.x += sin(uv.y * 520.0 + t * 5.0) * 0.0007 * low * day;
	vec3 col = texture(TEXTURE, uv).rgb;
	vec4 m = texture(mask, uv);
	float sky = m.r;
	float body = step(0.02, m.b);
	vec2 d = (uv - sun) * vec2(aspect, 1.0);
	float sd = length(d);
	vec3 glowc = mix(vec3(1.0, 0.88, 0.62), vec3(1.0, 0.48, 0.2), dusk);

	// --- sky (each part only where it can be seen: this is a whole screen of pixels)
	vec3 skycol = vec3(0.0);
	if (sky > 0.0) {
	vec3 zen = mix(vec3(0.2, 0.42, 0.86), vec3(0.24, 0.2, 0.48), dusk);
	vec3 hor = mix(vec3(0.98, 0.88, 0.7), vec3(1.0, 0.5, 0.25), dusk);
	zen = mix(zen, vec3(0.015, 0.025, 0.08), night);
	hor = mix(hor, vec3(0.13, 0.14, 0.30), night);
	float up = smoothstep(horizon + 0.02, 0.02, uv.y);
	vec3 sc = mix(hor, zen, pow(up, 0.75));
	sc += glowc * (exp(-sd * 4.5) * 0.5 + exp(-sd * 18.0) * 0.55) * (1.0 - night * 0.85);
	sc += glowc * exp(-abs(uv.y - horizon) * 9.0) * exp(-abs(d.x) * 1.4) * dusk * 0.45 * (1.0 - night * 0.55);
	// stars come out
	if (night > 0.0) {
	// round, each a little off the middle of its own patch of sky, few of them bright
	vec2 sq = uv * vec2(aspect, 1.0) * 62.0;
	vec2 sg = floor(sq);
	float sh = hash(sg);
	vec2 so = fract(sq) - 0.5 - (vec2(hash(sg + 3.7), hash(sg + 9.1)) - 0.5) * 0.8;
	float st = (1.0 - smoothstep(0.012, 0.035 + 0.05 * sh * sh * sh, length(so))) * (0.25 + 0.75 * sh * sh) * (0.7 + 0.3 * sin(t * (0.8 + sh * 2.0) + sh * 40.0));
	sc += vec3(0.85, 0.9, 1.0) * st * night * up * 1.5;
	// the river of stars, and a half moon over the far mesas
	float across = (uv.y - 0.34 + (uv.x - 0.45) * 0.62) * 4.2;
	float dustlane = fbm(vec2(uv.x * 7.0 + uv.y * 3.0, across * 2.6));
	sc += vec3(0.30, 0.30, 0.52) * exp(-across * across) * smoothstep(0.25, 0.75, dustlane) * night * 0.55 * up;
	sc += vec3(0.8, 0.85, 1.0) * exp(-across * across) * step(0.982, hash(floor(uv * vec2(aspect, 1.0) * 420.0))) * night * 0.45 * up;
	vec2 mv = (uv - vec2(0.77, 0.24 + 0.22 * (1.0 - night))) * vec2(aspect, 1.0);
	float moon = 1.0 - smoothstep(0.030, 0.032, length(mv));
	float seen = smoothstep(-0.012, 0.022, dot(mv, normalize(vec2(-1.0, 0.5))) + 0.35 * length(mv) - 0.004);
	sc = mix(sc, vec3(0.96, 0.95, 0.88) * (0.80 + 0.25 * fbm(mv * 70.0)), moon * seen * night);
	sc += vec3(0.42, 0.50, 0.78) * exp(-length(mv) * 9.0) * 0.38 * night;
	}
	skycol = mix(col, sc, mix(0.82, 1.0, night));
	float disc = 1.0 - smoothstep(0.027, 0.031, sd);
	skycol = mix(skycol, vec3(1.0), disc * (1.0 - night));
	}

	// --- land
	vec3 land = vec3(0.0);
	if (sky < 1.0) {
	land = col * mix(vec3(1.0), vec3(1.06, 0.8, 0.66), dusk * 0.85);
	land *= mix(0.62, 1.04, smoothstep(-0.12, 0.45, e));
	// the painted relief turned to the sun catches it, the rest falls back:
	// light read off the painting's own brushwork, from the sun's side
	vec2 sdir = normalize((sun - uv) * vec2(aspect, 1.0) + vec2(0.0001)) / vec2(aspect, 1.0);
	vec2 px = sdir * 0.0012;
	float lf = dot(textureLod(TEXTURE, uv + px, 0.0).rgb, vec3(0.3333));
	float lb = dot(textureLod(TEXTURE, uv - px, 0.0).rgb, vec3(0.3333));
	float relief = clamp((lf - lb) * 7.0, -1.0, 1.0);
	land *= 1.0 + relief * 0.32 * (1.0 - night) * (0.5 + 0.5 * dusk);
	// rims glow along the skyline nearest the sun
	float rim = clamp((m.g - sky) * 3.0, 0.0, 1.0) * (1.0 - sky);
	land += glowc * rim * exp(-sd * 2.4) * (1.0 - day * 0.5) * (1.0 - night) * 0.55;
	// shadows thrown across the plain, away from the sun
	float reach = mix(0.34, 0.025, smoothstep(0.0, 0.85, e));
	float dir = sign(sun.x - uv.x);
	float shade = (1.0 - body) * smoothstep(0.8, 0.84, uv.y) * (1.0 - night);
	if (shade > 0.0) {
	float most = 0.0;
	for (int k = 1; k <= 16; k++) {
		float f = float(k) / 16.0;
		vec2 q = uv + vec2(dir * f * reach, -f * reach * 0.06);
		float foot = textureLod(mask, q, 0.0).b;
		float stands = step(0.02, foot) * smoothstep(uv.y - 0.08, uv.y - 0.05, foot) * (1.0 - smoothstep(uv.y + 0.01, uv.y + 0.03, foot));
		most = max(most, stands * (1.0 - f * 0.55));
	}
	shade *= most;
	}
	land *= 1.0 - shade * mix(0.5, 0.36, dusk);
	float moonlit = clamp(0.75 + relief * 0.5, 0.0, 1.4);
	land = mix(land, mix(vec3(dot(land, vec3(0.45, 0.35, 0.2))), land, 0.45) * vec3(0.62, 0.76, 1.25) * moonlit, night);
	}

	COLOR = vec4(mix(lit(land, uv), skycol, sky), 1.0);
}
"""


func _setup() -> void:
	art_material.set_shader_parameter("aspect", ART_ASPECT)
	art_material.set_shader_parameter("horizon", HORIZON)
	art_material.set_shader_parameter("sun", _sun)
	art_material.set_shader_parameter("lamp_color", Vector3(1.0, 0.5, 0.18))
	load_later("res://art/loading/sunscar_mesas_mask.png", func(tex: Texture2D) -> void:
		art_material.set_shader_parameter("mask", tex))
	for i in 70:
		_sand.append(_grain(art(rng.randf(), rng.randf_range(0.72, 1.0))))
	_ink = Birds.new(Birds.VULTURE, 0.5)
	_fx_mix.add_child(_ink)
	for i in 3:
		_birds.append({"c": art(rng.randf_range(0.2, 0.8), rng.randf_range(0.15, 0.4)),
				"r": rng.randf_range(90.0, 190.0), "a": rng.randf() * TAU, "sp": rng.randf_range(0.22, 0.34),
				"phase": rng.randf() * TAU, "s": rng.randf_range(24.0, 38.0), "beat": 0.0, "power": 0.0})


func _grain(at: Vector2) -> Dictionary:
	return {"pos": at, "v": rng.randf_range(60.0, 160.0), "phase": rng.randf() * TAU, "len": rng.randf_range(14.0, 34.0)}


func _tick(delta: float) -> void:
	if mouse_down and _leading:
		_target = art_uv(mouse)
		_held_at = t
	elif t - _held_at > 6.0:
		# left alone, the sun drifts slowly down toward the mesas and back up
		_target = Vector2(_target.x + delta * 0.004, 0.5 + 0.2 * sin(t * 0.09 + 1.2))
	_target = _target.clamp(Vector2(0.03, 0.06), Vector2(0.97, 0.82))
	# A heavy sun: however fast the hand, day never turns to night and back in a flash (tests/loading_flash_test.gd).
	var step := (_target - _sun) * (1.0 - exp(-delta * (3.5 if mouse_down else 0.8)))
	_sun += step.clamp(Vector2(-0.35, -0.17) * delta, Vector2(0.35, 0.17) * delta)
	art_material.set_shader_parameter("sun", _sun)
	var hour := int(_sun.y * 9.0)
	if hour != _hour:
		_hour = hour
		if mouse_down and _leading:
			note("bell", 6 - hour, -23.0)
	if _sun.y > HORIZON and _fires.is_empty():
		hint = "Night. Touch the sand to light a fire"
	if not _fires.is_empty():      # the newest fire lights the rock about it
		var f: Dictionary = _fires[-1]
		var dark := 1.0 - smoothstep(-0.14, 0.3, (HORIZON - _sun.y) / 0.62)
		set_lamp(f.at - Vector2(0, 30), 3.2 * dark * smoothstep(0.0, 1.5, t - f.born) * (0.94 + 0.06 * sin(t * 5.0)), 6.5)
	for s in _sand:
		s.pos.x += s.v * delta
		s.pos.y += sin(t * 2.0 + s.phase) * 8.0 * delta
		if s.pos.x > size.x + 40:
			var g := _grain(art(0.0, rng.randf_range(0.72, 1.0)))
			g.pos.x = -40.0
			s.merge(g, true)
	for b in _birds:
		b.c.x += 6.0 * delta
		b.a += b.sp * delta
		# long glides, now and then a few slow strokes
		var want := smoothstep(0.80, 0.92, sin(t * 0.55 + b.phase))
		b.power = move_toward(b.power, want * 0.85, delta * 0.8)
		b.beat += delta * 6.5


func _draw_fx(ci: CanvasItem, additive: bool) -> void:
	var e := clampf((HORIZON - _sun.y) / 0.62, -0.3, 1.0)
	var light := smoothstep(-0.1, 0.25, e)
	var sc := art_rect.size.y / 1080.0
	if additive:
		for s in _sand:
			var tail := Vector2(s.len * sc, 0)
			ci.draw_line(s.pos - tail, s.pos, Color(1.0, 0.82, 0.58, 0.1 * light), 1.4 * sc, true)
		var dark := 1.0 - smoothstep(-0.14, 0.3, e)
		for f in _fires:
			_fire(ci, f, sc, dark)
	else:
		_ink.begin(Color(0.16, 0.13, 0.24).lerp(Color(0.10, 0.05, 0.07), light), Color(0.16, 0.14, 0.28).lerp(Color(0.86, 0.60, 0.46), light))
		for b in _birds:
			var p: Vector2 = b.c + _ink.flat(Vector3(cos(b.a), 0.06 * sin(t * 0.3 + b.phase), sin(b.a)) * b.r * sc)
			var near: float = 1.0 - 0.14 * sin(b.a)
			var rock := 0.07 * sin(t * 1.3 + b.phase) + 0.04 * sin(t * 2.9 + b.phase * 2.0)
			if light > 0.02:      # asleep by night
				_ink.add(p, b.s * near * sc, b.a + PI * 0.5, 0.0, 0.34 + rock, b.beat, b.power)
		_ink.flush()


## Tongues of flame that lean and lick, sparks, and its light on the sand, far wider by night.
func _fire(ci: CanvasItem, f: Dictionary, sc: float, dark: float) -> void:
	var up := smoothstep(0.0, 1.0, t - f.born)
	var near: float = lerpf(1.0, 1.8, clampf((art_uv(f.at).y - 0.84) / 0.16, 0.0, 1.0)) * up * sc
	var at: Vector2 = f.at
	var beat := 0.85 + 0.15 * sin(t * 7.0 + f.seed) * sin(t * 3.3 + f.seed * 2.0)
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.32))
	glow(ci, Vector2.ZERO, 250.0 * near * beat, Color(1.0, 0.45, 0.14, 0.10 + 0.42 * dark))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	glow(ci, at - Vector2(0, 16.0 * near), 110.0 * near * beat, Color(1.0, 0.42, 0.12, 0.10 + 0.24 * dark))
	for i in 9:
		var k := fposmod(t * 1.1 + i / 9.0 + f.seed, 1.0)
		var p := at + Vector2(sin(t * 3.0 + i * 2.1 + f.seed) * 6.0 * (1.0 - k * 0.4), -46.0 * k) * near
		glow(ci, p, 15.0 * (1.0 - k * 0.72) * near, Color(1.0, 0.72 - 0.42 * k, 0.30 - 0.22 * k, 0.75 * (1.0 - k)))
	for i in 3:
		var k := fposmod(t * 0.35 + i / 3.0 + f.seed, 1.0)
		glow(ci, at + Vector2(sin(k * 9.0 + i * 3.0) * 16.0 + k * 22.0, -30.0 - 130.0 * k) * near, 3.2 * near, Color(1.0, 0.6, 0.25, 0.9 * (1.0 - k)))


func _on_press(pos: Vector2) -> void:
	var uv := art_uv(pos)
	_leading = uv.y < 0.84
	if _leading:
		_target = uv
		_held_at = t
		note("breath", 0, -24.0)
		return
	_fires.append({"at": pos, "born": t, "seed": rng.randf() * 30.0})
	if _fires.size() > 9:
		_fires.pop_front()
	note("bell", _fires.size() - 2, -20.0)
	if _fires.size() == 3:
		hint = "Lift the sun again whenever you want the morning"
