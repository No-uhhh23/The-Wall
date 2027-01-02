class_name Projectile
extends Node3D
## Crossbow bolts, arrows and spells. Moves itself, ray-casts each physics
## step from where it was to where it is, and hurts the first damageable
## thing it touches through Combat.deal_damage.

## How fast each kind sinks (m/s2); Combatant._aim_dir holds over for it.
const ARROW_LENGTH := 0.8
const BOLT_LENGTH := 0.55
const DROP := {"bolt": 2.0, "arrow": 6.0}

var shooter: Node
var velocity := Vector3.ZERO
var damage := 10.0
var info: Dictionary = {}
var kind := "bolt"          # bolt, arrow, orb, lance
var gravity := 0.0
var homing_target: Node3D
var homing := 0.0
var life := 4.0
var color := Color.WHITE
var _exclude: Array[RID] = []
var _done := false


## Spawns one in the shooter's scene and returns it.
static func fire(from_body: Node3D, origin: Vector3, dir: Vector3, speed: float, dmg: float,
		hit_info: Dictionary, kind_: String = "bolt", color_: Color = Color.WHITE, target: Node3D = null) -> Projectile:
	var p := Projectile.new()
	p.shooter = from_body
	p.kind = kind_
	p.damage = dmg
	p.info = hit_info
	p.color = color_
	p.velocity = dir.normalized() * speed
	match kind_:
		"bolt":
			p.gravity = DROP.bolt
		"arrow":
			p.gravity = DROP.arrow
		"orb":
			p.homing_target = target
			p.homing = 2.2
			p.life = 3.0
		"lance":
			p.life = 1.5
	if from_body is CollisionObject3D:
		p._exclude.append((from_body as CollisionObject3D).get_rid())
	var parent := from_body.get_parent() if from_body.get_parent() else from_body
	parent.add_child(p)
	p.global_position = origin
	p._build_visual()
	p._orient()
	return p


func _build_visual() -> void:
	match kind:
		"bolt", "arrow":
			add_child(arrow_model(kind))
			# A faint streak of torn air so the shot reads at speed.
			var streak := SpellArt.trail(self, Color(1.0, 0.86, 0.55), 1.7, 0.05)
			streak.name = "Streak"
		"orb", "lance":
			SpellArt.bolt(self, color, 0.2 if kind == "orb" else 0.15, 1.1 if kind == "orb" else 2.4)
			var light := OmniLight3D.new()
			light.light_color = color
			light.light_energy = 1.0
			light.omni_range = 4.0
			light.shadow_enabled = false
			add_child(light)


## An arrow or a bolt, flying along -Z, its middle at the origin.
static func arrow_model(what: String) -> Node3D:
	var bolt := what == "bolt"
	var long := BOLT_LENGTH if bolt else ARROW_LENGTH
	var root := Node3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.011
	shaft.bottom_radius = 0.013
	shaft.height = long
	shaft.radial_segments = 8
	shaft.rings = 1
	_add_part(root, shaft, ArtStyle.PALETTE.wood_dark, Vector3.ZERO)
	var head := CylinderMesh.new()   # a flat, leaf-like point
	head.top_radius = 0.0
	head.bottom_radius = 0.03
	head.height = 0.1
	head.radial_segments = 4
	head.rings = 1
	_add_part(root, head, ArtStyle.PALETTE.iron, Vector3(0, 0, -long * 0.5 - 0.03)).scale.x = 0.45
	# Three vanes, cut slanting at the front, and a thread that binds them.
	var feather: Color = ArtStyle.PALETTE.crimson if bolt else ArtStyle.PALETTE.ivory
	for i in 3:
		var vane := PrismMesh.new()
		vane.left_to_right = 1.0
		vane.size = Vector3(0.13, 0.05, 0.004)
		var mi := _add_part(root, vane, feather if i > 0 else feather.darkened(0.35), Vector3.ZERO)
		var out := Vector3.UP.rotated(Vector3.BACK, TAU * i / 3.0)
		mi.transform = Transform3D(Basis(Vector3.BACK, out, Vector3.BACK.cross(out)), Vector3(0, 0, long * 0.5 - 0.1) + out * 0.034)
	return root


static func _add_part(root: Node3D, mesh: PrimitiveMesh, color: Color, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = ArtStyle.toon(color)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = at
	if mesh is CylinderMesh:
		mi.rotation.x = -PI * 0.5   # cylinder Y -> -Z (forward)
	root.add_child(mi)
	return mi


func _orient() -> void:
	if velocity.length_squared() > 0.001:
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.99 else Vector3.RIGHT)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if not is_instance_valid(shooter):
		shooter = null   # gone while the shot was in the air
	life -= delta
	if life <= 0.0:
		queue_free()
		return
	if homing > 0.0 and homing_target and is_instance_valid(homing_target) and not Combat.is_dead(homing_target):
		var at := Combat.aim_point_of(homing_target)
		var c := Combat.combatant_of(shooter) if shooter else null
		if c and c.lock_target == homing_target:
			at = c.lead_point(global_position, velocity.length())
		var want := (at - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(want, clampf(homing * delta, 0.0, 1.0))
	velocity.y -= gravity * delta
	var from := global_position
	var to := from + velocity * delta
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = _exclude
	q.collide_with_areas = false
	var hit := space.intersect_ray(q)
	# Bodies are capsules; also catch near misses on damageable things, but
	# never through a wall: the sweep stops where the ray hit the world.
	var sweep_to := to
	if not hit.is_empty() and _damageable_owner(hit.collider) == null:
		sweep_to = hit.position
	var victim := _victim_near(from, sweep_to)
	if victim:
		if victim is Mob and _part.is_empty():      # met its roomy capsule: the skin itself is a little further on
			_part = victim.part_hit(from, from + velocity.normalized() * (from.distance_to(sweep_to) + Combat.hit_radius_of(victim) * 2.0))
		if not _part.is_empty():
			_impact(victim, _part.at)
			return
		_impact(victim, Geometry3D.get_closest_point_to_segment(Combat.aim_point_of(victim), from, sweep_to))
		return
	if not hit.is_empty():
		var col: Node = hit.collider
		var target := _damageable_owner(col)
		if target == null:
			preload("res://scripts/plants/plant_motion.gd").impact(hit.position, to - from)
		_impact(target, hit.position)
		return
	_whiz_check(from, to)
	preload("res://scripts/water/water_world.gd").shot(from, to, kind)   # splash where it meets water
	global_position = to
	_orient()


var _whizzed := false


## An arrow or bolt that flies close past your head hisses by.
func _whiz_check(from: Vector3, to: Vector3) -> void:
	if _whizzed or not (kind in ["bolt", "arrow"]) or Combat.is_local_player(shooter):
		return
	var cam := get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return
	var ear := cam.global_position
	var near := Geometry3D.get_closest_point_to_segment(ear, from, to)
	if near.distance_to(ear) < 4.0:
		_whizzed = true
		CombatSounds.play("arrow_whiz", near)


var _part := {}      # which part of a monster it met, see Mob.part_hit


func _victim_near(from: Vector3, to: Vector3) -> Node3D:
	var radius := 0.35 if kind == "orb" else 0.2
	for n in get_tree().get_nodes_in_group("damageable"):
		if n == shooter or not (n is Node3D) or Combat.is_dead(n):
			continue
		var r: float = Combat.hit_radius_of(n, 0.42) + radius
		var c: Vector3 = (n as Node3D).global_position
		# Vertical capsule from feet to head (monsters: their collision capsule).
		var span := Combat.hit_span_of(n)
		var lo := c + Vector3(0, span.x + 0.2, 0)
		var hi := c + Vector3(0, span.y - 0.2, 0)
		var segs := Geometry3D.get_closest_points_between_segments(from, to, lo, hi)
		if segs[0].distance_to(segs[1]) <= r:
			return n
		if n is Mob:      # head, neck, wings and tail stand out of that capsule
			_part = n.part_hit(from, to, radius * 0.5)
			if not _part.is_empty():
				return n
	return null


func _damageable_owner(n: Node) -> Node:
	while n:
		if n.is_in_group("damageable") or Combat.health_of(n) or n.has_method("take_damage"):
			return n
		n = n.get_parent()
	return null


func _impact(target: Node, at: Vector3) -> void:
	_done = true
	var dealt := 0.0
	if target and target != shooter:
		var i := info.duplicate()
		var wd: WeaponData = i.get("weapon_data")
		i.erase("weapon_data")
		if not _part.is_empty():
			i["at"] = at      # blood and sparks come from the spot itself
		if not i.has("knockback"):
			i["knockback"] = velocity.normalized() * 2.0
		var att: Node = shooter if is_instance_valid(shooter) else null
		dealt = Combat.deal_damage(att, target, damage, i)
		if wd and att:
			WeaponEffects.after_hit(att, target, wd, dealt, i)
	else:
		CombatFX.spark(get_parent() as Node3D, at, color if kind in ["orb", "lance"] else ArtStyle.PALETTE.gold, 0.6)
		CombatSounds.play("arrow_stick" if kind in ["bolt", "arrow"] else "spell_hit", at)
	if kind in ["bolt", "arrow"] and (target == null or (dealt > 0.0 and target is Node3D)):
		# Stick in the ground, a wall, or the one it hit (and ride along).
		var dir := velocity.normalized()
		set_physics_process(false)
		var streak := get_node_or_null("Streak")
		if streak:
			streak.visible = false
		if target is Node3D and target.is_inside_tree():
			var keep := global_transform
			keep.origin = at - dir * 0.25
			_stick_to.call_deferred(_part.get("on", target), keep)
		else:
			global_position = at - dir * 0.2
		var tw := create_tween()
		tw.tween_interval(4.0 if target else 6.0)
		tw.tween_callback(queue_free)
	else:
		queue_free()


func _stick_to(target: Node3D, xf: Transform3D) -> void:
	if not is_instance_valid(target) or not target.is_inside_tree():
		queue_free()
		return
	reparent(target, false)
	global_transform = xf
