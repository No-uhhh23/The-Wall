shader_type spatial;
// The Wall: the great forms of the rim's new regions (tools/sculpt/regions.py, rim_regions.gd):
// red tables, dark peaks, black pillars, lava walls. One photo of rock, coloured in layers by
// height, worn pale on the edges and dark in the joints, the region's own ground lying on top
// and heaped round the foot. COLOR.r = openness. One node or MultiMesh each, in metres.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/terrain_common.gdshaderinc"

uniform int rock_layer = 11;
uniform float rock_tile = 7.0;
uniform vec3 pale : source_color = vec3(0.80, 0.50, 0.33);
uniform vec3 deep : source_color = vec3(0.50, 0.20, 0.12);
uniform float photo : hint_range(0.0, 1.0) = 0.35;      // how much of the photo's own colour is kept
uniform float bands : hint_range(0.0, 1.0) = 1.0;       // layers of colour
uniform float bed = 3.4;                                 // metres of a layer
uniform float warp : hint_range(0.0, 1.0) = 1.0;        // how much the layers of colour wander; low where the form itself has ledges
uniform int top_layer = 8;
uniform vec3 top_tint : source_color = vec3(1.0);
uniform float top_amount : hint_range(0.0, 1.0) = 0.8;
uniform float foot = 6.0;                                // metres of ground heaped up the sides
uniform float talus : hint_range(0.0, 1.0) = 0.0;       // slopes of rubble below the walls, one dull tone
uniform bool red_sand = false;                           // the top layer is the desert's own ground (rim_regions.gdshaderinc)
uniform float crease : hint_range(0.0, 1.0) = 0.42;       // how dark the hollows go
uniform float gloss : hint_range(0.0, 1.0) = 0.0;
uniform float glass : hint_range(0.0, 1.0) = 0.0;       // volcanic glass: the sky lies in its faces, its thin edges let light through
uniform vec3 vein : source_color = vec3(0.0);           // light in the joints
uniform float vein_power = 0.0;
uniform float vein_top = 30.0;                           // up to this height

uniform sampler2D land_height : filter_linear, repeat_disable;   // BeyondRim.height_map
uniform vec2 land_from = vec2(0.0);
uniform vec2 land_size = vec2(1.0);

varying vec3 v_w;
varying vec3 v_n;
varying flat vec3 v_o;
varying float v_up;

void vertex() {
	v_w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_o = MODEL_MATRIX[3].xyz;
	v_up = v_w.y - textureLod(land_height, (v_w.xz - land_from + 4.0) / land_size, 0.0).r;
}

global uniform vec2 rain_wet;      // x: how wet the rain has made it (weather.gd)

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 p = v_w;
	vec3 n = normalize(v_n);
	float dist = length(VERTEX);
	float detail = 1.0 - smoothstep(90.0, 160.0, dist);
	float far = smoothstep(120.0, 420.0, dist);
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	float tile = rock_tile * (dist > 420.0 ? 3.0 : 1.0);
	Surf r = rock_tri(rock_layer, p, dx, dy, n, tile, vec2(v_o.x * 0.013), detail, 1.5);
	float open = smoothstep(0.25, 0.85, COLOR.r);

	vec4 wide = noise4(p.xz + p.y * vec2(0.3, -0.4), 74.0);
	vec4 mid = noise4(p.xz + p.y * vec2(0.8, -0.6), 11.0);
	float sy = p.y + ((wide.r - 0.5) * 7.0 + (mid.r - 0.5) * 0.9) * warp;
	vec4 lay = texture(noise_tex, vec2(sy / (bed * 16.0), 0.37 + v_o.x * 0.001));
	vec4 lay2 = texture(noise_tex, vec2(sy / (bed * 4.0), 0.71));
	float tone = mix(wide.g, clamp((lay.g - 0.5) * 2.4 + 0.5 + (lay2.r - 0.5) * 0.7, 0.0, 1.0), bands);
	float lum = dot(r.albedo, vec3(0.299, 0.587, 0.114));
	vec3 c = mix(deep, pale, smoothstep(0.15, 0.85, tone));
	float grain = clamp(lum / max(dot(textureLod(albedo_height, vec3(0.5, 0.5, float(rock_layer)), 9.0).rgb, vec3(0.299, 0.587, 0.114)), 0.03), 0.35, 1.8);
	c = mix(c * grain, r.albedo, photo);
	c *= mix(crease, 1.12, open) * (0.84 + 0.32 * mid.g);
	c = mix(c, mix(deep, pale, 0.18 + 0.40 * mid.g) * grain * mix(0.7, 1.0, open), talus * smoothstep(0.38, 0.58, n.y));
	if (glass < 0.5) c = mix(c, c * 1.18 + pale * 0.05, smoothstep(0.86, 1.0, COLOR.r) * 0.5 * (1.0 - talus * smoothstep(0.38, 0.58, n.y)));

	// The land's own ground on what lies flat, and drifted round the foot.
	float drift = 1.0 - smoothstep(0.0, foot, v_up + (mid.b - 0.5) * foot * 1.3 + (1.0 - n.y) * foot * 0.7);
	float cap = smoothstep(0.62, 0.90, n.y + (mid.g - 0.5) * 0.45 + (wide.b - 0.5) * 0.25) * top_amount;
	cap = max(cap, drift * smoothstep(-0.1, 0.45, n.y));
	vec3 nn = r.n;
	float rough = mix(r.rough, 0.22, gloss);
	if (cap > 0.01) {
		vec4 a = texture(albedo_height, vec3(p.xz / 3.0, float(top_layer)));
		Surf rs = r;
		rs.albedo = c;
		Surf t;
		t.albedo = a.rgb * top_tint * mix(0.75, 1.0, open);
		if (red_sand) {
			vec4 nb = texture(noise_tex, vec2(p.x * 0.94 + p.z * 0.34, p.z * 0.94 - p.x * 0.34) / 340.0);
			vec4 nm = texture(noise_tex, vec2(p.x * 0.42 - p.z * 0.91, p.x * 0.91 + p.z * 0.42) / 47.0 + p.y * 0.006);
			t.albedo = mix(vec3(0.62, 0.25, 0.115), vec3(0.76, 0.385, 0.20), smoothstep(0.25, 0.75, nb.g * 0.6 + nm.r * 0.4)) * (0.55 + dot(a.rgb, vec3(0.299, 0.587, 0.114)) * 1.05) * mix(0.85, 1.0, open);
		}
		t.height = a.a;
		t.n = normalize(mix(n, vec3(0.0, 1.0, 0.0), 0.25));
		t.rough = 0.92;
		rs.rough = rough;
		Surf o = hblend(rs, t, cap, 0.18);
		c = o.albedo;
		nn = o.n;
		rough = o.rough;
	}
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = clamp(rough, 0.12, 1.0);
	SPECULAR = mix(0.25, 0.65, gloss);
	AO = mix(0.35, 1.0, open) * mix(0.75, 1.0, r.height);
	AO_LIGHT_AFFECT = 0.35;
	if (glass > 0.0) {
		vec3 look = normalize(p - CAMERA_POSITION_WORLD);
		vec4 at = noise4(vec2(dot(p, normalize(vec3(n.z + 0.01, 0.0, -n.x))), p.y), 6.5);
		float shell = sin(at.r * 34.0 + at.g * 9.0) * smoothstep(0.45, 0.7, at.b);      // here and there it broke in shells, ring in ring
		vec3 face = normalize(n + 0.045 * shell * vec3(-n.z, 0.6, n.x) + vec3(at.g - 0.5, at.b - 0.5, at.r - 0.5) * 0.10);
		vec3 back = reflect(look, face);
		float sheen = 0.20 + 0.70 * pow(1.0 - clamp(abs(dot(look, face)), 0.0, 1.0), 3.0) + 0.38 * smoothstep(0.15, 0.6, back.y);
		vec3 sky = mix(vec3(0.045, 0.043, 0.05), vec3(0.46, 0.50, 0.56), smoothstep(-0.25, 0.55, back.y));
		ALBEDO = mix(ALBEDO, sky, clamp(sheen, 0.0, 0.85) * glass * (1.0 - cap));
		ALBEDO *= mix(vec3(1.0), vec3(0.92, 0.95, 1.0), glass);
		nn = normalize(mix(nn, face, glass * (1.0 - cap)));
		float thin = pow(smoothstep(0.55, 1.0, COLOR.r), 3.5) * (1.0 - cap);      // toward the edge the day behind shows through, smoky
		ALBEDO = mix(ALBEDO, vec3(0.30, 0.225, 0.17), thin * 0.75);
		EMISSION = vec3(0.34, 0.25, 0.18) * thin * 0.30 + vec3(0.8, 0.86, 0.95) * pow(smoothstep(0.93, 1.0, COLOR.r), 2.0) * 0.18;
		BACKLIGHT = vec3(0.5, 0.36, 0.25) * thin;
		ROUGHNESS = mix(ROUGHNESS, 0.10, glass * (1.0 - cap));
		SPECULAR = 0.8;
	}
	if (vein_power > 0.0) {
		float line = 1.0 - smoothstep(0.0, 0.05, abs(mid.r - 0.5 + (wide.b - 0.5) * 0.3));
		float lit = line * smoothstep(0.42, 0.62, wide.g) * (0.35 + 0.65 * smoothstep(0.75, 0.35, COLOR.r)) * (1.0 - smoothstep(vein_top * 0.3, vein_top, v_up)) * (1.0 - cap);
		EMISSION += vein * lit * vein_power * (0.75 + 0.25 * sin(TIME * 0.6 + wide.r * 30.0));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(nn, 0.0)).xyz);
	if (rain_wet.x > 0.0) {
		ALBEDO *= mix(1.0, 0.66, rain_wet.x);
		ROUGHNESS *= mix(1.0, 0.75, rain_wet.x);
		SPECULAR = max(SPECULAR, (1.0 - smoothstep(25.0, 60.0, length(VERTEX))) * 0.45 * rain_wet.x);
	}
}      // FIRST_PASS
}
