shader_type spatial;
// Kicked-up dust, smoke and spores: a soft lump that faces the camera, lit by
// the sun like everything else, that swells, thins and frays as it ages.
// For CPUParticles3D (INSTANCE_CUSTOM.y is the particle's age, 0 to 1). See MobFx.dust.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 tint : source_color = vec4(0.7, 0.66, 0.58, 1.0);
uniform float thickness : hint_range(0.0, 1.0) = 0.7;
uniform float floor_y = -100000.0;      // thins out where it meets the ground
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
varying flat vec2 v_side;     // where the sprite's own right and up point on screen
varying flat vec2 v_up;
varying flat vec3 v_own;      // two random numbers and its age

void vertex() {
	float n = float(INSTANCE_ID);
	v_own = vec3(fract(sin(n * 12.9898) * 43758.5), fract(sin(n * 78.233) * 12543.7), INSTANCE_CUSTOM.y);
	float a = (v_own.x - 0.5) * 6.28318 + (v_own.y - 0.5) * 1.6 * v_own.z;
	v_side = vec2(cos(a), sin(a));
	v_up = vec2(-sin(a), cos(a));
	VERTEX.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * VERTEX.xy;
	float size = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * size, INV_VIEW_MATRIX[1] * size, INV_VIEW_MATRIX[2] * size, MODEL_MATRIX[3]);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float n = sn_fbm(UV * 2.6 + v_own.xy * 40.0);
	float d = length(p) + (n - 0.5) * 0.9;
	float age = v_own.z;
	ALBEDO = tint.rgb * (0.82 + 0.36 * n);
	EMISSION = glow.rgb;
	// round like a ball of wool, so sun and shade fall on it
	NORMAL = normalize(vec3(v_side * p.x - v_up * p.y, sqrt(max(1.05 - dot(p, p), 0.05))) + (n - 0.5) * 0.8);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float near = smoothstep(0.4, 2.2, length(VERTEX));
	float low = smoothstep(floor_y - 0.05, floor_y + 0.4, (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).y);
	ALPHA = low * (1.0 - smoothstep(0.25 + 0.35 * age, 0.98, d)) * thickness * near * smoothstep(0.0, 0.08, age) * pow(1.0 - age, 1.3);
}

void light() {
	float wrap = clamp(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * wrap * 0.5 / PI * (LIGHT_IS_DIRECTIONAL ? 1.6 : 1.0);
}
