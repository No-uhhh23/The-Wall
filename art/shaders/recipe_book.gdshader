shader_type canvas_item;
// The Wall: Lily's recipe book lying open (scripts/alchemy/alchemy_menu.gd).
// Leather boards, a stack of page edges, two pages of old paper that roll down
// into the spine, stains and a soft inked border. px = the size on screen.

uniform vec2 px = vec2(1060.0, 590.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = p * 2.03 + 17.0;
		a *= 0.5;
	}
	return v;
}

float box(vec2 p, vec2 b, float r) {
	vec2 q = abs(p) - b + r;
	return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

void fragment() {
	vec2 p = UV * px;
	vec2 c = p - px * 0.5;
	// leather boards
	float board = box(c, px * 0.5 - 1.0, 13.0);
	float grain = fbm(p * 0.16) * 0.5 + fbm(p * 0.6) * 0.5;
	vec3 col = mix(vec3(0.20, 0.10, 0.065), vec3(0.33, 0.175, 0.10), grain);
	col *= 0.75 + 0.45 * smoothstep(-16.0, -3.0, board);
	float stitch = smoothstep(1.2, 0.4, abs(board + 6.0)) * step(0.45, fract((abs(c.x) > px.x * 0.5 - 12.0 ? p.y : p.x) / 9.0));
	col = mix(col, vec3(0.80, 0.62, 0.34), stitch * 0.7);
	float a = smoothstep(1.0, -1.0, board);
	// the page block: thin lines of page edges, then the open leaves
	float block = box(c, px * 0.5 - vec2(12.0, 12.0), 5.0);
	if (block < 1.0) {
		float lines = 0.80 + 0.2 * sin((abs(c.x) + abs(c.y) * 0.02) * 3.1);
		vec3 edge = vec3(0.74, 0.64, 0.47) * lines;
		col = mix(edge, col, smoothstep(-1.0, 1.0, block));
	}
	// each leaf's outer edge wanders a little, as torn paper does
	float wob = (noise(vec2(p.y * 0.045, sign(c.x) * 9.0)) - 0.5) * 4.0 + (noise(vec2(p.y * 0.4, sign(c.x) * 3.0)) - 0.5) * 1.2;
	float leaf = box(c + vec2(0.0, 1.5 * cos(c.x / px.x * 12.0)), px * 0.5 - vec2(20.0 + wob, 17.0), 4.0);
	if (leaf < 1.0) {
		float away = abs(c.x) / (px.x * 0.5);       // 0 at the spine
		float fibre = fbm(p * vec2(0.9, 0.12)) * 0.5 + fbm(p * vec2(0.12, 0.9) + 40.0) * 0.5;
		float mottle = fbm(p * 0.011 + 3.0);
		vec3 paper = mix(vec3(0.90, 0.825, 0.665), vec3(0.955, 0.905, 0.78), mottle);
		paper *= 0.955 + 0.07 * fibre;
		// a tea ring and a few splashes of old brews
		float ring = abs(length(c - vec2(px.x * 0.36, px.y * 0.36)) - 34.0 - 2.0 * noise(p * 0.08));
		paper = mix(paper, vec3(0.70, 0.52, 0.30), 0.20 * smoothstep(3.6, 0.6, ring) * smoothstep(0.35, 0.6, noise(p * 0.03)));
		float drops = smoothstep(0.80, 0.86, noise(p * 0.034 + 71.0)) * smoothstep(0.55, 0.8, noise(p * 0.009 + 11.0));
		paper = mix(paper, vec3(0.62, 0.60, 0.34), 0.16 * drops);
		// brown at the edges, dark in the gutter, a lift of light where it rolls
		paper = mix(paper, vec3(0.62, 0.44, 0.24), 0.55 * smoothstep(-34.0, 0.0, leaf + 14.0 * (fbm(p * 0.03) - 0.5)));
		paper *= 1.0 - 0.62 * exp(-away * 34.0) - 0.16 * exp(-away * 9.0);
		paper += 0.035 * exp(-pow((away - 0.16) * 9.0, 2.0));
		// inked border
		float frame = box(vec2(abs(c.x) - px.x * 0.25 + 2.0, c.y), vec2(px.x * 0.25 - 40.0, px.y * 0.5 - 35.0), 9.0);
		float ink = smoothstep(1.1, 0.3, abs(frame)) * 0.5 + smoothstep(0.9, 0.2, abs(frame + 4.5)) * 0.28;
		paper = mix(paper, vec3(0.40, 0.24, 0.12), ink * (0.6 + 0.4 * noise(p * 0.2)));
		col = mix(paper, col, smoothstep(-1.0, 1.0, leaf));
	}
	COLOR = vec4(col, a);
}
