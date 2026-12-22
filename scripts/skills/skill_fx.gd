class_name SkillFx
extends RefCounted
## Looks for the class abilities: bursts, cones of fire, roots, water ropes,
## mirrors, statues, smoke and the Worldbloom tree. What they are made of
## follows from the colour: see SpellArt. Works on every renderer.

const VOID := Color(0.62, 0.42, 1.0)
const LIFE := Color(0.5, 0.95, 0.4)
const METAL := Color(0.82, 0.9, 1.0)
const WATER := Color(0.35, 0.78, 1.0)
const FIRE := Color(1.0, 0.5, 0.18)


static func _parent(n: Node) -> Node3D:
	if n == null or not n.is_inside_tree():
		return null
	var p := n.get_parent() as Node3D
	return p if p else n as Node3D


static func _free_after(n: Node, seconds: float) -> void:
	if n.is_inside_tree():
		n.get_tree().create_timer(seconds, false).timeout.connect(_free_ref.bind(weakref(n)))


static func _free_ref(ref: WeakRef) -> void:
	var n = ref.get_ref()
	if n is Node and is_instance_valid(n):
		(n as Node).queue_free()


static func _stop_after(n: Node, seconds: float) -> void:
	if n.is_inside_tree():
		n.get_tree().create_timer(seconds, false).timeout.connect(_stop_ref.bind(weakref(n)))


static func _stop_ref(ref: WeakRef) -> void:
	var n = ref.get_ref()
	if n is CPUParticles3D:
		(n as CPUParticles3D).emitting = false


static func _soft(col: Color, alpha: float = 0.5, emission: float = 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(col, alpha)
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = emission
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	return m


static func _mesh(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = at
	return mi


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 20
	s.rings = 10
	return s


## Flames, drops, leaves, rags of shadow or sparks, thrown from a point.
static func particles(parent: Node3D, at: Vector3, col: Color, amount: int = 24, life: float = 0.8,
		speed: float = 4.0, spread_deg: float = 180.0, dir := Vector3.UP, gravity := Vector3.INF,
		size: float = 0.07, box := Vector3.ZERO) -> CPUParticles3D:
	if parent == null:
		return null
	return SpellArt.splash(parent, at, col, amount, life, speed, spread_deg, dir, gravity, box, size / 0.07)


## A blast of a school: a short flash and its stuff flying, never a ball of white.
static func burst(near: Node, at: Vector3, col: Color, size: float = 1.0) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	SpellArt.flash(parent, at, col, 0.9 + 0.7 * size)
	SpellArt.splash(parent, at, col, int(16 + 12 * size), 0.65, 3.2 + 2.2 * size, 180.0, Vector3.UP, Vector3.INF, Vector3.ONE * 0.18 * size, 0.8 + 0.3 * size)


static func ring(near: Node3D, center: Vector3, radius: float, col: Color) -> void:
	if near and near.is_inside_tree():
		SpellArt.ground(near, center, radius, col, 0.9)
		if SpellArt.school(col) == SpellArt.METAL:
			_crown(near, center, radius)


## Blades thrust up out of the ground along the rim of a steel ring, points out.
static func _crown(near: Node3D, center: Vector3, radius: float) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	var space := near.get_world_3d().direct_space_state
	var n := clampi(int(radius * 3.2), 8, 16)
	for i in n:
		var a := TAU * (i + randf_range(-0.25, 0.25)) / n
		var out := Vector3(cos(a), 0, sin(a))
		var at := center + out * radius * randf_range(0.82, 0.98)
		var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 2.0, 0), at - Vector3(0, 4.0, 0), 1)
		var hit := space.intersect_ray(q)
		if hit and not hit.collider is CharacterBody3D:
			at.y = hit.position.y
		var big := randf_range(1.5, 2.1)
		var mi := _mesh(parent, SpellArt.blade(), SpellArt.blade_mat(), at - Vector3(0, big, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.basis = (Basis.looking_at(Vector3.UP + out * randf_range(0.25, 0.6), out) * Basis(Vector3.BACK, randf_range(-0.5, 0.5))).scaled(Vector3.ONE * big)
		var tw := mi.create_tween()
		tw.tween_interval(randf() * 0.07)
		tw.tween_property(mi, "global_position", at + Vector3(0, 0.22 * big, 0), 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.75 + randf() * 0.25)
		tw.tween_property(mi, "global_position", at - Vector3(0, big, 0), 0.35).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
		if i % 4 == 0:
			CombatFX.spark(parent, at + Vector3(0, 0.15, 0), Color(1.0, 0.86, 0.6), 0.5)


## Where you were a moment ago: your own shape, made of the school's stuff.
static func afterimage(body: Node3D, col: Color) -> void:
	SpellArt.ghost(body, col, 0.55)


## A stroke from a to b (dashes, lances, ropes).
static func streak(near: Node, a: Vector3, b: Vector3, col: Color, width: float = 0.25, life: float = 0.35) -> MeshInstance3D:
	return SpellArt.ribbon(near, a, b, col, width, life)


## Brambles or splinters of shadow breaking out of the ground, then sinking.
static func spikes(near: Node, points: Array, col: Color, height: float = 1.4, _base_col := Color(0.12, 0.08, 0.16), stagger: float = 0.0) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	var life := SpellArt.school(col) == SpellArt.LIFE
	var mat := SpellArt.spike_mat(col)
	for i in points.size():
		var p: Vector3 = points[i]
		var h := height * randf_range(0.7, 1.25)
		var mi := _mesh(parent, SpellArt.thorn(randi()) if life else SpellArt.splinter(randi()), mat, p + Vector3(0, -h, 0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.rotation = Vector3(randf_range(-0.2, 0.2), randf() * TAU, randf_range(-0.2, 0.2))
		var full := Vector3(h * 1.15, h, h * 1.15)
		mi.scale = full * Vector3(0.6, 1, 0.6)
		var tw := mi.create_tween()
		tw.tween_interval(stagger * i)
		if i % 3 == 0:
			tw.tween_callback(func() -> void:
				if is_instance_valid(parent):
					MobFx.dust(parent, p + Vector3(0, 0.1, 0), Color(0.42, 0.34, 0.24) if life else Color(0.2, 0.15, 0.27), 0.7, 5))
		tw.tween_property(mi, "global_position:y", p.y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mi, "scale", full, 0.22).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.85)
		tw.tween_property(mi, "global_position:y", p.y - h * 1.1, 0.5).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)


static func ring_points(center: Vector3, radius: float, count: int) -> Array:
	var out: Array = []
	for i in count:
		var a := TAU * i / count + randf_range(-0.15, 0.15)
		var r := radius * randf_range(0.45, 1.0)
		out.append(center + Vector3(cos(a) * r, 0.0, sin(a) * r))
	return out


static func line_points(from: Vector3, dir: Vector3, length: float, count: int, width: float = 0.6) -> Array:
	var out: Array = []
	var side := dir.cross(Vector3.UP).normalized()
	for i in count:
		var t := (float(i) + 0.5) / count
		out.append(from + dir * length * t + side * randf_range(-width, width) * (0.4 + t))
	return out


## A breath of fire, or any school's stuff, in front of `body`.
static func cone(body: Node3D, dir: Vector3, length: float, angle_deg: float, col: Color, amount: int = 80, _size: float = 0.12, _gravity := Vector3.ZERO) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var from := body.global_position + Vector3(0, 1.35, 0) + dir * 0.45
	var k := SpellArt.school(col)
	var life := 0.62
	SpellArt.puffs(parent, from, k, {"amount": amount * 2 / 3, "life": life, "speed": length * 2.3, "slow": length * 0.9, "spread": angle_deg * 0.42, "dir": dir,
		"gravity": Vector3(0, 1.6, 0), "damping": length * 1.5, "size": length * 0.17, "burst": 0.35, "tint": col,
		"grow": [Vector2(0, 0.18), Vector2(0.45, 0.85), Vector2(1, 1.5)]})
	if k == SpellArt.FIRE:
		SpellArt.puffs(parent, from, SpellArt.LIGHT, {"amount": 26, "life": 0.9, "speed": length * 1.9, "spread": angle_deg * 0.5, "dir": dir, "gravity": Vector3(0, 1.2, 0),
			"damping": length * 0.8, "size": 0.07, "burst": 0.4, "tint": Color(1.0, 0.45, 0.1)})
	SpellArt.flash(parent, from + dir * length * 0.35, col, 0.6)


## Blades of steel flying out in a fan. They ring on the ground and stand in it a moment.
static func shards(body: Node3D, dir: Vector3, length: float, angle_deg: float, col: Color, count: int = 14) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var from := body.global_position + Vector3(0, 1.2, 0) + dir * 0.4
	SpellArt.flash(parent, from, col, 0.9)
	var space := body.get_world_3d().direct_space_state
	for i in count:
		var a := deg_to_rad(lerpf(-angle_deg * 0.5, angle_deg * 0.5, float(i) / maxf(count - 1, 1)) + randf_range(-4, 4))
		var to := from + dir.rotated(Vector3.UP, a) * length * randf_range(0.6, 1.0)
		var q := PhysicsRayQueryParameters3D.create(to + Vector3(0, 1.0, 0), to - Vector3(0, 6.0, 0), 1)
		if body is CollisionObject3D:
			q.exclude = [(body as CollisionObject3D).get_rid()]
		var hit := space.intersect_ray(q)
		to.y = float(hit.position.y) + 0.3 if hit and not hit.collider is CharacterBody3D else body.global_position.y + 0.3
		var mi := _mesh(parent, SpellArt.blade(), SpellArt.blade_mat(), from)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		mi.look_at(to, Vector3.UP)
		var roll := randf_range(0.5, 1.2) * (1.0 if i % 2 else -1.0)
		mi.rotate_object_local(Vector3.BACK, roll)
		mi.scale = Vector3.ONE * randf_range(0.8, 1.1)
		var stuck := Basis.looking_at((to - from).normalized() * 0.75 + Vector3.DOWN * randf_range(0.7, 1.1), Vector3.UP).rotated(Vector3.UP, randf_range(-0.3, 0.3))
		var tw := mi.create_tween()
		tw.tween_property(mi, "global_position", to, 0.2 + 0.012 * length)
		tw.tween_callback(func() -> void:      # it digs in, point first
			mi.global_basis = stuck.rotated(stuck.z, roll).scaled(Vector3.ONE * mi.scale.x)
			if i % 3 == 0 and is_instance_valid(parent):
				CombatFX.spark(parent, to - Vector3(0, 0.15, 0), Color(1.0, 0.86, 0.6), 0.5))
		tw.tween_interval(0.9 + randf() * 0.3)
		tw.tween_property(mi, "global_position", to - Vector3(0, 0.9, 0), 0.35).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
		if i % 2 == 0:
			SpellArt.ribbon(body, from, to, col, 0.16, 0.35)


## Magic that clings to a body for a while (buffs): over its skin and clothes,
## with a little of the school's stuff rising from it.
static func aura(body: Node3D, col: Color, seconds: float, radius: float = 0.9, motes: bool = true, cover := 0.0) -> Node3D:
	if body == null or not body.is_inside_tree():
		return null
	SpellArt.skin(body, col, seconds, cover)
	var root := Node3D.new()
	root.name = "SkillAura"
	body.add_child(root)
	root.position = Vector3(0, 0.9, 0)
	if motes:
		var k := SpellArt.school(col)
		var o := {"amount": 12, "life": 1.0, "seconds": seconds - 0.9, "speed": 1.0, "spread": 25.0, "gravity": Vector3(0, 0.8, 0), "size": 0.13, "tint": col,
			"box": Vector3(radius * 0.45, 0.7, radius * 0.45)}
		if k == SpellArt.FIRE:
			o.merge({"size": 0.24, "life": 0.6, "amount": 10, "gravity": Vector3(0, 2.2, 0)}, true)
		elif k == SpellArt.VOID:
			o.merge({"size": 0.36, "amount": 9}, true)
		elif k == SpellArt.METAL:
			o.merge({"size": 0.05, "stretch": 4.0}, true)
		SpellArt.puffs(root, root.global_position, k, o)
	_free_after(root, seconds)
	return root


## The mark that hovers over a marked enemy.
static func sigil(target: Node3D, col: Color, seconds: float) -> void:
	if target == null or not target.is_inside_tree():
		return
	var old := target.get_node_or_null("SkillSigil")
	if old:
		old.free()
	var mat := SpellArt._mat(SpellArt.SIGIL, {"tint": col, "power": 0.0})
	var mi := _mesh(target, SpellArt._quad(), mat, target.global_position + Vector3(0, Combat.hit_span_of(target).y + 0.55, 0))
	mi.name = "SkillSigil"
	mi.scale = Vector3.ONE * 1.6
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("power", k), 0.0, 1.0, 0.25)
	tw.parallel().tween_property(mi, "scale", Vector3.ONE * 0.75, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(seconds - 0.7, 0.1))
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("power", k), 1.0, 0.0, 0.35)
	tw.tween_callback(mi.queue_free)


## Mirror Plate: a silver sheen around the body.
static func mirror(body: Node3D, seconds: float) -> void:
	CombatFX.glint(body, METAL)
	aura(body, METAL, seconds, 0.85, false, 0.45)      # after the glint: the last one laid on a body stays


## Argent Bastion: the body turns to polished silver.
static func statue(body: Node3D, seconds: float) -> void:
	if body == null:
		return
	aura(body, METAL, seconds, 0.8, true, 1.0)
	burst(body, body.global_position + Vector3(0, 1.0, 0), METAL, 1.4)


static func waterform(body: Node3D) -> void:
	if body == null:
		return
	aura(body, WATER, 2.0, 0.9, true, 1.0)
	burst(body, body.global_position + Vector3(0, 1.0, 0), WATER, 1.6)
	SpellArt.ground(body, body.global_position, 1.8, WATER, 1.6)


static func grove_burst(body: Node3D) -> void:
	if body == null:
		return
	burst(body, body.global_position + Vector3(0, 1.0, 0), LIFE, 1.8)
	aura(body, LIFE, 5.0, 1.0, true)
	spikes(body, ring_points(body.global_position, 2.5, 10), LIFE, 1.2, Color(0.32, 0.22, 0.12))


## Healing leaves and blossom drifting up around a body.
static func petals(body: Node3D, col: Color = LIFE, amount: int = 40) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var at := body.global_position + Vector3(0, 0.3, 0)
	SpellArt.puffs(parent, at, SpellArt.school(col), {"amount": amount, "life": 1.8, "speed": 2.2, "spread": 35.0, "gravity": Vector3(0, 0.3, 0), "size": 0.2,
		"box": Vector3(0.6, 0.2, 0.6), "burst": 0.5, "damping": 0.8})
	SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": amount / 3, "life": 1.4, "speed": 1.6, "spread": 25.0, "gravity": Vector3(0, 0.8, 0), "size": 0.12, "tint": Color(0.62, 0.95, 0.35),
		"box": Vector3(0.5, 0.2, 0.5), "burst": 0.4})
	SpellArt.ground(body, body.global_position, 1.4, col, 1.5, 0.8, 0.5)


## A brief rain over an area.
static func rain(near: Node3D, center: Vector3, radius: float, seconds: float = 1.4) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	SpellArt.puffs(parent, center + Vector3(0, 5.0, 0), SpellArt.WATER, {"amount": int(26 * radius), "life": 0.42, "seconds": seconds, "speed": 13.0, "slow": 11.0, "spread": 3.0,
		"dir": Vector3.DOWN, "size": 0.07, "stretch": 7.0, "box": Vector3(radius * 0.8, 0.3, radius * 0.8), "damping": 0.0})
	SpellArt.puffs(parent, center + Vector3(0, 0.1, 0), SpellArt.WATER, {"amount": int(14 * radius), "life": 0.35, "seconds": seconds + 0.2, "speed": 2.2, "spread": 50.0,
		"gravity": Vector3(0, -9.0, 0), "size": 0.06, "stretch": 1.4, "box": Vector3(radius * 0.8, 0.02, radius * 0.8)})
	SpellArt.ground(near, center, radius, WATER, seconds + 0.6, 0.7)


## Something lying on the ground (smoke's shade, slick water). Returns it; frees itself.
static func disc(near: Node3D, center: Vector3, radius: float, col: Color, seconds: float, alpha: float = 0.35) -> MeshInstance3D:
	return SpellArt.ground(near, center, radius, col, seconds, clampf(alpha * 2.4, 0.3, 1.0), 0.6)


## Smoke: soft and lit by the sun, thin enough to see who stands in it.
static func smoke(near: Node3D, center: Vector3, radius: float, seconds: float, col := Color(0.32, 0.26, 0.42)) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	var p := SpellArt.puffs(parent, center + Vector3(0, 0.75, 0), SpellArt.VOID, {"amount": int(9 + radius * 5.0), "life": seconds + 0.6, "burst": 0.92, "speed": radius * 1.5, "slow": radius * 0.2,
		"spread": 85.0, "gravity": Vector3(0, 0.12, 0), "damping": radius * 1.6, "size": radius * 0.62, "box": Vector3(radius * 0.4, 0.3, radius * 0.4),
		"grow": [Vector2(0, 0.25), Vector2(0.12, 0.85), Vector2(1, 1.35)]})
	if p:
		var mat: ShaderMaterial = MobFx.puff_mat(col, 0.42).duplicate()
		mat.set_shader_parameter("floor_y", center.y)
		p.material_override = mat
	if SpellArt.school(col) == SpellArt.VOID:
		SpellArt.puffs(parent, center + Vector3(0, 0.5, 0), SpellArt.VOID, {"amount": 12, "life": 0.9, "seconds": maxf(seconds - 0.9, 0.2), "speed": 0.9, "size": 0.45,
			"gravity": Vector3(0, 0.5, 0), "box": Vector3(radius * 0.6, 0.25, radius * 0.6)})


## A coloured cloud (spores) that lingers a few seconds.
static func smoke_tinted(near: Node3D, center: Vector3, radius: float, col: Color) -> void:
	smoke(near, center, radius, 3.0, col)
	SpellArt.ground(near, center, radius, col, 3.0, 0.8)
	SpellArt.puffs(_parent(near), center + Vector3(0, 0.6, 0), SpellArt.LIGHT, {"amount": 26, "life": 1.6, "seconds": 2.0, "speed": 0.6, "size": 0.09, "tint": Color(0.75, 0.95, 0.25),
		"gravity": Vector3(0, 0.25, 0), "box": Vector3(radius * 0.7, 0.4, radius * 0.7)})


## A wave of sea that curls, breaks and runs out.
static func wave(body: Node3D, dir: Vector3, length: float, width: float) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var from := body.global_position + dir * 1.2
	var to := from + dir * (length - 1.5)
	var mat := SpellArt._mat(SpellArt.WAVE, {"fade": 1.0})
	var mi := _mesh(parent, SpellArt.wave_mesh(), mat, from)
	mi.look_at(from + dir, Vector3.UP)
	mi.scale = Vector3(width * 0.35, 0.5, 1.0)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", to, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3(width, 1.9, 1.25), 0.24).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3(width * 1.08, 0.45, 1.5), 0.36).set_delay(0.3).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(func(k: float) -> void: mat.set_shader_parameter("fade", k), 1.0, 0.0, 0.28).set_delay(0.42)
	tw.tween_callback(mi.queue_free)
	var spray := SpellArt.puffs(parent, from, SpellArt.WATER, {"amount": 70, "life": 0.55, "seconds": 0.5, "speed": 5.0, "spread": 40.0, "dir": dir + Vector3.UP * 1.1,
		"gravity": Vector3(0, -9, 0), "size": 0.12, "stretch": 1.5, "box": Vector3(width * 0.35 * absf(dir.z) + 0.3, 0.5, width * 0.35 * absf(dir.x) + 0.3)})
	if spray:
		var ts := spray.create_tween()
		ts.tween_property(spray, "global_position", to + Vector3(0, 0.8, 0), 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var side := dir.cross(Vector3.UP)
	for k in 3:       # the wet it leaves behind
		SpellArt.ground(body, from + dir * length * (0.15 + 0.27 * k) + side * randf_range(-0.5, 0.5), width * (0.24 + 0.05 * k), WATER, 1.3 + 0.2 * k, 0.6, 0.0)


## The Worldbloom: a grown tree in a breath, shining, its leaves coming down;
## it goes back into the ground after `seconds`.
static func world_tree(near: Node3D, at: Vector3, seconds: float) -> Node3D:
	var parent := _parent(near)
	if parent == null:
		return null
	var root := Node3D.new()
	root.name = "Worldbloom"
	parent.add_child(root)
	root.global_position = at
	root.rotation.y = randf() * TAU
	preload("res://scripts/plants/plant_motion.gd").ensure(root)
	const Plants := preload("res://scripts/plants/plant_mesh.gd")
	for level in 3:      # they trade places with distance by themselves
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true      # the species gets its green from here
		mm.use_custom_data = true      # the slope under its roots: flat
		mm.mesh = Plants.lod("oak", 1, level, false)
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_color(0, Color(0.52, 0.80, 0.24).srgb_to_linear())
		mm.set_instance_custom_data(0, Color(0, 0, 0, 0))
		var t := MultiMeshInstance3D.new()
		t.multimesh = mm
		t.custom_aabb = AABB(Vector3(-7, -1, -7), Vector3(14, 13, 14))
		root.add_child(t)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(0.7, 1.0, 0.45)
	lamp.light_energy = 1.6
	lamp.omni_range = 9.0
	lamp.position = Vector3(0, 4.2, 0)
	root.add_child(lamp)
	SpellArt.ground(near, at, 7.0, LIFE, seconds, 0.75)
	SpellArt.puffs(parent, at + Vector3(0, 6.0, 0), SpellArt.LIFE, {"amount": 60, "life": 3.2, "seconds": maxf(seconds - 1.5, 0.5), "speed": 0.8, "spread": 180.0, "gravity": Vector3(0, -1.1, 0),
		"size": 0.17, "ball": 3.0, "damping": 0.3})
	SpellArt.puffs(parent, at + Vector3(0, 0.4, 0), SpellArt.LIGHT, {"amount": 40, "life": 2.0, "seconds": maxf(seconds - 1.0, 0.5), "speed": 1.3, "spread": 15.0, "gravity": Vector3(0, 0.4, 0),
		"size": 0.14, "tint": Color(0.62, 0.95, 0.35), "box": Vector3(4.5, 0.2, 4.5)})
	root.scale = Vector3(0.05, 0.02, 0.05)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE * 0.95, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(seconds - 1.4, 0.2))
	tw.tween_property(root, "scale", Vector3(0.1, 0.02, 0.1), 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	return root