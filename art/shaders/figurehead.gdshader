shader_type spatial;
// The Wall: ships' figureheads in Windhallow (far_figurehead in tools/sculpt/farland.py).
// Limewood painted once and sailed for years: the paint has cracked and let go on every
// edge, and where it is gone the grain stands up grey.
// COLOR.r = openness (0 in a crease, 1 on an edge). Model space: front is -Z, 1 = 2 m.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 gown : source_color = vec3(0.115, 0.205, 0.33);
uniform vec3 hair : source_color = vec3(0.46, 0.20, 0.09);
uniform vec3 skin : source_color = vec3(0.74, 0.60, 0.47);
uniform vec3 gilt : source_color = vec3(0.62, 0.42, 0.14);
uniform vec3 wood : source_color = vec3(0.40, 0.33, 0.26);
uniform float worn : hint_range(0.0, 1.0) = 0.27;

varying vec3 v_m;
varying vec3 v_n;

void vertex() {
	v_m = VERTEX;
	v_n = NORMAL;
}

float tri(vec3 p, vec3 w) {
	return sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 w = abs(normalize(v_n));
	w *= w;
	w /= w.x + w.y + w.z;
	float cav = COLOR.r;
	float side = 0.5 + 0.13 * NODE_POSITION_WORLD.x + 0.21 * NODE_POSITION_WORLD.z;      // no two wear alike
	vec3 at = v_m + vec3(0.0, 0.0, fract(side) * 7.0);
	float mid = tri(at * 11.0, w);
	float fine = tri(at * 46.0, w);
	float grain = tri(at * vec3(60.0, 4.0, 60.0), w);
	float x = abs(v_m.x);
	float y = v_m.y;
	float f = -v_m.z;

	// who wears what
	vec3 c = gown;
	float hem = smoothstep(0.012, 0.0, abs(y - 1.262 + 0.10 * (0.27 - f)) - 0.014) * step(x, 0.19);
	float bare = smoothstep(1.415, 1.425, y + 0.35 * max(0.0, 0.10 - x));                                   // neck and shoulders over the bodice
	bare = max(bare, step(0.165, x) * step(1.10, y));                             // arms
	c = mix(c, skin, bare);
	float locks = step(1.60, y) * max(step(f, 0.355), step(1.945, y)) * step(f, 0.47);
	locks = max(locks, step(1.45, y) * step(f, 0.09));
	c = mix(c, hair * (0.75 + 0.5 * grain), locks);
	float scroll = step(y, 0.66) * (1.0 - step(0.40, y) * step(0.10, x));
	c = mix(c, mix(vec3(0.30, 0.09, 0.07), gilt, smoothstep(0.80, 0.98, cav)), scroll);
	c = mix(c, gilt, hem);
	// her face, as a sign painter would do it: brows, closed lashes, mouth, a little colour in the cheek
	float face = step(0.38, f) * step(1.66, y) * step(y, 1.945) * step(x, 0.13);
	float brow = 1.0 - smoothstep(0.004, 0.009, abs(y - (1.880 - 5.0 * (x - 0.058) * (x - 0.058))));
	brow *= smoothstep(0.014, 0.022, x) * (1.0 - smoothstep(0.090, 0.100, x));
	float lash = 1.0 - smoothstep(0.0035, 0.0085, abs(y - (1.819 + 5.5 * (x - 0.048) * (x - 0.048))));
	lash *= smoothstep(0.014, 0.020, x) * (1.0 - smoothstep(0.080, 0.088, x));
	float mouth = 1.0 - smoothstep(0.75, 1.15, length(vec2(x / 0.034, (y - 1.744) / 0.013)));
	c = mix(c, vec3(0.62, 0.27, 0.20), face * 0.35 * smoothstep(0.034, 0.0, length(vec2(x - 0.070, y - 1.782))));
	c = mix(c, vec3(0.46, 0.10, 0.09), face * mouth);
	c = mix(c, vec3(0.13, 0.07, 0.05), face * max(brow * 0.85, lash));
	c *= 0.88 + 0.22 * mid;

	// What the sea has left of it: rubbed off along every fold that stands out, kept in every hollow. Her
	// face was in the lee of the bow.
	float streak = tri(at * vec3(15.0, 2.4, 15.0) + 9.0, w);
	float wear = (cav - 0.84) * 1.5 + (streak - 0.5) * 0.55 + (fine - 0.5) * 0.14 + (worn - 0.5) * 0.6 - face * 0.35 - bare * 0.22;
	float gone = smoothstep(0.02, 0.10, wear);
	vec3 under = wood * (0.70 + 0.55 * grain) * (0.88 + 0.24 * mid);
	c = mix(c, c * 1.12 + 0.02, smoothstep(-0.10, 0.02, wear) * 0.6);      // thin before it goes
	c = mix(c, under, gone * 0.92);
	c = mix(c, c * 0.25, smoothstep(0.62, 0.15, cav) * 0.85);
	ALBEDO = c;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.62, 0.92, gone);
	SPECULAR = 0.35;
	AO = mix(0.4, 1.0, cav);
	AO_LIGHT_AFFECT = 0.4;
}      // FIRST_PASS
}
