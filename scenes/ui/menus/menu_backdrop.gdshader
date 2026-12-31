shader_type canvas_item;
// The Wall: backdrop behind the in-game menus. Blurs and darkens whatever
// the game is showing to a near-black violet with violet light coming from
// the left, where the figure stands, so the world stays present but quiet.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float blur_lod = 3.0;
uniform float dim : hint_range(0.0, 1.0) = 0.86;
uniform float desaturate : hint_range(0.0, 1.0) = 0.6;
uniform vec4 tint : source_color = vec4(0.050, 0.042, 0.075, 1.0);
uniform vec4 glow : source_color = vec4(0.42, 0.29, 0.86, 1.0);
uniform float fade : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 px = SCREEN_PIXEL_SIZE * 6.0;
	float lod = blur_lod * fade;
	vec3 c = textureLod(screen_tex, uv, lod).rgb * 0.4;
	c += textureLod(screen_tex, uv + vec2(px.x, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv + vec2(-px.x, px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv + vec2(px.x, -px.y), lod).rgb * 0.15;
	c += textureLod(screen_tex, uv + vec2(-px.x, -px.y), lod).rgb * 0.15;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(lum), desaturate * fade);
	c = mix(c, tint.rgb, dim * fade);
	// Vignette.
	vec2 d = (uv - 0.5) * vec2(1.15, 1.0);
	c *= 1.0 - smoothstep(0.3, 0.9, length(d)) * 0.55 * fade;
	float light = 1.0 - smoothstep(0.0, 0.62, length((uv - vec2(0.17, 0.55)) * vec2(1.25, 0.9)));
	c += glow.rgb * light * light * 0.34 * fade;
	COLOR = vec4(c, 1.0);
}
