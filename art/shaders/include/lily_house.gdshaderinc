// Lily's house: the light baked by tools/lily_house/bake.py, mixed as the hour
// and the cauldron change. LilyRooms drives the *_light uniforms.
//
// COLOR    tint (x2), surface number          CUSTOM0  lamps rgb, sky
// CUSTOM1  cauldron, tree glow, way of light  CUSTOM2  own glow, sway, gloss
#define TOON_GLOSS

uniform sampler2DArray surfaces : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D room : filter_linear_mipmap, repeat_enable;   // what shiny things reflect
uniform vec3 lamp_light = vec3(1.0);
uniform vec3 sky_light = vec3(0.0);
uniform vec3 brew_light = vec3(0.0);
uniform vec3 magic_light = vec3(0.3);
uniform vec3 floor_light = vec3(0.035);      // never quite black
uniform vec3 glow_tint = vec3(1.0);
uniform float glow_level = 3.0;
uniform float lamp_tone = 0.42;
uniform float lamp_curve = 0.60;
uniform float lamp_gain = 1.75;
uniform float sky_curve = 0.70;
uniform float sky_gain = 0.85;

uniform float ceiling_day = 0.0;              // how far the painted sky upstairs has turned to day
uniform vec3 ceiling_top = vec3(0.4, 0.65, 0.88);
uniform vec3 ceiling_low = vec3(0.9, 0.93, 0.95);

const float LMAX = 8.0;
const float METAL = 11.0;       // as numbered in tools/lily_house/textures.py
const float PLASTER = 3.0;
const float STONE = 10.0;

varying flat float v_layer;
varying vec3 v_tint;
varying vec3 v_lamps;
varying vec3 v_other;      // sky, cauldron, tree
varying vec3 v_own;        // glow, sway, gloss
varying vec3 v_way;        // where the light comes from, in view space

vec3 unoct(vec2 e) {
	e = e * 2.0 - 1.0;
	vec3 n = vec3(e, 1.0 - abs(e.x) - abs(e.y));
	if (n.z < 0.0) n.xy = (1.0 - abs(n.yx)) * vec2(n.x >= 0.0 ? 1.0 : -1.0, n.y >= 0.0 ? 1.0 : -1.0);
	return normalize(n);
}

// The reflected room at direction d (world), softer with lod.
vec4 reflected(vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z) / TAU + 0.5, acos(clamp(d.y, -1.0, 1.0)) / PI);
	vec4 c = textureLod(room, uv, lod);
	return c * c * 4.0;
}

// The room's axes: the house stands turned in the world.
uniform mat3 house_basis = mat3(1.0);

// Dark paint and dark cloth keep some light in them, as they do to the eye.
vec3 lifted(vec3 c) {
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	return mix(vec3(l), c, 0.92) * 0.94 + 0.022;
}

vec3 baked(vec3 n_soft, vec3 n_fine, vec3 way) {
	float a = dot(n_soft, way);
	float b = dot(n_fine, way);
	float detail = clamp(1.0 + (b - a) * 1.5, 0.35, 1.9);
	return (v_lamps * lamp_light + v_other.x * sky_light + v_other.y * brew_light + v_other.z * magic_light) * detail + floor_light;
}

// Right beside a flame the bake runs far past white: with `tame` it bends over instead (the stores).
uniform float tame = 0.0;
vec3 tamed(vec3 l) {
	float m = max(l.r, max(l.g, l.b));
	return l / (1.0 + tame * max(m - 0.8, 0.0));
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
	return normalize(n + (t * r.x + b * r.y) * s * 1.1);
}
