shader_type spatial;
// An eye of the toad in Mirefen (gate_sights.gd `_wake`). A real toad's: a deep wet ball in its socket, the iris old gold
// all run through with black, the pupil a slot lying on its side. It turns to whoever is there, and when it blinks the
// lid comes up from below, as a toad's does. The ball looks along -z.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec2 look = vec2(0.0);                         // where to: right, up (sine of the angle)
uniform float shut : hint_range(0.0, 1.0) = 0.0;
uniform float wide : hint_range(0.0, 1.0) = 0.4;       // how far the pupil has opened

varying vec3 v_d;

void vertex() {
	v_d = normalize(VERTEX);
	float lid = smoothstep(-0.02, 0.05, mix(-0.95, 1.05, shut) - v_d.y);
	VERTEX += v_d * length(VERTEX) * 0.035 * lid;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 d = normalize(v_d);
	// Turned with it: the front of the ball in the iris's own plane.
	vec3 f = normalize(vec3(look, -sqrt(max(1.0 - dot(look, look), 0.1))));
	vec3 rx = normalize(cross(vec3(0.0, 1.0, 0.0), f)) * -1.0;
	vec3 ry = cross(rx, f) * -1.0;
	ry = ry.y < 0.0 ? -ry : ry;
	vec2 e = vec2(dot(d, rx), dot(d, ry));
	float ahead = dot(d, f);
	float r = length(e);
	float a = atan(e.y, e.x);
	// The slot: flat, its ends round, its lower edge a little dented as a toad's is.
	vec2 slot = vec2(mix(0.40, 0.50, wide), mix(0.10, 0.34, wide));
	vec2 k = e / slot;
	k.y += 0.16 * exp(-k.x * k.x * 9.0) * step(k.y, 0.0);
	float hole = pow(pow(abs(k.x), 2.5) + pow(abs(k.y), 2.5), 0.4);
	float pupil = smoothstep(1.05, 0.97, hole);
	float iris = smoothstep(0.90, 0.80, r) * step(0.0, ahead);
	// Gold, in threads that run outward, and black that runs between them like cracks in a glaze.
	float warp = sn_noise(e * 5.0 + 3.0);
	float threads = sn_noise(vec2(a * 9.0 + warp * 2.0, r * 6.0)) * 0.55 + sn_noise(vec2(a * 27.0, r * 13.0 + warp * 3.0)) * 0.45;
	float crack_a = abs(sn_noise(e * 11.0 + warp * 1.5) - 0.5);
	float crack_b = abs(sn_noise(e * 23.0 + 9.0 + warp * 2.0) - 0.5);
	float black = smoothstep(0.17, 0.02, min(crack_a, crack_b * 1.6)) * smoothstep(1.05, 1.5, hole);
	vec3 gold = mix(vec3(0.20, 0.060, 0.010), vec3(0.86, 0.45, 0.075), smoothstep(0.25, 0.75, threads));
	gold = mix(gold, vec3(0.95, 0.72, 0.28), smoothstep(0.55, 0.85, threads) * 0.5);
	gold *= mix(1.0, 0.45, smoothstep(0.45, 0.88, r));
	gold *= 1.0 - 0.80 * black;
	gold = mix(gold, vec3(1.0, 0.72, 0.26), smoothstep(1.24, 1.12, hole) * smoothstep(0.98, 1.06, hole) * 0.9);      // a bright rim about the slot
	vec3 c = mix(vec3(0.030, 0.020, 0.012), gold, iris) * (1.0 - pupil);
	float over = smoothstep(0.45, 0.98, d.y) * 0.60;      // the brow's shade
	c *= 1.0 - over;

	float lid = smoothstep(-0.01, 0.03, mix(-0.95, 1.05, shut) - d.y - 0.05 * d.x * d.x);
	float folds = sn_noise(vec2(d.x * 4.0, d.y * 26.0 + sn_noise(d.xy * 5.0) * 3.0));
	vec3 hide = mix(vec3(0.060, 0.050, 0.022), vec3(0.185, 0.150, 0.070), folds) * mix(0.6, 1.0, sn_noise(d.xy * 40.0));
	hide = mix(hide, vec3(0.42, 0.33, 0.16), smoothstep(0.07, 0.01, abs(mix(-0.95, 1.05, shut) - d.y - 0.03)) * step(0.02, shut));      // the edge of the lid is pale

	ALBEDO = mix(c * 0.65, hide, lid);
	EMISSION = gold * iris * (1.0 - pupil) * (1.0 - over) * (1.0 - lid) * 0.60;      // enough of its own to be seen by night
	ROUGHNESS = mix(0.05, 0.42, lid);
	SPECULAR = mix(0.75, 0.5, lid);
	CLEARCOAT = 1.0 - lid;
	CLEARCOAT_ROUGHNESS = 0.03;
}      // FIRST_PASS
}
