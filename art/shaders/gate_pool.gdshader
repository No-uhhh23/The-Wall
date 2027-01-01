shader_type spatial;
// Still water lying on the ground before a gate (scripts/beyond/gate_sights.gd `_pools`): rain in the hollows, brine on
// the sand, bare ice. It mirrors what stands on the screen above it, the giant first of all, so it costs three
// looks at the picture and no second drawing. The bank of air behind the giant is see-through and not in
// that picture yet: it is worked out here again.
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D picture : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D behind : hint_depth_texture, repeat_disable, filter_nearest;
uniform float cover : hint_range(0.0, 1.0) = 0.45;      // how much of the level ground it takes
uniform float bright = 1.0;
uniform float ice : hint_range(0.0, 1.0) = 0.0;         // 1: a gloss over what lies there, no water
uniform vec3 deep : source_color = vec3(0.05, 0.06, 0.07);
uniform vec3 sky : source_color = vec3(0.4, 0.45, 0.5);      // where the mirror finds nothing
uniform vec4 giant = vec4(0.0);      // where it stands, and its size
uniform vec2 first_step = vec2(0.0); // a pool lies here for certain
uniform vec3 bank_at = vec3(0.0);    // the bank of air behind it (STAGE), as in sight_glow
uniform vec2 bank_half = vec2(0.0);
uniform vec3 bank_low : source_color = vec3(0.0);
uniform vec3 bank_high : source_color = vec3(0.0);
uniform float bank_thick = 0.0;
uniform float bank_calm = 0.0;
uniform vec4 disc = vec4(0.0);
uniform vec3 disc_light : source_color = vec3(1.0, 0.80, 0.50);
uniform float hour = 1.0;
varying vec3 here;

void vertex() {
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 q = here.xz;
	float lies = sn_fbm(q * 0.15 + 3.0) * 0.72 + sn_noise(q * 0.62 + 11.0) * 0.20 + sn_noise(q * 2.6) * 0.08;
	lies += 0.20 * exp(-dot(q - first_step, q - first_step) / 16.0);
	float level = lies - (1.0 - COLOR.r) * 0.6 - (1.0 - COLOR.g) * 0.5 - (1.0 - cover);
	float wet = smoothstep(0.0, 0.016, level);
	float damp = smoothstep(-0.055, 0.0, level) * (1.0 - ice);
	ALPHA = 0.0;
	ALBEDO = deep * 0.25;
	if (damp + wet > 0.0) {
		vec3 view = normalize(here - CAMERA_POSITION_WORLD);
		float far_ = length(here - CAMERA_POSITION_WORLD);
		float calm_ = mix(1.0, 0.25, ice);
		vec2 wave = vec2(sn_noise(q * 1.7 + TIME * 0.25) - 0.5, sn_noise(q * 1.7 + 30.0 - TIME * 0.22) - 0.5) * 0.030 + vec2(sn_noise(q * 6.0 + TIME * 0.5) - 0.5, sn_noise(q * 6.0 + 9.0 - TIME * 0.4) - 0.5) * 0.012;
		vec3 up = normalize(vec3(wave.x * calm_, 1.0, wave.y * calm_));
		vec3 back = reflect(view, up);
		back.y = max(back.y, 0.01);
		vec3 seen = sky * hour;
		float reach = max(distance(giant.xz, here.xz), 40.0);
		vec4 c = PROJECTION_MATRIX * VIEW_MATRIX * vec4(here + back * reach, 1.0);
		bool open_ = true;
		if (c.w > 0.0) {
			vec2 uv = clamp(c.xy / c.w * 0.5 + 0.5, vec2(0.004), vec2(0.996));
			float d = textureLod(behind, uv, 0.0).r;
			vec4 s = INV_PROJECTION_MATRIX * vec4(uv * 2.0 - 1.0, d, 1.0);
			float away = d <= 0.0 ? 100000.0 : length(s.xyz / s.w);
			if (away > far_ + 12.0) {
				seen = textureLod(picture, uv, 0.0).rgb;
				open_ = away > distance(bank_at, CAMERA_POSITION_WORLD);
			} else {
				seen *= 0.45;      // somebody stands between: dark in the mirror
				open_ = false;
			}
		}
		if (open_ && bank_thick > 0.0) {
			vec2 to = bank_at.xz - here.xz;
			vec2 dir = normalize(to);
			vec3 hit = here + back * length(to) / max(dot(back.xz, dir), 0.05);
			vec2 p = vec2(dot(hit.xz - bank_at.xz, vec2(-dir.y, dir.x)), bank_at.y - hit.y) / bank_half;
			float sheet = smoothstep(1.0, 0.70, abs(p.x)) * smoothstep(-1.0, -0.20, p.y);
			float soft = smoothstep(1.15, 0.25, length(vec2(p.x, max(-p.y, 0.0))));
			vec3 air = mix(bank_low, bank_high, smoothstep(0.62, -0.62, p.y) * bank_calm);
			if (disc.z > 0.0) {
				float from = length((p - disc.xy) * vec2(disc.w, 1.0)) / disc.z;
				air = mix(air, disc_light, 0.5 * exp(-max(from - 1.0, 0.0) * 0.85)) + disc_light * (1.3 * smoothstep(1.06, 0.94, from) + 0.35 * exp(-max(from - 1.0, 0.0) * 2.2));
			}
			seen = mix(seen, air * hour, bank_thick * mix(soft, sheet, bank_calm));
		}
		float glance = pow(1.0 - clamp(back.y, 0.0, 1.0), 2.5);
		float mirror = mix(0.22, 0.92, glance) * bright;
		ALBEDO = mix(mix(deep * 0.25, deep * hour * 0.5 + seen * mirror, wet), seen, ice);
		ALPHA = mix(max(damp * 0.55, wet * 0.94), wet * mirror, ice) * smoothstep(95.0, 70.0, far_);
	}
}
