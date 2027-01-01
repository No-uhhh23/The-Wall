shader_type spatial;
// The Unfallen from inside (scripts/beyond/unfallen/): the walls of the road
// tunnel, the great hall and the way up to the crest. Opaque. In here it is
// always the afternoon it happened: old daylight stands in the water, brightest
// low down and at the top of the hall, and the shadows of the people who ran are
// still in it. They take one step with every daily slip (stride).
// COLOR.r = height over the road / 200, COLOR.g = 0 tunnel .. 1 hall, UV = metres / 10.
render_mode cull_back, fog_disabled, shadows_disabled, specular_disabled, diffuse_lambert;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D crowd_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec3 old_day : source_color = vec3(1.0, 0.64, 0.27);
uniform vec3 old_high : source_color = vec3(1.0, 0.86, 0.56);
uniform vec3 water : source_color = vec3(0.07, 0.42, 0.44);
uniform vec3 water_deep : source_color = vec3(0.02, 0.13, 0.20);
uniform vec2 hall_at = vec2(-180.0, -2260.0);   // its middle, x and z
uniform float crowd_on = 1.0;
uniform float stride = 0.0;        // metres the crowd has come since the first day
uniform float flow_time = 0.0;
uniform float slip = 0.0;
uniform float slip_glow = 0.0;

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

// Noise with its level of detail worked out from the size of a pixel, so the
// place where the map round the hall closes on itself does not show.
vec4 nz(vec2 uv, float per_metre, float px) {
	return textureLod(noise_tex, uv, max(log2(px * per_metre * float(textureSize(noise_tex, 0).x)), 0.0));
}

// Threads (r), finer threads (g) and drifting light (b) at a spot of the wall.
// Counts along x are whole, so the pattern closes round the hall.
vec3 water_at(vec2 p, vec2 slide, float hall, float px) {
	vec2 bend = nz(p * vec2(1.0, 0.021), 0.0035, px).rg - 0.5;
	vec2 q = mix(vec2(p.x * 1.0, p.y * 0.30), vec2(p.x * 6.0 - p.y * 0.08, p.y * 0.04 + p.x), hall);
	vec2 d = p - slide * vec2(0.031, 0.9);
	float a = nz(d * vec2(1.0, 0.034) + vec2(flow_time * 0.0008, -flow_time * 0.0005), 0.0035, px).r;
	float b = nz(d * vec2(2.0, 0.060) + vec2(-flow_time * 0.0006, flow_time * 0.0010) + 0.4, 0.007, px).g;
	return vec3(nz(q + bend * 0.12, 0.022, px).r, nz(q * 3.0 + bend * 0.14, 0.066, px).g, smoothstep(0.30, 0.80, a * 0.62 + b * 0.38));
}

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float motes(vec2 m, float cell, float px, float seed) {
	vec2 g = m / cell;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash2(id + seed);
	vec2 at = (vec2(hash2(id + seed + 7.1), hash2(id + seed + 3.7)) - 0.5) * 0.7;
	float r = max(0.035, px / cell * 0.8);
	float keep = min(1.0, (0.035 * 0.035) / (r * r) * 4.0);
	float tw = 0.65 + 0.35 * sin(flow_time * (0.5 + h) + h * 40.0);
	return smoothstep(r, r * 0.2, length(f - at)) * step(0.55, h) * keep * tw;
}

// How much of the light the runners keep off, `deep` metres behind the wall.
float shadow_of(vec3 v, float ground_y, float facing, float deep, float along, float size, float soft, float lod_px) {
	vec3 p = v_world - v * deep / max(facing, 0.35);
	float h = (v_world.y - ground_y) / size;
	h += (p.y - v_world.y) / size * 0.35;
	vec2 uv = vec2(((p.z - stride) / size + along) / 64.0, 1.0 - (h + 0.15) / 6.0);
	if (uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return 1.0 - textureLod(crowd_tex, uv, max(soft, log2(max(lod_px * 64.0 / size, 1.0)))).r;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_normal);
	vec3 to_eye = CAMERA_POSITION_WORLD - v_world;
	float dist = length(to_eye);
	vec3 v = to_eye / dist;
	float px = max(length(dFdx(v_world)), length(dFdy(v_world)));
	float hall = COLOR.g;
	float high = COLOR.r;
	vec2 uv = UV;

	float level = clamp(dot(n, v), 0.0, 1.0);      // before any ripple: what is behind must not shimmer
	vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), n) + vec3(1e-4));
	vec3 rise = cross(n, along);
	vec3 tan_v = v - n * dot(v, n);
	vec2 slide = vec2(dot(tan_v, along), dot(tan_v, rise)) / max(level, 0.35);
	// Two maps of the wall: round the hall, and along the tunnel (or the way up, by its own UV).
	vec2 p_hall = vec2(atan(v_world.z - hall_at.y, v_world.x - hall_at.x) / 6.2831853, uv.y);
	vec2 p_road = vec2(v_world.z / 289.0, uv.y);
	if (COLOR.b < 0.5) {
		p_hall = vec2(uv.x / 18.8496, uv.y);
	}
	float round_ = smoothstep(0.25, 0.75, hall);
	vec3 w = vec3(0.0);
	if (round_ > 0.0) {
		w += water_at(p_hall, slide, 1.0, px) * round_;
	}
	if (round_ < 1.0) {
		w += water_at(p_road, slide, 0.0, px) * (1.0 - round_);
	}
	float t0 = w.r;
	float t1 = w.g;
	float drift = w.b;
	// Relief: long threads with the flow, small ripples close by.
	float near_mid = 1.0 - smoothstep(0.3, 1.6, px);
	n = normalize(n - along * (t1 - 0.5) * 0.10 * near_mid);
	float near_fine = 1.0 - smoothstep(0.02, 0.10, px);
	if (near_fine > 0.0) {
		vec2 r = vec2(v_world.x + v_world.z, v_world.y) / 3.1;
		float f0 = nz(r, 0.32, px).b;
		n = normalize(n - (along * (nz(r + vec2(0.02, 0.0), 0.32, px).b - f0) + rise * (nz(r + vec2(0.0, 0.02), 0.32, px).b - f0)) * 0.35 * near_fine);
	}
	float facing = clamp(dot(n, v), 0.0, 1.0);

	// The light standing in it.
	float low = exp(-high * mix(11.0, 4.0, hall));
	float top = smoothstep(0.42, 0.84, high) * hall;
	float glow = low * (0.62 + 0.45 * drift) + top * (0.70 + 0.35 * drift) + (0.16 + 0.10 * hall) * (0.4 + 0.9 * drift);
	vec3 body = mix(water_deep, water, smoothstep(0.2, 0.85, t0 * 0.45 + drift * 0.6)) * (0.75 + 0.35 * t1);
	vec3 day = mix(old_day, old_high, clamp(glow - 0.35, 0.0, 1.0));
	vec3 lit = mix(body, day * (0.52 + 0.26 * t0 + 0.12 * t1), clamp(glow * 1.05, 0.0, 1.0));
	lit += day * max(glow - 0.75, 0.0) * 0.5;

	// The ones who ran.
	if (crowd_on > 0.5 && hall < 0.6 && high < 0.06) {
		float hh = high * 200.0;
		float s1 = shadow_of(v, v_world.y - hh, level, 0.7, 0.0, 1.0, 0.5, px);
		float s2 = shadow_of(v, v_world.y - hh, level, 3.6, 31.0, 0.92, 2.2, px);
		float s3 = shadow_of(v, v_world.y - hh, level, 8.0, 13.7, 0.84, 3.4, px);
		float keep = 1.0 - smoothstep(0.4, 0.6, hall);
		vec3 back = old_high * exp(-pow((hh - 2.0) / 3.4, 2.0)) * 0.34;
		lit += back * keep;
		float sh = 1.0 - (1.0 - s1 * 0.90) * (1.0 - s2 * 0.55) * (1.0 - s3 * 0.30);
		lit = mix(lit, water_deep * 1.2 + old_day * 0.035, sh * keep);
	}
	vec2 m = uv * 10.0;
	float stars = motes(m - slide * 1.5, 1.9, px, 1.0) * 0.7 + motes(m - slide * 6.0, 6.0, px, 5.0) + motes(m - slide * 17.0, 17.0, px, 9.0) * 1.3;
	lit += old_high * stars * (0.35 + 0.5 * drift) * smoothstep(0.1, 0.5, facing);

	// Skin: a sheen that picks up the hall's own light.
	float fres = pow(1.0 - mix(level, facing, 0.5), 4.0);
	vec3 r = reflect(-v, n);
	vec3 mirror = mix(old_day * 0.55, mix(water * 1.6, old_high * 0.9, hall * 0.6), smoothstep(-0.3, 0.8, r.y));
	lit = mix(lit, mirror, clamp(0.02 + fres * 0.55, 0.0, 0.5));
	lit += old_high * pow(max(dot(r, normalize(vec3(0.15, 1.0, 0.1))), 0.0), 60.0) * 0.5 * near_mid;
	if (slip_glow > 0.001) {
		float band = exp(-pow((v_world.y / 1340.0 - slip * 1.25) * 14.0, 2.0));
		lit += old_high * (band * 0.8 + 0.05) * slip_glow;
	}
	ALBEDO = vec3(0.0);
	EMISSION = lit;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
