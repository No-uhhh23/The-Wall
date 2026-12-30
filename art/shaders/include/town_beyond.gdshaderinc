// The three towns beyond the Wall: light baked by tools/towns/build.py, mixed
// with the live sun. BeyondTownBody drives the *_light uniforms.
//
// COLOR    tint (x2), surface number          CUSTOM0  small lamps rgb, open sky
// CUSTOM1  the great light, -, way of light   CUSTOM2  own glow, sway, gloss
uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 lamp_light = vec3(1.0);
uniform vec3 great_light = vec3(1.0);
uniform vec3 floor_light = vec3(0.020, 0.018, 0.022);      // never quite black
uniform vec3 room_light = vec3(0.0);                          // what walls and floor hand back indoors
uniform float glow_level = 1.4;
uniform vec3 glow_tint = vec3(1.0);
uniform float lamp_tone = 0.62;
uniform float lamp_curve = 0.62;
uniform float lamp_gain = 1.35;
uniform float street_gain = 1.0;                             // lamplight out of doors, more by night
uniform float relief_depth = 1.0;

const float LMAX = 6.0;
const float GLAZE = 15.0;
const float METAL = 12.0;       // as numbered in tools/towns/textures.py

varying flat float v_layer;
varying vec3 v_tint;
varying vec3 v_lamps;
varying vec2 v_open;       // open sky, the great light
varying vec3 v_own;        // glow, sway, gloss
varying vec3 v_way;        // where the lamplight comes from, in view space
varying vec3 v_up;
varying float v_ao;
varying float v_gloss;

vec3 unoct(vec2 e) {
	e = e * 2.0 - 1.0;
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	return normalize(n);
}

// The surface's own relief, without needing tangents in the mesh.
vec3 perturbed(vec3 n, vec3 p, vec2 uv, vec2 r) {
	vec3 dpx = dFdx(p);
	vec3 dpy = dFdy(p);
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	vec3 ax = cross(dpy, n);
	vec3 ay = cross(n, dpx);
	vec3 t = ax * dx.x + ay * dy.x;
	vec3 b = ax * dx.y + ay * dy.y;
	float s = 1.0 / sqrt(max(max(dot(t, t), dot(b, b)), 1e-20));
	return normalize(n + (t * r.x + b * r.y) * s * relief_depth);
}

vec3 lamps(vec3 n_soft, vec3 n_fine) {
	vec3 way = normalize(v_way);
	float detail = clamp(1.0 + (dot(n_fine, way) - dot(n_soft, way)) * 1.5, 0.3, 1.9);
	return (v_lamps * lamp_light + v_open.y * great_light) * detail + floor_light * (1.0 - 0.7 * v_open.x)
			+ room_light * (0.75 + 0.45 * dot(n_fine, v_up)) * (1.0 - smoothstep(0.04, 0.26, v_open.x));
}

// Sun and moon, by the same two soft bands as the rest of the world; a room
// gets none of the light its walls keep out.
void light() {
	if (LIGHT_IS_DIRECTIONAL) {
		float shade = smoothstep(0.3, 0.7, ATTENUATION);
		float d = dot(NORMAL, LIGHT);
		shade *= smoothstep(0.02, 0.26, d);   // own shade, as in toon_lighting
		float lit = max(smoothstep(-0.10, 0.16, d + 0.02), smoothstep(-0.55, -0.35, d) * 0.22) * mix(0.55, 1.0, clamp(d * 1.2, 0.0, 1.0)) * shade;
		vec3 fill = vec3(0.30, 0.32, 0.52) * 0.34 * (1.0 - lit) * v_ao;
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * (vec3(lit) + fill);
		vec3 h = normalize(LIGHT + VIEW);
		SPECULAR_LIGHT += LIGHT_COLOR / PI * pow(max(dot(NORMAL, h), 0.0), mix(10.0, 110.0, v_gloss * 0.5)) * v_gloss * 0.35 * lit;
	} else {
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION;
	}
}

// Used in vertex(): varyings may only be set there, so this is not a function.
#define UNPACK \
	v_layer = floor(COLOR.a * 255.0 + 0.5); \
	v_tint = pow(COLOR.rgb * 2.0, vec3(1.9)); \
	vec3 l_raw = CUSTOM0.rgb * CUSTOM0.rgb * LMAX; \
	l_raw = mix(vec3(dot(l_raw, vec3(0.36, 0.48, 0.16))) * vec3(1.06, 1.0, 0.90), l_raw, lamp_tone); \
	v_lamps = max(pow(l_raw + 0.003, vec3(lamp_curve)) - 0.027, vec3(0.0)) * lamp_gain; \
	v_lamps *= mix(1.0, street_gain, smoothstep(0.22, 0.50, CUSTOM0.a)); \
	v_open = vec2(CUSTOM0.a * CUSTOM0.a, pow(CUSTOM1.r * CUSTOM1.r * LMAX + 0.0002, 0.7)); \
	v_own = vec3(CUSTOM2.r, CUSTOM2.g, CUSTOM2.b * 2.0); \
	v_up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz; \
	v_way = (VIEW_MATRIX * MODEL_MATRIX * vec4(unoct(CUSTOM1.zw), 0.0)).xyz;
