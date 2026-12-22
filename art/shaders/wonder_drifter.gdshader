shader_type spatial;
// The Night Drifter (scripts/wonders/kinds/night_drifter.gd): dark skin, soft
// lights under it that run from nose to tail. One unit = half its span.
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform float beat = 0.0;        // wing phase, radians
uniform float glow = 1.0;
uniform float fade : hint_range(0.0, 1.0) = 1.0;
varying vec3 v_p;

void vertex() {
	v_p = VERTEX;
	float x = abs(VERTEX.x);
	float w = pow(x, 1.6);
	VERTEX.y += sin(beat - x * 2.1 - VERTEX.z * 0.7) * 0.30 * w;
	VERTEX.x *= 1.0 - 0.10 * w * (0.5 + 0.5 * sin(beat));
	float tail = max(VERTEX.z - 0.25, 0.0);
	VERTEX.y += sin(beat * 0.5 - tail * 5.0) * 0.10 * tail;
	VERTEX.x += sin(beat * 0.37 - tail * 4.0) * 0.16 * tail;
}

void fragment() {
	vec2 p = vec2(abs(v_p.x), v_p.z);
	float n = sn_noise(v_p.xz * 5.0);
	float belly = smoothstep(0.03, -0.03, v_p.y + 0.10 * pow(p.x, 2.2));
	vec3 c = mix(vec3(0.035, 0.060, 0.105), vec3(0.10, 0.15, 0.21), belly * (0.5 + n * 0.5));
	// Rows of lights along the ribs, each its own size, a slow wave through them.
	vec2 cell = vec2(p.x * 13.0, (p.y + p.x * 0.45) * 13.0);
	vec2 id = floor(cell);
	vec2 f = fract(cell) - 0.5 - (vec2(sn_noise(id * 3.1), sn_noise(id * 5.7 + 9.0)) - 0.5) * 0.7;
	float size = 0.07 + 0.17 * sn_noise(id * 2.3 + 4.0);
	float spot = 1.0 - smoothstep(size * 0.5, size, length(f));
	spot *= step(0.52, sn_noise(id * 1.7 + 20.0));
	float halo = (1.0 - smoothstep(0.0, 0.5, length(f))) * step(0.52, sn_noise(id * 1.7 + 20.0));
	float rim = smoothstep(0.55, 0.95, p.x) * 0.25;
	float wave = 0.35 + 0.65 * pow(0.5 + 0.5 * sin(p.y * 4.0 - TIME * 0.9 + n), 2.0);
	vec3 hue = mix(vec3(0.15, 0.75, 0.80), vec3(0.45, 0.35, 0.95), smoothstep(0.2, 0.8, p.x + n * 0.3));
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = c;
	ROUGHNESS = 0.45;
	EMISSION = hue * (spot * 1.7 + halo * 0.13 + rim * 0.3 + edge * 0.10) * wave * glow * mix(0.55, 1.0, belly);
	if (fade < 0.999) {
		ALPHA_SCISSOR_THRESHOLD = 0.5;
		ALPHA = step(fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))), fade);
	}
}
