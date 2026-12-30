extends "res://scripts/outpost/stores/station_hud.gd"
## The words and the ring round the light at Vell's table. It only reads rune_station.gd and draws.


func _draw() -> void:
	if not _ready_to_draw():
		return
	var k := size.y / 720.0
	var mid := size.x * 0.5
	_shade(0.0, (320 if station.step == "done" else 150) * k, 0.95 if station.step == "done" else 0.75, 0.0)
	_shade(size.y - 150 * k, size.y, 0.0, 0.8)
	var n: int = station.lines.size()
	for i in n:
		var c := Vector2(mid + (i - (n - 1) * 0.5) * 24 * k + (int(station.lines[i].rune) - 1) * 14 * k, 26 * k)
		var cut: bool = i < station.marks.size()
		var good: bool = cut and station.marks[i] >= 0.6
		UiTheme.draw_diamond(self, c, (6.5 if i == station.line and not cut else 4.5) * k, GOLD if good else (BAD if cut else Color(PALE, 0.45)), cut)
	if station.step == "done":
		var a := smoothstep(0.3, 0.9, station.done_t)
		var s: float = station.total()
		_text(Vector2(mid, 74 * k), "Vell says nothing for once" if s >= 0.85 else ("A true hand" if s >= 0.6 else ("It may yet read as a rune" if s >= 0.3 else "The stone forgives you")), int(34 * k), Color(GOLD, a))
		_text(Vector2(mid, size.y - 66 * k), station.told, int(20 * k), Color(PALE, a), _body)
		_text(Vector2(mid, size.y - 30 * k), Controls.fill("{Click} to go on"), int(16 * k), Color(PALE, a * 0.8), _body)
		return
	_text(Vector2(mid, 74 * k), "Cut the runes", int(34 * k), GOLD)
	var words := "Keep the point on the light as it runs along the line" if station.cutting else "Bring the point to the light"
	_text(Vector2(mid, size.y - 56 * k), "%s:  %s" % [words, "left stick" if Controls.on_pad else "move the mouse"], int(20 * k), PALE, _body)
	_text(Vector2(mid, size.y - 26 * k), Controls.fill("{close} to put it down"), int(14 * k), Color(PALE, 0.7), _body)
	if is_instance_valid(station._slate):
		var g: Vector2 = station.guide
		var c: Vector2 = station.cam.unproject_position(station._slate.to_global(Vector3(g.x, g.y, 0)))
		var r: float = station.cam.unproject_position(station._slate.to_global(Vector3(g.x + station.OFF * 0.55, g.y, 0))).distance_to(c)
		var near: bool = station.tip.distance_to(g) < station.ON * 1.4
		draw_arc(c, r, 0, TAU, 48, Color(0.05, 0.03, 0.03, 0.55), 5 * k, true)
		draw_arc(c, r, 0, TAU, 48, Color(GOLD, 0.95) if near else Color(PALE, 0.8), 2.4 * k, true)
	_judge(k, mid)
