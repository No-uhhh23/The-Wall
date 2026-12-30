shader_type spatial;
// The Wall: lakes, rivers, sea. Drop-in replacement for
// res://scenes/beyond/materials/water.gdshader (same shallow_color /
// deep_color uniforms). Depth-tinted colour, soft white foam where water
// meets land, painted ripple bands, and sharp toon sun glints.
render_mode blend_mix, cull_disabled, depth_draw_always;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;

group_uniforms surface;
uniform vec3 shallow_color : source_color = vec3(0.30, 0.68, 0.70);
uniform vec3 deep_color : source_color = vec3(0.05, 0.20, 0.34);
// Metres of water to go from shallow to deep colour.
uniform float depth_range = 6.0;
uniform float min_alpha : hint_range(0.0, 1.0) = 0.55;
uniform float max_alpha : hint_range(0.0, 1.0) = 0.96;
group_uniforms foam;
uniform vec4 foam_color : source_color = vec4(0.95, 0.98, 1.0, 1.0);
uniform float foam_width = 0.8;
group_uniforms waves;
uniform float ripple_scale = 0.15;
uniform float ripple_speed = 0.4;
uniform float ripple_normal_strength = 0.25;
uniform float ripple_band_strength = 0.08;
group_uniforms;

#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = v_world_pos.xz * ripple_scale;
	float t = TIME * ripple_speed;
	float nx = sn_noise(p + vec2(t, 0.0)) - sn_noise(p * 1.7 - vec2(0.0, t));
	float nz = sn_noise(p.yx + vec2(0.0, t)) - sn_noise(p.yx * 1.3 + vec2(t, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(nx * ripple_normal_strength, 1.0, nz * ripple_normal_strength, 0.0)).xyz);

	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 vpos = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	vpos.xyz /= vpos.w;
	float water_depth = max(-vpos.z - (-VERTEX.z), 0.0);

	float d = clamp(water_depth / depth_range, 0.0, 1.0);
	vec3 c = mix(shallow_color, deep_color, d);
	// Painted ripple bands.
	float bands = smoothstep(0.55, 0.62, sn_noise(p * 2.0 + vec2(t * 0.5, -t * 0.3)));
	c += vec3(ripple_band_strength) * bands * (1.0 - d * 0.5);
	// Shore foam, broken up by noise so it looks brushed on.
	float foam = 1.0 - smoothstep(0.0, foam_width, water_depth + (sn_noise(p * 4.0 + t) - 0.5) * foam_width);
	c = mix(c, foam_color.rgb, foam);

	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	v_paint = 0.5;
	ALBEDO = c;
	ROUGHNESS = 0.08;
	SPECULAR = 0.5;
	ALPHA = clamp(mix(min_alpha, max_alpha, max(d, fres)) + foam, 0.0, 1.0);
}
