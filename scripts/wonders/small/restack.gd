extends SmallWonder
## A neat little stack of stones. Knock it over, by all means. Somebody is very patient.

var _stones: Array = []               # {node, home, from, to, r}
var _down := -1.0
var _times := 0
var _show := 6


func build() -> void:
	var y := g(0, 0)
	var mat := BeyondRocks.material("boulder")
	var high := y - 0.02
	for i in 11:
		await breathe()
		var r := lerpf(0.40, 0.075, pow(i / 10.0, 0.75)) * rng.randf_range(0.93, 1.07)
		var n := Node3D.new()
		add_child(n)
		var mi := MeshInstance3D.new()
		mi.mesh = BeyondRocks.boulder(rng.randi() % 5000, BeyondRocks.CUTS[int(BeyondWorldGen.KIN[biome])][0], mat)
		var box := mi.mesh.get_aabb()
		var thick := r * rng.randf_range(0.62, 0.8)
		mi.scale = Vector3(2.0 * r / box.size.x, thick / box.size.y, 2.0 * r * rng.randf_range(0.8, 1.0) / box.size.z)
		mi.position = -box.get_center() * mi.scale
		mi.visibility_range_end = 150.0
		n.add_child(mi)
		n.position = Vector3(rng.randf_range(-0.05, 0.05) * r * 3.0, high + thick * 0.5, rng.randf_range(-0.05, 0.05) * r * 3.0)
		n.rotation.y = rng.randf() * TAU
		high += thick * 0.90
		_stones.append({"node": n, "home": n.transform, "to": Transform3D(), "r": thick * 0.5})
	_show = 5 + turn_of % 3
	_put_up()
	await boulders([[1.2, 0.8, 0.28], [-0.9, 1.1, 0.22]])
	use_spot(Vector3(0, y + 0.8, 0), 2.0, func() -> String: return "Knock it over" if _down < 0.0 else "", _push)
	find(mine(["stone", "bowl", "purse", "stone"]), on(-0.65, 0.75), 0.3, true)


func _put_up() -> void:
	for i in _stones.size():
		(_stones[i].node as Node3D).transform = _stones[i].home
		(_stones[i].node as Node3D).visible = i < _show


func _push() -> void:
	_down = 0.0
	_times += 1
	sound("stones_down", on(0, 0, 0.5), 0.0, rng.randf_range(0.94, 1.05), 40.0)
	var p := you()
	var way := Vector3(-p.x, 0, -p.z).normalized()
	for i in _stones.size():
		var s: Dictionary = _stones[i]
		var q := way.rotated(Vector3.UP, rng.randf_range(-0.9, 0.9)) * (0.15 + 0.17 * i * rng.randf_range(0.7, 1.2))
		s.to = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))) if i else (s.home as Transform3D).basis, on(q.x, q.z, float(s.r) * 0.9) if i else (s.home as Transform3D).origin)


func tick(delta: float, _d: float) -> void:
	if _down < 0.0:
		return
	_down += delta
	if _down < 1.6:
		for i in _stones.size():
			var s: Dictionary = _stones[i]
			var u := clampf((_down - 0.03 * (_stones.size() - i)) / (0.55 + 0.05 * i), 0.0, 1.0)
			var a: Transform3D = s.home
			var b: Transform3D = s.to
			var p := a.origin.lerp(b.origin, u)
			p.y = lerpf(a.origin.y, b.origin.y, u * u) + 0.06 * absf(sin(u * PI * 2.0)) * (1.0 - u)
			(s.node as Node3D).transform = Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), u)), p)
	elif _down > 3.0 and not in_view(to_global(on(0, 0, 0.5)), 1.4):
		_down = -1.0
		_show = mini(_show + 1, _stones.size())
		_put_up()
		sound("pins_knock", on(0, 0, 0.8), -12.0, 2.3, 18.0)      # the last one being set down, behind you
		if _times == 2:
			say(mine(["It is taller than it was.", "The top one is still rocking.", "Whoever it is has cold, careful hands.", "One of them is warm."]), 4.0)
		elif _times == 5 and not today("paid"):
			done_today("paid")
			say("There is something left out for you. Perhaps now you will stop.", 5.0)
			find("purse", on(0.55, -0.6), 0.2)


func rest() -> void:
	_down = -1.0
	_times = 0
	_show = 5 + turn_of % 3
	_put_up()
