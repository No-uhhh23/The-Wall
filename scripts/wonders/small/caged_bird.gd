extends SmallWonder
## A wicker cage on a crooked pole, and a small bird in it that somebody means to come back for.

var _bird: MeshInstance3D
var _cage := Node3D.new()
var _free := -1.0
var _sing := 2.0
var _hop := 0.0
var _in := Vector3.ZERO


func build() -> void:
	var y := g(0, 0)
	sculpt("crook", ware("bark", BARK), Transform3D(Basis(), Vector3(0, y, 0)), null, 180.0)
	add_child(_cage)
	_cage.position = Vector3(0.70, y + 2.25, 0)
	tm.tube([Vector3.ZERO, Vector3(0, -0.36, 0)], [0.005, 0.005], "log", 5)
	commit("Cord", _cage, 60.0, false).material_override = ware("poles", POLE)
	sculpt("cage", ware("wicker", {"base": Color(0.45, 0.34, 0.20), "deep": Color(0.11, 0.075, 0.045), "high": Color(0.64, 0.52, 0.34), "spot": Color(0.33, 0.27, 0.17), "spots": 0.5, "grain": Vector3.ONE * 50.0, "grain_amount": 0.4, "gloss": 0.18}), Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(0, -1.03, 0)), _cage, 130.0)
	var col: Color = mine([Color(0.10, 0.24, 0.52), Color(0.55, 0.13, 0.06), Color(0.58, 0.44, 0.07), Color(0.42, 0.42, 0.45)])
	_bird = sculpt("crow_sit", ware("wren%d" % (turn_of % 4), {"base": col, "deep": col.darkened(0.75), "high": col.lerp(Color(0.95, 0.9, 0.8), 0.45), "spot": col.lerp(Color(0.8, 0.72, 0.55), 0.6), "spots": 0.5, "grain": Vector3.ONE * 60.0, "grain_amount": 0.35, "gloss": 0.25}), Transform3D(), self, 90.0)
	_in = _cage.position + Vector3(0, -0.835, 0.02)
	_bird.position = _in
	_bird.scale = Vector3.ONE * 0.44
	_bird.visible = not today("freed")
	use_spot(Vector3(0.6, y + 1.3, 0), 2.1, func() -> String: return "Open the cage" if _free < 0.0 and not today("freed") else "", func() -> void:
		_free = 0.0
		done_today("freed")
		sound("bird_free", _in, 0.0, 1.0, 50.0))
	find(mine(["sack", "jar", "bottles", "quiver"]), on(-0.35, 0.35), 0.6)


func tick(delta: float, d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	_cage.rotation.z = 0.05 * sin(t * 1.3) + (0.02 * sin(t * 9.0) if _bird.visible and _free < 0.0 else 0.0)
	if not _bird.visible:
		return
	if _free < 0.0:
		_sing -= delta
		_hop = maxf(_hop - delta * 4.0, 0.0)
		if _sing < 0.0:
			_sing = rng.randf_range(2.5, 5.5)
			_hop = 1.0
			_bird.rotation.y = rng.randf_range(-1.2, 1.2) if d > 9.0 else atan2(-(you().x - _in.x), -(you().z - _in.z))
			_bird.scale = Vector3.ONE * 0.44
			sound("bird_sing", _in, -6.0, rng.randf_range(0.95, 1.08), 60.0)
		_bird.position = _in + Vector3(0, 0.05 * sin(_hop * PI), 0)
		return
	var was := _free
	_free += delta                                           # out, once round your head, up; later it remembers
	var p := you()
	var over := Vector3(p.x, p.y + 2.1, p.z)
	var u := _free
	var q: Vector3
	if u < 1.0:
		q = _in.lerp(over + Vector3(1.2, 0, 0), smoothstep(0.0, 1.0, u))
	elif u < 4.2:
		q = over + Vector3(cos((u - 1.0) * 3.4) * 1.2, 0.25 * sin(u * 5.0), sin((u - 1.0) * 3.4) * 1.2)
	else:
		q = over + Vector3(cos(3.2 * 3.4), 0, sin(3.2 * 3.4)) * 1.2 + Vector3(5.0, 4.6, 2.0) * (u - 4.2)
	var way := q - _bird.position
	if way.length() > 0.001:
		_bird.basis = Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT).scaled(Vector3(1.0 + 0.6 * absf(sin(t * 34.0)), 1.0, 1.0) * 0.44)
	_bird.position = q
	if was < 9.0 and _free >= 9.0:
		_bird.visible = false
		var drop := on(p.x + 0.9, p.z + 0.5)
		find("purse", drop, 1.0)
		sound("bird_sing", drop + Vector3(0, 6, 0), -2.0, 1.1, 60.0)
		say(mine(["Something small falls at your feet. Then a wing, very high up.", "It comes back once, and lets something go.", "It has kept this in there with it the whole time.", "Thank you, in bird."]), 5.0)


func rest() -> void:
	if _free >= 0.0:
		_free = -1.0
		_bird.visible = false
