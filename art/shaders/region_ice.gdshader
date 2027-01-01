shader_type spatial;
// The Wall: old ice of the tundra at the rim (rim_regions.gd): towers, walls and arches of it, broken along flat faces.
// Made after ice_fall.gdshader, but packed in level years instead of running down.
// Opaque, but it looks deep: blue in the thick parts and the creases, light
// carried through the thin columns, milky where air was caught, white frost
// and snow on whatever faces up. COLOR.r = openness.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 clear_ice : source_color = vec3(0.46, 0.66, 0.75);
uniform vec3 deep_ice : source_color = vec3(0.03, 0.20, 0.36);
uniform vec3 milk : source_color = vec3(0.80, 0.90, 0.96);
uniform sampler2D land_height : filter_linear, repeat_disable;   // BeyondRim.height_map
uniform vec2 land_from = vec2(0.0);
uniform vec2 land_size = vec2(1.0);
uniform float foot = 2.6;               // metres of drifted snow round it
uniform float glow : hint_range(0.0, 1.0) = 0.05;

varying vec3 v_w;
varying vec3 v_n;
varying vec3 v_o;
varying float v_up;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_o = VERTEX * length(MODEL_MATRIX[0].xyz);
	v_up = v_w.y - textureLod(land_height, (v_w.xz - land_from + 4.0) / land_size, 0.0).r;
}

float tri(vec3 p, vec3 w) {
	return sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
}

// Fractures: long and straight, in a few directions, each opening somewhere, widest in its middle, gone again further on;
// where two directions meet one seems to branch off the other. p in metres on the face.
float cracks(vec2 p, float wide, float seed) {
	float px = length(fwidth(p));
	float line = 0.0;
	for (int k = 0; k < 6; k++) {
		float a = 0.35 + float(k) * 1.13 + seed;
		vec2 way = vec2(cos(a), sin(a));
		float every = 3.4 + 1.3 * float(k);
		float t = dot(p, way) / every + seed * 7.0;
		float i = floor(t);
		float r = sn_hash(vec2(i, float(k) + seed * 31.0));
		float off = abs(t - i - 0.2 - 0.6 * r) * every;
		float along = dot(p, vec2(-way.y, way.x));
		float open = smoothstep(0.56, 0.78, sn_noise(vec2(along * 0.16 + r * 50.0, i * 7.3 + float(k))));
		float half_wide = wide * open;
		line = max(line, (1.0 - smoothstep(half_wide * 0.5, half_wide * 0.5 + px + 0.004, off)) * open * min(1.0, half_wide / max(px, 0.001)));
	}
	return line;
}


#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	vec3 w = abs(n);
	w *= w;
	w /= w.x + w.y + w.z;
	float near = 1.0 - smoothstep(30.0, 90.0, length(VERTEX));
	// Year lies upon year, a little tilted.
	vec3 run = v_o * vec3(0.10, 0.9, 0.10);
	float broad = tri(run * 0.30 + v_o.x * 0.02, w);
	float flow = tri(run * 2.2 + 7.0, w);
	float fine = near > 0.0 ? tri(v_o * vec3(2.0, 5.0, 2.0), w) : 0.5;
	// What lies inside, sliding as you walk past it: clouds of caught air, and cracks that split it through.
	vec3 view_w = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 in_w = normalize(refract(-view_w, n * sign(dot(n, view_w)), 0.76));
	vec3 under = (v_o + in_w * 1.1) * 0.35;
	float caught = smoothstep(0.52, 0.80, tri(under * 1.3 + 31.0, w) * 0.6 + tri(under * 3.4 + 11.0, w) * 0.4);
	float split = 0.0;
	if (length(VERTEX) < 160.0) {
		vec2 face = w.x > max(w.y, w.z) ? v_o.zy : (w.y > w.z ? v_o.xz : v_o.xy);
		vec2 lean = w.x > max(w.y, w.z) ? in_w.zy : (w.y > w.z ? in_w.xz : in_w.xy);
		split = max(cracks(face, 0.07, 0.0), cracks(face + lean * 0.9, 0.05, 0.6) * 0.45);
	}
	split *= 1.0 - smoothstep(60.0, 160.0, length(VERTEX));
	float cav = COLOR.r;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

	vec3 c = mix(deep_ice, clear_ice, clamp(cav * 0.75 + (broad - 0.5) * 0.9 - 0.10, 0.0, 1.0));
	c = mix(c, milk, caught * 0.45 + smoothstep(0.62, 0.8, flow) * 0.14);
	c = mix(c, milk, split * 0.75);
	c = mix(c, milk, pow(1.0 - facing, 3.0) * 0.5);
	float frost = smoothstep(0.35, 0.75, n.y + (fine - 0.5) * 0.5 + (broad - 0.5) * 0.4);
	frost *= smoothstep(0.1, 0.5, n.y);         // clean faces stay clear
	frost = max(frost, 1.0 - smoothstep(0.0, foot, v_up + ((broad - 0.5) * 2.3 + 1.0 - n.y) * foot));
	c = mix(c, vec3(0.88, 0.92, 0.98), frost);
	ALBEDO = c;
	ROUGHNESS = mix(0.10 + 0.16 * flow, 0.85, frost);
	SPECULAR = 0.6;
	AO = mix(0.5, 1.0, cav);
	AO_LIGHT_AFFECT = 0.25;
	BACKLIGHT = clear_ice * 0.45 * (1.0 - frost);
	EMISSION = mix(deep_ice, clear_ice, cav) * glow * (1.0 - frost) * (0.4 + 0.6 * cav);

	float h = flow * 0.05 + fine * 0.05 * near;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.14 * near, det));
}      // FIRST_PASS
}
