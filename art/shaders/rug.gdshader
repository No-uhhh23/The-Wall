shader_type spatial;
// The Wall: a hand-woven rug. The whole pattern comes from the size of the
// rug, so no two sizes repeat: a plain outer band, a key border, a field of
// stepped diamonds and fringed ends. UV (see TownFurniture.rug): fract = 0..1
// across and along, whole part = the size in decimetres.
render_mode cull_back;

#include "res://art/shaders/include/style_noise.gdshaderinc"
uniform vec4 field : source_color = vec4(0.5, 0.13, 0.12, 1.0);
uniform vec4 dark : source_color = vec4(0.16, 0.1, 0.12, 1.0);
uniform vec4 cream : source_color = vec4(0.82, 0.72, 0.52, 1.0);
uniform vec4 accent : source_color = vec4(0.2, 0.34, 0.42, 1.0);
#include "res://art/shaders/include/toon_lighting.gdshaderinc"

void fragment() {
	vec2 size = floor(UV) * 0.1;
	vec2 p = fract(UV) * size;              // metres from one corner
	vec2 knot = floor(p / 0.022);           // drawn in knots, like a real one
	vec2 k = (knot + 0.5) * 0.022;
	vec2 m = min(k, size - k);
	float fringe = smoothstep(0.075, 0.07, min(p.y, size.y - p.y));
	float d = min(m.x, m.y - 0.07);
	vec2 c = k - size * 0.5;
	// stepped diamonds down the middle and half ones along the sides
	vec2 cell = vec2(0.46, 0.5);
	vec2 q = abs(fract(c / cell + 0.5) - 0.5) * cell;
	float dia = floor((q.x + q.y * 0.9) / 0.044);
	vec3 col = field.rgb;
	if (dia < 1.0) { col = cream.rgb; }
	else if (dia < 3.0) { col = accent.rgb; }
	else if (dia < 4.0) { col = dark.rgb; }
	else if (dia > 8.0) { col = mix(field.rgb, dark.rgb, 0.55); }
	if (d < 0.22) {
		// border: teeth between two lines
		float along = m.x < m.y - 0.07 ? k.y : k.x;
		float tooth = abs(fract(along / 0.13) - 0.5) * 0.2;
		col = d < 0.06 ? dark.rgb : (d < 0.082 ? cream.rgb : (d > 0.2 ? cream.rgb : (d - 0.085 < tooth ? accent.rgb : dark.rgb)));
	}
	float n1 = sn_noise(p * 2.3 + size * 7.0);
	float yarn = sn_hash(knot);
	col *= 0.8 + 0.26 * yarn * (1.0 - smoothstep(3.0, 9.0, length(VERTEX))) + 0.13 * smoothstep(3.0, 9.0, length(VERTEX));
	col = mix(col, col * vec3(1.08, 1.0, 0.86) + 0.03, smoothstep(0.45, 0.75, n1) * 0.6);   // walked pale
	if (fringe > 0.5) {
		float strand = abs(fract(p.x / 0.024 + sn_noise(vec2(p.x * 9.0, p.y * 20.0)) * 0.5) - 0.5);
		if (strand > 0.3) { discard; }
		col = cream.rgb * (0.65 + 0.4 * yarn);
	}
	v_paint = n1;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
