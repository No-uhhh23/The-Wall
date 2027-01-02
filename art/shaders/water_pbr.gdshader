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
//   - rings, foam collars and wakes round anyone in the water: the touch_*
//     uniforms (include/water_touch), filled by scripts/water/water_world.gd.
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
// How far the sun's glitter breaks up into single sparks on wide water (0 = one soft patch).
uniform float sparkle : hint_range(0.0, 1.0) = 0.0;
// Mountains and banks mirrored in the water: a short march through the picture. Lakes only (0 = off, costs nothing).
uniform float mirror : hint_range(0.0, 1.0) = 0.0;
group_uniforms foam;
uniform vec4 foam_color : source_color = vec4(0.92, 0.95, 0.96, 1.0);
uniform float foam_width = 1.2;
uniform float foam_amount : hint_range(0.0, 1.0) = 1.0;
group_uniforms waves;
uniform float wave_scale = 1.0;      // bigger = smaller waves
uniform float wave_speed = 1.0;
uniform float wave_strength = 1.0;
uniform vec2 wind_dir = vec2(0.8, 0.6);
group_uniforms glow;
uniform vec3 glow_color : source_color = vec3(0.0);   // the Moonwell's own light
uniform float glow_energy = 0.0;
uniform vec3 burnt = vec3(0.0);      // x, z, radius: the lake of the burnt land, black, with fire under it
// Still black water within a round (x, z, radius), and the lights that lie on it as long streaks (gate_sights.gd: the fen).
uniform vec3 fen = vec3(0.0);
uniform vec4 fen_lights[4];      // where, how strong
uniform vec3 fen_light : source_color = vec3(0.62, 1.0, 0.36);
group_uniforms;
#include "res://art/shaders/include/water_touch.gdshaderinc"
#include "res://art/shaders/include/ground_mist.gdshaderinc"

varying vec3 v_world_pos;

// In whole numbers: with fract() and sin() of large ones a graphics card may round the same corner differently for the
// two cells that share it, and the water fell apart into square tiles.
float hash12(vec2 p) {
	uvec2 q = uvec2(ivec2(p));
	uint h = (q.x * 1597334677u) ^ (q.y * 3812015801u);
	h = (h ^ (h >> 15u)) * 2246822519u;
	h = (h ^ (h >> 13u)) * 3266489917u;
	return float((h ^ (h >> 16u)) >> 8u) / 16777216.0;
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
	// Wide lanes of calm, almost glassy water lie between the ruffled ones.
	float lane = smoothstep(0.30, 0.72, vnoise_d(xz * vec2(0.007, 0.011) + 41.0).x * 0.65 + gust * 0.35);
	float swell = mix(0.25 + gust * 0.35 + lane * 0.45, gust * gust * 0.22, far) * (0.35 + 0.65 * lane);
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
	s *= mix(1.0, 0.25 + 0.75 * lane, 0.4 + 0.6 * far);
	return s * wave_strength;
}

float eye_depth(vec2 uv, sampler2D tex, mat4 inv) {
	float raw = textureLod(tex, uv, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 v = inv * vec4(uv * 2.0 - 1.0, raw, 1.0);
	return -v.z / max(v.w, 1e-7);
}

// Where a ray from `from` along `ray` (view space) meets something in the picture: uv, and how sure (0 = the sky or outside).
vec3 mirrored(vec3 from, vec3 ray, sampler2D tex, mat4 proj, mat4 inv) {
	float s = 0.7;
	float last = 0.0;
	for (int i = 0; i < 18; i++) {
		vec3 q = from + ray * s;
		if (q.z > -0.1) break;
		vec4 clip = proj * vec4(q, 1.0);
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) break;
		float gap = -q.z - eye_depth(uv, tex, inv);
		if (gap > 0.0) {
			// Behind something: home in on where the ray went in.
			float a = last;
			float b = s;
			for (int k = 0; k < 5; k++) {
				float m = (a + b) * 0.5;
				vec3 qm = from + ray * m;
				vec4 cm = proj * vec4(qm, 1.0);
				vec2 um = cm.xy / cm.w * 0.5 + 0.5;
				float gm = -qm.z - eye_depth(um, tex, inv);
				if (gm > 0.0) { b = m; uv = um; gap = gm; } else { a = m; }
			}
			// A thing in front of the ray is not what it hits.
			if (gap < 1.5 + b * 0.12) {
				vec2 edge = smoothstep(vec2(0.0), vec2(0.16, 0.05), uv) * smoothstep(vec2(1.0), vec2(0.84, 0.95), uv);
				edge.y *= smoothstep(0.0, 0.22, uv.y);      // (0 is the top of the picture, where high mountains are cut off)
				return vec3(uv, edge.x * edge.y);
			}
		}
		last = s;
		s *= 1.62;
	}
	return vec3(0.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * wave_speed;
	vec3 p = v_world_pos;
	float view_dist = length(VERTEX);
	// Calm the fine detail into the distance so it does not shimmer.
	vec2 slope = wave_slope(p.xz, t, smoothstep(25.0, 150.0, view_dist)) * mix(1.0, 0.35, smoothstep(60.0, 600.0, view_dist));
	vec3 touched = touch_at(p.xz, view_dist);
	slope += touched.xy;
	float touch_foam = touched.z;
	float still = fen.z > 0.0 ? 1.0 - smoothstep(fen.z * 0.6, fen.z, distance(p.xz, fen.xy)) : 0.0;
	slope = slope * mix(1.0, 0.10, still) + touched.xy * still * 0.9;
	// Little facets a few pixels wide stand for the waves too small to see.
	vec2 facet = vec2(0.0);
	float glitter = 0.0;
	if (sparkle > 0.0) {
		float size = log2(max(max(length(dFdx(p.xz)), length(dFdy(p.xz))) * 2.5, 0.06));
		float cell = exp2(floor(size));
		facet = mix(vnoise_d(p.xz / cell + vec2(t, -t * 0.7)).yz, vnoise_d(p.xz / (cell * 2.0) + vec2(-t * 0.6, t)).yz, fract(size));
		// Cells tens of metres wide are drawn as long flat dashes, row upon row: there they sink into
		// the soft patch, and nearer by they lie in ruffled lanes with calm water between.
		glitter = sparkle * (1.0 - smoothstep(3.0, 5.0, size));
		float ruffled = smoothstep(0.25, 0.7, vnoise_d(p.xz * 0.0061 + 17.0).x * 0.6 + vnoise_d(p.xz * 0.023 + 3.0).x * 0.4);
		facet *= glitter * mix(1.0, 0.55 + 0.45 * ruffled, smoothstep(60.0, 300.0, view_dist)) * mix(0.17, 0.22, smoothstep(12.0, 120.0, view_dist)) * smoothstep(1.0, 4.0, view_dist);
	}
	facet *= 1.0 - still;
	vec3 wn = normalize(vec3(-slope.x - facet.x, 1.0, -slope.y - facet.y));
	if (!FRONT_FACING) wn = -wn;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);

	// Water depth under this pixel (along the view ray).
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;      // (the OpenGL renderer keeps depth the other way)
#endif
	vec4 bed = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	bed.xyz /= bed.w;
	float depth = max(-bed.z + VERTEX.z, 0.0);

	// Refraction: bend the screen lookup by the wave normal, but never pick up
	// things in front of the water.
	// Only the waves bend it: measured against flat water, or the whole bed would
	// slide down the screen and leave a dark strip along its lower edge.
	vec3 level = (VIEW_MATRIX * vec4(0.0, FRONT_FACING ? 1.0 : -1.0, 0.0, 0.0)).xyz;
	// (and the sparks' facets don't: they would tear every post in the water into dots)
	vec3 smooth_n = (VIEW_MATRIX * vec4(normalize(vec3(-slope.x, 1.0, -slope.y)) * (FRONT_FACING ? 1.0 : -1.0), 0.0)).xyz;
	vec2 off = (smooth_n.xy - level.xy) * refraction_strength * clamp(depth * 0.5, 0.0, 1.0);
	vec2 ruv = clamp(SCREEN_UV + off, vec2(0.002), vec2(0.998));
	float raw2 = texture(depth_tex, ruv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw2 = raw2 * 2.0 - 1.0;
#endif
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
	trans *= mix(vec3(1.0), exp(-vec3(1.6, 1.3, 2.2) * depth), still);      // peat
	body = mix(body, vec3(0.012, 0.018, 0.008), still);
	float crest = clamp(slope.x * 0.5 + slope.y * 0.5 + 0.3, 0.0, 1.0);

	// Foam at the shore, pulsing as little waves lap in. It goes by how far down
	// the bed lies, not along the view: a broken lace a little way out, thin at
	// the waterline itself, so a low bank never shows a solid white sheet.
	float down = max(dot(VERTEX - bed.xyz, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0);
	float lap = 0.5 + 0.5 * sin(t * 1.3 - down * 5.0 + vnoise_d(p.xz * 0.2).x * 6.28);
	vec3 fn = vnoise_d(p.xz * 1.8 + vec2(t * 0.3, -t * 0.2));
	vec3 fn2 = vnoise_d(p.xz * 5.0 - vec2(t * 0.4, t * 0.25));
	float reach = foam_width * (0.18 + 0.22 * lap);
	// (reach drops under 3 cm in small pools: edges the wrong way round would turn
	// the shore into the whole pool)
	float foam_line = smoothstep(0.0, 0.05, down) * (1.0 - smoothstep(min(0.03, reach * 0.5), reach, down));
	// Bubbles gather in strings: thin where two noises cross, not in patches.
	vec3 fn3 = vnoise_d(p.xz * 11.0 + fn.yz * 0.8 + vec2(-t * 0.2, t * 0.15));
	float lace = 1.0 - smoothstep(0.0, 0.3, abs(fn2.x * 0.6 + fn3.x * 0.4 - 0.5) * 2.0);
	float foam = foam_amount * foam_line * clamp(lace * 0.75 + smoothstep(0.55, 0.8, fn.x) * 0.35 * fn3.x, 0.0, 1.0);
	foam = max(foam, touch_foam * smoothstep(0.32, 0.66, fn.x * 0.35 + fn2.x * 0.5 + touch_foam * 0.35));

	foam *= 1.0 - still * 0.85;

	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// The land across the lake stands in it upside down, drawn out by the waves.
	float hit = 0.0;
	vec3 mirror_col = vec3(0.0);
	float glass = max(mirror, still * 0.9);      // the fen before its gate lies as still as a mirror
	fres = mix(fres, max(fres, 0.10 + 0.60 * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5)), still);
	if (glass > 0.0 && FRONT_FACING && fres > 0.035) {
		vec3 calm = normalize(vec3(-slope.x * 0.45, 1.0, -slope.y * 0.45));
		vec3 ray = reflect(-VIEW, normalize((VIEW_MATRIX * vec4(calm, 0.0)).xyz));
		vec3 m = mirrored(VERTEX, ray, depth_tex, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		hit = m.z * glass * (1.0 - foam);
		mirror_col = textureLod(screen_tex, m.xy, 1.0).rgb;
	}
	vec3 transmitted = below * trans;
	// The Moonwell's light drifts up in slow veils instead of filling it evenly.
	float veil = smoothstep(0.25, 0.8, fn.x * 0.65 + fn2.x * 0.35);
	// Lit body colour (sun + sky hit this), plus the refracted bed (already lit).
	ALBEDO = mix(body * (scatter + crest * 0.25) * (1.0 - trans.g * 0.6), foam_color.rgb, foam);
	EMISSION = (transmitted * (1.0 - fres) + glow_color * glow_energy * (0.25 + crest * 0.4 + veil * 0.9)) * (1.0 - foam);
	EMISSION += mirror_col * fres * hit;
	if (still > 0.0) {
		vec3 way = normalize(p - CAMERA_POSITION_WORLD);
		vec2 wob = (vnoise_d(p.xz * vec2(1.1, 1.1) + vec2(t * 0.25, -t * 0.2)).yz + vnoise_d(p.xz * 3.7 - t * 0.3).yz * 0.5) * 0.030;
		vec3 off_ = reflect(way, normalize(vec3(-slope.x - wob.x, 1.0, -slope.y - wob.y)));
		for (int i = 0; i < 4; i++) {
			if (fen_lights[i].w <= 0.0) continue;
			vec3 to = fen_lights[i].xyz - p;
			float far_ = length(to);
			to /= far_;
			bool huts = fen_lights[i].w > 1.3;      // lit windows, a row of them: wider, warm
			// Narrow from side to side, drawn out toward you, and broken into dashes by the ripples.
			vec2 level_to = to.xz / max(length(to.xz), 0.01);
			float side = dot(normalize(off_.xz), vec2(-level_to.y, level_to.x)) + step(dot(off_.xz, level_to), 0.0) * 9.0;
			float up = off_.y - to.y;
			float streak = exp(-side * side * (huts ? 700.0 : 2200.0) - up * up * 60.0);
			if (streak < 0.004) continue;
			vec2 lies = vec2(dot(p.xz, vec2(-level_to.y, level_to.x)) * 0.45, dot(p.xz, level_to) * 1.9 - t * 0.3);
			streak *= smoothstep(0.34, 0.72, vnoise_d(lies).x * 0.65 + vnoise_d(lies * 2.3 + 7.0).x * 0.35);
			// Only a light one can see lies on the water: a rock or a hill before it puts it out.
			vec4 at_ = VIEW_MATRIX * vec4(fen_lights[i].xyz, 1.0);
			float shown = 1.0;
			if (at_.z < -1.0) {
				vec4 clip = PROJECTION_MATRIX * at_;
				vec2 uv_ = clip.xy / clip.w * 0.5 + 0.5;
				if (all(greaterThan(uv_, vec2(0.02))) && all(lessThan(uv_, vec2(0.98)))) {
					shown = 0.0;
					for (int k = 0; k < 5; k++) {
						vec2 tap = uv_ + (k == 0 ? vec2(0.0) : vec2(k < 3 ? -0.012 : 0.012, (k & 1) == 0 ? -0.012 : 0.012));
						shown += 0.2 * (1.0 - smoothstep(10.0, 30.0, -at_.z - eye_depth(tap, depth_tex, INV_PROJECTION_MATRIX)));
					}
				}
			}
			EMISSION += (huts ? vec3(1.0, 0.52, 0.18) * 0.45 : fen_light * 0.55) * shown * still * streak * (0.04 + fres) * (1.0 - foam);
		}
	}
	// The small waves lost with distance blur the reflection instead.
	ROUGHNESS = mix(roughness + 0.14 * (1.0 - glitter) * smoothstep(60.0, 600.0, view_dist), 0.8, foam);
	METALLIC = 0.0;
	// (0.28 reflects at most two thirds even at a glance: wide water far off stayed dark under a bright sky)
	SPECULAR = mix(0.28 + 0.14 * sparkle * smoothstep(0.25, 0.7, fres) * smoothstep(300.0, 1500.0, view_dist), 0.1, foam) * (1.0 - hit);      // there the land hides the sky
	float black = 0.0;      // (its green and blue begin below nothing: the haze over it adds them back, and it looked pink)
	if (burnt.z > 0.0) {
		black = (1.0 - smoothstep(burnt.z * 0.75, burnt.z, distance(p.xz, burnt.xy)));
		float n1 = vnoise_d(p.xz * 0.045 + vec2(t * 0.010, 0.0)).x;
		float n2 = vnoise_d(p.xz * 0.16 + n1 * 3.0 - vec2(0.0, t * 0.02)).x;
		float n3 = vnoise_d(p.xz * 0.62 + n2 * 2.5).x;
		float split_ = abs(n2 - 0.5 + (n3 - 0.5) * 0.10);      // ragged, where the crust has torn
		float deep_ = smoothstep(0.3, 2.4, depth + (n3 - 0.5) * 2.6 + (n2 - 0.5) * 3.0);      // along the shore it has set, in an uneven rim
		float px_ = fwidth(n2) + 0.1 * fwidth(n3);      // (a tear thinner than a pixel is a faint line, not a row of dots)
		float seam = smoothstep(0.055 + px_, 0.0, split_) * 0.055 / (0.055 + px_) * smoothstep(0.30, 0.56, n1) * deep_;
		float warm_ = smoothstep(0.13, 0.01, split_) * smoothstep(0.22, 0.60, n1) * (0.55 + 0.9 * n3) * deep_;      // the crust beside a tear still glows, and dies to black away from it
		ALBEDO = mix(ALBEDO, vec3(0.012, 0.010, 0.014), black * 0.95);
		EMISSION = mix(EMISSION, mix(vec3(mix(-0.15, -0.045, smoothstep(45.0, 130.0, view_dist)), -0.100, -0.105) + vec3(0.95, 0.125, 0.015) * warm_ * warm_ + vec3(0.02, 0.002, 0.0) * deep_, vec3(1.0, 0.30, 0.04) * 4.0, seam), black);
		SPECULAR *= 1.0 - black;      // no sky in it: at a glance it would be all sky
		ROUGHNESS = mix(ROUGHNESS, 0.9, black);
	}
	if (mist_amount > 0.0) {      // the mist beyond the Wall lies on the lakes too
		vec3 way = p - CAMERA_POSITION_WORLD;
		vec4 mist = ground_mist(CAMERA_POSITION_WORLD, normalize(way), view_dist);
		mist.a *= 1.0 - 0.92 * black;
		ALBEDO *= 1.0 - mist.a;
		EMISSION = mix(EMISSION, mist.rgb, mist.a);
		SPECULAR *= 1.0 - mist.a;
	}
	// Fade the very edge so the waterline is not a hard cut.
	ALPHA = smoothstep(0.0, 0.1, down) * smoothstep(0.0, 0.12, depth);
}
