shader_type spatial;
// Water on its way down: the films that slide over the marble petals and leave
// their tips, the bell over the topmost bud, the cranes' jets. Its pattern is laid
// out in time, not in length (UV.y = seconds since the water let go), so it
// stretches and thins as it falls, the way real water does, and breaks into drops.
// UV.x = across. COLOR: r = how far it has broken up, g = how thick, b = its own number.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled, world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;
uniform vec3 water : source_color = vec3(0.80, 0.93, 0.96);
uniform vec3 glow_color : source_color = vec3(0.36, 0.88, 0.95);
uniform float glow = 0.0;
uniform float sway = 1.0;

varying vec3 v_world;
varying float v_bright;

void vertex() {
	float t = plant_wind.w;
	float fell = COLOR.r;
	// it never comes down twice in the same place
	float k = (UV.y - t) * 3.1 + COLOR.b * 40.0;
	vec2 w = vec2(sn_noise(vec2(k, 3.0 + COLOR.b * 9.0)), sn_noise(vec2(k, 21.0 + COLOR.b * 9.0))) - 0.5;
	VERTEX.xz += (w * 0.055 + plant_wind.xy * plant_wind.z * 0.03) * fell * sway;
	v_world = VERTEX;
}

void fragment() {
	float t = plant_wind.w;
	float fell = COLOR.r;
	float x = UV.x;
	float y = UV.y - t;
	float id = COLOR.b * 57.0;
	// ropes and thin places, running down with it
	float a = sn_noise(vec2(x * 7.0 + id, y * 5.0));
	float b = sn_noise(vec2(x * 17.0 - id, y * 9.0 + 4.0));
	float c = sn_noise(vec2(x * 34.0 + id * 2.0, y * 26.0));
	float body = a * 0.5 + b * 0.32 + c * 0.18;
	float edge = pow(abs(x * 2.0 - 1.0), 3.0);
	float rope = smoothstep(0.46, 0.80, body + edge * 0.22);
	// torn open further down, first the thin places
	float torn = smoothstep(-0.10, 0.16, body + edge * 0.06 - (fell * 0.62 - 0.06));
	float beads = smoothstep(0.50, 0.68, sn_noise(vec2(x * 9.0 + id, y * 34.0)) * 0.7 + c * 0.45);
	float whole = mix(torn, torn * mix(1.0, beads, 0.8), smoothstep(0.55, 1.0, fell));
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 side = normalize(TANGENT);
	float slope = sn_noise(vec2(x * 17.0 - id + 0.22, y * 9.0 + 4.0)) - b;
	n = normalize(n + side * (slope * 2.4 + (x * 2.0 - 1.0) * 0.55) + vec3(0.0, (c - 0.5) * 0.7, 0.0));
	NORMAL = n;
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	float fres = pow(1.0 - facing, 3.0);
	v_bright = rope;
	ALBEDO = water * mix(0.55, 1.0, rope);
	EMISSION = glow_color * glow * (0.10 + 0.35 * rope) * (1.0 - 0.6 * fell);
	ROUGHNESS = 0.06;
	SPECULAR = 0.5;
	ALPHA = clamp((0.10 + rope * 0.42 + fres * 0.34 + edge * 0.10) * whole * COLOR.g, 0.0, 0.92);
}

// Lit through more than lit on: brightest against the sun, with sharp glints.
void light() {
	float fade = ATTENUATION;
	vec3 lc = LIGHT_COLOR / PI;
	float through = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 4.0);
	DIFFUSE_LIGHT += lc * fade * (0.42 + 0.35 * v_bright + 1.5 * through);
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), 70.0);
	SPECULAR_LIGHT += lc * fade * smoothstep(0.25, 0.75, s) * 3.2;
}
