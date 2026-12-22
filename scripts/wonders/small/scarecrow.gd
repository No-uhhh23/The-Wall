extends SmallWonder
## A scarecrow, and no field. Its back is to the road. Look away, and it is not.

var _body := Node3D.new()
var _head: MeshInstance3D
var _home := Vector3.ZERO
var _seen := false
var _turns := 0
var _said := false


func build() -> void:
	add_child(_body)
	_home = on(0, 0)
	_body.position = _home
	_body.rotation.y = PI
	var coat: Color = mine([Color(0.13, 0.115, 0.10), Color(0.17, 0.075, 0.055), Color(0.085, 0.11, 0.135), Color(0.15, 0.14, 0.075)])
	sculpt("scarecrow", ware("coat%d" % (turn_of % 4), {"base": coat, "deep": coat.darkened(0.75), "high": coat.lerp(Color(0.5, 0.44, 0.33), 0.45), "spot": coat.lerp(Color(0.30, 0.24, 0.14), 0.5), "spots": 0.5, "grain": Vector3.ONE * 80.0, "grain_amount": 0.35, "gloss": 0.06}), Transform3D(), _body, 220.0)
	_head = sculpt("scare_head", ware("sacking", {"base": Color(0.42, 0.35, 0.235), "deep": Color(0.035, 0.026, 0.02), "high": Color(0.58, 0.51, 0.37), "spot": Color(0.29, 0.23, 0.145), "spots": 0.6, "grain": Vector3.ONE * 95.0, "grain_amount": 0.35, "gloss": 0.05}), Transform3D(Basis(), Vector3(0.0, 1.50, 0.0)), _body, 220.0)
	find(mine(["purse", "boots", "jar", "purse"]), on(0.42, 0.3), 0.8, true)


func tick(delta: float, _d: float) -> void:
	var p := you()
	var to := p - _body.position
	var watched := in_view(_body.global_position + Vector3(0, 1.1, 0), 1.0)
	if watched:
		_seen = true
	elif _seen:                                            # you looked at it, and then you did not
		_seen = false
		_turns += 1
		_body.rotation.y = atan2(-to.x, -to.z)
		_head.rotation = Vector3(0, 0, [0.0, 0.32, -0.2, 0.45][_turns % 4])
		if night() > 0.5 and to.length() > 4.5 and _body.position.distance_to(_home) < 9.0:
			var q := _body.position + Vector3(to.x, 0, to.z).normalized() * 1.7
			_body.position = on(q.x, q.z)
		if _turns == 3 and not _said:
			_said = true
			say(mine(["There is straw on the road behind you.", "It has your hat on. You are wearing your hat.", "Its pockets are sewn shut. From the inside.", "No crow for a mile around."]), 4.5)
	elif to.length() < 2.0 and _turns > 0:
		_head.rotation.x = move_toward(_head.rotation.x, 0.25, delta)


func rest() -> void:
	_turns = 0
	_seen = false
	_body.position = _home
	_body.rotation.y = PI
	_head.rotation = Vector3.ZERO
