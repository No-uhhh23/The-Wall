extends RefCounted
## The small things side quests ask you to find, built from a few shapes each.
## make() returns a node standing on y = 0 that catches the eye but isn't a beam
## of light: a slow glint, and a soft lamp on the ones that glow by nature.

const SCULPTED := "res://models/quest/%s.res"      # tools/sculpt/town_things.py


static func make(kind: String, rng_seed := 1) -> Node3D:
	var n := Node3D.new()
	n.name = "Quest_" + kind
	if ResourceLoader.exists(SCULPTED % kind):
		_sculpted(n, load(SCULPTED % kind))
		return n
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var wood := ArtStyle.toon(Color(0.42, 0.27, 0.15))
	var dark := ArtStyle.toon(Color(0.2, 0.14, 0.1))
	var stone := ArtStyle.toon(Color(0.5, 0.51, 0.5))
	var moss := ArtStyle.toon(Color(0.34, 0.42, 0.22))
	var paper := ArtStyle.toon(Color(0.88, 0.82, 0.66))
	var gold := ArtStyle.toon(Color(0.85, 0.64, 0.25))
	var iron := ArtStyle.toon(Color(0.35, 0.36, 0.4))
	match kind:
		"fiddle":
			var f := _group(n, Vector3(0, 0.12, 0), Vector3(-PI / 2 + 0.2, 0.6, 0))
			_ball(f, Vector3(0, 0, 0), Vector3(0.34, 0.3, 0.09), wood)
			_ball(f, Vector3(0, 0.22, 0), Vector3(0.26, 0.24, 0.085), wood)
			_box(f, Vector3(0, 0.5, 0.01), Vector3(0.035, 0.42, 0.03), dark)
			_ball(f, Vector3(0, 0.73, 0.02), Vector3(0.05, 0.08, 0.05), gold)
			for x in [-0.012, 0.0, 0.012]:
				_box(f, Vector3(x, 0.3, 0.055), Vector3(0.003, 0.75, 0.003), paper)
			_box(n, Vector3(0.1, 0.02, 0.1), Vector3(0.9, 0.05, 0.7), ArtStyle.cloth(Color(0.3, 0.2, 0.34)), Vector3(0, 0.4, 0))
		"cairn", "stone", "barrow":
			if kind == "cairn":
				for i in 12:
					var y := floorf(i / 4.0) * 0.17
					var a := i * 1.7
					_ball(n, Vector3(cos(a) * (0.32 - y * 0.5), y + 0.1, sin(a) * (0.32 - y * 0.5)), Vector3(0.36, 0.22, 0.3) * rng.randf_range(0.8, 1.2), stone, Vector3(0, a, 0))
				_ball(n, Vector3(0, 0.62, 0), Vector3(0.3, 0.2, 0.26), stone)
			elif kind == "stone":
				_box(n, Vector3(0, 1.5, 0), Vector3(1.3, 3.2, 0.7), stone, Vector3(0.04, 0.2, -0.05))
				_ball(n, Vector3(0, 3.05, 0), Vector3(1.25, 0.7, 0.68), stone)
				for i in 9:
					_box(n, Vector3(-0.35 + (i % 3) * 0.35, 1.2 + (i / 3) * 0.5, 0.38), Vector3(0.16, 0.05, 0.04), ArtStyle.glow(Color(0.55, 0.8, 1.0), 1.6), Vector3(0, 0.2, i * 0.9))
				_ball(n, Vector3(0.3, 0.12, 0.2), Vector3(1.8, 0.35, 1.3), moss)
				_lamp(n, Vector3(0, 1.7, 1.2), Color(0.55, 0.8, 1.0))
			else:
				_ball(n, Vector3(0, 0.2, -3.2), Vector3(8.0, 4.2, 6.5), moss)
				for x in [-0.95, 0.95]:
					_box(n, Vector3(x, 0.95, 0.1), Vector3(0.5, 2.0, 0.6), stone, Vector3(0, 0, x * 0.05))
				_box(n, Vector3(0, 2.1, 0.1), Vector3(2.8, 0.45, 0.8), stone, Vector3(0, 0, 0.03))
				_box(n, Vector3(0, 0.95, -0.1), Vector3(1.5, 1.9, 0.3), ArtStyle.toon(Color(0.04, 0.04, 0.06)))
		"flower":
			_box(n, Vector3(0, 0.2, 0), Vector3(0.025, 0.4, 0.025), moss, Vector3(0.1, 0, 0.1))
			for i in 4:
				var a := i * TAU / 4.0
				_ball(n, Vector3(cos(a) * 0.14, 0.04, sin(a) * 0.14), Vector3(0.24, 0.03, 0.08), moss, Vector3(0, -a, 0.2))
			var bell := ArtStyle.glow(Color(0.6, 0.85, 1.0), 1.3)
			for i in 3:
				var a := i * TAU / 3.0 + 0.4
				_cone(n, Vector3(cos(a) * 0.09, 0.4 - i * 0.07, sin(a) * 0.09), 0.02, 0.075, 0.12, bell)
			_lamp(n, Vector3(0, 0.6, 0), Color(0.6, 0.85, 1.0))
		"mushroom":
			var pink := ArtStyle.glow(Color(1.0, 0.45, 0.68), 0.9)
			for i in 3:
				var p := Vector3(cos(i * 2.2), 0, sin(i * 2.2)) * 0.14 * i
				var h := 0.34 - i * 0.09
				_cone(n, p + Vector3(0, h * 0.5, 0), h * 0.16, h * 0.22, h, paper)
				_ball(n, p + Vector3(0, h, 0), Vector3(h * 1.3, h * 0.75, h * 1.3), pink)
			_lamp(n, Vector3(0, 0.5, 0), Color(1.0, 0.5, 0.75))
		"badge", "crown", "parcel", "letter", "paper", "crate":
			match kind:
				"badge":
					_cone(n, Vector3(0, 0.08, 0), 0.11, 0.13, 0.03, ArtStyle.toon(Color(0.75, 0.78, 0.84)), Vector3(0.5, 0, 0))
					_ball(n, Vector3(0, 0.1, 0.01), Vector3(0.1, 0.05, 0.1), gold)
					_ball(n, Vector3(0.3, 0.03, -0.1), Vector3(0.9, 0.1, 0.7), ArtStyle.toon(Color(0.13, 0.12, 0.12)))
				"crown":
					_ball(n, Vector3(0, 0.15, 0), Vector3(0.7, 0.4, 0.6), stone)
					for i in 9:
						var a := i * TAU / 9.0
						_box(n, Vector3(cos(a) * 0.15, 0.42, sin(a) * 0.15), Vector3(0.11, 0.07, 0.02), gold, Vector3(0, PI / 2 - a, 0))
						_cone(n, Vector3(cos(a) * 0.15, 0.5, sin(a) * 0.15), 0.0, 0.025, 0.11, gold)
					_lamp(n, Vector3(0, 0.8, 0.2), Color(1.0, 0.8, 0.4))
				"parcel":
					_box(n, Vector3(0, 0.14, 0), Vector3(0.42, 0.28, 0.3), ArtStyle.toon(Color(0.62, 0.48, 0.3)), Vector3(0, 0.3, 0))
					_box(n, Vector3(0, 0.145, 0), Vector3(0.44, 0.285, 0.035), dark, Vector3(0, 0.3, 0))
					_box(n, Vector3(0, 0.145, 0), Vector3(0.035, 0.285, 0.31), dark, Vector3(0, 0.3, 0))
					_ball(n, Vector3(0, 0.29, 0), Vector3(0.09, 0.03, 0.09), ArtStyle.toon(Color(0.65, 0.12, 0.1)))
				"crate":
					_box(n, Vector3(0, 0.32, 0), Vector3(0.62, 0.6, 0.62), wood, Vector3(0.05, rng.randf() * TAU, 0.08))
					for y in [0.08, 0.56]:
						_box(n, Vector3(0, y, 0), Vector3(0.68, 0.07, 0.68), dark, Vector3(0.05, n.get_child(0).rotation.y, 0.08))
					_box(n, Vector3(0, 0.63, 0), Vector3(0.2, 0.01, 0.26), paper, Vector3(0.05, 0.4, 0.08))
				_:
					for i in (4 if kind == "paper" else 2):
						_box(n, Vector3(rng.randf_range(-0.2, 0.2), 0.02 + i * 0.012, rng.randf_range(-0.15, 0.15)), Vector3(0.2, 0.008, 0.28), paper, Vector3(0, rng.randf() * TAU, 0.03))
					_ball(n, Vector3(0.05, 0.06, 0), Vector3(0.05, 0.02, 0.05), ArtStyle.toon(Color(0.65, 0.12, 0.1)))
		"frog":
			_ball(n, Vector3(0, 0.1, 0), Vector3(0.26, 0.19, 0.28), stone)
			_ball(n, Vector3(0, 0.17, 0.1), Vector3(0.2, 0.12, 0.16), stone)
			for x in [-0.06, 0.06]:
				_ball(n, Vector3(x, 0.24, 0.12), Vector3(0.07, 0.07, 0.07), stone)
				_ball(n, Vector3(x * 1.05, 0.245, 0.15), Vector3(0.03, 0.03, 0.03), dark)
				_ball(n, Vector3(x * 2.2, 0.05, 0.02), Vector3(0.1, 0.09, 0.2), stone)
			_ball(n, Vector3(-0.04, 0.19, -0.05), Vector3(0.14, 0.03, 0.12), moss)
		"lamp":
			_box(n, Vector3(0, 0.9, 0), Vector3(0.09, 1.8, 0.09), wood, Vector3(0, 0, 0.05))
			_box(n, Vector3(0.17, 1.75, 0), Vector3(0.4, 0.05, 0.05), wood)
			_box(n, Vector3(0.32, 1.52, 0), Vector3(0.16, 0.24, 0.16), ArtStyle.glow(Color(1.0, 0.75, 0.4), 1.6))
			_cone(n, Vector3(0.32, 1.7, 0), 0.02, 0.14, 0.1, iron)
			_lamp(n, Vector3(0.32, 1.4, 0), Color(1.0, 0.75, 0.4))
		"pyre", "pyre_lit", "camp":
			var r := 1.0 if kind != "camp" else 0.55
			for i in 11:
				var a := i * TAU / 11.0
				_ball(n, Vector3(cos(a) * r, 0.12, sin(a) * r), Vector3(0.36, 0.28, 0.3) * r, stone, Vector3(0, a, 0))
			for i in 8:
				var a := i * TAU / 8.0
				_box(n, Vector3(cos(a) * 0.35 * r, 0.75 * r, sin(a) * 0.35 * r), Vector3(0.12, 1.6, 0.12) * r, wood, Vector3(sin(a) * 0.42, 0, -cos(a) * -0.42))
			if kind != "pyre":
				for i in 7:
					var fl := _cone(n, Vector3(rng.randf_range(-0.3, 0.3) * r, 0.9 * r, rng.randf_range(-0.3, 0.3) * r), 0.0, 0.22 * r, rng.randf_range(1.0, 2.0) * r,
						ArtStyle.glow(Color(1.0, rng.randf_range(0.35, 0.7), 0.15), 2.6))
					var tw := fl.create_tween().set_loops()
					tw.tween_property(fl, "scale", Vector3(0.8, 1.25, 0.8), rng.randf_range(0.15, 0.3))
					tw.tween_property(fl, "scale", Vector3(1.1, 0.8, 1.1), rng.randf_range(0.15, 0.3))
				var l := _lamp(n, Vector3(0, 1.6 * r, 0), Color(1.0, 0.6, 0.25))
				l.omni_range = 18.0 * r
				l.light_energy = 3.0
				n.add_child(_smoke(r))
			if kind == "camp":
				for i in 3:
					_ball(n, Vector3(cos(i * 1.9) * 1.9, 0.04, sin(i * 1.9) * 1.9), Vector3(0.62, 0.2, 1.6), ArtStyle.cloth(Color.from_hsv(rng.randf(), 0.35, 0.4)), Vector3(0, -i * 1.9, 0))
				_box(n, Vector3(-1.7, 0.2, -1.6), Vector3(0.7, 0.4, 0.45), wood, Vector3(0, 0.6, 0))
		"track":
			for i in 5:
				var p := Vector3(0.16 * (1 if i % 2 else -1), 0.015, -i * 0.45)
				_ball(n, p, Vector3(0.14, 0.02, 0.2), dark)
				for t in 3:
					_ball(n, p + Vector3((t - 1) * 0.06, 0, -0.13), Vector3(0.04, 0.02, 0.07), dark)
		"stocks":
			for x in [-0.75, 0.75]:
				_box(n, Vector3(x, 0.7, 0), Vector3(0.16, 1.4, 0.16), wood)
			_box(n, Vector3(0, 0.95, 0), Vector3(1.6, 0.18, 0.1), wood)
			_box(n, Vector3(0, 1.14, 0), Vector3(1.6, 0.18, 0.1), wood, Vector3(0, 0, 0.02))
			_box(n, Vector3(0.6, 1.05, 0.07), Vector3(0.12, 0.16, 0.04), iron)
	if not kind in ["barrow", "pyre", "pyre_lit", "camp", "stocks", "lamp"]:
		n.add_child(_glint())
	MeshMerge.merge_children(n)      # its little shapes in one mesh for each material
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if m.material_override is ShaderMaterial and m.visibility_range_end == 0.0:
			m.visibility_range_end = 160.0
	return n


## A thing with a model of its own. The model says what light it gives.
static func _sculpted(n: Node3D, mesh: ArrayMesh) -> void:
	var shape: Dictionary = mesh.get_meta("shape")
	var g: Array = shape.get("glow", [1.0, 0.9, 0.7])
	var c := Color(g[0], g[1], g[2])
	var m := MeshInstance3D.new()
	m.name = "Body"
	m.mesh = mesh
	for i in mesh.get_surface_count():
		m.set_surface_override_material(i, preload("res://scripts/quests/towns/town_creature.gd").material(mesh.surface_get_name(i), c, true))
	m.visibility_range_end = 200.0
	n.add_child(m)
	if shape.has("lamp"):
		var l := _lamp(n, Vector3(shape.lamp[0], shape.lamp[1], -float(shape.lamp[2])), c)
		l.omni_range = float(shape.lamp[3])
	if not shape.has("lamp") or mesh.get_aabb().size.y < 0.6:
		var gl := _glint()
		gl.position.y = mesh.get_aabb().end.y + 0.25
		n.add_child(gl)


static func _mi(p: Node3D, mesh: Mesh, at: Vector3, scl: Vector3, mat: Material, rot: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.position = at
	m.rotation = rot
	m.scale = scl
	m.material_override = mat
	p.add_child(m)
	return m


static func _group(p: Node3D, at: Vector3, rot: Vector3) -> Node3D:
	var g := Node3D.new()
	g.position = at
	g.rotation = rot
	p.add_child(g)
	return g


static func _box(p: Node3D, at: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return _mi(p, b, at, Vector3.ONE, mat, rot)


static func _ball(p: Node3D, at: Vector3, size: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = 0.5
	s.height = 1.0
	s.radial_segments = 14
	s.rings = 7
	return _mi(p, s, at, size, mat, rot)


static func _cone(p: Node3D, at: Vector3, top: float, bottom: float, h: float, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 12
	c.rings = 1
	return _mi(p, c, at, Vector3.ONE, mat, rot)


static func _lamp(p: Node3D, at: Vector3, col: Color) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = col
	l.light_energy = 1.0
	l.omni_range = 3.5
	l.distance_fade_enabled = true
	l.distance_fade_begin = 50.0
	p.add_child(l)
	return l


## A four-pointed sparkle that comes and goes.
static func _glint() -> Node3D:
	var g := Node3D.new()
	g.position = Vector3(0, 0.75, 0)
	var mat := ArtStyle.glow(Color(1.0, 0.95, 0.75), 2.4)
	for r in [0.0, PI / 2]:
		var m := _box(g, Vector3.ZERO, Vector3(0.035, 0.3, 0.035), mat, Vector3(0, 0, r))
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	g.ready.connect(func() -> void:
		var tw := g.create_tween().set_loops()
		tw.tween_property(g, "scale", Vector3.ONE, 0.35).from(Vector3.ONE * 0.01)
		tw.parallel().tween_property(g, "rotation:y", PI, 0.7).from(0.0)
		tw.tween_property(g, "scale", Vector3.ONE * 0.01, 0.35)
		tw.tween_interval(1.1))
	return g


static func _smoke(r: float) -> CPUParticles3D:
	var s := CPUParticles3D.new()
	var q := SphereMesh.new()
	q.radius = 0.35
	q.height = 0.7
	q.radial_segments = 8
	q.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	q.material = m
	s.mesh = q
	s.amount = 22
	s.lifetime = 9.0
	s.preprocess = 9.0
	s.position.y = 1.8 * r
	s.direction = Vector3.UP
	s.spread = 8.0
	s.gravity = Vector3(0.25, 0.1, 0.1)
	s.initial_velocity_min = 1.6 * r + 0.6
	s.initial_velocity_max = 2.2 * r + 0.8
	s.scale_amount_min = 0.8
	s.scale_amount_max = 1.5
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.35))
	grow.add_point(Vector2(1, 1.0))
	s.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.35, 0.33, 0.32, 0.4))
	fade.set_color(1, Color(0.6, 0.6, 0.62, 0.0))
	s.color_ramp = fade
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s
