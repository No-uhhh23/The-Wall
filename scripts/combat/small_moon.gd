extends Node3D
## The moon The First Crescent calls up (weapon_effects.gd): it grows over the ground where the blow fell, whoever stands
## near slides toward it, and then it drops and breaks. It harms only whom its owner may harm.

var _who: WeakRef
var _at: Vector3
var _amount := 0.0
var _left := 1.0
var _all := 1.0
var _reach := 6.0
var _ball := MeshInstance3D.new()
var _ring: Node3D


func hang(who: Node, at: Vector3, amount: float, seconds: float, reach: float) -> void:
	_who = weakref(who)
	_at = at
	_amount = amount
	_left = seconds
	_all = seconds
	_reach = reach
	var s := SphereMesh.new()
	s.radius = 0.62
	s.height = 1.24
	s.radial_segments = 32
	s.rings = 18
	_ball.mesh = s
	_ball.material_override = MobFx.moonshell()
	_ball.scale = Vector3.ONE * 0.05
	add_child(_ball)
	var l := OmniLight3D.new()
	l.light_color = Color(0.66, 0.80, 1.0)
	l.light_energy = 1.2
	l.omni_range = 6.5
	l.position = Vector3(0, -0.9, 0)
	add_child(l)
	_ring = SpellArt.floor_mark(get_parent_node_3d(), at, reach, Color(0.60, 0.76, 1.0), 1.0, 0.7, seconds)
	CombatSounds.play("swing_great", at, {"pitch": 0.55, "volume_db": -2.0})


func _foes() -> Array:
	var who: Node = _who.get_ref()
	var out := []
	if who == null:
		return out
	for n in get_tree().get_nodes_in_group("damageable"):
		if n != who and n is Node3D and not Combat.is_dead(n) and Combat.can_harm(who, n) and Combat.gap_to(n, _at) < _reach and absf((n as Node3D).global_position.y - _at.y) < 3.5:
			out.append(n)
	return out


func _physics_process(delta: float) -> void:
	_left -= delta
	var k := 1.0 - clampf(_left / _all, 0.0, 1.0)
	_ball.scale = Vector3.ONE * lerpf(0.05, 1.0, smoothstep(0.0, 0.6, k))
	_ball.rotation.y += delta * (1.0 + 5.0 * k)
	_ball.position.y = 0.25 * sin(k * PI) if k < 0.86 else -2.7 * pow((k - 0.86) / 0.14, 2.0)
	for n: Node in _foes():
		if n is CharacterBody3D and not n.get("is_boss") and not n.has_method("nearest_part"):
			var to := _at - (n as Node3D).global_position
			to.y = 0.0
			if to.length() > 1.3:
				(n as CharacterBody3D).move_and_collide(to.normalized() * minf(to.length() - 1.2, 5.5 * k * delta))
	if _left > 0.0:
		return
	set_physics_process(false)
	MobFx.shells(get_parent_node_3d(), _at, 2.2, 0.9)
	MobFx.shockwave(get_parent_node_3d(), _at, 3.6, Color(0.60, 0.76, 1.0))
	CombatSounds.play("slam", _at, {"pitch": 1.1, "volume_db": -2.0})
	var who: Node = _who.get_ref()
	for n: Node in _foes():
		if Combat.gap_to(n, _at) < 3.6:
			Combat.deal_damage(who, n, _amount, {"type": &"magic", "dot": true, "poise": 18.0})
	if is_instance_valid(_ring) and _ring.get_parent():
		_ring.queue_free()
	queue_free()
