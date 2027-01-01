shader_type spatial;
// The Wall: loose and fitted field stones in MultiMeshes (the drystone wall on
// the cliff, the Lookout's parapet, cairns, rubble; scripts/outpost/town/
// cliff_wall.gd, shapes from stones.gd). Each stone takes its own colour, its
// own cut and its own side of the chiselled sheet from its instance number.
// INSTANCE_CUSTOM: x the stone's number (0..1), y moss, z how deep it sits in
// the wall (its joints go dark), w 1 = pale hewn coping, 0 = field stone.
// COLOR.r: how worn the spot is (arrises).
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 stone_a : source_color = vec4(0.56, 0.53, 0.47, 1.0);
uniform vec4 stone_b : source_color = vec4(0.42, 0.42, 0.42, 1.0);
uniform vec4 stone_c : source_color = vec4(0.56, 0.49, 0.40, 1.0);
uniform vec4 moss_color : source_color = vec4(0.34, 0.43, 0.17, 1.0);
uniform vec4 lichen_color : source_color = vec4(0.74, 0.72, 0.56, 1.0);
uniform sampler2D face_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D face_paint : filter_linear_mipmap, repeat_enable, hint_default_black;
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_w;
varying vec3 v_wn;
varying vec2 v_uv;
varying float v_wear;
varying flat vec4 v_me;

void vertex() {
	v_me = INSTANCE_CUSTOM;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 an = abs(NORMAL);
	// the sheet keeps its size whatever the stone was scaled to
	vec2 us = an.x > max(an.y, an.z) ? s.zy : (an.y > an.z ? s.zx : s.xy);
	v_uv = UV * us;
	v_wear = COLOR.r;
}

float h1(float n) { return fract(sin(n * 127.1) * 43758.5453); }

global uniform vec2 rain_wet;      // x: how wet the rain has made it (weather.gd)

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float id = v_me.x * 97.0;
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(8.0, 34.0, dist);
	float a = h1(id) * 6.2831;
	mat2 turn = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
	vec2 q = turn * v_uv * 1.15 + vec2(h1(id + 3.1), h1(id + 5.3)) * 5.0;
	vec4 cut = texture(face_relief, q);
	vec4 mark = texture(face_paint, q);
	vec2 p = v_uv + h1(id + 1.0) * 30.0;
	float n1 = sn_noise(p * 4.0);
	float n2 = sn_noise(p * 15.0);

	float kind = h1(id + 7.7);
	vec3 c = mix(stone_a.rgb, stone_b.rgb, smoothstep(0.35, 0.6, kind));
	c = mix(c, stone_c.rgb, step(0.78, kind));
	c = mix(c, stone_a.rgb * 1.12, v_me.w * 0.7);
	c *= 0.78 + 0.40 * h1(id + 9.1);
	// beds in the stone, all at the same slant; stains; what the tool left
	float bed = sn_noise(vec2(p.x * 1.3, (p.y + p.x * (h1(id + 2.0) - 0.5) * 0.5) * 17.0));
	c *= 0.90 + 0.20 * bed * near;
	c *= 0.80 + 0.36 * mark.b;
	c *= 1.0 + (mark.g - 0.5) * 0.7 * near;
	c *= mix(1.0, cut.a, 0.6 * near);
	c = mix(c, c * vec3(1.10, 0.98, 0.82), smoothstep(0.45, 0.8, n1) * 0.6);
	// arrises rubbed pale by hands, weather and goats
	float edge = v_wear * smoothstep(0.25, 0.6, n2 + v_wear * 0.3);
	c = mix(c, c * 1.22 + 0.02, edge * 0.7 * (0.4 + 0.6 * near));

	// deep in the wall the faces that look at other stones get no light
	vec3 wn = normalize(v_wn);
	float down = smoothstep(0.1, -0.8, wn.y);
	c *= 1.0 - v_me.z * 0.55 * down;

	// crusts of lichen, then moss: from above, out of the joints, in cushions
	float lq = sn_fbm(p * 3.1 + 5.0) + (n2 - 0.5) * 0.3;
	float crust = smoothstep(0.64, 0.68, lq) * (1.0 - 0.55 * smoothstep(0.74, 0.86, lq)) * smoothstep(-0.3, 0.3, wn.y);
	c = mix(c, mix(lichen_color.rgb, vec3(0.66, 0.67, 0.62), step(0.45, h1(id + 4.0))) * (0.8 + 0.4 * n2), crust * 0.55);
	float big = sn_fbm(v_w.xz * 0.45 + v_w.y * 0.6);
	float m = v_me.y * 0.85 + (big - 0.5) * 0.9 + smoothstep(0.1, 0.9, wn.y) * 0.30 + (n1 - 0.5) * 0.35 + (n2 - 0.5) * 0.22 - v_wear * 0.10;
	m = smoothstep(0.58, 0.72, m);
	vec3 moss = moss_color.rgb * (0.62 + 0.55 * sn_noise(p * 38.0) + 0.25 * n2);
	c = mix(c, moss, m * 0.92);
	c *= 1.0 - 0.10 * smoothstep(0.35, 0.7, big);
	v_paint = n1;
	ALBEDO = clamp(c, 0.0, 1.0);

	// slope of the chiselling, laid on the stone by the screen's derivatives
	vec3 q1 = dFdx(VERTEX);
	vec3 q2 = dFdy(VERTEX);
	vec2 u1 = dFdx(v_uv);
	vec2 u2 = dFdy(v_uv);
	vec3 c1 = cross(q2, NORMAL);
	vec3 c2 = cross(NORMAL, q1);
	vec3 tang = c1 * u1.x + c2 * u2.x;
	vec3 bita = c1 * u1.y + c2 * u2.y;
	float inv = 1.0 / max(sqrt(max(dot(tang, tang), dot(bita, bita))), 1e-12);
	if (dot(q1, c1) < 0.0) inv = -inv;
	vec2 nt = (vec2(cut.r, 1.0 - cut.g) * 2.0 - 1.0) * turn;
	nt *= (1.0 - m * 0.7) * (1.0 - smoothstep(14.0, 45.0, dist));
	NORMAL = normalize(NORMAL + (tang * nt.x + bita * nt.y) * inv * 1.1);
	ROUGHNESS = 0.95;
	SPECULAR = 0.0;
	if (rain_wet.x > 0.0) {
		ALBEDO *= mix(1.0, 0.66, rain_wet.x);
		ROUGHNESS *= mix(1.0, 0.6, rain_wet.x);
		SPECULAR = max(SPECULAR, 0.35 * rain_wet.x);
	}
}      // FIRST_PASS
}
