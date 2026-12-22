shader_type spatial;
// A spell on the ground: the ring that runs out from it, and what it leaves
// inside for a moment. The mesh follows the ground (SpellArt.ground); UV is the
// disc, -1 to 1.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform int kind = 5;
uniform vec4 tint : source_color = vec4(1.0, 0.8, 0.4, 1.0);
uniform float front = 0.5;       // how far the ring has run, 0 to 1
uniform float fade = 1.0;
uniform float stay = 0.6;        // how strong the inside is
uniform float size = 4.0;        // radius in metres
uniform float ring_on = 1.0;

void fragment() {
	vec2 p = UV;
	float r = length(p);
	float ang = atan(p.y, p.x);
	vec2 w = p * size;
	float n = sn_fbm(w * 1.3 + 7.0);
	float fine = sn_noise(w * 5.0);
	float rag = kind == 1 || kind >= 4 ? 0.035 : 0.13;
	float e = r + (n - 0.5) * rag * 2.0 - front * 0.94;       // < 0 behind the front
	float inside = 1.0 - smoothstep(-0.015, 0.015, e);
	float width = 0.5 / size;
	float band = inside * smoothstep(-width * (kind == 3 ? 1.8 : 1.0), 0.0, e) * ring_on;
	float cover = inside * stay * (1.0 - smoothstep(0.8, 1.0, r));
	vec3 c;
	float a;
	if (kind == 0) {
		float vein = fx_line(sn_fbm(w * 1.1 + 3.0) - 0.5, 0.05) * (0.6 + 0.4 * sin(TIME * 5.0 + n * 20.0));
		a = clamp(cover * 0.55 * smoothstep(0.25, 0.6, n) + band * 0.9, 0.0, 1.0);
		c = fx_lit(vec3(0.035, 0.025, 0.022)) * a + fx_heat(0.62) * vein * cover * 1.2 + fx_heat(0.35 + 0.65 * band * (0.5 + fine * 0.7)) * band;
	} else if (kind == 1) {
		float rip = sin(r * size * 7.0 - TIME * 7.0 + n * 3.0);
		float foam = smoothstep(0.55, 1.0, rip) * smoothstep(0.35, 0.7, fine);
		a = clamp(cover * (0.42 + foam * 0.4) + band * 0.85, 0.0, 1.0);
		c = fx_lit(mix(vec3(0.03, 0.30, 0.50), vec3(0.75, 0.95, 1.0), clamp(foam + band * (0.4 + fine), 0.0, 1.0))) * a + vec3(0.02, 0.16, 0.26) * (band + foam * cover);
	} else if (kind == 2) {
		float vine = fx_line(sin(ang * 5.0 + r * size * 1.5 + n * 3.0), 0.22) + fx_line(sin(ang * 8.0 - r * size * 1.9 + n * 4.0), 0.16);
		float leaf = smoothstep(0.62, 0.72, sn_noise(w * 3.4 + 11.0)) * smoothstep(0.0, 0.5, vine + 0.3);
		float g = clamp(vine + leaf, 0.0, 1.0);
		a = clamp(cover * g * 0.85 + band * 0.75, 0.0, 1.0);
		vec3 grn = mix(vec3(0.05, 0.26, 0.04), vec3(0.38, 0.72, 0.10), leaf + fine * 0.3);
		c = fx_lit(grn) * a + vec3(0.22, 0.75, 0.08) * (band * (0.4 + fine * 0.7) + cover * g * 0.25);
	} else if (kind == 3) {
		float arms = smoothstep(0.35, 0.8, sin(ang * 9.0 + n * 9.0) * 0.5 + 0.5);
		float edge = band * smoothstep(0.25, 0.65, fine + arms * 0.4);
		a = clamp(cover * (0.55 + 0.35 * arms) + band * 0.8, 0.0, 1.0) * smoothstep(0.02, 0.25, r + 0.1);
		c = fx_lit(vec3(0.05, 0.02, 0.10)) * a + vec3(0.42, 0.10, 1.05) * edge * 0.9 + vec3(0.25, 0.05, 0.6) * fx_line(n - 0.5, 0.035) * cover;
	} else if (kind == 4) {
		float s = floor(ang * 14.0 / 6.28318);
		float off = (sn_hash(vec2(s, 3.0)) - 0.5) * 0.6;
		float crack = fx_line(fract(ang * 14.0 / 6.28318) - 0.5 + off + (n - 0.5) * 0.35, 0.035 / max(r, 0.15)) * step(sn_hash(vec2(s, 9.0)) * 0.35, r);
		a = clamp(cover * crack * 0.9 + band * 0.92, 0.0, 1.0);
		c = fx_lit(vec3(0.10, 0.075, 0.05)) * cover * crack + vec3(0.64, 0.70, 0.84) * (band * (0.5 + fine) + cover * crack * smoothstep(front - 0.5, front, r) * ring_on);
	} else {
		float tick = step(0.55, sn_hash(vec2(floor(ang * 16.0), 1.0))) * smoothstep(front - 0.28, front, r);
		a = clamp(band * 0.7 + cover * 0.12, 0.0, 1.0);
		c = tint.rgb * (band * (0.7 + fine * 0.6) + tick * inside * 0.35 * stay * ring_on + cover * 0.10);
	}
	ALBEDO = c * fade;
	ALPHA = a * fade;
}
