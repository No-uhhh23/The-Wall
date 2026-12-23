shader_type spatial;
// Blossom petals (garden_life.gd): they let go of the trees, sail down turning over,
// lie a while where they land, on the stones or on the water, and melt away.
// MODEL_MATRIX: where it lands, turned as it lies. INSTANCE_CUSTOM: r = how high it
// starts (0: it has always lain there), g = its lot, b = 1 on the water.
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;
uniform vec3 tint : source_color = vec3(0.96, 0.52, 0.66);

varying vec3 v_col;

void vertex() {
	float fall = INSTANCE_CUSTOM.r * 8.0;
	float lot = INSTANCE_CUSTOM.g;
	float wet = INSTANCE_CUSTOM.b;
	float t = plant_wind.w;
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 v = mat3(MODEL_MATRIX) * VERTEX;
	vec3 n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	vec3 at = foot;
	float show = 1.0;
	if (fall > 0.01) {
		float speed = 0.55 + 0.25 * fract(lot * 7.7);
		float down = fall / speed;
		float rest = 6.0 + 5.0 * fract(lot * 3.3);
		float c = mod(t + lot * 97.0, down + rest);
		float h = max(fall - c * speed, 0.0);
		float air = smoothstep(0.0, 0.25, h);
		vec2 wind = plant_wind.xy * plant_wind.z;
		at.y += h;
		at.xz -= wind * h * 0.22;
		at.xz += vec2(sin(c * 1.9 + lot * 40.0), cos(c * 1.6 + lot * 60.0)) * 0.17 * air + vec2(sin(h * 1.1 + lot * 20.0), cos(h * 0.9)) * 0.25 * air;
		// turning over as it goes
		float a = c * (2.2 + 2.5 * fract(lot * 5.9)) * air;
		vec3 ax = normalize(vec3(cos(lot * 30.0), 0.35, sin(lot * 30.0)));
		v = v * cos(a) + cross(ax, v) * sin(a) + ax * dot(ax, v) * (1.0 - cos(a));
		n = n * cos(a) + cross(ax, n) * sin(a) + ax * dot(ax, n) * (1.0 - cos(a));
		show = smoothstep(0.0, 0.6, c) * (1.0 - smoothstep(down + rest - 1.0, down + rest, c));
	}
	if (wet > 0.5) {
		float on = fall > 0.01 ? 1.0 - smoothstep(foot.y, foot.y + 0.1, at.y) : 1.0;
		at += vec3(sin(t * 0.21 + lot * 50.0) * 0.10, 0.004 * sin(t * 2.3 + lot * 33.0 + foot.x * 4.0), cos(t * 0.17 + lot * 70.0) * 0.10) * on;
	}
	vec3 p = at + v * show;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	v_col = mix(tint, vec3(0.98, 0.80, 0.84), fract(lot * 11.0) * 0.8) * (0.90 + 0.15 * UV.y);
}

void fragment() {
	ALBEDO = v_col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	BACKLIGHT = v_col * 0.5;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
