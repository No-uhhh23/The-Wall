class_name ClimbHazards
extends Node3D
## What moves on the intro climb: rotten boards that crack and drop out from
## under you, gusts that set the bridges swinging, creaks, falling pebbles.
## Everything rests until `player` is set (IntroDirector does, for the climb).

const TimberBag := preload("res://scripts/intro/timber_bag.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const HOLDS := 0.75          # seconds a rotten board still carries you
const RISES := 18.0          # once you are this far away they are back
const SND_CREAK := "res://audio/wonders/ship_creak.ogg"
const SND_ROPE := "res://audio/sfx/towns/rigging.ogg"
const SND_STONES := "res://audio/wonders/stones_down.ogg"
const SND_CRACK := "res://audio/combat/block_wood_%d.wav"

var trail: ClimbTrail
var player: Adventurer
## Set by the test: how long since anything gave way, and what.
var cracked := 0

var _loose: Array = []       # [{node, mi, shape, centre, dir, reach, state, t}]
var _bridges: Array = []     # [{a, b, roped}]
var _on := {}                # the bridge underfoot
var _wind: AudioStreamPlayer
var _gust := 0.0
var _air: ShaderMaterial              # what it carries: climb_wind.gdshader
var _carried: MultiMeshInstance3D
var _blown := Vector3.ZERO
var _gust_t := 6.0
var _creak_t := 0.0
var _pebble_t := 9.0
var _pebbles: GPUParticles3D
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	set_process(false)
	set_physics_process(false)


func add_loose(bag: TimberBag, centre: Vector3, faces: PackedVector3Array, length: float, way: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "RottenBoards"
	add_child(body)
	var cs := CollisionShape3D.new()
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	cs.shape = shape
	TownMesh.Underfoot.tag(cs, "=bridge")
	body.add_child(cs)
	var mi := bag.commit(self, "Rotten")
	mi.position = centre
	_loose.append({"mi": mi, "shape": cs, "centre": centre, "dir": way.normalized(), "reach": length * 0.5, "state": 0, "t": 0.0})


func add_bridge(a: Vector3, b: Vector3, roped: bool) -> void:
	_bridges.append({"a": a, "b": b, "roped": roped})


func start(who: Adventurer) -> void:
	player = who
	set_physics_process(true)
	set_process(DisplayServer.get_name() != "headless")
	if DisplayServer.get_name() == "headless":
		return
	_carry()
	_wind = AudioStreamPlayer.new()
	_wind.stream = Foley.stream("wind")
	_wind.bus = Foley.bus()
	_wind.volume_db = -40.0
	add_child(_wind)
	_wind.play()
	_pebbles = GPUParticles3D.new()
	_pebbles.amount = 16
	_pebbles.lifetime = 2.6
	_pebbles.one_shot = true
	_pebbles.explosiveness = 0.75
	_pebbles.emitting = false
	_pebbles.visibility_aabb = AABB(Vector3(-8, -40, -8), Vector3(16, 44, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.9, 0.3, 0.3)
	pm.direction = Vector3(0, 0.2, 1)
	pm.spread = 35.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.03
	pm.scale_max = 0.13
	pm.angle_max = 360.0
	pm.angular_velocity_min = -300.0
	pm.angular_velocity_max = 300.0
	_pebbles.process_material = pm
	var stone := SphereMesh.new()
	stone.radial_segments = 6
	stone.rings = 3
	stone.radius = 1.0
	stone.height = 1.5
	stone.material = ArtStyle.toon(Color(0.52, 0.41, 0.31))
	_pebbles.draw_pass_1 = stone
	_pebbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_pebbles)


func _carry() -> void:
	_air = ShaderMaterial.new()
	_air.shader = preload("res://scenes/intro/materials/climb_wind.gdshader")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = QuadMesh.new()
	mm.instance_count = 720
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D())
		mm.set_instance_custom_data(i, Color(_rng.randf(), _rng.randf(), _rng.randf(), _rng.randf()))
	_carried = MultiMeshInstance3D.new()
	_carried.name = "Carried"
	_carried.multimesh = mm
	_carried.material_override = _air
	_carried.custom_aabb = AABB(Vector3.ONE * -25.0, Vector3.ONE * 50.0)
	_carried.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_carried)


## The climb is over.
func stop() -> void:
	set_physics_process(false)
	TimberBag.material().set_shader_parameter("gust", 0.0)
	if _wind:
		var tw := create_tween()
		tw.tween_property(_wind, "volume_db", -60.0, 3.0)
		tw.tween_callback(_wind.stop)
	if _carried:
		_carried.queue_free()
		_carried = null
		_air = null
	set_process(false)


## Every board back in its place (after a fall, while the screen is dark).
func mend() -> void:
	for l: Dictionary in _loose:
		_mend(l)


func _mend(l: Dictionary) -> void:
	l.state = 0
	l.t = 0.0
	l.mi.position = l.centre
	l.mi.rotation = Vector3.ZERO
	l.mi.visible = true
	l.shape.set_deferred("disabled", false)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(player):
		stop()
		return
	var p := player.global_position
	for l: Dictionary in _loose:
		match l.state:
			0:
				var off: Vector3 = p - l.centre
				if absf(off.y) < 1.0 and player.is_on_floor():
					var along := off.dot(l.dir)
					if absf(along) < l.reach + 0.1 and absf(off.dot((l.dir as Vector3).cross(Vector3.UP))) < 1.4:
						l.state = 1
						l.t = 0.0
						cracked += 1
						_play(SND_CRACK % _rng.randi_range(1, 8), l.centre, -3.0, _rng.randf_range(0.62, 0.8), 30.0)
						_play(SND_CREAK, l.centre, -7.0, _rng.randf_range(1.7, 2.1), 30.0)
			1:
				l.t += delta
				var k: float = l.t / HOLDS
				l.mi.position = l.centre + Vector3(0, -0.05 * k, 0.03 * sin(l.t * 55.0) * k)
				l.mi.rotation = (l.dir as Vector3) * 0.03 * sin(l.t * 41.0) * k
				if l.t >= HOLDS:
					l.state = 2
					l.t = 0.0
					l.shape.set_deferred("disabled", true)
					_play(SND_CRACK % _rng.randi_range(1, 8), l.centre, 0.0, _rng.randf_range(0.5, 0.62), 40.0)
			2:
				l.t += delta
				l.mi.position = l.centre + Vector3(0, -4.9 * l.t * l.t, 0.3 * l.t)
				l.mi.rotation = (l.dir as Vector3) * l.t * 0.9 + Vector3(0, 0, l.t * 0.35)
				if l.t > 2.6:
					l.mi.visible = false
					l.state = 3
			3:
				if p.distance_to(l.centre) > RISES:
					_mend(l)
	_on = {}
	if player.is_on_floor():
		for b: Dictionary in _bridges:
			var ab: Vector3 = b.b - b.a
			var f: float = (p - b.a).dot(ab) / ab.length_squared()
			if f > 0.0 and f < 1.0 and p.distance_to(b.a + ab * f) < 3.0:
				_on = b
				break


func _process(delta: float) -> void:
	if not is_instance_valid(player):
		return
	_t += delta
	# Wind: always there, stronger the higher you are, and it comes in gusts.
	var high := clampf(inverse_lerp(trail._y0, trail.arrival.y, player.global_position.y), 0.0, 1.0)
	_gust_t -= delta
	if _gust_t < 0.0:
		_gust_t = _rng.randf_range(9.0, 17.0)
	var want := smoothstep(4.5, 3.0, _gust_t) * smoothstep(0.0, 1.2, _gust_t)
	_gust = lerpf(_gust, want, 1.0 - exp(-1.8 * delta))
	TimberBag.material().set_shader_parameter("gust", _gust * (0.6 + high))
	_blown += Vector3(1.0, 0.10, 0.16) * delta * (1.1 + 1.2 * high + 11.0 * _gust)
	if _air:
		_air.set_shader_parameter("blown", _blown)
		_air.set_shader_parameter("gust", clampf(_gust + 0.25 * high, 0.0, 1.0))
		_carried.global_position = player.global_position
	_wind.volume_db = lerpf(-27.0, -20.0, high) + _gust * 6.0
	_wind.pitch_scale = 0.9 + 0.12 * high + 0.14 * _gust
	# Rope and wood complain while you are on them.
	_creak_t -= delta
	if not _on.is_empty() and _creak_t < 0.0:
		var moving := player.velocity.length() > 1.0
		_creak_t = _rng.randf_range(0.9, 1.9) if moving else _rng.randf_range(2.2, 4.0)
		var at := player.global_position + Vector3(_rng.randf_range(-2.0, 2.0), 0.3, 0.6)
		if _on.roped and _rng.randf() < 0.3:
			_play(SND_ROPE, at, -13.0, _rng.randf_range(1.0, 1.25), 25.0, 1.6)
		else:
			_play(SND_CREAK, at, -13.0, _rng.randf_range(1.25, 1.9), 25.0)
	# Now and then something comes loose above.
	_pebble_t -= delta
	if _pebble_t < 0.0:
		_pebble_t = _rng.randf_range(11.0, 22.0)
		var v := player.velocity
		var x := player.global_position.x + clampf(v.x, -6.0, 6.0) * 0.9
		var y := player.global_position.y + 5.5
		if y < trail.arrival.y - 2.0:
			_pebbles.global_position = Vector3(x, y, trail.cliff_z + trail._rock_d(x, y) + 0.5)
			_pebbles.restart()
			_play(SND_STONES, _pebbles.global_position, -14.0, _rng.randf_range(1.15, 1.5), 35.0)


func _play(path: String, at: Vector3, db: float, pitch: float, reach: float, seconds := 0.0) -> void:
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	var s := AudioStreamPlayer3D.new()
	s.stream = load(path)
	s.volume_db = db
	s.pitch_scale = pitch
	s.unit_size = reach * 0.2
	s.max_distance = reach
	s.bus = Foley.bus()
	add_child(s)
	s.global_position = at
	s.finished.connect(s.queue_free)
	s.play()
	if seconds > 0.0:
		var tw := s.create_tween()
		tw.tween_interval(seconds)
		tw.tween_property(s, "volume_db", -50.0, 0.5)
		tw.tween_callback(s.queue_free)
