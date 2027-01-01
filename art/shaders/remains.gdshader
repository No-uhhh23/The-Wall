shader_type spatial;
// The Wall: carcasses beside the trails beyond the Wall (beyond_remains.gd).
// COLOR.r = openness (0 in a crease), g = what it is made of (id / 8, see
// tools/sculpt/remains.py), b = how pale this one bone is. The mesh lies on
// y = 0; the instance bends it to the ground under it, so VERTEX.y before that
// is the height above the soil.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec3 dry : source_color = vec3(0.63, 0.56, 0.43);
uniform vec3 stain : source_color = vec3(0.27, 0.19, 0.12);
uniform vec3 soil : source_color = vec3(0.11, 0.085, 0.06);
uniform vec3 hide : source_color = vec3(0.27, 0.19, 0.125);
uniform vec3 shell : source_color = vec3(0.20, 0.17, 0.10);
uniform vec3 shell_glint : source_color = vec3(0.34, 0.27, 0.15);
uniform vec3 growth : source_color = vec3(0.17, 0.23, 0.07);
uniform float growth_amount : hint_range(0.0, 1.0) = 0.4;
uniform vec3 cover : source_color = vec3(0.8, 0.84, 0.9);   // snow, sand or ash that settles on top
uniform float cover_amount : hint_range(0.0, 1.0) = 0.0;
uniform float char_amount : hint_range(0.0, 1.0) = 0.0;
uniform float fur : hint_range(0.0, 1.0) = 0.3;
uniform vec3 glass : source_color = vec3(0.62, 0.78, 0.88);
uniform float glass_glow = 0.0;
uniform float size = 1.0;                                 // metres in the world to one in the pattern
/// Ground under the body: h = lean.x*x + lean.y*z + bow.x*x*x + bow.y*x*z + bow.z*z*z
instance uniform vec2 lean = vec2(0.0);
instance uniform vec3 bow = vec3(0.0);
varying vec3 v_o;
varying vec3 v_n;
varying vec3 v_up;

void vertex() {
	v_o = VERTEX / size;
	v_n = NORMAL;
	vec2 g = VERTEX.xz;
	VERTEX.y += dot(lean, g) + bow.x * g.x * g.x + bow.y * g.x * g.y + bow.z * g.y * g.y;
	v_up = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float tri(vec3 p, vec3 n) {
	vec3 w = abs(n); w *= w; w /= w.x + w.y + w.z;
	return sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_n);
	float near = 1.0 - smoothstep(9.0, 26.0, length(VERTEX) / size);
	int kind = int(COLOR.g * 8.0 + 0.5);
	float cav = COLOR.r;
	float tone = COLOR.b;
	float broad = tri(v_o * 2.3, n);
	float mid = tri(v_o * 11.0 + 4.0, n);
	float fine = near > 0.0 ? tri(v_o * 62.0, n) : 0.5;
	float h = 0.0;
	float rough = 0.85;
	float shine = 0.28;
	vec3 c;
	if (kind == 0) {            // bone: ivory where the sun reaches, brown where it has lain wet
		float pores = smoothstep(0.62, 0.82, tri(v_o * 38.0 + 9.0, n)) * smoothstep(0.35, 0.65, broad);
		float crack = (1.0 - smoothstep(0.0, 0.045, abs(tri(v_o * vec3(26.0, 9.0, 26.0) + mid * 0.8, n) - 0.5))) * smoothstep(0.52, 0.72, tri(v_o * 4.0 + 31.0, n));
		c = dry * (0.70 + 0.26 * tone + 0.16 * mid + 0.10 * fine);
		c = mix(c, stain, clamp(smoothstep(0.42, 0.85, broad * 0.80 + (1.0 - cav) * 0.65 + (0.62 - tone) * 0.35 + (fine - 0.5) * 0.12) * 0.88, 0.0, 1.0));
		c = mix(c, stain * 0.45, max(pores * 0.55, crack * 0.34) * (0.10 + 0.7 * near));
		c = mix(c, stain * 0.30, smoothstep(0.45, 0.05, cav) * 0.85);
		h = mid * 0.004 + fine * 0.0012 - crack * 0.004 - pores * 0.003;
		rough = 0.72;
	} else if (kind == 1) {     // horn, antler, claw
		float grain = tri(v_o * vec3(30.0, 30.0, 30.0) + broad * 6.0, n);
		c = mix(vec3(0.15, 0.108, 0.075), vec3(0.50, 0.40, 0.27), clamp(cav * 0.7 + (tone - 0.5) * 0.9 + (mid - 0.5) * 0.5 + (grain - 0.5) * 0.3, 0.0, 1.0));
		h = grain * 0.004 + fine * 0.001;
		rough = 0.55;
		shine = 0.4;
	} else if (kind == 2) {     // hide: cracked leather with matted hair left on it
		float strand = tri(v_o * vec3(16.0, 5.0, 85.0) + broad * 5.0, n);
		float bald = smoothstep(0.42, 0.66, tri(v_o * 4.2 + 50.0, n) + (0.4 - fur) * 0.5);
		vec3 leather = hide * (0.75 + 0.7 * mid) * (0.7 + 0.5 * fine);
		vec3 hair = hide * mix(0.45, 1.5, strand) * (0.8 + 0.4 * broad);
		c = mix(hair, leather * 1.15, bald) * mix(0.5, 1.0, cav);
		h = mix(strand * 0.012, mid * 0.006 + fine * 0.002, bald);
		rough = mix(0.95, 0.62, bald);
	} else if (kind == 3) {     // shell and husk
		float plate = smoothstep(0.35, 0.75, mid * 0.5 + broad * 0.6);
		c = mix(shell, shell_glint, plate * (0.35 + 0.65 * tone)) * (0.65 + 0.5 * fine) * mix(0.25, 1.0, smoothstep(0.1, 0.75, cav));
		h = mid * 0.005 + fine * 0.0015;
		rough = 0.42;
		shine = 0.5;
	} else if (kind == 4) {     // shelf fungus
		float ring = 0.5 + 0.5 * sin(length(v_o.xz) * 120.0 + mid * 5.0);
		c = mix(vec3(0.17, 0.095, 0.05), vec3(0.40, 0.30, 0.19), ring * 0.5 + 0.4 * tone);
		c = mix(c, vec3(0.42, 0.37, 0.28), smoothstep(0.0, -0.5, v_up.y));
		h = ring * 0.002;
	} else if (kind == 5) {     // roots and spear shafts
		float bark = tri(v_o * vec3(34.0, 34.0, 34.0) + mid * 4.0, n);
		c = mix(vec3(0.075, 0.05, 0.032), vec3(0.23, 0.165, 0.11), bark * 0.7 + 0.3 * tone);
		h = bark * 0.009;
	} else if (kind == 6) {     // old iron
		c = mix(vec3(0.16, 0.15, 0.15), vec3(0.25, 0.11, 0.05), smoothstep(0.35, 0.65, mid));
		rough = 0.6;
		shine = 0.5;
	} else {                    // ice or crystal
		c = glass * (0.55 + 0.5 * broad + 0.35 * cav);
		rough = 0.12;
		shine = 0.7;
		EMISSION = glass * glass_glow * (0.35 + 0.65 * mid);
	}
	bool hard = kind < 4 || kind == 5;
	if (hard) {
		c = mix(c, vec3(0.022, 0.02, 0.02) * (0.7 + mid), char_amount * smoothstep(0.30, 0.62, broad * 0.7 + mid * 0.3 + (1.0 - cav) * 0.25));
		// Moss: up-facing, in the hollows, thicker near the ground.
		float moss = smoothstep(0.50, 0.68, v_up.y * 0.30 + broad * 0.55 + (1.0 - cav) * 0.22 - v_o.y * 0.12 + (mid - 0.5) * 0.30 + (growth_amount - 0.5) * 0.55);
		moss *= step(0.01, growth_amount);
		c = mix(c, growth * (0.55 + 0.9 * fine) * (0.7 + 0.6 * mid), moss * 0.92);
		h += moss * (0.006 + fine * 0.006);
		rough = mix(rough, 0.97, moss);
	}
	// Whatever settles, settles on top.
	float lie = smoothstep(0.62, 0.86, v_up.y + (mid - 0.5) * 0.30 + (broad - 0.5) * 0.45 + (cover_amount - 0.6) * 0.8) * step(0.01, cover_amount);
	c = mix(c, cover * (0.86 + 0.2 * fine), lie);
	rough = mix(rough, 0.92, lie);
	h += lie * 0.01;
	// Mud drawn up out of the ground it is sinking into.
	float low = 1.0 - smoothstep(0.0, 0.15, v_o.y + (mid - 0.5) * 0.14 + (broad - 0.5) * 0.10);
	c = mix(c, soil * (0.7 + 0.6 * mid), low * 0.88);
	ALBEDO = c;
	AO = mix(0.25, 1.0, cav) * mix(0.55, 1.0, smoothstep(0.0, 0.22, v_o.y));
	AO_LIGHT_AFFECT = 0.3;
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * near * size, det));
	ROUGHNESS = rough;
	SPECULAR = shine;
}      // FIRST_PASS
}
