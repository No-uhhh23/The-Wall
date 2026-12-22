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

// One stone of the old paving: x how much of it shows, y the joint round it,
// z how light it is.
vec4 trail_stone(vec2 xz) {
	vec2 q = xz / 0.62 + (textureLod(noise_tex, xz / 1.9, 0.0).rg - 0.5) * 0.55;
	vec2 c = floor(q);
	vec4 best = vec4(0.0, 0.0, 1.0, 0.0);
	float least = 9.0;
	for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 g = c + vec2(float(i), float(j));
		vec4 h = fract(sin(vec4(dot(g, vec2(127.1, 311.7)), dot(g, vec2(269.5, 183.3)), dot(g, vec2(74.7, 246.1)), dot(g, vec2(113.5, 271.9)))) * 43.5453);
		vec2 r = q - g - 0.5 - (h.xy - 0.5) * 0.35;
		float a = h.z * 6.283;
		r = vec2(r.x * cos(a) + r.y * sin(a), (r.y * cos(a) - r.x * sin(a)) * (1.05 + h.w * 0.5));
		float d = length(r) - 0.30 - h.w * 0.16;
		if (d < least) {
			least = d;
			best.z = 0.74 + h.x * 0.36;
			best.w = h.y;
		}
	}
	// Paving survives in stretches; in between it has gone, or lies buried.
	float kept = smoothstep(0.50, 0.66, textureLod(noise_tex, xz / 17.0, 0.0).g + (best.w - 0.5) * 0.22);
	float dirt = (textureLod(noise_tex, xz / 1.1, 0.0).b - 0.5) * 0.13;
	best.x = smoothstep(0.02, -0.12, least + dirt) * kept;
	best.y = smoothstep(0.16, 0.0, abs(least)) * kept;
	return best;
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
	// Old paving: worn, rounded stones, some sunk under the earth, each in a dark joint.
	vec4 near = detail > 0.0 ? trail_stone(p.xz) : vec4(0.0);
	float stone = near.x * (1.0 - rut * 0.7) * detail;
	d.albedo *= 1.0 - near.y * 0.38 * detail;
	d.albedo = mix(d.albedo, mix(vec3(dot(d.albedo, vec3(0.333))), d.albedo, 0.45) * near.z, stone);
	d.height = clamp(d.height + stone * 0.25 - near.y * 0.2 * detail, 0.0, 1.0);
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
