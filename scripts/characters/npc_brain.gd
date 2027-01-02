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

const Yard := preload("res://scripts/outpost/town/places/market_yard.gd")
## Some have errands on Market Row by day: they stand at a door, by the cart, at the scales.
const MARKET_FROM := 8.5
const MARKET_UNTIL := 18.5
static var _taken := {}      # place in Yard.ERRANDS -> who has it
var shopper := false
var burden := ""             # what they carry all day: "carry" (a basket), "shoulder" (a sack) or nothing
var _errand := -1
var _busy := ""              # what their hands do now (TownWork)

## Somebody waiting for you stands here, walks back after a fight, and minds no kept place.
var post := Vector3.INF
var _homeward := false
var _path := PackedVector3Array()
var _stare := Vector3.INF
var _look_t := 0.0
var _player: Node3D
var _target: Vector3
var _wait: float = 0.0
var _give_up: float = 0.0
var _stuck := 0.0


## Places a roaming traveller walks round and never into: name -> [middle, metres, until].
## Whoever keeps a fight waiting there for the player says so again every moment (StoryBeyond, QuestBeyond).
static var _kept := {}


static func keep_off(what: String, at: Vector3, metres := 55.0) -> void:
	_kept[what] = [Vector2(at.x, at.z), metres, Time.get_ticks_msec() + 3000]


## The kept place this spot lies in: [middle, metres, until], or [].
static func kept_at(p: Vector3, more := 0.0) -> Array:
	for k: String in _kept.keys():
		var c: Array = _kept[k]
		if Time.get_ticks_msec() > int(c[2]):
			_kept.erase(k)
		elif Vector2(p.x, p.z).distance_to(c[0]) < float(c[1]) + more:
			return c
	return []


## Where to head for from `p` to get to `goal` without crossing a kept place: `goal`
## itself, a point on the way round, or straight out for whoever stands inside.
static func way_round(p: Vector3, goal: Vector3) -> Vector3:
	var from := Vector2(p.x, p.z)
	var to := Vector2(goal.x, goal.z)
	for k: String in _kept:
		var c: Array = _kept[k]
		if Time.get_ticks_msec() > int(c[2]):
			continue
		var mid: Vector2 = c[0]
		var r: float = c[1]
		var out := from - mid
		var d := out.length()
		if d < r:
			var away := mid + (out / d if d > 0.1 else Vector2.RIGHT) * (r + 8.0)
			return Vector3(away.x, goal.y, away.y)
		if Geometry2D.get_closest_point_to_segment(mid, from, to).distance_to(mid) >= r:
			continue
		# A few steps on along the ring, on the side the goal lies nearer to.
		var turn := signf(out.angle_to(to - mid))
		var on := mid + out.rotated((turn if turn != 0.0 else 1.0) * 0.25) / d * maxf(d, r + 4.0)
		return Vector3(on.x, goal.y, on.y)
	return goal


func _ready() -> void:
	set_process(false)
	if burden != "":
		_put_to_work.call_deferred(burden)
	if _errand >= 0:
		_target = body.position
		_browse.call_deferred()
		_wait = 1.0
	else:
		_pick_target()


# ------------------------------------------------------------------ with two players in town (Townsfolk)

const LAG := 1.2             # m behind is near enough
const LOST := 14.0           # further than this they are simply put there, when nobody looks

var _led_until := 0          # msec
var _way_again := 0          # msec
var _own_pace := 0.0         # while they are led: a longer stride makes up for what they are behind
var _led := [Vector3.INF, 0.0, -1]


## Nobody is at their throat and nobody has asked them to wait: they stroll.
func is_free() -> bool:
	var free := not post.is_finite() and is_physics_processing() and not Combat.is_dead(body) and Combat.duel_of(body).is_empty() and not RingDuel.holds(body)
	if not free:
		_own_stride()
	return free


func _own_stride() -> void:
	if _own_pace > 0.0:
		body.walk_speed = _own_pace
		_own_pace = 0.0


## The errand they stand at now, or -1.
func errand_now() -> int:
	return _errand if _errand >= 0 and _wait > 0.0 else -1


## In the host's game they are there, at that. They go there instead of where they had a mind to.
func follow(at: Vector3, yaw: float, errand: int) -> void:
	_led_until = Time.get_ticks_msec() + 2000
	_led = [at, yaw, errand if errand >= 0 and errand < Yard.ERRANDS.size() else -1]


func _go_along(delta: float) -> void:
	var at: Vector3 = _led[0]
	var errand: int = _led[2]
	if errand != _errand:
		if _errand >= 0 and _taken.get(_errand) == self:
			_taken.erase(_errand)
		_errand = errand
		_put_to_work(burden)
		body.remove_meta("browsing")
		if errand >= 0:
			_taken[errand] = self
	var to := (at - body.global_position) * Vector3(1, 0, 1)
	var far := to.length()
	if far > LOST or absf(at.y - body.global_position.y) > 4.0 or _stuck > 2.5:
		var eye := get_viewport().get_camera_3d()
		if eye == null or not _seen_by(eye, body.global_position) and not _seen_by(eye, at):
			body.global_position = at + Vector3.UP * 0.05
			body.velocity = Vector3.ZERO
			body.rotation.y = _led[1]
			body.reset_physics_interpolation()
			if body.look:
				body.look.placed()
			_stuck = 0.0
			return
	_homeward = far > (0.35 if _homeward else LAG)
	if _homeward:
		_wait = 0.0
		var goal := at
		if far > 8.0 and town:      # by the streets
			if _path.is_empty() or _path[-1].distance_to(at) > 8.0 and Time.get_ticks_msec() > _way_again:
				_path = town.route(body.global_position, at)
				_way_again = Time.get_ticks_msec() + randi_range(1500, 3000)
			while _path.size() > 1 and ((_path[0] - body.global_position) * Vector3(1, 0, 1)).length() < 2.0:
				_path.remove_at(0)
			goal = _path[0]
		else:
			_path = PackedVector3Array()
		body.wants_sprint = far > 12.0
		if _own_pace == 0.0:
			_own_pace = body.walk_speed
		body.walk_speed = _own_pace * clampf(0.85 + far * 0.13, 1.0, 1.6)
		body.nav_goal = goal
		body.move_intent = TalkView.round_us(body.global_position, ((goal - body.global_position) * Vector3(1, 0, 1)).normalized())
		_stuck = _stuck + delta if body.is_on_wall() and body.get_real_velocity().length() < 0.4 else maxf(_stuck - delta, 0.0)
		if _stuck > 0.35 and body.is_on_floor():
			body.step_up(body.move_intent)
		return
	_stuck = 0.0
	body.wants_sprint = false
	body.move_intent = Vector3.ZERO
	_turn(_led[1], 1.0 - exp(-4.0 * delta))
	_wait = 1.0
	if errand >= 0:
		if not body.has_meta("browsing"):
			body.set_meta("browsing", true)
		_put_to_work(_kind_now())


static func _seen_by(eye: Camera3D, p: Vector3) -> bool:
	return eye.global_position.distance_to(p) < 90.0 and eye.is_position_in_frustum(p + Vector3.UP)


func _physics_process(delta: float) -> void:
	if _led_until > 0:
		if Time.get_ticks_msec() < _led_until and not post.is_finite():
			_go_along(delta)
			return
		_led_until = 0
		_own_stride()
		_path = PackedVector3Array()
		_wait = randf_range(10.0, 60.0) if _errand >= 0 and _wait > 0.0 else randf_range(0.5, 9.0)      # and then wherever they like, not all at once
	if post.is_finite():
		_keep_post(delta)
		return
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
	if to_target.length() < (0.5 if _errand >= 0 else 1.5) or _give_up <= 0.0:
		body.move_intent = Vector3.ZERO
		if _errand >= 0 and _give_up > 0.0:
			_browse()
			return
		_wait = randf_range(1.5, 6.0)
		_stare = Vector3.INF
		if randf() < stillness:
			_wait = randf_range(15.0, 45.0)
			_stare = _something_old()
		return

	var goal := _target
	if not _kept.is_empty() and town == null:
		if not kept_at(_target).is_empty():      # it was chosen before anyone waited there
			_pick_target()
			return
		goal = way_round(body.global_position, _target)
		to_target = (goal - body.global_position) * Vector3(1, 0, 1)
	body.move_intent = TalkView.round_us(body.global_position, to_target.normalized())
	body.nav_goal = goal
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


func _keep_post(delta: float) -> void:
	var to := (post - body.global_position) * Vector3(1, 0, 1)
	_homeward = to.length() > (0.6 if _homeward else 2.0)
	body.move_intent = to.normalized() if _homeward else Vector3.ZERO
	body.wants_sprint = false
	if _homeward:
		body.nav_goal = post
		return
	_idle_look(delta)
	if _errand < 0 and is_instance_valid(_player) and _player.global_position.distance_to(body.global_position) < 12.0:
		var you := _player.global_position - body.global_position
		_turn(atan2(-you.x, -you.z), 1.0 - exp(-3.0 * delta))


## Whoever faces there already is left alone: every new turn moves all that hangs on a body, and its shape.
func _turn(to: float, much: float) -> void:
	var now := body.rotation.y
	if absf(angle_difference(now, to)) > 0.004:
		body.rotation.y = lerp_angle(now, to, much)


## Standing about: strangers face the nearest old stone, or the Wall. Come close
## and they turn, all at once and without a word, to look at you.
func _idle_look(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.25
		if not is_instance_valid(_player):
			_player = get_tree().get_first_node_in_group("player") as Node3D
	if stillness <= 0.0 and _errand < 0:
		return
	var at := _stare
	if _errand < 0 and is_instance_valid(_player) and _player.global_position.distance_to(body.global_position) < 5.0:
		at = _player.global_position
	if at == Vector3.INF:
		return
	var to := at - body.global_position
	if Vector2(to.x, to.z).length() > 0.3:
		_turn(atan2(-to.x, -to.z), 1.0 - exp(-2.5 * delta))


## An errand on Market Row nobody else is on, or -1.
func _free_errand() -> int:
	if not shopper or WorldTime.hour() < MARKET_FROM or WorldTime.hour() > MARKET_UNTIL:
		return -1
	for at in _taken:      # somebody waits there for a word with somebody
		if is_instance_valid(_taken[at]) and Yard.ERRANDS[at][2] in ["chat", "answer"]:
			var other: int = at + (1 if Yard.ERRANDS[at][2] == "chat" else -1)
			if not is_instance_valid(_taken.get(other)):
				return other
	var i := randi() % Yard.ERRANDS.size()
	for k in Yard.ERRANDS.size():
		var at := (i + k) % Yard.ERRANDS.size()
		if not is_instance_valid(_taken.get(at)):
			return at
	return -1


func _errand_at(i: int) -> Vector3:
	var p: Vector2 = Yard.ERRANDS[i][0]
	return Vector3(p.x, town._gy(p.x, p.y), p.y)


## Already about their business when the town opens: where they stand, or INF.
func begin_errand() -> Vector3:
	var i := _free_errand()
	if i < 0:
		return Vector3.INF
	_errand = i
	_taken[i] = self
	return _errand_at(i)


func _browse() -> void:
	_wait = randf_range(20.0, 70.0)
	var p: Vector2 = Yard.ERRANDS[_errand][1]
	_stare = Vector3(p.x, body.global_position.y, p.y)
	body.set_meta("browsing", true)
	_put_to_work(_kind_now())
	var other := _partner()
	if other:      # they stay together for as long as one of them has time
		_wait = maxf(_wait, other._wait)
		other._wait = _wait + 1.0
		other._put_to_work(other._kind_now())


## What there is to do at this errand; a talk needs somebody to talk to.
func _kind_now() -> String:
	if burden != "":
		return burden
	var kind: String = Yard.ERRANDS[_errand][2]
	return "" if kind in ["chat", "answer"] and _partner() == null else kind


## Who stands at the other place of a talk, if anybody.
func _partner() -> NpcBrain:
	var kind: String = Yard.ERRANDS[_errand][2]
	if not kind in ["chat", "answer"]:
		return null
	var other: Variant = _taken.get(_errand + (1 if kind == "chat" else -1))
	return other if is_instance_valid(other) and (other as NpcBrain)._wait > 0.0 else null


## Their hands take up `kind`, or whatever they were at is over ("").
func _put_to_work(kind: String) -> void:
	if kind == _busy:
		return
	_busy = kind
	set_process(kind != "")
	var fight := body.get_node_or_null("Combatant")
	if fight:
		fight.set_process(kind == "")      # at peace it lets go of any pose it didn't ask for
	if body.has_meta("held"):
		(body.get_meta("held") as Node).queue_free()
		body.remove_meta("held")
	if kind == "":
		body.remove_meta("work")
		var d: PoseDriver = body.look.get_driver() if body.look else null
		if d:
			d.clear()
		return
	body.set_meta("work", kind)
	body.set_meta("beat", fposmod(get_instance_id() * 0.618, 1.0) * 60.0)
	var goods: String = Yard.ERRANDS[_errand][3] if _errand >= 0 and kind == Yard.ERRANDS[_errand][2] else ""
	var held: MeshInstance3D = null
	if kind in ["carry", "shoulder"]:
		held = TownWork._held(kind, "market" if kind == "carry" else "candlewake")
	elif goods != "":
		held = TownWork._held("goods_" + goods, "")
	if held:
		body.add_child(held)
		body.set_meta("held", held)


func _process(_delta: float) -> void:
	if _busy == "":
		set_process(false)
		return
	var fight := body.get_node_or_null("Combatant")
	if fight and (fight.in_combat() or fight.state != 0 or Combat.duel_of(body)):      # hands free for that
		burden = ""
		_put_to_work("")
		return
	if not body.visible or not body.look or not body.look.anim_frame:
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null or eye.global_position.distance_squared_to(body.global_position) < 2500.0:
		TownWork.act(body, Time.get_ticks_msec() * 0.001, Vector3.INF)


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
	if _errand >= 0:
		var left := _partner()
		if _taken.get(_errand) == self:
			_taken.erase(_errand)
		_put_to_work(burden)
		if left:      # nobody left to talk to
			left._put_to_work(left._kind_now())
			left._wait = minf(left._wait, randf_range(2.0, 5.0))
	_errand = -1
	body.remove_meta("browsing")
	if town != null and is_instance_valid(town):
		var goal := shaft_point
		var errand := _free_errand() if randf() < 0.85 else -1
		if errand >= 0:
			_errand = errand
			_taken[errand] = self
			goal = _errand_at(errand)
		elif randf() >= 0.15:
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
	var c := kept_at(_target)
	if not c.is_empty():      # straight out of there, from where they stand
		_target = way_round(body.global_position, _target)
		if not kept_at(_target).is_empty() or not kept_at(body.global_position).is_empty() or _target.distance_to(body.global_position) < 3.0:
			var out := (Vector2(body.global_position.x, body.global_position.z) - (c[0] as Vector2)).normalized() * (float(c[1]) + 14.0)
			_target = Vector3(c[0].x + out.x, 0.0, c[0].y + out.y)
	_give_up = 20.0
