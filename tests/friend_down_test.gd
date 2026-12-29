extends "res://tests/skills_test.gd"
## A companion who falls beyond the Wall goes down on their knees, and you can help them up (FriendDown). Headless, about a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/friend_down_test.gd

var p: Adventurer
var land: Node3D
var pb: PeopleBeyond
var people: Node


func _run() -> void:
	_make_world()
	_learn_all("metal")
	people = root.get_node("People")
	people._ensure()
	await _trip(["kes"])
	var a: Adventurer = pb.companions.kes
	var fd := FriendDown.of(a)
	var h := Combat.health_of(a)
	var bags := get_nodes_in_group("loot_bags").size()
	var m := _creature(&"rimefang_wolf", a.global_position + Vector3(0, 0.3, -5), a)

	# Badly hurt.
	Combat.deal_damage(m, a, h.max_health * 0.7, {"true_damage": true, "undodgeable": true, "unblockable": true})
	ok(PeopleLines.RAID.hurt.any(func(l: String) -> bool: return PeopleHud.last_caption.ends_with(l)), "badly hurt: they say so (%s)" % PeopleHud.last_caption)

	_fell(a, m)
	ok(fd.down and not Combat.is_dead(a) and fd.falls == 1, "at zero they are down, not dead")
	ok(PeopleLines.RAID.down.any(func(l: String) -> bool: return PeopleHud.last_caption.ends_with(l)), "and say so")
	ok(get_nodes_in_group("loot_bags").size() == bags, "no pack falls from them")
	await _wait(1.0)
	ok(m.target != a, "the creature lets go of them")
	ok(Combat.deal_damage(m, a, 50.0, {}) == 0.0 and h.health <= 1.0, "nothing hits them, and nothing mends by itself")
	m.target = p
	m._set_state(Mob.State.CHASE)
	m.set_physics_process(false)
	await _wait(12.0)
	ok(fd.down, "while something hunts you beside them they stay down")
	ok(a.velocity.length() < 0.2, "and where they are")

	# Your hand.
	p.global_position = a.global_position + Vector3(0, 0, 8)
	await _wait(0.2)
	ok(not fd.can_help() and not Notices.asking().contains("Kes"), "8 m away: too far to help")
	p.global_position = a.global_position + Vector3(0, 0, 2.2)
	await _wait(0.2)
	ok(fd.can_help() and Notices.asking().contains("help Kes up"), "beside them the key is offered: %s" % Notices.asking())
	var you := Combat.combatant_of(p)
	you.lock_target = m
	Input.action_press("interact")
	fd.begin()
	await _wait(1.0)
	ok(fd.is_helping() and fd.helping > 0.35 and you.state == Combatant.State.YIELD, "holding it, you kneel beside them")
	ok(p.global_position.distance_to(a.global_position) < 1.25, "close enough to take hold of them (%.2f m)" % p.global_position.distance_to(a.global_position))
	Combat.deal_damage(m, p, 5.0, {"undodgeable": true})
	ok(not fd.is_helping() and you.state != Combatant.State.YIELD, "a blow breaks it off")
	await _wait(1.0)
	ok(fd.down and fd.helping > 0.25, "what you had done fades slowly (%.2f left after a second)" % fd.helping)
	await _wait(5.0)
	ok(fd.down and fd.helping == 0.0, "and is gone after a while")
	you.lock_target = m
	fd.begin()
	await _wait(0.5)
	Input.action_release("interact")
	await _wait(0.1)
	ok(not fd.is_helping() and fd.down, "letting go of the key breaks it off")
	Input.action_press("interact")
	fd.begin()
	ok(await _until(func() -> bool: return not fd.down, 2.6), "held for 2.5 s, they are up")
	Input.action_release("interact")
	ok(absf(h.ratio() - 0.4) < 0.02, "with 40 %% of their health (%.2f)" % h.ratio())
	ok(you.lock_target == m and you.state == Combatant.State.IDLE, "you stand, eyes on the same foe")
	await _wait(0.5)
	ok(not m._valid_target(a), "for a moment nothing goes for them")
	await _wait(1.5)
	ok(m._valid_target(a) and not a.has_meta(Combat.DOWN), "then they are fair game again")
	ok(a.get_node("NpcCombatBrain").mode == NpcCombatBrain.Mode.FIGHT, "and they are back in the fight")

	# The second time.
	_fell(a, m)
	await _wait(0.2)
	ok(fd.down and fd.is_done() and not fd.can_help(), "the second time you can't help them up")
	ok(PeopleHud.last_caption.ends_with(PeopleLines.RAID.out), "they say why")
	m.queue_free()
	ok(await _until(func() -> bool: return not pb.companions.has("kes"), 5.0), "once it is quiet they leave")
	ok(is_instance_valid(a) and not Combat.is_dead(a) and Combat.health_of(a).ratio() > 0.2, "on their own feet")
	ok(people.in_party("kes"), "and stay your companion for the next trip")
	ok(await _until(func() -> bool: return not is_instance_valid(a), 10.0), "gone from the land")
	await _leave()
	ok(people._last_raid.went == ["kes"] and people._last_raid.home.is_empty(), "at home they are one who left early: %s" % people._last_raid)

	# Alone, two of them, and one's knees while you walk home.
	await _trip(["kes", "pell"])
	a = pb.companions.kes
	var b: Adventurer = pb.companions.pell
	_fell(a, null)
	_fell(b, null)
	ok(FriendDown.of(a).down and FriendDown.of(b).down, "both at once, by no one's hand")
	b.global_position = a.global_position + Vector3(1.5, 0, 0)
	p.global_position = a.global_position + Vector3(-0.8, 0, 0)
	await _wait(0.2)
	ok(FriendDown.of(a).can_help() and not FriendDown.of(b).can_help(), "side by side, you help the nearer one")
	ok(pb._nearest_companion() == "", "neither can carry your pack")
	ok(await _until(func() -> bool: return not FriendDown.of(a).down, 9.0), "in quiet they manage alone within 8 s")
	ok(absf(Combat.health_of(a).ratio() - 0.25) < 0.03, "with a quarter of their health (%.2f)" % Combat.health_of(a).ratio())
	await _wait(2.0)
	_fell(b, null)
	ok(FriendDown.of(b).is_done() and FriendDown.of(b).down, "the other one again")
	await _leave()
	ok(people._last_raid.home == ["kes"] and people._last_raid.went == ["pell"], "home with you: only the one who stood: %s" % people._last_raid)
	await _trip(["kes"])
	_fell(pb.companions.kes, null)
	await _leave()
	ok(people._last_raid.left == ["kes"], "going home while they lie there is noted")

	# You die, they are down.
	await _trip(["kes", "pell"])
	_fell(pb.companions.kes, null)
	_fell(pb.companions.pell, null)
	p.global_position = pb.companions.kes.global_position + Vector3(0, 0, 1.2)
	await _wait(0.1)
	Input.action_press("interact")
	FriendDown.of(pb.companions.kes).begin()
	await _wait(0.3)
	Combat.health_of(p).take_damage(1e9, null, {"true_damage": true})
	ok(Combat.is_dead(p), "you die at it")
	await _wait(2.0)
	Input.action_release("interact")
	ok(people.held_packs.is_empty(), "nobody on their knees carries your pack")
	await _leave()
	ok(people._last_raid.left.is_empty(), "and nobody says you left them")

	# Deep water, and over a brink.
	await _trip(["kes"])
	a = pb.companions.kes
	Adventurer.water_level = 6.0
	a.global_position.y = 5.0
	p.global_position = a.global_position + Vector3(0, 0, 1.4)
	await _wait(1.5)
	_fell(a, null)
	await _wait(1.0)
	ok(a.swimming and FriendDown.of(a).down and FriendDown.of(a).can_help(), "in deep water they stay afloat, and you can help")
	Input.action_press("interact")
	FriendDown.of(a).begin()
	ok(await _until(func() -> bool: return not FriendDown.of(a).down, 2.7), "and do")
	Input.action_release("interact")
	await _wait(2.0)
	Adventurer.water_level = -1e6
	await _trip(["kes"])
	a = pb.companions.kes
	a.global_position = Vector3(600, -40, 0)
	_fell(a, null)
	await _wait(4.0)
	ok(a.global_position.distance_to(p.global_position) < 25.0, "over a brink: back beside you (%.0f m)" % a.global_position.distance_to(p.global_position))
	await _leave()

	# Someone with nothing to do with you still dies.
	var other: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	other.add_to_group("npcs")
	world.add_child(other)
	await _wait(0.1)
	Combat.health_of(other).take_damage(1e9, null, {"true_damage": true})
	ok(Combat.is_dead(other), "a stranger dies as ever")
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _trip(keys: Array) -> void:
	await _clear()
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar player: Node3D\n"
	s.reload()
	land = Node3D.new()
	land.set_script(s)
	world.add_child(land)
	p = _spawn_player("metal")
	Combat.health_of(p).max_health = 1e6
	Combat.health_of(p).health = 1e6
	land.player = p
	await _wait(0.2)
	people.held_packs.clear()
	people.party.assign(keys)
	pb = PeopleBeyond.new()
	pb.people = people
	land.add_child(pb)
	await _wait(0.8)


func _leave() -> void:
	land.queue_free()
	await _wait(0.1)


func _fell(who: Adventurer, by: Node) -> void:
	Combat.health_of(who).take_damage(1e9, by, {"true_damage": true})


func _creature(id: StringName, at: Vector3, prey: Node3D) -> Mob:
	var m := Mob.create(id, 8)
	m.position = at
	m.home = at
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	m.max_health = 1e6
	m.health = 1e6
	m.sight_scale = 0.0
	m.target = prey
	m._set_state(Mob.State.CHASE)
	return m


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if done.call():
			return true
		await physics_frame
	return false
