shader_type spatial;
// Old boards, poles and ropes of the fen (scripts/beyond/gate_sights.gd `_boards`): boxes, each with its own grain, wet moss in the cracks.
#include "res://art/shaders/include/style_noise.gdshaderinc"
#include "res://art/shaders/include/first_pass.gdshaderinc"

uniform vec3 wood : source_color = vec3(0.36, 0.28, 0.21);
uniform vec3 moss : source_color = vec3(0.22, 0.27, 0.11);

varying vec3 v_at;       // metres in the board, its long side first
varying flat float v_seed;

void vertex() {
	vec3 size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	vec3 q = VERTEX * size;
	v_at = size.y > size.x ? q.yxz : q;
	v_seed = fract(MODEL_MATRIX[3].x * 0.713 + MODEL_MATRIX[3].z * 0.371) * 37.0;
}

void fragment() {
	if (FIRST_PASS) {
		ROUGHNESS = 1.0;
	} else {
		vec2 along = vec2(v_at.x, v_at.z + v_at.y) + v_seed;
		float bend = sn_noise(along * vec2(0.9, 3.0)) * 0.10;
		float grain = sn_noise(vec2(along.x * 1.3, (along.y + bend) * 34.0)) * 0.6 + sn_noise(vec2(along.x * 3.1, (along.y + bend) * 78.0)) * 0.4;
		float crack = smoothstep(0.30, 0.16, sn_noise(vec2(along.x * 0.8 + 9.0, (along.y + bend) * 17.0)));
		float age = sn_noise(along * vec2(1.1, 2.2) + 5.0);
		float end_ = smoothstep(0.0, 1.0, UV.x);
		vec3 c = wood * (0.45 + 0.85 * grain) * COLOR.rgb * COLOR.rgb;
		c = mix(c, c * vec3(0.72, 0.80, 0.86) * 1.35, smoothstep(0.45, 0.70, age));      // silver where the sun has been at it
		c *= 1.0 - 0.75 * crack;
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		float green = smoothstep(0.50, 0.70, sn_noise(along * vec2(2.3, 4.0) + 21.0) * 0.7 + sn_noise(along * 13.0) * 0.3) * smoothstep(0.0, 0.7, up);
		c = mix(c, moss * (0.5 + 0.8 * grain), green * 0.8);
		ALBEDO = c;
		ROUGHNESS = mix(0.62, 0.95, green);
		SPECULAR = 0.35;
	}
}
