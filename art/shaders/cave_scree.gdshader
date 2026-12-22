shader_type spatial;
// Broken rock before the cave's mouth, in daylight: the same stone and gravel
// as inside (cave_rock.gdshader). Plain: a stone, textured from three sides.
// With APRON defined: gravel lying over the forest floor, thinning out into it.
render_mode specular_schlick_ggx;

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 sky_light = vec3(0.9, 0.95, 1.0);      // as the cave's rock (CaveModel sets it)

varying vec3 v_p;
varying vec3 v_n;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec4 mid = texture(noise_tex, v_p.zx / 17.0);
	vec4 big = texture(noise_tex, v_p.xz / 61.0);
	vec3 n = normalize(v_n);
	vec4 c;
	vec4 r;
#ifdef APRON
	c = texture(surfaces, vec3(v_p.xz / 2.7, 3.0));
	r = texture(relief, vec3(v_p.xz / 2.7, 3.0));
	vec4 c2 = texture(surfaces, vec3(v_p.xz / 1.35, 4.0));
	float t = smoothstep(0.35, 0.65, mid.r + (c2.a - c.a) * 0.5);
	c = mix(c, c2, t);
	r = mix(r, texture(relief, vec3(v_p.xz / 1.35, 4.0)), t);
	n = normalize(n + vec3(r.x * 2.0 - 1.0, 0.0, 1.0 - r.y * 2.0) * 0.9);
	// COLOR.r: how much gravel lies here. It breaks up stone by stone.
	float lie = COLOR.r * 1.9 + (mid.g - 0.5) * 0.9 + (big.r - 0.5) * 0.4 + (c.a - 0.5) * 0.35;
	ALPHA = smoothstep(0.42, 0.62, lie) * smoothstep(0.0, 0.12, COLOR.r);
#else
	vec3 w = pow(abs(n), vec3(6.0));
	w /= w.x + w.y + w.z;
	vec3 p = v_p / 2.6;
	c = texture(surfaces, vec3(p.zy, 0.0)) * w.x + texture(surfaces, vec3(p.xz, 0.0)) * w.y + texture(surfaces, vec3(p.xy, 0.0)) * w.z;
	r = texture(relief, vec3(p.zy, 0.0)) * w.x + texture(relief, vec3(p.xz, 0.0)) * w.y + texture(relief, vec3(p.xy, 0.0)) * w.z;
#endif
	ALBEDO = c.rgb * (0.72 + 0.56 * big.r) * mix(vec3(0.94, 0.98, 1.06), vec3(1.10, 0.99, 0.86), mid.b) * vec3(1.15, 1.08, 1.0) * mix(0.5, 1.0, r.w);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	// The cave's floor glows softly with baked daylight: carry that on past the
	// Wall's face and let it run out over a few metres.
	EMISSION = ALBEDO * sky_light * 0.75 * smoothstep(-282.0, -299.0, v_p.z + (mid.b - 0.5) * 6.0);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
}
