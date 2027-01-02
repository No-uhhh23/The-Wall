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
#include "res://art/shaders/include/turf_life.gdshaderinc"

uniform float open_land = 0.0;      // as in town_ground.gdshader
uniform sampler2D mask_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 mask_rect = vec4(-272.0, -200.0, 544.0, 240.0);
uniform vec4 grass_color : source_color = vec4(0.36, 0.41, 0.23, 1.0);
uniform vec4 grass_light : source_color = vec4(0.54, 0.54, 0.31, 1.0);
uniform vec4 grass_shade : source_color = vec4(0.23, 0.31, 0.20, 1.0);
uniform bool forest = false;      // the Wallwood's floor instead of the town lawn
uniform float forest_z = -196.0;
uniform float wall_z = -300.0;
uniform float far_share = 0.2;
// Where the paving stones lie (Cobbles.joints): blades stand in the gaps between them, never in a stone.
uniform bool stones = false;
uniform sampler2D joint_tex : filter_nearest, repeat_disable;   // small stones, then big: way to the nearest gap, way to the stone's middle
uniform sampler2D band_tex : filter_nearest, repeat_disable;
uniform vec2 thin = vec2(12.0, 25.0);
uniform vec2 edge = vec2(50.0, 76.0);

#define TOON_NO_RIM   // it would turn the whole field pale at a low angle
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_col;
varying vec3 v_up;
varying float v_t;
varying float v_s;
varying float v_far;

// The paving stone over this spot, as cobbles.gdshader has it: true if it lies there, and then `joint` is the nearest gap.
bool under_stone(vec2 xz, vec4 m, out vec2 joint) {
	vec2 cell = xz - mask_rect.xy;
	joint = xz;
	if (texelFetch(band_tex, ivec2(floor(cell)), 0).r > 0.5) {      // stones fitted singly between small and big: no blades
		joint = vec2(1e6);
		return max(m.g, m.b) > 0.15;
	}
	vec2 at = (floor(fract((cell - 0.5) / 8.0) * 160.0) + 0.5) / 160.0;
	vec2 on = floor((cell - 0.5) / 8.0) * 8.0 + at * 8.0 + 0.5 + mask_rect.xy;
	vec4 j = textureLod(joint_tex, vec2(at.x * 0.5 + (m.b > m.g + 0.098 ? 0.5 : 0.0), at.y), 0.0);
	vec2 c = on + j.zw;
	vec4 there = textureLod(mask_tex, (c - mask_rect.xy) / mask_rect.zw, 0.0);
	float paint = max(there.g, there.b);
	float h = fract(sin(mod(dot(floor(c * 20.0 + 0.5), vec2(127.1, 311.7)), 6283.0)) * 4375.5453);
	joint = on + j.xy;
	return paint + (sn_fbm(c * 0.5) - 0.5) * 0.5 + (h - 0.5) * 0.25 > 0.47;
}

void vertex() {
	float size = length(MODEL_MATRIX[0].xyz);      // a patch may stand taller than it is wide (reach.gd): its blades stay thin
	vec3 root = (MODEL_MATRIX * vec4(CUSTOM0.x, 0.0, CUSTOM0.y, 1.0)).xyz;
	float d = plant_viewer.w > 0.5 ? distance(root, plant_viewer.xyz) : 30.0;
	float away = smoothstep(thin.x, thin.y, d);
	float keep = clamp((mix(1.0, far_share, away) - UV.x) * 14.0 + 1.0, 0.0, 1.0);
	keep *= 1.0 - smoothstep(edge.x, edge.y, d);
	vec2 xz = root.xz;
	vec3 slip = vec3(0.0);      // the way to the gap it stands in
	if (keep > 0.0) {
		vec4 m = textureLod(mask_tex, (xz - mask_rect.xy) / mask_rect.zw, 0.0);
		float paved = forest ? m.r : max(max(m.r, m.g), max(m.b, m.a));   // (the forest's mask is one channel)
		float clear = 1.0 - smoothstep(0.2, 0.42, paved + (fract(CUSTOM0.w * 7.31) - 0.5) * 0.2);
		if (!forest && m.r > 0.08 && m.r < 0.92 && max(m.g, max(m.b, m.a)) < 0.2) {      // a lane's edge: as town_ground.gdshader has it
			float edge_n = sn_fbm(xz * 0.35) * 0.7 + sn_noise(xz * 2.2) * 0.3;
			float into = m.r - 0.5 + (edge_n - 0.5) * 0.315 + (sn_noise(xz * 1.15 + 80.0) - 0.5) * 0.66 + (sn_noise(xz * 4.7 + 9.0) - 0.5) * 0.20;
			into += open_land * ((sn_noise(xz * 2.3 + 51.0) - 0.5) * 0.50 + (sn_noise(xz * 9.0 + 17.0) - 0.5) * 0.34);
			clear = (1.0 - smoothstep(-0.10, 0.10, into + (fract(CUSTOM0.w * 7.31) - 0.42) * 0.46)) * mix(1.0, 0.55, smoothstep(-0.25, 0.15, into));      // thinner and lower, tufts of it well into the lane
		}
		// Short tufts push up between the paving stones, in patches of a street where few people tread.
		float stone_bed = max(m.g, m.b);
		if (!forest && stone_bed > 0.10) {
			vec2 joint;
			if (!stones) {
				keep *= clear;
			} else if (under_stone(xz, m, joint)) {
				float quiet = 0.34 * smoothstep(0.5, 0.75, sn_fbm(xz * 0.45 + 11.0)) + 0.5 * (1.0 - smoothstep(0.15, 0.6, stone_bed));
				keep *= step(fract(CUSTOM0.w * 13.7), quiet) * step(m.r, 0.3) * step(joint.x, 1e5) * 0.42;
				vec2 to = joint - xz;
				xz = joint;
				slip = vec3(to.x, -0.015, to.y);
			} else {
				keep *= max(clear, 0.5 * (1.0 - smoothstep(0.35, 0.75, stone_bed)));
			}
		} else {
			keep *= clear;
		}
	}
	VERTEX += slip;
	root += slip;
	v_t = UV.y;
	v_s = UV2.x;
	v_far = away;
	v_up = normalize(MODEL_MATRIX[1].xyz);
	if (keep <= 0.001) {
		VERTEX = root;
		v_col = vec3(0.0);
	} else {
		float patches;
		float shade;
		vec3 c;
		float wood = tp_wood(xz);
		c = tp_turf(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, wood, patches, shade) * (1.0 + 0.15 * wood);
		float mown = tp_mown(xz);
		c = tp_lawn_hue(c, xz, mown);
		patches = mix(patches, 0.3, mown);
		// in the wood: tussocks with bare leaf litter between them
		keep *= mix(1.0, smoothstep(0.30, 0.55, sn_noise(xz * 0.75 + 4.0) + patches * 0.35 - shade * 0.5 + fract(CUSTOM0.w * 5.3) * 0.2), wood);
		Blade b = tl_blade(xz, VERTEX - root, NORMAL, UV.y, patches * (1.0 - wood) * (1.0 - away));
		v_col = tp_blade_hue(c, b.tone) * b.light;
		// Long and loose in the pale patches, short in the hollows.
		float deep = smoothstep(0.30, 0.72, sn_noise(xz * 0.13 + 23.0));      // mown short here, let stand there
		float tall = keep * mix(0.7, 1.3, patches) * mix(1.0, 0.75, shade) * mix(mix(0.58, 1.5, deep), 0.34, mown);      // a manor's lawn: short all over
		tall *= tp_drift(xz).w;
		v_col *= mix(mix(vec3(1.10, 1.05, 0.90), vec3(0.86, 0.96, 0.92), deep), vec3(1.0), mown);
		VERTEX = root + b.rel * tall + b.side * CUSTOM0.z * size * b.width * mix(1.3, 3.0, away) * sqrt(keep);
		VERTEX = plant_move(VERTEX, root, size, CUSTOM0.w, 0.0, UV.y * 0.5);
	}
}

void fragment() {
	v_paint = sn_noise(vec2(v_col.r, v_col.g) * 40.0);
	// Dark at the foot, where the lawn shades itself; one half of the blade
	// catches the light, the other falls away.
	ALBEDO = clamp(v_col * mix(mix(0.42, 0.85, v_far), mix(1.5, 1.15, v_far), v_t) * (1.0 + 0.14 * smoothstep(-0.12, 0.12, v_s) - 0.07), 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(v_up, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
