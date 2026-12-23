extends BeyondPlace
## The Singing Stacks: sea stones the wind has bored through, each with a voice.
## Every so often the wind sings five notes. Lay your hand over the stones'
## mouths in the same order and the sixth one, that never sang, opens.

const NOTES := [1.0, 1.1892, 1.3348, 1.4983, 1.7818]      # a minor pentatonic scale
const AT := [[-21.0, -8.0, 6.4], [-14.0, 17.0, 7.8], [6.0, 26.0, 6.9], [23.0, 11.0, 8.4], [17.0, -15.0, 5.8]]
const LONE := Vector3(0, 0, 3.0)
const BEAT := 1.25

var _order: Array[int] = []
var _played: Array[int] = []
var _wind := 5.0
var _step := -1
var _next := 0.0
var _dust: Array[CPUParticles3D] = []
var _lights: Array[OmniLight3D] = []
var _glow: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _lid: Node3D
var _open := 0.0
var _solved := false


func build() -> void:
	wake = 130.0
	_order = [0, 1, 2, 3, 4]
	for i in range(4, 0, -1):                  # its own tune, the same one every time
		var j := rng.randi_range(0, i)
		var o := _order[i]
		_order[i] = _order[j]
		_order[j] = o
	var rock := stone("stacks", Color(0.33, 0.345, 0.36), Color(0.22, 0.225, 0.245), Color(0.46, 0.47, 0.44), 0.4, 1.0)
	rock.set_shader_parameter("lichen", 0.35)
	rock.set_shader_parameter("cracked", 0.4)
	for i in AT.size():
		var a: Array = AT[i]
		var p := Vector3(a[0], 0, a[1])
		p.y = g(p.x, p.z) - 0.2
		var yaw := atan2(p.x, p.z) + rng.randf_range(-0.5, 0.5)
		var s: float = a[2]
		figure("stack%d" % (i % 3), rock, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(s, s * rng.randf_range(0.92, 1.1), s)), p))
		await breathe()
		var mouth := p.lerp(Vector3(0, p.y, 0), 0.24) + Vector3(0, 2.0, 0)
		_lights.append(lamp(p.lerp(Vector3(0, p.y, 0), 0.10) + Vector3(0, s * 1.72, 0), Color(0.62, 0.86, 1.0), 0.0, 13.0))
		_dust.append(_puff(p + Vector3(0, s * 1.72, 0), (Vector3(-p.x, 0, -p.z)).normalized()))
		use_spot(mouth, 3.6, func() -> String:
			return "Cover the stone's mouth, and let go" if _step < 0 and not _solved else "", _play.bind(i))
	for q: Array in [[-33.0, 9.0, 3.1], [35.0, 27.0, 3.8], [-7.0, 39.0, 2.7], [30.0, -26.0, 2.4], [-31.0, 31.0, 4.4], [10.0, 43.0, 3.3]]:       # small ones, still learning
		var p := Vector3(q[0], 0, q[1])
		p.y = g(p.x, p.z) - 0.2
		figure("stack%d" % (rng.randi() % 3), rock, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(q[2])), p))
		await breathe()
	_box()
	await boulders([[-24, -3, 0.9], [-26, -5, 0.5], [20, 15, 0.8], [9, 22, 0.6], [-11, 20, 1.0], [14, -19, 0.7], [27, 8, 1.1]])


## The sixth stone: a low drum with a lid that has never moved.
func _box() -> void:
	var y := g(LONE.x, LONE.z)
	tm.lathe(LONE + Vector3(0, y - 0.3, 0), [Vector2(1.95, 0.0), Vector2(1.80, 0.5), Vector2(1.62, 0.72), Vector2(1.52, 1.12), Vector2(1.18, 1.14), Vector2(1.16, 0.55), Vector2(0.0, 0.52)], 26, "light_step")
	for i in 14:
		var a := TAU * i / 14.0
		var s := BoxShape3D.new()
		s.size = Vector3(0.75, 1.2, 0.45)
		tm.add_shape(s, Transform3D(Basis(Vector3.UP, a), LONE + Vector3(sin(a) * 1.45, y + 0.3, cos(a) * 1.45)), "stone")
	put("Drum", 220.0)
	_lid = Node3D.new()
	add_child(_lid)
	_lid.position = LONE + Vector3(0, y + 0.86, 0)
	tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(1.56, 0.0), Vector2(1.64, 0.08), Vector2(1.62, 0.24), Vector2(1.45, 0.34), Vector2(0.9, 0.40), Vector2(0.55, 0.44), Vector2(0.0, 0.45)], 26, "light_step")
	for i in 5:                                # five hollows round the lid, one for each voice
		var a := TAU * i / 5.0
		tm.blob(Vector3(sin(a) * 1.12, 0.37, cos(a) * 1.12), Vector3(0.12 + 0.02 * i, 0.045, 0.12 + 0.02 * i), "obsidian", 10, 4)
	put("Lid", 220.0, _lid)
	var c := chest(LONE + Vector3(0, y + 0.24, 0), 4, PI)
	if c:
		c.visible = false
		c.process_mode = Node.PROCESS_MODE_DISABLED
		c.name = "Kept"
	if memory().get("open", false):
		_solved = true
		_open = 1.0
		_lift()


func _puff(at: Vector3, dir: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 1.8
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.6
	p.direction = dir
	p.spread = 13.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.5
	p.gravity = Vector3(0, -0.4, 0)
	p.damping_min = 2.0
	p.damping_max = 3.5
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.6
	var q := QuadMesh.new()
	q.size = Vector2(0.5, 0.5)
	var m := StandardMaterial3D.new()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = mote()
	m.albedo_color = Color(0.75, 0.80, 0.84, 0.16)
	q.material = m
	p.mesh = q
	p.position = at
	p.visibility_range_end = 120.0
	add_child(p)
	return p


func _sing(i: int, db: float) -> void:
	hear("stack_note", _dust[i].position, db, NOTES[i], 170.0)
	_dust[i].restart()
	_glow[i] = 1.0


func _play(i: int) -> void:
	_wind = 14.0
	_sing(i, 0.0)
	_played.append(i)
	for k in _played.size():
		if _played[k] != _order[k]:
			if _played.size() > 1:
				say("The wind drops. It waits for you to listen again.", 3.5)
			_played.clear()
			if i == _order[0]:
				_played.append(i)
			_wind = 4.0
			return
	if _played.size() == 5:
		_solved = true
		memory()["open"] = true
		_step = 5
		_next = 1.6


func _lift() -> void:
	var c := get_node_or_null("Kept")
	if c:
		(c as Node3D).visible = true
		c.process_mode = Node.PROCESS_MODE_INHERIT


func tick(delta: float, d: float) -> void:
	for i in 5:
		_glow[i] = maxf(0.0, _glow[i] - delta * 0.55)
		_lights[i].light_energy = _glow[i] * 4.0
		_lights[i].visible = _glow[i] > 0.01
	if _step >= 0:
		_next -= delta
		if _next <= 0.0:
			if _step < 5:                         # the wind's own turn
				_sing(_order[_step], -3.0)
				_step += 1
				_next = BEAT
				if _step == 5:
					_step = -1
					_wind = rng.randf_range(16.0, 24.0)
			elif _step == 5:                      # answered: all of them at once
				for i in 5:
					_sing(i, -4.0)
				_step = 6
				_next = 2.2
				sound("stone_drag", LONE, 2.0, 0.6, 90.0)
			else:
				_step = -1
				_wind = 30.0
				_lift()
				keepsake(&"place_wind_reed")
	else:
		_wind -= delta
		if _wind <= 0.0 and d < 100.0:
			_step = 0
			_next = 0.0
			_played.clear()
	if _solved and (_step == 6 or _step < 0):
		_open = move_toward(_open, 1.0, delta * 0.35)
	var o := smoothstep(0.0, 1.0, _open)
	_lid.position = LONE + Vector3(-2.35 * o, g(LONE.x, LONE.z) + 0.86 + sin(o * PI) * 0.25 - 0.62 * smoothstep(0.6, 1.0, o), 0.5 * o)
	_lid.rotation.z = 0.72 * smoothstep(0.45, 1.0, o)


func rest() -> void:
	_played.clear()
	_step = -1
	_wind = 3.0
