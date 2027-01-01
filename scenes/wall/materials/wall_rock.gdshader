shader_type spatial;
// The Wall's face. Same soft toon light as the rest of the game
// (toon_lighting include), but darker, colder and wetter: vertex colours carry
// the painted story (wet streaks, pale
// fresh rock inside the claw gouges); this shader adds vertical streaking,
// fine fractures and a cold sheen so the rock never reads as a flat surface.
render_mode cull_back, depth_draw_opaque;

// Seamless smooth noise, shared with the land beyond (TheWall.rock_material
// sets it). Not the value noise of style_noise: its square cells, stretched
// over a cliff, read as rows of boxes from a distance.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
// World xz direction that runs along the face: x for the Wall, z for the
// ridges on either side of the outpost.
uniform vec2 face_dir = vec2(1.0, 0.0);

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.16;
uniform float paint_scale = 0.12;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.35;
uniform float fracture_strength : hint_range(0.0, 1.0) = 0.22;
uniform float macro_variation : hint_range(0.0, 1.0) = 0.3;
uniform float sheen : hint_range(0.0, 1.0) = 0.12;
// Fades the crest into the storm: darker and hazier high up.
uniform float crest_height = 1150.0;
// Darkens sky light on the face: it should read as a black mass, not a
// pale cliff, even in full daylight.
uniform float ambient_occlusion : hint_range(0.0, 1.0) = 0.45;
// Sunlight thrown back by the meadow and the town: without it the shaded face
// had only blue sky and stood there flat navy over a sunny outpost. TheWall
// follows the scene's sun with both (sync_with_scene).
uniform vec3 bounce_color = vec3(0.20, 0.175, 0.14);   // linear, already times its strength
uniform vec3 bounce_dir = vec3(0.4, -0.3, 0.86);       // toward where it comes from (world)
group_uniforms detail;
// Close-up rock: bedding strata with ledges, cracks and grain, as a bump on
// the normal (triplanar, so overhangs and ledge tops get it too) plus cavity
// darkening. Faded out by pixel footprint, so it never shimmers far away.
uniform float detail_strength : hint_range(0.0, 2.0) = 1.0;
uniform float strata_thickness = 3.4;     // metres per thin bed
uniform float strata_strength : hint_range(0.0, 2.0) = 1.4;
uniform float crack_strength : hint_range(0.0, 2.0) = 1.0;
uniform float grain_strength : hint_range(0.0, 2.0) = 0.8;
uniform float cavity_strength : hint_range(0.0, 1.0) = 0.55;
group_uniforms haze;
// The Wall does its own haze instead of the scene fog (which would wash it
// out to pale blue): darker, colder, thickening with height into the storm.
uniform vec4 haze_color : source_color = vec4(0.36, 0.38, 0.47, 1.0);
uniform float haze_density = 0.00055;
uniform float haze_height_boost = 1.8;
uniform float haze_max = 0.78;
// Out in the land beyond the air takes the colour of the sky behind it, like the
// scene's fog on the mountains (aerial perspective). air_share 0: haze_color alone.
uniform vec4 air_horizon : source_color = vec4(0.0);
uniform vec4 air_zenith : source_color = vec4(0.0);
uniform float air_share = 0.0;
// The valley's own haze lies against the foot, as it does on the wood in front:
// without it the pale tree tops ended on a hard line of black rock.
uniform vec4 foot_color : source_color = vec4(0.8, 0.76, 0.7, 1.0);
uniform float foot_density = 0.0;
uniform float foot_height = 46.0;
uniform vec3 foot_sun = vec3(0.0);                      // the low sun in that haze (fog_sun_scatter), linear
uniform vec3 foot_sun_dir = vec3(0.0, 1.0, 0.0);
group_uniforms;
// Soil, moss and wet rubble on whatever faces up. Bare, every ledge caught the
// sun along its lip and the whole face looked scribbled over with chalk.
uniform float ledge_growth : hint_range(0.0, 1.0) = 0.0;
// By night it is the black that hides the stars: under a full moon it stood there
// lighter than the town at its foot, one pale blue sheet.
global uniform float night_amount;
uniform float night_sink : hint_range(0.0, 1.0) = 0.0;

#define TOON_THIN   // rough rock in a wide soft band: no weave shows, and its own shade would only sharpen the grit
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_local = VERTEX;
}

vec4 nz(vec2 uv) {
	return texture(noise_tex, uv);
}

float hash1(float n) { return fract(sin(n * 12.9898) * 43758.5453); }

// One bed of the strata: a ledge lip at its base, the rock receding upward,
// a small undercut below the next lip. t = 0..1 inside the bed.
float bed(float t) {
	return smoothstep(0.0, 0.07, t) * (1.0 - 0.75 * t) - smoothstep(0.88, 1.0, t) * 0.25;
}

// Height of the strata at warped height y (metres of relief, before strength).
float strata(float y) {
	float a = y / strata_thickness;
	float b = y / (strata_thickness * 3.3);
	float fa = fract(a), fb = fract(b);
	float ia = floor(a), ib = floor(b);
	// Every bed sticks out a different amount, some hardly at all.
	return bed(fa) * max(hash1(ia) - 0.35, 0.0) / 0.65 * 0.4 + bed(fb) * (0.4 + 0.6 * hash1(ib + 17.0)) * 0.9;
}

// Jointed blocks: cellular noise stretched tall like basalt columns, every
// block standing out a different amount. Kept apart from the rest so its
// edges get a wide (about a metre) bevel instead of thin bright lines.
float blocks(vec2 p) {
	return (nz(vec2(p.x / 34.0, p.y / 95.0) + vec2(0.13, 0.41)).a - 0.5) * 0.9 * crack_strength;
}

// Gradient (xy) and height (z) of the rock relief on one projection plane:
// knobbly rock a few metres across plus the jointed blocks. 6 texture taps.
vec3 relief_grad(vec2 p, float mid) {
	float e = 0.3;
	float eb = 0.9;
	vec2 pg = p / 9.0;
	float g0 = nz(pg).r;
	vec2 g = vec2(nz(pg + vec2(e / 9.0, 0.0)).r - g0, nz(pg + vec2(0.0, e / 9.0)).r - g0) / e * 0.45 * grain_strength * mid;
	float b0 = blocks(p);
	g += vec2(blocks(p + vec2(eb, 0.0)) - b0, blocks(p + vec2(0.0, eb)) - b0) / eb;
	return vec3(g, (g0 - 0.5) * 0.45 * grain_strength * mid + b0 * 0.5);
}

float mid_warp(vec2 q) {
	return nz(q / 53.0 + vec2(0.2, 0.6)).r;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = base_color.rgb * COLOR.rgb;
	vec3 wp = v_world_pos;
	// h runs along the face, q is the face laid flat (slightly skewed, so
	// ledge tops get a pattern too and not stripes). Every lookup below mixes
	// scales that never line up, so nothing repeats or sits on a square grid.
	float h = dot(wp.xz, face_dir);
	float out_d = dot(wp.xz, vec2(-face_dir.y, face_dir.x));
	vec2 q = vec2(h + out_d * 0.21, wp.y + out_d * 0.37);
	vec4 broad = nz(vec2(0.91 * q.x - 0.41 * q.y, 0.41 * q.x + 0.91 * q.y) / 317.0);
	float ps = paint_scale / 6.0;
	vec4 mid = nz(vec2(0.74 * q.x + 0.67 * q.y, -0.67 * q.x + 0.74 * q.y) * ps + broad.rg * 0.6);
	float n = clamp(0.5 + (mid.g - 0.5) * 0.7 + (broad.b - 0.5) * 0.6, 0.0, 1.0);
	v_paint = n;
	float k = (n - 0.5) * 2.0 * paint_strength;
	c *= 1.0 + k;
	// Great lighter and darker stretches of rock, tens of metres across.
	c *= 1.0 + (broad.r - 0.5) * macro_variation;
	// Vertical streaks (water, soot): noise stretched down the face, bent a
	// little by the broad noise. Two widths.
	float bent = h + (broad.g - 0.5) * 14.0;
	float s = nz(vec2(bent / 71.0, wp.y / 2300.0 + h / 613.0)).g * 0.55
		+ nz(vec2(bent / 23.3, wp.y / 900.0 + h / 97.0)).g * 0.45;
	c *= 1.0 - smoothstep(0.5, 0.78, s) * streak_strength;
	// Fine dark fractures: thin wandering lines, long ones down the face and
	// shorter ones along the bedding.
	vec2 wob = (mid.rg - 0.5) * 0.05;
	float f = abs(nz(vec2(h / 43.0 + wp.y / 310.0, wp.y / 271.0 + h / 173.0) + wob).g - 0.5);
	float f2 = abs(nz(vec2(h / 227.0 + wp.y / 139.0, wp.y / 37.0) + wob).r - 0.5);
	float frac = (1.0 - smoothstep(0.0, 0.03, f)) * 0.7 * smoothstep(0.35, 0.6, broad.b)
		+ (1.0 - smoothstep(0.0, 0.018, f2)) * 0.5 * smoothstep(0.65, 0.4, broad.b);
	c *= 1.0 - clamp(frac, 0.0, 1.0) * fracture_strength;
	// Overhangs (faces looking down) are darker still.
	float down = clamp(-v_world_normal.y, 0.0, 1.0);
	c *= 1.0 - down * 0.35;
	float ledge = smoothstep(0.16, 0.55, v_world_normal.y + (mid.b - 0.5) * 0.3) * ledge_growth;
	c = mix(c, mix(vec3(0.030, 0.034, 0.024), vec3(0.052, 0.049, 0.045), smoothstep(250.0, 600.0, v_local.y)) * (0.7 + 0.6 * n), ledge);
	// Toward the crest the rock sinks into the storm.
	c = mix(c, c * vec3(0.7, 0.72, 0.85), smoothstep(crest_height * 0.6, crest_height, v_local.y));
	// --- close-up detail -----------------------------------------------
	vec3 nw = normalize(v_world_normal);
	float px = length(fwidth(wp));            // metres per pixel here
	float d_mid = 1.0 - smoothstep(0.15, 0.6, px);
	float near_detail = (1.0 - smoothstep(1.2, 4.0, px)) * detail_strength;
	float cavity = 0.0;
	if (near_detail > 0.001) {
		// Strata: horizontal beds, bent and dipping a little along the face.
		float warp = (broad.g - 0.5) * 24.0 + (mid_warp(q) - 0.5) * 2.5 + h * 0.035;
		float ys = wp.y + warp;
		ys += sin(ys * 0.11) * 4.5 + sin(ys * 0.047 + 1.0) * 7.0;   // beds bunch and spread
		// They come and go along the face: ruled all the way across, they read as a net.
		float shown = smoothstep(0.36, 0.66, nz(q / 83.0 + vec2(0.7, 0.2)).g * 0.6 + mid_warp(q * 0.37 + 19.0) * 0.4);
		float e = 0.08;
		float s0 = strata(ys);
		float ds = (strata(ys + e) - strata(ys - e)) / (2.0 * e) * strata_strength * shown;
		vec3 grad = vec3(0.0, ds, 0.0) * (1.0 - smoothstep(0.6, 0.95, abs(nw.y)));
		// Triplanar relief (skip planes that hardly show).
		vec3 bw = max(abs(nw) - 0.25, vec3(0.0));
		bw = bw * bw * bw;
		bw /= (bw.x + bw.y + bw.z);
		float rel = 0.0;
		if (bw.x > 0.08) {
			vec3 g = relief_grad(wp.zy, d_mid);
			grad += vec3(0.0, g.y, g.x) * bw.x;
			rel += g.z * bw.x;
		}
		if (bw.y > 0.08) {
			vec3 g = relief_grad(wp.xz + 31.0, d_mid);
			grad += vec3(g.x, 0.0, g.y) * bw.y;
			rel += g.z * bw.y;
		}
		if (bw.z > 0.08) {
			vec3 g = relief_grad(wp.xy + 57.0, d_mid);
			grad += vec3(g.x, g.y, 0.0) * bw.z;
			rel += g.z * bw.z;
		}
		grad *= near_detail;
		// Surface-gradient bump: tilt the normal against the slope.
		vec3 surf = grad - dot(grad, nw) * nw;
		nw = normalize(nw - surf);
		// Cavities (cracks, under the lips) darker; lip tops a touch lighter.
		cavity = clamp(-rel * 1.6 - (s0 - 0.3) * 0.25 * strata_strength * shown, 0.0, 1.0) * near_detail;
		float lip = clamp(ds * 0.7, 0.0, 1.0) * near_detail;
		// Each bed its own shade, so the strata read in the colour as well.
		float bed_shade = hash1(floor(ys / strata_thickness)) - 0.5;
		c *= 1.0 + bed_shade * 0.16 * (0.3 + 0.7 * shown) * strata_strength * near_detail;
		c *= 1.0 - cavity * cavity_strength;
		c = mix(c, c * 1.18 + vec3(0.015), lip * 0.5 * (1.0 - ledge_growth * 0.7));
		NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
	}
	c *= 1.0 - night_sink * night_amount;
	ALBEDO = clamp(c, 0.0, 1.0);
	float from_below = 0.42 + 0.58 * exp(-max(v_local.y, 0.0) / 170.0);
	EMISSION = ALBEDO * bounce_color * from_below * (0.55 + 0.75 * smoothstep(-0.35, 1.0, dot(nw, bounce_dir))) * (1.0 - cavity * 0.7);
	AO = clamp(ambient_occlusion - cavity * 0.35, 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.75;
	float dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float hz = 1.0 - exp(-dist * haze_density * (1.0 + haze_height_boost * smoothstep(150.0, crest_height, v_local.y)));
	vec3 air = mix(air_horizon.rgb, air_zenith.rgb, pow(clamp((v_world_pos.y - CAMERA_POSITION_WORLD.y) / dist, 0.0, 1.0), 0.55));
	hz = clamp(hz, 0.0, haze_max);
	vec3 fog_col = mix(haze_color.rgb, air, air_share);
	if (foot_density > 0.0) {
		float low = max(wp.y - 6.0 + (broad.b - 0.5) * 34.0, 0.0) / foot_height;
		float fz = (1.0 - exp(-dist * foot_density)) * exp(-low);
		vec3 to = normalize(wp - CAMERA_POSITION_WORLD);
		vec3 foot = foot_color.rgb + foot_sun * pow(max(dot(to, foot_sun_dir), 0.0), 8.0);      // the engine's own sum
		fog_col = mix(fog_col, foot, fz / max(fz + hz * (1.0 - fz), 0.001));
		hz = 1.0 - (1.0 - hz) * (1.0 - fz);
	}
	FOG = vec4(fog_col, hz);
	SPECULAR = sheen * (1.0 - smoothstep(0.45, 0.72, s));
}      // FIRST_PASS
}
