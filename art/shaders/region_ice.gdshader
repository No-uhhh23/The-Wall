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

// Straight cracks that branch and die out: the borders of blocks, some of them never opened.
float cracks(vec2 p, float wide) {
	vec2 c = floor(p);
	vec2 f = p - c;
	float best = 9.0;
	vec2 own = vec2(0.0);
	vec2 own_c = vec2(0.0);
	for (int i = 0; i < 9; i++) {
		vec2 g = vec2(float(i % 3 - 1), float(i / 3 - 1));
		vec2 r = g + 0.15 + 0.7 * vec2(sn_hash(c + g), sn_hash(c + g + 57.0)) - f;
		float d = dot(r, r);
		if (d < best) {
			best = d;
			own = r;
			own_c = c + g;
		}
	}
	float line = 0.0;
	for (int i = 0; i < 9; i++) {
		vec2 g = vec2(float(i % 3 - 1), float(i / 3 - 1));
		vec2 r = g + 0.15 + 0.7 * vec2(sn_hash(c + g), sn_hash(c + g + 57.0)) - f;
		vec2 way = r - own;
		if (dot(way, way) < 0.0001) {
			continue;
		}
		float open = fract(sin(dot(own_c + c + g, vec2(12.9898, 78.233))) * 43758.5453);      // the same from both sides
		float far = dot(0.5 * (r + own), normalize(way));
		float along = abs(dot(0.5 * (r + own), vec2(-way.y, way.x)));
		line = max(line, (1.0 - smoothstep(0.0, wide * (0.4 + open) + fwidth(far), far)) * smoothstep(0.42, 0.55, open) * (0.45 + 0.55 * smoothstep(0.9, 0.1, along)));
	}
	return line;
}


void fragment() {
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
		split = max(cracks(face * vec2(0.19, 0.10), 0.0045), cracks((face + lean * 0.8) * vec2(0.42, 0.25) + 41.0, 0.010) * 0.5);
	}
	split *= 1.0 - smoothstep(60.0, 160.0, length(VERTEX));
	float cav = COLOR.r;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);

	vec3 c = mix(deep_ice, clear_ice, clamp(cav * 0.75 + (broad - 0.5) * 0.9 - 0.10, 0.0, 1.0));
	c = mix(c, milk, caught * 0.45 + smoothstep(0.62, 0.8, flow) * 0.14);
	c = mix(c, milk, split * 0.8);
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
}
