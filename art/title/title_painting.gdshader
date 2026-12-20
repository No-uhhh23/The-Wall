shader_type canvas_item;
// The title screen's living painting: the outpost on its cliff beneath the
// Wall at dusk (art/loading/lantern_night.jpg). One full-screen pass brings it
// to life with a hand-made mask (art/title/title_masks.png, built by
// tools/make_title_masks.py):
//   R depth   -> 2.5D parallax as the mouse moves and the view slowly drifts
//   G stars   -> twinkling
//   B windows -> lantern-light flicker and a warm halo over the outpost
//   A mist    -> fog drifting over the sea of clouds and the cliff's foot
// plus faint moving cloud wisps, a breathing sunset glow, the odd shooting
// star, a vignette and a touch of grain. Cheap: one painting fetch, a few mask
// fetches and small noise loops per pixel.

uniform sampler2D painting : source_color, filter_linear, repeat_disable;
uniform sampler2D masks : filter_linear_mipmap, repeat_disable;
uniform float tex_aspect = 1.7778;
uniform float rect_aspect = 1.7778;
uniform vec2 look = vec2(0.0);          // smoothed mouse, -1..1
uniform float zoom = 1.07;              // headroom for parallax and drift
uniform vec2 pan = vec2(0.0);           // framing offset, in painting UVs
uniform bool mirror = false;            // flip left-right (masks follow)
uniform float parallax = 0.014;
uniform float mist_strength = 0.5;
uniform float shooting_star_every = 13.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return s;
}

// Distance from p to the segment a-b, and how far along it (0..1).
vec2 seg(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return vec2(length(p - a - ab * h), h);
}

void fragment() {
	float t = TIME;
	// Cover-fit the painting to the screen, then zoom in a little.
	vec2 uv = UV - 0.5;
	if (rect_aspect > tex_aspect) {
		uv.y *= tex_aspect / rect_aspect;
	} else {
		uv.x *= rect_aspect / tex_aspect;
	}
	float z = zoom + 0.012 * sin(t * 0.045);
	uv = uv / z + 0.5 + pan;
	if (mirror) {
		uv.x = 1.0 - uv.x;
	}

	// Parallax: near things (high depth) slide further than the sky.
	vec2 sway = look * vec2(mirror ? -1.0 : 1.0, 1.0) * parallax + vec2(sin(t * 0.031), 0.5 * sin(t * 0.023)) * 0.005;
	float dep = texture(masks, uv).r;
	dep = texture(masks, uv + sway * (dep - 0.3)).r;
	vec2 p = uv + sway * (dep - 0.3);

	vec3 col = texture(painting, p).rgb * 1.08;
	vec4 m = texture(masks, p);
	float sky = 1.0 - smoothstep(0.0, 0.06, dep);

	// Stars twinkle, each on its own beat.
	vec2 cell = floor(p * vec2(680.0, 382.0));
	float ph = hash(cell) * 6.2831;
	float tw = sin(t * (1.3 + 2.2 * hash(cell + 3.1)) + ph);
	col += col * m.g * (0.55 * tw + 0.15);

	// Faint cloud wisps drifting through the lower sky.
	float band = smoothstep(0.30, 0.48, p.y) * (1.0 - smoothstep(0.62, 0.74, p.y));
	float w = fbm(vec2(p.x * 2.2 + t * 0.006, p.y * 13.0));
	w = smoothstep(0.52, 0.8, w) * band * sky;
	vec3 wisp_col = mix(vec3(0.95, 0.55, 0.55), vec3(0.62, 0.45, 0.7), smoothstep(0.1, 0.6, p.x));
	col = mix(col, wisp_col, w * 0.22);

	// The sunset breathing behind the far mountains.
	vec2 sun = vec2(0.17, 0.74);
	vec2 d = (p - sun) * vec2(1.0, 1.6);
	float glow = exp(-dot(d, d) * 22.0);
	col += vec3(1.0, 0.55, 0.28) * glow * (0.07 + 0.03 * sin(t * 0.35));

	// Lit windows flicker; the outpost gives off a soft warm haze.
	float fl = 0.78 + 0.22 * vnoise(vec2(t * 5.0, hash(floor(p * vec2(340.0, 190.0))) * 50.0));
	float halo = textureLod(masks, p, 4.5).b;
	col += vec3(1.0, 0.66, 0.32) * (m.b * 0.45 * fl + halo * 2.2 * (0.85 + 0.15 * sin(t * 1.7)));
	col *= mix(1.0, 0.86 + 0.14 * fl, m.b);

	// Mist rolling over the sea of clouds and along the cliff foot.
	float n1 = fbm(vec2(p.x * 3.0 + t * 0.007, p.y * 7.0 + 0.2 * sin(t * 0.05)));
	float n2 = fbm(vec2(p.x * 6.0 - t * 0.012, p.y * 11.0 + 4.0));
	float mist = smoothstep(0.38, 0.82, n1 * 0.65 + n2 * 0.45) * m.a;
	vec3 mist_col = mix(vec3(1.0, 0.74, 0.66), vec3(0.62, 0.55, 0.74), smoothstep(0.1, 0.55, p.x));
	col = mix(col, mist_col, mist * mist_strength);

	// Now and then, a shooting star over the open sky.
	float cyc = floor(t / shooting_star_every);
	float lt = t - cyc * shooting_star_every;
	if (lt < 1.1 && hash(vec2(cyc, 7.0)) > 0.25) {
		vec2 a = vec2(mix(0.08, 0.5, hash(vec2(cyc, 1.0))), mix(0.04, 0.22, hash(vec2(cyc, 2.0))));
		vec2 dir = normalize(vec2(1.0, mix(0.35, 0.6, hash(vec2(cyc, 3.0)))));
		float k = lt / 1.1;
		vec2 head = a + dir * 0.22 * k;
		vec2 tail = head - dir * 0.08 * min(k * 3.0, 1.0);
		vec2 sd = seg(p * vec2(tex_aspect, 1.0), tail * vec2(tex_aspect, 1.0), head * vec2(tex_aspect, 1.0));
		float s = exp(-sd.x * 1100.0) * sd.y * sin(k * 3.14159) * sky;
		col += vec3(1.0, 0.92, 0.85) * s * 1.6;
	}

	// Vignette and a whisper of grain, so it reads as paint on canvas.
	vec2 v = UV - 0.5;
	col *= 1.0 - 0.3 * pow(clamp(length(v * vec2(1.0, 1.15)) * 1.25, 0.0, 1.0), 2.4);
	col += (hash(UV * 913.0 + fract(t) * 37.0) - 0.5) * 0.018;
	COLOR = vec4(col, 1.0);
}
