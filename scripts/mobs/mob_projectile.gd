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
	match kind:
		"ice", "prism":
			var shard := SpellArt.missile("shard", _color)
			add_child(shard)
			SpellArt.trail(self, _color.lerp(Color.WHITE, 0.45), 1.5, 0.22)
			SpellArt.splash_trail(self, Color(1.0, 0.95, 0.7) if kind == "prism" else Color(0.9, 0.95, 1.0), 0.16)
		"web":
			_color = Color(0.85, 0.82, 0.9)
			for q: Array in [[1.0, 0.0], [0.7, 0.18]]:
				SpellArt.puffs(self, to_global(Vector3(0, 0, q[1])), SpellArt.WEB, {"amount": 1, "life": 6.0, "speed": 0.0, "size": q[0], "local": true})
			SpellArt.trail(self, Color(0.9, 0.9, 0.93), 1.2, 0.12)
		"seed":
			_hit_radius = 1.2
			var pod := SpellArt.missile("pod", _color)
			add_child(pod)
			pod.create_tween().set_loops().tween_property(pod, "rotation:z", TAU, 0.9).from(0.0)
			SpellArt.splash_trail(self, SkillFx.LIFE, 0.24)
		"bile":
			var o := {"tint": _color, "amount": 6, "life": 0.5, "seconds": 5.0, "speed": 0.35, "size": 0.4, "ball": 0.1, "damping": 0.0, "local": true}
			SpellArt.puffs(self, global_position, SpellArt.SLIME, o)
			SpellArt.puffs(self, global_position, SpellArt.SLIME, {"tint": _color, "amount": 12, "life": 0.55, "seconds": 5.0, "speed": 0.6, "size": 0.15, "gravity": Vector3(0, -6.0, 0), "ball": 0.12})
		_:
			SpellArt.bolt(self, _color, 0.24 if kind == "fire" else 0.13, 1.3 if kind == "fire" else 2.2)
	if kind in ["web", "seed"]:
		return
	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 0.9
	light.omni_range = 4.0
	add_child(light)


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
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.FORWARD)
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
		match kind:
			"bile":
				SpellArt.puffs(parent, global_position, SpellArt.SLIME, {"tint": _color, "amount": 16, "life": 0.6, "speed": 4.0, "size": 0.2, "gravity": Vector3(0, -9.0, 0)})
			"web":
				SpellArt.puffs(parent, global_position, SpellArt.WEB, {"amount": 5, "life": 0.9, "speed": 1.2, "size": 0.7, "damping": 3.0})
			"ice", "prism":
				SpellArt.flash(parent, global_position, _color, 0.8)
				SpellArt.splash(parent, global_position, Color(0.9, 0.95, 1.0), 18, 0.5, 4.0)
			"seed":
				MobFx.dust(parent, global_position, Color(0.42, 0.34, 0.24), 2.0, 12)
				SpellArt.splash(parent, global_position, SkillFx.LIFE, 26, 0.9, 5.0)
			_:
				SpellArt.flash(parent, global_position, _color, 1.0)
				SpellArt.splash(parent, global_position, _color, 16, 0.5, 3.6)
		if kind == "seed" and owner_mob and is_instance_valid(owner_mob):
			MobFx.shockwave(parent, global_position, 3.5, _color)
			for t in owner_mob._hostiles():
				if owner_mob._valid_target(t) and t.global_position.distance_to(global_position) < 3.5:
					var i := info.duplicate()
					i["knockback"] = (t.global_position - global_position).normalized() * 6.0 + Vector3(0, 3, 0)
					owner_mob.deal_damage_to(t, damage * 0.6, i)
	queue_free()
