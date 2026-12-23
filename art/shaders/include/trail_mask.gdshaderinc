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
	// Long lazy bends (a wheel does not wobble), and stretches of their own:
	// here broad and deep, there narrow and half grown over.
	vec4 slow = textureLod(noise_tex, p.xz / 83.0, 2.0);
	float x = (t.r - 0.502) * 2.0 * TRAIL_BAND + (slow.r - 0.5) * 1.3;
	float ax = abs(x);
	// Bare earth, ragged at the edges and patchy where few feet pass.
	float reach = mix(0.75, 1.7, wear) * mix(0.8, 1.25, slow.b);
	float body = smoothstep(reach + 1.0, reach - 0.7, ax + (nm.g - 0.5) * 1.7 + (nf.r - 0.5) * 1.1);
	float patchy = smoothstep(0.0, 0.55, wear + (nf.g - 0.45) * 1.1);
	// Grass holds on along the middle of cart trails.
	float cart = smoothstep(0.55, 0.8, wear) * smoothstep(0.25, 0.6, slow.g + 0.1);
	float crown = cart * smoothstep(0.52, 0.14, ax + (nm.r - 0.5) * 0.4) * smoothstep(0.3, 0.5, nm.b + nf.r * 0.2 - 0.05);
	float amt = body * patchy * (1.0 - crown * 0.92) * smoothstep(-0.25, 0.35, p.y);
	return vec4(amt, x, cart, smoothstep(0.32, 0.62, nf.b + 0.1));
}

Surf trail_blend(Surf s, Surf d, vec4 trail, vec3 p, float detail, float far) {
	float ax = abs(trail.y);
	float cart = trail.z;
	float broken = trail.w;
	// The earth keeps half the colour of the land it crosses (ash), and nearly
	// all of it where the land itself is what lies on the road: snow, red sand.
	float lum = dot(s.albedo, vec3(0.299, 0.587, 0.114));
	float dl = dot(d.albedo, vec3(0.299, 0.587, 0.114));
	float own = max(smoothstep(0.35, 0.6, lum), smoothstep(0.08, 0.22, s.albedo.r - s.albedo.g));
	vec3 land = mix(vec3(lum), s.albedo, mix(0.6, 0.95, own)) * mix((0.55 + dl) * 0.95, 0.72 + dl * 0.4, own);
	// Black sand and cinder are trodden paler, salt and snow are trodden grey:
	// never a strip of somebody else's earth laid across them.
	float black = smoothstep(0.13, 0.045, lum);
	land = mix(land, s.albedo * (1.25 + dl) + vec3(0.012, 0.011, 0.010), black);
	land = mix(land, s.albedo * vec3(0.74, 0.73, 0.72) * (0.8 + dl * 0.4), smoothstep(0.5, 0.75, lum));
	d.albedo = mix(d.albedo * trail_tint, land, max(mix(0.45, 0.92, own), black * 0.92));

	// Two shallow wheel ruts, soft and uneven, each fading in and out by itself;
	// on footpaths one hollow. Stone comes through in places and carries no rut.
	vec4 along = textureLod(noise_tex, p.xz / 6.3 + sign(trail.y) * 0.37, 1.0);
	float bed = smoothstep(0.56, 0.70, textureLod(noise_tex, p.xz / 17.0, 0.0).b + (along.g - 0.5) * 0.25);
	float wide = mix(0.24, 0.42, along.r);
	float rut_x = ax - 0.8 - (along.b - 0.5) * 0.22;
	float rut = trail_bell(rut_x, wide) * cart * broken * smoothstep(0.25, 0.55, along.g + 0.1) * (1.0 - bed);
	float hollow = trail_bell(ax, 0.6) * (1.0 - cart);
	d.albedo *= mix(vec3(1.0), vec3(0.70, 0.64, 0.58), max(rut, hollow * broken * 0.45));
	d.height = clamp(d.height - rut * 0.08, 0.0, 1.0);
	// Loose stones pressed into the surface.
	// (the cells are straight-edged, so they are kept to a hand's breadth and torn by the finer noise)
	vec2 grit = textureLod(noise_tex, p.xz / 0.9, 0.0).rb;
	float stone = smoothstep(0.76 - bed * 0.2, 0.86 - bed * 0.14, textureLod(noise_tex, p.xz / 1.37 + (grit - 0.5) * 0.05, 0.0).a - abs(grit.x - 0.5) * 0.2) * (1.0 - rut) * detail;
	d.albedo = mix(d.albedo, mix(vec3(dot(d.albedo, vec3(0.333))) * 1.35 + 0.03, d.albedo * 1.12, own * 0.8), stone * 0.5);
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
			float slope = -rut * rut_x / wide * 0.4 * detail;
			d.n = normalize(d.n + vec3(across.x, 0.0, across.y) * slope);
		}
	}
	return hblend(s, d, trail.x, 0.2);
}
