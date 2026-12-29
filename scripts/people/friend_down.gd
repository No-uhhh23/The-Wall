class_name FriendDown
extends Node
## A companion beyond the Wall doesn't die: at zero they go down on their knees. Creatures let go of them and nothing
## hits them (Combat.DOWN). Hold the "Talk / use" key beside them and they get up again; where it stays quiet they
## manage alone. The second time in one trip they have had enough, and go home as soon as nothing hunts them.
## PeopleBeyond gives each companion one; FriendMarks shows them on the screen.

signal went_down
signal got_up(helped: bool)

const REACH := 2.6            # m, from you to them
const ARM := 1.08
const HELP := 2.5             # s of holding the key
const FADES := 0.25          # a try broken off is lost so much slower than it came: short gaps between blows add up
const HELPED := 0.4           # share of their health
const ALONE := 0.25
const QUIET := 8.0            # s without a hunter near until they manage alone
const LEAVES := 3.0           # and until they go home, the second time
const NEAR := 18.0
const FALLS := 2.5            # s in the air: they have gone over some brink
const HURT := 0.35
const STEADY := 1.5           # s nothing goes for them after getting up

var body: Adventurer
var leader: Node3D
var host: PeopleBeyond
var key := ""
var falls := 0                # this trip
var down := false
var helping := 0.0            # how far you are, 0 to 1
var _quiet := 0.0
var _look_t := 0.0
var _air := 0.0
var _hunted := false
var _held := false            # you are at it
var _lock: Node3D             # whom you had your eyes on
var _regen := 0.0
var _combatant: Combatant
var _health: Health


static func of(who: Variant) -> FriendDown:
	return who.get_node_or_null("FriendDown") as FriendDown if is_instance_valid(who) else null


func _ready() -> void:
	body = get_parent() as Adventurer
	_combatant = Combat.combatant_of(body)
	_health = Combat.health_of(body)
	_health.last_stand = _catch
	_health.damaged.connect(_on_damaged)
	process_physics_priority = 6      # after Combatant and the brains have had their say
	set_physics_process(false)
	set_process_input(false)


func _exit_tree() -> void:
	_let_go()
	Notices.ask(self, "", "")


## The last time they go down in this trip: no helping them up, they are on their way home.
func is_done() -> bool:
	return falls >= 2


func _on_damaged(_amount: float, _source: Node, _info: Dictionary) -> void:
	if not down and _health.health > 0.0 and _health.ratio() < HURT:
		host.hurt(key)


## Health asks at zero. True: they are on their knees now, not dead.
func _catch(_killer: Node) -> bool:
	if down:
		return true
	if body.get_meta(&"party", "") != "you" or not Combat.duel_of(body).is_empty():
		return false      # not one of us any more
	down = true
	falls += 1
	helping = 0.0
	_quiet = 0.0
	_air = 0.0
	_look_t = 0.0
	_hunted = true
	_regen = _health.regen_per_second
	_health.regen_per_second = 0.0
	body.set_meta(Combat.DOWN, true)
	if body.fall:
		body.fall.killed_by_fall = false
	_brains(false)
	_combatant.kneel(true, "downed")
	CombatSounds.play("hit_blunt", body.global_position)
	set_physics_process(true)
	set_process_input(true)
	host.shout(key, PeopleLines.RAID.out if is_done() else PeopleLines.RAID.down.pick_random())
	went_down.emit()
	return true


func _brains(on: bool) -> void:
	var fight := body.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
	if fight:
		fight._calm()
		fight.set_physics_process(on)
	var walk := body.get_node_or_null("CompanionBrain") as CompanionBrain
	if walk:
		walk.enabled = on
	body.move_intent = Vector3.ZERO
	body.wants_sprint = false
	body.face_dir = Vector3.ZERO


## Back on their feet with that share of their health.
func rise(share: float, helped := false) -> void:
	if not down:
		return
	down = false
	helping = 0.0
	_let_go()
	Notices.ask(self, "", "")
	set_physics_process(false)
	set_process_input(false)
	var who := body      # nothing goes for them again before they stand
	body.get_tree().create_timer(STEADY, false).timeout.connect(func() -> void:
		if is_instance_valid(who) and not down and not is_done():
			who.remove_meta(Combat.DOWN))
	_health.regen_per_second = _regen
	_health.health = maxf(_health.health, _health.max_health * share)
	_combatant.kneel(false)
	_brains(true)
	got_up.emit(helped)


func _physics_process(delta: float) -> void:
	body.move_intent = Vector3.ZERO
	if leader == null or not is_instance_valid(leader):
		return
	_air = 0.0 if body.is_on_floor() or body.swimming else _air + delta
	if _air > FALLS:
		_air = 0.0
		(body.get_node("CompanionBrain") as CompanionBrain).bring_back()
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.5
		_hunted = _is_hunted()
	_quiet = 0.0 if _hunted else _quiet + delta
	_help(delta)
	if not down:
		return
	if is_done():
		if _quiet > LEAVES:
			host.goes_home(key)
	elif _quiet > QUIET and not _held:
		rise(ALONE)
		host.shout(key, PeopleLines.RAID.alone.pick_random())


## Does anything near them hunt one of us?
func _is_hunted() -> bool:
	for m: Node in get_tree().get_nodes_in_group("mobs"):
		if m is Mob and m.state in [Mob.State.CHASE, Mob.State.ATTACK, Mob.State.STAGGER] and m.global_position.distance_squared_to(body.global_position) < NEAR * NEAR \
				and is_instance_valid(m.target) and _ours(m.target) and not m.is_dead():
			return true
	for n: Node in get_tree().get_nodes_in_group("players"):
		var b := n.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if b and b.mode == NpcCombatBrain.Mode.FIGHT and not _ours(n) and is_instance_valid(b.target) and _ours(b.target) \
				and not Combat.is_dead(n) and (n as Node3D).global_position.distance_squared_to(body.global_position) < NEAR * NEAR:
			return true
	return false


func _ours(n: Node) -> bool:
	return n == leader or n.get_meta(&"party", "") == "you"


# ------------------------------------------------------------------ your hand

## Close enough, on your own feet, and nobody else on their knees is closer.
func can_help() -> bool:
	if not down or is_done() or Combat.is_dead(leader) or leader.get("mount") != null or DialogueBox.speaking > 0:
		return false
	var d := _off(body)
	if d > REACH:
		return false
	for k: String in host.companions:
		var other := of(host.companions[k])
		if other and other != self and other.down and not other.is_done() and _off(other.body) < d:
			return false
	return true


func _off(who: Node3D) -> float:
	var to := who.global_position - leader.global_position
	return Vector2(to.x, to.z).length() + maxf(absf(to.y) - 1.5, 0.0) * 2.0


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not event.is_echo() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_help():
		get_viewport().set_input_as_handled()      # not the pack at their feet, nor your horse
		begin()


func begin() -> void:
	var you := Combat.combatant_of(leader)
	if _held or you.state != Combatant.State.IDLE:
		return
	_held = true
	_lock = you.lock_target
	you.kneel(true, "helps")
	Combat.events.hit_landed.connect(_on_hit)


func _on_hit(_attacker: Node, target: Node, amount: float, _info: Dictionary) -> void:
	if target == leader and amount > 0.0:
		_let_go()


func _let_go() -> void:
	if not _held:
		return
	_held = false
	Combat.events.hit_landed.disconnect(_on_hit)
	if is_instance_valid(leader):
		var you := Combat.combatant_of(leader)
		if you:
			you.kneel(false)
			if is_instance_valid(_lock) and not Combat.is_dead(_lock) and you.lock_target == null:
				you.lock_target = _lock
	_lock = null


func is_helping() -> bool:
	return _held


func _help(delta: float) -> void:
	var may := can_help()
	var words := ""
	if may and not _held:
		words = "hold to help %s up"
	elif leader.get("mount") != null and not is_done() and _off(body) < REACH * 2.0:
		words = "get off to help %s up"
	Notices.ask(self, "interact", words % PeopleRoster.short(key) if words != "" else "", 7)
	if _held:
		var you := Combat.combatant_of(leader)
		if not may or not Input.is_action_pressed("interact") or Input.is_action_pressed("dodge") or you.state != Combatant.State.YIELD:
			_let_go()
			if you.state == Combatant.State.IDLE and Input.is_action_pressed("dodge"):
				you.want_dodge = true
		else:
			var to := body.global_position - leader.global_position
			to.y = 0.0
			leader.face_dir = to
			body.face_dir = -to
			if to.length() > ARM and not leader.swimming:      # close enough to take hold of them
				you.nudge(to.normalized() * minf((to.length() - ARM) * 6.0, 2.2))
			helping = minf(helping + delta / HELP, 1.0)
			if helping >= 1.0:
				rise(HELPED, true)
				host.shout(key, PeopleLines.RAID.up.pick_random())
			return
	helping = maxf(helping - delta / HELP * FADES, 0.0)
