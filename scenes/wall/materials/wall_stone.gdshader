shader_type spatial;
// The Wall's face on the outpost's side, its foot (tools/wall/carve_foot.py) and the ridges beside the town.
// Same soft toon light as the rest of the game (toon_lighting include), but darker, colder and wetter: vertex
// colours carry the painted story (wet streaks, pale fresh rock inside the claw gouges), COLOR.a how open the
// place lies to the sky. The grain is the same rock as in the land's cliffs, laid on at three sizes that take
// over from each other with distance, one read of one picture (wall_grain) for each. (The side toward the land beyond has wall_rock.gdshader.)
render_mode cull_back, depth_draw_opaque;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

// World xz direction that runs along the face: x for the Wall, z for the
// ridges on either side of the outpost.
uniform vec2 face_dir = vec2(1.0, 0.0);

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(1.0);
uniform float paint_strength : hint_range(0.0, 1.0) = 0.16;
uniform float paint_scale = 0.12;
uniform float streak_strength : hint_range(0.0, 1.0) = 0.35;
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
group_uniforms grain;
uniform float grain_strength : hint_range(0.0, 2.0) = 1.0;
uniform float bump_strength : hint_range(0.0, 3.0) = 1.5;
uniform sampler2D wall_grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float near_tile = 13.0;           // metres one picture of rock covers: close by, from the wood, from the town
uniform float mid_tile = 58.0;
uniform float far_tile = 260.0;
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

// Rock at one size: lean x, lean y, light (0.4 = its mean), height (tools/wall/bake_grain.py).
// Laid on the face from the front; only where the rock turns away from that, from the side or
// from above (`turn`), and both only in the narrow strip between.
void rock_at(float tile, vec2 slide, float w, float turn, vec4 front, vec4 fdx, vec4 fdy, inout float light, inout float low, inout vec2 lean, inout vec2 lean2) {
	float k = 1.0 / tile;
	vec4 t = vec4(0.0);
	if (turn < 1.0) {
		t = textureGrad(wall_grain, front.xy * k + slide, fdx.xy * k, fdy.xy * k);
		lean += (t.rg - 0.5) * w * (1.0 - turn);
	}
	if (turn > 0.0) {
		vec4 o = textureGrad(wall_grain, front.zw * k + slide.yx, fdx.zw * k, fdy.zw * k);
		lean2 += (o.rg - 0.5) * w * turn;
		t = mix(t, o, turn);
	}
	light *= mix(1.0, clamp(t.b * 2.5, 0.25, 2.2), w * grain_strength);
	low += (0.5 - t.a) * w;
}

void fragment() {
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
	// Overhangs (faces looking down) are darker still.
	float down = clamp(-v_world_normal.y, 0.0, 1.0);
	c *= 1.0 - down * 0.35;
	// Toward the crest the rock sinks into the storm.
	c = mix(c, c * vec3(0.7, 0.72, 0.85), smoothstep(crest_height * 0.6, crest_height, v_local.y));
	// --- the rock itself --------------------------------------------------
	vec3 nw = normalize(v_world_normal);
	vec3 dx = dFdx(wp), dy = dFdy(wp);
	float away = length(VERTEX);
	float to_mid = smoothstep(40.0, 110.0, away), to_far = smoothstep(130.0, 420.0, away);
	float light = 1.0, low = 0.0;
	vec2 lean = vec2(0.0), lean2 = vec2(0.0);
	// Which way it is laid on: across the face, or (turn) along what sticks out of it: its flanks, its tops.
	vec3 along = vec3(face_dir.x, 0.0, face_dir.y), outward = vec3(-face_dir.y, 0.0, face_dir.x);
	float flank = abs(dot(nw, along)), top = abs(nw.y);
	bool from_above = top > flank;
	float turn = smoothstep(0.72, 0.78, max(top, flank));
	vec3 su = from_above ? along : outward, sv = from_above ? outward : vec3(0.0, -1.0, 0.0);
	vec4 uv = vec4(h, -wp.y, dot(wp, su), dot(wp, sv));
	vec4 ux = vec4(dot(dx, along), -dx.y, dot(dx, su), dot(dx, sv));
	vec4 uy = vec4(dot(dy, along), -dy.y, dot(dy, su), dot(dy, sv));
	// Never more than two sizes at one pixel.
	if (to_mid < 1.0) rock_at(near_tile, vec2(0.0), 1.0 - to_mid, turn, uv, ux, uy, light, low, lean, lean2);
	if (to_far < 1.0) rock_at(mid_tile, vec2(0.37, 0.13), mix(0.55, 1.0, to_mid) * (1.0 - to_far), turn, uv, ux, uy, light, low, lean, lean2);
	if (to_far > 0.0) rock_at(far_tile, vec2(0.71, 0.59), to_far, turn, uv, ux, uy, light, low, lean, lean2);
	float open = COLOR.a;
	float cavity = clamp(low * 0.8 + (0.55 - open) * 1.3, 0.0, 1.0);
	c *= light * mix(0.36, 1.14, smoothstep(0.05, 0.95, open));
	c *= 1.0 + 0.22 * smoothstep(0.72, 1.0, open);                  // worn edges are paler
	// Moss and soil lie where something can lie, thickest low down and in the damp: never as a stain on a sheer face.
	float lies = smoothstep(0.42, 0.80, nw.y + low * 0.5 + (mid.b - 0.5) * 0.35) * ledge_growth;
	vec3 soil = mix(vec3(0.052, 0.049, 0.045), mix(vec3(0.034, 0.037, 0.026), vec3(0.075, 0.092, 0.030), smoothstep(0.35, 0.7, mid.r)), smoothstep(520.0, 120.0, v_local.y));
	c = mix(c, soil * (0.6 + 0.7 * light), lies);
	nw = normalize(nw + (along * lean.x + vec3(0.0, lean.y, 0.0) + su * lean2.x - sv * lean2.y) * 2.0 * bump_strength);
	NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz);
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
}
