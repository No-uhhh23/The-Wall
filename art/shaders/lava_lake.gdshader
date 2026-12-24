shader_type spatial;
// The crater lake of the Cinder Horn: great rafts of dark crust adrift, broken into plates; melt wells
// up at two places and along the shore, where the crust is always being torn.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_linear;
uniform vec3 hot : source_color = vec3(1.0, 0.70, 0.22);
uniform vec3 warm : source_color = vec3(0.98, 0.20, 0.02);
uniform vec3 crust : source_color = vec3(0.15, 0.10, 0.095);

varying vec3 v_p;
varying vec3 v_mid;

void vertex() {
	v_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_mid = MODEL_MATRIX[3].xyz;
}

// x: how far to the nearest seam between plates, y: a number for the plate, zw: its middle.
vec4 plates(vec2 p) {
	vec2 cell = floor(p);
	float a = 9.0;
	float b = 9.0;
	float id = 0.0;
	vec2 at = vec2(0.0);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 c = cell + vec2(float(i), float(j));
			vec2 r = fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
			vec2 m = c + 0.5 + 0.42 * sin(TIME * 0.05 + r * 6.283);
			float d = length(m - p);
			if (d < a) {
				b = a;
				a = d;
				id = r.x;
				at = m;
			} else if (d < b) {
				b = d;
			}
		}
	}
	return vec4(b - a, id, at);
}

void fragment() {
	vec2 q = v_p.xz - v_mid.xz;
	vec4 slow = texture(noise_tex, q / 170.0 + vec2(TIME * 0.0012, 0.0));
	vec4 grain = texture(noise_tex, q / 23.0 + slow.rg * 0.6);
	// Everything drifts away from the places where it wells up.
	vec2 v1 = q - vec2(-22.0, 16.0);
	vec2 v2 = q - vec2(34.0, -26.0);
	float well = exp(-dot(v1, v1) / 420.0) + 0.8 * exp(-dot(v2, v2) / 240.0);
	vec2 bend = (slow.rg - 0.5) * 46.0 + (grain.rg - 0.5) * 5.0;
	vec4 raft = plates((q + bend) / 44.0 + vec2(TIME * 0.0030, -TIME * 0.0022));
	vec4 plate = plates((q + bend * 1.2) / 13.0 + vec2(TIME * 0.0070, -TIME * 0.0050) + raft.y * 3.0);
	float wide = 0.05 + 0.16 * well;
	float seam = 1.0 - smoothstep(wide * 0.3, wide * 1.6, raft.x + (grain.b - 0.5) * 0.10);
	float young = smoothstep(0.52, 0.80, raft.y);       // some rafts are freshly broken, most are old and dark
	float hair = (1.0 - smoothstep(0.02, 0.10 + 0.06 * young, plate.x + (grain.r - 0.5) * 0.10)) * (0.22 + 0.55 * young);

	float raw = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	raw = raw * 2.0 - 1.0;
#endif
	vec4 floor_at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	float down = max(dot(VERTEX - floor_at.xyz / floor_at.w, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz), 0.0);
	float ragged = down + (grain.g - 0.5) * 3.4 + (slow.b - 0.5) * 9.0 - 1.6;      // crust reaches far out in tongues, elsewhere the melt laps the shore
	float torn = smoothstep(0.3, 0.9, ragged) * (1.0 - smoothstep(1.2, 4.0, ragged));   // the bright line along the shore
	float set_ = 1.0 - smoothstep(0.2, 0.8, ragged);                                      // and the crust that has set on it
	float fount = smoothstep(0.35, 0.95, well + (grain.g - 0.5) * 0.7);
	float heat = clamp(max(max(seam, hair), max(torn * 0.9, fount)), 0.0, 1.0) * (1.0 - set_ * 0.9);
	heat *= 0.90 + 0.10 * sin(TIME * 0.8 + raft.y * 20.0);

	// Crust: ropy, paler where it is oldest, faintly red from the heat beneath it.
	float rope = 0.5 + 0.5 * sin((length(q + bend - raft.zw * 9.0) * 0.55 + grain.r * 9.0));
	vec3 cold = crust * (0.35 + 0.75 * grain.r + 0.25 * rope) * mix(1.0, 0.65, plate.y);
	cold += warm * (0.035 + 0.20 * young * (1.0 - grain.g) + 0.10 * smoothstep(0.35, 0.0, raft.x));
	vec3 glow = mix(warm, hot, smoothstep(0.45, 1.0, heat)) * (0.5 + 2.1 * heat * heat);
	ALBEDO = mix(cold, glow, smoothstep(0.10, 0.55, heat));
}
