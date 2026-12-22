class_name LootModels
extends RefCounted
## Small hand-shaped 3D models for every piece of loot (LootCatalog), built
## from primitives on the shared toon shaders so they sit in the same painted
## light as the weapons. Used for the 256 px icons (tests/loot_icons.gd) and
## anywhere a loot item is shown in the world (LootCache keeps one on display).
##
##   LootModels.build(id)                      -> Node3D, about 1 unit tall
##   LootModels.build_shape(shape, c1, c2, glow)
##
## Style rules (art/STYLE_GUIDE.md): calm base colours, life from rim and
## specular; only magic glows (relics, crystals, enchanted trinkets).

static var _mats: Dictionary = {}


static func build(id: StringName) -> Node3D:
	var it := PlayerData.item(id) if not LootCatalog.has_item(id) else LootCatalog.get_item(id)
	var a := LootCatalog.art_of(id, it)
	var n := build_shape(a[0], a[1], a[2], a[3])
	n.name = String(id)
	return n


static func build_shape(shape: String, c1s: String, c2s: String, glows: String = "") -> Node3D:
	var root := Node3D.new()
	var c1 := Color(c1s)
	var c2 := Color(c2s)
	var g := Color(glows) if glows != "" else Color(0, 0, 0, 0)
	var b := Builder.new(root, c1, c2, g, glows != "")
	if b.has_method("s_" + shape):
		b.call("s_" + shape)
	else:
		b.s_pouch()
	return root


## Material cache: finish is metal, matte, gloss, gem, fur, glow.
static func mat(c: Color, finish: String) -> Material:
	var key := "%s:%s" % [c.to_html(false), finish]
	if _mats.has(key):
		return _mats[key]
	var m: Material
	match finish:
		"glow":
			m = ArtStyle.glow(c, 2.6)
		"metal":
			m = ArtStyle.toon(c, {"specular_strength": 1.5, "specular_glossiness": 90.0, "specular_softness": 0.03,
				"rim_color": c.lerp(Color(1, 0.95, 0.85), 0.6), "rim_strength": 0.6, "band_softness": 0.05,
				"shadow_fill": 0.28, "paint_strength": 0.06})
		"gem":
			m = ArtStyle.toon(c, {"specular_strength": 2.0, "specular_glossiness": 140.0, "specular_softness": 0.02,
				"rim_color": c.lightened(0.5), "rim_strength": 1.0, "band_softness": 0.03, "shadow_fill": 0.45,
				"emission_color": c, "emission_energy": 0.25})
		"gloss":
			m = ArtStyle.toon(c, {"specular_strength": 0.9, "specular_glossiness": 60.0, "specular_softness": 0.08,
				"rim_strength": 0.4})
		"fur":
			m = ArtStyle.toon(c, {"specular_strength": 0.05, "rim_strength": 0.55, "rim_color": c.lightened(0.45),
				"paint_strength": 0.25})
		_:
			m = ArtStyle.toon(c, {"specular_strength": 0.15, "specular_glossiness": 20.0, "rim_strength": 0.3,
				"paint_strength": 0.12})
	if finish != "glow":
		m.next_pass = ArtStyle.outline(1.3)
	_mats[key] = m
	return m


## Bounds of a model tree in its own space.
static func bounds(root: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array = [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		for c in (e[0] as Node).get_children():
			if not c is Node3D:
				continue
			var cx: Transform3D = (e[1] as Transform3D) * (c as Node3D).transform
			if c is MeshInstance3D and (c as MeshInstance3D).mesh:
				var bb := cx * (c as MeshInstance3D).mesh.get_aabb()
				box = bb if first else box.merge(bb)
				first = false
			stack.append([c, cx])
	return box


class Builder:
	var root: Node3D
	var c1: Color
	var c2: Color
	var g: Color
	var has_glow: bool

	func _init(r: Node3D, a: Color, b: Color, gl: Color, hg: bool) -> void:
		root = r
		c1 = a
		c2 = b
		g = gl
		has_glow = hg

	# --- primitives -------------------------------------------------------------
	func put(mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = m
		mi.position = pos
		mi.rotation = rot
		mi.scale = scl
		(parent if parent else root).add_child(mi)
		return mi

	func sph(r: float, segs := 24) -> SphereMesh:
		var s := SphereMesh.new()
		s.radius = r
		s.height = r * 2.0
		s.radial_segments = segs
		s.rings = segs / 2
		return s

	func cyl(top: float, bottom: float, h: float, segs := 24) -> CylinderMesh:
		var c := CylinderMesh.new()
		c.top_radius = top
		c.bottom_radius = bottom
		c.height = h
		c.radial_segments = segs
		c.rings = 1
		return c

	func box(sz: Vector3) -> BoxMesh:
		var b := BoxMesh.new()
		b.size = sz
		return b

	func torus(inner: float, outer: float, segs := 32) -> TorusMesh:
		var t := TorusMesh.new()
		t.inner_radius = inner
		t.outer_radius = outer
		t.rings = segs
		t.ring_segments = 12
		return t

	func prism(sz: Vector3) -> PrismMesh:
		var p := PrismMesh.new()
		p.size = sz
		return p

	func caps(r: float, h: float) -> CapsuleMesh:
		var c := CapsuleMesh.new()
		c.radius = r
		c.height = h
		c.radial_segments = 16
		c.rings = 6
		return c

	func m1(finish := "matte") -> Material:
		return LootModels.mat(c1, finish)

	func m2(finish := "matte") -> Material:
		return LootModels.mat(c2, finish)

	func mg() -> Material:
		return LootModels.mat(g if has_glow else c2, "glow" if has_glow else "gem")

	## A curved horn/claw/tusk: stacked tapering segments along an arc.
	func curve(base_r: float, length: float, bend: float, m: Material, origin := Vector3.ZERO, yaw := 0.0, segs := 7) -> void:
		var holder := Node3D.new()
		holder.position = origin
		holder.rotation.y = yaw
		root.add_child(holder)
		var p := Vector3.ZERO
		var ang := 0.0
		var seg_len := length / segs
		for i in segs:
			var t := float(i) / segs
			var r0 := base_r * (1.0 - t * 0.9)
			var r1 := base_r * (1.0 - (t + 1.0 / segs) * 0.9)
			var dir := Vector3(sin(ang), cos(ang), 0)
			var mid := p + dir * seg_len * 0.5
			put(cyl(maxf(r1, 0.006), r0, seg_len * 1.08, 12), m, mid, Vector3(0, 0, -ang), Vector3.ONE, holder)
			p += dir * seg_len
			ang += bend / segs

	## Ragged flat hide: overlapping flattened spheres.
	func hide_sheet(col: Material, spots: Material, w := 1.0) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		put(sph(0.5), col, Vector3.ZERO, Vector3.ZERO, Vector3(w, 0.12, 0.8))
		for i in 7:
			var a := TAU * i / 7.0 + rng.randf() * 0.4
			put(sph(0.18 + rng.randf() * 0.06), col, Vector3(cos(a) * 0.42 * w, 0, sin(a) * 0.34), Vector3.ZERO, Vector3(1.2, 0.35, 1.0))
		for i in 4:
			put(sph(0.09), spots, Vector3(rng.randf_range(-0.3, 0.3) * w, 0.05, rng.randf_range(-0.25, 0.25)), Vector3.ZERO, Vector3(1.4, 0.4, 1.0))
		root.rotation = Vector3(0.95, 0.4, 0)

	# --- shapes -----------------------------------------------------------------
	func s_pelt() -> void:
		# A tanned hide laid flat: body, four leg flaps, tail and a fringe of fur.
		var fur := m1("fur")
		var under := LootModels.mat(c1.lerp(Color("#e8d8b8"), 0.35), "matte")
		put(sph(0.5), under, Vector3(0, -0.03, 0), Vector3.ZERO, Vector3(0.66, 0.06, 0.92))
		put(sph(0.5), fur, Vector3.ZERO, Vector3.ZERO, Vector3(0.6, 0.09, 0.86))
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				put(caps(0.07, 0.42), fur, Vector3(0.36 * sx, 0, 0.3 * sz), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.35)).rotation.y = -0.9 * sx * sz
		put(caps(0.05, 0.4), fur, Vector3(0, 0, 0.6), Vector3(PI / 2, 0, 0), Vector3(1, 1, 0.35))
		put(prism(Vector3(0.3, 0.3, 0.06)), fur, Vector3(0, 0.0, -0.52), Vector3(-PI / 2, 0, 0))
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		for i in 5:
			put(sph(0.07), m2("fur"), Vector3(rng.randf_range(-0.2, 0.2), 0.045, rng.randf_range(-0.3, 0.3)), Vector3.ZERO, Vector3(1.6, 0.3, 1.0))
		put(box(Vector3(0.025, 0.012, 0.75)), LootModels.mat(c1.darkened(0.35), "fur"), Vector3(0, 0.046, 0))
		root.rotation = Vector3(0.85, 0.5, 0)

	func s_wool() -> void:
		for i in 9:
			var a := TAU * i / 9.0
			put(sph(0.2), m1("fur"), Vector3(cos(a) * 0.22, sin(i * 1.7) * 0.08, sin(a) * 0.22))
		put(sph(0.26), m1("fur"), Vector3(0, 0.12, 0))
		put(torus(0.3, 0.34), m2("matte"), Vector3(0, 0.02, 0), Vector3(0.2, 0, 0))

	func s_mushroom() -> void:
		put(cyl(0.08, 0.11, 0.5), m2("matte"), Vector3(0, 0.25, 0))
		put(sph(0.3), m1("gloss"), Vector3(0, 0.52, 0), Vector3.ZERO, Vector3(1, 0.55, 1))
		for i in 6:
			var a := TAU * i / 6.0
			put(sph(0.04), mg(), Vector3(cos(a) * 0.18, 0.64, sin(a) * 0.18))
		put(cyl(0.05, 0.07, 0.3), m2("matte"), Vector3(0.22, 0.15, 0.05))
		put(sph(0.14), m1("gloss"), Vector3(0.22, 0.32, 0.05), Vector3.ZERO, Vector3(1, 0.5, 1))

	func s_moss() -> void:
		put(sph(0.35), LootModels.mat(Color("#6a6460"), "matte"), Vector3(0, 0, 0), Vector3.ZERO, Vector3(1.2, 0.6, 1))
		for i in 12:
			var a := TAU * i / 12.0
			put(sph(0.12), m1("fur"), Vector3(cos(a) * 0.25, 0.16, sin(a) * 0.2))
		if has_glow:
			for i in 5:
				put(sph(0.03), mg(), Vector3(cos(i * 1.3) * 0.2, 0.28, sin(i * 1.3) * 0.15))

	func s_sac() -> void:
		put(sph(0.38), m1("gloss"), Vector3(0, 0.35, 0), Vector3.ZERO, Vector3(1, 1.1, 1))
		put(cyl(0.06, 0.12, 0.2), m2("matte"), Vector3(0, 0.78, 0))
		for i in 5:
			put(sph(0.07), mg(), Vector3(cos(i * 1.25) * 0.3, 0.35 + sin(i * 2.1) * 0.15, sin(i * 1.25) * 0.3))

	func s_scale() -> void:
		for i in 3:
			var holder := Node3D.new()
			holder.rotation = Vector3(0, 0, (i - 1) * 0.45)
			holder.position = Vector3(0, 0, -0.04 * absf(i - 1))
			root.add_child(holder)
			var m := m1("gloss") if i == 1 else LootModels.mat(c1.darkened(0.15), "gloss")
			put(sph(0.3), m, Vector3(0, 0.32, 0), Vector3.ZERO, Vector3(0.7, 1.15, 0.1), holder)
			put(prism(Vector3(0.36, 0.25, 0.06)), m, Vector3(0, 0.75, 0), Vector3.ZERO, Vector3.ONE, holder)
			put(box(Vector3(0.035, 0.55, 0.04)), m2("gloss"), Vector3(0, 0.38, 0.03), Vector3.ZERO, Vector3.ONE, holder)
			for k in 3:
				put(box(Vector3(0.3 - k * 0.07, 0.02, 0.035)), m2("matte"), Vector3(0, 0.2 + k * 0.16, 0.025), Vector3.ZERO, Vector3.ONE, holder)
		root.rotation = Vector3(-0.25, 0.25, 0)

	func s_plate() -> void:
		put(box(Vector3(0.8, 0.12, 0.65)), m1("gloss"), Vector3.ZERO, Vector3(0, 0, 0.05))
		put(sph(0.45), m1("gloss"), Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(0.95, 0.18, 0.78))
		for i in 3:
			put(box(Vector3(0.82, 0.04, 0.06)), m2("gloss"), Vector3(0, 0.14, -0.2 + i * 0.2))
		if has_glow:
			put(box(Vector3(0.5, 0.03, 0.03)), mg(), Vector3(0, 0.17, 0.1))
		root.rotation = Vector3(1.0, 0.35, 0)

	func s_bone() -> void:
		put(cyl(0.07, 0.07, 0.95, 12), m1("matte"), Vector3.ZERO, Vector3(0, 0, 0.6))
		for s in [-1.0, 1.0]:
			var e := Vector3(sin(0.6) * 0.47 * s, cos(0.6) * 0.47 * s, 0)
			put(sph(0.11), m1("matte"), e + Vector3(0.06, -0.04, 0) * s)
			put(sph(0.11), m1("matte"), e + Vector3(-0.06, 0.04, 0.05) * s)
		put(torus(0.07, 0.1), m2("matte"), Vector3(0, 0, 0), Vector3(0, 0, 0.6 + PI / 2))

	func s_skull() -> void:
		put(sph(0.36), m1("matte"), Vector3(0, 0.4, 0), Vector3.ZERO, Vector3(1, 0.95, 1.1))
		put(box(Vector3(0.38, 0.2, 0.34)), m1("matte"), Vector3(0, 0.14, 0.18))
		for s in [-1.0, 1.0]:
			put(sph(0.08), LootModels.mat(Color("#1a1418"), "matte"), Vector3(0.13 * s, 0.38, 0.3))
			curve(0.06, 0.35, 1.2, m2("matte"), Vector3(0.3 * s, 0.6, 0), 0.0 if s > 0 else PI)
		put(prism(Vector3(0.08, 0.08, 0.04)), LootModels.mat(Color("#1a1418"), "matte"), Vector3(0, 0.26, 0.36), Vector3(0, 0, PI))

	func s_vial() -> void:
		var glass := LootModels.mat(c1.lerp(Color.WHITE, 0.2), "gem")
		put(cyl(0.2, 0.2, 0.55), glass, Vector3(0, 0.3, 0))
		put(cyl(0.205, 0.205, 0.12), LootModels.mat(Color("#e8f0f0"), "gem"), Vector3(0, 0.52, 0))
		if has_glow:
			for i in 3:
				put(sph(0.04 - i * 0.008), mg(), Vector3(0.06 * sin(i * 2.0), 0.2 + i * 0.1, 0.17))
		put(cyl(0.08, 0.1, 0.18), LootModels.mat(Color("#e8f0f0"), "gem"), Vector3(0, 0.66, 0))
		put(cyl(0.1, 0.09, 0.12), LootModels.mat(Color("#8a6a4a"), "matte"), Vector3(0, 0.8, 0))
		put(torus(0.08, 0.11), m2("matte"), Vector3(0, 0.62, 0))

	func s_potion() -> void:
		put(sph(0.32), LootModels.mat(c1.lerp(Color.WHITE, 0.15), "gem"), Vector3(0, 0.32, 0))
		put(sph(0.325), LootModels.mat(Color("#eef6f8"), "gem"), Vector3(0, 0.42, 0), Vector3.ZERO, Vector3(1, 0.45, 1))
		if has_glow:
			for i in 4:
				put(sph(0.035), mg(), Vector3(0.12 * cos(i * 1.6), 0.2 + i * 0.06, 0.27))
		put(cyl(0.08, 0.11, 0.3), LootModels.mat(Color("#eef6f8"), "gem"), Vector3(0, 0.72, 0))
		put(cyl(0.11, 0.09, 0.12), LootModels.mat(Color("#8a6a4a"), "matte"), Vector3(0, 0.9, 0))
		put(torus(0.09, 0.13), m2("metal"), Vector3(0, 0.66, 0))
		put(box(Vector3(0.26, 0.2, 0.02)), LootModels.mat(Color("#e8dcc0"), "matte"), Vector3(0, 0.26, 0.31), Vector3(-0.15, 0, 0))

	func s_jar() -> void:
		put(cyl(0.3, 0.26, 0.55), LootModels.mat(Color("#e8e0d0"), "gloss"), Vector3(0, 0.28, 0))
		put(cyl(0.27, 0.27, 0.42), m1("gloss"), Vector3(0, 0.24, 0))
		put(cyl(0.33, 0.33, 0.1), m2("matte"), Vector3(0, 0.6, 0))
		put(sph(0.12), m2("matte"), Vector3(0, 0.68, 0), Vector3.ZERO, Vector3(2.4, 0.6, 2.4))
		put(torus(0.3, 0.34), LootModels.mat(Color("#8a1f2a"), "matte"), Vector3(0, 0.55, 0))

	func s_jelly() -> void:
		put(sph(0.4), LootModels.mat(c1, "gem"), Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1.1, 0.7, 1))
		put(sph(0.15), mg(), Vector3(0.05, 0.25, 0.05))
		put(sph(0.07), m2("gloss"), Vector3(-0.15, 0.3, 0.2))

	func s_antler() -> void:
		var m := m1("matte")
		curve(0.07, 1.0, 0.9, m, Vector3(0, -0.4, 0))
		curve(0.045, 0.45, -0.6, m, Vector3(0.05, -0.05, 0), 0.0)
		curve(0.04, 0.38, -0.4, m, Vector3(0.22, 0.2, 0), 0.0)
		curve(0.035, 0.3, 0.3, m, Vector3(0.0, 0.25, 0), PI)
		put(sph(0.1), m2("matte"), Vector3(0, -0.42, 0))
		if has_glow:
			for p in [Vector3(0.1, 0.0, 0), Vector3(0.28, 0.3, 0), Vector3(0.35, 0.5, 0)]:
				put(prism(Vector3(0.06, 0.12, 0.06)), mg(), p)

	func s_feather() -> void:
		put(cyl(0.012, 0.02, 1.1, 8), m2("matte"), Vector3(0, 0, 0))
		for i in 11:
			var y := -0.35 + i * 0.075
			var w := 0.16 * sin(PI * (i + 1) / 12.0) + 0.04
			for s in [-1.0, 1.0]:
				put(box(Vector3(w, 0.07, 0.012)), m1("fur") if i % 3 != 0 else m2("fur"), Vector3(w * 0.5 * s, y + 0.03, 0), Vector3(0, 0, 0.5 * s))
		if has_glow:
			put(sph(0.035), mg(), Vector3(0, 0.45, 0.02))
		root.rotation = Vector3(0.2, 0.3, -0.55)

	func s_wing() -> void:
		var m := LootModels.mat(c1, "gem")
		put(sph(0.45), m, Vector3(0.2, 0.15, 0), Vector3(0, 0, 0.5), Vector3(1.0, 0.45, 0.04))
		put(sph(0.3), m, Vector3(0.1, -0.22, 0), Vector3(0, 0, -0.5), Vector3(1.0, 0.45, 0.04))
		for v in [Vector3(0.2, 0.15, 0), Vector3(0.1, -0.22, 0)]:
			put(box(Vector3(0.7, 0.012, 0.012)), m2("matte"), v + Vector3(0, 0, 0.03), Vector3(0, 0, 0.5 if v.y > 0 else -0.5))
		if has_glow:
			put(sph(0.05), mg(), Vector3(-0.15, 0, 0.03))

	func s_claw() -> void:
		curve(0.12, 0.85, 1.6, m1("gloss"), Vector3(0, -0.35, 0))
		put(sph(0.15), m2("matte"), Vector3(0, -0.38, 0), Vector3.ZERO, Vector3(1, 0.7, 1))
		if has_glow:
			put(sph(0.04), mg(), Vector3(0.05, -0.2, 0.08))

	func s_fang() -> void:
		curve(0.13, 1.0, 0.5, m1("gloss"), Vector3(0, -0.45, 0))
		put(cyl(0.15, 0.14, 0.14), m2("matte"), Vector3(0, -0.48, 0))
		put(torus(0.13, 0.17), LootModels.mat(Color("#c8a050"), "metal"), Vector3(0, -0.4, 0))
		if has_glow:
			put(cyl(0.012, 0.012, 0.6, 6), mg(), Vector3(0.05, 0.0, 0.07), Vector3(0, 0, -0.2))
		root.rotation.z = -0.5

	func s_tusk() -> void:
		curve(0.14, 1.3, 1.1, m1("gloss"), Vector3(0, -0.55, 0))
		put(cyl(0.16, 0.15, 0.1), m2("matte"), Vector3(0, -0.57, 0))
		for i in 4:
			put(torus(0.11 - i * 0.015, 0.13 - i * 0.015), m2("matte"), Vector3(sin(i * 0.25) * 0.25, -0.35 + i * 0.18, 0), Vector3(0, 0, -i * 0.22))
		if has_glow:
			put(sph(0.05), mg(), Vector3(0.62, 0.55, 0))
		root.rotation.z = -0.4

	func s_horn() -> void:
		curve(0.17, 1.1, 2.2, m1("gloss"), Vector3(0, -0.45, 0))
		for i in 3:
			put(torus(0.13 - i * 0.03, 0.17 - i * 0.03), m2("metal"), Vector3(sin(i * 0.6) * 0.2 + 0.02, -0.35 + i * 0.2, 0), Vector3(0, 0, -i * 0.55))
		if has_glow:
			put(sph(0.07), mg(), Vector3(0, -0.47, 0))
		root.rotation.z = -0.3

	func s_warhorn() -> void:
		curve(0.16, 0.95, 1.4, m1("gloss"), Vector3(0, -0.4, 0))
		put(cyl(0.18, 0.16, 0.12), LootModels.mat(Color("#c8a050"), "metal"), Vector3(0, -0.42, 0))
		put(torus(0.05, 0.08), LootModels.mat(Color("#c8a050"), "metal"), Vector3(0.62, 0.3, 0), Vector3(0, 0, -1.2))
		put(torus(0.2, 0.24), m2("matte"), Vector3(0.22, -0.05, 0), Vector3(PI / 2, 0, 0.3), Vector3(1, 1, 0.6))
		root.rotation.z = -0.6

	func s_eye() -> void:
		put(sph(0.38), LootModels.mat(Color("#efe8dc"), "gloss"))
		put(sph(0.2), LootModels.mat(c2, "gem"), Vector3(0, 0, 0.3), Vector3.ZERO, Vector3(1, 1, 0.45))
		put(sph(0.09), mg() if has_glow else LootModels.mat(Color("#0e0a10"), "gloss"), Vector3(0, 0, 0.375), Vector3.ZERO, Vector3(0.55, 1.2, 0.3))
		for i in 6:
			var a := TAU * i / 6.0 + 0.3
			put(box(Vector3(0.012, 0.14, 0.01)), LootModels.mat(Color("#b01f2e"), "matte"), Vector3(cos(a) * 0.29, sin(a) * 0.29, 0.24), Vector3(0, 0, a - PI / 2))
		put(sph(0.36), m1("matte"), Vector3(0, 0, -0.1), Vector3.ZERO, Vector3(1.04, 1.04, 0.9))
		root.rotation.y = 0.25

	func s_heart() -> void:
		var m := m1("gloss")
		put(sph(0.28), m, Vector3(-0.15, 0.1, 0))
		put(sph(0.28), m, Vector3(0.15, 0.1, 0))
		put(cyl(0.0, 0.36, 0.5, 24), m, Vector3(0, -0.24, 0), Vector3(PI, 0, 0), Vector3(1.0, 1.0, 0.75))
		put(sph(0.3), m, Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1.15, 0.9, 0.85))
		var vein := LootModels.mat(c1.darkened(0.35), "gloss")
		put(cyl(0.06, 0.08, 0.28), vein, Vector3(-0.08, 0.42, -0.02), Vector3(0, 0, 0.25))
		put(cyl(0.05, 0.06, 0.24), vein, Vector3(0.1, 0.4, 0.0), Vector3(0, 0, -0.35))
		put(torus(0.04, 0.065), vein, Vector3(-0.115, 0.56, -0.02), Vector3(0, 0, 0.25))
		if has_glow:
			for i in 5:
				put(box(Vector3(0.025, 0.3, 0.02)), mg(), Vector3(-0.22 + i * 0.11, -0.02 - absf(i - 2) * 0.03, 0.26 - absf(i - 2) * 0.02), Vector3(0, 0, 0.3 - i * 0.15))

	func s_core() -> void:
		put(sph(0.34, 6), m1("gloss"), Vector3.ZERO, Vector3(0.3, 0.2, 0))
		put(sph(0.2), mg())
		for i in 6:
			var a := TAU * i / 6.0
			put(prism(Vector3(0.14, 0.3, 0.14)), m2("gloss"), Vector3(cos(a) * 0.36, sin(a) * 0.36, 0), Vector3(0, 0, a - PI / 2))

	func s_orb() -> void:
		put(sph(0.35), LootModels.mat(c2, "gem"), Vector3(0, 0.42, 0))
		put(sph(0.2), mg(), Vector3(0, 0.42, 0))
		put(cyl(0.18, 0.28, 0.14), m1("metal"), Vector3(0, 0.07, 0))
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			put(cyl(0.025, 0.03, 0.35, 8), m1("metal"), Vector3(cos(a) * 0.2, 0.25, sin(a) * 0.2), Vector3(sin(a) * 0.4, 0, -cos(a) * 0.4))

	func s_crystal() -> void:
		var m := LootModels.mat(c1, "gem")
		var tips := [[Vector3(0, 0, 0), 0.0, 0.16, 0.8], [Vector3(0.14, -0.05, 0.05), 0.5, 0.1, 0.5],
			[Vector3(-0.15, -0.08, 0.02), -0.45, 0.11, 0.55], [Vector3(0.03, -0.1, -0.15), 0.25, 0.08, 0.4]]
		for t in tips:
			var holder := Node3D.new()
			holder.position = t[0]
			holder.rotation = Vector3(0, 0, t[1])
			root.add_child(holder)
			put(cyl(t[2], t[2], t[3], 6), m, Vector3(0, t[3] * 0.5, 0), Vector3.ZERO, Vector3.ONE, holder)
			put(cyl(0.0, t[2], t[2] * 1.6, 6), m, Vector3(0, t[3] + t[2] * 0.8, 0), Vector3.ZERO, Vector3.ONE, holder)
		put(sph(0.22), LootModels.mat(Color("#5a5450"), "matte"), Vector3(0, -0.1, 0), Vector3.ZERO, Vector3(1.4, 0.5, 1.2))
		if has_glow:
			put(sph(0.08), mg(), Vector3(0, 0.35, 0.05))

	func s_shard() -> void:
		var m := m1("metal")
		put(prism(Vector3(0.5, 0.7, 0.08)), m, Vector3(0, 0.1, 0))
		put(box(Vector3(0.55, 0.12, 0.1)), m, Vector3(0, -0.28, 0))
		put(sph(0.08), LootModels.mat(c2, "gem"), Vector3(0, -0.02, 0.06))
		if has_glow:
			put(sph(0.035), mg(), Vector3(0, -0.02, 0.12))
		root.rotation = Vector3(0, 0.3, 0.25)

	func s_gem() -> void:
		var m := LootModels.mat(c1, "gem")
		put(cyl(0.34, 0.24, 0.16, 8), m, Vector3(0, 0.08, 0))
		put(cyl(0.24, 0.24, 0.02, 8), LootModels.mat(c2, "gem"), Vector3(0, 0.17, 0))
		put(cyl(0.0, 0.34, 0.36, 8), m, Vector3(0, -0.18, 0), Vector3(PI, 0, 0))
		if has_glow:
			put(sph(0.06), mg(), Vector3(0, 0.12, 0))
		root.rotation = Vector3(0.6, 0.3, 0)

	func s_pearl() -> void:
		put(sph(0.3), LootModels.mat(c1, "gem"), Vector3(0, 0.3, 0))
		put(sph(0.5), LootModels.mat(Color("#c8b8a8"), "gloss"), Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1, 0.12, 0.85))
		put(sph(0.45), LootModels.mat(Color("#a89888"), "gloss"), Vector3(0, 0.28, -0.25), Vector3(1.1, 0, 0), Vector3(1, 0.1, 0.8))
		if has_glow:
			put(sph(0.12), mg(), Vector3(0, 0.34, 0.15))

	func s_ore() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 3
		put(sph(0.38, 7), m1("matte"), Vector3.ZERO, Vector3(0.4, 0.2, 0.3), Vector3(1.1, 0.8, 0.95))
		put(sph(0.26, 6), m1("matte"), Vector3(0.28, -0.08, 0.1), Vector3(0.1, 0.8, 0))
		for i in 6:
			put(prism(Vector3(0.1, 0.16, 0.1)), mg() if has_glow else m2("gem"), Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, 0.3), 0.3), Vector3(rng.randf(), 0, rng.randf_range(-0.5, 0.5)))

	func s_ingot() -> void:
		var m := m1("metal")
		for i in 2:
			put(cyl(0.26, 0.36, 0.18, 4), m, Vector3(0, 0.09 + i * 0.19, 0), Vector3(0, PI / 4 + i * 0.1, 0), Vector3(1.6, 1, 0.8))
		put(box(Vector3(0.2, 0.02, 0.08)), m2("metal"), Vector3(0, 0.38, 0))
		if has_glow:
			put(box(Vector3(0.5, 0.02, 0.02)), mg(), Vector3(0, 0.2, 0.22))

	func s_coin() -> void:
		var m := m1("metal")
		for i in 4:
			put(cyl(0.22, 0.22, 0.05, 24), m, Vector3(sin(i * 2.0) * 0.03, 0.025 + i * 0.055, cos(i * 2.0) * 0.03))
		put(cyl(0.22, 0.22, 0.05, 24), m, Vector3(0.3, 0.2, 0.05), Vector3(PI / 2 - 0.3, 0.5, 0))
		put(cyl(0.12, 0.12, 0.01, 24), m2("metal"), Vector3(0.3, 0.2, 0.08), Vector3(PI / 2 - 0.3, 0.5, 0))

	func s_purse() -> void:
		put(sph(0.36), m1("matte"), Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1, 0.9, 0.9))
		put(cyl(0.1, 0.18, 0.2), m1("matte"), Vector3(0, 0.66, 0))
		put(torus(0.09, 0.13), m2("metal"), Vector3(0, 0.6, 0))
		for i in 3:
			put(cyl(0.12, 0.12, 0.03), LootModels.mat(Color("#e0b04e"), "metal"), Vector3(0.3 + i * 0.05, 0.03 + i * 0.03, 0.25 - i * 0.12), Vector3(0.1 * i, 0, 0.2))

	func s_pouch() -> void:
		put(sph(0.36), m1("matte"), Vector3(0, 0.32, 0), Vector3.ZERO, Vector3(1, 0.95, 0.9))
		put(cyl(0.12, 0.2, 0.18), m1("matte"), Vector3(0, 0.68, 0))
		put(torus(0.1, 0.14), m2("matte"), Vector3(0, 0.62, 0))
		if has_glow:
			for i in 6:
				put(sph(0.035), mg(), Vector3(cos(i) * 0.12, 0.82 + i * 0.05, sin(i) * 0.12))

	func s_goblet() -> void:
		var m := m1("metal")
		put(cyl(0.25, 0.25, 0.04), m, Vector3(0, 0.02, 0))
		put(cyl(0.05, 0.08, 0.35), m, Vector3(0, 0.2, 0))
		put(sph(0.1), m, Vector3(0, 0.25, 0))
		put(cyl(0.28, 0.12, 0.35), m, Vector3(0, 0.55, 0))
		put(torus(0.25, 0.29), m, Vector3(0, 0.72, 0))
		for i in 4:
			var a := TAU * i / 4.0
			put(sph(0.045), LootModels.mat(c2, "gem"), Vector3(cos(a) * 0.22, 0.55, sin(a) * 0.22))

	func s_hilt() -> void:
		var m := m1("metal")
		put(box(Vector3(0.6, 0.07, 0.1)), m, Vector3(0, 0.1, 0))
		put(cyl(0.05, 0.05, 0.4, 12), LootModels.mat(Color("#4a2a1c"), "matte"), Vector3(0, -0.13, 0))
		put(sph(0.08), m, Vector3(0, -0.36, 0))
		put(sph(0.06), LootModels.mat(c2, "gem"), Vector3(0, 0.1, 0.06))
		put(prism(Vector3(0.12, 0.2, 0.05)), LootModels.mat(Color("#8a90a0"), "metal"), Vector3(0, 0.24, 0))
		root.rotation.z = -0.6

	func s_tablet() -> void:
		put(box(Vector3(0.6, 0.8, 0.12)), m1("matte"), Vector3(0, 0, 0), Vector3(0, 0, 0.04))
		put(box(Vector3(0.18, 0.18, 0.13)), m1("matte"), Vector3(0.28, 0.38, 0), Vector3(0, 0, 0.7))
		for i in 5:
			put(box(Vector3(0.38 - (i % 2) * 0.1, 0.03, 0.02)), mg() if has_glow else m2("matte"), Vector3(-0.03, 0.25 - i * 0.12, 0.065))
		root.rotation.y = 0.3

	func s_book() -> void:
		put(box(Vector3(0.6, 0.75, 0.16)), m1("matte"))
		put(box(Vector3(0.55, 0.7, 0.14)), LootModels.mat(Color("#e8dcc0"), "matte"), Vector3(0.03, 0, 0))
		put(cyl(0.08, 0.08, 0.75, 12), m1("matte"), Vector3(-0.3, 0, 0))
		for p in [Vector3(0.24, 0.32, 0.085), Vector3(0.24, -0.32, 0.085)]:
			put(box(Vector3(0.12, 0.1, 0.02)), m2("metal"), p)
		put(box(Vector3(0.2, 0.2, 0.02)), m2("metal"), Vector3(0.02, 0.05, 0.085), Vector3(0, 0, PI / 4))
		root.rotation = Vector3(-0.3, 0.5, 0.1)

	func s_scroll() -> void:
		put(box(Vector3(0.7, 0.02, 0.5)), LootModels.mat(Color("#e8dcc0"), "matte"), Vector3(0, 0, 0.1))
		put(cyl(0.07, 0.07, 0.76, 12), LootModels.mat(Color("#e8dcc0"), "matte"), Vector3(0, 0.04, -0.18), Vector3(0, 0, PI / 2))
		put(cyl(0.035, 0.035, 0.86, 8), m1("matte"), Vector3(0, 0.04, -0.18), Vector3(0, 0, PI / 2))
		put(cyl(0.05, 0.05, 0.02), m2("gloss"), Vector3(0.1, 0.02, 0.25))
		root.rotation = Vector3(1.0, 0.3, 0)

	func s_map() -> void:
		var paper := m1("matte")
		put(box(Vector3(0.8, 0.015, 0.6)), paper, Vector3.ZERO, Vector3(0, 0.08, 0))
		put(cyl(0.06, 0.06, 0.6, 12), paper, Vector3(0.42, 0.04, 0), Vector3(PI / 2, 0, 0))
		var ink := m2("matte")
		for i in 6:
			put(box(Vector3(0.18, 0.005, 0.02)), ink, Vector3(-0.3 + i * 0.1, 0.012, -0.1 + sin(i * 1.3) * 0.12), Vector3(0, i * 0.6, 0))
		put(box(Vector3(0.1, 0.006, 0.02)), LootModels.mat(Color("#8a1f2a"), "matte"), Vector3(0.15, 0.014, 0.15), Vector3(0, PI / 4, 0))
		put(box(Vector3(0.1, 0.006, 0.02)), LootModels.mat(Color("#8a1f2a"), "matte"), Vector3(0.15, 0.014, 0.15), Vector3(0, -PI / 4, 0))
		put(sph(0.08), ink, Vector3(-0.12, 0.01, 0.12), Vector3.ZERO, Vector3(1.4, 0.08, 1))
		root.rotation = Vector3(1.05, 0.15, 0)

	func s_flower() -> void:
		put(cyl(0.015, 0.02, 0.6, 6), m2("matte"), Vector3(0, 0.3, 0))
		for s in [-1.0, 1.0]:
			put(sph(0.08), m2("matte"), Vector3(0.07 * s, 0.25, 0), Vector3(0, 0, 0.6 * s), Vector3(1.5, 0.3, 0.7))
		for i in 7:
			var a := TAU * i / 7.0
			put(sph(0.1), LootModels.mat(c1, "gem" if has_glow else "gloss"), Vector3(cos(a) * 0.12, 0.62, sin(a) * 0.12), Vector3(0, -a, 0.6), Vector3(1.6, 0.35, 0.8))
		put(sph(0.06), mg() if has_glow else LootModels.mat(Color("#e0b04e"), "matte"), Vector3(0, 0.65, 0))
		root.rotation.x = 0.5

	func s_rose() -> void:
		var m := m1("matte")
		for layer in 3:
			for i in 6:
				var a := TAU * i / 6.0 + layer * 0.5
				var r := 0.32 - layer * 0.09
				put(sph(0.18 - layer * 0.03), m, Vector3(cos(a) * r, 0.05 + layer * 0.08, sin(a) * r), Vector3(0, -a, 0.9 - layer * 0.2), Vector3(1.2, 0.2, 1.0))
		put(sph(0.3), m2("matte"), Vector3(0, -0.05, 0), Vector3.ZERO, Vector3(1.2, 0.3, 1.2))

	func s_root() -> void:
		var m := m1("matte")
		curve(0.09, 0.9, 1.0, m, Vector3(0, -0.4, 0))
		curve(0.06, 0.5, -1.2, m, Vector3(0.05, -0.2, 0), 0.0)
		curve(0.05, 0.4, 0.8, m, Vector3(0.0, 0.0, 0), PI)
		put(sph(0.12), m2("fur"), Vector3(0, -0.42, 0))

	func s_seed() -> void:
		put(sph(0.34), m1("gloss"), Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(0.85, 1.1, 0.85))
		for i in 5:
			put(box(Vector3(0.02, 0.6, 0.02)), m2("matte"), Vector3(cos(i * 1.25) * 0.28, 0.3, sin(i * 1.25) * 0.28), Vector3(sin(i * 1.25) * 0.25, 0, -cos(i * 1.25) * 0.25))
		curve(0.03, 0.4, 1.4, m2("matte"), Vector3(0, 0.66, 0))
		put(sph(0.08), m2("matte"), Vector3(0.2, 0.92, 0), Vector3.ZERO, Vector3(1.6, 0.3, 0.8))
		if has_glow:
			put(sph(0.08), mg(), Vector3(0, 0.3, 0.24))

	func s_log() -> void:
		put(cyl(0.22, 0.24, 0.9, 14), m1("matte"), Vector3.ZERO, Vector3(0, 0, PI / 2))
		put(cyl(0.2, 0.2, 0.02, 14), LootModels.mat(c1.lightened(0.35), "matte"), Vector3(0.46, 0, 0), Vector3(0, 0, PI / 2))
		put(torus(0.07, 0.1), LootModels.mat(c1.darkened(0.3), "matte"), Vector3(0.465, 0, 0), Vector3(0, 0, PI / 2))
		for i in 4:
			put(sph(0.09), m2("fur"), Vector3(-0.3 + i * 0.2, 0.2, sin(i) * 0.1), Vector3.ZERO, Vector3(1.4, 0.5, 1.2))
		if has_glow:
			put(box(Vector3(0.3, 0.02, 0.02)), mg(), Vector3(0.0, 0.05, 0.23))
		root.rotation = Vector3(0.3, 0.5, 0.2)

	func s_spool() -> void:
		put(cyl(0.26, 0.26, 0.06), LootModels.mat(Color("#6a4a2e"), "matte"), Vector3(0, 0.03, 0))
		put(cyl(0.26, 0.26, 0.06), LootModels.mat(Color("#6a4a2e"), "matte"), Vector3(0, 0.6, 0))
		put(cyl(0.2, 0.2, 0.52), m2("gloss"), Vector3(0, 0.32, 0))
		for i in 6:
			put(torus(0.18, 0.205), m1("gloss"), Vector3(0, 0.1 + i * 0.09, 0), Vector3(0.05 * sin(i), 0, 0.05 * cos(i)))
		curve(0.012, 0.4, 1.5, m2("gloss"), Vector3(0.2, 0.45, 0))
		if has_glow:
			put(sph(0.04), mg(), Vector3(0.35, 0.7, 0))

	func s_bell() -> void:
		var m := m1("metal")
		put(cyl(0.14, 0.32, 0.5), m, Vector3(0, 0.3, 0))
		put(sph(0.14), m, Vector3(0, 0.55, 0))
		put(torus(0.3, 0.34), m, Vector3(0, 0.06, 0))
		put(torus(0.05, 0.08), m2("matte"), Vector3(0, 0.72, 0), Vector3(PI / 2, 0, 0))
		put(sph(0.08), m2("metal"), Vector3(0, 0.02, 0))

	func s_ring() -> void:
		put(torus(0.26, 0.34), m1("metal"), Vector3(0, 0.34, 0), Vector3(PI / 2 - 0.35, 0, 0.15))
		put(cyl(0.13, 0.1, 0.08, 8), m1("metal"), Vector3(0.0, 0.69, 0.1), Vector3(-0.35, 0, 0.15))
		put(sph(0.11, 8), LootModels.mat(c2, "gem"), Vector3(0.0, 0.76, 0.12), Vector3(0, 0.3, 0), Vector3(1, 0.75, 1))
		for i in 4:
			var a := TAU * i / 4.0
			put(sph(0.025), m1("metal"), Vector3(cos(a) * 0.12, 0.73, 0.12 + sin(a) * 0.12))
		if has_glow:
			put(sph(0.05), mg(), Vector3(0.0, 0.79, 0.18))

	func s_brooch() -> void:
		var m := m1("metal")
		put(cyl(0.3, 0.3, 0.05, 24), m, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		put(torus(0.25, 0.3), m, Vector3(0, 0, 0.02), Vector3(PI / 2, 0, 0))
		for i in 3:
			put(sph(0.16), m, Vector3(-0.08 + i * 0.08, 0.05 - i * 0.02, 0.03), Vector3(0, 0, 0.5 + i * 0.4), Vector3(0.5, 1.2, 0.2))
		put(sph(0.08, 10), LootModels.mat(c2, "gem"), Vector3(0, -0.05, 0.08))
		put(cyl(0.015, 0.015, 0.7, 6), m, Vector3(0, 0, -0.04), Vector3(0, 0, 1.2))

	func s_amulet() -> void:
		var m := m1("metal")
		var cen := Vector3(0, 0.3, 0)
		for i in 22:
			var a := -PI * 0.38 + PI * 1.76 * i / 21.0
			put(sph(0.032, 10), m, cen + Vector3(cos(a) * 0.36, sin(a) * 0.4, 0))
		var pend := cen + Vector3(0, -0.52, 0)
		put(cyl(0.2, 0.2, 0.06, 24), m, pend, Vector3(PI / 2, 0, 0))
		put(torus(0.17, 0.22), m2("metal") if c2.get_luminance() < 0.6 else m, pend + Vector3(0, 0, 0.02), Vector3(PI / 2, 0, 0))
		put(sph(0.11, 10), LootModels.mat(c2, "gem"), pend + Vector3(0, 0, 0.05), Vector3.ZERO, Vector3(1, 1.2, 0.6))
		put(torus(0.03, 0.055), m, pend + Vector3(0, 0.24, 0), Vector3(0, PI / 2, 0))
		if has_glow:
			put(sph(0.055), mg(), pend + Vector3(0, 0, 0.11))

	func s_necklace() -> void:
		var cord := LootModels.mat(c2, "matte")
		var cen := Vector3(0, 0.3, 0)
		for i in 26:
			var a := -PI * 0.4 + PI * 1.8 * i / 25.0
			put(sph(0.032), cord, cen + Vector3(cos(a) * 0.38, sin(a) * 0.42, 0))
		for i in 5:
			var a := -PI * 0.5 + (i - 2) * 0.28
			var p := cen + Vector3(cos(a) * 0.38, sin(a) * 0.42, 0)
			put(cyl(0.0, 0.05, 0.22, 10), m1("gloss"), p + Vector3(0, -0.12, 0), Vector3(PI, 0, (i - 2) * 0.2))

	## A light that keeps its colour in a picture (mg() burns out to white).
	func soft() -> Material:
		return LootModels.mat(g, "gem")

	## A cord of plaited reed and a bead of blown glass with a light asleep in it.
	func s_keptglow() -> void:
		for i in 34:
			var a := -PI * 0.42 + PI * 1.84 * i / 33.0
			var out := 0.018 * (1.0 if i % 2 == 0 else -1.0)
			put(sph(0.030, 10), m1("matte") if i % 2 == 0 else m2("matte"), Vector3(cos(a) * (0.36 + out), 0.42 + sin(a) * (0.40 + out), 0), Vector3(0, 0, a), Vector3(0.8, 1.4, 0.8))
		var c := Vector3(0, -0.20, 0)
		put(sph(0.25, 28), LootModels.mat(Color("#2f5a48"), "gem"), c, Vector3.ZERO, Vector3(1.0, 1.12, 0.8))
		# The light: a small curled thing with frills, not quite asleep.
		for i in 9:
			var a := 0.5 + i * 0.55
			put(sph(0.052 - i * 0.0035, 10), soft(), c + Vector3(cos(a) * 0.105, sin(a) * 0.105 - 0.01, 0.185))
		for k: float in [-0.5, 0.0, 0.5]:
			put(sph(0.016, 8), soft(), c + Vector3(0.115 + 0.03 * cos(k), 0.075 + 0.05 * sin(k) + 0.02, 0.19), Vector3(0, 0, k), Vector3(3.0, 0.7, 0.7))
		put(sph(0.035, 10), LootModels.mat(Color("#e8fff0"), "gem"), c + Vector3(-0.12, 0.14, 0.15), Vector3(0, 0, 0.7), Vector3(1.6, 0.6, 0.4))
		# Reeds bound over its shoulders, a knot on top, two blades hanging.
		put(cyl(0.075, 0.14, 0.10, 16), m1("matte"), c + Vector3(0, 0.28, 0))
		for i in 4:
			put(torus(0.070 + i * 0.014, 0.100 + i * 0.014, 20), m2("matte") if i % 2 == 1 else m1("matte"), c + Vector3(0, 0.325 - i * 0.026, 0))
		for i in 8:
			var a := TAU * i / 8.0
			put(cyl(0.010, 0.016, 0.22, 6), m1("matte"), c + Vector3(cos(a) * 0.185, 0.16, sin(a) * 0.15), Vector3(-sin(a) * 0.45, 0, cos(a) * 0.62))
		for s: float in [-1.0, 1.0]:
			put(cyl(0.0, 0.022, 0.32, 5), m2("matte"), c + Vector3(s * 0.19, 0.12, 0.13), Vector3(0.1, 0, PI + s * 0.28), Vector3(1, 1, 0.3))

	## The last inch of a very old candle in a cage of black iron, on a chain.
	func s_candleend() -> void:
		var iron := m2("metal")
		for i in 24:
			var a := -PI * 0.38 + PI * 1.76 * i / 23.0
			var along := Vector3(-sin(a) * 0.36, cos(a) * 0.40, 0).normalized()
			var flat := Vector3.BACK if i % 2 == 0 else along.cross(Vector3.BACK)      # every other link on its edge
			var link := put(torus(0.018, 0.036, 14), iron)
			link.transform = Transform3D(Basis(along * 1.8, flat, along.cross(flat)), Vector3(cos(a) * 0.36, 0.46 + sin(a) * 0.40, 0))
		var c := Vector3(0, -0.36, 0)
		put(cyl(0.26, 0.20, 0.05, 24), iron, c)
		put(torus(0.24, 0.285), LootModels.mat(Color("#b08a3e"), "metal"), c + Vector3(0, 0.03, 0))
		put(cyl(0.05, 0.0, 0.10, 8), iron, c + Vector3(0, -0.07, 0), Vector3.ZERO)
		put(cyl(0.135, 0.165, 0.22, 20), m1("gloss"), c + Vector3(0, 0.13, 0))
		put(torus(0.085, 0.145, 20), m1("gloss"), c + Vector3(0, 0.235, 0))
		for i in 7:
			var a := i * 0.93
			var l: float = [0.16, 0.09, 0.19, 0.12, 0.17, 0.07, 0.14][i]
			put(cyl(0.020, 0.026, l, 8), m1("gloss"), c + Vector3(cos(a) * 0.150, 0.235 - l * 0.5, sin(a) * 0.150))
			put(sph(0.032, 10), m1("gloss"), c + Vector3(cos(a) * 0.153, 0.235 - l, sin(a) * 0.153))
		put(cyl(0.012, 0.014, 0.07, 6), LootModels.mat(Color("#1a1418"), "matte"), c + Vector3(0, 0.27, 0))
		put(sph(0.055, 14), soft(), c + Vector3(0, 0.335, 0), Vector3.ZERO, Vector3(0.85, 1.25, 0.85))
		put(cyl(0.0, 0.045, 0.13, 14), soft(), c + Vector3(0, 0.425, 0))
		# The cage closes over it like the snuffers of the town.
		for i in 6:
			var a := TAU * i / 6.0 + 0.26
			var p := Vector3(cos(a), 0, sin(a))
			for k in 6:
				var t0 := k / 6.0
				var t1 := (k + 1) / 6.0
				var q0 := c + p * (0.262 * cos(t0 * PI * 0.44)) + Vector3(0, 0.04 + 0.56 * t0, 0)
				var q1 := c + p * (0.262 * cos(t1 * PI * 0.44)) + Vector3(0, 0.04 + 0.56 * t1, 0)
				var bar := put(cyl(0.012, 0.012, q0.distance_to(q1) * 1.08, 6), iron)
				bar.transform = Transform3D(Basis(Quaternion(Vector3.UP, (q1 - q0).normalized())), (q0 + q1) * 0.5)
		put(cyl(0.02, 0.085, 0.10, 12), LootModels.mat(Color("#b08a3e"), "metal"), c + Vector3(0, 0.63, 0))
		put(torus(0.025, 0.048, 14), iron, c + Vector3(0, 0.71, 0), Vector3(PI / 2, 0, 0))

	## A ship's-brass ring whose stone is a porthole with the sea behind it.
	func s_tideglass() -> void:
		var brass := m1("metal")
		put(torus(0.27, 0.345, 40), brass, Vector3(0, -0.12, 0), Vector3(PI / 2, 0, 0), Vector3(1, 1.5, 1))
		for i in 26:
			var a := TAU * i / 26.0
			put(sph(0.021, 8), LootModels.mat(Color("#e8dcc0"), "matte"), Vector3(cos(a) * 0.345, -0.12 + sin(a) * 0.345, 0.0), Vector3(0, 0, a), Vector3(0.7, 1.6, 2.4))
		var c := Vector3(0, 0.34, 0.03)
		put(cyl(0.245, 0.20, 0.13, 32), brass, c + Vector3(0, 0, -0.02), Vector3(PI / 2, 0, 0))
		put(torus(0.185, 0.255, 36), brass, c + Vector3(0, 0, 0.05), Vector3(PI / 2, 0, 0))
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			put(sph(0.024, 10), LootModels.mat(Color("#7a5a28"), "metal"), c + Vector3(cos(a) * 0.222, sin(a) * 0.222, 0.088))
		# Night above, water below, and a wave with a light on it between.
		put(cyl(0.19, 0.19, 0.03, 32), LootModels.mat(Color("#16283f"), "gem"), c + Vector3(0, 0, 0.055), Vector3(PI / 2, 0, 0))
		for row in 3:
			for i in 9:
				var x := (i - 4) * 0.038
				var y := -0.015 - row * 0.05 + sin(i * 1.5 + row * 1.3) * 0.016
				if Vector2(x, y).length() < 0.165:
					put(sph(0.032, 10), LootModels.mat(c2.lerp(Color("#d8f4f8"), 0.55 - row * 0.25), "gem"), c + Vector3(x, y - 0.012, 0.066 + row * 0.004), Vector3.ZERO, Vector3(1.1, 0.75, 0.35))
		put(sph(0.034, 12), soft(), c + Vector3(0.055, 0.085, 0.075), Vector3.ZERO, Vector3(1, 1, 0.4))
		for i in 3:
			put(sph(0.009, 6), soft(), c + Vector3(-0.03 - i * 0.035, 0.05 + (i % 2) * 0.05, 0.075))
		for s: float in [-1.0, 1.0]:
			put(sph(0.05, 12), LootModels.mat(Color("#d8846a"), "gloss"), Vector3(s * 0.255, 0.17, 0.02), Vector3(0, 0, s * 0.6), Vector3(0.8, 1.5, 0.9))

	func s_locket() -> void:
		var m := m1("metal")
		put(sph(0.28), m, Vector3(0, 0, 0), Vector3.ZERO, Vector3(0.9, 1.1, 0.35))
		put(torus(0.24, 0.27), m, Vector3(0, 0, 0.03), Vector3(PI / 2, 0, 0), Vector3(0.9, 1, 1.1))
		put(sph(0.06), LootModels.mat(c2, "gem"), Vector3(0, 0.05, 0.1))
		put(torus(0.04, 0.07), m, Vector3(0, 0.33, 0), Vector3(0, PI / 2, 0))
		for i in 8:
			var a := PI * 0.3 + PI * 0.4 * i / 7.0
			put(sph(0.026, 10), m, Vector3(cos(a) * 0.3, 0.3 + sin(a) * 0.3, 0))

	func s_torc() -> void:
		var m := m1("metal")
		var t := torus(0.36, 0.44, 40)
		put(t, m, Vector3.ZERO, Vector3(PI / 2 - 0.4, 0, 0), Vector3(1, 1, 1))
		for s in [-1.0, 1.0]:
			put(sph(0.1), m2("metal"), Vector3(0.12 * s, -0.36, 0.15))
		root.rotation.y = 0.3

	func s_sigil() -> void:
		var m := m1("metal")
		put(cyl(0.34, 0.34, 0.07, 8), m, Vector3.ZERO, Vector3(PI / 2, PI / 8, 0))
		put(cyl(0.26, 0.26, 0.08, 8), m2("metal"), Vector3(0, 0, 0.01), Vector3(PI / 2, PI / 8, 0))
		put(prism(Vector3(0.22, 0.3, 0.06)), m, Vector3(0, 0.02, 0.05))
		put(box(Vector3(0.05, 0.2, 0.06)), m, Vector3(0, -0.12, 0.05))
		if has_glow:
			put(sph(0.05), mg(), Vector3(0, 0.0, 0.09))
		root.rotation.y = 0.35

	func s_brand() -> void:
		put(cyl(0.035, 0.035, 0.9, 10), LootModels.mat(Color("#3a3430"), "metal"), Vector3(0, 0, 0))
		put(cyl(0.06, 0.06, 0.3, 10), LootModels.mat(Color("#4a2a1c"), "matte"), Vector3(0, -0.45, 0))
		put(torus(0.16, 0.22), m1("metal"), Vector3(0, 0.55, 0), Vector3(PI / 2, 0, 0))
		put(box(Vector3(0.05, 0.3, 0.05)), m1("metal"), Vector3(0, 0.55, 0))
		put(box(Vector3(0.3, 0.05, 0.05)), m1("metal"), Vector3(0, 0.55, 0))
		if has_glow:
			put(torus(0.17, 0.21), mg(), Vector3(0, 0.55, 0.01), Vector3(PI / 2, 0, 0))
		root.rotation.z = -0.6

	func s_crown() -> void:
		var m := m1("metal")
		put(cyl(0.42, 0.4, 0.2, 32), m, Vector3(0, 0.1, 0))
		put(cyl(0.38, 0.36, 0.21, 32), LootModels.mat(Color("#2a1c24"), "matte"), Vector3(0, 0.11, 0))
		for i in 7:
			var a := TAU * i / 7.0
			put(prism(Vector3(0.18, 0.3 + 0.1 * (i % 2), 0.04)), m, Vector3(cos(a) * 0.41, 0.33 + 0.05 * (i % 2), sin(a) * 0.41), Vector3(0, -a + PI / 2, 0))
			put(sph(0.045), LootModels.mat(c2, "gem"), Vector3(cos(a) * 0.43, 0.12, sin(a) * 0.43))
		if has_glow:
			put(sph(0.07), mg(), Vector3(0, 0.12, 0.43))
		root.rotation.x = 0.35

	func s_idol() -> void:
		var m := m1("gloss")
		put(cyl(0.22, 0.26, 0.12), m2("matte"), Vector3(0, 0.06, 0))
		put(cyl(0.12, 0.17, 0.45), m, Vector3(0, 0.35, 0))
		put(sph(0.15), m, Vector3(0, 0.66, 0))
		for s in [-1.0, 1.0]:
			put(caps(0.05, 0.35), m, Vector3(0.16 * s, 0.38, 0.04), Vector3(0.5, 0, 0.25 * s))
			put(sph(0.035), mg() if has_glow else m2("gem"), Vector3(0.055 * s, 0.68, 0.13))
		put(prism(Vector3(0.28, 0.16, 0.1)), m, Vector3(0, 0.82, 0))

	func s_mask() -> void:
		var m := m1("metal")
		put(sph(0.4), m, Vector3.ZERO, Vector3.ZERO, Vector3(0.85, 1.05, 0.35))
		for s in [-1.0, 1.0]:
			put(sph(0.08), LootModels.mat(Color("#0e0a10"), "matte"), Vector3(0.14 * s, 0.08, 0.12), Vector3.ZERO, Vector3(1.4, 0.7, 0.5))
			put(box(Vector3(0.18, 0.03, 0.03)), m2("matte"), Vector3(0.14 * s, 0.2, 0.12), Vector3(0, 0, -0.25 * s))
		put(prism(Vector3(0.1, 0.18, 0.08)), m, Vector3(0, -0.03, 0.14))
		put(box(Vector3(0.18, 0.025, 0.03)), LootModels.mat(Color("#0e0a10"), "matte"), Vector3(0, -0.2, 0.12))
		root.rotation.y = 0.3

	func s_scarab() -> void:
		put(sph(0.3), m1("metal"), Vector3(0, 0.1, 0.05), Vector3.ZERO, Vector3(0.85, 0.45, 1.1))
		put(box(Vector3(0.02, 0.06, 0.6)), m2("gem"), Vector3(0, 0.22, 0.05))
		put(sph(0.14), m1("metal"), Vector3(0, 0.08, -0.34), Vector3.ZERO, Vector3(1, 0.6, 0.8))
		for s in [-1.0, 1.0]:
			put(sph(0.22), m2("gem"), Vector3(0.12 * s, 0.16, 0.1), Vector3(0, 0.3 * s, 0), Vector3(0.5, 0.3, 1.0))
			for k in 3:
				put(cyl(0.015, 0.015, 0.25, 6), m1("metal"), Vector3(0.28 * s, 0.03, -0.1 + k * 0.16), Vector3(0, 0, PI / 2 + 0.2 * s))
		root.rotation = Vector3(0.6, 0.6, 0)

	func s_plaque() -> void:
		put(box(Vector3(0.55, 0.75, 0.06)), m1("metal"))
		put(box(Vector3(0.42, 0.62, 0.065)), m2("matte"), Vector3(0, 0, 0.005))
		put(sph(0.1), m1("metal"), Vector3(0, 0.15, 0.04), Vector3.ZERO, Vector3(1, 1.1, 0.4))
		put(cyl(0.06, 0.13, 0.3), m1("metal"), Vector3(0, -0.1, 0.04), Vector3.ZERO, Vector3(1, 1, 0.3))
		put(torus(0.11, 0.13), LootModels.mat(Color("#e0b04e"), "metal"), Vector3(0, 0.15, 0.05), Vector3(PI / 2, 0, 0))
		root.rotation.y = 0.35

	func s_disc() -> void:
		var m := m1("metal")
		put(cyl(0.42, 0.42, 0.08, 32), m, Vector3.ZERO, Vector3(PI / 2, 0, 0))
		for i in 12:
			var a := TAU * i / 12.0
			put(prism(Vector3(0.1, 0.14, 0.06)), m, Vector3(cos(a) * 0.48, sin(a) * 0.48, 0), Vector3(0, 0, a - PI / 2))
		put(cyl(0.2, 0.2, 0.1, 24), mg() if has_glow else m2("gem"), Vector3(0, 0, 0.01), Vector3(PI / 2, 0, 0))
		root.rotation.y = 0.35

	func s_lens() -> void:
		put(torus(0.3, 0.36), m2("metal"), Vector3(0, 0.1, 0), Vector3(PI / 2, 0, 0))
		put(cyl(0.31, 0.31, 0.04, 32), LootModels.mat(c1, "gem"), Vector3(0, 0.1, 0), Vector3(PI / 2, 0, 0))
		put(cyl(0.04, 0.04, 0.4, 10), m2("metal"), Vector3(0, -0.45, 0))
		if has_glow:
			put(sph(0.06), mg(), Vector3(0.1, 0.2, 0.04))
		root.rotation = Vector3(0, 0.45, 0.25)

	func s_lantern() -> void:
		var m := m1("metal")
		put(cyl(0.22, 0.26, 0.06, 8), m, Vector3(0, 0.02, 0))
		put(cyl(0.18, 0.2, 0.46, 8), LootModels.mat(Color("#f0e8d0"), "gem"), Vector3(0, 0.28, 0))
		put(sph(0.1), mg() if has_glow else LootModels.mat(Color("#ffd27a"), "glow"), Vector3(0, 0.28, 0))
		for i in 4:
			var a := TAU * i / 4.0 + PI / 8
			put(box(Vector3(0.03, 0.48, 0.03)), m, Vector3(cos(a) * 0.2, 0.28, sin(a) * 0.2))
		put(cyl(0.05, 0.26, 0.2, 8), m, Vector3(0, 0.6, 0))
		put(torus(0.06, 0.09), m, Vector3(0, 0.76, 0), Vector3(PI / 2, 0, 0))

	func s_cage() -> void:
		var m := m1("metal")
		put(cyl(0.24, 0.24, 0.04, 8), m, Vector3(0, 0.02, 0))
		put(cyl(0.2, 0.2, 0.04, 8), m, Vector3(0, 0.52, 0))
		for i in 6:
			var a := TAU * i / 6.0
			put(box(Vector3(0.025, 0.5, 0.025)), m, Vector3(cos(a) * 0.21, 0.27, sin(a) * 0.21))
		put(cyl(0.04, 0.2, 0.16, 8), m, Vector3(0, 0.62, 0))
		put(torus(0.06, 0.09), m2("metal"), Vector3(0, 0.75, 0), Vector3(PI / 2, 0, 0))

	func s_wick() -> void:
		put(cyl(0.16, 0.18, 0.3, 16), LootModels.mat(Color("#efe4c8"), "gloss"), Vector3(0, 0.15, 0))
		put(cyl(0.012, 0.012, 0.12, 6), LootModels.mat(Color("#1a1418"), "matte"), Vector3(0, 0.36, 0))
		put(sph(0.06), mg(), Vector3(0, 0.46, 0), Vector3.ZERO, Vector3(0.8, 1.6, 0.8))
		put(cyl(0.24, 0.26, 0.04, 16), LootModels.mat(Color("#8a90a0"), "metal"), Vector3(0, 0.02, 0))

	func s_chess() -> void:
		var m := m1("gloss")
		put(cyl(0.22, 0.26, 0.1, 24), m, Vector3(0, 0.05, 0))
		put(torus(0.19, 0.24), m, Vector3(0, 0.12, 0))
		put(cyl(0.11, 0.18, 0.4, 24), m, Vector3(0, 0.34, 0))
		put(torus(0.1, 0.16), m2("gloss"), Vector3(0, 0.55, 0))
		# A crowned top: little crenellations work for every piece at icon size.
		put(cyl(0.16, 0.12, 0.16, 24), m, Vector3(0, 0.66, 0))
		for i in 5:
			var a := TAU * i / 5.0
			put(box(Vector3(0.06, 0.08, 0.06)), m, Vector3(cos(a) * 0.12, 0.77, sin(a) * 0.12))
		put(sph(0.05), m2("gem"), Vector3(0, 0.8, 0))

	func s_chessboard() -> void:
		for x in 4:
			for z in 4:
				put(box(Vector3(0.2, 0.06, 0.2)), m1("gloss") if (x + z) % 2 == 0 else m2("gloss"), Vector3(-0.3 + x * 0.2, 0, -0.3 + z * 0.2))
		put(box(Vector3(0.86, 0.05, 0.86)), LootModels.mat(Color("#6a4a2e"), "gloss"), Vector3(0, -0.04, 0))
		for p in [Vector3(-0.2, 0, -0.2), Vector3(0.2, 0, 0.0), Vector3(0.0, 0, 0.2)]:
			var piece := Node3D.new()
			piece.position = p + Vector3(0, 0.03, 0)
			piece.scale = Vector3.ONE * 0.4
			root.add_child(piece)
			put(cyl(0.11, 0.18, 0.4, 16), m1("gloss") if p.x < 0 else m2("gloss"), Vector3(0, 0.2, 0), Vector3.ZERO, Vector3.ONE, piece)
			put(sph(0.13), m1("gloss") if p.x < 0 else m2("gloss"), Vector3(0, 0.48, 0), Vector3.ZERO, Vector3.ONE, piece)
		if has_glow:
			put(sph(0.05), mg(), Vector3(0.2, 0.25, 0.0))
		root.rotation.x = 0.45

	func s_bread() -> void:
		put(sph(0.36), m1("matte"), Vector3(0, 0.15, 0), Vector3.ZERO, Vector3(1.3, 0.6, 0.9))
		for i in 3:
			put(box(Vector3(0.05, 0.04, 0.5)), m2("matte"), Vector3(-0.2 + i * 0.2, 0.34, 0), Vector3(0, 0.4, 0))

	func s_bundle() -> void:
		root.rotation = Vector3(0.5, 0.6, 0)
		put(box(Vector3(0.6, 0.3, 0.4)), m2("matte"), Vector3(0, 0.15, 0))
		put(cyl(0.1, 0.1, 0.6), m1("matte"), Vector3(0, 0.35, 0), Vector3(0, 0, PI / 2))
		put(box(Vector3(0.05, 0.32, 0.42)), m1("matte"), Vector3(0.15, 0.15, 0))
		put(box(Vector3(0.05, 0.32, 0.42)), m1("matte"), Vector3(-0.15, 0.15, 0))

	func s_key() -> void:
		var m := m1("metal")
		put(torus(0.12, 0.18), m, Vector3(0, 0.35, 0), Vector3(PI / 2, 0, 0))
		put(cyl(0.035, 0.035, 0.6, 10), m, Vector3(0, -0.05, 0))
		put(box(Vector3(0.14, 0.05, 0.04)), m, Vector3(0.07, -0.28, 0))
		put(box(Vector3(0.1, 0.05, 0.04)), m, Vector3(0.05, -0.18, 0))
		if has_glow:
			put(sph(0.05), mg(), Vector3(0, 0.35, 0))
		root.rotation.z = -0.6
