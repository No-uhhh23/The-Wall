shader_type spatial;
// The Wall: ships' figureheads in Windhallow (far_figurehead in tools/sculpt/farland.py).
// Limewood painted once and sailed for years: the paint has cracked and let go on every
// edge, and where it is gone the grain stands up grey.
// COLOR.r = openness (0 in a crease, 1 on an edge). Model space: front is -Z, 1 = 2 m.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 gown : source_color = vec3(0.10, 0.24, 0.42);
uniform vec3 hair : source_color = vec3(0.46, 0.20, 0.09);
uniform vec3 skin : source_color = vec3(0.74, 0.60, 0.47);
uniform vec3 gilt : source_color = vec3(0.62, 0.42, 0.14);
uniform vec3 wood : source_color = vec3(0.44, 0.39, 0.33);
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

void fragment() {
	vec3 w = abs(normalize(v_n));
	w *= w;
	w /= w.x + w.y + w.z;
	float cav = COLOR.r;
	float side = 0.5 + 0.13 * NODE_POSITION_WORLD.x + 0.21 * NODE_POSITION_WORLD.z;      // no two wear alike
	vec3 at = v_m + vec3(0.0, 0.0, fract(side) * 7.0);
	float broad = tri(at * 3.1, w);
	float mid = tri(at * 11.0, w);
	float fine = tri(at * 46.0, w);
	float grain = tri(at * vec3(60.0, 4.0, 60.0), w);
	float x = abs(v_m.x);
	float y = v_m.y;
	float f = -v_m.z;

	// who wears what
	vec3 c = gown;
	float hem = smoothstep(0.012, 0.0, abs(y - 1.262 + 0.10 * (0.27 - f)) - 0.014) * step(x, 0.19);
	float bare = step(1.42 + 0.35 * max(0.0, 0.10 - x), y);                       // neck and shoulders over the bodice
	bare = max(bare, step(0.165, x) * step(1.10, y));                             // arms
	c = mix(c, skin, bare);
	float head = length(vec3(v_m.x, y - 1.835, f - 0.385));
	c = mix(c, mix(skin, vec3(0.62, 0.24, 0.18), 0.35), bare * smoothstep(0.035, 0.0, length(vec2(x - 0.055, y - 1.80))) * step(0.42, f));
	float locks = step(1.60, y) * max(step(f, 0.355), step(1.945, y)) * step(f, 0.47);
	locks = max(locks, step(1.45, y) * step(f, 0.09));
	c = mix(c, hair, locks);
	float scroll = step(y, 0.66) * (1.0 - step(0.40, y) * step(0.10, x));
	c = mix(c, mix(vec3(0.30, 0.09, 0.07), gilt, smoothstep(0.55, 0.75, cav)), scroll);
	c = mix(c, gilt, hem);
	float stars = smoothstep(0.22, 0.13, length(fract(vec2(atan(v_m.x, f) * 3.2, y * 9.0 + 0.5 * floor(atan(v_m.x, f) * 3.2))) - 0.5));
	c = mix(c, gilt, stars * (1.0 - bare) * (1.0 - scroll) * (1.0 - locks) * step(y, 1.20) * 0.6);
	c *= 0.80 + 0.35 * mid;

	// what the sea has left of it
	float gone = smoothstep(0.50, 0.56, broad * 0.42 + mid * 0.30 + fine * 0.10 + (cav - 0.55) * 0.55 + (worn - 0.5) * 0.4 + 0.02 * (y < 0.5 ? 2.0 : 0.0));
	float lip = gone * (1.0 - smoothstep(0.56, 0.62, broad * 0.42 + mid * 0.30 + fine * 0.10 + (cav - 0.55) * 0.55 + (worn - 0.5) * 0.4));
	vec3 under = wood * (0.62 + 0.75 * grain) * (0.85 + 0.3 * mid);
	float check = smoothstep(0.80, 0.90, sn_noise(vec2((v_m.x + f) * 16.0, y * 1.3 + side))) * gone;      // drying cracks along the grain
	c = mix(c, under, gone);
	c = mix(c, vec3(0.72, 0.69, 0.62), lip * 0.55);      // the chalk ground, at the edge of each flake
	c = mix(c, c * 0.35, check);
	c = mix(c, c * 0.22, smoothstep(0.55, 0.12, cav) * 0.9);
	ALBEDO = c;
	METALLIC = 0.0;
	ROUGHNESS = mix(0.62, 0.92, gone);
	SPECULAR = 0.35;
	AO = mix(0.4, 1.0, cav);
	AO_LIGHT_AFFECT = 0.4;
}
