extends Wonder
## The Tall Grass: chest high, in a ring of its own, and something lives in it. You
## never see it, only the grass lying down in front of it as it comes. It can not
## climb. The stones are a jump apart. There is a collar on the middle one.

const R := 17.0
const STONES := [[0.0, -14.6, 1.25], [4.6, -10.4, 1.15], [0.4, -6.4, 1.2], [-4.4, -3.2, 1.15], [0.0, 0.6, 2.1], [6.2, 2.6, 1.15], [11.0, 6.4, 1.2], [-6.2, 5.8, 1.15], [-11.4, 8.6, 1.25]]

var _mat: ShaderMaterial
var _at := Vector2(6, 6)
var _way := Vector2(1, 0)
var _speed := 0.0
var _path := PackedVector3Array()      # where it has been: x, z, how flat still
var _sulk := 0.0                       # seconds it stays away after a bite
var _rustle := 0.0
var _voice := 3.0
var _patrol := 0.0
var _stood: Array = []


func build() -> void:
	_mat = look("tall_grass", "wonder_tall_grass")
	var top := earth()
	_mat.set_shader_parameter("low", Vector3(0.050, 0.062, 0.020))
	_mat.set_shader_parameter("mid", top.lerp(Color(0.26, 0.29, 0.085), 0.75))
	_mat.set_shader_parameter("high", top.lerp(Color(0.56, 0.47, 0.20), 0.85))
	var at: Array = []
	while at.size() < 4600:
		var a := rng.randf() * TAU
		var r := R * sqrt(rng.randf())
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		var free := true
		for s: Array in STONES:
			if Vector2(p.x - s[0], p.z - s[1]).length() < float(s[2]) * 0.8:
				free = false
		if not free or r > R - 1.4 + sin(a * 5.0) * 0.8 + sin(a * 11.0) * 0.6:
			continue
		p.y = g(p.x, p.z) - 0.03
		at.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, rng.randf_range(0.8, 1.2) * smoothstep(R + 0.5, R - 3.5, r), 1.0)), p))
		if at.size() % 1150 == 0:
			await breathe()
	many(_blades(), _mat, at, 170.0)
	(get_child(get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # it would be drawn four times over
	await breathe()
	# Flat stones, high enough to be safe on.
	var rock := BeyondRocks.material("boulder")
	for i in STONES.size():
		var s: Array = STONES[i]
		var mi := MeshInstance3D.new()
		mi.mesh = BeyondRocks.boulder(rng.randi() % 5000, BeyondRocks.CUTS[int(BeyondWorldGen.KIN[biome])][0], rock)
		var box := mi.mesh.get_aabb()
		var tall := 0.95 if i != 4 else 1.25
		mi.basis = Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s[2], tall / box.size.y * 1.35, s[2]))
		mi.position = Vector3(s[0], g(s[0], s[1]) + tall - box.end.y * mi.basis.y.length(), s[1])
		mi.visibility_range_end = 300.0
		add_child(mi)
		var c := mi.mesh.create_convex_shape(true, true)
		var pts := c.points
		for k in pts.size():
			pts[k] = mi.transform * pts[k]
		c.points = pts
		body_of(c, Transform3D())
		_stood.append(g(s[0], s[1]) + tall)
		await breathe()
	# What it left of the last ones, along the edge.
	var hide := look("boots_b", "wonder_ware", {"base": Color(0.115, 0.095, 0.080), "deep": Color(0.045, 0.030, 0.020), "high": Color(0.36, 0.27, 0.18), "spot": Color(0.17, 0.155, 0.10), "spots": 0.6, "grain": Vector3.ONE * 55.0, "grain_amount": 0.45, "gloss": 0.30})
	for b: Array in [["boot_low", -2.4, -18.6, 0.4], ["boot_tall", 2.0, -19.0, 2.1], ["boot_low", 3.4, -18.1, -1.2]]:
		sculpt(b[0], hide, Transform3D(Basis(Vector3.UP, b[3]), Vector3(b[1], g(b[1], b[2]) - 0.01, b[2])), null, 70.0)
	use_spot(Vector3(-0.7, float(_stood[4]) + 0.3, 0.3), 1.7, func() -> String: return "Pick up the collar" if not memory().get("kept", false) else ("Call it" if _sulk <= 0.0 else ""), _collar)
	chest(Vector3(0.6, float(_stood[4]) - 0.04, 0.9), 3, 0.5)
	_path.resize(14)


## Seven long blades and a seed head or two.
func _blades() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for i in 7:
		var a := TAU * i / 7.0 + r.randf() * 0.7
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * r.randf_range(0.014, 0.021)
		var h := r.randf_range(0.95, 1.55)
		var bend := r.randf_range(0.12, 0.42)
		var root := out * r.randf_range(0.03, 0.16)
		var last := [root - side, root + side, 0.0]
		for k in 3:
			var t := (k + 1) / 3.0
			var c := root + out * bend * t * t + Vector3(0, h * (t - 0.10 * t * t), 0)
			var w := side * (1.0 - t * 0.88)
			if i % 3 == 0 and k == 2:
				w = side * 0.9                            # gone to seed
			for q: Array in [[last[0], last[2]], [last[1], last[2]], [c + w, t], [last[0], last[2]], [c + w, t], [c - w, t]]:
				st.set_normal((Vector3.UP + out * 0.5).normalized())
				st.set_color(Color(q[1], i / 7.0, 1.0 if i % 3 == 0 else 0.0))
				st.add_vertex(q[0])
			last = [c - w, c + w, t]
	return st.commit()


func _collar() -> void:
	if keepsake(&"wonder_collar"):
		sound("grass_purr", Vector3(_at.x, 0.4, _at.y), 0.0, 1.0, 40.0)
	else:
		sound("grass_purr", Vector3(_at.x, 0.4, _at.y), 0.0, 1.1, 40.0)
		_sulk = 0.0
		_voice = 5.0


func tame() -> bool:
	return memory().get("kept", false)


func tick(delta: float, d: float) -> void:
	var p := you()
	var to := Vector2(p.x, p.z)
	var in_it := to.length() < R - 0.6
	var ground := g(p.x, p.z)
	var safe := p.y > ground + 0.55
	_sulk -= delta
	_patrol += delta
	var goal := Vector2(cos(_patrol * 0.21), sin(_patrol * 0.21 + 0.6)) * R * 0.62
	var pace := 2.0
	if in_it and tame():                                   # at heel, round and round your legs
		goal = to + Vector2(cos(_patrol * 1.3), sin(_patrol * 1.3)) * 2.4
		pace = 6.5
	elif in_it and _sulk <= 0.0:
		if safe:                                           # round and round the stone
			goal = to + Vector2(cos(_patrol * 0.9), sin(_patrol * 0.9)) * 3.6
			pace = 5.0
		else:
			goal = to
			pace = 8.3
	var gap := goal - _at
	_speed = move_toward(_speed, pace if gap.length() > 0.5 else 0.4, delta * 9.0)
	if gap.length() > 0.1:
		var a := rotate_toward(_way.angle(), gap.angle(), delta * (2.6 if pace > 7.0 else 4.0))      # it can not corner
		_way = Vector2.from_angle(a)
	_at += _way * _speed * delta
	_at = _at.limit_length(R - 1.6)
	# The trail of flattened grass comes up again behind it.
	if _path[0].distance_to(Vector3(_at.x, _at.y, _path[0].z)) > 0.9 or _path[0].z == 0.0:
		for i in range(_path.size() - 1, 0, -1):
			_path[i] = _path[i - 1]
	_path[0] = Vector3(_at.x, _at.y, 1.0)
	for i in range(1, _path.size()):
		_path[i].z = maxf(_path[i].z - delta * 0.34, 0.01)
	_mat.set_shader_parameter("beast", Vector4(_at.x, _at.y, _way.x, _way.y))
	_mat.set_shader_parameter("fast", clampf(_speed / 8.0, 0.0, 1.0))
	_mat.set_shader_parameter("path", _path)
	_mat.set_shader_parameter("home", global_transform.affine_inverse())
	_mat.set_shader_parameter("feet", Vector3(p.x, p.z, 0.0 if safe else 1.0))
	if d < 60.0:
		_rustle -= delta * (0.5 + _speed * 0.25)
		if _rustle < 0.0:
			_rustle = 0.62
			sound("grass_run", Vector3(_at.x, ground + 0.4, _at.y), -13.0 + _speed * 1.1, rng.randf_range(0.85, 1.15), 45.0)
		_voice -= delta
		if _voice < 0.0:
			_voice = rng.randf_range(4.0, 8.0) if in_it else rng.randf_range(9.0, 16.0)
			sound("grass_purr" if tame() else "grass_growl", Vector3(_at.x, ground + 0.4, _at.y), -4.0, rng.randf_range(0.9, 1.1), 50.0)
	if in_it and not safe and not tame() and _sulk <= 0.0 and to.distance_to(_at) < 1.25:
		_bite(p)


func _bite(p: Vector3) -> void:
	_sulk = 5.0
	_patrol = rng.randf() * 20.0
	sound("grass_snap", p + Vector3(0, 0.6, 0), 2.0, 1.0, 50.0)
	shake(0.5)
	if player:
		var out := (global_basis * Vector3(p.x, 0, p.z)).normalized()      # it throws you out of its grass
		Combat.deal_damage(self, player, 22.0, {"knockback": out * 13.0, "unblockable": true, "min_health": 1.0, "source": "The Tall Grass"})


func rest() -> void:
	_sulk = 0.0
	_speed = 0.0
