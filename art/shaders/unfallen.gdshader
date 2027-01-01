shader_type spatial;
// The Unfallen: a wave of light that stopped before it broke. One opaque draw,
// seen from the whole land beyond (scripts/beyond/unfallen/unfallen.gd).
// The mesh carries how thin the wave is at each point (COLOR.r), its foam
// (COLOR.g) and how open it is to the sky (COLOR.b); COLOR.a is 0 on a loose drop. UV runs along the crest and
// along the flow, in hundreds of metres. Light from the far side comes through
// where it is thin. Deep inside it is still the day it happened: old daylight
// drifts there, and what the wave carried hangs in the dark.
// It does its own haze, so no region's fog can swallow it.
render_mode cull_disabled, fog_disabled, shadows_disabled, specular_disabled, diffuse_lambert;

uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;

group_uniforms water;
uniform vec3 deep_color : source_color = vec3(0.010, 0.050, 0.105);
uniform vec3 body_color : source_color = vec3(0.025, 0.215, 0.285);
uniform vec3 thin_color : source_color = vec3(0.32, 0.84, 0.74);
uniform vec3 edge_color : source_color = vec3(1.0, 0.86, 0.56);
uniform vec3 foam_color : source_color = vec3(0.90, 0.95, 0.95);
group_uniforms living;
// All set by unfallen.gd.
uniform float night = 0.0;            // 0 day .. 1 deep night
uniform float wet = 0.0;              // rain or snow coming down on it
uniform float slip = 0.0;             // 0..1: the pulse of the daily slip, foot to lip
uniform float slip_glow = 0.0;
uniform float flow_time = 0.0;        // seconds, runs very slowly
// The day it holds (tools/unfallen/held_day.gd): roofs, trees, bridges, hung in
// old daylight. Laid behind the face, seen by parallax. rect = x0, y0, x1, y1 (world).
uniform sampler2D held_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable, hint_default_black;
uniform vec4 held_rect = vec4(-700.0, 210.0, 440.0, 1130.0);
uniform float held_deep = 110.0;
uniform vec3 old_day : source_color = vec3(1.0, 0.66, 0.30);
uniform float old_day_strength = 1.0;
group_uniforms haze;
#include "res://art/shaders/include/unfallen_air.gdshaderinc"
uniform vec3 sun_dir = vec3(0.0, 0.7, -0.7);        // toward the sun or the moon
uniform vec3 sun_light = vec3(1.0);                 // its colour times strength

varying vec3 v_world;
varying vec3 v_normal;

void vertex() {
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	if (COLOR.a < 0.5) {      // seen from afar the big ones are torn, not balls
		vec3 q = v_world * 0.31;
		VERTEX += NORMAL * (sin(q.y * 1.7 + q.x) + sin(q.z * 2.3 - q.y * 0.8) + sin(q.x * 2.9 + q.z)) * smoothstep(250.0, 900.0, length(CAMERA_POSITION_WORLD - v_world));
	}
}

vec4 nz(vec2 uv) { return texture(noise_tex, uv); }

float hash2(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// Water drawn into threads along the flow. w = threads per 100 m.
float threads(vec2 uv, float w, float stretch) {
	// Bent by the broad part of the noise only: its fine part would make them wriggle up close.
	float broad = log2(float(textureSize(noise_tex, 0).x) / 10.0);
	vec2 bend = (textureLod(noise_tex, uv * vec2(0.31, 0.12), broad).rg - 0.5) * 0.9;
	// Each strand starts at its own height, or their ends would line up in rows.
	float x = uv.x + bend.x * 0.16;
	float start = textureLod(noise_tex, vec2(x * w * 0.23, 0.37), broad - 2.0).g * 2.6;
	return nz(vec2(x * w, uv.y * w / stretch + bend.y * 0.6 + start)).r;
}

// One field of motes hanging at a depth: small round lights, `cell` metres apart.
float motes(vec2 m, float cell, float px, float seed) {
	vec2 g = m / cell;
	vec2 id = floor(g);
	vec2 f = fract(g) - 0.5;
	float h = hash2(id + seed);
	vec2 at = (vec2(hash2(id + seed + 7.1), hash2(id + seed + 3.7)) - 0.5) * 0.7;
	float r = max(0.055, px / cell * 0.75);           // never smaller than a pixel...
	float keep = min(1.0, (0.055 * 0.055) / (r * r) * 5.0);   // ...but dimmer
	float tw = 0.7 + 0.3 * sin(flow_time * (0.6 + h * 1.4) + h * 40.0);
	return smoothstep(r, r * 0.25, length(f - at)) * step(0.62, h) * keep * tw * (0.4 + 0.6 * h);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 n = normalize(v_normal);
	float n_front = smoothstep(0.05, 0.45, n.z);   // the face looks south
	vec3 to_eye = CAMERA_POSITION_WORLD - v_world;
	float dist = length(to_eye);
	vec3 v = to_eye / dist;
	if (dot(n, v) < 0.0) {
		n = -n;
	}
	float px = max(length(dFdx(v_world)), length(dFdy(v_world)));   // metres per pixel
	vec2 uv = UV;
	float thin = COLOR.r;
	float foam = COLOR.g * mix(1.0, 0.25 + 0.75 * smoothstep(0.36, 0.62, nz(UV * vec2(1.7, 0.47) + 0.13).r), 0.85 * smoothstep(700.0, 1700.0, dist));      // torn in great pieces: from afar it was one white stripe
	float open = COLOR.b;

	// --- relief: threads and ripples along the flow, as slopes across it.
	float e = 0.004;
	float near_mid = 1.0 - smoothstep(1.5, 9.0, px);
	float near_fine = 1.0 - smoothstep(0.08, 0.6, px);
	float t0 = threads(uv, 5.0, 16.0);
	float sx = threads(uv + vec2(e, 0.0), 5.0, 16.0) - t0;
	float comb = 0.65 * smoothstep(350.0, 1300.0, dist);      // hundreds of even threads from afar look like combed hair
	t0 = mix(t0, 0.46, comb);
	sx *= 1.0 - comb;
	float m0 = nz(uv * vec2(19.0, 1.7)).g;
	float mx = nz((uv + vec2(e * 0.4, 0.0)) * vec2(19.0, 1.7)).g - m0;
	vec3 along = normalize(cross(n, vec3(0.0, 0.05, 1.0)) + vec3(1e-4, 0.0, 0.0));   // roughly east
	along = along.x < 0.0 ? -along : along;
	// What one can stand on lies calmer than the face, and shows its colour.
	float calm = smoothstep(0.35, 0.85, n.y) * (1.0 - smoothstep(0.15, 1.2, px));
	vec3 bent = n - along * (sx * 3.6 + mx * 2.2) * near_mid * (1.0 - 0.75 * calm);
	if (near_fine > 0.0) {
		vec2 q = uv * 100.0 / 2.6;
		float f0 = nz(q).b;
		float fx = nz(q + vec2(0.02, 0.0)).b - f0;
		float fy = nz(q + vec2(0.0, 0.02)).b - f0;
		vec3 down = cross(along, n);
		bent -= (along * fx + down * fy) * 1.6 * near_fine * (1.0 - 0.80 * calm);
	}
	n = normalize(bent);
	float facing = clamp(dot(n, v), 0.0, 1.0);

	// --- the body: dark and deep where the wave is thick, clear where thin.
	float veil = clamp(thin * (0.62 + 0.76 * t0) + (t0 - 0.5) * 0.10 + (m0 - 0.5) * 0.05, 0.0, 1.0);
	vec3 col = mix(deep_color, body_color, smoothstep(0.02, 0.30, veil));
	float aloft = smoothstep(700.0, 1000.0, v_world.y);     // the foot stays dark and deep
	col = mix(col, mix(body_color, thin_color, 0.40 + 0.35 * t0) * 0.72, calm * 0.85 * aloft);
	float bright = clamp(dot(sun_light, vec3(0.33)), 0.0, 2.0);

	// Skylight on it, soft and from above.
	float up = n.y * 0.5 + 0.5;
	vec3 sky_fill = mix(haze_color * 0.55, sky_top * 0.7 + haze_color * 0.5, up) * mix(0.35, 1.0, open);
	// Orange light on blue water is brown: at sunset the water keeps most of its own colour, and the fire goes to its edges.
	float ember = smoothstep(0.95, 1.7, haze_color.r / max(haze_color.b, 0.01)) * (1.0 - night);
	sky_fill = mix(sky_fill, dot(sky_fill, vec3(0.30, 0.45, 0.25)) * vec3(0.72, 1.0, 1.25), 0.62 * ember);
	vec3 lit = col * (sky_fill * 1.9 + sun_light * max(dot(n, sun_dir), 0.0) * 0.55);

	// Sun through the water: strongest looking toward it.
	float toward = pow(clamp(dot(-v, sun_dir) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	float through = smoothstep(0.05, 0.85, veil);
	vec3 glow = mix(body_color * 1.7, thin_color, smoothstep(0.12, 0.5, veil));
	glow = mix(glow, edge_color, smoothstep(0.55, 0.95, veil) * 0.75);
	lit += glow * through * sun_light * (0.16 + 0.62 * toward);
	lit += glow * through * sky_fill * 0.5;
	// It was light once, and has not quite stopped: by night it shows its own edge.
	// The light sits in the threads and the thin places and dies in the thick water: spread evenly it was a flat green cut-out.
	float swell = nz(uv * vec2(0.83, 0.19)).r * 0.65 + nz(uv * vec2(1.9, 0.31) + 0.4).g * 0.35;
	float pool = 0.18 + 0.82 * smoothstep(0.34, 0.66, swell);
	lit += night * pool * (glow * through * 0.15 + mix(body_color, thin_color, 0.25) * (0.025 + 0.42 * t0 * t0 * t0) + foam_color * foam * 0.07 + mix(thin_color, edge_color, 0.35) * pow(1.0 - facing, 3.0) * 0.22 * (0.4 + thin));
	// Underfoot that day's gold shows through, in drifts.
	lit += calm * aloft * old_day * (0.05 + 0.42 * smoothstep(0.42, 0.72, nz(uv * 100.0 / 21.0 + 0.3).r) * (0.5 + 0.5 * t0)) * mix(1.0, 0.45, night) * 0.8;
	// By day the foot shows the same long threads, paler, with the sky in them.
	lit += (1.0 - night) * (1.0 - smoothstep(180.0, 520.0, v_world.y)) * mix(body_color, thin_color, 0.35) * (0.05 + mix(0.85, 0.30, smoothstep(500.0, 1500.0, dist)) * t0 * t0 * t0 * t0) * clamp(0.35 + bright, 0.0, 1.0);
	// From afar the threads run together, and the great swells in its back show.
	lit *= mix(1.0, 0.35 + 1.3 * smoothstep(0.30, 0.70, swell), 0.75 * smoothstep(700.0, 1900.0, dist) * (1.0 - n_front * 0.6));
	// From afar by day: deep water under a white crest, or it is lost against the sky.
	float offing = (1.0 - night) * smoothstep(900.0, 2000.0, dist);
	float white = smoothstep(0.25, 0.75, foam);
	lit = mix(lit, lit * mix(vec3(0.42, 0.56, 0.62), vec3(1.0), white) + foam_color * white * 0.22 * clamp(0.3 + bright, 0.0, 1.2), offing);
	// From far off that light is all one sees of it: a pale fire standing over the mountains.
	float afar = night * smoothstep(800.0, 2100.0, dist);
	float high = smoothstep(380.0, 1270.0, v_world.y);
	float curtain = 0.55 + 0.9 * smoothstep(0.30, 0.75, t0);
	lit += afar * pool * (mix(body_color, thin_color, 0.30 + 0.35 * high) * (0.02 + 0.20 * high * high) * curtain * curtain
			+ mix(thin_color, edge_color, 0.30) * (pow(1.0 - facing, 2.5) * 0.45 + 0.22 * foam * high));

	// --- what is inside. Looked at through the surface, so it slides past
	// behind it as you walk.
	vec3 tan_v = v - n * dot(v, n);
	vec2 slide = vec2(dot(tan_v, along), dot(tan_v, cross(along, n))) / max(facing, 0.3);
	float thick = 1.0 - smoothstep(0.10, 0.75, veil);
	// The old daylight: slow warm fields far down.
	vec2 d1 = uv - slide * 0.55;
	float day_a = nz(d1 * vec2(0.23, 0.17) + vec2(flow_time * 0.00042, -flow_time * 0.0007)).r;
	float day_b = nz(d1 * vec2(0.61, 0.33) + vec2(-flow_time * 0.0005, -flow_time * 0.0011) + 0.37).g;
	float old = smoothstep(0.50, 0.86, day_a * 0.62 + day_b * 0.48) * thick * facing;
	lit += old_day * old * old_day_strength * mix(0.05, 0.10, night);
	// What it carried: the held day, a hundred metres in behind the face.
	float gold = 0.0;
	if (n_front > 0.0) {
		vec3 deep_at = v_world - v * held_deep / max(facing, 0.35);
		vec2 h_uv = vec2((deep_at.x - held_rect.x) / (held_rect.z - held_rect.x), 1.0 - (deep_at.y - held_rect.y) / (held_rect.w - held_rect.y));
		// The surface bends what is behind it.
		h_uv += vec2(sx * 0.045 * smoothstep(0.4, 2.2, px), (m0 - 0.5) * 0.004) * near_mid;
		h_uv += (nz(uv * 0.9 + flow_time * 0.0009).rg - 0.5) * 0.010;
		vec3 held = texture(held_tex, h_uv).rgb;
		vec2 rim = smoothstep(vec2(0.0), vec2(0.16, 0.12), h_uv) * smoothstep(vec2(1.0), vec2(0.84, 0.80), h_uv);
		float pulse = 0.82 + 0.18 * sin(flow_time * 0.21) + slip_glow * 0.8;
		float shown = rim.x * rim.y * n_front * (0.72 + 0.28 * smoothstep(0.25, 0.7, t0)) * pulse;
		lit = mix(lit, lit * 0.45, shown * smoothstep(0.02, 0.25, dot(held, vec3(0.4))));
		gold = shown * smoothstep(0.02, 0.25, dot(held, vec3(0.4)));
		lit += held * shown * old_day_strength * mix(1.05, mix(0.80, 0.30, smoothstep(600.0, 2000.0, dist)), night);
	}
	// Motes of the light it was made of.
	vec2 m1 = uv * 100.0;
	float stars = motes(m1 - slide * 9.0, 7.0, px, 1.0) * 0.8 + motes(m1 - slide * 26.0, 23.0, px, 5.0) + motes(m1 - slide * 60.0, 71.0, px, 9.0) * 1.4;
	stars *= (0.25 + 0.75 * smoothstep(0.35, 0.65, day_b)) * (1.0 - foam) * smoothstep(0.1, 0.5, facing);
	lit += mix(vec3(0.75, 0.93, 1.0), old_day, 0.45) * stars * mix(0.12, 1.5, night);

	// --- foam: torn, bright, along the lip and streaming off the crest.
	float torn = threads(uv + 0.5, 11.0, 5.0) * 0.6 + nz(uv * vec2(23.0, 9.0) + 0.21).r * 0.4;
	float fo = smoothstep(0.98 - foam, 1.20 - foam * 0.72, torn + 0.28);
	vec3 white_sky = mix(sky_fill, vec3(dot(sky_fill, vec3(0.30, 0.55, 0.15))), 0.6);   // foam is white, whatever the sky
	vec3 foam_lit = foam_color * (white_sky * 1.35 + sun_light * (max(dot(n, sun_dir), 0.0) * 0.55 + 0.30 * toward * smoothstep(0.2, 0.8, thin) + 0.05));
	foam_lit += night * mix(thin_color, foam_color, 0.35) * (0.03 + 0.21 * pool * smoothstep(0.35, 0.75, torn));      // by night it keeps its own light
	lit = mix(lit, foam_lit, fo * mix(0.85, 0.5, calm));

	// --- sheen: sky mirrored in the glassy skin, and the sun's track.
	float fres = 0.02 + 0.98 * pow(1.0 - facing, 5.0);
	vec3 r = reflect(-v, n);
	vec3 mirror = mix(haze_color, sky_top, smoothstep(-0.05, 0.7, r.y)) * mix(0.25, 1.0, open);
	lit = mix(lit, mirror, clamp(fres, 0.0, 0.8) * (1.0 - fo * 0.8) * (1.0 - 0.45 * calm));
	float spark = pow(max(dot(r, sun_dir), 0.0), 90.0);
	spark *= mix(1.0, 0.12, smoothstep(0.12, 0.9, px));      // finer than a pixel it is only grit
	lit += sun_light * spark * 0.55 * open * (1.0 - fo * 0.7);
	// Rain: rings of light where drops strike.
	if (wet > 0.01) {
		vec2 rp = uv * 100.0 / 3.0;
		vec2 ri = floor(rp);
		float rh = hash2(ri);
		float age = fract(flow_time * 0.7 + rh);
		float ring = abs(length(fract(rp) - 0.5) - age * 0.45);
		lit += (sky_fill + old_day * 0.3) * smoothstep(0.05, 0.0, ring) * (1.0 - age) * wet * near_fine;
		lit += sky_fill * wet * 0.10 * (0.5 + 0.5 * sin(flow_time * 3.0 + uv.x * 9.0)) * open;
	}
	// A loose drop is a ball of clear water: dark where one looks along its skin,
	// the sky small and upside down in its belly, one hard light on its shoulder.
	float drop = 1.0 - COLOR.a;
	if (drop > 0.5) {
		vec3 dn = normalize(v_normal);
		float df = clamp(dot(dn, v), 0.0, 1.0);
		float belly = clamp(0.5 - dn.y * 0.75, 0.0, 1.0);
		vec3 ball = mix(deep_color * 1.5, mix(body_color, thin_color, 0.45), smoothstep(0.25, 0.95, df)) * (0.35 + 0.65 * bright) * 0.9;
		ball += (haze_color * 0.75 + glow * sun_light * 0.25) * belly * belly * smoothstep(0.30, 0.75, df);
		vec3 lamp = normalize(v * 1.15 + normalize(vec3(sun_dir.x, max(sun_dir.y, 0.25), sun_dir.z)) + vec3(-0.25, 0.35, 0.0));
		ball += (white_sky + sun_light * 0.8 + night * thin_color * 0.6) * smoothstep(0.955, 0.985, dot(dn, lamp));
		ball += night * mix(body_color, thin_color, 0.4) * (0.15 + 0.5 * belly) * df;
		// From afar it is spray against the sky, not glass: no dark skin, no hard light.
		float mist = smoothstep(250.0, 900.0, dist);
		lit = mix(ball, sky_fill * mix(thin_color, vec3(1.0), 0.45) * 0.85 + foam_lit * 0.15, 0.80 * mist);
	}
	// The slip: light runs from the foot up to the lip.
	if (slip_glow > 0.001) {
		float where_ = v_world.y / 1340.0;
		float band = exp(-pow((where_ - slip * 1.25) * 7.0, 2.0));
		lit += mix(thin_color, old_day, 0.5) * (band * (0.35 + 0.9 * t0) + 0.06) * slip_glow;
	}

	// --- air between. Thin haze that never hides it; thicker low down.
	float low = exp(-max(v_world.y, 0.0) / 300.0);
	float fog = (1.0 - exp(-dist * haze_density * (1.0 + 3.2 * low))) * haze_max / 0.62 * 0.9;
	fog = min(fog, haze_max + 0.25 * low);
	vec3 air = haze_color * (1.0 + 0.35 * pow(clamp(dot(-v, sun_dir), 0.0, 1.0), 6.0) * bright);
	lit = mix(lit, dot(lit, vec3(0.45, 0.40, 0.15)) * vec3(0.30, 1.20, 1.75) * 1.45, 0.82 * ember * (1.0 - gold) * (1.0 - fo) * (1.0 - 0.7 * thin));
	air = mix(air, dot(air, vec3(0.33)) * vec3(0.95, 0.90, 1.15), 0.5 * ember);
	lit = mix(lit, air, clamp(fog * (1.0 - 0.35 * ember), 0.0, 0.92) * (1.0 - max(night, storm)));
	lit = mix(lit, sky_behind(-v), dark_air(dist, v_world.y, night));

	ALBEDO = vec3(0.0);
	EMISSION = lit;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}      // FIRST_PASS
}
