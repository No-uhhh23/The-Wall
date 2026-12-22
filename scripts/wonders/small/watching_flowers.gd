extends SmallWonder
## Tall pale flowers. Flowers turn to the light. These are not turning to the light.

const MANY := 46
var _f: Array = []                   # {p, yaw, nod, s, slow}
var _mm: MultiMesh
var _bow := 0.0
var _told := false


func build() -> void:
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = _flower()
	_mm.instance_count = MANY
	var stalks: Array = []
	for i in MANY:
		var a := rng.randf() * TAU
		var r := 0.9 + 3.3 * sqrt(rng.randf())
		var h := rng.randf_range(1.15, 1.9)
		var p := on(cos(a) * r, sin(a) * r)
		stalks.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1, h, 1)), p))
		_f.append({"p": p + Vector3(0, h - 0.01, 0), "yaw": rng.randf() * TAU, "s": rng.randf_range(0.8, 1.25), "slow": rng.randf_range(1.2, 3.4), "nod": rng.randf() * TAU})
		_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
	tm.tube([Vector3.ZERO, Vector3(0.016, 0.3, 0.008), Vector3(-0.012, 0.7, 0), Vector3(0, 1.0, 0)], [0.016, 0.0135, 0.0115, 0.009], "log", 6)
	for k in 3:                                             # leaves on the stalk
		var o := Vector3(0, 0.18 + 0.20 * k, 0)
		var way := Vector3(cos(k * 2.3), 0, sin(k * 2.3))
		tm.tube([o, o + way * 0.10 + Vector3(0, 0.045, 0), o + way * 0.20 + Vector3(0, 0.03, 0), o + way * 0.27 - Vector3(0, 0.01, 0)], [0.006, 0.027, 0.022, 0.001], "log", 5)
	var one := commit("Stalk", null, 90.0, false)
	many(one.mesh, look("small_stalk", "wonder_ware", {"base": Color(0.27, 0.33, 0.13), "deep": Color(0.13, 0.16, 0.06), "high": Color(0.42, 0.46, 0.22), "grain": Vector3.ONE * 20.0, "grain_amount": 0.3, "gloss": 0.15, "baked": 0.0}), stalks, 110.0)
	one.queue_free()
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = look("small_flower%d" % (turn_of % 3), "wonder_flower", {"petal": mine([Color(0.80, 0.75, 0.62), Color(0.62, 0.30, 0.36), Color(0.50, 0.52, 0.72)]), "heart": mine([Color(0.10, 0.045, 0.02), Color(0.06, 0.02, 0.03), Color(0.03, 0.03, 0.07)])})
	mi.custom_aabb = AABB(Vector3(-6, g(0, 0) - 3, -6), Vector3(12, 8, 12))
	mi.visibility_range_end = 120.0
	add_child(mi)
	_put(0.0, Vector3(0, 0, -30))
	find(mine(["skull", "purse", "jar", "book"]), on(0.1, 0.05), 0.4)


## Fifteen long petals round a dark heart, facing -Z.
func _flower() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 15:
		var a := TAU * i / 15.0
		var out := Vector3(cos(a), sin(a), 0)
		var side := Vector3(-sin(a), cos(a), 0)
		var back := 0.028 if i % 2 else 0.0
		var rows := [[0.040, 0.012, 0.0], [0.085, 0.026, -0.016], [0.130, 0.024, -0.014], [0.172, 0.003, 0.012]]
		for k in 3:
			var p: Array = rows[k]
			var q: Array = rows[k + 1]
			for v: Array in [[p, -1.0], [p, 1.0], [q, 1.0], [p, -1.0], [q, 1.0], [q, -1.0]]:
				st.set_uv(Vector2(float(v[1]) * 0.5 + 0.5, float(v[0][0]) / 0.172))
				st.set_normal((Vector3(0, 0, -1) + side * float(v[1]) * 0.35 + out * 0.25).normalized())
				st.set_uv2(Vector2(1, 0))
				st.add_vertex(out * float(v[0][0]) + side * float(v[1]) * float(v[0][1]) + Vector3(0, 0, float(v[0][2]) + back))
	for i in 18:                                            # the heart, domed
		for r in 3:
			for v: Vector2 in [Vector2(i, r), Vector2(i + 1, r), Vector2(i + 1, r + 1), Vector2(i, r), Vector2(i + 1, r + 1), Vector2(i, r + 1)]:
				var b := v.y / 3.0 * PI * 0.5
				var a := v.x / 18.0 * TAU
				var n := Vector3(cos(a) * sin(b), sin(a) * sin(b), -cos(b))
				st.set_uv(Vector2(cos(a), sin(a)) * v.y / 3.0)
				st.set_normal(n)
				st.set_uv2(Vector2(0, 0))
				st.add_vertex(Vector3(n.x * 0.052, n.y * 0.052, n.z * 0.024 + 0.004))
	return st.commit()


func _put(delta: float, p: Vector3) -> void:
	var t := Time.get_ticks_msec() * 0.001
	for i in MANY:
		var f: Dictionary = _f[i]
		var to: Vector3 = p + Vector3(0, 1.6, 0) - f.p
		f.yaw = lerp_angle(f.yaw, atan2(-to.x, -to.z), clampf(delta * float(f.slow), 0.0, 1.0))
		var pitch := clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.6, 0.7) - 1.15 * _bow + 0.05 * sin(t * 0.9 + float(f.nod))
		_mm.set_instance_transform(i, Transform3D((Basis(Vector3.UP, f.yaw) * Basis(Vector3.RIGHT, pitch)).scaled(Vector3.ONE * float(f.s)), f.p))


func tick(delta: float, d: float) -> void:
	if d > 45.0:
		return
	var p := you()
	_bow = move_toward(_bow, 1.0 if d < 1.1 else 0.0, delta * 0.8)      # stand among them, and they bow
	_put(delta, p)
	if _bow > 0.9 and not _told:
		_told = true
		sound("hush", on(0, 0, 1.0), -8.0, 1.2, 20.0)
		say(mine(["They bow. You do not know what for.", "It is suddenly very quiet, the way a room is when you walk in.", "Every one of them has been picked clean of insects.", "You feel that you ought to say a few words."]), 4.5)


func rest() -> void:
	_told = false
