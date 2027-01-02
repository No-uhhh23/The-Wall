shader_type spatial;
// The light in a great sight before a gate (scripts/beyond/gate_sights.gd): inside a skull it is seen
// through the sockets, behind a figure it is a halo. `veil`: a hanging sheet of it, filling a doorway.
render_mode unshaded, blend_premul_alpha, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0);
uniform float strength = 1.0;
uniform bool veil = false;
uniform bool mist = false;      // spray, rolling up from where water strikes
uniform float rays = 0.0;       // breaks the round glow into long rays that turn slowly
uniform bool ring = false;      // a veil stretched in a round frame
uniform float smoke = 0.0;      // a bank of air behind a giant, thick enough to hide what lies there: the giant stands clear before it
uniform float calm = 0.0;       // the bank is still air, not smoke: light low over the land, going over into `above` higher up, with long thin streaks of mist
uniform vec3 above : source_color = vec3(0.0);
uniform vec4 disc = vec4(0.0);       // a low sun in that still air: where on the sheet, how large (of half its height), how wide the sheet is for its height
uniform vec3 disc_light : source_color = vec3(1.0, 0.80, 0.50);
uniform float hour = 1.0;       // how much light is on it
uniform float hides = 0.0;      // by night the ring is a moon of its own: no stars shine through it
uniform sampler2D behind : hint_depth_texture, repeat_disable, filter_nearest;

float billow(vec2 q) {
	float sum = 0.0;
	float part = 0.5;
	for (int i = 0; i < 5; i++) {
		sum += part * abs(sn_noise(q) * 2.0 - 1.0);
		q = mat2(vec2(1.68, 1.26), vec2(-1.26, 1.68)) * q + vec2(3.7, 1.9);
		part *= 0.52;
	}
	return sum;
}

void vertex() {
	if (!veil) {
		MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a = 0.0;
	ALPHA = 0.0;      // only adds light
	// These cards fill much of the picture, and the patterns are dear: they are worked out only where something shows.
	if (smoke > 0.0) {
		// all of it below
	} else if (ring) {
		float r = length(p);
		float th = atan(p.y, p.x);
		float swirl = sn_noise(vec2(p.x, p.y) * 3.0 + vec2(cos(r * 5.0 - TIME * 0.06), sin(r * 5.0 - TIME * 0.06)) * 1.3);
		float fine = sn_noise(p * 9.0 + swirl * 2.0);
		// a bright rim that falls off softly inward, and thin threads turning in the clear middle
		float thread = sn_noise(vec2(r * 16.0 + swirl * 5.0, 3.0)) * sn_noise(vec2(cos(th + r * 3.0 - TIME * 0.02), sin(th + r * 3.0 - TIME * 0.02)) * 4.0);
		a = (0.05 + 2.6 * exp(-(1.0 - r) * 14.0) + 1.0 * exp(-(1.0 - r) * 4.5) + 0.22 * thread * smoothstep(0.1, 0.8, r) + 0.08 * fine * r) * smoothstep(1.0, 0.985, r);
		float sky = step(textureLod(behind, SCREEN_UV, 0.0).r, 0.0);
		float seas = smoothstep(0.35, 0.68, sn_noise(p * 3.1 + 3.0) * 0.55 + sn_noise(p * 7.3 + 8.0) * 0.30 + sn_noise(p * 19.0) * 0.15);
		float pits = smoothstep(0.62, 0.74, sn_noise(p * 13.0 + 21.0)) * (1.0 - seas);
		ALPHA = hides * smoothstep(1.0, 0.985, r) * mix(0.62, 1.0, sky);      // the towers stand dark before its face
		a = mix(a, a * mix(0.25, 1.0, sky), hides);
		a += hides * smoothstep(1.0, 0.985, r) * sky * (0.34 + 0.95 * seas - 0.24 * pits + 0.35 * smoothstep(0.80, 0.98, r)) * mix(1.0, 0.70, r * r);
	} else if (veil) {
		vec2 q = vec2(p.x * 1.6, p.y * 1.1);
		float fall = sn_noise(q * vec2(5.0, 1.1) + vec2(sn_noise(q * 2.0 + TIME * 0.05) * 1.2, TIME * 0.16));
		float fine = sn_noise(q * vec2(14.0, 2.2) + vec2(0.0, TIME * 0.31));
		float edge = smoothstep(1.0, 0.55, abs(p.x)) * smoothstep(-1.0, -0.6, p.y) * smoothstep(1.0, 0.8, p.y);
		a = (0.25 + 0.75 * smoothstep(0.32, 0.75, fall * 0.7 + fine * 0.3)) * edge;
	} else {
		float d = length(p);
		float breath = 0.88 + 0.12 * sin(TIME * 0.9 + NODE_POSITION_WORLD.x);
		a = (exp(-d * d * 4.0) * 0.45 + exp(-d * d * 30.0) * 1.1) * smoothstep(1.0, 0.6, d) * breath;
		if (rays > 0.0 && d < 1.0) {
			float th = atan(p.y, p.x);
			vec2 on = vec2(cos(th), sin(th));
			float beam = smoothstep(0.30, 0.90, sn_noise(on * 3.1 + TIME * 0.015)) * 0.75 + smoothstep(0.35, 0.90, sn_noise(on * 8.0 - TIME * 0.02 + d * 0.8)) * 0.35;
			beam *= 0.35 + 0.9 * sn_noise(p * 2.3 + 5.0 - TIME * 0.03);      // broken by what drifts through it
			a = mix(a, (exp(-d * d * 7.0) * 0.22 + beam * exp(-d * 1.9) * 0.75) * smoothstep(1.0, 0.5, d) * smoothstep(0.05, 0.25, d), rays);
		}
		if (mist) {
			a = smoothstep(1.0, 0.1, length(p * vec2(1.0, 1.0 + 0.6 * step(0.0, p.y))));
			if (a > 0.0) {
				vec2 q = p * 2.2 + vec2(NODE_POSITION_WORLD.x, TIME * 0.22);
				float roll = sn_noise(q + sn_noise(q * 1.7 - TIME * 0.1) * 0.9) * 0.65 + sn_noise(q * 2.9 + TIME * 0.12) * 0.35;
				a *= smoothstep(0.25, 0.75, roll);
			}
		}
	}
	vec3 tint = colour;
	if (smoke > 0.0) {
		vec4 there = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(behind, SCREEN_UV, 0.0).r, 1.0);
		float gap = VERTEX.z - there.z / there.w;
		float thick = smoothstep(0.0, 11.0, gap);      // no line where it meets a hill
		thick *= smoothstep(1.0, 0.80, abs(p.x)) * smoothstep(-1.0, -0.72, -p.y) * smoothstep(-1.0, -0.45, p.y);
		float round_ = 1.0 - length(vec2(p.x, max(p.y * -1.0, 0.0) * 1.0 + max(p.y, 0.0) * 0.35));      // thick at the ground, torn above
		if (thick > 0.0) {
			vec2 q = vec2(p.x * 1.7 + NODE_POSITION_WORLD.x * 0.01, p.y * 1.3);
			vec2 drift = q * 1.35 + vec2(TIME * 0.012, 0.0);
			float heap = billow(drift);      // heaped up in heads, dark in the folds between
			float roll = sn_noise(q * 1.25 + sn_noise(q * 2.3) * 0.8 + vec2(TIME * 0.012, 0.0)) * 0.55 + sn_noise(q * 3.9 + vec2(TIME * 0.02, -TIME * 0.006)) * 0.30 + sn_noise(q * 9.0 - TIME * 0.02) * 0.15;
			roll = mix(roll, 0.15 + 1.1 * heap, 0.45);      // its edge is heaped too
			thick *= smoothstep(-0.06, 0.92, round_ * 1.20 + (roll - 0.5) * 0.95);      // it thins out into the sky, without an edge
			ALPHA = thick * smoke;
			if (calm > 0.0) {
				vec2 lie = vec2(p.x * 1.5 + NODE_POSITION_WORLD.x * 0.01 + TIME * 0.004, p.y * 6.0);
				float streak = sn_noise(lie + sn_noise(lie * vec2(2.1, 0.7)) * 0.7) * 0.65 + sn_noise(lie * vec2(3.3, 2.4) + 9.0) * 0.35;
				float high = smoothstep(0.62, -0.62, p.y + (streak - 0.5) * 0.34);
				float still = smoothstep(0.0, 14.0, gap) * smoothstep(1.0, 0.70, abs(p.x)) * smoothstep(-1.0, -0.20, p.y) * smoothstep(1.0, 0.72, p.y);
				thick = mix(thick, still * (0.90 + 0.10 * streak), calm);
				ALPHA = thick * smoke;
				tint = mix(colour, above, high * calm);
				if (disc.z > 0.0) {
					float far_ = length((p - disc.xy) * vec2(disc.w, 1.0)) / disc.z;
					ALPHA = mix(thick * smoke, smoothstep(0.0, 14.0, gap), smoothstep(5.2, 4.0, far_));      // the true sun behind the dust would be a second one
					float bands = smoothstep(0.42, 0.62, sn_noise(vec2(p.x * 2.6 + TIME * 0.006, p.y * 26.0)));
					float face = smoothstep(1.10, 0.86, far_) * (0.45 + 0.55 * smoothstep(1.0, -0.8, (p.y - disc.y) / disc.z)) * (1.0 - 0.55 * bands * smoothstep(-0.5, 0.9, (p.y - disc.y) / disc.z)) * (1.0 + 0.9 * exp(-far_ * far_ * 3.0));      // dust lies across its foot
					tint = mix(tint, disc_light, clamp(0.50 * exp(-max(far_ - 1.0, 0.0) * 0.85), 0.0, 1.0));
					tint += disc_light * (1.5 * face + 0.35 * exp(-max(far_ - 1.0, 0.0) * 2.2));
				}
				a = mix(0.0, ALPHA * (0.86 + 0.28 * streak) * hour / max(strength, 0.001), calm);
			}
			if (thick > 0.0 && calm < 1.0) {
				float lit = (heap - billow(drift + vec2(0.07, -0.10))) * 1.6 + (heap - 0.34) * 0.5;
				float bulk = mix(5.0, 0.75, smoothstep(0.10, 0.45, max(colour.r, colour.b)));      // a dark storm shows its towers by their lit shoulders alone
				a += (1.0 - calm) * ALPHA * clamp(0.66 + 0.62 * roll + bulk * lit, 0.25, 4.0) * hour / max(strength, 0.001);
			}
		}
	}
	// A bank lit by fire from below glows at its heart alone: further out it is black smoke with red in it.
	float embers = smoke > 0.0 && colour.r > 0.8 && colour.b < 0.3 ? smoothstep(0.20, 0.95, length(vec2(p.x, (p.y - 0.45) * 0.8))) : 0.0;
	ALBEDO = mix(mix(tint, vec3(1.0, 0.84, 0.62), hides * 0.6), vec3(0.085, 0.022, 0.020), embers) * a * strength;
}
