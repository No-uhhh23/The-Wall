class_name SkillGlyph
extends RefCounted
## Each skill's sign: a rune of a few strokes picked from its id, so every
## skill has its own mark in the tree and on the ability bar. Actives get a
## small arrowhead, ultimates a sunburst.

const PTS := [Vector2(0, -1), Vector2(0.87, -0.5), Vector2(0.87, 0.5), Vector2(0, 1),
		Vector2(-0.87, 0.5), Vector2(-0.87, -0.5), Vector2(0, 0)]


static func draw(ci: CanvasItem, c: Vector2, r: float, seed_text: String, col: Color, kind: String = "") -> void:
	var h: int = absi(seed_text.hash())
	var w := maxf(1.4, r * 0.11)
	ci.draw_line(c + PTS[0] * r, c + PTS[3] * r, col, w, true)
	for k in 3:
		var a: int = (h >> (k * 5)) % 7
		var b: int = (h >> (k * 5 + 3)) % 7
		if a == b:
			b = (b + 2) % 7
		ci.draw_line(c + PTS[a] * r, c + PTS[b] * r, col, w, true)
	if (h >> 20) % 2 == 0:
		ci.draw_circle(c + PTS[(h >> 22) % 6] * r, w * 1.3, col)
	match kind:
		"active":
			var tip := c + Vector2(0, -r * 1.25)
			ci.draw_polyline(PackedVector2Array([tip + Vector2(-r * 0.28, r * 0.28), tip, tip + Vector2(r * 0.28, r * 0.28)]), col, w, true)
		"ultimate":
			for i in 8:
				var a := TAU * i / 8.0
				ci.draw_line(c + Vector2(cos(a), sin(a)) * r * 1.2, c + Vector2(cos(a), sin(a)) * r * 1.45, col, w, true)
