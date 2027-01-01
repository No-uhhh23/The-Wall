shader_type spatial;
// The flowers of Lily's garden (tools/garden/flora.py, scripts/housing/garden/flora.gd).
// COLOR: leaf or petal shade (stored at 0.8), a = 1 on petals, which take the plant's
// own colour (INSTANCE_CUSTOM.rgb; a = its lot). UV: along and across the leaf or petal.
// UV2.x: 0 leaf, 1 petal, 2 stem, 3 flower's heart, 4 petal freckled inside (lily),
// 5 bell (foxglove). UV2.y: how much the wind takes it.
render_mode cull_disabled, depth_draw_opaque, world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_viewer;
global uniform vec4 plant_wind;      // xy = direction, z = strength, w = time
#include "res://art/shaders/include/plant_wake.gdshaderinc"

uniform float supple = 2.6;          // how low down it bends when pushed (1 / metres)
uniform float hang = 0.0;            // 1: it hangs from its origin instead of standing on it
uniform float night = 0.0;           // moonlight on pale petals
uniform float dusk = 0.0;            // 1 at night: eyes lose the reds first

varying vec3 v_col;
varying vec3 v_nrm;
varying flat float v_kind;
varying flat float v_lot;
varying float v_petal;

vec3 lin(vec3 c) {
	return pow(c, vec3(2.2));
}

float gust(vec2 p) {
	vec2 dir = plant_wind.xy;
	float along = dot(p, dir);
	float across = dot(p, vec2(-dir.y, dir.x));
	float t = plant_wind.w;
	float g = 0.5 + 0.5 * sin(along * 0.42 - t * 1.25 + 1.4 * sin(across * 0.31 + t * 0.23));
	g *= 0.6 + 0.4 * sin(along * 0.11 - t * 0.37 + across * 0.07);
	return g * g;
}

void vertex() {
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec3 c = lin(COLOR.rgb * 1.25);
	v_lot = INSTANCE_CUSTOM.a;
	v_petal = COLOR.a;
	v_kind = floor(UV2.x + 0.5);
	// leaves of one bed are not all one green
	vec3 leafy = c * mix(vec3(0.84, 0.94, 0.90), vec3(1.16, 1.06, 0.90), fract(v_lot * 7.3));
	v_col = mix(leafy, c * lin(INSTANCE_CUSTOM.rgb), COLOR.a);
	v_nrm = NORMAL;
	float t = plant_wind.w;
	float g = gust(foot.xz) * plant_wind.z;
	float h = abs(VERTEX.y - foot.y);
	float loose = UV2.y;
	float ph = dot(VERTEX, vec3(5.1, 3.7, 4.3));
	vec3 way = vec3(plant_wind.x, 0.0, plant_wind.y);
	vec3 p = VERTEX;
	p += way * loose * h * (0.035 + 0.16 * g) * (0.75 + 0.25 * sin(t * 2.1 + foot.x * 1.7 + foot.z * 2.3));
	p += vec3(sin(t * 3.1 + ph), sin(t * 2.6 + ph * 1.3) * 0.5, cos(t * 2.8 + ph)) * 0.0045 * loose * (0.5 + 1.5 * g);
	vec2 lean = wake_lean(foot);
	if (hang < 0.5) {
		p = wake_bend(p, foot, lean, supple);
		float shake = min(length(lean), 1.0);
		p += vec3(sin(t * 23.0 + ph * 3.0), 0.0, cos(t * 19.0 + ph * 3.0)) * 0.006 * loose * shake;
	}
	VERTEX = p;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 c = v_col;
	float u = UV.x;
	float v = UV.y * 2.0 - 1.0;
	float av = abs(v);
	float px = length(fwidth(UV)) * 9.0;
	float fine = 1.0 - smoothstep(0.35, 1.1, px);        // no needlework where nobody can see it
	if (v_kind < 0.5) {
		// a leaf: a pale rib, veins running off it, a lighter rim
		float rib = 1.0 - smoothstep(0.0, 0.10 + 0.05 * (1.0 - u), av);
		float vein = pow(abs(sin((u * 9.0 - av * 3.0) * 3.14159)), 10.0) * smoothstep(0.05, 0.2, av);
		c = mix(c, c * 1.38 + vec3(0.012, 0.018, 0.004), (rib * 0.75 + vein * 0.32) * fine);
		c *= 1.0 + 0.16 * smoothstep(0.7, 1.0, av) * fine;
	} else if (v_kind < 1.5) {
		// a petal: fine lines from its foot outward, each a little uneven, edge thin and bright
		float line = sn_noise(vec2(v * 11.0 * (0.55 + 0.45 * u) + v_lot * 31.0, u * 1.6));
		c *= 1.0 + (line - 0.5) * 0.30 * fine * (1.0 - 0.5 * u);
		c = mix(c, c * 1.10 + 0.02, smoothstep(0.62, 1.0, max(av, u)) * 0.6);
	} else if (v_kind > 4.5) {
		// a foxglove's bell: pale and freckled inside
		if (FRONT_FACING) {        // (its skin is wound the other way round)
			vec2 q = vec2(v * 7.0, u * 9.0);
			float spot = 1.0 - smoothstep(0.16, 0.26, length(fract(q + vec2(0.0, 0.5 * mod(floor(q.x), 2.0))) - 0.5));
			c = mix(mix(c, vec3(0.86, 0.80, 0.78), 0.62), c * vec3(0.30, 0.10, 0.18), spot * smoothstep(0.35, 0.6, u) * step(abs(v), 0.55) * fine);
		} else {
			c *= 0.92 + 0.16 * sn_noise(vec2(v * 9.0, u * 3.0));
		}
	} else if (v_kind > 3.5) {
		// a lily: a green-gold line down each petal, freckles low inside
		float line = 1.0 - smoothstep(0.0, 0.16, av);
		c = mix(c, c * vec3(0.80, 0.92, 0.52), line * (1.0 - smoothstep(0.25, 0.85, u)) * 0.7);
		c *= 0.94 + 0.10 * sn_noise(vec2(v * 9.0, u * 2.0));
	} else if (v_kind > 2.5) {
		c *= 0.72 + 0.6 * sn_noise(UV * vec2(18.0, 14.0));
	}
	c = mix(c, vec3(0.80, 0.92, 1.20) * dot(c, vec3(0.16, 0.62, 0.22)), dusk * 0.42);
	ALBEDO = clamp(c, 0.0, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(v_nrm, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = c * night * v_petal * vec3(0.16, 0.20, 0.30) * 0.35;
}      // FIRST_PASS
}

// The game's soft two bands, and light coming through: petals and leaves glow against the sun.
void light() {
	float ndl = dot(NORMAL, LIGHT);
	float lit = smoothstep(-0.22, 0.34, ndl + 0.12);
	float low = smoothstep(-0.65, -0.30, ndl) * 0.48;
	float ramp = max(lit, low);
	float fade = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	float shadow = LIGHT_IS_DIRECTIONAL ? smoothstep(0.2, 0.8, ATTENUATION) : ATTENUATION;
	float amount = ramp * shadow;
	vec3 lc = LIGHT_COLOR / PI;
	DIFFUSE_LIGHT += lc * (vec3(amount) + mix(vec3(0.34, 0.42, 0.44) * 0.42, vec3(0.46, 0.39, 0.46) * 0.50, v_petal) * fade * (1.0 - amount));
	float back = clamp(dot(VIEW, -LIGHT) * 0.6 + 0.4, 0.0, 1.0);
	back = back * back * clamp(0.75 - ndl, 0.0, 1.0);
	DIFFUSE_LIGHT += lc * mix(vec3(0.80, 1.0, 0.40), vec3(1.0, 0.90, 0.84), v_petal) * back * mix(0.45, 0.80, v_petal) * mix(shadow, fade, 0.25);
}
