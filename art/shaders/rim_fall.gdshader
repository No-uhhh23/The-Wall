shader_type spatial;
// A river going over the rim of the world (BeyondRimLand): UV.y 0 on the lake,
// 1 deep in the cloud. Strands run down it and it frays into spray as it falls.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 foam : source_color = vec3(0.90, 0.96, 1.0);
uniform vec3 deep : source_color = vec3(0.42, 0.62, 0.72);
uniform float shift = 0.0;
uniform float body = 0.9;

void fragment() {
	float down = UV.y * UV.y * 330.0;            // metres fallen, near enough
	float run = sqrt(max(down, 0.0)) * 0.9 - TIME * 1.15;
	float a = texture(noise_tex, vec2(UV.x * 1.9 + shift, run * 0.045)).r;
	float b = texture(noise_tex, vec2(UV.x * 5.3 - shift, run * 0.11 + shift)).g;
	float strand = a * 0.55 + b * 0.45;
	float over = smoothstep(0.12, 0.26, UV.y);   // past the lip
	float sides = smoothstep(0.0, 0.14, UV.x + (a - 0.5) * 0.16) * smoothstep(1.0, 0.86, UV.x + (b - 0.5) * 0.16);
	float fray = mix(0.10, 0.60, smoothstep(0.25, 1.0, UV.y));
	ALBEDO = mix(deep, foam, clamp(smoothstep(0.36, 0.62, strand) + UV.y * 0.5, 0.0, 1.0) * mix(0.55, 1.0, over));
	ALPHA = smoothstep(0.0, 0.12, UV.y) * sides * smoothstep(fray - 0.14, fray + 0.16, strand) * smoothstep(1.0, 0.72, UV.y) * body;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.6;
}
