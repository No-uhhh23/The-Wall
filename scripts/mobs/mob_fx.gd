class_name MobFx
extends RefCounted
## Small one-shot effects for monsters: slam shockwaves, death puffs.
## Everything frees itself.

static var _ring_mesh: Mesh
static var _puff_mesh: Mesh


## A flat glowing ring that races out to `radius` and fades, plus a dust burst.
static func shockwave(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	if parent == null:
		return
	if _ring_mesh == null:
		var t := TorusMesh.new()
		t.inner_radius = 0.93
		t.outer_radius = 1.0
		t.rings = 40
		t.ring_segments = 6
		_ring_mesh = t
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ArtStyle.glow(color.lerp(Color(1.0, 0.92, 0.75), 0.4), 2.0)
	m.set_shader_parameter("base_color", Color(color, 1.0))
	ring.material_override = m
	parent.add_child(ring)
	ring.global_position = at + Vector3(0, 0.15, 0)
	ring.scale = Vector3(0.2, 0.5, 0.2)
	var tw := ring.create_tween()
	tw.tween_property(ring, "scale", Vector3(radius, 0.06, radius), 0.28).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float) -> void: m.set_shader_parameter("emission_energy", v), 3.0, 0.0, 0.45)
	tw.tween_callback(ring.queue_free)
	dust(parent, at, Color(0.72, 0.66, 0.56), radius * 0.6, 26)


## A soft puff of dust (or ash, or moss) in the world.
static func dust(parent: Node3D, at: Vector3, color: Color, spread: float, amount: int = 20) -> void:
	if parent == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = amount
	p.lifetime = 1.1
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = maxf(spread * 0.4, 0.2)
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = 1.0 + spread * 0.5
	p.initial_velocity_max = 2.0 + spread
	p.gravity = Vector3(0, -2.0, 0)
	p.damping_min = 2.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.5 + spread * 0.15
	p.scale_amount_max = 1.0 + spread * 0.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.35))
	curve.add_point(Vector2(0.3, 0.85))
	curve.add_point(Vector2(1, 1.25))
	p.scale_amount_curve = curve
	p.mesh = _soft_mesh()
	p.material_override = puff_mat(color)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


static var _soft: Mesh
static var _puffs := {}


static func _soft_mesh() -> Mesh:
	if _soft == null:
		var q := QuadMesh.new()
		q.size = Vector2(0.95, 0.95)
		_soft = q
	return _soft


## Soft dust of a colour (dust_puff.gdshader); shared, so fights don't pile up materials.
static func puff_mat(color: Color, thickness := 0.7, glow := Color.BLACK) -> ShaderMaterial:
	var key := "%s %.2f %s" % [color.to_html(false).left(6), thickness, glow.to_html(false)]
	if not _puffs.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/dust_puff.gdshader")
		m.set_shader_parameter("tint", color)
		m.set_shader_parameter("thickness", thickness)
		m.set_shader_parameter("glow", glow)
		_puffs[key] = m
	return _puffs[key]


static func death_puff(parent: Node3D, at: Vector3, color: Color, size: float) -> void:
	dust(parent, at, color.lerp(Color(0.75, 0.72, 0.68), 0.5), size, int(16 + size * 8))


# --- Death effects (MobDeath "death_fx") -------------------------------------

static var _shard_mesh: Mesh
static var _flake_mesh: Mesh
static var _mote_mesh: Mesh
static var _mats := {}


static func _mat(key: String, make: Callable) -> Material:
	if not _mats.has(key):
		_mats[key] = make.call()
	return _mats[key]


## One burst of particles. o: amount, life, mesh, mat, vel [min, max],
## spread (deg), dir, gravity, radius, scale [min, max], damping, spin.
static func _burst(parent: Node3D, at: Vector3, o: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = o.get("explosive", 0.92)
	p.amount = maxi(int(o.get("amount", 20)), 1)
	p.lifetime = o.get("life", 1.2)
	p.randomness = 0.4
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = o.get("radius", 0.4)
	p.direction = o.get("dir", Vector3.UP)
	p.spread = o.get("spread", 80.0)
	var v: Vector2 = o.get("vel", Vector2(2, 5))
	p.initial_velocity_min = v.x
	p.initial_velocity_max = v.y
	p.gravity = o.get("gravity", Vector3(0, -9.8, 0))
	var dmp: Vector2 = o.get("damping", Vector2(0.5, 1.5))
	p.damping_min = dmp.x
	p.damping_max = dmp.y
	var sc: Vector2 = o.get("scale", Vector2(0.6, 1.2))
	p.scale_amount_min = sc.x
	p.scale_amount_max = sc.y
	var spin: float = o.get("spin", 0.0)
	if spin > 0.0:
		p.angular_velocity_min = -spin
		p.angular_velocity_max = spin
		p.particle_flag_rotate_y = true
		p.angle_min = 0.0
		p.angle_max = 360.0
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1.0))
	curve.add_point(Vector2(0.7, 0.85))
	curve.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = curve
	p.mesh = o.get("mesh", _puff_mesh)
	p.material_override = o.get("mat")
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


static func _ensure_meshes() -> void:
	if _puff_mesh == null:
		var s := SphereMesh.new()
		s.radius = 0.25
		s.height = 0.5
		s.radial_segments = 8
		s.rings = 4
		_puff_mesh = s
	if _shard_mesh == null:
		var c := PrismMesh.new()
		c.size = Vector3(0.12, 0.34, 0.1)
		_shard_mesh = c
	if _flake_mesh == null:
		var b := BoxMesh.new()
		b.size = Vector3(0.16, 0.02, 0.11)
		_flake_mesh = b
	if _mote_mesh == null:
		var m := SphereMesh.new()
		m.radius = 0.05
		m.height = 0.1
		m.radial_segments = 6
		m.rings = 3
		_mote_mesh = m


## The monster's death effect when its body hits the ground (MobDeath).
## colors: the catalog colours. size: the mob's size (bosses bigger).
static func death_burst(parent: Node3D, at: Vector3, kind: StringName, colors: Dictionary, size: float) -> void:
	if parent == null:
		return
	_ensure_meshes()
	var skin: Color = colors.get("skin", Color(0.5, 0.45, 0.4))
	var glow_c: Color = colors.get("glow", colors.get("eye", Color(1, 0.8, 0.4)))
	var k := clampf(size, 0.5, 6.0)
	match kind:
		&"embers":
			var ember := _mat("ember", func() -> Material: return ArtStyle.glow(Color(1.0, 0.5, 0.15), 4.0))
			_burst(parent, at, {"amount": 30 * k, "life": 2.2, "mesh": _mote_mesh, "mat": ember, "vel": Vector2(1.5, 4.0) * sqrt(k),
				"spread": 50.0, "gravity": Vector3(0, 1.6, 0), "radius": 0.4 * k, "scale": Vector2(0.6, 1.6), "explosive": 0.6})
			dust(parent, at, Color(0.22, 0.2, 0.2), 0.8 * k, int(14 * k))
		&"shatter":
			var tint: Color = colors.get("detail", glow_c)
			var shard := ArtStyle.toon(tint.darkened(0.1), {"emission_color": tint, "emission_energy": 1.4,
				"specular_strength": 1.2, "specular_glossiness": 90.0, "rim_color": tint, "rim_strength": 1.0, "rim_sun_bias": 0.2})
			_burst(parent, at, {"amount": 26 * k, "life": 1.6, "mesh": _shard_mesh, "mat": shard, "vel": Vector2(3.0, 8.0) * sqrt(k),
				"spread": 85.0, "radius": 0.35 * k, "scale": Vector2(0.7, 1.8) * sqrt(k), "spin": 540.0})
			var spark := ArtStyle.glow(glow_c, 4.0)
			_burst(parent, at, {"amount": 18 * k, "life": 0.7, "mesh": _mote_mesh, "mat": spark, "vel": Vector2(4.0, 9.0),
				"spread": 180.0, "gravity": Vector3.ZERO, "damping": Vector2(6, 9), "radius": 0.3 * k})
		&"frost":
			var ice := _mat("ice", func() -> Material: return ArtStyle.toon(Color(0.78, 0.9, 1.0), {"emission_color": Color(0.55, 0.85, 1.0),
				"emission_energy": 0.8, "specular_strength": 1.2, "specular_glossiness": 90.0, "rim_color": Color(0.7, 0.9, 1.0), "rim_strength": 1.0}))
			_burst(parent, at, {"amount": 16 * k, "life": 1.4, "mesh": _shard_mesh, "mat": ice, "vel": Vector2(2.0, 5.5) * sqrt(k),
				"spread": 70.0, "radius": 0.4 * k, "scale": Vector2(0.6, 1.4), "spin": 360.0})
			dust(parent, at, Color(0.88, 0.94, 1.0), 1.0 * k, int(18 * k))
		&"spirit":
			var wisp := ArtStyle.glow(glow_c, 3.5)
			_burst(parent, at + Vector3(0, 0.3 * k, 0), {"amount": 24 * k, "life": 2.4, "mesh": _mote_mesh, "mat": wisp,
				"vel": Vector2(0.6, 1.6), "spread": 30.0, "gravity": Vector3(0, 1.2, 0), "radius": 0.35 * k,
				"scale": Vector2(1.0, 2.4), "explosive": 0.3, "damping": Vector2(0.2, 0.6)})
			dust(parent, at, Color(0.55, 0.55, 0.52), 0.8 * k, int(12 * k))
		&"spores":
			var spore := puff_mat((colors.get("belly", skin) as Color).lightened(0.15), 0.85, (colors.get("eye", skin) as Color).darkened(0.8))
			_burst(parent, at, {"amount": 22 * k, "life": 2.6, "mesh": _soft_mesh(), "mat": spore, "vel": Vector2(0.8, 2.2) * sqrt(k),
				"spread": 90.0, "gravity": Vector3(0, -0.3, 0), "radius": 0.5 * k, "scale": Vector2(0.4, 1.0) * sqrt(k),
				"damping": Vector2(1.0, 2.0)})
		&"petals":
			var petal := ArtStyle.toon(colors.get("detail", Color(0.92, 0.62, 0.72)), {"rim_strength": 0.6, "translucency": 0.6})
			var leaf := _mat("leaf", func() -> Material: return ArtStyle.toon(Color(0.42, 0.6, 0.28), {"rim_strength": 0.5, "translucency": 0.6}))
			_burst(parent, at, {"amount": 18 * k, "life": 2.8, "mesh": _flake_mesh, "mat": petal, "vel": Vector2(1.5, 3.5) * sqrt(k),
				"spread": 75.0, "gravity": Vector3(0, -1.2, 0), "radius": 0.4 * k, "spin": 300.0, "damping": Vector2(1.5, 2.5)})
			_burst(parent, at, {"amount": 12 * k, "life": 2.8, "mesh": _flake_mesh, "mat": leaf, "vel": Vector2(1.0, 3.0) * sqrt(k),
				"spread": 75.0, "gravity": Vector3(0, -1.2, 0), "radius": 0.4 * k, "spin": 300.0, "damping": Vector2(1.5, 2.5)})
		&"splash":
			var goo := ArtStyle.toon(colors.get("belly", skin), {"specular_strength": 1.0, "specular_glossiness": 70.0, "rim_strength": 0.6})
			_burst(parent, at, {"amount": 20 * k, "life": 1.0, "mesh": _puff_mesh, "mat": goo, "vel": Vector2(2.5, 5.5) * sqrt(k),
				"spread": 65.0, "radius": 0.3 * k, "scale": Vector2(0.2, 0.6) * sqrt(k)})
		_:
			death_puff(parent, at, skin, k)


## A boss's soul leaving: a column of light motes rising and a flare.
static func soul_release(parent: Node3D, at: Vector3, color: Color, size: float) -> void:
	if parent == null:
		return
	_ensure_meshes()
	var k := clampf(size, 1.0, 6.0)
	var wisp := ArtStyle.glow(color.lerp(Color(1, 0.95, 0.85), 0.3), 4.5)
	_burst(parent, at, {"amount": 60, "life": 3.5, "mesh": _mote_mesh, "mat": wisp, "vel": Vector2(2.0, 5.0),
		"spread": 12.0, "gravity": Vector3(0, 2.0, 0), "radius": 0.4 * k, "scale": Vector2(1.5, 4.0),
		"explosive": 0.15, "damping": Vector2(0.1, 0.4)})
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 0.0
	light.omni_range = 6.0 * k
	parent.add_child(light)
	light.global_position = at + Vector3(0, 1.0 * k, 0)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 6.0, 0.25)
	tw.tween_property(light, "light_energy", 0.0, 2.2).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(light.queue_free)


## Spikes bursting out of the ground (a "line" attack's eruption): stone,
## ice, crystal or root. They stab up, hold a moment and sink away.
static func spikes(parent: Node3D, at: Vector3, radius: float, color: Color, kind: String = "stone") -> void:
	if parent == null:
		return
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = at
	var mat: Material
	match kind:
		"ice", "crystal":
			mat = ArtStyle.toon(color.darkened(0.1), {"emission_color": color, "emission_energy": 1.2,
				"specular_strength": 1.2, "specular_glossiness": 90.0, "rim_color": color, "rim_strength": 0.9})
		"root":
			mat = ArtStyle.toon(Color(0.32, 0.24, 0.16), {"paint_strength": 0.3, "rim_strength": 0.3})
		_:
			mat = ArtStyle.toon(Color(0.42, 0.38, 0.34).lerp(color, 0.15), {"paint_strength": 0.3, "rim_strength": 0.35})
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 1.0
	cone.height = 1.0
	cone.radial_segments = 5 if kind != "root" else 7
	cone.rings = 1
	var n := 5
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = cone
		mi.material_override = mat
		var ang := TAU * i / n + randf() * 0.6
		var r := radius * (0.15 if i == 0 else randf_range(0.35, 0.75))
		var h := radius * (1.5 if i == 0 else randf_range(0.7, 1.1))
		mi.position = Vector3(cos(ang) * r, -h * 0.6, sin(ang) * r)
		mi.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		mi.scale = Vector3(radius * 0.22, h, radius * 0.22)
		holder.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position:y", h * 0.45, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.55)
		tw.tween_property(mi, "position:y", -h * 0.7, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	dust(parent, at, Color(0.66, 0.6, 0.52).lerp(color, 0.2), radius * 0.6, 10)
	holder.get_tree().create_timer(1.2, false).timeout.connect(holder.queue_free)
