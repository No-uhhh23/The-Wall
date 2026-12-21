shader_type spatial;
// The Wall: lakes, rivers and sea, realistic pass.
// Drop-in for toon_water (keeps shallow_color / deep_color / depth_range /
// foam_* uniform names). What it does:
//   - layered moving wave normals (long swells + mid chop + fine ripples),
//   - sky and sun reflections from the engine's PBR specular (fresnel),
//   - refraction of the lake bed, absorbed with depth (clear at the shore,
//     dark teal in the middle),
//   - light scattered in the water body, brightest on wave crests,
//   - foam that laps the shoreline and fades out,
//   - rings, foam collars and V wakes round anyone in the water: the touch_*
//     uniforms, filled by scripts/water/water_world.gd (counts 0 = no cost).
render_mode blend_mix, cull_disabled, depth_draw_always, diffuse_burley, specular_schlick_ggx;

uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

group_uniforms surface;
uniform vec3 shallow_color : source_color = vec3(0.22, 0.55, 0.52);
uniform vec3 deep_color : source_color = vec3(0.02, 0.10, 0.15);
// Metres until the bed is lost from view.
uniform float depth_range = 7.0;
// How much the water absorbs per metre (red goes first, like real water).
uniform vec3 absorption = vec3(0.45, 0.12, 0.08);
uniform float refraction_strength = 0.035;
uniform float scatter = 0.35;
uniform float roughness : hint_range(0.0, 1.0) = 0.04;
group_uniforms foam;
uniform vec4 foam_color : source_color = vec4(0.92, 0.95, 0.96, 1.0);
uniform float foam_width = 1.2;
group_uniforms waves;
uniform float wave_scale = 1.0;      // bigger = smaller waves
uniform float wave_speed = 1.0;
uniform float wave_strength = 1.0;
uniform vec2 wind_dir = vec2(0.8, 0.6);
group_uniforms glow;
uniform vec3 glow_color : source_color = vec3(0.0);   // the Moonwell's own light
uniform float glow_energy = 0.0;
group_uniforms touch;
uniform float touch_strength = 1.0;
uniform vec4 touch_bounds = vec4(0.0);   // min x, min z, max x, max z of it all
uniform int touch_ring_count = 0;
uniform int touch_body_count = 0;
uniform vec4 touch_rings[20];            // x, z, age (s), strength
uniform vec4 touch_bodies[8];            // x, z, radius, strength
uniform vec4 touch_wakes[8];             // heading x, heading z, speed (m/s), -
group_uniforms;

varying vec3 v_world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// Value noise with analytic derivative: returns (value, d/dx, d/dy).
vec3 vnoise_d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash12(i);
	float b = hash12(i + vec2(1, 0));
	float c = hash12(i + vec2(0, 1));
	float d = hash12(i + vec2(1, 1));
	float k1 = b - a, k2 = c - a, k4 = a - b - c + d;
	return vec3(a + k1 * u.x + k2 * u.y + k4 * u.x * u.y, du * (vec2(k1, k2) + k4 * u.yx));
}

// Slope (dh/dx, dh/dz) of the water surface at xz. far = 0 close by, 1 far off:
// from afar evenly spaced swells read as printed stripes, so they sink into
// gust patches and the noise chop carries the surface instead.
vec2 wave_slope(vec2 xz, float t, float far) {
	vec2 s = vec2(0.0);
	float gust = vnoise_d(xz * 0.021 + vec2(t * 0.03, -t * 0.02)).x;
	// Crests wander instead of running dead straight across the whole lake.
	float bend = (vnoise_d(xz * 0.034 + 5.0).x + vnoise_d(xz * 0.081 + 23.0).x * 0.5 - 0.75) * 9.0;
	float swell = mix(0.7 + gust * 0.6, gust * gust * 0.4, far);
	vec2 wd = normalize(wind_dir);
	// Long swells: a few directional sines around the wind direction.
	for (int i = 0; i < 5; i++) {
		float fi = float(i);
		float ang = (fi - 2.0) * 0.45 + sin(fi * 7.3) * 0.2;
		vec2 dir = vec2(wd.x * cos(ang) - wd.y * sin(ang), wd.x * sin(ang) + wd.y * cos(ang));
		float wl = (9.0 / (1.0 + fi * 0.7)) / wave_scale;   // wavelength (m)
		float k = 6.2832 / wl;
		float amp = 0.035 * wl / (1.0 + fi * 0.4);
		float w = sqrt(9.8 * k);                            // deep-water dispersion
		float ph = k * dot(dir, xz) - w * t + fi * 1.7 + bend * (0.6 + fi * 0.25);
		s += dir * (k * amp * cos(ph) * swell);
	}
	// Chop and ripples: drifting noise, two octaves each.
	vec2 q = xz * wave_scale;
	vec3 n1 = vnoise_d(q * 0.55 + wd * t * 0.5);
	vec3 n2 = vnoise_d(q * 1.3 - wd.yx * t * 0.8 + 11.0);
	vec3 n3 = vnoise_d(q * 3.7 + vec2(t * 0.9, -t * 0.6) + 37.0);
	s += n1.yz * 0.55 * 0.12 + n2.yz * 1.3 * 0.05 + n3.yz * 3.7 * 0.012;
	return s * wave_strength;
}

// What the people in the water do to it: slope in xy, foam in z.
vec3 touch_water(vec2 xz, float now) {
	vec2 s = vec2(0.0);
	float foam = 0.0;
	for (int i = 0; i < min(touch_ring_count, 20); i++) {
		vec4 r = touch_rings[i];
		vec2 d = xz - r.xy;
		float dist = length(d);
		float front = 0.15 + r.z * (1.1 + r.w * 0.7);
		float x = (dist - front) / (0.16 + r.z * 0.22 + r.w * 0.12);
		if (x > 2.5) {
			continue;
		}
		float fade = smoothstep(0.0, 0.12, r.z) * exp(-r.z * 1.3) * (1.0 - smoothstep(2.3, 3.0, r.z));
		float env = exp(-x * x);
		s -= d / max(dist, 0.05) * sin((dist - front) * 9.0 / (0.7 + r.w)) * env * fade * r.w;
		// Only real splashes leave white water.
		float white = max(r.w - 0.3, 0.0) * fade;
		foam += white * (env * 0.9 + exp(-dist * dist / (0.2 + front * front * 0.4)));
	}
	for (int i = 0; i < min(touch_body_count, 8); i++) {
		vec4 b = touch_bodies[i];
		vec4 k = touch_wakes[i];
		vec2 d = xz - b.xy;
		float dist = length(d);
		float reach = 1.2 + k.z * 0.55;
		if (dist > reach * 4.0) {
			continue;
		}
		float fast = clamp(k.z / 8.0, 0.0, 1.0);
		// Round the body: small waves running out, and a foam collar.
		float gap = dist - b.z;
		float close = exp(-max(gap, 0.0) * 1.6) * b.w;
		s += d / max(dist, 0.05) * sin(gap * 11.0 - now * 5.5) * close * (0.12 + 0.2 * fast);
		float lip = (gap - 0.05) / 0.11;
		foam += exp(-lip * lip) * b.w * (0.45 + 0.5 * fast);
		// Behind it: the two arms of the wake, waves across between them, churn.
		float back = b.z - dot(d, k.xy);
		if (k.z > 0.3 && back > 0.0) {
			vec2 across = vec2(-k.y, k.x);
			float side = dot(d, across);
			float spread = mix(0.60, 0.36, fast);
			float arm = b.z * 0.9 + back * spread;
			float x = (abs(side) - arm) / (0.14 + back * 0.07);
			float fade = exp(-back / reach) * b.w * smoothstep(0.3, 1.5, k.z) * smoothstep(0.0, b.z, back);
			vec2 arm_dir = normalize(across * (side < 0.0 ? -1.0 : 1.0) + k.xy * spread);
			float ridge = exp(-x * x);
			s -= arm_dir * (x * ridge * 1.6 + sin(x * 3.2) * exp(-x * x * 0.22) * 0.35) * fade * (0.22 + 0.5 * fast);
			float inside = clamp(1.0 - abs(side) / max(arm, 0.05), 0.0, 1.0);
			s += k.xy * sin(back * mix(6.5, 2.6, fast)) * inside * fade * 0.3;
			float mid = side / (b.z + back * 0.12);
			foam += (ridge * 0.8 + exp(-mid * mid) * 0.9) * fade * fast;
		}
	}
	return vec3(s, foam);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec3 p = v_world_pos;
	float view_dist = length(VERTEX);
	// Calm the fine detail into the distance so it does not shimmer.
	vec2 slope = wave_slope(p.xz, t, smoothstep(40.0, 260.0, view_dist)) * mix(1.0, 0.35, smoothstep(60.0, 600.0, view_dist));
	float touch_foam = 0.0;
	if (touch_ring_count + touch_body_count > 0 && view_dist < 60.0
			&& p.x > touch_bounds.x && p.z > touch_bounds.y
			&& p.x < touch_bounds.z && p.z < touch_bounds.w) {
		vec3 touched = touch_water(p.xz, TIME) * touch_strength * (1.0 - smoothstep(38.0, 60.0, view_dist));
		slope += clamp(touched.xy, vec2(-1.2), vec2(1.2));
		touch_foam = clamp(touched.z, 0.0, 1.0);
	}
	vec3 wn = normalize(vec3(-slope.x, 1.0, -slope.y));
	if (!FRONT_FACING) wn = -wn;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Water depth under this pixel (along the view ray).
	float raw = texture(depth_tex, SCREEN_UV).r;
	vec4 bed = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	bed.xyz /= bed.w;
	float depth = max(-bed.z + VERTEX.z, 0.0);

	// Refraction: bend the screen lookup by the wave normal, but never pick up
	// things in front of the water.
	vec2 off = NORMAL.xy * refraction_strength * clamp(depth * 0.5, 0.0, 1.0);
	vec2 ruv = SCREEN_UV + off;
	float raw2 = texture(depth_tex, ruv).r;
	vec4 bed2 = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, raw2, 1.0);
	bed2.xyz /= bed2.w;
	if (-bed2.z < -VERTEX.z) {
		ruv = SCREEN_UV;
	} else {
		depth = max(-bed2.z + VERTEX.z, 0.0);
	}
	vec3 below = textureLod(screen_tex, ruv, 0.0).rgb;

	// Absorb the bed's colour with depth; what is lost turns into water colour.
	float d01 = clamp(depth / depth_range, 0.0, 1.0);
	vec3 trans = exp(-absorption * depth * (3.0 / depth_range));
	vec3 body = mix(shallow_color, deep_color, smoothstep(0.0, 1.0, d01));
	float crest = clamp(slope.x * 0.5 + slope.y * 0.5 + 0.3, 0.0, 1.0);

	// Foam at the shore, pulsing as little waves lap in.
	float lap = 0.5 + 0.5 * sin(t * 1.3 - depth * 3.0 + hash12(floor(p.xz * 0.2)) * 6.28);
	vec3 fn = vnoise_d(p.xz * 1.8 + vec2(t * 0.3, -t * 0.2));
	vec3 fn2 = vnoise_d(p.xz * 5.0 - vec2(t * 0.4, t * 0.25));
	float foam_line = 1.0 - smoothstep(0.0, foam_width * (0.55 + 0.45 * lap), depth);
	float foam = foam_line * smoothstep(0.35, 0.65, fn.x * 0.65 + fn2.x * 0.35 + foam_line * 0.35);
	foam = max(foam, touch_foam * smoothstep(0.32, 0.66, fn.x * 0.35 + fn2.x * 0.5 + touch_foam * 0.35));

	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 transmitted = below * trans;
	// Lit body colour (sun + sky hit this), plus the refracted bed (already lit).
	ALBEDO = mix(body * (scatter + crest * 0.25) * (1.0 - trans.g * 0.6), foam_color.rgb, foam);
	EMISSION = (transmitted * (1.0 - fres) + glow_color * glow_energy * (0.45 + crest * 0.6)) * (1.0 - foam);
	// The small waves lost with distance blur the reflection instead.
	ROUGHNESS = mix(roughness + 0.14 * smoothstep(60.0, 600.0, view_dist), 0.8, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.5, 0.1, foam);
	// Fade the very edge so the waterline is not a hard cut.
	ALPHA = smoothstep(0.0, 0.12, depth);
}
