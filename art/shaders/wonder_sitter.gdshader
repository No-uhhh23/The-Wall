shader_type spatial;
// The traveller who sat down, and their pack (scripts/wonders/small/sat_down.gd, tools/sculpt/sat_down.py).
// COLOR.r = openness, g = what it is made of (id / 8), b = how pale this piece is, a = whether the cloth still
// holds there: under 0.5 it is gone, thread by thread. UV = metres along the threads.
// What settles in this land (snow, sand, moss) comes from beyond_remains.gd, as for every other carcass.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 wool : source_color = vec3(0.20, 0.20, 0.16);         // the cloak
uniform vec3 coat : source_color = vec3(0.175, 0.135, 0.10);
uniform vec3 trousers : source_color = vec3(0.17, 0.155, 0.14);
uniform vec3 leather : source_color = vec3(0.15, 0.085, 0.05);
uniform vec3 canvas : source_color = vec3(0.25, 0.205, 0.145);
uniform vec3 dry : source_color = vec3(0.63, 0.56, 0.43);
uniform vec3 stain : source_color = vec3(0.27, 0.19, 0.12);
uniform vec3 ground : source_color = vec3(0.2, 0.19, 0.12);          // the land it lies on, right there
uniform vec3 growth : source_color = vec3(0.17, 0.23, 0.07);
uniform float growth_amount : hint_range(0.0, 1.0) = 0.4;
uniform vec3 cover : source_color = vec3(0.8, 0.84, 0.9);           // snow, sand or ash
uniform float cover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float frost : hint_range(0.0, 1.0) = 0.0;                   // rime on every edge, only where it is that cold
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
varying vec3 v_o;
varying vec3 v_n;
varying vec3 v_up;

float tri(vec3 p, vec3 n) {
	p = mat3(vec3(0.36, 0.48, -0.80), vec3(-0.80, 0.60, 0.0), vec3(0.48, 0.64, 0.60)) * p;      // off the axes, or the noise shows its squares
	vec3 w = n * n; w /= w.x + w.y + w.z;
	return sn_noise(p.zy) * w.x + sn_noise(p.xz + 7.0) * w.y + sn_noise(p.xy + 13.0) * w.z;
}

void vertex() {
	v_o = VERTEX;
	v_n = NORMAL;
	v_up = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// what lies on top has some thickness of its own
	VERTEX.y += 0.007 * cover_amount * smoothstep(0.55, 0.95, v_up.y) * step(COLOR.g, 0.80) * step(0.1, COLOR.g);
}

void fragment() {
	vec3 n = normalize(v_n);
	float side = FRONT_FACING ? 1.0 : -1.0;
	int kind = int(COLOR.g * 8.0 + 0.5);
	float cav = COLOR.r;
	float tone = COLOR.b;
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(3.0, 11.0, away);
	float broad = tri(v_o * 7.0, n);
	float mid = tri(v_o * 31.0 + 4.0, n);
	float fine = mix(0.5, tri(v_o * 170.0, n), near);
	float h = 0.0;
	float rough = 0.95;
	float shine = 0.2;
	float torn = 0.0;            // 1 at the very edge of a tear
	vec3 c;
	if (kind == 0) {             // bone: ivory on the crown, brown where it stayed wet, cracked by frost
		float vein = abs(tri(v_o * vec3(62.0, 48.0, 62.0) + mid * 1.1, n) - 0.5);
		float crack = (1.0 - smoothstep(0.0, 0.035, vein)) * smoothstep(0.62, 0.80, tri(v_o * 13.0 + 31.0, n));
		float pores = smoothstep(0.66, 0.84, tri(v_o * 230.0 + 9.0, n)) * smoothstep(0.35, 0.65, broad) * near;
		c = dry * (0.62 + 0.30 * tone + 0.20 * mid + 0.10 * fine);
		c = mix(c, stain * 1.15, clamp(smoothstep(0.38, 0.86, broad * 0.55 + mid * 0.22 + (1.0 - cav) * 0.62 + (0.6 - tone) * 0.4), 0.0, 1.0) * 0.82);
		c = mix(c, stain * 0.32, max(crack * 0.75, pores * 0.45) * (0.25 + 0.75 * near));
		c = mix(c, stain * 0.10, smoothstep(0.46, 0.10, cav) * 0.94);
		h = mid * 0.0014 + fine * 0.0004 - crack * 0.0016 - pores * 0.0008;
		rough = 0.68;
		shine = 0.3;
	} else if (kind == 7) {      // what blew up against it
		float leaf = tri(v_o * vec3(44.0, 44.0, 44.0) + broad * 3.0, n);
if (COLOR.a + (leaf - 0.5) * 0.7 + (fine - 0.5) * 0.3 < 0.5) {      // thins out grain by grain
			discard;
		}
		c = mix(ground * (0.72 + 0.35 * mid + 0.22 * leaf), mix(ground, cover, 0.5) * (0.95 + 0.07 * fine), smoothstep(0.10, 0.35, cover_amount));
		h = mid * 0.004 + fine * 0.001;
	} else if (kind == 6) {      // old iron
		c = mix(vec3(0.12, 0.115, 0.11), vec3(0.13, 0.06, 0.03), smoothstep(0.30, 0.65, mid + broad * 0.3));
		rough = 0.55;
		shine = 0.5;
	} else if (kind == 4) {      // leather gone hard: cracked where it bends, pale at the edges
		float crease = abs(tri(v_o * vec3(70.0, 105.0, 70.0) + mid * 1.5, n) - 0.5);
		float crack = (1.0 - smoothstep(0.0, 0.07, crease)) * smoothstep(0.35, 0.6, broad);
		c = leather * (0.55 + 0.7 * mid + 0.3 * tone) * (0.85 + 0.3 * fine);
		c = mix(c, leather * 2.3 + 0.03, smoothstep(0.80, 0.98, cav + (mid - 0.5) * 0.25) * 0.55);
		c = mix(c, leather * 0.18, max(crack * 0.7 * (0.3 + 0.7 * near), smoothstep(0.45, 0.12, cav)));
		h = mid * 0.0016 - crack * 0.0014;
		rough = 0.66;
		shine = 0.32;
	} else {                     // cloth
		vec3 dye = kind == 1 ? wool : kind == 2 ? coat : kind == 3 ? trousers : canvas;
		float per = kind == 5 ? 300.0 : kind == 1 ? 330.0 : 420.0;
		vec2 at = UV * per;
		float seen = 1.0 - smoothstep(0.25, 0.75, max(length(fwidth(at)), 0.0));
		// a tear runs along the threads and leaves some of them hanging
		float hold = (COLOR.a - 0.5) * 2.0;
		float warp = sn_noise(vec2(UV.x * 330.0, UV.y * 24.0));
		float weft = sn_noise(vec2(UV.x * 24.0 + 5.0, UV.y * 330.0));
		float left = hold + (max(warp, weft) - 0.62) * 0.34 + (sn_noise(UV * 55.0) - 0.5) * 0.22;
		if (left < 0.0) {
			discard;
		}
		torn = 1.0 - smoothstep(0.0, 0.30, hold);
		float weave = mix(0.5, 0.5 + 0.25 * sin(at.x) * sign(sin(at.y * 0.5)) + 0.25 * sin(at.y) * sign(sin(at.x * 0.5)), seen);
		float felt = sn_noise(UV * vec2(140.0, 60.0) + mid * 2.0);
		float streak = sn_noise(vec2(UV.x * 26.0, UV.y * 3.5));
		// bleached where the sky reaches, dark in the folds, stained from below
		float fade = smoothstep(0.35, 0.95, v_up.y * side * 0.35 + 0.35 + (broad - 0.5) * 0.7);
		c = dye * (0.62 + 0.36 * tone + 0.40 * streak * broad) * (0.80 + 0.40 * mix(0.5, weave, 0.8) * (0.7 + 0.6 * felt));
		c = mix(c, vec3(dot(c, vec3(0.3, 0.6, 0.1))) * vec3(1.45, 1.38, 1.22), fade * 0.50);
		c = mix(c, stain * 0.40, smoothstep(0.52, 0.78, sn_noise(UV * 9.0 + 3.0) * 0.6 + mid * 0.25 + broad * 0.2) * 0.45);
		c = mix(c, c * 1.7 + 0.02, smoothstep(0.78, 0.98, cav) * 0.35);
		c *= mix(0.22, 1.0, smoothstep(0.18, 0.72, cav));
		c = mix(c, c * 0.55, torn * 0.6);
		c *= side > 0.0 ? 1.0 : 0.42;
		h = weave * 0.0007 + felt * 0.0009 + mid * 0.0016;
	}
	c = mix(c, vec3(0.022, 0.02, 0.02) * (0.7 + mid), char_amount * smoothstep(0.35, 0.65, broad * 0.7 + mid * 0.3 + (1.0 - cav) * 0.2));
	if (kind < 6) {              // moss, in the folds and on whatever looks up
		float moss = smoothstep(0.54, 0.72, v_up.y * side * 0.26 + broad * 0.52 + (1.0 - cav) * 0.16 - v_o.y * 0.10 + (mid - 0.5) * 0.35 + (growth_amount - 0.5) * 0.5) * step(0.01, growth_amount) * (kind == 0 ? 0.45 : 0.85);
		c = mix(c, growth * (0.5 + 0.9 * fine) * (0.6 + 0.8 * mid), moss);
		h += moss * 0.003 * (1.0 + fine);
		rough = mix(rough, 0.97, moss);
	}
	// what settles: thick on top, a rim along every edge and fold
	float top = v_up.y * side;
	float grains = 0.6 * tri(v_o * 75.0 + 2.0, n) + 0.4 * tri(v_o.yzx * 190.0, n);
	float drifted = 0.55 * broad + 0.30 * tri(v_o.zxy * 17.0, n) + 0.15 * mid;
	float lie = smoothstep(0.52, 0.86, top + (drifted - 0.5) * 0.6 + (grains - 0.5) * 0.12 + (cover_amount - 0.7) * 0.8 - (kind == 0 ? 0.16 : 0.0)) * step(0.01, cover_amount) * smoothstep(0.10, 0.45, cav);
	float rime = frost * clamp(smoothstep(0.48, 0.90, grains * 0.45 + broad * 0.20 + torn * 0.55 + smoothstep(0.80, 1.0, cav) * 0.22 + max(top, 0.0) * 0.22) * 0.75 + torn * 0.25, 0.0, 1.0);
	rime *= side > 0.0 ? 1.0 : 0.35;
	if (kind != 7) {
		c = mix(c, cover * (0.80 + 0.2 * fine), rime * (kind == 0 ? 0.35 : 0.50) * smoothstep(0.08, 0.4, cav));
		c = mix(c, cover * (0.90 + 0.12 * fine), lie);
		rough = mix(rough, 0.9, lie);
		h += lie * 0.004 + rime * 0.0012 * grains;
		float low = 1.0 - smoothstep(0.0, 0.10, v_o.y + (mid - 0.5) * 0.07 + (broad - 0.5) * 0.06);
		c = mix(c, mix(ground * (0.55 + 0.6 * mid), cover * 0.92, frost), low * 0.75);
	}
	ALBEDO = c;
	AO = mix(0.25, 1.0, cav) * (kind == 7 ? 1.0 : mix(0.65, 1.0, smoothstep(0.0, 0.18, v_o.y)));
	AO_LIGHT_AFFECT = 0.35;
	vec3 r1 = cross(dFdy(VERTEX), NORMAL);
	vec3 r2 = cross(NORMAL, dFdx(VERTEX));
	float det = dot(dFdx(VERTEX), r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * near, det));
	ROUGHNESS = rough;
	SPECULAR = shine;
}
