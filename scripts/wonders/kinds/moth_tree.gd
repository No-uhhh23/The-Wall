extends Wonder
## The Tree in Leaf: from the trail, a tree in full pale leaf. Come close and
## every leaf opens, lifts, and goes round over your head; and the tree is bare
## and has been dead for years. Walk away and they come back to it.

const COUNT := 1500

var _mat: ShaderMaterial
var _perch: Array[Transform3D] = []
var _flight := 0.0
var _up := false
var _clock := 0.0


func build() -> void:
	_mat = look("moths", "wonder_moth")
	_mat.set_shader_parameter("tree", global_position + Vector3(0, 7.0, 0))
	# The dead tree: grown limb by limb.
	var foot := g(0, 0) - 0.3
	for i in 6:
		var a := TAU * i / 6.0 + rng.randf_range(-0.3, 0.3)
		var o := Vector3(cos(a), 0, sin(a))
		var e := o * rng.randf_range(1.5, 2.4)
		tm.tube([Vector3(0, foot + 1.25, 0) + o * 0.20, o * 0.62 + Vector3(0, foot + 0.62, 0), o * 1.1 + Vector3(0, g(o.x * 1.1, o.z * 1.1) + 0.08, 0), Vector3(e.x, g(e.x, e.z) - 0.18, e.z)], [0.30, 0.22, 0.13, 0.04], "log", 9)
	_limb(Vector3(0, foot, 0), Vector3(0.06, 1, 0.03).normalized(), 3.5, 0.50, 0)
	var bark := look("dead_bark", "wonder_ware", {"base": Color(0.40, 0.375, 0.35), "deep": Color(0.10, 0.09, 0.085), "high": Color(0.60, 0.58, 0.55), "spot": Color(0.27, 0.25, 0.235), "spots": 0.6, "grain": Vector3(16.0, 1.7, 16.0), "grain_amount": 0.8, "gloss": 0.12, "baked": 0.0})
	commit("Tree", null, 700.0).material_override = bark
	var c := CylinderShape3D.new()
	c.radius = 0.55
	c.height = 4.0
	body_of(c, Transform3D(Basis(), Vector3(0, 1.8, 0)))
	await breathe()
	# The leaves.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _wings()
	mm.instance_count = COUNT
	for i in COUNT:
		if i % 64 == 0:
			await breathe()
		var p: Transform3D = _perch[rng.randi() % _perch.size()]
		var b := p.basis * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.9, 0.9)) * Basis(Vector3.BACK, rng.randf_range(-0.7, 0.7))
		var at := p.origin + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.16
		mm.set_instance_transform(i, Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.17, 0.30)), at))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.custom_aabb = AABB(Vector3(-22, -1, -22), Vector3(44, 30, 44))
	mi.visibility_range_end = 700.0
	add_child(mi)
	await breathe()
	var hollow := Vector3(0.1, 1.35, -0.55)
	use_spot(hollow, 2.4, func() -> String: return "Reach into the hollow" if _flight > 0.75 and not memory().get("kept", false) else "", func() -> void: keepsake(&"wonder_wing"))
	tm.blob(hollow + Vector3(-0.08, 0, 0.13), Vector3(0.12, 0.22, 0.05), "coal", 14, 10)
	commit("Hollow", null, 60.0, false)
	chest(Vector3(1.0, g(1.0, 2.3), 2.3), 2, 0.4)
	await boulders([[3.6, -2.4, 0.6], [4.3, -1.8, 0.3], [-3.9, 2.2, 0.75], [-1.8, 4.6, 0.35]])


func _limb(from: Vector3, dir: Vector3, length: float, r: float, level: int) -> void:
	var pts: Array = [from]
	var radii: Array = [r]
	var d := dir
	var p := from
	var n := 4 if level < 2 else 3
	for i in n:
		d = (d + Vector3(rng.randfn(), rng.randfn() * 0.5 + (0.12 if level > 0 else 0.0), rng.randfn()) * (0.10 + 0.05 * level)).normalized()
		p += d * length / n
		pts.append(p)
		radii.append(lerpf(r, r * 0.62, float(i + 1) / n))
		if level >= 2:
			for k in 2 + level:
				_perch.append(Transform3D(Basis(Quaternion(Vector3.UP, (Vector3(rng.randfn(), rng.randfn(), rng.randfn()) + Vector3.UP).normalized())), p - d * rng.randf() * length / n))
	tm.tube(pts, radii, "log", [12, 9, 7, 5, 4][level])
	if level >= 4:
		return
	var kids: int = [4, 3, 3, 2][level]
	for k in kids:
		var a := TAU * (k + rng.randf_range(-0.25, 0.25)) / kids + level
		var out := d.cross(Vector3(cos(a), 0.21, sin(a))).normalized()
		var nd := (d * rng.randf_range(0.55, 0.95) + out * rng.randf_range(0.65, 1.0) + Vector3.UP * 0.18).normalized()
		_limb(p, nd, length * rng.randf_range(0.62, 0.82), r * 0.60, level + 1)


## Two wings joined along the back; the shader does the rest from UV.
func _wings() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: float in [-1.0, 1.0]:
		var q := [Vector2(0, -0.8), Vector2(s, -0.8), Vector2(s, 0.8), Vector2(0, 0.8)]
		for i: int in [0, 1, 2, 0, 2, 3]:
			st.set_normal(Vector3.UP)
			st.set_uv(q[i])
			st.add_vertex(Vector3(q[i].x, 0, q[i].y))
	return st.commit()


func tick(delta: float, d: float) -> void:
	if d < 10.5 and not _up:
		_up = true
		sound("moths_up", Vector3(0, 7, 0), 0.0, 1.0, 70.0)
	elif d > 27.0 and _up:
		_up = false
		sound("moths_up", Vector3(0, 7, 0), -9.0, 0.8, 60.0)
	_flight = move_toward(_flight, 1.0 if _up else 0.0, delta * (0.34 if _up else 0.13))
	_clock += delta * (0.5 + 0.5 * _flight)
	_mat.set_shader_parameter("flight", _flight)
	_mat.set_shader_parameter("clock", _clock)
	_mat.set_shader_parameter("moon", night())


func rest() -> void:
	_up = false
	_flight = 0.0
	_mat.set_shader_parameter("flight", 0.0)
