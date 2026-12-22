extends SmallWonder
## Spoons, keys and small bones hung from a dead branch. You hear them long before you see
## them, also when there is no wind.

var _hung: Array = []                 # {node, phase, long}
var _next := 1.0
var _rung := -1.0
var _wild := 0.0


func build() -> void:
	var y := g(0, 0)
	var bough := Curve3D.new()                              # as sculpted (small_things.py, chime_tree)
	for q: Vector3 in [Vector3(0.35, 2.42, 0.05), Vector3(0.63, 2.58, 0.10), Vector3(0.96, 2.69, 0.12), Vector3(1.30, 2.74, 0.09), Vector3(1.64, 2.73, 0.06), Vector3(1.97, 2.67, 0.06), Vector3(2.26, 2.56, 0.09), Vector3(2.52, 2.43, 0.10), Vector3(2.72, 2.30, 0.02)]:
		bough.add_point(q)
	var arm := func(t: float) -> Vector3: return bough.sample_baked(t * bough.get_baked_length()) + Vector3(0, y - 0.05, 0)
	sculpt("chime_tree", ware("bark", BARK), Transform3D(Basis(), Vector3(0, y, 0)), null, 300.0)
	var c := CylinderShape3D.new()
	c.radius = 0.2
	c.height = 2.4
	body_of(c, Transform3D(Basis(), Vector3(0, y + 1.1, 0)))
	await breathe()
	var metal := ware("pewter", {"base": Color(0.33, 0.32, 0.30), "deep": Color(0.07, 0.065, 0.06), "high": Color(0.60, 0.585, 0.55), "spot": Color(0.24, 0.17, 0.10), "spots": 0.4, "grain": Vector3.ONE * 60.0, "grain_amount": 0.3, "gloss": 0.7, "metal": 0.7, "baked": 0.0})
	var bone := ware("bone", {"base": Color(0.62, 0.56, 0.44), "deep": Color(0.22, 0.17, 0.11), "high": Color(0.78, 0.73, 0.62), "spot": Color(0.42, 0.35, 0.23), "spots": 0.5, "grain": Vector3.ONE * 45.0, "grain_amount": 0.4, "gloss": 0.25, "baked": 0.0})
	for i in 11:
		var n := Node3D.new()
		n.position = arm.call(0.10 + 0.080 * i) - Vector3(0, 0.04, 0)
		add_child(n)
		var long := 0.26 + 0.20 * absf(sin(i * 2.3))
		tm.tube([Vector3.ZERO, Vector3(0, -long, 0)], [0.0028, 0.0028], "log", 4)
		match i % 4:
			0:                                                # a spoon
				tm.tube([Vector3(0, -long, 0), Vector3(0.002, -long - 0.07, 0), Vector3(0, -long - 0.125, 0.004)], [0.0065, 0.004, 0.0055], "log", 7)
				tm.blob(Vector3(0, -long - 0.155, 0.004), Vector3(0.019, 0.032, 0.006), "log", 12, 8)
			1:                                                # a small bone
				tm.tube([Vector3(0, -long + 0.005, 0), Vector3(0, -long - 0.012, 0), Vector3(0.003, -long - 0.06, 0), Vector3(0, -long - 0.112, 0), Vector3(0, -long - 0.13, 0)], [0.004, 0.0125, 0.0062, 0.0135, 0.004], "log", 9)
			2:                                                # a key
				var ring: Array = []
				for k in 11:
					ring.append(Vector3(cos(k * TAU / 10.0) * 0.017, -long - 0.017 + sin(k * TAU / 10.0) * 0.017, 0))
				tm.tube(ring, ring.map(func(_p: Vector3) -> float: return 0.0038), "log", 6)
				tm.tube([Vector3(0, -long - 0.034, 0), Vector3(0, -long - 0.115, 0)], [0.0045, 0.0045], "log", 7)
				tm.box(Vector3(0.012, -long - 0.10, 0), Vector3(0.022, 0.008, 0.005), "log", Vector3.ZERO, false)
				tm.box(Vector3(0.010, -long - 0.084, 0), Vector3(0.016, 0.007, 0.005), "log", Vector3.ZERO, false)
			3:                                                # a length of pipe
				tm.tube([Vector3(0, -long, 0), Vector3(0, -long - 0.002, 0), Vector3(0, -long - 0.17, 0), Vector3(0, -long - 0.172, 0)], [0.003, 0.0095, 0.0095, 0.003], "log", 10)
		commit("Hung", n, 55.0).material_override = bone if i % 4 == 1 else metal
		n.scale = Vector3.ONE * 1.6
		_hung.append({"node": n, "phase": rng.randf() * TAU, "long": long})
	use_spot(Vector3(1.4, y + 1.5, 0.1), 2.2, func() -> String: return "Run your hand along them" if _rung < 0.0 else "", func() -> void:
		_rung = 0.0
		_wild = 1.0
		sound("chimes_all", Vector3(1.4, y + 2.2, 0), 0.0, 1.0, 45.0))
	find(mine(["bowl", "scrolls", "purse", "skull"]), on(0.75, 0.55), 1.0, true)


func tick(delta: float, d: float) -> void:
	_wild = move_toward(_wild, 0.0, delta * 0.22)
	var t := Time.get_ticks_msec() * 0.001
	for h: Dictionary in _hung:
		var a := (0.05 + 0.42 * _wild) * sin(t * TAU / (2.0 * sqrt(1.6 * float(h.long))) * 0.85 + float(h.phase))
		(h.node as Node3D).rotation = Vector3(a * 0.6, t * 0.2 * sin(h.phase), a)
	_next -= delta
	if _next < 0.0 and _wild < 0.3 and d < 70.0 and _rung < 0.0:
		_next = rng.randf_range(1.6, 5.0)
		sound("chime", Vector3(1.4, g(0, 0) + 2.0, 0), -7.0, [1.0, 1.122, 1.26, 1.498, 1.682, 0.75][rng.randi() % 6], 70.0)
	if _rung >= 0.0:
		var was := _rung
		_rung += delta
		if was < 6.0 and _rung >= 6.0:                      # something a long way off has heard
			var away := (you() * Vector3(1, 0, 1)).normalized().rotated(Vector3.UP, 0.7) * 26.0
			sound("chime_answer", Vector3(away.x, g(0, 0) + 4.0, away.z), 2.0, mine([1.0, 0.84, 1.12, 0.94]), 160.0)
		if was < 11.0 and _rung >= 11.0:
			say(mine(["Something answered.", "That came from under the hill.", "It had the tune nearly right.", "It was a good deal closer than the last time somebody tried."]), 4.0)
		if _rung > 40.0:
			_rung = -1.0


func rest() -> void:
	_rung = -1.0
	_wild = 0.0
