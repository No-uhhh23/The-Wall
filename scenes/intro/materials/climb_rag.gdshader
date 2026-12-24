shader_type spatial;
// The rags tied to the stakes on the climb's pillars: madder-red cloth, bleached by years of sun, torn
// along its edges and end. UV: across, along from the knot. COLOR = dye.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying float v_id;

void vertex() {
	v_id = fract((MODEL_MATRIX * vec4(VERTEX, 1.0)).y * 0.013);
	float w = UV.y * UV.y;
	float a = TIME * 5.2 - UV.y * 6.5 + VERTEX.x * 0.4;
	VERTEX.y += w * (0.10 * sin(a) + 0.05 * sin(a * 1.9 + 1.0));
	VERTEX.x += w * 0.09 * sin(a * 0.8 + 2.0);
	NORMAL = normalize(NORMAL + vec3(0.0, 0.45 * cos(a) * UV.y, 0.25 * sin(a * 0.8)));
}

void fragment() {
	vec4 big = texture(noise_tex, UV * vec2(0.21, 0.33) + v_id * 7.0);
	vec4 fine = texture(noise_tex, UV * vec2(0.7, 2.1) + v_id * 3.0);
	float side = min(UV.x, 1.0 - UV.x) * 1.5;
	float threads = texture(noise_tex, vec2(UV.x * 3.1 + v_id, UV.y * 0.12)).g;
	float nibble = texture(noise_tex, vec2(UV.x * 0.3 + v_id, UV.y * 2.3)).b;
	if (side < (nibble - 0.40) * 0.42 || 1.0 - UV.y < (threads - 0.30) * 0.55) discard;
	vec3 c = COLOR.rgb;
	c = mix(c, vec3(0.46, 0.33, 0.25), (0.15 + 0.45 * smoothstep(0.3, 0.8, big.g)) * (0.5 + 0.5 * UV.y));
	c *= 0.62 + 0.62 * fine.r;
	float weave = sin(UV.x * 230.0) * sin(UV.y * 620.0);
	c *= 1.0 + 0.16 * weave * (1.0 - smoothstep(0.002, 0.008, fwidth(UV.x)));
	c *= mix(0.45, 1.0, smoothstep(0.0, 0.16, UV.y));       // gathered in the knot
	ALBEDO = c;
	BACKLIGHT = c * 0.55;
	ROUGHNESS = 1.0;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
