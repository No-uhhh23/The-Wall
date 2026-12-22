extends Wonder
## The Swing: a rope swing under a great red tree. From the trail it is going,
## high and steady, with nobody on it. Come close and it stops dead. Push it, and
## somebody is glad.

const LIMB := 4.7            # how high the ropes hang from
const LONG := 3.9
const AT := Vector3(3.1, 0, -0.2)

var _pivot := Node3D.new()
var _swing := 0.0            # radians, how far it goes
var _t := 0.0
var _held := false
var _pushed := -1.0
var _creak := 0.0


func build() -> void:
	var y := g(0, 0)
	TownProps.grow(self, [["spreading", Transform3D(Basis(Vector3.UP, 1.9).scaled(Vector3.ONE * 1.75), Vector3(0, y - 0.1, 0)), Color(0.56, 0.17, 0.07)]])
	var c := CylinderShape3D.new()
	c.radius = 0.85
	c.height = 5.0
	body_of(c, Transform3D(Basis(), Vector3(0, y + 2.3, 0)))
	await breathe()
	var foot := g(AT.x, AT.z)
	# The limb it hangs from, worn pale where the ropes have rubbed.
	tm.tube([Vector3(0.1, y + 3.5, 0), Vector3(1.1, y + 4.25, -0.05), Vector3(2.3, foot + LIMB - 0.02, -0.16), Vector3(3.3, foot + LIMB + 0.03, -0.22), Vector3(4.4, foot + LIMB + 0.32, -0.1), Vector3(5.6, foot + LIMB + 0.95, 0.25)], [0.36, 0.25, 0.185, 0.155, 0.10, 0.02], "log", 14)
	tm.tube([Vector3(3.9, foot + LIMB + 0.18, -0.15), Vector3(4.6, foot + LIMB + 0.3, -0.85), Vector3(5.2, foot + LIMB + 0.75, -1.5)], [0.085, 0.05, 0.01], "log", 9)
	commit("Limb", null, 300.0).material_override = look("swing_bark", "wonder_ware", {"base": Color(0.235, 0.18, 0.135), "deep": Color(0.055, 0.042, 0.035), "high": Color(0.36, 0.30, 0.23), "spot": Color(0.17, 0.18, 0.10), "spots": 0.5, "grain": Vector3(2.0, 15.0, 15.0), "grain_amount": 0.8, "gloss": 0.1, "baked": 0.0})
	add_child(_pivot)
	_pivot.position = Vector3(AT.x, foot + LIMB - 0.13, AT.z)
	sculpt("swing", look("swing_wood", "wonder_ware", {"base": Color(0.33, 0.235, 0.145), "deep": Color(0.10, 0.065, 0.04), "high": Color(0.55, 0.44, 0.30), "spot": Color(0.25, 0.20, 0.14), "spots": 0.4, "grain": Vector3(5.0, 45.0, 45.0), "grain_amount": 0.6, "gloss": 0.32}), Transform3D(Basis(), Vector3(0, -LONG, 0)), _pivot, 160.0)
	await breathe()
	use_spot(Vector3(AT.x, foot + 0.8, AT.z), 2.4, func() -> String: return "Push the swing" if _held and _pushed < 0.0 else "", func() -> void:
		_pushed = 0.0
		_held = false
		_t = 0.0
		sound("swing_child", Vector3(AT.x, foot + 1.2, AT.z), -2.0, 1.0, 40.0))
	boulders([[-3.4, 1.6, 0.7], [-3.0, 2.6, 0.4]])
	chest(Vector3(-2.2, g(-2.2, 2.6), 2.6), 2, 0.7)


func tick(delta: float, d: float) -> void:
	_t += delta
	var p := you()
	var near := Vector2(p.x - AT.x, p.z - AT.z).length()
	if _pushed >= 0.0:
		var was := _pushed
		_pushed += delta
		_swing = move_toward(_swing, 0.95 if _pushed < 9.0 else 0.0, delta * 0.28)
		if was < 13.0 and _pushed >= 13.0:
			sound("swing_child", _pivot.position + Vector3(0, -3, 0), -8.0, 0.86, 30.0)
			if not keepsake(&"wonder_ribbon"):
				say("\"Again.\"", 4.0)
		if _pushed > 60.0:
			_pushed = -1.0
	elif near < 7.0 and in_view(to_global(_pivot.position + Vector3(0, -2, 0)), 1.0):
		if not _held:
			_held = true                              # all at once, as if caught by the ropes
			sound("ship_creak", _pivot.position, -8.0, 1.9, 25.0)
		_swing = move_toward(_swing, 0.0, delta * 2.6)
	elif d > 13.0:
		_held = false
		_swing = move_toward(_swing, 0.62, delta * 0.16)
	_pivot.rotation = Vector3(sin(_t * 1.58) * _swing, 0, sin(_t * 0.7) * 0.02)
	_creak -= delta
	if _creak < 0.0 and _swing > 0.15:
		_creak = PI / 1.58
		sound("ship_creak", _pivot.position, -15.0 + _swing * 6.0, rng.randf_range(2.0, 2.3), 45.0)


func rest() -> void:
	_pushed = -1.0
	_held = false
	_swing = 0.62
