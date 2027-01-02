class_name MobFx
extends RefCounted
## Small one-shot effects for monsters: slam shockwaves, death puffs.
## Everything frees itself.


## A ring of the monster's own stuff that races out to `radius`, and the dust it raises.
static func shockwave(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	if parent == null:
		return
	SpellArt.ground(parent, at, radius, color, 0.8)
	SpellArt.ground(parent, at, radius * 0.8, Color(0.8, 0.8, 0.82), 1.6, 0.8, 0.0)      # the earth cracks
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
	p.emitting = false      # not before it is in its place, or the first puffs start at the origin
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)


## One low dense wave of dust that runs outward over the floor from a heavy blow.
static func dust_ring(parent: Node3D, at: Vector3, color: Color, wide: float) -> void:
	if parent == null:
		return
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 1.0
	p.amount = 64
	p.lifetime = 1.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = wide * 0.9
	p.emission_ring_inner_radius = wide * 0.6
	p.emission_ring_height = 0.2
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 1.1
	p.gravity = Vector3.ZERO
	p.radial_accel_min = wide * 5.0
	p.radial_accel_max = wide * 7.0
	p.damping_min = wide * 3.2
	p.damping_max = wide * 4.2
	p.scale_amount_min = wide * 0.42
	p.scale_amount_max = wide * 0.72
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.4))
	curve.add_point(Vector2(0.25, 0.9))
	curve.add_point(Vector2(1, 1.5))
	p.scale_amount_curve = curve
	p.mesh = _soft_mesh()
	p.material_override = puff_mat(color, 0.5)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false
	parent.add_child(p)
	p.global_position = at + Vector3(0, wide * 0.10, 0)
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
	p.mesh = o.mesh
	p.material_override = o.get("mat")
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.emitting = false      # not before it is in its place, or the first puffs start at the origin
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## The monster's death effect when its body hits the ground (MobDeath).
## colors: the catalog colours. size: the mob's size (bosses bigger).
static func death_burst(parent: Node3D, at: Vector3, kind: StringName, colors: Dictionary, size: float) -> void:
	if parent == null:
		return
	var skin: Color = colors.get("skin", Color(0.5, 0.45, 0.4))
	var glow_c: Color = colors.get("glow", colors.get("eye", Color(1, 0.8, 0.4)))
	var k := clampf(size, 0.5, 6.0)
	match kind:
		&"embers":
			SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": 34 * k, "life": 2.2, "slow": 1.0, "speed": 4.0 * sqrt(k), "spread": 60.0, "gravity": Vector3(0, 1.4, 0),
				"ball": 0.4 * k, "size": 0.085, "burst": 0.6, "tint": Color(1.0, 0.42, 0.1)})
			SpellArt.puffs(parent, at, SpellArt.FIRE, {"amount": 9 * k, "life": 0.8, "speed": 2.0, "spread": 40.0, "gravity": Vector3(0, 2.0, 0), "ball": 0.4 * k, "size": 0.55 * sqrt(k)})
			dust(parent, at, Color(0.22, 0.2, 0.2), 0.8 * k, int(14 * k))
		&"shatter":
			var tint: Color = colors.get("detail", glow_c)
			_chips(parent, at, tint, int(26 * k), k, 8.0)
			SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": 18 * k, "life": 0.5, "slow": 3.0, "speed": 9.0, "damping": 7.0, "ball": 0.3 * k, "size": 0.06, "stretch": 4.0, "tint": glow_c})
		&"frost":
			_chips(parent, at, Color(0.6, 0.86, 1.0), int(18 * k), k, 5.5)
			dust(parent, at, Color(0.88, 0.94, 1.0), 1.0 * k, int(18 * k))
		&"spirit":
			SpellArt.puffs(parent, at + Vector3(0, 0.3 * k, 0), SpellArt.LIGHT, {"amount": 28 * k, "life": 2.4, "slow": 0.5, "speed": 1.6, "spread": 30.0, "gravity": Vector3(0, 1.2, 0),
				"ball": 0.35 * k, "size": 0.16, "burst": 0.3, "damping": 0.4, "tint": glow_c})
			dust(parent, at, Color(0.55, 0.55, 0.52), 0.8 * k, int(12 * k))
		&"cloud":
			# It comes apart into the cloud it was: long wisps off the wings, a slow bank round the body.
			for side: float in [-0.8, 0.0, 0.8]:
				_burst(parent, at + Vector3(side * k, 0.25 * k, 0), {"amount": 16, "life": 3.6, "mesh": _soft_mesh(), "mat": puff_mat(Color(0.88, 0.92, 1.0), 0.75, Color(0.10, 0.12, 0.16)),
					"vel": Vector2(0.3, 1.5), "spread": 85.0, "gravity": Vector3(0, 0.35, 0), "radius": 0.55 * k, "scale": Vector2(1.6, 3.4), "damping": Vector2(0.4, 0.9), "explosive": 0.75})
			SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": 14 * k, "life": 3.0, "slow": 0.5, "speed": 1.2, "spread": 40.0, "gravity": Vector3(0, 0.9, 0), "ball": 0.6 * k, "size": 0.11, "burst": 0.3, "tint": glow_c})
		&"spores":
			var spore := puff_mat((colors.get("belly", skin) as Color).lightened(0.15), 0.85, (colors.get("eye", skin) as Color).darkened(0.8))
			_burst(parent, at, {"amount": 22 * k, "life": 2.6, "mesh": _soft_mesh(), "mat": spore, "vel": Vector2(0.8, 2.2) * sqrt(k),
				"spread": 90.0, "gravity": Vector3(0, -0.3, 0), "radius": 0.5 * k, "scale": Vector2(0.4, 1.0) * sqrt(k),
				"damping": Vector2(1.0, 2.0)})
		&"petals":
			SpellArt.puffs(parent, at, SpellArt.LIFE, {"amount": 34 * k, "life": 2.8, "slow": 1.2, "speed": 3.8 * sqrt(k), "spread": 75.0, "gravity": Vector3(0, -1.2, 0),
				"ball": 0.4 * k, "size": 0.2, "damping": 2.0})
		&"splash":
			SpellArt.puffs(parent, at, SpellArt.SLIME, {"amount": 22 * k, "life": 1.0, "slow": 2.0, "speed": 5.5 * sqrt(k), "spread": 65.0, "gravity": Vector3(0, -9.8, 0),
				"ball": 0.3 * k, "size": 0.26 * sqrt(k), "tint": colors.get("belly", skin)})
		_:
			death_puff(parent, at, skin, k)


## Broken bits of a body of ice, glass or crystal.
static func _chips(parent: Node3D, at: Vector3, tint: Color, amount: int, k: float, speed: float) -> void:
	var mat := _mat("chip " + tint.to_html(false), func() -> Material:
		return SpellArt._mat(SpellArt.SPIKE, {"glow": tint, "energy": 0.5, "edge": 0.7, "wash": Color(tint.lightened(0.35), 0.8)}))
	_burst(parent, at, {"amount": amount, "life": 1.6, "mesh": SpellArt.missile_mesh("shard"), "mat": mat, "vel": Vector2(speed * 0.4, speed) * sqrt(k),
		"spread": 80.0, "radius": 0.35 * k, "scale": Vector2(0.25, 0.7) * sqrt(k), "spin": 420.0})


## The only warning a silent hunter gives: its shadow, gathering on the ground
## round its prey and going with it, until the talons come.
static func wing_shadow(parent: Node3D, prey: Node3D, ground: Callable, span: float, time: float) -> void:
	if parent == null:
		return
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * span * 2.4
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/wing_shadow.gdshader")
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void:
		if is_instance_valid(prey) and prey.is_inside_tree() and ground.is_valid():
			var p := prey.global_position
			var y := float(ground.call(p))
			var up := Vector3(y - float(ground.call(p + Vector3(1, 0, 0))), 1.0, y - float(ground.call(p + Vector3(0, 0, 1)))).normalized()
			mi.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, up)).rotated(up, 0.5 - 0.5 * k).scaled(Vector3.ONE * lerpf(2.0, 1.0, k)), Vector3(p.x, y + 0.07, p.z))
		m.set_shader_parameter("dark", k), 0.0, 1.0, time * 0.9).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_method(func(k: float) -> void: m.set_shader_parameter("dark", k), 1.0, 0.0, 0.25)
	tw.tween_callback(mi.queue_free)


## Splinters knocked off by a blow, flying along `dir`.
static func chips(parent: Node3D, at: Vector3, tint: Color, amount: int, dir: Vector3, speed: float, size: float) -> void:
	_burst(parent, at, {"amount": amount, "life": 0.9, "mesh": SpellArt.missile_mesh("shard"), "mat": splinter_mat(tint), "vel": Vector2(speed * 0.4, speed),
		"dir": dir, "spread": 38.0, "radius": 0.08, "gravity": Vector3(0, -13.0, 0), "scale": Vector2(size * 0.4, size), "spin": 540.0})


static func splinter_mat(tint: Color) -> Material:
	return _mat("splinter " + tint.to_html(false), func() -> Material: return ArtStyle.toon(tint))


## A boss's soul leaving: a column of light motes rising and a flare.
static func soul_release(parent: Node3D, at: Vector3, color: Color, size: float) -> void:
	if parent == null:
		return
	var k := clampf(size, 1.0, 6.0)
	SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": 70, "life": 3.5, "slow": 1.6, "speed": 5.0, "spread": 12.0, "gravity": Vector3(0, 2.0, 0), "ball": 0.4 * k,
		"size": 0.24, "burst": 0.15, "damping": 0.3, "tint": color.lerp(Color(1, 0.95, 0.85), 0.3)})
	SpellArt.flash(parent, at + Vector3(0, 0.8 * k, 0), color, 1.6 * sqrt(k), false)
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
	if kind == "gust":      # nothing but air and what it picks up
		SpellArt.puffs(parent, at + Vector3(0, 0.2, 0), SpellArt.METAL, {"amount": 9, "life": 0.45, "speed": 9.0, "spread": 24.0, "size": 0.05, "stretch": 5.0, "tint": color, "box": Vector3(radius * 0.6, 0.1, radius * 0.6)})
		dust(parent, at, Color(0.66, 0.62, 0.55), radius * 0.8, 8)
		return
	if kind == "bough":     # roots as thick as a man, out of the Leafmother's hill
		_boughs(parent, at, radius)
		return
	if kind == "shell":     # pieces of Moonfall
		shells(parent, at, radius)
		return
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = at
	var mat: Material = _mat("spike " + (color.to_html(false) if kind in ["ice", "crystal"] else kind), func() -> Material:
		return SpellArt._mat(SpellArt.SPIKE, {"glow": color if kind in ["ice", "crystal"] else Color(0.45, 0.95, 0.2), "energy": {"ice": 0.55, "crystal": 0.8, "root": 0.3}.get(kind, 0.0),
			"edge": 0.6 if kind in ["ice", "crystal"] else 0.0, "wash": Color(color.lightened(0.45), 0.85) if kind in ["ice", "crystal"] else Color(1, 1, 1, 0)}))
	var n := 5
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = SpellArt.splinter(randi()) if kind in ["ice", "crystal"] else (SpellArt.thorn(randi()) if kind == "root" else SpellArt.rock_fang(randi()))
		mi.material_override = mat
		var ang := TAU * i / n + randf() * 0.6
		var r := radius * (0.15 if i == 0 else randf_range(0.35, 0.75))
		var h := radius * (1.5 if i == 0 else randf_range(0.7, 1.1))
		mi.position = Vector3(cos(ang) * r, -h * 1.1, sin(ang) * r)
		mi.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		mi.scale = Vector3(h, h, h) * Vector3(0.95, 1.0, 0.95)
		holder.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position:y", 0.0, 0.09).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.55)
		tw.tween_property(mi, "position:y", -h * 1.1, 0.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	dust(parent, at, Color(0.66, 0.6, 0.52).lerp(color, 0.2), radius * 0.6, 10)
	holder.get_tree().create_timer(1.2, false).timeout.connect(holder.queue_free)


const MotherBody := preload("res://scripts/bosses/colossus/mother_body.gd")

static func _boughs(parent: Node3D, at: Vector3, radius: float) -> void:
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = at
	for i in 4:
		var mi := MeshInstance3D.new()
		mi.mesh = MotherBody.bough(randi() % 3)
		mi.material_override = MotherBody.bough_bark()
		var ang := TAU * i / 4.0 + randf() * 0.8
		var r := radius * (0.1 if i == 0 else randf_range(0.35, 0.7))
		var h := radius * (1.35 if i == 0 else randf_range(0.65, 1.0))
		mi.rotation = Vector3(randf_range(-0.2, 0.2), randf() * TAU, randf_range(-0.2, 0.2))
		mi.scale = Vector3(h, h, h)
		mi.position = Vector3(cos(ang) * r, -h * 1.15, sin(ang) * r)
		holder.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position:y", -0.05, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.75 + randf() * 0.2)
		tw.tween_property(mi, "position:y", -h * 1.2, 0.55).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	dust(parent, at, Color(0.34, 0.27, 0.19), radius * 0.7, 12)
	holder.get_tree().create_timer(1.8, false).timeout.connect(holder.queue_free)


## A column of earth thrown up by something huge: wide overlapping puffs, so it reads as one cloud, and clods in it.
static func plume(parent: Node3D, at: Vector3, color: Color, wide: float, high: float, share := 1.0) -> void:
	if parent == null:
		return
	if wide < 3.0:
		share *= 0.5
	for q: Array in [[20, 0.35, 1.0, 0.75, 24.0], [26, 0.9, 0.45, 1.0, 62.0]]:      # the column, and the skirt round it
		var p := _burst(parent, at + Vector3(0, wide * 0.15, 0), {"amount": int(float(q[0]) * share), "life": 1.7, "explosive": 0.97, "mesh": _soft_mesh(), "mat": puff_mat(color, 0.42),
			"radius": wide * float(q[1]), "vel": Vector2(high * 0.25, high) * float(q[2]), "spread": q[4], "gravity": Vector3(0, -5.0, 0), "damping": Vector2(1.5, 3.5),
			"scale": Vector2(wide * 0.55, wide * 1.05) * float(q[3])})
		var grow := Curve.new()
		grow.add_point(Vector2(0, 0.45))
		grow.add_point(Vector2(0.25, 0.9))
		grow.add_point(Vector2(1, 1.3))
		grow.max_value = 1.3
		p.scale_amount_curve = grow
	_burst(parent, at, {"amount": int(64 * share), "life": 1.5, "mesh": SpellArt.missile_mesh("shard"), "mat": splinter_mat(Color(0.40, 0.30, 0.20)), "vel": Vector2(high * 0.6, high * 1.5),
		"spread": 38.0, "radius": wide * 0.5, "gravity": Vector3(0, -15.0, 0), "scale": Vector2(0.2, 0.9), "spin": 300.0})


static func moonshell() -> Material:
	return _mat("moonshell", func() -> Material:
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.66, 0.65, 0.68)
		m.albedo_texture = preload("res://art/textures/moonshell.webp")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.55
		m.roughness = 0.82
		return m)


## Broken pieces of Moonfall's shell thrown up round a blow: they tip over, lie a while and sink.
static func shells(parent: Node3D, at: Vector3, radius: float, stay := 1.6) -> void:
	if parent == null:
		return
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = at
	var n := clampi(int(radius * 3.2), 5, 16)
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = MotherBody.slab(i % 4)
		mi.material_override = moonshell()
		var ang := TAU * i / n + randf_range(-0.25, 0.25)
		var big := radius * randf_range(0.11, 0.20) * (1.0 if i % 3 else 1.8)
		var turn := Basis(Vector3.UP, -ang - PI * 0.5) * Basis(Vector3.RIGHT, randf_range(0.3, 0.9)) * Basis(Vector3.BACK, randf_range(-0.4, 0.4))
		mi.basis = turn * Basis.from_scale(Vector3(big * randf_range(0.8, 1.3), big * 0.6, big))
		var r := radius * randf_range(0.45, 1.0)
		mi.position = Vector3(cos(ang) * r * 0.6, -big, sin(ang) * r * 0.6)
		holder.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position", Vector3(cos(ang) * r, big * 0.10, sin(ang) * r), 0.13 + 0.07 * randf()).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_interval(stay + randf() * 0.5)
		tw.tween_property(mi, "position:y", -big * 1.3, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	dust(parent, at, Color(0.66, 0.65, 0.68), radius * 0.7, 9)
	holder.get_tree().create_timer(stay + 1.7, false).timeout.connect(holder.queue_free)


## A piece of the shell on its way down: it strikes `at` in `seconds`.
static func shell_drop(parent: Node3D, at: Vector3, radius: float, seconds: float) -> void:
	if parent == null:
		return
	var mi := MeshInstance3D.new()
	mi.mesh = MotherBody.slab(randi() % 4)
	mi.material_override = moonshell()
	parent.add_child(mi)
	mi.global_transform = Transform3D(Basis.from_euler(Vector3(randf(), randf() * TAU, randf())).scaled(Vector3.ONE * radius * 0.62), at + Vector3(randf_range(-2, 2), 21.0, randf_range(-2, 2)))
	var tw := mi.create_tween().set_parallel()
	tw.tween_property(mi, "global_position", at + Vector3(0, radius * 0.2, 0), seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(mi, "rotation", mi.rotation + Vector3(2.0, 1.0, 1.5), seconds)
	tw.chain().tween_callback(mi.queue_free)


## The ground breaks where something huge comes down: slabs of it tip up round the blow, stay a while and sink back.
static func heave(parent: Node3D, at: Vector3, radius: float, tint: Color, stay := 2.2) -> void:
	if parent == null:
		return
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = at
	var mat := _mat("heave " + tint.to_html(false), func() -> Material:
		var m := MotherBody._bark(tint, 0.0, 0.0, 0.0, 2.2)
		return m)
	var n := clampi(int(radius * 3.6), 6, 26)
	for i in n:
		var mi := MeshInstance3D.new()
		mi.mesh = MotherBody.slab(i % 4)
		mi.material_override = mat
		var ang := TAU * i / n + randf_range(-0.15, 0.15)
		var big := radius * randf_range(0.10, 0.20) * (1.0 if i % 3 else 2.1)
		mi.basis = Basis(Vector3.UP, -ang - PI * 0.5) * Basis(Vector3.RIGHT, randf_range(0.35, 0.85)) * Basis(Vector3.BACK, randf_range(-0.35, 0.35)) * Basis.from_scale(Vector3(big * randf_range(0.8, 1.3), big * 0.7, big))
		var r := radius * randf_range(0.55, 1.05)
		mi.position = Vector3(cos(ang) * r, -big, sin(ang) * r)
		holder.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "position:y", -big * 0.12, 0.09 + 0.05 * randf()).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(stay + randf() * 0.5)
		tw.tween_property(mi, "position:y", -big * 1.3, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	holder.get_tree().create_timer(stay + 1.8, false).timeout.connect(holder.queue_free)


## Hollow quills knocking together, faster and faster: the warning before they fly.
static func rattle(mob: Node3D, seconds: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mix := AudioStreamRandomizer.new()
	mix.random_pitch = 1.25
	mix.random_volume_offset_db = 3.0
	for i in 8:
		mix.add_stream(-1, load("res://audio/foley/steps/bone_%d.ogg" % i))
	var p := AudioStreamPlayer3D.new()
	p.stream = mix
	p.bus = preload("res://scripts/polish/foley.gd").bus()
	p.pitch_scale = 1.9
	p.volume_db = 2.0
	p.max_polyphony = 6
	p.unit_size = 7.0
	p.max_distance = 45.0
	mob.add_child(p)
	p.position.y = 1.5
	var tw := p.create_tween()
	var t := 0.0
	while t < seconds:
		var gap := lerpf(0.11, 0.045, t / seconds)
		tw.tween_callback(p.play)
		tw.tween_interval(gap)
		t += gap
	tw.tween_interval(0.6)
	tw.tween_callback(p.queue_free)
