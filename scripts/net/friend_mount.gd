extends Mount
## The other player's animal, as it is seen here (Traveller): it carries them when they ride and stands or trots where
## theirs does. It hears no key, bears no words and is in nobody's way.

const SCRIPT := "res://scripts/net/friend_mount.gd"

var _to := Vector3.ZERO
var _to_yaw := 0.0


static func make(scene: Node, id: String, at: Vector3, yaw: float) -> Mount:
	var m: Mount = load(SCRIPT).new()
	m.name = "FriendMount"
	m.info = MountCatalog.get_mount(id)
	m.gen = scene.get("gen")
	scene.add_child(m)
	m.global_position = at
	m.rotation.y = yaw
	m.stands(at, yaw)
	return m


func _ready() -> void:
	super()
	_through()


func _through() -> void:
	_body.collision_layer = 0
	_body.collision_mask = 0


func stands(at: Vector3, yaw: float) -> void:
	_to = at
	_to_yaw = yaw


func dismount(step_off := true) -> void:
	super(step_off)
	_through()


func _physics_process(_delta: float) -> void:
	pass


func _process(delta: float) -> void:
	if rider:
		if is_instance_valid(rider):
			if rider.has_meta(&"planted"):
				_off_floor = 0.0
			_follow_rider(delta)
		return
	var from := global_position
	if from.distance_to(_to) > 12.0:
		global_position = _to
		rotation.y = _to_yaw
		from = _to
	else:
		global_position = from.lerp(_to, 1.0 - exp(-10.0 * delta))
		rotation.y = lerp_angle(rotation.y, _to_yaw, 1.0 - exp(-10.0 * delta))
	var pace := Vector2(global_position.x - from.x, global_position.z - from.z).length() / maxf(delta, 0.001)
	rig.move_speed = lerpf(rig.move_speed, pace, 1.0 - exp(-8.0 * delta)) if pace > 0.05 else 0.0
	rig.turn_rate = 0.0
	rig.fly = move_toward(rig.fly, 0.0, delta * 2.0)
	_on_its_own(delta)


func _unhandled_input(_event: InputEvent) -> void:
	pass


func _show_hint() -> void:
	pass


func toast(_text: String, _hold := 3.5) -> void:
	pass
