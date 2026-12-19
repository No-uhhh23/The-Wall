shader_type spatial;
// Soft column of light rising from something you can loot (LootBag).
// Open cylinder, additive. UV.y runs 0 at the top to 1 at the bottom.
// Per instance: fade 0..1 grows the column up out of the body and brightens it.
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

instance uniform float fade : hint_range(0.0, 1.0) = 1.0;
instance uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.38, 1.0);
uniform float energy = 2.2;
uniform float streak_speed = 0.55;
uniform float sway = 0.04;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

varying float h;

void vertex() {
	h = 1.0 - UV.y;
	// Narrow towards the top and breathe a little, like heat rising.
	float t = TIME * 0.9 + NODE_POSITION_WORLD.x * 0.37;
	VERTEX.xz *= mix(1.0, 0.35, h) * (1.0 + 0.06 * sin(t * 2.3 + h * 6.0));
	VERTEX.x += sway * h * h * sin(t + h * 3.0);
	VERTEX.z += sway * h * h * cos(t * 0.8 + h * 2.0);
}

void fragment() {
	// Bright where the column faces you, soft at its edges.
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(facing, 2.2);
	// Grows from the bottom as it fades in.
	float grow = smoothstep(fade * 1.15 - 0.15, fade * 1.15 - 0.45, h);
	float vertical = smoothstep(0.0, 0.06, h) * pow(1.0 - h, 1.7);
	// Upward streaks.
	vec2 q = vec2(UV.x * 9.0, h * 2.2 - TIME * streak_speed);
	float streaks = 0.55 + 0.75 * vnoise(q * vec2(1.0, 3.0)) * vnoise(q * vec2(2.0, 1.3) + 7.0);
	float a = edge * vertical * grow * streaks * fade;
	vec3 col = mix(tint.rgb, vec3(1.0, 0.97, 0.9), edge * 0.45 * (1.0 - h));
	ALBEDO = col * a * energy;
}
