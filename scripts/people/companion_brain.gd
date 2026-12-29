class_name CompanionBrain
extends Node
## A regular crossing the Wall with you. Follows you, and steps in against
## whatever hunts you or your party, or whatever you have hurt: never first,
## so that you can walk past a creature that minds its own business. The
## fighting itself is NpcCombatBrain's; this only picks who to fight and
## walks the body when there is nothing to fight.

const REACH := 24.0             # m from the one we guard
const GRUDGE := 10000           # msec that a blow of theirs makes a creature our business
const BLOWS := [Combatant.State.ATTACK, Combatant.State.CAST, Combatant.State.DRAW]

var key := ""
var leader: Node3D
var slot := 0                   # 0 = left shoulder, 1 = right
var enabled := true
var body: CharacterBody3D
var combat: NpcCombatBrain
var _scan_t := 0.0
var _out_of_reach: Node3D       # a foe there was no way to, left alone for a while
var _leave_t := 0.0
var _hurt := {}                 # instance id -> msec at which the leader last hurt it
var _wary: Mob                  # has noticed one of us, and may yet attack
var _facing := false
var _wish: Node3D               # fight this one instead
var _let_go := false


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	combat = body.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
	process_physics_priority = 5   # after NpcCombatBrain has had its say
	Combat.events.hit_landed.connect(_on_hit_landed)


func _on_hit_landed(attacker: Node, target: Node, amount: float, _info: Dictionary) -> void:
	if attacker == leader and amount > 0.0 and target is Mob:
		_hurt[target.get_instance_id()] = Combat.now_msec()


func _physics_process(delta: float) -> void:
	if not enabled or leader == null or not is_instance_valid(leader) or Combat.is_dead(body):
		return
	_leave_t -= delta
	if _leave_t <= 0.0:
		_out_of_reach = null
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.4
		_find_threat()
	if combat and combat.mode == NpcCombatBrain.Mode.FIGHT:
		_change_over()
	if combat and combat.mode != NpcCombatBrain.Mode.PEACE:
		# Don't chase a fight too far from the one we're guarding.
		if body.global_position.distance_to(leader.global_position) > 32.0:
			combat._calm()
		elif body.ways != null and body.ways.is_hopeless():      # behind a wall, on a floor nobody gets to
			_out_of_reach = combat.target
			_leave_t = 20.0
			combat._calm()
			body.ways.forget()
		return
	_follow()
	if is_instance_valid(_wary):      # weapon in hand, eyes on it, and wait what it does
		body.face_dir = _wary.global_position - body.global_position
		_facing = true


func _follow() -> void:
	var lp := leader.global_position
	var back := leader.global_basis.z
	back.y = 0.0
	back = back.normalized() if back.length() > 0.1 else Vector3.BACK
	var side := back.cross(Vector3.UP) * (1.0 if slot == 0 else -1.0)
	var want := lp + back * 2.6 + side * 1.8
	var to := want - body.global_position
	to.y = 0.0
	var d := to.length()
	var lost: bool = body.ways != null and body.ways.is_hopeless()
	if (d > 70.0 or lost) and _catch_up(lp, back, d > 110.0):
		return
	if absf(lp.y - body.global_position.y) > 2.5 and Vector2(to.x, to.z).length() < 6.0:      # over or under them: a way up or down, not to and fro
		var over := Vector3(lp.x - body.global_position.x, 0, lp.z - body.global_position.z)
		body.move_intent = (over / over.length() if over.length() > 0.05 else back) * 0.5
		body.wants_sprint = false
		body.way_goal = lp
		return
	if d < 1.2:
		body.move_intent = Vector3.ZERO
		body.wants_sprint = false
		return
	body.move_intent = (to / d) * clampf(d / 3.0, 0.35, 1.0)
	body.wants_sprint = d > 7.0
	body.way_goal = lp
	if body.is_finding_way():
		return
	if body.is_on_wall() and body.is_on_floor():
		body.step_up(to / d, 1.4)


## Over some brink: back behind the leader, seen or not.
func bring_back() -> void:
	var back := leader.global_basis.z
	back.y = 0.0
	_catch_up(leader.global_position, back.normalized() if back.length() > 0.1 else Vector3.BACK, true)


## Lost: puts them somewhere behind the leader (a real player would run; we spare everyone
## the wait). Not under your eyes, unless they are hopelessly far.
func _catch_up(lp: Vector3, back: Vector3, whatever: bool) -> bool:
	if not whatever and Adventurer.in_view(body, body.global_position):
		return false
	for behind: float in [8.0, 14.0, 4.0, 2.0]:
		var spot: Vector3 = lp + back * behind
		if whatever or not Adventurer.in_view(body, spot):
			spot = body._free_ground(spot)
			if spot.is_finite() and (whatever or spot.y > lp.y - 2.5) and (whatever or body.ways == null or body.ways.is_joined(spot, lp)):
				body.global_position = spot
				body.velocity = Vector3.ZERO
				if body.ways:
					body.ways.forget()
				return true
	return false


func _is_party(n: Variant) -> bool:
	return is_instance_valid(n) and (n == leader or n == body or n.get_meta(&"party", "") == "you")


## Hunting one of us, or hurt by the leader a moment ago.
func _is_threat(m: Node) -> bool:
	if not m is Mob or m == _out_of_reach or not m.is_in_group("damageable") or Combat.is_dead(m) or not Combat.can_harm(body, m) \
			or (m as Mob).global_position.distance_to(leader.global_position) > REACH:
		return false
	return m.state in [Mob.State.CHASE, Mob.State.ATTACK, Mob.State.STAGGER] and _is_party(m.target) \
			or Combat.now_msec() - int(_hurt.get(m.get_instance_id(), -GRUDGE)) < GRUDGE


## The change of mind waits for the first moment between two blows.
func _change_over() -> void:
	if not _wish and not _let_go or combat.combatant.state in BLOWS:
		return
	if is_instance_valid(_wish) and not Combat.is_dead(_wish):
		combat._fight(_wish)
	elif _let_go:
		combat._calm()
	_wish = null
	_let_go = false


func _find_threat() -> void:
	_wish = null
	_let_go = false
	if _facing:
		body.face_dir = Vector3.ZERO
		_facing = false
	_wary = null
	if combat == null or not combat.mode in [NpcCombatBrain.Mode.PEACE, NpcCombatBrain.Mode.FIGHT]:
		return
	# Of those who are our business: what the leader fights (their lock-on), then what's Exposed
	# (CombatDepth riposte openings), then whatever is closest to them.
	var lc := Combat.combatant_of(leader)
	var lock: Node3D = lc.lock_target if lc and is_instance_valid(lc.lock_target) and _is_threat(lc.lock_target) else null
	if combat.mode == NpcCombatBrain.Mode.FIGHT:
		if is_instance_valid(combat.target) and combat.target is Mob and not Combat.is_dead(combat.target):
			_wish = lock if lock != combat.target else null
			_let_go = not lock and not _is_threat(combat.target)      # it has let go of us: so do we
		return
	if lock:
		combat._fight(lock)
		return
	var best: Node3D = null
	var best_d := INF
	for m: Node in get_tree().get_nodes_in_group("mobs"):
		if _is_threat(m):
			var d := (m as Node3D).global_position.distance_to(leader.global_position) - (1000.0 if CombatDepth.is_exposed(m) else 0.0)
			if d < best_d:
				best_d = d
				best = m
		elif m is Mob and m.state == Mob.State.ALERT and _is_party(m.target) and m.global_position.distance_to(leader.global_position) < REACH:
			_wary = m
	for n in get_tree().get_nodes_in_group("players"):
		if n == leader or n == body or not (n is Node3D) or Combat.is_dead(n):
			continue
		var cb := n.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if cb and cb.target == leader and cb.mode == NpcCombatBrain.Mode.FIGHT and Combat.can_harm(body, n) \
				and (n as Node3D).global_position.distance_to(leader.global_position) < 30.0:
			best = n
			break
	if best:
		_wary = null
		combat._fight(best)
