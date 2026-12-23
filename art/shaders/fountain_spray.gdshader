shader_type spatial;
// Drops thrown up round Lily's fountain, and (haze > 0) the fine mist that hangs
// over its basin, with a breath of a rainbow in it when the sun is at your back.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;
uniform float haze = 0.0;
uniform vec3 to_sun = vec3(0.0, 1.0, 0.0);
uniform float sun = 1.0;             // 0 at night
uniform vec3 glow_color : source_color = vec3(0.36, 0.88, 0.95);
uniform float glow = 0.0;

varying vec3 v_world;
varying float v_lot;

void vertex() {
	if (haze > 0.0) {      // big soft cards that face you and drift
		vec3 at = MODEL_MATRIX[3].xyz;
		float t = plant_wind.w;
		v_lot = fract(at.x * 7.31 + at.z * 3.17);
		float life = fract(t * 0.085 + v_lot);
		at.xz += plant_wind.xy * (life - 0.3) * 0.7 * plant_wind.z;
		at.y += life * 0.45;
		vec2 c = (UV - 0.5) * length(MODEL_MATRIX[0].xyz) * (0.7 + life * 0.7);
		VERTEX = at + INV_VIEW_MATRIX[0].xyz * c.x - INV_VIEW_MATRIX[1].xyz * c.y;
		v_lot = life;
	}
	v_world = VERTEX;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float d = length(q);
	if (haze > 0.0) {
		float n = sn_fbm(v_world.xz * 2.1 + v_world.y * 1.3 + plant_wind.w * 0.12);
		float a = (1.0 - smoothstep(0.1, 1.0, d)) * smoothstep(0.0, 0.25, v_lot) * (1.0 - smoothstep(0.55, 1.0, v_lot));
		// 42 degrees from the point opposite the sun, red outside, violet inside
		vec3 eye = normalize(v_world - CAMERA_POSITION_WORLD);
		float ang = degrees(acos(clamp(dot(eye, -to_sun), -1.0, 1.0)));
		float k = (ang - 39.6) / 2.6;
		vec3 bow = clamp(vec3(1.5 - abs(k - 1.0) * 2.4, 1.4 - abs(k - 0.55) * 3.0, 1.4 - abs(k - 0.12) * 3.0), 0.0, 1.0);
		float on = max(bow.r, max(bow.g, bow.b)) * sun;
		ALBEDO = vec3(0.9, 0.95, 1.0);
		EMISSION = bow * bow * on * 0.55 + glow_color * glow * 0.10;
		ALPHA = a * haze * (0.35 + n * 0.9) * (1.0 + on * 1.6);
	} else {
		float a = (1.0 - smoothstep(0.55, 1.0, d)) * COLOR.a;
		ALBEDO = vec3(0.86, 0.95, 0.98);
		EMISSION = glow_color * glow * 0.4;
		ALPHA = a * (0.35 + 0.65 * smoothstep(0.35, 0.8, d));      // a drop is brightest at its rim
	}
	NORMAL = vec3(0.0, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float through = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * ATTENUATION * (0.45 + 1.4 * through);
}
