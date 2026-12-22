shader_type spatial;
// What swims in Nevertide's night tide (BeyondTownBody.swimmers): pale blue,
// see-through, each going round the town on its own path.
// COLOR.r seed, COLOR.g path radius / 100, COLOR.b second seed; UV (along the body, length); UV2.x height
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled, fog_disabled;

uniform float level = 1.0;
uniform vec3 tint : source_color = vec3(0.30, 0.70, 1.0);
varying float v_rim;
varying float v_far;
varying float v_along;

void vertex() {
	float len = UV.y;
	float way = COLOR.b > 0.5 ? 1.0 : -1.0;
	float r = COLOR.g * 100.0;
	float t = TIME * (0.5 + 0.7 * COLOR.b) * (1.3 + len * 0.12) / max(r, 1.0) * way + COLOR.r * 6.283;
	vec2 c = vec2(sin(t), cos(t)) * r * (1.0 + 0.22 * sin(t * 3.0 + COLOR.b * 40.0));
	vec2 n = vec2(sin(t + 0.01), cos(t + 0.01)) * r * (1.0 + 0.22 * sin((t + 0.01) * 3.0 + COLOR.b * 40.0));
	vec2 f = normalize(n - c) * way;
	vec3 fwd = vec3(f.x, 0.0, f.y), side = vec3(f.y, 0.0, -f.x);
	float beat = TIME * (7.0 / sqrt(len + 0.2)) + COLOR.r * 30.0;
	float bend = sin(beat - UV.x * 4.0) * (0.03 + 0.12 * UV.x * UV.x) * len;
	vec3 p = vec3(c.x, UV2.x + 0.25 * sin(TIME * 0.4 + COLOR.r * 20.0), c.y);
	vec3 q = p - fwd * VERTEX.z + side * (VERTEX.x + bend) + vec3(0.0, VERTEX.y, 0.0);
	vec3 nn = normalize(side * NORMAL.x + vec3(0.0, NORMAL.y, 0.0) - fwd * NORMAL.z);
	VERTEX = q;
	NORMAL = nn;
	v_along = UV.x;
	vec3 to = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(q, 1.0)).xyz;
	v_far = length(to);
	v_rim = 1.0 - abs(dot(normalize(to), normalize(mat3(MODEL_MATRIX) * nn)));
}

void fragment() {
	float a = (0.10 + 0.75 * pow(v_rim, 1.8)) * smoothstep(0.8, 5.0, v_far) * (1.0 - smoothstep(70.0, 130.0, v_far));
	ALBEDO = tint * a * level * (1.0 + 0.5 * smoothstep(0.6, 1.0, v_along));
}
