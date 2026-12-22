// Worn trails over the land beyond (scripts/beyond/beyond_trails.gd).
// Include after terrain_common (needs Surf, hblend, noise4, world_size). Off,
// for the price of one uniform test, until BeyondTrails sets trail_strength.
//
//   vec4 trail = trail_cover(p, nm);         // x: how much earth shows
//   if (trail.x > 0.01) result = trail_blend(result, <dirt Surf>, trail, p, detail, far);
//
// trail_mask, 2 m per texel. R: signed metres from the trail's middle,
// 0.5 = on it. G: wear, 0.5 = none, 1 = full.

group_uniforms trails;
uniform sampler2D trail_mask : filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float trail_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 trail_tint = vec3(0.86, 0.80, 0.72);
group_uniforms;

const float TRAIL_BAND = 6.0;   // BeyondTrails.BAND

float trail_bell(float d, float w) {
	d /= w;
	return exp(-d * d);
}

// x: cover 0..1, y: signed metres from the middle (wandering a little),
// z: how much of a cart track it is, w: how broken its ruts are.
vec4 trail_cover(vec3 p, vec4 nm) {
	if (trail_strength <= 0.0) return vec4(0.0);
	vec4 t = texture(trail_mask, (p.xz - world_min) / world_size);
	float wear = clamp(t.g * 2.0 - 1.004, 0.0, 1.0) * trail_strength;
	if (wear < 0.02) return vec4(0.0);
	vec4 nf = textureLod(noise_tex, p.xz / 11.0, 1.0);
	float x = (t.r - 0.502) * 2.0 * TRAIL_BAND + (nf.r - 0.5) * 0.9;
	float ax = abs(x);
	// Bare earth, ragged at the edges and patchy where few feet pass.
	float reach = mix(0.75, 1.75, wear);
	float body = smoothstep(reach + 0.8, reach - 0.45, ax + (nm.g - 0.5) * 1.5);
	float patchy = smoothstep(0.0, 0.55, wear + (nf.g - 0.45) * 1.1);
	// Grass holds on along the middle of cart trails.
	float cart = smoothstep(0.55, 0.8, wear);
	float crown = cart * smoothstep(0.34, 0.08, ax) * smoothstep(0.42, 0.6, nm.b);
	float amt = body * patchy * (1.0 - crown * 0.8) * smoothstep(-0.25, 0.35, p.y);
	return vec4(amt, x, cart, smoothstep(0.25, 0.6, nf.b + 0.15));
}

Surf trail_blend(Surf s, Surf d, vec4 trail, vec3 p, float detail, float far) {
	float ax = abs(trail.y);
	float cart = trail.z;
	float broken = trail.w;
	// The earth keeps half the colour of the land it crosses (ash, snow, red sand).
	float lum = dot(s.albedo, vec3(0.299, 0.587, 0.114));
	float dl = dot(d.albedo, vec3(0.299, 0.587, 0.114));
	vec3 land = mix(vec3(lum), s.albedo, 0.6) * (0.55 + dl) * 0.95;
	d.albedo = mix(d.albedo * trail_tint, land, 0.5);

	// Two wheel ruts with raised lips; on footpaths one shallow hollow.
	float rut = trail_bell(ax - 0.78, 0.2) * cart;
	float lip = trail_bell(ax - 1.15, 0.16) * cart;
	float hollow = trail_bell(ax, 0.55) * (1.0 - cart);
	d.albedo *= 1.0 - (rut * 0.34 + hollow * 0.14) * broken + lip * 0.07;
	d.height = clamp(d.height - rut * 0.3 + lip * 0.15, 0.0, 1.0);
	// Loose stones pressed into the surface.
	// (the cells are straight-edged, so they are kept to a hand's breadth and torn by the finer noise)
	vec2 grit = textureLod(noise_tex, p.xz / 0.9, 0.0).rb;
	float stone = smoothstep(0.76, 0.86, textureLod(noise_tex, p.xz / 1.37 + (grit - 0.5) * 0.05, 0.0).a - abs(grit.x - 0.5) * 0.2) * (1.0 - rut) * detail;
	d.albedo = mix(d.albedo, vec3(dot(d.albedo, vec3(0.333))) * 1.35 + 0.03, stone * 0.55);
	d.rough = mix(d.rough, 0.95, 0.5);
	if (detail > 0.0 && cart > 0.0) {
		// Tilt the rut walls: which way is across comes from the mask itself.
		vec2 uv = (p.xz - world_min) / world_size;
		vec2 px = 2.0 / world_size;   // one texel (2 m)
		vec2 across = vec2(
			textureLod(trail_mask, uv + vec2(px.x, 0.0), 0.0).r - textureLod(trail_mask, uv - vec2(px.x, 0.0), 0.0).r,
			textureLod(trail_mask, uv + vec2(0.0, px.y), 0.0).r - textureLod(trail_mask, uv - vec2(0.0, px.y), 0.0).r);
		float len = length(across);
		if (len > 0.02) {
			across *= sign(trail.y) / len;
			float slope = -rut * (ax - 0.78) / 0.2 * 0.6 * detail * broken;
			d.n = normalize(d.n + vec3(across.x, 0.0, across.y) * slope);
		}
	}
	return hblend(s, d, trail.x, 0.2);
}
