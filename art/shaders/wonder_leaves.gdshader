shader_type spatial;
// Leaves that fall upward (scripts/wonders/kinds/unfalling.gd). INSTANCE_CUSTOM: four
// random numbers. Each lies on the ground a while, stirs, and goes up out of sight.
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_disabled;
uniform float high = 26.0;
varying vec4 v_i;

mat3 spin(vec3 a, float t) {
	float c = cos(t), s = sin(t), k = 1.0 - c;
	return mat3(vec3(c + a.x * a.x * k, a.y * a.x * k + a.z * s, a.z * a.x * k - a.y * s), vec3(a.x * a.y * k - a.z * s, c + a.y * a.y * k, a.z * a.y * k + a.x * s), vec3(a.x * a.z * k + a.y * s, a.y * a.z * k - a.x * s, c + a.z * a.z * k));
}

void vertex() {
	v_i = INSTANCE_CUSTOM;
	vec3 o = MODEL_MATRIX[3].xyz;
	float size = length(MODEL_MATRIX[0].xyz);
	float t = fract(TIME * (0.030 + 0.022 * v_i.y) + v_i.x);
	float rise = max(t - 0.22, 0.0) / 0.78;
	float y = rise * rise * (0.55 + 0.45 * rise) * high;
	float sway = min(y, 2.0) * 0.5;
	vec3 at = o + vec3(sin(TIME * (0.7 + v_i.z) + v_i.w * 40.0) * sway * 0.8, y, cos(TIME * (0.6 + v_i.w) + v_i.z * 40.0) * sway * 0.8);
	at.y += 0.05 * smoothstep(0.12, 0.22, t) * abs(sin(TIME * 7.0 + v_i.x * 60.0)) * (1.0 - min(y, 1.0));
	size *= smoothstep(0.0, 0.03, t) * (1.0 - smoothstep(0.90, 1.0, t));
	mat3 b = spin(normalize(vec3(v_i.z - 0.5, 0.35, v_i.w - 0.5)), v_i.x * 6.28 + min(y, 40.0) * (0.5 + v_i.y));
	vec3 l = vec3(UV.x - 0.5, 0.0, UV.y - 0.5);
	l.y = (abs(l.x) * 0.45 - l.z * l.z * 0.5) * (0.4 + v_i.w);              // cupped, as dry leaves are
	mat3 lie = mat3(vec3(cos(v_i.x * 40.0), 0.0, sin(v_i.x * 40.0)), vec3(0.0, 1.0, 0.0), vec3(-sin(v_i.x * 40.0), 0.0, cos(v_i.x * 40.0)));
	float up = smoothstep(0.0, 1.0, y);
	VERTEX = at + mix(lie * l, b * l, up) * size;
	NORMAL = normalize(mix(vec3(0.0, 1.0, 0.0), b * vec3(0.0, 1.0, 0.0), up) + vec3(0.0, 0.4, 0.0));
}

void fragment() {
	vec2 p = vec2(abs(UV.x - 0.5), 0.5 - UV.y) * 2.0;                      // stalk at the bottom
	vec2 c = p - vec2(0.0, -0.25);
	float a = atan(c.x, c.y);
	float r = length(c);
	float lobes = 0.50 + 0.30 * pow(abs(cos(a * 2.45)), 1.6) - 0.10 * a + 0.05 * abs(sin(a * 17.0));
	float stalk = step(p.x, 0.025) * step(p.y, -0.2);
	ALPHA = max(step(r, lobes), stalk);
	ALPHA_SCISSOR_THRESHOLD = 0.5;
	float vein = smoothstep(0.03, 0.0, abs(sin(a * 2.45)) * r * 0.42) + step(p.x, 0.02);
	vec3 col = mix(vec3(0.50, 0.075, 0.025), vec3(0.62, 0.27, 0.035), smoothstep(0.25, 0.7, v_i.z));
	col = mix(col, vec3(0.30, 0.13, 0.05), step(0.88, v_i.w));
	col *= 0.7 + 0.5 * v_i.y;
	ALBEDO = mix(col * (0.75 + 0.35 * (1.0 - r)), col * 0.55, clamp(vein, 0.0, 1.0) * 0.6);
	BACKLIGHT = col * 0.6;
	ROUGHNESS = 0.8;
}
