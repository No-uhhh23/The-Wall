shader_type spatial;
// The dragon posts of the Duel Ring (tools/duel/post.py): one old trunk carved all over, its relief baked from the
// fine sculpture. look = paint, alpha: eyes and the coals in the throat; turn = which way the surface faces, in the
// post's own axes, one under the other (x, y, z). `fire` (duel_arena.gd): 0 by day, a little at night, 1 in a duel.
render_mode cull_back;
#include "res://art/shaders/include/style_noise.gdshaderinc"
global uniform float night_amount;
global uniform vec2 rain_wet;
uniform sampler2D look : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D turn : filter_linear_mipmap_anisotropic;
instance uniform float fire = 0.0;
instance uniform vec3 dye = vec3(1.0);
varying vec3 v_o;
#include "res://art/shaders/include/duel_light.gdshaderinc"

void vertex() {
	v_o = VERTEX;
	v_shape = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec4 c = texture(look, UV);
	vec2 dx = dFdx(UV) * vec2(1.0, 0.3333), dy = dFdy(UV) * vec2(1.0, 0.3333);
	vec2 at = vec2(UV.x, clamp(UV.y, 0.001, 0.999) / 3.0);
	vec3 n = vec3(textureGrad(turn, at, dx, dy).r, textureGrad(turn, at + vec2(0.0, 0.33333), dx, dy).r, textureGrad(turn, at + vec2(0.0, 0.66667), dx, dy).r) * 2.0 - 1.003;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normalize(n), 0.0)).xyz);
	vec3 col = c.rgb;
	float skin = smoothstep(0.38, 0.58, (c.r - c.b) / max(c.r, 0.004)) * step(dye.r, 0.5);      // the black dragon's side: red lead there is soot and tar here
	col = mix(col * mix(vec3(1.0), dye, step(0.5, dye.r)), dot(c.rgb, vec3(0.5, 0.35, 0.15)) * vec3(0.52, 0.60, 0.74), skin);
	float t = mod(TIME, 1000.0);
	float flick = 0.8 + 0.4 * sn_noise(vec2(t * 7.0, v_o.y * 2.0));
	// lit from its own jaws: what faces the mouth
	vec3 to = vec3(0.86, 3.02, 0.0) - v_o;
	float d2 = dot(to, to);
	float warm = max(dot(normalize(n), normalize(to)) * 0.8 + 0.2, 0.0) / (0.25 + 5.0 * d2) * flick;
	float burn = fire * 0.9 + 0.05 + 0.35 * night_amount;
	EMISSION = mix(vec3(0.16, 0.50, 1.0), vec3(1.0, 0.42, 0.10), step(0.5, dye.r)) * (c.a * (0.25 + 2.6 * fire + 0.9 * night_amount) * flick + col * warm * burn * 0.75);
	col *= mix(1.0, 0.62, rain_wet.x);
	v_gloss = mix(0.22 * smoothstep(0.06, 0.35, c.r), 0.8, rain_wet.x);
	ALBEDO = col;
	ROUGHNESS = mix(0.85, 0.45, rain_wet.x);
	SPECULAR = mix(0.15, 0.5, rain_wet.x);
	}
}
