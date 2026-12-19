shader_type spatial;
// The Wall: combat slash trail, the Expedition 33 half of the style.
// Sharp, graphic, a hot white core with gold edges and a crimson-ink tail
// that breaks into brush flecks. Meant for a ribbon mesh whose UV.x runs
// along the swing (0 = start, 1 = end) and UV.y across it.
// ArtStyle.spawn_slash() builds the arc and animates `progress`.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform float progress : hint_range(0.0, 1.5) = 0.6;
// Fraction of the arc the trail covers behind the leading edge.
uniform float tail_length : hint_range(0.05, 1.0) = 0.55;
uniform vec4 core_color : source_color = vec4(1.0, 0.97, 0.9, 1.0);
uniform vec4 edge_color : source_color = vec4(1.0, 0.72, 0.28, 1.0);
uniform vec4 ink_color : source_color = vec4(0.75, 0.08, 0.12, 1.0);
uniform float energy : hint_range(0.0, 16.0) = 4.0;
uniform float fleck_amount : hint_range(0.0, 1.0) = 0.5;
uniform float fade : hint_range(0.0, 1.0) = 1.0;

float fx_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float t = (progress - UV.x) / tail_length; // 0 at the head, 1 at the tail end
	if (t < 0.0 || t > 1.0) {
		discard;
	}
	float across = abs(UV.y * 2.0 - 1.0);
	// Crescent: thick near the head, tapering to a needle at the tail.
	float width = (1.0 - t) * (0.35 + 0.65 * smoothstep(0.0, 0.08, t));
	float body = 1.0 - smoothstep(width - 0.04, width, across);
	float core = 1.0 - smoothstep(width * 0.15, width * 0.4, across);
	// Brush flecks break up the tail.
	float f = fx_hash(floor(vec2(UV.x * 60.0, UV.y * 6.0)));
	float flecks = step(1.0 - fleck_amount * t, f) * step(0.4, t);
	body *= 1.0 - flecks;

	vec3 c = mix(edge_color.rgb, ink_color.rgb, smoothstep(0.25, 0.9, t));
	c = mix(c, core_color.rgb, core * (1.0 - t));
	float a = body * (1.0 - t * t) * fade;
	ALBEDO = c * energy * a;
	ALPHA = a;
}
