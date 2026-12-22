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
uniform vec3 floor_light = vec3(0.02);      // never quite black
uniform vec3 glow_tint = vec3(1.0);
uniform float glow_level = 2.2;

const float LMAX = 8.0;
const float METAL = 11.0;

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

vec3 baked(vec3 n_soft, vec3 n_fine, vec3 way) {
	float a = dot(n_soft, way);
	float b = dot(n_fine, way);
	float detail = clamp(1.0 + (b - a) * 1.5, 0.35, 1.9);
	return (v_lamps * lamp_light + v_other.x * sky_light + v_other.y * brew_light + v_other.z * magic_light) * detail + floor_light;
}
