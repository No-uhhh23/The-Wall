shader_type spatial;
// The Wall: a brew in a bottle. The mesh is the whole inside of the glass;
// everything above `level` (metres up the bottle) is cut away, and the inner
// faces seen through the cut are painted as the liquid's flat top.
render_mode cull_disabled, depth_draw_opaque, shadows_disabled;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec4 color : source_color = vec4(0.9, 0.3, 0.4, 1.0);
uniform float level = 0.1;
uniform float tall = 0.2;
uniform float glow : hint_range(0.0, 2.0) = 0.35;
uniform float cloud : hint_range(0.0, 1.0) = 0.0;     // a poor brew is murky
uniform float stars : hint_range(0.0, 1.0) = 0.0;     // a masterwork has a sky in it
uniform float slosh = 0.0;

varying vec3 v_at;

void vertex() {
	v_at = VERTEX;
}

void fragment() {
	float t = mod(TIME, 512.0);
	float tilt = (v_at.x * sin(t * 5.0) + v_at.z * cos(t * 4.2)) * slosh;
	float top = level + tilt + 0.0006 * sin(v_at.x * 160.0 + t * 3.0) * slosh * 8.0;
	if (v_at.y > top) {
		discard;
	}
	float deep = clamp((top - v_at.y) / max(tall, 0.01), 0.0, 1.0);
	vec3 c = pow(color.rgb, vec3(1.3));
	// slow curls of darker and brighter brew
	vec3 q = v_at * 26.0 + vec3(0.0, -t * 0.22, 0.0);
	float n = sn_triplanar(q + vec3(sin(q.y + t * 0.3), 0.0, cos(q.y * 1.2)) * 0.5, normalize(vec3(0.6, 0.5, 0.62)));
	vec3 body = mix(c * 1.25 + 0.05, c * 0.52, deep) * (0.82 + 0.4 * n);
	body = mix(body, vec3(dot(body, vec3(0.34))) * vec3(0.95, 0.93, 0.85) + 0.05, cloud * (0.35 + 0.45 * n));
	vec3 face = mix(c, vec3(1.0), 0.42);
	float f = 1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	vec3 lit = FRONT_FACING ? body + c * pow(f, 2.5) * 0.5 : face;
	// light gathered by the round glass, low on the side away from the window
	float pool = FRONT_FACING ? smoothstep(0.62, 1.0, dot(NORMAL, normalize(vec3(0.42, -0.48, 0.70)))) : 0.0;
	lit += (c * 0.75 + 0.08) * pool * (1.0 - cloud);
	float spark = 0.0;
	if (stars > 0.0) {
		vec3 g = v_at * 240.0;
		g.y -= t * 0.5;
		vec3 cell = floor(g);
		float h = fract(sin(dot(cell, vec3(12.9898, 78.233, 37.719))) * 43758.5453);
		float d = length(fract(g) - 0.5);
		spark = step(0.955, h) * smoothstep(0.42, 0.0, d) * (0.5 + 0.5 * sin(t * 3.0 + h * 90.0)) * stars;
	}
	ALBEDO = lit * 0.5;
	EMISSION = lit * (0.14 + glow * 0.62) + vec3(1.0, 0.96, 0.85) * spark * 2.6;
	ROUGHNESS = 0.4;
	SPECULAR = 0.2;
}
