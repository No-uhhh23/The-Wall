shader_type spatial;
// The Wall: the Wallwood's floor. Short grass and moss near the ring road,
// leaf litter and bare earth under the trees, cold and needle-brown by the
// Wall. The blades (town_grass.gdshader, forest = true) match it.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/turf_paint.gdshaderinc"
uniform sampler2D mask_tex : filter_linear, repeat_disable, hint_default_black;
uniform vec4 mask_rect;
uniform vec4 grass_color : source_color = vec4(0.36, 0.41, 0.23, 1.0);   // the town's lawn
uniform vec4 grass_light : source_color = vec4(0.54, 0.54, 0.31, 1.0);
uniform vec4 grass_shade : source_color = vec4(0.23, 0.31, 0.20, 1.0);
uniform float forest_z = -196.0;
uniform float wall_z = -300.0;
uniform sampler2D trail_tex : filter_linear, repeat_disable, hint_default_black;      // ForestFloor.trail_picture()
uniform vec4 trail_rect = vec4(0.0, 0.0, 1.0, 1.0);
uniform float talus = 0.0;      // 1: a heap of broken stone (Rockfall), COLOR.r how thick it lies
#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 xz = v_world.xz;
	float d = clamp((forest_z - xz.y) / (forest_z - wall_z), 0.0, 1.0);
	// The trail is trodden into this ground: `into` is how far inside its edge we are, and that edge is bitten out by
	// feet on one side and crept over by turf on the other, at every size from a stride to a blade.
	vec2 trail_at = texture(trail_tex, (xz - trail_rect.xy) / trail_rect.zw).rg;
	float into = -3.0;
	float dist = distance(v_world, CAMERA_POSITION_WORLD);
	if (trail_at.r > 0.02) {
		into = (trail_at.r - 0.5) * 6.0 + (sn_fbm(xz * 0.42) - 0.5) * 1.3 + (sn_noise(xz * 1.35 + 80.0) - 0.5) * 0.75 + (sn_noise(xz * 4.7 + 9.0) - 0.5) * 0.34;
	}
	float verge = smoothstep(-1.25, 0.1, into);      // worn thin beside it: soil between the tufts
	float foot = tp_foot(xz);
	float patches;
	float bare;
	float wood = tp_wood(xz);
	vec3 c = tp_turf(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, wood, patches, bare);
	bare *= wood;
	float hgt;
	float lie = smoothstep(0.35, 0.65, sn_fbm(xz * 0.2 + 25.0));
	c = tp_detail(c, xz, dFdx(xz), dFdy(xz), mix(mix(vec3(0.115, 0.075, 0.045), vec3(0.055, 0.045, 0.040), d), vec3(0.135, 0.085, 0.050), verge), max(max(bare * 0.75, verge * 0.62), foot * 0.85), mix(0.25, 1.0, lie) * (1.0 - d * 0.45) * mix(0.3, 1.0, wood), dist, hgt);
	float scree = max(tp_scree(xz), talus * COLOR.r);
	if (scree > 0.0) {      // grit and broken stone, turf holding on in the hollows of it
		float g = sn_fbm(xz * 1.1 + 5.0);
		scree = smoothstep(0.55, 0.85, scree * 0.95 + (g - 0.5) * 1.5) * scree;
		// Grit and earth between real stones, all of one tone: dark and pale blots turned blue in the shade and white in the sun.
		vec3 stone;
		{
			vec2 q = xz + vec2(v_world.y * 0.35, -v_world.y * 0.8);      // no smear down the slope
			float fine = sn_noise(q * 5.3) * 0.45 + sn_noise(q * 13.0) * 0.35 + sn_noise(q * 31.0) * 0.2;
			vec3 grit = mix(vec3(0.082, 0.070, 0.053), vec3(0.205, 0.186, 0.158), smoothstep(0.2, 0.85, fine));
			grit = mix(grit, vec3(0.085, 0.095, 0.040), smoothstep(0.56, 0.78, sn_fbm(q * 0.55 + 31.0)) * 0.6);      // moss
			stone = grit;
			float open = smoothstep(200.0, 262.0, abs(xz.x));
			c = mix(c, mix(vec3(0.115, 0.098, 0.050), vec3(0.150, 0.150, 0.066), g), open * talus * smoothstep(0.02, 0.3, COLOR.r));      // no ripe grass on a heap
		}
		float h2 = hgt;
		tp_pebbles(stone, h2, xz, dFdx(xz), dFdy(xz), 1.0 - smoothstep(30.0, 70.0, dist));
		tp_pebbles(stone, h2, xz.yx * 0.45 + 13.0, dFdx(xz.yx) * 0.45, dFdy(xz.yx) * 0.45, 1.0 - smoothstep(50.0, 110.0, dist));
		stone *= mix(vec3(1.0), vec3(0.80, 0.66, 0.44), smoothstep(-236.0, -256.0, xz.y) * (1.0 - smoothstep(50.0, 90.0, abs(xz.x))));      // in the maw's shade the sky alone made it blue
		c = mix(c, stone, scree);
		hgt = mix(hgt, h2, scree);
	}
	if (max(foot, verge) > 0.05 && dist < 45.0) {      // grit washed against the rocks and kicked off the trail
		float where = max(foot, verge * (1.0 - smoothstep(0.1, 0.5, into)) * 0.7);
		tp_grit(c, hgt, xz, dFdx(xz), dFdy(xz), where, 1.0 - smoothstep(22.0, 45.0, dist));
	}
	if (into > -0.3) {
		float crumb = tp_crumb(xz);
		float off = (trail_at.g - 0.5) * 8.0 + (sn_noise(xz * 0.31 + 17.0) - 0.5) * 0.8;
		float rut = (1.0 - smoothstep(0.08, 0.42, abs(abs(off) - 0.55))) * smoothstep(0.3, 0.6, sn_noise(xz * 0.4 + 5.0));
		float crown = (1.0 - smoothstep(0.12, 0.42, abs(off))) * smoothstep(0.50, 0.66, sn_fbm(xz * 0.45 + 17.0) * 0.6 + sn_noise(xz * 1.9 + 31.0) * 0.4);
		float w = into + (hgt - 0.5) * 0.26 + (crumb - 0.5) * 0.10;      // blades lie over the edge, crumbs spill from it
		float dirt = smoothstep(-0.10, 0.14, w) * (1.0 - crown * smoothstep(0.25, 0.6, hgt + 0.15));
		if (dirt > 0.0) {
			float near_d = 1.0 - smoothstep(10.0, 30.0, dist);
			vec3 dc = mix(vec3(0.190, 0.137, 0.084), vec3(0.088, 0.064, 0.043), clamp(d * 0.75 + (sn_fbm(xz * 0.35) - 0.5) * 0.9, 0.0, 1.0));
			dc *= mix(0.74, 1.22, smoothstep(0.3, 0.7, sn_fbm(xz * 0.8 + 31.0))) * (1.0 - rut * 0.34);
			dc *= mix(1.0, 0.62 + 0.76 * crumb, near_d);
			float dh = 0.35 + crumb * 0.3 * near_d - rut * 0.35;
			tp_grit(dc, dh, xz, dFdx(xz), dFdy(xz), 0.30 + 0.45 * smoothstep(0.35, 0.9, abs(off)), 1.0 - smoothstep(22.0, 45.0, dist));
			tp_fallen(dc, dh, xz, dFdx(xz), dFdy(xz), 0.10, 1.0 - smoothstep(24.0, 60.0, dist));
			c = mix(c, dc, dirt);
			hgt = mix(hgt, dh, dirt);
		}
	}
	// Before the great maw the ground goes down into its dark, bit by bit.
	float gloom = smoothstep(-222.0, -286.0, xz.y + 6.0 * sn_noise(xz * 0.09)) * (1.0 - smoothstep(48.0, 110.0, abs(xz.x)));
	c *= mix(vec3(1.0), vec3(0.34, 0.31, 0.26), gloom);
	v_paint = sn_noise(xz * 0.4);
	ALBEDO = c;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	float fade = 1.0 - smoothstep(8.0, 26.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.016 * fade, det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
