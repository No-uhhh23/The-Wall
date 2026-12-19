shader_type spatial;
// The inside of carved letters: the far faces of the letter's own solid, seen
// through its opening (carving_mouth.gdshader marks that). They lie behind
// the surface, so the whole solid is pulled towards the eye in depth only:
// its faces still hide one another and nothing moves on screen.
render_mode cull_front, depth_draw_always, shadows_disabled;
stencil_mode read, compare_equal, 37;

uniform vec3 floor_col : source_color = vec3(0.1, 0.08, 0.07);
uniform vec3 wall_col : source_color = vec3(0.4, 0.36, 0.32);
uniform vec3 inlay : source_color = vec3(0.9, 0.7, 0.35);
uniform float inlay_amount = 0.6;    // how much of the old inlay is left
uniform float inlay_glow = 0.15;
uniform float pull = 0.7;

varying vec3 at;
varying vec3 face;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	at = VERTEX;
	face = NORMAL;
	NORMAL = -NORMAL;    // seen from inside
	vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * view;
	vec4 near = view;
	near.xyz *= max(1.0 - pull / max(length(view.xyz), 0.001), 0.25);
	vec4 c = PROJECTION_MATRIX * near;
	POSITION.z = c.z / c.w * POSITION.w;
}

void fragment() {
	float ground = step(0.5, -face.z);     // the floor of the cut
	float n = noise(at.xy * 26.0) * 0.6 + noise(at.xy * 71.0) * 0.4;
	float left = smoothstep(1.0 - inlay_amount, 1.15 - inlay_amount, n + 0.08);
	vec3 bottom = mix(floor_col, inlay, left);
	ALBEDO = mix(wall_col * (0.8 + 0.3 * n), bottom, ground);
	EMISSION = inlay * inlay_glow * left * ground;
	ROUGHNESS = 0.85;
	SPECULAR = 0.2;
	ALPHA = 1.0;
}
