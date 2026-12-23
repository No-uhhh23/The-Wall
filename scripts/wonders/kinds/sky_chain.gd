extends Wonder
## The Mooring: an iron chain, each link as long as a cart, bolted to the bedrock
## and rising until the sky takes it. It groans. Now and then a knock comes down
## it from whatever is up there. Strike it three times and, once, something answers.

const LENGTH := 620.0
const LINK := 5.4            # metres, end to end
const PITCH := 0.75          # of a link's length from one to the next
const PER_PART := 12

var _mat: ShaderMaterial
var _knock := -999.0
var _wait := 14.0
var _groan := 5.0
var _hits := 0
var _hit_t := 0.0
var _answer := -1.0
var _gift: Node3D
var _links := Node3D.new()


func build() -> void:
	_mat = look("chain", "wonder_chain", {"total": LENGTH})
	add_child(_links)
	var lean := Vector3(0.10, 1.0, 0.13).normalized()
	var n := int(LENGTH / (LINK * PITCH))
	var turn := 0.0
	for part in ceili(float(n) / PER_PART):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = load(DIR % "link")
		mm.instance_count = mini(PER_PART, n - part * PER_PART)
		for i in mm.instance_count:
			var k := part * PER_PART + i
			var up := 3.0 + k * LINK * PITCH
			turn += PI * 0.5 + (rng.randf_range(-0.16, 0.16) if k > 0 else 0.0)
			var b := Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, rng.randf_range(-0.05, 0.05))
			mm.set_instance_transform(i, Transform3D(b.scaled_local(Vector3(1.12, 0.92, 1.12) * LINK), lean * up))
			mm.set_instance_custom_data(i, Color(up, 0, 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = _mat
		mi.extra_cull_margin = 24.0
		mi.lod_bias = 0.7
		if part > 2:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_links.add_child(mi)
		await breathe()
	# The lowest link runs through a staple as thick as a man, driven into the
	# bedrock, which split.
	var rock := BeyondRocks.material("boulder")
	var cut: int = BeyondRocks.CUTS[int(BeyondWorldGen.KIN[biome])][0]
	for half: Array in [[-2.05, 0.25, 8, 0.09], [2.10, -0.2, 31, -0.10]]:
		var mi := MeshInstance3D.new()
		mi.mesh = BeyondRocks.boulder(half[2], cut, rock)
		var size := mi.mesh.get_aabb()
		var k := Vector3(3.9 / size.size.x, 3.4 / size.size.y, 6.6 / size.size.z)
		mi.transform = Transform3D(Basis(Vector3.BACK, half[3]) * Basis.from_scale(k), Vector3(half[0], -0.75, half[1]) - size.get_center() * k)
		mi.visibility_range_end = 500.0
		add_child(mi)
		await breathe()
		var s := mi.mesh.create_trimesh_shape()
		body_of(s, mi.transform)
	var iron := stone("staple", Color(0.105, 0.098, 0.092), Color(0.19, 0.095, 0.05), Color(0.12, 0.10, 0.08), 0.0, 0.1)
	iron.set_shader_parameter("metal", 1.0)
	sculpt("staple", iron, Transform3D())
	solid("staple", Transform3D())
	await breathe()
	var ground: Array = [[4.9, 3.6, 1.3], [-5.2, 2.6, 1.0], [5.6, -2.2, 0.7], [-4.2, -4.0, 0.8], [1.2, 5.6, 0.7]]
	await boulders(ground)
	await breathe()
	# Dragged ground: broken stones thrown out along the way it pulls.
	var far: Array = []
	for i in 9:
		var a := rng.randf() * TAU
		far.append([cos(a) * rng.randf_range(6.0, 11.0), sin(a) * rng.randf_range(6.0, 11.0), rng.randf_range(0.18, 0.5)])
	await boulders(far)
	# Behind the biggest stone, out of sight of the road.
	chest(Vector3(3.4, g(3.4, 6.2), 6.2), 2, 0.6)
	for i in 2:
		var c := CapsuleShape3D.new()
		c.radius = 1.1
		c.height = LINK
		body_of(c, Transform3D(Basis(Quaternion(Vector3.UP, lean)), lean * (3.0 + i * LINK * PITCH)))
	use_spot(Vector3(0, 1.0, -4.0), 4.4, func() -> String: return "Knock on the chain" if _answer < 0.0 and _hit_t <= 0.0 else "", _strike)


func tick(delta: float, d: float) -> void:
	_hit_t = maxf(_hit_t - delta, 0.0)
	_groan -= delta
	if _groan < 0.0:
		_groan = rng.randf_range(11.0, 24.0)
		sound("chain_groan", Vector3(0, 7, 0), -6.0, rng.randf_range(0.85, 1.1), 130.0)
	if _knock > -100.0:
		_knock -= delta * 150.0
		_mat.set_shader_parameter("knock", _knock)
		if _knock < 0.0:
			_knock = -999.0
			_mat.set_shader_parameter("knock", _knock)
			sound("chain_knock", Vector3(0, 3, 0), 0.0, 0.8, 260.0)
			shake(0.35, 26.0)
	elif _answer < 0.0:
		_wait -= delta
		if _wait < 0.0 and d < 260.0:
			_wait = rng.randf_range(45.0, 90.0)
			_knock = LENGTH * 0.8
	if _answer >= 0.0:
		_answering(delta)


func _strike() -> void:
	_hit_t = 1.1
	_hits += 1
	sound("chain_knock", Vector3(0, 2, 0), -7.0, 1.35, 120.0)
	if _hits >= 3:
		_hits = 0
		_answer = 0.0


## Silence. Three knocks back. Then the whole chain is drawn up by one link's length.
func _answering(delta: float) -> void:
	var was := _answer
	_answer += delta
	for t: float in [4.0, 6.2, 8.4]:
		if was < t and _answer >= t:
			_knock = LENGTH * 0.55
	if was < 13.0 and _answer >= 13.0:
		sound("chain_groan", Vector3(0, 4, 0), 4.0, 0.6, 300.0)
	if _answer > 13.0 and _answer < 17.0:
		_links.position = Vector3(0.10, 1.0, 0.13).normalized() * smoothstep(13.0, 16.6, _answer) * 1.5
		shake(0.25, 45.0)
	if was < 19.0 and _answer >= 19.0 and not memory().get("kept", false):
		_gift = Node3D.new()
		tm.lathe(Vector3.ZERO, [Vector2(0, -0.34), Vector2(0.06, -0.30), Vector2(0.075, 0.24), Vector2(0.16, 0.25), Vector2(0.17, 0.33), Vector2(0.06, 0.36), Vector2(0, 0.36)], 11, "iron")
		add_child(_gift)
		commit("Pin", _gift)
	if is_instance_valid(_gift) and _answer >= 19.0 and _answer < 24.0:
		var at := Vector3(2.4, 0, -6.4)
		var fall := maxf(120.0 - 24.0 * (_answer - 19.0) * (_answer - 19.0), 0.0)
		var y := g(at.x, at.z) + 0.10
		if fall <= 0.0 and not _gift.has_meta("down"):
			_gift.set_meta("down", true)
			sound("chain_knock", at, -2.0, 1.9, 90.0)
			shake(0.3, 30.0)
			use_spot(Vector3(at.x, y + 0.3, at.z), 2.4, func() -> String: return "Pick up what it dropped" if is_instance_valid(_gift) else "", func() -> void:
				keepsake(&"wonder_link_pin")
				_gift.queue_free())
		_gift.position = Vector3(at.x, y + fall, at.z)
		_gift.rotation = Vector3(1.35, 0.6, 0.0) if fall <= 0.0 else Vector3(_answer * 7.0, _answer * 3.0, 0)
	if _answer > 30.0:
		_answer = -1.0
		_links.create_tween().tween_property(_links, "position", Vector3.ZERO, 9.0).set_trans(Tween.TRANS_SINE)


func rest() -> void:
	_hits = 0
