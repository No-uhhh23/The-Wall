shader_type spatial;
// Things on the Wall: thorns, rusted iron, bone, rotten wood, rags, rope
// (scripts/wall/wall_relics.gd). Same toon light AND the same haze as
// wall_rock.gdshader: with the scene's pale fog they read as white cut-outs.
// COLOR: r = openness (0 in a crease), g = accent mask, b = how loose (flutter).
render_mode cull_back, depth_draw_opaque;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 base : source_color = vec3(0.4, 0.3, 0.2);
uniform vec3 deep : source_color = vec3(0.12, 0.1, 0.1);     // creases, rot, pits
uniform vec3 accent : source_color = vec3(0.6, 0.5, 0.4);    // worn tips, fresh rust
uniform vec3 grain = vec3(4.0, 1.0, 4.0);                    // noise per metre, along the piece's own axes
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform float gloss : hint_range(0.0, 1.0) = 0.1;
uniform float flutter = 0.0;
uniform float sky_open : hint_range(0.0, 1.0) = 0.6;         // how much sky light reaches the face
uniform vec4 haze_color : source_color = vec4(0.36, 0.38, 0.47, 1.0);
uniform float haze_density = 0.00055;
uniform float haze_height_boost = 1.8;
uniform float haze_max = 0.78;
uniform float crest_height = 1150.0;
uniform float foot_y = 0.0;
// Sunlight thrown back by the meadow and the town: without it the shaded face
// had only blue sky and stood there flat navy over a sunny outpost. TheWall
// follows the scene's sun with both (sync_with_scene).
uniform vec3 bounce_color = vec3(0.20, 0.175, 0.14);   // linear, already times its strength
uniform vec3 bounce_dir = vec3(0.4, -0.3, 0.86);       // toward where it comes from (world)

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_w;
varying vec3 v_o;
varying vec3 v_on;
varying vec3 v_wn;

void vertex() {
	if (flutter > 0.0) {
		vec3 o = NODE_POSITION_WORLD;
		float t = TIME * 2.6 + o.x * 0.7 + o.y * 0.3;
		VERTEX.z += (sin(t + VERTEX.y * 1.7) * 0.6 + sin(t * 1.9 + VERTEX.x * 2.3 + VERTEX.y) * 0.4) * COLOR.b * flutter;
		VERTEX.x += sin(t * 0.7 + VERTEX.y) * COLOR.b * flutter * 0.4;
	}
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_o = VERTEX * vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz)) + fract(MODEL_MATRIX[3].xyz * 0.137) * 7.0;
	v_on = NORMAL;
	v_wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

float tri(vec3 p, vec3 n) {
	vec3 w = abs(n);
	w *= w;
	w /= w.x + w.y + w.z + 1e-5;
	return sn_noise(p.zy) * w.x + sn_noise(p.xz) * w.y + sn_noise(p.xy) * w.z;
}

void fragment() {
	vec3 on = normalize(v_on);
	float px = length(fwidth(v_w));
	float near = 1.0 - smoothstep(0.04, 0.25, px);
	float broad = tri(v_o * 0.45, on);
	float mid = tri(v_o * grain, on);
	float fine = mix(0.5, tri(v_o * grain * 4.3 + 7.0, on), near);
	float cav = COLOR.r;
	float hgt = mid * 0.65 + fine * 0.35;
	vec3 c = base * (0.72 + 0.56 * hgt);
	c = mix(c, deep, (1.0 - smoothstep(0.30, 0.62, hgt)) * 0.55 * min(relief, 1.0));
	c = mix(c, deep, (1.0 - smoothstep(0.15, 0.85, cav)) * 0.85);
	c = mix(c, accent * (0.75 + 0.5 * fine), clamp(COLOR.g * (0.55 + 0.9 * mid) + smoothstep(0.62, 0.85, broad) * 0.35 * cav, 0.0, 1.0) * 0.8);
	v_paint = mid;
	ALBEDO = clamp(c, 0.0, 1.0);
	float from_below = 0.42 + 0.58 * exp(-max(v_w.y - foot_y, 0.0) / 170.0);
	EMISSION = ALBEDO * bounce_color * from_below * (0.55 + 0.75 * smoothstep(-0.35, 1.0, dot(normalize(v_wn), bounce_dir))) * cav;
	AO = sky_open * mix(0.45, 1.0, clamp(cav, 0.0, 1.0));
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 0.8;
	SPECULAR = gloss;
	float h = hgt * 0.30 * relief / max(max(grain.x, grain.y), grain.z);
	vec3 dpdx = dFdx(VERTEX);
	vec3 dpdy = dFdy(VERTEX);
	vec3 r1 = cross(dpdy, NORMAL);
	vec3 r2 = cross(NORMAL, dpdx);
	float det = dot(dpdx, r1);
	NORMAL = normalize(abs(det) * NORMAL - sn_tilt(sign(det) * (dFdx(h) * r1 + dFdy(h) * r2) * near, det));
	float hz = 1.0 - exp(-length(v_w - CAMERA_POSITION_WORLD) * haze_density * (1.0 + haze_height_boost * smoothstep(150.0, crest_height, v_w.y - foot_y)));
	FOG = vec4(haze_color.rgb, clamp(hz, 0.0, haze_max));
}
