shader_type spatial;
// The fen folk's huts (tools/sculpt/fen_huts.py): grey split boards, old reed with moss in it, twine, tin and clay, and
// the windows: a room behind each pane with a candle on its sill. COLOR.rgb = tint, .a = what it is; UV = along, across.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

varying vec3 v_p;
varying vec3 v_up;
varying float v_id;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_id = fract(MODEL_MATRIX[3].x * 0.137 + MODEL_MATRIX[3].z * 0.311);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float far = length(VERTEX);
	float near = 1.0 - smoothstep(14.0, 45.0, far);      // what is finer than a pixel is left out
	vec3 c = COLOR.rgb;
	float what = COLOR.a;
	float rough = 0.9;
	float bump = 0.0;
	float damp = sn_noise(v_p.xz * 0.9 + v_p.y * 0.7);
	float moss = 0.0;
	if (what < 0.1) {      // boards: long grain, cracks that follow it, a knot here and there, paler where the weather is
		float bend = sn_noise(UV * vec2(1.6, 5.0)) * 0.05;
		float grain = sn_noise(vec2(UV.x * 2.2, (UV.y + bend) * 75.0));
		float fine = sn_noise(vec2(UV.x * 7.0, (UV.y + bend) * 210.0));
		float crack = smoothstep(0.27, 0.15, sn_noise(vec2(UV.x * 1.3 + 7.0, (UV.y + bend) * 42.0)));
		float knot = smoothstep(0.88, 0.95, sn_noise(UV * vec2(3.0, 9.0) + 3.0));
		c *= mix(1.0, mix(0.58, 1.34, grain) * mix(0.82, 1.14, fine) * (1.0 - 0.72 * crack), near) * (1.0 - 0.5 * knot * near);
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.06, 1.05, 1.0), 0.35 + 0.35 * damp);      // silvered
		bump = (grain * 0.0035 - crack * 0.006) * near;
		moss = smoothstep(0.60, 0.80, sn_noise(v_p.xz * 3.1 + v_p.y * 2.3) * 0.75 + max(v_up.y, 0.0) * 0.30);
		c *= mix(0.62, 1.0, smoothstep(0.30, 0.55, damp));      // wet stains
		rough = mix(0.66, 0.93, damp);
	} else if (what < 0.3) {      // reed: stalks side by side
		float stalk = sn_noise(vec2(UV.x * 1.7, UV.y * 130.0));
		float lie = sn_noise(vec2(UV.x * 5.0, UV.y * 46.0));
		c *= mix(1.0, mix(0.45, 1.45, stalk) * mix(0.72, 1.20, lie), near);
		c = mix(c, c * vec3(0.72, 0.74, 0.78), damp * 0.7);
		bump = (stalk * 0.006 + lie * 0.005) * near;
		float m = sn_noise(v_p.xz * 1.5 + 11.0) * 0.62 + sn_noise(v_p.xz * 6.5) * 0.38;
		moss = smoothstep(0.55, 0.70, m + 0.09 * v_up.y) * mix(0.6, 1.0, stalk);
	} else if (what < 0.5) {
		c *= mix(0.75, 1.2, sn_noise(vec2(UV.x * 60.0 + UV.y * 90.0, UV.y * 20.0)));
	} else if (what < 0.7) {      // a pane with the light behind it: brightest about the flame, the room's corners dim
		float live = 0.93 + 0.05 * sin(TIME * 2.3 + COLOR.g * 40.0 + v_id * 30.0) + 0.02 * sin(TIME * 6.1 + COLOR.g * 90.0);      // slow, never a flash
		vec2 q = UV - vec2((COLOR.b - 0.5) * 1.1, -0.42);
		float glow = exp(-dot(q, q) * 1.15);
		float flame = smoothstep(0.17, 0.05, length(vec2(q.x * 1.5, (q.y - 0.05) * (q.y > 0.05 ? 0.62 : 1.3))));
		float candle = smoothstep(0.11, 0.07, abs(q.x)) * step(q.y, -0.10);
		float pane = sn_noise(UV * 2.6 + COLOR.g * 20.0) * 0.55 + sn_noise(UV * 9.0 + COLOR.g * 9.0) * 0.45;      // old glass, smoke and grease on it
		float dirt = smoothstep(0.35, 1.05, max(abs(UV.x), abs(UV.y)) + 0.35 * (pane - 0.5));
		vec3 lit = mix(vec3(0.42, 0.095, 0.014), vec3(1.0, 0.44, 0.105), glow) * (0.35 + 1.55 * glow);
		lit *= mix(0.55, 1.15, pane) * (1.0 - 0.72 * dirt);
		lit = mix(lit, lit * 0.45 + vec3(0.10, 0.04, 0.01), candle * 0.7);
		lit += vec3(1.0, 0.72, 0.34) * flame * 1.9;
		EMISSION = lit * live * COLOR.r;
		c = vec3(0.02);
		rough = 0.12;
	} else if (what < 0.9) {
		float rust = smoothstep(0.45, 0.70, sn_noise(v_p.xz * 9.0 + v_p.y * 13.0));
		c = mix(c, vec3(0.15, 0.058, 0.024), rust * 0.75);
		rough = mix(0.42, 0.9, rust);
		METALLIC = 0.6 * (1.0 - rust);
	} else {
		float clay = sn_noise(v_p.xz * 11.0 + v_p.y * 17.0);
		c *= mix(0.62, 1.25, clay);
		bump = clay * 0.01 * near;
		moss = smoothstep(0.62, 0.8, damp + 0.25 * v_up.y);
	}
	float cushion = sn_noise(v_p.xz * 23.0 + v_p.y * 11.0);
	c = mix(c, mix(vec3(0.020, 0.030, 0.008), vec3(0.078, 0.096, 0.024), cushion), moss * 0.85);
	rough = mix(rough, 0.97, moss);
	bump += moss * cushion * 0.015 * near;
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.35;
	NORMAL = normalize(NORMAL - (dFdx(bump) * normalize(dFdx(VERTEX)) / max(length(dFdx(VERTEX)), 1e-4) + dFdy(bump) * normalize(dFdy(VERTEX)) / max(length(dFdy(VERTEX)), 1e-4)) * 0.8);
}      // FIRST_PASS
}
