extends Wonder
## The Last Step: a line of empty boots, two by two, from the grass down the bank
## and on under the water. All pointing the same way. One pair is your size.
## At night the water goes on rippling, one step after another, farther out.

const PAIRS := 27

var _rings: Array = []
var _next := 3.0
var _step := 0
var _shore := 0.0          # local z where the water begins
var _tried := false


func build() -> void:
	# This place faces the water: local -Z runs down the bank.
	var z := 9.5
	var tall: Array = [[], []]
	var low: Array = [[], []]
	var placed := 0
	_shore = -4.0
	for i in 60:
		if g(0, 6.0 - i * 0.4) + global_position.y < 0.0:
			_shore = 6.0 - i * 0.4
			break
	while placed < PAIRS and z > -34.0:
		var x := sin(z * 0.31) * 0.55
		var y := g(x, z)
		if y + global_position.y < -1.7:
			break
		var kind := rng.randf()
		var turn := cos(z * 0.31) * 0.17
		var size := rng.randf_range(0.92, 1.10) * (0.62 if placed in [6, 7, 15] else 1.0)
		for s: float in [-1.0, 1.0]:
			var at := Vector3(x + s * 0.115 * size, 0, z - (0.16 if s > 0.0 else 0.0) * rng.randf())
			at.y = g(at.x, at.z) - 0.012
			var up := (Vector3(g(at.x - 0.2, at.z) - g(at.x + 0.2, at.z), 0.4, g(at.x, at.z - 0.2) - g(at.x, at.z + 0.2))).normalized()
			var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn + s * -0.09 + rng.randf_range(-0.07, 0.07))
			(tall if kind < 0.62 else low)[int(s > 0.0)].append(Transform3D(b * Basis.from_scale(Vector3.ONE * size), at))
		placed += 1
		z -= 1.02 + rng.randf_range(-0.08, 0.10)
	var worn := {"deep": Color(0.045, 0.030, 0.020), "high": Color(0.36, 0.27, 0.18), "spot": Color(0.17, 0.155, 0.10), "spots": 0.6, "grain": Vector3.ONE * 55.0, "grain_amount": 0.45, "gloss": 0.30}
	var brown := look("boots_a", "wonder_ware", worn.merged({"base": Color(0.17, 0.105, 0.062)}))
	var black := look("boots_b", "wonder_ware", worn.merged({"base": Color(0.115, 0.095, 0.080)}))
	many(mirrored("boot_tall"), brown, tall[0])
	many(load(DIR % "boot_tall"), brown, tall[1])
	many(mirrored("boot_low"), black, low[0])
	many(load(DIR % "boot_low"), black, low[1])
	await breathe()
	# Yours: at the water's edge, a little apart from the line.
	var at := Vector3(0.95, 0, _shore + 1.3)
	at.y = g(at.x, at.z) - 0.01
	var good := look("boots_c", "wonder_ware", worn.merged({"base": Color(0.26, 0.155, 0.080), "spots": 0.1}))
	for s: float in [-1.0, 1.0]:
		sculpt("boot_tall", good, Transform3D(Basis.from_scale(Vector3(s * 1.04, 1.04, 1.04)), at + Vector3(s * 0.12, 0, 0)), null, 90.0)
	use_spot(at + Vector3(0, 0.3, 0), 1.9, func() -> String: return "Try them on" if not _tried else "", func() -> void:
		_tried = true
		sound("wet_step", at, -4.0, 0.9, 20.0)
		if not keepsake(&"wonder_lace"):
			say("They fit. They are still warm.", 5.0))
	await breathe()
	for i in 4:
		var mi := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(5.0, 5.0)
		mi.mesh = q
		var m := (look("ring", "wonder_ripple") as ShaderMaterial).duplicate() as ShaderMaterial
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		add_child(mi)
		_rings.append({"node": mi, "mat": m, "t": 9.0})
	await boulders([[-3.4, 5.6, 0.8], [-4.2, 4.7, 0.4], [3.9, 8.0, 0.6]])
	chest(Vector3(-4.1, g(-4.1, 6.9), 6.9), 2, 1.9)       # behind the stone they all walked past


func tick(delta: float, d: float) -> void:
	_next -= delta
	if _next < 0.0:
		# By day one step, now and then. By night they keep walking.
		_next = 1.25 if night() > 0.4 else rng.randf_range(9.0, 18.0)
		_step = (_step + 1) % 26
		var z := _shore - 5.0 - _step * 1.05
		var at := Vector3(sin(z * 0.31) * 0.55 + (0.13 if _step % 2 else -0.13), 0, z)
		if g(at.x, at.z) + global_position.y < -0.25:
			at.y = 0.035 - global_position.y
			var r: Dictionary = _rings[_step % _rings.size()]
			r.t = 0.0
			(r.node as Node3D).position = at
			if d < 45.0:
				sound("wet_step", at, -9.0, rng.randf_range(0.85, 1.1), 38.0)
		else:
			_step = 0
	for r: Dictionary in _rings:
		r.t = float(r.t) + delta
		var n: MeshInstance3D = r.node
		n.visible = r.t < 3.6
		if n.visible:
			(r.mat as ShaderMaterial).set_shader_parameter("t", float(r.t) / 3.6)


func rest() -> void:
	_tried = false
