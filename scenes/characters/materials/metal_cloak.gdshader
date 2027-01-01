// Aegis Mantle: overlapping silver plates, each edged in gold, ending in a
// chevron hem with a gold band. Heavy, so it barely flutters.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://scenes/characters/materials/char_common.gdshaderinc"
#include "res://scenes/characters/materials/cloak_common.gdshaderinc"

uniform vec3 silver : source_color = vec3(0.88, 0.9, 0.94);
uniform vec3 gold : source_color = vec3(1.0, 0.76, 0.36);
uniform vec3 lining : source_color = vec3(0.16, 0.05, 0.08);
uniform float cols = 16.0;
uniform float rows = 11.0;
uniform float chevron = 0.14;
uniform float plates = 1.0;

#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void vertex() {
	cloak_sway(VERTEX, NORMAL, UV, MODEL_MATRIX, TIME);
}

void fragment() {
	v_paint = 0.5;
	float hem = 1.0 - chevron * abs(UV.x * 2.0 - 1.0);
	float d = hem - UV.y;
	if (d < 0.0) {
		discard;
	}
	vec2 g = vec2(UV.x * cols, UV.y * rows);
	float row = floor(g.y);
	vec2 q = vec2(fract(g.x + mod(row, 2.0) * 0.5) - 0.5, fract(g.y));
	// Rounded plate bottoms: distance to a circle hanging in the cell.
	float r = length(vec2(q.x, max(q.y - 0.35, 0.0)) * vec2(1.0, 1.3));
	float plate_edge = 1.0 - smoothstep(0.0, 0.05, abs(r - 0.5));
	float dome = clamp(1.0 - r * 1.6, 0.0, 1.0);
	float trim = 1.0 - smoothstep(0.035, 0.05, d);
	float top_band = 1.0 - smoothstep(0.03, 0.05, UV.y);
	float goldm = max(max(plate_edge * 0.8 * plates, trim), top_band);
	float brushed = noise3(vec3(UV.x * 300.0, UV.y * 8.0, 0.0));
	NORMAL = bump_normal(NORMAL, VERTEX, (dome * 0.004 - plate_edge * 0.0015) * plates, 1.0);
	if (!FRONT_FACING) {        // the inside by its real shape: the bent sheet's own normal gave it a flat grey shine
		vec3 real = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
		NORMAL = dot(real, VIEW) < 0.0 ? -real : real;
	}
	vec3 metal_col = mix(silver * (0.85 + 0.15 * brushed), gold, goldm);
	ALBEDO = FRONT_FACING ? metal_col : mix(lining * 1.5, gold * 0.8, trim);      // the gold edge is folded over
	METALLIC = FRONT_FACING ? 0.75 : 0.0;
	ROUGHNESS = FRONT_FACING ? (0.12 + brushed * 0.08 + goldm * 0.1) : 1.0;
	SPECULAR = FRONT_FACING ? 0.6 : 0.1;      // cloth inside: no grey sheen over the red
}
