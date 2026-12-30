shader_type canvas_item;
// A creature's country on the chart (Habitats.mask): red ink washed over where it lives, stronger where it is
// likelier, with an inked edge; the rest of the sheet goes quiet.
uniform vec4 few : source_color = vec4(0.86, 0.47, 0.16, 1.0);
uniform vec4 many : source_color = vec4(0.70, 0.05, 0.07, 1.0);
uniform vec4 rest : source_color = vec4(0.13, 0.10, 0.10, 0.45);

void fragment() {
	float d = texture(TEXTURE, UV).r * 0.28;      // the cells are 30 m wide: no steps, no crumbs
	for (int i = 0; i < 6; i++) {
		float a = float(i) * 1.0472;
		d += texture(TEXTURE, UV + vec2(cos(a), sin(a)) * TEXTURE_PIXEL_SIZE * 1.3).r * 0.12;
	}
	float w = max(fwidth(d), 0.001);
	float in_it = smoothstep(0.10 - w, 0.10 + w, d);
	float edge = 1.0 - smoothstep(0.0, 1.6, abs(d - 0.10) / w);
	vec3 ink = mix(few.rgb, many.rgb, smoothstep(0.15, 0.85, d));
	vec4 wash = vec4(ink, mix(0.42, 0.62, smoothstep(0.15, 0.85, d)));
	vec4 c = mix(rest, wash, in_it);
	COLOR = mix(c, vec4(many.rgb * 0.45, 0.9), edge * 0.8);
}
