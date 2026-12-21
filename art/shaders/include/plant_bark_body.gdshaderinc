// Body shared by plant_bark.gdshader and plant_bark_toon.gdshader: trunks,
// branches, roots and logs with photo bark. One colour and one normal read.
// UV.x = repeats around the trunk, UV.y = metres along it. UV2 and CUSTOM0.g
// as in plant_card_body.

#include "res://art/shaders/include/plant_motion.gdshaderinc"

uniform sampler2DArray albedo_height : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_rough : filter_linear_mipmap_anisotropic, repeat_enable;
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

varying vec4 v_info;   // height over the foot, ao, seed, shown

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec2 fade = plant_lod(origin);
	// Roots lie on the slope the tree stands on (PlantField.ground).
	vec2 off = VERTEX.xz - origin.xz;
	float low = 1.0 - smoothstep(0.8, 2.2, VERTEX.y - origin.y);
	if (low > 0.0) {
		vec2 part = off * off / max(dot(off, off), 1e-4);
		float rise = part.x * (off.x > 0.0 ? INSTANCE_CUSTOM.x : INSTANCE_CUSTOM.y) + part.y * (off.y > 0.0 ? INSTANCE_CUSTOM.z : INSTANCE_CUSTOM.w);
		VERTEX.y += clamp(rise, -1.2, 1.2) * length(off) * low;
	}
	v_info = vec4(VERTEX.y - origin.y, CUSTOM0.g, fract(dot(origin.xz, vec2(0.371, 0.593))), 1.0);
	// Bark swaps mid-way through the leaves' hand-over, so one LOD always shows.
	if (fade.x <= 0.5 || fade.y < 0.5) {
		VERTEX = origin;
	} else {
		VERTEX = plant_move(VERTEX, origin, length(MODEL_MATRIX[1].xyz), UV2.x, UV2.y, 0.0);
	}
}

void fragment() {
	vec2 uv = vec2(UV.x, -UV.y / tile) + vec2(v_info.z * 3.0, v_info.z * 7.0);
	vec4 a = texture(albedo_height, vec3(uv, float(layer)));
	vec3 nn = NORMAL;
	float detail = 1.0 - smoothstep(detail_end * 0.6, detail_end, length(VERTEX));
	float rough = 0.9;
	if (detail > 0.0) {
		vec4 t = texture(normal_rough, vec3(uv, float(layer)));
		vec2 xy = (t.rg * 2.0 - 1.0) * detail * 1.2;
		// Which way the bark runs here, whichever way the limb points.
		vec3 px = cross(dFdy(VERTEX), nn);
		vec3 py = cross(nn, dFdx(VERTEX));
		vec2 ux = dFdx(uv);
		vec2 uy = dFdy(uv);
		vec3 tx = px * ux.x + py * uy.x;
		vec3 ty = px * ux.y + py * uy.y;
		float far = max(dot(tx, tx), dot(ty, ty));
		xy *= 1.0 - 0.65 * birch * smoothstep(0.3, 1.1, v_info.x);   // paper bark is smooth
		if (far > 0.0) {
			nn = normalize(nn + (tx * xy.x - ty * xy.y) * inversesqrt(far) * (dot(cross(dFdx(VERTEX), dFdy(VERTEX)), nn) < 0.0 ? -1.0 : 1.0));
		}
		rough = mix(0.9, t.b, detail);
	}
	float lum = dot(a.rgb, vec3(0.299, 0.587, 0.114));
	vec3 c = mix(a.rgb, vec3(lum), bark_grey) * bark_tint * (0.85 + 0.3 * v_info.z);
	if (tint_from_instance) {
		float il = dot(COLOR.rgb, vec3(0.3333));
		vec3 hue = COLOR.rgb / max(max(COLOR.r, max(COLOR.g, COLOR.b)), 1e-3);
		c = mix(vec3(lum), a.rgb, 0.35) * hue * mix(0.35, 1.15, smoothstep(0.01, 0.06, il));
	}
	if (birch > 0.0) {
		// Pale paper, peeling in bands; thin dark dashes across it; a few rough
		// dark patches where branches were; and a cracked black foot.
		float seed = v_info.z * 57.0;
		float cloud = bark_noise(vec2(UV.x * 4.0, UV.y * 2.2 + seed), 4.0);
		float band = bark_noise(vec2(UV.x * 3.0, UV.y * 13.0 + seed), 3.0);
		vec3 paper = mix(vec3(0.40, 0.36, 0.30), vec3(0.60, 0.57, 0.51), cloud * 0.6 + band * 0.4) * (0.82 + 0.35 * a.a);
		paper = mix(paper, vec3(0.46, 0.31, 0.20), smoothstep(0.68, 0.9, band) * 0.35);
		float grit = detail > 0.0 ? bark_noise(vec2(UV.x * 46.0, UV.y * 70.0 + seed), 46.0) - 0.5 : 0.0;
		float dash = detail > 0.0 ? bark_noise(vec2(UV.x * 9.0, UV.y * 62.0 + seed), 9.0) - 0.16 * cloud + grit * 0.16 : 0.0;
		dash = smoothstep(0.66, 0.80, dash) * detail;
		vec2 cell = vec2(UV.x * 2.0, UV.y * 0.7 + seed);
		float row = floor(cell.y);
		cell.x += bark_hash(vec2(3.0, row), 64.0);
		vec2 at = vec2(fract(cell.x) - 0.5, fract(cell.y) - 0.3 - 0.4 * bark_hash(vec2(7.0, row), 64.0)) * vec2(0.65, 1.4);   // metres
		float rough_edge = (bark_noise(vec2(UV.x * 14.0, UV.y * 40.0 + seed), 14.0) - 0.5) * 0.09 + grit * 0.04;
		float scar = 1.0 - smoothstep(0.03, 0.085, length(at * vec2(0.55, 1.7)) + rough_edge);
		scar *= step(0.55, bark_hash(vec2(floor(cell.x), row), 2.0));
		float foot = 1.0 - smoothstep(0.1, 1.5, v_info.x + (bark_noise(vec2(UV.x * 7.0, UV.y * 1.6 + seed), 7.0) - 0.5) * 1.3 - a.a * 0.3 + 0.15);
		foot = max(foot, 1.0 - smoothstep(0.2, 0.5, v_info.x));     // the roots are all rind
		vec3 rind = a.rgb * vec3(0.55, 0.52, 0.5);
		paper = mix(paper, vec3(0.05, 0.043, 0.038), max(dash * 0.7, scar * (0.7 + 0.25 * a.a)));
		c = mix(c, mix(paper, rind, mix(foot * (1.0 - smoothstep(0.35, 0.75, a.a)), 1.0, foot * foot)), birch) * mix(1.0, 0.9 + 0.2 * v_info.z, birch);
	}
	// Moss on what faces the sky and around the foot, in the bark's hollows.
	vec3 wn = (INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz;
	float m = clamp(wn.y * 0.9 + 0.2, 0.0, 1.0) + (1.0 - smoothstep(0.0, 1.6, v_info.x)) * 0.8;
	m = smoothstep(0.75, 1.15, m + (0.5 - a.a) * 0.5) * moss;
	c = mix(c, moss_color * (0.6 + lum), m);
	float ao = v_info.y * mix(0.6, 1.0, a.a);
	ALBEDO = clamp(c * mix(0.6, 1.0, v_info.y), 0.0, 1.0);
	NORMAL = nn;
	AO = ao;
	AO_LIGHT_AFFECT = 0.35;
	ROUGHNESS = mix(rough, 0.95, m);
#ifdef PLANT_TOON
	SPECULAR = 0.0;
	v_paint = a.a;
#else
	SPECULAR = 0.3;
#endif
}
