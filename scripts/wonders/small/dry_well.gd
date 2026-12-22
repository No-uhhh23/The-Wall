extends SmallWonder
## A dry well with a good deal of down in it. Drop a stone and listen. It takes its time.

var _n := 0
var _t := -1.0
var _stone: MeshInstance3D
var _given := false


func build() -> void:
	var y := g(0, 0)
	sculpt("curb", stone("small_curb%d" % biome, Color(0.27, 0.255, 0.235), Color(0.38, 0.355, 0.32), earth().lerp(Color(0.15, 0.19, 0.06), 0.6), 0.55, 0.3), Transform3D(Basis(Vector3.UP, turn_of * 1.7), Vector3(0, y, 0)), null, 260.0)
	solid("curb", Transform3D(Basis(Vector3.UP, turn_of * 1.7), Vector3(0, y, 0)))
	var c := CylinderShape3D.new()
	c.radius = 0.9
	c.height = 0.5
	body_of(c, Transform3D(Basis(), Vector3(0, y - 0.02, 0)))
	var disc := MeshInstance3D.new()                          # what is in it: dark, and more of it the longer you look
	var q := PlaneMesh.new()
	q.size = Vector2(1.9, 1.9)
	disc.mesh = q
	disc.material_override = look("small_shaft", "wonder_shaft")
	disc.position = Vector3(0, y + 0.25, 0)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	disc.visibility_range_end = 120.0
	add_child(disc)
	_stone = MeshInstance3D.new()
	_stone.mesh = BeyondRocks.boulder(11 + turn_of, BeyondRocks.CUTS[int(BeyondWorldGen.KIN[biome])][0], BeyondRocks.material("boulder"))
	_stone.scale = Vector3.ONE * 0.085
	_stone.visible = false
	add_child(_stone)
	use_spot(Vector3(0, y + 0.7, 0), 2.1, func() -> String: return ["Drop a stone", "Drop another", "Drop one more", "Say hello"][_n] if _t < 0.0 and _n < 4 else "", func() -> void:
		_t = 0.0
		if _n < 3:
			sound("stone_fall", Vector3(0, y + 0.3, 0), -2.0, 1.0, 30.0))
	find(mine(["bowl", "stone", "jar", "sack"]), on(1.75, -0.6), 0.4, true)


func tick(delta: float, _d: float) -> void:
	if _t < 0.0:
		return
	var was := _t
	_t += delta
	var y := g(0, 0)
	var at := func(s: float) -> bool: return was < s and _t >= s
	match _n:
		0:
			if at.call(4.5):
				say("You do not hear it land.", 3.5)
			if _t > 6.0:
				_next()
		1:                                                    # it comes back
			if at.call(5.0):
				sound("stone_fall", Vector3(0, y + 0.3, 0), 0.0, 1.35, 30.0)
			if at.call(6.2):
				_stone.visible = true
				sound("pins_knock", Vector3(0.9, y + 0.5, -1.2), -8.0, 1.8, 25.0)
			if _t > 6.2:
				var u := minf((_t - 6.2) / 1.1, 1.0)
				_stone.position = Vector3(0, y + 0.3, 0).lerp(on(1.0, -1.5, 0.05), u) + Vector3(0, sin(u * PI) * 1.8, 0)
				_stone.rotation = Vector3(u * 9.0, u * 5.0, 0)
			if _t > 8.0:
				say("That is your stone.", 3.5)
				_next()
		2:
			if at.call(4.0):
				sound("near_breath", Vector3(0, y + 0.3, 0), 0.0, 0.8, 25.0)
			if at.call(5.6):
				say(mine(["\"Ow,\" says somebody, a long way down.", "\"Do you mind?\"", "\"Is it morning?\" somebody asks.", "\"We have enough stones.\""]), 4.0)
				if not today("paid"):
					done_today("paid")
					find("purse", on(-0.6, -1.55), 1.0)
					sound("pins_knock", on(-0.6, -1.5), -8.0, 2.1, 25.0)
			if _t > 7.0:
				_next()
		3:
			if at.call(2.4):
				sound("whisper", Vector3(0, y + 0.4, 0), -2.0, 0.8, 25.0)
			if at.call(3.0):
				say(mine(["\"Hello,\" says the well, in your voice, a little late.", "\"Hello.\"  \"Hello.\"  \"Hello.\"  The last one is much nearer.", "\"You are leaning over too far.\"", "\"Hello yourself. Mind the third step.\" There are no steps."]), 5.0)
			if _t > 5.0:
				_next()


func _next() -> void:
	_t = -1.0
	_n += 1


func rest() -> void:
	_n = 0
	_t = -1.0
	_stone.visible = false
