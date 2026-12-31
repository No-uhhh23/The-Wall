shader_type spatial;
// The Wall: the Wallwood trails. A soft-edged ribbon of worn earth laid on
// the forest floor (see WallwoodTrails). UV.x = metres across (0 = centre),
// UV.y = metres along; COLOR.a = 0 at the ribbon's edges, COLOR.r = 0 where
// it wears away onto the stones at its ends.
// Packed earth in the middle with two faint ruts, pebbles and roots, fallen
// leaves (gold and red near the town, dark needles deeper in), stretches of
// and grass and moss nibbling at a ragged edge.
render_mode blend_mix, depth_draw_never, cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/turf_paint.gdshaderinc"

uniform vec4 earth : source_color = vec4(0.5, 0.39, 0.27, 1.0);
uniform vec4 earth_dark : source_color = vec4(0.32, 0.25, 0.19, 1.0);
uniform vec4 moss : source_color = vec4(0.34, 0.45, 0.2, 1.0);
uniform vec4 leaf_a : source_color = vec4(0.86, 0.58, 0.2, 1.0);
uniform vec4 leaf_b : source_color = vec4(0.72, 0.28, 0.16, 1.0);
uniform vec4 needle : source_color = vec4(0.36, 0.26, 0.17, 1.0);
// Forest depth: z of the forest edge and of the Wall (world space).
uniform float forest_z = -196.0;
uniform float wall_z = -300.0;

#define TOON_NO_RIM
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// a hand's breadth nearer to the eye, along its own line of sight: the hill's folds never cut through it
	vec3 eye = CAMERA_POSITION_WORLD - v_world;
	VERTEX += (inverse(MODEL_MATRIX) * vec4(eye * min(0.12 / max(length(eye), 0.1), 0.2), 0.0)).xyz;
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
	float sway = (sn_noise(vec2(along * 0.35, 3.0)) - 0.5) * 0.35;
	float rut = exp(-pow((abs(across + sway) - 0.5) / 0.2, 2.0)) * smoothstep(0.2, 0.55, sn_noise(vec2(along * 0.22, across > 0.0 ? 9.0 : 21.0)) + 0.2);
	c = mix(c, vec3(dot(c, vec3(0.34))) * vec3(1.12, 1.0, 0.86), 0.35);      // trodden clay, not red earth
	c *= 1.0 - rut * 0.38;
	// dry pale patches where feet fall, damp dark ones where water stands
	c *= mix(0.72, 1.3, smoothstep(0.3, 0.7, sn_fbm(wp * 0.8 + 31.0)));
	float bump = -rut * 0.6;

	// trodden earth with crumbs and small stones, and leaves blown in from the sides
	float h0;
	float dist = distance(v_world, CAMERA_POSITION_WORLD);
	c = tp_detail(c, wp, dFdx(wp), dFdy(wp), c * 0.95, 1.0, mix(0.45, 0.2, depth) * smoothstep(0.1, 1.2, abs(across)) + 0.08, dist, h0);
	bump += h0 * 0.35;
	tp_pebbles(c, bump, wp, dFdx(wp), dFdy(wp), 1.0 - smoothstep(20.0, 45.0, dist));

	// the forest floor creeps in over a torn edge
	float edge = max(1.0 - COLOR.a, (1.0 - smoothstep(0.1, 0.42, abs(across + sway))) * smoothstep(0.40, 0.75, sn_fbm(wp * 0.45 + 17.0) + (sn_fbm(wp * 2.6) - 0.5) * 0.8) * 0.8);      // and up the crown between the ruts
	float blades = tp_sward(wp, dFdx(wp), dFdy(wp)).r;      // the lawn's own blades, lying over the edge
	float creep = smoothstep(0.45, 0.75, edge + (sn_fbm(wp * 1.3) - 0.5) * 0.9 + (sn_noise(wp * 9.0) - 0.5) * 0.55);
	if (creep > 0.0) {      // the middle of the trail needs none of this
		float pt;
		float br;
		c = mix(c, tp_forest(wp, depth, pt, br) * mix(0.3, 1.9, blades), creep * 0.85);
	}

	// painterly breakup like the rest of the game
	float pn = sn_fbm(wp * 0.5 + 3.0);
	v_paint = pn;
	c *= 1.0 + (pn - 0.5) * 0.18;
	ALBEDO = clamp(c, 0.0, 1.0);

	// ragged dissolve into the forest floor
	float a = COLOR.a;
	float ragged = sn_fbm(wp * 1.6 + 4.0);
	ALPHA = smoothstep(0.20, 0.40, a + (ragged - 0.5) * 1.15 - (blades - 0.4) * 0.45 * (1.0 - a)) * 0.97;
	// COLOR.r: the trail's ends wear away in patches onto the stones they meet
	float wear = sn_fbm(wp * 0.9 + 11.0) * 0.7 + sn_noise(wp * 5.0) * 0.3;
	ALPHA *= smoothstep(0.0, 0.35, COLOR.r * 1.3 - 0.3 + (wear - 0.5) * 0.9);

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
