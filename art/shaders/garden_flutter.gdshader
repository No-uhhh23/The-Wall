shader_type spatial;
// Butterflies over Lily's flowers (scripts/housing/garden/garden_life.gd). Each sits on
// a flower for a while, wings opening and closing, then flies a loop, never the same way
// twice, and comes back; whoever walks up to it sends it up. All of it by plant_wind's
// clock, nothing on the processor.
// MODEL_MATRIX: the flower's top. INSTANCE_CUSTOM: wing colour, a = its lot.
// The mesh: x = across (wing tips at +-1), z = along, UV2.x = 1 on the body, UV2.y = 1 hind wing.
render_mode cull_disabled, depth_draw_opaque, skip_vertex_transform;

#include "res://art/shaders/include/style_noise.gdshaderinc"

global uniform vec4 plant_wind;
global uniform vec4 plant_push0;      // the nearest walker: position, reach

uniform float size = 0.047;           // half a span

varying vec3 v_tint;
varying vec2 v_wing;
varying float v_body;
varying float v_lot;

vec3 way(float lot, float turn, float s) {
	float a = sn_hash(vec2(lot * 91.0, turn)) * 6.28318;
	float r = 0.7 + 1.5 * sn_hash(vec2(turn, lot * 37.0));
	vec2 u = vec2(cos(a), sin(a));
	float w = s * 6.28318;
	vec2 at = u * sin(w) * r + vec2(-u.y, u.x) * (1.0 - cos(w)) * r * 0.55;
	at += vec2(sin(w * 3.0 + lot * 9.0), cos(w * 4.0)) * 0.16 * sin(s * 3.14159);
	float up = (0.35 + 0.5 * fract(lot * 5.3)) * sin(s * 3.14159) + 0.09 * sin(w * 7.0 + lot * 20.0) * sin(s * 3.14159);
	return vec3(at.x, up, at.y);
}

void vertex() {
	vec3 home = MODEL_MATRIX[3].xyz;
	float lot = INSTANCE_CUSTOM.a;
	v_lot = lot;
	v_tint = pow(INSTANCE_CUSTOM.rgb, vec3(2.2));
	v_wing = UV;
	v_body = UV2.x;
	float t = plant_wind.w;
	float span = 11.0 + 7.0 * fract(lot * 3.7);
	float c = t / span + lot * 13.0;
	float turn = floor(c);
	const float SIT = 0.36;
	float s = clamp((fract(c) - SIT) / (1.0 - SIT), 0.0, 1.0);
	s = s * s * (3.0 - 2.0 * s);
	vec3 at = way(lot, turn, s);
	vec3 ahead = way(lot, turn, min(s + 0.012, 1.0)) - way(lot, turn, max(s - 0.012, 0.0));
	float air = smoothstep(0.0, 0.03, s) * (1.0 - smoothstep(0.97, 1.0, s));
	// somebody close by: up and away from them
	vec2 off = home.xz + at.xz - plant_push0.xz;
	float shy = (1.0 - smoothstep(0.7, 1.9, length(off))) * step(0.01, plant_push0.w) * step(abs(home.y - plant_push0.y), 2.5);
	at.xz += normalize(off + vec2(1e-3)) * shy * 0.55;
	at.y += shy * (0.65 + 0.12 * sin(t * 5.0 + lot * 40.0));
	air = max(air, smoothstep(0.02, 0.2, shy));
	float sit_a = lot * 77.0;
	vec2 head = air > 0.0 && length(ahead.xz) > 1e-4 ? normalize(ahead.xz) : vec2(cos(sit_a), sin(sit_a));
	head = normalize(mix(vec2(cos(sit_a), sin(sit_a)), head, air) + vec2(1e-4));
	// wings: a quick uneven beat in the air, a slow breath on the flower
	float beat = sin(t * (24.0 + 8.0 * lot) + lot * 50.0);
	float glide = smoothstep(0.35, 0.8, sin(t * 1.7 + lot * 30.0));
	float open = mix(0.75 + 0.65 * sin(t * (1.1 + lot) + lot * 9.0), mix(0.25 + 0.95 * beat, 0.35, glide), air);
	open -= UV2.y * 0.12 * air;
	vec3 v = VERTEX;
	float x = abs(v.x);
	vec3 local = vec3(sign(v.x) * x * cos(open), x * sin(open) + v.y, v.z);
	local.y += (0.5 - 0.5 * beat) * 0.25 * air * (1.0 - glide);      // (the body bobs against the beat)
	float big = size * (0.8 + 0.5 * fract(lot * 11.0));
	vec3 fwd = vec3(head.x, 0.35 * air, head.y);
	fwd = normalize(fwd);
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), fwd));
	vec3 up = cross(fwd, side);
	vec3 p = home + at + (side * local.x + up * local.y + fwd * local.z) * big + vec3(0.0, 0.012, 0.0);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + side * -sign(v.x) * sin(open) * 0.6), 0.0)).xyz);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	// UV: x from the body to the tip, y along the wing's edge (0.5 = its middle)
	float u = v_wing.x;
	float w = v_wing.y * 2.0 - 1.0;
	vec3 c = v_tint;
	float edge = smoothstep(0.70, 0.86, u + 0.12 * abs(w) + 0.05 * sin(v_wing.y * 30.0));
	float vein = pow(abs(cos(w * 9.0 * (0.4 + 0.6 * u))), 24.0) * smoothstep(0.1, 0.3, u);
	c = mix(c * 1.12, c * 0.70, smoothstep(0.1, 0.75, u));
	c = mix(c, vec3(0.03, 0.02, 0.03), max(edge, vein * 0.55));
	float dots = 1.0 - smoothstep(0.10, 0.16, length(vec2((u - 0.88) * 3.2, fract(v_wing.y * 5.0) - 0.5)));
	c = mix(c, vec3(0.95, 0.92, 0.86), dots * edge * 0.9);
	c = mix(c, vec3(0.045, 0.03, 0.03), v_body);
	ALBEDO = c;
	ROUGHNESS = 0.8;
	SPECULAR = 0.1;
	BACKLIGHT = c * 0.7 * (1.0 - v_body);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}      // FIRST_PASS
}
