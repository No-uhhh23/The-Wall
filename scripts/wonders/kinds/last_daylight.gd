extends Wonder
## The Last of the Daylight: one shaft of a summer afternoon, standing by itself
## in a country where the sun does not come. There is grass in it, and a chair,
## and birds you never see. Nothing will come in after you.

const R := 4.4

var _beam: ShaderMaterial
var _light: SpotLight3D
var _birds := 0.0
var _warm := 0.0
var _sat := false


func build() -> void:
	var y := g(0, 0)
	_beam = look("beam", "wonder_beam")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 40
	var top := Vector3(9.0, 62.0, 13.0)               # it leans, as late sun does
	for i in N:
		var a := TAU * i / N
		var b := TAU * (i + 1) / N
		var row := [Vector3(cos(a), 0, sin(a)), Vector3(cos(b), 0, sin(b))]
		var q := [[row[0] * R + Vector3(0, y - 0.3, 0), 0.0, row[0]], [row[1] * R + Vector3(0, y - 0.3, 0), 0.0, row[1]], [row[1] * R * 0.62 + top, 1.0, row[1]], [row[0] * R * 0.62 + top, 1.0, row[0]]]
		for k: int in [0, 2, 1, 0, 3, 2]:
			st.set_normal(q[k][2])
			st.set_uv(Vector2(0, q[k][1]))
			st.add_vertex(q[k][0])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _beam
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 700.0
	add_child(mi)
	_light = SpotLight3D.new()
	_light.position = Vector3(2.1, y + 14.0, 3.0)
	_light.light_color = Color(1.0, 0.86, 0.62)
	_light.light_energy = 14.0
	_light.spot_range = 24.0
	_light.spot_angle = 19.0
	_light.spot_angle_attenuation = 0.35
	_light.spot_attenuation = 0.6
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 150.0
	_light.distance_fade_length = 30.0
	add_child(_light)
	_light.look_at(to_global(Vector3(0, y, 0)), global_basis.x)
	await breathe()
	# A summer meadow, cut out as neatly as with a knife.
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 7:
		for i in 36:
			for q: Array in [[j, i], [j + 1, i], [j + 1, i + 1], [j, i], [j + 1, i + 1], [j, i + 1]]:
				var r: float = R * 1.03 * float(q[0]) / 7.0
				var p := Vector3(cos(TAU * q[1] / 36.0) * r, 0, sin(TAU * q[1] / 36.0) * r)
				p.y = g(p.x, p.z) + 0.05 * (1.0 - pow(float(q[0]) / 7.0, 6.0) * 1.6)
				st2.add_vertex(p)
	st2.generate_normals()
	var turf := MeshInstance3D.new()
	turf.mesh = st2.commit()
	turf.material_override = look("day_turf", "wonder_ware", {"base": Color(0.13, 0.20, 0.045), "deep": Color(0.06, 0.09, 0.02), "high": Color(0.3, 0.36, 0.1), "spot": Color(0.22, 0.24, 0.07), "spots": 0.6, "grain": Vector3.ONE * 26.0, "grain_amount": 0.6, "gloss": 0.05, "baked": 0.0})
	add_child(turf)
	var tufts: Array = []
	for i in 1300:
		var a := rng.randf() * TAU
		var r := R * sqrt(rng.randf()) * 0.99
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.distance_to(Vector3(0.3, 0, 0.4)) < 0.55:
			continue
		p.y = g(p.x, p.z)
		tufts.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.6, 1.15)), p))
	_grass(tufts, self)
	var green := get_child(get_child_count() - 1) as MultiMeshInstance3D
	green.material_override = look("day_tuft", "wonder_tuft", {"low": Color(0.10, 0.17, 0.035), "high": Color(0.40, 0.50, 0.13)})
	await breathe()
	var plants: Array = []
	for i in 9:
		var a := rng.randf() * TAU
		var r := rng.randf_range(1.7, 3.6)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = g(p.x, p.z) - 0.04
		plants.append(["flower_shrub" if i % 3 else "fern", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.28, 0.5)), p), [Color(0.55, 0.42, 0.62), Color(0.72, 0.62, 0.28), Color(0.66, 0.32, 0.30)][i % 3]])
	TownProps.grow(self, plants)
	var ash := look("chair", "wonder_ware", {"base": Color(0.31, 0.185, 0.10), "deep": Color(0.085, 0.045, 0.025), "high": Color(0.56, 0.39, 0.24), "grain": Vector3(46.0, 5.0, 46.0), "grain_amount": 0.7, "gloss": 0.36})
	sculpt("chair", ash, Transform3D(Basis(Vector3.UP, 0.5), Vector3(0.3, g(0.3, 0.4) + 0.02, 0.4)), null, 160.0)
	use_spot(Vector3(0.3, y + 0.5, 0.4), 1.9, func() -> String: return "Sit in the sun a while" if not _sat else "", func() -> void:
		_sat = true
		_warm = 12.0
		if not keepsake(&"wonder_petal"):
			say("You had forgotten it was warm.", 5.0))
	chest(Vector3(-2.2, g(-2.2, 2.3), 2.3), 2, 0.8)


func tick(delta: float, d: float) -> void:
	_beam.set_shader_parameter("near", smoothstep(R + 2.0, R - 1.0, d))
	_birds -= delta
	if _birds < 0.0 and d < 40.0:
		_birds = rng.randf_range(7.5, 10.0)
		sound("summer_birds", Vector3(rng.randf_range(-3, 3), 6, rng.randf_range(-3, 3)), -7.0, rng.randf_range(0.95, 1.08), 36.0)
	if d < R:                                        # slow, like sleep
		var h := Combat.health_of(player)
		if h:
			h.heal(delta * (3.0 + (6.0 if _warm > 0.0 else 0.0)))
	_warm -= delta


func rest() -> void:
	_sat = false
