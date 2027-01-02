shader_type canvas_item;
// The land beyond the Wall, drawn in ink on parchment from its own heights, for whatever part of the sheet is looked
// at (scripts/ui/menus/ink_chart.gd). Nothing here is a picture of the land: strokes, trees and shorelines are placed
// by the pixel's place in the world, so they are sharp at every zoom, and finer ones come as you go closer. Every kind
// of mark has sizes that double; `near` and `far` are the two that show now, faded into each other by `turn`.

uniform vec2 centre;             // world x, z in the middle of the view
uniform float mpp = 4.0;         // metres a pixel
uniform vec2 view = vec2(1280.0, 720.0);      // pixels
uniform float ui = 1.0;          // how many pixels a line of one unit is wide
uniform vec2 sheet_pos;
uniform vec2 sheet_size;
uniform sampler2D heights : filter_linear_mipmap, repeat_disable;     // metres, one every 4 m, the first on sheet_pos
uniform sampler2D land : filter_linear, repeat_disable;       // rgb the ground's colour, a metres inside the rim (/4 + 128)
uniform sampler2D marks : filter_linear, repeat_disable;      // metres to the shore (root * 6 + 128), woods, metres into the Wall (/2 + 128), open ground
uniform sampler2D kind : filter_nearest, repeat_disable;      // BeyondWorldGen.Biome
uniform sampler2D stamps : filter_linear_mipmap, repeat_disable;      // tools/map/draw_stamps.py

vec2 on_sheet(vec2 w) { return (w - sheet_pos) / sheet_size; }
float high(vec2 w, float lod) { return textureLod(heights, (w - sheet_pos + 2.0) / sheet_size, lod).r; }
// Curved between the samples (B-spline): no facets however close.
float curved(vec2 w) {
	vec2 size = sheet_size / 4.0;
	vec2 p = (w - sheet_pos) / 4.0;
	vec2 i = floor(p), f = p - i;
	vec2 a = (1.0 - f) * (1.0 - f) * (1.0 - f) / 6.0, d = f * f * f / 6.0;
	vec2 b = 2.0 / 3.0 - 0.5 * f * f * (2.0 - f), c = 1.0 - a - b - d;
	vec2 s0 = a + b, s1 = c + d;
	vec2 t0 = (i - 0.5 + b / s0) / size, t1 = (i + 1.5 + d / s1) / size;
	return (textureLod(heights, t0, 0.0).r * s0.x + textureLod(heights, vec2(t1.x, t0.y), 0.0).r * s1.x) * s0.y
		+ (textureLod(heights, vec2(t0.x, t1.y), 0.0).r * s0.x + textureLod(heights, t1, 0.0).r * s1.x) * s1.y;
}

#define GRID 4.0
#include "ink_pen.gdshaderinc"

// The stamped drawings that stand on this spot, laid over each other from north to south. which: 0 trees, 1 marks of open ground.
void stamped(inout vec3 col, vec2 w, float cell, float show, int which) {
	vec2 q = w / cell, base = floor(q);
	for (int j = 0; j <= 2; j++) for (int i = -1; i <= 1; i++) {
		vec2 id = base + vec2(float(i), float(j));
		vec2 r = hash2(id + (which == 0 ? 0.0 : 131.0));
		vec2 c = id + 0.5 + (r - 0.5) * vec2(0.8, 0.7);
		vec2 at = on_sheet(c * cell);
		vec4 m = textureLod(marks, at, 0.0);
		float roll = hash(id + 19.7);
		if (m.r < 0.506) continue;      // nothing stands in the water
		if (which == 0 ? roll > m.g : (roll > 0.20 * m.a || m.g > 0.25)) continue;
		float big = which == 0 ? 1.55 + 0.45 * hash(id + 3.1) : 1.0;
		vec2 p = (q - c) / big;
		p = vec2(p.x + 0.5, p.y + 0.94);      // 0..1 in the drawing
		if (p.x <= 0.01 || p.x >= 0.99 || p.y <= 0.01 || p.y >= 0.99) continue;
		float k = floor(textureLod(kind, at, 0.0).r * 255.0 + 0.5);
		float n = floor(hash(id + 77.0) * 3.999) + (which == 0 ? 0.0 : 4.0);
		float lod = max(log2(160.0 * mpp / (cell * big)) - 0.35, 0.0);
		vec3 s = textureLod(stamps, (vec2(n, k) + p) / vec2(8.0, 12.0), min(lod, 4.0)).rgb;
		vec3 ground = textureLod(land, at, 0.0).rgb;
		float l = dot(ground, vec3(0.3, 0.59, 0.11));
		vec3 leaf = mix(PAPER * 0.92, PAPER * (ground / max(l, 0.08)) * 0.86, 0.50);
		col = mix(col, leaf * (0.42 + 0.72 * s.b), s.g * show * 0.96);
		col = mix(col, INK, s.r * show * (which == 0 ? 0.88 : 0.62));
	}
}

void fragment() {
	vec2 w = centre + (UV - 0.5) * view * mpp;
	float px = mpp * ui;      // metres a unit
	float afar = smoothstep(2.6, 5.0, px);      // the whole land in view: fewer, larger shapes
	vec2 at = on_sheet(w);
	vec4 m = textureLod(marks, at, 0.0);
	vec4 g = textureLod(land, at, 0.0);
	float inside = (g.a * 255.0 - 128.0) * 4.0;
	float to_shore = (m.r * 255.0 - 128.0) / 6.0;
	to_shore *= abs(to_shore);
	float into = (m.b * 255.0 - 128.0) * 2.0;

	float e = max(4.0, 1.6 * px), lod = max(log2(e / 5.0), 0.0);
	float h = mpp < 6.0 ? curved(w) : high(w, max(log2(mpp / 4.0), 0.0));
	bool close_by = mpp < 3.0;
	float hl, hr, hu, hd;
	if (close_by) { hl = curved(w - vec2(e, 0)); hr = curved(w + vec2(e, 0)); hu = curved(w - vec2(0, e)); hd = curved(w + vec2(0, e)); }
	else { hl = high(w - vec2(e, 0), lod); hr = high(w + vec2(e, 0), lod); hu = high(w - vec2(0, e), lod); hd = high(w + vec2(0, e), lod); }
	vec2 grad = vec2(hr - hl, hd - hu) / (2.0 * e);
	float steep = length(grad);
	// the broad shape of the hills, for the washes of shade
	float e2 = max(14.0, (5.0 - 1.5 * afar) * px), lod2 = log2(e2 / 4.0);
	vec2 broad = vec2(high(w + vec2(e2, 0), lod2) - high(w - vec2(e2, 0), lod2), high(w + vec2(0, e2), lod2) - high(w - vec2(0, e2), lod2)) / (2.0 * e2);
	float shade = dot(-broad, TO_SHADE) / sqrt(1.0 + dot(broad, broad));
	float shade_fine = dot(-grad, TO_SHADE) / sqrt(1.0 + dot(grad, grad));

	// parchment: blots, clouds of age, fibres
	float blot = rough(w / 900.0), blot2 = rough(w / 130.0 + 11.0);
	vec3 paper = PAPER * (0.90 + 0.10 * blot + 0.06 * (blot2 - 0.5));
	paper = mix(paper, paper * vec3(0.90, 0.80, 0.66), smoothstep(0.55, 0.85, blot) * 0.45);

	// thin washes of colour: no border between two of them is a hard one
	vec2 bleed = (vec2(rough(w / 70.0), rough(w / 70.0 + 23.0)) - 0.5) * 90.0;
	vec3 dye = vec3(0.0);
	for (int i = 0; i < 4; i++) dye += textureLod(land, on_sheet(w + bleed + 26.0 * vec2(i < 2 ? -1.0 : 1.0, i % 2 == 0 ? -1.0 : 1.0)), 0.0).rgb * 0.25;
	float l = dot(dye, vec3(0.3, 0.59, 0.11));
	vec3 tint = mix(dye / max(l, 0.10), vec3(1.0), 0.15);
	float wash = 0.30 + 0.24 * (blot2 - 0.5);
	vec3 col = paper * mix(vec3(1.0), tint, wash) * mix(0.70, 1.10, smoothstep(0.05, 0.75, l));
	// bare rock shows where it is steep: cold grey-brown
	float rocky = smoothstep(0.55, 1.1, steep);
	col = mix(col, paper * vec3(0.80, 0.76, 0.72), rocky * mix(0.55, 0.15, afar));
	// the brush has an edge: a lit side and a dark one, meeting along the ridge
	shade = mix(shade, 0.46 * smoothstep(0.10, 0.20, shade) + 0.14 * smoothstep(0.32, 0.42, shade) - 0.40 * smoothstep(0.08, 0.20, -shade), 0.50 + 0.35 * afar);
	col *= 1.0 - 0.38 * clamp(shade, 0.0, 1.0) - 0.16 * (1.0 - 0.8 * afar) * clamp(shade_fine, 0.0, 1.0);
	col = mix(col, col * vec3(1.04, 0.97, 0.88), clamp(shade, 0.0, 1.0));
	col += paper * (0.20 + 0.16 * afar) * clamp(-shade, 0.0, 1.0);

	// sizes that double
	float lv = log2(px * (9.0 + 3.0 * afar)), k = floor(lv), turn = smoothstep(0.30, 0.70, lv - k);
	float near = exp2(k), far = near * 2.0;

	bool sea = h < 0.0 && inside > 0.0;
	float ink = 0.0;
	if (!sea) {
		float a = strokes(w, near, 1.0 + 1.3 * afar), b = strokes(w, far, 1.0 + 1.3 * afar);
		ink = mix(a, b, turn) * 0.86;
		// where the land breaks over into a cliff: one line of the pen
		float r = max(6.0, (2.4 + 3.2 * afar) * px), rl = max(log2(r / 5.0), 0.0);
		float crest = (high(w, rl) * 4.0 - high(w + vec2(r, 0), rl) - high(w - vec2(r, 0), rl) - high(w + vec2(0, r), rl) - high(w - vec2(0, r), rl)) / r;
		float press = 0.55 + 0.9 * noise(w / (px * 14.0));
		float from_afar = smoothstep(0.75, 1.7, crest * press) * (0.35 + 0.4 * clamp(shade_fine + 0.4, 0.0, 1.0));
		float brow = abs(steep - 0.80) / max(length(vec2(dFdx(steep), dFdy(steep))), 0.0005);      // pixels from it
		float from_near = over(brow - (0.30 + 0.55 * press) * ui) * smoothstep(0.10, 0.40, crest) * smoothstep(0.50, 0.72, length(broad)) * smoothstep(0.25, 0.45, noise(w / (px * 30.0)) + 0.12);
		ink = max(ink, close_by ? mix(from_near, from_afar, smoothstep(1.4, 3.0, mpp)) : from_afar);
		col *= 1.0 - 0.28 * smoothstep(0.35, 1.3, -crest) * smoothstep(0.5, 3.0, mpp);      // gullies
	}

	// water: a flat cold wash, a firm shore, ripples drawn along it
	float coast = h / max(steep, 0.06) / px;      // units from the waterline
	if (sea) {
		float deep = smoothstep(-4.0, -170.0, to_shore);
		col = paper * mix(vec3(0.72, 0.80, 0.77), vec3(0.55, 0.66, 0.67), deep * 0.8 + 0.25 * (blot2 - 0.5));
		float off = -to_shore + (noise(w / (px * 22.0)) - 0.5) * 3.0 * px;
		float unit = mix(near, far, turn) * 0.9;
		if (mpp < 1.2) {      // close by they follow the bed of the water, which is finer than the distance kept
			float bed = max(length(vec2(dFdx(h), dFdy(h))), 0.0005);
			for (int i = 1; i <= 4; i++) {
				float f = float(i);
				float broken = smoothstep(0.30, 0.42, noise(w / (px * 24.0) + f * 7.0));
				ink = max(ink, over(abs(h + 0.55 * f * f) / bed - 0.42 * ui) * broken * (0.55 - 0.11 * f));
			}
		} else for (int i = 1; i <= 4; i++) {
			float f = float(i);
			float line = abs(off - unit * (f * f * 0.42 + f * 0.55)) / px;
			float broken = smoothstep(0.30, 0.42, noise(w / (px * 16.0) + f * 7.0));
			ink = max(ink, over((line - 0.42) * ui) * broken * (0.62 - 0.12 * f));
		}
		// small waves out in the open
		vec2 q = w / (far * 5.0), id = floor(q), r2 = hash2(id + 5.0);
		vec2 p = (q - id - 0.25 - 0.5 * r2) * far * 5.0 / px;
		if (r2.x + r2.y < 1.15 && deep > 0.35) ink = max(ink, over((abs(p.y + 1.7 * cos(p.x * 0.55)) - 0.45) * ui) * over((abs(p.x) - 9.0 - 4.0 * r2.x) * ui) * 0.5);
	} else if (inside > 0.0 && h < 60.0) {
		col = mix(col, paper * vec3(0.98, 0.93, 0.82), smoothstep(14.0, 2.0, to_shore) * 0.6);      // the strand
	}
	if (inside > 6.0 && h < 30.0 && h > -30.0)
		ink = max(ink, over((abs(coast + (noise(w / (px * 6.0)) - 0.5) * 0.9) - 0.85) * ui) * 0.95);

	// the Wall: dark rock, and its shadow on the land below
	if (inside > 0.0) {
		col *= 1.0 - 0.22 * smoothstep(-90.0, 0.0, into) * step(into, 0.0);
		col = mix(col, paper * mix(vec3(0.46, 0.38, 0.33), vec3(0.66, 0.57, 0.50), rough(w / 60.0)) * (1.0 - 0.3 * clamp(shade, 0.0, 1.0)), smoothstep(-0.5, 0.5, into / max(px, 4.0)));
		ink = max(ink, over((abs(into + (noise(w / 14.0) - 0.5) * 12.0) / px - 1.0) * ui) * 0.9);
	}
	col = mix(col, INK, clamp(ink, 0.0, 1.0) * 0.86);

	// woods and the small things of open ground
	if (inside > 0.0 && into < 30.0) {
		float tl = log2(px * 13.0), tk = floor(tl), tt = smoothstep(0.30, 0.70, tl - tk);
		float c1 = exp2(tk);
		if (c1 >= 6.0) {
			if (tt < 1.0) { stamped(col, w, c1 * 1.1, 1.0 - tt, 1); stamped(col, w, c1, 1.0 - tt, 0); }
			if (tt > 0.0) { stamped(col, w, c1 * 2.2, tt, 1); stamped(col, w, c1 * 2.0, tt, 0); }
		} else {
			stamped(col, w, 8.8, 1.0, 1);
			stamped(col, w, 8.0, 1.0, 0);
		}
	}

	// off the mountain: its cliffs sink into cloud
	if (inside < 40.0) {
		float puff = rough(w / vec2(520.0, 300.0)), puff2 = rough(w / vec2(150.0, 90.0) + 5.0);
		vec3 cloud = PAPER * mix(0.93, 1.10, puff * 0.7 + puff2 * 0.3);
		float fog = smoothstep(20.0, 230.0, -inside + (puff - 0.5) * 120.0);
		col = mix(col, cloud, fog);
		// the edge once more and once more, fainter each time, as old charts have it
		for (int i = 1; i <= 4; i++) {
			float f = float(i), off = 46.0 * f + 17.0 * f * f;
			float echo = abs(-inside - off + (rough(w / 210.0) - 0.5) * 30.0 * f) / max(px, 3.0);
			col = mix(col, INK, over((echo - 0.45) * ui) * (0.66 - 0.12 * f) * smoothstep(0.20, 0.40, noise(w / 190.0 + f * 9.0)));
		}
		col = mix(col, INK, over((abs(inside + (noise(w / 23.0) - 0.5) * 14.0) / px - 0.9) * ui) * 0.9);
	}
	// fibres of the sheet, and its burnt border
	col *= 0.972 + 0.05 * noise(vec2(UV * view / vec2(3.1, 1.3) / ui)) ;
	float burnt = smoothstep(260.0, -40.0, min(w.y - sheet_pos.y, sheet_pos.y + sheet_size.y - w.y) + 160.0 * (rough(w / 300.0) - 0.5));
	col = mix(col, col * vec3(0.62, 0.50, 0.38), burnt * 0.55);
	COLOR = vec4(col, 1.0);
}
