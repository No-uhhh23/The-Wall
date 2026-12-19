shader_type spatial;
// The Wall: separate paving stones (scripts/outpost/town/cobbles.gd). The
// vertex stage stands each stone on the land and drops those outside the
// painted street; the fragment stage gives each its own colour, wear and moss.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D mask_tex : filter_linear, repeat_disable;
uniform sampler2D height_tex : filter_linear, repeat_disable;
uniform vec4 mask_rect;
uniform bool is_flag = false;
uniform float range_end = 44.0;
// The Heart Tree's roots under and over the paving (heart_roots.gd): r how far
// stones are lifted (0.22 m at 1), g stones that are gone, b metres to the root.
uniform sampler2D root_map : filter_linear, repeat_disable;
uniform vec4 root_rect = vec4(0.0);   // corner, size
uniform float z_end = 40.95;      // the Lookout's edge, past the last mask row
uniform vec4 joint_color : source_color = vec4(0.25, 0.22, 0.17, 1.0);
uniform vec4 moss_color : source_color = vec4(0.26, 0.33, 0.17, 1.0);

#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying flat vec4 v_h;      // four random numbers of this stone
varying float v_rise;       // 0 at the foot, 1 on the crown
varying flat float v_edge;  // 1 in the middle of the street, 0 at its rim

vec4 h4(vec2 p) {
	vec4 q = vec4(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)), dot(p, vec2(419.2, 371.9)), dot(p, vec2(83.7, 157.3)));
	return fract(sin(mod(q, 6283.0)) * 4375.5453);
}

// Who owns a spot: above 0 the big plaza stones, below 0 the small street
// stones. Both kinds read the same line, so they can never lie in each other.
float share(vec2 p) {
	return textureLod(mask_tex, (p - mask_rect.xy) / mask_rect.zw, 0.0).r * 2.0 - 1.0;   // Cobbles._owner_mask
}

// Metres to that line at p (above 0 on our side) and the way to our side.
vec3 to_line(vec2 p) {
	const float REACH = 0.3;
	float f = share(p);
	vec2 g = vec2(share(p + vec2(REACH, 0.0)) - share(p - vec2(REACH, 0.0)), share(p + vec2(0.0, REACH)) - share(p - vec2(0.0, REACH))) / (2.0 * REACH);
	float side = is_flag ? 1.0 : -1.0;
	float steep = length(g);
	if (steep < 0.14) {
		return vec3(side * f > 0.0 ? 9.0 : -9.0, 0.0, 0.0);   // no clear line here: whole stones only
	}
	return vec3(side * f, side * g) / steep;
}

float root_lift(vec2 p) {
	return textureLod(root_map, (p - root_rect.xy) / root_rect.zw, 0.0).r * 0.22;
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec2 c = at.xz + UV2;
	vec4 h = h4(floor(c * 20.0 + 0.5));
	vec4 m = textureLod(mask_tex, (c - mask_rect.xy) / mask_rect.zw, 0.0);
	float own = is_flag ? m.b : m.g;
	float other = is_flag ? m.g : m.b;
	float size = is_flag ? 0.3 : 0.16;   // about half a stone
	vec3 line = vec3(9.0, 0.0, 0.0);
	if (own > 0.0 && other > 0.0) {
		line = to_line(c);
	}
	float fray = (sn_fbm(c * 0.5) - 0.5) * 0.5 + (h.x - 0.5) * 0.25;
	// Where two kinds of paving meet, stones that reach the line are cut to it below.
	bool keep = max(own, other) + fray > 0.5 && own > 0.05 && line.x > -0.5 * size && c.y < z_end;
	float lift = 0.0;
	vec2 tip = vec2(0.0);
	vec2 push = vec2(0.0);
	if (root_rect.z > 0.0) {
		vec2 ru = (c - root_rect.xy) / root_rect.zw;
		if (all(greaterThan(ru, vec2(0.02))) && all(lessThan(ru, vec2(0.98)))) {
			vec4 r = textureLod(root_map, ru, 0.0);
			keep = keep && r.g < 0.42;
			lift = r.r * 0.22;
			tip = vec2(root_lift(c + vec2(0.2, 0.0)) - root_lift(c - vec2(0.2, 0.0)), root_lift(c + vec2(0.0, 0.2)) - root_lift(c - vec2(0.0, 0.2))) / 0.4;
			push = -normalize(tip + 1e-5) * smoothstep(0.02, 0.10, lift) * 0.05 * h.y;
			tip *= 0.7 + 0.9 * h.z;                  // some lie back, some stand up
			lift = max(lift * (0.8 + 0.45 * h.x), 0.0);
		}
	}
	v_h = h;
	v_rise = UV.x;
	v_edge = smoothstep(0.5, 1.0, own);
	float d = distance(c, CAMERA_POSITION_WORLD.xz);
	float there = 1.0 - smoothstep(range_end * 0.72, range_end, d);
	if (!keep || there <= 0.0) {
		VERTEX = vec3(UV2.x, -0.2, UV2.y);   // the whole stone in one point: nothing to draw
	} else {
		if (line.x < size * 2.0) {
			for (int i = 0; i < 2; i++) {
				vec3 v = to_line(at.xz + VERTEX.xz);
				VERTEX.xz += v.yz * clamp(0.012 - v.x, 0.0, size);
			}
		}
		vec2 o = VERTEX.xz - UV2;
		// Settled unevenly: a lean, a little up or down, more so at the rim.
		float loose = mix(1.6, 1.0, v_edge);
		vec2 lean = (h.yz - 0.5) * 0.075 * loose;
		lean += tip;
		float y = VERTEX.y + lift + dot(o, lean) + (h.w - 0.62) * 0.026 * loose;
		y -= step(0.97, h.x) * 0.022;            // some have sunk
		y -= (1.0 - there) * 0.06;
		VERTEX.xz += push;
		vec2 w = at.xz + VERTEX.xz;
		float land = textureLod(height_tex, (w - mask_rect.xy) / mask_rect.zw, 0.0).r;
		VERTEX.y = land + y - at.y;
		NORMAL = normalize(NORMAL + vec3(-lean.x, 0.0, -lean.y));
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 w = v_world_pos;
	float n1 = sn_noise(w.xz * 5.0 + v_h.xy * 30.0);
	float n2 = sn_noise(w.xz * 23.0);
	// Field stones from different places: warm grey, brown, blue-grey, pale.
	vec3 c = mix(vec3(0.50, 0.47, 0.42), vec3(0.60, 0.56, 0.49), v_h.z);
	c = mix(c, vec3(0.50, 0.43, 0.35), step(0.80, v_h.y) * 0.65);
	c = mix(c, vec3(0.42, 0.43, 0.44), step(v_h.y, 0.22) * 0.8);
	c = mix(c, vec3(0.70, 0.66, 0.58), step(0.90, v_h.w) * 0.7);
	c = pow(c, vec3(2.1));   // the picks above are screen colours
	c *= 0.74 + 0.3 * n1 + 0.2 * n2;
	c *= 0.82 + 0.36 * v_h.x;
	// Old chips and veins.
	float vein = abs(sn_noise(w.xz * 7.0 + v_h.zw * 50.0) - 0.5);
	c *= 1.0 - 0.14 * (1.0 - smoothstep(0.0, 0.05, vein)) * step(0.75, v_h.z);
	// Boots polish the crown; dirt stays low.
	c *= mix(0.94, 1.1, smoothstep(0.8, 1.0, v_rise) * v_edge);
	c = mix(joint_color.rgb * 0.7, c, smoothstep(0.05, 0.62, v_rise + (n2 - 0.5) * 0.2));
	// Moss climbs out of the joints, mostly where few people walk.
	float moss = smoothstep(0.62, 0.9, sn_fbm(w.xz * 0.45 + 11.0) + (1.0 - v_edge) * 0.3 + (n2 - 0.5) * 0.25 + 0.28 - v_rise * 0.55);
	c = mix(c, moss_color.rgb * (0.75 + 0.5 * n2), moss * 0.85);
	v_paint = n1;
	ALBEDO = c;
	// Pitted, not polished.
	float hgt = n2 * 0.6 + n1 * 0.4;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(hgt) * r1 + dFdy(hgt) * r2);
	float fade = 1.0 - smoothstep(4.0, 14.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.012 * fade, det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
