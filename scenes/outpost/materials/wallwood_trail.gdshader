shader_type spatial;
// The Wall: the Wallwood trails. A soft-edged ribbon of worn earth laid on
// the forest floor (see WallwoodTrails). UV.x = metres across (0 = centre),
// UV.y = metres along; COLOR.a = 0 at the ribbon's edges.
// Packed earth in the middle with two faint ruts, pebbles and roots, fallen
// leaves (gold and red near the town, dark needles deeper in), stretches of
// old mossy stepping stones, and grass and moss nibbling at a ragged edge.
render_mode blend_mix, depth_draw_never, cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/turf_paint.gdshaderinc"

uniform vec4 earth : source_color = vec4(0.5, 0.39, 0.27, 1.0);
uniform vec4 earth_dark : source_color = vec4(0.32, 0.25, 0.19, 1.0);
uniform vec4 stone_color : source_color = vec4(0.6, 0.58, 0.53, 1.0);
uniform vec4 moss : source_color = vec4(0.34, 0.45, 0.2, 1.0);
uniform vec4 leaf_a : source_color = vec4(0.86, 0.58, 0.2, 1.0);
uniform vec4 leaf_b : source_color = vec4(0.72, 0.28, 0.16, 1.0);
uniform vec4 needle : source_color = vec4(0.36, 0.26, 0.17, 1.0);
// Forest depth: z of the forest edge and of the Wall (world space).
uniform float forest_z = -196.0;
uniform float wall_z = -300.0;

#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world;

vec3 vor(vec2 p) {
	// (distance to nearest, edge distance, cell id)
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(sn_hash(i + g), sn_hash(i + g + 17.3));
			vec2 r = g + o * 0.8 + 0.1 - f;
			float d = dot(r, r);
			if (d < d1) { d2 = d1; d1 = d; id = sn_hash(i + g + 5.1); }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(sqrt(d1), sqrt(d2) - sqrt(d1), id);
}

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = UV;
	float across = uv.x;
	float along = uv.y;
	float depth = clamp((forest_z - v_world.z) / (forest_z - wall_z), 0.0, 1.0);
	vec2 wp = v_world.xz;

	// packed earth, darker and damper deeper in
	float n1 = sn_fbm(wp * 0.35);
	float n2 = sn_fbm(wp * 2.2 + 7.0);
	vec3 c = mix(earth.rgb, earth_dark.rgb, clamp(depth * 0.7 + (n1 - 0.5) * 0.8, 0.0, 1.0));
	c *= 0.86 + 0.28 * n2;
	// two worn ruts and a lighter crown between them
	float rut = exp(-pow((abs(across) - 0.55) / 0.22, 2.0));
	c *= 1.0 - rut * 0.12;
	c = mix(c, c * 1.1 + 0.02, exp(-pow(across / 0.3, 2.0)) * 0.4);
	float bump = -rut * 0.3;

	// trodden earth with crumbs and small stones, and leaves blown in from the sides
	float h0;
	float dist = distance(v_world, CAMERA_POSITION_WORLD);
	c = tp_detail(c, wp, c * 0.95, 1.0, mix(0.45, 0.2, depth) * smoothstep(0.1, 1.2, abs(across)) + 0.08, dist, h0);
	bump += h0 * 0.35;
	vec3 pv = vor(wp * 6.5);
	float peb = (1.0 - smoothstep(0.10, 0.2, pv.x + (n2 - 0.5) * 0.12)) * step(0.86, pv.z);
	c = mix(c, stone_color.rgb * (0.28 + 0.4 * n2) * (0.7 + 0.5 * pv.z), peb * 0.9);
	bump += peb * 0.5;

	// old stepping stones in some stretches
	float stretch = smoothstep(0.35, 0.6, sin(along * 0.045 + n1 * 2.0 + v_world.x * 0.05) * 0.5 + 0.5);
	float spacing = 1.15;
	float k = floor(along / spacing);
	float fz = fract(along / spacing) - 0.5;
	float jit = sn_hash(vec2(k, 3.0)) - 0.5;
	vec2 sp = vec2((across - jit * 0.5) / 0.55, fz / 0.36);
	float sd = length(sp) + (sn_noise(vec2(atan(sp.y, sp.x) * 2.0, k)) - 0.5) * 0.25;
	float stone = (1.0 - smoothstep(0.88, 1.0, sd)) * stretch * step(0.15, sn_hash(vec2(k, 9.0)));
	float grain = sn_noise(wp * 17.0) * 0.5 + sn_noise(wp * 47.0) * 0.5;
	vec3 sc = stone_color.rgb * (0.34 + 0.16 * sn_hash(vec2(k, 1.0))) * (0.62 + 0.45 * n2 + 0.35 * grain);
	float crack = 1.0 - smoothstep(0.0, 0.035, abs(sn_noise(wp * 2.6 + k * 3.1) - 0.5));
	sc *= 1.0 - crack * 0.55;
	sc = mix(sc, c, smoothstep(0.45, 1.0, sd + (n2 - 0.5) * 0.9) * 0.75);   // trodden soil lies over the edges
	// moss creeping over the stones
	sc = mix(sc, moss.rgb, smoothstep(0.55, 0.9, sn_fbm(wp * 1.7 + k) + (sd - 0.6) * 0.8) * 0.85);
	c = mix(c, sc, stone);
	bump += stone * ((1.0 - smoothstep(0.7, 1.0, sd)) * 0.8 + grain * 0.15 - crack * 0.3);

	// the forest floor creeps in over a torn edge
	float edge = 1.0 - COLOR.a;
	float pt;
	float br;
	vec3 wood_floor = tp_forest(wp, depth, pt, br);
	float creep = smoothstep(0.45, 0.75, edge + (sn_fbm(wp * 1.3) - 0.5) * 0.9 + (sn_noise(wp * 9.0) - 0.5) * 0.3);
	c = mix(c, wood_floor * (0.7 + 0.6 * h0), creep * (1.0 - stone) * 0.85);

	// painterly breakup like the rest of the game
	float pn = sn_fbm(wp * 0.5 + 3.0);
	v_paint = pn;
	c *= 1.0 + (pn - 0.5) * 0.18;
	ALBEDO = clamp(c, 0.0, 1.0);

	// ragged dissolve into the forest floor
	float a = COLOR.a;
	float ragged = sn_fbm(wp * 1.6 + 4.0);
	ALPHA = clamp(smoothstep(0.0, 0.55, a + (ragged - 0.5) * 0.7) + stone * 0.3, 0.0, 1.0) * 0.97;

	// small bump from pebbles, ruts and stones
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	float dhx = dFdx(bump);
	float dhy = dFdy(bump);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
	float fade = 1.0 - smoothstep(10.0, 35.0, length(VERTEX));
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 0.05 * fade, det));
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}
