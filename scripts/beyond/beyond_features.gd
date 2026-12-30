class_name BeyondFeatures
extends RefCounted
## The scenery that gives a region its face, sculpted: sandstone hoodoos and
## cacti (Sunscar), lava vents (Ashen Reach), glass-leaved trees (Shimmerglass),
## bog pools (Mirefen) and frozen ponds (Frostpeaks). BeyondScatter plants them.
## Built with BeyondRocks.Shell, so all of them have distance versions.
##
## The lava vent is one skin: the same mesh is crust and magma, and its shader
## (lava_vent.gdshader) lets the melt break through where COLOR.r says it is hot.

const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")

static var _mats := {}


## "hoodoo", "vent", "flesh" (cactus, lily pads, reeds), "glass_bark", "ice", "murk".
static func material(kind: String) -> Material:
	if not _mats.has(kind):
		var m: ShaderMaterial
		match kind:
			"hoodoo":
				m = NatureMats.rock().duplicate()
				for p: Array in [["rock_tile", 3.4], ["piece_uv", true], ["own_up", true], ["one_rock", true], ["instance_tint", 0.85],
						["cap_amount", 0.3], ["bury_height", 0.8], ["ground_match", 0.0], ["normal_strength", 1.4]]:
					m.set_shader_parameter(p[0], p[1])
			"vent":
				m = _shader("lava_vent")
				m.set_shader_parameter("albedo_height", load(NatureMats.TERRAIN_ALB))
				m.set_shader_parameter("normal_rough", load(NatureMats.TERRAIN_NRM))
			"glass_bark":
				m = CrystalCluster.material("ice", 0.5).duplicate()
				m.set_shader_parameter("deep", Color(0.16, 0.14, 0.17))
				m.set_shader_parameter("body", Color(0.56, 0.54, 0.57))
				m.set_shader_parameter("bright", Color(0.95, 0.93, 0.91))
				m.set_shader_parameter("faceted", false)
				m.set_shader_parameter("inner_scale", 2.6)
			"smoke":
				m = _shader("vent_smoke")
			"ice":
				m = _shader("pond_ice")
			"murk":
				m = _shader("bog_water")
			_:
				m = _shader("desert_flesh")
		_mats[kind] = m
	if kind in ["hoodoo", "vent", "ice", "murk"]:
		BeyondTerrainTex.apply_to(_mats[kind])
	return _mats[kind]


static func _shader(file: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/%s.gdshader" % file)
	return m


## BeyondRocks.Shell that also keeps a colour per vertex.
class Coat extends BeyondRocks.Shell:
	var colors := PackedColorArray()

	func paint(pts: PackedVector3Array, idx: PackedInt32Array, cols: PackedColorArray, deep := PackedFloat32Array(), piece := 0.0, flip := false) -> void:
		if deep.is_empty():
			deep.resize(pts.size())
		add(pts, idx, deep, piece, flip)
		colors.append_array(cols)

	## Colours whatever was added since with add().
	func fill(c: Color) -> void:
		while colors.size() < verts.size():
			colors.append(c)

	func skin(mat: Material, lods := true, into: ArrayMesh = null) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_INDEX] = indices
		var im := ImporterMesh.new()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if lods:
			im.generate_lods(60.0, 25.0, [])
		var out := im.get_mesh()
		out.surface_set_material(0, mat)
		out.set_meta("feet", feet)
		return out

	## A tapering limb along `pts`. `ribs` > 0 pleats it like a cactus: pale
	## crests, dark folds.
	func limb(pts: Array, radii: Array, sides: int, c0: Color, c1: Color, ribs := 0, pleat := 0.0, closed := true) -> void:
		var v := PackedVector3Array()
		var col := PackedColorArray()
		var side := Vector3.ZERO
		for i in pts.size():
			var p: Vector3 = pts[i]
			var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			if side == Vector3.ZERO:
				side = (Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).cross(t).normalized()
			else:
				side = (side - t * side.dot(t)).normalized()
			var up := t.cross(side)
			for k in sides:
				var a := k * TAU / sides
				var crest := (0.5 + 0.5 * cos(a * ribs)) if ribs > 0 else 1.0
				v.append(p + (side * cos(a) + up * sin(a)) * float(radii[i]) * (1.0 - pleat * (1.0 - crest)))
				var c := c0.lerp(c1, float(i) / (pts.size() - 1))
				col.append(c.darkened((1.0 - crest) * 0.42).lerp(Color(0.62, 0.60, 0.42), pow(crest, 6.0) * 0.35) if ribs > 0 else c)
		var idx := PackedInt32Array()
		for i in pts.size() - 1:
			for k in sides:
				var a := i * sides + k
				var b := i * sides + (k + 1) % sides
				idx.append_array(PackedInt32Array([a, b, b + sides, a, b + sides, a + sides]))
		if closed:
			v.append(pts[pts.size() - 1])
			col.append(c1)
			for k in sides:
				idx.append_array(PackedInt32Array([(pts.size() - 1) * sides + k, (pts.size() - 1) * sides + (k + 1) % sides, v.size() - 1]))
		paint(v, idx, col, PackedFloat32Array(), 0.0, true)


# --- Sunscar Badlands ----------------------------------------------------------

const SAND := [Color(0.82, 0.68, 0.55), Color(0.90, 0.82, 0.71), Color(0.76, 0.57, 0.46), Color(0.86, 0.75, 0.61), Color(0.69, 0.49, 0.41), Color(0.90, 0.87, 0.80)]
const CAPSTONE := Color(0.62, 0.47, 0.42)


## Hoodoos: columns the rain has cut out of soft sandstone, each under a slab
## of harder rock. One, a pair, or a family on a shared foot. 9-19 m.
static func hoodoo(seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Coat.new()
	var beds: Array = []      # the same beds run through the whole family: [thickness, hardness, colour]
	for k in 60:
		beds.append([0.14 + 1.9 * pow(rng.randf(), 2.2), rng.randf_range(0.88, 1.08), SAND[rng.randi() % SAND.size()]])
	var count: int = [1, 2, 3, 1, 2][seed_value % 5]
	var tall := rng.randf_range(12.0, 18.5)
	var a := rng.randf() * TAU
	for k in count:
		var h := tall * (1.0 if k == 0 else rng.randf_range(0.5, 0.82))
		var at := Vector3.ZERO if k == 0 else Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.7, 3.5)
		a += rng.randf_range(1.8, 2.7)
		_column_of_sand(m, rng, at, h, rng.randf_range(1.9, 2.5) * (1.0 if k == 0 else 0.82), beds, seed_value + k)
	# what has already come down
	for k in 6:
		var b := rng.randf() * TAU
		var s := rng.randf_range(0.3, 0.95)
		BeyondRocks._stone(m, rng, 1 if s < 0.6 else 2, BeyondRocks.Cut.SLAB, Transform3D(Basis(Vector3.UP, b).scaled(Vector3.ONE * s), Vector3(cos(b), 0.08, sin(b)) * rng.randf_range(3.4, 5.6)))
		m.fill(SAND[rng.randi() % SAND.size()] if k % 3 else CAPSTONE)
	return m.skin(mat)


static func _column_of_sand(m: Coat, rng: RandomNumberGenerator, at: Vector3, h: float, r0: float, beds: Array, seed_value: int) -> void:
	const SIDES := 24
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.3
	var lean := Vector2(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.07, 0.07))
	var waist := rng.randf_range(0.55, 0.8)
	var rows: Array = []   # [y, radius, colour, depth]
	var y := -2.5
	var k := 0
	while y < h:
		var bed: Array = beds[k % beds.size()]
		k += 1
		var t := clampf(y / h, 0.0, 1.0)
		var thick: float = bed[0] * lerpf(1.25, 0.8, t)
		# wide skirt of washed-down sand, a worn waist, a swell under the cap
		var girth := lerpf(1.0, 0.46, pow(t, 0.7)) - 0.16 * exp(-pow((t - waist) / 0.13, 2.0)) + 1.0 * pow(1.0 - t, 9.0)
		var r: float = r0 * girth * bed[1]
		rows.append([y + 0.04, r * 0.965, bed[2], 0.35])
		rows.append([y + thick * 0.3, r, bed[2], 0.0])
		rows.append([y + thick * 0.8, r * 0.99, (bed[2] as Color).darkened(0.06), 0.0])
		y += thick
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	var deep := PackedFloat32Array()
	for row: Array in rows:
		var t := clampf(float(row[0]) / h, 0.0, 1.0)
		for s in SIDES:
			var a := s * TAU / SIDES
			var d := Vector3(cos(a), 0, sin(a))
			# rills: upright grooves that deepen on the way down
			var rill := absf(n.get_noise_3d(d.x * 7.0, float(row[0]) * 0.12, d.z * 7.0)) * 2.0
			rill = 1.0 - smoothstep(0.0, 0.35, rill)
			var r: float = row[1] * (1.0 + 0.42 * n.get_noise_3d(d.x * 3.0, float(row[0]) * 0.45, d.z * 3.0) + 0.10 * n.get_noise_3d(d.x * 9.0, float(row[0]) * 2.5, d.z * 9.0) - 0.13 * rill * (1.0 - t * 0.6))
			pts.append(at + Vector3(d.x * r + lean.x * row[0], float(row[0]) + 0.3 * n.get_noise_3d(d.x * 2.0, float(row[0]) * 0.8 + 40.0, d.z * 2.0), d.z * r + lean.y * row[0]))
			cols.append(row[2])
			deep.append(clampf(float(row[3]) + rill * 0.5, 0.0, 1.0))
	var top := at + Vector3(lean.x * h, h, lean.y * h)
	pts.append(top + Vector3.UP * 0.2)
	cols.append(SAND[1])
	deep.append(0.4)
	var idx := PackedInt32Array()
	for i in rows.size() - 1:
		for s in SIDES:
			var a := i * SIDES + s
			var b := i * SIDES + (s + 1) % SIDES
			idx.append_array(PackedInt32Array([a, b, b + SIDES, a, b + SIDES, a + SIDES]))
	for s in SIDES:
		idx.append_array(PackedInt32Array([(rows.size() - 1) * SIDES + s, (rows.size() - 1) * SIDES + (s + 1) % SIDES, pts.size() - 1]))
	m.paint(pts, idx, cols, deep, rng.randf())
	# the capstone: one or two slabs, overhanging, a little askew
	var cap := r0 * rng.randf_range(0.72, 1.0)
	BeyondRocks._stone(m, rng, 3, BeyondRocks.Cut.SLAB, Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.14, 0.14), rng.randf() * TAU, rng.randf_range(-0.14, 0.14))).scaled(Vector3(cap, cap * 0.95, cap)), top + Vector3.UP * cap * 0.28))
	m.fill(CAPSTONE)
	if rng.randf() < 0.6:
		var up := cap * rng.randf_range(0.45, 0.65)
		BeyondRocks._stone(m, rng, 2, BeyondRocks.Cut.SPLIT, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * up), top + Vector3(rng.randf_range(-0.2, 0.2), cap * 0.62 + up * 0.35, rng.randf_range(-0.2, 0.2))))
		m.fill(CAPSTONE.lightened(0.1))


## 0 saguaro, 1 barrel cacti, 2 agave, 3 prickly pear. Ribbed and spined.
static func succulent(kind: int, seed_value: int, mat: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Coat.new()
	var green := Color(0.33, 0.37, 0.24)
	var pale := Color(0.47, 0.50, 0.34)
	match kind:
		0:
			var h := rng.randf_range(3.6, 5.4)
			_saguaro(m, rng, [Vector3(0, -0.4, 0), Vector3(0, 0.3, 0), Vector3(0.03, h * 0.35, 0.02), Vector3(0.05, h * 0.7, 0), Vector3(0.05, h, 0.02)], 0.33, green, pale)
			var a := rng.randf() * TAU
			for k in rng.randi_range(2, 4):
				a += rng.randf_range(1.4, 2.4)
				var d := Vector3(cos(a), 0, sin(a))
				var y0 := rng.randf_range(0.3, 0.55) * h
				var out := rng.randf_range(0.75, 1.1)
				var up := rng.randf_range(0.7, 2.0)
				_saguaro(m, rng, [d * 0.15 + Vector3.UP * y0, d * out * 0.65 + Vector3.UP * (y0 - 0.03), d * out + Vector3.UP * (y0 + 0.22), d * (out + 0.06) + Vector3.UP * (y0 + 0.6), d * (out + 0.03) + Vector3.UP * (y0 + 0.6 + up)], 0.21, green, pale)
		1:
			for b in rng.randi_range(3, 6):
				var r := rng.randf_range(0.24, 0.5)
				var a := b * 2.4 + rng.randf_range(-0.3, 0.3)
				var at := Vector3(cos(a), 0, sin(a)) * (0.0 if b == 0 else rng.randf_range(0.55, 1.05))
				var pts := []
				var radii := []
				for i in 8:
					var t := i / 7.0
					pts.append(at + Vector3.UP * (-0.12 + r * 1.75 * t))
					radii.append(r * sqrt(maxf(1.0 - pow(absf(t * 1.55 - 0.6), 2.4), 0.02)))
				var ribs := 13 + b % 3
				m.limb(pts, radii, ribs * 3, green, pale, ribs, 0.17)
				_spines(m, rng, pts, radii, ribs, 0.11, Color(0.86, 0.62, 0.42))
				_bloom(m, rng, at + Vector3.UP * (r * 1.62), r * 0.42, Color(0.74, 0.38, 0.36) if b % 2 else Color(0.82, 0.66, 0.36))
		2:
			var leaves := rng.randi_range(22, 30)
			for l in leaves:
				var t := float(l) / leaves          # outer leaves lie down, inner ones stand
				var a := l * 2.39996
				var d := Vector3(cos(a), 0, sin(a))
				var length := lerpf(1.25, 0.75, t) * rng.randf_range(0.88, 1.1)
				var rise := lerpf(0.25, 1.35, t)
				_blade(m, d, Vector3.UP * 0.06, length, rise, lerpf(0.16, 0.10, t), (Color(0.37, 0.43, 0.35) if t > 0.25 else Color(0.46, 0.39, 0.26)), (Color(0.52, 0.56, 0.44) if t > 0.25 else Color(0.55, 0.47, 0.32)))
			if seed_value % 2 == 0:            # gone to flower: a tall stalk
				var tip := Vector3(0.12, 3.1, 0.05)
				m.limb([Vector3.ZERO, tip * 0.5, tip], [0.06, 0.045, 0.02], 6, Color(0.42, 0.42, 0.24), Color(0.55, 0.42, 0.24))
				for k in 9:
					var y := lerpf(1.7, 3.0, k / 8.0)
					var a := k * 2.2
					var out := Vector3(cos(a), 0.35, sin(a)) * lerpf(0.55, 0.2, k / 8.0)
					m.limb([tip * (y / 3.1), tip * (y / 3.1) + out], [0.018, 0.01], 4, Color(0.5, 0.42, 0.24), Color(0.5, 0.42, 0.24))
					BeyondRocks._stone(m, rng, 1, BeyondRocks.Cut.WORN, Transform3D(Basis.IDENTITY.scaled(Vector3(0.14, 0.09, 0.14)), tip * (y / 3.1) + out))
					m.fill(Color(0.92, 0.74, 0.28))
		_:
			_pads(m, rng, Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(0, -0.08, 0)), 0.42, 3, green, pale)
			_pads(m, rng, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, 0.5), Vector3(0.35, -0.08, 0.2)), 0.36, 2, green, pale)
			_pads(m, rng, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.FORWARD, 0.6), Vector3(-0.3, -0.08, -0.25)), 0.38, 2, green, pale)
	return m.skin(mat)


static func _saguaro(m: Coat, rng: RandomNumberGenerator, path: Array, r: float, c0: Color, c1: Color) -> void:
	var curve := Curve3D.new()
	for i in path.size():
		var before: Vector3 = path[maxi(i - 1, 0)]
		var after: Vector3 = path[mini(i + 1, path.size() - 1)]
		curve.add_point(path[i], (before - after) * 0.16, (after - before) * 0.16)
	var pts := []
	var radii := []
	var total := curve.get_baked_length()
	var n := int(clampf(total / 0.28, 9, 18))
	for i in n:
		var t := float(i) / (n - 1)
		t = 1.0 - pow(1.0 - t, 1.35)       # rows crowd toward the round tip
		pts.append(curve.sample_baked(total * t, true))
		var tip := clampf((1.0 - t) * total / (r * 1.3), 0.0, 1.0)
		radii.append(r * sqrt(1.0 - pow(1.0 - tip, 2.0)) * (1.0 + 0.05 * sin(t * 9.0 + r * 40.0)) + 0.012)
	# corky and brown where it is old, waisted by the dry years
	for i in n:
		radii[i] *= 1.0 - 0.13 * maxf(0.0, sin(i * 1.9 + path[path.size() - 1].y * 7.0))
	m.limb(pts, radii, 36, c0.lerp(Color(0.40, 0.33, 0.24), 0.55), c1, 12, 0.24)
	_spines(m, rng, pts, radii, 12, 0.10, Color(0.82, 0.74, 0.58))
	if rng.randf() < 0.75:
		_bloom(m, rng, pts[n - 1], r * 0.45, Color(0.98, 0.93, 0.86))


## Clusters of spines along the crests of limb().
static func _spines(m: Coat, rng: RandomNumberGenerator, pts: Array, radii: Array, ribs: int, length: float, c: Color) -> void:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var side := Vector3.ZERO
	for i in pts.size() - 1:
		var p: Vector3 = pts[i]
		var t: Vector3 = ((pts[i + 1] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if side == Vector3.ZERO:
			side = (Vector3.UP if absf(t.y) < 0.9 else Vector3.RIGHT).cross(t).normalized()
		else:
			side = (side - t * side.dot(t)).normalized()
		var up := t.cross(side)
		for k in ribs:
			var a := k * TAU / ribs
			var out := side * cos(a) + up * sin(a)
			var at := p.lerp(pts[i + 1], rng.randf() * 0.6) + out * float(radii[i]) * 0.98
			for s in 3:
				var dir := (out + t * rng.randf_range(-0.9, 0.9) + out.cross(t) * rng.randf_range(-0.9, 0.9)).normalized() * length * rng.randf_range(0.6, 1.2)
				var w := dir.cross(t).normalized() * 0.006
				idx.append_array(PackedInt32Array([v.size(), v.size() + 1, v.size() + 2]))
				v.append_array(PackedVector3Array([at - w, at + w, at + dir]))
	var cols := PackedColorArray()
	cols.resize(v.size())
	cols.fill(c)
	m.paint(v, idx, cols)


## A cup of petals.
static func _bloom(m: Coat, rng: RandomNumberGenerator, at: Vector3, r: float, c: Color) -> void:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	var col := PackedColorArray()
	for ring in 2:
		for k in 8:
			var a := (k + ring * 0.5) * TAU / 8.0
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x)
			var rr := r * (1.0 - ring * 0.35) * rng.randf_range(0.9, 1.1)
			var up := 0.45 + ring * 0.5
			idx.append_array(PackedInt32Array([v.size(), v.size() + 1, v.size() + 2, v.size() + 1, v.size() + 3, v.size() + 2]))
			v.append_array(PackedVector3Array([at, at + d * rr * 0.6 + s * rr * 0.26 + Vector3.UP * rr * up * 0.7, at + d * rr * 0.6 - s * rr * 0.26 + Vector3.UP * rr * up * 0.7, at + d * rr + Vector3.UP * rr * up]))
			col.append_array(PackedColorArray([Color(0.95, 0.8, 0.3), c, c, c.lightened(0.25)]))
	m.paint(v, idx, col)


## A thick, channelled leaf with a dark thorn at its end.
static func _blade(m: Coat, d: Vector3, foot: Vector3, length: float, rise: float, w: float, c0: Color, c1: Color) -> void:
	var s := Vector3(-d.z, 0, d.x)
	var v := PackedVector3Array()
	var col := PackedColorArray()
	const N := 6
	for i in N + 1:
		var t := float(i) / N
		var p := foot + d * length * (t * (1.0 - 0.45 * rise * t * 0.6)) + Vector3.UP * (rise * length * (t - 0.25 * t * t))
		var ww := w * (0.55 + 1.3 * t * (1.0 - t) * 1.6) * (1.0 - pow(t, 5.0))
		var n := Vector3.UP * 0.8 - d * rise * 0.5
		v.append_array(PackedVector3Array([p + s * ww + n * ww * 0.5, p, p - s * ww + n * ww * 0.5, p - n * ww * 0.55]))
		var c := c0.lerp(c1, t) if t < 0.95 else Color(0.2, 0.11, 0.08)
		col.append_array(PackedColorArray([c.lightened(0.18), c.darkened(0.12), c.lightened(0.18), c.darkened(0.25)]))
	var idx := PackedInt32Array()
	for i in N:
		for k in 4:
			var a := i * 4 + k
			var b := i * 4 + (k + 1) % 4
			idx.append_array(PackedInt32Array([a, b, b + 4, a, b + 4, a + 4]))
	m.paint(v, idx, col, PackedFloat32Array(), 0.0, true)


static func _pads(m: Coat, rng: RandomNumberGenerator, xf: Transform3D, r: float, more: int, c0: Color, c1: Color) -> void:
	var sphere := BeyondRocks._sphere(2)
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for d: Vector3 in sphere[0]:
		var y := d.y * r * 1.15 + r * 1.05
		var narrow := lerpf(0.55, 1.0, smoothstep(-1.0, 0.1, d.y))
		pts.append(xf * Vector3(d.x * r * 0.88 * narrow, y, d.z * 0.075 * (1.0 + 0.3 * sin(d.x * 9.0) * cos(d.y * 9.0))))
		cols.append(c0.lerp(c1, 0.4 + 0.6 * absf(d.x)))
	m.paint(pts, sphere[1], cols)
	var spots := []
	for k in 16:
		var p := Vector2(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.75, 0.8)) * r
		for s: float in [-1.0, 1.0]:
			spots.append([xf * Vector3(p.x, p.y + r * 1.05, s * 0.07), xf.basis.z * s])
	_prick(m, rng, spots)
	if more <= 0 or rng.randf() < 0.2:
		_bloom(m, rng, xf * Vector3(0, r * 2.15, 0), 0.11, Color(0.70, 0.30, 0.32) if rng.randf() < 0.6 else Color(0.98, 0.78, 0.22))
		return
	for k in rng.randi_range(1, 2):
		var a := rng.randf_range(0.25, 0.75) * (1.0 if k == 0 else -1.0)
		_pads(m, rng, xf * Transform3D(Basis(Vector3.FORWARD, a) * Basis(Vector3.UP, rng.randf_range(-0.8, 0.8)), Vector3(sin(a) * r * 0.75, r * (1.05 + cos(a) * 0.95), 0)), r * rng.randf_range(0.75, 0.92), more - 1, c0, c1)


static func _prick(m: Coat, rng: RandomNumberGenerator, spots: Array) -> void:
	var v := PackedVector3Array()
	var idx := PackedInt32Array()
	for s: Array in spots:
		for k in 2:
			var dir := ((s[1] as Vector3) + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))).normalized() * rng.randf_range(0.05, 0.11)
			var w := dir.cross(Vector3.UP).normalized() * 0.005
			idx.append_array(PackedInt32Array([v.size(), v.size() + 1, v.size() + 2]))
			v.append_array(PackedVector3Array([s[0] - w, s[0] + w, s[0] + dir]))
	var cols := PackedColorArray()
	cols.resize(v.size())
	cols.fill(Color(0.88, 0.82, 0.66))
	m.paint(v, idx, cols)


# --- Ashen Reach ----------------------------------------------------------------

## A spatter cone: ropy slag heaped round a crater of melt, with channels that
## have broken through the lip and run down into cooling lobes at the foot.
## COLOR.r = how hot, g = distance down the flow, b = how sheltered.
static func lava_vent(seed_value: int, mat: Material) -> ArrayMesh:
	const SIDES := 84
	const RINGS := 40
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.5
	var rim := rng.randf_range(3.3, 4.6)
	var w := rng.randf_range(0.9, 1.15)
	var skew := Vector2.from_angle(rng.randf() * TAU) * 0.16     # one side stands higher
	var streams: Array = []     # [angle, half width, reach, phase]
	var a0 := rng.randf() * TAU
	for k in rng.randi_range(2, 3):
		streams.append([a0 + k * rng.randf_range(1.7, 2.6), 0.62 if k == 0 else rng.randf_range(0.25, 0.4), 9.6 if k == 0 else rng.randf_range(5.5, 7.5), rng.randf() * TAU])
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var rho := (0.05 + 10.2 * pow(t, 1.12)) * w
		for k in SIDES:
			var a := k * TAU / SIDES
			var d := Vector2(cos(a), sin(a))
			var q := rho / w
			var wob := 1.0 + 0.10 * n.get_noise_2d(d.x * 2.4, d.y * 2.4) + 0.05 * n.get_noise_2d(d.x * 7.0, d.y * 7.0)
			var lip := 2.35 * wob
			# the skirt runs out further on some sides than others
			var foot := 7.6 + 2.6 * n.get_noise_2d(d.x * 2.1 + 30.0, d.y * 2.1) + 1.1 * n.get_noise_2d(d.x * 5.5, d.y * 5.5 + 30.0)
			var top := rim * (1.0 + d.dot(skew)) + 0.35 * n.get_noise_2d(d.x * 5.0 + 9.0, d.y * 5.0)
			var y: float
			var heat := 0.0
			if q < lip:
				# inside: walls dropping to the pool
				var u := q / lip
				y = lerpf(rim - 1.25, top, smoothstep(0.66, 1.0, u))
				heat = 1.0 - smoothstep(0.66, 0.84, u + 0.10 * n.get_noise_2d(d.x * 9.0, d.y * 9.0))
			else:
				var u := clampf((q - lip) / (foot - lip), 0.0, 1.0)
				y = lerpf(top, 0.0, 1.0 - pow(1.0 - u, 1.6)) - 1.6 * smoothstep(0.95, 1.6, (q - lip) / (foot - lip))
				# spatter: gobs thrown out and stuck, thick near the lip
				var px := d * rho
				var gob := absf(n.get_noise_2d(px.x * 2.3, px.y * 2.3))
				y += (0.34 - gob * 0.9) * (1.0 - u * 0.85) * 0.9
				# old flows: ropes lying over one another
				y += 0.13 * sin(q * 5.5 + 5.0 * n.get_noise_2d(px.x * 0.7, px.y * 0.7) + d.x * 2.0) * smoothstep(0.1, 0.4, u) * (1.0 - smoothstep(0.6, 1.0, u))
				# gullies the rain has cut between the flows
				y -= 0.55 * maxf(0.0, n.get_noise_2d(d.x * 9.0, d.y * 9.0 + 60.0)) * sin(minf(u, 1.0) * PI)
			var flow := 0.0
			for s: Array in streams:
				if q < 1.6:
					continue
				var mid: float = s[0] + 0.13 * sin(q * 0.9 + float(s[3])) + 0.05 * sin(q * 2.3)
				var off := absf(wrapf(a - mid, -PI, PI)) * rho
				var half: float = s[1] * w * (1.0 + 0.22 * n.get_noise_2d(q * 1.4, s[3])) * lerpf(1.0, 2.3, smoothstep(5.8, 8.8, q))
				if q > float(s[2]) - half:       # rounded toe
					off = sqrt(off * off + pow(maxf(q - (float(s[2]) - half), 0.0), 2.0) * 1.2)
				var run := 1.0 - smoothstep(half * 0.7, half * 1.15, off)
				# a gutter with raised levees; the toe swells instead
				var toe := smoothstep(6.0, 8.5, q)
				y += lerpf(-0.5, 0.35, toe) * run + 0.26 * exp(-pow((off - half * 1.45) / (half * 0.45), 2.0)) * (1.0 - toe)
				if q < lip * 1.15:
					y = lerpf(y, minf(y, rim - 0.75), run)       # the breach in the lip
				heat = maxf(heat, run * lerpf(1.0, 0.55, smoothstep(5.0, 9.6, q)))
				flow = maxf(flow, run)
			y -= 4.5 * pow(clampf((q / 10.25 - 0.88) / 0.12, 0.0, 1.0), 1.5)      # the hem dives under, whatever the ground does
			pts.append(Vector3(d.x * rho, y, d.y * rho))
			cols.append(Color(heat, clampf(q / 10.2, 0, 1), flow, 1.0))
	var idx := PackedInt32Array()
	for i in RINGS:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			idx.append_array(PackedInt32Array([a, a + SIDES, b + SIDES, a, b + SIDES, b]))
	var m := Coat.new()
	m.paint(pts, idx, cols, PackedFloat32Array(), rng.randf())
	# bombs: gobs that cooled in the air and rolled
	for k in 9:
		var a := rng.randf() * TAU
		var s := rng.randf_range(0.18, 0.55)
		var q := rng.randf_range(6.0, 9.0) * w
		BeyondRocks._stone(m, rng, 2, BeyondRocks.Cut.WORN if k % 2 else BeyondRocks.Cut.SPLIT, Transform3D(Basis(Vector3.UP, a).scaled(Vector3(s, s * 0.8, s)), Vector3(cos(a) * q, 0.12 + maxf(0.0, 7.6 - q / w) * 0.45, sin(a) * q)))
		m.fill(Color(0.0, 0.9, 0.0))
	return _smoke(m.skin(mat), rng, rim - 1.0, streams, w)


## Smoke over the crater, and steam where the longest stream has cooled.
static func _smoke(mesh: ArrayMesh, rng: RandomNumberGenerator, at: float, streams: Array, w: float) -> ArrayMesh:
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var toe := Vector2.from_angle(float(streams[0][0])) * float(streams[0][2]) * w * 0.85
	for card: Array in [[Vector3(rng.randfn(0, 0.5), at, rng.randfn(0, 0.5)), Vector2(6.5, 13.0)], [Vector3(rng.randfn(0, 0.8), at, rng.randfn(0, 0.8)), Vector2(5.0, 9.0)],
			[Vector3(toe.x, 0.2, toe.y), Vector2(3.4, 4.2)]]:
		var foot: Vector3 = card[0]
		var size: Vector2 = card[1]
		for c: Vector2 in [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(-0.5, 0), Vector2(0.5, 1), Vector2(-0.5, 1)]:
			v.append(foot + Vector3(c.x * size.x, c.y * size.y, 0.0))
			uv.append(c)
			uv2.append(size)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = uv2
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(1, material("smoke"))
	return mesh


## What you stand on: a coarse cone with the crater closed over (its heat
## should not trap anyone). For BeyondScatter's shapes, at scale 1.
static func vent_faces() -> PackedVector3Array:
	var out := PackedVector3Array()
	var rings := [Vector2(0.0, 3.0), Vector2(2.3, 3.7), Vector2(3.4, 2.75), Vector2(5.4, 1.2), Vector2(8.4, -0.3), Vector2(9.6, -1.4)]
	const N := 14
	for i in rings.size() - 1:
		for k in N:
			var a := Vector2.from_angle(k * TAU / N)
			var b := Vector2.from_angle((k + 1) * TAU / N)
			var p: Vector2 = rings[i]
			var q: Vector2 = rings[i + 1]
			var v := [Vector3(a.x * p.x, p.y, a.y * p.x), Vector3(b.x * p.x, p.y, b.y * p.x), Vector3(b.x * q.x, q.y, b.y * q.x), Vector3(a.x * q.x, q.y, a.y * q.x)]
			out.append_array(PackedVector3Array([v[0], v[2], v[1], v[0], v[3], v[2]]))   # solid from above, not from below
	return out


# --- Shimmerglass Wilds ---------------------------------------------------------

## A tree of glass: a twisting, forking trunk of clouded crystal and hundreds
## of thin glass leaves that catch the light, thickest at the ends of the twigs.
static func glass_tree(seed_value: int, bark: Material, leaf: Material) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := Coat.new()
	var leaves := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "id": PackedVector2Array()}
	var h := rng.randf_range(3.0, 4.0)
	var swirl := rng.randf() * TAU
	var trunk := []
	var radii := []
	for i in 9:
		var t := i / 8.0
		trunk.append(Vector3(sin(t * 4.0 + swirl) * 0.32 * t, t * h - 0.35, cos(t * 3.4 + swirl) * 0.32 * t))
		radii.append(lerpf(0.36, 0.2, t) + 0.26 * pow(1.0 - t, 5.0))
	_twist(m, trunk, radii)
	for k in 6:
		var a := (k + rng.randf_range(-0.3, 0.3)) * TAU / 6.0
		var d := Vector3(cos(a), 0, sin(a))
		var s := Vector3(-d.z, 0, d.x) * rng.randf_range(-0.4, 0.4)
		m.limb([d * 0.12 + Vector3.UP * 0.55, d * 0.5 + Vector3.UP * 0.08, d * 1.0 + s * 0.6 + Vector3.UP * 0.02, d * 1.6 + s + Vector3.DOWN * 0.3], [0.17, 0.14, 0.09, 0.03], 5, Color.WHITE, Color.WHITE)
	var limbs := rng.randi_range(4, 5)
	for l in limbs:
		var a := l * TAU / limbs + rng.randf_range(-0.35, 0.35)
		var from: Vector3 = trunk[8 - l % 3]
		_glass_limb(m, leaves, rng, from, Vector3(cos(a), rng.randf_range(0.55, 1.1), sin(a)).normalized(), rng.randf_range(1.7, 2.5), 0.15, 2)
	_glass_limb(m, leaves, rng, trunk[8], Vector3(0.1, 1, 0.05).normalized(), rng.randf_range(1.6, 2.2), 0.17, 2)
	var out := m.skin(bark)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = leaves.v
	arr[Mesh.ARRAY_NORMAL] = leaves.n
	arr[Mesh.ARRAY_TEX_UV] = leaves.uv
	arr[Mesh.ARRAY_TEX_UV2] = leaves.id
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _far_leaves(arr), [], _far_sets)
	out.surface_set_material(1, leaf)
	return out


## A crown is some 600 leaves of eight faces. Far away: the same leaves flat,
## then every second one a good deal bigger, then every fourth. Adds those to
## the arrays and leaves which corners belong to which distance in _far_sets
## ({edge length: corners}, as a mesh wants its detail levels).
static var _far_sets := {}
static func _far_leaves(arr: Array) -> Array:
	const EACH := 24         # corners of one leaf, see _glass_leaf
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var id: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var leaves := v.size() / EACH
	_far_sets = {}
	for far: Array in [[0.03, 1, 1.0], [0.13, 2, 1.38], [0.3, 4, 1.85]]:
		var set_ := PackedInt32Array()
		for l in range(0, leaves, far[1]):
			var o := l * EACH
			var at := v[o]
			var tip := v[o + 3]
			# the two corners of its widest line: the first of ring 0 and of ring 2
			var a := _ring_corner(v, o, 0)
			var b := _ring_corner(v, o, 2)
			var mid := (at + tip) * 0.5
			var up := (tip - at).cross(b - a).normalized()
			for side: float in [1.0, -1.0]:
				for t: Array in [[at, a, b, 0.25], [tip, b, a, 1.0]]:
					var p := [t[0], t[1], t[2]]
					if ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).dot(up * side) > 0.0:
						p = [t[0], t[2], t[1]]
					for q in 3:
						set_.append(v.size())
						v.append(mid + ((p[q] as Vector3) - mid) * float(far[2]))
						n.append(up * side)
						uv.append(Vector2(0.5, t[3]) if q == 0 else Vector2(0.0 if (p[q] as Vector3).is_equal_approx(a) else 1.0, 0.6))
						id.append(id[o])
		_far_sets[far[0]] = set_
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = id
	var near := PackedInt32Array()
	for i in leaves * EACH:
		near.append(i)
	arr[Mesh.ARRAY_INDEX] = near
	return arr


## Corner `k` of the ring round a leaf's middle: face k starts with it (u 0).
static func _ring_corner(v: PackedVector3Array, o: int, k: int) -> Vector3:
	# faces k and k + 1 both hold corner k + 1, so corner k is what face k and k - 1 share
	var mine := [v[o + k * 6 + 1], v[o + k * 6 + 2]]
	var before := (k + 3) % 4 * 6 + o
	return mine[0] if (mine[0] as Vector3).is_equal_approx(v[before + 1]) or (mine[0] as Vector3).is_equal_approx(v[before + 2]) else mine[1]


## The trunk: wrung like wet cloth, its ridges winding up round it.
static func _twist(m: Coat, path: Array, radii: Array) -> void:
	const SIDES := 20
	const ROWS := 20
	var curve := Curve3D.new()
	for p: Vector3 in path:
		curve.add_point(p)
	var v := PackedVector3Array()
	var col := PackedColorArray()
	for i in ROWS + 1:
		var t := float(i) / ROWS
		var at := curve.sample_baked(curve.get_baked_length() * t)
		var f := t * (radii.size() - 1)
		var r := lerpf(radii[int(f)], radii[mini(int(f) + 1, radii.size() - 1)], f - int(f))
		for k in SIDES:
			var a := k * TAU / SIDES
			var ridge := absf(cos(a * 2.5 + t * 7.0))
			v.append(at + Vector3(cos(a), 0, sin(a)) * r * (0.78 + 0.34 * ridge))
			col.append(Color.WHITE)
	var idx := PackedInt32Array()
	for i in ROWS:
		for k in SIDES:
			var a := i * SIDES + k
			var b := i * SIDES + (k + 1) % SIDES
			idx.append_array(PackedInt32Array([a, b, b + SIDES, a, b + SIDES, a + SIDES]))
	m.paint(v, idx, col)


static func _glass_limb(m: Coat, leaves: Dictionary, rng: RandomNumberGenerator, from: Vector3, dir: Vector3, length: float, r: float, more: int) -> void:
	var bend := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 0.7), rng.randf_range(-0.5, 0.5))
	var pts := []
	var radii := []
	for i in 5:
		var t := i / 4.0
		pts.append(from + dir * length * t + bend * length * 0.45 * t * t)
		radii.append(lerpf(r, r * 0.42, t))
	m.limb(pts, radii, 6 if more > 0 else 4, Color.WHITE, Color.WHITE)
	var end: Vector3 = (dir + bend * 0.9).normalized()
	if more > 0:
		for k in 3:
			var a := k * TAU / 3.0 + rng.randf()
			var side := end.cross(Vector3.UP if absf(end.y) < 0.9 else Vector3.RIGHT).normalized().rotated(end, a)
			_glass_limb(m, leaves, rng, pts[4 - k % 2], (end + side * rng.randf_range(0.6, 1.0)).normalized(), length * rng.randf_range(0.45, 0.62), r * 0.45, more - 1)
	if more < 2:
		for k in (10 if more == 0 else 4):
			var t := rng.randf_range(0.35, 1.0)
			var at: Vector3 = (pts[int(t * 3.99)] as Vector3).lerp(pts[mini(int(t * 3.99) + 1, 4)], fposmod(t * 3.99, 1.0))
			var side := end.cross(Vector3.UP if absf(end.y) < 0.9 else Vector3.RIGHT).normalized().rotated(end, rng.randf() * TAU)
			_glass_leaf(leaves, rng, at, (end * 0.5 + side + Vector3.DOWN * 0.15).normalized(), rng.randf_range(0.3, 0.62))


## One leaf: a thin, eight-faced sliver.
static func _glass_leaf(leaves: Dictionary, rng: RandomNumberGenerator, at: Vector3, dir: Vector3, length: float) -> void:
	var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized().rotated(dir, rng.randf() * TAU)
	var up := dir.cross(side)
	var mid := at + dir * length * 0.42
	var w := length * 0.2
	var ring := [mid + side * w, mid + up * w * 0.28, mid - side * w, mid - up * w * 0.28]
	var tip := at + dir * length
	var id := Vector2(rng.randf() * 40.0, 0.5)
	for k in 4:
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 4]
		for f: Array in [[at, a, b, 0.25], [tip, b, a, 1.0]]:
			var nn := ((f[2] as Vector3) - (f[1] as Vector3)).cross((f[0] as Vector3) - (f[1] as Vector3)).normalized()
			var p := [f[0], f[1], f[2]]
			if nn.dot((f[1] + f[2]) * 0.5 - mid) < 0.0:
				nn = -nn
			if ((p[1] as Vector3) - p[0]).cross((p[2] as Vector3) - p[0]).dot(nn) > 0.0:
				p = [f[0], f[2], f[1]]
			for q in 3:
				leaves.v.append(p[q])
				leaves.n.append(nn)
				leaves.uv.append(Vector2(0.5, f[3]) if q == 0 else Vector2(0.0 if (p[q] as Vector3).is_equal_approx(a) else 1.0, 0.6))
				leaves.id.append(id)


# --- Pools ----------------------------------------------------------------------

## Still water in a hollow. The sheet is wider than the hollow, so the ground
## itself draws the shore. `wild` adds lily pads, flowers and reeds.
static func pool(seed_value: int, radius: float, water: Material, wild: Material = null) -> ArrayMesh:
	const SIDES := 40
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var v := PackedVector3Array([Vector3.ZERO])
	var nn := PackedVector3Array([Vector3.UP])
	var uv := PackedVector2Array([Vector2(0.5, 0.5)])
	var idx := PackedInt32Array()
	for ring in 2:
		for k in SIDES:
			var a := k * TAU / SIDES
			v.append(Vector3(cos(a), 0, sin(a)) * radius * (0.6 + 0.4 * ring))
			nn.append(Vector3.UP)
			uv.append(Vector2(cos(a), sin(a)) * (0.3 + 0.2 * ring) + Vector2(0.5, 0.5))
	for k in SIDES:
		var a := 1 + k
		var b := 1 + (k + 1) % SIDES
		idx.append_array(PackedInt32Array([0, a, b, a, a + SIDES, b + SIDES, a, b + SIDES, b]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	out.surface_set_material(0, water)
	if wild == null:
		return out
	var m := Coat.new()
	for group in int(radius * 0.7):
		var a := rng.randf() * TAU
		var c := Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(0.15, 0.5)
		for k in rng.randi_range(3, 7):
			var at := c + Vector3(rng.randfn(), 0, rng.randfn()) * 0.6
			_lily(m, rng, at + Vector3.UP * 0.025, rng.randf_range(0.2, 0.48))
			if k == 0 and rng.randf() < 0.7:
				_bloom(m, rng, at + Vector3(0.12, 0.05, 0.1), 0.2, Color(0.95, 0.72, 0.85))
	for group in int(radius * 2.2):
		var a := rng.randf() * TAU
		var c := Vector3(cos(a), 0, sin(a)) * radius * rng.randf_range(0.4, 0.86)
		for k in rng.randi_range(9, 18):
			_reed(m, rng, c + Vector3(rng.randfn(), 0, rng.randfn()) * 0.28, k % 5 == 0)
	var plants := m.skin(wild, false)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plants.surface_get_arrays(0))
	out.surface_set_material(1, wild)
	return out


## A notched leaf lying on the water, its rim turned up a little.
static func _lily(m: Coat, rng: RandomNumberGenerator, at: Vector3, r: float) -> void:
	var c := Color(0.20, 0.33, 0.13).lerp(Color(0.42, 0.40, 0.15), rng.randf() * rng.randf())
	var v := PackedVector3Array([at])
	var col := PackedColorArray([c.lightened(0.25)])
	var turn := rng.randf() * TAU
	const N := 13
	for ring in 2:
		for k in N + 1:
			var a := turn + 0.22 + (TAU - 0.44) * k / N
			var rr := r * (0.86 if ring == 0 else 1.0) * (1.0 + 0.04 * sin(k * 2.1))
			v.append(at + Vector3(cos(a) * rr, 0.006 if ring == 0 else 0.03 + 0.02 * sin(k * 1.3), sin(a) * rr))
			col.append(c.darkened(0.1 * (k % 2)) if ring == 0 else c.lerp(Color(0.42, 0.22, 0.14), 0.5))
	var idx := PackedInt32Array()
	for k in N:
		idx.append_array(PackedInt32Array([0, 1 + k, 2 + k, 1 + k, 2 + N + k, 3 + N + k, 1 + k, 3 + N + k, 2 + k]))
	m.paint(v, idx, col)


static func _reed(m: Coat, rng: RandomNumberGenerator, at: Vector3, cattail: bool) -> void:
	var h := rng.randf_range(0.7, 1.7)
	var lean := Vector3(rng.randfn() * 0.18, 0, rng.randfn() * 0.18)
	var c := Color(0.27, 0.36, 0.15).lerp(Color(0.50, 0.46, 0.22), rng.randf())
	if cattail:
		h += 0.35
		m.limb([at + Vector3.DOWN * 0.5, at + lean * 0.4 + Vector3.UP * h * 0.5, at + lean + Vector3.UP * h], [0.012, 0.011, 0.008], 4, c, c)
		m.limb([at + lean * 0.9 + Vector3.UP * (h - 0.32), at + lean * 0.92 + Vector3.UP * (h - 0.28), at + lean + Vector3.UP * (h - 0.06), at + lean + Vector3.UP * (h - 0.03)], [0.012, 0.032, 0.03, 0.01], 6, Color(0.24, 0.13, 0.07), Color(0.32, 0.19, 0.1))
		return
	var s := Vector3(rng.randfn(), 0, rng.randfn()).normalized() * 0.022
	m.paint(PackedVector3Array([at - s + Vector3.DOWN * 0.5, at + s + Vector3.DOWN * 0.5, at + lean * 0.4 - s + Vector3.UP * h * 0.55, at + lean * 0.4 + s + Vector3.UP * h * 0.55, at + lean * 1.5 + Vector3.UP * h]),
		PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4]), PackedColorArray([c.darkened(0.4), c.darkened(0.4), c, c, c.lightened(0.2)]))


## Where still water would stand at a spot: the lowest place on the rim it could
## run out over, or NAN if there is no hollow for it.
static func pool_level(gen: BeyondWorldGen, at: Vector2, radius: float) -> float:
	var here := gen.height_at(at.x, at.y)
	var low := here
	var rim := INF
	for k in 12:
		var d := Vector2.from_angle(k * TAU / 12.0)
		low = minf(low, gen.height_at(at.x + d.x * radius * 0.45, at.y + d.y * radius * 0.45))
		rim = minf(rim, gen.height_at(at.x + d.x * radius * 1.35, at.y + d.y * radius * 1.35))
	var level := rim - 0.04
	if level < low + 0.18 or level > low + 2.5:
		return NAN
	return level


## The same, read all the way round and off the ground as it is drawn: twelve places on the rim miss the dips
## between them, and there the sheet hung out over the slope and ended in a cut line.
static func pool_level_true(gen: BeyondWorldGen, at: Vector2, radius: float, places: int) -> float:
	var rim := INF
	for k in places:
		var p := at + Vector2.from_angle(k * TAU / places) * radius * 1.35
		rim = minf(rim, gen.drawn_height_at(p.x, p.y))
	return rim - 0.06


## How much water (square metres) such a pool shows, 0 where it is too shallow or too little of it wet.
static func pool_water(gen: BeyondWorldGen, at: Vector2, radius: float, level: float) -> float:
	var low := INF
	var wet := 0
	for k in 40:      # spread evenly over the sheet
		var p := at + Vector2.from_angle(k * 2.39996) * radius * 1.35 * sqrt((k + 0.5) / 40.0)
		var h := gen.drawn_height_at(p.x, p.y)
		low = minf(low, h)
		if h < level - 0.05:
			wet += 1
	return PI * pow(radius * 1.35, 2.0) * wet / 40.0 if wet >= 12 and level > low + 0.25 else 0.0


## The best pool the ground holds within 20 m of a spot: [centre, radius, level], or [] if it would run out
## everywhere. `free` says whether a pool may lie there (centre, radius).
static func pool_near(gen: BeyondWorldGen, spot: Vector2, free: Callable) -> Array:
	var best := []
	var most := 0.0
	var region := gen.biome_at(spot.x, spot.y)
	for ring in 6:
		for k in maxi(ring * 6, 1):
			var at := spot + Vector2.from_angle(k * TAU / maxi(ring * 6, 1)) * ring * 4.0
			if gen.biome_at(at.x, at.y) != region:      # no ice in the green vale
				continue
			for r: float in [13.0, 10.0, 8.0, 6.5, 5.0, 4.0]:
				if PI * pow(r * 1.35, 2.0) <= most:      # could not beat it even full
					break
				var level := pool_level_true(gen, at, r, 16)      # a quick look first
				if pool_water(gen, at, r, level) <= most:
					continue
				level = pool_level_true(gen, at, r, 360)
				var water := pool_water(gen, at, r, level)
				if water > most and free.call(at, r):
					most = water
					best = [at, r, level]
	return best


## A few pool spots in a region, for pictures.
static func pool_spots(gen: BeyondWorldGen, biome: int, count: int) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var tries := 0
	var hits := 0
	for k in 60000:
		var q := Vector2(rng.randf_range(-1900, 1900), rng.randf_range(-1900, 1650))
		if gen.biome_at(q.x, q.y) != biome or gen.height_at(q.x, q.y) < 0.6:
			continue
		tries += 1
		if not is_nan(pool_level(gen, q, 9.0)):
			hits += 1
			if out.size() < count:
				out.append(q)
	print("pool hollows: %d of %d spots" % [hits, tries])
	return out
