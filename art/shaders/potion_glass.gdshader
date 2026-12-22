shader_type spatial;
// The Wall: hand-blown bottle glass (scripts/alchemy/bottles.gd). Nearly clear
// face on, thick and bright at the edges with a breath of soap-bubble colour,
// and painted window lights that stay put as the bottle turns. The far side
// shows faintly through. The brew inside is its own mesh.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.80, 0.93, 0.92, 1.0);
uniform float edge : hint_range(0.0, 1.0) = 0.62;
uniform float shown : hint_range(0.0, 1.0) = 0.0;      // stands out, for a bottle that is being filled

void fragment() {
	float f = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float rim = smoothstep(0.35, 0.95, f);
	// pink to gold to green to blue, as the glass turns away
	vec3 film = 0.5 + 0.5 * cos(6.283 * (f * 1.15 + NORMAL.y * 0.22 + vec3(0.02, 0.36, 0.68)));
	if (!FRONT_FACING) {
		ALBEDO = mix(tint.rgb, vec3(1.0), 0.4);
		ALPHA = rim * mix(edge * 0.30, 0.55, shown);
		ROUGHNESS = 0.3;
		EMISSION = vec3(0.62, 0.80, 0.84) * rim * shown * 0.35;
	} else {
		// window light: a tall pane upper left, its smaller twin, a bounce lower right
		vec2 w = NORMAL.xy - vec2(-0.42, 0.44);
		w += vec2(w.y, -w.x) * 0.25;
		float pane = smoothstep(0.045, 0.0, max(abs(w.x) * 1.5 - 0.085, abs(w.y) * 0.8 - 0.14));
		pane *= smoothstep(0.004, 0.022, abs(w.x + 0.004)) * 0.5 + 0.5;
		float low = smoothstep(0.10, 0.03, length((NORMAL.xy - vec2(0.55, -0.38)) * vec2(1.0, 0.5))) * 0.45;
		float shine = clamp(pane * 0.9 + low, 0.0, 1.0);
		vec3 lit = mix(vec3(1.0, 0.985, 0.95), film, 0.32);
		ALBEDO = mix(tint.rgb * 0.75, lit, max(shine, rim * 0.62));
		ALPHA = clamp(0.06 + rim * mix(edge, 1.0, shown) + shown * (0.07 + 0.30 * smoothstep(0.10, 0.60, f)) + shine * 0.85, 0.0, 0.95);
		ROUGHNESS = 0.12;
		EMISSION = vec3(1.0, 0.97, 0.9) * shine * mix(0.35, 0.7, shown) + film * rim * 0.06 + vec3(0.70, 0.90, 0.94) * smoothstep(0.30, 0.90, f) * shown * 0.55;
	}
	SPECULAR = 0.6;
}
