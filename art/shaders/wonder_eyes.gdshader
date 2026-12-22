shader_type spatial;
// Pairs of eyes in the dark (scripts/wonders/kinds/dark_eyes.gd), always turned to you.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float shut = 0.0;
uniform float glow = 1.0;
varying vec4 v_i;

void vertex() {
	v_i = INSTANCE_CUSTOM;
	float s = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s, INV_VIEW_MATRIX[1] * s, INV_VIEW_MATRIX[2], MODEL_MATRIX[3] + vec4(0.0, 0.04 * sin(TIME * 0.8 + v_i.x * 30.0), 0.0, 0.0));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.0, -2.0);
	float tilt = (v_i.y - 0.5) * 0.5 + 0.08 * sin(TIME * 0.6 + v_i.z * 20.0);
	p = mat2(vec2(cos(tilt), sin(tilt)), vec2(-sin(tilt), cos(tilt))) * p;
	p.x = abs(p.x) - (0.40 + 0.12 * v_i.z);
	p = mat2(vec2(0.97, 0.24), vec2(-0.24, 0.97)) * p;                      // outer corners up
	float beat = fract(TIME * (0.07 + 0.08 * v_i.x) + v_i.y);
	float blink = 1.0 - smoothstep(0.0, 0.015, beat) * (1.0 - smoothstep(0.985, 1.0, beat));
	float open = (1.0 - max(blink, shut)) * mix(0.55, 1.0, v_i.z);
	float lid = 0.155 * open * sqrt(max(1.0 - pow(p.x / 0.23, 2.0), 0.0));
	float ball = smoothstep(0.012, -0.012, abs(p.y) - lid) * step(abs(p.x), 0.23) * step(0.03, open);
	float slit = smoothstep(0.018, 0.034, length(p / vec2(1.0, 4.2)));
	vec3 col = mix(vec3(0.95, 0.62, 0.16), vec3(0.62, 0.80, 0.42), step(0.72, v_i.x));
	float iris = 0.40 + 0.60 * smoothstep(0.20, 0.03, length(p));
	float halo = exp(-dot(p, p) * 26.0) * 0.16 * open;
	ALBEDO = col * iris * mix(0.05, 1.0, slit);
	ALPHA = clamp(ball * glow + halo * glow, 0.0, 1.0);
}
