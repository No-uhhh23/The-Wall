shader_type spatial;
// The Wall: the Leafmother's wood (tools/sculpt/mother.py, scripts/bosses/colossus/mother_body.gd).
// Real bark (art/textures/nature) laid on by where each point lies at rest (CUSTOM0, metres) and its normal there (CUSTOM1),
// so it stays put however she bends. COLOR.r = openness. `sap`: the light that runs in her cracks once she is awake.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2DArray paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 heartwood : source_color = vec3(0.66, 0.43, 0.25);   // smooth wood where the bark is off
uniform float bare : hint_range(0.0, 1.0) = 0.0;         // 1: a face, a seed: no bark on it, only grain
uniform float rim_bark : hint_range(0.0, 1.0) = 0.0;
uniform float moss : hint_range(0.0, 1.0) = 0.7;
uniform float low = 9.0;                                 // metres of her own height up to which it is damp
uniform float tile = 4.2;
uniform float sap : hint_range(0.0, 1.0) = 0.0;
uniform vec3 sap_color : source_color = vec3(1.0, 0.46, 0.10);
uniform vec3 from = vec3(0.0, 15.0, -0.5);               // the heart: the light travels out from here (rest metres)
uniform float ember : hint_range(0.0, 2.0) = 0.0;
uniform float hurt : hint_range(0.0, 1.0) = 0.0;
uniform float dead : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_o;
varying vec3 v_rn;
varying vec3 v_wn;

void vertex() {
	v_o = CUSTOM0.xyz;
	v_rn = CUSTOM1.xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void lay(vec2 uv, float w, float size, float layer, float deep, inout vec4 c, inout vec2 l, vec2 dx, vec2 dy) {
	c += textureGrad(paint, vec3(uv, layer), dx, dy) * w;
	l += (textureGrad(relief, vec3(uv, layer), dx, dy).xy - 0.5) * vec2(2.0, -2.0) * w * deep;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 rn = normalize(v_rn);
	vec3 n = normalize(v_wn);
	vec3 T = normalize(cross(abs(rn.y) < 0.9 ? vec3(0.0, 1.0, 0.0) : vec3(0.0, 0.0, 1.0), rn));
	vec3 B = cross(rn, T);
	float cav = COLOR.r;
	float dist = length(VERTEX);
	float px = length(fwidth(v_o));
	// Two sides of the grain that stands upright; the tops take a third, lying forward.
	vec3 w = pow(abs(rn), vec3(5.0));
	w /= w.x + w.y + w.z;
	vec3 o = v_o;
	o.xz += (sn_noise(o.yy * 0.21 + 3.0) - 0.5) * 0.8;
	vec3 lean = vec3(0.0);
	vec3 wood = vec3(0.0);
	float height = 0.0;
	for (int k = 0; k < 2; k++) {
		float s = k == 0 ? tile : tile * 0.31;
		float deep = k == 0 ? 1.0 : 0.75;
		vec3 dx = dFdx(o) / s;
		vec3 dy = dFdy(o) / s;
		vec4 c = vec4(0.0);
		vec2 a = vec2(0.0);
		vec2 b = vec2(0.0);
		vec2 t = vec2(0.0);
		if (w.x > 0.02) lay(vec2(o.z, -o.y) / s + 0.31, w.x, s, 0.0, deep, c, a, vec2(dx.z, -dx.y), vec2(dy.z, -dy.y));
		if (w.z > 0.02) lay(vec2(o.x, -o.y) / s + 0.77, w.z, s, 0.0, deep, c, b, vec2(dx.x, -dx.y), vec2(dy.x, -dy.y));
		if (w.y > 0.02) lay(vec2(o.x, o.z) / s + 0.13, w.y, s, 0.0, deep, c, t, dx.xz, dy.xz);
		lean += vec3(b.x + t.x, a.y + b.y, a.x + t.y);
		c.rgb /= max(w.x + w.y + w.z, 0.01);
		wood = k == 0 ? c.rgb : wood * mix(vec3(1.0), c.rgb / vec3(0.155, 0.118, 0.078), 0.55);
		height += c.a * (k == 0 ? 0.6 : 0.4);
	}
	float lum = dot(wood, vec3(0.3, 0.59, 0.11));
	wood = mix(wood, lum * vec3(1.22, 1.0, 0.74), 0.55) * tint;
	// Smooth wood: rings drawn out along the grain.
	float wave = sn_fbm(vec2(v_o.x * 0.7 + v_o.z * 0.6, v_o.y * 0.35));
	float ring = sn_noise(vec2(v_o.y * 2.2 + wave * 9.0 + abs(v_o.x) * 1.4, 2.0));
	float hair = sn_noise(vec2(v_o.y * 15.0 + wave * 50.0 + abs(v_o.x) * 9.0, v_o.x * 1.3));
	float see = smoothstep(0.10, 0.02, px);
	vec3 smooth_ = heartwood * (0.62 + 0.55 * ring + (hair - 0.5) * 0.34 * see);
	smooth_ = mix(smooth_, smooth_ * vec3(0.55, 0.50, 0.50), smoothstep(0.62, 0.80, sn_fbm(v_o.xy * 1.7 + v_o.z)) * 0.7);
	float cloth = bare * (1.0 - rim_bark * smoothstep(0.95, 1.75, length(v_o.xy * vec2(1.0, 0.72) - vec2(0.0, -0.25)) + (height - 0.5) * 1.1));      // the mask goes over into bark at its edge
	float peel = mix(0.0, 1.0, clamp(cloth + (cloth > 0.0 ? (height - 0.5) * 0.5 : 0.0), 0.0, 1.0));
	smooth_ *= mix(vec3(1.0), wood / vec3(0.15, 0.12, 0.085), 0.30);
	vec3 c = mix(wood, smooth_, peel);
	lean *= 1.0 - 0.45 * peel;
	c *= mix(0.20, 1.0, smoothstep(0.10, 0.62, cav));
	c *= mix(0.72, 1.12, smoothstep(0.12, 0.45, height));
	// Silver where the weather reaches, near black where it stays wet.
	float patch_ = sn_fbm(v_o.xz * 0.16 + v_o.y * 0.11);
	c *= mix(vec3(0.66, 0.66, 0.70), vec3(1.16, 1.12, 1.05), smoothstep(0.36, 0.62, patch_));
	float streak = sn_noise(vec2((v_o.x + v_o.z * 0.8) * 1.5, v_o.y * 0.13));
	c *= mix(1.0, 0.58, smoothstep(0.55, 0.78, streak) * (1.0 - abs(rn.y)) * 0.8);
	float damp = smoothstep(low, 0.0, v_o.y);
	float grown = smoothstep(0.52, 0.72, sn_fbm(v_o.xz * 0.55 + v_o.y * 0.37) * 0.55 + sn_noise(v_o.xy * 3.1 + v_o.z * 2.3) * 0.18 + max(rn.y, 0.0) * 0.34 + damp * 0.22 - 0.02 + (1.0 - height) * 0.08) * moss * (1.0 - 0.8 * peel);
	vec3 green = mix(vec3(0.030, 0.048, 0.010), vec3(0.135, 0.155, 0.032), sn_noise(v_o.xz * 7.0 + v_o.y * 6.0) * 0.6 + sn_noise(v_o.xz * 23.0 + v_o.y * 19.0) * 0.4);
	c = mix(c, green * (0.55 + 0.6 * cav), grown * 0.9);
	float crust = smoothstep(0.60, 0.80, sn_fbm(v_o.zy * 1.1 + v_o.x * 0.9 + 9.0)) * (1.0 - grown) * (1.0 - peel) * smoothstep(0.35, 0.7, cav);
	c = mix(c, vec3(0.36, 0.37, 0.27) * (0.6 + 0.6 * height), crust * 0.40 * smoothstep(0.35, 0.65, height));
	// Where the skin is drawn out it has torn: dark wet fibre, not smeared bark.
	float torn = smoothstep(1.7, 2.8, length(fwidth(VERTEX)) / max(px, 1e-5));
	float fibre = sn_noise(vec2(dot(v_o, normalize(T + 0.001)) * 9.0, dot(v_o, B) * 1.1));
	c = mix(c, vec3(0.085, 0.050, 0.028) * (0.35 + 1.1 * fibre), torn * 0.9);
	c = mix(c, c * vec3(0.55, 0.56, 0.60) + 0.012, dead * 0.75);
	ALBEDO = c;
	ROUGHNESS = mix(0.88, 0.58, peel * (1.0 - grown));
	SPECULAR = 0.28;
	AO = mix(0.25, 1.0, smoothstep(0.0, 0.7, cav));
	AO_LIGHT_AFFECT = 0.55;
	// The relief, turned with the skin.
	float flat_ = 1.0 - smoothstep(26.0, 75.0, dist);
	lean *= (0.35 + 0.75 * flat_) * (1.0 - 0.6 * grown);
	vec3 skew = lean - rn * dot(lean, rn);
	NORMAL = normalize(NORMAL + TANGENT * dot(skew, T) + BINORMAL * dot(skew, B) * sign(dot(cross(NORMAL, TANGENT), BINORMAL)));
	if (sap > 0.0) {
		float far_ = distance(v_o, from);
		float some = smoothstep(0.44, 0.66, sn_fbm(v_o.xy * 0.22 + v_o.z * 0.19 + 5.0));
		float crack = mix(smoothstep(0.195, 0.125, height), 0.05, smoothstep(0.012, 0.06, px)) * mix(0.10, 1.0, some) * (1.0 - peel);
		float run = abs(sn_noise(vec2((v_o.x - v_o.z * 0.8) * 1.25 + wave * 1.1, v_o.y * 0.17)) - 0.5) * 2.0;      // long furrows, seen from afar
		crack = max(crack, smoothstep(0.075, 0.015, run) * mix(0.15, 1.0, some) * (1.0 - peel) * smoothstep(0.42, 0.22, height));
		float fold = smoothstep(0.30, 0.02, cav) * (0.25 + 0.5 * smoothstep(0.55, 0.2, height));
		float reach = smoothstep(sap * 34.0, sap * 34.0 - 9.0, far_);      // wakes outward from the heart
		float near_ = mix(0.35, 1.0, smoothstep(17.0, 3.0, far_));
		float beat = 0.72 + 0.28 * sin(far_ * 0.42 - TIME * 1.5);
		float lit = clamp(crack + fold * mix(0.35, 0.9, some), 0.0, 1.0) * reach * beat * near_ * sap;
		float deep_ = clamp(1.0 - cav * 1.3, 0.0, 1.0) * 0.6 + 0.4 * smoothstep(0.5, 0.15, height);      // hottest at the bottom of the crack
		lit *= 0.25 + 0.95 * deep_;
		EMISSION = (vec3(0.55, 0.10, 0.012) * lit * 1.1 + sap_color * pow(lit, 2.0) * 2.2 + vec3(1.0, 0.78, 0.40) * pow(lit, 5.0) * 2.4) * (1.0 - dead);
		// What the heart throws on the wood round it.
		EMISSION += ALBEDO * sap_color * sap * exp(-far_ * 0.16) * 1.3 * (1.0 - dead);
		ALBEDO *= 1.0 - 0.6 * lit;
	}
	if (ember > 0.0) {      // a seed with light in it: out of every furrow, and through the skin where you look across it
		float across = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 2.0);
		float furrow = smoothstep(0.62, 0.18, cav);
		EMISSION += sap_color * ember * (furrow * 2.6 + across * 0.55 + 0.10) + vec3(1.0, 0.75, 0.35) * ember * pow(furrow, 3.0) * 1.2;
	}
	EMISSION += vec3(0.30, 0.13, 0.04) * hurt * 0.5;
}      // FIRST_PASS
}
