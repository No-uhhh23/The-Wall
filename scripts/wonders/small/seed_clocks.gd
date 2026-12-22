extends SmallWonder
## A hollow full of dandelion clocks, waist high. Walk through. That is all it is for.

const MANY := 150
const SEEDS := 420
var _at: Array = []                   # {p, h, full}
var _heads: MultiMesh
var _seeds: MultiMesh
var _fly: Array = []
var _next := 0
var _hush := 0.0


func build() -> void:
	var stalks: Array = []
	_heads = MultiMesh.new()
	_heads.transform_format = MultiMesh.TRANSFORM_3D
	_heads.mesh = _clock()
	_heads.instance_count = MANY
	for i in MANY:
		var a := rng.randf() * TAU
		var r := 5.6 * sqrt(rng.randf())
		var h := rng.randf_range(0.45, 1.0) * lerpf(1.0, 0.6, r / 5.6)
		var p := on(cos(a) * r, sin(a) * r)
		stalks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, h, 1)), p))
		_at.append({"p": p + Vector3(0, h, 0), "full": 1.0, "s": rng.randf_range(0.75, 1.15), "yaw": rng.randf() * TAU})
	tm.tube([Vector3.ZERO, Vector3(0.010, 0.35, 0.0), Vector3(0.0, 0.7, 0.010), Vector3(0.0, 1.0, 0.0)], [0.0065, 0.0058, 0.005, 0.004], "log", 5)
	var one := commit("Stalk", null, 60.0, false)
	many(one.mesh, look("small_stalk", "wonder_ware", {"base": Color(0.27, 0.33, 0.13), "deep": Color(0.13, 0.16, 0.06), "high": Color(0.42, 0.46, 0.22), "grain": Vector3.ONE * 20.0, "grain_amount": 0.3, "gloss": 0.15, "baked": 0.0}), stalks, 60.0)
	one.queue_free()
	var white := look("small_seed", "wonder_seed")
	_drawn(_heads, white, 95.0)
	_seeds = MultiMesh.new()
	_seeds.transform_format = MultiMesh.TRANSFORM_3D
	_seeds.mesh = _seed()
	_seeds.instance_count = SEEDS
	for i in SEEDS:
		_fly.append({"p": Vector3.ZERO, "v": Vector3.ZERO, "t": 0.0})
		_seeds.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), on(0, 0)))
	_drawn(_seeds, white, 70.0)
	var tufts: Array = []
	for i in 260:
		var a := rng.randf() * TAU
		var r := 6.2 * sqrt(rng.randf())
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.0)), on(cos(a) * r, sin(a) * r, -0.04)))
	_grass(tufts, self)
	_put()
	find(mine(["bowl", "book", "boots", "purse"]), on(0.3, 0.6), 0.5, true)


func _drawn(mm: MultiMesh, mat: Material, far: float) -> void:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-16, g(0, 0) - 4, -16), Vector3(32, 14, 32))
	mi.visibility_range_end = far
	add_child(mi)


## One seed: a stem and a flat star of hairs (drawn by the shader).
func _seed() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_star(st, Transform3D(Basis(), Vector3(0, 0.03, 0)), 0.026)
	_star(st, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.03, 0)), 0.018)
	return st.commit()


func _star(st: SurfaceTool, xf: Transform3D, r: float) -> void:
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_uv(q * 0.5 + Vector2(0.5, 0.5))
		st.set_normal(xf.basis.y.normalized())
		st.add_vertex(xf * Vector3(q.x * r, 0, q.y * r))


## A whole clock: stars all over a ball.
func _clock() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 34:
		var y := 1.0 - 2.0 * (i + 0.5) / 34.0
		var a := i * 2.39996
		var n := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		_star(st, Transform3D(Basis(side, n, side.cross(n)), n * 0.058), 0.026)
	return st.commit()


func _put() -> void:
	for i in MANY:
		var c: Dictionary = _at[i]
		_heads.set_instance_transform(i, Transform3D(Basis(Vector3.UP, c.yaw).scaled(Vector3.ONE * maxf(float(c.s) * float(c.full), 0.001)), c.p))


func tick(delta: float, d: float) -> void:
	if d > 26.0:
		return
	var p := you()
	var wind := Vector3(0.55, 0.0, 0.25)
	_hush -= delta
	for i in MANY:
		var c: Dictionary = _at[i]
		if c.full > 0.5 and Vector2(c.p.x - p.x, c.p.z - p.z).length() < 0.75:
			c.full = 0.0
			_heads.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), c.p))
			for k in 11:
				var s: Dictionary = _fly[_next]
				_next = (_next + 1) % SEEDS
				var out := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.2, 1.0), rng.randf_range(-1, 1))
				s.p = c.p + out * 0.05
				s.v = out * 0.9 + Vector3(0, 0.5, 0)
				s.t = rng.randf_range(7.0, 13.0)
			if _hush < 0.0:
				_hush = 0.5
				sound("seeds", c.p, -8.0, rng.randf_range(0.9, 1.15), 16.0)
	var now := Time.get_ticks_msec() * 0.001
	for i in SEEDS:
		var s: Dictionary = _fly[i]
		if s.t <= 0.0:
			continue
		s.t -= delta
		s.v = (s.v as Vector3).lerp(wind + Vector3(0.3 * sin(now + i), 0.24 + 0.12 * sin(now * 0.7 + i * 1.3), 0.3 * cos(now * 0.8 + i)), clampf(delta * 1.6, 0.0, 1.0))
		s.p += s.v * delta
		_seeds.set_instance_transform(i, Transform3D(Basis(Vector3.UP, now * 0.8 + i).scaled(Vector3.ONE * maxf(1.8 * minf(s.t, 1.0), 0.001)), s.p))


func rest() -> void:
	for c: Dictionary in _at:
		c.full = 1.0
	_put()
