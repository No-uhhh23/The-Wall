shader_type spatial;
// The Wall's face. Same soft toon light as the rest of the game
// (toon_lighting include), but darker, colder and wetter: vertex colours carry
// the painted story (wet streaks, rust and old blood under the stakes, pale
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
group_uniforms haze;
// The Wall does its own haze instead of the scene fog (which would wash it
// out to pale blue): darker, colder, thickening with height into the storm.
uniform vec4 haze_color : source_color = vec4(0.36, 0.38, 0.47, 1.0);
uniform float haze_density = 0.00055;
uniform float haze_height_boost = 1.8;
uniform float haze_max = 0.78;
group_uniforms;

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
	// Toward the crest the rock sinks into the storm.
	c = mix(c, c * vec3(0.7, 0.72, 0.85), smoothstep(crest_height * 0.6, crest_height, v_local.y));
	ALBEDO = clamp(c, 0.0, 1.0);
	AO = ambient_occlusion;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.75;
	float dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float hz = 1.0 - exp(-dist * haze_density * (1.0 + haze_height_boost * smoothstep(150.0, crest_height, v_local.y)));
	FOG = vec4(haze_color.rgb, clamp(hz, 0.0, haze_max));
	SPECULAR = sheen * (1.0 - smoothstep(0.45, 0.72, s));
}
