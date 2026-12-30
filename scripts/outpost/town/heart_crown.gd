extends RefCounted
## What grows and hangs on the Heart Tree: clouds of leaves that turn from
## green-gold inside to rose blossom at the top, strands of bell flowers,
## lanterns on cords, the glowing heart in the hollow, falling petals.
##
## Where: heart_tree_limbs.res carries it as meta, made with the wood itself
## (tools/sculpt/heart_tree.py, boughs()). In the tree's own space:
##   pads   [x, y, z, radius]   a cloud of leaves round the end of a bough
##   hangs  [x, y, z, kind]     a spot on a limb that something can hang from
## Colours at night: "emission_energy" of each material, see TownMats.

const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const Roots := preload("res://scripts/outpost/town/heart_roots.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LANTERNS := 32
const LOWEST := 6.6          # nothing hangs lower over the plaza
const GLASS := ["lantern", "lantern_rose", "lantern", "lantern_blue"]


static func build(tree: Node3D, tm: TownMesh, plants: Array) -> void:
	var limbs: Mesh = load(Roots.LIMBS)
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	var pads: Array = limbs.get_meta("pads")
	_leaves(tree.position, pads, plants, rng)
	await Pace.rest("heart tree: leaves")
	var taken: Array[Vector3] = []
	await _lanterns(tree.position, limbs.get_meta("hangs"), pads, tm, rng, taken)
	await Pace.rest("heart tree: lanterns")
	_strands(tree, pads, rng, taken)
	await Pace.rest("heart tree: flowers")
	_heart(tree, limbs.get_meta("heart"), float(limbs.get_meta("looks")))
	tree.add_child(_petals())
	var motes := TownFx.motes(Vector3(0, 12, 0), 13.0, Color(1.0, 0.80, 0.50), 80)
	tree.add_child(motes)
	TownFx.light(tree, Vector3(0, 14.5, 0), Color(1.0, 0.72, 0.48), 2.6, 25.0)


static func _leaves(base: Vector3, pads: Array, plants: Array, rng: RandomNumberGenerator) -> void:
	for p: Array in pads:
		var at := Vector3(p[0], p[1], p[2])
		var size: float = p[3]
		# how far up and out of the crown this cloud is: that is where it blooms
		var high := clampf(inverse_lerp(18.0, 30.0, at.y) * 0.8 + inverse_lerp(10.0, 22.0, Vector2(at.x, at.z).length()) * 0.45, 0.0, 1.0)
		for k in 3:
			var a := k * TAU / 3.0 + rng.randf() * 1.2
			var off := Vector3(cos(a) * size * 0.45, rng.randf_range(-0.35, 0.55), sin(a) * size * 0.45)
			var s := size * rng.randf_range(0.36, 0.46)
			var xf := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), base + at + off)
			if rng.randf() < 0.18 + high * 0.75:
				plants.append(["heart_bloom", xf, Color(0.62, 0.36, 0.30).lerp(Color(0.66, 0.30, 0.42), rng.randf())])
			else:
				plants.append(["heart_leaf", xf, Color(0.30, 0.46, 0.13).lerp(Color(0.78, 0.52, 0.12), clampf(high + rng.randf_range(-0.25, 0.45), 0.0, 1.0))])


## The height of the lowest leaves over a spot (INF: open sky).
static func _leaf_floor(pads: Array, x: float, z: float) -> float:
	var y := INF
	for p: Array in pads:
		if Vector2(p[0] - x, p[2] - z).length() < float(p[3]) * 1.25:
			y = minf(y, float(p[1]) - float(p[3]) * 0.95)
	return y


static func _lanterns(base: Vector3, hangs: Array, pads: Array, tm: TownMesh, rng: RandomNumberGenerator, taken: Array[Vector3]) -> void:
	var n := 0
	var order := range(hangs.size())
	for i in order.size():      # shuffled by our own dice, so the town is the same every time
		var j := rng.randi_range(i, order.size() - 1)
		var was: int = order[i]
		order[i] = order[j]
		order[j] = was
	for i: int in order:
		var h: Array = hangs[i]
		var at := Vector3(h[0], h[1], h[2])
		var top := minf(at.y - 1.6, _leaf_floor(pads, at.x, at.z) - 0.7)
		if n >= LANTERNS or top < LOWEST + 0.8:
			continue
		var y := clampf(top - rng.randf_range(0.0, 4.2), LOWEST, 16.0)
		var spot := Vector3(at.x, y, at.z)
		if taken.any(func(t: Vector3) -> bool: return Vector2(t.x - spot.x, t.z - spot.z).length() < 1.7):
			continue
		taken.append(spot)
		tm.cyl(base + spot, 0.014, at.y - y, "iron", 4, -1.0, false, false)
		TownFurniture.lantern(tm, base + spot + Vector3(0, 0.05, 0), GLASS[n % GLASS.size()], rng.randf_range(2.0, 2.7))
		n += 1
		await Pace.rest("heart tree: lantern")


# ---------------------------------------------------------------- flowers

static func _strands(tree: Node3D, pads: Array, rng: RandomNumberGenerator, taken: Array[Vector3]) -> void:
	var at := [[], [], []]
	for p: Array in pads:
		if p[1] > 25.0:
			continue
		var size: float = p[3]
		for k in 3:
			var a := rng.randf() * TAU
			var r := size * sqrt(rng.randf()) * 0.95
			var pos := Vector3(p[0] + cos(a) * r, float(p[1]) - size * 0.22, p[2] + sin(a) * r)
			if taken.any(func(t: Vector3) -> bool: return Vector2(t.x - pos.x, t.z - pos.z).length() < 0.8):
				continue
			var kind := rng.randi() % 3
			at[kind].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(1.15, 1.6)), pos))
	for kind in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _strand([2.2, 3.1, 4.0][kind], kind)
		mm.instance_count = at[kind].size()
		for i in at[kind].size():
			Strewn.at(mm, i, at[kind][i])
		var m := MultiMeshInstance3D.new()
		m.name = "Flowers%d" % kind
		m.multimesh = mm
		m.material_override = TownMats.get_mat("heart_bells")
		m.set_meta("town_mat", "heart_bells")
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 130.0
		tree.add_child(m)


## One hanging strand: a thin stem with bells, thick at the top, a bud at the end.
static func _strand(length: float, seed_: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEGS := 6
	var line := func(t: float) -> Vector3: return Vector3(sin(t * 4.0 + seed_) * 0.07 * t, -t * length, cos(t * 3.1 + seed_) * 0.07 * t)
	for i in SEGS:
		var p: Vector3 = line.call(float(i) / SEGS)
		var q: Vector3 = line.call(float(i + 1) / SEGS)
		for k in 3:
			var d0 := Vector3(cos(TAU * k / 3.0), 0, sin(TAU * k / 3.0))
			var d1 := Vector3(cos(TAU * (k + 1) / 3.0), 0, sin(TAU * (k + 1) / 3.0))
			for v: Array in [[p, d0], [p, d1], [q, d0], [p, d1], [q, d1], [q, d0]]:
				st.set_color(Color(float(i) / SEGS, 0.5, 0.0, 0.0))
				st.set_normal(v[1])
				st.add_vertex(v[0] + (v[1] as Vector3) * 0.008)
	var n := int(length * 8.0)
	for i in n:
		var t := lerpf(0.10, 1.0, pow((i + 0.5) / n, 0.9))
		var a := i * 2.39996
		var out := Vector3(cos(a), 0, sin(a))
		var full := lerpf(1.0, 0.45, t * t)          # small ones, still closed, at the tip
		var root: Vector3 = line.call(t)
		var hang := (Vector3.DOWN + out * lerpf(0.75, 0.25, t)).normalized()
		_bell(st, root + out * 0.085 * full + Vector3(0, 0.02, 0), hang, 0.105 * full, 0.13 * full, lerpf(1.0, 0.55, t), Color(t, rng.randf(), 0, 1))
	return st.commit()


## A bell of five petals. at: where it hangs, r: width at the rim, h: length.
static func _bell(st: SurfaceTool, at: Vector3, down: Vector3, r: float, h: float, open: float, c: Color) -> void:
	var x := down.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var z := x.cross(down)
	var ring := func(k: float, rad: float, y: float) -> Vector3:
		return at + down * y + (x * cos(TAU * k / 5.0) + z * sin(TAU * k / 5.0)) * rad
	var put := func(p: Vector3, edge: float) -> void:
		st.set_color(Color(c.r, c.g, edge, 1.0))
		st.set_normal(((p - at) - down * (p - at).dot(down) * 0.7 + Vector3(0, 0.02, 0)).normalized())
		st.add_vertex(p)
	for k in 5:
		var a: Vector3 = ring.call(k, r * 0.55, h * 0.45)
		var b: Vector3 = ring.call(k + 1, r * 0.55, h * 0.45)
		var tip: Vector3 = ring.call(k + 0.5, r * open, h)
		for v: Array in [[at, 0.0], [a, 0.45], [b, 0.45], [a, 0.45], [tip, 1.0], [b, 0.45]]:
			put.call(v[0], v[1])


# ---------------------------------------------------------------- the heart, petals

static func _heart(tree: Node3D, at: Array, looks: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 22
	const SIDES := 30
	for i in RINGS + 1:
		for j in SIDES + 1:
			var v := float(i) / RINGS
			var a := TAU * j / SIDES
			# a seed: round and heavy below, drawn out to a point above, folds winding round it
			var wide := pow(sin(PI * pow(v, 0.72)), 0.85) * (1.0 + 0.10 * sin(a * 5.0 + v * 5.5) * sin(PI * v))
			st.add_vertex(Vector3(cos(a) * wide * 0.70, lerpf(1.25, -0.92, v), sin(a) * wide * 0.70))
	for i in RINGS:
		for j in SIDES:
			var k := i * (SIDES + 1) + j
			for n: int in [k, k + SIDES + 1, k + 1, k + 1, k + SIDES + 1, k + SIDES + 2]:
				st.add_index(n)
	st.generate_normals()
	var m := MeshInstance3D.new()
	m.name = "Heart"
	m.mesh = st.commit()
	m.position = Vector3(at[0], at[1], at[2])
	m.rotation = Vector3(0.10, -looks, 0.06)
	m.material_override = TownMats.get_mat("heart_core")
	m.set_meta("town_mat", "heart_core")
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tree.add_child(m)
	var out := Vector3(cos(looks), 0, sin(looks))
	TownFx.light(tree, m.position + out * 2.3 + Vector3(0, 0.1, 0), Color(1.0, 0.55, 0.24), 1.5, 11.0)
	tree.add_child(TownFx.motes(m.position + out * 1.6, 1.6, Color(1.0, 0.70, 0.35), 18))


static func _petals() -> GPUParticles3D:
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(19.0, 2.5, 19.0)
	pm.direction = Vector3(0.4, -1, 0.15)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3(0.05, -0.05, 0.02)
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 0.7
	pm.turbulence_noise_scale = 4.0
	pm.turbulence_influence_min = 0.03
	pm.turbulence_influence_max = 0.08
	pm.scale_min = 0.7
	pm.scale_max = 1.3
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.06, Color.WHITE)
	g.add_point(0.88, Color.WHITE)
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	var p := GPUParticles3D.new()
	p.name = "Petals"
	p.position = Vector3(0, 16.0, 0)
	p.amount = 170
	p.lifetime = 16.0
	p.preprocess = 16.0
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.15, 0.2)
	p.draw_pass_1 = q
	p.material_override = TownMats.get_mat("heart_petal")
	p.set_meta("town_mat", "heart_petal")
	p.visibility_aabb = AABB(Vector3(-25, -18, -25), Vector3(50, 25, 50))
	p.visibility_range_end = 110.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p
