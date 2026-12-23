class_name CompanionBrain
extends Node
## A regular crossing the Wall with you. Follows you, steps in against
## whatever is attacking you (monsters, or adventurers who went for you),
## and calls out. The fighting itself is NpcCombatBrain's; this only picks
## who to fight and walks the body when there is nothing to fight.

var key := ""
var leader: Node3D
var slot := 0                   # 0 = left shoulder, 1 = right
var enabled := true
var body: CharacterBody3D
var combat: NpcCombatBrain
var _scan_t := 0.0
var _out_of_reach: Node3D       # a foe there was no way to, left alone for a while
var _leave_t := 0.0


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	combat = body.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
	process_physics_priority = 5   # after NpcCombatBrain has had its say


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


## Whatever is closest to hurting the leader.
func _find_threat() -> void:
	if combat == null or combat.mode != NpcCombatBrain.Mode.PEACE:
		return
	var lp := leader.global_position
	# Fight what the leader fights (their lock-on), then what's Exposed
	# (CombatDepth riposte openings), then whatever is closest.
	var lc := Combat.combatant_of(leader)
	if lc and is_instance_valid(lc.lock_target) and not Combat.is_dead(lc.lock_target) \
			and Combat.can_harm(body, lc.lock_target) and lc.lock_target.global_position.distance_to(lp) < 24.0:
		combat._fight(lc.lock_target)
		return
	for m in get_tree().get_nodes_in_group("damageable"):
		if m is Node3D and CombatDepth.is_exposed(m) and Combat.can_harm(body, m) \
				and (m as Node3D).global_position.distance_to(lp) < 16.0:
			combat._fight(m)
			return
	var best: Node3D = null
	var best_d := 16.0
	for m in get_tree().get_nodes_in_group("mobs"):
		if not (m is Node3D) or m == _out_of_reach or Combat.is_dead(m) or not Combat.can_harm(body, m):
			continue
		var d := (m as Node3D).global_position.distance_to(lp)
		if d < best_d:
			best_d = d
			best = m
	for n in get_tree().get_nodes_in_group("players"):
		if n == leader or n == body or not (n is Node3D) or Combat.is_dead(n):
			continue
		var cb := n.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if cb and cb.target == leader and cb.mode == NpcCombatBrain.Mode.FIGHT and Combat.can_harm(body, n):
			var d := (n as Node3D).global_position.distance_to(lp)
			if d < 30.0:
				best = n
				break
	if best:
		combat._fight(best)
