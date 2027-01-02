shader_type spatial;
// The Wall: what the small homes outside the town are warmed by (scripts/outpost/reach/places/home_bits.gd).
// kind 0: a field stone that has stood in a smoky room for lifetimes (Stones.block: UV.x = 50 + 100 * which stone).
// kind 1: clay between the stones. kind 2: cast iron, blackened every spring. kind 3: iron nobody blackens.
render_mode cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#define TOON_NO_RIM
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
uniform int kind = 0;
uniform vec3 tone : source_color = vec3(0.36, 0.325, 0.28);
uniform vec3 other : source_color = vec3(0.335, 0.325, 0.315);      // what some of them lean to
uniform float soot = 0.0;
uniform float grown = 0.0;      // out of doors for a lifetime: lichen, moss, rain
uniform float mud = 0.0;        // in the lowest course

varying vec3 v_w;
varying vec3 v_wn;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// noise laid flat on the face it is on
float on_face(vec3 w, vec3 k, float f) {
	return sn_noise(w.zy * f) * k.x + sn_noise(w.xz * f + 17.0) * k.y + sn_noise(w.xy * f + 31.0) * k.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float id = kind == 0 ? floor(UV.x / 100.0) : 0.0;
	vec3 w = v_w + id * vec3(3.7, 1.9, 5.3);
	vec3 k = pow(abs(v_wn), vec3(4.0));
	k /= k.x + k.y + k.z;
	float px = max(length(dFdx(v_w)), length(dFdy(v_w)));
	float near = 1.0 - smoothstep(0.003, 0.012, px);
	float broad = on_face(w, k, 5.0);
	float lump = on_face(w, k, 17.0);
	float grit = on_face(w, k, 74.0);
	float dust = on_face(w, k, 190.0);
	float h;
	vec3 c;
	if (kind == 0) {
		float a = sn_hash(vec2(id, 3.0));
		float b = sn_hash(vec2(id, 11.0));
		c = mix(tone, other, smoothstep(0.35, 0.8, a)) * (0.80 + 0.36 * b);
		c *= 0.80 + 0.40 * broad;
		c = mix(c, c * vec3(1.14, 1.0, 0.82), 0.7 * smoothstep(0.45, 0.72, lump * 0.6 + broad * 0.4));      // iron in the stone
		float bed = sn_noise(vec2(w.y * 46.0 + 3.0 * broad, a * 50.0 + dot(w.xz, vec2(2.0))));      // the layers it was laid down in
		c *= 1.0 - 0.13 * bed * step(0.55, b);
		float pit = smoothstep(0.66, 0.80, grit) * smoothstep(0.35, 0.6, lump);
		c *= (0.90 + 0.20 * mix(0.5, dust, near)) * (1.0 - 0.26 * pit * near * b);
		h = lump * 0.55 + grit * 0.25 * near - pit * 0.35 * near - bed * 0.10 * step(0.55, b);
		float black = clamp(soot * (0.55 + 0.9 * broad) + 0.10 * smoothstep(0.6, 0.3, lump), 0.0, 0.92);
		c = mix(c, vec3(0.022, 0.018, 0.015), black);
		if (grown > 0.0) {
			float fleck = on_face(w, k, 38.0);
			float vein = 1.0 - smoothstep(0.0, 0.05, abs(on_face(w, k, 6.5) - 0.5));      // a crack that holds dirt
			c *= 1.0 - 0.34 * grown * vein * smoothstep(0.45, 0.60, lump);
			c *= mix(1.0, 0.70 + 0.60 * fleck, 0.55 * grown);
			float rain = smoothstep(0.50, 0.76, on_face(v_w * vec3(1.0, 0.10, 1.0), k, 9.0)) * (1.0 - clamp(v_wn.y, 0.0, 1.0));
			c = mix(c, c * vec3(0.58, 0.57, 0.52), rain * 0.6 * grown);
			float crust = smoothstep(0.595, 0.66, broad * 0.45 + on_face(v_w, k, 29.0) * 0.35 + grit * 0.20);
			c = mix(c, mix(vec3(0.34, 0.35, 0.26), vec3(0.40, 0.31, 0.11), step(0.72, sn_hash(vec2(id, 29.0)))) * (0.78 + 0.44 * grit), crust * 0.52 * grown);
			float moss = smoothstep(0.52, 0.68, on_face(v_w, k, 3.1) * 0.5 + lump * 0.3 + 0.30 * clamp(v_wn.y, 0.0, 1.0) + 0.16 * mud);
			c = mix(c, vec3(0.105, 0.135, 0.035) * (0.55 + 0.9 * dust + 0.3 * grit), moss * 0.85 * grown);
			c = mix(c, vec3(0.135, 0.090, 0.055) * (0.7 + 0.6 * lump), mud * smoothstep(0.30, 0.62, on_face(v_w, k, 4.3) * 0.6 + lump * 0.4));
			h = h * 1.9 - 0.30 * vein * near + 0.25 * moss * dust * near;
		}
	} else if (kind == 1) {
		c = tone * (0.72 + 0.56 * lump) * (0.86 + 0.28 * mix(0.5, grit, near));
		h = lump * 0.5 + grit * 0.4 * near;
	} else {
		// sand-cast: a fine orange-peel; rust only creeps in where damp sits
		float stain = smoothstep(0.58, 0.80, broad * 0.55 + lump * 0.45);
		c = tone * (0.84 + 0.32 * broad) * (0.90 + 0.20 * mix(0.5, grit, near));
		c = mix(c, other * (0.75 + 0.5 * grit), stain * (kind == 2 ? 0.30 : 0.60));
		c *= 1.0 + 0.25 * smoothstep(0.55, 0.75, lump) * (kind == 2 ? 1.0 : 0.3);      // worn bright by a cloth
		h = lump * 0.10 + grit * 0.16 * near;
	}
	vec3 vx = dFdx(VERTEX);
	vec3 vy = dFdy(VERTEX);
	vec3 r1 = cross(vy, NORMAL);
	vec3 r2 = cross(NORMAL, vx);
	float det = dot(vx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * 0.008;
	NORMAL = normalize(max(abs(det), 1e-9) * NORMAL - clamp(grad, vec3(-abs(det)), vec3(abs(det))) * 0.8);
	v_paint = broad;
	ALBEDO = c;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
