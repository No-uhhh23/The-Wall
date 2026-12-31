shader_type spatial;
// A beam of light in the evening air: a cone, bright along its middle, soft at its sides, gone at its far end.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(1.0, 0.66, 0.34);
uniform float strength = 0.20;

varying float along;

void vertex() {
	along = clamp(0.5 + VERTEX.y / 120.0, 0.0, 1.0);      // 0 at the lamp
}

void fragment() {
	float thick = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float near = smoothstep(1.5, 14.0, length(VERTEX));      // (standing in it one is not blinded)
	ALBEDO = tint * strength * pow(thick, 3.4) * pow(1.0 - along, 2.4) * near;
}
