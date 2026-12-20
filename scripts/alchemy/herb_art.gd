extends Control
## A picked sprig, drawn by hand: the icon for field herbs. draw_herb() puts
## one anywhere (the brewing game uses it); as a Control it fills itself.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
var herb := ""


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if Items.HERBS.has(herb):
		draw_herb(self, herb, size * 0.5, minf(size.x, size.y))


static func _leaf(ci: CanvasItem, a: Vector2, b: Vector2, width: float, col: Color) -> void:
	var n := (b - a).orthogonal().normalized() * width
	var pts := PackedVector2Array([a])
	for k in [0.25, 0.5, 0.75]:
		pts.append(a.lerp(b, k) + n * sin(k * PI))
	pts.append(b)
	for k in [0.75, 0.5, 0.25]:
		pts.append(a.lerp(b, k) - n * sin(k * PI))
	ci.draw_colored_polygon(pts, col)
	ci.draw_line(a, a.lerp(b, 0.85), col.darkened(0.3), maxf(1.0, width * 0.14), true)


static func draw_herb(ci: CanvasItem, id: String, c: Vector2, s: float) -> void:
	var h: Dictionary = Items.HERBS[id]
	var col: Color = h.color
	var green := Color(0.3, 0.42, 0.2)
	if id == "lavender":
		for k in 3:
			var top := c + Vector2((k - 1) * 0.24, -0.42 + absf(k - 1) * 0.1) * s
			var foot := c + Vector2((k - 1) * 0.05, 0.45) * s
			ci.draw_line(foot, top, green, s * 0.025, true)
			for j in 7:
				var p := top.lerp(foot, j * 0.085)
				for sx in [-1.0, 1.0]:
					ci.draw_circle(p + Vector2(sx * (0.028 + j * 0.004), 0) * s, s * 0.036, col.darkened(0.12 * (j % 3)) if sx > 0 else col.lightened(0.1), true, -1.0, true)
		return
	if id == "sage":
		ci.draw_line(c + Vector2(0, 0.45) * s, c + Vector2(0.02, -0.3) * s, green, s * 0.03, true)
		for j in 4:
			var y := 0.28 - j * 0.18
			for sx: float in [-1.0, 1.0]:
				_leaf(ci, c + Vector2(0, y) * s, c + Vector2(sx * (0.36 - j * 0.05), y - 0.17) * s, s * 0.075, col.darkened(0.1 * (j % 2)))
		_leaf(ci, c + Vector2(0.02, -0.2) * s, c + Vector2(0.03, -0.47) * s, s * 0.07, col.lightened(0.1))
		return
	ci.draw_polyline(PackedVector2Array([c + Vector2(0.06, 0.47) * s, c + Vector2(0.02, 0.2) * s, c + Vector2(0, -0.1) * s]), green, s * 0.03, true)
	_leaf(ci, c + Vector2(0.03, 0.3) * s, c + Vector2(0.3, 0.12) * s, s * 0.06, green.lightened(0.1))
	_leaf(ci, c + Vector2(0.03, 0.36) * s, c + Vector2(-0.26, 0.2) * s, s * 0.06, green)
	var n := int(h.petals)
	var head := c + Vector2(0, -0.14) * s
	for ring in 2:
		for k in n:
			var a := TAU * (k + ring * 0.5) / n - PI / 2
			_leaf(ci, head, head + Vector2.from_angle(a) * s * (0.33 - ring * 0.09), s * clampf(0.5 / n, 0.045, 0.12), col.darkened(0.14) if ring == 0 else col.lightened(0.06))
	ci.draw_circle(head, s * 0.06, Color(0.85, 0.65, 0.2) if id != "poppy" else Color(0.15, 0.1, 0.12), true, -1.0, true)
	for k in 6:
		ci.draw_circle(head + Vector2.from_angle(k * 1.05) * s * 0.04, s * 0.013, Color(0.4, 0.25, 0.08), true, -1.0, true)
