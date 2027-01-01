shader_type spatial;
// The Wall: weapon surfaces. Same soft toon light as toon_soft (shared
// include), plus the detail that makes a weapon read as a crafted thing at
// a glance:
//   metal  - a painted sky/horizon/ground reflection (the classic stylised
//            sword sheen), brushed streaks along the blade, a bright honed
//            edge from vertex colour, optional pattern-weld, wear and rust
//   wood   - long grain and the odd knot along grain_axis
//   wrap   - a spiral leather or cord wrap with dark seams (grips)
//   plain  - bone, stone, horn: soft speckle only
// Plus etched runes (glowing glyphs along the blade or round a haft) and a
// travelling glint sweep, both off unless the weapon is epic or legendary.
// Everything works in the weapon's own space (no UVs needed), so it stays
// glued to the model however the weapon swings.
render_mode cull_back, depth_draw_opaque;

#include "res://art/shaders/include/style_noise.gdshaderinc"

group_uniforms surface;
uniform vec4 base_color : source_color = vec4(0.66, 0.69, 0.74, 1.0);
uniform bool use_vertex_color = true;
// 0 metal, 1 wood, 2 wrap, 3 plain
uniform int surface_kind = 0;
// Direction the grain, brushing and runes run along, in weapon space.
uniform vec3 grain_axis = vec3(0.0, 1.0, 0.0);
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 16.0) = 0.0;
uniform float paint_strength : hint_range(0.0, 1.0) = 0.06;
uniform float paint_scale : hint_range(0.01, 40.0) = 9.0;

group_uniforms metal;
uniform float reflect_strength : hint_range(0.0, 1.5) = 0.75;
uniform vec4 sky_color : source_color = vec4(0.86, 0.93, 1.0, 1.0);
uniform vec4 horizon_color : source_color = vec4(1.0, 0.97, 0.88, 1.0);
uniform vec4 ground_color : source_color = vec4(0.32, 0.3, 0.36, 1.0);
uniform float brush_strength : hint_range(0.0, 1.0) = 0.18;
// Brightens the honed strip (vertex colour near white).
uniform float edge_glint : hint_range(0.0, 2.0) = 0.6;
// Wavy pattern-welded lines (wallsteel, darksteel).
uniform float pattern_strength : hint_range(0.0, 1.0) = 0.0;
// Patchy pitting and stains (iron, rust).
uniform float wear_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 wear_color : source_color = vec4(0.42, 0.26, 0.16, 1.0);

group_uniforms wood_and_wrap;
uniform float grain_strength : hint_range(0.0, 1.0) = 0.35;
uniform float wrap_turns_per_m : hint_range(5.0, 120.0) = 55.0;
uniform float wrap_seam : hint_range(0.0, 1.0) = 0.55;

group_uniforms runes;
uniform bool rune_enabled = false;
uniform vec4 rune_color : source_color = vec4(0.3, 0.95, 0.85, 1.0);
uniform float rune_energy : hint_range(0.0, 16.0) = 2.5;
// Range along grain_axis that carries runes. rune_mirror uses |u| (bows).
uniform float rune_u0 = 0.1;
uniform float rune_u1 = 0.6;
uniform bool rune_mirror = false;
// Flat strip (blades) of rune_half_width across "rune_side" or, with
// rune_wrap, a band that goes all the way round a haft.
uniform bool rune_wrap = false;
uniform vec3 rune_side = vec3(1.0, 0.0, 0.0);
uniform float rune_half_width = 0.012;
uniform float rune_cell = 0.03;
uniform float rune_seed = 0.0;
// 0 = steady, 1 = breathes strongly.
uniform float rune_pulse : hint_range(0.0, 1.0) = 0.35;
// Runes cut into the surface even when unlit (dark engraving), 0..1.
uniform float rune_engrave : hint_range(0.0, 1.0) = 0.5;

group_uniforms sweep;
// A bright glint that runs from grip to tip every sweep_period seconds.
uniform float sweep_strength : hint_range(0.0, 4.0) = 0.0;
uniform vec4 sweep_color : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float sweep_period = 3.5;
uniform float sweep_u0 = 0.0;
uniform float sweep_u1 = 1.0;
group_uniforms ornament;
// Surface ornament, one per material: 0 none, 1 vine scroll, 2 knotwork
// (both in a strip of orn_half_w along the grain axis), 3 scales, 4 hammer
// marks, 5 cracks, 6 stars. orn_energy > 0 makes the lines glow; orn_fill
// inlays them with orn_color; orn_dark cuts them into the surface.
uniform int orn_kind = 0;
uniform vec4 orn_color : source_color = vec4(0.85, 0.66, 0.3, 1.0);
uniform float orn_fill : hint_range(0.0, 1.0) = 0.0;
uniform float orn_dark : hint_range(0.0, 1.0) = 0.5;
uniform float orn_energy : hint_range(0.0, 16.0) = 0.0;
uniform float orn_scale = 30.0;
uniform float orn_u0 = -10.0;
uniform float orn_u1 = 10.0;
uniform float orn_half_w = 0.012;
uniform float orn_x = 0.0;
uniform bool orn_wrap = false;
group_uniforms;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

varying vec3 v_obj;
varying vec3 v_obj_n;

void vertex() {
	v_obj = VERTEX;
	v_obj_n = NORMAL;
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / max(dot(ba, ba), 1e-6), 0.0, 1.0);
	return length(pa - ba * h);
}

// One glyph in a cell, q in -1..1 (x across, y along). Each glyph is a
// vertical stave plus a few of eight branch strokes picked by hash, which
// reads as an old runic alphabet without being any real one.
float glyph(vec2 q, float id) {
	float d = 10.0;
	d = min(d, seg_dist(q, vec2(0.0, -0.8), vec2(0.0, 0.8)));
	for (int k = 0; k < 8; k++) {
		float h = sn_hash(vec2(id, float(k) * 7.31 + rune_seed));
		if (h < 0.62) continue;
		vec2 a; vec2 b;
		if (k == 0) { a = vec2(0.0, 0.8); b = vec2(0.6, 0.35); }
		else if (k == 1) { a = vec2(0.0, 0.8); b = vec2(-0.6, 0.35); }
		else if (k == 2) { a = vec2(0.0, 0.1); b = vec2(0.6, -0.35); }
		else if (k == 3) { a = vec2(0.0, 0.1); b = vec2(-0.6, -0.35); }
		else if (k == 4) { a = vec2(-0.55, 0.0); b = vec2(0.55, 0.0); }
		else if (k == 5) { a = vec2(0.0, -0.3); b = vec2(0.55, -0.8); }
		else if (k == 6) { a = vec2(0.6, 0.35); b = vec2(0.6, -0.35); }
		else { a = vec2(-0.6, 0.35); b = vec2(0.0, -0.2); }
		d = min(d, seg_dist(q, a, b));
	}
	return d;
}

// Nearest and second nearest cell distance, and the cell's own number.
vec3 cells(vec2 p) {
	vec2 ip = floor(p);
	float d1 = 9.0;
	float d2 = 9.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = ip + vec2(float(x), float(y));
			vec2 o = vec2(sn_hash(g), sn_hash(g + 17.3));
			float d = length(g + 0.15 + o * 0.7 - p);
			if (d < d1) { d2 = d1; d1 = d; id = sn_hash(g + 5.1); }
			else if (d < d2) { d2 = d; }
		}
	}
	return vec3(d1, d2, id);
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 ax = normalize(grain_axis);
	float u = dot(v_obj, ax);
	vec3 perp = v_obj - ax * u;
	vec3 c = base_color.rgb;
	float vc = 1.0;
	if (use_vertex_color) {
		c *= COLOR.rgb;
		vc = COLOR.r;
	}
	// Painterly breakup in weapon space, at a scale that suits small props.
	float n = sn_triplanar(v_obj * paint_scale, normalize(v_obj_n));
	v_paint = n;
	c *= 1.0 + (n - 0.5) * 2.0 * paint_strength;

	vec3 emit = emission_color.rgb * emission_energy;
	vec3 wr = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;

	if (surface_kind == 0) {
		// Brushed streaks along the blade.
		float across = dot(perp, vec3(1.0, 0.0, 0.0)) + perp.z * 0.7;
		float streak = sn_noise(vec2(across * 900.0, u * 6.0));
		c *= 1.0 + (streak - 0.5) * brush_strength;
		if (pattern_strength > 0.0) {
			float w = sin(across * 520.0 + sn_fbm(vec2(u * 18.0, across * 40.0)) * 9.0 + u * 30.0);
			c *= 1.0 + w * 0.12 * pattern_strength;
		}
		if (wear_strength > 0.0) {
			float pit = sn_fbm(v_obj.xy * 55.0 + v_obj.z * 31.0);
			float stain = smoothstep(0.52, 0.7, pit) * wear_strength;
			c = mix(c, wear_color.rgb * (0.8 + pit * 0.4), stain * (1.0 - smoothstep(0.9, 1.0, vc) * 0.7));
		}
		// Stylised environment: sky above, a hot horizon line, dark ground.
		float y = wr.y;
		vec3 env = mix(ground_color.rgb, horizon_color.rgb, smoothstep(-0.35, -0.02, y));
		env = mix(env, sky_color.rgb, smoothstep(0.02, 0.5, y));
		float hy = y * 9.0;
		float hline = exp(-hy * hy);
		env += horizon_color.rgb * hline * 0.6;
		c = mix(c, c * env * 1.12, clamp(reflect_strength, 0.0, 1.0));
		// Honed edge: the near-white vertex colour strip catches light.
		float edge = smoothstep(0.9, 1.0, vc);
		c += vec3(edge * edge_glint * 0.18);
		emit += horizon_color.rgb * hline * reflect_strength * (0.05 + edge * 0.12 * edge_glint);
	} else if (surface_kind == 1) {
		// Long grain with darker late-wood lines and the odd knot.
		float ang = atan(perp.x, perp.z + 1e-5);
		float r = length(perp);
		float g = sn_fbm(vec2(ang * 3.0 + r * 300.0, u * 7.0));
		float lines = smoothstep(0.55, 0.75, fract(g * 6.0 + u * 2.0));
		c *= 1.0 - lines * grain_strength * 0.45 + (g - 0.5) * grain_strength * 0.4;
		float knot = smoothstep(0.82, 0.95, sn_noise(vec2(u * 9.0, ang * 1.3)));
		c *= 1.0 - knot * grain_strength * 0.5;
	} else if (surface_kind == 2) {
		// Spiral wrap: overlapping bands with dark seams, softly rounded.
		float ang = atan(perp.x, perp.z + 1e-5) / TAU;
		float s = fract(u * wrap_turns_per_m + ang);
		float band = sin(s * PI);
		float seam = smoothstep(0.0, 0.12, s) * smoothstep(1.0, 0.86, s);
		c *= mix(1.0 - wrap_seam, 1.0, seam) * (0.86 + band * 0.22);
		c *= 1.0 + (sn_noise(vec2(u * 400.0, ang * 60.0)) - 0.5) * 0.12;
	} else {
		float sp = sn_noise(v_obj.xy * 160.0 + v_obj.z * 97.0);
		c *= 1.0 + (sp - 0.5) * 0.18;
	}

	if (orn_kind > 0 && u > orn_u0 && u < orn_u1) {
		float line = 0.0;
		if (orn_kind <= 2) {
			float ox = orn_wrap ? atan(perp.x, perp.z + 1e-5) * max(length(perp), 1e-4) : dot(perp, normalize(rune_side)) - orn_x;
			float x = ox / orn_half_w;
			float s = u * orn_scale;
			float ends = smoothstep(orn_u0, orn_u0 + 0.01, u) * (1.0 - smoothstep(orn_u1 - 0.01, orn_u1, u));
			if (abs(x) < 1.05) {
				if (orn_kind == 1) {
					float d = abs(x - 0.45 * sin(s * PI));
					float side = mod(floor(s), 2.0) * 2.0 - 1.0;
					vec2 q = vec2(x - side * 0.42, (fract(s) - 0.5) * 2.0);
					float rr = length(q);
					float spiral = abs(rr - 0.32 - 0.14 * sin(atan(q.y, q.x) * 0.5));
					d = min(d, spiral);
					d = min(d, abs(length(q * vec2(1.0, 1.5)) - 0.05));
					line = 1.0 - smoothstep(0.07, 0.15, d);
				} else {
					float a = abs(x - 0.6 * sin(s * PI));
					float b = abs(x + 0.6 * sin(s * PI));
					float over = step(1.0, mod(s + 0.5, 2.0));
					float la = 1.0 - smoothstep(0.1, 0.18, a);
					float lb = 1.0 - smoothstep(0.1, 0.18, b);
					la *= mix(1.0, smoothstep(0.2, 0.32, b), over);
					lb *= mix(smoothstep(0.2, 0.32, a), 1.0, over);
					line = max(la, lb);
				}
				line = max(line, 1.0 - smoothstep(0.03, 0.08, abs(abs(x) - 0.94)));
			}
			line *= ends;
		} else {
			vec2 p2 = orn_wrap ? vec2(atan(perp.x, perp.z + 1e-5) * max(length(perp), 0.01), u) : vec2(v_obj.x + v_obj.z * 0.6, v_obj.y + v_obj.z * 0.35);
			p2 *= orn_scale;
			if (orn_kind == 3) {
				float row = floor(p2.y);
				vec2 f = vec2(fract(p2.x + 0.5 * mod(row, 2.0)) - 0.5, fract(p2.y));
				float d = length(vec2(f.x * 1.5, f.y - 0.35));
				float edge = smoothstep(0.5, 0.72, d);
				c *= mix(1.12, 0.5, edge) * (0.8 + 0.3 * f.y);
				line = edge;
			} else if (orn_kind == 4) {
				vec3 v = cells(p2);
				c *= 0.84 + 0.3 * v.x + (v.z - 0.5) * 0.22;
				line = 0.0;
			} else if (orn_kind == 5) {
				vec3 v = cells(p2 + sn_noise(p2 * 1.7) * 0.6);
				float vein = sn_noise(p2 * 0.55 + 3.0);
				line = (1.0 - smoothstep(0.02, 0.03 + 0.12 * vein, v.y - v.x)) * smoothstep(0.32, 0.58, vein);
			} else {
				vec3 v = cells(p2);
				float tw = 0.55 + 0.45 * sin(TIME * (1.0 + v.z * 2.5) + v.z * 40.0);
				line = (1.0 - smoothstep(0.02, 0.05 + v.z * 0.12, v.x)) * tw * step(0.35, v.z);
			}
		}
		c = mix(c, c * 0.3, line * orn_dark * (1.0 - orn_fill));
		c = mix(c, orn_color.rgb, line * orn_fill);
		emit += orn_color.rgb * line * orn_energy * (0.85 + 0.15 * sin(TIME * 1.7 + u * 9.0));
	}

	// Etched runes.
	if (rune_enabled) {
		float uu = rune_mirror ? abs(u) : u;
		if (uu > rune_u0 && uu < rune_u1) {
			float across;
			float half_w;
			if (rune_wrap) {
				float r = max(length(perp), 1e-4);
				across = atan(dot(perp, normalize(rune_side)), dot(perp, normalize(cross(ax, rune_side))) + 1e-5) * r;
				half_w = rune_cell * 0.42;
			} else {
				across = dot(perp, normalize(rune_side));
				half_w = rune_half_width;
			}
			float cell_u = (uu - rune_u0) / rune_cell;
			float id = floor(cell_u);
			float wrap_w = rune_cell * 1.1;
			float wrap_id = rune_wrap ? floor(across / wrap_w + 50.0) : 0.0;
			vec2 q = vec2(rune_wrap ? (fract(across / wrap_w) * 2.0 - 1.0) : across / max(half_w, 1e-4),
				fract(cell_u) * 2.0 - 1.0);
			q.y *= 1.25;
			float d = glyph(q, id + wrap_id * 13.0);
			float fade_ends = smoothstep(rune_u0, rune_u0 + rune_cell, uu) * (1.0 - smoothstep(rune_u1 - rune_cell, rune_u1, uu));
			float inside = (rune_wrap || abs(q.x) < 1.0) ? 1.0 : 0.0;
			float line = (1.0 - smoothstep(0.1, 0.2, d)) * fade_ends * inside;
			float halo = (1.0 - smoothstep(0.1, 0.6, d)) * fade_ends * inside;
			float breathe = 1.0 - rune_pulse * 0.5 + rune_pulse * 0.5 * sin(TIME * 2.2 + id * 0.7);
			c = mix(c, c * 0.35, line * rune_engrave);
			emit += rune_color.rgb * (line + halo * (rune_wrap ? 0.08 : 0.25)) * rune_energy * breathe;
		}
	}

	// Travelling glint.
	if (sweep_strength > 0.0) {
		float t = fract(TIME / sweep_period);
		float pos = mix(sweep_u0 - 0.2, sweep_u1 + 0.2, t * 1.6);
		float sd = (u - pos + perp.x * 0.6) * 42.0;
		float k = exp(-sd * sd);
		emit += sweep_color.rgb * k * sweep_strength * 0.45 * step(t, 0.625);
	}

	ALBEDO = clamp(c, 0.0, 1.0);
	EMISSION = emit;
}      // FIRST_PASS
}
