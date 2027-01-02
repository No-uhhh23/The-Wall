shader_type spatial;
// Posts, lanterns, fungus in the cave. COLOR: tint, which surface. CUSTOM2.x: glow.
render_mode ambient_light_disabled, specular_schlick_ggx;
uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#include "res://art/shaders/include/cave_light.gdshaderinc"

varying vec3 v_p;
varying vec3 v_n;
varying vec4 v_t;
varying float v_e;

void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
	v_t = COLOR;
	v_e = CUSTOM2.x;
	LIGHT_IN
}

void fragment() {
	vec3 n = normalize(v_n);
	float layer = round(v_t.a * 255.0);
	vec2 uv = (abs(n.y) > 0.75 ? v_p.xz : vec2(v_p.x + v_p.z, -v_p.y)) / 0.8;
	vec3 col = mix(vec3(0.6), texture(surfaces, vec3(uv, layer)).rgb, layer == 2.0 ? 0.35 : 1.0) * v_t.rgb;
	if (layer != 2.0 && layer < 6.5) {      // old posts and iron: grey with age, no bright stripes
		float g = dot(col, vec3(0.35, 0.45, 0.20));
		col = mix(vec3(g) * vec3(1.06, 1.0, 0.92), col, 0.45);
		col = mix(vec3(0.075, 0.065, 0.055), col, 0.60);
	}
	vec3 way = normalize(v_way);
	bool flame = layer == 7.0;
	vec3 own = v_t.rgb * v_e * v_e * (flame ? 9.0 * lamp_light.r : 1.5 * glow_light.g);
	ALBEDO = col;
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.7;
	vec3 lit = baked(n, n, way);
	lit /= 1.0 + 0.40 * max(lit.r, max(lit.g, lit.b));      // right beside a flame wax and pebbles were white cut-outs
	EMISSION = col * lit + own;
	vec3 eye_ = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(v_p, 1.0)).xyz);
	float faced = max(dot(n, eye_), 0.0);
	if (flame) EMISSION = own * mix(vec3(1.0, 0.50, 0.16) * 0.55, vec3(1.0, 1.05, 1.15), smoothstep(0.25, 0.95, faced));      // white inside, amber round the edge
	float pure = max(v_t.r, max(v_t.g, v_t.b)) - min(v_t.r, min(v_t.g, v_t.b));
	if (layer == 2.0 && pure > 0.10 && pure < 0.48) {      // wax: dull round its sides, warm where the flame shines through the top
		vec3 wax = vec3(0.50, 0.36, 0.22) * (0.75 + 0.5 * texture(surfaces, vec3(uv * 2.0, 2.0)).g);
		ALBEDO = wax;
		EMISSION = wax * lit * mix(0.22, 0.95, faced * (0.55 + 0.45 * n.y)) + vec3(1.0, 0.50, 0.18) * own * 0.8 * mix(0.35, 1.0, faced);
	}
	if (layer == 2.0 && pure > 0.48) {      // (wax and pebbles are not) crystal and glowing caps: deep inside, cloudy, brightest along the edges one looks past
		vec3 eye = normalize(CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(v_p, 1.0)).xyz);
		float across = 1.0 - abs(dot(n, eye));
		vec3 p = v_p - eye * 0.25 * (1.0 - across);      // (what is seen lies a hand behind the face)
		float cloud = texture(surfaces, vec3(p.xy * 0.45 + p.z * 0.31, 1.0)).g * texture(surfaces, vec3(p.zy * vec2(1.3, 0.35) + p.x * 0.9, 2.0)).g * 2.4;
		vec3 deep = mix(pow(v_t.rgb, vec3(1.35)), vec3(0.30, 0.24, 0.24), 0.30);
		cloud = clamp((cloud * 2.6 - 0.75) * 1.5 + 0.35, 0.0, 1.5);
		EMISSION = deep * lit * 0.22 * (0.35 + cloud) + own * deep * mix(0.10, 0.9, cloud) * (0.35 + 0.5 * across) + lit * vec3(0.10, 0.085, 0.085) * pow(across, 3.0) + lit * 0.55 * pow(max(dot(reflect(-eye, normalize(n + (cloud - 0.35) * 0.10)), way), 0.0), 14.0);
		ALBEDO = deep * 0.25;
		ROUGHNESS = 0.25;
	}
}
