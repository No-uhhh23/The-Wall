shader_type spatial;
// The Wall: ground and rock faces. Drop-in replacement for
// res://scenes/beyond/materials/terrain.gdshader (same vertex-colour input,
// same mottle_strength / band_strength uniforms), with the soft toon light,
// a grass tint on flat ground, rock strata on steep faces, and snow above
// snow_height. Large painted-looking patches instead of fine texture, which
// is what reads at distance in BotW.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

group_uniforms surface;
// When the mesh has no vertex colours, ground_color and rock_color are used.
uniform bool use_vertex_color = true;
uniform vec4 ground_color : source_color = vec4(0.46, 0.56, 0.27, 1.0);
uniform vec4 rock_color : source_color = vec4(0.47, 0.42, 0.37, 1.0);
// Lighter grass tips on flat ground, blended in big soft patches.
uniform vec4 grass_highlight : source_color = vec4(0.70, 0.74, 0.34, 1.0);
uniform float grass_highlight_amount : hint_range(0.0, 1.0) = 0.35;
// Slope where ground turns to rock (world normal Y).
uniform float rock_slope_start : hint_range(0.0, 1.0) = 0.62;
uniform float rock_slope_end : hint_range(0.0, 1.0) = 0.78;
uniform float mottle_strength : hint_range(0.0, 1.0) = 0.12;
uniform float band_strength : hint_range(0.0, 1.0) = 0.12;
uniform float patch_scale = 0.02;
group_uniforms snow;
uniform vec4 snow_color : source_color = vec4(0.92, 0.95, 1.0, 1.0);
uniform float snow_height = 100000.0;
uniform float snow_blend = 40.0;
group_uniforms;

#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float up = v_world_normal.y;
	float rockiness = 1.0 - smoothstep(rock_slope_start, rock_slope_end, up);
	vec3 c;
	if (use_vertex_color) {
		c = COLOR.rgb;
	} else {
		c = mix(ground_color.rgb, rock_color.rgb, rockiness);
	}
	// Big soft patches of lighter grass on flat ground.
	float patches = smoothstep(0.45, 0.7, sn_fbm(v_world_pos.xz * patch_scale));
	c = mix(c, c * (grass_highlight.rgb / max(ground_color.rgb, vec3(0.05))), patches * grass_highlight_amount * (1.0 - rockiness));
	// Painterly mottling.
	float m = sn_noise(v_world_pos.xz * 0.08) * 0.6 + sn_noise(v_world_pos.xz * 0.6) * 0.4;
	c *= 1.0 + (m - 0.5) * 2.0 * mottle_strength;
	// Strata on steep faces.
	float band = sn_noise(vec2(v_world_pos.y * 0.35, (v_world_pos.x + v_world_pos.z) * 0.02));
	c *= 1.0 + (band - 0.5) * 2.0 * band_strength * rockiness;
	// Snow on top, thinning on steep faces.
	float s = smoothstep(snow_height - snow_blend, snow_height + snow_blend, v_world_pos.y + (m - 0.5) * snow_blend);
	s *= smoothstep(0.35, 0.65, up + 0.15);
	c = mix(c, snow_color.rgb, s);

	v_paint = m;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
