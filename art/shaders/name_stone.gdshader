shader_type spatial;
// The west side's name stones (tools/reach/name_stones.py): the same photographed rock the boulders wear, and laid over
// it the picture of each stone's own front: its bedding, splits and chisel marks, and the letters cut into it.
render_mode cull_back, depth_draw_opaque, diffuse_burley, specular_schlick_ggx;

#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform sampler2D cuts : filter_linear_mipmap_anisotropic, repeat_disable;   // RG slope, B how open, A how deep in a cut
uniform vec3 own_color : source_color = vec3(0.60, 0.535, 0.45);             // OutpostRock's, in the open
uniform float rock_tile = 1.5;
uniform float seed = 0.0;
const float SLOPE = 2.5;

varying vec3 v_at;
varying vec3 v_n;
global uniform vec2 rain_wet;

void vertex() {
	v_at = VERTEX;
	v_n = NORMAL;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = v_at;
	vec3 on = normalize(v_n);
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	float dist = length(VERTEX);
	vec4 c = texture(cuts, UV);
	float face = smoothstep(0.02, 0.10, v_at.z) * smoothstep(0.20, 0.55, on.z);      // where the picture holds
	vec2 slope = (c.rg * 2.0 - 1.0) * SLOPE;
	vec3 cut_n = normalize(vec3(-slope, 1.0));
	vec3 n = normalize(mix(on, cut_n, face));
	float cut = c.a * face;
	float open = mix(COLOR.r, c.b, face);

	// the rock itself; in the letters its grain is quieter, or it breaks them up
	Surf r = rock_tri(L_ROCK, p, dpx, dpy, on, rock_tile, vec2(seed * 7.1, seed * 3.7), 1.0 - smoothstep(30.0, 45.0, dist), mix(1.15, 0.45, clamp(cut * 3.0, 0.0, 1.0)));
	vec3 grain = r.n - on;
	n = normalize(n + grain * 0.85);

	vec4 broad = texture(noise_tex, p.xy / 5.3 + seed * 0.37);
	vec4 small = texture(noise_tex, p.xy / 1.1 + p.z * 0.7 + seed * 0.21);
	float l = dot(r.albedo, vec3(0.30, 0.59, 0.11)) / 0.15;
	vec3 col = own_color * mix(l, l * l, 0.35);
	col = mix(r.albedo * 2.2, col, 0.80);
	col *= mix(vec3(0.84, 0.89, 0.95), vec3(1.10, 1.0, 0.86), smoothstep(0.35, 0.65, broad.g));      // iron in one part, slate in the next

	// wear: edges rubbed pale, hollows full of old dirt
	float rub = smoothstep(0.54, 0.80, open);
	float sunk = smoothstep(0.48, 0.16, open);
	col *= 1.0 + rub * 0.42;
	col *= mix(vec3(1.0), vec3(0.40, 0.36, 0.30), sunk * 0.75);

	// rain has run down from the top in dark streaks
	float run = smoothstep(0.50, 0.74, texture(noise_tex, vec2(p.x / 1.7 + seed, p.y / 19.0)).b) * smoothstep(0.5, 1.9, p.y);
	col *= 1.0 - 0.34 * run * (1.0 - cut);

	// letters: still the stone's own colour, darker where a hundred winters of dirt lie in the bottom, green in some
	float deep = smoothstep(0.05, 0.85, cut);
	col *= mix(vec3(1.0), mix(vec3(0.80, 0.72, 0.62), vec3(0.56, 0.58, 0.33), smoothstep(0.50, 0.66, small.g + broad.b * 0.2 - 0.1)), deep);
	// most of the day the words stand in the stone's own shade, where a cut shows no light and reads as paint: the side
	// of a cut that looks up catches the sky, the one under the lip is dark
	col *= mix(1.0, mix(0.58, 2.2, smoothstep(-0.62, 0.62, cut_n.y * 1.25)), smoothstep(0.02, 0.35, cut) * face);

	// their lips are worn round and pale, and grit lies in the bottom
	col *= 1.0 + 0.30 * smoothstep(0.015, 0.06, cut) * (1.0 - smoothstep(0.10, 0.28, cut)) * face;
	col *= 1.0 + 0.5 * (texture(noise_tex, p.xy * 9.0).g - 0.5) * deep;

	// lichen: round crusts in families, grey-green and a little rust, thick toward the top and never in the letters
	vec4 tiny = texture(noise_tex, p.xy / 0.31 + p.z * 1.3);
	float crust = broad.b * 0.5 + small.b * 0.3 + tiny.b * 0.16 + tiny.a * 0.05 + 0.03 * smoothstep(1.0, 2.1, p.y);
	float li = smoothstep(0.60, 0.625, crust) * (1.0 - smoothstep(0.02, 0.10, cut));
	float rim = smoothstep(0.665, 0.61, crust);
	vec3 li_col = mix(vec3(0.47, 0.44, 0.29), vec3(0.45, 0.28, 0.09), smoothstep(0.55, 0.60, broad.r));
	col = mix(col, li_col * (0.62 + 0.65 * tiny.g) * (0.8 + 0.35 * rim), li * (0.45 + 0.35 * rim));

	// moss on what looks up, in the splits and up from the ground
	float up = n.y * 0.75 + on.y * 0.45;
	float foot = 1.0 - smoothstep(0.10, 0.62, p.y + (broad.g - 0.5) * 0.9);
	float moss = smoothstep(0.50, 0.85, up + (small.g - 0.5) * 0.9) * (0.55 + 0.45 * smoothstep(0.9, 1.9, p.y));
	moss = max(moss, foot * smoothstep(0.34, 0.60, small.g + sunk * 0.3));
	moss = max(moss, smoothstep(0.55, 0.72, broad.g + small.g * 0.25 - 0.12) * sunk * 0.8);
	moss *= 1.0 - 0.75 * deep;
	float rough = r.rough;
	if (moss > 0.01) {
		vec2 uv = (abs(on.y) > 0.5 ? p.xz : p.xy) / 1.3;
		vec3 m = texture(albedo_height, vec3(uv, float(L_FOREST))).rgb;
		float ml = dot(m, vec3(0.3, 0.6, 0.1));
		vec3 mc = mix(vec3(0.16, 0.19, 0.06), vec3(0.36, 0.36, 0.12), clamp(ml * 3.0, 0.0, 1.0));
		col = mix(col, mc, moss * 0.9);
		rough = mix(rough, 0.95, moss);
	}
	col *= mix(1.0, 0.62, foot * 0.8);      // damp earth splashed up

	ALBEDO = clamp(col * 1.22, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.72, 1.0);
	SPECULAR = 0.3;
	AO = mix(0.35, 1.0, smoothstep(0.1, 0.55, open)) * mix(1.0, 0.85, deep);
	AO_LIGHT_AFFECT = 0.45;
	NORMAL = normalize(mat3(VIEW_MATRIX) * (mat3(MODEL_MATRIX) * n));
	ALBEDO *= mix(1.0, 0.66, rain_wet.x);
	ROUGHNESS *= mix(1.0, 0.75, rain_wet.x);
	}      // FIRST_PASS
}
