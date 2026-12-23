shader_type spatial;
// The climb's rope bridges, walkways and railings, all in one mesh per piece.
// COLOR.rgb = tint, COLOR.a = 1 wood (grain along UV.x), 0.8 bark, 0 rope (twisted
// strands round UV.x). UV2 = (how far this point may swing in metres, phase).
render_mode cull_back, depth_draw_opaque;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float gust : hint_range(0.0, 2.0) = 0.0;   // ClimbHazards raises it when the wind does

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	float w = UV2.x;
	if (w > 0.0) {
		// Mostly sideways: the boards you stand on must stay under your feet.
		float a = sin(TIME * 1.15 + UV2.y) + 0.45 * sin(TIME * 1.9 + UV2.y * 1.7 + VERTEX.x * 0.12);
		VERTEX.z += w * (0.45 + gust * 0.55) * a;
		VERTEX.y += w * 0.10 * sin(TIME * 2.3 + UV2.y + VERTEX.x * 0.35);
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	float near = 1.0 - smoothstep(0.004, 0.03, length(fwidth(UV)));
	float hgt = 0.0;
	float n = texture(noise_tex, UV * vec2(0.05, 0.31)).g;
	if (COLOR.a > 0.5) {
		float grain = texture(noise_tex, vec2(UV.x * 0.09, UV.y * 1.9)).g;
		float fine = texture(noise_tex, vec2(UV.x * 0.35, UV.y * 7.0)).g;
		float split = smoothstep(0.66, 0.74, texture(noise_tex, vec2(UV.x * 0.045 + 0.4, UV.y * 1.2)).g);
		c *= 0.72 + grain * 0.56;
		c *= 1.0 + (fine - 0.5) * 0.45 * near;
		c *= 1.0 - split * 0.55;
		// silvered by the weather in patches
		float grey = smoothstep(0.42, 0.7, n);
		c = mix(c, vec3(dot(c, vec3(0.34, 0.5, 0.16))) * vec3(1.12, 1.1, 1.05), grey * smoothstep(0.7, 1.0, COLOR.a) * 0.5);
		hgt = grain * 0.010 + fine * 0.004 - split * 0.012;
	} else {
		float strand = abs(sin((UV.x * 26.0 + UV.y * 14.0)));
		c *= 0.62 + 0.5 * mix(0.75, strand, near) + (n - 0.5) * 0.3;
		hgt = strand * 0.006;
	}
	if (near > 0.0) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2) * near, det));
	}
	v_paint = n;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
