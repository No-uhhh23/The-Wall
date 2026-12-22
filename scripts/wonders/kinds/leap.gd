extends Wonder
## The Drumhead: a round stone that has been thrown at the sky so often it is nearly
## through. Stand on it. Wait for the rumble. There is a second stone up there that
## never came down, and something on it.

const R := 2.7
const UP := 30.0             # metres a second: higher than the stone that stayed
const ISLE := Vector3(5.0, 27.0, 4.0)

var _slab := Node3D.new()
var _wait := -1.0
var _flight := -1.0
var _steam: MultiMesh
var _mat: ShaderMaterial
var _puffs: Array = []
var _isle: AnimatableBody3D
var _isle_y := 0.0
var _hiss := 0.0


func build() -> void:
	var y := g(0, 0)
	var col := earth()
	var rock := stone("drum%d" % biome, Color(0.235, 0.215, 0.195), Color(0.33, 0.30, 0.265), Color(0.20, 0.21, 0.12) if biome != BeyondWorldGen.Biome.BADLANDS else col, 0.35, 0.3)
	add_child(_slab)
	_slab.position.y = y + 0.16
	sculpt("drumhead", rock, Transform3D(), _slab, 260.0)
	var c := CylinderShape3D.new()
	c.radius = R
	c.height = 0.6
	body_of(c, Transform3D(Basis(), Vector3(0, y + 0.13, 0)))
	# Pieces it has thrown off, leaning out in a ring.
	var bits: Array = []
	for i in 13:
		var a := TAU * i / 13.0 + rng.randf_range(-0.12, 0.12)
		bits.append([cos(a) * rng.randf_range(3.5, 4.4), sin(a) * rng.randf_range(3.5, 4.4), rng.randf_range(0.30, 0.75)])
	boulders(bits)
	await breathe()
	# The one that stayed up.
	_isle = AnimatableBody3D.new()
	_isle.sync_to_physics = false
	_isle_y = y + ISLE.y
	_isle.position = Vector3(ISLE.x, _isle_y, ISLE.z)
	add_child(_isle)
	sculpt("sky_stone", rock, Transform3D(), _isle, 520.0)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces((load(DIR % "sky_stone_shape") as ConcavePolygonShape3D).get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	_isle.add_child(cs)
	TownProps.grow(_isle, [["shrub", Transform3D(Basis().scaled(Vector3.ONE * 0.8), Vector3(-1.9, -0.05, 0.6)), col.lerp(Color(0.28, 0.36, 0.12), 0.7)],
		["fern", Transform3D(Basis(Vector3.UP, 1.0).scaled(Vector3.ONE * 0.5), Vector3(1.7, -0.05, 1.3)), Color(0.24, 0.34, 0.11)]])
	var gift := chest(_isle.position + Vector3(0.9, 0.02, -1.1), 3, 0.6)
	carry(gift, _isle)
	use_spot(_isle.position + Vector3(-0.6, 0.4, -0.5), 1.8, func() -> String: return "Pick up the feather" if not memory().get("kept", false) else "", func() -> void: keepsake(&"wonder_feather"))
	await breathe()
	_mat = look("drum_steam", "wonder_puff", {"tint": Vector3(1.0, 0.92, 0.82)})
	_steam = MultiMesh.new()
	_steam.transform_format = MultiMesh.TRANSFORM_3D
	_steam.use_custom_data = true
	var q := QuadMesh.new()
	_steam.mesh = q
	_steam.instance_count = 70
	for i in 70:
		_puffs.append({"at": Vector3.ZERO, "v": Vector3.ZERO, "life": 0.0, "of": 1.0, "size": 0.0})
		_steam.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf_range(0.75, 1.3), 0))
		_steam.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), Vector3(0, y, 0)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _steam
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-14, y - 4, -14), Vector3(28, 40, 28))
	mi.visibility_range_end = 260.0
	add_child(mi)


func _blow(n: int, fast: float, size: float) -> void:
	for i in _puffs.size():
		if n <= 0:
			return
		var s: Dictionary = _puffs[i]
		if s.life > 0.0:
			continue
		n -= 1
		var a := rng.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a))
		s.at = out * rng.randf_range(0.6, R) + Vector3(0, g(0, 0) + 0.3, 0)
		s.v = out * rng.randf_range(0.2, 1.0) * fast * 0.45 + Vector3(0, rng.randf_range(0.3, 1.0) * fast, 0)
		s.of = rng.randf_range(1.4, 3.4)
		s.life = s.of
		s.size = size * rng.randf_range(0.6, 1.4)


func _throw() -> void:
	sound("drum_blast", Vector3(0, 0.6, 0), 4.0, 1.0, 160.0)
	shake(0.7, 30.0)
	_blow(70, 15.0, 4.2)
	var p := you()
	if player and "velocity" in player and Vector2(p.x, p.z).length() < R + 0.3 and p.y < g(0, 0) + 3.0:
		player.velocity.y = UP
		_flight = 0.0


func tick(delta: float, d: float) -> void:
	var p := you()
	_mat.set_shader_parameter("day", 1.0 - night())
	_isle.position.y = _isle_y + sin(Time.get_ticks_msec() * 0.0004) * 0.35
	var on := Vector2(p.x, p.z).length() < R and p.y < g(0, 0) + 1.6 and p.y > g(0, 0) - 1.0
	if _wait < 0.0 and on and _flight < 0.0:
		_wait = 0.0
		sound("drum_rumble", Vector3(0, 0.4, 0), 0.0, 1.0, 90.0)
	var lift := 0.0
	if _wait >= 0.0:
		_wait += delta
		lift = sin(_wait * 47.0) * 0.012 * _wait
		if _wait < 2.0:
			shake(0.05 + _wait * 0.08, 6.0)
			if rng.randf() < delta * 26.0:
				_blow(1, 2.5 + _wait * 2.0, 1.3)
		if _wait >= 2.0 and _wait - delta < 2.0:
			_throw()
		if _wait >= 2.0:
			lift = 0.55 * exp(-(_wait - 2.0) * 3.0) * absf(cos((_wait - 2.0) * 9.0))
		if _wait > 5.0:
			_wait = -1.0
	_slab.position.y = g(0, 0) + 0.16 + lift
	if _flight >= 0.0 and player and "velocity" in player:
		_flight += delta
		player.velocity.y = maxf(player.velocity.y, -7.5)      # it lets you down gently
		if _flight > 1.0 and player.has_method("is_on_floor") and player.is_on_floor():
			_flight = -1.0
			_blow(10, 2.0, 1.0) if p.y < g(0, 0) + 3.0 and Vector2(p.x, p.z).length() < 5.0 else null
		elif _flight > 20.0:
			_flight = -1.0
	_hiss -= delta
	if _hiss < 0.0 and d < 60.0:
		_hiss = rng.randf_range(0.5, 1.4)
		_blow(1, 1.6, 0.8)
	for i in _puffs.size():
		var s: Dictionary = _puffs[i]
		if s.life <= 0.0:
			continue
		s.life -= delta
		s.v = s.v * (1.0 - delta * 1.1) + Vector3(0.25, 0.35, 0.1) * delta
		s.at += s.v * delta
		var t: float = 1.0 - s.life / s.of
		_steam.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(float(s.size) * (0.4 + 1.2 * t) * smoothstep(0.0, 0.12, t) * smoothstep(1.0, 0.6, t), 0.001)), s.at))


func rest() -> void:
	_wait = -1.0
	_flight = -1.0
