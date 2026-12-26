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
var _told := {}              # power -> fights in which its key was shown
const POWER_FIGHTS := 3      # then whoever doesn't want it is left alone
const POWER_LOOK := 6.0      # seconds in each
var _power_t := 0.0


static func learned(what: StringName) -> bool:
	return Tips.seen(what) or Tips.seen("fight")      # "fight" was one card with all of it, in older journeys


func _ready() -> void:
	if learned(&"do_attack") and not Tips.seen("do_powers"):      # a journey from before this lesson: nothing new to tell
		for id: StringName in PlayerData.ability_slots:
			Tips.mark("do_" + id)
	Tips.mark("do_powers")
	PlayerData.notifier.changed.connect(_on_changed)
	combatant.struck.connect(_on_struck)
	combatant.state_changed.connect(_on_state)
	Combat.events.hit_landed.connect(_on_hit)


func _process(delta: float) -> void:
	_left -= delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if _shown == &"" and _all_done():
		set_process(false)
		return
	var next := _due()
	if next != _shown and _left > 0.0 and not learned(_shown) and not _just_used():
		# What is being read stays a moment, unless something more pressing comes or the danger is over.
		if (next == &"do_attack" or next == &"do_lock" or String(next).begins_with("do_power_")):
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
			or _all_done() or Combat.duel_of(combatant.body).get("practice", false):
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
		_power_t = 0.0
		return &""
	var reach := LOOKS if combatant.uses_aim() else combatant.weapon.reach + 1.6
	if not learned(&"do_attack"):
		return &"do_attack" if gap < reach else &""
	var power := _untried(true)
	if power >= 0 and gap < 9.0:
		var id := StringName(PlayerData.ability_slots[power])
		if _power_t == 0.0:
			_told[id] = _told.get(id, 0) + 1
		_power_t += EVERY
		if _power_t <= POWER_LOOK:
			return StringName("do_power_%d" % power)
		if _told[id] >= POWER_FIGHTS:
			Tips.mark("do_" + id)
	if not learned(&"do_lock") and _fought > 2.0 and combatant.lock_target == null and _in_view(near):
		return &"do_lock"
	return &""


## The power that is asked for has gone off.
func _just_used() -> bool:
	return String(_shown).begins_with("do_power_") and Tips.seen("do_" + String(PlayerData.ability_slots[int(String(_shown).right(1))]))


func _all_done() -> bool:
	return LESSONS.all(learned) and _untried() < 0


## The slot of a power that was never used, or -1. `now`: only one that would go off this moment, beyond the Wall,
## and not while you are badly hurt.
func _untried(now := false) -> int:
	if now and (not SkillRuntime.beyond or combatant.health == null or combatant.health.health < combatant.health.max_health * 0.4):
		return -1
	var caster := combatant.body.get_node_or_null("SkillCaster") as SkillCaster
	for i in PlayerData.ability_slots.size():
		var id := StringName(PlayerData.ability_slots[i])
		if id == &"" or Tips.seen("do_" + id):
			continue
		if now:
			var ab: Dictionary = SkillTreeData.get_node_info(id).get("ability", {})
			var have := combatant.mana if ab.get("res", "mana") == "mana" else combatant.stamina
			if caster == null or ab.is_empty() or caster.cooldown_left(id) > 0.0 or have < caster.cost_of(id):
				continue
		return i
	return -1


func _on_changed(section: String) -> void:
	if section == "skills":
		set_process(true)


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
		&"do_power_0", &"do_power_1", &"do_power_2", &"do_power_3":
			var slot := int(String(what).right(1))
			Notices.ask(self, "skill_%d" % (slot + 1), "use %s" % SkillTreeData.get_node_info(PlayerData.ability_slots[slot]).get("name", "your power"), RANK)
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
