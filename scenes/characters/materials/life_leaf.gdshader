// A single leaf on a quad, for the Bloomcloak collar and head sprouts.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 color : source_color = vec3(0.3, 0.6, 0.15);
uniform vec3 tip : source_color = vec3(0.65, 0.8, 0.2);
uniform float sway = 1.0;

#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	VERTEX.z += sin(TIME * 2.0 + VERTEX.x * 10.0 + NODE_POSITION_WORLD.x * 3.0) * 0.012 * UV.y * sway;
}

void fragment() {
	v_paint = 0.5;
	vec2 q = vec2(UV.x - 0.5, UV.y);
	float w = 0.48 * pow(sin(3.14159 * clamp(q.y, 0.0, 1.0)), 0.75) * (1.0 - 0.3 * q.y);
	if (abs(q.x) > w) {
		discard;
	}
	float midrib = 1.0 - smoothstep(0.0, 0.03, abs(q.x));
	vec3 col = mix(color, tip, q.y);
	ALBEDO = mix(col, col * 1.5, midrib * 0.6);
	ROUGHNESS = 0.45;
}
