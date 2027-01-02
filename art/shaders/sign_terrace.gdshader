shader_type spatial;
// The landing at the head of the stair (tools/sculpt/weeper.py `ring_terrace`): worn flags with crisp broken edges,
// a carved ring of signs with a little light still standing in it, and rain in the hollows. The fine relief is
// computed here, so it stays sharp at one's feet; the mesh only tilts and sinks the flags.
#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.55, 0.80, 1.0);
uniform float strength = 1.3;
uniform vec4 she = vec4(0.0);      // the Weeper, whom the rain mirrors: where she stands, and her size
uniform sampler2DArray rock_paint : source_color, filter_linear_mipmap_anisotropic, repeat_enable;      // the photo scans every giant wears (monument.gdshader)
uniform sampler2DArray rock_relief : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying vec3 here;

void vertex() {
	at = VERTEX;
	here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

#include "res://art/shaders/include/sign_flags.gdshaderinc"
#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec2 p = vec2(at.x, -at.z);      // as in the sculpt: forward positive
	vec2 f = flags(p);
	float cut = carving(p);
	float h = height(p);
	const float STEP = 0.006;
	vec2 slope = vec2(height(p + vec2(STEP, 0.0)) - h, height(p + vec2(0.0, STEP)) - h) / STEP;
	float cloud = sn_fbm(p * 0.9);
	float fine = sn_fbm(p * 6.0 + 2.2 * vec2(sn_fbm(p * 2.0), sn_fbm(p * 2.0 + 7.0)));
	vec3 stone = mix(vec3(0.125, 0.125, 0.155), vec3(0.22, 0.21, 0.245), f.y * 0.65 + cloud * 0.35) * (0.70 + 0.44 * fine) * (0.80 + 0.40 * sn_noise(p * 47.0)) * (0.88 + 0.24 * sn_noise(p * 110.0));
	vec2 lies = p / 2.6 + vec2(f.y * 3.7, f.y * 1.9);      // each flag cut from its own piece
	vec2 lx = dFdx(p) / 2.6;
	vec2 ly = dFdy(p) / 2.6;
	vec3 scan = clamp(textureGrad(rock_paint, vec3(lies, 0.0), lx, ly).rgb / vec3(0.137, 0.107, 0.088), vec3(0.2), vec3(2.2));
	vec3 chips = textureGrad(rock_paint, vec3(lies * 2.7, 1.0), lx * 2.7, ly * 2.7).rgb / vec3(0.227, 0.199, 0.181);
	scan = mix(vec3(dot(scan, vec3(0.33))), scan, 0.4);      // (one stone: no rust and soot side by side)
	stone *= 1.12 * mix(vec3(1.0), scan, 0.38) * mix(vec3(1.0), chips, 0.45);
	vec2 rough_ = (textureGrad(rock_relief, vec3(lies, 0.0), lx, ly).xy - 0.5) * vec2(2.0, -2.0) + 0.6 * (textureGrad(rock_relief, vec3(lies * 2.7, 1.0), lx * 2.7, ly * 2.7).xy - 0.5) * vec2(2.0, -2.0);
	vec3 close_ = textureGrad(rock_paint, vec3(lies * 6.3, 1.0), lx * 6.3, ly * 6.3).rgb / vec3(0.227, 0.199, 0.181);
	stone *= mix(vec3(1.0), close_, 0.75);      // grain a hand wide, for the flags at one's feet
	stone *= 0.30 + 0.70 * smoothstep(-0.010, 0.045, h);      // dark in every cut and joint
	stone = mix(stone, vec3(0.36, 0.38, 0.38), smoothstep(0.60, 0.70, sn_fbm(p * 3.1 + 9.0) + (sn_noise(p * 17.0) - 0.5) * 0.18) * 0.38);      // lichen
	stone = mix(stone, mix(vec3(0.045, 0.06, 0.05), vec3(0.11, 0.14, 0.085), fine), smoothstep(0.07, 0.0, f.x + (fine - 0.5) * 0.06) * 0.85);      // moss in the joints
	float cushion = smoothstep(0.52, 0.66, sn_fbm(p * 1.4 + 31.0) + 0.22 * smoothstep(0.34, 0.0, f.x) + (fine - 0.5) * 0.30);      // and it has crept from there over the flags, thick and green
	float tuft = sn_noise(p * 38.0) * 0.6 + sn_noise(p * 90.0) * 0.4;
	stone = mix(stone, mix(vec3(0.040, 0.060, 0.022), vec3(0.19, 0.22, 0.075), tuft) * (0.7 + 0.6 * cloud), cushion * 0.88 * (1.0 - cut));
	float pool = rain(p, h, f.y);
	float wet = smoothstep(0.515, 0.600, pool + (fine - 0.5) * 0.06);      // rain stands in the hollows, a finger deep
	stone *= mix(1.0, 0.50, smoothstep(0.40, 0.535, pool + (fine - 0.5) * 0.10));      // with a broad damp edge
	float broken = mix(0.16, 1.0, smoothstep(0.42, 0.95, sn_noise(p * 1.3 + 4.0) + 0.35 * sn_noise(p * 5.0)));      // it has not all stayed lit
	float pulse = 0.75 + 0.25 * sin(TIME * 0.8 - length(p) * 1.4);
	// The flags show through it, browner where it is deeper.
	ALBEDO = mix(stone, vec3(0.040, 0.040, 0.038), wet * mix(0.10, 0.50, smoothstep(0.56, 0.74, pool)));
	ROUGHNESS = mix(mix(0.95, 0.62, smoothstep(0.40, 0.535, pool)), 0.30, smoothstep(0.70, 1.0, wet));
	SPECULAR = mix(0.04, 0.20, smoothstep(0.70, 1.0, wet));      // (glossy sooner, its damp edge caught the lamp as a gold wire)
	EMISSION = colour * (cut * cut + 0.10 * smoothstep(1.4, 0.0, abs(length(p - vec2(-1.44, 2.20)) - 1.78))) * broken * pulse * strength * step(-0.45, at.y);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	if (she.w > 0.0 && wet > 0.01) {
		vec3 view = normalize(here - CAMERA_POSITION_WORLD);
		vec3 back = reflect(view, normalize(vec3(0.010 * sin(p.y * 6.0 + TIME) + 0.006 * sin(p.x * 13.0), 1.0, 0.010 * sin(p.x * 5.0 - TIME * 1.3))));
		vec2 to = she.xz - here.xz;
		vec2 dir = normalize(to);
		float t = length(to) / max(dot(back.xz, dir), 0.05);
		vec3 hit = here + back * t;
		float x = dot(hit.xz - she.xz, vec2(-dir.y, dir.x)) / she.w;
		float y = (hit.y - she.y) / she.w;
		x += (sn_noise(vec2(p.x * 1.6 + p.y * 1.1, p.y * 13.0 - TIME * 0.35)) - 0.5) * 0.08 + (sn_noise(vec2(p.x * 3.0, p.y * 37.0 + TIME * 0.5)) - 0.5) * 0.04;      // the ripples pull it apart in level strips
		float strips = mix(0.78, 1.0, smoothstep(0.20, 0.72, sn_noise(vec2(p.x * 1.3 + 8.0, p.y * 19.0 - TIME * 0.3))));
		float pour = exp(-x * x / 0.009) * (0.55 + 0.6 * sn_noise(vec2(x * 40.0, y * 5.0 - TIME * 0.6))) * smoothstep(1.06, 0.98, y) * step(0.0, y) * strips;
		float fresnel = 0.08 + 0.92 * pow(1.0 - max(dot(-view, vec3(0.0, 1.0, 0.0)), 0.0), 3.0);
		EMISSION += (colour * pour * 1.5) * fresnel * wet * smoothstep(0.15, 0.6, wet) * 0.55;
	}
	vec3 lean = vec3(-slope.x, 0.0, slope.y) * 0.9 + vec3(rough_.x, 0.0, -rough_.y) * 0.30 * (1.0 - wet);
	float level = step(0.6, dot(NORMAL, up));
	vec3 flat_ = normalize(mix(NORMAL, up, 0.55 * level) + (VIEW_MATRIX * MODEL_MATRIX * vec4(lean, 0.0)).xyz * level);
	vec3 rippled = up + 0.012 * (VIEW_MATRIX * vec4(sin(p.x * 7.0 + p.y * 3.0 + TIME), 0.0, sin(p.y * 8.0 - TIME * 1.2), 0.0)).xyz;
	NORMAL = normalize(mix(flat_, rippled, wet * level));
}      // FIRST_PASS
}
