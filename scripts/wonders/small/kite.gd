extends SmallWonder
## A string tied to a stone, going straight up. A very long way up there is a kite. It has
## been flying since before the road.

const HIGH := 52.0
var _kite := Node3D.new()
var _up := 1.0                        # how much string is out
var _reel := 0.0                      # which way it is going
var _line: MeshInstance3D
var _im := ImmediateMesh.new()
var _foot := Vector3.ZERO
var _told := false


func build() -> void:
	await boulders([[0.0, 0.0, 0.62], [0.95, 0.5, 0.26]])
	_foot = on(0, 0, 0.42)
	for k in 3:
		tm.tube([_foot + Vector3(0.50, -0.30 + 0.03 * k, 0.1), _foot + Vector3(0.28, 0.04 + 0.03 * k, -0.35), _foot + Vector3(-0.3, 0.05 + 0.02 * k, -0.3), _foot + Vector3(-0.52, -0.28 + 0.02 * k, 0.1)], [0.007, 0.007, 0.007, 0.007], "log", 5)
	commit("Wound", null, 40.0, false).material_override = ware("cord", POLE.merged({"base": Color(0.55, 0.49, 0.37), "grain": Vector3.ONE * 90.0}, true))
	add_child(_kite)
	var st := SurfaceTool.new()                             # two panes of cloth over crossed sticks, bellied by the wind
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-1.0, 1.0]:
		for i in 6:
			for j in 12:
				for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var v := q.y / 12.0
					var wide := 0.62 * (v / 0.68 if v < 0.68 else (1.0 - v) / 0.32)
					var u := q.x / 6.0
					st.set_uv(Vector2(0.5 + 0.5 * sx * u, v))
					st.set_normal(Vector3(sx * 0.35, 0, -1).normalized())
					st.add_vertex(Vector3(sx * u * wide, (v - 0.6) * 1.75, 0.10 * u + 0.11 * sin(u * PI) * sin(v * PI)))
	var cloth := MeshInstance3D.new()
	cloth.mesh = st.commit()
	cloth.material_override = look("small_kite%d" % (turn_of % 4), "wonder_kite", {"one": mine([Color(0.62, 0.10, 0.05), Color(0.72, 0.47, 0.06), Color(0.07, 0.22, 0.42), Color(0.55, 0.50, 0.40)]), "two": mine([Color(0.75, 0.66, 0.48), Color(0.50, 0.09, 0.05), Color(0.72, 0.66, 0.50), Color(0.10, 0.10, 0.12)])})
	_kite.add_child(cloth)
	var tail := SurfaceTool.new()
	tail.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 26:
		for q: Array in [[i, -1], [i, 1], [i + 1, 1], [i, -1], [i + 1, 1], [i + 1, -1]]:
			tail.set_uv(Vector2(0.5 + 0.5 * int(q[1]), 1.0 + int(q[0]) / 26.0))
			tail.set_normal(Vector3(0, 0, -1))
			tail.add_vertex(Vector3(0.012 * int(q[1]) * (1.0 if int(q[0]) % 4 else 6.0), -1.05 - 0.10 * int(q[0]), 0))
	var t := MeshInstance3D.new()
	t.mesh = tail.commit()
	t.material_override = cloth.material_override
	_kite.add_child(t)
	tm.tube([Vector3(0, 0.71, 0.02), Vector3(0, -1.05, 0.02)], [0.011, 0.011], "log", 6)
	tm.tube([Vector3(-0.62, 0.14, 0.11), Vector3(0, 0.14, 0.02), Vector3(0.62, 0.14, 0.11)], [0.009, 0.011, 0.009], "log", 6)
	commit("Sticks", _kite, 120.0).material_override = ware("poles", POLE)
	_kite.scale = Vector3.ONE * 1.5
	_line = MeshInstance3D.new()
	_line.mesh = _im
	_line.material_override = look("small_line", "wonder_line")
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_line)
	use_spot(_foot + Vector3(0, 0.5, 0), 2.3, func() -> String:
		if _reel != 0.0:
			return ""
		return "Reel it in" if _up > 0.5 else "Let it go", func() -> void:
		_reel = -1.0 if _up > 0.5 else 1.0
		sound("reel", _foot, -4.0, 1.0 if _reel < 0.0 else 1.3, 30.0))
	find(mine(["scrolls", "purse", "boots", "book"]), on(-0.9, 0.5), 0.4, true)
	_put()


func _put() -> void:
	var t := Time.get_ticks_msec() * 0.001 + turn_of * 7.0
	var high := lerpf(1.35, HIGH, _up * _up * (3.0 - 2.0 * _up))
	var top := _foot + Vector3((4.0 + 16.0 * _up) * _up + 0.55 + 2.4 * _up * sin(t * 0.31), high + 1.6 * _up * sin(t * 0.47), 0.4 + 5.0 * _up * sin(t * 0.23) + 9.0 * _up)
	_kite.position = top
	var face := (_foot - top)
	_kite.basis = Basis.looking_at(Vector3(face.x, face.y * 0.55, face.z).normalized(), Vector3.UP).rotated(Vector3.UP, 0.1 * sin(t * 0.9)) * Basis(Vector3.BACK, 0.12 * sin(t * 1.3)) * Basis.from_scale(Vector3.ONE * (1.5 + 1.1 * _up))
	_im.clear_surfaces()
	_im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
	for i in 25:
		var u := i / 24.0
		_im.surface_add_vertex(_foot.lerp(top, u) + Vector3(0, -sin(u * PI) * 2.2 * _up, 0))
	_im.surface_end()


func tick(delta: float, _d: float) -> void:
	if _reel != 0.0:
		_up = clampf(_up + _reel * delta * 0.17, 0.0, 1.0)
		if _up == 0.0 or _up == 1.0:
			if _reel < 0.0:
				say(mine(["Something is written along the tail: LET GO.", "The string is wet for the last forty feet. There are no clouds.", "Two small teeth marks in the crossbar. They are not from an animal.", "Sewn into the cloth, very small: IF FOUND, PLEASE FLY."]), 6.0)
				if not today("paid"):
					done_today("paid")
					find("purse", on(1.4, -0.9), 0.7)
			_reel = 0.0
	_put()


func rest() -> void:
	_up = 1.0
	_reel = 0.0
	_put()
