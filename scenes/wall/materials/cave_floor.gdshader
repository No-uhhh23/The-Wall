shader_type spatial;
// The cave floor: broken stone slabs, gravel between them and dark damp
// patches that shine. Mapped straight down in world xz (never stretched) and
// lit by the engine's own smooth light, so it shows no toon banding.
// `fill` is a faint cool light of its own, so the floor reads in the dark.
render_mode cull_back;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec4 stone_color : source_color = vec4(0.46, 0.42, 0.38, 1.0);
uniform vec4 gravel_color : source_color = vec4(0.36, 0.33, 0.3, 1.0);
uniform vec4 damp_color : source_color = vec4(0.16, 0.16, 0.17, 1.0);
uniform float slab_size = 2.6;
uniform vec3 fill = vec3(0.1, 0.11, 0.13);

varying vec3 v_wp;
varying vec3 v_wn;

void vertex() {
	v_wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wn = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

float cell(vec2 p) { return texture(noise_tex, p).a; }

void fragment() {
	vec2 p = v_wp.xz;
	// Slabs: cellular cells, their edges found where the cell value jumps.
	vec2 sp = p / (slab_size * 8.0) + (texture(noise_tex, p / 37.0).rg - 0.5) * 0.004;
	float e = 0.0016;
	float c0 = cell(sp);
	float gx = cell(sp + vec2(e, 0.0)) - cell(sp - vec2(e, 0.0));
	float gz = cell(sp + vec2(0.0, e)) - cell(sp - vec2(0.0, e));
	float edge = smoothstep(0.01, 0.06, abs(gx) + abs(gz));
	// Gravel: two fine scales of noise, only in the gaps and on broken ground.
	float g1 = texture(noise_tex, p / 0.31).g;
	float g2 = texture(noise_tex, p / 0.09 + 3.1).b;
	float grit = g1 * 0.6 + g2 * 0.4;
	float broken = smoothstep(0.4, 0.75, texture(noise_tex, p / 60.0 + 0.4).r);
	float gravel = clamp(edge + broken * 0.45, 0.0, 1.0);
	vec3 slab = stone_color.rgb * (0.88 + 0.24 * c0) * (0.88 + 0.24 * g1);
	vec3 grav = gravel_color.rgb * (0.75 + 0.5 * grit);
	vec3 col = mix(slab, grav, gravel);
	// Damp patches: darker, glossy.
	float damp = smoothstep(0.45, 0.75, texture(noise_tex, p / 90.0 + vec2(0.7, 0.1)).b);
	col = mix(col, damp_color.rgb, damp * 0.5);
	// Grooves between slabs darker still.
	col *= 1.0 - smoothstep(0.03, 0.12, abs(gx) + abs(gz)) * 0.45;
	ALBEDO = col;
	// Bump: slab edges and grit tilt the normal a little.
	vec3 n = normalize(v_wn);
	vec3 grad = vec3(gx * 5.0 + (g2 - 0.5) * 0.25, 0.0, gz * 5.0 + (g1 - 0.5) * 0.25) * (1.0 - damp * 0.6);
	n = normalize(n - (grad - dot(grad, n) * n));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(0.9, 0.22, damp);
	SPECULAR = mix(0.3, 0.7, damp);
	EMISSION = col * fill;
}
