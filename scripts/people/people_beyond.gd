class_name PeopleBeyond
extends Node
## The regulars beyond the Wall:
##   * Your party (People.party) crosses with you and fights at your side.
##   * If one of them falls, you can help them up (FriendDown).
##   * If you fall, one of them deals with your pack: a loyal friend carries
##     it home for you; a greedy one with shallow loyalty takes it and runs
##     (you get a grudge: duel them in the outpost to win it back).
##   * A companion who stops liking you mid-raid leaves, or turns on you.
##   * Foes may follow you through the Wall to settle things where there is
##     no law.
##   * Sworn friends who stayed home may come running when you're in trouble.
## People (autoload) adds this to the beyond scene.

const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const ADVENTURER := "res://scenes/characters/adventurer.tscn"

var people: Node
var beyond: Node
var player: Node3D
var hud: PeopleHud
var companions: Dictionary = {}   # key -> Adventurer
var _start_value := 0
var _ambush_t := -1.0
var _ambush_key := ""
var _cavalry_used := false
var _pack_handled := false
var _hurt_cd := 0.0
var _bark_cd := 0.0
var _cry_cd := 0.0
var _guests: Array = []          # sworn friends who came running (not in the party)
var _helped := {}                # key -> true: you helped them up on this trip
var _went := {}                  # key -> true: had enough and went home
var _marks: FriendMarks


func _ready() -> void:
	beyond = get_parent()
	hud = PeopleHud.new()
	hud.name = "PeopleHud"
	add_child(hud)
	while "ready_to_play" in beyond and not beyond.ready_to_play:
		await get_tree().process_frame
		if not is_inside_tree():
			return
	player = beyond.get("player")
	if player == null:
		return
	player.set_meta("party", "you")
	_start_value = _carried_value()
	_spawn_party()
	_plan_ambush()
	people.party_changed.connect(_on_party_changed)
	Combat.events.killed.connect(_on_killed)


func _exit_tree() -> void:
	if people == null:
		return
	if people.party_changed.is_connected(_on_party_changed):
		people.party_changed.disconnect(_on_party_changed)
	if Combat.events.killed.is_connected(_on_killed):
		Combat.events.killed.disconnect(_on_killed)
	if is_instance_valid(_marks):
		_marks.queue_free()
	# What PeopleOutpost needs for the share-the-haul talk.
	var home: Array = []
	var left: Array = []
	for k in companions:
		var c = companions[k]
		if is_instance_valid(c) and not Combat.is_dead(c) and people.in_party(k):
			if not _is_down(c):
				home.append(k)
			elif FriendDown.of(c).is_done():
				_went[k] = true
			elif is_instance_valid(player) and not Combat.is_dead(player) and not _pack_handled:
				left.append(k)      # on their knees out there, and you went home
	if player and is_instance_valid(player):
		people._last_raid = {"home": home, "gained": maxi(_carried_value() - _start_value, 0) if not Combat.is_dead(player) else 0,
				"left": left, "went": _went.keys(), "helped": _helped.keys()}
	people.save_now()


func _carried_value() -> int:
	var v := PlayerData.gold
	for e in PlayerData.bag:
		var it := PlayerData.item(e.id)
		if it.get("kind", "") in ["loot", "map", "relic", "material"]:
			v += int(it.get("value", 0)) * int(e.get("count", 1))
	return v


# ------------------------------------------------------------------ spawning

func _spawn_party() -> void:
	var i := 0
	for key in people.party.duplicate():
		var a := _spawn(key, player.global_position + player.global_basis.z * 3.0 + player.global_basis.x * (2.0 if i == 0 else -2.0))
		if a == null:
			continue
		a.set_meta("party", "you")
		var cb := CompanionBrain.new()
		cb.name = "CompanionBrain"
		cb.key = key
		cb.leader = player
		cb.slot = i
		a.add_child(cb)
		_stands_again(a, key)
		companions[key] = a
		i += 1
	if not companions.is_empty():
		var first: String = companions.keys()[0]
		shout(first, PeopleLines.RAID.start.pick_random())


func _spawn(key: String, near: Vector3) -> Adventurer:
	var info := PeopleRoster.info(key)
	var a: Adventurer = load(ADVENTURER).instantiate()
	a.name = "Regular_" + key
	a.display_name = info.name
	a.class_id = info.cls
	a.sex = info.sex
	a.add_to_group("npcs")
	a.add_to_group("people_regulars")
	a.set_meta("people_key", key)
	beyond.add_child(a)
	a.global_position = _ground(near) + Vector3(0, 0.6, 0)
	var by := EconomyBalance.regular_strength(int(info.get("level", 5)))
	var c := Combat.combatant_of(a)
	if c:
		var hand := WeaponData.make(info.get("kit", "sword"))
		hand.damage *= by.y
		c.equip(hand)
		if info.get("shield", false):
			c.equip(WeaponData.make("shield"))
		c.pack.gold = randi_range(5, 25)
	Wardrobe.regular(a, key)
	var h := Combat.health_of(a)
	if h:
		# Veterans are sturdier: level shows a little in their health.
		h.max_health = 90.0 + by.x
		h.health = h.max_health
	return a


## This one goes down on their knees, not dead.
func _stands_again(a: Adventurer, key: String) -> void:
	var fd := FriendDown.new()
	fd.name = "FriendDown"
	fd.key = key
	fd.leader = player
	fd.host = self
	a.add_child(fd)
	fd.got_up.connect(func(by_you: bool) -> void:
		if by_you:
			_helped[key] = true)
	if _marks == null:
		var input := player.get_node_or_null("PlayerCombatInput") as PlayerCombatInput
		if input and input.hud:
			_marks = FriendMarks.new()
			_marks.host = self
			input.hud.friends = _marks
			input.hud.add_child(_marks)


static func _is_down(who: Variant) -> bool:
	var fd := FriendDown.of(who)
	return fd != null and fd.down


## Badly hurt, and says so.
func hurt(key: String) -> void:
	if _cry_cd <= 0.0:
		_cry_cd = 14.0
		_bark_cd = maxf(_bark_cd, 3.0)
		shout(key, PeopleLines.RAID.hurt.pick_random())


## Down twice: up, a word, and off home. They stay your companion for the next trip.
func goes_home(key: String) -> void:
	var c = companions.get(key)
	_went[key] = true
	FriendDown.of(c).rise(FriendDown.ALONE)
	shout(key, PeopleLines.RAID.goes_home.pick_random())
	hud.notice("%s goes home to the outpost." % PeopleRoster.short(key), 5.0)
	Combat.health_of(c).invulnerable = true      # out of it now
	_send_away(key)


func _ground(p: Vector3) -> Vector3:
	var space := beyond.get_viewport().world_3d.direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 200, 0), p - Vector3(0, 300, 0))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.position if hit else p


# ------------------------------------------------------------------ the raid

func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_hurt_cd = maxf(_hurt_cd - delta, 0.0)
	_bark_cd = maxf(_bark_cd - delta, 0.0)
	_cry_cd = maxf(_cry_cd - delta, 0.0)
	if _ambush_t > 0.0:
		_ambush_t -= delta
		if _ambush_t <= 0.0:
			_ambush()
	if Combat.is_dead(player):
		if not _pack_handled:
			_pack_handled = true
			_handle_fallen_pack.call_deferred()
		return
	var h := Combat.health_of(player)
	if h and h.health < h.max_health * 0.35 and _hurt_cd <= 0.0:
		_hurt_cd = 14.0
		var near := _nearest_companion()
		if near != "":
			shout(near, PeopleLines.RAID.you_hurt.pick_random())
		elif not _cavalry_used:
			_cavalry()


func _nearest_companion() -> String:
	var best := ""
	var bd := 40.0
	for k in companions:
		var c = companions[k]   # untyped: a fallen companion may be freed already
		if is_instance_valid(c) and not Combat.is_dead(c) and not _is_down(c):
			var d: float = c.global_position.distance_to(player.global_position)
			if d < bd:
				bd = d
				best = k
	return best


func _on_killed(victim: Node, killer: Node) -> void:
	if killer == null or not is_instance_valid(killer) or not killer.has_meta("people_key"):
		return
	var k := String(killer.get_meta("people_key"))
	if companions.has(k) and _bark_cd <= 0.0 and Combat.faction_of(victim) == &"monster":
		_bark_cd = 6.0
		shout(k, PeopleLines.RAID.kill.pick_random())
	if victim == player and k == _ambush_key:
		people.change(k, 6.0, "", false)   # satisfied, for now


func shout(key: String, line: String) -> void:
	var a = companions.get(key)
	if a == null:
		a = beyond.get_node_or_null("Regular_" + key) as Node3D
	if a == null or not is_instance_valid(a):
		return
	line = line.format({"you": "friend"})
	PeopleHud.bubble(a, line)
	people.voice.say_at(PeopleRoster.display(key), line, a, player)


# ------------------------------------------------------------------ your pack

## You fell. The nearest companion decides what happens to your pack.
func _handle_fallen_pack() -> void:
	await get_tree().create_timer(0.6, false).timeout
	if not is_inside_tree():
		return
	var bag: LootBag = null
	for b in get_tree().get_nodes_in_group("loot_bags"):
		if b is LootBag and (b as LootBag).dropped_by_local_player:
			bag = b
	if bag == null or (bag.items.is_empty() and bag.gold <= 0):
		return
	var key := _nearest_companion()
	if key == "":
		return
	var c = companions[key]
	if randf() < people.betrayal_chance(key):
		# A pack's a pack.
		c.global_position = bag.global_position + Vector3(0.8, 0.4, 0)
		shout(key, PeopleLines.RAID.pack_stolen)
		bag.take(c)
		people.leave_party(key)
		people.change(key, -(people.affinity(key) + 45.0), "betrayed", false)
		hud.notice("%s took your pack while you lay there. Duel them in the outpost (%s) to win it back." % [PeopleRoster.short(key), Controls.key("duel_challenge")], 7.0)
		_send_away(key)
		return
	# Loyal: carries it home for you.
	people.held_packs[key] = {"items": bag.items.duplicate(), "gold": bag.gold}
	bag.items = []
	bag.gold = 0
	bag.queue_free()
	people.change(key, 3.0, "saved", false)
	shout(key, PeopleLines.RAID.pack_safe)
	hud.notice("%s picked up your pack and will hand it back at the outpost." % PeopleRoster.short(key), 6.0)
	people.save_now()


func _send_away(key: String) -> void:
	var c = companions.get(key)
	companions.erase(key)
	if c == null or not is_instance_valid(c):
		return
	c.remove_meta("party")
	var cb := c.get_node_or_null("CompanionBrain") as CompanionBrain
	if cb:
		cb.enabled = false
	# Walk off and vanish.
	var away: Vector3 = (c.global_position - player.global_position)
	away.y = 0.0
	away = away.normalized() if away.length() > 0.1 else Vector3.FORWARD
	_walk_off(c as Adventurer, away)


func _walk_off(c: Adventurer, dir: Vector3) -> void:
	for i in 20:
		await get_tree().create_timer(0.4, false).timeout
		if not is_instance_valid(c) or not is_inside_tree():
			return
		var fight := c.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
		if fight and fight.mode != NpcCombatBrain.Mode.PEACE:
			continue
		c.move_intent = dir
		c.wants_sprint = true
	if is_instance_valid(c):
		c.queue_free()


## Someone left the party mid-raid (they stopped liking you).
func _on_party_changed() -> void:
	for k in companions.keys():
		if people.in_party(k) or _guests.has(k):
			continue
		var c = companions[k]
		if not is_instance_valid(c):
			companions.erase(k)
			continue
		if _is_down(c):
			FriendDown.of(c).rise(FriendDown.ALONE)
		if people.affinity(k) < -10 and PeopleRoster.trait_of(k, "temper") > 0.5:
			companions.erase(k)
			c.remove_meta("party")
			var cb := c.get_node_or_null("CompanionBrain") as CompanionBrain
			if cb:
				cb.enabled = false
			var fight := c.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
			shout(k, PeopleLines.RAID.turn.pick_random())
			if fight:
				fight.aggression = 1.0
				fight._fight(player)
		else:
			shout(k, PeopleLines.RAID.turn.pick_random())
			_send_away(k)


# ------------------------------------------------------------------ foes and friends

## A foe may have followed you through.
func _plan_ambush() -> void:
	var foes: Array = []
	for k in PeopleRoster.REGULARS:
		if people.is_foe(k) and not people.in_party(k):
			foes.append(k)
	if foes.is_empty() or "--no-ambush" in OS.get_cmdline_user_args():
		return
	foes.shuffle()
	var k: String = foes[0]
	var chance := 0.2 + PeopleRoster.trait_of(k, "temper") * 0.3 + (0.2 if people.tier(k) == &"nemesis" else 0.0)
	if "--ambush" in OS.get_cmdline_user_args():
		chance = 1.0
	elif EconomyBalance.is_green():
		return   # not on someone's first trips
	if randf() < chance:
		_ambush_key = k
		_ambush_t = randf_range(40.0, 90.0) if not "--ambush" in OS.get_cmdline_user_args() else 1.0


func _ambush() -> void:
	if Combat.is_dead(player) or _ambush_key == "":
		return
	var k := _ambush_key
	var dir := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	var a := _spawn(k, player.global_position + dir * 32.0)
	if a == null:
		return
	var info := PeopleRoster.info(k)
	var c := Combat.combatant_of(a)
	if c:
		for i in 2:
			c.pack.items.append(Combat.random_loot())
	var fight := a.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
	hud.notice("%s followed you through the Wall." % info.short, 5.0)
	await get_tree().create_timer(0.8, false).timeout
	if not is_instance_valid(a):
		return
	PeopleHud.bubble(a, PeopleLines.RAID.ambush.pick_random().format({"you": "Kindled"}))
	people.voice.say_at(info.name, "No law out here.", a, player)
	a.set_meta("attacked_player", true)
	if fight:
		fight.aggression = 1.0
		fight._fight(player)


## A sworn friend who stayed home comes running.
func _cavalry() -> void:
	var options: Array = []
	for k in PeopleRoster.REGULARS:
		if people.tier(k) == &"sworn" and not people.in_party(k) and not people.is_away(k):
			options.append(k)
	if options.is_empty() or randf() > 0.6:
		return
	_cavalry_used = true
	var k: String = options.pick_random()
	var dir := -player.global_basis.z
	var a := _spawn(k, player.global_position - dir * 22.0)
	if a == null:
		return
	a.set_meta("party", "you")
	var cb := CompanionBrain.new()
	cb.name = "CompanionBrain"
	cb.key = k
	cb.leader = player
	cb.slot = companions.size() % 2
	a.add_child(cb)
	_stands_again(a, k)
	companions[k] = a
	_guests.append(k)
	hud.notice("%s heard the fighting and came running." % PeopleRoster.short(k), 5.0)
	shout(k, PeopleLines.RAID.cavalry.pick_random())
	people.change(k, 2.0, "fought_together", false)
