shader_type spatial;
// The Wall: cut stone blocks (scripts/outpost/town/masonry.gd). UV.x is 1 on a
// face and 0 on an arris, UV2.x the block's number.
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 stone_a : source_color = vec4(0.66, 0.63, 0.57, 1.0);
uniform vec4 stone_b : source_color = vec4(0.52, 0.53, 0.55, 1.0);
uniform vec4 moss_color : source_color = vec4(0.36, 0.45, 0.24, 1.0);
uniform float moss = 0.35;
// the dressed face every cut stone in the game shares (tools/sculpt/stonework.py)
uniform sampler2D face_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform sampler2D face_paint : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform float wet_y = -100.0;     // local height of the water: dark and green below it
uniform float wet_r = 5.8;        // ... as far out as the basin reaches
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_o;
varying vec3 v_n;
varying flat vec3 v_h;

void vertex() {
	v_h = fract(sin(vec3(UV2.x * 12.9 + 1.3, UV2.x * 39.3 + 4.1, UV2.x * 73.1 + 2.7)) * 4375.85);
	v_o = VERTEX;
	v_n = NORMAL;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 an = abs(v_n);
	vec2 q = an.y > 0.6 ? v_o.xz : vec2(abs(v_o.x) > abs(v_o.z) ? v_o.z : v_o.x, v_o.y);
	float n1 = sn_noise(q * 3.0 + v_h.xy * 40.0);
	float n2 = sn_noise(q * 13.0 + v_h.yz * 40.0);
	float n3 = sn_noise(q * 47.0);
	vec3 c = mix(stone_a.rgb, stone_b.rgb, smoothstep(0.35, 0.75, v_h.x));
	c = mix(c, c * vec3(1.1, 0.97, 0.82), step(0.75, v_h.y));
	c *= (0.74 + 0.34 * v_h.z) * (0.8 + 0.22 * n1 + 0.16 * n2 + 0.1 * n3);
	// dents, pores and flakes, another piece of the sheet on every block
	vec2 sheet_at = q + v_h.xy * 9.0;
	vec4 cut = texture(face_relief, sheet_at);
	vec4 mark = texture(face_paint, sheet_at);
	c *= (0.80 + 0.40 * mark.b) * (1.0 + (mark.g - 0.5) * 0.7) * (0.4 + 0.6 * cut.a);
	// veins and a chip here and there
	float vein = abs(sn_noise(q * 2.2 + v_h.zx * 30.0) - 0.5);
	c *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.025, vein)) * step(0.5, v_h.y);
	// arrises are knocked pale; the joint behind them is dark
	float e = UV.x + (n2 - 0.5) * 0.3;
	c *= mix(0.42, 1.0, smoothstep(0.0, 0.34, e));
	c *= 1.0 + 0.22 * smoothstep(0.3, 0.6, e) * (1.0 - smoothstep(0.75, 1.0, e));
	float up = smoothstep(0.3, 0.9, v_n.y);
	float big = sn_fbm(v_o.xz * 0.7 + v_o.y * 0.5 + 3.0);
	float m = smoothstep(0.62, 0.86, big + moss * 0.5 + up * 0.08 - UV.x * 0.3 + (n1 - 0.5) * 0.3 + (n3 - 0.5) * 0.16);
	c = mix(c, moss_color.rgb * (0.6 + 0.5 * n3), m * 0.85);
	// lime and algae at the water line, dark wet stone under it
	float line = wet_y + (n1 - 0.5) * 0.07;
	float under = (1.0 - smoothstep(line - 0.02, line + 0.05, v_o.y)) * (1.0 - step(wet_r, length(v_o.xz)));
	c = mix(c, c * vec3(0.42, 0.55, 0.5), under);
	c = mix(c, vec3(0.16, 0.24, 0.12) * (0.6 + 0.7 * n2), under * 0.35 * smoothstep(0.4, 0.7, big));
	v_paint = n1;
	ALBEDO = c;
	float hgt = cut.b * 1.6 + n2 * 0.3;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	float fade = 1.0 - smoothstep(5.0, 18.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.016 * fade, det));
	ROUGHNESS = mix(0.95, 0.4, under);
	SPECULAR = 0.0;
}      // FIRST_PASS
}
