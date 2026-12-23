extends Wonder
## The Other Sky: a round black pool that does not show the sky above it. In it
## it is always night, the stars are wrong, there are two moons; and every so
## often something enormous goes over that is not there when you look up.

const R := 5.2

var _mat: ShaderMaterial
var _y := 0.0
var _drops: Array[Vector4] = [Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0), Vector4(0, 0, 99, 0)]
var _slot := 0
var _pass := 12.0
var _over := -1.0
var _dark := -1.0
var _last := Vector3.ZERO


func build() -> void:
	_y = g(0, 0)
	for i in 96:                                # clear of the ground right to the rim
		var a := TAU * i / 32.0
		var r: float = R * [0.55, 0.9, 1.14][i / 32]
		_y = maxf(_y, g(cos(a) * r, sin(a) * r))
	_y += 0.06
	_mat = look("sky_pool", "wonder_pool")
	var wob := func(a: float) -> float: return R * (1.0 + 0.07 * sin(a * 2.0 + 0.8) + 0.05 * sin(a * 3.0 + 2.0) + 0.025 * sin(a * 7.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	const N := 72                                # the water runs on under the bank, so that no gap can show
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		for p: Vector3 in [Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * (float(wob.call(a)) + 0.42), Vector3(cos(b), 0, sin(b)) * (float(wob.call(b)) + 0.42)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(p)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat
	mi.position.y = _y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	await breathe()
	# Its bank: dark wet earth, rising a hand's width and falling away outside.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows: Array = []
	for j in 6:
		var row: Array = []
		for i in N + 1:
			var a := TAU * (i % N) / N
			var out: float = wob.call(a) + [-0.45, 0.0, 0.30, 0.75, 1.6, 2.9][j]
			var p := Vector3(cos(a) * out, 0, sin(a) * out)
			var bump := 0.05 * sin(a * 11.0 + j) + 0.03 * sin(a * 23.0)
			p.y = [_y - 0.5, _y - 0.03, _y + 0.13 + bump, _y + 0.14 + bump, 0.0, 0.0][j]
			if j >= 4:
				var land := g(p.x, p.z)
				p.y = lerpf(_y + 0.06, land, 0.72) if j == 4 else land - 0.35
			row.append(p)
		rows.append(row)
		await breathe()
	for j in 5:
		for i in N:
			for q: Array in [[j, i], [j + 1, i], [j + 1, i + 1], [j, i], [j + 1, i + 1], [j, i + 1]]:
				var c: float = [0.15, 0.25, 0.55, 0.75, 0.9, 1.0][q[0]]
				st.set_color(Color(c, c, c))
				st.add_vertex(rows[q[0]][q[1]])
	await breathe()
	st.generate_normals()
	st.index()
	var bank := MeshInstance3D.new()
	bank.mesh = st.commit()
	var soil := earth()
	bank.material_override = look("bank", "wonder_ware", {"base": soil.lerp(Color(0.16, 0.125, 0.085), 0.36), "deep": Color(0.035, 0.032, 0.03), "high": soil.lerp(Color(0.26, 0.21, 0.14), 0.6), "spot": soil.lerp(Color(0.13, 0.11, 0.07), 0.45), "spots": 0.35, "grain": Vector3.ONE * 13.0, "grain_amount": 0.3, "gloss": 0.18})
	add_child(bank)
	await breathe()
	body_of(bank.mesh.create_trimesh_shape(), Transform3D())
	await breathe()
	var stones: Array = []
	for i in 15:
		var a := TAU * i / 15.0 + rng.randf_range(-0.13, 0.13)
		if absf(angle_difference(a, -PI * 0.5)) < 0.42:
			continue                                 # left open on the side of the trail
		var r: float = wob.call(a) + rng.randf_range(0.5, 1.1)
		stones.append([cos(a) * r, sin(a) * r, rng.randf_range(0.35, 0.95)])
	await boulders(stones)
	# Grass leans in all the way round, thickest at the water, thinning outward.
	var tufts: Array = []
	for i in 1300:
		if i % 64 == 0:
			await breathe()
		var a := rng.randf() * TAU
		var o := 0.22 + pow(rng.randf(), 1.25) * 3.0
		if absf(angle_difference(a, -PI * 0.5)) < 0.20 and o < 1.6:
			continue
		var at := Vector3(cos(a), 0, sin(a)) * (float(wob.call(a)) + o)
		at.y = maxf(g(at.x, at.z), lerpf(_y + 0.08, g(at.x, at.z), clampf((o - 0.75) / 1.2, 0.0, 1.0))) - 0.05
		var lean := Vector3(-cos(a) * 0.35, 1, -sin(a) * 0.35).normalized()
		tufts.append(Transform3D(Basis(Quaternion(Vector3.UP, lean)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1, rng.randf_range(0.8, 1.7), 1) * lerpf(1.25, 0.6, clampf(o / 3.0, 0, 1))), at))
	_grass(tufts, self)
	await breathe()
	use_spot(Vector3(0, _y + 0.4, -R + 0.2), 2.6, func() -> String: return "Drink" if _dark < 0.0 else "", _drink)
	chest(Vector3(1.2, g(1.2, R + 2.6), R + 2.6), 2, 0.2)


func _drink() -> void:
	_dark = 0.0
	_drop(Vector3(0, 0, -R + 0.9), 1.0)
	sound("wet_step", Vector3(0, _y, -R), -6.0, 1.2, 20.0)
	var h := Combat.health_of(player)
	if h:
		h.heal(h.max_health * 0.5 if "max_health" in h else 60.0)


func _drop(at: Vector3, strength: float) -> void:
	_drops[_slot] = Vector4(at.x, at.z, 0.0, strength)
	_slot = (_slot + 1) % 4


func tick(delta: float, d: float) -> void:
	for i in 4:
		_drops[i].z += delta
	_mat.set_shader_parameter("drops", _drops)
	# Wading: it is only ankle deep, and there is no bottom.
	var p := you()
	if Vector2(p.x, p.z).length() < R * 0.95 and p.distance_to(_last) > 0.75:
		_last = p
		_drop(p, 0.8)
		sound("wet_step", p, -10.0, rng.randf_range(0.9, 1.2), 20.0)
	# Something goes over.
	_pass -= delta
	if _pass < 0.0 and _over < 0.0 and d < 26.0:
		_over = 0.0
		var way := Vector2(-p.x, -p.z).normalized()
		_mat.set_shader_parameter("toward", way if way != Vector2.ZERO else Vector2(0, 1))
		sound("pool_pass", Vector3(0, _y, 0), -3.0, 1.0, 40.0)
	if _over >= 0.0:
		_over += delta / 11.0
		if _over > 1.0:
			_over = -1.0
			_pass = rng.randf_range(24.0, 50.0)
	_mat.set_shader_parameter("over", _over)
	# After you drink, its stars go out, a few at a time. Then they look back.
	var gone := 0.0
	if _dark >= 0.0:
		var was := _dark
		_dark += delta
		gone = smoothstep(0.5, 5.0, _dark) * (1.0 - smoothstep(12.0, 18.0, _dark))
		if was < 7.0 and _dark >= 7.0 and not keepsake(&"wonder_star"):
			say("It tastes of iron. For a moment there were two of you.", 5.0)
		if _dark > 18.0:
			_dark = -1.0
	_mat.set_shader_parameter("gone", gone)


func rest() -> void:
	_dark = -1.0
	_over = -1.0
