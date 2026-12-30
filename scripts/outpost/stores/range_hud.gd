extends "res://scripts/outpost/stores/station_hud.gd"
## The words over the Grey Goose's range: arrows left, points, the bow in hand, and the
## butt one hit last, as Wenna would call it from the sill. Only reads range_station.gd.

const FACE := [[0.72, Color(0.62, 0.50, 0.28)], [0.56, Color(0.90, 0.85, 0.74)], [0.43, Color(0.24, 0.34, 0.50)], [0.33, Color(0.90, 0.85, 0.74)], [0.20, Color(0.66, 0.22, 0.15)], [0.085, Color(0.95, 0.74, 0.28)]]


func _draw() -> void:
	if not _ready_to_draw():
		return
	var k := size.y / 720.0
	var mid := size.x * 0.5
	_shade(0.0, 120 * k, 0.65, 0.0)
	_shade(size.y - 130 * k, size.y, 0.0, 0.75)
	var n: int = station.ARROWS
	for i in n:
		var c := Vector2(mid + (i - (n - 1) * 0.5) * 24 * k, 26 * k)
		var got: bool = i < station.marks.size()
		var good: bool = got and station.marks[i] >= 8
		UiTheme.draw_diamond(self, c, (6.5 if i == station.shot else 4.5) * k, GOLD if good else (BAD if got and station.marks[i] == 0 else Color(PALE, 0.9 if got else 0.45)), got)
	if station.step == "done":
		var a := smoothstep(0.3, 0.9, station.done_t)
		var s: int = station.points
		_text(Vector2(mid, 74 * k), "%d points" % s, int(34 * k), Color(GOLD, a))
		_text(Vector2(mid, 104 * k), "The goose herself looked up" if s >= 90 else ("A steady arm" if s >= 65 else ("The straw has felt you" if s >= 40 else "The hurdle has seen worse")), int(20 * k), Color(PALE, a), _body)
		_text(Vector2(mid, size.y - 66 * k), station.told, int(20 * k), Color(PALE, a), _body)
		_text(Vector2(mid, size.y - 30 * k), Controls.fill("{Click} to go on"), int(16 * k), Color(PALE, a * 0.8), _body)
		_face(k)
		return
	_text(Vector2(mid, 74 * k), "%d" % station.points, int(34 * k), GOLD)
	_text(Vector2(mid, size.y - 62 * k), "%s   draws in %.1f s" % [station.bow_name(), station.draw_time()], int(20 * k), PALE, _body)
	var pad: bool = Controls.on_pad
	_text(Vector2(mid, size.y - 26 * k), ("Hold the right trigger to draw, let go to shoot      Bumpers: another bow      " if pad else "Hold left click to draw, let go to shoot      Right click: another bow      ") + Controls.fill("{close} to leave"), int(15 * k), Color(PALE, 0.8), _body)
	# where the arrow points: a dot, and how far the string is back round it
	var c := size * 0.5
	if station._view_t >= 1.0 and station.shot < n:
		var d: float = station.draw_amount
		draw_circle(c, 3.4 * k, Color(0.05, 0.03, 0.03, 0.7), true, -1.0, true)
		draw_circle(c, 2.1 * k, Color(PALE, 0.95), true, -1.0, true)
		if d > 0.0:
			draw_arc(c, 17 * k, -PI / 2, -PI / 2 + TAU * d, 40, Color(0.05, 0.03, 0.03, 0.55), 5 * k, true)
			draw_arc(c, 17 * k, -PI / 2, -PI / 2 + TAU * d, 40, GOLD if d >= 0.999 else Color(PALE, 0.85), 2.4 * k, true)
	_face(k)
	if station.judge != "" and station.judge_t < 1.3:
		var a := 1.0 - smoothstep(0.9, 1.3, station.judge_t)
		var worth: int = station.marks[-1] if not station.marks.is_empty() else 0
		_text(Vector2(mid, size.y * 0.32 - 14 * k * station.judge_t), station.judge, int((34 if worth >= 10 else 27) * k), Color(GOLD if worth >= 6 else (PALE if worth > 0 else BAD), a))


## The butt that was hit last, large, with this round's holes in it.
func _face(k: float) -> void:
	if station.last_butt < 0:
		return
	var c := Vector2(size.x - 104 * k, 112 * k)
	var r := 76.0 * k
	draw_circle(c, r + 5 * k, Color(0.05, 0.03, 0.03, 0.55), true, -1.0, true)
	for f: Array in FACE:
		draw_circle(c, r * f[0] / 0.72, f[1], true, -1.0, true)
	for h: Array in station.holes:
		if h[0] == station.last_butt:
			var p := c + Vector2(h[1].x, -h[1].y) * r / 0.72
			draw_circle(p, 4.4 * k, Color(PALE, 0.95), true, -1.0, true)
			draw_circle(p, 3.0 * k, Color(0.08, 0.05, 0.04), true, -1.0, true)
	_text(c + Vector2(0, r + 24 * k), "%d paces" % station.Yard.BUTTS[station.last_butt][3], int(15 * k), PALE, _body)
