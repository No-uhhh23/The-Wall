shader_type spatial;
// The body, face and hair of somebody more than 30 m away, all in one mesh (scripts/characters/far_folk.gd):
// vrm_toon with its pictures, dyes and gloves worked into the corners (tools/sculpt/bake_far_people.gd).
//   COLOR    rgb colour
//   CUSTOM1  g 0 hair, 0.5 skin, 1 the face
render_mode cull_back, depth_draw_opaque;

uniform vec4 shadow_tint : source_color = vec4(0.30, 0.32, 0.52, 1.0);
uniform vec4 skin_shade : source_color = vec4(0.62, 0.62, 0.78, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);

varying flat float v_what;

void vertex() {
	v_what = CUSTOM1.g;
}

void fragment() {
	ALBEDO = pow(max(COLOR.rgb, 0.0), vec3(2.2));
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float x = ndl + (v_what > 0.75 ? 0.9 : 0.1);
	float amount = max(smoothstep(-0.08, 0.08, x), smoothstep(-0.53, -0.37, x) * 0.45);
	float fade = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	amount *= LIGHT_IS_DIRECTIONAL ? smoothstep(0.299, 0.701, ATTENUATION) : ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) {
		amount *= smoothstep(-0.5, -0.1, ndl);
	}
	vec3 lc = LIGHT_COLOR / PI;
	vec3 fill = v_what > 0.25 ? skin_shade.rgb * 0.42 : shadow_tint.rgb * 0.25;
	DIFFUSE_LIGHT += lc * (vec3(amount) + fill * fade * (1.0 - amount));
	if (v_what < 0.75) {
		float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		SPECULAR_LIGHT += lc * rim_color.rgb * smoothstep(0.74, 0.88, rim) * mix(fade, amount, 0.7) * 0.15;
	}
}
