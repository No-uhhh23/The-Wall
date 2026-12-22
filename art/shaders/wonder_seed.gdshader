shader_type spatial;
// Dandelion seeds (scripts/wonders/small/seed_clocks.gd): a star of fine hairs on every quad.
render_mode cull_disabled, diffuse_burley, specular_disabled, shadows_disabled;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float hair = abs(sin(a * 8.0)) * r;
	float thin = smoothstep(1.2, 9.0, -VERTEX.z);                         // from afar the hairs run together
	float on_ = max(step(hair, mix(0.15, 0.62, thin)) * step(r, 0.98), step(r, 0.13));
	ALPHA = on_;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	ALBEDO = mix(vec3(0.36, 0.28, 0.17), vec3(0.62, 0.61, 0.56), smoothstep(0.06, 0.2, r));
	BACKLIGHT = vec3(0.26, 0.25, 0.22);
	NORMAL = normalize(NORMAL + vec3(0.0, 0.4, 0.0));
	ROUGHNESS = 1.0;
}
