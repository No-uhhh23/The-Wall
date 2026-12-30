extends RefCounted
## Small garden plants with real stems, leaves and petals: bushes by the door,
## flowers, lavender, ivy on walls, hanging baskets, window boxes, pot plants
## and drying bundles. Each kind has a few variants, built once and shared.
##
##   var h := Herbs.new()
##   h.add("flowers", Transform3D(...), Herbs.petal(rng))
##   h.commit(parent)      # one MultiMesh per kind and variant (a handful shares one variant)
##
## Foot at the origin, +Y up. "ivy" grows in the XY plane and faces +Z;
## "trail" and "bundle" hang down from the origin.

const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const SHADER := preload("res://art/shaders/herbs.gdshader")
const FarVersions := preload("res://scripts/essentials/far_versions.gd")
const VARIANTS := 3
const RANGE := {"ivy": 140.0, "ivy_wall": 140.0, "bush": 110.0, "reeds": 95.0, "iris": 80.0}   # others 70
const SHADE := {"bush": 45.0}      # others 22
const PETALS := [Color(0.95, 0.62, 0.72), Color(0.98, 0.8, 0.32), Color(0.93, 0.92, 0.86), Color(0.62, 0.5, 0.86),
	Color(0.9, 0.42, 0.28), Color(0.52, 0.62, 0.92)]

static var _meshes := {}
static var _mat: ShaderMaterial

var _list := {}     # "kind variant" -> [[Transform3D, Color], ...]


static func petal(rng: RandomNumberGenerator) -> Color:
	return PETALS[rng.randi() % PETALS.size()]


func add(kind: String, xf: Transform3D, tint := Color(0.95, 0.62, 0.72)) -> void:
	var v := absi(hash(xf.origin.snapped(Vector3.ONE * 0.01))) % (1 if kind == "ivy_wall" else VARIANTS)      # (on a wall patch overlaps patch, so one shape will do)
	var key := "%s %d" % [kind, v]
	if not _list.has(key):
		_list[key] = []
	_list[key].append([xf, tint])


## What grows all over the town goes into squares, or every leaf of it is drawn (and throws its shadow)
## wherever you stand. A house's own plants are close together and stay as they are.
func _split() -> void:
	const CELL := 46.0
	for key: String in _list.keys():
		var box := AABB((_list[key][0][0] as Transform3D).origin, Vector3.ZERO)
		for e: Array in _list[key]:
			box = box.expand((e[0] as Transform3D).origin)
		if maxf(box.size.x, box.size.z) < CELL * 1.5:
			continue
		for e: Array in _list[key]:
			var at: Vector3 = (e[0] as Transform3D).origin
			var sq := "%s %d %d" % [key, floori(at.x / CELL), floori(at.z / CELL)]
			if not _list.has(sq):
				_list[sq] = []
			_list[sq].append(e)
		_list.erase(key)


## A handful of one kind shares one shape: each shape is two draws of its own (plants and their shadow), and
## turned and sized as they are, nobody tells five of the same daisies apart.
func _few() -> void:
	var kinds := {}
	for key: String in _list:
		var part := key.split(" ", true, 2)
		kinds.get_or_add(part[0] + ("" if part.size() < 3 else " " + part[2]), []).append(key)
	for keys: Array in kinds.values():
		var all := 0
		var most: String = keys[0]
		for key: String in keys:
			all += _list[key].size()
			if _list[key].size() > _list[most].size():
				most = key
		if all > (6 if most.begins_with("ivy") else 15):
			continue
		for key: String in keys:
			if key != most:
				_list[most].append_array(_list[key])
				_list.erase(key)


func is_empty() -> bool:
	return _list.is_empty()


func commit(parent: Node) -> void:
	if _list.is_empty():
		return
	_split()
	_few()
	var root := Node3D.new()
	root.name = "Herbs"
	parent.add_child(root)
	for key: String in _list:
		var kind := key.get_slice(" ", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true      # the Compatibility renderer draws them black without
		mm.mesh = mesh(kind, int(key.get_slice(" ", 1)))
		mm.instance_count = _list[key].size()
		for i in _list[key].size():
			Strewn.at(mm, i, _list[key][i][0])
			Strewn.tint(mm, i, Color.WHITE)
			var tint: Color = _list[key][i][1]
			tint.a = 0.0 if kind.begins_with("ivy") else 1.0        # (what climbs a wall doesn't lie down when you pass)
			Strewn.data(mm, i, tint)
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = material()
		mmi.visibility_range_end = RANGE.get(kind, 70.0)
		mmi.visibility_range_end_margin = 6.0
		root.add_child(mmi)
		# their shadow is only seen from close by
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if kind == "ivy_wall":
			continue      # flat on its wall, with its own dark behind it
		var shade := mmi.duplicate() as MultiMeshInstance3D
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_end = SHADE.get(kind, 22.0) + Strewn.box(mm).size.length() * 0.5
		shade.visibility_range_end_margin = 0.0
		root.add_child(shade)
	_list.clear()


static func material() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		preload("res://scripts/plants/plant_wake.gd").join(_mat)
	return _mat


static func mesh(kind: String, variant: int) -> ArrayMesh:
	var key := "%s %d" % [kind, variant]
	if not _meshes.has(key):
		var g := Grower.new()
		g.rng.seed = hash(key)
		g.call(kind)
		_meshes[key] = g.finish()
	return _meshes[key]


## A plant from the herb garden with its petals dyed, for a material that knows only vertex colours.
static func dyed(kind: String, variant: int, tint: Color, mat: Material) -> ArrayMesh:
	var a := mesh(kind, variant).surface_get_arrays(0)
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	for i in c.size():
		var t := c[i].a
		c[i] = c[i].lightened(0.16 * (1.0 - t))   # out in the sun the greens stand paler
		c[i] = Color(c[i].r * lerpf(1.0, tint.r, t), c[i].g * lerpf(1.0, tint.g, t), c[i].b * lerpf(1.0, tint.b, t))
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = null
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	m.surface_set_material(0, mat)
	return m


class Grower:
	var rng := RandomNumberGenerator.new()
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()     # rgb, a = how much of the petal tint
	var uv := PackedVector2Array()  # along the leaf, how loosely it hangs
	var heart := Vector3(0, 0.1, 0) # light falls on the plant as a round thing

	const GREENS := [Color(0.25, 0.42, 0.16), Color(0.33, 0.49, 0.19), Color(0.42, 0.55, 0.24), Color(0.22, 0.36, 0.2)]

	func finish() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		var m := ArrayMesh.new()
		FarVersions.add_surface(m, a, true, 0.33)      # (with fewer leaves than that, ivy no longer covers its wall)
		return m

	func _p(p: Vector3, nrm: Vector3, col: Color, t: float, loose: float) -> void:
		v.append(p)
		n.append((nrm * 0.55 + (p - heart).normalized() * 0.6).normalized())
		c.append(col)
		uv.append(Vector2(t, loose))

	func _green(light := 0.0) -> Color:
		var g: Color = GREENS[rng.randi() % GREENS.size()]
		g = g.lerp(Color(0.6, 0.68, 0.3), light) * rng.randf_range(0.85, 1.15)
		g.a = 0.0
		return g

	## A leaf with a folded rib and a drooping tip: four triangles.
	func leaf(at: Vector3, dir: Vector3, up: Vector3, length: float, width: float, col: Color, droop := 0.25, loose := 0.5) -> void:
		dir = dir.normalized()
		var side := dir.cross(up)
		if side.length() < 0.05:
			side = dir.cross(Vector3.RIGHT)
		side = side.normalized()
		var top := side.cross(dir).normalized()
		var m1 := at + dir * length * 0.38 - top * length * 0.02
		var tip := at + dir * length - Vector3(0, 1, 0) * length * droop
		var l1 := m1 + side * width * 0.5 + top * width * 0.16
		var r1 := m1 - side * width * 0.5 + top * width * 0.16
		var dark := col * 0.72
		dark.a = col.a
		var lit := col * 1.12
		lit.a = col.a
		var nl := (top - side * 0.35).normalized()
		var nr := (top + side * 0.35).normalized()
		var parts := [[at, l1, m1, nl], [l1, tip, m1, nl], [at, m1, r1, nr], [m1, tip, r1, nr]]
		if width > length * 0.5:
			# a broad leaf: rounder, with a second pair of corners
			var m2 := at + dir * length * 0.7 - Vector3(0, 1, 0) * length * droop * 0.45
			var l2 := m2 + side * width * 0.36 + top * width * 0.1
			var r2 := m2 - side * width * 0.36 + top * width * 0.1
			l1 = at + dir * length * 0.24 + side * width * 0.46 + top * width * 0.14
			r1 = at + dir * length * 0.24 - side * width * 0.46 + top * width * 0.14
			parts = [[at, l1, m1, nl], [l1, l2, m1, nl], [m1, l2, m2, nl], [l2, tip, m2, nl],
				[at, m1, r1, nr], [r1, m1, r2, nr], [m1, m2, r2, nr], [r2, m2, tip, nr]]
		for q: Array in parts:
			for k in 3:
				var p: Vector3 = q[k]
				_p(p, q[3], dark if p == at or p == m1 else lit, 0.0 if p == at else (1.0 if p == tip else 0.5), loose if p != at else loose * 0.6)

	## A thin three-sided stem along the points.
	func stem(pts: Array, r: float, col: Color, loose := 0.5) -> void:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var d := (b - a).normalized()
			var x := d.cross(Vector3(0.3, 0.1, 1.0)).normalized()
			var y := d.cross(x)
			var ra := r * (1.0 - 0.5 * i / (pts.size() - 1))
			var rb := r * (1.0 - 0.5 * (i + 1.0) / (pts.size() - 1))
			var la := loose * i / (pts.size() - 1)
			var lb := loose * (i + 1.0) / (pts.size() - 1)
			for k in 3:
				var o0 := x * cos(TAU * k / 3.0) + y * sin(TAU * k / 3.0)
				var o1 := x * cos(TAU * (k + 1) / 3.0) + y * sin(TAU * (k + 1) / 3.0)
				_p(a + o0 * ra, o0, col, 0, la)
				_p(b + o0 * rb, o0, col, 0, lb)
				_p(b + o1 * rb, o1, col, 0, lb)
				_p(a + o0 * ra, o0, col, 0, la)
				_p(b + o1 * rb, o1, col, 0, lb)
				_p(a + o1 * ra, o1, col, 0, la)

	## An open flower: petals round a raised middle.
	func bloom(at: Vector3, face: Vector3, r: float, petals: int, loose := 1.0, cup := 0.35) -> void:
		face = face.normalized()
		var x := face.cross(Vector3(0.2, 0.3, 1.0)).normalized()
		var y := face.cross(x)
		var off := rng.randf() * TAU
		var shade := rng.randf_range(0.82, 1.1)
		for k in petals:
			var a := off + TAU * k / petals
			var d := x * cos(a) + y * sin(a)
			var s := x * -sin(a) + y * cos(a)
			var w := r * 2.6 / petals
			var m := at + d * r * 0.62 + face * r * cup * 0.7
			var t := at + d * r + face * r * cup * rng.randf_range(0.5, 1.2)
			var inner := Color(0.7, 0.7, 0.7, 1.0) * shade
			inner.a = 1.0
			var outer := Color(1, 1, 1, 1.0) * shade
			outer.a = 1.0
			for q: Array in [[at, m + s * w, m - s * w], [m + s * w, t, m - s * w]]:
				for p: Vector3 in q:
					_p(p, face, inner if p == at else outer, 0.8, loose)
		for k in 5:
			var a0 := TAU * k / 5.0
			var a1 := TAU * (k + 1) / 5.0
			var yellow := Color(0.86, 0.62, 0.16, 0.0)
			_p(at + face * r * 0.24, face, yellow * 1.15 * Color(1, 1, 1, 0), 0.8, loose)
			_p(at + (x * cos(a1) + y * sin(a1)) * r * 0.26 + face * r * 0.08, face, yellow, 0.8, loose)
			_p(at + (x * cos(a0) + y * sin(a0)) * r * 0.26 + face * r * 0.08, face, yellow, 0.8, loose)

	func _out(a: float, rise: float) -> Vector3:
		return Vector3(cos(a), rise, sin(a)).normalized()

	## A round garden bush: woody stems that fork, leaves all the way up them,
	## and flowers at some of the ends. About 0.7 m across.
	func bush() -> void:
		heart = Vector3(0, 0.22, 0)
		var wood := Color(0.3, 0.22, 0.14, 0.0)
		for s in 11:
			var a := TAU * s / 11.0 + rng.randf_range(-0.25, 0.25)
			var rise := [0.5, 1.2, 2.6][s % 3] * rng.randf_range(0.85, 1.2) as float
			var d := _out(a, rise)
			var length := rng.randf_range(0.36, 0.48)
			var p1 := d * length * 0.5 + Vector3(0, 0.03, 0)
			var p2 := d * length + Vector3(0, 0.05, 0)
			stem([Vector3(cos(a) * 0.03, 0, sin(a) * 0.03), p1, p2], 0.011, wood, 0.5)
			for f in 2:
				var d2 := (d + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(-0.1, 0.6), rng.randf_range(-0.8, 0.8))).normalized()
				var tip := p1 + d2 * length * 0.55
				stem([p1, tip], 0.006, wood, 0.7)
				_spray(p1, tip, 9)
			_spray(p1.lerp(Vector3.ZERO, 0.3), p2, 12)
			if s % 3 != 0:
				bloom(p2 + d * 0.02 + Vector3(0, 0.02, 0), d + Vector3(0, 0.5, 0), rng.randf_range(0.032, 0.046), 6, 0.9, 0.3)

	func _spray(a: Vector3, b: Vector3, count: int) -> void:
		var d := (b - a).normalized()
		for k in count:
			var t := (k + 0.6) / count
			var ang := k * 2.4 + rng.randf() * 0.5
			var x := d.cross(Vector3(0.2, 0.9, 0.3)).normalized()
			var o := (x * cos(ang) + d.cross(x) * sin(ang)) * 0.9 + d * 0.6 + Vector3(0, 0.25, 0)
			leaf(a.lerp(b, t), o, Vector3.UP, rng.randf_range(0.095, 0.135), rng.randf_range(0.054, 0.074), _green(t * 0.35), 0.2, 0.4 + t * 0.5)

	## A clump of daisies: leaves at the foot, flowers on their own stems.
	func flowers() -> void:
		heart = Vector3(0, 0.08, 0)
		for k in 22:
			var a := rng.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.14)
			leaf(o, _out(a, rng.randf_range(0.7, 1.8)), Vector3.UP, rng.randf_range(0.14, 0.24), 0.04, _green(0.1), 0.35, 0.4)
		for k in 9:
			var a := TAU * k / 9.0 + rng.randf() * 0.5
			var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.01, 0.13)
			var h := rng.randf_range(0.22, 0.4)
			var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.04, 0.13)
			var top := o + lean + Vector3(0, h, 0)
			stem([o, o + lean * 0.35 + Vector3(0, h * 0.55, 0), top], 0.005, _green(0.2), 1.0)
			leaf(o + lean * 0.3 + Vector3(0, h * 0.45, 0), _out(a + 1.5, 0.8), Vector3.UP, 0.09, 0.025, _green(0.2), 0.2, 0.6)
			bloom(top, Vector3(cos(a) * 0.5, 1.0, sin(a) * 0.5), rng.randf_range(0.042, 0.06), 8, 1.0, 0.12)

	## Wild flowers of the open land, few stems and light on triangles.
	## Buttercups: glossy cups on forked, hairy-thin stems over cut leaves.
	func meadow() -> void:
		_foot_leaves(7, 0.045, 0.16)
		for k in rng.randi_range(3, 5):
			var top := _wild_stem(k, 0.24, 0.46)
			bloom(top[0], top[1], rng.randf_range(0.032, 0.045), 5, 1.0, 0.75)
			if rng.randf() < 0.5:   # a bud still shut
				var b: Vector3 = top[0] + Vector3(rng.randf_range(-0.06, 0.06), -rng.randf_range(0.03, 0.08), rng.randf_range(-0.06, 0.06))
				leaf(b, Vector3(0, 1, 0), Vector3(1, 0, 0), 0.03, 0.022, Color(0.85, 0.85, 0.85, 1.0), 0.0, 1.0)

	## Ox-eye daisies: many narrow petals round a fat yellow middle.
	func daisy() -> void:
		_foot_leaves(6, 0.035, 0.2)
		for k in rng.randi_range(2, 4):
			var top := _wild_stem(k, 0.28, 0.52)
			bloom(top[0], top[1], rng.randf_range(0.05, 0.068), rng.randi_range(10, 12), 1.0, rng.randf_range(-0.1, 0.12))

	## Bellflowers: a stem that arches over, with bells hanging in a row.
	func bells() -> void:
		_foot_leaves(6, 0.03, 0.22)
		for k in rng.randi_range(2, 3):
			var a := TAU * k / 3.0 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(0.34, 0.55)
			var pts := [d * 0.02, d * h * 0.1 + Vector3(0, h * 0.6, 0), d * h * 0.3 + Vector3(0, h * 0.95, 0), d * h * 0.62 + Vector3(0, h * 0.92, 0)]
			stem(pts, 0.005, _green(0.15), 0.9)
			for j in 5:
				var t := j / 4.0
				var p: Vector3 = (pts[1] as Vector3).lerp(pts[2], t * 2.0) if t < 0.5 else (pts[2] as Vector3).lerp(pts[3], t * 2.0 - 1.0)
				var r := lerpf(0.026, 0.015, t)
				var hang := p + d.cross(Vector3.UP) * (0.022 if j % 2 else -0.022) - Vector3(0, 0.012, 0)
				_bell(hang, r)

	## Poppies: a few big silky cups on hairy stems, one of them still nodding shut.
	func poppy() -> void:
		_foot_leaves(6, 0.05, 0.19)
		for k in rng.randi_range(2, 4):
			var top := _wild_stem(k, 0.3, 0.6)
			bloom(top[0], top[1], rng.randf_range(0.055, 0.08), 4, 1.0, rng.randf_range(0.5, 0.95))
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * 0.05
		var h := rng.randf_range(0.26, 0.36)
		var end := o * 2.2 + Vector3(0, h, 0)
		stem([o, o * 1.6 + Vector3(0, h * 1.05, 0), end], 0.004, _green(0.2), 1.0)
		leaf(end + Vector3(0, 0.005, 0), Vector3(0, -1, 0), Vector3(1, 0, 0), 0.045, 0.03, _green(0.1), 0.0, 1.0)

	## Cow parsley: a branching stem that carries flat plates of tiny flowers.
	func umbel() -> void:
		_foot_leaves(8, 0.03, 0.26)
		for k in rng.randi_range(1, 3):
			var top := _wild_stem(k, 0.42, 0.85)
			var at: Vector3 = top[0]
			var wide := rng.randf_range(0.07, 0.12)
			for j in 8:
				var a := j * 2.4 + rng.randf() * 0.4
				var r := wide * sqrt((j + 0.4) / 8.0)
				var p := at + Vector3(cos(a) * r, 0.075 - r * 0.25, sin(a) * r)
				stem([at, p], 0.0028, _green(0.25), 1.0)
				var off := rng.randf() * TAU
				var white := Color(1, 1, 1, 1) * rng.randf_range(0.82, 1.08)
				white.a = 1.0
				for e in 4:
					var b := off + TAU * e / 4.0
					for q: Vector3 in [Vector3(0, 0.012, 0), Vector3(cos(b), 0, sin(b)) * 0.034, Vector3(cos(b + 1.1), 0.1, sin(b + 1.1)) * 0.03]:
						_p(p + q, Vector3.UP, white, 0.8, 1.0)

	## Foxglove, lupin, mullein: one tall candle or two, thick below and in bud at the tip.
	func spire() -> void:
		_foot_leaves(8, 0.075, 0.26)
		for k in rng.randi_range(1, 2):
			var a := rng.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * 0.07 * k
			var h := rng.randf_range(0.6, 1.0) * (1.0 - 0.28 * k)
			var top := o + Vector3(rng.randf_range(-0.09, 0.09), h, rng.randf_range(-0.09, 0.09))
			stem([o, o.lerp(top, 0.5) + Vector3(0.01, 0, 0), top], 0.007, _green(0.15), 0.9)
			for j in 22:
				var t := j / 21.0
				var b := j * 2.4 + rng.randf() * 0.3
				var out := Vector3(cos(b), lerpf(-0.35, 0.9, t), sin(b))
				var bud := 1.0 - 0.62 * t
				leaf(o.lerp(top, 0.42 + 0.58 * t), out, Vector3.UP, 0.1 * bud, 0.075 * bud, Color(1, 1, 1, 1) * rng.randf_range(0.8, 1.06) if t < 0.93 else _green(0.3), 0.15, 1.0)
			for j in 3:
				leaf(o.lerp(top, 0.1 + 0.1 * j), _out(j * 2.4 + a, 0.6), Vector3.UP, 0.15 - 0.03 * j, 0.045, _green(0.1), 0.3, 0.5)

	## Round heads on bare stems: clover, thrift, knapweed.
	func globe() -> void:
		_foot_leaves(9, 0.032, 0.17)
		for k in rng.randi_range(3, 6):
			var top := _wild_stem(k, 0.14, 0.42)
			var at: Vector3 = top[0]
			var r := rng.randf_range(0.026, 0.042)
			for j in 13:
				var y := 1.0 - 1.55 * (j + 0.5) / 13.0
				var b := j * 2.4
				var d := Vector3(cos(b) * sqrt(1.0 - y * y), y, sin(b) * sqrt(1.0 - y * y))
				leaf(at + d * r * 0.3, d, Vector3(0.2, 1, 0.1), r * rng.randf_range(0.85, 1.15), r * 0.55, Color(1, 1, 1, 1) * (0.78 + 0.3 * (y * 0.5 + 0.5)), 0.0, 1.0)

	## A mat of tiny flowers close to the ground: speedwell, thyme, chickweed.
	func carpet() -> void:
		heart = Vector3(0, -0.15, 0)
		for k in 26:
			var a := k * 2.4 + rng.randf() * 0.5
			var o := Vector3(cos(a), 0, sin(a)) * 0.062 * sqrt(float(k)) * rng.randf_range(0.8, 1.2)
			leaf(o - Vector3(0, 0.01, 0), _out(rng.randf() * TAU, rng.randf_range(0.6, 1.6)), Vector3.UP, rng.randf_range(0.06, 0.11), 0.034, _green(0.1), 0.2, 0.3)
			if k % 5 != 4:
				bloom(o + Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(0.06, 0.12), rng.randf_range(-0.03, 0.03)), Vector3(cos(a) * 0.4, 1.0, sin(a) * 0.4), rng.randf_range(0.018, 0.029), 4, 0.6, 0.15)

	## No flowers, only leaves. Plantain and dock: broad leaves lying in a ring, a few brown candles.
	func dock() -> void:
		heart = Vector3(0, -0.05, 0)
		for k in 10:
			var a := k * 2.4 + rng.randf() * 0.5
			leaf(Vector3(cos(a), 0, sin(a)) * 0.02, _out(a, rng.randf_range(0.25, 1.3)), Vector3.UP, rng.randf_range(0.16, 0.32), rng.randf_range(0.085, 0.13), _green(rng.randf() * 0.25), 0.35, 0.3)
		for k in rng.randi_range(0, 3):
			var a := rng.randf() * TAU
			var top := Vector3(cos(a) * 0.1, rng.randf_range(0.26, 0.42), sin(a) * 0.1)
			stem([Vector3.ZERO, top * 0.6, top], 0.005, _green(0.3), 0.8)
			stem([top, top + Vector3(0, 0.07, 0)], 0.012, Color(0.42, 0.29, 0.17, 0.0), 1.0)

	## Nettles and mint: upright stems with pairs of leaves, each pair turned across the last.
	func nettle() -> void:
		heart = Vector3(0, 0.12, 0)
		for k in rng.randi_range(4, 6):
			var a := k * 2.4 + rng.randf()
			var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.15)
			var h := rng.randf_range(0.26, 0.56)
			var top := o * 1.5 + Vector3(0, h, 0)
			stem([o, top], 0.005, _green(), 0.8)
			for j in 6:
				var t := 0.2 + 0.8 * j / 5.0
				var b := a + j * PI * 0.5
				for s: float in [0.0, PI]:
					leaf(o.lerp(top, t), _out(b + s, 0.3 + t * 0.6), Vector3.UP, 0.105 * (1.2 - 0.65 * t), 0.05 * (1.2 - 0.6 * t), _green(t * 0.35), 0.35, 0.4 + 0.4 * t)

	## Tufts of tall grass, bowed outward, some blades gone to straw.
	func tussock() -> void:
		heart = Vector3(0, 0.05, 0)
		for k in 30:
			_grass_blade(k, 0.05, rng.randf_range(0.26, 0.6), rng.randf_range(0.2, 0.75), rng.randf_range(0.010, 0.018))

	## Oat grass: a small tuft and long stalks bowed under loose ears.
	func plume() -> void:
		heart = Vector3(0, 0.05, 0)
		for k in 15:
			_grass_blade(k, 0.045, rng.randf_range(0.2, 0.42), rng.randf_range(0.3, 0.8), 0.014)
		for k in rng.randi_range(5, 7):
			var a := k * 2.4 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(0.5, 0.85)
			var bow := h * rng.randf_range(0.15, 0.45)
			var pts := [d * 0.03, d * (0.03 + bow * 0.25) + Vector3(0, h * 0.55, 0), d * (0.03 + bow * 0.6) + Vector3(0, h * 0.85, 0), d * (0.03 + bow) + Vector3(0, h * 0.96, 0)]
			var straw := Color(0.72, 0.62, 0.36, 0.0) * rng.randf_range(0.85, 1.1)
			straw.a = 0.0
			stem(pts, 0.004, straw * 0.85, 0.9)
			for j in 9:
				var t := j / 8.0
				var p: Vector3 = (pts[1] as Vector3).lerp(pts[2], t * 2.0) if t < 0.5 else (pts[2] as Vector3).lerp(pts[3], t * 2.0 - 1.0)
				leaf(p, Vector3(cos(a + j * 2.0) * 0.6, -0.7, sin(a + j * 2.0) * 0.6), Vector3.UP, 0.05, 0.014, straw, 0.1, 1.0)

	func _grass_blade(k: int, room: float, h: float, bow: float, w: float) -> void:
		var a := k * 2.4 + rng.randf() * 0.7
		var d := Vector3(cos(a), 0, sin(a))
		var o := d * room * sqrt(k * 0.12) - Vector3(0, 0.02, 0)
		var side := Vector3(-d.z, 0, d.x) * w
		var col := _green(rng.randf() * 0.4).lerp(Color(0.68, 0.60, 0.32, 0.0), pow(rng.randf(), 3.0))
		var was := [o - side, o + side, 0.0]
		for j in range(1, 4):
			var t := j / 3.0
			var mid := o + Vector3(0, h * (t - 0.28 * bow * t * t * t), 0) + d * h * bow * t * t
			var s := side * float([1.0, 0.95, 0.65, 0.0][j])
			var up := (d * 0.4 + Vector3.UP).normalized()
			var quad := [[was[0], was[2]], [was[1], was[2]], [mid + s, t]]
			if j < 3:
				quad.append_array([[was[0], was[2]], [mid + s, t], [mid - s, t]])
			for q: Array in quad:
				_p(q[0], up, col * Color(0.62 + 0.5 * q[1], 0.62 + 0.5 * q[1], 0.62 + 0.5 * q[1], 1.0), q[1], q[1])
			was = [mid - s, mid + s, t]

	func _bell(at: Vector3, r: float) -> void:
		var off := rng.randf()
		for e in 5:
			var a0 := TAU * (e + off) / 5.0
			var a1 := TAU * (e + 1 + off) / 5.0
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var hi := Color(0.72, 0.72, 0.72, 1.0)
			var lo := Color(1.05, 1.05, 1.05, 1.0)
			var b0 := at + d0 * r * 0.8 - Vector3(0, r * 1.7, 0)
			var b1 := at + d1 * r * 0.8 - Vector3(0, r * 1.7, 0)
			var lip := at + (d0 + d1).normalized() * r * 1.35 - Vector3(0, r * 2.3, 0)
			for q: Array in [[at, b1, b0], [b0, b1, lip]]:
				for p: Vector3 in q:
					_p(p, (d0 + d1).normalized(), hi if p == at else lo, 0.8, 1.0)

	func _foot_leaves(count: int, width: float, length: float) -> void:
		heart = Vector3(0, 0.05, 0)
		for k in count:
			var a := k * 2.4 + rng.randf()
			leaf(Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.07) - Vector3(0, 0.02, 0), _out(a, rng.randf_range(0.5, 1.7)), Vector3.UP, length * rng.randf_range(0.7, 1.2), width, _green(0.12), 0.4, 0.4)

	## One flowering stem with a leaf half way: [its tip, the way the flower looks].
	func _wild_stem(k: int, low: float, high: float) -> Array:
		var a := k * 2.4 + rng.randf_range(-0.4, 0.4)
		var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.01, 0.1)
		var h := rng.randf_range(low, high)
		var lean := Vector3(cos(a), 0, sin(a)) * h * rng.randf_range(0.05, 0.4)
		var top := o + lean + Vector3(0, h, 0)
		stem([o, o + lean * 0.3 + Vector3(0, h * 0.55, 0), top], 0.005, _green(0.2), 1.0)
		leaf(o + lean * 0.25 + Vector3(0, h * 0.4, 0), _out(a + 1.7, 0.9), Vector3.UP, 0.1, 0.022, _green(0.2), 0.2, 0.6)
		return [top, Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45)]

	## Lavender and its like: many thin stems, little flowers up the top half.
	func spikes() -> void:
		heart = Vector3(0, 0.12, 0)
		for k in 16:
			var a := rng.randf() * TAU
			leaf(Vector3(cos(a), 0, sin(a)) * 0.06, _out(a, rng.randf_range(0.8, 2.2)), Vector3.UP, rng.randf_range(0.16, 0.24), 0.018, _green(0.25), 0.15, 0.4)
		for k in 13:
			var a := TAU * k / 13.0 + rng.randf() * 0.4
			var d := _out(a, rng.randf_range(1.8, 4.5))
			var h := rng.randf_range(0.34, 0.5)
			var o := Vector3(cos(a), 0, sin(a)) * 0.05
			stem([o, o + d * h * 0.6, o + d * h], 0.004, _green(0.2), 1.0)
			for j in 9:
				var t := 0.55 + 0.45 * j / 8.0
				var ang := j * 2.4
				var out := Vector3(cos(ang), 0.5, sin(ang)).normalized()
				leaf(o + d * h * t, out, Vector3.UP, 0.034 * (1.25 - t * 0.5), 0.024, Color(1, 1, 1, 1) * rng.randf_range(0.8, 1.05), 0.0, 1.0)

	## One foot of a window box: packed leaves, flowers, and a bit hanging over
	## the front (+Z). About 0.3 m wide.
	func box() -> void:
		heart = Vector3(0, -0.05, -0.05)
		for k in 26:
			var a := rng.randf() * TAU
			leaf(Vector3(rng.randf_range(-0.14, 0.14), 0, rng.randf_range(-0.06, 0.08)), _out(a, rng.randf_range(0.5, 1.8)), Vector3.UP, rng.randf_range(0.07, 0.13), 0.048, _green(0.15), 0.25, 0.4)
		for k in 6:
			var p := Vector3(-0.13 + 0.052 * k + rng.randf_range(-0.02, 0.02), rng.randf_range(0.09, 0.16), rng.randf_range(-0.03, 0.09))
			stem([Vector3(p.x, 0, 0), p], 0.004, _green(), 0.6)
			bloom(p, Vector3(rng.randf_range(-0.4, 0.4), 0.8, 0.7), rng.randf_range(0.03, 0.043), 6, 0.6, 0.25)
		for k in 2:
			_vine(Vector3(-0.07 + 0.14 * k, 0.01, 0.1), Vector3(rng.randf_range(-0.2, 0.2), 0, 0.5), rng.randf_range(0.18, 0.34))

	## A hanging strand with pairs of leaves.
	func _vine(at: Vector3, out: Vector3, length: float, flower := 0.0) -> void:
		var pts := []
		var p := at
		var d := out + Vector3(0, 0.2, 0)
		var steps := maxi(4, int(length / 0.055))
		for k in steps + 1:
			pts.append(p)
			d = d.lerp(Vector3(sin(k * 0.9 + at.x * 9.0) * 0.25, -1.0, 0), 0.38)
			p += d.normalized() * length / steps
		stem(pts, 0.004, Color(0.3, 0.36, 0.16, 0.0), 1.0)
		for k in range(1, steps + 1):
			var t := float(k) / steps
			for s in [-1.0, 1.0]:
				leaf(pts[k], Vector3(s, -0.35, 0.5 + rng.randf_range(-0.4, 0.4)), Vector3(0, 0.3, 1), 0.062 * (1.2 - t * 0.5), 0.042, _green(0.15), 0.1, t)
			if rng.randf() < flower:
				bloom(pts[k] + Vector3(0, 0, 0.02), Vector3(0, -0.2, 1), 0.026, 5, t)

	## A stand of reeds at the water's edge, half as wide as it is tall: long blades that bend over at the tip,
	## and a few stalks with their brown heads.
	func reeds() -> void:
		heart = Vector3(0, 0.3, 0)
		for k in 26:
			var a := k * 2.4 + rng.randf() * 0.6
			var o := Vector3(cos(a), 0, sin(a)) * 0.05 * sqrt(float(k)) - Vector3(0, 0.08, 0)
			var h := rng.randf_range(0.55, 1.25)
			var bow := Vector3(cos(a), 0, sin(a)) * h * rng.randf_range(0.08, 0.42)
			var side := Vector3(-sin(a), 0, cos(a)) * rng.randf_range(0.011, 0.019)
			var col := _green(rng.randf() * 0.3).lerp(Color(0.62, 0.56, 0.28, 0.0), pow(rng.randf(), 2.5))
			var was: Array = []
			for j in 6:
				var t := j / 5.0
				var c0 := o + bow * t * t + Vector3(0, h * (t - 0.16 * t * t * t), 0)
				var w := side * (1.0 - pow(t, 2.2)) * (0.75 + 0.5 * sin(PI * minf(t * 1.5, 1.0)))
				var now := [c0 - w, c0 + w, t]
				if j > 0:
					var face := (now[0] - was[0]).cross(side).normalized() as Vector3
					if face.y < 0.0:
						face = -face
					for q: Array in [[was[0], was[2]], [was[1], was[2]], [now[1], t], [was[0], was[2]], [now[1], t], [now[0], t]]:
						_p(q[0], face, col * Color(0.75 + 0.35 * q[1], 0.75 + 0.35 * q[1], 0.75 + 0.35 * q[1], 1.0), q[1], q[1])
				was = now
		for k in rng.randi_range(2, 4):
			var a := rng.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.03, 0.15)
			var h := rng.randf_range(1.05, 1.4)
			var top := o + Vector3(cos(a), 0, sin(a)) * h * 0.09 + Vector3(0, h, 0)
			stem([o, o.lerp(top, 0.6), top], 0.006, _green(0.2), 0.9)
			var brown := Color(0.31, 0.19, 0.1, 0.0)
			var d := (top - o).normalized()
			stem([top - d * 0.24, top - d * 0.22, top - d * 0.1, top - d * 0.08], 0.021, brown, 0.95)
			stem([top - d * 0.08, top + d * 0.05], 0.004, Color(0.6, 0.5, 0.3, 0.0), 1.0)

	## Flag iris: a fan of sword leaves and two or three flowers with hanging falls.
	func iris() -> void:
		heart = Vector3(0, 0.15, 0)
		for k in 13:
			var a := k * 2.4 + rng.randf() * 0.4
			leaf(Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.09) - Vector3(0, 0.03, 0), _out(a, rng.randf_range(2.2, 5.0)), Vector3(cos(a), 0.3, sin(a)), rng.randf_range(0.42, 0.72), 0.04, _green(0.1), 0.18, 0.7)
		for k in rng.randi_range(2, 3):
			var a := k * 2.1 + rng.randf()
			var top := Vector3(cos(a) * 0.12, rng.randf_range(0.55, 0.78), sin(a) * 0.12)
			stem([Vector3(cos(a) * 0.03, 0, sin(a) * 0.03), top * Vector3(0.6, 0.6, 0.6), top], 0.006, _green(0.15), 0.8)
			for q in 3:
				var b := TAU * q / 3.0 + a
				var d := Vector3(cos(b), 0, sin(b))
				leaf(top, d + Vector3(0, 0.25, 0), Vector3.UP, 0.1, 0.052, Color(1, 1, 1, 1), 0.95, 0.9)
				leaf(top, d.rotated(Vector3.UP, 1.05) * 0.35 + Vector3(0, 1.0, 0), d, 0.075, 0.036, Color(1.12, 1.12, 1.12, 1), 0.1, 0.9)

	## Water lilies: pads lying on the water with a slit in each, and a flower or two.
	func lily() -> void:
		heart = Vector3(0, -0.4, 0)
		for k in 9:
			var a := k * 2.4 + rng.randf()
			var c0 := Vector3(cos(a), 0, sin(a)) * 0.24 * sqrt(float(k)) + Vector3(0, 0.012 + 0.004 * (k % 3), 0)
			var r := rng.randf_range(0.11, 0.21)
			var slit := rng.randf() * TAU
			var col := _green(rng.randf() * 0.2) * Color(0.9, 1.0, 0.85, 1.0)
			for j in 11:
				var a0 := slit + 0.16 + (TAU - 0.32) * j / 11.0
				var a1 := slit + 0.16 + (TAU - 0.32) * (j + 1) / 11.0
				var e0 := c0 + Vector3(cos(a0) * r, 0.012 * sin(a0 * 3.0 + k), sin(a0) * r)
				var e1 := c0 + Vector3(cos(a1) * r, 0.012 * sin(a1 * 3.0 + k), sin(a1) * r)
				_p(c0, Vector3.UP, col * Color(0.8, 0.8, 0.8, 1.0), 0.2, 0.0)
				_p(e1, Vector3.UP, col, 0.7, 0.0)
				_p(e0, Vector3.UP, col, 0.7, 0.0)
			if k % 4 == 1:
				var f := c0 + Vector3(r * 0.9, 0.05, 0)
				bloom(f, Vector3(0.1, 1, 0), 0.075, 9, 0.1, 1.1)
				bloom(f + Vector3(0, 0.012, 0), Vector3(0, 1, 0.1), 0.05, 7, 0.1, 1.5)

	## A strand on its own.
	func trail() -> void:
		heart = Vector3(0, -0.25, -0.2)
		_vine(Vector3.ZERO, Vector3(0, 0, 0.4), rng.randf_range(0.45, 0.6), 0.25)

	## A full hanging basket: goes in a bowl about 0.4 m across, rim at 0.
	func basket() -> void:
		heart = Vector3(0, -0.1, 0)
		for k in 46:
			var a := rng.randf() * TAU
			var o := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 0.17)
			leaf(o, _out(a, rng.randf_range(0.1, 1.8)), Vector3.UP, rng.randf_range(0.1, 0.16), 0.055, _green(0.15), 0.3, 0.5)
		for k in 13:
			var a := TAU * k / 13.0 + rng.randf() * 0.3
			var r := rng.randf_range(0.04, 0.2)
			var p := Vector3(cos(a) * r, 0.19 - r * 0.5, sin(a) * r)
			bloom(p, Vector3(cos(a) * r * 5.0, 0.8, sin(a) * r * 5.0), rng.randf_range(0.034, 0.05), 6, 0.6, 0.25)
		for k in 8:
			var a := TAU * k / 8.0
			_vine(Vector3(cos(a) * 0.17, 0, sin(a) * 0.17), Vector3(cos(a), 0, sin(a)) * 0.6, rng.randf_range(0.25, 0.5), 0.2)

	## A leafy pot plant with arching fronds, 0.5 m tall.
	func pot() -> void:
		heart = Vector3(0, 0.12, 0)
		for k in 15:
			var a := k * 2.4
			var rise: float = lerpf(2.8, 0.7, k / 14.0)
			var d := _out(a, rise)
			var length := rng.randf_range(0.36, 0.5)
			var pts := [Vector3(cos(a) * 0.04, 0, sin(a) * 0.04)]
			for j in range(1, 4):
				var t := j / 3.0
				pts.append(pts[0] + d * length * t - Vector3(0, 0.16 * t * t, 0))
			stem(pts, 0.006, _green(), 0.8)
			for j in range(1, 8):
				var t := j / 7.0
				var i := mini(int(t * 3.0), 2)
				var p: Vector3 = (pts[i] as Vector3).lerp(pts[i + 1], t * 3.0 - i)
				var side := d.cross(Vector3.UP).normalized()
				for s in ([-1.0, 1.0] if j < 7 else [0.0]):
					leaf(p, side * s + d * 0.7, Vector3.UP, 0.11 * (1.25 - t * 0.6), 0.04, _green(t * 0.3), 0.3, 0.3 + t * 0.6)

	## Half a square metre of ivy on a wall: creeping stems, leaves lying
	## over each other like scales, all turned to the light.
	func ivy() -> void:
		_climber(4, 120, 1.0)

	## The same for a whole castle wall, where patch overlaps patch: fewer and larger leaves,
	## and the dark behind them.
	func ivy_wall() -> void:
		_climber(2, 62, 1.3)
		var rim: Array[Vector3] = []
		for k in 9:
			var r := rng.randf_range(0.24, 0.38)
			rim.append(Vector3(cos(TAU * k / 9.0) * r, sin(TAU * k / 9.0) * r, 0.0))
		for k in 9:
			for p: Vector3 in [Vector3.ZERO, rim[(k + 1) % 9], rim[k]]:
				_p(p, Vector3(0, 0.3, 0.95), Color(0.15, 0.25, 0.11, 0.0), 0.0, 0.0)

	func _climber(stems: int, leaves: int, large: float) -> void:
		heart = Vector3(0, 0.2, -0.8)
		for s in stems:
			var p := Vector3(rng.randf_range(-0.28, 0.28), -0.42, 0.015)
			var pts := [p]
			for k in 7:
				p += Vector3(rng.randf_range(-0.1, 0.1), 0.1, 0)
				pts.append(p)
			stem(pts, 0.007, Color(0.27, 0.22, 0.14, 0.0), 0.0)
		for k in leaves:
			var q := Vector2(rng.randfn(0.0, 0.2), rng.randfn(0.0, 0.22))
			if absf(q.x) > 0.48 or absf(q.y) > 0.52:
				continue
			var a := rng.randf_range(-1.1, 1.1)
			var up := Vector3(rng.randf_range(-0.35, 0.35), 0.35, 1.0)
			leaf(Vector3(q.x, q.y, 0.03 + rng.randf() * 0.05), Vector3(sin(a), -cos(a), 0.25), up, rng.randf_range(0.1, 0.15) * large, rng.randf_range(0.09, 0.125) * large, _green(rng.randf() * 0.25), 0.0, 0.25)

	## Herbs tied up by the stalks to dry.
	func bundle() -> void:
		heart = Vector3(0, -0.1, 0)
		for k in 9:
			var a := TAU * k / 9.0
			var end := Vector3(cos(a) * 0.06, -rng.randf_range(0.2, 0.3), sin(a) * 0.06)
			stem([Vector3.ZERO, end * 0.4 * Vector3(0.5, 1, 0.5), end], 0.004, Color(0.45, 0.4, 0.2, 0.0), 0.5)
			for j in 5:
				var t := 0.4 + 0.6 * j / 4.0
				leaf(end * t, Vector3(cos(a + j), -0.9, sin(a + j)), Vector3(cos(a), 0.2, sin(a)), 0.06, 0.028, _green(0.3).lerp(Color(0.8, 0.8, 0.8, 1.0), 0.35), 0.0, 0.5)
