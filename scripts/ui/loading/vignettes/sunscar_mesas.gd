extends LoadingVignette
## The Sunscar Badlands: banded mesas, dunes and heat shimmer. Hold and
## drag to move the sun across the sky; the whole land changes colour.

var _sun := Vector2(0.62, 0.5)     # on the painting (u, v from the top left)
var _target := Vector2(0.62, 0.5)
var _held_at := -99.0              # t when the sun was last dragged
var _sand: Array = []
var _birds: Array = []           # vultures riding the warm air
var _ink: Birds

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
	hint = "Hold and drag to move the sun. Watch the shadows turn"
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
	hor = mix(hor, vec3(0.14, 0.07, 0.16), night);
	float up = smoothstep(horizon + 0.02, 0.02, uv.y);
	vec3 sc = mix(hor, zen, pow(up, 0.75));
	sc += glowc * (exp(-sd * 4.5) * 0.5 + exp(-sd * 18.0) * 0.55) * (1.0 - night * 0.85);
	sc += glowc * exp(-abs(uv.y - horizon) * 9.0) * exp(-abs(d.x) * 1.4) * dusk * 0.45;
	// stars come out
	if (night > 0.0) {
	vec2 sg = floor(uv * vec2(aspect, 1.0) * 220.0);
	float st = step(0.993, hash(sg)) * (0.5 + 0.5 * sin(t * (1.0 + hash(sg + 3.1) * 3.0) + hash(sg) * 40.0));
	sc += vec3(0.85, 0.9, 1.0) * st * night * up;
	}
	skycol = mix(col, sc, 0.82);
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
	land = mix(land, land * vec3(0.22, 0.27, 0.48), night);
	}

	COLOR = vec4(mix(land, skycol, sky), 1.0);
}
"""


func _setup() -> void:
	art_material.set_shader_parameter("aspect", ART_ASPECT)
	art_material.set_shader_parameter("horizon", HORIZON)
	art_material.set_shader_parameter("sun", _sun)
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
	if mouse_down:
		_target = art_uv(mouse)
		_held_at = t
	elif t - _held_at > 6.0:
		# left alone, the sun drifts slowly down toward the mesas and back up
		_target = Vector2(_target.x + delta * 0.004, 0.5 + 0.2 * sin(t * 0.09 + 1.2))
	_target = _target.clamp(Vector2(0.03, 0.06), Vector2(0.97, 0.82))
	_sun = _sun.lerp(_target, 1.0 - exp(-delta * (5.0 if mouse_down else 0.8)))
	art_material.set_shader_parameter("sun", _sun)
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
	else:
		_ink.begin(Color(0.10, 0.05, 0.07), Color(0.35, 0.24, 0.30).lerp(Color(0.86, 0.60, 0.46), light))
		for b in _birds:
			var p: Vector2 = b.c + _ink.flat(Vector3(cos(b.a), 0.06 * sin(t * 0.3 + b.phase), sin(b.a)) * b.r * sc)
			var near: float = 1.0 - 0.14 * sin(b.a)
			var rock := 0.07 * sin(t * 1.3 + b.phase) + 0.04 * sin(t * 2.9 + b.phase * 2.0)
			_ink.add(p, b.s * near * sc, b.a + PI * 0.5, 0.0, 0.34 + rock, b.beat, b.power)
		_ink.flush()


func _on_press(pos: Vector2) -> void:
	_target = art_uv(pos)
	_held_at = t
