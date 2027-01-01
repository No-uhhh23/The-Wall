shader_type spatial;
// The Wall: living crystal. Flat facets with bright edges; inside, veils and
// cracks drawn at three depths behind the surface so they slide as you walk
// past. It glows from within, more toward the tip, but never burns to white.
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 deep : source_color = vec4(0.05, 0.22, 0.42, 1.0);
uniform vec4 body : source_color = vec4(0.22, 0.62, 0.86, 1.0);
uniform vec4 bright : source_color = vec4(0.80, 0.97, 1.0, 1.0);
uniform float glow = 0.9;
uniform bool faceted = true;      // UV laid out by masonry.gd (edges, root to tip)
uniform float inner_scale = 2.2;
uniform float candle = 0.0;       // a small flame low inside the stone (FailingLight)
uniform vec4 candle_at = vec4(0.0, 0.0, 0.0, 0.3);      // where in the stone, and how big
uniform float level = -1.0;       // 0 to 1: a stone merged into a room's mesh, which can't tell root from tip
uniform float tall = 0.0;   // a colossal crystal: the metres its glow takes to rise. Its foot, edges and veils then keep a walker's scale

varying vec3 v_o;
varying vec3 v_cam;
varying flat float v_id;

void vertex() {
	v_o = VERTEX;
	v_id = UV2.x;
	v_cam = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

float veil(vec3 p) {
	// cleavage planes: nearly straight sheets at two angles, broken up by noise
	float a = sn_noise(p.xy * 1.3 + p.z * 0.9);
	float b = sn_noise(p.zy * 1.6 - p.x * 1.1 + 7.0);
	float s1 = abs(fract(dot(p, vec3(0.50, 0.42, 0.31)) + a * 0.22) - 0.5);
	float s2 = abs(fract(dot(p, vec3(-0.37, 0.61, 0.45)) + b * 0.22) - 0.5);
	float sheets = smoothstep(0.05, 0.0, s1) * smoothstep(0.45, 0.7, b) + smoothstep(0.04, 0.0, s2) * smoothstep(0.5, 0.7, a);
	return sheets * 0.8 + a * b * 0.9;
}

#include "res://art/shaders/include/first_pass.gdshaderinc"
void fragment() {
	if (FIRST_PASS) { ROUGHNESS = 1.0; } else {
	vec3 nn = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(nn, VIEW) < 0.0) { nn = -nn; }
	float h = faceted ? UV.y : clamp(v_o.y * 0.5 + 0.5, 0.0, 1.0);
	if (level >= 0.0) { h = level; }
	vec3 dir = normalize(v_o - v_cam);
	vec3 p = v_o * inner_scale + v_id * 1.7;
	float v1 = veil(p + dir * 0.10);
	float v2 = veil(p * 1.4 + dir * 0.35 + 3.0);
	float v3 = veil(p * 0.7 + dir * 0.8 + 9.0);
	float inside = v1 * 0.45 + v2 * 0.35 + v3 * 0.35;
	float foot = h;      // 0 at the root; how far up dust and milk reach
	float thin = 1.0;    // width of the bright edges
	float near = 0.0;
	if (tall > 0.0) {
		foot = clamp(v_o.y / 22.0, 0.0, 1.0);
		h = clamp(v_o.y / tall, h, 1.0);
		thin = 0.16;
		near = 1.0 - smoothstep(25.0, 90.0, length(VERTEX));
		vec3 q = v_o * 0.9 + v_id;
		inside = mix(inside, veil(q + dir * 0.4) * 0.6 + veil(q * 0.45 + dir * 1.4 + 5.0) * 0.6, near * 0.7);
	}
	// Growth lines: fine ribs across the prism faces, in bundles, with matt,
	// etched stretches between glassy ones; chips along the edges.
	float dist = length(VERTEX);
	float close = 1.0 - smoothstep(9.0, 30.0, dist);
	float grain = sn_noise(vec2(UV.x * 7.0 + v_id * 3.1, v_o.y * 1.7));
	float etched = smoothstep(0.42, 0.72, sn_noise(vec2(UV.x * 2.3 + v_id * 5.7, v_o.y * 0.55 + v_id)));
	float ry = v_o.y * 14.0 + sn_noise(vec2(UV.x * 3.0, v_o.y * 2.0) + v_id) * 3.0;
	float ribs = sin(ry) * (1.0 - smoothstep(0.6, 2.2, fwidth(ry))) * smoothstep(0.35, 0.7, grain);
	vec3 up_v = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 pits = vec3(sn_noise(v_o.xy * 9.0 + v_o.z * 4.0), sn_noise(v_o.zy * 9.0 + 5.0 + v_o.x * 4.0), sn_noise(v_o.xz * 9.0 + 9.0)) - 0.5;
	vec3 bn = normalize(nn + (up_v * ribs * 0.16 * (1.0 - etched) + pits * 0.35 * etched) * close);
	NORMAL = bn;
	float fres = pow(1.0 - clamp(dot(nn, VIEW), 0.0, 1.0), 2.5);
	// each facet catches the sky a little differently
	vec3 wn = (INV_VIEW_MATRIX * vec4(nn, 0.0)).xyz;
	float facet = 0.5 + 0.5 * dot(wn, normalize(vec3(0.45, 0.6, 0.5)));
	float edge = 0.0;
	if (faceted) {
		float across = min(UV.x, 1.0 - UV.x);
		edge = 1.0 - smoothstep(0.012 * thin, 0.05 * thin + fwidth(UV.x), across + (sn_noise(v_o.xy * 6.0 + v_o.z * 5.0) - 0.42) * 0.06 * thin);
	}
	vec3 c = mix(deep.rgb, body.rgb, smoothstep(0.0, 0.75, h * 0.7 + facet * 0.45));
	c = mix(c, bright.rgb, clamp(inside * 0.42 * (0.4 + h), 0.0, 0.6));
	c = mix(c, bright.rgb, fres * 0.4);
	c *= 0.55 + 0.75 * facet;
	// Depth: the skin is dark glass, and the light sits in the heart of the
	// stone, seen where you look straight in; it wanders behind the facets as
	// you pass. The foot is milky with trapped bubbles and old growth.
	float into = clamp(dot(nn, VIEW), 0.0, 1.0);
	float heart = smoothstep(0.35, 0.95, into) * smoothstep(0.22, 0.74, sn_noise(vec2(dot(p + dir * 1.1, vec3(0.8, 0.12, 0.7)), p.y * 0.13 + v_id)));
	if (faceted) {
		heart *= smoothstep(0.0, 0.32, min(UV.x, 1.0 - UV.x) + 0.08);
	}
	if (tall > 0.0) {
		vec3 q = v_o * 0.5 + dir * 1.6;
		heart = mix(heart, smoothstep(0.35, 0.95, into) * smoothstep(0.3, 0.7, sn_noise(vec2(dot(q, vec3(0.8, 0.12, 0.7)), q.y * 0.2 + v_id))), near * 0.65);
	}
	heart *= smoothstep(1.02, 0.55, h);
	float milk = smoothstep(0.42, 0.06, foot + (sn_noise(p.xz * 1.6 + p.y * 1.1 + dir.xz * 0.6) - 0.5) * 0.34) * (0.45 + 0.75 * sn_noise(p.xy * 3.1 + p.z * 2.3 + dir.xy));
	c = mix(c, deep.rgb * (0.7 + 0.6 * facet), 0.72 * (1.0 - heart) * (1.0 - inside * 0.6) * (1.0 - fres));
	c = mix(c, mix(body.rgb, bright.rgb, 0.55), heart * 0.8);
	c = mix(c, mix(body.rgb, vec3(dot(bright.rgb, vec3(0.33))), 0.6) * (0.5 + 0.5 * facet), clamp(milk, 0.0, 1.0) * 0.7);
	// Etched skin is pale and cloudy; ribs shade; the root stands in its own
	// dust and earth.
	c = mix(c, mix(body.rgb, bright.rgb, 0.45) * (0.55 + 0.6 * facet), etched * 0.22);
	c *= 1.0 + ribs * 0.10 * close;
	float root = faceted ? 1.0 - smoothstep(0.02, 0.16, foot + (sn_noise(v_o.xz * 2.0 + v_o.y) - 0.5) * 0.12) : 0.0;
	c = mix(c, deep.rgb * 0.5 + vec3(0.09, 0.08, 0.08), root * 0.75);
	ALBEDO = c * 0.5;
	EMISSION = c * glow * (0.22 + 0.45 * h + 0.35 * inside + 0.55 * heart) * (1.0 - 0.45 * clamp(milk, 0.0, 1.0)) * (1.0 - 0.8 * root) + bright.rgb * edge * (0.18 + 0.4 * facet) * glow * (1.0 - root);
	if (candle > 0.0) {
		// how near the line of sight passes it: it stays inside the stone as you move
		float past = length(cross(dir, candle_at.xyz - v_o)) / candle_at.w;
		float flame = exp(-past * past * 2.5) * 1.6 + exp(-past * 1.1) * 0.55 * (0.5 + inside);
		EMISSION += mix(bright.rgb, vec3(1.0, 0.80, 0.46), 0.75) * candle * flame * (0.35 + 0.65 * into);
	}
	ROUGHNESS = mix(0.1, 0.55, max(etched, root));
	SPECULAR = 0.6;
	RIM = 0.0;
}      // FIRST_PASS
}
