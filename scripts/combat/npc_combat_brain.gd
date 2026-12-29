class_name NpcCombatBrain
extends Node
## Fighting for NPC stand-ins. While peaceful it leaves the body to NpcBrain;
## when it fights it takes over the body's intent (it runs after NpcBrain in
## the tree, so its values win). Later a network peer replaces both.
##
## It fights back when hurt, answers duel challenges, hunts players beyond
## the wall if `aggression` > 0, and loots packs after a kill.
##
## Fighting styles (CombatDepth layer). People from the outpost get theirs
## from their traits (PeopleRoster), rivals roll one:
##   duelist     reads windups and parries on the strike, ripostes, feints
##   brute       heavy blows, leans on your guard until it breaks
##   skirmisher  rolls through attacks, circles to your back for flank hits
##   marksman    bows, crossbows and staves: keeps distance, sidesteps
##   brawler     a bit of everything (the old behaviour)
## Everyone punishes an Exposed foe at once. Beaten adventurers beyond the
## Wall run (low courage) or beg for mercy (Mode.MERCY): the player spares
## them with Y (CombatDepth / PlayerCombatInput) or finishes them.

enum Mode { PEACE, FIGHT, LOOT, FLEE, MERCY }

const STYLES := {
	"duelist": {"parry": 0.7, "dodge": 0.12, "block": 0.15, "heavy": 0.18, "feint": 0.25, "flank": 0.0, "press": 0.2},
	"brute": {"parry": 0.12, "dodge": 0.06, "block": 0.35, "heavy": 0.5, "feint": 0.05, "flank": 0.0, "press": 0.85},
	"skirmisher": {"parry": 0.15, "dodge": 0.55, "block": 0.1, "heavy": 0.12, "feint": 0.1, "flank": 0.8, "press": 0.3},
	"marksman": {"parry": 0.05, "dodge": 0.4, "block": 0.0, "heavy": 0.3, "feint": 0.0, "flank": 0.2, "press": 0.0},
	"brawler": {"parry": 0.25, "dodge": 0.18, "block": 0.37, "heavy": 0.22, "feint": 0.08, "flank": 0.2, "press": 0.4},
}

## 0 = never starts a fight. Rivals beyond the wall use ~0.5.
@export var aggression: float = 0.0
## Chance to accept a plain duel. Reclaim duels are always accepted.
@export var duel_willingness: float = 0.65
@export var notice_range: float = 22.0

## Rivals beyond the Wall fight you one at a time, and let you go.
const WAITS_AT := 7.5          # metres from you, while another one has their turn
const STRUCK_BACK := 4.0       # hit one who waits, and for this long they fight, too
const LETS_GO := 25.0          # you are this far away
const NEXT := 0.6              # braver than this and the next one still comes, once the one before is beaten
const BREATH := 8.0            # and leaves you these seconds first
const DRY := 15.0              # or this many seconds without a blow, and out of reach

var body: CharacterBody3D
var combatant: Combatant
var mode: int = Mode.PEACE
var target: Node3D
var _bag: LootBag
var _attack_cd := 0.0
var _strafe := 1.0
var _strafe_t := 0.0
var _block_t := 0.0
var _read_windup := false
var _draw_t := 0.0
var _scan_t := 0.0
var _decided: Dictionary = {}   # node -> true once we chose whether to attack it
var _dead_t := 0.0
var _looking := false

## Fighting style (STYLES key) and the traits that shape it, 0..1.
var style := ""
var courage := 0.5
var honor := 0.5
var _parry_plan := false
var _riposte_now := false
var _feint_t := 0.0
var _flee_t := 0.0
var _mercy_t := 0.0
var _spared_by: Dictionary = {}   # node -> true: they let us live; we don't fight them again
var _low_barked := false
var _since := 0                # when this fight began, for whose turn it is (msec)
var _dry := 0.0
var _struck := 0.0
var _waited := false           # for their turn
var _breath := 0.0


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	combatant = body.get_node("Combatant")
	Combat.health_of(body).damaged.connect(_on_damaged)
	Combat.events.challenge_offered.connect(_on_challenge)
	Combat.events.duel_started.connect(_on_duel_started)
	Combat.events.duel_ended.connect(_on_duel_ended)
	Combat.events.hit_landed.connect(_on_hit_landed)
	_pick_style.call_deferred()


func _exit_tree() -> void:
	for s in [Combat.events.challenge_offered, Combat.events.duel_started, Combat.events.duel_ended, Combat.events.hit_landed]:
		for c in s.get_connections():
			if c.callable.get_object() == self:
				s.disconnect(c.callable)


## Picks a fighting style from who this is (traits) and what they carry.
func _pick_style() -> void:
	if style != "" or combatant == null:
		return
	var w := combatant.weapon
	if body.has_meta("people_key"):
		var k := String(body.get_meta("people_key"))
		courage = PeopleRoster.trait_of(k, "courage")
		honor = PeopleRoster.trait_of(k, "honor")
		var temper := PeopleRoster.trait_of(k, "temper")
		var greed := PeopleRoster.trait_of(k, "greed")
		var role := str(PeopleRoster.info(k).get("role", ""))
		if w and (w.is_ranged() or w.is_magic()):
			style = "marksman"
		elif role.contains("duel") or (honor > 0.75 and temper < 0.6):
			style = "duelist"
		elif temper > 0.65 and courage > 0.6:
			style = "brute"
		elif greed > 0.65 or honor < 0.35:
			style = "skirmisher"
		else:
			style = "brawler"
	else:
		courage = randf_range(0.15, 0.95)
		honor = randf_range(0.1, 0.9)
		if w and (w.is_ranged() or w.is_magic()):
			style = "marksman"
		elif w and w.weight > 5.0:
			style = ["brute", "brute", "brawler", "duelist"].pick_random()
		elif w and w.kind == "dagger":
			style = ["skirmisher", "skirmisher", "duelist"].pick_random()
		else:
			style = ["duelist", "brute", "skirmisher", "brawler", "brawler"].pick_random()


func _s(key: String) -> float:
	return float(STYLES.get(style if style != "" else "brawler", STYLES.brawler).get(key, 0.0))


func _on_damaged(_amount: float, source: Node, _info: Dictionary) -> void:
	if mode == Mode.MERCY or mode == Mode.FLEE:
		return
	if source is Node3D and source != body and Combat.can_harm(body, source) and mode != Mode.FIGHT:
		_fight(source)


func _on_hit_landed(attacker: Node, target: Node, _amount: float, info: Dictionary) -> void:
	if (attacker == body and target == self.target) or (target == body and attacker == self.target):
		_dry = 0.0
		if target == body:
			_struck = STRUCK_BACK
	# Parried them: strike back before they recover.
	if target == body and info.get("parried", false) and attacker == self.target:
		_riposte_now = true
		_attack_cd = 0.0


func _on_challenge(challenger: Node, t: Node, reclaim: bool) -> void:
	if t != body:
		return
	await get_tree().create_timer(randf_range(0.8, 1.6), false).timeout
	if not is_inside_tree() or not is_instance_valid(challenger):
		return
	var yes := reclaim or (randf() < duel_willingness and mode == Mode.PEACE)
	Combat.answer(challenger, body, yes)


func _on_duel_started(d: Dictionary) -> void:
	if d.a == body or d.b == body:
		_fight(d.b if d.a == body else d.a)


func _on_duel_ended(_w: Node, _l: Node, d: Dictionary) -> void:
	if d.a == body or d.b == body:
		_calm()


func _fight(t: Node3D) -> void:
	if _spared_by.has(t) or mode == Mode.MERCY or Combat.duel_of(body).get("practice", false):
		return
	var was := mode
	target = t
	mode = Mode.FIGHT
	_attack_cd = randf_range(0.3, 0.8)
	_low_barked = false
	_dry = 0.0
	_waited = false
	_breath = 0.0
	if was != Mode.FIGHT:
		_since = Combat.now_msec()
	if was == Mode.PEACE and Combat.is_local_player(t) and not combatant.in_duel():
		CombatDepth.bark(body, "taunt")


func _calm() -> void:
	if mode == Mode.MERCY:
		combatant.kneel(false)
	mode = Mode.PEACE
	_parry_plan = false
	_dodge_plan = false
	_riposte_now = false
	_feint_t = 0.0
	target = null
	combatant.lock_target = null
	combatant.want_block = false
	combatant.hold_attack = false


func _physics_process(delta: float) -> void:
	if combatant.is_dead():
		_dead_t += delta
		body.move_intent = Vector3.ZERO
		# NPC bodies fade away after a while; their pack stays on the ground.
		if _dead_t > 12.0 and not Combat.in_safe_zone(body):
			body.queue_free()
		return
	_dead_t = 0.0
	match mode:
		Mode.PEACE:
			_scan(delta)
		Mode.FIGHT:
			_tick_fight(delta)
		Mode.LOOT:
			_tick_loot()
		Mode.FLEE:
			_tick_flee(delta)
		Mode.MERCY:
			_tick_mercy(delta)


func _scan(delta: float) -> void:
	if aggression <= 0.0:
		return
	_scan_t -= delta
	if _scan_t > 0.0:
		return
	_scan_t = 1.0
	for n in get_tree().get_nodes_in_group("players"):
		if n == body or not (n is Node3D) or Combat.is_dead(n) or _decided.has(n):
			continue
		if (n as Node3D).global_position.distance_to(body.global_position) > notice_range:
			continue
		if not Combat.can_harm(body, n):
			continue
		if not NpcBrain.kept_at((n as Node3D).global_position).is_empty():
			continue      # in the middle of a fight that is theirs alone: later, perhaps
		if _is_rival() and _first_on(n) != null:
			continue      # somebody is at them already: later, perhaps
		_decided[n] = true
		if randf() < aggression:
			_fight(n)
			return


func _is_rival() -> bool:
	return body is Adventurer and (body as Adventurer).level > 0 and body.has_meta("stranger") and not combatant.in_duel()


## The rival who has been fighting `who` the longest, other than this one.
func _first_on(who: Node3D) -> NpcCombatBrain:
	var first: NpcCombatBrain = null
	for n in get_tree().get_nodes_in_group("rivals"):
		var b := n.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if b == null or b == self or b.mode != Mode.FIGHT or b.target != who or b.combatant.is_dead() or not b._is_rival():
			continue
		if n.global_position.distance_to(who.global_position) < LETS_GO and (first == null or b._since < first._since):
			first = b
	return first


## Stands off and watches until it is their turn.
func _wait_turn(dir: Vector3, dist: float, delta: float) -> void:
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = [-1.0, 1.0, 0.0].pick_random()
		_strafe_t = randf_range(1.6, 3.2)
	combatant.want_block = false
	combatant.hold_attack = false
	body.wants_sprint = dist > WAITS_AT + 6.0
	body.move_intent = (dir * clampf((dist - WAITS_AT) * 0.6, -0.8, 1.0) + dir.cross(Vector3.UP) * _strafe * 0.4).limit_length(1.0)


func _range() -> float:
	var w := combatant.weapon
	var extra := 0.0       # from its middle to its nearest part: a wide body, a long neck
	if target:
		var to := target.global_position - body.global_position
		extra = maxf(Vector2(to.x, to.z).length() - Combat.gap_to(target, body.global_position), 0.0)
	if w.is_ranged():
		return 13.0 + extra
	if w.is_magic():
		return 9.0 + extra
	# Melee: stand at reach from the target's body (big monsters are wide).
	return maxf(w.reach * 0.8, combatant.fighting_distance()) + extra - 0.45


func _tick_fight(delta: float) -> void:
	if target == null or not is_instance_valid(target) or target.has_meta(Combat.DOWN):
		_calm()
		return
	if Combat.is_dead(target):
		body.move_intent = Vector3.ZERO
		if not _looking:
			_looking = true
			_find_bag_near(target.global_position)
		return
	if not Combat.can_harm(body, target):
		_calm()
		return
	if _check_breaking_point():
		return
	var to := target.global_position - body.global_position
	to.y = 0.0
	var dist := to.length()
	if dist > 45.0:
		_calm()
		return
	var dir := to / maxf(dist, 0.01)
	combatant.lock_target = target
	combatant.aim_point = Combat.aim_point_of(target)
	if _is_rival() and Combat.faction_of(target) == &"player":
		_struck = maxf(_struck - delta, 0.0)
		var first := _first_on(target)
		if first and _struck <= 0.0 and (first._since < _since or (first._since == _since and first.get_instance_id() < get_instance_id())):
			_dry = 0.0
			_waited = true
			_wait_turn(dir, dist, delta)
			return
		if _waited and _struck <= 0.0:      # the one before is beaten, or has let go
			_waited = false
			if courage < NEXT:
				_calm()
				return
			_breath = BREATH
		if _struck > 0.0:
			_waited = false
			_breath = 0.0
		if _breath > 0.0:
			_breath -= delta
			_wait_turn(dir, dist, delta)
			return
		_dry += delta
		if dist > LETS_GO or (_dry > DRY and dist > _range() + 2.0):
			_calm()
			return
	var want := _range()

	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe = [-1.0, 1.0, 0.0].pick_random()
		_strafe_t = randf_range(1.2, 2.8)
	var side := dir.cross(Vector3.UP) * _strafe
	var move := Vector3.ZERO
	# Skirmishers (and helpers on someone else's fight) work round to the back
	# once in reach: sidestep round the target while still swinging.
	var flank := _s("flank")
	var busy_elsewhere: bool = Combat.combatant_of(target) == null and target.get("target") != body
	if busy_elsewhere:
		flank = maxf(flank, 0.6)
	if flank >= 0.5 and absf(dist - want) <= 0.8 and not combatant.uses_aim() and not CombatDepth.is_behind(body, target):
		var tf := CombatDepth.facing_of(target)
		var around := dir.cross(Vector3.UP)
		if around.dot(tf) > 0.0:
			around = -around   # go round the short way, away from its face
		body.move_intent = (around * 0.75 + dir * (dist - want) * 0.5).limit_length(1.0)
		body.wants_sprint = false
		_defend(dist, delta)
		_attack(dist, want, delta)
		return
	if dist > want + 0.6:
		body.way_goal = target.global_position
		move = dir + side * 0.2
		body.wants_sprint = dist > 9.0
	elif dist < want - (2.5 if combatant.uses_aim() else 0.35):
		move = -dir * 0.8 + side * 0.4
		body.wants_sprint = false
	else:
		move = side * 0.55
		body.wants_sprint = false
	body.move_intent = move.limit_length(1.0)
	if body.is_on_wall() and body.is_on_floor() and dist > want + 1.0:
		body.step_up(body.move_intent.normalized(), 1.4)

	_defend(dist, delta)
	_attack(dist, want, delta)


func _defend(dist: float, delta: float) -> void:
	_block_t -= delta
	combatant.want_block = _block_t > 0.0 and not combatant.uses_aim()
	# People and monsters both telegraph: watch for the windup.
	var winding := Combat.is_winding_up(target)
	var close := dist - Combat.hit_radius_of(target, 0.0) < 4.5
	if winding and not _read_windup and close:
		_read_windup = true
		_parry_plan = false
		var perilous := CombatDepth.is_perilous(target)
		var r := randf()
		var can_guard := not combatant.uses_aim() and not perilous
		if perilous:
			# Can't be blocked: roll, or at least try to.
			if r < 0.45 + _s("dodge") * 0.5:
				_dodge_at_strike()
		elif can_guard and r < _s("parry"):
			_parry_plan = true       # block on the strike, not before
		elif r < _s("parry") + _s("dodge"):
			_dodge_at_strike()
		elif can_guard and r < _s("parry") + _s("dodge") + _s("block"):
			_block_t = randf_range(0.35, 0.8)
	elif not winding:
		_read_windup = false
		_parry_plan = false
	if _parry_plan and CombatDepth.time_to_strike(target) <= 0.1:
		_parry_plan = false
		_block_t = 0.3


var _dodge_plan := false

func _dodge_at_strike() -> void:
	_dodge_plan = true


func _physics_dodge_check() -> void:
	if _dodge_plan and target and CombatDepth.time_to_strike(target) <= 0.12:
		_dodge_plan = false
		combatant.want_dodge = true
	elif _dodge_plan and target and not Combat.is_winding_up(target):
		_dodge_plan = false


func _attack(dist: float, want: float, delta: float) -> void:
	_attack_cd -= delta
	if _feint_t > 0.0:
		_feint_t -= delta
		if _feint_t <= 0.0 and combatant.is_winding_up():
			_block_t = 0.15   # a fresh block press mid-windup = feint
			_attack_cd = randf_range(0.25, 0.45)
	var w := combatant.weapon
	if w.kind == "bow":
		if combatant.state == Combatant.State.DRAW:
			_draw_t -= delta
			combatant.hold_attack = _draw_t > 0.0
			return
		combatant.hold_attack = false
	_physics_dodge_check()
	var exposed := CombatDepth.is_exposed(target)
	if (exposed or _riposte_now) and not combatant.is_busy() and dist <= want + (1.2 if w.is_melee() else 6.0):
		# An opening: take it now, and take it hard.
		_riposte_now = false
		_block_t = 0.0
		_attack_cd = randf_range(0.5, 0.9)
		# Quick weapons cash it in with a heavy; slow ones swing now, before it's gone.
		if w.is_melee() and w.kind != "fists" and w.weight <= 4.5 and combatant.stamina > 20.0:
			combatant.want_heavy = true
		else:
			combatant.want_light = true
		if exposed:
			CombatDepth.bark(body, "riposte")
		return
	if _attack_cd > 0.0 or combatant.is_busy() or _block_t > 0.0:
		return
	if dist > want + (1.0 if w.is_melee() else 6.0):
		return
	if w.kind == "bow":
		combatant.hold_attack = true
		_draw_t = w.bow_draw_time * randf_range(0.7, 1.2)
		_attack_cd = randf_range(0.8, 1.6)
		return
	if w.kind == "crossbow":
		combatant.want_light = combatant.loaded
		_attack_cd = randf_range(0.5, 1.2)
		return
	var tc := Combat.combatant_of(target)
	var guarding := tc != null and tc.state == Combatant.State.BLOCK
	var heavy_p := _s("heavy") + (_s("press") * 0.6 if guarding else 0.0)
	if randf() < heavy_p and combatant.stamina > 40.0:
		combatant.want_heavy = true
		_attack_cd = randf_range(1.0, 1.8)
		# Duelists sometimes sell the heavy and pull it back.
		if tc and randf() < _s("feint") and combatant.stamina > 55.0:
			_feint_t = randf_range(0.12, 0.2)
	else:
		combatant.want_light = true
		# Sometimes follow up into a combo.
		_attack_cd = randf_range(0.15, 0.35) if randf() < 0.5 else randf_range(0.7, 1.5)


func _find_bag_near(at: Vector3) -> void:
	_bag = null
	await get_tree().create_timer(0.3, false).timeout
	_looking = false
	if not is_inside_tree():
		return
	for b in get_tree().get_nodes_in_group("loot_bags"):
		if (b as Node3D).global_position.distance_to(at) < 3.0:
			_bag = b
	if _bag and aggression > 0.0:
		mode = Mode.LOOT
		combatant.lock_target = null
	else:
		_calm()


func _tick_loot() -> void:
	if _bag == null or not is_instance_valid(_bag):
		_calm()
		return
	var to := _bag.global_position - body.global_position
	to.y = 0.0
	if to.length() < LootBag.PICKUP_RANGE * 0.7:
		body.move_intent = Vector3.ZERO
		_bag.take(body)
		_calm()
		return
	body.move_intent = to.normalized()
	body.wants_sprint = false


# --- breaking point: run or beg --------------------------------------------

## Low on health beyond the Wall: the faint-hearted run, the honourable beg.
## Returns true when the fight is over for us.
func _check_breaking_point() -> bool:
	if combatant.in_duel() or Combat.in_safe_zone(body) or target == null:
		return false
	var h := Combat.health_of(body)
	var r := h.ratio() if h else 1.0
	if r < 0.45 and not _low_barked:
		_low_barked = true
		CombatDepth.bark(body, "low")
	if r > 0.25:
		return false
	# Monsters don't take surrenders; only a person can spare you.
	if Combat.faction_of(target) == &"monster":
		if courage < 0.35:
			_start_flee()
			return true
		return false
	if courage < 0.3:
		_start_flee()
		return true
	if courage < 0.75 and honor >= 0.35 and Combat.is_local_player(target):
		_start_mercy()
		return true
	return false


func _start_flee(shout := true) -> void:
	mode = Mode.FLEE
	_flee_t = 7.0
	combatant.lock_target = null
	combatant.want_block = false
	if shout:
		CombatDepth.bark(body, "flee", true)


func _tick_flee(delta: float) -> void:
	_flee_t -= delta
	if target == null or not is_instance_valid(target) or _flee_t <= 0.0:
		aggression = 0.0
		_calm()
		return
	var away := body.global_position - target.global_position
	away.y = 0.0
	body.move_intent = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	body.wants_sprint = true
	if body.is_on_wall() and body.is_on_floor():
		body.step_up(body.move_intent.normalized(), 1.4)
	# Cornered and caught: roll away from the swing.
	if Combat.is_winding_up(target) and away.length() < 3.5 and combatant.stamina > 20.0:
		combatant.want_dodge = true


func _start_mercy() -> void:
	mode = Mode.MERCY
	_mercy_t = CombatDepth.MERCY_SEC
	body.move_intent = Vector3.ZERO
	body.wants_sprint = false
	combatant.want_block = false
	combatant.kneel(true)
	CombatDepth.bark(body, "beg", true)
	Combat.events.notice.emit("%s begs for mercy.  [%s] spare them   or strike them down" % [Combat.display_name_of(body), Controls.key("duel_accept")])


func is_begging() -> bool:
	return mode == Mode.MERCY and not combatant.is_dead()


func _tick_mercy(delta: float) -> void:
	body.move_intent = Vector3.ZERO
	_mercy_t -= delta
	var gone := target == null or not is_instance_valid(target) or Combat.is_dead(target) \
			or target.global_position.distance_to(body.global_position) > 25.0
	if _mercy_t <= 0.0 or gone:
		# Nobody finished it: up and away, no more fighting today.
		combatant.kneel(false)
		if target:
			_spared_by[target] = true
		aggression = 0.0
		_start_flee(false)


## The one who beat us lets us live. We pay what we can and go.
## Returns the ransom: {"items": Array, "gold": int}.
func spare(by: Node3D) -> Dictionary:
	if mode != Mode.MERCY:
		return {}
	var ransom := {"items": [], "gold": 0}
	var p := combatant.pack
	var yours := Combat.holds_yours(body) if Combat.is_local_player(by) else []
	ransom.gold = p.gold if yours else int(ceil(p.gold * 0.5))
	p.gold -= ransom.gold
	if yours:      # all of it, your own things too
		ransom.items = p.items.duplicate()
		p.items.clear()
		body.remove_meta(Combat.HOLDS)
		ransom.yours = yours
	elif p.items.size() > 0:
		ransom.items.append(p.items.pop_at(randi() % p.items.size()))
	_spared_by[by] = true
	combatant.kneel(false)
	CombatDepth.bark(body, "spared", true)
	aggression = 0.0
	_decided[by] = true
	target = by
	_start_flee(false)
	_flee_t = 5.0
	return ransom
