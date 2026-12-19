// Bloomcloak: shingled living leaves. The last row of leaves forms the hem,
// so the edge is a row of leaf tips. Leaves let sunlight through.
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 leaf_a : source_color = vec3(0.16, 0.42, 0.1);
uniform vec3 leaf_b : source_color = vec3(0.42, 0.66, 0.16);
uniform vec3 autumn : source_color = vec3(0.85, 0.55, 0.15);
uniform vec3 shade : source_color = vec3(0.03, 0.09, 0.02);
uniform float cols = 19.0;
uniform float rows = 12.0;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	VERTEX = cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

// Leaf in cell space: x -0.5..0.5, y 0 (stem) .. 1 (tip). Returns signed
// distance-ish (positive inside).
float leaf(vec2 q) {
	float t = clamp(q.y, 0.0, 1.0);
	float w = 0.56 * pow(sin(3.14159 * t), 0.7) * (1.0 - 0.25 * t);
	return w - abs(q.x);
}

void fragment() {
	v_paint = 0.5;
	vec2 g = vec2(UV.x * cols, UV.y * rows);
	float row = floor(g.y);
	float shift = mod(row, 2.0) * 0.5;
	float cx = floor(g.x + shift);
	vec2 q = vec2(fract(g.x + shift) - 0.5, fract(g.y));
	// Leaves hang down, overlapping into the row below.
	q.y = q.y * 0.82 + 0.1;
	float inside = leaf(q);
	float last_row = step(rows - 1.0, row);
	if (last_row > 0.5 && inside < 0.0) {
		discard;
	}
	float id = hash13(vec3(cx, row, 4.0));
	vec3 col = mix(leaf_a, leaf_b, id * id);
	col = mix(col, autumn, smoothstep(0.82, 1.0, id) * smoothstep(0.4, 1.0, UV.y));
	float midrib = 1.0 - smoothstep(0.0, 0.03, abs(q.x));
	float side = 1.0 - smoothstep(0.0, 0.05, abs(fract((q.y - abs(q.x) * 1.4) * 5.0) - 0.5) - 0.42);
	col *= 0.85 + 0.25 * q.y;
	col = mix(col, col * 1.5 + vec3(0.05, 0.08, 0.0), midrib * 0.6 + side * 0.15);
	// Gaps between leaves fall into shade.
	float covered = smoothstep(-0.02, 0.03, inside);
	col = mix(shade, col, covered);
	float h = covered * (0.004 + q.y * 0.004) + midrib * 0.0008;
	NORMAL = bump_normal(NORMAL, VERTEX, h, 1.0);
	ALBEDO = col;
	ROUGHNESS = 0.45;
	SPECULAR = 0.45;
	EMISSION = vec3(0.6, 1.0, 0.35) * midrib * covered * 0.05;
}
