class_name NpcBrain
extends Node
## Stand-in for another player. Wanders between random spots in the outpost,
## pauses to "browse", and sometimes heads into the shaft.
## Later this gets replaced by a network peer driving the same Adventurer.

const NAMES := [
	"Isel", "Tovar", "Mirra", "Kesh", "Dunmore", "Aveline", "Orrik", "Fenwick",
	"Ysolde", "Garrow", "Wulf", "Corra", "Ansel", "Bettina", "Cobb", "Darrow",
	"Farrin", "Greta", "Hobb", "Jorun", "Kester", "Maddox", "Nesta", "Perrin",
	"Rosk", "Senna", "Yarrow", "Zell", "Aldith", "Bastow", "Cerys", "Drustan",
	"Elswyth", "Gethin", "Hesper", "Ivor", "Jessamy", "Lorcan", "Nyle", "Odette",
]

@export var area_min: Vector2 = Vector2(-80, -45)   # x, z
@export var area_max: Vector2 = Vector2(80, 30)
@export var shaft_point: Vector3 = Vector3(0, 0, -62)

@onready var body: Adventurer = get_parent()

## With a town, they keep to the streets; without one they walk straight lines.
var town: TownBuilder
## 0..1: how often they stop and stare at something old instead of walking on.
var stillness := 0.0

var _path := PackedVector3Array()
var _stare := Vector3.INF
var _look_t := 0.0
var _player: Node3D
var _target: Vector3
var _wait: float = 0.0
var _give_up: float = 0.0
var _stuck := 0.0


func _ready() -> void:
	_pick_target()


func _physics_process(delta: float) -> void:
	if _wait > 0.0:
		_wait -= delta
		body.move_intent = Vector3.ZERO
		_idle_look(delta)
		if _wait <= 0.0:
			_pick_target()
		return

	_give_up -= delta
	var to_target := _target - body.global_position
	to_target.y = 0.0
	if _path.size() > 1 and to_target.length() < 2.0:
		_path.remove_at(0)
		_target = _path[0]
		_give_up = 20.0
		return
	if to_target.length() < 1.5 or _give_up <= 0.0:
		body.move_intent = Vector3.ZERO
		_wait = randf_range(1.5, 6.0)
		_stare = Vector3.INF
		if randf() < stillness:
			_wait = randf_range(15.0, 45.0)
			_stare = _something_old()
		return

	body.move_intent = to_target.normalized()
	body.nav_goal = _target
	body.wants_sprint = false
	# Walked into something: step up a ledge, go round or elsewhere otherwise.
	if body.is_finding_way():
		_stuck = 0.0
		_give_up += delta * 0.5
	elif body.is_on_wall() and body.is_on_floor():
		_stuck += delta
		if _stuck > 0.35:
			body.step_up(body.move_intent)
		if _stuck > 1.6:
			_stuck = 0.0
			body.move_intent = Vector3.ZERO
			_wait = randf_range(0.6, 2.0)
			_stare = Vector3.INF
	else:
		_stuck = maxf(_stuck - delta * 0.5, 0.0)


## Standing about: strangers face the nearest old stone, or the Wall. Come close
## and they turn, all at once and without a word, to look at you.
func _idle_look(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
	if stillness <= 0.0:
		return
	var at := _stare
	if is_instance_valid(_player) and _player.global_position.distance_to(body.global_position) < 5.0:
		at = _player.global_position
	if at == Vector3.INF:
		return
	var to := at - body.global_position
	if Vector2(to.x, to.z).length() > 0.3:
		body.rotation.y = lerp_angle(body.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-2.5 * delta))


func _something_old() -> Vector3:
	var best := body.global_position + Vector3(0, 0, -100)     # the Wall
	var d := 30.0
	for m in get_tree().get_nodes_in_group("town_steles"):
		var k: float = (m as Node3D).global_position.distance_to(body.global_position)
		if k < d:
			d = k
			best = (m as Node3D).global_position
	return best


func _pick_target() -> void:
	_path = PackedVector3Array()
	if town != null and is_instance_valid(town):
		var goal := shaft_point
		if randf() >= 0.15:
			var old := get_tree().get_nodes_in_group("town_steles")
			if not old.is_empty() and randf() < stillness:
				goal = (old[randi() % old.size()] as Node3D).global_position + Vector3(randf_range(-2.5, 2.5), 0, 2.2)
			else:
				var r := RandomNumberGenerator.new()
				r.randomize()
				goal = town.street_point(r)
		_path = town.route(body.global_position, goal)
		_target = _path[0]
		_give_up = 20.0
		return
	if randf() < 0.15 and (not Adventurer.Ways.has_land() or Adventurer.Ways.flatness(shaft_point.x, shaft_point.z) > Adventurer.Ways.STAND):
		_target = shaft_point
	elif Adventurer.Ways.has_land():      # a walk they can walk, not into the side of a hill
		_target = Adventurer.Ways.somewhere(body.global_position, func() -> Vector3: return Vector3(
			randf_range(area_min.x, area_max.x), 0.0, randf_range(area_min.y, area_max.y)))
		if not _target.is_finite():      # nothing but cliffs: stay a while
			_target = body.global_position
	else:
		_target = Vector3(
			randf_range(area_min.x, area_max.x), 0.0,
			randf_range(area_min.y, area_max.y))
	_give_up = 20.0
