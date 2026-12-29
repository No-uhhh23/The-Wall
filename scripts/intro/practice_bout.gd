class_name PracticeBout
extends Node
## A few passes with wooden swords in the Duel Ring, on Odric's tour (IntroDirector._bout): a blow, a held blow, a
## block, a roll, once each. He says next to nothing, the keys show when they are wanted, nobody can lose. It is over
## when it is done, when you stop answering, walk off, draw your own steel, or press the menu key.
##   await bout.fight()

const L := preload("res://scripts/intro/intro_lines.gd")
const Sword := preload("res://scripts/intro/practice_sword.gd")
const RING := Vector3(-58, 0, -112)
const PATIENCE := 16.0       # seconds he waits for you to do something
const TRIES := 5             # blows he aims at you before he lets it be
const RANK := 6

var hosts: OutpostHosts
## The passes made: "struck", "heavy", "blocked", "rolled".
var made: Array[String] = []
var _me: Adventurer
var _him: Adventurer
var _mine: Combatant
var _his: Combatant
var _d := {}
var _over := false
var _want := 0.0             # how far from you he likes to stand, 0: stays put
var _landed := {}            # what the last blow between you came to
var _guard := false
var _rolled := false


func fight() -> void:
	_me = hosts.player
	_him = hosts.guide
	_mine = Combat.combatant_of(_me)
	_his = Combat.combatant_of(_him)
	if _mine == null or _his == null:
		return
	process_physics_priority = 10      # after GuideBrain has said "stand still"
	var g := hosts.brain_of(_him)
	await g.go_to(RING + Vector3(15.5, hosts.spot("TourDuelRing").y, 0), _me)      # round the seats to the way in
	if not is_inside_tree():
		return
	await g.go_to(RING + Vector3(5.0, hosts.spot("TourDuelRing").y, 0), _me)
	if not is_inside_tree():
		return
	g.face_point(_me.global_position)
	if not await _until(func() -> bool: return _apart() < 5.0, 40.0):
		return
	hosts.set_waypoint(null)
	hosts._busy = true
	Equipment.of(_him).lend(Sword.item())
	Equipment.of(_me).lend(Sword.item())
	_d = Combat.start_duel(_him, _me, false, true)
	Combat.events.hit_landed.connect(_on_hit)
	_mine.state_changed.connect(_on_state)
	_say("begin")
	await _passes()
	if is_inside_tree():
		await _finish()


func _passes() -> void:
	hosts.set_intro_objective("%s   [%s] enough" % [L.BOUT_OBJECTIVE, Controls.key("menu_inventory")])
	_ask("attack", "strike")
	if not await _until(func() -> bool: return _landed.get("by") == _me, PATIENCE):
		return
	await _count("struck")
	_guard = true
	_ask("attack", "hold for a heavy blow")
	if not await _until(func() -> bool: return _landed.get("by") == _me and _landed.heavy, PATIENCE):
		return
	_guard = false
	_his.stagger(0.9, (_him.global_position - _me.global_position).normalized() * 3.0)
	await _count("heavy")
	if not await _swings("block", "block", func() -> bool: return _landed.get("met", false)):
		return
	await _count("blocked")
	if not await _swings("dodge", "roll clear", func() -> bool: return _rolled and not _landed.get("hurt", false)):
		return
	await _count("rolled")


## He comes at you, slowly enough to see it coming, until you have done what the key says.
func _swings(action: String, words: String, done: Callable) -> bool:
	for k in TRIES:
		_want = 2.3
		if not await _until(func() -> bool: return _apart() < 3.0, 8.0):
			return false
		await _wait(0.7 if k == 0 else 1.3)
		if _over:
			return false
		_ask(action, words)
		_landed = {}
		_rolled = false
		_want = 0.0
		var blow: Dictionary = CombatMoves.light_combo("sword")[3].duplicate()
		blow.windup = 0.95
		blow.lunge = 2.2
		_his._begin_move(blow, Combatant.State.ATTACK)
		await _until(func() -> bool: return _his.state != Combatant.State.ATTACK, 3.0)
		await _wait(0.1)
		if _over:
			return false
		if done.call():
			return true
	return false


func _count(what: String) -> void:
	_ask("", "")
	made.append(what)
	_say(what)
	await _wait(1.5)
	_landed = {}


func _finish() -> void:
	_ask("", "")
	if made.size() < 4 and is_instance_valid(_him):
		_say("enough")
	if Combat.events.hit_landed.is_connected(_on_hit):
		Combat.events.hit_landed.disconnect(_on_hit)
	if is_instance_valid(_mine) and _mine.state_changed.is_connected(_on_state):
		_mine.state_changed.disconnect(_on_state)
	await get_tree().create_timer(1.4 if made.size() == 4 else 0.4, false).timeout
	if not is_inside_tree():
		return
	_put_away()
	await get_tree().create_timer(1.6 if made.size() == 4 else 0.6, false).timeout


func _put_away() -> void:
	if _d.is_empty():
		return
	Combat.end_duel(_d, null, null)
	_d = {}
	for a: Adventurer in [_him, _me]:
		if is_instance_valid(a):
			Equipment.of(a).give_back()
	if is_instance_valid(_his):
		_his.want_block = false
	if is_instance_valid(hosts):
		hosts._busy = false


## Also when the whole scene goes (out to the title in the middle of it): then everything waiting stops here.
func _exit_tree() -> void:
	_over = true
	_put_away()
	if Combat.events.hit_landed.is_connected(_on_hit):
		Combat.events.hit_landed.disconnect(_on_hit)
	Notices.ask(self, "", "")


func _physics_process(_delta: float) -> void:
	if _d.is_empty() or not is_instance_valid(_me) or not is_instance_valid(_him):
		return
	if not Combat.duels.has(_d) or not Equipment.of(_me).is_lent():
		_over = true      # walked off, or their own steel is out
		return
	_his.want_block = _guard
	_his.lock_target = _me
	var to := (_me.global_position - _him.global_position) * Vector3(1, 0, 1)
	if _his.state in [Combatant.State.IDLE, Combatant.State.BLOCK]:
		_him.rotation.y = lerp_angle(_him.rotation.y, atan2(-to.x, -to.z), 0.12)
		if _want > 0.0 and to.length() > _want + 0.3:
			_him.move_intent = to.normalized() * 0.55
		elif _want > 0.0 and to.length() < _want - 0.7:
			_him.move_intent = -to.normalized() * 0.4


func _input(event: InputEvent) -> void:
	if not _d.is_empty() and not _over and event.is_action_pressed("menu_inventory"):
		_over = true
		get_viewport().set_input_as_handled()


func _on_hit(attacker: Node, target: Node, amount: float, info: Dictionary) -> void:
	if (attacker == _me and target == _him) or (attacker == _him and target == _me):
		_landed = {"by": attacker, "heavy": info.get("heavy", false), "met": info.get("blocked", false) or info.get("parried", false),
			"hurt": attacker == _him and amount > 0.0 and not info.get("blocked", false)}


func _on_state(s: int) -> void:
	if s == Combatant.State.DODGE:
		_rolled = true


func _apart() -> float:
	return ((_me.global_position - _him.global_position) * Vector3(1, 0, 1)).length()


func _wait(seconds: float) -> void:
	await _until(func() -> bool: return false, seconds)


## False when it took longer than `most` seconds, or the bout is over.
func _until(what: Callable, most: float) -> bool:
	while most > 0.0 and not _over:
		if what.call():
			return true
		await get_tree().physics_frame
		if not is_inside_tree():
			return false
		most -= get_physics_process_delta_time()
	return false


func _ask(action: String, words: String) -> void:
	Notices.ask(self, action, words, RANK)


func _say(what: String) -> void:
	var line: Array = L.BOUT[what]
	People.voice.say_at(line[0], line[1], _him)
	Notices.shout(line[0], line[1], 3.6)      # only the newest counts
