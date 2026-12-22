extends Wonder
## The Long Barrow: a way in between two stones, candles somebody keeps lit, and a
## chest at the very end. Going in is easy. When the lid opens the candles begin to
## go out, one after the other, from the far end, and there are steps.

const PATH := [Vector3(0, 0, -11.5), Vector3(0, 0, -7.5), Vector3(0.9, 0, -3.5), Vector3(-0.5, 0, 0.8), Vector3(-0.2, 0, 5.4)]
const CANDLES := 7
const WALK := 3.3

var _flames: Array = []             # {node, light, along, lit}
var _it: MeshInstance3D
var _chest: LootCache
var _chase := -1.0                  # metres it has come from the far end
var _long := 0.0
var _step := 0.0
var _breath := 6.0
var _dread := 0.0
var _out_first := false
var _base := 0.0
var _gloom: ShaderMaterial
var _seen := 0                      # how many children had the dark laid over them
var _woken := false                 # once a visit


func build() -> void:
	_base = -INF                         # its floor lies on the highest ground under the way in
	for i in 24:
		var a := _on_path(i / 23.0)
		for s: float in [-1.0, 0.0, 1.0]:
			_base = maxf(_base, g(a.x + s * (2.0 if i > 17 else 1.1), a.z))
	_base -= 0.04
	var y := _base
	for i in PATH.size() - 1:
		_long += (PATH[i + 1] as Vector3).distance_to(PATH[i])
	var col := earth()
	var mat := look("barrow%d" % biome, "wonder_barrow", {"turf": col.lerp(Color(0.20, 0.23, 0.07), 0.55), "turf_deep": col.darkened(0.6)})
	sculpt("barrow", mat, Transform3D(Basis(), Vector3(0, y, 0)), null, 480.0)
	await breathe()
	solid("barrow", Transform3D(Basis(), Vector3(0, y, 0)))
	# No daylight in the air in here either: whoever stands inside has the candles and nothing else.
	var dark := ReflectionProbe.new()
	dark.interior = true
	dark.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	dark.ambient_color = Color(0.030, 0.020, 0.013)
	dark.ambient_color_energy = 1.0
	dark.intensity = 0.0
	dark.cull_mask = 0
	dark.max_distance = 1.0
	dark.blend_distance = 1.2
	dark.size = Vector3(6.2, 3.6, 16.4)
	dark.position = Vector3(0, y + 1.6, 0.6)
	add_child(dark)
	await breathe()
	var tufts: Array = []
	while tufts.size() < 620:
		var p := Vector3(rng.randf_range(-6.5, 6.5), 0, rng.randf_range(-10, 10.5))
		var h := _roof(p.x, p.z)
		if h > 0.4:
			tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.7, 1.4)), Vector3(p.x, y + h - 0.06, p.z)))
	_grass(tufts, self)
	await breathe()
	tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.075, 0.0), Vector2(0.07, 0.012), Vector2(0.042, 0.02), Vector2(0.036, 0.06), Vector2(0.037, 0.115), Vector2(0.032, 0.128), Vector2(0.010, 0.122), Vector2(0, 0.121)], 14, "cloth_cream")
	var wax := commit("Wax", null, 40.0)
	var wax_mesh := wax.mesh
	wax.queue_free()
	_gloom = look("barrow_gloom", "wonder_gloom")
	var stubs: Array = []
	for i in CANDLES:
		var along := lerpf(2.6, _long - 1.6, i / float(CANDLES - 1))
		var side := 1.0 if i % 2 else -1.0
		var p := _on(along) + _across(along) * side * 0.78
		p.y = y + 0.14
		stubs.append(Transform3D(Basis().scaled(Vector3.ONE * 1.4), p))
		stubs.append(Transform3D(Basis().scaled(Vector3(1.1, 0.6, 1.1)), p + Vector3(0.12, 0, 0.09)))
		_flames.append({"node": _candle_flame(self, p + Vector3(0, 0.175, 0), 1.0), "light": lamp(p + Vector3(0, 0.45, 0), Color(1.0, 0.62, 0.30), 0.0, 4.2), "along": along, "lit": 1.0})
	_flames[-1].light.omni_range = 6.5
	_flames[-1].light.position = _on(_long - 1.2) + Vector3(0.5, y + 1.5, 0)
	many(wax_mesh, look("barrow_wax", "wonder_ware", {"base": Color(0.66, 0.50, 0.30), "deep": Color(0.30, 0.19, 0.09), "high": Color(0.80, 0.64, 0.42), "grain": Vector3.ONE * 40.0, "grain_amount": 0.3, "gloss": 0.4, "baked": 0.0}), stubs, 40.0)
	_it = sculpt("onlooker3", look("barrow_it", "wonder_ware", {"base": Color(0.012, 0.011, 0.013), "deep": Color(0.002, 0.002, 0.003), "high": Color(0.045, 0.040, 0.042), "grain": Vector3(30, 4, 30), "grain_amount": 0.6, "gloss": 0.2}), Transform3D())
	_it.visible = false
	_chest = chest(_on(_long - 0.9) + Vector3(0, y + 0.10, 0), 4, 0.05)
	use_spot(_on(_long - 1.9) + Vector3(0.7, y + 0.4, 0), 1.5, func() -> String: return "Feel for something in the dust" if not memory().get("kept", false) else "", func() -> void:
		keepsake(&"wonder_barrow_ring")
		wake_it())


## How high the turf is over a spot (the sculpt's own shape, roughly).
func _roof(x: float, z: float) -> float:
	var q := Vector2(x / 6.6, (z - 0.6) / 11.2).length()
	if absf(x) < 2.3 and z < -7.6:
		return 0.0
	return 4.3 * sqrt(maxf(1.0 - pow(q, 2.4), 0.0)) - 0.25


func _on_path(part: float) -> Vector3:
	var at := part * (PATH.size() - 1)
	var i := mini(int(at), PATH.size() - 2)
	var p := (PATH[i] as Vector3).lerp(PATH[i + 1], at - i)
	return Vector3(p.x, 0, maxf(p.z, -9.4))


func _on(along: float) -> Vector3:
	var left := along
	for i in PATH.size() - 1:
		var l := (PATH[i + 1] as Vector3).distance_to(PATH[i])
		if left <= l or i == PATH.size() - 2:
			return (PATH[i] as Vector3).lerp(PATH[i + 1], clampf(left / l, 0.0, 1.0))
		left -= l
	return PATH[-1]


func _across(along: float) -> Vector3:
	return (_on(along + 0.3) - _on(along - 0.3)).normalized().cross(Vector3.UP)


## How far in someone is; -1 when they are not inside at all.
func _depth(p: Vector3) -> float:
	var best := -1.0
	var near := 2.3
	for i in 36:
		var a := _long * i / 35.0
		var d := Vector2(p.x - _on(a).x, p.z - _on(a).z).length()
		if d < near:
			near = d
			best = a
	return best if p.y < _base + 2.8 else -1.0


func wake_it() -> void:
	if _chase < 0.0 and not _woken:
		_woken = true
		_chase = 0.0
		_step = 1.6
		sound("barrow_wake", _on(_long) + Vector3(0, 1, 0), 2.0, 1.0, 60.0)


func tick(delta: float, _d: float) -> void:
	var y := _base
	var p := you()
	var deep := _depth(p)
	if is_instance_valid(_chest) and _chase < 0.0 and _dread <= 0.0 and _chest.get("opened") == true and deep > _long * 0.6:
		wake_it()
	var t := Time.get_ticks_msec() * 0.001
	var front := _long + 2.0                              # everything deeper than this is dark
	if _chase >= 0.0:
		_chase += delta * (WALK if _chase > 0.8 else 0.4)
		front = _long + 0.8 - _chase
		_it.visible = true
		var at := _on(maxf(front, 0.0) + 0.9)
		var way := (_on(maxf(front, 0.0)) - _on(front + 1.2)).normalized()
		_it.position = at + Vector3(0, y + 0.06 + absf(sin(_chase * 1.9)) * 0.07, 0)
		if way.length() > 0.5:
			_it.basis = Basis(Vector3.UP, atan2(-way.x, -way.z)).scaled(Vector3(1.05, 1.28, 1.05)) * Basis(Vector3.RIGHT, -0.12 + 0.04 * sin(_chase * 3.8))
		_step -= delta
		if _step < 0.0:
			_step = 0.55
			sound("barrow_step", at + Vector3(0, 0.3, 0), 1.0, rng.randf_range(0.92, 1.06), 45.0)
			shake(0.06, 16.0)
		if deep >= 0.0 and deep > front - 0.7:
			_caught(p)
		elif front < 0.6:                                  # it comes no further than the stones
			sound("barrow_wake", Vector3(0, y + 1.0, -10.0), 0.0, 1.35, 70.0)
			_still()
			if deep < 0.0 and not _out_first:
				_out_first = true
				say("It stops at the stones. You can hear it breathing, just inside.", 5.0)
	else:
		_dread = maxf(_dread - delta, 0.0)
	for c: Dictionary in _flames:
		var want := 1.0 if float(c.along) < front and _dread < 8.0 * float(c.along) / _long + 0.01 else 0.0
		if want == 0.0 and c.lit == 1.0:
			sound("snuff", (c.node as Node3D).position, -3.0, rng.randf_range(0.8, 1.0), 25.0)
			c.lit = 0.999
		c.lit = move_toward(c.lit, want, delta * (6.0 if want == 0.0 else 0.8))
		(c.node as Node3D).visible = c.lit > 0.05
		(c.node as Node3D).scale = Vector3(1.0, 0.85 + 0.2 * sin(t * 7.0 + float(c.along) * 3.0), 1.0) * maxf(float(c.lit), 0.05)
		(c.light as OmniLight3D).light_energy = float(c.lit) * (0.85 + 0.14 * sin(t * 9.0 + float(c.along)) * sin(t * 5.3))
	_gloom.set_shader_parameter("glow", float(_flames[-1].lit) * (0.94 + 0.06 * sin(t * 9.0)))
	if _seen != get_child_count():                         # the chest, and whatever small things were put here later
		_seen = get_child_count()
		for n: Node in find_children("*", "MeshInstance3D", true, false):
			var at := to_local((n as Node3D).global_position)
			if n.get_parent() != self and at.z > -6.5 and _depth(at) > 3.0:
				(n as MeshInstance3D).material_overlay = _gloom
	_breath -= delta
	if _breath < 0.0 and deep > 2.0 and _chase < 0.0:
		_breath = rng.randf_range(6.0, 11.0)
		sound("near_breath", _on(_long) + Vector3(0, 1.0, 0.5), -9.0 + 7.0 * deep / _long, 0.55, 30.0)


func _still() -> void:
	_chase = -1.0
	_dread = 14.0                   # dark for a while; then somebody lights them again
	_it.visible = false


func _caught(p: Vector3) -> void:
	sound("grass_snap", p + Vector3(0, 1, 0), 2.0, 0.6, 40.0)
	sound("barrow_wake", p + Vector3(0, 1.4, 0.5), 4.0, 1.7, 40.0)
	shake(0.9)
	_still()
	if player:
		Combat.deal_damage(self, player, 30.0, {"unblockable": true, "min_health": 1.0, "source": "The Long Barrow"})
		player.global_position = to_global(Vector3(0, g(0, -14.0) + 0.3, -14.0))       # and you are outside, on your face
		if "velocity" in player:
			player.velocity = Vector3.ZERO
	say("You are lying outside. You do not remember coming out.", 5.0)


func rest() -> void:
	_woken = false
	_chase = -1.0
	_dread = 0.0
	_it.visible = false
