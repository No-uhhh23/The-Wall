shader_type spatial;
// Where the land ends: the turf rolls over the brink and hangs down the rock in tongues, with torn earth and roots along
// its lower edge and scraps of it on the ledges below. Baked by tools/reach/bake_reach.gd (_brow), lies on the rock.
// UV = the land unrolled (x, z as if it went on level), UV2.x = metres down. Same painting as town_ground.gdshader.
render_mode cull_disabled, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/turf_paint.gdshaderinc"

uniform vec4 grass_color : source_color = vec4(0.36, 0.41, 0.23, 1.0);
uniform vec4 grass_light : source_color = vec4(0.54, 0.54, 0.31, 1.0);
uniform vec4 grass_shade : source_color = vec4(0.23, 0.31, 0.20, 1.0);

#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = UV;
	float down = UV2.x;
	// how much turf is left here: all of it on the brow, tongues and scraps lower down
	float ragged = (sn_noise(xz * 1.7 + 3.0) - 0.5) * 0.45 + (sn_noise(xz * 5.3) - 0.5) * 0.26 + (sn_noise(vec2(xz.x * 21.0, xz.y * 6.0)) - 0.5) * 0.16;
	float left = 0.95 - down / 3.4 + (sn_fbm(vec2(xz.x * 0.16, xz.y * 0.30) + 12.0) - 0.5) * 3.2 * smoothstep(0.1, 1.6, down) + ragged * smoothstep(0.0, 0.8, down);
	left = min(left, (6.4 - down) * 0.8);
	if (left < 0.0) {
		discard;
	}
	vec2 ddx = dFdx(xz);
	vec2 ddy = dFdy(xz);
	float dist = distance(v_world_pos, CAMERA_POSITION_WORLD);
	float patches;
	float hollow;
	float wood = tp_wood(xz);
	vec3 c = tp_turf(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, wood, patches, hollow);
	// thinner the steeper it hangs, bare in slips where it has torn
	float slip = smoothstep(0.55, 0.74, sn_fbm(xz * vec2(0.55, 0.28) + 71.0)) * smoothstep(0.25, 1.2, down);
	float worn = max(smoothstep(0.66, 0.82, sn_fbm(xz * 0.17 + 33.0)) * 0.6, max(slip, 0.35 * smoothstep(0.6, 3.0, down)));
	float hgt = 0.5;
	vec3 earth = vec3(0.56, 0.45, 0.32) * vec3(0.46, 0.50, 0.40) * 0.62;
	c = tp_detail(c, xz, ddx, ddy, earth, worn, 0.0, dist, hgt);
	c = tp_afar(c, xz, length(fwidth(xz)), dist, worn, wood);
	// the torn edge: dark earth full of roots and small stones
	float torn = 1.0 - smoothstep(0.05, 0.42, left + (sn_noise(xz * 9.0) - 0.5) * 0.2);
	if (torn > 0.0) {
		float grit = sn_fbm(xz * vec2(3.1, 4.2));
		vec3 soil = mix(vec3(0.060, 0.042, 0.028), vec3(0.150, 0.110, 0.074), grit) * (0.75 + 0.5 * sn_noise(xz * 17.0));
		float root_ = 1.0 - smoothstep(0.02, 0.07, abs(sn_noise(vec2(xz.x * 7.0, xz.y * 1.6)) - 0.5));
		soil = mix(soil, vec3(0.19, 0.145, 0.095), root_ * 0.45 * (1.0 - smoothstep(12.0, 40.0, dist)));
		float stone = smoothstep(0.70, 0.78, sn_noise(xz * 3.7 + 50.0));
		soil = mix(soil, vec3(0.115, 0.105, 0.095) * (0.6 + 0.8 * grit), stone * 0.8);
		c = mix(c, soil, torn);
		hgt = mix(hgt, grit + stone * 0.4, torn);
	}
	c *= mix(1.0, 0.72, smoothstep(0.25, 0.0, left));      // its own thickness, in shade
	v_paint = sn_noise(xz * 0.12);
	ALBEDO = clamp(c, 0.0, 1.0);
	if (!FRONT_FACING) {
		ALBEDO = vec3(0.05, 0.036, 0.024);
	}
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.03 * (1.0 - smoothstep(10.0, 40.0, length(VERTEX))), det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
