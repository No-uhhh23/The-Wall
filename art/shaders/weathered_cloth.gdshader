shader_type spatial;
// The Wall: canvas and banners that have hung outdoors for years (BeyondMats
// "old_<cloth>"): coarse weave, sewn lengths with a proud seam, sun-bleached
// high places, rain runs and mildew low down, light glowing through from behind.
render_mode cull_disabled, diffuse_burley, specular_disabled;

uniform vec3 dye : source_color = vec3(0.5, 0.1, 0.08);
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
varying vec3 v_p;
varying vec3 v_n;

void vertex() {
	v_p = VERTEX;
	v_n = NORMAL;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 a = abs(v_n);
	// across the cloth and down it, whichever way it hangs
	vec2 q = a.x > a.z ? vec2(v_p.z, v_p.y) : vec2(v_p.x, v_p.y);
	if (a.y > 0.92) {
		q = v_p.xz;
	}
	vec4 big = texture(noise_tex, q * 0.17);
	vec4 mid = texture(noise_tex, q * vec2(0.9, 0.35) + big.rg * 0.2);
	float runs = texture(noise_tex, vec2(q.x * 0.7, q.y * 0.06)).b;
	float weave = sin(q.x * 900.0) * sin(q.y * 900.0);
	weave *= 1.0 - smoothstep(0.0008, 0.0025, fwidth(q.x) + fwidth(q.y));
	float along = abs(fract(q.x / 0.86 + big.g * 0.06) - 0.5) * 0.86;
	float seam = 1.0 - smoothstep(0.006, 0.014 + fwidth(q.x), along);
	float grey = dot(dye, vec3(0.3, 0.5, 0.2));
	vec3 c = mix(dye, vec3(grey), 0.22) * 0.72;
	c = mix(c, mix(c, vec3(0.52, 0.45, 0.36), 0.42), smoothstep(0.45, 0.75, big.r * 0.6 + mid.g * 0.4));       // bleached
	c *= 1.0 - 0.24 * smoothstep(0.48, 0.80, runs) * (0.4 + big.b);      // rain
	c *= 0.86 + 0.28 * mid.r;
	c *= 1.0 + weave * 0.14;
	c *= 1.0 - seam * 0.38;
	ALBEDO = c;
	BACKLIGHT = c * 0.55;
	ROUGHNESS = 1.0;
	vec3 n = normalize(NORMAL);
	NORMAL = normalize(n + vec3((mid.r - 0.5) * 0.35, (mid.b - 0.5) * 0.25, 0.0));
}      // FIRST_PASS
}
