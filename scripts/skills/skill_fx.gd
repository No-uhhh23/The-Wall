class_name SkillFx
extends RefCounted
## Looks for the class abilities: bursts, cones of fire, roots, water ropes,
## mirrors, statues, smoke and the Worldbloom tree. Built from glowing meshes
## and CPU particles (they work on every renderer), in the game's palette:
## soft glow, ink outlines are left to the characters.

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


## A one-shot puff of glowing motes.
static func particles(parent: Node3D, at: Vector3, col: Color, amount: int = 24, life: float = 0.8,
		speed: float = 4.0, spread_deg: float = 180.0, dir := Vector3.UP, gravity := Vector3(0, -2.0, 0),
		size: float = 0.07, box := Vector3.ZERO) -> CPUParticles3D:
	if parent == null:
		return null
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.85
	p.amount = amount
	p.lifetime = life
	p.mesh = _sphere(size)
	p.material_override = _soft(col, 1.0, 3.0)
	p.direction = dir
	p.spread = spread_deg
	p.initial_velocity_min = speed * 0.5
	p.initial_velocity_max = speed
	p.gravity = gravity
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	if box != Vector3.ZERO:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = box
	var g := Gradient.new()
	g.set_color(0, Color(col.lightened(0.3), 1.0))
	g.set_color(1, Color(col, 0.0))
	p.color_ramp = g
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	_free_after(p, life + 0.3)
	return p


## A flash of light that swells and fades.
static func burst(near: Node, at: Vector3, col: Color, size: float = 1.0) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	var orb := _mesh(parent, _sphere(1.0), ArtStyle.glow(col, 2.5), at)
	orb.scale = Vector3.ONE * 0.15 * size
	var tw := orb.create_tween()
	tw.tween_property(orb, "scale", Vector3.ONE * 0.9 * size, 0.22).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(orb, "transparency", 1.0, 0.3)
	tw.tween_callback(orb.queue_free)
	particles(parent, at, col, int(18 * size), 0.7, 4.5 * size)


static func ring(near: Node3D, center: Vector3, radius: float, col: Color) -> void:
	if near and near.is_inside_tree():
		CombatFX.shockwave(near, center, radius, col)


## Where you were a moment ago: a fading glowing silhouette.
static func afterimage(body: Node3D, col: Color) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var cap := CapsuleMesh.new()
	cap.radius = 0.32
	cap.height = 1.8
	var mi := _mesh(parent, cap, _soft(col, 0.45, 2.5), body.global_position + Vector3(0, 0.9, 0))
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.4, 1.05, 1.4), 0.4)
	tw.parallel().tween_property(mi, "transparency", 1.0, 0.45)
	tw.tween_callback(mi.queue_free)


## A streak of light from a to b (dashes, lances, ropes).
static func streak(near: Node, a: Vector3, b: Vector3, col: Color, width: float = 0.25, life: float = 0.35) -> MeshInstance3D:
	var parent := _parent(near)
	if parent == null or a.distance_to(b) < 0.05:
		return null
	var len_ := a.distance_to(b)
	var box := BoxMesh.new()
	box.size = Vector3(width, width, len_)
	var mi := _mesh(parent, box, _soft(col, 0.75, 3.5), (a + b) * 0.5)
	mi.look_at((a + b) * 0.5 + (b - a).normalized(), Vector3.UP if absf((b - a).normalized().y) < 0.95 else Vector3.RIGHT)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(0.1, 0.1, 1.0), life).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(mi, "transparency", 1.0, life)
	tw.tween_callback(mi.queue_free)
	return mi


## Ground spikes rising in a ring or along a line, then sinking.
static func spikes(near: Node, points: Array, col: Color, height: float = 1.4, base_col := Color(0.12, 0.08, 0.16), stagger: float = 0.0) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	var mat := ArtStyle.toon(base_col)
	var glow := ArtStyle.glow(col, 2.2)
	for i in points.size():
		var p: Vector3 = points[i]
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = randf_range(0.12, 0.22)
		var h := height * randf_range(0.7, 1.25)
		cone.height = h
		cone.radial_segments = 6
		var mi := _mesh(parent, cone, mat if i % 3 else glow, p + Vector3(0, -h * 0.5, 0))
		mi.rotation = Vector3(randf_range(-0.35, 0.35), randf() * TAU, randf_range(-0.35, 0.35))
		var delay := stagger * i
		var tw := mi.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(mi, "global_position:y", p.y + h * 0.42, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(0.9)
		tw.tween_property(mi, "global_position:y", p.y - h * 0.6, 0.5).set_ease(Tween.EASE_IN)
		tw.tween_callback(mi.queue_free)
	if not points.is_empty():
		particles(parent, points[points.size() / 2], col, 20, 0.8, 3.0)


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


## A cone of fire, spray or shards in front of `body`.
static func cone(body: Node3D, dir: Vector3, length: float, angle_deg: float, col: Color, amount: int = 80, size: float = 0.12, gravity := Vector3(0, 1.5, 0)) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var from := body.global_position + Vector3(0, 1.4, 0) + dir * 0.4
	var p := particles(parent, from, col, amount, clampf(length / 14.0, 0.35, 0.7), length * 1.7,
			angle_deg * 0.5, dir, gravity, size)
	if p:
		p.explosiveness = 0.55
		p.scale_amount_curve = _grow_curve()


static func _grow_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.5, 1.6))
	c.add_point(Vector2(1, 2.2))
	return c


## Thin silver shards flying out in a fan.
static func shards(body: Node3D, dir: Vector3, length: float, angle_deg: float, col: Color, count: int = 14) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var from := body.global_position + Vector3(0, 1.2, 0) + dir * 0.4
	for i in count:
		var a := deg_to_rad(lerpf(-angle_deg * 0.5, angle_deg * 0.5, float(i) / maxf(count - 1, 1)) + randf_range(-4, 4))
		var d := dir.rotated(Vector3.UP, a)
		var box := BoxMesh.new()
		box.size = Vector3(0.05, 0.05, 0.55)
		var mi := _mesh(parent, box, ArtStyle.glow(col, 3.0), from)
		mi.look_at(from + d, Vector3.UP)
		var tw := mi.create_tween()
		var to := from + d * length * randf_range(0.8, 1.05) + Vector3(0, randf_range(-0.4, 0.3), 0)
		tw.tween_property(mi, "global_position", to, 0.28).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mi, "transparency", 1.0, 0.32).set_delay(0.12)
		tw.tween_callback(mi.queue_free)


## A shell of light that clings to a body for a while (buffs).
static func aura(body: Node3D, col: Color, seconds: float, radius: float = 0.9, motes: bool = true) -> Node3D:
	if body == null or not body.is_inside_tree():
		return null
	var root := Node3D.new()
	root.name = "SkillAura"
	body.add_child(root)
	root.position = Vector3(0, 1.0, 0)
	var shell := MeshInstance3D.new()
	shell.mesh = _sphere(radius)
	shell.material_override = _soft(col, 0.16, 1.6)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shell.scale = Vector3(0.9, 1.25, 0.9)
	root.add_child(shell)
	var tw := shell.create_tween().set_loops(int(ceil(seconds / 1.2)))
	tw.tween_property(shell, "scale", Vector3(1.0, 1.35, 1.0), 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(shell, "scale", Vector3(0.9, 1.25, 0.9), 0.6).set_trans(Tween.TRANS_SINE)
	if motes:
		var p := CPUParticles3D.new()
		p.amount = 28
		p.lifetime = 1.1
		p.mesh = _sphere(0.045)
		p.material_override = _soft(col, 1.0, 3.0)
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = radius
		p.direction = Vector3.UP
		p.spread = 25.0
		p.initial_velocity_min = 0.4
		p.initial_velocity_max = 1.4
		p.gravity = Vector3(0, 0.6, 0)
		var g := Gradient.new()
		g.set_color(0, Color(col.lightened(0.4), 1.0))
		g.set_color(1, Color(col, 0.0))
		p.color_ramp = g
		root.add_child(p)
		p.emitting = true
	_free_after(root, seconds)
	return root


## A rune that hovers over a marked enemy.
static func sigil(target: Node3D, col: Color, seconds: float) -> void:
	if target == null or not target.is_inside_tree():
		return
	var old := target.get_node_or_null("SkillSigil")
	if old:
		old.free()
	var root := Node3D.new()
	root.name = "SkillSigil"
	target.add_child(root)
	var top := Combat.hit_span_of(target).y
	root.position = Vector3(0, top + 0.6, 0)
	for i in 2:
		var t := TorusMesh.new()
		t.inner_radius = 0.32 + 0.12 * i
		t.outer_radius = 0.36 + 0.12 * i
		var mi := MeshInstance3D.new()
		mi.mesh = t
		mi.material_override = ArtStyle.glow(col, 3.0)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.rotation.x = PI * 0.5 if i == 1 else 0.0
		root.add_child(mi)
	var tw := root.create_tween().set_loops(int(ceil(seconds / 1.5)))
	tw.tween_property(root, "rotation:y", TAU, 1.5).from(0.0)
	_free_after(root, seconds)


## Mirror Plate: a silver sheen around the body.
static func mirror(body: Node3D, seconds: float) -> void:
	aura(body, METAL, seconds, 0.85, false)
	CombatFX.glint(body, METAL)


## Argent Bastion: a silver statue shell.
static func statue(body: Node3D, seconds: float) -> void:
	if body == null:
		return
	var a := aura(body, METAL, seconds, 0.8, true)
	if a:
		(a.get_child(0) as MeshInstance3D).material_override = _soft(METAL, 0.55, 1.2)
	burst(body, body.global_position + Vector3(0, 1.0, 0), METAL, 1.4)


static func waterform(body: Node3D) -> void:
	if body == null:
		return
	aura(body, WATER, 2.0, 0.9, true)
	burst(body, body.global_position + Vector3(0, 1.0, 0), WATER, 1.6)


static func grove_burst(body: Node3D) -> void:
	if body == null:
		return
	burst(body, body.global_position + Vector3(0, 1.0, 0), LIFE, 1.8)
	aura(body, LIFE, 5.0, 1.0, true)
	spikes(body, ring_points(body.global_position, 2.5, 10), LIFE, 1.2, Color(0.32, 0.22, 0.12))


## Healing petals drifting up around a body.
static func petals(body: Node3D, col: Color = LIFE, amount: int = 40) -> void:
	var parent := _parent(body)
	if parent:
		particles(parent, body.global_position + Vector3(0, 0.4, 0), col, amount, 1.6, 1.6, 40.0, Vector3.UP,
				Vector3(0, 0.8, 0), 0.06, Vector3(0.7, 0.2, 0.7))


## A brief rain over an area.
static func rain(near: Node3D, center: Vector3, radius: float, seconds: float = 1.4) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	var p := CPUParticles3D.new()
	p.amount = 160
	p.lifetime = 0.6
	var box := BoxMesh.new()
	box.size = Vector3(0.025, 0.4, 0.025)
	p.mesh = box
	p.material_override = _soft(WATER, 0.7, 2.0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(radius, 0.2, radius)
	p.direction = Vector3.DOWN
	p.spread = 3.0
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 13.0
	p.gravity = Vector3(0, -9.8, 0)
	parent.add_child(p)
	p.global_position = center + Vector3(0, 6.0, 0)
	p.emitting = true
	p.get_tree().create_timer(seconds, false).timeout.connect(_stop_ref.bind(weakref(p)))
	_free_after(p, seconds + 1.0)
	ring(near, center, radius, WATER)


## A flat disc on the ground (smoke, slick water). Returns it; frees itself.
static func disc(near: Node3D, center: Vector3, radius: float, col: Color, seconds: float, alpha: float = 0.35) -> MeshInstance3D:
	var parent := _parent(near)
	if parent == null:
		return null
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.04
	cyl.radial_segments = 32
	var mi := _mesh(parent, cyl, _soft(col, alpha, 1.4), center + Vector3(0, 0.06, 0))
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(seconds - 0.8, 0.1))
	tw.tween_property(mi, "transparency", 1.0, 0.55)
	tw.tween_callback(mi.queue_free)
	return mi


## Smoke: soft violet-grey balls that swell and drift.
static func smoke(near: Node3D, center: Vector3, radius: float, seconds: float, col := Color(0.32, 0.26, 0.42)) -> void:
	var parent := _parent(near)
	if parent == null:
		return
	for i in 9:
		var a := TAU * i / 9.0
		var p := center + Vector3(cos(a), 0, sin(a)) * radius * randf_range(0.1, 0.75) + Vector3(0, randf_range(0.4, 1.3), 0)
		var mi := _mesh(parent, _sphere(randf_range(0.6, 1.0)), _soft(col, 0.55, 0.3), p)
		mi.scale = Vector3.ONE * 0.3
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3.ONE * randf_range(1.1, 1.6), 0.5).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(mi, "global_position:y", p.y + 0.5, seconds)
		tw.tween_property(mi, "transparency", 1.0, maxf(seconds - 0.5, 0.3))
		tw.tween_callback(mi.queue_free)


## A coloured cloud (spores) that lingers a few seconds.
static func smoke_tinted(near: Node3D, center: Vector3, radius: float, col: Color) -> void:
	smoke(near, center, radius, 3.0, col)
	disc(near, center, radius, col, 3.0, 0.25)


## A wave of sea sweeping forward.
static func wave(body: Node3D, dir: Vector3, length: float, width: float) -> void:
	var parent := _parent(body)
	if parent == null:
		return
	var from := body.global_position + dir * 1.0
	var box := BoxMesh.new()
	box.size = Vector3(width * 0.5, 2.6, 0.8)
	var mi := _mesh(parent, box, _soft(WATER, 0.6, 1.6), from + Vector3(0, 1.0, 0))
	mi.look_at(mi.global_position + dir, Vector3.UP)
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", from + dir * length + Vector3(0, 0.4, 0), 0.55).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(mi, "scale", Vector3(2.0, 0.6, 1.0), 0.55)
	tw.parallel().tween_property(mi, "transparency", 1.0, 0.6).set_delay(0.2)
	tw.tween_callback(mi.queue_free)
	particles(parent, from + dir * length * 0.5 + Vector3(0, 0.6, 0), Color(0.85, 0.95, 1.0), 70, 0.9, 6.0,
			60.0, dir + Vector3.UP * 0.5, Vector3(0, -6, 0), 0.08, Vector3(width * 0.3, 0.3, length * 0.3))


## The Worldbloom tree: grows, glows, and sinks back after `seconds`.
static func world_tree(near: Node3D, at: Vector3, seconds: float) -> Node3D:
	var parent := _parent(near)
	if parent == null:
		return null
	var root := Node3D.new()
	root.name = "Worldbloom"
	parent.add_child(root)
	root.global_position = at
	var bark := ArtStyle.toon(Color(0.36, 0.25, 0.16))
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.35
	trunk.bottom_radius = 0.7
	trunk.height = 4.5
	var t := MeshInstance3D.new()
	t.mesh = trunk
	t.material_override = bark
	t.position = Vector3(0, 2.25, 0)
	root.add_child(t)
	for i in 6:
		var a := TAU * i / 6.0
		var leaf := MeshInstance3D.new()
		leaf.mesh = _sphere(randf_range(1.1, 1.6))
		leaf.material_override = ArtStyle.toon(Color(0.36, 0.62, 0.28).lerp(Color(0.6, 0.85, 0.4), randf()))
		leaf.position = Vector3(cos(a) * 1.3, 4.6 + randf_range(-0.3, 0.6), sin(a) * 1.3)
		root.add_child(leaf)
	var crown := MeshInstance3D.new()
	crown.mesh = _sphere(1.7)
	crown.material_override = ArtStyle.toon(Color(0.42, 0.7, 0.32))
	crown.position = Vector3(0, 5.6, 0)
	root.add_child(crown)
	var glow := MeshInstance3D.new()
	glow.mesh = _sphere(0.5)
	glow.material_override = ArtStyle.glow(LIFE, 3.0)
	glow.position = Vector3(0, 3.0, 0)
	root.add_child(glow)
	disc(root, at, 7.0, LIFE, seconds, 0.18)
	root.scale = Vector3(0.05, 0.05, 0.05)
	var tw := root.create_tween()
	tw.tween_property(root, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(maxf(seconds - 1.2, 0.2))
	tw.tween_property(root, "scale", Vector3(0.05, 0.05, 0.05), 0.6).set_ease(Tween.EASE_IN)
	tw.tween_callback(root.queue_free)
	var leaves := CPUParticles3D.new()
	leaves.amount = 40
	leaves.lifetime = 2.5
	leaves.mesh = _sphere(0.07)
	leaves.material_override = _soft(LIFE, 1.0, 2.0)
	leaves.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	leaves.emission_sphere_radius = 2.2
	leaves.gravity = Vector3(0, -0.6, 0)
	leaves.position = Vector3(0, 5.0, 0)
	root.add_child(leaves)
	leaves.emitting = true
	return root
