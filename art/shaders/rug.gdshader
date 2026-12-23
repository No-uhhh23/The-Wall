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
	// which loom it came from: settled by its size, like everything else in it
	float loom = floor(sn_hash(size * 3.7 + field.rb) * 4.0);
	vec3 col = field.rgb;
	if (loom < 1.0) {
		// stepped diamonds down the middle and half ones along the sides
		vec2 cell = vec2(0.46, 0.5);
		vec2 q = abs(fract(c / cell + 0.5) - 0.5) * cell;
		float dia = floor((q.x + q.y * 0.9) / 0.044);
		if (dia < 1.0) { col = cream.rgb; }
		else if (dia < 3.0) { col = accent.rgb; }
		else if (dia < 4.0) { col = dark.rgb; }
		else if (dia > 8.0) { col = mix(field.rgb, dark.rgb, 0.55); }
	} else if (loom < 2.0) {
		// bands across it, plain ones and figured ones by turns, no two as wide
		float y = c.y + 0.012 * sin(c.x * 9.0);
		float band = floor(y / 0.17);
		float in_ = fract(y / 0.17) * 0.17;
		float pick = sn_hash(vec2(band, 5.0 + size.x));
		col = mix(field.rgb, pick < 0.3 ? dark.rgb : (pick < 0.55 ? accent.rgb : field.rgb), 0.8);
		if (pick > 0.55) {
			float zig = abs(fract(c.x / 0.15 + 0.5 * step(0.8, pick)) - 0.5) * 0.17;
			float off = abs(in_ - 0.045 - zig);
			col = off < 0.014 ? cream.rgb : (off < 0.032 ? accent.rgb : col);
		}
		if (in_ < 0.012) { col = cream.rgb; }
	} else if (loom < 3.0) {
		// one great medallion, petals round a star, sprigs in the corners
		vec2 e = c / (size * vec2(0.34, 0.30));
		float r = length(e);
		float a = atan(e.y, e.x);
		float petal = 0.80 + 0.13 * abs(cos(a * 6.0));
		float inner = 0.42 + 0.12 * abs(cos(a * 4.0));
		if (r < 0.16) { col = cream.rgb; }
		else if (r < inner) { col = accent.rgb; }
		else if (r < inner + 0.05) { col = cream.rgb; }
		else if (r < petal) { col = mix(field.rgb, dark.rgb, 0.7); }
		else if (r < petal + 0.06) { col = cream.rgb; }
		vec2 s = abs(fract(c / 0.19 + 0.5 * vec2(mod(floor(c.y / 0.19 + 0.5), 2.0), 0.0) + 0.5) - 0.5) * 0.19;
		if (r > petal + 0.16 && min(s.x, s.y) < 0.009 && s.x + s.y < 0.045) { col = accent.rgb; }
	} else {
		// a knotted garden: a lattice of vines with a flower in every space
		vec2 g = c / 0.34;
		g.x += 0.10 * sin(c.y * 11.0);
		vec2 q = fract(g + 0.5) - 0.5;
		vec2 id = floor(g + 0.5);
		float r = length(q);
		float a = atan(q.y, q.x);
		float flower = 0.17 + 0.07 * cos(a * (sn_hash(id) > 0.5 ? 5.0 : 6.0));
		col = mix(field.rgb, dark.rgb, 0.25);
		if (max(abs(q.x), abs(q.y)) > 0.455) { col = accent.rgb; }
		if (r < flower) { col = sn_hash(id + 3.0) > 0.45 ? cream.rgb : mix(accent.rgb, cream.rgb, 0.35); }
		if (r < 0.07) { col = field.rgb; }
	}
	if (d < 0.22) {
		// border: teeth between two lines, or a running wave
		float along = m.x < m.y - 0.07 ? k.y : k.x;
		float tooth = loom < 2.0 ? abs(fract(along / 0.13) - 0.5) * 0.2 : 0.055 + 0.032 * sin(along * 34.0);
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
