shader_type spatial;
// The Wall's face on the outpost's side, its foot (tools/wall/carve_foot.py) and the ridges beside the town.
// Same soft toon light as the rest of the game (toon_lighting include), but darker, colder and wetter: vertex
// colours carry the painted story (wet streaks, pale fresh rock inside the claw gouges), COLOR.a how open the
// place lies to the sky. The grain is the same rock as in the land's cliffs, laid on at three sizes that take
// over from each other with distance, one read of one picture (wall_grain) for each. (The side toward the land beyond has wall_rock.gdshader.)
render_mode cull_back, depth_draw_opaque;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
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
	WallLook r = wall_look(v_world_pos, v_world_normal, v_local.y, COLOR, length(VERTEX), CAMERA_POSITION_WORLD);
	v_paint = r.paint;
	ALBEDO = r.albedo;
	NORMAL = normalize((VIEW_MATRIX * vec4(r.normal, 0.0)).xyz);
	EMISSION = r.emission;
	AO = r.ao;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.75;
	SPECULAR = r.specular;
	FOG = r.fog;
}
