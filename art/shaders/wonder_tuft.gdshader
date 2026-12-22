shader_type spatial;
// Grass growing on things that move (scripts/wonders/kinds/breathing_hill.gd).
// COLOR.r = height along the blade.
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform vec3 low : source_color = vec3(0.08, 0.11, 0.03);
uniform vec3 high : source_color = vec3(0.35, 0.42, 0.12);

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.x += sin(TIME * 1.7 + w.x * 0.9 + w.z * 0.6) * 0.035 * COLOR.r * COLOR.r;
}

void fragment() {
	NORMAL = normalize(NORMAL * (FRONT_FACING ? 1.0 : -1.0) + vec3(0.0, 0.001, 0.0));
	ALBEDO = mix(low, high, COLOR.r);
	ROUGHNESS = 0.9;
	BACKLIGHT = high * 0.35;
	AO = mix(0.5, 1.0, COLOR.r);
}
