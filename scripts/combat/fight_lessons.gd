class_name FightLessons
extends Node
## Teaches fighting where it happens: one key at a time, by the thing it is good for, and only until you have done
## it once in this journey (kept with the tips, "do_..."). Child of CombatHud; asks five times a second, and not at
## all once everything is learned. Nothing shows in the outpost outside a duel.

const EVERY := 0.2
const STAYS := 1.6           # a windup is short: the words outlive it by this
const LOOKS := 12.0
const RANK := 4              # over "E  Talk to ...", under a duel offered to you

## In the order of what matters most at a moment.
const LESSONS: Array[StringName] = [&"do_guard", &"do_strike", &"do_attack", &"do_lock"]

var combatant: Combatant
var _wait := 0.0
var _shown := &""
var _left := 0.0
var _perilous := false       # what comes can't be blocked
var _fought := 0.0           # seconds of this fight


static func learned(what: StringName) -> bool:
	return Tips.seen(what) or Tips.seen("fight")      # "fight" was one card with all of it, in older journeys


func _ready() -> void:
	combatant.struck.connect(_on_struck)
	combatant.state_changed.connect(_on_state)
	Combat.events.hit_landed.connect(_on_hit)


func _process(delta: float) -> void:
	_left -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if _shown == &"" and LESSONS.all(learned):
		set_process(false)
		return
	var next := _due()
	if next != _shown and _left > 0.0 and not learned(_shown):
		# What is being read stays a moment, unless something more pressing comes or the danger is over.
		if next == &"do_attack" or next == &"do_lock":
			return
		if next == &"" and not combatant.arms_away() and not combatant.is_dead():
			return
	if next != &"":
		_left = STAYS
	if next == _shown:
		return
	_say(next)


func _due() -> StringName:
	if not EssentialsSettings.get_value("tips") or combatant.is_dead() or combatant.arms_away() \
			or LESSONS.all(learned) or Combat.duel_of(combatant.body).get("practice", false):
		_fought = 0.0
		return &""
	if _shown == &"do_lock" and combatant.lock_target != null:
		_learn(&"do_lock")
	var near: Node3D = null
	var gap := LOOKS
	for n: Node in get_tree().get_nodes_in_group("damageable"):
		if n == combatant.body or not n is Node3D or not _means_harm(n) or Combat.is_dead(n):
			continue
		var d := Combat.gap_to(n, combatant.body.global_position)
		if CombatDepth.is_exposed(n) and d < 5.0 and not learned(&"do_strike"):
			return &"do_strike"
		if d < 5.0 and not learned(&"do_guard") and Combat.is_winding_up(n):
			_perilous = CombatDepth.is_perilous(n)
			return &"do_guard"
		if d < gap:
			gap = d
			near = n
	_fought = _fought + EVERY if near != null else 0.0
	if near == null:
		return &""
	var reach := LOOKS if combatant.uses_aim() else combatant.weapon.reach + 1.6
	if not learned(&"do_attack"):
		return &"do_attack" if gap < reach else &""
	if not learned(&"do_lock") and _fought > 2.0 and combatant.lock_target == null and _in_view(near):
		return &"do_lock"
	return &""


## Where the key would find them.
func _in_view(n: Node3D) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and (-cam.global_basis.z).angle_to(n.global_position + Vector3.UP - cam.global_position) < deg_to_rad(45.0)


## After you, or fighting you in a duel: a stranger passing by is no lesson.
func _means_harm(n: Node) -> bool:
	if n is Mob:
		return (n as Mob).target == combatant.body
	if combatant.in_duel():
		return Combat.duel_of(n) == Combat.duel_of(combatant.body)
	var other := Combat.combatant_of(n)
	return other != null and other.lock_target == combatant.body


func _say(what: StringName) -> void:
	_shown = what
	var w := combatant.weapon
	match what:
		&"do_attack":
			Notices.ask(self, "attack", "draw, let go to shoot" if w.kind == "bow" else "shoot" if w.kind == "crossbow" else "strike, or hold for a heavy blow", RANK)
		&"do_guard":
			var shields := not _perilous and (not combatant.uses_aim() or combatant.offhand != null)
			Notices.ask(self, "dodge", "roll clear, or" if shields else "roll clear", RANK, "block" if shields else "", "block" if shields else "")
		&"do_strike":
			Notices.ask(self, "attack", "strike now, they are off balance", RANK)
		&"do_lock":
			Notices.ask(self, "lock_on", "keep your eyes on them", RANK)
		_:
			Notices.ask(self, "", "")


func _learn(what: StringName) -> void:
	if learned(what):
		return
	Tips.mark(what)
	if _shown == what:
		_left = 0.0
		_say(&"")


## A blow struck at somebody who is there to be hit.
func _on_struck(_move: Dictionary) -> void:
	if not combatant.arms_away() and _shown == &"do_attack":
		_learn(&"do_attack")


func _on_state(s: int) -> void:
	if _shown == &"do_guard" and (s == Combatant.State.BLOCK or s == Combatant.State.DODGE):
		_learn(&"do_guard")


func _on_hit(attacker: Node, target: Node, amount: float, info: Dictionary) -> void:
	if attacker == combatant.body and amount > 0.0:
		_learn(&"do_attack")
		if info.get("riposte", false):
			_learn(&"do_strike")
	elif target == combatant.body and (info.get("blocked", false) or info.get("parried", false) or info.get("dodged", false)):
		_learn(&"do_guard")


func _exit_tree() -> void:
	Notices.ask(self, "", "")
	if Combat.events.hit_landed.is_connected(_on_hit):
		Combat.events.hit_landed.disconnect(_on_hit)
