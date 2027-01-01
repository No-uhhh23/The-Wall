shader_type spatial;
// Koi in the fountain (garden_life.gd). One goes round under the rim, the next winds
// in and out between the cranes; the whole body swings as it swims.
// MODEL_MATRIX: the pool's middle at the height it swims. INSTANCE_CUSTOM: r = its lot,
// g = lane (0 under the rim, 1 between the cranes), b = speed, a = the way round.
// The mesh looks along +x, 1 long, its middle at the origin; UV.x nose 0 .. tail 1,
// UV.y 0 belly .. 1 back; UV2.x = 1 on fins.
render_mode cull_disabled, skip_vertex_transform;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;
uniform float crane = 0.375;          // where the first of the three cranes stands (radians)

varying vec2 v_uv;
varying float v_fin;
varying float v_lot;
varying float v_side;

vec2 lane(float a, float which, float lot) {
	float r = which < 0.5 ? 2.03 + 0.10 * sin(a * 5.0 + lot * 30.0) : 1.44 + 0.50 * cos(3.0 * (a - crane));
	return vec2(cos(a), sin(a)) * r;
}

void vertex() {
	float lot = INSTANCE_CUSTOM.r;
	float dir = INSTANCE_CUSTOM.a > 0.5 ? 1.0 : -1.0;
	v_lot = lot;
	v_uv = UV;
	v_fin = UV2.x;
	v_side = VERTEX.z;
	float t = plant_wind.w;
	float speed = INSTANCE_CUSTOM.b;
	float a = dir * (t * speed + 0.35 * sin(t * 0.23 + lot * 40.0)) + lot * 6.28318;
	vec3 mid = MODEL_MATRIX[3].xyz;
	vec3 v = VERTEX;
	float len = 0.27 + 0.13 * fract(lot * 7.3);
	// each slice of the body lies on the path where it was a moment ago
	float back = v.x * len / 1.6;
	vec2 here = lane(a + dir * back, INSTANCE_CUSTOM.g, lot);
	vec2 on = lane(a + dir * (back + 0.03), INSTANCE_CUSTOM.g, lot) - lane(a + dir * (back - 0.03), INSTANCE_CUSTOM.g, lot);
	vec2 f = normalize(on);
	vec2 s = vec2(-f.y, f.x);
	float swing = sin(t * (5.0 + 9.0 * speed) + v.x * 4.6 + lot * 30.0) * 0.085 * smoothstep(0.35, 1.0, UV.x) * len;
	float height = 0.055 * sin(t * 0.31 + lot * 25.0);
	vec3 p = mid + vec3(here.x + s.x * (v.z * len + swing), v.y * len + height, here.y + s.y * (v.z * len + swing));
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	vec3 n = NORMAL;
	NORMAL = normalize((VIEW_MATRIX * vec4(f.x * n.x + s.x * n.z, n.y, f.y * n.x + s.y * n.z, 0.0)).xyz);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	// white, with patches of red, orange or gold; some inked with black
	float kind = fract(v_lot * 5.7);
	vec3 patch_c = kind < 0.4 ? vec3(0.86, 0.12, 0.03) : (kind < 0.75 ? vec3(0.95, 0.34, 0.04) : vec3(0.95, 0.58, 0.08));
	vec2 q = vec2(v_uv.x * 3.2 + v_lot * 40.0, v_uv.y * 0.9 + v_side * 1.1);
	float m = sn_noise(q) * 0.7 + sn_noise(q * 2.7) * 0.3;
	vec3 c = mix(vec3(0.90, 0.88, 0.83), patch_c, smoothstep(0.44, 0.49, m) * smoothstep(0.25, 0.55, v_uv.y));
	c = mix(c, vec3(0.02, 0.02, 0.03), smoothstep(0.63, 0.67, sn_noise(q * 1.9 + 17.0)) * step(0.5, fract(v_lot * 9.1)) * smoothstep(0.4, 0.7, v_uv.y));
	float scales = abs(sin(v_uv.x * 90.0 + v_side * 60.0) * sin(v_uv.x * 90.0 - v_side * 60.0));
	c *= 0.92 + 0.12 * scales * (1.0 - v_fin);
	c = mix(c, mix(c, vec3(0.92, 0.88, 0.84), 0.6), v_fin);
	ALBEDO = c;
	ROUGHNESS = 0.35;
	SPECULAR = 0.4;
	EMISSION = c * 0.06;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}      // FIRST_PASS
}
