shader_type spatial;
// Somebody more than 30 m away, all in one mesh (scripts/characters/far_folk.gd): finery.gdshader and
// vrm_toon together, less what is smaller than a dot from there: no relief, no fine lines, and patterns,
// trims and dyes are worked into the paint (tools/sculpt/bake_far_people.gd).
//   COLOR    rgb colour, a kind / 8 (as in finery.gdshader, and 8: skin and hair, painted as they come)
//   UV2      y 16 * drape
//   CUSTOM1  r sway, g how much of it is metal (kind 8: 0 hair, 0.5 skin, 1 the face), b glow, a openness
render_mode cull_back, depth_draw_opaque;

#include "res://scenes/characters/materials/finery_sway.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

uniform vec4 sky_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform vec4 ground_color : source_color = vec4(0.46, 0.44, 0.58, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.30, 0.32, 0.52, 1.0);
uniform vec4 skin_shade : source_color = vec4(0.62, 0.62, 0.78, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform float glow_energy = 3.0;

varying flat float v_kind;
varying flat float v_what;
varying vec4 v_more;
varying float v_gloss;
varying float v_spec;
varying float v_rim;

void vertex() {
	finery_sway(VERTEX, NORMAL, UV2.y, CUSTOM1.r, MODEL_MATRIX, TIME);
	v_kind = floor(COLOR.a * 8.0 + 0.5);
	v_what = v_kind > 7.5 ? CUSTOM1.g : -1.0;
	v_more = CUSTOM1;
}

void fragment() {
	int kind = int(v_kind + 0.5);
	vec3 paint = pow(max(COLOR.rgb, 0.0), vec3(2.2));
	v_gloss = 12.0;
	v_spec = 0.03;
	v_rim = 0.3;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	if (kind == 8) {
		ALBEDO = paint;
		v_spec = 0.0;
		v_rim = v_what > 0.75 ? 0.0 : 0.15;
	} else {
		vec3 base = dark_floor(paint, 0.065);
		vec3 c = base;
		float metal = v_more.g;
		vec3 wr = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
		vec3 emit = vec3(0.0);
		if (metal > 0.01) {
			float y = wr.y;
			vec3 env = mix(ground_color.rgb, horizon_color.rgb, smoothstep(-0.45, -0.02, y));
			env = mix(env, sky_color.rgb, smoothstep(0.05, 0.6, y));
			float hy = (y - 0.05) * 7.0;
			float line = exp(-hy * hy);
			c = mix(c, c * (env * 1.2 + horizon_color.rgb * line * 0.65), metal);
			emit += c * line * 0.10 * metal;
			v_gloss = mix(v_gloss, 80.0, metal);
			v_spec = mix(v_spec, mix(0.3, 1.3, smoothstep(0.02, 0.25, dot(c, vec3(0.3, 0.6, 0.1)))), metal);
			v_rim = mix(v_rim, 0.5, metal);
		}
		if (kind == 4) {
			float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
			float ring = 1.0 - smoothstep(0.03, 0.13, abs(up - 0.42));
			c = c * (0.82 + 0.3 * smoothstep(-0.5, 0.8, up)) + (c + 0.04) * ring * 0.7;
			v_rim = 0.55;
		} else if (kind == 2) {
			v_gloss = 26.0;
			v_spec = mix(0.16, 1.2, metal);
		} else if (kind == 7) {
			float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
			c *= mix(1.0, 0.8 + 0.75 * fres * fres + 0.25 * smoothstep(0.0, 0.7, wr.y), 1.0 - metal);
			v_gloss = mix(18.0, v_gloss, metal);
			v_spec = max(v_spec, 0.16);
		} else if (kind == 5) {
			c = c * (0.35 + 1.1 * smoothstep(-0.2, 0.9, wr.y)) + c * (1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0));
			v_gloss = 120.0;
			v_spec = 2.0;
		} else if (kind == 6) {
			v_gloss = 40.0;
			v_spec = 0.5;
		}
		c *= mix(vec3(0.24, 0.20, 0.30), vec3(1.0), smoothstep(0.15, 0.95, v_more.a));
		EMISSION = emit + base * v_more.b * glow_energy;
		ALBEDO = clamp(c, 0.0, 1.0);
	}
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float x = ndl + (v_what > 0.75 ? 0.9 : 0.1);
	float amount = max(smoothstep(-0.08, 0.08, x), smoothstep(-0.53, -0.37, x) * 0.45);
	float fade = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	amount *= LIGHT_IS_DIRECTIONAL ? smoothstep(0.299, 0.701, ATTENUATION) : ATTENUATION;
	if (v_what > -0.5 && LIGHT_IS_DIRECTIONAL) {
		amount *= smoothstep(-0.5, -0.1, ndl);
	}
	vec3 lc = LIGHT_COLOR / PI;
	vec3 fill = v_what > 0.25 ? skin_shade.rgb * 0.42 : shadow_tint.rgb * 0.25;
	DIFFUSE_LIGHT += lc * (vec3(amount) + fill * fade * (1.0 - amount));
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), v_gloss);
	s = mix(s * s * 0.5, smoothstep(0.42, 0.58, s), smoothstep(0.2, 0.5, v_spec)) * v_spec * amount;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	rim = smoothstep(0.74, 0.88, rim) * mix(fade, amount, 0.7) * v_rim;
	SPECULAR_LIGHT += lc * (vec3(s) + rim_color.rgb * rim);
}
