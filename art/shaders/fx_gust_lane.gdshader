shader_type spatial;
// The ground before a gust: where it will run, and which way. Swept strokes of
// light race along the lane like breath over dust, denser and faster until the
// wind is there. The mesh (SpellArt.lane) lies on the land; UV.x -1 to 1 across,
// UV.y metres along the way it blows.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "res://art/shaders/include/fx_common.gdshaderinc"
uniform vec4 tint : source_color = vec4(1.0, 0.72, 0.25, 1.0);
uniform float long_ = 24.0;
uniform float half_ = 2.0;
uniform float near = 0.0;        // 0 just announced, 1 the wind is here
uniform float fade = 1.0;
uniform float run = 0.0;         // metres the strokes have travelled

void fragment() {
	float u = UV.x;
	float s = UV.y;
	float side = abs(u);
	// great swept arrowheads: sharp in front, trailing off behind, raked into hairs
	float hair = sn_noise(vec2(u * half_ * 9.0, s * 0.35 - run * 0.35));
	float strand = sn_noise(vec2(u * half_ * 3.2 + 11.0, s * 0.18 - run * 0.18));
	float q = fract((s + side * half_ * 2.1 - run) / 4.8 + (hair - 0.5) * 0.05);
	float head = smoothstep(0.0, 0.42 + 0.3 * strand, q) * (1.0 - smoothstep(0.93, 0.97, q));
	head = pow(head, 4.5) * (0.25 + 0.75 * smoothstep(0.30, 0.60, hair)) * (1.0 - smoothstep(0.60, 0.86, side));
	// loose threads that run ahead of them
	float lane = floor((u + 1.0) * half_ * 3.0);
	float h = sn_hash(vec2(lane, 3.0));
	float along = fract((s - run * (1.25 + 0.6 * h)) / (5.0 + 4.0 * h) + h * 7.0);
	float mid = abs(fract((u + 1.0) * half_ * 3.0) - 0.5) * 2.0;
	float thread = smoothstep(0.35, 0.96, along) * (1.0 - smoothstep(0.97, 1.0, along)) * (1.0 - smoothstep(0.10, 0.34, mid)) * step(0.45, h) * (1.0 - smoothstep(0.85, 0.95, side));
	float rim = smoothstep(0.93, 0.955, side) * (1.0 - smoothstep(0.975, 1.0, side));
	float ink = smoothstep(0.86, 0.94, side) * (1.0 - rim) * (1.0 - smoothstep(0.985, 1.0, side));
	float ends = smoothstep(0.0, 3.5, s) * (1.0 - smoothstep(long_ - 5.0, long_, s));
	float power = (0.45 + 0.55 * near) * ends * fade;
	float light = clamp(head * 0.95 + thread * 0.6 + rim * 0.9, 0.0, 1.0) * power;
	float a = clamp(light * 0.9 + (0.16 + 0.10 * near + ink * 0.35) * ends * fade, 0.0, 0.95);
	vec3 hot = mix(tint.rgb, vec3(1.0, 0.95, 0.82), 0.10 + 0.50 * near * head);
	ALBEDO = hot * light * mix(1.0, 1.35, near) + tint.rgb * 0.05 * ends * fade;
	ALPHA = a;
}
