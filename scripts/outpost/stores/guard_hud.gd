extends "res://scripts/outpost/stores/station_hud.gd"
## The words and the closing ring over the Armory's practice arm. It only reads guard_station.gd and draws.


func _draw() -> void:
	if not _ready_to_draw():
		return
	var k := size.y / 720.0
	var mid := size.x * 0.5
	_shade(0.0, 130 * k, 0.75, 0.0)
	_shade(size.y - 150 * k, size.y, 0.0, 0.8)
	var n: int = station.BLOWS
	for i in n:
		var c := Vector2(mid + (i - (n - 1) * 0.5) * 24 * k, 26 * k)
		var m: String = station.marks[i] if i < station.marks.size() else ""
		var good := m in ["Clean", "Good"]
		UiTheme.draw_diamond(self, c, (6.5 if i == station.blow else 4.5) * k, GOLD if good else (BAD if m != "" else Color(PALE, 0.45)), m != "")
	if station.step == "done":
		var a := smoothstep(0.3, 0.9, station.done_t)
		var s: float = station.total()
		_text(Vector2(mid, 74 * k), "Like the Wall itself" if s >= 0.85 else ("Steady on your feet" if s >= 0.6 else ("Bruised, and wiser" if s >= 0.3 else "Flat on your back")), int(34 * k), Color(GOLD, a))
		_text(Vector2(mid, size.y - 66 * k), station.told, int(20 * k), Color(PALE, a), _body)
		_text(Vector2(mid, size.y - 30 * k), Controls.fill("{Click} to go on"), int(16 * k), Color(PALE, a * 0.8), _body)
		return
	_text(Vector2(mid, 74 * k), "Hold the shield", int(34 * k), GOLD)
	_text(Vector2(mid, size.y - 56 * k), "Meet each blow as it lands:  %s" % ("left, up or right on the directional buttons" if Controls.on_pad else "left click for left, right click for right, Space for above"), int(20 * k), PALE, _body)
	_text(Vector2(mid, size.y - 26 * k), Controls.fill("{close} to put it down"), int(14 * k), Color(PALE, 0.7), _body)
	var t: float = station._t / station._long
	if t > 0.0 and not station._settled:
		var c: Vector2 = station.cam.unproject_position(station.rooms.to_global(station._foot + station.SIDES[station.side].at))
		c = c.clamp(Vector2(90, 150) * k, size - Vector2(90, 170) * k)
		var left := absf(station.left())
		_closing(c, k, t, GOLD if left <= station.CLEAN else (PALE if left <= station.FAIR else Color(PALE, 0.85)))
	_judge(k, mid)
