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
		if i % 64 == 0:
			await breathe()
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
		stone_.scale = Vector3(1.1, 0.72, 1.1) * float(s[3])
		stone_.rotation.y = rng.randf() * TAU
		stone_.visibility_range_end = 320.0
		body.add_child(stone_)
		var box: AABB = stone_.mesh.get_aabb()
		var shape := CollisionShape3D.new()
		shape.shape = await hull(stone_.mesh)
		var pts: PackedVector3Array = (shape.shape as ConvexPolygonShape3D).points
		for k in pts.size():
			pts[k] = stone_.basis * pts[k]
		(shape.shape as ConvexPolygonShape3D).points = pts
		body.add_child(shape)
		await breathe()
		# What they were pulled up by: roots, still holding a little earth.
		for k in rng.randi_range(6, 9):
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.15, 0.62) * float(s[3])
			var from := Vector3(cos(a) * r, -0.40 * float(s[3]), sin(a) * r)
			var long := rng.randf_range(0.4, 1.3)
			var off := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
			tm.tube([from + Vector3(0, 0.2, 0), from + off * 0.5 - Vector3(0, long * 0.4, 0), from + off * 1.4 - Vector3(0, long * 0.75, 0), from + off - Vector3(0, long, 0)], [0.035, 0.024, 0.012, 0.003], "log", 6)
		commit("Roots", body, 160.0).material_override = look("up_roots", "wonder_ware", {"base": Color(0.20, 0.145, 0.095), "deep": Color(0.05, 0.035, 0.025), "high": Color(0.34, 0.26, 0.17), "grain": Vector3(20, 6, 20), "grain_amount": 0.7, "gloss": 0.05, "baked": 0.0})
		var green: Array = []
		while green.size() < 26:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 0.62 * float(s[3])
			green.append(Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3.ONE * rng.randf_range(0.35, 0.7)), Vector3(cos(a) * r, box.end.y * 0.72 * float(s[3]) * sqrt(maxf(1.0 - pow(r / (1.05 * float(s[3])), 2.0), 0.05)) - 0.08, sin(a) * r)))
		_grass(green, body)
		_stones.append({"node": body, "y": body.position.y, "phase": rng.randf() * TAU, "top": box.end.y * 0.72 * float(s[3])})
		await breathe()
	var last: Dictionary = _stones[-1]
	var top: Node3D = last.node
	var up := Node3D.new()
	top.add_child(up)
	var gift := chest(Vector3(top.position.x, top.position.y + float(last.top) - 0.12, top.position.z), 3, 0.8)
	carry(gift, top)
	use_spot(Vector3(0, foot + 0.3, 0), 1.6, func() -> String: return "Catch a leaf" if not memory().get("kept", false) else "", func() -> void: keepsake(&"wonder_leaf"))
	await boulders([[-R - 0.6, 3.0, 0.8], [R + 0.4, -2.4, 0.55]])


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
