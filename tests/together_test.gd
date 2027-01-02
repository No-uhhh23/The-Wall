extends SceneTree
## Two copies of the game in one world (tools/together_test.sh starts both). One is the host, one the guest who
## plays Lily. They tell each other where they are through files in TOGETHER_DIR, so that each can check what it
## sees of the other against the truth.

const Net := preload("res://scripts/net/together.gd")

var fails := 0
var me := ""
var dir := OS.get_environment("TOGETHER_DIR")
var errors := (load("res://tests/playtest.gd") as GDScript).get_script_constant_map()["Errors"].new() as Logger


func _initialize() -> void:
	OS.add_logger(errors)
	Engine.max_fps = 60
	me = "host" if "--host" in OS.get_cmdline_user_args() else "guest"
	_run.call_deferred()


func ok(good: bool, what: String, must := false) -> bool:
	if FileAccess.file_exists(dir.path_join("stop")):
		OS.kill(OS.get_process_id())
	print("[together] %s %s: %s" % ["ok   " if good else "FAIL ", me, what])
	fails += int(not good)
	if must and not good:      # nothing after this means anything: both stop
		FileAccess.open(dir.path_join("stop"), FileAccess.WRITE).store_8(1)
		OS.kill(OS.get_process_id())
	return good


func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func until(done: Callable, limit: float) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < limit * 1000.0:
		if FileAccess.file_exists(dir.path_join("stop")):
			OS.kill(OS.get_process_id())
		if done.call():
			return true
		await process_frame
	return done.call()


## Tells the other copy something, or waits for what it tells.
func tell(what: String, v: Variant = true) -> void:
	var f := FileAccess.open(dir.path_join(me + "_" + what + ".part"), FileAccess.WRITE)
	f.store_var(v)
	f.close()
	DirAccess.rename_absolute(dir.path_join(me + "_" + what + ".part"), dir.path_join(me + "_" + what))


func hear(what: String, limit := 240.0) -> Variant:
	var p := dir.path_join(("guest_" if me == "host" else "host_") + what)
	if not await until(func() -> bool: return FileAccess.file_exists(p), limit):
		ok(false, "the other never said '%s'" % what, true)
		return null
	return FileAccess.open(p, FileAccess.READ).get_var()


func net() -> Net:
	return root.get_node("Together")


func player() -> Adventurer:
	return current_scene.get("player")


func arrive(scene: String) -> bool:
	return ok(await until(func() -> bool:
		var s := current_scene
		return s and s.scene_file_path.ends_with(scene) and not root.get_node("Loading").busy and s.get("ready_to_play") != false and s.get("is_built") != false, 300.0), "arrived in " + scene)


func see() -> bool:
	var n := net()
	var there := await until(func() -> bool: return is_instance_valid(n.body) and n.body.visible, 40.0)
	return ok(there, "sees the other" if there else "sees the other (joined %s, place %d here %d, %s, friend %s, me %s, scene %s, %s)" % [n.joined, n.friend_place, n._place(), n.news, n.friend, n._me(), current_scene, n.body._states if is_instance_valid(n.body) else null], true)


func _run() -> void:
	await process_frame
	var lily := me == "guest"
	SaveGame.new_game("apothecary" if lily else "shadow", "female" if lily else "male", "Lily" if lily else "Kael")
	root.get_node("Journey").reset_for_new_game()
	root.get_node("Journey").finish_intro()
	if me == "host":
		WorldTime.set_time(9, 12.0)
		root.get_node("GameClock").store()
		LoadingScreen.go(self, GameFlow.GAME)      # in pieces, as in play: the line stays alive meanwhile
		await arrive("main.tscn")
		ok(net().open_world() == "", "opened the world")
		tell("open")
	else:
		await _meet_an_old_game()
		await hear("open")
		net().look_for_worlds(true)
		ok(await until(func() -> bool: return not net().found.is_empty(), 6.0), "finds the open world by itself: %s" % [net().found])
		net().look_for_worlds(false)
		net().join("127.0.0.1")
		ok(await until(func() -> bool: return net().joined, 16.0), "the door opens", true)
		LoadingScreen.go(self, GameFlow.GAME)      # in pieces, as in play: the line stays alive meanwhile
		await arrive("main.tscn")
	MountCatalog.give("horse" if not MountCatalog.get_mount("horse").is_empty() else MountCatalog.MOUNTS[0].id)
	tell("town")
	await hear("town")
	await see()
	# TOGETHER_PARTS=town,folk,share,beyond,quest,fight,hand,leave,drop: only some of them, while looking into a failure.
	var parts := OS.get_environment("TOGETHER_PARTS")
	for part: String in ["town", "folk", "share", "beyond", "quest", "fight", "hand", "leave", "drop"]:
		if parts == "" or part in parts.split(","):
			await call("_" + part)
	for e: String in errors.seen:
		ok(false, "script error, %d times: %s" % [errors.seen[e], e])
	print("[together] %s %s" % [me, "PASSED" if fails == 0 else "%d FAILED" % fails])
	tell("end")
	await hear("end", 60.0)
	OS.kill(OS.get_process_id())


## The other's game is of another version: told so, in words, and not let in.
func _meet_an_old_game() -> void:
	await hear("open")
	var line := ENetConnection.new()
	line.create_host(1, 2)
	var to := line.connect_to_host("127.0.0.1", Net.PORT, 2)
	var said := []
	await until(func() -> bool:
		var e: Array = line.service(0)
		if e[0] == ENetConnection.EVENT_CONNECT:
			to.send(0, var_to_bytes([Net.Kind.HELLO, {"protocol": 0}]), ENetPacketPeer.FLAG_RELIABLE)
			to.send(0, PackedByteArray([1, 2, 3]), ENetPacketPeer.FLAG_RELIABLE)
			to.send(0, var_to_bytes("rubbish"), ENetPacketPeer.FLAG_RELIABLE)
		elif e[0] == ENetConnection.EVENT_RECEIVE:
			said.append(bytes_to_var(to.get_packet()))
		return not said.is_empty(), 5.0)
	ok(not said.is_empty() and said[0][0] == Net.Kind.NO and "older" in said[0][1], "an older game is told so: %s" % [said])
	line.destroy()


func _near(a: Vector3, b: Vector3, m: float) -> bool:
	return a.distance_to(b) < m


## Both stand still and compare.
func _compare(tag: String) -> void:
	player().move_intent = Vector3.ZERO
	await wait(1.5)
	tell(tag, player().global_position)
	var truth: Variant = await hear(tag)
	await wait(0.3)
	var seen: Vector3 = net().body.global_position if is_instance_valid(net().body) else Vector3.INF
	ok(truth is Vector3 and _near(seen, truth, 0.25), "%s: the other stands where they stand (%s, seen %s)" % [tag, truth, seen])


func _town() -> void:
	var p := player()
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var b := net().body
	ok(b.look.is_lily == (me == "host") and b.class_id == ("apothecary" if me == "host" else "shadow"), "they look like who they are")
	if me == "guest":      # out of her door, to the host
		p.global_position = (await hear("spot")) + Vector3(2.5, 0.3, 0)
	else:
		tell("spot", p.global_position)
		var shops: OutpostMerchants = current_scene.find_children("*", "OutpostMerchants", true, false)[0]
		var hers: Array = shops.stands.filter(func(st: Dictionary) -> bool: return st.shop.id == "apothecary")
		ok(hers.size() == 1 and OutpostMerchants.stands_aside(hers[0]), "the world's own Lily steps aside")
		p.global_position = hers[0].pos + Vector3(0, 0.3, 3)
		await wait(2.0)
		ok(hers[0].body == null and not shops.asleep(hers[0]), "nobody behind her counter, and it still serves")
		p.global_position = current_scene.spawn_point.global_position
	await wait(1.0)
	await _compare("town1")
	b = net().body
	# Walk: the other's legs move and they come along smoothly.
	var fastest := 0.0
	var step := 0.0
	var last := b.global_position
	if me == "guest":
		p.move_intent = Vector3(0, 0, -1)
	for i in 90:
		await physics_frame
		fastest = maxf(fastest, b.velocity.length())
		step = maxf(step, b.global_position.distance_to(last))
		last = b.global_position
	if me == "host":
		ok(fastest > 3.0 and step < 0.4, "she walks, and never leaps (%.1f m/s, longest step %.2f m)" % [fastest, step])
	await _compare("town2")
	# Gear.
	PlayerData.equipment["chest"] = "wallwarden_chest"
	Equipment.of(p).equip("wallwarden_chest")
	Equipment.of(p).equip("arming_sword")
	ok(await until(func() -> bool: return Equipment.of(b).get_item_id("chest") == "wallwarden_chest" and Equipment.of(b).get_item_id("main_hand") == "arming_sword", 5.0), "wears what they wear")
	ok(not Equipment.of(b).is_drawn(), "weapons sheathed in town")
	# One sky, two calendars.
	if me == "host":
		WorldTime.set_time(9, 22.0)
		tell("night")
		await hear("sky")
	else:
		await hear("night")
		var day := WorldTime.day()
		ok(await until(func() -> bool: return absf(WorldTime.hour() - 22.0) < 0.3, 12.0), "the guest's sky follows the host's (%.2f)" % WorldTime.hour())
		ok(WorldTime.day() == day and day < 3, "but not the guest's own calendar (day %d)" % WorldTime.day())
		tell("sky")
	ok(not Combat.can_harm(p, b) and not Combat.can_harm(b, p), "nobody can hurt the other")


## Trading hand to hand, Lily's shelf, and a duel in the ring.
func _share() -> void:
	var p := player()
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var t := net().trade
	if me == "guest":
		p.global_position = (await hear("spot2")) + Vector3(1.6, 0.3, 0)
	else:
		p.global_position = current_scene.spawn_point.global_position
		tell("spot2", p.global_position)
	await wait(1.0)
	# What they begin with.
	while not PlayerData.bag.is_empty():
		PlayerData.bag.pop_back()
	PlayerData.gold = 100 if me == "host" else 40
	if me == "host":
		PlayerData.add_item(&"boar_hide", 5)
		PlayerData.add_item(&"arming_sword")
	else:
		PlayerData.add_item(&"hearthbread", 3)
	ok(t.why_not() == "", "near enough to trade: %s" % t.why_not())
	if me == "host":
		ok(t.ask() != "", "asks to trade")
		tell("asked")
	else:
		await hear("asked")
		ok(await until(t.asked, 5.0), "hears that they would like to trade")
		ok(t.ask() == "", "says yes")
	ok(await until(func() -> bool: return t.open and is_instance_valid(t._panel), 5.0), "both pages are open", true)
	# A change after a yes asks both again.
	if me == "host":
		t.lay(&"boar_hide", 2)
		t.lay(&"arming_sword", 1)
		t.lay_gold(30)
		await until(func() -> bool: return t.theirs.items.get("hearthbread", 0) == 2, 5.0)
		t.agree(true)
		tell("yes1")
		await hear("changed")
		ok(await until(func() -> bool: return not t.i_agree and t.theirs.items.get("hearthbread", 0) == 1, 5.0), "a change after a yes takes the yes back")
		ok(PlayerData.gold == 100 and PlayerData.count_of(&"boar_hide") == 5, "and nothing has changed hands")
		t.agree(true)
	else:
		t.lay(&"hearthbread", 2)
		await hear("yes1")
		ok(await until(func() -> bool: return t.they_agree, 5.0), "hears their yes")
		t.lay(&"hearthbread", 1)
		tell("changed")
		await until(func() -> bool: return t.they_agree and t.theirs.items.size() == 2, 8.0)
		t.agree(true)
	ok(await until(func() -> bool: return not t.open, 8.0), "the trade is done")
	if me == "host":
		ok(PlayerData.gold == 70 and PlayerData.count_of(&"boar_hide") == 3 and PlayerData.count_of(&"arming_sword") == 0 and PlayerData.count_of(&"hearthbread") == 1, "gave and got what was agreed (%d gold, %s)" % [PlayerData.gold, PlayerData.bag])
	else:
		ok(PlayerData.gold == 70 and PlayerData.count_of(&"boar_hide") == 2 and PlayerData.count_of(&"arming_sword") == 1 and PlayerData.count_of(&"hearthbread") == 2, "gave and got what was agreed (%d gold, %s)" % [PlayerData.gold, PlayerData.bag])
	ok(SaveGame.peek(SaveGame.slot).gold == 70, "and it is saved")
	tell("traded")
	await hear("traded")
	# Said twice, or of something never agreed to, or rubbish: nothing happens.
	if me == "host":
		for m: Array in [["done", 5, {"items": {}, "gold": 50}, {"items": {}, "gold": 0}], ["pile", 1, {"items": {"no_such_thing": 1}, "gold": 0}], ["pile"], [3]]:
			net()._send(Net.Kind.TRADE, m)
		await wait(0.5)
		tell("rubbish")
	else:
		await hear("rubbish")
		await wait(0.3)
		ok(PlayerData.gold == 70 and not t.open, "what was never agreed to is not carried out")
	await _broken()
	await _shelf()
	await _duel()
	await _crossed()


## The line breaks in the middle of a trade: the guest's pile is put aside, and how it ended is settled when they meet.
func _broken() -> void:
	var t := net().trade
	if me == "host":
		tell("who", [t.who_i_am(), SaveGame.extra[t.DONE][-1]])
		await hear("settled")
		ok(PlayerData.gold == 70, "the host has nothing twice")
		return
	var told: Array = await hear("who")
	var who: String = told[0]
	var no: int = told[1]
	var aside := func(number: int, whose: String) -> void:
		t._take({"items": {"hearthbread": 1}, "gold": 20})
		SaveGame.extra[t.HELD] = [{"no": number, "host": whose, "give": {"items": {"hearthbread": 1}, "gold": 20}, "get": {"items": {"boar_hide": 1}, "gold": 5}}]
	aside.call(no, who)      # the host settled this one, but it was never heard
	ok(await until(func() -> bool: return SaveGame.extra[t.HELD].is_empty(), 7.0) and PlayerData.gold == 55 and PlayerData.count_of(&"boar_hide") == 3, "what was settled is carried out when they meet again (%d)" % PlayerData.gold)
	aside.call(no + 1, who)      # and this one it never settled
	ok(await until(func() -> bool: return SaveGame.extra[t.HELD].is_empty(), 7.0) and PlayerData.gold == 55 and PlayerData.count_of(&"hearthbread") == 1, "what was not comes back (%d)" % PlayerData.gold)
	aside.call(no, "another one")
	await wait(5.0)
	ok(SaveGame.extra[t.HELD].size() == 1 and PlayerData.gold == 35 and t.why_not() == "", "and with another character nothing is settled")
	t._resolve(no, false)
	PlayerData.gold = 70
	tell("settled")


func _shelf() -> void:
	var s := net().shelf
	var Brewing: GDScript = load("res://scripts/alchemy/brewing.gd")
	if me == "guest":
		Brewing.data().shelf = {"mending_draught": 2}
		var price: int = s.price_of(&"mending_draught")
		tell("price", price)
		await hear("bought")
		ok(await until(func() -> bool: return Brewing.shelf_count(&"mending_draught") == 1 and PlayerData.gold == 70 + price, 5.0), "a bottle left her shelf and the gold came in (%d)" % PlayerData.gold)
		s.ask_next()
		s.ask_next()
		tell("gift")
		await hear("took")
		ok(Brewing.shelf_count(&"mending_draught") == 0 and PlayerData.gold == 70 + price, "the last one as a gift")
		s.ask_next()
	else:
		var price: int = await hear("price")
		PlayerData.gold = price + 10
		ok(await until(func() -> bool: return s.stock.get("mending_draught", []) == [2, price], 5.0), "sees what stands on her shelf: %s" % [s.stock])
		ok(s.buy(&"mending_draught") == "", "buys")
		ok(await until(func() -> bool: return not s.busy(), 5.0) and PlayerData.gold == 10 and PlayerData.count_of(&"mending_draught") == 1, "has the bottle, and paid (%d)" % PlayerData.gold)
		ok(s.buy(&"mending_draught") != "", "can't buy what one can't pay")
		tell("bought")
		await hear("gift")
		ok(await until(func() -> bool: return s.stock.get("mending_draught", []) == [1, 0], 5.0), "her price for a friend: nothing")
		s.buy(&"mending_draught")
		ok(await until(func() -> bool: return not s.busy(), 5.0) and PlayerData.count_of(&"mending_draught") == 2 and PlayerData.gold == 10, "a gift")
		ok(await until(func() -> bool: return s.stock.is_empty(), 5.0), "and the shelf is empty")
		tell("took")


func _duel() -> void:
	var p := player()
	var c := Combat.combatant_of(p)
	var b := net().body
	PlayerData.bag = PlayerData.bag.filter(func(e: Dictionary) -> bool: return PlayerData.item(e.id).kind != "weapon")
	Equipment.of(p).equip("arming_sword")
	var record := PlayerData.duel_record
	if me == "host":
		ok(Combat.challenge(p, b) == "", "challenges her")
	else:
		ok(await until(func() -> bool: return not Combat.pending_offer_for(p).is_empty(), 5.0), "is challenged", true)
		Combat.answer(b, p, true)
	ok(await until(func() -> bool: return Combat.are_dueling(p, b), 30.0), "the duel begins in both games", true)
	ok(p.global_position.distance_to(b.global_position) > 8.0 and p.global_position.distance_to(b.global_position) < 13.0, "each at their own end of the ring (%.1f m)" % p.global_position.distance_to(b.global_position))
	tell("fighting")
	await hear("fighting")
	await wait(2.2)
	var full := Combat.health_of(p).max_health
	if me == "host":
		p.global_position = b.global_position + Vector3(0, 0.1, 1.5)
		await wait(0.4)
		ok(Combat.can_harm(p, b), "can strike her now")
		for i in 12:      # as a player would: towards her, one after the other
			p.rotation.y = 0.0
			c.want_light = true
			await wait(0.7)
			if b.life < 0.95:
				break
		ok(await until(func() -> bool: return b.life < 0.99, 3.0), "his blade reaches her (%.2f)" % b.life)
		tell("hit")
		await hear("rolled")
		for i in 40:
			if Combat.duels.is_empty():
				break
			net().duel.blow(0.3, {"type": "slash"})
			await wait(0.3)
		ok(await until(func() -> bool: return not Combat.are_dueling(p, b), 5.0), "it ends when she is beaten")
		ok(PlayerData.duel_record == record + Vector2i(1, 0), "he has won (%s)" % PlayerData.duel_record)
	else:
		await hear("hit")
		ok(Combat.health_of(p).health < full, "feels it in her own game (%.0f of %.0f)" % [Combat.health_of(p).health, full])
		var was := Combat.health_of(p).health
		c._set_state(Combatant.State.DODGE)
		net().duel._struck(0.3, {"type": "slash"})
		ok(Combat.health_of(p).health >= was, "a roll in her own game takes her out of it")
		tell("rolled")
		ok(await until(func() -> bool: return not Combat.are_dueling(p, b), 25.0), "it ends")
		ok(PlayerData.duel_record == record + Vector2i(0, 1) and Combat.health_of(p).health >= 1.0 and not p.is_dead(), "she has lost, and lives (%s)" % PlayerData.duel_record)
	ok(not Combat.can_harm(p, b), "and nobody can hurt the other any more")
	tell("fought")
	await hear("fought")
	await wait(2.0)


## Both challenge at once: one duel, in both games. Then one calls it off in the ring.
func _crossed() -> void:
	var p := player()
	var b := net().body
	var record := PlayerData.duel_record
	await wait(5.0)
	tell("again")
	await hear("again")
	Combat.challenge(p, b)
	ok(await until(func() -> bool: return Combat.are_dueling(p, b), 30.0), "both challenged at once, and the duel begins", true)
	await wait(1.0)
	ok(Combat.duels.size() == 1 and Combat.offers.is_empty(), "one duel, and no question left open")
	tell("one")
	await hear("one")
	if me == "host":
		net()._send(Net.Kind.DUEL, ["end", ""])
		net().duel.call_off()
	ok(await until(func() -> bool: return Combat.duels.is_empty() and not RingDuel.busy(), 5.0), "called off in both games")
	ok(PlayerData.duel_record == record and not current_scene.get_node("OutpostHosts")._busy and p.get_node("PlayerController").is_physics_processing(), "nobody has lost, and nobody is stuck")
	tell("off")
	await hear("off")


## The same people stroll through both towns, in the same places.
func _folk() -> void:
	player().get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var look := func() -> Dictionary:
		var out := {}
		for a: Node in current_scene.get_node("NPCs").get_children():
			if a.has_meta("stroller"):
				out[a.get_meta("stroller")] = [a.display_name, a.class_id, a.get_meta("wardrobe", ""), a.global_position, a.get_node("NpcBrain").errand_now(), a.sex]
		return out
	await wait(25.0)
	if me == "host":
		await hear("folk_go")
		tell("folk", look.call())
		await hear("folk_seen")
		return
	tell("folk_go")
	var theirs: Dictionary = await hear("folk")
	var mine: Dictionary = look.call()
	var same := 0
	var near := 0
	var errands := [0, 0]
	var off := []
	for k: int in theirs:
		if mine.has(k):
			same += int(mine[k][0] == theirs[k][0] and mine[k][1] == theirs[k][1] and mine[k][2] == theirs[k][2] and mine[k][5] == theirs[k][5])
			off.append(snappedf(mine[k][3].distance_to(theirs[k][3]), 0.1))
			near += int(mine[k][3].distance_to(theirs[k][3]) < 5.0)
			errands[0] += int(theirs[k][4] >= 0)
			errands[1] += int(theirs[k][4] >= 0 and mine[k][4] == theirs[k][4])
	ok(theirs.size() > 15 and same == theirs.size(), "the same people: %d of %d" % [same, theirs.size()])
	ok(near >= theirs.size() - 4, "in the same places: %d of %d (m off: %s)" % [near, theirs.size(), off])
	ok(errands[1] >= errands[0] - 2, "at the same errands: %d of %d" % [errands[1], errands[0]])
	tell("folk_seen")


## What one does for a step that both are on counts for both.
func _quest() -> void:
	var story: GDScript = load("res://scripts/story/main_quest.gd")      # (named outright it would be built before the autoloads)
	if current_scene.scene_file_path.ends_with("main.tscn"):
		await _cross("quest")
	var p := player()
	var j := root.get_node("Journey")
	var s := root.get_node("SideQuests")
	p.global_position = (await hear("qspot")) + Vector3(2, 0.3, 0) if me == "guest" else p.global_position
	if me == "host":
		tell("qspot", p.global_position)
	for step: String in ["talk_maren", "ask_hask", "find_camp"]:
		j.start_quest(&"mq1_dimming_shard")
		j.complete_step(&"mq1_dimming_shard", step)
	await until(func() -> bool: return current_scene.has_node("SideQuestScene") and current_scene.get_node("SideQuestScene")._started, 40.0)
	await wait(1.5)
	tell("ready_q")
	await hear("ready_q")
	var count := func() -> int: return int(story.current().step.get("count", 0))
	ok(story.at(&"mq1_dimming_shard", "clear_camp") and count.call() == 0, "both are to clear the camp: %s" % [story.current().get("key")])
	ok(await until(func() -> bool: return "same step" in net().quests.words(), 5.0), "and each is told so: %s" % net().quests.words())
	# One falls to each of them: two for both.
	j.add_step_progress(&"mq1_dimming_shard", "clear_camp")
	ok(await until(func() -> bool: return count.call() == 2, 5.0), "a creature felled by each counts for both (%d)" % count.call())
	await wait(1.0)
	ok(count.call() == 2, "and no more than that")
	tell("story_ok")
	await hear("story_ok")
	# The end of a step, and what is found there.
	var goal := int(story.current().step.goal)
	if me == "host":
		for i in goal - 2:
			j.add_step_progress(&"mq1_dimming_shard", "clear_camp")
	ok(await until(func() -> bool: return story.at(&"mq1_dimming_shard", "search_camp"), 5.0), "the camp is clear for both")
	tell("clear")
	await hear("clear")
	# A quest of the town's people, taken by both: three caps to pick.
	s.accept(&"sq_stew")
	var scene: Node = current_scene.get_node("SideQuestScene")
	var at: Vector3 = scene.site_at(&"sq_stew", s.step(&"sq_stew"))
	p.global_position = at + Vector3(0 if me == "host" else 3, 1.0, 0)
	ok(await until(func() -> bool: return scene._live.has(&"sq_stew"), 20.0), "the caps are there")
	await wait(1.0)
	tell("caps")
	await hear("caps")
	if me == "host":
		for u: Dictionary in scene._live[&"sq_stew"].uses:
			if u.i == 1:
				u.run.call()
				break
	ok(await until(func() -> bool: return s.state(&"sq_stew").found == [1], 6.0) and PlayerData.count_of(&"q_gigglecap") == 1, "one picked is picked for both: %s" % [s.state(&"sq_stew")])
	await wait(1.0)
	ok(s.state(&"sq_stew").n == 1, "once")
	# Kills past the last one, while its words are still being said, end nothing twice.
	s.accept(&"sq_barrow_crown")
	var q: Dictionary = s.state(&"sq_barrow_crown")
	var goal_: int = s.goal(s.step(&"sq_barrow_crown"))
	q.n = goal_ - 1
	ok(s.progress(&"sq_barrow_crown", -1, true) and not s.progress(&"sq_barrow_crown", -1, true) and q.n == goal_, "the last kill ends a fight once")
	s.abandon(&"sq_barrow_crown")
	# Too far apart, each for themselves; and never what the other has not taken.
	tell("picked")
	await hear("picked")
	if me == "host":
		s.accept(&"sq_fever")
		s.progress(&"sq_fever", 0)
		net()._send(Net.Kind.QUEST, ["side", "sq_fever", "pick", 1])
		net()._send(Net.Kind.QUEST, ["story", "mq11_beacon", "choose"])
		net()._send(Net.Kind.QUEST, ["story", 5, []])
		await wait(0.5)
		tell("other")
	else:
		await hear("other")
		await wait(0.5)
		ok(s.state(&"sq_fever").is_empty() and story.at(&"mq1_dimming_shard", "search_camp"), "what one has not taken stays so")
		tell("quest_ok")
	if me == "host":
		await hear("quest_ok")


func _cross(word: String) -> void:
	BeyondTravel.enter(self, GateLocks.FIRST_GATE)
	await arrive("beyond.tscn")
	tell(word)
	await hear(word)
	await see()
	var p := player()
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	Combat.health_of(p).max_health = 100000.0
	Combat.health_of(p).health = 100000.0


func _beyond() -> void:
	await _cross("beyond")
	var p := player()
	await _compare("beyond1")
	var b := net().body
	var c := Combat.combatant_of(b)
	ok(Equipment.of(b).is_drawn(), "weapons in hand beyond")
	# Blows and rolls are seen.
	if me == "guest":
		await hear("watching")
		Combat.combatant_of(p).want_light = true
		await wait(1.2)
		Combat.combatant_of(p).want_dodge = true
	else:
		var seen := {}
		c.state_changed.connect(func(s: int) -> void: seen[s] = true)
		tell("watching")
		ok(await until(func() -> bool: return seen.has(Combatant.State.ATTACK) and seen.has(Combatant.State.DODGE), 8.0), "her blow and her roll are seen")
	# Riding.
	var mine: Mount = current_scene.get_node("Mount")
	if me == "guest":
		mine.call_to(p.global_position)
		await wait(0.5)
		mine.ride(p)
		await wait(2.0)
		tell("riding", String(mine.info.id))
		await hear("saw_ride")
		p.move_intent = -p.global_basis.z
		await wait(1.0)
		p.move_intent = Vector3.ZERO
		mine.dismount()
		tell("down")
	else:
		var id: Variant = await hear("riding")
		ok(await until(func() -> bool: return b.mount != null and b.look.seated, 5.0) and b.mount.info.id == id, "she is seen riding her %s" % id)
		await until(func() -> bool: return b.look.vault == null, 4.0)      # up in the saddle, not on the way
		tell("saw_ride")
		var hips := [9.0, -9.0]      # her body goes with the stride and her clothes lie on her mount, here too
		var clothed := false
		var strode := false
		var until_t := Time.get_ticks_msec() + 3000
		while b.mount != null and Time.get_ticks_msec() < until_t:
			await process_frame
			var h: float = (b.look.get_slot("hips") as Node3D).global_position.y - b.global_position.y
			hips = [minf(hips[0], h), maxf(hips[1], h)]
			strode = strode or b.look.rides != null
			clothed = clothed or (b.look.get_node("ClothDriver") as Node).get("ride") != null
		ok(strode and hips[1] - hips[0] > 0.01 and clothed, "she goes with its stride (%.1f cm), her clothes on its back" % ((hips[1] - hips[0]) * 100.0))
		await hear("down")
		ok(await until(func() -> bool: return b.mount == null and not b.look.seated, 5.0), "and getting down")
	await _compare("beyond2")
	# Weather.
	var w: Node = current_scene.get_node("Atmosphere/Weather")
	if me == "host":
		w.bring("rain", 200.0)
		tell("rain")
	else:
		await hear("rain")
		ok(await until(func() -> bool: return w.raging(), 6.0), "the host's storm comes to the guest")
	# Dying is seen, and costs nobody here anything.
	if me == "guest":
		await hear("alive")
		var h := Combat.health_of(p)
		h.dead = true
		await wait(1.5)
		h.dead = false
		tell("rose")
	else:
		tell("alive")
		ok(await until(func() -> bool: return b.is_dead(), 6.0), "her fall is seen")
		await hear("rose")
		ok(await until(func() -> bool: return not b.is_dead(), 6.0), "and her rising")


func _mobs(afar: bool) -> Array:
	return get_nodes_in_group("mobs").filter(func(m: Node) -> bool: return m is Mob and m.afar == afar and not m.is_dead())


## The other's name for one monster, or the monster of that name.
func _named(title: String) -> Mob:
	for m in get_nodes_in_group("mobs"):
		if m is Mob and m.title == title and not m.is_queued_for_deletion():
			return m
	return null


func _put(kind: StringName, title: String, at: Vector3) -> Mob:
	var m := Mob.create(kind, 1)
	m.title = title
	m.ground_height = current_scene.gen.height_at
	m.position = Vector3(at.x, current_scene.gen.height_at(at.x, at.z) + 0.3, at.z)
	m.home = m.position
	m.ai_enabled = false
	current_scene.add_child(m)
	return m


func _bags() -> int:
	return current_scene.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is LootBag and n.owner_name.begins_with("Test")).size()


## One set of monsters, blows both ways, loot for both, a boss, and a hand up.
func _fight() -> void:
	if current_scene.scene_file_path.ends_with("main.tscn"):
		await _cross("beyond")
	var p := player()
	var host := me == "host"
	var h := Combat.health_of(p)
	await wait(4.0)
	# No place filled twice.
	var bands := {}
	for m: Mob in _mobs(false):
		if m in net().mobs.taken.values():      # handed over one by one: the rest of its band may still be the other's
			continue
		bands[String(m.get_meta("band", ""))] = true
	tell("bands", bands)
	var others: Dictionary = await hear("bands")
	ok(bands.keys().all(func(k: String) -> bool: return k == "" or k.begins_with("s:") or not others.has(k)), "no band stands twice (%d here, %d there)" % [bands.size(), others.size()])
	print("[together] info %s: %d monsters of its own, %d of the other's" % [me, _mobs(false).size(), _mobs(true).size()])
	if not host:      # nor by those still waiting to be let in when she hears that the host has the place
		var land: MobSpawner = current_scene.get_node("Mobs")
		var late := Mob.create(&"thornback_boar", 1)
		late.position = p.global_position
		late.set_meta("band", "c:999,999")
		land._cells[Vector2i(999, 999)] = [late]
		land.let_in(late)
		var before: Dictionary = net().mobs._theirs.duplicate()
		net().mobs._hear_bands([["c:999,999"], []])
		ok(late.is_queued_for_deletion() and not land._cells.has(Vector2i(999, 999)), "not even by those still waiting to come in")
		net().mobs._theirs = before
	# A boar of the host's.
	var at: Vector3 = await hear("ground") if not host else p.global_position
	if host:
		tell("ground", at)
	else:
		p.global_position = at + Vector3(2.5, 0.4, 0)
	await wait(0.5)
	if host:
		var m := _put(&"thornback_boar", "Test Boar", at + Vector3(1.0, 0, 7.0))
		tell("boar")
		await hear("hit")
		ok(await until(func() -> bool: return m.health < m.max_health * 0.8, 3.0), "her blow wounds the host's boar (%d of %d)" % [m.health, m.max_health])
		m.ai_enabled = true
		m.target = net().body
		m._set_state(Mob.State.CHASE)
		await hear("bitten")
		m.ai_enabled = false
	else:
		await hear("boar")
		ok(await until(func() -> bool: return _named("Test Boar") != null and _named("Test Boar").is_inside_tree(), 10.0), "sees the host's boar", true)
		var m := _named("Test Boar")
		await wait(0.6)
		ok(m.afar and m.global_position.distance_to(at + Vector3(1.0, 0, 7.0)) < 1.0, "where it stands")
		Combat.deal_damage(p, m, m.max_health * 0.3, {"type": "slash"})
		tell("hit")
		h.health = h.max_health
		ok(await until(func() -> bool: return h.health < h.max_health, 25.0), "it comes for her and bites (lost %.1f)" % (h.max_health - h.health))
		tell("bitten")
	await wait(0.6)
	# She kills it: loot and experience for both.
	var xp := PlayerData.xp + PlayerData.carried_xp + PlayerData.level * 100000
	if host:
		tell("stood")
	else:
		await hear("stood")
		var m := _named("Test Boar")
		Combat.deal_damage(p, m, m.max_health * 3.0, {"type": "slash", "true_damage": true})
	ok(await until(func() -> bool: return _named("Test Boar") == null or _named("Test Boar").is_dead(), 5.0), "it falls in both games")
	await wait(1.0)
	ok(_bags() == 1, "its loot lies there for each (%d)" % _bags())
	ok(PlayerData.xp + PlayerData.carried_xp + PlayerData.level * 100000 > xp, "and each has learned from it")
	# A boss changes its stage before both.
	if host:
		var b := _put(&"rootwarden", "Test Boss", at + Vector3(0, 0, 14.0))
		await wait(1.5)
		b.target = p
		b.ai_enabled = true
		b._set_state(Mob.State.CHASE)
		await wait(2.0)
		var had := b.max_health
		for i in 12:
			if b.fight.stage == 1:
				b.take_damage(had * 0.1, p, {"poise": 0.0})
		ok(b.fight.stage == 2, "the boss is in its second stage")
		tell("stage")
		await hear("stage")
		Combat.deal_damage(p, b, had * 9.0, {"type": "fire", "true_damage": true})
		await wait(4.0)
		if not b.is_dead():
			Combat.deal_damage(p, b, had * 9.0, {"type": "fire", "true_damage": true})
	else:
		await hear("stage")
		var b := _named("Test Boss")
		ok(b != null and await until(func() -> bool: return b.fight.stage == 2 and b.fight.engaged, 6.0), "it is for her too, bar and all")
		var strikes := [0]
		b.attack_began.connect(func(_a: Dictionary) -> void: strikes[0] += 1)
		tell("stage")
	ok(await until(func() -> bool: return _named("Test Boss") == null or _named("Test Boss").is_dead(), 10.0), "and falls in both games")


## Down, and helped up.
func _hand() -> void:
	if current_scene.scene_file_path.ends_with("main.tscn"):
		await _cross("beyond")
	var p := player()
	var h := Combat.health_of(p)
	for m: Mob in _mobs(false):      # nobody else mixes in now
		if m.global_position.distance_to(p.global_position) < 90.0:
			m.queue_free()
	await wait(2.0)
	if me == "host":
		tell("quiet")
		await hear("fell")
		ok(await until(func() -> bool: return net().body.is_down(), 4.0), "she is seen on her knees", true)
		var r: FriendDown = net().body.get_node("FriendDown")
		p.global_position = net().body.global_position + Vector3(1.4, 0.3, 0)
		await wait(0.6)
		ok(r.can_help(), "he can help her")
		Input.action_press("interact")
		r.begin()
		ok(await until(func() -> bool: return not net().body.is_down(), 6.0), "and has her up again")
		Input.action_release("interact")
		await wait(0.3)
		ok(Combat.combatant_of(p).state == Combatant.State.IDLE, "both stand")
		tell("up")
	else:
		await hear("quiet")
		h.max_health = 100.0
		h.health = 100.0
		h.take_damage(500.0, null, {"true_damage": true})
		ok(net()._saver.down and not h.dead, "she goes down, and lives")
		tell("fell")
		ok(await until(func() -> bool: return not net()._saver.down, 25.0) and h.ratio() > 0.35, "she is helped up (%.2f)" % h.ratio())
		await hear("up")
		await wait(2.0)
		ok(not p.has_meta(Combat.DOWN), "and can be hurt again")


## Nobody comes to help: she dies as ever, wakes in town, and what she led goes on with the host.
func _leave() -> void:
	if current_scene.scene_file_path.ends_with("main.tscn"):
		await _cross("beyond")
	var p := player()
	var h := Combat.health_of(p)
	h.invulnerable = me == "host"      # he only stands there, for minutes
	if me == "guest":
		_put(&"thornback_boar", "Test Heir", p.global_position + Vector3(0, 0, 8.0))
		await hear("heir")
		h.max_health = 100.0
		h.health = 100.0
		h.take_damage(500.0, null, {"true_damage": true})
		net()._saver.left = 0.2
		ok(await until(func() -> bool: return h.dead, 3.0), "left alone she dies")
		await arrive("main.tscn")
		tell("home")
		await hear("took")
		await _cross("again")
		ok(await until(func() -> bool: return _named("Test Heir") != null, 15.0) and _named("Test Heir").afar, "it is the host's now")
		tell("seen_heir")
	else:
		ok(await until(func() -> bool: return _named("Test Heir") != null and _named("Test Heir").is_inside_tree(), 10.0), "sees a boar of hers", true)
		tell("heir")
		await hear("home")
		ok(await until(func() -> bool: return _named("Test Heir") != null and not _named("Test Heir").afar, 5.0), "it stays when she is gone, and is his")
		tell("took")
		await hear("again")
		tell("again")
		await see()
		await hear("seen_heir")
		ok(get_nodes_in_group("mobs").filter(func(m: Node) -> bool: return m is Mob and m.title == "Test Heir").size() == 1, "one of it")


## The line breaks without a word, and comes back; then the host closes the world.
func _drop() -> void:
	tell("before_drop")
	await hear("before_drop")
	var gold := PlayerData.gold
	SaveGame.save()
	if me == "host":
		net()._net.destroy()      # as if the Wi-Fi had gone
		net()._net = null
		net()._lost()
		ok(not is_instance_valid(net().body) or net().body.is_queued_for_deletion(), "the guest is out of the picture")
		await hear("lost")
		net()._net = ENetConnection.new()
		ok(net()._net.create_host_bound("*", Net.PORT, 4, 2) == OK, "the line is back")
		ok(await until(func() -> bool: return net().joined, 60.0), "the guest finds the way back by herself")
		await see()
		tell("back")
		await hear("back")
		net().close()
		tell("closed")
		ok(not Net.lily_is_here, "the world's own Lily may come back")
	else:
		net()._peer.set_timeout(8, 500, 1500)
		ok(await until(func() -> bool: return not net().joined, 30.0), "notices that the line is gone")
		ok(player() != null and not player().is_dead(), "and plays on")
		tell("lost")
		ok(await until(func() -> bool: return net().joined, 60.0), "is back in the host's world")
		await see()
		tell("back")
		await hear("closed")
		ok(await until(func() -> bool: return net().role == Net.Role.ALONE, 10.0), "told that the world was closed: %s" % net().news)
		ok(await until(func() -> bool: return WorldTime.shift == 0.0, 30.0), "under their own sky again")
	ok(PlayerData.gold == gold and SaveGame.load_game(SaveGame.slot), "the save is whole")
	ok(SaveGame.char_name == ("Kael" if me == "host" else "Lily") and int(SaveGame.extra.clock.minutes) / 1440 in ([8, 9] if me == "host" else [0]), "with its own name and calendar (minute %d)" % int(SaveGame.extra.clock.minutes))
