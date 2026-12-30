shader_type spatial;
// The Wall: small garden plants (scripts/plants/herbs.gd). Vertex colour is the
// leaf or stem; its alpha says how much of the instance's flower colour goes in.
// UV = along the leaf, how loosely this part hangs.
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#include "res://art/shaders/include/plant_motion.gdshaderinc"
#include "res://art/shaders/include/plant_wake.gdshaderinc"
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_col;
varying vec3 v_nrm;

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.2));
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 c = to_linear(COLOR.rgb);
	v_col = mix(c, c * to_linear(INSTANCE_CUSTOM.rgb) * 1.15, COLOR.a);
	v_nrm = NORMAL;
	float t = plant_wind.w;
	float g = plant_gust(foot.xz) * plant_wind.z;
	float ph = dot(VERTEX, vec3(5.1, 3.7, 4.3));
	vec3 w = vec3(plant_wind.x, 0.0, plant_wind.y);
	VERTEX += w * UV.y * (0.012 + 0.035 * g) * sin(t * 1.9 + foot.x * 0.7 + foot.z)
			+ vec3(sin(t * 3.1 + ph), sin(t * 2.6 + ph * 1.3) * 0.6, cos(t * 2.8 + ph)) * 0.006 * UV.y * (0.4 + g);
	// they give way to whoever walks through them, and spring back (what hangs or climbs stays put)
	VERTEX = wake_bend(VERTEX, foot, wake_lean(foot) * step(0.5, INSTANCE_CUSTOM.a), 3.4);
}

void fragment() {
	v_paint = fract(v_col.r * 37.0 + v_col.g * 91.0);
	ALBEDO = v_col;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_nrm, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
