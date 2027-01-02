shader_type canvas_item;
// The Wall: turns a map picture into an old survey on paper. Warm paper
// tone, ink on edges (for the outpost photograph), soft grain and a burnt
// vignette at the sheet's edges.

uniform float ink_edges : hint_range(0.0, 2.0) = 0.0;
uniform float paper_mix : hint_range(0.0, 1.0) = 0.25;
uniform float posterize : hint_range(0.0, 16.0) = 0.0;
uniform vec4 paper : source_color = vec4(0.86, 0.78, 0.62, 1.0);
uniform vec4 ink : source_color = vec4(0.22, 0.15, 0.11, 1.0);
uniform float edge_burn : hint_range(0.0, 1.0) = 0.55;
uniform vec2 grain_pos = vec2(0.0);      // where this sheet lies on the main one, for a chart of several
uniform vec2 grain_size = vec2(1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec3 c = texture(TEXTURE, UV).rgb;
	if (ink_edges > 0.0) {
		vec2 px = TEXTURE_PIXEL_SIZE * 1.5;
		float l = dot(texture(TEXTURE, UV - vec2(px.x, 0)).rgb, vec3(0.333));
		float r = dot(texture(TEXTURE, UV + vec2(px.x, 0)).rgb, vec3(0.333));
		float u = dot(texture(TEXTURE, UV - vec2(0, px.y)).rgb, vec3(0.333));
		float d = dot(texture(TEXTURE, UV + vec2(0, px.y)).rgb, vec3(0.333));
		float e = clamp((abs(l - r) + abs(u - d)) * 3.0 * ink_edges, 0.0, 1.0);
		if (posterize > 0.0) c = floor(c * posterize + 0.5) / posterize;
		c = mix(c, ink.rgb, e * 0.75);
	}
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, paper.rgb * (0.45 + 0.7 * lum), paper_mix);
	// Paper fibres.
	vec2 on = grain_pos + UV * grain_size;
	float g = hash(floor(on * 900.0)) * 0.5 + hash(floor(on * 260.0)) * 0.5;
	c *= 0.95 + 0.07 * g;
	// Burnt edges of the sheet.
	vec2 q = abs(UV - 0.5) * 2.0;
	float edge = smoothstep(0.82, 1.0, max(q.x, q.y));
	c = mix(c, c * vec3(0.55, 0.45, 0.35), edge * edge_burn);
	COLOR = vec4(c, 1.0);
}
