shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Sun standing in the dusty air behind a window (StoreRooms._sunrays). NORMAL is
// the way into the room, UV.x across the opening, UV.y along the ray.
uniform vec3 ray = vec3(0.0, -1.0, 0.0);      // the way the light goes, in the rooms' space
uniform vec3 light = vec3(0.0);
uniform float reach = 4.6;
varying float v_in;
varying vec2 v_seed;

void vertex() {
	v_in = max(dot(normalize(ray), NORMAL), 0.0);
	v_seed = UV2;
	VERTEX += normalize(ray) * reach * UV.y;
}

void fragment() {
	float across = 1.0 - smoothstep(0.45, 1.0, abs(UV.x));
	float along = pow(1.0 - UV.y, 1.4) * smoothstep(0.0, 0.06, UV.y);
	float drift = 0.75 + 0.25 * sin(UV.x * 5.0 + UV.y * 9.0 + TIME * 0.25 + v_seed.y * 20.0) * sin(UV.y * 5.0 - TIME * 0.17 + v_seed.x * 8.0);
	ALBEDO = light * across * along * drift * smoothstep(0.10, 0.55, v_in) * 0.055;
}
