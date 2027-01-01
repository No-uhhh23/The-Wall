shader_type spatial;
render_mode fog_disabled, cull_back;
// Distant land below the cliff. Colours come from vertex data written by
// CliffVista (region ground colour, rock colour, snow line, glow); this
// shader adds slope rock, snow, forest patches, glowing veins, cloud
// shadows, soft wrapped light and its own aerial haze (scene fog is too
// thick for 20 km sight lines, so it is disabled here).

#include "res://scenes/vista/materials/plain/vista_common.gdshaderinc"
// Same soft toon lighting as the rest of the game (art/STYLE_GUIDE.md rule 9).
#define TOON_THIN
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

uniform sampler2D detail_noise : repeat_enable, filter_linear_mipmap;
uniform vec3 glow_color : source_color = vec3(0.35, 1.0, 0.85);
uniform float glow_strength = 1.6;
uniform vec3 snow_color : source_color = vec3(0.93, 0.96, 1.0);

varying vec3 world_pos;
varying vec3 world_normal;
varying vec4 v_ground;
varying vec4 v_rock;
varying vec2 v_params;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Vertex colours are authored in sRGB; light in linear.
	v_ground = vec4(pow(COLOR.rgb, vec3(2.2)), COLOR.a);
	v_rock = vec4(pow(CUSTOM0.rgb, vec3(2.2)), CUSTOM0.a);
	v_params = UV2;
}

// Detail noise without a visible repeat: two lookups turned against each
// other, at scales that never line up. The 1.4 keeps the original contrast.
// (One lookup repeated every 1.1 km: rows of identical forest patches and snow
// caps all the way to the horizon.)
float detail_free(vec2 p, float scale_m) {
	float a = texture(detail_noise, p / scale_m).r;
	float b = texture(detail_noise, vec2(0.62 * p.x - 0.78 * p.y, 0.78 * p.x + 0.62 * p.y) / (scale_m * 1.37) + 0.21).r;
	return clamp(0.5 + (a + b - 1.0) * 0.7, 0.0, 1.0);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(world_normal);
	float slope = 1.0 - n.y;
	vec2 p = world_pos.xz;
	float d1 = detail_free(p, 1100.0);
	float d2 = detail_free(p + (d1 - 0.5) * 330.0, 210.0);
	float d3 = texture(detail_noise, (p + (d2 - 0.5) * 70.0) / 41.0).r;
	float detail = d1 * 0.5 + d2 * 0.3 + d3 * 0.2;

	vec3 g = v_ground.rgb * (0.82 + 0.36 * d2);
	float forest = v_ground.a * smoothstep(0.47, 0.56, d1 * 0.6 + d2 * 0.4)
		* (1.0 - smoothstep(0.12, 0.32, slope));
	g = mix(g, g * vec3(0.42, 0.6, 0.5), forest);

	float rockiness = smoothstep(0.26, 0.46, slope + (detail - 0.5) * 0.35 + v_params.y);
	vec3 r = v_rock.rgb * (0.78 + 0.44 * d3);
	// Rock strata, strongest on the warm dry ranges.
	float strata = mix(0.04, 0.16, smoothstep(0.1, 0.4, v_rock.r - v_rock.b));
	r *= 1.0 - strata + strata * 2.0 * (0.5 + 0.5 * sin(world_pos.y * 0.07 + d2 * 6.0));
	vec3 col = mix(g, r, rockiness);

	float snow = smoothstep(v_params.x - 70.0, v_params.x + 70.0, world_pos.y + (detail - 0.5) * 300.0)
		* (1.0 - smoothstep(0.38, 0.62, slope));
	col = mix(col, snow_color, snow);

	// Thin glowing seams in exposed rock (Glimmerreach only, via v_rock.a).
	float vein = (1.0 - smoothstep(0.0, 0.008, abs(d1 - 0.5))) * smoothstep(0.55, 0.65, d2) * rockiness;
	float pulse = 0.65 + 0.35 * sin(TIME * 0.6 + d1 * 14.0);
	vec3 glow = glow_color * vein * v_rock.a * glow_strength * pulse * (1.0 - snow);

	float cloud = vista_cloud_shadow(world_pos, TIME);
	v_paint = d2;
	float h = vista_haze(world_pos, CAMERA_POSITION_WORLD);
	ALBEDO = col * cloud * (1.0 - h);
	EMISSION = haze_color * h + glow * (1.0 - h);
	ROUGHNESS = 1.0;
	SPECULAR = 0.15;
}      // FIRST_PASS
}
