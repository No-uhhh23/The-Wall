shader_type spatial;
// What turns over under Stillreed at night: a long pale back, seen through
// black water. Drawn on the water itself.
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float level = 1.0;
uniform vec3 tint : source_color = vec3(0.50, 0.74, 0.66);

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;                       // the body lies along x
	float t = TIME * 0.35;
	float bend = 0.10 * sin(p.x * 3.2 - t * 2.0) * (0.4 + abs(p.x));
	float w = 0.115 * pow(max(1.0 - pow(abs(p.x), 2.2), 0.0), 0.7) * (0.8 + 0.2 * sin(p.x * 2.0 + 1.0));
	float y = p.y - bend;
	float body = smoothstep(w * 1.6, w * 0.2, abs(y)) * step(abs(p.x), 0.98);
	float ribs = 0.75 + 0.25 * sin(p.x * 70.0 + y * 12.0);
	float fins = smoothstep(0.07, 0.0, abs(abs(y) - w * 1.5 - 0.05 * sin(p.x * 26.0 - t * 6.0))) * smoothstep(0.75, 0.2, abs(p.x - 0.25)) * 0.35;
	float murk = 0.55 + 0.45 * sin(p.x * 9.0 + t * 3.0) * sin(p.y * 14.0 - t * 2.0);
	float turn = smoothstep(-0.35, 0.55, sin(t * 0.55));        // it comes up, and goes down again
	ALBEDO = tint * (body * ribs + fins) * mix(0.45, 1.0, murk) * 0.16 * turn * level;
}
