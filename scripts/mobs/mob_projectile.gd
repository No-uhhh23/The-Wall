class_name MobProjectile
extends Node3D
## A monster's thrown or spat projectile: fireballs, ice shards, web, bile,
## prism bolts, seed pods. Flies straight with a little homing, hurts the
## first hostile it touches through the owner's deal_damage_to, and bursts
## on the ground.

var owner_mob: Mob
var velocity := Vector3.ZERO
var damage := 8.0
var info: Dictionary = {}
var kind := "fire"
var life := 4.0
var _target: Node3D
var _color := Color(1, 0.5, 0.2)
var _hit_radius := 0.6


static func fire(parent: Node3D, mob: Mob, from: Vector3, at: Vector3, speed: float, dmg: float,
		hit_info: Dictionary, projectile_kind: String, color: Color) -> MobProjectile:
	var p := MobProjectile.new()
	p.owner_mob = mob
	p.damage = dmg
	p.info = hit_info
	p.kind = projectile_kind
	p._color = color
	p._target = mob.target
	parent.add_child(p)
	p.global_position = from
	var dir := (at - from).normalized()
	# Lob heavy things a little.
	if projectile_kind in ["seed", "bile"]:
		dir = (dir + Vector3(0, 0.18, 0)).normalized()
	p.velocity = dir * speed
	p._build()
	return p


func _build() -> void:
	var mi := MeshInstance3D.new()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := SphereMesh.new()
	s.radius = 0.22
	s.height = 0.44
	s.radial_segments = 10
	s.rings = 5
	match kind:
		"ice", "prism":
			s.radial_segments = 4
			s.rings = 2
			mi.scale = Vector3(0.6, 0.6, 1.8)
		"bolt":
			s.radial_segments = 4
			s.rings = 2
			mi.scale = Vector3(0.4, 0.4, 2.4)
		"web":
			mi.scale = Vector3(1.4, 1.4, 0.5)
			_color = Color(0.85, 0.82, 0.9)
		"seed":
			mi.scale = Vector3.ONE * 2.2
			_hit_radius = 1.2
		"bile":
			mi.scale = Vector3.ONE * 1.3
	mi.mesh = s
	if kind == "web":
		mi.material_override = ArtStyle.toon(_color, {"rim_strength": 0.8})
	else:
		mi.material_override = ArtStyle.glow(_color, 3.0)
	add_child(mi)
	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 1.2
	light.omni_range = 4.0
	if kind != "web":
		add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 24
	trail.lifetime = 0.4
	trail.local_coords = false
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_min = 0.2
	trail.initial_velocity_max = 0.6
	trail.spread = 180.0
	trail.scale_amount_min = 0.5
	trail.scale_amount_max = 1.0
	var tm := SphereMesh.new()
	tm.radius = 0.08
	tm.height = 0.16
	tm.radial_segments = 6
	tm.rings = 3
	trail.mesh = tm
	trail.material_override = mi.material_override
	add_child(trail)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_burst()
		return
	if _target and is_instance_valid(_target) and kind != "seed":
		var want := (_target.global_position + Vector3(0, 1.0, 0) - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(want, clampf(delta * 0.8, 0.0, 1.0))
	if kind in ["seed", "bile"]:
		velocity += Vector3(0, -6.0, 0) * delta
	var next := global_position + velocity * delta
	if velocity.length() > 0.1:
		look_at(next, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.FORWARD)
	global_position = next
	# Hit a hostile?
	if owner_mob and is_instance_valid(owner_mob):
		for t in owner_mob._hostiles():
			if not owner_mob._valid_target(t):
				continue
			var c: Vector3 = t.global_position + Vector3(0, 0.9, 0)
			if c.distance_to(global_position) < _hit_radius + 0.5:
				if kind != "seed":  # seeds hurt through their burst instead
					var i := info.duplicate()
					i["knockback"] = velocity.normalized() * 3.0
					owner_mob.deal_damage_to(t, damage, i)
				_burst()
				return
	# Hit the ground or a wall?
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position - velocity * delta, global_position)
	if owner_mob and is_instance_valid(owner_mob):
		q.exclude = [owner_mob.get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		global_position = hit.position
		_burst()


func _burst() -> void:
	var parent := get_parent_node_3d()
	if parent:
		MobFx.dust(parent, global_position, _color.lerp(Color(0.8, 0.8, 0.8), 0.3), 0.6 if kind != "seed" else 2.0, 12)
		if kind == "seed" and owner_mob and is_instance_valid(owner_mob):
			MobFx.shockwave(parent, global_position, 3.5, _color)
			for t in owner_mob._hostiles():
				if owner_mob._valid_target(t) and t.global_position.distance_to(global_position) < 3.5:
					var i := info.duplicate()
					i["knockback"] = (t.global_position - global_position).normalized() * 6.0 + Vector3(0, 3, 0)
					owner_mob.deal_damage_to(t, damage * 0.6, i)
	queue_free()
