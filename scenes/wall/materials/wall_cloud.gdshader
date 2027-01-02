shader_type spatial;
// The storm that never leaves the Wall's crest, and the mist at its foot.
// Big transparent sheets of scrolling noise. A sheet fades where it nears what
// stands behind it, or the ground and the trees would cut a hard line into it. `flash` brightens the clouds
// around `flash_pos` when lightning strikes.
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 cloud_color : source_color = vec4(0.2, 0.19, 0.25, 1.0);
uniform vec4 lit_color : source_color = vec4(0.45, 0.42, 0.52, 1.0);
uniform vec4 flash_color : source_color = vec4(0.8, 0.75, 1.0, 1.0);
uniform float density : hint_range(0.0, 2.0) = 0.85;
uniform float coverage : hint_range(0.0, 1.0) = 0.42;
uniform float scale = 0.006;
uniform vec2 drift = vec2(0.012, 0.003);
uniform float churn = 0.02;
uniform float edge_fade = 0.18;
uniform float flash = 0.0;
uniform vec3 flash_pos = vec3(0.0);
uniform float flash_radius = 600.0;
uniform float near_fade = 40.0;
// Own haze (scene fog would bleach the storm to white at this distance).
uniform vec4 haze_color : source_color = vec4(0.36, 0.38, 0.47, 1.0);
uniform float haze_density = 0.00035;
uniform float haze_max = 0.6;   // fade when the camera is close (no hard sheet edges)

uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform float soft = 3.0;                    // metres
// A place that must stay in sight, the cave's mouth: [x, z, thinned inside, full outside].
uniform vec4 keep_clear = vec4(0.0, 0.0, -2.0, -1.0);
uniform float clear_left : hint_range(0.0, 1.0) = 0.2;

// 1: one unbroken bank, thick along the ground, its top torn; lower where keep_clear is.
uniform float bank : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = vec2(v_world.x, v_world.y * mix(1.0, 2.6, bank) + v_world.z * 0.6) * scale;      // a bank lies in long level wisps
	float n = sn_fbm(p + drift * TIME * 10.0);
	n = n * 0.65 + sn_fbm(p * 2.7 - drift.yx * TIME * 14.0 + n * churn * 50.0) * 0.35;
	float a = smoothstep(coverage, coverage + 0.25, n) * density;
	// Soft edges of the sheet.
	float ex = smoothstep(0.0, edge_fade, UV.x) * smoothstep(0.0, edge_fade, 1.0 - UV.x);
	float ey = smoothstep(0.0, edge_fade, UV.y) * smoothstep(0.0, edge_fade, 1.0 - UV.y);
	float clear = mix(clear_left, 1.0, smoothstep(keep_clear.z, keep_clear.w, length(v_world.xz - keep_clear.xy)));
	float rim = 0.0;
	if (bank > 0.0) {
		float puff = smoothstep(0.30, 0.68, n);      // billows, with thin air between them
		float top = mix(0.14, 1.0, clear) * mix(0.60, 0.94, puff);
		a = pow(smoothstep(top, 0.0, UV.y), 1.4) * density * mix(0.45, 1.0, clear) * mix(0.80, 1.0, puff);
		rim = smoothstep(0.35, 0.95, UV.y / max(top, 0.01)) * 0.9 + puff * 0.35 - 0.25;
		ey = 1.0; clear = 1.0;
	}
	a *= ex * ey;
	float d = length(v_world - CAMERA_POSITION_WORLD);
	a *= smoothstep(near_fade * 0.3, near_fade, d);
	vec4 back = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_tex, SCREEN_UV).r, 1.0);
	a *= smoothstep(0.0, soft, VERTEX.z - back.z / back.w);
	a *= clear;
	vec3 c = mix(cloud_color.rgb, lit_color.rgb, bank > 0.0 ? clamp(rim, 0.0, 1.0) : smoothstep(0.5, 0.9, n));      // a bank is bright along its tops, grey in its depths
	float fl = flash * exp(-pow(length(v_world - flash_pos) / flash_radius, 2.0));
	ALBEDO = c + flash_color.rgb * fl * 1.6;
	ALPHA = clamp(a, 0.0, 1.0);
	FOG = vec4(haze_color.rgb, clamp(1.0 - exp(-d * haze_density), 0.0, haze_max) * (1.0 - fl));
}
