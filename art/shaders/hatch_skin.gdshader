shader_type spatial;
// The Wall: the hide of what hangs in Moonfall (tools/sculpt/hatch.py, scripts/bosses/hatchling/hatch_body.gd).
// Painted by where each point lies at rest (CUSTOM0, metres) and its normal there (CUSTOM1), so nothing swims when it
// bends. COLOR.r = openness. Pale and wet over the bone, dark as the night sky where it is deep or has to work.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 pale : source_color = vec3(0.84, 0.77, 0.69);
uniform vec3 eye = vec3(0.0, 1000.0, 0.0);      // the head: what burns at the back of the hollows (both sides)
uniform vec3 deep : source_color = vec3(0.10, 0.10, 0.17);
uniform vec3 blush : source_color = vec3(0.34, 0.24, 0.32);
uniform vec3 light : source_color = vec3(0.56, 0.74, 1.0);
uniform float dark_to = -9.0;      // the hide turns dark from here ...
uniform float dark_from = -3.0;    // ... to here, along `dark_way` (rest metres): hands and tail
uniform vec3 dark_way = vec3(0.0, 1.0, 0.0);
uniform vec3 from = vec3(0.0, 6.1, -0.8);
uniform float reach = 5.0;
uniform float glow : hint_range(0.0, 2.0) = 0.3;      // what the heart sends through it, with the beat in it already
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float dead : hint_range(0.0, 1.0) = 0.0;
uniform float size = 1.0;

varying vec3 v_o;
varying vec3 v_rn;

void vertex() {
	v_o = CUSTOM0.xyz;
	v_rn = CUSTOM1.xyz;
}

float tri(vec3 p, vec3 w) {
	return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 rn = normalize(v_rn);
	vec3 w = pow(abs(rn), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 o = v_o * size;
	float cav = COLOR.r;
	float px = length(fwidth(o));
	float big = tri(o * 0.55, w);
	float mid = tri(o * 2.1 + big * 1.4, w);
	float see = smoothstep(0.16, 0.02, px);
	float pore = mix(0.5, tri(o * 13.0, w), see);
	float end = smoothstep(dark_from, dark_to, dot(v_o, dark_way) + (big - 0.5) * 1.6);
	float into = smoothstep(0.80, 0.34, cav + (mid - 0.5) * 0.16);      // drawn over the bone: pale on the ridge, night between
	vec3 c = mix(pale, blush, smoothstep(0.25, 0.85, mid * 0.6 + big * 0.4) * 0.60);
	c *= 0.80 + 0.34 * big + (pore - 0.5) * 0.22;
	c = mix(c, deep * (0.8 + 0.7 * mid), clamp(max(into * 0.92, end * 0.94), 0.0, 1.0));
	// Old bone: stained in the hollows and in long uneven streaks, worn pale where it is proud.
	float stain = smoothstep(0.42, 0.78, tri(o * vec3(1.6, 0.45, 1.6) + big * 2.0, w) * 0.7 + (1.0 - cav) * 0.45);
	c = mix(c, c * vec3(0.52, 0.41, 0.33), stain * 0.85 * (1.0 - end));
	float crack = smoothstep(0.030 + px * 0.4, 0.006, abs(tri(o * 2.6 + vec3(big) * 0.8, w) - 0.5)) * smoothstep(0.5, 0.62, mid) * see;
	c *= 1.0 - 0.6 * crack;
	// Veins: where two slow noises cross, dark under the pale hide and lit near the heart.
	float vn = abs(tri(o * 0.95 + vec3(mid) * 0.35, w) - 0.5);
	float vein = smoothstep(0.035 + px * 0.25, 0.004, vn) * mix(1.0, 0.35, end);
	c = mix(c, c * vec3(0.42, 0.47, 0.66), vein * 0.75);
	c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(0.50, 0.49, 0.50), dead * 0.8);
	ALBEDO = c;
	float wet = smoothstep(0.40, 0.66, big * 0.6 + mid * 0.4);
	ROUGHNESS = mix(0.66, 0.36, wet) + 0.12 * (pore - 0.5);
	SPECULAR = 0.55;
	AO = mix(0.10, 0.55, smoothstep(0.05, 0.7, cav));
	AO_LIGHT_AFFECT = 0.5;
	float rim = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.6);
	float near_ = exp(-distance(v_o, from) / reach);
	vec3 thru = light * near_ * glow * (0.03 + 1.15 * vein + 0.40 * rim + 0.75 * smoothstep(0.55, 0.15, cav));
	float look = exp(-pow(length(vec3(abs(v_o.x), v_o.yz) - eye) / 0.13, 2.0));
	thru += light * look * (0.9 + 1.6 * glow) * smoothstep(0.9, 0.3, cav);
	EMISSION = (thru + light * rim * 0.02 * (1.0 - end * 0.5)) * (1.0 - dead) + vec3(0.35, 0.42, 0.60) * hurt * 0.35;
	}
}
