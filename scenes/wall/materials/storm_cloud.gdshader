shader_type spatial;
// The storm on the Wall's crest: one bank of real cloud, walked through with
// short steps inside a box (WallStorm makes the box and sets everything).
// The bank's shape follows the face (table: how far the crest leans and how
// the bank swells along the Wall), a seamless 3D noise eats billows out of
// it, the sun lights it through a couple of samples, and lightning glows from
// inside it. It thins out in the last metres before rock, so there is no edge.
// Colours come out premultiplied, with their own haze.
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, blend_premul_alpha, fog_disabled, shadows_disabled;

uniform sampler3D noise_tex : filter_linear, repeat_enable;
uniform sampler2D table : filter_linear, repeat_disable;   // along x: lean, sag, swell
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;

uniform vec3 box_min;
uniform vec3 box_max;
uniform float crest = 1150.0;
uniform float overhang = 135.0;
uniform float flat_half = 330.0;
uniform float half_extent = 1250.0;
uniform float corner = 1500.0;      // WallShape.corner
uniform float end_fade = 0.8;           // where along its length the bank starts to thin out

uniform int steps = 32;
uniform int full_light = 1;
uniform float step_size = 15.0;
uniform float thickness = 0.03;        // how much a metre of solid cloud hides
uniform float crispness = 2.6;         // how fast a billow goes from thin air to solid cloud
uniform float rain = 0.0;              // the veil of rain hanging from the belly
uniform float billow_size = 620.0;     // metres before the noise repeats
uniform float wisp_size = 150.0;
uniform vec3 drift = vec3(5.0, 1.2, 0.6);   // metres a second

// Light, in the Wall's own space. WallStorm.set_light keeps it up to date.
uniform vec3 sun_dir = vec3(0.0, 0.7, -0.7);
uniform vec3 sun_light = vec3(1.0);
uniform vec3 sky_light = vec3(0.3);
uniform vec3 low_light = vec3(0.12);
uniform vec3 haze_color = vec3(0.1);
uniform float haze_density = 0.00035;
uniform float haze_max = 0.6;
uniform vec3 air_horizon = vec3(0.0);   // as in wall_rock.gdshader: the sky behind it
uniform vec3 air_zenith = vec3(0.0);
uniform float air_share = 0.0;

uniform vec3 flash_a;
uniform vec3 flash_b;
uniform vec3 flash_light = vec3(0.0);

varying vec3 v_cam;
varying flat mat3 v_to_wall;

void vertex() {
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	v_to_wall = inverse(mat3(MODEL_MATRIX)) * mat3(INV_VIEW_MATRIX);
	POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.00001;   // the box reaches past the far plane
}

// 1 in the heart of the bank, 0 at its skin, below 0 outside.
float bank(vec3 p) {
	vec3 tb = textureLod(table, vec2(p.x / half_extent * 0.5 + 0.5, 0.5), 0.0).rgb;
	float e = max(abs(p.x) - flat_half, 0.0);
	float t = clamp((p.y - 110.0) / (crest - 110.0), 0.0, 1.3);
	float out_d = p.z + e * e / corner - overhang * t * sqrt(t) * tb.r;
	// A heavy brow: the belly hangs lowest a little way out from the rock.
	float mid = crest * (0.97 - 0.06 * tb.g) - clamp(out_d, 0.0, 300.0) * 0.16;
	float dy = p.y - mid;
	float oy = dy / (dy > 0.0 ? crest * 0.23 : crest * (0.2 + 0.2 * tb.g));
	float oz = (out_d - 40.0) / (out_d > 40.0 ? 230.0 + 130.0 * tb.b : 260.0);
	return 1.0 - sqrt(oy * oy + oz * oz) - smoothstep(end_fade, 1.0, abs(p.x) / half_extent);
}

// Rain falling from the belly down the rock, thinning out on its way: streaks
// that lean a little with the wind and come and go along the Wall.
float veil(vec3 p) {
	vec3 tb = textureLod(table, vec2(p.x / half_extent * 0.5 + 0.5, 0.5), 0.0).rgb;
	float e = max(abs(p.x) - flat_half, 0.0);
	float t = clamp((p.y - 110.0) / (crest - 110.0), 0.0, 1.3);
	float out_d = p.z + e * e / corner - overhang * t * sqrt(t) * tb.r;
	float down = (crest * (0.86 - 0.1 * tb.g) - p.y) / (crest * 0.5);
	float d = smoothstep(-0.12, 0.06, down) * smoothstep(1.0, 0.1, down);
	d *= smoothstep(-20.0, 50.0, out_d) * smoothstep(330.0, 140.0, out_d) * smoothstep(1.0, end_fade, abs(p.x) / half_extent);
	if (d < 0.001) {
		return 0.0;
	}
	vec3 q = vec3(p.x + p.y * 0.22 + TIME * 6.0, p.y * 0.05 + TIME * 5.0, p.z);
	float where_it_falls = smoothstep(0.38, 0.72, textureLod(noise_tex, q / 900.0, 0.0).r);
	float streaks = 0.35 + 0.9 * textureLod(noise_tex, q.zxy / 170.0, 0.0).g;
	return d * where_it_falls * streaks;
}

float billows(vec3 p, float e) {
	float n = textureLod(noise_tex, (p + drift * TIME) / billow_size, 0.0).r;
	return clamp((n + e * 1.7 - 0.98) * crispness, 0.0, 1.0);
}

float cloud(vec3 p, float e) {
	float d = billows(p, e);
	if (d > 0.0 && d < 1.0) {
		float w = textureLod(noise_tex, (p + drift * TIME * 1.7).zxy / wisp_size, 0.0).g;
		d = clamp(d - (1.0 - w) * 0.45 * (1.0 - d), 0.0, 1.0);
	}
	return d;
}

void fragment() {
	vec4 far = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 vdir = normalize(far.xyz / far.w);
	vec3 dir = normalize(v_to_wall * vdir);
	vec3 inv = 1.0 / dir;
	vec3 a = (box_min - v_cam) * inv;
	vec3 b = (box_max - v_cam) * inv;
	vec3 lo = min(a, b);
	vec3 hi = max(a, b);
	float t = max(max(lo.x, lo.y), max(lo.z, 0.0));
	float t_end = min(hi.x, min(hi.y, hi.z));
	float raw = textureLod(depth_tex, SCREEN_UV, 0.0).r;
	float t_rock = 1e6;
	if (raw > 0.0000001) {
		#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		raw = raw * 2.0 - 1.0;
		#endif
		vec4 v = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
		t_rock = length(v.xyz / v.w);
	}
	t_end = min(t_end, t_rock);
	if (t >= t_end) {
		discard;
	}
	// Start each pixel at its own depth, so steps melt into fine grain.
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	float dt = max(step_size, t * 0.012);
	t += dt * grain;

	float see = 1.0;      // how much still shows through
	vec3 col = vec3(0.0);
	float t_mean = 0.0;
	float mu = dot(dir, sun_dir);
	// Bright rims toward the sun, soft everywhere else.
	float phase = 0.75 + 1.6 * pow(max(mu, 0.0), 6.0);
	vec3 seg = flash_b - flash_a;
	bool flashing = flash_light.r > 0.001;
	for (int i = 0; i < steps; i++) {
		vec3 p = v_cam + dir * t;
		float e = bank(p);
		float jump = dt;
		if (e > -0.02) {
			float d = cloud(p, e);
			d *= smoothstep(0.0, 45.0, t_rock - t) * smoothstep(4.0, 60.0, t);
			if (d > 0.01) {
				// One look toward the sun through the billows; what lies beyond
				// that is guessed from how deep in the bank this is.
				vec3 q = p + sun_dir * 42.0;
				float near = billows(q, e + (bank(q) - e) * float(full_light));
				float lit = near * 55.0 + max(e, 0.0) * 110.0;
				// The Wall itself stands between a low sun and the cloud.
				float over = p.z * sun_dir.z < 0.0 ? p.y - sun_dir.y * p.z / min(sun_dir.z, -0.05) : p.y;
				float clear = sun_dir.z < 0.0 ? smoothstep(crest * 0.82, crest * 1.12, over) : 1.0;
				float sun = exp(-lit * 0.026) * (0.05 + 0.95 * clear) * phase;
				float up = smoothstep(crest * 0.68, crest * 1.15, p.y);
				// Open sky reaches the bulges, hardly the folds between them.
				float open = (1.0 - 0.8 * near) * (1.0 - 0.55 * d);
				vec3 c = mix(low_light, sky_light, 0.35 * up + 0.65 * open * (0.35 + 0.65 * up)) + sun_light * sun;
				// Beyond the Wall the evening sun stands behind the crest and sets the bank's upper billows alight.
				c += (sun_light * 0.6 + air_horizon * vec3(2.6, 1.9, 1.7)) * air_share * (0.10 + 0.90 * open * open) * smoothstep(crest * 0.84, crest * 1.08, p.y);
				if (flashing) {
					float h = clamp(dot(p - flash_a, seg) / dot(seg, seg), 0.0, 1.0);
					vec3 to = p - flash_a - seg * h;
					float g = dot(to, to);
					c += flash_light * (1.0 / (1.0 + g / 2200.0) + 0.06 / (1.0 + g / 70000.0)) * (0.25 + 0.75 * open);
				}
				float gone = 1.0 - exp(-d * thickness * dt);
				col += see * gone * c;
				t_mean += see * gone * t;
				see *= 1.0 - gone;
				if (see < 0.05) {
					break;
				}
			}
		} else {
			jump = max(dt, -e * 190.0);
			if (rain > 0.0) {
				float w = veil(p) * rain * (1.0 - smoothstep(flat_half * 0.86, flat_half, abs(p.x)));   // none past the Wall's shoulder, against the open sky
				if (w > 0.0) {
					jump = min(jump, dt * 1.6);
					w *= smoothstep(0.0, 30.0, t_rock - t);
					float gone = 1.0 - exp(-w * thickness * jump);
					col += see * gone * mix(low_light, sky_light, 0.75);
					t_mean += see * gone * t;
					see *= 1.0 - gone;
				}
			}
		}
		t += jump;
		if (t >= t_end) {
			break;
		}
	}
	float alpha = min((1.0 - see) / 0.95, 1.0);
	col *= alpha / max(1.0 - see, 0.0001);
	if (alpha < 0.004) {
		discard;
	}
	float hz = clamp(1.0 - exp(-t_mean / alpha * haze_density), 0.0, haze_max);
	float fl = clamp(flash_light.r * 0.2, 0.0, 0.5);
	vec3 air = mix(haze_color, mix(air_horizon, air_zenith, pow(clamp(dir.y, 0.0, 1.0), 0.55)), air_share);
	ALBEDO = mix(col, air * alpha, hz * (1.0 - fl));
	ALPHA = alpha;
}
