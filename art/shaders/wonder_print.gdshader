shader_type spatial;
// Bare footprints pressed into snow (scripts/wonders/kinds/walked_ahead.gd), one flat
// patch each; even instances are left feet. The shape and its lighting are worked out here.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled, specular_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 ground : source_color = vec3(0.876, 0.884, 0.895);
uniform vec3 pressed : source_color = vec3(0.61, 0.65, 0.716);
uniform float boot = 0.0;                                        // 1: whoever it was had boots on
varying float v_side;
varying float v_id;

void vertex() {
	v_side = (INSTANCE_ID % 2 == 0) ? -1.0 : 1.0;
	v_id = float(INSTANCE_ID);
	VERTEX = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX *= 1.0 - 0.10 / max(length(VERTEX), 1.0);           // a hand nearer, so that no bump of snow cuts it
	NORMAL = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
	TANGENT = normalize(mat3(MODELVIEW_MATRIX) * TANGENT);
	BINORMAL = normalize(mat3(MODELVIEW_MATRIX) * BINORMAL);
	POSITION = PROJECTION_MATRIX * vec4(VERTEX, 1.0);
}

float oval(vec2 p, vec2 c, vec2 r) { return (length((p - c) / r) - 1.0) * min(r.x, r.y); }
float join(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0); return mix(b, a, h) - k * h * (1.0 - h); }

// Metres; x toward the big toe, y toward the toes. Below zero is inside the foot.
float foot(vec2 p) {
	if (boot > 0.5) {
		float sole = join(oval(p, vec2(0.0, 0.062), vec2(0.050, 0.082)), oval(p, vec2(-0.005, -0.01), vec2(0.034, 0.075)), 0.02);
		return min(sole + 0.003 * step(0.62, fract(p.y * 42.0)), oval(p, vec2(-0.003, -0.112), vec2(0.037, 0.038)));
	}
	float d = join(oval(p, vec2(0.002, -0.088), vec2(0.031, 0.040)), oval(p, vec2(-0.016, -0.010), vec2(0.020, 0.070)), 0.030);
	d = join(d, oval(p, vec2(0.002, 0.062), vec2(0.046, 0.040)), 0.030);
	d = min(d, oval(p, vec2(0.031, 0.122), vec2(0.0145, 0.018)));
	d = min(d, oval(p, vec2(0.008, 0.128), vec2(0.0100, 0.013)));
	d = min(d, oval(p, vec2(-0.012, 0.122), vec2(0.0090, 0.012)));
	d = min(d, oval(p, vec2(-0.029, 0.112), vec2(0.0082, 0.011)));
	return min(d, oval(p, vec2(-0.044, 0.099), vec2(0.0076, 0.010)));
}

float height(vec2 p) {
	float d = foot(p) + (sn_noise(p * 90.0 + v_id * 7.0) - 0.5) * 0.006;
	float rim = exp(-pow((d - 0.012) / 0.010, 2.0)) * 0.007;
	return -0.026 * smoothstep(0.005, -0.014, d) + rim + (sn_noise(p * 160.0 + v_id) - 0.5) * 0.002;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(0.30, -0.40);
	p.x *= -v_side;
	float h = height(p);
	float e = 0.003;
	vec2 slope = vec2(height(p + vec2(e, 0.0)) - h, height(p + vec2(0.0, e)) - h) / e;
	slope.x *= -v_side;
	float d = foot(p);
	float deep = smoothstep(0.004, -0.012, d);
	NORMAL = normalize(NORMAL - TANGENT * slope.x * 0.9 + BINORMAL * -slope.y * 0.9);
	ALBEDO = mix(ground, pressed, deep * 0.85);
	ROUGHNESS = 0.9;
	AO = 1.0 - deep * 0.6;
	ALPHA = max(deep, smoothstep(0.030, 0.012, d) * 0.6);
}
