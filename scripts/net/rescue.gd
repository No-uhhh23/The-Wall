extends FriendDown
## Helping each other up beyond the Wall. While you are both there, neither of you dies at once: at zero you go down on
## your knees, and the other has some time to come and hold "Talk / use" beside you. It is over when the time is, when they
## fall as well, leave or are too far off, or when you let go yourself (hold the same key). Then you die as you always do.
##
## One node on your own body (`yours`): your fall. One on the other's (Traveller): your hands.

const TIME := [30.0, 20.0, 12.0]     # s, shorter each time you fall on one trip
const FAR := 250.0                   # m: nobody gets here from there in time
const LET_GO := 1.6                  # s of holding the key to give up

var net: Node                        # Together
var yours := false
var left := 0.0
var _killer: Node
var _gave_up := 0.0


static func attach(to: Adventurer, together: Node, own: bool) -> Node:
	var r: FriendDown = load("res://scripts/net/rescue.gd").new()
	r.name = "FriendDown"
	r.net = together
	r.yours = own
	to.add_child(r)
	return r


func _ready() -> void:
	body = get_parent() as Adventurer
	_combatant = Combat.combatant_of(body)
	_health = Combat.health_of(body)
	process_physics_priority = 6
	if yours:
		_health.last_stand = _catch
	set_physics_process(not yours)
	set_process_input(not yours)


func is_done() -> bool:
	return false


# ------------------------------------------------------------------ you are down

func _can_be_saved() -> bool:
	var other: Adventurer = net.body
	return net.joined and is_instance_valid(other) and net._place() == 2 and net.friend_place == 2 and not other.is_dead() and not other.is_down() \
			and other.global_position.distance_to(body.global_position) < FAR


func _catch(killer: Node) -> bool:
	if down:
		return true
	if not Combat.duel_of(body).is_empty() or not _can_be_saved():
		return false
	down = true
	left = TIME[mini(falls, TIME.size() - 1)]
	falls += 1
	_killer = killer
	_gave_up = 0.0
	_regen = _health.regen_per_second
	_health.regen_per_second = 0.0
	body.set_meta(Combat.DOWN, true)
	if body.fall:
		body.fall.killed_by_fall = false
	if body.mount:
		body.mount.dismount(false)
	_combatant.kneel(true, "downed")
	CombatSounds.play("hit_blunt", body.global_position)
	set_physics_process(true)
	Notices.first("You are down. %s can still help you up." % net.friend_name())
	went_down.emit()
	return true


func rise(share: float, helped := false) -> void:
	if not down:
		return
	down = false
	Notices.ask(self, "", "")
	set_physics_process(false)
	_health.regen_per_second = _regen
	_health.health = maxf(_health.health, _health.max_health * share)
	_combatant.kneel(false)
	body.get_tree().create_timer(STEADY, false).timeout.connect(func() -> void:
		if is_instance_valid(self) and not down:
			body.remove_meta(Combat.DOWN))
	got_up.emit(helped)


## Nobody came.
func _dies() -> void:
	down = false
	Notices.ask(self, "", "")
	set_physics_process(false)
	_health.regen_per_second = _regen
	body.remove_meta(Combat.DOWN)
	_combatant.kneel(false)
	_health.health = 0.0
	_health.dead = true
	_health.died.emit(_killer if is_instance_valid(_killer) else null)


func _lie_there(delta: float) -> void:
	left -= delta
	_health.health = 1.0
	if _combatant.state == Combatant.State.IDLE:
		_combatant.kneel(true, "downed")
	_gave_up = _gave_up + delta if Input.is_action_pressed("interact") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else 0.0
	Notices.ask(self, "interact", "hold to give up. %s has %d s to help you up" % [net.friend_name(), ceili(left)], 8)
	if left <= 0.0 or _gave_up > LET_GO or not _can_be_saved():
		_dies()


# ------------------------------------------------------------------ they are down

func can_help() -> bool:
	return down and is_instance_valid(leader) and not Combat.is_dead(leader) and not leader.has_meta(Combat.DOWN) and leader.get("mount") == null \
			and DialogueBox.speaking <= 0 and _off(body) <= REACH


func _physics_process(delta: float) -> void:
	if yours:
		_lie_there(delta)
		return
	leader = net._me()
	down = body.is_down() and not body.is_dead()
	if leader == null:
		return
	if not down:
		if _held:
			_let_go()
		helping = 0.0
		Notices.ask(self, "", "")
		return
	var may := can_help()
	var words := ""
	if may and not _held:
		words = "hold to help %s up" % body.display_name
	elif leader.get("mount") != null and _off(body) < REACH * 2.0:
		words = "get off to help %s up" % body.display_name
	Notices.ask(self, "interact", words, 7)
	if not _held:
		helping = maxf(helping - delta / HELP * FADES, 0.0)
		return
	var you := Combat.combatant_of(leader)
	if not may or not Input.is_action_pressed("interact") or Input.is_action_pressed("dodge") or you.state != Combatant.State.YIELD:
		_let_go()
		if you.state == Combatant.State.IDLE and Input.is_action_pressed("dodge"):
			you.want_dodge = true
		return
	var to := body.global_position - leader.global_position
	to.y = 0.0
	leader.face_dir = to
	if to.length() > ARM and not leader.swimming:
		you.nudge(to.normalized() * minf((to.length() - ARM) * 6.0, 2.2))
	helping = minf(helping + delta / HELP, 1.0)
	if helping >= 1.0:
		helping = 0.0
		_let_go()
		net.help_up()
