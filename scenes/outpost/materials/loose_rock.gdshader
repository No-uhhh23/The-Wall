shader_type spatial;
// Rocks lying loose at the outpost (scripts/outpost/outpost_rock.gd; shapes: tools/rocks). Photographed stone laid on
// from three sides at the size of a hand, not the Wall's own paint, which is made for a cliff. COLOR.r is the shade
// carved into the mesh. Each rock knows the ground it lies on (INSTANCE_CUSTOM: how far its middle is over the ground,
// the fall of the land along x and z, how big it is), so soil and moss climb its foot unevenly and no line shows where they meet.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 stone : source_color = vec3(0.445, 0.44, 0.415);
uniform float own = 0.84;             // how much of its colour is `stone`, the rest the photograph's brown
uniform float tile = 1.5;            // metres one photograph covers
uniform float relief = 1.35;
uniform float moss : hint_range(0.0, 1.0) = 0.5;
uniform vec3 bounce_color = vec3(0.10, 0.09, 0.07);      // light off the meadow (TheWall keeps both, as for its own rock)
uniform vec3 bounce_dir = vec3(0.4, -0.3, 0.86);

global uniform float night_amount;      // by moonlight pale stone shone like paper

varying vec3 v_shape;      // what is turned from the sun shades itself: the shadow map alone left a weave of dots there
#define TOON_NO_RIM
#define TOON_SHAPE v_shape
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

const float ROCK = 10.0;        // layers of the land's photographs (terrain_common.gdshaderinc)
const float MOSSY = 12.0;
const float DIRT = 9.0;

varying vec3 v_pos;
varying vec3 v_nrm;
varying vec3 v_rel;
varying flat vec4 v_seat;
varying flat float v_seed;
varying flat float v_tile;

void vertex() {
	v_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_rel = v_pos - MODEL_MATRIX[3].xyz;
	v_nrm = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	v_seat = INSTANCE_CUSTOM;
	v_seed = fract(dot(floor(MODEL_MATRIX[3].xyz * 7.0), vec3(0.1031, 0.3713, 0.2417)));
	v_tile = tile * clamp(length(MODEL_MATRIX[1].xyz), 0.45, 1.25);      // a stone the size of a fist has a finer grain
}

#include "res://art/shaders/include/first_pass.gdshaderinc"

void side(float layer, vec2 uv, float w, inout vec4 alb, inout vec3 tn) {
	alb += texture(albedo_height, vec3(uv, layer)) * w;
	vec2 t = (texture(normal_rough, vec3(uv, layer)).rg * 2.0 - 1.0) * w;
	tn.xy += t;
}

void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_nrm);
	vec3 w = abs(n);
	w = w * w; w = w * w;
	// on a steep facet the smoothed normal may still point up: laid on from above there, the stone ran down in streaks
	w.y *= smoothstep(0.35, 0.65, abs(normalize(cross(dFdx(v_rel), dFdy(v_rel))).y));
	w = max(w - 0.03, vec3(0.0));
	w /= w.x + w.y + w.z;
	vec3 p = v_rel / v_tile + v_seed * vec3(3.7, 5.3, 7.1);
	vec4 a = vec4(0.0);
	vec3 bend = vec3(0.0);
	float size = 1.0 - smoothstep(40.0, 70.0, length(VERTEX));
	if (w.x > 0.0) { vec3 t = vec3(0.0); side(ROCK, vec2(p.z, -p.y), w.x, a, t); bend += vec3(0.0, t.y, t.x); }
	if (w.y > 0.0) { vec3 t = vec3(0.0); side(ROCK, p.xz, w.y, a, t); bend += vec3(t.x, 0.0, -t.y); }
	if (w.z > 0.0) { vec3 t = vec3(0.0); side(ROCK, vec2(p.x, -p.y), w.z, a, t); bend += vec3(t.x, t.y, 0.0); }

	vec4 big = texture(noise_tex, v_pos.xz / 7.0 + v_pos.y / 9.0);
	// (laid on from the side it faces: aslant, the lichen ran down the rock in white streaks)
	vec2 on = w.y > max(w.x, w.z) ? v_pos.xz : (w.x > w.z ? v_pos.zy : v_pos.xy);
	vec4 fine = texture(noise_tex, on / 1.7);
	float l = dot(a.rgb, vec3(0.30, 0.59, 0.11)) / 0.15;      // (0.15: that photograph's own mean)
	vec3 c = mix(a.rgb * 2.2, stone * l, own) * (0.86 + 0.28 * v_seed);
	c *= 0.82 + 0.36 * big.g;
	c = mix(c, c * vec3(1.16, 0.98, 0.78), smoothstep(0.52, 0.72, big.r) * 0.6);      // iron come out of it here and there
	// pale lichen in spots, only on what has lain in the light
	float spot = smoothstep(0.64, 0.76, fine.b * 0.6 + big.b * 0.4) * smoothstep(-0.2, 0.5, n.y);
	spot *= smoothstep(0.05, 0.35, max(w.x, max(w.y, w.z)) - (w.x + w.y + w.z - max(w.x, max(w.y, w.z)) - min(w.x, min(w.y, w.z))));      // (none where two sides meet)
	c = mix(c, stone * vec3(2.4, 2.5, 2.25) * (0.6 + 0.5 * l), spot * 0.45);
	float shade = COLOR.r;
	c *= mix(0.34, 1.08, shade);
	float rough = 1.0;

	// moss: on what faces up, in hollows, and thicker to the foot
	float over = 1.0;
	if (v_seat.w > 0.0) {
		over = v_rel.y + v_seat.x - dot(v_seat.yz, v_rel.xz);      // metres over the ground right below
	}
	float foot = 1.0 - smoothstep(0.0, 0.75, over);
	float m = smoothstep(0.50, 0.74, n.y * 0.50 + 0.22 + (big.g - 0.5) * 0.9 + (fine.g - 0.5) * 0.35 + foot * 0.20 + (1.0 - shade) * 0.15 - (1.0 - moss) * 0.45);
	m *= smoothstep(-0.25, 0.25, n.y + foot * 0.4);
	if (m > 0.01) {
		vec4 g = texture(albedo_height, vec3((abs(n.y) > 0.5 ? p.xz : vec2(p.x + p.z, -p.y)) * 1.4, MOSSY));
		vec3 mc = g.rgb * vec3(0.72, 0.92, 0.42) * mix(0.45, 1.0, shade);
		m *= smoothstep(0.0, 0.5, m + (g.a - a.a) * 0.6);
		c = mix(c, mc, m * 0.9);
		bend *= 1.0 - 0.6 * m;
	}
	// the foot of it: damp, then soil and dead leaves washed against it, higher in one place than in the next
	float damp = 1.0 - smoothstep(0.05, 0.10 + 0.45 * min(1.0, v_seat.w), over + (big.b - 0.5) * 0.5);
	c *= 1.0 - 0.38 * damp;
	float heap = min(1.0, v_seat.w * 1.1) * (0.06 + 0.24 * smoothstep(0.35, 0.75, big.g) + 0.12 * (fine.r - 0.5) + 0.07 * (a.a - 0.5));
	float soil = 1.0 - smoothstep(heap * 0.45, heap + 0.03, over);
	soil *= smoothstep(-1.8, -0.7, over);      // that deep it is in the ground, or the ground there is not as even as it was told
	if (soil > 0.0) {
		// photographed soil, from the side too: laid on from above only, it ran down the stone in streaks
		vec2 su = n.y > 0.72 ? v_pos.xz : (w.x > w.z ? vec2(v_pos.z, -v_pos.y) : vec2(v_pos.x, -v_pos.y));
		vec4 d = texture(albedo_height, vec3(su / 1.1, DIRT));
		vec3 e = mix(vec3(0.092, 0.064, 0.038), vec3(0.060, 0.062, 0.030), smoothstep(0.50, 0.66, fine.g) * 0.7) * clamp(dot(d.rgb, vec3(0.30, 0.59, 0.11)) / max(0.02, dot(textureLod(albedo_height, vec3(su, DIRT), 9.0).rgb, vec3(0.30, 0.59, 0.11))), 0.3, 1.9);
		soil = smoothstep(0.25, 0.65, soil + (d.a - a.a) * 0.45 * (1.0 - abs(soil * 2.0 - 1.0)));      // crumbs of it, not a wash
		c = mix(c, e, soil);
		n = normalize(mix(n, vec3(-v_seat.y, 1.0, -v_seat.z), soil * 0.6));
		bend *= 1.0 - soil;
	}

	c *= 1.0 - 0.45 * night_amount;
	v_paint = big.g;
	v_shape = normalize(NORMAL);
	n = normalize(n + (bend - n * dot(bend, n)) * relief * size);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = ALBEDO * bounce_color * (0.35 + 0.45 * smoothstep(-0.35, 1.0, dot(n, bounce_dir))) * shade;
	AO = mix(0.45, 1.0, shade) * mix(0.7, 1.0, smoothstep(0.0, 0.4, over));
	AO_LIGHT_AFFECT = 0.25;
	ROUGHNESS = rough;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
