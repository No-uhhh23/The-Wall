shader_type spatial;
// The ward across a sealed shaft gate: slow rings of runes in a pale glow,
// shaped to the arch (square below, round top). strength 1 = whole, 0 = gone.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 tint : source_color = vec4(0.45, 0.75, 1.0, 1.0);
uniform float strength = 1.0;
uniform float worn = 0.0;      // 1: the old wards in the cave: a dull ring of runes in the dark, no veil, no rim
uniform float aspect = 0.66;   // width / height of the quad

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * aspect, 1.0 - UV.y);   // x in width units of height, y up from the floor
	float r = aspect * 0.5;
	float spring = 1.0 - r;
	// Outside the arch: nothing.
	float d = p.y > spring ? length(vec2(p.x, p.y - spring)) - r : abs(p.x) - r;
	if (d > 0.0) discard;
	float edge = smoothstep(0.0, -0.05, d);
	// Rings around the keystone, turning slowly.
	vec2 c = p - vec2(0.0, spring * 0.8);
	float ang = atan(c.y, c.x);
	float rad = length(c);
	float t = TIME * 0.25;
	float ring = abs(fract(rad * 7.0 - t) - 0.5);
	float glyph = step(0.55, hash(floor(vec2(ang * 9.0 + t * 3.0 * sign(sin(rad * 22.0)), rad * 7.0 - t))));
	float runes = smoothstep(0.12, 0.0, ring) * glyph;
	float veil = 0.12 + 0.08 * sin(p.y * 18.0 + TIME * 1.3) * sin(p.x * 13.0 - TIME * 0.7);
	float rim = smoothstep(-0.06, 0.0, d) * 0.9;
	// Dissolve from the edges inward as strength falls.
	float n = hash(floor(p * 40.0)) * 0.8 + (1.0 - edge) * 0.2;
	float a = (veil + runes * 0.7 + rim) * step(n, strength) * strength;
	if (worn > 0.5) {      // half of it has gone out; what is left breathes slowly
		float gone = hash(floor(vec2(ang * 9.0, rad * 7.0)) + 3.0);
		float line = smoothstep(0.20, 0.0, ring) * (0.45 + 0.55 * glyph);
		float soft = smoothstep(0.0, -0.16, d) * smoothstep(0.05, 0.16, p.y);
		a = (0.035 + line * mix(0.10, 0.42, gone) * (0.8 + 0.2 * sin(TIME * 0.7 + gone * 6.0))) * soft * step(n, strength) * strength;
	}
	ALBEDO = tint.rgb * a * 1.6;
	ALPHA = clamp(a, 0.0, 1.0);
}
