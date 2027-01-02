shader_type spatial;
// The Wall: two-sided cloth for cloaks, banners, awnings and tents.
// Same light as toon_soft, plus: back faces shade correctly, light glows
// through the fabric, an optional trim band in a second colour along one
// UV edge, and a wind flutter that grows toward the free edge.
render_mode cull_disabled, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

// Living things set this so their darkest paint never turns flat black (dark_floor).
uniform float darkest : hint_range(0.0, 0.3) = 0.0;

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(0.55, 0.1, 0.12, 1.0);
uniform vec4 inner_color : source_color = vec4(0.25, 0.05, 0.08, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec2 uv_scale = vec2(1.0);
uniform bool use_vertex_color = false;
// The skin of a wing: veins that branch from the fingers (UV.y runs out to the free edge), blotches and creases, 0..1.
uniform float veins : hint_range(0.0, 1.0) = 0.0;
group_uniforms trim;
// Trim along UV.y near 1.0 (the hem). Width 0 disables it.
uniform vec4 trim_color : source_color = vec4(0.85, 0.66, 0.3, 1.0);
uniform float trim_width : hint_range(0.0, 0.5) = 0.06;
uniform float trim_glow : hint_range(0.0, 4.0) = 0.0;
group_uniforms painterly;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.12;
uniform float paint_scale : hint_range(0.01, 20.0) = 3.0;
group_uniforms wind;
// Flutter amount in metres at the free edge (UV.y = 1).
uniform float flutter = 0.0;
uniform float flutter_speed = 2.2;
uniform float flutter_frequency = 3.0;
group_uniforms;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	if (flutter > 0.0) {
		float w = UV.y * UV.y;
		float ph = TIME * flutter_speed + VERTEX.x * flutter_frequency + VERTEX.y * 1.3;
		VERTEX += NORMAL * sin(ph) * flutter * w;
		VERTEX.x += cos(ph * 0.7) * flutter * 0.3 * w;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = (FRONT_FACING ? base_color.rgb : inner_color.rgb) * texture(albedo_texture, UV * uv_scale).rgb;
	if (use_vertex_color) {
		c *= COLOR.rgb;
	}
	if (darkest > 0.0) {
		c = dark_floor(c, darkest);
	}
	if (veins > 0.0) {
		vec2 w = UV * vec2(3.0, 9.0);
		float wander = sn_noise(w * 0.9) - 0.5;
		float off = abs(UV.x - 0.5);
		float main_ = abs(fract(UV.y * 6.0 - off * 3.4 + wander * 0.7) - 0.5);              // from the middle of the panel out to both fingers
		float side = abs(fract(UV.x * 9.0 + UV.y * 5.0 + wander * 1.9) - 0.5);
		float fine = abs(sn_noise(UV * vec2(26.0, 60.0)) - 0.5);
		vec3 thin = fwidth(vec3(main_, side, fine));      // how much of each a pixel covers: what is thinner than a pixel fades, or it breaks up into dots
		float line = max(smoothstep(0.455 - thin.x, 0.492, main_) * (1.0 - smoothstep(0.04, 0.16, thin.x)), 0.65 * smoothstep(0.45 - thin.y, 0.495, side) * (1.0 - smoothstep(0.05, 0.18, thin.y)));
		line = max(line, 0.35 * (1.0 - smoothstep(0.0, 0.05 + thin.z, fine)) * (1.0 - smoothstep(0.03, 0.12, thin.z)));
		float blotch = sn_noise(UV * vec2(5.0, 9.0) + 7.0) * 0.6 + sn_noise(UV * vec2(17.0, 34.0)) * 0.4;
		c *= mix(1.0, (0.62 + 0.72 * blotch) * (1.0 - 0.62 * line) * mix(1.0, 0.45, smoothstep(0.86, 1.0, UV.y)), veins);
		float hs = (smoothstep(0.30, 0.5, main_) * 0.006 + sn_noise(UV * vec2(5.0, 9.0) + 7.0) * 0.008 + sn_noise(UV * vec2(40.0, 12.0)) * 0.002) * veins * (1.0 - smoothstep(0.03, 0.14, thin.x));      // it stands in ridges and sags between them
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		NORMAL = normalize(abs(det) * NORMAL - sn_tilt(sign(det) * (dFdx(hs) * r1 + dFdy(hs) * r2), det));
	}
	float edge = trim_width > 0.0 ? smoothstep(1.0 - trim_width - 0.005, 1.0 - trim_width + 0.005, UV.y) : 0.0;
	c = mix(c, trim_color.rgb, edge);
	float n = sn_triplanar(v_world_pos * paint_scale, v_world_normal);
	v_paint = n;
	float k = (n - 0.5) * 2.0 * paint_strength;
	c *= 1.0 + k;
	ALBEDO = clamp(c, 0.0, 1.0);
	// Back faces already arrive with a flipped NORMAL (cull_disabled).
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = trim_color.rgb * edge * trim_glow;
}      // FIRST_PASS
}
