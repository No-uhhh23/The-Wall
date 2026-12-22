shader_type spatial;
// The Standing Rain (scripts/wonders/kinds/standing_rain.gd): drops that hang, part
// round whoever walks through, and fall when told to. INSTANCE_CUSTOM: two random
// numbers and the height over the ground.
render_mode world_vertex_coords, cull_back, blend_mix, depth_draw_never, specular_schlick_ggx;
uniform vec3 you = vec3(0.0, -999.0, 0.0);
uniform float down : hint_range(0.0, 1.0) = 0.0;
uniform float ground = 0.0;
uniform float high = 13.0;
uniform float shine = 0.1;
varying float v_k;
varying float v_near;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 l = VERTEX - o;
	vec2 away = o.xz - you.xz;
	float d = length(away);
	float reach = (1.0 - smoothstep(0.75, 1.75, d)) * (1.0 - smoothstep(2.3, 3.2, o.y - you.y));
	float near = 1.0 - smoothstep(2.0, 8.0, d);
	l *= 1.0 + 0.45 * near;
	v_near = near;
	vec3 off = vec3(normalize(away + 0.001).x, 0.0, normalize(away + 0.001).y) * reach * 0.62;
	off += vec3(sin(TIME * 9.0 + INSTANCE_CUSTOM.x * 60.0), cos(TIME * 11.0 + INSTANCE_CUSTOM.y * 60.0), 0.0) * 0.012 * reach;
	off.y += sin(TIME * 0.4 + INSTANCE_CUSTOM.x * 30.0) * 0.012;
	// Falling: the low ones land first, and each is gone when it lands.
	float fell = down * (high + 2.0);
	float left = INSTANCE_CUSTOM.z - fell;
	v_k = left > 0.0 ? 1.0 : 0.0;
	l.y *= 1.0 + 2.6 * smoothstep(0.0, 0.15, down) * (1.0 - step(0.999, down));
	VERTEX = o + l * v_k + off - vec3(0.0, min(fell, INSTANCE_CUSTOM.z), 0.0);
}

void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	vec3 up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	ALBEDO = mix(vec3(0.13, 0.17, 0.23), vec3(0.92, 0.96, 1.0), f * 0.8 + 0.2 * clamp(-up.y, 0.0, 1.0));    // the sky, upside down
	ROUGHNESS = 0.03;
	SPECULAR = 0.9;
	EMISSION = vec3(0.55, 0.62, 0.72) * (shine + 0.22 * v_near) * (0.35 + f);
	ALPHA = mix(0.62, 0.97, f);
}
