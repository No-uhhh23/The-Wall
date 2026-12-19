class_name SecretBarrier
extends StaticBody3D
## A cracked wall or rockfall that hides a way in. Hit it with anything (three
## solid blows, or one big one) and it crumbles. In group "damageable" so
## swords, arrows and spells find it; it never drops loot or gives XP.

signal broken

var faction := "neutral"
var hit_radius := 1.6
var max_hits := 3
var display_name := "Cracked stone"
var _hits := 0
var _dead := false


func _ready() -> void:
	add_to_group("damageable")
	set_meta("loot_dropped", true)   # Combat.on_monster_death: nothing to drop


func is_dead() -> bool:
	return _dead


func take_damage(amount: float, _source: Node = null, _info: Dictionary = {}) -> void:
	if _dead:
		return
	_hits += 2 if amount >= 40.0 else 1
	SecretSfx.play("grind", self, 1.0, -4.0)
	var tw := create_tween()
	var p := position
	tw.tween_property(self, "position", p + Vector3(randf_range(-0.06, 0.06), 0, 0.05), 0.05)
	tw.tween_property(self, "position", p, 0.08)
	if _hits >= max_hits:
		crumble()


func crumble() -> void:
	if _dead:
		return
	_dead = true
	remove_from_group("damageable")
	for c in get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	SecretSfx.play("grind", self, 0.7, 2.0)
	# the rubble slumps and sinks away, with a puff of dust
	var dust := CPUParticles3D.new()
	dust.amount = 60
	dust.lifetime = 1.6
	dust.one_shot = true
	dust.explosiveness = 0.85
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.6, 1.6, 0.4)
	dust.position = Vector3(0, 1.6, 0.4)
	dust.direction = Vector3(0, 0.3, 1)
	dust.spread = 60.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 3.0
	dust.gravity = Vector3(0, -2.0, 0)
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var sm := SphereMesh.new()
	sm.radius = 0.25
	sm.height = 0.5
	sm.radial_segments = 6
	sm.rings = 3
	dust.mesh = sm
	var mm := StandardMaterial3D.new()
	mm.albedo_color = Color(0.6, 0.55, 0.48, 0.5)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dust.material_override = mm
	get_parent().add_child(dust)
	dust.global_transform = global_transform * Transform3D(Basis(), dust.position)
	dust.emitting = true
	var tw := create_tween()
	tw.tween_property(self, "position:y", position.y - 4.5, 1.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func(): visible = false)
	broken.emit()
