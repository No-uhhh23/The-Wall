class_name WallwoodTrails
extends RefCounted
## The forest trails from the ring road to the shaft gates: curvy, organic,
## a little whimsical. Called from OutpostBuilder.
##
## make_path() lays out one trail as a smooth curve (centripetal Catmull-Rom
## through wandering control points, straightening out at both ends) and,
## on some trails, a little fork that splits around a mossy boulder, an old
## stump or a tiny shrine and joins again.
##
## build() turns the curves into soft-edged ribbons of worn earth (shader:
## scenes/outpost/materials/wallwood_trail.gdshader) that widen into the
## gate forecourt, and dresses them: fairy rings of mushrooms, little
## waystones with glowing glyphs, fireflies drifting over the path.

const SHADER := preload("res://scenes/outpost/materials/wallwood_trail.gdshader")
const SAMPLE_STEP := 0.8
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

## One trail. Returns {main: PackedVector2Array (dense, ring road to the
## Wall), forks: Array of PackedVector2Array, islands: Array of Vector2}.
static func make_path(x0: float, start_z: float, forest_z: float, wall_z: float, rng: RandomNumberGenerator) -> Dictionary:
	var ctrl: Array[Vector2] = []
	ctrl.append(Vector2(x0, start_z + 2.0))
	ctrl.append(Vector2(x0, start_z))
	ctrl.append(Vector2(x0 + rng.randf_range(-1.5, 1.5), forest_z - 3.0))
	var z := forest_z - 3.0 - rng.randf_range(9.0, 13.0)
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	var end_z := wall_z + 18.0
	while z > end_z:
		var amp := rng.randf_range(4.5, 9.5)
		ctrl.append(Vector2(x0 + side * amp, z))
		side = -side
		# now and then the trail doubles back on itself a little: two bends
		# the same way, a lazy S instead of a zigzag
		if rng.randf() < 0.25:
			side = -side
		z -= rng.randf_range(10.0, 15.0)
	ctrl.append(Vector2(x0 + rng.randf_range(-1.5, 1.5), wall_z + 11.0))
	ctrl.append(Vector2(x0, wall_z + 5.0))
	ctrl.append(Vector2(x0, wall_z + 1.0))
	ctrl.append(Vector2(x0, wall_z - 2.0))
	var main := _catmull(ctrl, SAMPLE_STEP)
	var forks: Array = []
	var islands: Array = []
	# A fork around something charming, on about half the trails.
	if rng.randf() < 0.55 and main.size() > 60:
		var i0 := int(main.size() * rng.randf_range(0.3, 0.55))
		var span := int(rng.randf_range(14.0, 20.0) / SAMPLE_STEP)
		var i1 := mini(i0 + span, main.size() - 30)
		if i1 > i0 + 8:
			var side2 := -1.0 if rng.randf() < 0.5 else 1.0
			var fork := PackedVector2Array()
			var mid := (main[i0] + main[i1]) * 0.5
			for i in range(i0, i1 + 1):
				var t := float(i - i0) / float(i1 - i0)
				var a := main[maxi(i - 1, 0)]
				var b := main[mini(i + 1, main.size() - 1)]
				var d := (b - a).normalized()
				var nrm := Vector2(-d.y, d.x)
				fork.append(main[i] + nrm * side2 * sin(t * PI) * 6.5)
			forks.append(fork)
			var j := (i0 + i1) / 2
			var a2 := main[j - 1]
			var b2 := main[j + 1]
			var d2 := (b2 - a2).normalized()
			islands.append(main[j] + Vector2(-d2.y, d2.x) * side2 * 3.25)
	return {"main": main, "forks": forks, "islands": islands}


## Every `every` metres of a dense path: a coarser copy for clearance tests.
static func coarse(path: PackedVector2Array, every: float = 3.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var acc := every
	for i in path.size():
		if i > 0:
			acc += path[i].distance_to(path[i - 1])
		if acc >= every or i == path.size() - 1:
			out.append(path[i])
			acc = 0.0
	return out


static func _catmull(ctrl: Array[Vector2], step: float) -> PackedVector2Array:
	# Centripetal Catmull-Rom through ctrl[1..n-2], resampled every `step` m.
	var raw := PackedVector2Array()
	for i in range(1, ctrl.size() - 2):
		var p0 := ctrl[i - 1]
		var p1 := ctrl[i]
		var p2 := ctrl[i + 1]
		var p3 := ctrl[i + 2]
		var t0 := 0.0
		var t1 := t0 + pow(p0.distance_to(p1), 0.5)
		var t2 := t1 + pow(p1.distance_to(p2), 0.5)
		var t3 := t2 + pow(p2.distance_to(p3), 0.5)
		var n := maxi(8, int(p1.distance_to(p2) / 0.25))
		for k in n:
			var t := lerpf(t1, t2, float(k) / n)
			var a1 := p0 * ((t1 - t) / (t1 - t0)) + p1 * ((t - t0) / (t1 - t0))
			var a2 := p1 * ((t2 - t) / (t2 - t1)) + p2 * ((t - t1) / (t2 - t1))
			var a3 := p2 * ((t3 - t) / (t3 - t2)) + p3 * ((t - t2) / (t3 - t2))
			var b1 := a1 * ((t2 - t) / (t2 - t0)) + a2 * ((t - t0) / (t2 - t0))
			var b2 := a2 * ((t3 - t) / (t3 - t1)) + a3 * ((t - t1) / (t3 - t1))
			raw.append(b1 * ((t2 - t) / (t2 - t1)) + b2 * ((t - t1) / (t2 - t1)))
	raw.append(ctrl[ctrl.size() - 2])
	# resample evenly
	var out := PackedVector2Array([raw[0]])
	var acc := 0.0
	for i in range(1, raw.size()):
		acc += raw[i].distance_to(raw[i - 1])
		if acc >= step:
			out.append(raw[i])
			acc = 0.0
	if out[out.size() - 1] != raw[raw.size() - 1]:
		out.append(raw[raw.size() - 1])
	return out


# ---------------------------------------------------------------- building

var _rng := RandomNumberGenerator.new()
var _mat: ShaderMaterial
var _root: Node3D
var forest_z := -196.0
var wall_z := -300.0
const COURT := 8.4     # ShaftGate._forecourt reaches this far from the Wall


func build(parent: Node3D, trails: Array, seed_value: int) -> Node3D:
	_rng.seed = seed_value * 31 + 5
	_root = Node3D.new()
	_root.name = "Trails"
	parent.add_child(_root)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var deco := TownMesh.new()
	for ti in trails.size():
		var tr: Dictionary = trails[ti]
		var main: PackedVector2Array = tr.main
		var phase := float(ti) * 7.3
		_ribbon(st, main, phase, true)
		await Pace.rest("wallwood trail: ribbon")
		_stepping_stones(main, ti)
		await Pace.rest("wallwood trail: stones")
		for f in tr.forks:
			_ribbon(st, f, phase + 3.0, false)
		for isl in tr.islands:
			_island(deco, isl, ti)
			await Pace.rest("wallwood trail: island")
		await _dress(deco, main, ti)
		await Pace.rest("wallwood trail")
	await Pace.on_worker(func() -> void: st.generate_tangents(), "wallwood trail: tangents")
	var mi := MeshInstance3D.new()
	mi.name = "TrailRibbons"
	mi.mesh = st.commit()
	await Pace.rest("wallwood trail: ribbon")
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(mi)
	deco.commit(_root, "TrailDetails")
	return _root


## Flat old stones sunk in the middle of the trail, in stretches, each one a
## real stone (shared meshes, MultiMesh per trail).
func _stepping_stones(path: PackedVector2Array, ti: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + ti
	var lots: Array[Array] = [[], [], []]
	var s := 0.0
	var next := 0.0
	for i in range(1, path.size()):
		s += path[i].distance_to(path[i - 1])
		if s < next:
			continue
		next = s + rng.randf_range(0.95, 1.25)
		if sin(s * 0.075 + ti * 1.9) < 0.15 or rng.randf() < 0.12 or path[i].y < wall_z + COURT + 0.8 or path[i].y > forest_z + 2.0:
			continue
		var d := (path[i] - path[i - 1]).normalized()
		var p := path[i] + Vector2(-d.y, d.x) * rng.randf_range(-0.32, 0.32)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(rng.randf_range(0.8, 1.2), 1.0, rng.randf_range(0.8, 1.2)))
		lots[rng.randi() % 3].append(Transform3D(b, Vector3(p.x, -0.03 + rng.randf_range(-0.012, 0.012), p.y)))
		if rng.randf() < 0.55:    # a smaller one knocked in beside it
			var q := p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.6, 0.72)
			lots[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.5, 1.0, 0.45)), Vector3(q.x, -0.05, q.y)))
	for k in 3:
		if lots[k].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _stone_mesh(k)
		mm.instance_count = lots[k].size()
		for i in lots[k].size():
			mm.set_instance_transform(i, lots[k][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Steps%02d_%d" % [ti, k]
		mi.multimesh = mm
		mi.material_override = _stone_material()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_root.add_child(mi)


static var _stones := {}


static func _stone_material() -> ShaderMaterial:
	if not _stones.has("mat"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/court_stones.gdshader")
		m.set_shader_parameter("stone", Color(0.47, 0.43, 0.37))
		m.set_shader_parameter("joint", Color(0.16, 0.12, 0.08))
		m.set_shader_parameter("moss", 1.0)
		_stones["mat"] = m
	return _stones["mat"]


## One worn slab: an uneven outline, a rounded rim and a slightly dished top.
static func _stone_mesh(k: int) -> ArrayMesh:
	if _stones.has(k):
		return _stones[k]
	var rng := RandomNumberGenerator.new()
	rng.seed = 41 + k
	var n := 13
	var out := PackedFloat32Array()
	for i in n:
		out.append(0.42 + 0.07 * sin(i * TAU / n * 2.0 + k * 2.0) + rng.randf_range(-0.035, 0.035))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [share of the radius, height, up-ness of the normal, height mark]
	var rows := [[1.0, -0.12, 0.05, 0.0], [0.985, -0.03, 0.4, 0.5], [0.93, -0.006, 0.75, 0.75], [0.72, 0.008, 0.93, 0.92]]
	for row: Array in rows:
		for i in n:
			var a := TAU * i / n
			var o := Vector3(cos(a), 0, sin(a))
			st.set_normal((o * (1.0 - float(row[2])) + Vector3.UP * float(row[2])).normalized())
			st.set_uv(Vector2(row[3], 0.4))
			st.set_uv2(Vector2.ZERO)
			st.add_vertex(o * out[i] * float(row[0]) + Vector3(0, row[1], 0))
	st.set_normal(Vector3.UP)
	st.set_uv(Vector2(1.0, 0.4))
	st.set_uv2(Vector2.ZERO)
	st.add_vertex(Vector3(0, 0.014, 0))
	for j in rows.size():
		for i in n:
			var a := j * n + i
			var b := j * n + (i + 1) % n
			if j == rows.size() - 1:
				for v in [a, b, rows.size() * n]:
					st.add_index(v)
			else:
				for v in [a, b, a + n, b, b + n, a + n]:
					st.add_index(v)
	_stones[k] = st.commit()
	return _stones[k]


func _width_at(s: float, phase: float, d_end: float, d_start: float) -> float:
	var w := 2.7 + 0.55 * sin(s * 0.11 + phase) + 0.35 * sin(s * 0.37 + phase * 2.1)
	# flare into the ring road and into the gate forecourt
	w += smoothstep(14.0, 0.0, d_end) * 3.2
	w += smoothstep(6.0, 0.0, d_start) * 1.4
	return w


## Soft-edged ribbon: five verts across, alpha 0 at the edges (in COLOR.a),
## UV = (across in m, along in m). Edges wobble so the trail edge is organic.
func _ribbon(st: SurfaceTool, path: PackedVector2Array, phase: float, is_main: bool) -> void:
	var n := path.size()
	if n < 2:
		return
	var total := 0.0
	var dists := PackedFloat32Array([0.0])
	for i in range(1, n):
		total += path[i].distance_to(path[i - 1])
		dists.append(total)
	var across := [-1.0, -0.55, 0.0, 0.55, 1.0]
	var alpha := [0.0, 1.0, 1.0, 1.0, 0.0]
	var rows: Array = []
	for i in n:
		var a := path[maxi(i - 1, 0)]
		var b := path[mini(i + 1, n - 1)]
		var d := (b - a).normalized()
		var nrm := Vector2(-d.y, d.x)
		var s := dists[i]
		var w := _width_at(s, phase, total - s if is_main else 99.0, s if is_main else 99.0) * (1.0 if is_main else 0.75)
		if not is_main:
			# forks taper in where they leave and rejoin the main trail
			w *= 0.55 + 0.45 * sin(PI * s / total)
		var row := []
		for k in 5:
			var off: float = across[k]
			var wob := 0.0
			if k == 0 or k == 4:
				wob = (sin(s * 0.9 + phase + off * 3.0) * 0.35 + sin(s * 2.3 + phase * 1.7 + off) * 0.18) * 0.9
			var p := path[i]
			if k == 0 or k == 4:
				p += nrm * off * (w * 0.5 + 0.55 + wob)
			elif off != 0.0:
				p += nrm * signf(off) * w * 0.42
			var y := 0.04 + (0.004 if not is_main else 0.0)
			row.append([Vector3(p.x, y, p.y), Vector2((p - path[i]).dot(nrm), s), alpha[k]])
		rows.append(row)
	for i in n - 1:
		# the gate court has its own stones: the trail ends at their rim
		if path[i].y < wall_z + COURT and path[i + 1].y < wall_z + COURT:
			continue
		var r0: Array = rows[i]
		var r1: Array = rows[i + 1]
		for k in 4:
			_v(st, r0[k])
			_v(st, r1[k])
			_v(st, r1[k + 1])
			_v(st, r0[k])
			_v(st, r1[k + 1])
			_v(st, r0[k + 1])


func _v(st: SurfaceTool, v: Array) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(v[1])
	st.set_color(Color(1, 1, 1, v[2]))
	st.add_vertex(v[0])


func _depth(z: float) -> float:
	return clampf((forest_z - z) / (forest_z - wall_z), 0.0, 1.0)


## Something to walk around where a trail forks.
func _island(tm: TownMesh, c: Vector2, ti: int) -> void:
	var kind := ti % 3
	var p := Vector3(c.x, 0, c.y)
	match kind:
		0:
			# a great mossy boulder with a spiral carved in it
			TownProps.boulder(tm, p + Vector3(0, 0.7, 0), Vector3(1.8, 1.6, 1.5), ti * 31 + 5)
			TownProps.boulder(tm, p + Vector3(1.7, 0.15, 0.7), Vector3(0.75, 0.5, 0.6), ti * 31 + 6)
			TownProps.boulder(tm, p + Vector3(-1.3, 0.1, 1.0), Vector3(0.5, 0.36, 0.45), ti * 31 + 7)
			tm.add_shape(_cyl(1.5, 2.4), Transform3D(Basis(), p + Vector3(0, 1.2, 0)))
		1:
			# an old hollow stump crowned with glowing mushrooms
			tm.lathe(p, [Vector2(1.25, 0), Vector2(1.0, 0.4), Vector2(0.9, 1.4), Vector2(0.95, 1.6), Vector2(0.7, 1.5), Vector2(0.6, 0.6)], 10, "bark")
			for k in 7:
				var a := TAU * k / 7.0 + ti
				var q := p + Vector3(cos(a) * 0.85, 1.45 + sin(a * 3.0) * 0.08, sin(a) * 0.85)
				TownProps.mushroom(tm, q, 0.2 + 0.12 * absf(sin(a * 2.3)), _rng, true)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				tm.tube([p + Vector3(cos(a) * 0.9, 0.3, sin(a) * 0.9), p + Vector3(cos(a) * 1.7, 0.05, sin(a) * 1.7)], [0.25, 0.08], "bark", 6)
			tm.add_shape(_cyl(1.2, 1.6), Transform3D(Basis(), p + Vector3(0, 0.8, 0)))
		2:
			# a tiny shrine: stacked stones, a little roof, a candle that never goes out
			tm.box(p + Vector3(0, 0.3, 0), Vector3(1.2, 0.6, 0.9), "stone_dark")
			tm.box(p + Vector3(0, 0.9, 0), Vector3(0.9, 0.6, 0.7), "stone")
			tm.gable_roof(p + Vector3(0, 0, 0), 1.3, 1.0, 1.2, 0.8, "shingle_moss", 0.15, 0.05, 0.1, 0.08, "", false)
			tm.cyl(p + Vector3(0, 0.62, 0.46), 0.05, 0.16, "candle", 6)
			var l := OmniLight3D.new()
			l.position = p + Vector3(0, 0.95, 0.7)
			l.light_color = Color(1.0, 0.75, 0.45)
			l.light_energy = 1.0
			l.omni_range = 5.0
			_root.add_child(l)
			for k in 6:
				var a := TAU * k / 6.0
				TownProps.boulder(tm, p + Vector3(cos(a) * 1.4, 0.05, sin(a) * 1.1), Vector3(0.22, 0.15, 0.18), ti * 17 + k)


func _cyl(r: float, h: float) -> CylinderShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = h
	return c


## Fairy rings, waystones and fireflies along one trail.
func _dress(tm: TownMesh, path: PackedVector2Array, ti: int) -> void:
	var n := path.size()
	var dist := 0.0
	var next_ring := _rng.randf_range(15.0, 30.0)
	var next_stone := _rng.randf_range(25.0, 40.0)
	var side := 1.0
	for i in range(1, n - 1):
		dist += path[i].distance_to(path[i - 1])
		var p := path[i]
		if p.y > forest_z - 4.0 or p.y < wall_z + 22.0:
			continue
		var d := (path[i + 1] - path[i - 1]).normalized()
		var nrm := Vector2(-d.y, d.x)
		var t := _depth(p.y)
		if dist >= next_ring:
			next_ring = dist + _rng.randf_range(35.0, 60.0)
			side = -side
			# fairy ring of mushrooms, just off the trail
			var c := p + nrm * side * 2.9
			var count := _rng.randi_range(7, 11)
			var rr := _rng.randf_range(0.7, 1.0)
			var glow := _rng.randf() < lerpf(0.3, 0.9, t)
			for k in count:
				var a := TAU * k / count + _rng.randf_range(-0.15, 0.15)
				var q := Vector3(c.x + cos(a) * rr, 0, c.y + sin(a) * rr)
				var h := _rng.randf_range(0.1, 0.22)
				TownProps.mushroom(tm, q, h, _rng, glow)
				await Pace.rest("wallwood trail: mushrooms")
		if dist >= next_stone:
			next_stone = dist + _rng.randf_range(40.0, 70.0)
			# a little waystone, leaning, with a glyph that still glows
			var q := p - nrm * side * 2.6
			tm.push_at(Vector3(q.x, 0, q.y), rad_to_deg(atan2(nrm.x, nrm.y)), Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-10, 10)))
			TownProps.boulder(tm, Vector3(0, 0.45, 0), Vector3(0.42, 1.0, 0.26), _rng.randi())
			TownProps.boulder(tm, Vector3(0.36, 0.02, 0.16), Vector3(0.24, 0.17, 0.2), _rng.randi())
			# the glyph: a bent stroke with two arms, cut in and still alight
			var f := 0.262
			tm.tube([Vector3(0.0, 0.42, f), Vector3(0.015, 0.6, f), Vector3(-0.01, 0.82, f - 0.02)], [0.008, 0.013, 0.006], "rune", 5)
			tm.tube([Vector3(0.01, 0.66, f), Vector3(0.09, 0.73, f - 0.01), Vector3(0.08, 0.80, f - 0.03)], [0.011, 0.009, 0.005], "rune", 5)
			tm.tube([Vector3(0.01, 0.54, f), Vector3(-0.08, 0.60, f - 0.01), Vector3(-0.1, 0.68, f - 0.03)], [0.011, 0.009, 0.005], "rune", 5)
			tm.pop()
			await Pace.rest("wallwood trail: waystone")
	# Fireflies drifting over the deeper part of the trail.
	var mid := path[int(n * 0.55)]
	var ff := GPUParticles3D.new()
	ff.name = "Fireflies%02d" % ti
	ff.amount = 36
	ff.lifetime = 7.0
	ff.preprocess = 7.0
	ff.position = Vector3(mid.x, 1.4, mid.y)
	ff.visibility_aabb = AABB(Vector3(-14, -2, -45), Vector3(28, 6, 90))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7.0, 1.0, 38.0)
	pm.gravity = Vector3.ZERO
	pm.initial_velocity_min = 0.05
	pm.initial_velocity_max = 0.3
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.6
	pm.turbulence_noise_scale = 3.0
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(0.5, 0.3))
	curve.add_point(Vector2(0.7, 1))
	curve.add_point(Vector2(1, 0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	ff.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.92, 0.5)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.85, 0.4)
	m.emission_energy_multiplier = 4.0
	q.material = m
	ff.draw_pass_1 = q
	ff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(ff)
