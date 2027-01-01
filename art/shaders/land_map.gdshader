shader_type spatial;
// The wardens' map of the land beyond, washed onto a hide: eight countries, each
// darker toward its border. UV: metres from the middle. The ink on top is drawn
// in great_rooms.gd.
render_mode cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

const vec2 SEAT[8] = {vec2(-0.90, -0.24), vec2(-0.24, -0.30), vec2(0.42, -0.26), vec2(1.02, -0.22), vec2(-0.92, 0.42), vec2(-0.26, 0.36), vec2(0.36, 0.44), vec2(1.00, 0.40)};
const vec3 WASH[8] = {vec3(0.30, 0.36, 0.14), vec3(0.62, 0.43, 0.18), vec3(0.23, 0.32, 0.27), vec3(0.55, 0.24, 0.12), vec3(0.24, 0.27, 0.36), vec3(0.56, 0.56, 0.52), vec3(0.44, 0.33, 0.42), vec3(0.32, 0.12, 0.10)};

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 p = UV;
	vec2 q = p + (vec2(sn_fbm(p * 3.1), sn_fbm(p * 3.1 + 20.0)) - 0.5) * 0.42 + (vec2(sn_noise(p * 17.0), sn_noise(p * 17.0 + 9.0)) - 0.5) * 0.035;
	float d0 = 9.0;
	float d1 = 9.0;
	int who = 0;
	for (int k = 0; k < 8; k++) {
		float d = length(q - SEAT[k]);
		if (d < d0) { d1 = d0; d0 = d; who = k; } else if (d < d1) { d1 = d; }
	}
	float border = d1 - d0;
	float coast = min(1.22 - abs(q.x), min(q.y + 0.60, 0.74 - q.y));
	vec3 hide = mix(vec3(0.60, 0.45, 0.27), vec3(0.71, 0.57, 0.37), sn_fbm(p * 2.3 + 5.0));
	hide *= 0.93 + 0.14 * sn_noise(p * 60.0);
	float land = smoothstep(0.0, 0.006, coast);
	float wash = 0.30 + 0.45 * exp(-min(border * 0.6, coast) * 14.0) + 0.16 * (sn_fbm(p * 6.0) - 0.5);
	vec3 col = mix(hide, hide * WASH[who] * 2.1, land * clamp(wash, 0.0, 1.0));
	float sea = (1.0 - land) * smoothstep(0.02, 0.0, abs(fract(-coast * 26.0) - 0.5) * 0.09) * exp(coast * 22.0);      // shore lines
	float ink = max(land * smoothstep(0.010, 0.004, border) * step(0.35, fract((p.x + p.y) * 22.0)) * 0.75, smoothstep(0.007, 0.003, abs(coast)));
	col = mix(col, vec3(0.10, 0.065, 0.04), clamp(max(ink, sea * 0.5) * 0.85, 0.0, 1.0));
	float edge = min(1.36 - abs(p.x), 0.86 - abs(p.y));
	col *= mix(0.62, 1.0, smoothstep(0.0, 0.14, edge + 0.05 * sn_noise(p * 9.0)));
	ALBEDO = col;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	if (!FRONT_FACING) NORMAL = -NORMAL;
}      // FIRST_PASS
}
