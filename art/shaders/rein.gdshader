shader_type spatial;
// Both reins of a mount in one draw (scripts/mounts/mount_reins.gd): two flat
// straps bent each frame through the ten points they pass, bit to hand.
//   COLOR.r which rein   UV.x along it   VERTEX.xy round its section
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

uniform vec3 pts[10];
uniform float half_width = 0.010;
uniform float half_thick = 0.0045;
uniform vec4 leather : source_color = vec4(0.36, 0.25, 0.15, 1.0);
uniform vec4 bead_a : source_color = vec4(0.36, 0.25, 0.15, 1.0);
uniform vec4 bead_b : source_color = vec4(0.36, 0.25, 0.15, 1.0);
uniform float beads = 0.0;            // how many on each rein

#define TOON_GLOSS
#define TOON_SHEEN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying float v_t;
varying float v_bead;
varying float v_x;

vec3 on(int side, float t) {
	float f = clamp(t, 0.0, 0.9999) * 4.0;
	int i = int(f);
	f -= float(i);
	vec3 b = pts[side + i];
	vec3 c = pts[side + i + 1];
	vec3 a = i > 0 ? pts[side + i - 1] : b * 2.0 - c;
	vec3 d = i < 3 ? pts[side + i + 2] : c * 2.0 - b;
	return 0.5 * (2.0 * b + (c - a) * f + (2.0 * a - 5.0 * b + 4.0 * c - d) * f * f + (3.0 * b - a - 3.0 * c + d) * f * f * f);
}

void vertex() {
	int side = COLOR.r > 0.5 ? 5 : 0;
	float t = UV.x;
	vec3 at = on(side, t);
	vec3 along = normalize(on(side, min(t + 0.01, 1.0)) - on(side, max(t - 0.01, 0.0)) + vec3(0.0, 0.0, 1e-5));
	vec3 out_ = normalize(cross(vec3(0.0, 1.0, 0.0), along) + vec3(1e-4, 0.0, 0.0));
	vec3 up = cross(along, out_);
	float n = t * beads;
	v_bead = beads > 0.0 && t > 0.12 && t < 0.80 ? 1.0 - smoothstep(0.10, 0.22, abs(fract(n) - 0.5)) : 0.0;
	float w = mix(half_width, half_width * 1.5, v_bead);
	float k = mix(half_thick, half_width * 1.5, v_bead);
	VERTEX = at + up * VERTEX.y * w + out_ * VERTEX.x * k;
	NORMAL = normalize(up * NORMAL.y * k + out_ * NORMAL.x * w);
	v_t = t;
	v_x = NORMAL.y;
}

void fragment() {
	float grain = sn_noise(vec2(v_t * 90.0, v_x * 6.0));
	vec3 c = leather.rgb * mix(0.72, 1.12, grain);
	c = mix(c, mix(bead_a.rgb, bead_b.rgb, step(0.5, fract(floor(v_t * beads) * 0.5))), step(0.3, v_bead));
	c = dark_floor(c, 0.06);
	v_paint = grain;
	v_gloss = 0.22;
	v_tight = 14.0;
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
