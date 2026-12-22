extends SmallWonder
## A tune, very faint, off to one side of the road. It is a music box on a stump, running
## down. It is always just running down when you find it.

var _p: AudioStreamPlayer3D
var _wound := -1.0
var _top := Vector3.ZERO
var _spin: MeshInstance3D
var _loop := 0.0


func build() -> void:
	var y := g(0, 0)
	sculpt("stump", ware("bark", BARK), Transform3D(Basis(Vector3.UP, turn_of * 1.3), Vector3(0, y, 0)), null, 200.0)
	var c := CylinderShape3D.new()
	c.radius = 0.28
	c.height = 0.6
	body_of(c, Transform3D(Basis(), Vector3(0, y + 0.25, 0)))
	_top = Vector3(0.02, y + 0.522, -0.02)
	_spin = sculpt("music_box", ware("walnut", {"base": Color(0.25, 0.125, 0.060), "deep": Color(0.050, 0.022, 0.012), "high": Color(0.62, 0.43, 0.19), "spot": Color(0.33, 0.17, 0.075), "spots": 0.4, "grain": Vector3(5.0, 34.0, 34.0), "grain_amount": 0.6, "gloss": 0.55}), Transform3D(Basis(Vector3.UP, mine([0.3, -0.4, 0.1, 0.6])), _top), null, 70.0)
	_p = AudioStreamPlayer3D.new()
	_p.stream = load(SOUNDS % "box_tune")
	_p.unit_size = 5.0
	_p.max_distance = 70.0
	_p.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	add_child(_p)
	_p.position = _top + Vector3(0, 0.1, 0)
	use_spot(_top, 1.7, func() -> String: return "Wind it up" if _wound < 0.0 else "", func() -> void:
		_wound = 0.0
		sound("reel", _top, -8.0, 1.8, 14.0)
		_p.play()
		_p.pitch_scale = 1.0)
	find(mine(["book", "purse", "jar", "scrolls"]), on(0.55, 0.5), 0.8, true)


func tick(delta: float, d: float) -> void:
	if _wound < 0.0:
		if d > 7.0 and d < 70.0 and not _p.playing:          # it plays until you are nearly there
			_loop -= delta
			if _loop < 0.0:
				_loop = rng.randf_range(2.0, 6.0)
				_p.pitch_scale = mine([0.94, 1.0, 0.88, 1.06])
				_p.play()
		elif d <= 7.0 and _p.playing:
			_p.pitch_scale = maxf(_p.pitch_scale - delta * 0.42, 0.2)
			if _p.pitch_scale <= 0.21:
				_p.stop()
		return
	var was := _wound
	_wound += delta
	if was < 13.5 and _wound >= 13.5 and is_instance_valid(player):      # and behind you, somebody has the last line by heart
		var c := camera()
		var back := (to_local(c.global_position + c.global_basis.z * 3.5) if c else you() + Vector3(0, 0, 3.5))
		sound("hum_behind", Vector3(back.x, g(back.x, back.z) + 1.5, back.z), -2.0, 1.0, 20.0)
	if was < 17.0 and _wound >= 17.0:
		say(mine(["Somebody hummed the last line. Not the box.", "You know this tune. You do not know from where.", "Inside the lid, scratched small: IT LIKES THIS ONE.", "It stops one note early. It always has."]), 5.0)
	if _wound > 30.0:
		_wound = -1.0
		_p.stop()


func rest() -> void:
	_wound = -1.0
	_p.stop()
