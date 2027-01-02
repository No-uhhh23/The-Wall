shader_type spatial;
// A waterfall one stands close to (scripts/beyond/falls.gd). UV: metres across, seconds since the water left the lip, so
// what is drawn in it falls and is drawn out as the water does. COLOR: how long it has been in the air, how near its
// side, -, how solid. Over the lip it is clear as glass and bends what lies behind it; falling it parts into cords and
// threads, and the longer it falls the more air is in it and the whiter it is.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec3 foam_col : source_color = vec3(0.93, 0.97, 1.0);
uniform vec3 tint : source_color = vec3(0.80, 0.93, 0.95);      // what it takes out of the light that goes through it
uniform float grain = 1.0;           // how coarse its cords are: 1 close by, 3 and more for a great one
uniform float loose = 0.0;           // 1: only single threads, thrown out in front of the rest
uniform float churn = 0.0;           // 1: lying flat, the boiling water where it strikes

varying vec3 v_n;
varying vec3 v_side;

void vertex() {
	v_n = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_side = normalize(mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0));
}

// How much water there is: x all of it, y its fine threads alone.
vec2 cords(vec2 p, float air) {
	float sway = texture(noise_tex, vec2(p.x / 9.0, p.y * 0.11)).r - 0.5;
	float x = p.x + sway * 0.9;
	float broad = texture(noise_tex, vec2(x / 6.1, p.y * 0.17 + 0.3)).g;
	float cord = texture(noise_tex, vec2(x / 2.3 + 0.7, p.y * 0.31)).r;
	float thread = texture(noise_tex, vec2(x / 0.83, p.y * 0.52 + 0.1)).b;
	float hair = texture(noise_tex, vec2(x / 0.31 + 0.2, p.y * 1.05)).g;
	return vec2(broad * 0.30 + cord * 0.34 + thread * mix(0.26, 0.20, air) + hair * mix(0.10, 0.16, air), thread * 0.5 + hair * 0.5);
}

void fragment() {
	float air = COLOR.r;
	vec3 up = vec3(0.0, 1.0, 0.0);
	if (churn > 0.5) {
		vec2 p = UV / grain;
		float a = texture(noise_tex, vec2(p.x / 2.9, p.y / 2.9 - TIME * 0.16)).r;
		float b = texture(noise_tex, vec2(p.x / 1.1 + TIME * 0.05, p.y / 1.3 - TIME * 0.33)).g;
		float c = texture(noise_tex, vec2(p.x / 0.43 - TIME * 0.07, p.y / 0.43 - TIME * 0.5)).b;
		float boil = a * 0.45 + b * 0.35 + c * 0.25;
		float here = max(smoothstep(0.74 - 0.52 * COLOR.a, 0.96 - 0.42 * COLOR.a, boil), 0.55 * smoothstep(0.35, 0.95, COLOR.a + (a - 0.5) * 0.5));
		ALBEDO = foam_col * mix(0.55, 1.0, smoothstep(0.35, 0.65, b * 0.5 + c * 0.5));
		ALPHA = here * 0.85;
		ROUGHNESS = 0.7;
		NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + vec3(b - 0.5, 0.0, c - 0.5) * 0.9), 0.0)).xyz);
	} else {
		vec2 p = vec2(UV.x / grain, UV.y / sqrt(grain) - TIME / sqrt(grain));
		vec2 w = cords(p, air);
		float off = 0.05;
		vec2 w2 = cords(p + vec2(off, 0.0), air);
		float h = w.x;
		float slope = (w2.x - h) * 5.0;
		// Torn at its sides and, the longer it falls, all through.
		float fray = mix(0.24, 0.44, smoothstep(0.0, 0.9, air)) + 0.16 * COLOR.g + 0.06 * loose;
		float body = smoothstep(fray, fray + mix(0.16, 0.10, air), h);
		float drop_ = texture(noise_tex, vec2(p.x / 0.47 + 0.4 * h, p.y * 2.7)).r * 0.6 + w.y * 0.4;
		float bead = smoothstep(0.52, 0.64, drop_) * smoothstep(0.15, 0.7, air) * (1.0 - COLOR.g * 0.7);      // drops and threads between the cords
		body *= mix(1.0, smoothstep(0.36, 0.58, drop_), smoothstep(0.1, 0.8, air) * mix(0.35, 1.0, max(COLOR.g, loose)));
		body = max(body, bead * 0.55);
		body *= mix(1.0, smoothstep(0.44, 0.60, w.y * 0.5 + h * 0.5), loose);
		float white = smoothstep(0.66 - 0.24 * smoothstep(0.05, 0.75, air), 0.80 - 0.16 * air, h + 0.10 * (w.y - 0.5) * 2.0);
		white = clamp(max(white, loose * 0.7) + 0.25 * smoothstep(0.55, 1.0, air), 0.0, 1.0);
		vec3 n = normalize(v_n + v_side * slope * 3.2 + up * 0.15);
		if (!FRONT_FACING) { n = -n; }
		vec3 nv = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		float glance = pow(1.0 - clamp(abs(dot(nv, VIEW)), 0.0, 1.0), 4.0);
		vec3 behind = textureLod(screen_tex, SCREEN_UV + vec2(slope * 0.045, (h - 0.5) * 0.02) * clamp(4.0 / length(VERTEX), 0.0, 1.0), 1.0 + 2.0 * white).rgb;
		ALBEDO = mix(vec3(0.10, 0.15, 0.17), foam_col * mix(0.62, 1.0, smoothstep(0.38, 0.62, h)), mix(0.10, 1.0, white));
		EMISSION = behind * tint * (1.0 - white) * (1.0 - glance) * mix(0.92, 0.70, smoothstep(0.35, 0.6, h));
		ALPHA = clamp(body * mix(0.9, mix(0.55, 0.92, h), white) * COLOR.a * mix(1.0, 0.7, loose), 0.0, 1.0);
		NORMAL = nv;
		ROUGHNESS = mix(0.08, 0.75, white);
		SPECULAR = mix(0.6, 0.25, white);
	}
}

void light() {
	float n = smoothstep(-0.7, 0.9, dot(NORMAL, LIGHT));
	float through = pow(clamp(dot(-VIEW, LIGHT), 0.0, 1.0), 4.0) * 0.8;      // sun behind falling water lights it up
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION / PI * (n + through);
	vec3 h = normalize(LIGHT + VIEW);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION / PI * pow(max(dot(NORMAL, h), 0.0), 90.0) * (1.0 - ROUGHNESS) * 2.5;
}
