shader_type spatial;
// Where a raindrop lands: a tiny crown of spray, set on the ground or the
// water by the same small height map the running sand uses.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;

uniform sampler2D height_tex : repeat_disable, filter_linear;
uniform vec2 map_origin = vec2(0.0);   // world x, z of the map's middle
uniform float cells = 33.0;
uniform float spacing = 2.0;
uniform vec2 size = vec2(0.13, 0.10);
uniform vec3 light = vec3(1.0);
uniform float opacity = 0.5;

varying float v_alpha;
varying float v_age;
varying float v_seed;

void vertex() {
	vec3 c = MODEL_MATRIX[3].xyz;
	vec2 uv = ((c.xz - map_origin) / spacing + (cells - 1.0) * 0.5 + 0.5) / cells;
	c.y = textureLod(height_tex, uv, 0.0).r + 0.02;
	float s = length(MODEL_MATRIX[1].xyz);
	vec3 view = (VIEW_MATRIX * vec4(c, 1.0)).xyz;
	float dist = length(view);
	v_age = INSTANCE_CUSTOM.y;
	v_seed = INSTANCE_CUSTOM.z;
	v_alpha = opacity * COLOR.a * (1.0 - v_age) * smoothstep(1.2, 2.5, dist) * (1.0 - smoothstep(9.0, 14.0, dist));
	vec3 up = mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0);
	vec3 side = normalize(cross(up, -view));
	float grow = s * mix(0.45, 1.0, sqrt(v_age));
	VERTEX = v_alpha < 0.004 || s < 0.001 ? vec3(0.0, 0.0, 10.0)
			: view + side * VERTEX.x * size.x * grow + up * (VERTEX.y + 0.5) * size.y * grow;
	NORMAL = normalize(-view);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
	// Five thrown drops on arcs, and the low ring they leave.
	float a = 0.0;
	for (int i = 0; i < 5; i++) {
		float k = float(i) * 0.5 - 1.0;
		float high = 0.45 + 0.55 * fract(sin(float(i) * 7.7 + v_seed * 31.0) * 43.7);
		vec2 at = vec2(k * (0.25 + 0.6 * v_age), 3.4 * high * v_age * (1.0 - v_age));
		a += smoothstep(0.13, 0.02, length((p - at) * vec2(1.0, 0.7)));
	}
	a += 0.7 * smoothstep(0.16, 0.0, p.y) * smoothstep(1.0, 0.5, abs(p.x));
	ALBEDO = light;
	ALPHA = clamp(a * v_alpha, 0.0, 1.0);
}
