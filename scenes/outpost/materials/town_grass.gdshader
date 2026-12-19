shader_type spatial;
// The Wall: grass around the outpost (MultiMesh patches from
// scripts/plants/turf_mesh.gd). Every blade works out the colour the painted
// ground has at its foot (same sums as town_ground.gdshader) and lights like
// the ground, so the lawn reads as one painting with a soft edge. Blades keep
// off paths, cobbles and wet banks by reading the same mask.
// UV = rank, height along the blade. CUSTOM0 = root x, z, half width, phase.
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/turf_paint.gdshaderinc"
#include "res://art/shaders/include/plant_motion.gdshaderinc"

uniform sampler2D mask_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 mask_rect = vec4(-272.0, -200.0, 544.0, 240.0);
uniform vec4 grass_color : source_color = vec4(0.36, 0.41, 0.23, 1.0);
uniform vec4 grass_light : source_color = vec4(0.54, 0.54, 0.31, 1.0);
uniform vec4 grass_shade : source_color = vec4(0.23, 0.31, 0.20, 1.0);
uniform bool forest = false;      // the Wallwood's floor instead of the town lawn
uniform float forest_z = -196.0;
uniform float wall_z = -300.0;
uniform float far_share = 0.2;
uniform vec2 thin = vec2(12.0, 25.0);
uniform vec2 edge = vec2(50.0, 76.0);

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_col;
varying vec3 v_up;
varying float v_t;

void vertex() {
	float size = length(MODEL_MATRIX[1].xyz);
	vec3 root = (MODEL_MATRIX * vec4(CUSTOM0.x, 0.0, CUSTOM0.y, 1.0)).xyz;
	float d = plant_viewer.w > 0.5 ? distance(root, plant_viewer.xyz) : 30.0;
	float away = smoothstep(thin.x, thin.y, d);
	float keep = clamp((mix(1.0, far_share, away) - UV.x) * 14.0 + 1.0, 0.0, 1.0);
	keep *= 1.0 - smoothstep(edge.x, edge.y, d);
	vec2 xz = root.xz;
	if (keep > 0.0) {
		vec4 m = textureLod(mask_tex, (xz - mask_rect.xy) / mask_rect.zw, 0.0);
		float paved = forest ? m.r : max(max(m.r, m.g), max(m.b, m.a));   // (the forest's mask is one channel)
		float clear = 1.0 - smoothstep(0.2, 0.42, paved + (fract(CUSTOM0.w * 7.31) - 0.5) * 0.2);
		// A few short tufts push up between the paving stones.
		float gaps = step(fract(CUSTOM0.w * 13.7), 0.16 * smoothstep(0.5, 0.75, sn_fbm(xz * 0.45 + 11.0))) * step(0.42, max(m.g, m.b)) * step(m.r, 0.3) * 0.42;
		keep *= max(clear, gaps);
	}
	v_t = UV.y;
	v_up = MODEL_MATRIX[1].xyz / size;
	if (keep <= 0.001) {
		VERTEX = root;
		v_col = vec3(0.0);
	} else {
		float patches;
		float shade;
		vec3 c;
		if (forest) {
			float deep = clamp((forest_z - xz.y) / (forest_z - wall_z), 0.0, 1.0);
			c = tp_forest(xz, deep, patches, shade) * 1.15;
			// tussocks with bare leaf litter between them
			keep *= smoothstep(0.30, 0.55, sn_noise(xz * 0.75 + 4.0) + patches * 0.35 - shade * 0.5 + fract(CUSTOM0.w * 5.3) * 0.2);
		} else {
			c = tp_lawn(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, patches, shade);
		}
		v_col = c * mix(0.8, 1.22, fract(CUSTOM0.w * 3.7));
		v_col = mix(v_col, v_col * vec3(1.45, 1.2, 0.75), step(0.9, fract(CUSTOM0.w * 23.1)));   // a dry one
		// Long and loose in the pale patches, short in the hollows.
		float tall = keep * mix(0.7, 1.35, patches) * mix(1.0, 0.75, shade);
		VERTEX = root + (VERTEX - root) * tall + NORMAL * CUSTOM0.z * size * mix(1.9, 3.0, away) * sqrt(keep);
		VERTEX = plant_move(VERTEX, root, size, CUSTOM0.w, 0.0, UV.y * 0.5);
	}
}

void fragment() {
	v_paint = sn_noise(vec2(v_col.r, v_col.g) * 40.0);
	ALBEDO = clamp(v_col * mix(0.92, 1.4, v_t), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(v_up, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
