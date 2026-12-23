extends Wonder
## The Giant's Ninepins: nine pins on a hillside, each taller than you, and a ball.
## Give it a push. The hill keeps score, out loud, and bowls the ball back.

const BALL := Vector3(0, 0, -9.0)
const RAD := 0.78
const NUMBERS := ["\"HM,\" says the hill.", "\"ONE,\" says the hill, not unkindly.", "\"TWO,\" says the hill.", "\"THREE,\" says the hill.", "\"FOUR,\" says the hill.", "\"FIVE,\" says the hill. \"BETTER.\"", "\"SIX,\" says the hill. It is leaning in.", "\"SEVEN!\" says the hill.", "\"EIGHT!\" says the hill. \"OH, EIGHT!\"", "\"NINE!\" roars the hill, and stones roll off it for a while."]

var _pins: Array = []               # {body, home}
var _ball: RigidBody3D
var _home := Transform3D()
var _roll := -1.0
var _score := 0
var _back := -1.0
var _from: Array = []
var _hit := false
var _rumble := 0.0


func build() -> void:
	var wood := look("ninepin", "wonder_ware", {"base": Color(0.42, 0.34, 0.24), "deep": Color(0.11, 0.08, 0.05), "high": Color(0.62, 0.53, 0.39), "spot": Color(0.27, 0.28, 0.17), "spots": 0.4, "grain": Vector3(16.0, 1.6, 16.0), "grain_amount": 0.75, "gloss": 0.2})
	var red := look("ninepin_king", "wonder_ware", {"base": Color(0.36, 0.10, 0.07), "deep": Color(0.10, 0.03, 0.02), "high": Color(0.55, 0.40, 0.27), "spot": Color(0.42, 0.33, 0.23), "spots": 0.6, "grain": Vector3(16.0, 1.6, 16.0), "grain_amount": 0.6, "gloss": 0.24})
	var row := 0
	for n in [1, 2, 3, 2, 1]:
		for i in n:
			var x: float = (i - (n - 1) * 0.5) * 1.75
			var z := 3.4 + row * 1.35
			var king: bool = n == 3 and i == 1
			var b := _loose(wood if not king else red, "ninepin", Vector3(x, g(x, z) + 0.01, z), 60.0, 1.12 if king else 1.0)
			var c := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.29
			cyl.height = 2.3
			c.shape = cyl
			c.position.y = 1.15
			b.add_child(c)
			_pins.append({"body": b, "home": b.transform})
		row += 1
		await breathe()
	_ball = _loose(stone("ninepin_ball", Color(0.27, 0.26, 0.245), Color(0.40, 0.38, 0.34), Color(0.16, 0.18, 0.08), 0.25, 0.0), "bowl", Vector3(BALL.x, g(BALL.x, BALL.z) + RAD, BALL.z), 420.0, 1.0)
	var s := CollisionShape3D.new()
	var ball := SphereShape3D.new()
	ball.radius = RAD
	s.shape = ball
	_ball.add_child(s)
	_ball.contact_monitor = true
	_ball.max_contacts_reported = 6
	_home = _ball.transform
	use_spot(_ball.position, 2.3, func() -> String: return "Bowl" if _roll < 0.0 and _back < 0.0 else "", _bowl)
	# The lane, trodden bare, with a rail of boulders to keep it honest.
	var rail: Array = []
	for i in 7:
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.8:
				rail.append([side * rng.randf_range(4.2, 5.0), -8.0 + i * 2.8, rng.randf_range(0.35, 0.8)])
	rail.append_array([[-1.8, 11.4, 1.1], [0.4, 11.9, 1.4], [2.4, 11.2, 1.0]])
	await boulders(rail)
	chest(Vector3(4.6, g(4.6, 10.4), 10.4), 3, -0.5)


func _loose(mat: Material, what: String, at: Vector3, heavy: float, size: float) -> RigidBody3D:
	var b := RigidBody3D.new()
	b.mass = heavy
	b.freeze = true
	b.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	b.position = at
	b.rotation.y = rng.randf() * TAU
	b.set_meta("nothing_to_find", true)
	add_child(b)
	sculpt(what, mat, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO), b, 420.0)
	return b


func _bowl() -> void:
	var p := you()
	var way := Vector3(_ball.position.x - p.x, 0, _ball.position.z - p.z)
	if way.length() < 0.2:
		way = Vector3(0, 0, 1)
	way = way.normalized()
	for s: Dictionary in _pins:
		(s.body as RigidBody3D).freeze = false
	_ball.freeze = false
	_ball.linear_velocity = global_basis * way * 13.5
	_ball.angular_velocity = global_basis * way.cross(Vector3.DOWN) * 13.5 / RAD
	_roll = 0.0
	_hit = false
	_score = 0
	sound("pins_push", _ball.position, 0.0, 1.0, 60.0)


func _count() -> int:
	var n := 0
	for s: Dictionary in _pins:
		var b: RigidBody3D = s.body
		if b.basis.y.normalized().y < 0.75 or b.position.distance_to((s.home as Transform3D).origin) > 1.6:
			n += 1
	return n


func tick(delta: float, _d: float) -> void:
	if _roll >= 0.0:
		_roll += delta
		_rumble -= delta
		if _rumble < 0.0 and not _ball.freeze and _ball.linear_velocity.length() > 2.0:
			_rumble = 0.45
			sound("pins_roll", _ball.position, -6.0, clampf(_ball.linear_velocity.length() / 12.0, 0.6, 1.2), 50.0)
		var down := _count()
		if down > _score:
			sound("pins_crash" if not _hit else "pins_knock", (_pins[4].home as Transform3D).origin, 2.0 if not _hit else -4.0, rng.randf_range(0.9, 1.1), 120.0)
			if not _hit:
				shake(0.3, 30.0)
			_hit = true
			_score = down
		if _roll > 7.5:
			_roll = -1.0
			_judge()
	elif _back >= 0.0:
		var was := _back
		_back += delta
		if was < 3.0 and _back >= 3.0:                      # everything goes home again
			_from = [_ball.transform]
			_ball.freeze = true
			for s: Dictionary in _pins:
				_from.append((s.body as RigidBody3D).transform)
				(s.body as RigidBody3D).freeze = true
			sound("pins_roll", _home.origin, -4.0, 0.7, 60.0)
		if _back >= 3.0:
			var t := smoothstep(0.0, 1.0, (_back - 3.0) / 3.0)
			_ball.transform = Transform3D(Basis(Vector3.RIGHT, -t * 14.0) * _home.basis, (_from[0] as Transform3D).origin.lerp(_home.origin, t) + Vector3(0, sin(t * PI) * 1.2, 0))
			for i in _pins.size():
				var u := smoothstep(0.0, 1.0, clampf((_back - 3.0 - i * 0.16) / 1.6, 0.0, 1.0))
				var a: Transform3D = _from[i + 1]
				var h: Transform3D = _pins[i].home
				(_pins[i].body as RigidBody3D).transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(h.basis.get_rotation_quaternion(), u)), a.origin.lerp(h.origin, u) + Vector3(0, sin(u * PI) * 0.6, 0))
		if _back > 6.4:
			_ball.transform = _home
			_back = -1.0


func _judge() -> void:
	_back = 0.0
	sound("hill_laugh" if _score >= 7 else "hill_hum", Vector3(0, 6, 60), 6.0 if _score >= 7 else 3.0, 1.0, 400.0)
	if _score >= 7:
		shake(0.4, 60.0)
	if _score < 7 or not keepsake(&"wonder_skittle"):
		say(NUMBERS[clampi(_score, 0, 9)], 4.5)


func rest() -> void:
	_roll = -1.0
	_back = -1.0
	for s: Dictionary in _pins:
		(s.body as RigidBody3D).freeze = true
		(s.body as RigidBody3D).transform = s.home
	_ball.freeze = true
	_ball.transform = _home
