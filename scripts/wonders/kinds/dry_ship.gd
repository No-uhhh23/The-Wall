extends Wonder
## The Ship That Came Overland: a clinker-built ship, heeled over in the dust,
## days from any water. Her side is stove in and you can walk into the hold.
## Ring her bell and, for a while, the sea comes back. At night somebody has
## lit the lantern at her prow; go closer and somebody has put it out.

const SUNK := 0.65      # no deeper, or nobody can stand in the hold

var _ship := Node3D.new()
var _bell: Node3D
var _light: OmniLight3D
var _flame: MeshInstance3D
var _lit := 0.0
var _swing := 0.0
var _sea := -1.0
var _creak := 9.0


func build() -> void:
	var lo := minf(minf(g(0, 9.0), g(0, -9.0)), g(0, 0))
	add_child(_ship)
	_ship.transform = Transform3D(Basis(Vector3.BACK, -0.20) * Basis(Vector3.RIGHT, 0.012), Vector3(0, lo - SUNK + 0.05, 0))
	var oak := look("ship", "wonder_ware", {"base": Color(0.27, 0.225, 0.175), "deep": Color(0.075, 0.058, 0.045), "high": Color(0.47, 0.43, 0.37), "spot": Color(0.19, 0.145, 0.105), "spots": 0.55, "grain": Vector3(26.0, 26.0, 1.7), "grain_amount": 0.8, "gloss": 0.10})
	sculpt("ship", oak, Transform3D(), _ship, 900.0)
	solid("ship", _ship.transform)
	_bank()
	await breathe()
	# The mast went over the side and took the yard with it.
	var lies := Transform3D(Basis(Vector3.UP, 1.16), Vector3(-3.9, 0, 0.4))
	var far := lies * Vector3(0, 0, -9.0)
	lies.origin.y = g(lies.origin.x, lies.origin.z) + 1.35
	far.y = g(far.x, far.z) + 0.16
	var down := asin(clampf((far.y - lies.origin.y) / 9.0, -0.5, 0.5))
	lies.basis = lies.basis * Basis(Vector3.RIGHT, down)
	sculpt("mast", oak, lies, null, 400.0)
	solid("mast", lies)
	_sail(lies)
	await breathe()
	# Her bell still hangs from a deck beam, inside, by the hole.
	var brass := look("bell", "wonder_ware", {"base": Color(0.22, 0.155, 0.065), "deep": Color(0.07, 0.085, 0.06), "high": Color(0.50, 0.38, 0.18), "spot": Color(0.15, 0.22, 0.17), "spots": 0.75, "grain": Vector3.ONE * 30.0, "grain_amount": 0.35, "gloss": 0.55, "metal": 0.4})
	_bell = Node3D.new()
	_ship.add_child(_bell)
	_bell.position = Vector3(1.25, 3.4, 2.6)
	_bell.basis = _ship.basis.inverse()                  # it hangs straight, whatever she does
	sculpt("bell", brass, Transform3D(Basis.from_scale(Vector3.ONE * 1.25), Vector3(0, -0.62, 0)), _bell, 60.0)
	tm.tube([Vector3(0, 0.12, 0), Vector3(0.01, -0.02, 0), Vector3(0, -0.20, 0)], [0.014, 0.012, 0.014], "rope", 6)
	commit("Lanyard", _bell, 40.0)
	var at := _ship.transform * (_bell.position + Vector3(0, -0.6, 0))
	use_spot(at, 2.3, func() -> String: return "Ring the bell" if _sea < 0.0 else "", _ring)
	# The lantern at her prow.
	var iron := look("ship_iron", "wonder_ware", {"base": Color(0.13, 0.12, 0.115), "deep": Color(0.04, 0.03, 0.03), "high": Color(0.30, 0.27, 0.23), "spot": Color(0.22, 0.11, 0.06), "spots": 0.6, "grain": Vector3.ONE * 40.0, "gloss": 0.35, "metal": 0.3})
	var prow := Node3D.new()
	_ship.add_child(prow)
	prow.position = Vector3(0, 5.72, -11.35)
	prow.basis = _ship.basis.inverse()
	sculpt("lantern", iron, Transform3D(Basis.from_scale(Vector3.ONE * 1.7), Vector3(0, -0.1, 0)), prow, 160.0)
	_flame = _candle_flame(prow, Vector3(0, 0.12, 0), 1.7)
	_light = lamp(Vector3(0, 0.15, 0), Color(1.0, 0.62, 0.30), 0.0, 13.0, prow)
	_light.distance_fade_begin = 260.0
	await breathe()
	chest(Vector3(0.2, g(0.2, 6.9) + 0.02, 6.9), 3, PI)          # aft, in the dark under the deck
	await boulders([[6.6, -5.0, 0.8], [7.4, -4.1, 0.4], [-6.0, 9.6, 1.0], [5.2, 10.8, 0.55]])


## Earth the wind has laid against her, bow and stern and along her sides, up to her planks and not at the hole.
func _bank() -> void:
	const STEP := 0.5
	const WIDE := 15
	const LONG := 35
	var n := FastNoiseLite.new()
	n.seed = 31
	n.frequency = 0.22
	var back := _ship.transform.affine_inverse()
	var up := func(x: float, z: float) -> float:
		var land := g(x, z)
		# her keel over the land here, and how far out from it this is (lines() in tools/sculpt/wayside.py)
		var a := minf(absf(z) / 12.5, 1.0)
		var keel: float = (_ship.transform * Vector3(0, 2.6 * pow(a, 4.5) + 0.25 * a, z)).y - land
		var at := back * Vector3(x, land + 0.3, z)
		var beam := 3.5 * pow(1.0 - pow(a, 2.3 if z < 0.0 else 3.4), 0.75)
		var ends := smoothstep(5.5, 10.0, absf(z))
		var high := clampf(keel + 0.35, 0.0, 0.95) * ends + 0.42 * (1.0 - ends)
		var off := maxf(absf(at.x) - lerpf(minf(beam, 2.3), beam * 0.5, ends), 0.0)
		off = Vector2(off, maxf(absf(z) - 11.6, 0.0)).length()
		var out := high * (1.0 - smoothstep(0.0, 1.7 + high * 1.9, off + n.get_noise_2d(x * 2.0, z * 2.0) * 0.7))
		# never through her planks into the hold
		if absf(at.x) < beam and absf(z) < 11.0:
			var s := pow(absf(at.x) / beam, 2.17)
			var rail := 4.0 + 2.1 * pow(a, 2.2)
			var plank := (_ship.transform * Vector3(at.x, lerpf(2.6 * pow(a, 4.5) + 0.25 * a, rail, s), z)).y - land
			out = minf(out, plank + 0.06)
		out *= 1.0 - smoothstep(3.4, 2.4, absf(z + 0.6)) * smoothstep(0.2, 1.0, at.x)
		return land + out + n.get_noise_2d(x * 5.0, z * 5.0) * 0.05 * minf(out * 3.0, 1.0) - 0.07
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var side := WIDE * 2 + 1
	for j in range(-LONG, LONG + 1):
		for i in range(-WIDE, WIDE + 1):
			var x := i * STEP
			var z := j * STEP
			v.append(Vector3(x, up.call(x, z), z))
			nrm.append(Vector3(up.call(x - 0.3, z) - up.call(x + 0.3, z), 0.6, up.call(x, z - 0.3) - up.call(x, z + 0.3)).normalized())
			var w := to_global(Vector3(x, 0, z))
			c.append((gen.sample(w.x, w.z)[2] as Color).srgb_to_linear() if gen.has_method("sample") else Color(0.2, 0.2, 0.2))
	var faces := PackedVector3Array()
	for j in LONG * 2:
		for i in WIDE * 2:
			var a := j * side + i
			for t: Array in [[a, a + 1, a + side], [a + 1, a + side + 1, a + side]]:
				if t.all(func(q: int) -> bool: return v[q].y < g(v[q].x, v[q].z) - 0.02):
					continue
				for q: int in t:
					idx.append(q)
					faces.append(v[q])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nrm
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var mi := MeshInstance3D.new()
	mi.name = "Bank"
	mi.mesh = ArrayMesh.new()
	(mi.mesh as ArrayMesh).add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.material_override = load("res://art/materials/terrain_beyond.tres")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 900.0
	add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	body_of(shape, Transform3D(), self)


## What is left of the sail, thrown over the yard and half buried.
func _sail(lies: Transform3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 26
	const M := 18
	var n := FastNoiseLite.new()
	n.seed = 9
	n.frequency = 0.55
	var pts: Array = []
	for j in M + 1:
		for i in N + 1:
			var u := lerpf(-3.4, 2.7, float(i) / N)
			var v := float(j) / M
			var out := v * 4.6 + n.get_noise_2d(u * 1.5, v * 9.0) * 0.35
			var p := lies * Vector3(u + n.get_noise_2d(v * 6.0, u) * 0.3, 0.30, -7.65 + 0.06 * u + (out if out < 0.4 else out))
			var land := g(p.x, p.z) + 0.05 + absf(n.get_noise_2d(p.x * 2.2, p.z * 2.2)) * 0.34 * (1.0 - v * 0.5)
			p.y = maxf(lerpf(p.y, land, smoothstep(0.04, 0.30, v)), land)
			pts.append(p)
			st.set_uv(Vector2(float(i) / N, v))
			st.add_vertex(p)
	for j in M:
		for i in N:
			var a := j * (N + 1) + i
			for q: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = look("sail", "wonder_cloth", {"tone": Color(0.43, 0.385, 0.30), "stripe": Color(0.25, 0.085, 0.06)})
	mi.visibility_range_end = 260.0
	add_child(mi)


func _ring() -> void:
	_swing = 1.0
	_sea = 0.0
	sound("ship_bell", _ship.transform * _bell.position, 2.0, 1.0, 180.0)


func tick(delta: float, d: float) -> void:
	_swing = move_toward(_swing, 0.0, delta * 0.11)
	_bell.basis = _ship.basis.inverse() * Basis(Vector3.RIGHT, sin(Time.get_ticks_msec() * 0.0052) * 0.5 * _swing)
	if _sea >= 0.0:
		var was := _sea
		_sea += delta
		if was < 3.4 and _sea >= 3.4:
			sound("ship_sea", Vector3(0, 1.5, 0), 0.0, 1.0, 90.0)
		if _sea > 4.0 and _sea < 21.0:             # and she rides it
			var k := smoothstep(4.0, 8.0, _sea) * (1.0 - smoothstep(16.0, 21.0, _sea))
			_ship.rotation.z = -0.20 + sin(_sea * 1.1) * 0.012 * k
			_ship.position.x = sin(_sea * 1.1) * 0.03 * k
		if was < 22.0 and _sea >= 22.0:
			sound("ship_bell", Vector3(140, 20, 210), 4.0, 0.84, 700.0)       # far off, another
			if not keepsake(&"wonder_shell"):
				say("Far inland, another bell answers.", 5.0)
		if _sea > 30.0:
			_sea = -1.0
	_creak -= delta
	if _creak < 0.0:
		_creak = rng.randf_range(10.0, 22.0)
		sound("ship_creak", Vector3(0, 2.0, rng.randf_range(-6.0, 6.0)), -9.0, rng.randf_range(0.8, 1.1), 45.0)
	# Lit while you are far away. Never while you are near.
	var goal := 1.0 if night() > 0.45 and d > 46.0 else 0.0
	_lit = move_toward(_lit, goal, delta * (0.5 if goal > 0.0 else 1.6))
	_light.light_energy = _lit * (2.1 + 0.25 * sin(Time.get_ticks_msec() * 0.011))
	_flame.visible = _lit > 0.05


func rest() -> void:
	_sea = -1.0
