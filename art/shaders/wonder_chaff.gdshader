shader_type spatial;
// Seeds and torn grass in the air (scripts/wonders/kinds/grass_hunter.gd).
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;
varying float v_i;

void vertex() { v_i = fract(float(INSTANCE_ID) * 0.618); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float w = (1.0 - p.y * p.y) * mix(0.35, 0.95, v_i);
	ALPHA = step(abs(p.x), w);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = mix(vec3(0.46, 0.35, 0.16), vec3(0.66, 0.55, 0.31), v_i) * (0.75 + 0.35 * (1.0 - abs(p.x)));
	BACKLIGHT = vec3(0.12, 0.09, 0.04);
}
