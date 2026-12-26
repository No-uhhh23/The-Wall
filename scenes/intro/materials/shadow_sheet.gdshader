shader_type canvas_item;
// The sheet the prologue's shadows fall on (ShadowPlay): a lamp behind old linen.
// What is cut black lies against the sheet; the paler a shadow, the further from it, and the softer.

uniform sampler2D play : filter_linear, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 lamp = vec2(0.5, 0.6);
uniform float dark : hint_range(0.0, 1.0) = 1.0;     // 1 = the lamp is down
uniform float night : hint_range(0.0, 1.0) = 0.0;    // the dream: moonlight, not a lamp
uniform float crystal : hint_range(0.0, 1.0) = 0.0;  // the visions: lit blue through the Beacon's crystal
uniform float sun : hint_range(0.0, 1.0) = 0.0;      // the endings: how much of that is daylight


void fragment() {
	vec2 res = 1.0 / SCREEN_PIXEL_SIZE;
	float aspect = res.x / res.y;
	// keep the picture's shape whatever the window's is
	vec2 uv = UV - 0.5;
	float want = 16.0 / 9.0;
	uv *= aspect > want ? vec2(1.0, want / aspect) : vec2(aspect / want, 1.0);
	uv += 0.5;
	// the sheet hangs a little loose
	vec2 hang = vec2(texture(noise_tex, uv * 0.35 + TIME * 0.004).r, texture(noise_tex, uv.yx * 0.31 - TIME * 0.005).r) - 0.5;
	uv += hang * 0.0045;
	vec3 c = texture(play, uv).rgb;
	// soft edges: the paler the shadow, the wider the blur; ink stays crisp
	float depth = smoothstep(0.06, 0.62, dot(c, vec3(0.33)));
	float r = mix(0.0009, 0.0052, depth);
	vec3 s = vec3(0.0);
	float wsum = 0.0;
	for (int i = 0; i < 14; i++) {
		float a = float(i) * 2.39996;
		float d = sqrt((float(i) + 0.5) / 14.0);
		vec3 k = texture(play, uv + vec2(cos(a), sin(a) * want) * r * d).rgb;
		s += k;
		wsum += 1.0;
	}
	c = mix(c, s / wsum, 0.85);
	float flame = smoothstep(0.25, 0.6, c.r - c.b) * step(0.6, c.r);
	// light through linen, falling off from the lamp
	vec2 to = (uv - lamp) * vec2(want, 1.0);
	float flick = 0.94 + 0.06 * sin(TIME * 7.3) * sin(TIME * 3.1 + 1.0) + 0.03 * sin(TIME * 13.7);
	float glow = exp(-dot(to, to) * 1.55) * flick;
	vec3 warm = mix(vec3(0.40, 0.17, 0.075), vec3(1.06, 0.74, 0.40), glow);
	warm += vec3(0.24, 0.17, 0.10) * exp(-dot(to, to) * 14.0) * flick;
	vec3 cold = mix(vec3(0.050, 0.085, 0.165), vec3(0.23, 0.35, 0.50), exp(-dot(to, to) * 1.1));
	vec3 light = mix(warm, cold, night);
	if (crystal > 0.5) {
		light = mix(vec3(0.012, 0.026, 0.088), vec3(0.115, 0.235, 0.50), exp(-dot(to, to) * 1.25) * flick);
		light += vec3(0.20, 0.18, 0.12) * exp(-dot(to, to) * 9.0) * flick;
		light = mix(light, warm * vec3(0.82, 0.86, 0.88), sun);
		flame = smoothstep(0.03, 0.42, c.r - c.b);
	}
	if (night > 0.5) {
		// stars are drawn as dark specks on white: turn them to light
		float sky = smoothstep(0.55, 0.9, dot(c, vec3(0.33)));
		vec3 raw = texture(play, uv).rgb;
		float star = (1.0 - smoothstep(0.2, 0.9, raw.r)) * step(abs(raw.r - raw.b), 0.05) * step(0.07, raw.r) * step(uv.y, 0.66);
		c = mix(c, vec3(1.0), star);
		vec3 paper = mix(vec3(dot(c, vec3(0.33))), vec3(1.0), sky);
		light = light * mix(vec3(0.03, 0.05, 0.10), vec3(1.0), paper) + star * vec3(0.75, 0.85, 1.0) * 0.8;
		c = vec3(1.0);
	}
	vec3 col = c * light;
	col = mix(col, c * vec3(1.12, 1.02, 0.86), flame);
	// weave, slubs, a mended seam down one side
	vec2 px = uv * vec2(1600.0, 900.0);
	float weave = 0.5 + 0.5 * sin(px.x * 1.25 + texture(noise_tex, vec2(px.x / 900.0, px.y / 60.0)).r * 3.0) * sin(px.y * 1.25 + texture(noise_tex, vec2(px.x / 60.0, px.y / 900.0)).g * 3.0);
	float slub = texture(noise_tex, vec2(px.x / 1500.0, px.y / 27.0)).g + texture(noise_tex, vec2(px.x / 27.0, px.y / 1500.0)).r;
	col *= 0.90 + 0.10 * weave + (slub - 1.0) * 0.16;
	float blot = texture(noise_tex, uv * vec2(0.8, 0.45) + 0.2).r;
	col *= 0.88 + 0.24 * blot;
	float seam = abs(uv.x - 0.905 - (texture(noise_tex, vec2(uv.y * 0.6, 0.3)).r - 0.5) * 0.01);
	col *= 1.0 - 0.30 * smoothstep(0.0022, 0.0004, seam);
	col *= 1.0 - 0.35 * smoothstep(0.006, 0.0, seam) * step(0.55, fract(uv.y * 46.0));
	// the edges go off into the dark of the room
	vec2 e = abs(uv - 0.5) * 2.0;
	float edge = pow(e.x, 5.0) + pow(e.y, 5.0);
	col *= 1.0 - 0.82 * smoothstep(0.25, 1.25, edge + (blot - 0.5) * 0.3);
	COLOR = vec4(col * (1.0 - dark) * (1.0 - dark * 0.5), 1.0);
}
