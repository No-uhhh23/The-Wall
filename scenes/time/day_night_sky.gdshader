shader_type sky;
// The Wall: the painted sky with a day and a night.
// Same look as res://art/shaders/stylized_sky.gdshader by day (soft
// gradient, horizon haze band, brushed clouds lit from the sun's side),
// plus a moon, wheeling stars and a faint star river at night.
// Driven every frame by DayNight (scripts/time/day_night.gd): colours,
// sun_dir / moon_dir / light_dir and the star and moon amounts. Uniform
// names match stylized_sky so other code that reads horizon_color (the
// cliff vista's haze) keeps working.

group_uniforms gradient;
uniform vec4 zenith_color : source_color = vec4(0.22, 0.42, 0.78, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.70, 0.82, 0.92, 1.0);
uniform vec4 ground_color : source_color = vec4(0.42, 0.50, 0.60, 1.0);
uniform float gradient_curve : hint_range(0.1, 2.0) = 0.55;
uniform vec4 haze_color : source_color = vec4(0.95, 0.92, 0.86, 1.0);
uniform float haze_height : hint_range(0.0, 0.5) = 0.08;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.5;
group_uniforms sun;
uniform vec3 sun_dir = vec3(-0.4, 0.7, -0.5);
uniform vec4 sun_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform float sun_size : hint_range(0.0, 0.2) = 0.0016;   // 1 - cos of its half width: 3.2 degrees, like the moon. At 0.035 it was a white ball 30 degrees wide
uniform float sun_glow : hint_range(0.0, 4.0) = 0.9;
uniform float sun_energy : hint_range(0.0, 32.0) = 12.0;
group_uniforms moon;
uniform vec3 moon_dir = vec3(0.0, 0.6, 0.8);
uniform vec4 moon_color : source_color = vec4(0.86, 0.9, 1.0, 1.0);
uniform float moon_size : hint_range(0.0, 0.05) = 0.0012;
uniform float moon_amount : hint_range(0.0, 1.0) = 0.0;
uniform float moon_energy = 2.2;
group_uniforms stars;
uniform float star_amount : hint_range(0.0, 1.0) = 0.0;
uniform float star_rotation = 0.0;
uniform vec3 star_axis = vec3(0.3, 0.8, -0.52);
uniform vec4 star_river_color : source_color = vec4(0.42, 0.40, 0.70, 1.0);
group_uniforms clouds;
uniform vec3 light_dir = vec3(-0.4, 0.7, -0.5);
uniform vec4 cloud_color : source_color = vec4(1.0, 0.98, 0.95, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.62, 0.66, 0.80, 1.0);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.12;
uniform float cloud_scale = 1.2;
uniform float cloud_speed = 0.004;
uniform float overcast : hint_range(0.0, 1.0) = 0.0;      // rain and ash beyond the Wall: one heavy lid over it all
uniform vec3 overcast_tint = vec3(0.7);                   // of the clouds' own shade at this hour
uniform float veils : hint_range(0.0, 1.0) = 0.0;         // over the crystal land beyond: curtains of light, by day too
group_uniforms;

float sky_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 hash33(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float sky_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(sky_hash(i), sky_hash(i + vec2(1.0, 0.0)), f.x),
		mix(sky_hash(i + vec2(0.0, 1.0)), sky_hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float sky_fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += sky_noise(p) * a;
		p = p * 2.07 + vec2(13.1, 7.7);
		a *= 0.5;
	}
	return v;
}

vec3 rotate_axis(vec3 v, vec3 k, float a) {
	float c = cos(a);
	float s = sin(a);
	return v * c + cross(k, v) * s + k * dot(k, v) * (1.0 - c);
}

// One layer of stars on a 3D grid: a few cells hold a star.
float star_layer(vec3 d, float scale, float density, float seed) {
	vec3 p = d * scale + seed;
	vec3 cell = floor(p);
	vec3 h = hash33(cell);
	if (h.x > density) {
		return 0.0;
	}
	vec3 centre = cell + 0.2 + 0.6 * hash33(cell + 7.1);
	float dist = length(p - centre);
	float size = mix(0.09, 0.22, h.y * h.y);
	float b = smoothstep(size, 0.0, dist);
	float twinkle = 0.65 + 0.35 * sin(TIME * (1.5 + 3.0 * h.z) + h.y * 40.0);
	return b * twinkle * mix(0.35, 1.0, h.z);
}

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color.rgb, zenith_color.rgb, pow(clamp(h, 0.0, 1.0), gradient_curve));
	} else {
		col = mix(horizon_color.rgb, ground_color.rgb, smoothstep(0.0, 0.25, -h));
	}
	float haze = 1.0 - smoothstep(0.0, haze_height, abs(h));
	col = mix(col, haze_color.rgb, haze * haze_strength);

	// Stars and the star river, behind everything else. Not in the
	// radiance cubemap (they would only speckle the ambient light).
	if (!AT_CUBEMAP_PASS && star_amount > 0.001 && h > -0.02 && overcast < 0.999) {
		vec3 sd = rotate_axis(d, normalize(star_axis), star_rotation);
		float s = star_layer(sd, 80.0, 0.2, 0.0) * 1.4 + star_layer(sd, 150.0, 0.22, 31.7) * 0.8;
		// Star river: a soft band across the sky with dust lanes.
		float band = 1.0 - smoothstep(0.0, 0.32, abs(dot(sd, normalize(vec3(0.2, 0.35, 0.91)))));
		vec2 buv = vec2(atan(sd.x, sd.z) * 3.0, sd.y * 6.0);
		float dust = sky_fbm(buv * 1.6);
		float river = band * smoothstep(0.35, 0.85, dust);
		s += star_layer(sd, 260.0, 0.35 * band, 77.3) * 0.6;
		float fade = smoothstep(-0.02, 0.18, h) * star_amount;
		col += vec3(1.0, 0.96, 0.9) * s * 2.6 * fade;
		col += star_river_color.rgb * river * 0.35 * fade;
	}

	float sun_amt = 0.0;
	{
		float sd = dot(d, normalize(sun_dir));
		float disc = smoothstep(1.0 - sun_size, 1.0 - sun_size * 0.6, sd);
		float glow = pow(max(sd, 0.0), 8.0) * 0.35 + pow(max(sd, 0.0), 64.0) * 0.6 + pow(max(sd, 0.0), 700.0) * 1.2;
		float above = smoothstep(-0.12, 0.02, sun_dir.y);
		sun_amt = glow * above;
		col += sun_color.rgb * glow * sun_glow * above;
		if (!AT_CUBEMAP_PASS) {
			col += sun_color.rgb * disc * sun_energy * smoothstep(-0.03, 0.01, h);
		}
	}

	float moon_disc = 0.0;
	if (moon_amount > 0.001) {
		vec3 md = normalize(moon_dir);
		float cd = dot(d, md);
		float glow = pow(max(cd, 0.0), 300.0) * 0.5 + pow(max(cd, 0.0), 24.0) * 0.12;
		col += moon_color.rgb * glow * moon_amount;
		if (!AT_CUBEMAP_PASS) {
			moon_disc = smoothstep(1.0 - moon_size, 1.0 - moon_size * 0.8, cd);
			// Seas on the face: noise in the disc's own plane.
			vec3 right = normalize(cross(md, vec3(0.0, 1.0, 0.0)));
			vec3 up = cross(right, md);
			vec2 local = vec2(dot(d, right), dot(d, up)) / sqrt(moon_size * 2.0);
			float seas = sky_fbm(local * 3.0 + 4.0);
			vec3 face = moon_color.rgb * mix(0.62, 1.0, smoothstep(0.35, 0.65, seas));
			col = mix(col, face * moon_energy, moon_disc * moon_amount * smoothstep(-0.02, 0.02, h));
		}
	}

	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * cloud_scale;
		uv += vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = sky_fbm(uv);
		if (overcast < 0.999) {      // under a closed lid nobody sees them
		float c = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + cloud_softness, n);
		vec2 to_light = normalize(light_dir.xz + vec2(0.0001)) * 0.06;
		float n2 = sky_fbm(uv + to_light);
		float lit = clamp(0.5 + (n - n2) * 4.0, 0.0, 1.0);
		vec3 cc = mix(cloud_shade.rgb, cloud_color.rgb, lit) + sun_color.rgb * sun_amt * 0.4;
		float fade = smoothstep(0.0, 0.15, h);
		col = mix(col, cc, c * fade);
		}
		if (overcast > 0.0) {      // long sagging bellies, paler towards the horizon
			float belly = sky_fbm(uv * vec2(0.45, 0.8) + 7.0);
			vec3 lid = cloud_shade.rgb * overcast_tint * mix(0.62, 1.12, smoothstep(0.28, 0.72, belly * 0.75 + n * 0.25));
			lid = mix(haze_color.rgb, lid, smoothstep(0.0, 0.22, h));
			col = mix(col, lid, overcast);
		}
	}
	if (veils > 0.001 && h > 0.0) {
		float az = atan(d.x, d.z);
		vec3 light = vec3(0.0);
		for (int i = 0; i < 3; i++) {
			float k = float(i);
			vec2 round_ = vec2(sin(az + k * 2.1), cos(az + k * 2.1));      // no seam behind one's back
			float wave = sky_noise(round_ * (2.3 + k) + vec2(TIME * 0.012, k * 9.0)) - 0.5;
			float foot = 0.30 + 0.15 * k + wave * 0.42;
			float up = (h - foot) / (0.30 + 0.10 * k);
			float rays = sky_noise(round_ * 22.0 + wave * 9.0 + vec2(TIME * 0.05, 0.0)) * 0.6 + sky_noise(round_ * 60.0 + wave * 20.0) * 0.4;
			float a = smoothstep(0.0, 0.06, up) * exp(-max(up, 0.0) * 2.6) * (0.35 + 1.1 * rays * rays);
			light += mix(vec3(0.25, 1.0, 0.80), vec3(0.85, 0.35, 1.0), smoothstep(0.0, 0.75, up)) * a * (1.0 - 0.22 * k);
		}
		col += light * veils * (1.0 - overcast) * 0.6 * smoothstep(0.95, 0.55, h);
	}
	COLOR = col;
}
