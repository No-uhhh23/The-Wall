shader_type canvas_item;
// The bare ground of the town's chart (scripts/ui/menus/reach_chart.gd): hills shaded from the north-west with
// contour lines, the wood along the Wall, the Wall's rock, and the drop to the south.
// The same paper, ink and light as the chart of the land beyond (map_charts.gd).

uniform sampler2D town : filter_linear, repeat_disable;     // metres, a texel a metre (TownGround, and the wood's climb north of it)
uniform sampler2D west : filter_linear, repeat_disable;     // a texel every two metres, outward (ReachShape.grid)
uniform sampler2D east : filter_linear, repeat_disable;
uniform sampler2D brink : filter_linear, repeat_disable;    // z of the edge, a texel every two metres
uniform sampler2D trodden : filter_linear, repeat_disable, hint_default_black;      // r worn bare by feet and carts, g under trees; over the whole chart
uniform vec2 rect_pos;         // the chart's window on the world (x, z)
uniform vec2 rect_size;
const float FROM = 272.0;      // ReachShape.FROM
const float WALL_Z = -300.0;
const float TIP = 2236.0;      // the mountain's end

uniform float mpp = 0.3;        // metres a pixel
uniform float ui = 1.0;         // pixels a unit of the pen
uniform sampler2D stamps : filter_linear_mipmap, repeat_disable;

float edge_at(float x) { return textureLod(brink, vec2((x / 2.0) / float(textureSize(brink, 0).x) + 0.5, 0.5), 0.0).r; }
// Where the wood along the Wall ends: it draws back as the town's wood thins out into the land's (Reach._join_wood).
float wood_line(float x) { return mix(-197.0, -232.0, smoothstep(FROM, 500.0, abs(x))); }

// Everything is worked out from the place in the world alone, so the town and the land beside it run into each other.
float high(vec2 w, float lod) {      // drawn a little steeper than it is, or town would look flat
	w.y = clamp(w.y, WALL_Z + 2.0, edge_at(w.x));
	if (abs(w.x) < FROM) return textureLod(town, (w + vec2(272.5, 304.5)) / vec2(textureSize(town, 0)), 0.0).r * 1.45;
	vec2 uv = (vec2(min(abs(w.x), 2239.0) - FROM, w.y + 304.0) * 0.5 + 0.5) / vec2(textureSize(west, 0));
	return (w.x < 0.0 ? textureLod(west, uv, 0.0).r : textureLod(east, uv, 0.0).r) * 1.45;
}
#define GRID 1.0
#include "ink_pen.gdshaderinc"

// Grass, flowers and stones, sown thinner and larger as the sheet is seen from further off.
float tufts(vec2 w, float cell, float show) {
	vec2 q = w / cell, base = floor(q);
	float ink = 0.0;
	for (int j = 0; j <= 1; j++) for (int i = -1; i <= 1; i++) {
		vec2 id = base + vec2(float(i), float(j));
		if (hash(id + 19.7) > 0.26) continue;
		vec2 c = id + 0.5 + (hash2(id) - 0.5) * 0.8;
		vec2 p = vec2(q.x - c.x + 0.5, q.y - c.y + 0.94);
		if (p.x <= 0.01 || p.x >= 0.99 || p.y <= 0.01 || p.y >= 0.99) continue;
		float n = floor(hash(id + 77.0) * 3.999) + 4.0;
		ink = max(ink, textureLod(stamps, (vec2(n, 0.0) + p) / vec2(8.0, 12.0), max(log2(160.0 * mpp / cell) - 0.35, 0.0)).r);
	}
	return ink * show;
}

void fragment() {
	vec2 w = rect_pos + UV * rect_size;
	float m = mpp;
	float px = mpp * ui;
	const float e = 2.0;
	float h = (high(w, 0.0) * 2.0 + high(w + vec2(e, 0), 0.0) + high(w - vec2(e, 0), 0.0) + high(w + vec2(0, e), 0.0) + high(w - vec2(0, e), 0.0)) / 6.0;
	vec3 n = normalize(vec3(high(w - vec2(e, 0), 0.0) - high(w + vec2(e, 0), 0.0), 2.0 * e, high(w - vec2(0, e), 0.0) - high(w + vec2(0, e), 0.0)));
	float shade = clamp(dot(n, normalize(vec3(-0.6, 0.75, -0.5))), 0.0, 1.0);
	float blot = rough(w / 38.0) * 0.6 + rough(w / 7.0) * 0.4;
	vec3 paper = PAPER * (0.93 + 0.10 * (rough(w / 260.0) - 0.3) + 0.05 * (blot - 0.5));
	vec3 c = paper * mix(vec3(0.90, 0.95, 0.80), vec3(0.99, 0.98, 0.88), blot);
	// meadows: lush in the hollows, straw where it is dry, and tall grass in drifts
	float lush = smoothstep(0.42, 0.66, rough(w / 62.0 + 3.0)), dry = smoothstep(0.48, 0.70, rough(w / 41.0 + 31.0));
	c = mix(c, paper * vec3(0.80, 0.90, 0.66), lush * 0.55);
	c = mix(c, paper * vec3(1.05, 0.96, 0.76), dry * 0.50 * (1.0 - lush));
	vec2 kept = textureLod(trodden, UV, 0.0).rg;      // worn bare; under trees
	float foot = kept.r;
	foot = smoothstep(0.18, 0.75, foot + (rough(w / 5.0) - 0.5) * 0.55);
	c = mix(c, paper * vec3(0.94, 0.84, 0.68), foot * 0.75);
	// the wood: darker the nearer it comes to the Wall
	float edge_z = wood_line(w.x);
	float wood = smoothstep(edge_z + 7.0, edge_z - 9.0, w.y + (rough(w / 17.0) - 0.5) * 16.0 + (rough(w / 52.0 + 8.0) - 0.5) * 52.0);
	c = mix(c, paper * mix(vec3(0.84, 0.88, 0.68), vec3(0.64, 0.71, 0.55), clamp(smoothstep(edge_z, WALL_Z, w.y) + (rough(w / 30.0) - 0.5) * 0.9, 0.0, 1.0)), wood);
	float shady = smoothstep(0.12, 0.62, kept.g + (rough(w / 6.0) - 0.5) * 0.40);      // and wherever trees stand close
	c = mix(c, paper * vec3(0.60, 0.69, 0.50), shady * mix(0.62, 0.80, wood));
	c *= 0.83 + 0.15 * shade + 0.09 * smoothstep(0.60, 0.66, shade + (rough(w / 3.0) - 0.5) * 0.10);      // a brush with an edge
	// strokes down the slopes, in sizes that double as you go closer
	float lv = log2(px * 6.5), k = floor(lv), turn = smoothstep(0.30, 0.70, lv - k), near = max(exp2(k), 0.25);
	vec2 hand = (vec2(rough(w / (px * 26.0)), rough(w / (px * 26.0) + 17.0)) - 0.5) * px * 7.0;      // not as a comb lays them
	float ink = (turn < 1.0 ? strokes(w + hand, near, 1.05) * (1.0 - turn) : 0.0) + (turn > 0.0 ? strokes(w + hand, near * 2.0, 1.05) * turn : 0.0);
	ink *= smoothstep(0.22, 0.52, noise(w / (px * 21.0)));
	float gl = log2(px * 17.0), gk = floor(gl), gt = smoothstep(0.30, 0.70, gl - gk), g1 = max(exp2(gk), 1.0);
	ink = max(ink, (1.0 - foot) * ((gt < 1.0 ? tufts(w, g1, 1.0 - gt) : 0.0) + (gt > 0.0 ? tufts(w, g1 * 2.0, gt) : 0.0)) * 0.55);
	c = mix(c, INK, ink * 0.85);
	// rock: the Wall to the north
	float bite = (rough(w / 13.0) - 0.5) * 15.0;
	float end = TIP - abs(w.x) + bite * 0.4;      // the mountain's end
	float into = min(WALL_Z + 2.0 - w.y + bite * 0.35, end);
	// drawn as crags seen from above: facets, light on one side, and short ink strokes down them
	vec2 q = w / 15.0 + (rough(w / 21.0) - 0.5) * 1.6;
	vec2 cell = floor(q), best = vec2(9.0);
	float who = 0.0;
	vec2 toward = vec2(0.0);
	for (int i = -1; i <= 1; i++) for (int j = -1; j <= 1; j++) {
		vec2 o = cell + vec2(float(i), float(j));
		vec2 d = o + 0.15 + 0.7 * vec2(hash(o), hash(o + 41.0)) - q;
		float l = length(d);
		if (l < best.x) { best = vec2(l, best.x); who = hash(o + 9.0); toward = d; }
		else if (l < best.y) best.y = l;
	}
	float lit = clamp(0.5 - 0.75 * dot(toward, vec2(-0.77, -0.64)), 0.0, 1.0);
	float hatch = smoothstep(0.62, 0.70, noise(vec2((w.x - w.y) / 1.3, (w.x + w.y) / 11.0))) * (1.0 - lit);
	vec3 rock = mix(vec3(0.40, 0.34, 0.30), vec3(0.66, 0.58, 0.49), lit * 0.8 + who * 0.2);
	rock = mix(rock, INK, 0.45 * hatch + 0.5 * (1.0 - smoothstep(0.03, 0.09, best.y - best.x)));
	c = mix(c, c * 0.72, smoothstep(-9.0, 0.0, into) * step(into, 0.0));
	c = mix(c, rock, smoothstep(-m, m, into));
	c = mix(c, INK, 0.85 * (over((abs(into) / px - 1.0) * ui)));
	// the drop: a hatched edge that sinks into cloud
	float past = w.y - edge_at(w.x) + (noise(vec2(w.x / 9.0, 3.0)) - 0.5) * 3.0;
	past = max(past, -end);
	if (past > 0.0 && into < 0.0) {
		vec3 cloud = mix(vec3(0.90, 0.86, 0.77), vec3(0.80, 0.77, 0.70), rough(w / vec2(46.0, 13.0)));
		c = mix(mix(rock, vec3(0.64, 0.55, 0.43), 0.35), cloud, smoothstep(2.0, 24.0, past + (rough(w / vec2(9.0, 15.0)) - 0.5) * 16.0));      // crags that go down into cloud
	}
	c = mix(c, INK, 0.9 * (over((abs(past) / px - 0.9) * ui)) * step(into, 0.0));
	COLOR = vec4(c * (0.972 + 0.05 * noise(FRAGCOORD.xy / vec2(3.1, 1.3) / ui)), 1.0);
}
