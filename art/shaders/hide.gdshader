shader_type spatial;
// The Wall: the skin of a sculpted animal (tools/sculpt, MountRig). The mesh
// carries masks, so one sculpt can wear many coats:
//   COLOR  r belly, g lower legs, b muzzle, a openness (0 = deep crease)
//   UV     along / around the body in metres (for scales)
//   UV2    x scales, y hooves
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 coat : source_color = vec4(0.5, 0.35, 0.22, 1.0);
uniform vec4 belly : source_color = vec4(0.8, 0.7, 0.55, 1.0);
uniform vec4 legs : source_color = vec4(0.2, 0.14, 0.1, 1.0);
uniform vec4 muzzle : source_color = vec4(0.2, 0.14, 0.1, 1.0);
uniform vec4 scales : source_color = vec4(0.2, 0.4, 0.36, 1.0);
uniform vec4 scale_edge : source_color = vec4(0.85, 0.68, 0.34, 1.0);
uniform vec4 hoof : source_color = vec4(0.14, 0.12, 0.11, 1.0);
uniform vec4 spots : source_color = vec4(1.0, 1.0, 1.0, 0.0);   // a = how strong
uniform vec4 marking : source_color = vec4(0.2, 0.2, 0.2, 0.0); // a dark back or stripes, a = how strong
uniform float striped = 0.0;          // 1: the marking comes in bands along the body
uniform vec4 glow : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform float hoof_glow = 0.0;
uniform float scale_amount : hint_range(0.0, 1.0) = 1.0;
uniform float scale_size = 0.046;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.12;
uniform float paint_scale = 2.5;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;

// Overlapping scales, each lying over the one behind it.
// x: height, y: closeness to the rim, z: a random per scale.
vec3 scale_at(vec2 uv) {
	vec2 q = uv / scale_size;
	float row0 = floor(q.x * 2.0);
	for (float i = 2.0; i >= -2.0; i -= 1.0) {
		float r = row0 + i;
		float off = 0.5 * mod(r, 2.0);
		float cy = floor(q.y - off) + 0.5 + off;
		float d = length(vec2(q.x - r * 0.5, (q.y - cy) * 1.15));
		if (d < 0.7) {
			return vec3(1.0 - d, smoothstep(0.5, 0.69, d), sn_hash(vec2(r, cy)));
		}
	}
	return vec3(0.0, 1.0, 0.5);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 c = mix(coat.rgb, legs.rgb, COLOR.g * legs.a);
	float n2 = sn_noise(UV * 34.0) * 0.7 + sn_noise(UV * 71.0 + 5.0) * 0.3;
	c = mix(c, spots.rgb, smoothstep(0.66, 0.72, n2) * spots.a * (1.0 - COLOR.r) * (1.0 - COLOR.g));
	float s = UV2.x * scale_amount;
	if (s > 0.0) {
		vec3 sc = scale_at(UV);
		float near = 1.0 - smoothstep(9.0, 26.0, -VERTEX.z);
		// Scales break up at the edge of the plated part instead of fading.
		float on = step(0.01, s) * smoothstep(0.35, 0.6, s + (sc.z - 0.5) * 0.45);
		vec3 sk = scales.rgb * mix(0.78, 1.22, sc.z);
		sk = mix(sk, scale_edge.rgb, sc.y * 0.75 * near + 0.12);
		c = mix(c, sk, on);
		float h = sc.x * on * near * 0.011;
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 g = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
		NORMAL = normalize(abs(det) * NORMAL - clamp(g, vec3(-abs(det) * 0.7), vec3(abs(det) * 0.7)) * step(0.02, on));
	}
	float band = smoothstep(0.35, 0.6, sin(UV.x * 21.0 + sn_noise(UV * 6.0) * 3.0) - abs(UV.y) * 0.6);
	c = mix(c, marking.rgb, UV2.x * marking.a * mix(1.0, band, striped));
	c = mix(c, belly.rgb, COLOR.r * belly.a);
	c = mix(c, muzzle.rgb, COLOR.b * muzzle.a);
	c = mix(c, hoof.rgb, UV2.y);
	// Creases: warm and dark, like ink settling.
	c *= mix(vec3(0.42, 0.34, 0.36), vec3(1.0), smoothstep(0.25, 0.85, COLOR.a));
	float n = sn_triplanar(v_world_pos * paint_scale, v_world_normal);
	v_paint = n;
	c *= 1.0 + (n - 0.5) * 2.0 * paint_strength;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = glow.rgb * hoof_glow * UV2.y;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
