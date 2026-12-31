// The colour of bark, for plant_bark_body.gdshaderinc and for the far trees that
// are drawn in one piece (plant_card_body.gdshaderinc with PLANT_WHOLE).

uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform int layer = 0;                  // 0 oak, 1 pine
uniform float tile = 1.5;               // metres per repeat, along the trunk
uniform vec3 bark_tint : source_color = vec3(1.0);
uniform float bark_grey : hint_range(0.0, 1.0) = 0.0;   // wash the bark's own hue out
uniform float birch : hint_range(0.0, 1.0) = 0.0;       // white paper bark
uniform bool tint_from_instance = false;                // dead and burnt wood
uniform vec3 moss_color : source_color = vec3(0.25, 0.33, 0.12);
uniform float moss : hint_range(0.0, 1.0) = 0.35;
uniform float detail_end = 45.0;

// Noise that closes round the trunk: p.x repeats every `wrap` cells.
float bark_hash(vec2 i, float wrap) {
	vec3 q = fract(vec3(mod(i.x, wrap), i.y, wrap) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float bark_noise(vec2 p, float wrap) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(bark_hash(i, wrap), bark_hash(i + vec2(1.0, 0.0), wrap), f.x),
			mix(bark_hash(i + vec2(0.0, 1.0), wrap), bark_hash(i + vec2(1.0, 1.0), wrap), f.x), f.y);
}

// a: the bark texture here. uv: repeats round the trunk, metres along it. info: height
// over the foot, ao, seed. tint: the tree's own colour. wn: normal in the world.
// detail: 1 close by, 0 far off. m: how mossy.
vec3 bark_color(vec4 a, vec2 uv, vec3 info, vec3 tint, vec3 wn, float detail, out float m) {
	float lum = dot(a.rgb, vec3(0.299, 0.587, 0.114));
	vec3 c = mix(a.rgb, vec3(lum), bark_grey) * bark_tint * (0.85 + 0.3 * info.z);
	if (tint_from_instance) {
		float il = dot(tint.rgb, vec3(0.3333));
		vec3 hue = tint.rgb / max(max(tint.r, max(tint.g, tint.b)), 1e-3);
		c = mix(vec3(lum), a.rgb, 0.35) * hue * mix(0.35, 1.15, smoothstep(0.01, 0.06, il));
	}
	if (birch > 0.0) {
		// Pale paper, peeling in bands; thin dark dashes across it; a few rough
		// dark patches where branches were; and a cracked black foot.
		float seed = info.z * 57.0;
		float cloud = bark_noise(vec2(uv.x * 4.0, uv.y * 2.2 + seed), 4.0);
		float band = bark_noise(vec2(uv.x * 3.0, uv.y * 13.0 + seed), 3.0);
		vec3 paper = mix(vec3(0.40, 0.36, 0.30), vec3(0.60, 0.57, 0.51), cloud * 0.6 + band * 0.4) * (0.82 + 0.35 * a.a);
		paper = mix(paper, vec3(0.46, 0.31, 0.20), smoothstep(0.68, 0.9, band) * 0.35);
		float grit = detail > 0.0 ? bark_noise(vec2(uv.x * 46.0, uv.y * 70.0 + seed), 46.0) - 0.5 : 0.0;
		float dash = detail > 0.0 ? bark_noise(vec2(uv.x * 9.0, uv.y * 62.0 + seed), 9.0) - 0.16 * cloud + grit * 0.16 : 0.0;
		dash = smoothstep(0.66, 0.80, dash) * detail;
		vec2 cell = vec2(uv.x * 2.0, uv.y * 0.7 + seed);
		float row = floor(cell.y);
		cell.x += bark_hash(vec2(3.0, row), 64.0);
		vec2 at = vec2(fract(cell.x) - 0.5, fract(cell.y) - 0.3 - 0.4 * bark_hash(vec2(7.0, row), 64.0)) * vec2(0.65, 1.4);   // metres
		float rough_edge = (bark_noise(vec2(uv.x * 14.0, uv.y * 40.0 + seed), 14.0) - 0.5) * 0.09 + grit * 0.04;
		float scar = 1.0 - smoothstep(0.03, 0.085, length(at * vec2(0.55, 1.7)) + rough_edge);
		scar *= step(0.55, bark_hash(vec2(floor(cell.x), row), 2.0));
		float foot = 1.0 - smoothstep(0.1, 1.5, info.x + (bark_noise(vec2(uv.x * 7.0, uv.y * 1.6 + seed), 7.0) - 0.5) * 1.3 - a.a * 0.3 + 0.15);
		foot = max(foot, 1.0 - smoothstep(0.2, 0.5, info.x));     // the roots are all rind
		vec3 rind = a.rgb * vec3(0.55, 0.52, 0.5);
		paper = mix(paper, vec3(0.05, 0.043, 0.038), max(dash * 0.7, scar * (0.7 + 0.25 * a.a)));
		c = mix(c, mix(paper, rind, mix(foot * (1.0 - smoothstep(0.35, 0.75, a.a)), 1.0, foot * foot)), birch) * mix(1.0, 0.9 + 0.2 * info.z, birch);
	}
	// Moss on what faces the sky and around the foot, in the bark's hollows.
	m = clamp(wn.y * 0.9 + 0.2, 0.0, 1.0) + (1.0 - smoothstep(0.0, 1.6, info.x)) * 0.8;
	if (moss > 0.5) {      // on a mossy tree it climbs the trunk in patches too
		m += (moss - 0.5) * (1.9 * bark_noise(vec2(uv.x * 5.0, uv.y * 0.9 + info.z * 31.0), 5.0) + 0.5 * bark_noise(vec2(uv.x * 17.0, uv.y * 4.0), 17.0));
	}
	m = smoothstep(0.75, 1.15, m + (0.5 - a.a) * 0.5) * moss;
	float thin = max(moss - 0.5, 0.0);      // where there is this much of it, the bark's ridges and hollows show through
	c = mix(c, moss_color * mix(0.6 + lum, 0.3 + 1.1 * a.a, min(thin * 2.5, 1.0)), m * (1.0 - 0.7 * thin));
	return clamp(c * mix(0.6, 1.0, info.y), 0.0, 1.0);
}
