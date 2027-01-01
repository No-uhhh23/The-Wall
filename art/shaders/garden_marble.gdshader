shader_type spatial;
// The marble of Lily's fountain court (tools/garden/carve.py): the carving is in
// normal_tex (normals in the model's own space), mask_tex says how open each spot
// is to the sky (r), what is gilded (g) and how thin the stone is (b: light comes
// through petals and feathers). The veins are worked out here, so they run on
// through the whole block and stay sharp however close you stand.
// COLOR.r = how much water runs over it.
render_mode world_vertex_coords, cull_disabled;      // (deep relief folds over here and there: no holes there)

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;     // w = time (the garden's one clock)
global uniform float night_amount;

uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 stone : source_color = vec4(0.815, 0.798, 0.762, 1.0);
uniform vec4 cloud : source_color = vec4(0.70, 0.70, 0.715, 1.0);
uniform vec4 vein : source_color = vec4(0.50, 0.49, 0.50, 1.0);
uniform vec4 vein_gold : source_color = vec4(0.78, 0.60, 0.34, 1.0);
uniform vec4 gold : source_color = vec4(1.0, 0.74, 0.32, 1.0);
uniform vec4 soot : source_color = vec4(0.49, 0.45, 0.39, 1.0);
uniform vec4 moss : source_color = vec4(0.30, 0.36, 0.16, 1.0);
// World height of the pool's water; stone under it and just over it is wet.
uniform float water_y = -1000.0;
// World height of the ground: damp and moss gather there.
uniform float ground_y = -1000.0;
uniform float glow = 0.0;           // the lamps under the water, at night (0..1)
uniform vec3 glow_at = vec3(0.0);

varying vec3 v_world;
varying float v_wet;
varying vec3 v_obj;
varying float v_thin;
varying float v_gloss;
varying float v_open;
varying vec3 v_shut;                // the basin's outer wall: which way the pool is, whose lamp can't reach it

float n3(vec3 p) {
	// value noise in three dimensions out of two slices of the shared one
	float z = floor(p.z);
	float f = p.z - z;
	f = f * f * (3.0 - 2.0 * f);
	return mix(sn_noise(p.xy + z * vec2(37.17, 17.31)), sn_noise(p.xy + (z + 1.0) * vec2(37.17, 17.31)), f);
}

void vertex() {
	v_world = VERTEX;
	v_wet = COLOR.r;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 m = texture(mask_tex, UV).rgb;
	vec3 on = texture(normal_tex, UV).xyz * 2.0 - 1.0;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * on);
	vec3 p = v_world;
	v_open = m.r;
	v_thin = m.b;
	float gild = smoothstep(0.35, 0.65, m.g);

	// Veins: thin lines where a bent noise crosses its middle, in two sizes, and clouds between.
	vec3 bend = vec3(n3(p * 1.7 + 3.1), n3(p * 1.7 + 17.7), n3(p * 1.7 + 41.3)) - 0.5;
	vec3 q = p + bend * 0.55;
	float a = n3(q * vec3(2.1, 1.3, 2.1) + 7.0);
	float fine = n3(q * 6.3 + 29.0);
	float w = 0.35 + 0.9 * n3(p * 3.0 + 11.0);
	float in_cloud = 1.0 - smoothstep(0.0, 0.17, abs(a - 0.5));
	float big = (1.0 - smoothstep(0.0, 0.022 * w, abs(a - 0.5))) * smoothstep(0.30, 0.62, n3(p * 2.3 + 90.0));
	float small = (1.0 - smoothstep(0.0, 0.05 * w, abs(fine - 0.5))) * (0.25 + in_cloud);
	float haze = smoothstep(0.38, 0.78, a + (fine - 0.5) * 0.35) * 0.55 + in_cloud * 0.42;
	vec3 c = mix(stone.rgb, cloud.rgb, haze * 0.75);
	c = mix(c, vein.rgb, clamp(big * 0.42 + small * 0.22, 0.0, 1.0));
	c = mix(c, vein_gold.rgb, big * smoothstep(0.45, 0.7, n3(p * 1.9 + 71.0)) * 0.38);
	// years of weather: dust in the cuts, moss low down where it never dries
	float cut = 1.0 - smoothstep(0.15, 0.62, m.r);
	float grain = sn_noise(p.xz * 31.0 + p.y * 23.0);
	c = mix(c, c * soot.rgb * 1.45, cut * (0.38 + 0.3 * grain));
	float patchy = n3(p * 4.3 + 5.0);
	float side = 1.0 - smoothstep(0.35, 0.75, abs(wn.y));          // rain runs down what stands upright
	float streak = side * smoothstep(0.52, 0.78, n3(vec3(p.x * 8.0, p.y * 0.7, p.z * 8.0) + 33.0) * 0.8 + patchy * 0.28);
	c = mix(c, c * vec3(0.80, 0.79, 0.71), streak * 0.55);
	float low = 1.0 - smoothstep(0.0, 0.34, p.y - ground_y);
	float green = low * smoothstep(0.40, 0.72, patchy + (1.0 - m.r) * 0.62 - 0.12 + low * 0.12 + (grain - 0.5) * 0.3) * step(ground_y, p.y);
	c = mix(c, moss.rgb * (0.7 + 0.6 * grain), green * 0.68);
	// green where the pool laps, and the cranes' rocks are rocks with moss on them
	float above = p.y - water_y;
	float r = length(p.xz - glow_at.xz);
	float outer = smoothstep(2.54, 2.62, r) * (1.0 - smoothstep(0.10, 0.15, above)) * step(-3.0, above);
	v_shut = (VIEW_MATRIX * vec4((glow_at.x - p.x) / max(r, 0.1), 0.0, (glow_at.z - p.z) / max(r, 0.1), 0.0)).xyz * outer;
	float lap = smoothstep(-0.12, -0.01, above) * (1.0 - smoothstep(0.010, 0.050 + 0.05 * a, above));
	c = mix(c, moss.rgb * 1.25 + 0.04, lap * (0.30 + 0.45 * smoothstep(0.35, 0.65, patchy)));
	float rocky = smoothstep(0.80, 0.95, r) * (1.0 - smoothstep(1.98, 2.12, r)) * (1.0 - smoothstep(0.09, 0.15, above + (grain - 0.5) * 0.03)) * step(-0.4, above);
	c = mix(c, vec3(0.36, 0.35, 0.32) * (0.75 + 0.5 * n3(p * 14.0)), rocky * 0.85);
	float tuft = rocky * smoothstep(0.38, 0.62, wn.y * 0.30 + n3(p * 11.0 + 3.0) * 0.62);
	c = mix(c, moss.rgb * (0.65 + 0.9 * sn_noise(p.xz * 60.0 + p.y * 40.0)), tuft * 0.9);

	// what people walk on is never quite white
	float trodden = (1.0 - smoothstep(0.03, 0.13, p.y - ground_y)) * step(ground_y, p.y) * smoothstep(0.6, 0.95, wn.y);
	c = mix(c, c * mix(vec3(0.62, 0.58, 0.50), vec3(0.80, 0.78, 0.74), smoothstep(0.35, 0.65, n3(p * 5.0 + 60.0) + (grain - 0.5) * 0.25)), trodden);

	// Wet: darker and shining, a thin film creeping down it.
	float line = (1.0 - smoothstep(-0.02, 0.09 + 0.05 * a, p.y - water_y)) * step(water_y - 3.0, p.y);
	float t = plant_wind.w;
	float film = n3(vec3(p.x * 9.0, p.y * 3.2 + t * 1.7, p.z * 9.0));
	float run = clamp(v_wet * smoothstep(0.30, 0.62, film * 0.5 + v_wet * 0.45), 0.0, 1.0);
	float wet = max(line, run);
	wn = normalize(wn + vec3(film - 0.5, 0.0, n3(vec3(p.z * 9.0, p.y * 3.2 + t * 1.7, p.x * 9.0 + 9.0)) - 0.5) * 0.30 * run);
	c *= mix(1.0, 0.84, wet * (1.0 - gild));

	c = mix(c, gold.rgb * mix(0.62, 1.06, smoothstep(0.2, 0.8, m.r)) * (0.9 + 0.2 * grain), gild);
	ALBEDO = clamp(c, 0.0, 1.0);
	AO = mix(m.r, 1.0, 0.35);
	AO_LIGHT_AFFECT = 0.35;
	METALLIC = gild * 0.55;
	v_gloss = mix(mix(mix(0.38, 1.0, wet), 1.4, gild), 0.12, rocky * 0.9);
	ROUGHNESS = mix(mix(mix(0.42, 0.14, wet), 0.30, gild), 0.7, rocky * 0.9);
	SPECULAR = 0.45;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	// Light wanders about inside marble, so its shady side is never dark. (Forward+ skips light()
	// in full shadow; the Compatibility renderer doesn't, and gets this there.)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	EMISSION = ALBEDO * mix(vec3(0.385, 0.370, 0.365), vec3(0.022, 0.028, 0.048), night_amount) * (0.45 + 0.55 * m.r);
#endif
	// The light under the water, coming up on what hangs over it.
	if (glow > 0.0) {
		vec3 d = p - glow_at;
		float up = clamp(0.55 - wn.y * 0.6, 0.0, 1.0);
		up *= 1.0 - outer;
		EMISSION += ALBEDO * vec3(0.42, 0.86, 0.92) * glow * up * exp(-max(d.y, 0.0) * 0.75) * exp(-length(d.xz) * 0.16) * (0.35 + 0.65 * m.r);
	}
}      // FIRST_PASS
}

// The game's soft two-tone light (include/toon_lighting), with light sinking into
// the stone: a warm bleed past the shadow's edge, and thin petals lit from behind.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.10, 0.16, ndl + 0.06);
	float half_lit = smoothstep(-0.70, -0.30, ndl) * 0.50;
	float facing = 1.0;                  // a lamp has no shadow here: it must not reach round the stone
	if (!LIGHT_IS_DIRECTIONAL) {
		facing = smoothstep(-0.55, 0.10, ndl);
		half_lit *= facing;
		float shut = 1.0 - smoothstep(0.25, 0.6, dot(LIGHT, v_shut));
		facing *= shut;
		half_lit *= shut;
		lit *= shut;
	}
	float ramp = max(lit * mix(0.60, 1.0, smoothstep(0.0, 0.85, ndl)), half_lit);
	float fade = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float shadow = LIGHT_IS_DIRECTIONAL ? smoothstep(0.25, 0.75, ATTENUATION) * smoothstep(0.02, 0.26, ndl) : ATTENUATION;
	float amount = ramp * shadow;
	vec3 lc = LIGHT_COLOR / PI;
	float bleed = lit * (1.0 - lit) * 4.0;
	DIFFUSE_LIGHT += lc * (vec3(amount) + vec3(0.47, 0.46, 0.51) * 0.62 * fade * facing * (1.0 - amount) * (0.25 + 0.75 * v_open)
			+ vec3(0.55, 0.26, 0.10) * bleed * 0.22 * shadow);
	float through = clamp(-ndl, 0.0, 1.0) * v_thin;
	DIFFUSE_LIGHT += lc * vec3(1.0, 0.80, 0.55) * through * 0.55 * mix(shadow, fade, 0.35);
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float s = smoothstep(0.35, 0.65, pow(nh, mix(40.0, 220.0, clamp(v_gloss - 0.35, 0.0, 1.0)))) + pow(nh, 18.0) * 0.18;
	SPECULAR_LIGHT += lc * s * v_gloss * 0.9 * amount;
	float rim = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	SPECULAR_LIGHT += lc * vec3(1.0, 0.95, 0.82) * smoothstep(0.76, 0.90, rim) * 0.22 * mix(fade, amount, 0.8);
}
