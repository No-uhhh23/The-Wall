shader_type spatial;
// Soft column of light rising from something you can loot (LootBag).
// One upright card that turns to the eye, additive, soft on every side (the old
// open cylinder showed its rim as a glass box). UV.y: 0 at the top, 1 at the bottom.
// Per instance: fade 0..1 grows the column up out of the body and brightens it.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.38, 1.0);
instance uniform float pips = 0.0;      // diamonds standing in the light: how rare it is, without its colour; 10 more: an arrow under them, better than yours
uniform float energy = 1.5;
uniform float streak_speed = 0.55;
uniform float sway = 0.04;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

varying float h;
varying vec2 metres;      // across from the middle, up from the foot

void vertex() {
	h = 1.0 - UV.y;
	metres = vec2(VERTEX.x * length(MODEL_MATRIX[0].xyz), h * 3.4 * length(MODEL_MATRIX[1].xyz));
	float t = TIME * 0.9 + NODE_POSITION_WORLD.x * 0.37;
	// Turn about the upright axis only.
	vec3 up = vec3(0.0, length(MODEL_MATRIX[1].xyz), 0.0);
	vec3 to_eye = CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(to_eye.x, 0.0, to_eye.z) + vec3(1e-4, 0.0, 0.0))) * length(MODEL_MATRIX[0].xyz);
	vec3 at = MODEL_MATRIX[3].xyz + side * VERTEX.x + up * VERTEX.y;
	at += side * sway * h * h * sin(t + h * 3.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = at;
}

void fragment() {
	// Narrows towards the top and breathes a little, like heat rising.
	float t = TIME * 0.9 + NODE_POSITION_WORLD.x * 0.37;
	float x = (UV.x * 2.0 - 1.0) / (mix(1.0, 0.42, h) * (0.94 + 0.05 * sin(t * 2.3 + h * 6.0)));
	float edge = exp(-x * x * 4.5) * (1.0 - smoothstep(0.7, 1.0, abs(x)));
	// Grows from the bottom as it fades in.
	float top = fade * 1.15;
	float grow = 1.0 - smoothstep(top - 0.45, top - 0.15, h);
	float vertical = smoothstep(0.0, 0.16, h) * pow(1.0 - h, 1.7);
	// Upward streaks.
	vec2 q = vec2(UV.x * 3.0, h * 2.2 - TIME * streak_speed);
	float streaks = 0.55 + 0.75 * vnoise(q * vec2(1.0, 3.0)) * vnoise(q * vec2(2.0, 1.3) + 7.0);
	float a = edge * vertical * grow * streaks * fade;
	vec3 col = mix(tint.rgb, vec3(1.0, 0.97, 0.9), edge * 0.35 * (1.0 - h));
	vec3 light = col * a * energy;
	if (pips > 0.5) {
		float up = (metres.y - 0.95) / 0.36;
		float nth = floor(up);
		float arrow = step(9.5, pips);
		float many = pips - arrow * 10.0;
		if (arrow > 0.5 && nth == 0.0) {
			vec2 p = vec2(abs(metres.x), (up - 0.5) * 0.36);      // the bag's own arrow
			float head = max(p.x - (0.16 - p.y), -p.y);
			float shaft = max(p.x - 0.055, max(p.y, -0.15 - p.y));
			float s = min(head, shaft);
			float body = 1.0 - smoothstep(-0.004, fwidth(s) + 0.008, s);
			light = mix(light, mix(tint.rgb, vec3(1.0), 0.55) * 1.7 * fade, body);
		}
		nth -= arrow;
		up -= arrow;
		if (nth >= 0.0 && nth < many) {
			float d = abs(metres.x) / 0.115 + abs(up - nth - 0.5) * 0.36 / 0.155;
			float w = fwidth(d) + 0.04;
			float body = 1.0 - smoothstep(1.0 - w, 1.0 + w * 0.5, d);
			light = mix(light, mix(tint.rgb, vec3(1.0), 0.55) * 1.7 * fade, body);
		}
	}
	ALBEDO = light;
}
