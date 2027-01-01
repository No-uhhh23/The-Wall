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
	float trail = texture(mask_tex, (xz - mask_rect.xy) / mask_rect.zw).r;
	float patches;
	float bare;
	float wood = tp_wood(xz);
	vec3 c = tp_turf(xz, grass_color.rgb, grass_light.rgb, grass_shade.rgb, wood, patches, bare);
	bare *= wood;
	float hgt;
	float dist = distance(v_world, CAMERA_POSITION_WORLD);
	float lie = smoothstep(0.35, 0.65, sn_fbm(xz * 0.2 + 25.0));
	c = tp_detail(c, xz, dFdx(xz), dFdy(xz), mix(mix(vec3(0.115, 0.075, 0.045), vec3(0.055, 0.045, 0.040), d), vec3(0.135, 0.085, 0.050), trail), max(bare * 0.75, smoothstep(0.1, 0.7, trail)), mix(0.25, 1.0, lie) * (1.0 - d * 0.45) * mix(0.3, 1.0, wood), dist, hgt);
	float scree = max(tp_scree(xz), talus * COLOR.r);
	if (scree > 0.0) {      // grit and broken stone, turf holding on in the hollows of it
		float g = sn_fbm(xz * 1.1 + 5.0);
		scree = smoothstep(0.55, 0.85, scree * 0.95 + (g - 0.5) * 1.5) * scree;
		vec3 stone = mix(vec3(0.060, 0.056, 0.066), vec3(0.270, 0.255, 0.255), smoothstep(0.25, 0.8, sn_noise(xz * 3.1) * 0.5 + sn_noise(xz * 7.3) * 0.5));
		// Beside the town the heaps lie in the open: grit and earth between real stones (Rockfall.cover), all of one tone.
		// Those dark and pale blots turned blue in the shade and white in the sun there.
		float open = smoothstep(200.0, 262.0, abs(xz.x));
		if (open > 0.0) {
			vec2 q = xz + vec2(v_world.y * 0.35, -v_world.y * 0.8);      // no smear down the slope
			float fine = sn_noise(q * 5.3) * 0.45 + sn_noise(q * 13.0) * 0.35 + sn_noise(q * 31.0) * 0.2;
			vec3 grit = mix(vec3(0.082, 0.070, 0.053), vec3(0.205, 0.186, 0.158), smoothstep(0.2, 0.85, fine));
			grit = mix(grit, vec3(0.085, 0.095, 0.040), smoothstep(0.56, 0.78, sn_fbm(q * 0.55 + 31.0)) * 0.6);      // moss
			stone = mix(stone, grit, open);
			c = mix(c, mix(vec3(0.115, 0.098, 0.050), vec3(0.150, 0.150, 0.066), g), open * talus * smoothstep(0.02, 0.3, COLOR.r));      // no ripe grass on a heap
		}
		float h2 = hgt;
		tp_pebbles(stone, h2, xz, dFdx(xz), dFdy(xz), 1.0 - smoothstep(30.0, 70.0, dist));
		tp_pebbles(stone, h2, xz.yx * 0.45 + 13.0, dFdx(xz.yx) * 0.45, dFdy(xz.yx) * 0.45, 1.0 - smoothstep(50.0, 110.0, dist));
		stone *= mix(vec3(1.0), vec3(0.80, 0.66, 0.44), smoothstep(-236.0, -256.0, xz.y) * (1.0 - smoothstep(50.0, 90.0, abs(xz.x))));      // in the maw's shade the sky alone made it blue
		c = mix(c, stone, scree);
		hgt = mix(hgt, h2, scree);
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
