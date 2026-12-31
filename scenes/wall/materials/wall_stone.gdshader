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

void fragment() {
	vec3 flat_n = normalize(v_world_normal);
	if (iron > 0.0) {
		vec3 outward = vec3(-face_dir.y, 0.0, face_dir.x);
		flat_n = normalize(mix(flat_n, outward * (dot(flat_n, outward) < 0.0 ? -1.0 : 1.0), iron));
	}
	WallLook r = wall_look(v_world_pos, flat_n, v_local.y, COLOR, length(VERTEX), CAMERA_POSITION_WORLD);
	v_paint = r.paint;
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
}
