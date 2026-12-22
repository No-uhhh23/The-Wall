extends Wonder
## The Unfalling: one round of the wood where the leaves go up. So do the stones,
## a little. So do you, if you jump.

const R := 8.5
const HIGH := 26.0
const STEPS := [[-4.6, -2.2, 1.0, 1.0], [-3.6, 2.4, 2.7, 1.15], [0.6, 4.4, 4.5, 1.0], [4.4, 1.6, 6.3, 1.2], [2.4, -3.2, 8.2, 1.05], [-1.2, -0.4, 10.2, 1.9]]

var _stones: Array = []
var _hum := 0.0
var _in := false


func build() -> void:
	var mat := look("leaves_up", "wonder_leaves")
	mat.set_shader_parameter("high", HIGH)
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	q.subdivide_width = 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = 2600
	for i in 2600:
		var a := rng.randf() * TAU
		var r := R * sqrt(rng.randf())
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = g(p.x, p.z) + 0.04
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.13, 0.27)), p))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-12, -4, -12), Vector3(24, 36, 24))
	mi.visibility_range_end = 320.0
	add_child(mi)
	await breathe()
	# Stones that have started to rise and are in no hurry. Each holds your weight.
	var rock := BeyondRocks.material("boulder")
	var foot := g(0, 0)
	for i in STEPS.size():
		var s: Array = STEPS[i]
		var body := AnimatableBody3D.new()
		body.sync_to_physics = false
		body.position = Vector3(s[0], foot + s[2], s[1])
		add_child(body)
		var stone_ := MeshInstance3D.new()
		stone_.mesh = BeyondRocks.boulder(rng.randi() % 5000, BeyondRocks.CUTS[int(BeyondWorldGen.KIN[biome])][0], rock)
		stone_.scale = Vector3(1.15, 0.5, 1.15) * float(s[3])
		stone_.rotation.y = rng.randf() * TAU
		stone_.visibility_range_end = 320.0
		body.add_child(stone_)
		var box: AABB = stone_.mesh.get_aabb()
		var shape := CollisionShape3D.new()
		shape.shape = stone_.mesh.create_convex_shape(true, true)
		var pts: PackedVector3Array = (shape.shape as ConvexPolygonShape3D).points
		for k in pts.size():
			pts[k] = stone_.basis * pts[k]
		(shape.shape as ConvexPolygonShape3D).points = pts
		body.add_child(shape)
		_stones.append({"node": body, "y": body.position.y, "phase": rng.randf() * TAU, "top": box.end.y * 0.5 * float(s[3])})
		await breathe()
	var last: Dictionary = _stones[-1]
	var top: Node3D = last.node
	var up := Node3D.new()
	top.add_child(up)
	var gift := chest(Vector3(top.position.x, top.position.y + float(last.top) - 0.12, top.position.z), 3, 0.8)
	if gift:
		gift.reparent(top)
	use_spot(Vector3(0, foot + 0.3, 0), 1.6, func() -> String: return "Catch a leaf" if not memory().get("kept", false) else "", func() -> void: keepsake(&"wonder_leaf"))
	boulders([[-R - 0.6, 3.0, 0.8], [R + 0.4, -2.4, 0.55]])


func tick(delta: float, d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for s: Dictionary in _stones:
		(s.node as Node3D).position.y = float(s.y) + sin(t * 0.45 + float(s.phase)) * 0.10
	var p := you()
	var inside := Vector2(p.x, p.z).length() < R + 0.5 and p.y < g(0, 0) + HIGH
	if inside and player is CharacterBody3D:
		var b := player as CharacterBody3D
		if not b.is_on_floor():                       # the weight goes out of you
			b.velocity.y = maxf(b.velocity.y + 13.0 * delta, -2.2)
	if inside and not _in:
		sound("leaves_up", Vector3(0, 2, 0), -6.0, 1.0, 40.0)
	_in = inside
	_hum -= delta
	if _hum < 0.0 and d < 45.0:
		_hum = 6.5
		sound("leaves_up", Vector3(0, 4, 0), -14.0, rng.randf_range(0.8, 0.95), 45.0)
