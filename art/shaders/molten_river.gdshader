shader_type spatial;
// Molten metal running from the smith king's seat (scripts/beyond/gate_sights.gd, Stonehorn Rise): black crust in
// plates that drift with the flow, white-hot where it splits, dull red at the banks. UV in metres: across, along.
// COLOR.r: 1 in the middle, 0 at the bank. COLOR.g: 1 at its spring, 0 where it has gone cold.
render_mode blend_mix, depth_draw_opaque, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform float strength = 1.8;
uniform float fall : hint_range(0.0, 1.0) = 0.0;      // poured down something: quicker, drawn out into strands, hardly any crust

vec2 plate_at(vec2 cell) {
	return fract(sin(vec2(dot(cell, vec2(127.1, 311.7)), dot(cell, vec2(269.5, 183.3)))) * 43758.5453);
}

// Plates of crust: x is how far a spot is from the crack around its plate, y tells the plates apart.
// (Lines out of lattice noise lay in rows and columns and looked woven from a low eye.)
vec2 plates_at(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = p - cell;
	float first = 9.0;
	float second = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 h = plate_at(cell + o);
			float d = length(o + h * 0.9 - f);
			if (d < first) {
				second = first;
				first = d;
				id = h.x;
			} else {
				second = min(second, d);
			}
		}
	}
	return vec2(second - first, id);
}

// The whole stream runs at one speed: a speed that differed from bank to bank sheared the pattern apart as time went on, into a weave.
void fragment() {
	vec2 q = vec2(UV.x * 0.9, UV.y * 0.55 - TIME * 0.09);
	q = mix(q, vec2(UV.x * 1.5, UV.y * 0.16 - TIME * 0.45), fall);
	vec2 bend = vec2(sn_noise(q * 0.9), sn_noise(q * 0.9 + 7.0)) - 0.5;
	float px = max(fwidth(UV.x), fwidth(UV.y));      // it may lie across the view as well as along it
	const mat2 ASLANT = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	vec2 big = plates_at(ASLANT * q * 0.62 + bend * 0.9);
	vec2 small = plates_at(ASLANT * ASLANT * q * 1.7 + bend * 1.4 + 11.0);
	float soft = clamp(px * 0.8, 0.0, 0.25);
	float seam = max(1.0 - smoothstep(0.03, 0.16 + soft, big.x), (1.0 - smoothstep(0.02, 0.10 + soft, small.x)) * 0.65 * smoothstep(0.8, 0.2, px) * step(0.35, big.y));
	float skin = smoothstep(0.35, 0.75, sn_noise(q * 0.45 + 3.0));      // open pools between the plates
	// Seen low and from afar the plates are finer than a pixel: long slow streaks along the flow stand in for them.
	float far = smoothstep(0.35, 1.5, px);
	float streak = smoothstep(0.30, 0.75, sn_noise(vec2(UV.x * 0.55, UV.y * 0.035 - TIME * 0.006)));
	streak = mix(streak, sn_noise(vec2(UV.y * 0.09 - TIME * 0.02, 4.0)), smoothstep(0.4, 1.2, fwidth(UV.x)));
	float plates = mix(max(seam, skin * mix(0.38, 0.8, fall)), 0.22 + 0.45 * streak, far);
	plates = mix(plates, 0.12 + 0.88 * smoothstep(0.32, 0.72, 0.6 * sn_noise(vec2(UV.x * 1.6 + 0.6 * sn_noise(vec2(UV.x * 0.8, UV.y * 0.10 - TIME * 0.4)), UV.y * 0.07 - TIME * 0.5)) + 0.4 * sn_noise(vec2(UV.x * 4.2, UV.y * 0.16 - TIME * 0.8))), fall);
	float hot = clamp(plates * (0.25 + 0.75 * COLOR.g) + COLOR.g * COLOR.g * mix(0.10, 0.45, fall) * (1.0 - 0.7 * fall), 0.0, 1.0) * smoothstep(0.16, 0.46, COLOR.r + (sn_noise(UV * 0.8) - 0.5) * 0.30 * (1.0 - fall));      // cooled black along its banks, torn
	if (fall > 0.0) {      // poured: a white heart in lumps that stretch as they drop, skinned over dark and red along its torn sides
		float lump = sn_noise(vec2(UV.x * 0.55 + 3.0, UV.y * 0.16 - TIME * 0.55)) * 0.6 + sn_noise(vec2(UV.x * 1.7, UV.y * 0.34 - TIME * 1.1)) * 0.4;
		float strand = sn_noise(vec2(UV.x * 2.6 + 1.3 * sn_noise(vec2(UV.y * 0.22 - TIME * 0.5, 2.0)), UV.y * 0.10 - TIME * 0.6));
		float scab = smoothstep(0.50, 0.62, sn_noise(vec2(UV.x * 1.3 + 8.0, UV.y * 0.30 - TIME * 0.55)) * 0.7 + strand * 0.3);
		float heart = smoothstep(0.10, 0.95, COLOR.r + (lump - 0.5) * 0.9 + (strand - 0.5) * 0.5);
		// Skinned over black as it drops, in ropes, and split along them: the fire shows in the splits and in the heart of it.
		vec2 run = vec2(UV.x * 1.15 + 0.9 * sn_noise(vec2(UV.y * 0.16 - TIME * 0.42, 5.0)), UV.y * 0.085 - TIME * 0.40);
		float split = max(1.0 - smoothstep(0.0, 0.085, abs(sn_noise(run) - 0.5)), (1.0 - smoothstep(0.0, 0.075, abs(sn_noise(run * vec2(2.3, 2.9) + 9.0) - 0.5))) * 0.7);
		float torn = 1.0 - smoothstep(0.0, 0.10, abs(sn_noise(vec2(UV.x * 0.7 + lump * 2.0, UV.y * 0.42 - TIME * 0.62)) - 0.5));
		hot = mix(hot, clamp(0.10 + 0.34 * heart * (1.0 - scab) + split * (0.35 + 0.65 * heart) + torn * 0.30 * heart, 0.0, 1.0), fall);
	}
	float grain = mix(sn_noise(UV * 3.1), 0.5, smoothstep(0.08, 0.3, px));
	ALBEDO = mix(vec3(0.045, 0.038, 0.036), vec3(0.10, 0.075, 0.06), grain) * (1.0 - hot);
	EMISSION = mix(vec3(0.55, 0.045, 0.004), vec3(1.0, 0.42, 0.07), smoothstep(0.15, 0.75, hot)) * hot * strength + vec3(1.0, 0.75, 0.35) * pow(hot, 5.0) * strength * 0.6;
	EMISSION = mix(EMISSION, (mix(vec3(0.30, 0.012, 0.0), vec3(0.95, 0.17, 0.008), smoothstep(0.08, 0.60, hot)) * (0.20 + 0.65 * hot) + vec3(1.0, 0.46, 0.08) * pow(hot, 6.0) * 0.8) * strength, fall);
	ROUGHNESS = mix(0.75, 0.35, hot);
	SPECULAR = 0.3;
	ALPHA = smoothstep(0.0, 0.12, COLOR.r + (grain - 0.5) * 0.15 - mix(0.16, 0.34, fall) * sn_noise(mix(UV * 1.3, vec2(UV.x * 0.3, UV.y * 0.28 - TIME * 0.5), fall) + 9.0));
}
