shader_type spatial;
// The Wall's face on the outpost's side, its foot (tools/wall/carve_foot.py) and the ridges beside the town.
// Same soft toon light as the rest of the game (toon_lighting include), but darker, colder and wetter: vertex
// colours carry the painted story (wet streaks, pale fresh rock inside the claw gouges), COLOR.a how open the
// place lies to the sky. The grain is the same rock as in the land's cliffs, laid on at three sizes that take
// over from each other with distance, one read of one picture (wall_grain) for each. (The side toward the land beyond has wall_rock.gdshader.)
render_mode cull_back, depth_draw_opaque;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
// Of the mesh's own small bumps, how much is ironed out: a low sun drew them as flames up the far side, whose
// points stand 7 m and more apart. The rock's grain gives the face its edges instead.
uniform float iron : hint_range(0.0, 1.0) = 0.0;
// The splinters round the fissure: stone split along its grain, which runs along UV.y (tools/wall/shards.py).
uniform float split : hint_range(0.0, 1.0) = 0.0;
#include "res://art/shaders/include/wall_look.gdshaderinc"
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

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 flat_n = normalize(v_world_normal);
	if (iron > 0.0) {
		vec3 outward = vec3(-face_dir.y, 0.0, face_dir.x);
		flat_n = normalize(mix(flat_n, outward * (dot(flat_n, outward) < 0.0 ? -1.0 : 1.0), iron));
	}
	WallLook r = wall_look(v_world_pos, flat_n, v_local.y, COLOR, length(VERTEX), CAMERA_POSITION_WORLD);
	v_paint = r.paint;
	if (split > 0.0) {
		// Long straight cracks, broken crosswise into blocks: every block a little lighter or darker than the next.
		vec4 w = texture(noise_tex, UV * vec2(0.031, 0.006));
		float px = max(fwidth(UV.x), fwidth(UV.y)) + 0.001;
		float u = UV.x * 0.42 + w.r * 0.45, col = floor(u), h0 = fract(sin(col * 4.71) * 917.3);
		float v = UV.y * 0.085 + fract(sin(col * 12.99) * 437.5) * 7.0 + fract(u) * (h0 - 0.5) * 0.5, row = floor(v);
		vec2 h = fract(sin(vec2(col * 3.17 + row * 7.31, col * 5.73 - row * 2.19)) * 4375.85);
		float side = min(fract(u), 1.0 - fract(u)) / 0.42, over = min(fract(v), 1.0 - fract(v)) / 0.085;
		float wide = 0.02 + 0.10 * w.b * w.b;      // metres
		float line = min(side + step(0.62, h.x) * 9.0, over + step(0.55, h.y) * 9.0);
		float k = mix(0.36, 1.0, smoothstep(wide, wide + max(0.10, px * 1.5), line));
		k = mix(k, 0.93, smoothstep(0.6, 2.0, px)) * mix(0.80, 1.18, h.y);
		r.albedo *= mix(1.0, k, split);
		r.emission *= mix(1.0, k, split);
	}
	// Inside the maw (black in COLOR) there is rock to be seen from close by, and less of it from afar.
	float seen = mix(1.0, smoothstep(0.003, 0.012, max(COLOR.r, COLOR.b)), smoothstep(20.0, 80.0, length(VERTEX)));
	float eyes = mix(1.0, mix(11.0, 1.0, smoothstep(0.0, 0.05, max(COLOR.r, COLOR.b))), 1.0 - smoothstep(18.0, 62.0, length(VERTEX)));      // close by one's eyes grow used to it
	seen *= eyes;
	ALBEDO = r.albedo * seen;
	NORMAL = normalize((VIEW_MATRIX * vec4(r.normal, 0.0)).xyz);
	EMISSION = r.emission * seen;
	AO = r.ao;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.75;
	SPECULAR = r.specular * min(seen, 1.0);
	r.fog.a *= mix(0.0, 1.0, smoothstep(0.004, 0.05, max(COLOR.r, COLOR.b)));      // haze would draw the dark pale, and the way in as a slit in it
	FOG = r.fog;
}      // FIRST_PASS
}
