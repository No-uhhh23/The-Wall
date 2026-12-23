extends BeyondPlace
## The Sleeper: a giant asleep on its side, the turf grown over it like a
## blanket. In the crook of its arm lies what people brought so that it would
## go on sleeping. Walk, and it sleeps. Run, and it hears you.

const S := 8.4
const HEAD := Vector3(-19.0, 4.0, -4.5)
const LAP := Vector3(-5.2, 0, -12.2)         # between the arm and the knees
const WAKES := 1.0

var _body: MeshInstance3D
var _stir := 0.0
var _t := 0.0
var _phase := 0.0
var _hush := -1.0
var _was := Vector3.INF
var _speed := 0.0
var _rocks: Array = []
var _told := false
var _breath: CPUParticles3D


func build() -> void:
	wake = 140.0
	var hide := stone("sleeper", Color(0.36, 0.37, 0.41), Color(0.27, 0.27, 0.32), Color(0.10, 0.155, 0.13), 0.85, 3.4)
	hide.set_shader_parameter("cracked", 0.15)
	hide.set_shader_parameter("lichen", 0.25)
	_body = figure("sleeper", hide, Transform3D(Basis.from_scale(Vector3.ONE * S), Vector3(0, g(0, 0) - 0.3, 0)))
	await breathe()
	var field: Array = []                     # ferns on it, thickest along its back
	var skin: Mesh = _body.mesh
	var read := [PackedVector3Array()]         # 54,000 triangles: read on a worker
	await Pace.on_worker(func() -> void: read[0] = skin.get_faces(), "place: the sleeper's skin", true)
	if not is_inside_tree():
		return
	var space: PackedVector3Array = read[0]
	for i in 4200:
		if i % 64 == 0:
			await breathe()
		var k := (rng.randi() % (space.size() / 3)) * 3
		var a := space[k]
		var n := (space[k + 2] - a).cross(space[k + 1] - a).normalized()
		if n.y < 0.72 or a.y < 0.35 or a.x < -1.7 or a.z < -0.75 or field.size() >= 60:
			continue
		var p := _body.transform * a
		field.append(["fern", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.2)), p - Vector3(0, 0.05, 0)), Color(0.42, 0.66, 0.46).lerp(Color(0.32, 0.54, 0.60), rng.randf())])
	await TownProps.grow(self, field)
	for i in 34:
		var a := rng.randf() * TAU
		var r := rng.randf_range(24.0, 36.0)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r * 0.8)
		p.y = g(p.x, p.z)
		await breathe()
		TownProps.mushroom(tm, p, rng.randf_range(0.3, 1.0), rng, true)
	await _offerings()
	await breathe()
	put("Offerings", 200.0)
	await breathe()
	_breath = CPUParticles3D.new()
	_breath.amount = 40
	_breath.lifetime = 3.6
	_breath.one_shot = true
	_breath.emitting = false
	_breath.explosiveness = 0.25
	_breath.direction = Vector3(-0.3, 0.12, -1)
	_breath.spread = 16.0
	_breath.initial_velocity_min = 2.0
	_breath.initial_velocity_max = 4.5
	_breath.damping_min = 0.8
	_breath.damping_max = 1.4
	_breath.gravity = Vector3(0, 0.12, 0)
	_breath.scale_amount_min = 1.0
	_breath.scale_amount_max = 3.2
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.9)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = mote()
	m.albedo_color = Color(0.62, 0.74, 0.92, 0.07)
	q.material = m
	_breath.mesh = q
	_breath.position = HEAD + Vector3(-0.2, g(0, 0) - 0.6, -3.0)
	add_child(_breath)
	lamp(Vector3(-6.0, g(-6, -14) + 2.4, -14.0), Color(1.0, 0.70, 0.36), 1.8, 14.0)
	lamp(HEAD + Vector3(0, g(0, 0) + 2.0, -7.0), Color(0.50, 0.66, 1.0), 4.0, 22.0)
	var c := LAP
	c.y = g(c.x, c.z) + 0.05
	chest(c, 5, 0.2)
	use_spot(HEAD + Vector3(0, g(0, 0) - 2.6, -8.4), 3.6, func() -> String:
		return "Hum to it" if _hush < 0.0 else "", _hum)


## Bowls, bells and candles, and a ring of stones nobody steps over loudly.
func _offerings() -> void:
	for i in 22:
		await breathe()
		var a := rng.randf_range(-0.9, 0.9)
		var p := Vector3(-6.0 + sin(a) * rng.randf_range(3.0, 11.0), 0, -13.6 - cos(a) * rng.randf_range(0.5, 4.5))
		p.y = g(p.x, p.z)
		match i % 4:
			0: tm.pot(["bowl", "jug", "amphora"][i % 3], p, 700 + i, rng.randf_range(0.7, 1.2), {"plant": ""}, rng.randf() * TAU)
			1, 2:
				for k in 3:
					var q := p + Vector3(rng.randf_range(-0.18, 0.18), 0, rng.randf_range(-0.18, 0.18))
					var h := rng.randf_range(0.08, 0.26)
					tm.lathe(q - Vector3(0, 0.03, 0), [Vector2(0.075, 0.0), Vector2(0.05, 0.04), Vector2(0.034, 0.07), Vector2(0.032, h), Vector2(0.026, h + 0.02), Vector2(0.0, h + 0.008)], 9, "tallow")
					if k == 0:
						tm.flame(q + Vector3(0, h - 0.02, 0), 0.05, 0.11)
			3: tm.pot("jar", p, 720 + i, rng.randf_range(0.6, 0.9), {"plant": "flowers"}, rng.randf() * TAU)


func _hum() -> void:
	_hush = 0.0
	hear("stack_note", you() + Vector3(0, 1.4, 0), -6.0, 0.7492, 60.0)


func tick(delta: float, d: float) -> void:
	_t += delta
	# Breath: in, a wait, out. Its side rises half a metre.
	var rate := lerpf(1.0, 2.2, clampf(_stir, 0.0, 1.0))
	var before := _phase
	_phase = fposmod(_phase + delta * rate / 9.0, 1.0)
	var chest_up := sin(_phase * TAU) * 0.5 + 0.5
	_body.scale = Vector3(S * (1.0 + 0.004 * chest_up), S * (1.0 + 0.030 * chest_up), S * (1.0 + 0.012 * chest_up))
	if before < 0.25 and _phase >= 0.25:
		sound("breath_out", HEAD, -1.0, 0.42, 90.0)
		_breath.restart()
	if before > _phase:
		sound("breath_in", HEAD, -4.0, 0.42, 80.0)
	# How fast you go, near it.
	var p := you()
	if _was != Vector3.INF and delta > 0.0:
		_speed = lerpf(_speed, minf(((p - _was) * Vector3(1, 0, 1)).length() / delta, 12.0), minf(1.0, delta * 5.0))
	_was = p
	var close := smoothstep(34.0, 16.0, d)
	var loud := smoothstep(4.2, 7.0, _speed) * close
	_stir = clampf(_stir + (loud * 0.30 - 0.07 * (1.0 - loud)) * delta, 0.0, 1.2)
	if _stir > 0.35 and not _told:
		_told = true
		say("It heard that. Walk.", 3.0)
		shake(0.15, 60.0)
	elif _stir < 0.05:
		_told = false
	if _stir > WAKES:
		_turn_over()
	if _hush >= 0.0:
		var was := _hush
		_hush += delta
		_stir = maxf(0.0, _stir - delta * 0.4)
		for i in 5:
			if was < 1.2 + i * 1.2 and _hush >= 1.2 + i * 1.2:
				hear("stack_note", p + Vector3(0, 1.4, 0), -6.0, [0.8409, 0.7492, 0.6300, 0.6674, 0.5612][i], 60.0)
		if was < 8.4 and _hush >= 8.4:
			if not keepsake(&"place_sleep_moss"):
				say("It sighs. Somewhere under the turf, something settles.")
		if _hush > 24.0:
			_hush = -1.0


## Not awake. Only turning over; and a hand comes down where you were.
func _turn_over() -> void:
	_stir = 0.0
	shake(1.0, 80.0)
	sound("breath_out", HEAD, 8.0, 0.6, 160.0)
	sound("stone_drag", HEAD, 6.0, 0.4, 160.0)
	say("Do not wake it.", 4.0)
	var h := Combat.health_of(player) if is_instance_valid(player) else null
	if h and "health" in h and "max_health" in h:              # it hurts, it never kills
		h.set("health", maxf(1.0, float(h.get("health")) - float(h.get("max_health")) * 0.2))
	if is_instance_valid(player):
		var p := you()
		var away := (p - Vector3(0, 0, 3.0)) * Vector3(1, 0, 1)
		away = away.normalized() if away.length() > 1.0 else Vector3(0, 0, -1)
		var to := away * 38.0
		to.y = g(to.x, to.z) + 0.5
		if "velocity" in player:
			player.set("velocity", Vector3.ZERO)
		player.global_position = to_global(to)
		_was = Vector3.INF


func rest() -> void:
	_stir = 0.0
	_hush = -1.0
	_was = Vector3.INF
