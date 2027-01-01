shader_type spatial;
// Everything people wear: cloth, leather, plate, gilding, stones and hair, in
// one material, so a whole piece of clothing is a single draw. The meshes
// (tools/sculpt/tailor.py) say what each point is:
//   COLOR   rgb colour, a kind / 8 (metal cloth leather glow hair gem bone satin)
//   UV      metres across the piece;  UV2 x metres to the nearest edge, y pattern + 16 * drape
//   CUSTOM0 rgb trim colour, a trim width / 2 cm
//   CUSTOM1 r sway (metres hanging free), g 1 = the trim is metal, b glow, a openness (0 = crease)
// Lighting is the shared toon model (art/shaders/include/toon_lighting) with
// the highlight set per point instead of per material. Keep the two alike.
render_mode cull_back, depth_draw_opaque;

#include "res://scenes/characters/materials/finery_sway.gdshaderinc"
#include "res://art/shaders/include/dark_floor.gdshaderinc"

// r height, g inlay; one layer per pattern
uniform sampler2DArray patterns : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
// What it is made of (tools/sculpt/fabrics.py): rg slope, b height, a tone; one layer per stuff.
// Layers 0 to 3 are the stuff itself (wool, linen, leather, plate), 4 to 6 how it has been worn.
uniform sampler2DArray fabrics : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform float made : hint_range(0.0, 1.0) = 1.0;      // 0 = bare colour, as Lily's own dress is painted
uniform vec4 sky_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.95, 0.84, 1.0);
uniform vec4 ground_color : source_color = vec4(0.46, 0.44, 0.58, 1.0);
uniform vec4 shadow_tint : source_color = vec4(0.30, 0.32, 0.52, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.95, 0.82, 1.0);
uniform float glow_energy = 3.0;
// Plain wool (armory.py WOOL, known by its hue) dyed per person; alpha 0 = as sculpted.
// the whole piece washed darker (CharacterMaterials.finery_washed)
uniform vec3 wash : source_color = vec3(1.0);
uniform vec4 second : source_color = vec4(0.0);   // shawl, apron and the like in this colour too (alpha = how much), shading kept
instance uniform vec4 dye : source_color = vec4(1.0, 1.0, 1.0, 0.0);
const vec3 WOOL = vec3(1.0, 0.607, 0.443);

varying flat float v_pat;
varying flat float v_kind;
varying vec4 v_trim;
varying vec4 v_more;
varying float v_gloss;   // highlight tightness
varying float v_spec;    // highlight strength
varying float v_rim;
varying float v_round;   // how much the light turns with the folds
varying float v_edge;    // how far the cloth itself turns away, whatever its weave does
varying flat float v_fine;
varying flat float v_wear;
varying flat float v_hang;
varying flat float v_saddle;   // cloth over a mount

// metres one tile of each pattern covers, and how deep it is cut (metres)
const float TILE[10] = float[](1.0, 0.13, 0.075, 0.036, 0.11, 0.085, 0.10, 0.16, 0.075, 0.07);
const float DEEP[10] = float[](0.0, 0.0011, 0.0022, 0.0014, 0.0005, 0.0022, 0.0013, 0.0034, 0.0011, 0.0011);

const float FINE_TILE[4] = float[](0.128, 0.11, 0.12, 0.30);
const float WEAR_TILE[3] = float[](0.80, 0.60, 0.55);

void vertex() {
	v_saddle = saddled(UV2.y);
	finery_sway(VERTEX, NORMAL, UV2.y, CUSTOM1.r, MODEL_MATRIX, TIME);
	v_pat = mod(floor(UV2.y + 0.5), 16.0);
	v_kind = floor(COLOR.a * 8.0 + 0.5);
	v_trim = CUSTOM0;
	v_more = CUSTOM1;
	v_hang = step(16.0, UV2.y + 0.5);
	v_fine = -1.0;
	v_wear = v_hang > 0.5 ? 0.0 : 1.0;
	if (v_kind == 0.0) {
		v_fine = 3.0;
		v_wear = -1.0;
	} else if (v_kind == 2.0) {
		v_fine = 2.0;
		v_wear = 2.0;
	} else if (v_kind == 1.0) {
		// pale, hardly coloured cloth is linen; everything else is wool
		float top = max(max(COLOR.r, COLOR.g), COLOR.b);
		v_fine = top > 0.72 && min(min(COLOR.r, COLOR.g), COLOR.b) > top * 0.62 ? 1.0 : 0.0;
	} else if (v_kind != 7.0) {
		v_wear = -1.0;
	}
}

// How high the surface stands (metres): the pattern, and the rounded edge band.
float relief(vec2 uv, float d, float tw, int pat) {
	if (tw > 0.0005 && d < tw) {
		float r = clamp(d / tw, 0.0, 1.0) * 2.0 - 1.0;
		return 0.0016 * sqrt(max(1.0 - r * r, 0.0));
	}
	if (pat == 0) {
		return 0.0;
	}
	return texture(patterns, vec3(uv / TILE[pat], float(pat))).r * DEEP[pat] * smoothstep(0.0, 0.003, d - tw - 0.002);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	v_edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	int kind = int(v_kind + 0.5);
	int pat = int(v_pat + 0.5);
	vec3 base = dark_floor(pow(max(COLOR.rgb, 0.0), vec3(2.2)), 0.065);
	float wool = 0.0;
	if (dye.a > 0.0 && kind == 1) {
		float top = max(max(COLOR.r, COLOR.g), max(COLOR.b, 0.001));
		wool = 1.0 - smoothstep(0.02, 0.05, distance(COLOR.rgb / top, WOOL));
		float shade = pow(top / 0.478, 2.2);
		base = mix(base, dark_floor(dye.rgb * shade, 0.065), wool * dye.a);
	}
	if (second.a > 0.0) base = mix(base, second.rgb * clamp(dot(base, vec3(0.3, 0.55, 0.15)) * 2.0, 0.25, 1.15), second.a * (1.0 - wool));
	base *= wash;
	vec3 trim = pow(max(v_trim.rgb, 0.0), vec3(2.2)) * wash;
	float d = max(UV2.x, 0.0);   // edges sampled outside their triangle can run below zero
	float tw = v_trim.a * 0.02;
	float px = max(fwidth(d), 0.00002);
	float on_trim = tw > 0.0005 ? 1.0 - smoothstep(tw - px, tw + px, d) : 0.0;
	float near = 1.0 - smoothstep(6.0, 22.0, -VERTEX.z);
	vec3 c = base;
	float metal = kind == 0 ? 1.0 : 0.0;
	if (pat > 0) {
		vec2 p = texture(patterns, vec3(UV / TILE[pat], float(pat))).rg;
		float clear = smoothstep(0.0, 0.003, d - tw - 0.002);   // patterns stop short of the edge
		if (pat == 1 || pat == 4 || pat == 9) {
			float a = p.g * clear;
			c = mix(c, trim, a * (kind == 0 ? 0.85 : 0.6));
			metal = max(metal, a * v_more.g * 0.8);
		} else {
			c *= mix(1.0, 0.62 + 0.5 * p.r, clear);
			c = mix(c, trim, p.g * clear * 0.55);
		}
	}
	// The stuff: its weave or grain, and what wearing it has done.
	vec4 fine = vec4(0.5);
	vec4 worn = vec4(0.5);
	float lace = 0.0;     // stitches and braid stand up by this slope along the edge
	float clean = 1.0 - on_trim;
	if (v_fine >= 0.0 && made > 0.0) {
		float much = pat == 0 ? 1.0 : (pat == 4 || pat == 5 || pat == 1 ? 0.5 : 0.0);
		fine = mix(vec4(0.5), texture(fabrics, vec3(UV / FINE_TILE[int(v_fine + 0.5)], v_fine)), much * made * clean);
	}
	if (v_wear >= 0.0 && made > 0.0) {
		worn = mix(vec4(0.5), texture(fabrics, vec3(UV / WEAR_TILE[int(v_wear + 0.5)], v_wear + 4.0)), made * mix(0.35, 1.0, clean));
	}
	c *= (1.0 + (fine.a - 0.5) * 1.5) * (1.0 + (worn.a - 0.5) * 1.7);
	if (kind == 1 || kind == 2) {
		// a free hem has dragged through the dust
		float low = made * v_hang * clean * smoothstep(0.10, 0.0, d + (worn.a - 0.5) * 0.12) * smoothstep(0.15, 0.4, v_more.r);
		c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(0.95, 0.80, 0.62) + vec3(0.018, 0.013, 0.008), low * 0.55);
	}
	// Which way the edge runs, to lay stitches along it.
	vec2 ux = dFdx(UV);
	vec2 uy = dFdy(UV);
	vec2 across = vec2(dFdx(d) * uy.y - dFdy(d) * ux.y, dFdy(d) * ux.x - dFdx(d) * uy.x);
	float along = abs(across.x) > abs(across.y) ? UV.y : UV.x;
	float thread = max(fwidth(along), 0.00002);
	if (made > 0.0 && tw > 0.0025 && (kind == 1 || kind == 2 || kind == 7)) {
		// a row of thread inside the trim: 7 mm stitches, 3 mm apart
		float s = abs(fract(along / 0.010) - 0.5) * 0.010;
		float st = (1.0 - smoothstep(0.0033, 0.0033 + thread, s)) * (1.0 - smoothstep(0.0007, 0.0007 + px, abs(d - tw - 0.0095)));
		float hole = (1.0 - smoothstep(0.0045, 0.0045 + thread, s)) * (1.0 - smoothstep(0.0016, 0.0016 + px, abs(d - tw - 0.0095)));
		float seen = near * made * (1.0 - smoothstep(0.004, 0.010, thread));
		c *= 1.0 - 0.35 * hole * seen;
		c = mix(c, mix(base, trim, 0.7) * 1.1, st * seen);
	}
	if (tw > 0.0005) {
		if (made > 0.0 && kind != 0) {
			// The trim is braid: cords laid aslant, dark between them, thread of gold or of wool.
			float cord = fract(along / 0.0075 + abs(d / tw - 0.5) * 1.1);
			float far = 1.0 - smoothstep(0.0022, 0.0055, thread);
			float bump = sin(cord * PI);
			trim *= mix(1.0, 0.62 + 0.55 * bump, far * made * near);
			lace = cos(cord * PI) * 0.55 * far * on_trim * made;
		}
		// The edge: a raised, rounded band, then a fine dark line.
		c = mix(c, trim, on_trim);
		metal = mix(metal, v_more.g, on_trim);
		float seam = 1.0 - smoothstep(0.0, 0.0007 + px, abs(d - tw - 0.0006));
		c *= 1.0 - 0.6 * seam * near;
		// and a second, hairline echo inside it
		float echo = 1.0 - smoothstep(0.0003, 0.0003 + px, abs(d - tw - 0.0042));
		c = mix(c, trim, echo * 0.65 * near * step(0.0025, tw));
	} else if (kind == 0) {
		c *= 1.0 + 0.35 * (1.0 - smoothstep(0.0, 0.0018 + px, d));   // a worn, bright edge
	}
	if (near > 0.01 && (pat > 0 || d < tw + 0.004 || made > 0.0)) {
		// Slopes from neighbouring points of the pattern, not of the screen:
		// screen differences come in 2 x 2 blocks and sparkle.
		float h0 = relief(UV, d, tw, pat);
		float hx = (relief(UV + dFdx(UV), d + dFdx(d), tw, pat) - h0) * near;
		float hy = (relief(UV + dFdy(UV), d + dFdy(d), tw, pat) - h0) * near;
		// The stuff brings its slopes ready made. Folds count for less on plate and hide.
		vec2 lean = (fine.rg - 0.5) * 2.0 + (worn.rg - 0.5) * 2.0;
		lean += (abs(across.x) > abs(across.y) ? vec2(0.0, 1.0) : vec2(1.0, 0.0)) * lace;
		hx += dot(lean, ux) * near;
		hy += dot(lean, uy) * near;
		vec3 dpx = dFdx(VERTEX);
		vec3 dpy = dFdy(VERTEX);
		vec3 r1 = cross(dpy, NORMAL);
		vec3 r2 = cross(NORMAL, dpx);
		float det = dot(dpx, r1);
		vec3 g = sign(det) * (hx * r1 + hy * r2);
		float most = abs(det) * 0.8;
		vec3 bent = abs(det) * NORMAL - clamp(g, vec3(-most), vec3(most));
		float len = length(bent);
		if (len > 1e-12) {
			NORMAL = bent / len;
		}
	}
	vec3 wr = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float fres = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 emit = vec3(0.0);
	v_gloss = 12.0;
	v_spec = 0.03;
	v_rim = 0.3;
	v_round = kind == 1 || kind == 2 || kind == 7 ? made * (1.0 - metal) : 0.0;
	if (kind == 1) {
		// the nap of the wool catches light where it turns away
		c *= 1.0 + 0.35 * fres * fres * v_round;
	}
	if (metal > 0.01) {
		// Sky above, a hot horizon, dark ground: the painted sheen of a sword.
		float y = wr.y;
		vec3 env = mix(ground_color.rgb, horizon_color.rgb, smoothstep(-0.45, -0.02, y));
		env = mix(env, sky_color.rgb, smoothstep(0.05, 0.6, y));
		float hy = (y - 0.05) * 7.0;
		float line = exp(-hy * hy);
		vec3 m = c * (env * 1.2 + horizon_color.rgb * line * 0.65);
		c = mix(c, m, metal);
		emit += c * line * 0.10 * metal;
		v_gloss = mix(v_gloss, 80.0, metal);
		// Blackened metal glints less, or the glint reads as white paint.
		v_spec = mix(v_spec, mix(0.3, 1.3, smoothstep(0.02, 0.25, dot(c, vec3(0.3, 0.6, 0.1)))), metal);
		v_rim = mix(v_rim, 0.5, metal);
	}
	if (kind == 4) {
		// Hair: one soft ring of light that follows the curve of the head.
		vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		float jag = sin(UV.x * 900.0) * 0.05;
		float ring = 1.0 - smoothstep(0.03, 0.13, abs(wn.y - 0.42 + jag));
		c = c * (0.82 + 0.3 * smoothstep(-0.5, 0.8, wn.y)) + (c + 0.04) * ring * 0.7;
		v_rim = 0.55;
	} else if (kind == 2) {
		// polished on the high places of the grain, dull in its creases and where it is scuffed
		v_gloss = 26.0;
		v_spec = 0.16 * (1.0 - metal) * mix(1.0, 0.5 + 1.6 * fine.b, made) ;
		v_spec += 1.2 * metal;
	} else if (kind == 7) {
		// Satin: a slow sheen toward the edges.
		c *= mix(1.0, 0.8 + 0.75 * fres * fres + 0.25 * smoothstep(0.0, 0.7, wr.y), 1.0 - metal);
		v_gloss = mix(18.0, v_gloss, metal);
		v_spec = max(v_spec, 0.16);
	} else if (kind == 5) {
		c = c * (0.35 + 1.1 * smoothstep(-0.2, 0.9, wr.y)) + c * fres;
		v_gloss = 120.0;
		v_spec = 2.0;
	} else if (kind == 6) {
		v_gloss = 40.0;
		v_spec = 0.5;
	}
	c *= mix(vec3(0.24, 0.20, 0.30), vec3(1.0), smoothstep(0.15, 0.95, v_more.a));
	emit += base * v_more.b * glow_energy * (0.85 + 0.15 * sin(TIME * 2.0 + UV.y * 30.0));
	// Cloth over a mount lies flat and wide: seen from the side all of it would light up as an edge.
	v_rim *= 1.0 - 0.85 * v_saddle;
	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = emit;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float x = ndl + 0.1;
	float amount = max(smoothstep(-0.08, 0.08, x), smoothstep(-0.53, -0.37, x) * 0.45);
	float fade = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	amount *= LIGHT_IS_DIRECTIONAL ? smoothstep(0.299, 0.701, ATTENUATION) : ATTENUATION;
	if (LIGHT_IS_DIRECTIONAL) amount *= smoothstep(0.02, 0.26, ndl);   // own shade, as in toon_lighting: the shadow map alone leaves a weave of dots
	// Cloth shades softly round every fold, on top of the drawn edge between light and shade.
	amount *= mix(1.0, 0.62 + 0.50 * clamp(ndl, 0.0, 1.0), v_round);
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lc * (vec3(amount) + shadow_tint.rgb * 0.25 * fade * (1.0 - amount));
	float s = pow(max(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0), v_gloss);
	// Metal, gems and hard leather glint in a crisp shape; cloth only lightens softly.
	s = mix(s * s * 0.5, smoothstep(0.42, 0.58, s), smoothstep(0.2, 0.5, v_spec)) * v_spec * amount;
	float rim = mix(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), v_edge, v_round);   // or every thread at the rim lights up by itself
	rim = smoothstep(0.74, 0.88, rim) * mix(fade, amount, 0.7) * v_rim;
	SPECULAR_LIGHT += lc * (vec3(s) + rim_color.rgb * rim);
}
