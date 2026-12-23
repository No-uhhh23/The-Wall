shader_type canvas_item;
// Looking down a brass tube: a round picture, a little bent and fringed at its
// rim as old glass is, the inside of the barrel round it, black beyond.

uniform sampler2D screen_tex : hint_screen_texture, filter_linear, repeat_disable;
uniform float zoom = 0.0;      // 0 drawn in .. 1 drawn out
uniform float iris = 1.0;      // 0 shut .. 1 open
uniform float blur = 0.0;      // out of focus while the tubes slide

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	vec2 p = (SCREEN_UV - vec2(0.5, 0.48)) * vec2(size.x / size.y, 1.0);
	float r = length(p) / 0.445;
	vec3 c = vec3(0.004, 0.003, 0.003);
	if (r < 1.0 && r < iris * 1.02) {
		vec2 d = SCREEN_UV - vec2(0.5, 0.48);
		float bend = 1.0 - 0.045 * r * r * r * r;
		float fringe = 0.0035 * smoothstep(0.55, 1.0, r);
		vec2 mid = vec2(0.5, 0.48);
		c.r = texture(screen_tex, mid + d * (bend - fringe)).r;
		c.g = texture(screen_tex, mid + d * bend).g;
		c.b = texture(screen_tex, mid + d * (bend + fringe)).b;
		if (blur > 0.01) {
			vec3 soft = c;
			for (int i = 0; i < 14; i++) {      // an even disc
				float a = float(i) * 2.39996;
				vec2 o = vec2(cos(a), sin(a)) * sqrt((float(i) + 0.5) / 14.0) * 0.011 * blur;
				soft += textureLod(screen_tex, mid + d * bend + o * vec2(size.y / size.x, 1.0), 0.0).rgb;
			}
			c = soft / 15.0;
		}
		// good glass cuts the glare: deeper darks, fuller colour
		c = clamp(c, 0.0, 1.0);
		c = mix(c, c * c * (3.0 - 2.0 * c), 0.42) * 0.92;
		c = max(mix(vec3(dot(c, vec3(0.3, 0.59, 0.11))), c, 1.04), vec3(0.0));
		c *= mix(vec3(1.0), vec3(1.0, 0.95, 0.84), smoothstep(0.5, 1.0, r) * 0.7);
		c *= 1.0 - 0.85 * smoothstep(0.80 - zoom * 0.05, 1.0, r);
		c *= 1.0 - smoothstep(iris * 1.02 - 0.12 * (1.0 - iris) - 0.001, iris * 1.02, r) * step(iris, 0.999);
	}
	// the barrel's inside: worn brass rings catching what comes down it
	float wall = smoothstep(0.995, 1.004, r) * (1.0 - smoothstep(1.0, 1.16, r));
	float ring = 0.35 + 0.65 * pow(0.5 + 0.5 * cos((r - 1.012) * 105.0), 6.0);
	float light = 0.45 + 0.55 * dot(normalize(p + 1e-5), vec2(0.5, 0.86));
	c = mix(c, vec3(0.42, 0.27, 0.11) * ring * light * 0.8, wall);
	COLOR = vec4(c, 1.0);
}
