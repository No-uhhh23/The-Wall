shader_type canvas_item;
// The world through the eyeholes of a wooden mask (places/masks_mill.gd). on: 0 off, 1 worn.
uniform float on : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D screen : hint_screen_texture, filter_linear;

void fragment() {
	vec2 p = (SCREEN_UV - 0.5) * vec2(1.0 / SCREEN_PIXEL_SIZE.x * SCREEN_PIXEL_SIZE.y, 1.0);
	float wide = mix(2.0, 0.40, on);
	float l = length((p - vec2(-0.40, 0.0)) / vec2(1.05, 0.86));
	float r = length((p - vec2(0.40, 0.0)) / vec2(1.05, 0.86));
	float grain = sin(p.y * 90.0 + sin(p.x * 14.0) * 2.0) * 0.006;
	float hole = smoothstep(wide + 0.10, wide - 0.04, min(l, r) + grain);
	vec3 c = texture(screen, SCREEN_UV).rgb;
	float g = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(c, vec3(g * 1.05, g * 0.84, g * 0.62), 0.75 * on);
	COLOR = vec4(mix(vec3(0.018, 0.012, 0.008), c, hole), smoothstep(0.0, 0.05, on));
}
