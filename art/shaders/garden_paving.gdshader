shader_type spatial;
// The pebble floor round Lily's fountain (tools/garden/paving.py). The stones' shape is
// in normal_tex (normals in the model's space); mask_tex: r = openness, g = which stone
// (0 marble ring, .05 white, .28 honey, .55 slate, .75 blue, .95 rose, .42 the bed
// between them), b = each pebble's own number.
render_mode world_vertex_coords;

#include "res://art/shaders/include/style_noise.gdshaderinc"

uniform sampler2D normal_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D mask_tex : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 centre = vec3(0.0);
uniform float glow = 0.0;

varying vec3 v_world;
varying float v_shine;

void vertex() {
	v_world = VERTEX;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 m = texture(mask_tex, UV).rgb;
	vec3 wn = normalize(MODEL_NORMAL_MATRIX * (texture(normal_tex, UV).xyz * 2.0 - 1.0));
	vec3 p = v_world;
	float broad = sn_fbm(p.xz * 0.9 + 3.0);
	float grain = sn_noise(p.xz * 140.0);
	float mid = sn_noise(p.xz * 26.0 + 9.0);
	float ring = 1.0 - smoothstep(0.012, 0.030, m.g);
	// pebbles: every one its own shade, banded and speckled like river stones
	vec3 white = vec3(0.70, 0.68, 0.62);
	vec3 honey = vec3(0.56, 0.38, 0.19);
	vec3 bed = vec3(0.23, 0.20, 0.15);
	vec3 slate = vec3(0.135, 0.150, 0.165);
	vec3 blue = vec3(0.22, 0.30, 0.36);
	vec3 rose = vec3(0.52, 0.27, 0.21);
	vec3 c = white;
	c = mix(c, honey, smoothstep(0.14, 0.18, m.g));
	c = mix(c, bed, smoothstep(0.34, 0.37, m.g));
	c = mix(c, slate, smoothstep(0.47, 0.50, m.g));
	c = mix(c, blue, smoothstep(0.63, 0.67, m.g));
	c = mix(c, rose, smoothstep(0.83, 0.87, m.g));
	float is_bed = smoothstep(0.34, 0.37, m.g) * (1.0 - smoothstep(0.47, 0.50, m.g));
	float lot = fract(m.b * 7.0 + floor(p.x * 0.7) * 0.31 + floor(p.z * 0.7) * 0.17);
	c *= mix(0.68 + 0.62 * lot, 1.0, is_bed);
	c = mix(c, c.gbr, (m.b - 0.5) * 0.14);
	float band = smoothstep(0.42, 0.5, sn_noise(vec2(dot(p.xz, vec2(cos(lot * 9.0), sin(lot * 9.0))) * 95.0, lot * 50.0)));
	c = mix(c, mix(c, vec3(0.62, 0.60, 0.55), 0.35), band * step(0.62, lot) * (1.0 - is_bed));
	c *= 0.90 + 0.20 * grain;
	// the rings: the fountain's marble, walked on
	vec2 bend = vec2(sn_noise(p.xz * 1.7 + 3.0), sn_noise(p.xz * 1.7 + 17.0)) - 0.5;
	float a = sn_noise((p.xz + bend * 0.6) * 2.0 + 7.0);
	vec3 marble = mix(vec3(0.63, 0.60, 0.54), vec3(0.41, 0.41, 0.42), (1.0 - smoothstep(0.0, 0.17, abs(a - 0.5))) * 0.55);
	marble = mix(marble, vec3(0.22, 0.21, 0.22), (1.0 - smoothstep(0.0, 0.014, abs(a - 0.5))) * 0.35);
	marble *= 0.86 + 0.22 * mid;
	c = mix(c, marble, ring);
	// earth and moss in the joints, more in some places than others; drops from the fountain near it
	float open = m.r;
	float dirt = 1.0 - smoothstep(0.25, 0.75, open);
	c = mix(c, c * vec3(0.42, 0.36, 0.28), dirt * 0.8);
	float moss = smoothstep(0.50, 0.72, broad + (1.0 - open) * 0.34 - 0.10 + (mid - 0.5) * 0.25);
	c = mix(c, vec3(0.085, 0.120, 0.030) * (0.7 + 0.8 * grain), moss * smoothstep(0.92, 0.55, open) * 0.85);
	float r = length(p.xz - centre.xz);
	float wet = smoothstep(3.75, 2.95, r + (broad - 0.5) * 0.9 + (mid - 0.5) * 0.2);
	c *= mix(1.0, 0.62, wet);
	ALBEDO = c;
	AO = open;
	AO_LIGHT_AFFECT = 0.55;
	v_shine = mix(0.25, 1.0, wet) * open;
	ROUGHNESS = mix(0.62, 0.22, wet);
	SPECULAR = 0.4;
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	EMISSION = c * vec3(0.30, 0.75, 0.82) * glow * 0.10 * smoothstep(5.0, 2.8, r);
}      // FIRST_PASS
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float ramp = max(smoothstep(-0.05, 0.55, ndl), smoothstep(-0.4, -0.2, ndl) * 0.25);
	float shadow = LIGHT_IS_DIRECTIONAL ? smoothstep(0.25, 0.75, ATTENUATION) : ATTENUATION;
	vec3 lc = LIGHT_COLOR / PI;
	float amount = ramp * shadow;
	DIFFUSE_LIGHT += lc * (vec3(amount) + vec3(0.30, 0.34, 0.50) * 0.22 * (1.0 - amount) * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION));
	vec3 h = normalize(LIGHT + VIEW);
	float s = pow(max(dot(NORMAL, h), 0.0), 60.0);
	SPECULAR_LIGHT += lc * smoothstep(0.3, 0.8, s) * v_shine * 0.7 * amount;
}
