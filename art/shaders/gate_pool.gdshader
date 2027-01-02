shader_type spatial;
// Still water lying on the ground before a gate (scripts/beyond/gate_sights.gd `_pools`): rain in the hollows, brine on
// the sand, bare ice. It mirrors what stands on the screen above it, the giant first of all, so it costs three
// looks at the picture and no second drawing. The bank of air behind the giant is see-through and not in
// that picture yet: it is worked out here again.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

#include "res://art/shaders/include/gate_mirror.gdshaderinc"
uniform float cover : hint_range(0.0, 1.0) = 0.45;      // how much of the level ground it takes
uniform float bright = 1.0;
uniform float ice : hint_range(0.0, 1.0) = 0.0;         // 1: a gloss over what lies there, no water
uniform vec3 deep : source_color = vec3(0.05, 0.06, 0.07);
uniform vec2 first_step = vec2(0.0); // a pool lies here for certain, at the traveller's feet
uniform vec2 further_on = vec2(0.0); // and here, a third of the way to the giant
varying vec3 here;

void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = here.xz;
	float lies = sn_fbm(q * 0.15 + 3.0) * 0.72 + sn_noise(q * 0.62 + 11.0) * 0.20 + sn_noise(q * 2.6) * 0.08;
	lies += 0.22 * max(exp(-dot(q - first_step, q - first_step) / 15.0), exp(-dot(q - further_on, q - further_on) / 24.0));
	float level = lies - (1.0 - COLOR.r) * (0.15 + 0.9 * sn_noise(q * 0.45 + 50.0)) - (1.0 - COLOR.g) * 0.5 - (1.0 - cover);
	float wet = smoothstep(0.0, mix(0.085, 0.016, ice), level + 0.016 * (sn_noise(q * 7.0) - 0.5));
	float damp = smoothstep(-0.13, 0.01, level + 0.05 * (sn_noise(q * 5.0 + 3.0) - 0.5)) * (1.0 - ice);
	ALPHA = 0.0;
	ALBEDO = deep * 0.25;
	if (damp + wet > 0.0) {
		vec3 view = normalize(here - CAMERA_POSITION_WORLD);
		float far_ = length(here - CAMERA_POSITION_WORLD);
		float calm_ = mix(1.0, 0.25, ice) * mix(1.0, 0.35, smoothstep(5.0, 22.0, far_));      // (seen flat along it, a ripple throws the picture far off)
		vec2 wave = vec2(sn_noise(q * 1.7 + TIME * 0.25) - 0.5, sn_noise(q * 1.7 + 30.0 - TIME * 0.22) - 0.5) * 0.055 + vec2(sn_noise(q * 6.0 + TIME * 0.5) - 0.5, sn_noise(q * 6.0 + 9.0 - TIME * 0.4) - 0.5) * 0.030;
		vec3 up = normalize(vec3(wave.x * calm_, 1.0, wave.y * calm_));
		vec3 back = reflect(view, up);
		back.y = max(back.y, 0.01);
		vec3 seen = in_the_mirror(here, back, CAMERA_POSITION_WORLD, VIEW_MATRIX, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		float mirror = mix(glance_of(back) * 1.3, mix(0.22, 0.92, pow(1.0 - clamp(back.y, 0.0, 1.0), 2.5)), ice * 0.5) * bright;
		// On a mere gloss the giant shows and little else: the edge of a hill in it would read as a seam in the ground.
		vec2 to_him = normalize(giant.xz - here.xz);
		mirror *= mix(1.0, mix(0.30, 1.0, smoothstep(0.80, 0.96, dot(normalize(back.xz), to_him))), ice);
		// The ground shows through: wet and dark under it, a little browner where it is deeper, the picture laid faintly over that.
		float hides = mix(damp * 0.48, mix(0.50, 0.72, smoothstep(0.05, 0.22, level)), wet);
		float whole = mirror * wet + hides * (1.0 - mirror * wet);
		vec3 water = (seen * mirror * wet + deep * hour * mix(0.10, 0.30, wet) * hides * (1.0 - mirror * wet)) / max(whole, 0.001);
		ALBEDO = mix(water, seen, ice);
		ALPHA = mix(whole, wet * mirror, ice) * smoothstep(95.0, 70.0, far_);
	}
}
