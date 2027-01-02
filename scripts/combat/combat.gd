class_name Combat
extends RefCounted
## The rules of fighting, in one place. Everything that hurts anything goes
## through Combat.deal_damage(), so the outpost peace, duels, blocks, parries
## and dodges apply the same way to players, NPC stand-ins and monsters.
##
## Rules (from the game design):
##  - Inside the outpost (SafeZone) nobody can hurt anybody, unless the two
##    of them accepted a duel. Duels end when the loser yields on 1 HP.
##  - Beyond the wall it is full PvP. Players (and their NPC stand-ins) who
##    die there drop their pack; whoever picks it up keeps it.
##  - If you were killed and looted, find the looter back in the outpost and
##    challenge them (G). Win the duel and your loot comes back; lose and
##    they keep it for good.
##
## Info keys for deal_damage (all optional):
##   type: "slash", "blunt", "pierce", "magic", "fire", "frost", "shadow", "nature"
##   knockback: Vector3, stagger: bool, crit: bool, poise: float,
##   unblockable: bool, projectile: bool, heavy: bool, true_damage: bool
## On return, info may also hold: blocked, parried, dodged, guard_broken,
## refused (rules said no), yielded (duel loser), killed, and from
## CombatDepth: weak, resisted, flank, riposte, focused, perfect_dodge,
## from_afar (set by the attacker: a parry stops it but leaves them standing),
## exposed (this hit broke the target's stance), exposed_attacker (parried).

const DUEL_RADIUS := 9.0
## Duels need both people within this distance when one is offered.
const DUEL_OFFER_RANGE := 14.0
## Hit-stop: frozen real seconds on a hit involving the local player.
const HITSTOP_LIGHT := 0.045
const HITSTOP_HEAVY := 0.085


## Signals for HUDs, quests, sound and other threads to listen to.
class Events:
	extends RefCounted
	signal hit_landed(attacker: Node, target: Node, amount: float, info: Dictionary)
	signal killed(victim: Node, killer: Node)
	signal challenge_offered(challenger: Node, target: Node, reclaim: bool)
	signal challenge_declined(challenger: Node, target: Node)
	signal duel_started(duel: Dictionary)
	signal duel_ended(winner: Node, loser: Node, duel: Dictionary)
	signal loot_dropped(bag: Node)
	signal loot_taken(bag: Node, taker: Node)
	signal grudge_added(grudge: Dictionary)
	signal grudge_settled(grudge: Dictionary, won: bool)
	signal notice(text: String)   # one-line messages for the local player


static var events := Events.new()
## Live duels: {a, b, center: Vector3, reclaim: bool, grudge: Dictionary (PlayerData.grudges), started_msec}
static var duels: Array = []
## Pending offers: {challenger, target, reclaim, msec}
static var offers: Array = []
## Fallback pack (the real one is PlayerData.bag / PlayerData.gold).
## Loot items are {"id", "count", "name", "value"}; ids are ItemCatalog / PlayerData ids.
static var player_pack := {"items": [], "gold": 0}
static var _hitstop_until := 0
static var _flags := {}


## One-shot flags that survive a scene change (e.g. "woke_after_death").
static func set_meta_flag(key: String, value: bool) -> void:
	_flags[key] = value


static func peek_meta_flag(key: String) -> bool:
	return _flags.get(key, false)


static func take_meta_flag(key: String) -> bool:
	var v: bool = _flags.get(key, false)
	_flags.erase(key)
	return v


## Game clock in milliseconds: physics frames, so it matches real time in
## play but stays consistent in fixed-step simulations and tests.
static func now_msec() -> int:
	return int(WorldHold.ticks() * 1000 / maxi(Engine.physics_ticks_per_second, 1))


# --- who is who ------------------------------------------------------------

static func health_of(node: Node) -> Health:
	if node == null or not is_instance_valid(node):
		return null
	if node is Health:
		return node
	return node.get_node_or_null("Health") as Health


static func combatant_of(node: Node) -> Combatant:
	if node == null or not is_instance_valid(node):
		return null
	return node.get_node_or_null("Combatant") as Combatant


static func faction_of(node: Node) -> StringName:
	var h := health_of(node)
	if h:
		return h.faction
	if node and "faction" in node:
		return StringName(node.faction)
	if node and node.is_in_group("players"):
		return &"player"
	return &"neutral"


static func is_dead(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return true
	var h := health_of(node)
	if h:
		return h.dead
	if node.has_method("is_dead"):
		return node.is_dead()
	return false


## How wide something is for hit checks: its `hit_radius` if it has one, a
## monster's collision capsule radius, else a person's 0.45 m.
static func hit_radius_of(node: Node, fallback: float = 0.45) -> float:
	if node == null or not is_instance_valid(node):
		return fallback
	var r_v = node.get("hit_radius")
	if r_v != null:
		return float(r_v)
	if node.has_method("collision_size"):
		return float((node.call("collision_size") as Vector2).x)
	return fallback


## How far a mount's flank or chest stands out past its rider's own body, towards `dir` (flat). 0 on foot.
static func rim(node: Node3D, dir: Vector3) -> float:
	var on: Node3D = node.mount if node is Adventurer else null
	if on == null or dir.length_squared() < 0.0001:
		return 0.0
	return maxf(on.edge(dir.normalized()) - 0.22, 0.0)


## Where somebody stands for anyone at `from`: in the saddle it is the edge of the animal, so that whoever
## fights a rider keeps outside the horse, with the same reach as ever.
static func stand_in(node: Node3D, from: Vector3) -> Vector3:
	var at := node.global_position
	if not node is Adventurer or node.mount == null:
		return at
	var to := Vector3(from.x - at.x, 0, from.z - at.z)
	return at + to.normalized() * minf(rim(node, to), maxf(to.length() - 0.05, 0.0))


## Metres on the ground from `from` to the nearest part of something's body.
static func gap_to(node: Node3D, from: Vector3) -> float:
	if node.has_method("nearest_part"):
		return (node.call("nearest_part", from) as Vector2).x
	var at := stand_in(node, from)
	return Vector2(at.x - from.x, at.z - from.z).length() - hit_radius_of(node)


## Vertical extent of something's body, relative to its origin: (bottom, top).
## Monsters use their collision capsule (flyers are centred on their origin).
static func hit_span_of(node: Node) -> Vector2:
	if node and is_instance_valid(node) and node.has_method("collision_size"):
		var cs: Vector2 = node.call("collision_size")
		if bool(node.get("flying")):
			return Vector2(-cs.y * 0.5, cs.y * 0.5)
		return Vector2(0.0, cs.y)
	return Vector2(0.0, 1.85)


## Where to aim at something: chest height for people, the middle of a
## monster's body (small imps, tall bosses, hovering wisps).
static func aim_point_of(node: Node3D) -> Vector3:
	if node == null or not is_instance_valid(node):
		return Vector3.ZERO
	if node.has_method("aim_point"):
		return node.call("aim_point")
	if node.has_method("collision_size"):
		var sp := hit_span_of(node)
		return node.global_position + Vector3(0, (sp.x + sp.y) * 0.5, 0)
	return node.global_position + Vector3(0, 1.1, 0)


## True while `node` is winding up an attack (people and monsters): what NPCs
## watch to decide when to block or roll.
static func is_winding_up(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	var c := combatant_of(node)
	if c:
		return c.is_winding_up()
	if node.has_method("is_winding_up"):
		return node.call("is_winding_up")
	# Monsters (Mob): in the attack state and the strike hasn't happened yet.
	var st = node.get("state")
	var struck = node.get("_attack_struck")
	return st != null and struck != null and int(st) == 4 and not bool(struck)


static func is_local_player(node: Node) -> bool:
	return node != null and is_instance_valid(node) and node.has_node("PlayerController")


## True while the Accord has failed (main questline, Act II finale): the
## outpost is no longer safe ground for anyone.
static var accord_failing := false


static func in_safe_zone(node: Node) -> bool:
	if accord_failing:
		return false
	return node != null and "in_safe_zone" in node and node.in_safe_zone


## On safe ground, and not in an accepted duel: weapons stay sheathed and do
## nothing. Equipment (what is in the hand) and Combatant (what may be done
## with it) both ask here, so they can't disagree.
static func arms_away(node: Node) -> bool:
	return in_safe_zone(node) and duel_of(node).is_empty()


static func display_name_of(node: Node) -> String:
	if node == null or not is_instance_valid(node):
		return "someone"
	if "display_name" in node:
		return str(node.display_name)
	return node.name


# --- the rules -------------------------------------------------------------

## Somebody the story keeps for the player: only the player, or who crosses with them, may
## lay a hand on this one, and creatures look past them (Mob._valid_target).
const KEPT := &"kept_for_player"
## On a companion who is on their knees: nothing hurts them and nothing hunts them (FriendDown).
const DOWN := &"down"
## The other player's body (Traveller): their blows are seen here, and land in their own game.
const AFAR := &"from_afar"
## Set while a blow of theirs, struck in a duel in their own game, is dealt to you (net_duel.gd).
static var from_their_game := false


static func is_yours(attacker: Node) -> bool:
	return attacker != null and is_instance_valid(attacker) and (is_local_player(attacker) or attacker.get_meta(&"party", "") == "you")

## May `attacker` hurt `target` right now?
static func can_harm(attacker: Node, target: Node) -> bool:
	if target == null or not is_instance_valid(target) or is_dead(target):
		return false
	if attacker == target or (attacker != null and is_instance_valid(attacker) and attacker.has_meta(AFAR)):
		return from_their_game and are_dueling(attacker, target)
	if target.has_meta(AFAR):      # what reaches the other player is settled in their own game
		return are_dueling(attacker, target)
	if target.has_meta(DOWN) or target.has_meta(KEPT) and not is_yours(attacker):
		return false
	if attacker == null or not is_instance_valid(attacker):
		return not in_safe_zone(target)   # falling rocks, traps
	var fa := faction_of(attacker)
	var ft := faction_of(target)
	if fa == &"monster" and ft == &"monster":
		return false
	if are_dueling(attacker, target):
		return true
	# Someone in a duel can't be touched by outsiders, and can't touch them.
	if duel_of(attacker) or duel_of(target):
		return false
	if in_safe_zone(attacker) or in_safe_zone(target) or BeyondTowns.keeps_peace(attacker, target):
		return false
	# Companions crossing together (People: party meta) never hurt each other.
	if attacker.has_meta("party") and target.has_meta("party") and attacker.get_meta("party") == target.get_meta("party"):
		return false
	return true


## The one way to hurt something. Returns the damage actually dealt (0 when
## the rules refused it or it was dodged, parried or fully blocked).
static func deal_damage(attacker: Node, target: Node, amount: float, info: Dictionary = {}) -> float:
	if not can_harm(attacker, target):
		info["refused"] = true
		return 0.0
	var dmg := SkillRuntime.before_damage(attacker, target, amount, info)   # skill trees
	if not from_their_game:      # worked out over there already
		dmg = CombatDepth.modify(attacker, target, dmg, info)   # weak points, flanks, ripostes, focus
	if target.has_meta(AFAR):
		_together(target).duel.blow(dmg / health_of(attacker).max_health, info)
		events.hit_landed.emit(attacker, target, dmg, info)
		_feedback(attacker, target, dmg, info)
		return dmg
	var state_before := CombatDepth.before_take(target)
	var defender := combatant_of(target)
	if defender:
		dmg = defender.defend(dmg, attacker, info)
		if info.get("parried", false):
			# Combatants stagger here; mobs read info["parried"] themselves.
			var att := combatant_of(attacker)
			if att:
				att.stagger(1.0, Vector3.ZERO)
	if dmg <= 0.0:
		CombatDepth.after_hit(attacker, target, 0.0, info, state_before)
		SkillRuntime.after_damage(attacker, target, 0.0, info)
		events.hit_landed.emit(attacker, target, 0.0, info)
		_feedback(attacker, target, 0.0, info)
		return 0.0

	var duel := duel_of(target)
	if duel and are_dueling(attacker, target):
		info["min_health"] = 1.0
		if duel.practice:
			dmg = minf(dmg, 3.0)
			info["min_health"] = health_of(target).max_health * 0.5
	var dealt := 0.0
	var h := health_of(target)
	if h:
		if attacker is Adventurer and attacker.level > 0:      # no single blow of a rival decides it
			info["most"] = h.max_health * RivalSpawner.BLOW_MOST
		dealt = h.take_damage(dmg, attacker, info)
		if duel and are_dueling(attacker, target) and h.health <= 1.0:
			info["yielded"] = true
			end_duel(duel, attacker, target)
		elif h.dead:
			info["killed"] = true
	elif target.has_method("take_damage"):
		var was_dead := is_dead(target)
		target.take_damage(dmg, attacker, info)
		dealt = dmg
		info["killed"] = is_dead(target)
		if info.killed and not was_dead:
			on_monster_death(target, attacker)
	if defender and dealt > 0.0:
		defender.on_hit(dealt, attacker, info)
	if attacker is Mob and dealt > 0.0:
		(attacker as Mob).bit_ms = now_msec()
	CombatDepth.after_hit(attacker, target, dealt, info, state_before)
	SkillRuntime.after_damage(attacker, target, dealt, info)
	events.hit_landed.emit(attacker, target, dealt, info)
	_feedback(attacker, target, dealt, info)
	return dealt


static func _feedback(attacker: Node, target: Node, dealt: float, info: Dictionary) -> void:
	var involves_player := is_local_player(attacker) or is_local_player(target)
	if target is Node3D and target.is_inside_tree():
		CombatFX.on_hit(target as Node3D, attacker, dealt, info)
	if not info.get("dot", false) and target is Node3D:
		var ev := CombatSounds.hit_event(info, dealt)
		var over := CombatSounds.met_event(info, dealt)
		if ev != "":
			if involves_player:
				# Your own blows and arrows (and blows on you) are heard up close
				# at any range: the hit has to land in your ears, not 40 m away.
				CombatSounds.play_2d(ev)
				if over != "":
					CombatSounds.play_2d(over)
				if info.get("killed", false) and is_local_player(attacker):
					CombatSounds.play_2d("kill_confirm")
			else:
				CombatSounds.play(ev, (target as Node3D).global_position + Vector3(0, 1.2, 0))
				if over != "":
					CombatSounds.play(over, info.get("at", (target as Node3D).global_position))
	if involves_player and dealt > 0.0 and not info.get("dot", false):
		var hs: float = info.get("hitstop", HITSTOP_HEAVY if info.get("heavy", false) or info.get("crit", false) else HITSTOP_LIGHT)
		hitstop(hs, (target if target is Node else attacker).get_tree())


## Freezes the game for a few real milliseconds: the E33 impact beat.
static func hitstop(seconds: float, tree: SceneTree) -> void:
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec()
	_hitstop_until = maxi(_hitstop_until, now + int(seconds * 1000.0))
	Engine.time_scale = 0.03
	_restore_time_later(tree)


## Slows the game to `scale` for `seconds` of real time (perfect dodges).
static func slow_time(seconds: float, scale: float, tree: SceneTree) -> void:
	if tree == null or DisplayServer.get_name() == "headless":
		return
	var now := Time.get_ticks_msec()
	if now < _hitstop_until:
		return
	_hitstop_until = now + int(seconds * 1000.0)
	Engine.time_scale = scale
	_restore_time_later(tree)


## Puts time back to normal once the latest hitstop or slow-down is over.
## Timers count frame time, which can run a few ms behind the wall clock, so
## a timer that wakes early re-arms for the rest instead of giving up (that
## used to leave the game stuck in slow motion after overlapping hits).
static func _restore_time_later(tree: SceneTree) -> void:
	var left := maxi(_hitstop_until - Time.get_ticks_msec(), 1)
	tree.create_timer(left / 1000.0, true, false, true).timeout.connect(func() -> void:
		if Time.get_ticks_msec() >= _hitstop_until:
			Engine.time_scale = 1.0
		else:
			_restore_time_later(tree))


# --- duels -----------------------------------------------------------------

static func duel_of(node: Node) -> Dictionary:
	for d in duels:
		if d.a == node or d.b == node:
			return d
	return {}


static func are_dueling(a: Node, b: Node) -> bool:
	for d in duels:
		if (d.a == a and d.b == b) or (d.a == b and d.b == a):
			return true
	return false


## Offer a duel. `reclaim` = the challenger wants their looted pack back.
## Returns "" on success or the reason it could not be offered.
static func challenge(challenger: Node3D, target: Node3D, reclaim: bool = false) -> String:
	if challenger == null or target == null or challenger == target:
		return "Nobody to challenge."
	if faction_of(target) != &"player":
		return "Only adventurers accept duels."
	if is_dead(challenger) or is_dead(target):
		return "Not now."
	if target.has_meta(AFAR):
		var not_now: String = _together(target).duel.why_not()
		if not_now != "":
			return not_now
	for o in offers:      # both want the same thing: then it is agreed
		if o.challenger == target and o.target == challenger and (target.has_meta(AFAR) or challenger.has_meta(AFAR)):
			if target.has_meta(AFAR):      # (they hear it as the yes to theirs)
				offers.erase(o)
				_together(target).duel.answer(true)
				if not RingDuel.begin(target, challenger, false):
					start_duel(target, challenger)
			else:
				answer(target, challenger, true)
			return ""
	if RingDuel.busy() and (RingDuel.holds(challenger) or RingDuel.holds(target)):
		return "One duel at a time."
	if duel_of(challenger) or duel_of(target):
		return "%s is already in a duel." % display_name_of(target if duel_of(target) else challenger)
	if challenger.global_position.distance_to(target.global_position) > DUEL_OFFER_RANGE:
		return "Get closer to challenge %s." % display_name_of(target)
	var no := BeyondTowns.no_duel(challenger, target)
	if no != "":
		return no
	for o in offers:
		if o.challenger == challenger and o.target == target:
			return "You already challenged %s." % display_name_of(target)
	offers.append({"challenger": challenger, "target": target, "reclaim": reclaim, "msec": now_msec()})
	if target.has_meta(AFAR):
		_together(target).duel.ask()
	events.challenge_offered.emit(challenger, target, reclaim)
	return ""


static func _together(of: Node) -> Node:
	return of.get_tree().root.get_node("Together")


static func pending_offer_for(target: Node) -> Dictionary:
	for o in offers:
		if is_instance_valid(o.target) and o.target == target:
			return o
	return {}


## The challenged side answers. Starting the duel returns it.
static func answer(challenger: Node3D, target: Node3D, accept: bool) -> Dictionary:
	var offer := {}
	for o in offers:
		if o.challenger == challenger and o.target == target:
			offer = o
	if offer.is_empty():
		return {}
	offers.erase(offer)
	for o in offers.duplicate():      # and the same question the other way round
		if o.challenger == target and o.target == challenger:
			offers.erase(o)
	if is_instance_valid(challenger) and challenger.has_meta(AFAR):
		_together(challenger).duel.answer(accept)
	if not accept or not is_instance_valid(challenger) or not is_instance_valid(target):
		events.challenge_declined.emit(challenger, target)
		return {}
	if RingDuel.begin(challenger, target, offer.reclaim):
		return {}      # it starts once both stand in the ring
	return start_duel(challenger, target, offer.reclaim)


## `practice`: wooden swords (PracticeBout). Blows land and can be blocked, but nobody can lose, nothing is counted or
## remembered, and nobody is told.
static func start_duel(a: Node3D, b: Node3D, reclaim: bool = false, practice := false) -> Dictionary:
	var d := {
		"a": a, "b": b, "reclaim": reclaim, "grudge": {},
		"center": (a.global_position + b.global_position) * 0.5,
		"started_msec": Time.get_ticks_msec(), "practice": practice,
	}
	if practice:
		duels.append(d)
		for n in [a, b]:
			combatant_of(n).on_duel_started(d)
		return d
	if reclaim and is_local_player(a):
		d.grudge = grudge_against(display_name_of(b))
	duels.append(d)
	if a.get_parent() is Node3D:
		d["ring"] = CombatFX.duel_ring(a.get_parent(), d.center, DUEL_RADIUS)
	if is_local_player(a) or is_local_player(b):
		CombatFX.set_combat_lighting(a.get_tree(), true)
	for n in [a, b]:
		var h := health_of(n)
		if h:
			h.heal(h.max_health)
		Equipment.of(n).call_helm(true)
		var c := combatant_of(n)
		if c:
			c.on_duel_started(d)
	events.duel_started.emit(d)
	return d


## Ends a duel. `winner` may be null (both walked away).
static func end_duel(d: Dictionary, winner: Node, loser: Node) -> void:
	if not duels.has(d):
		return
	duels.erase(d)
	if d.practice:
		for n in [d.a, d.b]:
			if is_instance_valid(n) and combatant_of(n):
				combatant_of(n).on_duel_ended(d, true)
		return
	if d.has("ring") and is_instance_valid(d.ring):
		CombatFX.duel_ring_end(d.ring)
	if is_local_player(d.a) or is_local_player(d.b):
		CombatFX.set_combat_lighting(d.a.get_tree() if is_instance_valid(d.a) else null, false)
	if d.reclaim and not d.grudge.is_empty():
		var won: bool = winner == d.a
		if won:
			PlayerData.already_earned(int(d.grudge.gold))   # your own purse back is not new income
			PlayerData.getting_back = true
			give_loot(d.a, d.grudge.items, int(d.grudge.gold))
			PlayerData.getting_back = false
			if is_instance_valid(d.b) and not holds_yours(d.b).is_empty():      # they had it on them
				take_all_loot(d.b)
				d.b.remove_meta(HOLDS)
		settle_grudge(d.grudge, won)
	if is_local_player(d.a) or is_local_player(d.b):
		var you_won := is_local_player(winner)
		PlayerData.duel_record += Vector2i(1, 0) if you_won else Vector2i(0, 1)
	for n in [d.a, d.b]:
		if is_instance_valid(n):
			Equipment.of(n).call_helm(false)
		var c := combatant_of(n)
		if c and is_instance_valid(c):
			c.on_duel_ended(d, n == winner)
	events.duel_ended.emit(winner, loser, d)


## Broken off with nobody beaten: whoever you fought is gone from this world.
static func call_off(d: Dictionary) -> void:
	if not duels.has(d):
		return
	duels.erase(d)
	if d.has("ring") and is_instance_valid(d.ring):
		CombatFX.duel_ring_end(d.ring)
	CombatFX.set_combat_lighting(Engine.get_main_loop() as SceneTree, false)
	for n in [d.a, d.b]:
		if is_instance_valid(n) and combatant_of(n):
			Equipment.of(n).call_helm(false)
			combatant_of(n).on_duel_ended(d, true)


## Call every frame or so (the Combatant does): forfeits anyone who walks
## out of the ring and expires old offers.
static func tick() -> void:
	var now := now_msec()
	for o in offers.duplicate():
		if now - o.msec > 20000 or not is_instance_valid(o.challenger) or not is_instance_valid(o.target):
			offers.erase(o)
	for d in duels.duplicate():
		if not is_instance_valid(d.a) or not is_instance_valid(d.b):
			duels.erase(d)
			continue
		for pair in [[d.a, d.b], [d.b, d.a]]:
			var n: Node3D = pair[0]
			var flat: Vector3 = n.global_position - d.center
			flat.y = 0.0
			if flat.length() > DUEL_RADIUS * 1.35:
				if not d.practice:
					events.notice.emit("%s left the ring and forfeits." % display_name_of(n))
				end_duel(d, pair[1], n)
				break


# --- loot and grudges ------------------------------------------------------

## What someone carries: {"items": Array, "gold": int}. NPCs keep theirs on
## the Combatant. The local player's real bag and purse are PlayerData's (the
## menus): take_all_loot / give_loot use those. player_pack is only a fallback.
## An "Inventory" child offering take_all_loot() / give_loot(items, gold) wins.
static func pack_of(node: Node) -> Dictionary:
	if is_local_player(node):
		return player_pack
	var c := combatant_of(node)
	return c.pack if c else {"items": [], "gold": 0}


static func take_all_loot(node: Node) -> Dictionary:
	var inv := node.get_node_or_null("Inventory") if node else null
	if inv and inv.has_method("take_all_loot"):
		return inv.take_all_loot()
	if is_local_player(node):
		# The bag and purse from the menus (PlayerData). Worn gear stays on you.
		var out := {"items": [], "gold": PlayerData.gold}
		var kept: Array = []   # quest items (main questline) and arrows never drop
		for e in PlayerData.bag:
			var it := PlayerData.item(e.id)
			if it.get("kind", "") in ["quest", "ammo"]:
				kept.append(e)
				continue
			out.items.append({"id": e.id, "count": e.get("count", 1), "name": it.get("name", str(e.id)), "value": it.get("value", 0)})
		PlayerData.bag.clear()
		PlayerData.bag.append_array(kept)
		PlayerData.gold = 0
		PlayerData.notifier.changed.emit("all")
		return out
	var p := pack_of(node)
	var out := {"items": p.items.duplicate(), "gold": p.gold}
	p.items.clear()
	p.gold = 0
	return out


static func give_loot(node: Node, items: Array, gold: int) -> void:
	var inv := node.get_node_or_null("Inventory") if node else null
	if inv and inv.has_method("give_loot"):
		inv.give_loot(items, gold)
		return
	if is_local_player(node):
		for it in items:
			PlayerData.add_item(StringName(str(it.get("id", "loot"))), int(it.get("count", 1)))
		if gold > 0:
			PlayerData.add_gold(gold)
		return
	var p := pack_of(node)
	p.items.append_array(items)
	p.gold += gold


## Somebody has your things. There is one record of it, in PlayerData.grudges, saved with your bag, so that
## what is theirs and what is yours is never written apart. `more`: "who" (person_of), "how" ("theft").
static func add_grudge(killer_name: String, items: Array, gold: int, more := {}) -> Dictionary:
	var g := {"killer": killer_name, "items": items, "gold": gold, "where": str(_flags.get("region", "beyond the wall"))}
	g.merge(more, true)
	g = PlayerData.add_grudge(g)
	PlayerData.save(true)
	events.grudge_added.emit(g)
	return g


## The open grudge against somebody, or {}.
static func grudge_against(name: String) -> Dictionary:
	for g: Dictionary in PlayerData.grudges:
		if g.killer == name and g.state in PlayerData.UNSETTLED:
			return g
	return {}


## Over, once and for all, and on disk with what came of it.
static func settle_grudge(g: Dictionary, won: bool) -> void:
	if not g.get("state", "") in PlayerData.UNSETTLED:
		return
	g["state"] = "won" if won else "lost"
	g["settled_day"] = WorldTime.day()
	PlayerData.notifier.changed.emit("friends")
	PlayerData.save(true)
	events.grudge_settled.emit(g, won)


## They hold what was taken from you: whoever gets it from them gets that. Killer names of the grudges it is about.
const HOLDS := &"holds_yours"


static func holds_yours(node: Node) -> Array:
	return node.get_meta(HOLDS, []) if node else []


## You have it from their hands, or out of their pack: nothing is left to fight a duel over.
static func got_back(names: Array) -> void:
	for n: String in names:
		settle_grudge(grudge_against(n), true)


## What it takes to know somebody again: {name, class_id, sex, kit, shield, wears}, as RivalSpawner builds people from.
static func person_of(node: Node) -> Dictionary:
	if node.has_meta("who"):
		return (node.get_meta("who") as Dictionary).duplicate(true)
	var c := combatant_of(node)
	return {"name": display_name_of(node), "class_id": str(node.get("class_id")), "sex": str(node.get("sex")),
			"kit": c.weapon.kind if c and c.weapon else "sword", "shield": false, "wears": [],
			"look": node.get("face") if int(node.get("face") if node.get("face") != null else -1) >= 0 else absi(String(node.name).hash())}


## Death of something with a Combatant (players, NPC stand-ins).
static func on_death(victim: Node3D, killer: Node) -> void:
	events.killed.emit(victim, killer)
	if faction_of(victim) != &"player":
		return
	var fall: FallDamage = victim.get("fall")
	if fall and fall.keeps_pack():
		return
	var loot := take_all_loot(victim)
	if loot.items.is_empty() and loot.gold <= 0 and not is_local_player(victim):
		return
	var bag := LootBag.new()
	bag.items = loot.items
	bag.gold = loot.gold
	bag.owner_name = display_name_of(victim)
	bag.holds_yours = holds_yours(victim).duplicate()
	bag.dropped_by_local_player = is_local_player(victim)
	bag.killer_name = display_name_of(killer) if killer else ""
	bag.core_height = 0.75   # rises out of the fallen body
	if bag.dropped_by_local_player:
		bag.appear_delay = 1.0
	victim.get_parent().add_child(bag)
	var at := _ground_below(victim)
	if victim.get("swimming") == true and victim.get("look") is Node3D:      # floats beside the body, not through it
		at = victim.global_position + (victim.look as Node3D).global_basis.x.normalized() * 1.0
	bag.lay(at)
	bag.follow(victim)
	# Your own pack beyond the Wall stays where you fell (saved, on the map)
	# until you or someone else takes it (scripts/combat/fallen_pack.gd).
	var scene := victim.get_tree().current_scene if victim.is_inside_tree() else null
	if bag.dropped_by_local_player and scene and scene.has_method("spawn_position"):
		FallenPack.remember(bag)
	events.loot_dropped.emit(bag)


## A monster (anything with take_damage and no Health node) died to `killer`.
## Announces the kill and drops its loot table (and gold, if it had any) as a pack on the
## ground, which anyone can pick up with E. The local player earns XP.
static func on_monster_death(mob: Node, killer: Node) -> void:
	if mob == null or not is_instance_valid(mob) or mob.has_meta("loot_dropped"):
		return
	mob.set_meta("loot_dropped", true)
	events.killed.emit(mob, killer)
	var boss := bool(mob.get("is_boss"))
	var max_hp := float(mob.get("max_health")) if mob.get("max_health") != null else 50.0
	EconomyBalance.mark_first_kill(mob)   # before XP records the kill: first boss kills drop relics more often
	# XP (bosses' first kills double; beyond the Wall it's carried home).
	SkillRuntime.on_monster_kill(mob, killer, boss, max_hp)
	var items: Array = []
	var find := &""
	if mob.has_method("roll_loot"):
		var had: Array = mob.call("roll_loot")
		if mob is Mob and is_yours(killer) and SkillRuntime.beyond:
			var gear := GearFinds.on_kill(mob, (mob as Mob)._rng)
			if gear != &"":
				had.append({"id": gear, "count": 1})
				if GearFinds.gift:
					find = gear
		for e in had:
			var id := StringName(str(e.get("id", "")))
			if id == &"":
				continue
			var it := PlayerData.item(id)
			var value := int(it.get("value", 0))
			if value <= 0:
				value = MONSTER_LOOT_VALUE_BOSS if boss else MONSTER_LOOT_VALUE
			items.append({"id": id, "count": int(e.get("count", 1)), "name": it.get("name", String(id).capitalize()), "value": value})
	var gold := EconomyBalance.kill_gold(mob)
	if mob is Mob:
		gold += (mob as Mob).holds_gold
	if mob is Mob and (mob as Mob).brain and (mob as Mob).brain.has_method("gold"):      # a thief's purse; a habit (MobHabits) has none
		gold += int((mob as Mob).brain.gold((mob as Mob)._rng))
	if items.is_empty() and gold <= 0:
		return
	var parent := (mob as Node).get_parent()
	if parent == null or not (mob is Node3D):
		return
	var bag := LootBag.new()
	bag.items = items
	bag.gold = gold
	bag.owner_name = display_name_of(mob)
	bag.killer_name = display_name_of(killer) if killer else ""
	bag.find = find
	bag.core_height = 1.6 if boss else 0.85   # the light rises out of the body
	parent.add_child(bag)
	bag.lay(_ground_below(mob as Node3D))
	bag.follow(mob as Node3D)
	events.loot_dropped.emit(bag)


## Sell value for monster parts the item lists don't know yet.
const MONSTER_LOOT_VALUE := 8
const MONSTER_LOOT_VALUE_BOSS := 60


static func _ground_below(n: Node3D) -> Vector3:
	var p := n.global_position
	if not n.is_inside_tree():
		return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.0, 0), p - Vector3(0, 80, 0))
	if n is CollisionObject3D:
		q.exclude = [(n as CollisionObject3D).get_rid()]
	q.collision_mask = 1
	var hit := n.get_world_3d().direct_space_state.intersect_ray(q)
	return (hit.position + Vector3(0, 0.05, 0)) if hit else p


## Something worth carrying, for NPC packs. Uses the item catalogue
## (ItemCatalog.random_loot()) once the armour and weapons thread has one.
static func random_loot(level := 0) -> Dictionary:
	# Mostly trade goods, sometimes a piece of gear from the armoury.
	if randf() < 0.35 and ItemCatalog.all_ids().size() > 0:
		var tier := EconomyBalance.gear_tier_for_level(level)
		var gid := ItemCatalog.random_drop(randi_range(1, 3) if level < 1 else randi_range(maxi(tier - 1, 1), tier))
		var gi := ItemCatalog.get_item(gid) if gid != "" else {}
		if gid != "" and (level < 1 or randf() < EconomyBalance.rival_gear_chance(level, int(gi.get("value", 0)))):
			return {"id": gid, "count": 1, "name": gi.get("name", gid), "value": gi.get("value", 0)}
	var loot_ids: Array = []
	for id in PlayerData.SAMPLE_ITEMS:
		if PlayerData.SAMPLE_ITEMS[id].get("kind", "") == "loot":
			loot_ids.append(id)
	if loot_ids.is_empty():
		return {"id": "relic_shard", "count": 1, "name": "Relic shard", "value": 30}
	var lid: StringName = loot_ids.pick_random()
	var li := PlayerData.item(lid)
	return {"id": lid, "count": randi_range(1, 3), "name": li.get("name", str(lid)), "value": li.get("value", 0)}
