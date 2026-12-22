extends Control
## A bottle in ink and wash for the recipe book: the outline of the real one
## (bottles.gd), filled to the shoulder. Unknown recipes are only an outline.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")

var recipe := ""
var quality := 1
var known := true


static func make(p_recipe: String, px: float, q := 1, know := true) -> Control:
	var c: Control = load("res://scripts/alchemy/bottle_art.gd").new()
	c.recipe = p_recipe
	c.quality = q
	c.known = know
	c.custom_minimum_size = Vector2(px, px)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _draw() -> void:
	if not Items.RECIPES.has(recipe):
		return
	var shape := Bottles.shape_of(recipe)
	var prof: Array = Bottles.SHAPES[shape].p
	var tall: float = prof[-1][1]
	var s := minf(size.x, size.y) * 0.86 / maxf(tall, 15.0)
	var base := Vector2(size.x * 0.5, size.y * 0.5 + tall * s * 0.5 + s * 0.8)
	var pts := PackedVector2Array()
	for q: Array in prof:
		pts.append(base + Vector2(q[0], -q[1]) * s)
	var out := pts.duplicate()
	for i in range(prof.size() - 1, -1, -1):
		out.append(base + Vector2(-float(prof[i][0]), -float(prof[i][1])) * s)
	var ink := Color(0.27, 0.16, 0.10, 0.95 if known else 0.4)
	var col: Color = Items.RECIPES[recipe].color
	if known:
		var top: float = float(prof[-3][1]) * 0.86
		var brew := PackedVector2Array()
		var y := 0.15
		var right := []
		while y < top:
			right.append(Vector2(Bottles.width_at(shape, y * 0.01) * 100.0 - 0.45, y))
			y += top / 12.0
		for v: Vector2 in right:
			brew.append(base + Vector2(v.x, -v.y) * s)
		right.reverse()
		for v: Vector2 in right:
			brew.append(base + Vector2(-v.x, -v.y) * s)
		if quality == 0:
			col = col.lerp(Color(0.6, 0.56, 0.5), 0.55)
		draw_colored_polygon(out, Color(1, 1, 1, 0.35))
		draw_colored_polygon(brew, col.darkened(0.12))
		var shine: float = Bottles.width_at(shape, top * 0.004) * 100.0
		draw_line(base + Vector2(-shine * 0.55, -top * 0.25) * s, base + Vector2(-shine * 0.6, -top * 0.6) * s, Color(1, 1, 1, 0.6), maxf(1.5, s * 1.0), true)
		var neck: float = prof[-1][0]
		var cork: Color = [Color(0.66, 0.48, 0.3), Color(0.6, 0.13, 0.13), Color(0.42, 0.16, 0.42), Color(0.12, 0.14, 0.34)][quality]
		draw_rect(Rect2(base + Vector2(-neck * 0.95, -tall - 1.8) * s, Vector2(neck * 1.9, 2.0) * s), cork)
		if quality == 3:
			draw_circle(base + Vector2(0, -tall - 0.9) * s, s * 0.8, Color(1.0, 0.84, 0.4), true, -1.0, true)
	out.append(out[0])
	draw_polyline(out, ink, maxf(1.2, s * 0.42), true)
