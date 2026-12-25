extends Node3D
## Vesper's lantern, and how they carry it: the left arm held out a little, the lantern hanging from the
## fist and hardly stirring, and the head turned to whoever is there. Child of the Adventurer.
## `at_hip`: on the belt instead, both hands free (the Claim).

const POSE := {"_name": "lamp", "shoulder_l": Vector3(0.66, 0.0, 0.10), "elbow_l": Vector3(1.05, 0.0, 0.22), "hand_l": Vector3(-0.10, 0.0, 0.0),
	"shoulder_r": Vector3(-0.04, 0.0, 0.05), "elbow_r": Vector3(0.22, 0.0, 0.0)}

var at_hip := false
var who: Adventurer
var _swing := Vector2.ZERO      # how far it hangs out of plumb
var _rate := Vector2.ZERO
var _was := Vector3.INF
var _turn := Vector2.ZERO       # the head, on top of how it is held


func _ready() -> void:
	who = get_parent()
	process_priority = 62      # after the pose, before the body follows it
	top_level = true
	add_child(Vesper.lantern())
	var light := OmniLight3D.new()
	light.name = "Lamp"
	light.light_color = Vesper.COLD
	light.light_energy = 1.5 if not at_hip else 1.2
	light.omni_range = 10.0 if not at_hip else 5.0
	light.position.y = 0.14
	light.light_cull_mask = ~Vesper.OWN_LAYER      # not on themselves: at arm's length it would bleach the face
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	light.distance_fade_length = 20.0
	add_child(light)
	var own := OmniLight3D.new()
	own.light_color = Vesper.COLD
	own.light_energy = 0.22
	own.omni_range = 2.2
	own.light_cull_mask = Vesper.OWN_LAYER
	own.position = light.position
	own.distance_fade_enabled = true
	own.distance_fade_begin = 25.0
	own.distance_fade_length = 8.0
	add_child(own)
	for m: Node in who.look.find_children("*", "MeshInstance3D", true, false):
		(m as MeshInstance3D).layers = Vesper.OWN_LAYER


func _process(delta: float) -> void:
	var look := who.look
	if look == null or look.get_slot("hand_l") == null or delta <= 0.0:
		return
	var up := 0.0
	var at: Vector3
	if at_hip:
		at = look.get_slot("hip").global_transform * Vector3(-0.21, 0.03, 0.03)
	else:
		var d := look.get_driver()
		if d:
			d.weight = 1.0
			d.set_pose(POSE, 6.0)
			_look_round(look, delta)
		var grip := look.hand_grip()
		if grip:
			grip.hold("l", 0.007)
		at = look.get_slot("hand_l").global_transform * look.fist("l")
	if _was == Vector3.INF or _was.distance_to(at) > 2.0:
		_was = at
	var v := (at - _was) / maxf(delta, 0.004)
	_was = at
	# A heavy pendulum that settles at once.
	_rate += (Vector2(-v.x, -v.z) * 0.9 - _swing * 60.0 - _rate * 9.0) * minf(delta, 0.05)
	_swing = (_swing + _rate * minf(delta, 0.05)).limit_length(0.5)
	var plumb := Vector3(-_swing.x, 1.0, -_swing.y).normalized()
	var fwd := -who.global_basis.z
	var side := fwd.cross(plumb).normalized()
	global_transform = Transform3D(Basis(side, plumb, side.cross(plumb)), at - plumb * (Vesper.RING + up))


## They watch you, with the head more than the body.
func _look_round(look: CharacterLook, delta: float) -> void:
	var goal := Vector2.ZERO
	var brain := who.get_node_or_null("GuideBrain") as GuideBrain
	if brain and is_instance_valid(brain.watch):
		var to := who.global_transform.affine_inverse() * (brain.watch.global_position + Vector3(0, 1.45, 0)) - Vector3(0, 1.55, 0)
		if to.length() < 24.0 and to.z < 0.3 * absf(to.x):
			goal = Vector2(clampf(atan2(-to.x, -to.z), -0.95, 0.95), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.3, 0.3))
	_turn = _turn.lerp(goal, 1.0 - exp(-3.5 * delta))
	var head := look.get_slot("head")
	var neck := look.get_slot("neck")
	head.rotation += Vector3(_turn.y * 0.7, _turn.x * 0.62, 0)
	neck.rotation += Vector3(_turn.y * 0.3, _turn.x * 0.38, 0)
