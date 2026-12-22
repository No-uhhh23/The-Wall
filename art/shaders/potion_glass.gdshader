shader_type spatial;
// The Wall: hand-blown bottle glass (scripts/alchemy/bottles.gd). Nearly clear
// face on, thick and bright at the edges, with two painted window lights that
// stay put as the bottle turns. The brew inside is its own mesh.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.80, 0.93, 0.92, 1.0);
uniform float edge : hint_range(0.0, 1.0) = 0.62;

void fragment() {
	float f = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float rim = smoothstep(0.35, 0.95, f);
	// window light: upper left, and a small bounce lower right
	float a = smoothstep(0.075, 0.03, length((NORMAL.xy - vec2(-0.42, 0.46)) * vec2(1.0, 0.55)));
	float b = smoothstep(0.10, 0.03, length((NORMAL.xy - vec2(0.55, -0.38)) * vec2(1.0, 0.5))) * 0.45;
	float shine = clamp(a + b, 0.0, 1.0);
	ALBEDO = mix(tint.rgb * 0.75, vec3(1.0, 0.985, 0.95), max(shine, rim * 0.55));
	ALPHA = clamp(0.07 + rim * edge + shine * 0.85, 0.0, 0.95);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.97, 0.9) * shine * 0.35;
}
