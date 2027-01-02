shader_type spatial;
// The hide of the toad in Mirefen (gate_sights.gd `_wake`; sculpt tools/sculpt/great_toad.py). Own units: 1 = its height, front -z.
// COLOR.rgb: a living toad's skin as photographed; COLOR.a: how open it lies (0 in a crease). On that lies what a hundred
// years in the fen do to it: slime in its folds, moss on its back, weed and mud up its legs. It breathes: its throat
// flutters, and every so often its sides fill.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float mossy : hint_range(0.0, 1.0) = 1.0;
uniform float mire = 2.0;            // the height (world) up to which mud and weed have dried on its legs

varying vec3 v_m;
varying vec3 v_mn;
varying vec3 v_w;
varying vec3 v_wn;
varying float v_size;

// How full its throat is, and its sides: quick small swallows that rest for a while, and a slow breath every 11 s.
vec2 breath() {
	float t = TIME;
	float rests = smoothstep(-0.35, 0.25, sin(t * 0.43));
	float throat = (0.5 - 0.5 * cos(t * 2.3)) * rests;
	float side = pow(0.5 - 0.5 * cos(t * 0.571), 2.0);
	return vec2(mix(throat * 0.75, 1.0, side * 0.5), side);
}

void vertex() {
	v_m = VERTEX;
	v_mn = NORMAL;
	vec2 b = breath();
	vec3 q = (VERTEX - vec3(0.0, 0.47, -0.80)) / vec3(0.30, 0.17, 0.24);      // the bag under its chin
	float bag = exp(-dot(q, q)) * smoothstep(0.35, -0.35, NORMAL.y);
	vec3 s = (vec3(abs(VERTEX.x), VERTEX.yz) - vec3(0.40, 0.56, -0.02)) / vec3(0.16, 0.20, 0.34);
	float flank = exp(-dot(s, s)) * smoothstep(0.75, 0.1, NORMAL.y);
	VERTEX += vec3(0.0, -0.075, -0.030) * bag * b.x + NORMAL * bag * b.x * 0.035 + NORMAL * flank * b.y * 0.030;
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_size = length(MODEL_MATRIX[0].xyz);
}

vec4 tri(vec3 p, vec3 w) {
	return texture(noise_tex, p.zy) * w.x + texture(noise_tex, p.xz) * w.y + texture(noise_tex, p.xy) * w.z;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 w = abs(normalize(v_mn));
	w = pow(w, vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 p = v_m * v_size;      // metres on its skin
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(25.0, 90.0, dist);
	float mid = 1.0 - smoothstep(60.0, 190.0, dist);      // farther off its real warts are enough, and what is finer would only crawl
	vec4 wide = tri(p / 23.0, w);
	vec4 some = tri(p / 5.3 + 0.3, w);
	vec4 fine = tri((p * mat3(vec3(0.8, 0.0, 0.6), vec3(0.0, 1.0, 0.0), vec3(-0.6, 0.0, 0.8))) / 2.9 + 0.7, w);
	vec4 grit = near > 0.0 ? tri(p / 0.83, w) : vec4(0.5);
	float cav = COLOR.a;
	vec3 skin = COLOR.rgb;
	float l = dot(skin, vec3(0.30, 0.59, 0.11));

	// Its own colours, older and greener: bronze and olive on its back, pale as tallow beneath, near black in the folds.
	vec3 olive = vec3(0.74, 0.92, 0.46) * l * 1.10;
	vec3 rust = vec3(1.28, 0.80, 0.46) * l;
	float pale = smoothstep(0.16, 0.34, l) * smoothstep(0.55, 0.25, (max(skin.r, max(skin.g, skin.b)) - min(skin.r, min(skin.g, skin.b))) / max(skin.r, 0.01));
	vec3 c = mix(mix(olive, rust, smoothstep(0.45, 0.62, wide.r * 0.6 + some.g * 0.4) * 0.6), skin * vec3(0.92, 0.98, 0.84), 0.38 + 0.5 * pale);
	float blotch = smoothstep(0.50, 0.60, wide.g * 0.65 + some.r * 0.35);
	c *= 1.0 - 0.55 * blotch * (1.0 - pale);
	// Warts on its warts: little beads, each light at its tip and wet and dark about its foot.
	float beads = smoothstep(0.42, 0.66, some.b * 0.25 + fine.r * 0.75);
	float pores = smoothstep(0.50, 0.30, fine.g);
	c *= 0.56 * mix(0.96, 0.78 + 0.46 * beads * mix(1.0, 0.8, pale) - 0.16 * pores, mid);
	c *= mix(1.0, 0.84 + 0.32 * grit.r, near);
	c = mix(c * vec3(0.30, 0.30, 0.26), c, smoothstep(0.10, 0.62, cav));

	float slime = smoothstep(0.50, 0.64, some.a * 0.5 + wide.b * 0.5 + (0.5 - cav) * 0.35);
	float rough = mix(0.46, 0.16, slime) + 0.10 * (grit.g - 0.5) * near;
	float high = fine.r * 0.9 + some.b * 0.6 + fine.b * 0.35;      // unthresholded: a sharp step would break up into squares

	// Moss where rain stays: on its back and brow, thick in the hollows between the warts, never on the flanks.
	float up = normalize(v_wn).y;
	float lies = smoothstep(0.30, 0.80, up + (some.r - 0.5) * 0.9 + (wide.a - 0.5) * 1.1 - (cav - 0.5) * 0.35 - beads * 0.10) * mossy;
	lies *= smoothstep(0.50, 0.72, v_m.y) * smoothstep(-0.98, -0.80, v_m.z);      // its face stays bare
	vec3 moss = mix(vec3(0.030, 0.052, 0.010), vec3(0.078, 0.112, 0.020), smoothstep(0.30, 0.70, fine.a * 0.6 + grit.b * 0.4));
	moss = mix(moss, vec3(0.120, 0.105, 0.034), smoothstep(0.52, 0.70, some.g) * 0.6);
	c = mix(c, moss * mix(0.65, 1.1, cav), lies);
	rough = mix(rough, 0.92, lies);
	high = mix(high, fine.a * 0.5 + grit.b * 0.35 + 0.4, lies);

	// Mud and weed up its legs, still dripping at the edge.
	float tide = smoothstep(1.0, -0.6, (v_w.y - mire) / 2.2 + (some.r - 0.5) * 1.8 + (fine.g - 0.5) * 0.8);
	vec3 mud = mix(vec3(0.040, 0.033, 0.020), vec3(0.045, 0.062, 0.018), smoothstep(0.45, 0.60, some.b));
	c = mix(c, mud * (0.7 + 0.6 * fine.r), tide * 0.88);
	rough = mix(rough, 0.22, tide * 0.8);

	// The form of all that, from how it rises and falls on the screen.
	float h = high * 0.15 * mid * mix(1.0, 0.55, smoothstep(30.0, 8.0, dist)) + grit.r * 0.010 * near;
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 r1 = cross(dy, NORMAL);
	vec3 r2 = cross(NORMAL, dx);
	float det = dot(dx, r1);
	vec3 grad = sign(det) * (dFdx(h) * r1 + dFdy(h) * r2);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(grad * 1.15, det));

	ALBEDO = clamp(c, vec3(0.0), vec3(0.85));
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = mix(0.55, 0.15, lies);
	AO = smoothstep(0.0, 0.55, cav);
	AO_LIGHT_AFFECT = 0.35;
	// Light comes through the bag of its throat and the webs of its feet.
	vec2 b = breath();
	vec3 q = (v_m - vec3(0.0, 0.47, -0.80)) / vec3(0.30, 0.17, 0.24);
	float thin = exp(-dot(q, q)) * (0.4 + 0.6 * b.x);
	BACKLIGHT = vec3(0.34, 0.17, 0.07) * (thin + 0.35 * smoothstep(0.22, 0.05, v_m.y)) * (1.0 - tide);
}      // FIRST_PASS
}
