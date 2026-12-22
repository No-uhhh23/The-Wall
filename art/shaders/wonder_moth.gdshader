shader_type spatial;
// The leaves of The Tree in Leaf (scripts/wonders/kinds/moth_tree.gd). Each is two
// wings (UV: x across, y along the body). flight 0 = settled, 1 = all in the air.
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 tree = vec3(0.0);
uniform float flight : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform float moon = 0.0;
varying vec4 v_i;
varying float v_open;

void vertex() {
	v_i = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float k = smoothstep(v_i.y * 0.62, v_i.y * 0.62 + 0.38, flight);
	// Settled: side to side in the wind, wings opening now and then.
	vec3 rx = normalize(MODEL_MATRIX[0].xyz);
	vec3 ry = normalize(MODEL_MATRIX[1].xyz);
	vec3 rz = normalize(MODEL_MATRIX[2].xyz);
	float idle = 0.45 + 0.35 * sin(TIME * (0.5 + v_i.x) + v_i.z * 40.0);
	// In the air: round and round the crown, each on its own ring.
	float a = v_i.x * TAU + clock * (0.30 + 0.35 * v_i.z) * (v_i.w > 0.12 ? 1.0 : -1.0);
	float r = mix(3.5, 14.0, v_i.z * v_i.z) + sin(clock * 0.7 + v_i.w * 30.0) * 1.4;
	vec3 fly = tree + vec3(cos(a) * r, mix(-2.5, 8.5, v_i.w) + sin(clock * 1.3 + v_i.x * 50.0) * 1.1, sin(a) * r);
	vec3 fz = normalize(vec3(sin(a), 0.25 * cos(clock * 1.3 + v_i.x * 50.0), -cos(a)));
	vec3 fx = normalize(cross(vec3(0.0, 1.0, 0.0), fz));
	vec3 fy = cross(fz, fx);
	float beat = sin(TIME * (15.0 + 8.0 * v_i.y) + v_i.z * 60.0);
	float lift = mix(idle, 0.25 + 1.0 * beat, k);
	v_open = lift;
	vec3 x = normalize(mix(rx, fx, k));
	vec3 y = normalize(mix(ry, fy, k));
	vec3 z = normalize(mix(rz, fz, k));
	vec3 at = mix(o, fly, k) + vec3(0.0, 1.0, 0.0) * sin(k * PI) * 1.5;
	at += vec3(sin(TIME * 1.3 + o.x), 0.0, cos(TIME * 1.1 + o.z)) * 0.02 * (1.0 - k);
	float w = abs(UV.x) * size;
	VERTEX = at + x * sign(UV.x) * w * cos(lift) + y * w * sin(lift) + z * UV.y * size;
	NORMAL = normalize(y * cos(lift) - x * sign(UV.x) * sin(lift) + vec3(0.0, 0.35, 0.0));
}

void fragment() {
	vec2 p = vec2(abs(UV.x), UV.y);
	// Fore wing and hind wing.
	vec2 f = (p - vec2(0.50, -0.26)) * mat2(vec2(0.86, 0.50), vec2(-0.50, 0.86));
	float fore = length(f / vec2(0.52, 0.34)) + 0.10 * sin(atan(f.y, f.x) * 3.0);
	vec2 h = (p - vec2(0.34, 0.32)) * mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	float hind = length(h / vec2(0.40, 0.29)) + 0.05 * sin(atan(h.y, h.x) * 7.0);
	float d = min(fore, hind);
	float body = length(vec2(p.x / 0.045, UV.y / 0.42));
	ALPHA = step(min(d, body), 1.0);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float rib = 1.0 - smoothstep(0.0, 0.10, abs(fract(atan(p.y + 0.05, p.x + 0.04) * 3.4) - 0.5));
	vec3 pale = mix(vec3(0.66, 0.67, 0.70), vec3(0.55, 0.50, 0.64), smoothstep(0.3, 0.9, v_i.x));
	pale = mix(pale, vec3(0.70, 0.66, 0.55), step(0.86, v_i.w));
	vec3 c = pale * (0.75 + 0.35 * smoothstep(0.95, 0.2, d));
	c = mix(c, vec3(0.16, 0.13, 0.22), smoothstep(0.80, 0.96, d) * 0.9 + rib * 0.22);
	float eye = length((p - vec2(0.62, -0.32)) / vec2(0.10));
	c = mix(c, vec3(0.10, 0.08, 0.15), smoothstep(1.0, 0.85, eye));
	c = mix(c, vec3(0.75, 0.72, 0.62), smoothstep(0.45, 0.30, eye));
	c = mix(c, vec3(0.10, 0.09, 0.10), step(body, 1.0));
	ALBEDO = c;
	ROUGHNESS = 0.85;
	BACKLIGHT = pale * 0.45;
	EMISSION = pale * 0.045 * moon;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
