shader_type spatial;
// The Wall: a small pane of bottle glass in a poor home (scripts/outpost/reach/places/home_bits.gd). From inside one sees the
// light of the day through it, never what stands there; from outside the dark of the room and its lamp. Dirt sits in its corners.
// INSTANCE_CUSTOM: r = which pane, g = 1 mended with horn. The pane looks outward along its own +Z.
render_mode unshaded, cull_disabled, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform float night_amount;

varying flat float v_which;
varying flat float v_horn;
varying vec3 v_world;
varying vec3 v_out;

void vertex() {
	v_which = INSTANCE_CUSTOM.r;
	v_horn = INSTANCE_CUSTOM.g;
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_out = normalize(mat3(MODEL_MATRIX) * vec3(0.0, 0.0, 1.0));
}

void fragment() {
	vec2 p = UV - 0.5;
	float own = v_which * 37.0;
	// blown, not rolled: rings round the pontil mark, and a wave of its own
	float clear_ = fract(sin(own * 12.9) * 437.5);      // some are nearly flat, some all swirl
	vec2 eye = p - vec2(sin(own), cos(own * 1.7)) * (0.10 + 0.55 * clear_);
	float r = length(eye);
	float ring = sin(r * 46.0 + sn_noise(p * 5.0 + own) * 5.0);
	float wave = sn_fbm(p * 3.1 + own);
	vec3 look = normalize(v_world - CAMERA_POSITION_WORLD);
	look = normalize(look + vec3(eye.x, eye.y, eye.x) * ring * 0.022 + (wave - 0.5) * 0.11);
	float inside = step(0.0, dot(v_world - CAMERA_POSITION_WORLD, v_out));
	float day = 1.0 - night_amount;

	// out: a pale sky over the green of the land, both only as colours
	float rim_ = 0.06 * sin(v_world.x * 1.9 + v_world.z * 2.3 + wave * 2.0);
	float land = smoothstep(0.05, -0.04, look.y + rim_ + (wave - 0.5) * 0.16 * clear_);
	vec3 sky = mix(vec3(0.66, 0.72, 0.66), vec3(0.40, 0.54, 0.62), clamp(look.y * 1.6, 0.0, 1.0));
	// (from within only its light: old bottle glass shows nobody the land, and a picture of it looked pasted on)
	sky = mix(vec3(0.60, 0.62, 0.54), vec3(0.66, 0.70, 0.66), clamp(look.y * 1.2 + 0.4, 0.0, 1.0)) * (0.90 + 0.16 * wave);
	vec3 view = mix(sky, sky * vec3(0.80, 0.82, 0.68), land * 0.5) * mix(0.03, 0.92, day);

	// in: dark, the lamp somewhere behind it, and a little of the sky on the glass
	float there = sn_fbm(vec2(v_world.x + v_world.z, v_world.y) * 1.7 + 3.0);      // one room behind all the panes of a window
	float lamp = smoothstep(0.20, 0.90, there + (wave - 0.5) * 0.10 + 0.04 * sin(own * 2.3));
	vec3 room = mix(vec3(0.050, 0.034, 0.020), vec3(0.95, 0.50, 0.17) * mix(0.16, 1.25, night_amount), mix(0.16, lamp * 0.75 + 0.10, night_amount));
	vec3 shine = reflect(look, v_out);
	room += vec3(0.26, 0.32, 0.36) * smoothstep(0.0, 0.5, shine.y + (fract(own * 2.9) - 0.5) * 0.24 + 0.16 + eye.y * 0.35 * clear_) * 0.95 * day;

	vec3 c = mix(room, view * vec3(1.0, 0.98, 0.80), inside);
	c *= 0.94 + 0.06 * ring * smoothstep(0.5, 0.1, r);
	c += c * smoothstep(0.050, 0.020, r) * 0.35;      // the pontil
	// dirt in the corners, runs of old rain, a few seeds in the glass
	vec2 q = abs(p) * 2.0;
	float corner = smoothstep(0.52, 1.05, max(q.x, q.y) * 0.40 + q.x * q.y * 0.55 + sn_noise(UV * 4.0 + own) * 0.34 + 0.10 + 0.10 * (1.0 - UV.y));
	float runs = smoothstep(0.56, 0.80, sn_noise(vec2(UV.x * 17.0 + own, UV.y * 1.7)));
	float seed = smoothstep(0.84, 0.90, sn_noise(UV * 31.0 + own * 3.0));
	float dirty = fract(own * 5.3);
	c *= 1.0 - mix(0.30, 0.80, dirty * dirty) * corner * mix(0.55, 1.0, inside);
	c *= mix(vec3(1.0), mix(vec3(1.06, 1.0, 0.82), vec3(0.78, 0.95, 0.90), fract(own * 3.7)), 0.8) * (0.84 + 0.22 * fract(own * 7.3));      // no two from one melt
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.0, 0.90, 0.70) * 0.80, runs * mix(0.18, 0.42, inside));
	c *= 1.0 + 0.25 * seed;
	// horn: scraped thin, all milk and honey
	float grain = sn_noise(vec2(UV.x * 5.0 + UV.y * 2.0, UV.y * 34.0) + own);
	vec3 horn = mix(vec3(0.30, 0.17, 0.065), vec3(0.60, 0.42, 0.20), 0.35 + 0.5 * grain) * (1.0 - 0.45 * corner);
	horn *= mix(mix(0.50, 0.95, night_amount), mix(0.08, 1.0, day), inside);
	ALBEDO = mix(c, horn, v_horn);
}
