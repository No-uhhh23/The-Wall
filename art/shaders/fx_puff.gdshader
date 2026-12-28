shader_type spatial;
// One particle of a spell: a lick of flame, a drop, a leaf, a rag of shadow, a
// spark, a mote of light. For CPUParticles3D (INSTANCE_CUSTOM.y = its age).
// See SpellArt.puffs.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform int kind = 0;           // the school; 6 blood, 7 a flash of light, 8 slime, 9 web, 10 a cold, dusty or mouldy breath
uniform vec4 tint : source_color = vec4(1.0);
uniform float stretch = 0.0;    // > 0: drawn out this much along its flight
uniform vec2 clear = vec2(0.35, 1.6);   // metres from the eye: gone at the first, all there from the second
uniform float lift = 0.0;       // how much of its own height it stands above where it is: no straight cut in the ground
uniform vec4 ground = vec4(0.0, 1.0, 0.0, -1e6);   // the lie of the land (up.xyz, height along it): what touches it fades, instead of a straight cut
varying flat vec3 v_own;        // two random numbers, its age

void vertex() {
	float n = float(INSTANCE_ID);
	v_own = vec3(fract(sin(n * 12.9898 + 1.3) * 43758.5), fract(sin(n * 78.233 + 0.7) * 12543.7), INSTANCE_CUSTOM.y);
	float size = length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz;
	vec4 stands = MODEL_MATRIX[3] + vec4(0.0, size * lift, 0.0, 0.0);
	if (stretch > 0.0) {
		vec3 up = normalize(MODEL_MATRIX[1].xyz);
		vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - at) + vec3(1e-4, 0.0, 0.0));
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * size, 0.0), vec4(up * size * stretch, 0.0), vec4(cross(side, up) * size, 0.0), MODEL_MATRIX[3]);
	} else if (kind == 2) {      // a leaf tumbles
		vec3 a = v_own.xyx * 6.28 + vec3(3.0, 5.0, 2.0) * (v_own.y - 0.3) * v_own.z * 3.0;
		vec3 c = cos(a);
		vec3 s = sin(a);
		mat3 r = mat3(vec3(c.y * c.z, s.z, -s.y), vec3(-c.x * s.z, c.x * c.z, s.x), vec3(s.y, -s.x, c.x * c.y));
		VERTEX = r * VERTEX;
	} else {
		float a = kind == 7 ? 0.0 : (v_own.x - 0.5) * (kind == 0 ? 1.2 : 6.28) + (v_own.y - 0.5) * 1.8 * v_own.z;
		if (kind == 0) { a *= 0.45; VERTEX.xy *= vec2(1.15, 1.35); }      // flames stand up
		VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, stands);
	}
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float age = v_own.z;
	vec2 seed = v_own.xy * 40.0;
	vec3 c = vec3(0.0);      // colour times cover
	float a = 0.0;
	if (kind == 0) {
		// a tongue: round at the foot, licking out to a point, torn as it ages
		float n = sn_fbm(UV * vec2(2.2, 1.3) + seed + vec2(0.0, TIME * 1.6));
		float up = p.y * 0.5 + 0.5;
		float x = p.x + (n - 0.5) * 2.1 * up + sin(up * 5.0 + v_own.y * 6.0 - TIME * 9.0) * 0.16 * up;
		float w = 0.95 * pow(max(1.0 - up, 0.0), 0.8) * smoothstep(-0.05, 0.3, up);
		float d = abs(x) / max(w, 0.02);
		float body = (1.0 - smoothstep(0.35, 1.0, d + age * 0.5)) * smoothstep(age * 0.75 - 0.1, age * 0.75 + 0.18, n + 0.12) * (1.0 - smoothstep(0.82, 1.0, up));
		float heat = clamp(1.12 - d * 0.42 - up * 0.3 - age * 0.62, 0.0, 1.0);
		float soot = smoothstep(0.7, 1.0, age);
		a = body * mix(0.72, 0.28, soot);
		c = mix(fx_heat(heat) * 1.15, fx_lit(vec3(0.10, 0.085, 0.08)), soot) * a;
	} else if (kind == 1) {
		float d = length(p * vec2(1.0 + 0.5 * p.y, 1.0));
		float body = (1.0 - smoothstep(0.7, 0.9, d));
		float rim = smoothstep(0.35, 0.85, d);
		float shine = 1.0 - smoothstep(0.1, 0.32, length(p - vec2(-0.25, 0.3)));
		a = body * mix(0.55, 0.95, rim) * (1.0 - age * age);
		c = fx_lit(mix(vec3(0.05, 0.42, 0.75), vec3(0.62, 0.93, 1.0), rim * 0.75 + shine)) * a + vec3(0.02, 0.10, 0.16) * body * (1.0 - age);
	} else if (kind == 2) {
		float w = 0.52 * (1.0 - p.y * p.y) * (1.0 + 0.25 * p.y);
		float body = 1.0 - smoothstep(w - 0.06, w, abs(p.x));
		float vein = fx_line(p.x, 0.09) + fx_line(fract(p.y * 2.5 - abs(p.x) * 1.6) - 0.5, 0.12) * 0.5;
		a = body * (1.0 - smoothstep(0.7, 1.0, age));
		vec3 leaf = mix(vec3(0.10, 0.36, 0.05), vec3(0.46, 0.72, 0.10), v_own.y);
		if (v_own.x > 0.78) { leaf = vec3(0.95, 0.55, 0.62); }
		c = (fx_lit(leaf * (0.85 + 0.45 * vein)) + leaf * 0.22) * a;
	} else if (kind == 3) {
		// a rag of shadow: thin, full of holes, its torn edge still glowing
		vec2 q = p + (sn_fbm(UV * 1.7 + seed.yx) - 0.5) * 1.1;
		float n = sn_fbm(q * vec2(1.1, 2.0) + seed + vec2(TIME * 0.3, -TIME * 0.4));
		float d = n - (0.36 + age * 0.3) - length(p) * length(p) * 0.42;
		float body = smoothstep(0.0, 0.16, d);
		float edge = smoothstep(-0.05, 0.03, d) * (1.0 - smoothstep(0.03, 0.16, d));
		float live = 1.0 - smoothstep(0.6, 1.0, age);
		a = (body * 0.75 + edge * 0.35) * live;
		c = fx_lit(vec3(0.075, 0.03, 0.15)) * body * 0.75 * live + vec3(0.42, 0.12, 1.05) * edge * live * 0.9;
	} else if (kind == 4 || kind == 5) {
		float w = stretch > 0.0 ? 0.5 * (1.0 - abs(p.y)) : 0.0;
		float core = stretch > 0.0 ? 1.0 - smoothstep(w * 0.2, w, abs(p.x)) : 1.0 - smoothstep(0.0, 0.9, length(p));
		float hot = stretch > 0.0 ? 1.0 - smoothstep(0.0, w * 0.4, abs(p.x)) : 1.0 - smoothstep(0.0, 0.35, length(p));
		float live = 1.0 - age * age;
		vec3 k = kind == 4 ? vec3(0.55, 0.80, 1.15) : tint.rgb * 1.2;
		c = (k * core * core + vec3(1.2, 1.1, 0.95) * hot) * live;
		a = core * live * (stretch > 0.0 ? 0.6 : 0.25);
	} else if (kind == 6) {
		float n = sn_noise(UV * 4.0 + seed);
		float d = length(p) + (n - 0.5) * 0.7;
		a = (1.0 - smoothstep(0.65, 0.85, d)) * (1.0 - smoothstep(0.75, 1.0, age));
		c = fx_lit(mix(vec3(0.42, 0.012, 0.025), vec3(0.17, 0.0, 0.012), d)) * a + vec3(0.05, 0.0, 0.0) * a;
	} else if (kind == 8) {
		float n = sn_noise(UV * 2.2 + seed + TIME * 0.7);
		float d = length(p) + (n - 0.5) * 0.6;
		float body = 1.0 - smoothstep(0.68, 0.76, d);
		float shine = 1.0 - smoothstep(0.08, 0.24, length(p - vec2(-0.24, 0.30) - (n - 0.5) * 0.2));
		a = body * 0.94 * (1.0 - smoothstep(0.8, 1.0, age));
		c = (fx_lit(tint.rgb * mix(1.0, 0.28, smoothstep(0.1, 0.75, d)) + shine * 0.6) + tint.rgb * 0.16) * a;
	} else if (kind == 9) {
		float r = length(p);
		float ang = atan(p.y, p.x + 1e-5);
		float spoke = fx_line(sin(ang * 4.5), 0.16 / max(r, 0.12) * 0.35);
		float sag = r + 0.10 * abs(sin(ang * 4.5 + 1.5708));
		float rung = fx_line(fract(sag * 4.0) - 0.5, 0.16);
		a = clamp(spoke + rung * 0.8 + (1.0 - smoothstep(0.0, 0.3, r)) * 0.8, 0.0, 1.0) * (1.0 - smoothstep(0.82, 0.98, sag)) * (1.0 - smoothstep(0.7, 1.0, age));
		c = (fx_lit(vec3(0.86, 0.85, 0.90)) + 0.05) * a;
	} else if (kind == 10) {
		// a billow: lit from above, its edge torn and thinner than its middle
		vec2 q = p + (sn_fbm(UV * 1.8 + seed.yx) - 0.5) * 0.9;
		float n = sn_fbm(q * 1.5 + seed + vec2(TIME * 0.25, -TIME * 0.6));
		float d = n + 0.22 - length(p) * length(p) * 0.62 - age * 0.32;
		a = smoothstep(0.06, 0.38, d) * 0.62 * (1.0 - smoothstep(0.7, 1.0, age));
		vec3 k = mix(tint.rgb * 0.55, mix(tint.rgb, vec3(1.0), 0.45), clamp(n * 0.9 + p.y * 0.35, 0.0, 1.0));
		c = (fx_lit(k) + tint.rgb * 0.12) * a;
	} else {
		float r = length(p);
		float ang = atan(p.y, p.x + 1e-5) + 0.35;
		float ray = pow(abs(cos(ang * 2.0)), 24.0) * max(1.0 - r, 0.0) * 1.2 + pow(abs(cos(ang * 3.0 + 0.6)), 40.0) * (1.0 - smoothstep(0.0, 0.7, r));
		float live = (1.0 - age) * (1.0 - age);
		c = (tint.rgb * (ray * 1.4 + (1.0 - smoothstep(0.0, 0.6, r)) * 0.8) + vec3(1.1, 1.05, 0.9) * (1.0 - smoothstep(0.0, 0.25, r))) * live;
		a = clamp(ray * 0.5 + (1.0 - smoothstep(0.0, 0.5, r)) * 0.4, 0.0, 1.0) * live;
	}
	float near = smoothstep(clear.x, clear.y, length(VERTEX))
			* smoothstep(0.02, 0.9, dot(ground.xyz, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz) - ground.w);    // never a wall in front of your eyes
	ALBEDO = c * COLOR.a * near;
	ALPHA = a * COLOR.a * near;
}
