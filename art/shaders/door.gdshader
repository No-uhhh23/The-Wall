shader_type spatial;
// The town's doors (scripts/outpost/town/doors/): one material for a whole
// leaf, so a door is one draw. The mesh says what each piece is:
//   COLOR.rgb  its colour (sRGB)      COLOR.a  what it is made of (KIND in door_mesh.gd)
//   UV         metres, x along the grain, moved about so no two boards match
//   UV2        x < -0.5: plain, y = how worn the edge is (1 on a bevel)
//              x 0..1:  the carving at this place in the motif sheet
//              x >= 2:  a carved border, x - 2 along it, y in the band sheet
// Soft toon light as everywhere.

#define TOON_GLOSS
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D motifs : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bands : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float carve_depth = 0.034;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_local;
varying float v_inside;     // 1 on the face towards the room

void vertex() {
	v_local = VERTEX;
	v_inside = step(NORMAL.z, -0.5);
}

// Height of the grain at p (x along, y across, metres): rings cut lengthwise,
// bent round knots, with the slow scallops of an adze over them.
float grain(vec2 p, out float late, out float knot) {
	vec2 cell = floor(vec2(p.x / 0.9, p.y / 0.31));
	vec2 k = (cell + 0.25 + 0.5 * vec2(sn_hash(cell + 3.1), sn_hash(cell + 7.7))) * vec2(0.9, 0.31);
	float has = step(0.62, sn_hash(cell + 11.3));
	vec2 d = (p - k) * vec2(0.42, 1.0);
	float r = length(d);
	float near = has * exp(-r * r * 900.0);
	float across = p.y + (sn_noise(vec2(p.x * 1.1, p.y * 5.0)) - 0.5) * 0.05 + (sn_noise(vec2(p.x * 5.0, p.y * 11.0)) - 0.5) * 0.007
		+ near * 0.03 * sign(d.y);
	float rings = across / 0.0125;
	float w = fwidth(rings);
	float f = fract(rings + sn_noise(vec2(p.x * 0.4, across * 30.0)) * 0.8);
	late = mix(0.35, smoothstep(0.3, 0.85, f) * (1.0 - smoothstep(0.93, 1.0, f)), 1.0 - smoothstep(0.25, 0.7, w));
	knot = has * (1.0 - smoothstep(0.012, 0.022, r + 0.006 * sn_noise(p * 90.0)));
	float adze = sn_noise(vec2(p.x * 7.0 + sn_noise(p * 3.0) * 2.0, p.y * 9.0));
	return late * 0.0011 + adze * 0.0042 - knot * 0.002;
}

// Tilts n by a slope known along the screen axes of a coordinate.
vec3 tilt(vec3 n, vec3 pos, vec2 uv, vec2 slope) {
	vec3 px = dFdx(pos);
	vec3 py = dFdy(pos);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 r1 = cross(py, n);
	vec3 r2 = cross(n, px);
	float det = dot(px, r1);
	float dhx = dot(slope, ux);
	float dhy = dot(slope, uy);
	vec3 g = sign(det) * (dhx * r1 + dhy * r2);
	return normalize(abs(det) * n - g);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 tint = pow(COLOR.rgb, vec3(2.2));
	float kind = COLOR.a;
	bool wood = kind > 0.9;
	bool painted = kind > 0.7 && kind < 0.9;
	bool iron = kind > 0.5 && kind < 0.7;
	bool brass = kind > 0.3 && kind < 0.5;
	bool glass = kind < 0.3;
	if (wood && v_inside > 0.5) tint *= 1.2;      // no rain in here to darken it
	bool old_paint = painted;
	if (old_paint) {      // earth pigments, years of sun
		float grey = dot(tint, vec3(0.3, 0.55, 0.15));
		tint = mix(tint, vec3(grey) * vec3(1.08, 1.0, 0.86), 0.26) * 1.05;
	}
	vec3 n = NORMAL;
	float wear = UV2.x < -0.5 ? UV2.y : 0.0;
	bool in_motif = UV2.x > -0.5 && UV2.x < 1.5;
	bool in_band = UV2.x >= 1.5;
	float dist = length(VERTEX);
	float big = sn_fbm(v_local.xy * 1.7 + 3.0);

	// ---- carving
	float cut = 0.6;       // height of the relief, 0.6 = flat face
	if (in_motif || in_band) {
		vec2 muv = in_motif ? UV2 : vec2(UV2.x - 2.0, UV2.y);
		vec2 res = in_motif ? vec2(3072.0, 2304.0) : vec2(1024.0, 1024.0);
		vec2 gx = dFdx(muv);
		vec2 gy = dFdy(muv);
		float o = 1.3;
		float h0 = in_motif ? textureGrad(motifs, muv, gx, gy).r : textureGrad(bands, muv, gx, gy).r;
		vec2 e = o / res;
		float hu = in_motif ? textureGrad(motifs, muv + vec2(e.x, 0.0), gx, gy).r : textureGrad(bands, muv + vec2(e.x, 0.0), gx, gy).r;
		float hv = in_motif ? textureGrad(motifs, muv + vec2(0.0, e.y), gx, gy).r : textureGrad(bands, muv + vec2(0.0, e.y), gx, gy).r;
		cut = h0;
		n = tilt(n, VERTEX, muv, clamp(vec2(hu - h0, hv - h0) / e, -40.0, 40.0) * carve_depth);
	}
	float hollow = 1.0 - smoothstep(0.16, 0.5, cut);
	float proud = smoothstep(0.72, 0.95, cut);

	// ---- grain
	vec3 col = tint;
	v_gloss = 0.0;
	float rough = 0.85;
	float metal = 0.0;
	if (wood) tint *= 1.4;
	if (wood || painted) {
		float late;
		float knot;
		float l2;
		float k2;
		float h = grain(UV, late, knot);
		float near = 1.0 - smoothstep(6.0, 16.0, dist);
		if (near > 0.0) {
			float e = 0.002;
			vec2 s = vec2(grain(UV + vec2(e, 0.0), l2, k2) - h, grain(UV + vec2(0.0, e), l2, k2) - h) / e;
			n = tilt(n, VERTEX, UV, clamp(s, -0.8, 0.8) * near * (painted ? 0.55 : 0.9));
		}
		float streak = sn_fbm(vec2(UV.x * 0.9, UV.y * 26.0));
		float tone = (0.72 + 0.5 * streak) * (1.0 - late * 0.3) * (1.0 - knot * 0.55);
		// split and thirsty along the grain
		float crack = smoothstep(0.80, 0.86, sn_noise(vec2(UV.x * 1.6, UV.y * 85.0))) * smoothstep(0.55, 0.75, sn_noise(vec2(UV.x * 1.1 + 9.0, UV.y * 9.0)));
		vec3 bare = wood ? tint : mix(vec3(0.26, 0.16, 0.095), vec3(0.36, 0.29, 0.22), big);
		col = bare * tone;
		if (painted) {
			// paint goes first from edges, ridges, the foot and where hands push
			float chip = sn_fbm(vec2(UV.x * 7.0, UV.y * 34.0)) * 0.62 + sn_noise(UV * 60.0) * 0.14 + big * 0.24;
			float thin = (wear * 0.42 + proud * 0.1 + (1.0 - smoothstep(0.1, 0.7, v_local.y)) * 0.16 + late * 0.06) * (1.0 - 0.5 * v_inside);
			float on = 1.0 - smoothstep(0.66, 0.72, chip + thin - (in_motif || in_band ? 0.12 : 0.0));
			vec3 coat = tint * (0.86 + 0.26 * streak) * (1.0 - late * 0.1);
			col = mix(col, coat, on);
			v_gloss = on * 0.18;
			rough = mix(0.85, 0.62, on);
		} else {
			col = mix(col, vec3(dot(col, vec3(0.34))) * vec3(1.16, 1.08, 0.98), 0.28 * big);
			col *= 1.0 + 0.22 * wear + 0.2 * proud;
			v_gloss = 0.06 + 0.12 * proud;
		}
		col *= 1.0 - crack * 0.6;
	} else if (iron) {
		float ham = sn_noise(UV * 46.0) * 0.6 + sn_noise(UV * 95.0 + 5.0) * 0.4;
		float rust = smoothstep(0.52, 0.8, sn_fbm(UV * 9.0 + 2.0) + 0.1 * (1.0 - wear));
		col = tint * (0.72 + 0.5 * ham) * (1.0 + 0.6 * wear);
		col = mix(col, vec3(0.20, 0.085, 0.035) * (0.7 + 0.6 * ham), rust * 0.6);
		n = normalize(n + (vec3(sn_noise(UV * 46.0 + 0.4), sn_noise(UV.yx * 46.0 + 7.0), 0.5) - 0.5) * 0.22);
		v_gloss = (0.35 + 0.65 * wear) * (1.0 - rust);
		rough = 0.5;
		metal = 0.35;
	} else if (brass) {
		float dull = sn_fbm(UV * 14.0);
		col = tint * (0.7 + 0.45 * dull) * (1.0 + 0.35 * wear + 0.3 * proud);
		col = mix(col, vec3(0.13, 0.2, 0.15), smoothstep(0.62, 0.8, dull) * 0.25 + hollow * 0.3);
		v_gloss = 1.0;
		rough = 0.35;
		metal = 0.5;
	} else {
		// old glass: bubbles, a wave in it, a lamp somewhere behind
		float wavy = sn_fbm(UV * 11.0);
		col = tint * (0.45 + 0.5 * wavy);
		n = normalize(n + (vec3(sn_noise(UV * 13.0), sn_noise(UV * 13.0 + 31.0), 0.5) - 0.5) * 0.25);
		v_gloss = 1.4;
		rough = 0.15;
		EMISSION = tint * (0.18 + 0.5 * wavy) * 0.55;
	}
	// dirt in every hollow, mud at the foot
	if (!glass) {
		col *= mix(1.0, 0.36, hollow);
		float foot = (1.0 - smoothstep(0.05, 0.5, v_local.y + big * 0.25)) * 0.35;
		col = mix(col, vec3(0.11, 0.085, 0.06), foot);
	}
	v_paint = sn_fbm(v_local.xy * 3.0 + v_local.z);
	col *= 0.93 + 0.14 * v_paint;
	NORMAL = n;
	ALBEDO = col;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = 0.25;
}      // FIRST_PASS
}
