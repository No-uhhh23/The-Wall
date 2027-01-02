shader_type canvas_item;
// A castle, town or ruin on the chart of the land beyond. Drawn small, it gets a firmer outline and quiet paper
// round it, or it would sink into the hills.
uniform float afar = 0.0;      // 1 when it is drawn larger than it is, to be known at all
uniform float dot = 1.0;       // units of the pen a pixel of the drawing

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	c.rgb *= 1.0 - 0.20 * smoothstep(0.52, 0.86, dot(c.rgb, vec3(0.3, 0.59, 0.11)));      // one paper for all of them
	if (afar > 0.0) {
		float line = 0.0, quiet = 0.0;
		for (int i = 0; i < 12; i++) {
			vec2 d = vec2(cos(float(i) * 0.5236), sin(float(i) * 0.5236)) * TEXTURE_PIXEL_SIZE / dot;
			line = max(line, texture(TEXTURE, UV + d * 1.3).a);
			quiet += texture(TEXTURE, UV + d * 3.0).a + texture(TEXTURE, UV + d * 5.5).a;
		}
		c.rgb = mix(c.rgb, (c.rgb - 0.45) * 1.25 + 0.47, afar);
		vec4 under = mix(vec4(0.90, 0.83, 0.67, quiet / 24.0 * 0.85), vec4(0.17, 0.115, 0.085, 1.0), line * 0.9);
		float a = c.a + under.a * (1.0 - c.a) * afar;
		c = vec4((c.rgb * c.a + under.rgb * under.a * (1.0 - c.a) * afar) / max(a, 0.001), a);
	}
	COLOR = c;
}
