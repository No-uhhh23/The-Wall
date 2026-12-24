shader_type spatial;
// Candle flames, all of a room's in one mesh (LilyRooms): each is a card that
// turns to the viewer, with a soft halo round it.
// VERTEX the wick, UV corner (-1..1), UV2 (height, seed)
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform float level = 1.0;
uniform vec3 lean = vec3(0.0);       // the way it is drawn, wind or no wind (the candle at the foot of the climb)

varying vec2 v_p;
varying flat float v_seed;

void vertex() {
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_seed = UV2.y;
	float h = UV2.x;
	vec3 to = CAMERA_POSITION_WORLD - foot;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-4, 0.0, 0.0));
	vec3 up = normalize(cross(normalize(to), side));
	up *= sign(up.y + 1e-4);
	v_p = UV;
	vec3 stem = vec3(0.0, 1.0, 0.0);
	if (dot(lean, lean) > 0.0) {
		up = normalize(up + lean - normalize(to) * dot(lean, normalize(to)));
		side = normalize(cross(up, normalize(to)));
		stem = up;
	}
	vec3 at = foot + stem * h * 0.45 + (side * UV.x + up * UV.y) * h * 2.6 + normalize(to) * 0.012;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(at, 1.0);
}

void fragment() {
	float t = TIME * 1.0 + v_seed * 17.0;
	vec2 p = v_p * 2.6;                      // in flame heights, the wick at (0, -0.45)
	float y = p.y + 0.45;
	float beat = 1.0 + 0.10 * sin(t * 7.3) * sin(t * 2.9 + 1.0) + 0.05 * sin(t * 13.1);
	p.x += (sin(t * 2.1) * 0.06 + sin(t * 5.3 + 2.0) * 0.035) * max(y, 0.0) * max(y, 0.0);
	float k = clamp(y / (1.05 * beat), 0.0, 1.0);
	float w = 0.24 * pow(max(k + 0.05, 0.0), 0.42) * (1.0 - k) * 1.95;
	float d = smoothstep(w, w * 0.25, abs(p.x)) * step(0.0, y) * step(k, 0.999);
	vec3 c = mix(vec3(1.0, 0.48, 0.12), vec3(1.0, 0.86, 0.55), smoothstep(0.15, 0.95, d) * (1.0 - 0.45 * k));
	c = mix(vec3(0.25, 0.35, 0.95), c, smoothstep(0.0, 0.24, k));
	float r = length(p - vec2(0.0, 0.05));
	float halo = pow(max(1.0 - r / 2.5, 0.0), 3.0) * 0.16 * beat;
	ALBEDO = (c * d * 2.1 + vec3(1.0, 0.55, 0.22) * halo) * level;
}
