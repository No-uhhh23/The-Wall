shader_type canvas_item;
// Colour-blind correction (daltonize) over the whole screen.
// mode 1 protanopia, 2 deuteranopia, 3 tritanopia. strength 0..1.
// Shifts the colours a person can't tell apart into ones they can, so red
// health, green safe markers and gold loot stay distinct.

uniform int mode = 0;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;

vec3 simulate(vec3 c, int m) {
	// LMS simulation matrices (Vienot / Brettel style, sRGB-linearish).
	mat3 rgb2lms = mat3(vec3(17.8824, 3.45565, 0.0299566), vec3(43.5161, 27.1554, 0.184309), vec3(4.11935, 3.86714, 1.46709));
	mat3 lms2rgb = mat3(vec3(0.0809444479, -0.0102485335, -0.000365296938), vec3(-0.130504409, 0.0540193266, -0.00412161469), vec3(0.116721066, -0.113614708, 0.693511405));
	vec3 lms = rgb2lms * c;
	if (m == 1) {
		lms = vec3(2.02344 * lms.y - 2.52581 * lms.z, lms.y, lms.z);
	} else if (m == 2) {
		lms = vec3(lms.x, 0.494207 * lms.x + 1.24827 * lms.z, lms.z);
	} else {
		lms = vec3(lms.x, lms.y, -0.395913 * lms.x + 0.801109 * lms.y);
	}
	return lms2rgb * lms;
}

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	if (mode > 0) {
		vec3 sim = simulate(c, mode);
		vec3 err = c - sim;
		vec3 shift = vec3(0.0, err.r * 0.7 + err.g, err.r * 0.7 + err.b);
		if (mode == 3) {
			shift = vec3(err.b * 0.7 + err.r, err.b * 0.7 + err.g, 0.0);
		}
		c = clamp(c + shift * strength, 0.0, 1.0);
	}
	COLOR = vec4(c, 1.0);
}
