shader_type spatial;
// Fireflies over the flowers at night (garden_life.gd): small lights that wander,
// each blinking in its own time. MODEL_MATRIX: the middle of its round;
// INSTANCE_CUSTOM.a = its lot. One quad each.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;

global uniform vec4 plant_wind;
uniform float night = 0.0;
uniform vec3 tint : source_color = vec3(1.0, 0.86, 0.36);
uniform float power = 5.0;

varying float v_lit;
varying float v_lot;

void vertex() {
	float lot = INSTANCE_CUSTOM.a;
	v_lot = lot;
	float t = plant_wind.w * (0.55 + 0.4 * fract(lot * 5.1)) + lot * 100.0;
	vec3 p = MODEL_MATRIX[3].xyz;
	p += vec3(sin(t * 0.61) + 0.5 * sin(t * 1.37 + 1.0), 0.45 * sin(t * 0.83 + 2.0) + 0.2 * sin(t * 1.9), cos(t * 0.53) + 0.5 * cos(t * 1.21 + 3.0)) * vec3(0.7, 0.5, 0.7);
	float beat = sin(t * 2.1 + lot * 40.0) + 0.35 * sin(t * 5.3);
	v_lit = (0.10 + smoothstep(0.1, 1.0, beat)) * night;
	vec4 v = VIEW_MATRIX * vec4(p, 1.0);
	float big = max(0.085, -v.z * 0.011) * (0.6 + 0.4 * v_lit);       // never less than a point of light
	v.xy += (UV - 0.5) * vec2(2.0, -2.0) * big;
	VERTEX = v.xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float core = exp(-r * r * 26.0);
	float halo = pow(max(1.0 - r, 0.0), 2.2) * 0.30;
	ALBEDO = mix(tint, vec3(0.72, 1.0, 0.42), fract(v_lot * 3.0) * 0.5) * (core * power + halo * power * 0.45) * v_lit;
}
