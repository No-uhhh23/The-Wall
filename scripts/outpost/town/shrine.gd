extends RefCounted
## The Shrine of Accord: a wide basin of cut and bevelled blocks, a carved
## column with a fluted bowl that spills into it, druses of crystal growing
## from boulders in the water, and the great crystal turning above, ringed by
## two wheels of rune stones.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Masonry := preload("res://scripts/outpost/town/masonry.gd")
const CRYSTAL := preload("res://art/shaders/crystal.gdshader")
const SPILL := preload("res://art/shaders/spill.gdshader")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const WATER_Y := 0.62
const BOWL_Y := 3.02


static func build(parent: Node3D, tm: TownMesh, fc: Vector3, anim: TownAnim) -> void:
	var root := Node3D.new()
	root.name = "ShrineOfAccord"
	root.position = fc
	parent.add_child(root)
	var stone := _stone(0.35, WATER_Y)
	var gem := _quartz(0.32)

	var m := Masonry.new(11)
	# footing, two courses with broken joints, and a broad worn coping
	m.ring(-0.35, 0.13, 5.5, 6.72, 34, 0.016, 0.2, 0.035)
	await Pace.rest("shrine: ring")
	m.ring(0.11, 0.40, 5.62, 6.36, 40, 0.014, 0.0, 0.028)
	await Pace.rest("shrine: ring")
	m.ring(0.39, 0.68, 5.64, 6.32, 40, 0.014, 0.5, 0.028)
	await Pace.rest("shrine: ring")
	m.ring(0.67, 0.87, 5.46, 6.50, 30, 0.014, 0.1, 0.05)
	await Pace.rest("shrine: ring")
	await Pace.rest("shrine: rings")
	# the basin floor
	for k in 6:
		var r0 := 1.35 + k * 0.72
		m.ring(0.05, 0.28 + m.rng.randf_range(-0.01, 0.01), r0, r0 + 0.70, int(TAU * (r0 + 0.4) / 0.85), 0.02, k * 0.37, 0.03, 0.0, 0.012)
		await Pace.rest("shrine: ring")
	m.commit(root, "Basin", stone)
	await Pace.rest("shrine: basin")

	await Pace.rest("shrine: basin")
	m = Masonry.new(12)
	# column: plinth, three tapering courses, a collar, then the bowl
	m.ring(0.2, 0.74, 0.35, 1.42, 9, 0.014, 0.0, 0.05)
	await Pace.rest("shrine: ring")
	m.ring(0.73, 0.98, 0.3, 1.14, 8, 0.012, 0.5, 0.06)
	await Pace.rest("shrine: ring")
	m.ring(0.97, 1.40, 0.2, 0.86, 6, 0.012, 0.0, 0.025, 0.06)
	await Pace.rest("shrine: ring")
	m.ring(1.39, 1.80, 0.2, 0.79, 6, 0.012, 0.5, 0.025, 0.06)
	await Pace.rest("shrine: ring")
	m.ring(1.79, 2.18, 0.2, 0.72, 6, 0.012, 0.1, 0.025, 0.05)
	await Pace.rest("shrine: ring")
	m.turned([[0.6, 2.14, 0.0], [0.82, 2.18, 0.0], [0.88, 2.24, 0.0], [0.82, 2.30, 0.0], [0.62, 2.33, 0.0]], 48, 0)
	var bowl := [[0.5, 2.32, 0.0], [0.72, 2.36, 0.10], [0.98, 2.46, 0.14], [1.22, 2.60, 0.15], [1.42, 2.78, 0.13], [1.53, 2.92, 0.06],
		[1.58, 2.95, 0.0], [1.68, 2.99, 0.0], [1.70, 3.06, 0.0], [1.64, 3.12, 0.0], [1.52, 3.12, 0.0], [1.46, 3.05, 0.0], [1.30, 2.86, 0.0], [0.0, 2.78, 0.0]]
	m.turned(bowl, 112, 28)
	m.commit(root, "Column", _stone(0.22, WATER_Y))
	await Pace.rest("shrine: column")

	# druses on boulders
	var rocks := Masonry.new(13)
	var gems := Masonry.new(14)
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var at := Vector3(cos(a) * 3.65, 0.3, sin(a) * 3.65)
		rocks.rock(at + Vector3(0, 0.12, 0), Vector3(0.78, 0.46, 0.66))
		rocks.rock(at + Vector3(0.62, 0.02, 0.3).rotated(Vector3.UP, a), Vector3(0.36, 0.26, 0.4))
		rocks.rock(at + Vector3(-0.45, 0.0, 0.55).rotated(Vector3.UP, a * 2.0), Vector3(0.3, 0.2, 0.26))
		gems.cluster(at + Vector3(0, 0.36, 0), [1.75, 1.3, 1.55, 1.15][i])
		gems.cluster(at + Vector3(0.6, 0.16, 0.3).rotated(Vector3.UP, a), 0.6)
		TownFx.light(root, at + Vector3(0, 1.1, 0), Color(0.72, 0.84, 0.86), 0.35, 4.0)
		await Pace.rest("shrine: druse")
	rocks.commit(root, "Boulders", _stone(0.45, WATER_Y, Color(0.43, 0.41, 0.365), Color(0.36, 0.35, 0.315)))
	gems.commit(root, "Druses", gem)
	await Pace.rest("shrine: druses")

	# water in the basin and the bowl, and eight falls between them
	var water := TownMesh.new()
	water.cyl(Vector3(0, WATER_Y - 0.02, 0), 5.7, 0.02, "water", 48)
	water.cyl(Vector3(0, BOWL_Y - 0.02, 0), 1.46, 0.02, "water", 32)
	water.commit(root, "Water", false)
	_falls(root)
	await Pace.rest("shrine: falls")

	# you can stand on the coping and wade in
	var ring := PackedVector3Array()
	var prof := [Vector2(6.75, -0.4), Vector2(6.72, 0.12), Vector2(6.46, 0.13), Vector2(6.46, 0.87), Vector2(5.5, 0.87), Vector2(5.5, 0.28), Vector2(0, 0.28)]
	for k in prof.size() - 1:
		for i in 32:
			var a0 := TAU * i / 32.0
			var a1 := TAU * (i + 1) / 32.0
			var q := []
			for pr: Vector2 in [prof[k], prof[k + 1]]:
				for a: float in [a0, a1]:
					q.append(fc + Vector3(cos(a) * pr.x, pr.y, sin(a) * pr.x))
			ring.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(ring)
	tm.add_shape(shape, Transform3D.IDENTITY)
	for c: Array in [[1.4, 0.0, 0.75], [0.9, 0.75, 2.3], [1.65, 2.3, 3.1]]:
		var s := CylinderShape3D.new()
		s.radius = c[0]
		s.height = c[2] - c[1]
		tm.add_shape(s, Transform3D(Basis(), fc + Vector3(0, (c[1] + c[2]) * 0.5, 0)))

	# the great crystal and its splinters
	var heart := Node3D.new()
	heart.name = "ShrineCrystal"
	heart.position = fc + Vector3(0, 6.2, 0)
	parent.add_child(heart)
	var g := Masonry.new(21)
	g.crystal(Transform3D(Basis(), Vector3(0, -1.75, 0)), 0.78, 3.6, 7, true)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3
		var tilt := Basis(Vector3(sin(a), 0, -cos(a)), g.rng.randf_range(0.15, 0.4))
		var l := g.rng.randf_range(0.5, 1.0)
		g.crystal(Transform3D(tilt, Vector3(cos(a) * 1.2, g.rng.randf_range(-1.0, 0.5), sin(a) * 1.2)), l * 0.17, l, 6, true)
	g.commit(heart, "Gem", _quartz(0.5))
	anim.bob(heart, 0.35, 0.9, 0.0, 0.25)
	for k in 2:
		var wheel := Node3D.new()
		wheel.name = "RuneRing%d" % k
		wheel.position = fc + Vector3(0, 6.2, 0)
		wheel.rotation = Vector3(0.35 if k == 0 else -0.5, 0, 0.2 if k == 0 else -0.3)
		parent.add_child(wheel)
		_rune_stones(wheel, 2.1 + k * 0.7, 10 + k * 3, 31 + k)
		anim.spin(wheel, Vector3(0, 0.5 if k == 0 else -0.35, 0))
	TownFx.light(parent, fc + Vector3(0, 6.5, 0), Color(0.76, 0.86, 0.88), 1.5, 18.0)
	parent.add_child(TownFx.motes(fc + Vector3(0, 3, 0), 4.0, Color(0.86, 0.9, 0.82), 18))


## The Moonwell's cut basin and the seven weathered stones that stand round it.
static func moonwell(parent: Node3D, at: Vector3) -> void:
	var root := Node3D.new()
	root.name = "MoonwellStones"
	root.position = at
	parent.add_child(root)
	var m := Masonry.new(41)
	m.ring(-0.6, -0.08, 3.86, 4.42, 22)
	m.ring(-0.07, 0.3, 3.84, 4.46, 22, 0.018, 0.5)
	m.ring(0.31, 0.47, 3.74, 4.62, 17, 0.022, 0.2, 0.045, 0.0, 0.014)
	var cool := _stone(0.4, 0.22, Color(0.51, 0.49, 0.43), Color(0.42, 0.41, 0.37))
	m.commit(root, "Basin", cool)
	await Pace.rest("shrine: basin")
	var tm := TownMesh.new()
	StreetArt.standing_stones(tm, Vector3.ZERO, 6.2)
	await Pace.rest("moonwell: stones")
	tm.commit(root, "Standing")


## Rock crystal as it comes out of the mountain: smoke in the foot, clear at the
## tip, no more light in it than the day puts there.
static func _quartz(glow: float) -> ShaderMaterial:
	var m := crystal_material(glow)
	m.set_shader_parameter("deep", Color(0.17, 0.19, 0.19))
	m.set_shader_parameter("body", Color(0.47, 0.55, 0.55))
	m.set_shader_parameter("bright", Color(0.90, 0.92, 0.86))
	return m


static func crystal_material(glow := 0.9, faceted := true) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CRYSTAL
	mat.set_shader_parameter("glow", glow)
	mat.set_shader_parameter("faceted", faceted)
	return mat


static func _stone(moss: float, wet: float, a := Color(0.60, 0.565, 0.485), b := Color(0.50, 0.475, 0.415)) -> ShaderMaterial:
	var mat := Masonry.stone()
	mat.set_shader_parameter("moss", moss)
	mat.set_shader_parameter("wet_y", wet)
	mat.set_shader_parameter("stone_a", a)
	mat.set_shader_parameter("stone_b", b)
	return mat


## Water slipping over the bowl's rim.
static func _falls(root: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in 8:
		var a := TAU * (f + 0.5) / 8.0
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		var pts := []
		for i in 13:
			var t := i / 12.0
			# over the lip, then free fall
			var p := out * (1.42 + 0.30 * minf(t * 5.0, 1.0) + 0.42 * t) + Vector3(0, lerpf(3.14, WATER_Y, t * t * 0.92 + t * 0.08), 0)
			var w := lerpf(0.21, 0.13, t)
			pts.append([p - side * w, p + side * w, t])
		for i in 12:
			var p0: Array = pts[i]
			var p1: Array = pts[i + 1]
			for q: Array in [[p0[0], 0.0, p0[2]], [p0[1], 1.0, p0[2]], [p1[1], 1.0, p1[2]], [p0[0], 0.0, p0[2]], [p1[1], 1.0, p1[2]], [p1[0], 0.0, p1[2]]]:
				st.set_uv(Vector2(q[1], q[2]))
				st.set_uv2(Vector2(f, 0))
				st.set_normal(out)
				st.add_vertex(q[0])
	var mi := MeshInstance3D.new()
	mi.name = "Falls"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = SPILL
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	root.add_child(mi)


## A wheel of standing stones, each with a rune cut into it that burns.
static func _rune_stones(wheel: Node3D, radius: float, count: int, seed_value: int) -> void:
	var m := Masonry.new(seed_value)
	var cut := TownMesh.new()
	for k in count:
		var a := TAU * k / count
		var b := Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.BACK, m.rng.randf_range(-0.12, 0.12))
		var at := Transform3D(b, Vector3(cos(a), 0, sin(a)) * radius)
		var h := m.rng.randf_range(0.44, 0.58)
		m.block(at, Vector3(0.3, h, 0.12), 0.035, 0.014)
		# a stave and two or three twigs, as runes are
		var strokes := [[Vector2(0, -0.15), Vector2(0, 0.15)]]
		for t in m.rng.randi_range(2, 3):
			var y := m.rng.randf_range(-0.1, 0.13)
			var sx := -1.0 if m.rng.randf() < 0.4 else 1.0
			strokes.append([Vector2(0, y), Vector2(0.075 * sx, y + (0.07 if m.rng.randf() < 0.5 else -0.07))])
		for s: Array in strokes:
			var mid: Vector2 = (s[0] + s[1]) * 0.5
			var d: Vector2 = s[1] - s[0]
			for face: float in [-1.0, 1.0]:
				cut.push(at * Transform3D(Basis(Vector3.BACK, atan2(d.y, d.x)), Vector3(mid.x, mid.y, 0.062 * face)))
				cut.box(Vector3.ZERO, Vector3(d.length() + 0.016, 0.02, 0.012), "rune_old", Vector3.ZERO, false)
				cut.pop()
	m.commit(wheel, "Stones", _stone(0.0, -100.0, Color(0.50, 0.475, 0.42), Color(0.41, 0.40, 0.37)), false)
	cut.commit(wheel, "Runes", false)
