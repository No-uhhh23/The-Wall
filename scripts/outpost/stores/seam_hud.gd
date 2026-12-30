extends "res://scripts/outpost/stores/station_hud.gd"
## What sewing a strap says on the screen (seam_station.gd).


func _draw() -> void:
	if not _ready_to_draw():
		return
	var k := size.y / 720.0
	var mid := size.x * 0.5
	var done: bool = station.step == "done"
	_shade(0.0, 150 * k, 0.75, 0.0)
	_shade(size.y - 150 * k, size.y, 0.0, 0.8)
	for i in station.STITCHES:
		var sewn: bool = i < station.scores.size()
		UiTheme.draw_diamond(self, Vector2(mid + (i - (station.STITCHES - 1) * 0.5) * 24 * k, 26 * k), (6.5 if i == station.stitch and not sewn else 4.5) * k,
				GOLD if sewn and station.scores[i] >= 0.6 else (BAD if sewn else Color(PALE, 0.45)), sewn)
	if done:
		var a := smoothstep(0.3, 0.9, station.done_t)
		var s: float = station.total()
		_text(Vector2(mid, 74 * k), "That will outlast you" if s >= 0.85 else ("It will hold" if s >= 0.6 else ("Mind it in the rain" if s >= 0.3 else "Well, it was a strap")), int(34 * k), Color(GOLD, a))
		_text(Vector2(mid, size.y - 66 * k), station.told, int(20 * k), Color(PALE, a), _body)
		_text(Vector2(mid, size.y - 30 * k), Controls.fill("{Click} to go on"), int(16 * k), Color(PALE, a * 0.8), _body)
		return
	_text(Vector2(mid, 74 * k), "Sew the strap", int(34 * k), GOLD)
	var words := "Hold to draw the thread" if not station.pulling else "Let go when the ring closes and the stitch lies flat"
	_text(Vector2(mid, size.y - 56 * k), "%s:  %s" % [words, Controls.fill("{Click}")], int(20 * k), PALE, _body)
	_text(Vector2(mid, size.y - 26 * k), Controls.fill("{close} to put it down"), int(14 * k), Color(PALE, 0.7), _body)
	if station.step == "draw" and is_instance_valid(station._slate):
		var at: Vector2 = (station.hole(station.stitch) + station.hole(station.stitch + 1)) * 0.5
		var c: Vector2 = station.cam.unproject_position(station._slate.to_global(Vector3(at.x, at.y, 0)))
		_closing(c, k, 1.0 - station.slack, GOLD if absf(station.slack) <= station.SNUG else PALE)
	_judge(k, mid)
