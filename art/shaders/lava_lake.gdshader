shader_type spatial;
// The crater lake of the Cinder Horn: dark crust adrift on molten rock.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 hot : source_color = vec3(1.0, 0.72, 0.22);
uniform vec3 warm : source_color = vec3(0.95, 0.22, 0.03);
uniform vec3 crust : source_color = vec3(0.09, 0.05, 0.05);

varying vec3 v_p;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Plates of crust, a dozen metres across, drift apart; the seams glow.
	vec2 p = v_p.xz / 21.0 + vec2(TIME * 0.010, -TIME * 0.007);
	p += (texture(noise_tex, v_p.xz / 90.0 + TIME * 0.002).rg - 0.5) * 1.6;
	vec2 cell = floor(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 r = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
			float d = length(c + 0.5 + 0.36 * sin(TIME * 0.12 + r * 6.283) - p);
			if (d < a) {
				b = a;
				a = d;
				id = r.x;
			} else if (d < b) {
				b = d;
			}
		}
	}
	float grain = texture(noise_tex, v_p.xz / 19.0 + id).r;
	float open_pool = smoothstep(0.55, 0.72, texture(noise_tex, v_p.xz / 240.0 - TIME * 0.0015).g);
	float seam = 1.0 - smoothstep(0.03, 0.20 + open_pool * 0.35, b - a + (grain - 0.5) * 0.12);
	float heat = clamp(seam + open_pool * 0.35, 0.0, 1.0) * (0.88 + 0.12 * sin(TIME * 0.8 + id * 20.0));
	// Along the shore the crust has set, broken only by a few thin cracks.
	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 floor_at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float down = max(dot(VERTEX - floor_at.xyz / floor_at.w, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0);
	float shore = smoothstep(1.0, 9.0, down + (grain - 0.5) * 7.0);
	heat *= mix(0.12, 1.0, shore);
	vec3 glow = mix(warm, hot, smoothstep(0.35, 1.0, heat)) * (0.6 + 1.6 * heat);
	ALBEDO = mix(crust * (0.6 + 0.8 * grain) + warm * 0.16, glow, smoothstep(0.08, 0.6, heat));
}
