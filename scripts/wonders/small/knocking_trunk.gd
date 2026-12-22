extends SmallWonder
## A travelling trunk, dropped by the road in a hurry. It is knocking.

var _box := Node3D.new()
var _hinge := Node3D.new()
var _open := -1.0
var _next := 1.0
var _jolt := 0.0
var _run := Vector2.ZERO


func build() -> void:
	add_child(_box)
	var y := g(0, 0)
	_box.position = Vector3(0, y - 0.03, 0)
	_box.rotation = Vector3(0.05, mine([0.3, -0.4, 0.7, 0.1]), -0.06)
	var hide := look("small_trunk%d" % (turn_of % 4), "wonder_trunk", {"hide": mine([Color(0.20, 0.105, 0.050), Color(0.115, 0.075, 0.060), Color(0.085, 0.11, 0.075), Color(0.19, 0.055, 0.040)])})
	sculpt("trunk", hide, Transform3D(), _box, 200.0)
	_box.add_child(_hinge)
	_hinge.position = Vector3(0, 0.475, 0.30)
	sculpt("trunk_lid", hide, Transform3D(), _hinge, 200.0)
	var c := BoxShape3D.new()
	c.size = Vector3(1.0, 0.62, 0.62)
	body_of(c, Transform3D(Basis(), Vector3(0, 0.31, 0)), _box)
	use_spot(Vector3(0, y + 0.6, 0), 2.0, func() -> String: return "Open it" if _open < 0.0 and not today("opened") else "", func() -> void:
		_open = 0.0
		done_today("opened")
		var p := you()
		_run = Vector2(-p.x, -p.z).normalized().rotated(0.5)
		sound("trunk_open", on(0, 0, 0.5), 2.0, 1.0, 45.0))
	if today("opened"):
		_hinge.rotation.x = 1.9
		_inside()


## What they left you, on the bottom boards.
func _inside() -> void:
	find(mine(["book", "purse", "boots", "bottles"]), _box.transform * Vector3(0.12, 0.10, 0.02), 0.5)


func tick(delta: float, d: float) -> void:
	if _open < 0.0:
		if today("opened"):
			return
		_next -= delta
		_jolt = maxf(_jolt - delta * 3.0, 0.0)
		if _next < 0.0:
			_next = rng.randf_range(2.0, 4.5) if d > 7.0 else rng.randf_range(0.9, 1.8)      # it can tell that you are there
			_jolt = 1.0
			sound("door_knock", on(0, 0, 0.3), -3.0, rng.randf_range(1.25, 1.4), 65.0)
		_box.rotation.z = -0.06 + 0.035 * _jolt * sin(_jolt * 38.0)
		_hinge.rotation.x = 0.10 * _jolt * absf(sin(_jolt * 25.0))
		return
	var was := _open
	_open += delta
	_hinge.rotation.x = 1.9 * (1.0 - exp(-_open * 7.0) * cos(_open * 11.0)) if _open < 2.0 else 1.9
	for k in 9:                                              # small feet, going away
		var at := 0.9 + k * 0.17
		if was < at and _open >= at:
			var q := _run * (1.2 + k * 0.95)
			sound("small_step", on(q.x, q.y, 0.1), -3.0 - k * 1.2, rng.randf_range(0.95, 1.1), 35.0)
	if was < 0.1 and _open >= 0.1:
		_inside()
	if was < 1.2 and _open >= 1.2:
		say(mine(["There is nobody in it.", "Nobody in it. The boards are still warm.", "Scratches, all over the inside. They are tallies.", "Whoever it was has left you something for the trouble."]), 3.5)
	if was < 5.5 and _open >= 5.5:
		var q := _run * 11.0
		sound("whisper", on(q.x, q.y, 0.5), 0.0, 1.35, 45.0)
		say(mine(["\"Thank you,\" says nobody.", "\"Do not tell them which way I went.\"", "\"What year is it?\"", "\"There were two of us in there.\""]), 4.5)


func rest() -> void:
	_open = -1.0
	_hinge.rotation.x = 1.9 if today("opened") else 0.0
