extends SceneTree
## A duel in the outpost (RingDuel), in the real town: the two circles, helms, the choice of weapon, the crowd, the fight,
## and everything as it was afterwards. With a renderer and --out=DIR it draws it, too.
##   godot --headless --fixed-fps 60 --path . --script res://tests/ring_duel_test.gd        about 2 minutes

var bad := 0
var p: Adventurer
var out := ""


func _initialize() -> void:
	_go.call_deferred()


func _check(ok: bool, what: String) -> void:
	print("[ring] ", "ok    " if ok else "FAIL  ", what)
	bad += 0 if ok else 1


func _wait(n: int) -> void:
	for i in n:
		await physics_frame


func _until(what: Callable, most := 1200) -> bool:
	for i in most:
		if what.call():
			return true
		await physics_frame
	return false


func _shot(name: String) -> void:
	if out == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in 8:
		await process_frame
	root.get_texture().get_image().save_jpg(out + "/" + name + ".jpg", 0.9)
	RenderingServer.render_loop_enabled = false


func _go() -> void:
	for a in OS.get_cmdline_user_args():
		out = a.trim_prefix("--out=")
	OS.low_processor_usage_mode_sleep_usec = 0
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	change_scene_to_file("res://scenes/main.tscn")
	while not (current_scene and current_scene.has_node("OutpostHosts") and root.get_node("Loading")._curtain == null):
		await process_frame
	p = current_scene.get_node("Player")
	await _wait(60)
	WorldTime.minutes = floorf(WorldTime.minutes / 1440.0) * 1440.0 + 11 * 60
	PlayerData.bag.append({"id": &"outrider_head", "count": 1})
	PlayerData.equip(PlayerData.bag.size() - 1)
	for id in [&"wallsteel_longsword", &"wardens_shortsword"]:
		PlayerData.bag.append({"id": id, "count": 1})
	GameMenu.sync_equipment(p)
	var held := str(PlayerData.hands_of(PlayerData.active_set))
	var bag := PlayerData.bag.map(func(e): return str(e.id))
	bag.sort()
	await _wait(30)
	# a keeper with a post of their own, far from the ring
	var merchants: Node = current_scene.find_children("*", "OutpostMerchants", true, false)[0]
	var st: Dictionary = merchants.stands.filter(func(s): return s.shop.id == "fletcher")[0]
	p.global_position = st.pos + Basis(Vector3.UP, st.yaw) * Vector3(0, 0.1, -2.3)
	await _until(func(): return is_instance_valid(st.body))
	var foe: Adventurer = st.body
	Equipment.of(foe).equip("stormcrag_head")
	_check(not _helm(p) and not _helm(foe), "bareheaded in town")
	await _duel(foe, true)
	_check(str(PlayerData.hands_of(PlayerData.active_set)) == held, "your own weapon is back in your hand")
	var now := PlayerData.bag.map(func(e): return str(e.id))
	now.sort()
	_check(now == bag, "and the bag is as it was")
	_check(not _helm(p) and not _helm(foe), "helms off again")
	_check(await _until(func(): return foe.global_position.distance_to(st.pos) < 1.6, 4800), "the keeper is back at the counter (%.1f m)" % foe.global_position.distance_to(st.pos))
	_check(await _until(func(): return not is_instance_valid(RingDuel._now), 4800), "nobody is held any longer")
	_check(get_nodes_in_group("npcs").all(func(a): return not a.has_node("NpcBrain") or a.get_node("NpcBrain").is_physics_processing()), "the crowd strolls on")
	# again, with somebody who strolls, who challenges you, and wins
	var who: Adventurer = get_nodes_in_group("npcs").filter(func(a): return RingCrowdOf.strolls(a))[0]
	p.global_position = who.global_position + Vector3(1.5, 0.2, 0)
	await _duel(who, false)
	print("[ring] ", "PASSED" if bad == 0 else "%d FAILED" % bad)
	SaveGame.erase()
	OS.kill(OS.get_process_id())


const RingCrowdOf := preload("res://scripts/combat/ring_crowd.gd")


func _helm(a: Node) -> bool:
	return a.find_children("Armor_head*", "Node3D", true, false).any(func(n): return not n.is_queued_for_deletion())


func _duel(foe: Adventurer, mine: bool) -> void:
	var ring: Vector3
	Combat.offers.append({"challenger": p if mine else foe, "target": foe if mine else p, "reclaim": false, "msec": Combat.now_msec()})
	Combat.answer(p if mine else foe, foe if mine else p, true)
	var t := Time.get_ticks_msec()
	_check(RingDuel.busy() and Combat.duels.is_empty(), "accepted: to the ring first")
	var rd: RingDuel = RingDuel._now
	_check(await _until(func(): return rd.crowd != null, 200), "both are there")
	print("[ring] in the ring after %d ms" % (Time.get_ticks_msec() - t))
	ring = rd.ring
	await _until(func(): return is_instance_valid(rd._pick) and rd._pick.is_open, 300)
	_check(absf(p.global_position.distance_to(foe.global_position) - 10.8) < 0.3 and absf(p.global_position.x - ring.x) < 0.2, "one on each circle (%.1f m apart)" % p.global_position.distance_to(foe.global_position))
	_check((-p.global_basis.z).dot((foe.global_position - p.global_position).normalized()) > 0.98 and (-foe.global_basis.z).dot((p.global_position - foe.global_position).normalized()) > 0.98, "facing each other")
	if mine:
		_check(_helm(p) and _helm(foe), "helms on")
	var folk: Dictionary = rd.crowd._who
	_check(folk.size() >= 8, "%d people come to watch" % folk.size())
	var walking := folk.values().filter(func(w): return not w.way.is_empty()).size()
	_check(walking >= 4, "%d of them walk up" % walking)
	var began := Combat.now_msec()
	await _wait(90)
	await _shot("choose" if mine else "choose_2")
	_check(rd._pick.is_open and Combat.duels.is_empty(), "nothing starts before you have chosen (%d weapons)" % rd._pick._arms.size())
	var want: StringName = rd._pick._arms[-1].id
	rd._pick._done(rd._pick._arms.size() - 1)
	await _until(func(): return not Combat.duels.is_empty(), 60)
	_check(str(PlayerData.equipment.main_hand) == str(want) and Combat.are_dueling(p, foe), "the duel begins with %s" % want)
	await _wait(60)
	_check(Equipment.of(p).get_item_id("main_hand") == str(want) and Equipment.of(p).is_drawn(), "it is in your hand, drawn")
	foe.get_node("NpcCombatBrain").set_physics_process(false)
	foe.move_intent = Vector3.ZERO
	await _until(func(): return folk.values().all(func(w): return w.way.is_empty()), 1500)
	await _wait(120)
	var far: Array = folk.keys().map(func(a): return (a.global_position - ring).length())
	print("[ring] all there after %.1f s" % ((Combat.now_msec() - began) / 1000.0))
	_check(far.min() > 13.3 and far.max() < 21.0, "everybody stands outside the kerb (%.1f to %.1f m)" % [far.min(), far.max()])
	_check(far.filter(func(d): return d < 14.9).size() >= folk.size() - 2, "%d of %d got to the kerb" % [far.filter(func(d): return d < 14.9).size(), folk.size()])
	await _shot("fight" if mine else "fight_2")
	var winner := p if mine else foe
	var loser := foe if mine else p
	for i in 60:
		if Combat.duels.is_empty():
			break
		Combat.health_of(loser).health = 2.0
		loser.global_position = winner.global_position + Vector3(0, 0, 1.6)
		Combat.deal_damage(winner, loser, 50.0, {"heavy": true})
		await _wait(5)
	_check(Combat.duels.is_empty() and not Combat.is_dead(loser), "it ends with a yield, nobody dies")
	await _wait(50)
	if out != "":      # close by, too
		var eye := Camera3D.new()
		current_scene.add_child(eye)
		var near: Array = folk.keys().filter(func(a): return folk[a].left > 0.0 and a.global_position.z < ring.z - 9.0)
		var on: Vector3 = near[0].global_position + Vector3(0, 1.2, 0)
		eye.look_at_from_position(on + (ring - on).normalized() * 5.0 + Vector3(0, 0.5, 0), on)
		eye.current = true
		await _shot("cheer_near")
		eye.queue_free()
		p.find_children("*", "Camera3D", true, false)[0].current = true
	await _shot("cheer" if mine else "cheer_2")
	if out != "":
		OS.kill(OS.get_process_id())
	foe.get_node("NpcCombatBrain").set_physics_process(true)
	await _wait(60)
