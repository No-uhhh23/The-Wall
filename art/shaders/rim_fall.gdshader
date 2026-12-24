shader_type spatial;
// A river going over the rim of the world (rim_falls.gd). UV: metres across, seconds since the water
// left the lake, so whatever is drawn in it falls as fast as the water does. COLOR: how long it has been in the
// air, foam, 0 at its edges, how solid. Water comes down as heads with tails that fray, the longer it falls the more.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 foam_col : source_color = vec3(0.94, 0.97, 1.0);
uniform vec3 glass : source_color = vec3(0.24, 0.50, 0.58);
uniform float race = 0.0;            // 1: the quick water on the lake before the lip
uniform float veil = 0.0;            // 1: the spray blown off in front of it
uniform float folds = 0.0;           // 1: thin water in folds, which must not end in a line where it curves out of sight

varying vec3 v_n;

void vertex() {
	vec3 to = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	v_n = NORMAL;
	// far off the cliff is drawn with coarser corners: the water comes a little nearer, where it looks the same
	VERTEX += to * clamp(length(to) / 60000.0, 0.0, 0.035);
}

// Heads of water with tails in lanes `w` metres wide, one every `every` seconds. x how much, y slope across
vec2 comets(vec2 p, float w, float every) {
	float x = p.x / w;
	float lane = floor(x);
	float h = fract(sin(lane * 127.1 + w * 3.7) * 43758.5453);
	float s = fract(p.y / every + h);
	float cx = (fract(x) - 0.5 + 0.22 * sin(p.y * 1.7 + h * 40.0)) * 2.0;
	float wide = mix(0.3, 0.95, s) * sqrt(1.0 - smoothstep(0.7, 1.0, s) * 0.9);
	float body = smoothstep(wide, wide * 0.25, abs(cx)) * s * s * smoothstep(1.0, 0.85, s);
	return vec2(body, cx * body);
}

void fragment() {
	float run = UV.y - TIME;
	float air = COLOR.r;
	float a = texture(noise_tex, vec2(UV.x / 46.0, run * 0.13 + veil * 0.4)).r;
	float b = texture(noise_tex, vec2(UV.x / 13.0 + 0.3, run * 0.21)).g;
	float cord = texture(noise_tex, vec2(UV.x / 34.0, UV.y * 0.02 + 0.7)).g;      // stays where it is: the lip parts the river in cords
	vec2 p = vec2(UV.x + (a - 0.5) * 5.0, run);
	vec2 big = comets(p, 6.5, 1.35);
	vec2 small = comets(p + vec2(3.0, 0.4), 2.3, 0.8);
	float strand = big.x * 0.5 + small.x * 0.35 + a * 0.4 + b * 0.35;
	// lower down it frays into drops
	float drops = comets(p * vec2(1.0, 1.0) + vec2(b * 1.5, 0.2), 0.85, 0.34).x;
	float low = smoothstep(0.35, 0.95, air);
	strand = mix(strand, strand * 0.75 + drops * 0.45, low);
	float white = clamp(smoothstep(0.35, 0.95, strand) * (0.35 + 0.65 * smoothstep(0.02, 0.2, air)) + air * 0.6 + COLOR.g * 0.7, 0.0, 1.0);
	// one heavy body, thin strands beside it
	float heavy = smoothstep(13.0, 21.0, UV.x) * smoothstep(78.0, 68.0, UV.x) * (1.0 - veil);
	float fray = -0.22 * heavy + mix(-0.1, 0.36, smoothstep(0.05, 0.95, air)) + (0.5 - cord) * mix(0.2, 0.6, smoothstep(0.0, 0.5, air));
	float body = smoothstep(fray - 0.28, fray + 0.45, strand + COLOR.g * 0.2);
	body = max(body, 0.55 * (1.0 - 0.4 * air) * smoothstep(0.15, 0.7, cord + a * 0.4));      // thin veils join the strands
	body = max(body, heavy * mix(0.95, 0.55, smoothstep(0.3, 1.0, air)) * smoothstep(0.05, 0.45, cord + a * 0.3));
	float edge = smoothstep(0.0, 0.8, COLOR.b - (a * 0.6 + b * 0.5) * 0.55 * (1.0 - COLOR.b));
	float thin = mix(1.0, 0.75, air);
	if (veil > 0.5) {
		body = smoothstep(0.45, 1.3, strand + COLOR.g * 0.2 + 0.25 * low) * smoothstep(0.02, 0.25, air + COLOR.g * 0.3);
		thin = 0.5;
		white = 1.0;
	}
	if (race > 0.5) {      // drawn out into streaks along the flow, more of them the nearer the lip and at the stones
		float s1 = texture(noise_tex, vec2(UV.x / 21.0 + (a - 0.5) * 0.16, run * 0.075)).g;
		float s2 = texture(noise_tex, vec2(UV.x / 8.0 + 0.4, run * 0.12)).b;
		float streak = 0.85 * smoothstep(0.50, 0.92, s1 * 0.55 + s2 * 0.45 + COLOR.g * 0.30);
		white = clamp(streak + smoothstep(0.45, 1.0, COLOR.g) * (0.55 + 0.45 * s2), 0.0, 1.0);
		body = mix(0.3, 0.92, white);
		edge = 1.0;
	}
	if (folds > 0.0) {
		float facing = abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), VIEW));
		edge *= mix(1.0, 0.35 + 0.65 * smoothstep(0.0, 0.32, facing + (a - 0.5) * 0.5 + (b - 0.5) * 0.35), folds);
	}
	ALBEDO = mix(glass, foam_col, white);
	ALPHA = clamp(body * edge * thin * COLOR.a, 0.0, 1.0);
	vec3 side = normalize(cross(v_n, vec3(0.0, 1.0, 0.0)) + vec3(1e-4));
	vec3 n = normalize(v_n + side * (big.y + small.y * 0.6) * 1.3 + vec3(0.0, 0.35, 0.0));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(0.18, 0.8, white);
	SPECULAR = 0.4;
	AO = mix(0.6, 1.0, clamp(strand, 0.0, 1.0));
}

void light() {
	float n = smoothstep(-0.6, 0.9, dot(NORMAL, LIGHT));
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 4.0) * 0.7;      // sun behind falling water lights it up
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * (n + through);
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION / PI * pow(max(dot(NORMAL, h), 0.0), 60.0) * (1.0 - ROUGHNESS) * 1.5;
}
