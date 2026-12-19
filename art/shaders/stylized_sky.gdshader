shader_type sky;
// The Wall: painted sky. Soft gradient, big gentle sun glow, a bright haze
// band on the horizon (sells the "tallest mountain" depth), and soft
// brushed clouds with a lit side toward the sun.
// Clouds use TIME, so the sky redraws each frame; set cloud_speed to 0 and
// the Sky's process_mode to "Quality" for a static sky if performance matters.

group_uniforms gradient;
uniform vec4 zenith_color : source_color = vec4(0.22, 0.42, 0.78, 1.0);
uniform vec4 horizon_color : source_color = vec4(0.70, 0.82, 0.92, 1.0);
uniform vec4 ground_color : source_color = vec4(0.42, 0.50, 0.60, 1.0);
uniform float gradient_curve : hint_range(0.1, 2.0) = 0.55;
uniform vec4 haze_color : source_color = vec4(0.95, 0.92, 0.86, 1.0);
uniform float haze_height : hint_range(0.0, 0.5) = 0.08;
uniform float haze_strength : hint_range(0.0, 1.0) = 0.5;
group_uniforms sun;
uniform vec4 sun_color : source_color = vec4(1.0, 0.94, 0.80, 1.0);
uniform float sun_size : hint_range(0.0, 0.2) = 0.035;
uniform float sun_glow : hint_range(0.0, 4.0) = 0.9;
uniform float sun_energy : hint_range(0.0, 32.0) = 12.0;
group_uniforms clouds;
uniform vec4 cloud_color : source_color = vec4(1.0, 0.98, 0.95, 1.0);
uniform vec4 cloud_shade : source_color = vec4(0.62, 0.66, 0.80, 1.0);
uniform float cloud_coverage : hint_range(0.0, 1.0) = 0.45;
uniform float cloud_softness : hint_range(0.01, 0.5) = 0.12;
uniform float cloud_scale = 1.2;
uniform float cloud_speed = 0.004;
group_uniforms;

float sky_hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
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

void sky() {
	vec3 d = EYEDIR;
	float h = d.y;
	vec3 col;
	if (h >= 0.0) {
		col = mix(horizon_color.rgb, zenith_color.rgb, pow(clamp(h, 0.0, 1.0), gradient_curve));
	} else {
		col = mix(horizon_color.rgb, ground_color.rgb, smoothstep(0.0, 0.25, -h));
	}
	// Bright band at the horizon, both above and below it.
	float haze = 1.0 - smoothstep(0.0, haze_height, abs(h));
	col = mix(col, haze_color.rgb, haze * haze_strength);

	float sun_amt = 0.0;
	if (LIGHT0_ENABLED) {
		float sd = dot(d, LIGHT0_DIRECTION);
		float disc = smoothstep(1.0 - sun_size, 1.0 - sun_size * 0.6, sd);
		float glow = pow(max(sd, 0.0), 8.0) * 0.35 + pow(max(sd, 0.0), 64.0) * 0.6;
		sun_amt = glow;
		col += sun_color.rgb * glow * sun_glow;
		if (!AT_CUBEMAP_PASS) {
			col += sun_color.rgb * disc * sun_energy;
		}
	}

	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * cloud_scale;
		uv += vec2(TIME * cloud_speed, TIME * cloud_speed * 0.4);
		float n = sky_fbm(uv);
		float c = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + cloud_softness, n);
		// Lit side: sample toward the sun and compare.
		vec2 to_sun = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION.xz + vec2(0.0001)) * 0.06 : vec2(0.0);
		float n2 = sky_fbm(uv + to_sun);
		float lit = clamp(0.5 + (n - n2) * 4.0, 0.0, 1.0);
		vec3 cc = mix(cloud_shade.rgb, cloud_color.rgb, lit) + sun_color.rgb * sun_amt * 0.4;
		float fade = smoothstep(0.0, 0.15, h);
		col = mix(col, cc, c * fade);
	}
	COLOR = col;
}
