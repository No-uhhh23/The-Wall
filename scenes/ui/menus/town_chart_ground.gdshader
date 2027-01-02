shader_type canvas_item;
// The bare ground of the outpost's chart (scripts/ui/menus/reach_chart.gd): hills shaded from the north-west with
// contour lines, the wood along the Wall, the Wall's rock, and the drop to the south. Everything is worked out from
// the place in the world alone, so the three sheets of the chart run into each other.
// The same paper, ink and light as the chart of the land beyond (map_charts.gd).

uniform sampler2D town : filter_linear, repeat_disable;     // metres, a texel a metre (TownGround, and the wood's climb north of it)
uniform sampler2D west : filter_linear, repeat_disable;     // a texel every two metres, outward (ReachShape.grid)
uniform sampler2D east : filter_linear, repeat_disable;
uniform sampler2D brink : filter_linear, repeat_disable;    // z of the edge, a texel every two metres
uniform vec2 rect_pos;         // this sheet's window on the world (x, z)
uniform vec2 rect_size;
const float FROM = 272.0;      // ReachShape.FROM
const float WALL_Z = -300.0;
const float TIP = 2236.0;      // the mountain's end

const vec3 PAPER = vec3(0.86, 0.78, 0.62);
const vec3 INK = vec3(0.25, 0.17, 0.12);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float rough(vec2 p) { return noise(p) * 0.55 + noise(p * 2.3 + 7.0) * 0.3 + noise(p * 5.1 + 3.0) * 0.15; }

float edge_at(float x) { return textureLod(brink, vec2((x / 2.0) / float(textureSize(brink, 0).x) + 0.5, 0.5), 0.0).r; }
// Where the wood along the Wall ends: it draws back as the town's wood thins out into the land's (Reach._join_wood).
float wood_line(float x) { return mix(-197.0, -232.0, smoothstep(FROM, 500.0, abs(x))); }

float high(vec2 w) {
	w.y = clamp(w.y, WALL_Z + 2.0, edge_at(w.x));
	if (abs(w.x) < FROM)
		return textureLod(town, (w + vec2(272.5, 304.5)) / vec2(textureSize(town, 0)), 0.0).r;
	vec2 uv = (vec2(min(abs(w.x), 2239.0) - FROM, w.y + 304.0) * 0.5 + 0.5) / vec2(textureSize(west, 0));
	return w.x < 0.0 ? textureLod(west, uv, 0.0).r : textureLod(east, uv, 0.0).r;
}

void fragment() {
	vec2 w = rect_pos + UV * rect_size;
	float m = rect_size.x * fwidth(UV.x);      // metres a pixel
	const float e = 2.0;
	float h = (high(w) * 2.0 + high(w + vec2(e, 0)) + high(w - vec2(e, 0)) + high(w + vec2(0, e)) + high(w - vec2(0, e))) / 6.0;
	vec3 n = normalize(vec3(high(w - vec2(e, 0)) - high(w + vec2(e, 0)), 2.0 * e, high(w - vec2(0, e)) - high(w + vec2(0, e))));
	float shade = clamp(dot(n, normalize(vec3(-0.6, 0.75, -0.5))), 0.0, 1.0);
	float blot = rough(w / 38.0);
	vec3 c = mix(vec3(0.66, 0.66, 0.43), vec3(0.74, 0.70, 0.47), blot);
	float wood_z = wood_line(w.x);
	// the wood: darker the nearer it comes to the Wall
	float wood = smoothstep(wood_z + 7.0, wood_z - 9.0, w.y + (rough(w / 17.0) - 0.5) * 16.0);
	c = mix(c, mix(vec3(0.50, 0.55, 0.36), vec3(0.36, 0.41, 0.31), smoothstep(wood_z, WALL_Z, w.y)), wood);
	c *= 0.62 + 0.52 * shade;
	// contour lines every two metres
	float climb = length(vec2(dFdx(h), dFdy(h)));
	float line = abs(fract(h / 2.0 + 0.5) - 0.5) * 2.0 / max(climb, 0.002);
	float lies = smoothstep(0.004, 0.014, climb / m);      // level ground has none: along the joins it lies at 0 within a millimetre, which drew a line down them
	c = mix(c, INK, 0.20 * (1.0 - smoothstep(0.5, 1.5, line)) * (1.0 - wood) * lies);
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
	c = mix(c, INK, 0.85 * (1.0 - smoothstep(1.0, 1.0 + 1.5 * m, abs(into))));
	// the drop: a hatched edge that sinks into cloud
	float past = w.y - edge_at(w.x) + (noise(vec2(w.x / 9.0, 3.0)) - 0.5) * 3.0;
	past = max(past, -end);
	if (past > 0.0 && into < 0.0) {
		float strokes = smoothstep(0.52, 0.72, noise(vec2(w.x / 1.5, past / 34.0))) * smoothstep(26.0 + 12.0 * noise(vec2(w.x / 2.3, 9.0)), 2.0, past);
		vec3 cloud = mix(vec3(0.90, 0.86, 0.77), vec3(0.80, 0.77, 0.70), rough(w / vec2(46.0, 13.0)));
		c = mix(mix(vec3(0.64, 0.55, 0.43), cloud, smoothstep(1.0, 17.0, past)), INK, strokes * 0.6);
	}
	c = mix(c, INK, 0.9 * (1.0 - smoothstep(0.8, 0.8 + 1.5 * m, abs(past))) * step(into, 0.0));
	c = mix(c, PAPER * (0.5 + 0.65 * dot(c, vec3(0.299, 0.587, 0.114))), 0.22);
	COLOR = vec4(c * (0.97 + 0.05 * hash(floor(w * 2.0))), 1.0);
}
