shader_type spatial;
// The Wall: the Nightfold's giant fungi (great_fungus.gd). One skin for the ribbed stem, the leathery cap
// and the gills that carry the light. COLOR.rgb = paint, UV2.x = 0 stem, 1 cap, 2 gills, UV2.y = how near the
// gills are, for their light on the stem. UV = round the stem in turns, height in metres.
render_mode cull_disabled;
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/toon_lighting.gdshaderinc"
uniform vec3 glow : source_color = vec3(0.40, 0.66, 0.56);
uniform float power = 1.0;

varying vec3 v_o;
varying float v_id;

void vertex() {
	v_o = VERTEX;
	v_id = fract(dot(MODEL_MATRIX[3].xz, vec2(0.137, 0.071)));
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	float dist = length(VERTEX);
	float near = 1.0 - smoothstep(18.0, 60.0, dist);
	float breath = 0.9 + 0.1 * sin(TIME * 0.7 + v_id * 40.0);
	vec3 c = COLOR.rgb;
	float n = sn_noise(v_o.xz * 1.7 + v_o.y * 0.6);
	vec3 lit = vec3(0.0);
	if (UV2.x < 0.5) {
		// fibres run up the ribs, with old scars where scales have dropped off
		float fibre = sn_noise(vec2(UV.x * 90.0 + n, UV.y * 0.7));
		float scale = sn_noise(vec2(UV.x * 26.0, UV.y * 6.0));
		c *= 0.62 + 0.75 * mix(0.5, fibre, near) ;
		c = mix(c, c * vec3(0.42, 0.40, 0.44), smoothstep(0.62, 0.74, scale) * 0.45 * near);
		lit = c * glow * (2.2 * UV2.y * UV2.y);
	} else if (UV2.x < 1.5) {
		float spot = sn_noise(v_o.xz * 4.6 + 9.0);
		c *= 0.7 + 0.6 * n;
		c = mix(c, vec3(0.62, 0.60, 0.50), smoothstep(0.72, 0.77, spot) * 0.45);
		// light comes through the thin flesh at the rim
		lit = glow * UV2.y * UV2.y * (0.35 + 0.4 * n);
	} else {
		lit = glow * c * (0.55 + 0.75 * UV2.y) * mix(1.0, 0.75 + 0.5 * n, near);
		c *= 0.35 * glow;
	}
	v_paint = n;
	ALBEDO = c;
	EMISSION = lit * power * breath;
	ROUGHNESS = 0.75;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
