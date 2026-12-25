extends SceneTree
## Plays Act I of the main questline end to end without a person: starts
## after "A Bed for the Night", talks to everyone, crosses to the camp, the
## Beacon and the player's crown castle (teleporting between places), kills
## the story guardians, picks things up, and checks the Act I finale.
## Then Act II and Act III the same way (skip them with --act1, or Act III
## alone with --act2). Act III loses the Claim once, then wins it, and takes
## the third ending ("The Long Way Home").
## Pick the ending with --ending=dawn|warden|home (default home).
## Headless (about 8 minutes; the first run also builds the beyond terrain cache):
##   godot --headless --path . --script res://tests/story_test.gd -- --no-mobs

var _fail := 0
var J: Node
var MQ: Script   # MainQuest, loaded at run time (it uses the Journey autoload)


func _initialize() -> void:
	_run.call_deferred()


## Where you can walk up to them: not on top of the Beacon or of a gate.
func _on_the_ground(sb: Node, who: Node3D) -> void:
	var up: float = who.global_position.y - sb.gen.height_at(who.global_position.x, who.global_position.z)
	_check(absf(up) < 1.2, "%s stands on the ground (%.1f m above it)" % [who.name, up])


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


## Clicks through any dialogue (first choice) until `done` returns true.
func _click_until(dlg: DialogueBox, done: Callable, limit := 120.0, choice := 0) -> int:
	var lines := 0
	var t := 0.0
	while t < limit and not done.call():
		if dlg and dlg.is_open:
			if dlg._waiting_choice:
				dlg._picked.emit(clampi(choice, 0, maxi(dlg._choices.get_child_count() - 1, 0)))
			else:
				dlg._finish_typing()
				dlg._advanced.emit()
				lines += 1
		await _wait(0.05)
		t += 0.05
	return lines


func _step() -> String:
	var c: Dictionary = MQ.current()
	return "" if c.is_empty() else String(c["key"])


func _talk(story: Node, npc: String) -> int:
	var hosts: Node = story.hosts
	for i in 120:   # the bell for a sleeper may still be ringing; a player could not talk either
		if not story._busy:
			break
		await _wait(0.25)
	hosts.player.global_position = story.npc_position(npc) + Vector3(1.6, 0.4, 0)
	await _wait(0.6)
	# Odric may have his own word first (OutpostHosts.welcome_home); a player would hear him out too
	await _click_until(hosts.dialogue, func() -> bool: return not hosts._busy and not hosts.dialogue.is_open)
	story._talk(npc)
	await process_frame
	return await _click_until(hosts.dialogue, func() -> bool: return not story._busy and not hosts.dialogue.is_open)


## The loading screen ignores a scene change while it is still busy with the
## last one, so wait for it first.
func _loading_idle() -> void:
	var l := root.get_node_or_null(^"Loading")
	var t := 0.0
	while l != null and bool(l.get("busy")) and t < 30.0:
		await _wait(0.2)
		t += 0.2


func _outpost() -> Node:
	await _loading_idle()
	var old := current_scene
	BeyondTravel.return_to_outpost(self)
	var t := 0.0
	while t < 60.0 and (current_scene == old or current_scene == null or current_scene.get_node_or_null("StoryOutpost") == null or current_scene.get_node("StoryOutpost").maren == null):
		await _wait(0.25)
		t += 0.25
	await _wait(1.0)
	await _loading_idle()
	return current_scene.get_node("StoryOutpost")


func _beyond(spawn: StringName) -> Node:
	await _loading_idle()
	var old := current_scene
	BeyondTravel.enter(self, spawn)
	var t := 0.0
	while t < 240.0 and (current_scene == old or current_scene == null or current_scene.get_node_or_null("StoryBeyond") == null or current_scene.get_node("StoryBeyond").player == null or current_scene.get_node("StoryBeyond")._sites.is_empty()):
		await _wait(0.5)
		t += 0.5
	print("  beyond ready at %s after %.0fs" % [spawn, t])
	var combat: Script = load("res://scripts/combat/combat.gd")
	# Roaming adventurers (PvP NPCs) still spawn with --no-mobs and sometimes kill
	# the bot, which sends it home mid-step. The bot can't fight back, so it is
	# untouchable; the Claim turns this off to lose its first duel.
	var sbn: Node = current_scene.get_node("StoryBeyond")
	if combat.health_of(sbn.player):
		combat.health_of(sbn.player).invulnerable = true
	combat.events.killed.connect(func(victim: Node, killer: Node) -> void:
		if combat.is_local_player(victim):
			print("  the bot was killed by ", combat.display_name_of(killer) if killer else "the land", " during ", _step()))
	return current_scene.get_node("StoryBeyond")


## Puts the player at a site and kills story guardians until the step moves on.
func _fight(sb: Node, site: String, key: String) -> int:
	var kills := 0
	var t := 0.0
	while t < 60.0 and _step() == key:
		sb.player.global_position = sb.site_position(site) + Vector3(0, 1.0, 0)
		await _wait(0.5)
		t += 0.5
		for m in sb._guards.duplicate():
			if is_instance_valid(m) and not m.is_dead():
				m.take_damage(99999.0, sb.player, {})
				kills += 1
	return kills


## --ending=dawn|warden|home picks the Beacon ending (default home, the one
## that needs the Sleeper's trust). Run all three to cover every ending.
func _ending_arg() -> StringName:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ending="):
			return StringName(a.trim_prefix("--ending="))
	return &"home"


func _run() -> void:
	J = root.get_node("Journey")
	MQ = load("res://scripts/story/main_quest.gd")
	SaveGame.new_game("water", "female")
	PlayerChoice.class_id = "water"
	J.reset_for_new_game()
	SaveGame.mark_intro_done()
	# Finish "A Bed for the Night" the quick way.
	J.start_quest(J.QUEST)
	for s in ["rest", "cross", "loot", "return", "sell", "pay"]:
		J.complete_step(J.QUEST, s)
	_check(J.quests[String(J.QUEST)]["state"] == "done", "first quest done")
	_check(_step() == "mq1_dimming_shard/talk_maren", "main questline starts after it (%s)" % _step())
	if "--pass" in OS.get_cmdline_user_args():
		for i in 200:
			if _step() == "mq10_highcrag/ask_hask":
				break
			var now: Dictionary = MQ.current()
			J.complete_step(StringName(now["quest"]), String(now["step"]["id"]))
			await process_frame
		_check(_step() == "mq10_highcrag/ask_hask", "went straight to the third act's pass")
		J.story_choice.connect(func(id: StringName, pick: StringName, _sway: Dictionary) -> void: choices_seen.append("%s=%s" % [id, pick]))
		MQ.choose(&"sleeper_promise", &"promised", {})
		J.flags["act1_done"] = true
		await _to_the_end(await _outpost())
		print("story_test: %s (%d failures)" % ["OK" if _fail == 0 else "FAILED", _fail])
		OS.kill(OS.get_process_id())
	_check(MQ.crown()["castle"] == "Hollowmere Keep", "Tidebound follows the Crown of the Mere")
	_check(PlayerData.get_quest(&"mq1_dimming_shard").get("category", "") == "main", "chapter 1 in the menus' quest log")
	var shaft: String = MQ.shaft_for(&"glasswind_steppe")
	_check(shaft in load("res://scripts/outpost/outpost_builder.gd").SHAFT_NAMES, "Hask's shaft is a real shaft (%s)" % shaft)
	var texts := []
	for q in J.quests.values():
		texts.append(q["summary"])
		for st in q["steps"]:
			texts.append(st["text"])
	_check(not "{" in "".join(texts), "no unfilled {tokens} in quest texts")

	# ------------------------------------------------ Chapter 1, outpost
	var story := await _outpost()
	var hosts: Node = story.hosts
	_check(is_instance_valid(story.maren) and is_instance_valid(story.hask), "Maren and Hask are in the outpost")
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.0)
	var wt = hosts._waypoint_target
	_check(wt != null, "waypoint shows")
	hosts.player.global_position = story.npc_position("maren") + Vector3(1.4, 0.4, 0)
	await _wait(0.5)
	_check("Maren" in Notices.asking(), "E prompt at Maren: '%s'" % Notices.asking())
	var n := await _talk(story, "maren")
	_check(_step() == "mq1_dimming_shard/ask_hask", "talked to Maren (%d lines)" % n)
	n = await _talk(story, "hask")
	_check(_step() == "mq1_dimming_shard/find_camp", "talked to Hask (%d lines)" % n)
	await _wait(1.0)
	wt = hosts._waypoint_target
	var trail: Vector3 = story._trail_start(&"glasswind_steppe")
	# Hask stands by the ring road, so the marker may already have moved on to the shaft mouth.
	var mouth: Vector3 = story._outpost_builder().return_point(&"glasswind_steppe").get("mouth", trail)
	_check(wt is Vector3 and ((wt as Vector3).distance_to(trail) < 1.0 or Vector2(wt.x, wt.z).distance_to(Vector2(mouth.x, mouth.z)) < 3.0) and trail.z < -180.0,
		"waypoint at the shaft trail or mouth (%s; trail %s, mouth %s)" % [wt, trail, mouth])

	# ------------------------------------------------ Chapter 1, beyond
	var sb := await _beyond(&"glasswind_steppe")
	_check(sb.player != null, "beyond scene has the story")
	var camp: Vector3 = sb.site_position("camp")
	_check(camp != Vector3.ZERO and camp.distance_to(sb.player.global_position) < 600.0, "camp is near the Glasswind shaft (%.0f m)" % camp.distance_to(sb.player.global_position))
	sb.player.global_position = camp + Vector3(0, 1.0, 0)
	await _wait(1.0)
	_check(_step() == "mq1_dimming_shard/clear_camp", "found the camp")
	_check(sb.get_node_or_null("LostCamp") != null, "camp props built")
	var kills := await _fight(sb, "camp", "mq1_dimming_shard/clear_camp")
	_check(_step() == "mq1_dimming_shard/search_camp" and kills == 4, "cleared the camp (%d kills)" % kills)
	sb.player.global_position = camp + Vector3(12, 1.0, 0)
	await _wait(1.0)
	_check(is_instance_valid(sb._pickup), "journal glows at the camp")
	await _wait(2.0)
	sb.player.global_position = sb._pickup.global_position + Vector3(0, 0.5, 0)
	n = await _click_until(sb.dialogue, func() -> bool: return _step() != "mq1_dimming_shard/search_camp" and not sb.dialogue.is_open, 40.0)
	_check(PlayerData.count_of(&"unlit_lantern") == 1 and PlayerData.count_of(&"wicks_journal") == 1, "took the lantern and journal (%d lines)" % n)
	_check(_step() == "mq1_dimming_shard/report_maren", "next: report to Maren")
	# Dying keeps quest items.
	PlayerData.add_item(&"cinder_ore", 2)
	var pack: Dictionary = load("res://scripts/combat/combat.gd").take_all_loot(sb.player)
	_check(PlayerData.count_of(&"unlit_lantern") == 1 and PlayerData.count_of(&"cinder_ore") == 0 and pack.items.size() >= 1, "death drops loot but keeps quest items")

	# ------------------------------------------------ back home, Chapter 2
	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var gold0: int = PlayerData.gold
	n = await _talk(story, "maren")
	_check(J.quests["mq1_dimming_shard"]["state"] == "done" and PlayerData.gold >= gold0 + 40, "chapter 1 done, reward paid (gold %d -> %d)" % [gold0, PlayerData.gold])
	_check(PlayerData.count_of(&"wicks_journal") == 0, "Maren keeps the journal")
	_check(_step() == "mq2_wall_remembers/show_ilse", "chapter 2 starts (%s)" % _step())
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	n = await _talk(story, "ilse")
	_check(_step() == "mq2_wall_remembers/reach_beacon", "Ilse read the lantern (%d lines)" % n)

	sb = await _beyond(&"glasswind_steppe")
	var beacon: Vector3 = sb.site_position("beacon")
	_check(beacon.distance_to(Vector3(-80, beacon.y, -120)) < 200.0, "Beacon found (%s)" % beacon)
	sb.player.global_position = sb._ground(beacon + Vector3(40, 0, 0)) + Vector3(0, 1.0, 0)
	var t := 0.0
	while t < 90.0 and _step() == "mq2_wall_remembers/reach_beacon":
		await _click_until(sb.dialogue, func() -> bool: return true, 0.1)
		if sb.dialogue.is_open:
			sb.dialogue._finish_typing()
			sb.dialogue._advanced.emit()
		await _wait(0.2)
		t += 0.2
	print("  vision took %.0fs" % t)
	_check(_step() == "mq2_wall_remembers/defend_beacon", "saw the vision at the Beacon")
	kills = await _fight(sb, "beacon", "mq2_wall_remembers/defend_beacon")
	_check(_step() == "mq2_wall_remembers/tell_odric" and kills == 5, "held the Beacon (%d kills)" % kills)
	t = 0.0
	var saw_figure := false
	while t < 12.0:
		saw_figure = saw_figure or sb.get_node_or_null("LanternFigure") != null
		await _wait(0.25)
		t += 0.25
	_check(saw_figure, "the lantern figure appeared on the ridge")

	# ------------------------------------------------ Chapter 3
	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	n = await _talk(story, "odric")
	_check(J.quests["mq2_wall_remembers"]["state"] == "done", "Odric's confession ends chapter 2 (%d lines)" % n)
	_check(_step() == "mq3_wardens_oath/reach_castle", "chapter 3 starts (%s)" % _step())
	_check("Hollowmere Keep" in J.current_step(&"mq3_wardens_oath")["text"], "step names the castle: %s" % J.current_step(&"mq3_wardens_oath")["text"])

	sb = await _beyond(MQ.nearest_spawn(MQ.site_xz("castle")))
	var castle: Vector3 = sb.site_position("castle")
	sb.player.global_position = castle + Vector3(0, 1.0, 0)
	await _wait(1.0)
	_check(_step() == "mq3_wardens_oath/clear_castle", "reached Hollowmere Keep")
	kills = await _fight(sb, "castle", "mq3_wardens_oath/clear_castle")
	_check(_step() == "mq3_wardens_oath/take_sigil" and kills == 6, "cleared the ruins (%d kills)" % kills)
	sb.player.global_position = castle + Vector3(0, 1.0, 9)
	await _wait(1.0)
	_check(is_instance_valid(sb._pickup), "the Sigil glows in the courtyard")
	await _wait(2.0)
	sb.player.global_position = sb._pickup.global_position + Vector3(0, 0.5, 0) if is_instance_valid(sb._pickup) else castle
	await _wait(1.0)
	_check(PlayerData.count_of(&"crown_sigil") == 1 and _step() == "mq3_wardens_oath/show_aurel", "took the Crown Sigil")

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	n = await _talk(story, "aurel")
	_check(PlayerData.count_of(&"sigil_mere") == 1 and PlayerData.count_of(&"crown_sigil") == 0, "Aurel turned it into the Sigil of the Mere")
	_check(PlayerData.item(&"sigil_mere").slot == "amulet", "the Sigil is an amulet")
	n = await _talk(story, "odric")
	await _wait(9.0)
	_check(MQ.act_one_done() and J.quests["mq3_wardens_oath"]["state"] == "done", "Act I finale played (%d lines)" % n)
	_check(is_instance_valid(story._eye), "the Wall's great eye is open")
	_check(String(MQ.current().get("quest", "")) == "mq4_lantern_mirefen", "Act II begins after Act I")
	_check((SaveGame.extra.get("journey", {}) as Dictionary).get("flags", {}).get("act1_done", false), "story flags saved")
	story = await _outpost()
	_check(is_instance_valid(story._eye), "eye stays open after reload")
	if not "--act1" in OS.get_cmdline_user_args():
		await _act_two(story)
	print("story_test: %s (%d failures)" % ["OK" if _fail == 0 else "FAILED", _fail])
	quit(1 if _fail else 0)



# ======================================================================
# Act II

var choices_seen: Array = []


func _kill_lanternbound(sb: Node, key: String) -> int:
	var kills := 0
	var t := 0.0
	while t < 60.0 and _step() == key:
		await _wait(0.5)
		t += 0.5
		for n in sb._rivals.duplicate():
			if is_instance_valid(n) and not load("res://scripts/combat/combat.gd").is_dead(n):
				load("res://scripts/combat/combat.gd").health_of(n).take_damage(99999.0, sb.player, {})
				kills += 1
	return kills


func _kill_boss(sb: Node, key: String) -> String:
	var t := 0.0
	var who := ""
	var site: String = MQ.current()["target"]["site"]
	while t < 60.0 and _step() == key:
		sb.player.global_position = sb.site_position(site) + Vector3(6, 1.5, 0)
		await _wait(0.5)
		t += 0.5
		if is_instance_valid(sb._boss) and not sb._boss.is_dead():
			who = String(sb._boss.display_name)
			sb._boss.take_damage(9999999.0, sb.player, {})
	return who


func _pick(sb: Node, key: String) -> void:
	var t := 0.0
	while t < 20.0 and _step() == key:
		if is_instance_valid(sb._pickup):
			var at: Vector3 = sb._pickup.global_position
			await _wait(0.4)
			sb.player.global_position = at + Vector3(0, 0.5, 0)
		await _wait(0.5)
		t += 0.5


func _act_two(story: Node) -> void:
	J.story_choice.connect(func(id: StringName, pick: StringName, _sway: Dictionary) -> void: choices_seen.append("%s=%s" % [id, pick]))
	var hosts: Node = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	_check(_step() == "mq4_lantern_mirefen/talk_quillon", "Act II starts with Quillon (%s)" % _step())
	PlayerData.add_gold(30)
	var n := await _talk(story, "quillon")
	_check(_step() == "mq4_lantern_mirefen/follow_lights" and "quillon_glass=paid" in choices_seen, "paid Quillon (%d lines, %s)" % [n, choices_seen])
	_check(J.flags.get("choices", {}).get("quillon_glass", "") == "paid", "choice saved in flags")

	var temple: Vector3
	var sb := await _beyond(MQ.nearest_spawn(MQ.site_xz("temple")))
	temple = sb.site_position("temple")
	var t := 0.0
	while t < 40.0 and _step() == "mq4_lantern_mirefen/follow_lights":
		if is_instance_valid(sb._light):
			sb.player.global_position = sb._light.global_position + Vector3(0, 1.0, 0)
		await _wait(0.5)
		t += 0.5
	_check(_step() == "mq4_lantern_mirefen/meet_vesper", "followed 5 lantern lights to the temple (%.0f s)" % t)
	sb.player.global_position = temple + Vector3(0, 1.0, 14)
	await _wait(1.0)
	_check(is_instance_valid(sb._vesper), "Vesper waits at the Drowned Temple")
	sb.player.global_position = sb._vesper.global_position + Vector3(2, 1.0, 2)
	n = await _click_until(sb.dialogue, func() -> bool: return _step() != "mq4_lantern_mirefen/meet_vesper" and not sb.dialogue.is_open, 60.0)
	_check(_step() == "mq4_lantern_mirefen/ambush" and "vesper_offer=listened" in choices_seen, "met Vesper (%d lines)" % n)
	await _wait(1.0)
	var kills := await _kill_lanternbound(sb, "mq4_lantern_mirefen/ambush")
	_check(_step() == "mq4_lantern_mirefen/tell_maren" and kills == 3, "survived the Lanternbound ambush (%d)" % kills)

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "maren")
	_check(_step() == "mq5_gardeners_grief/ask_odric", "chapter 5 starts")
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	await _talk(story, "odric")
	_check(_step() == "mq5_gardeners_grief/reach_grove", "Odric names the sparks")

	sb = await _beyond(MQ.nearest_spawn(MQ.site_xz("lair:rootwarden")))
	sb.player.global_position = sb.site_position("lair:rootwarden") + Vector3(0, 1.5, 0)
	await _wait(1.0)
	_check(_step() == "mq5_gardeners_grief/slay_rootwarden", "reached the Old Root Grove")
	var who := await _kill_boss(sb, "mq5_gardeners_grief/slay_rootwarden")
	_check(_step() == "mq5_gardeners_grief/race_spark", "defeated %s" % who)
	await _wait(1.0)
	_check(sb._rivals.size() == 2, "Lanternbound race for the spark (%d)" % sb._rivals.size())
	await _pick(sb, "mq5_gardeners_grief/race_spark")
	_check(PlayerData.count_of(&"spark_thorn") == 1, "took the Spark of Thorn")

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "maren")   # first choice: give it to the Shrine
	_check(PlayerData.count_of(&"spark_thorn") == 0 and "thorn_spark=shrine" in choices_seen, "gave the Thorn spark to the Shrine")
	_check(_step() == "mq6_ash_and_oath/hear_odric", "chapter 6 starts (%s)" % _step())
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	await _talk(story, "odric")

	sb = await _beyond(MQ.nearest_spawn(MQ.site_xz("caer_vel")))
	sb.player.global_position = sb.site_position("caer_vel") + Vector3(0, 1.0, 8)
	await _wait(1.0)
	await _pick(sb, "mq6_ash_and_oath/take_bridle")
	_check(PlayerData.count_of(&"queens_bridle") == 1, "found the queen's bridle at Caer Vel")
	sb.player.global_position = sb.site_position("lair:ashmaw") + Vector3(0, 1.5, 0)
	await _wait(1.0)
	who = await _kill_boss(sb, "mq6_ash_and_oath/slay_ashmaw")
	_check(_step() == "mq6_ash_and_oath/take_spark", "defeated %s" % who)
	await _pick(sb, "mq6_ash_and_oath/take_spark")
	_check(PlayerData.count_of(&"spark_wyrm") == 1, "took the Spark of the Wyrm")

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "odric")
	_check(_step() == "mq7_frost_dusk_mere/talk_ilse", "chapter 7 starts (%s)" % _step())
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	await _talk(story, "ilse")
	for b in [["hrimgar", "spark_frost"], ["varkhul", "spark_dusk"], ["hollow_king", "spark_mere"]]:
		var key: String = "mq7_frost_dusk_mere/slay_" + b[0]
		sb = await _beyond(MQ.nearest_spawn(MQ.site_xz("lair:" + b[0])))
		who = await _kill_boss(sb, key)
		_check(_step() != key and PlayerData.count_of(StringName(b[1])) == 1, "defeated %s, took %s" % [who, b[1]])
	_check(PlayerData.count_of(&"crown_letters") == 1, "found the crown letters")

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "ilse")
	_check(_step() == "mq8_eyes_open/talk_maren", "chapter 8 starts (%s)" % _step())
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	await _talk(story, "maren")   # stands alone
	await _wait(1.0)
	var combat: Script = load("res://scripts/combat/combat.gd")
	_check(combat.accord_failing, "the Accord fails at night")
	_check(story._raiders.size() > 0, "Lanternbound raid the plaza (%d)" % story._raiders.size())
	t = 0.0
	kills = 0
	while t < 60.0 and _step() == "mq8_eyes_open/hold_shrine":
		await _wait(0.5)
		t += 0.5
		for r in story._raiders.duplicate():
			if is_instance_valid(r) and not combat.is_dead(r):
				combat.health_of(r).take_damage(99999.0, hosts.player, {})
				kills += 1
	_check(_step() == "mq8_eyes_open/face_vesper" and kills == 5, "held the Shrine (%d)" % kills)
	var left := 0
	for c in current_scene.get_children():
		if c is Node3D and String(c.get("display_name") if c.get("display_name") != null else "").ends_with("the Lanternbound") and not combat.is_dead(c):
			left += 1
	_check(left == 0, "no raider fights on afterwards (%d)" % left)
	await _wait(1.0)
	_check(is_instance_valid(story._vesper), "Vesper comes to the Shrine")
	await _talk(story, "vesper")
	_check(not combat.accord_failing and PlayerData.count_of(&"spark_frost") == 0, "Vesper took the Frost spark; the Accord holds again")
	await _talk(story, "odric")
	await _wait(8.0)
	_check(MQ.act_two_done() and _step() == "mq9_titans_ribs/ask_odric", "Act II complete, Act III begins (%s)" % _step())
	if not "--act2" in OS.get_cmdline_user_args():
		await _act_three(story)



# ======================================================================
# Act III

func _act_three(story: Node) -> void:
	var combat: Script = load("res://scripts/combat/combat.gd")
	var hosts: Node = story.hosts
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	var n := await _talk(story, "odric")
	_check(_step() == "mq9_titans_ribs/reach_ribs" and "odric_promise=listened" in choices_seen, "Odric tells what he promised (%d lines)" % n)

	var sb := await _beyond(MQ.nearest_spawn(MQ.site_xz("ribs")))
	var ribs: Vector3 = sb.site_position("ribs")
	sb.player.global_position = ribs + Vector3(0, 2.0, 0)
	await _wait(1.0)
	_check(_step() == "mq9_titans_ribs/read_marks", "reached the Titan's Ribs")
	var t := 0.0
	while t < 40.0 and _step() == "mq9_titans_ribs/read_marks":
		if is_instance_valid(sb._light):
			sb.player.global_position = sb._light.global_position + Vector3(0, 1.0, 0)
		await _wait(0.5)
		t += 0.5
	_check(_step() == "mq9_titans_ribs/hear_bones", "found 3 Warden marks")
	sb.player.global_position = ribs + Vector3(0, 2.0, 0)
	n = await _click_until(sb.dialogue, func() -> bool: return _step() != "mq9_titans_ribs/hear_bones" and not sb._busy, 90.0)
	_check(_step() == "mq9_titans_ribs/watchers" and MQ.sleeper_trusts(), "the bones spoke; promised the Sleeper (%d lines)" % n)
	await _wait(1.0)
	var kills := await _kill_lanternbound(sb, "mq9_titans_ribs/watchers")
	_check(_step() == "mq9_titans_ribs/tell_odric" and kills == 3, "drove off the Lanternbound at the Ribs (%d)" % kills)

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "odric")
	_check(_step() == "mq10_highcrag/ask_hask", "chapter 10 starts (%s)" % _step())
	await _to_the_end(story)


## From the errand to Highcrag Pass on. Alone, two minutes instead of ten: --pass
func _to_the_end(story: Node) -> void:
	var hosts: Node = story.hosts
	var combat: Script = load("res://scripts/combat/combat.gd")
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var sb: Node
	var n := 0
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	await _talk(story, "hask")
	_check(PlayerData.count_of(&"warden_token") == 1 and _step() == "mq10_highcrag/reach_pass", "Hask gives the Warden's token")

	sb = await _beyond(MQ.PASS_SPAWN)
	var pass_pos: Vector3 = sb.site_position("highcrag")
	sb.player.global_position = pass_pos + Vector3(0, 2.0, 12)
	await _wait(1.0)
	_check(_step() == "mq10_highcrag/win_claim", "climbed to Highcrag Pass")
	await _wait(1.0)
	_check(is_instance_valid(sb._claimant), "Vesper waits on the pass as a fighter")
	_on_the_ground(sb, sb._claimant)
	# First Claim: lose it.
	combat.health_of(sb.player).invulnerable = false
	sb.player.global_position = sb._claimant.global_position + Vector3(3, 1.0, 0)
	await _click_until(sb.dialogue, func() -> bool: return not combat.duel_of(sb.player).is_empty(), 60.0)
	_check(combat.are_dueling(sb.player, sb._claimant), "the Claim is a real duel")
	combat.deal_damage(sb._claimant, sb.player, 999999.0, {})
	await _wait(0.5)
	await _click_until(sb.dialogue, func() -> bool: return not sb._busy and not sb.dialogue.is_open, 20.0)
	_check(_step() == "mq10_highcrag/win_claim" and int(J.flags.get("claims_lost", 0)) == 1 and combat.health_of(sb.player).health > 0.0, "lost the first Claim and lived")
	# Rematch: win it.
	combat.health_of(sb.player).heal(99999.0)
	await _wait(10.5)
	sb.player.global_position = sb._claimant.global_position + Vector3(3, 1.0, 0)
	await _click_until(sb.dialogue, func() -> bool: return not combat.duel_of(sb.player).is_empty(), 60.0)
	if is_instance_valid(sb._claimant):
		combat.deal_damage(sb.player, sb._claimant, 999999.0, {})
	await _click_until(sb.dialogue, func() -> bool: return _step() != "mq10_highcrag/win_claim" and not sb._busy, 30.0)
	_check(_step() == "mq10_highcrag/tell_odric" and PlayerData.count_of(&"spark_frost") == 1 and "claim=won" in choices_seen, "won the Claim; the Frost spark is back")

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "odric")
	_check(_step() == "mq11_beacon/talk_maren", "chapter 11 starts (%s)" % _step())
	await _click_until(hosts.dialogue, func() -> bool: return story._announce_queue.is_empty() and not story._busy, 20.0)
	await _talk(story, "maren")
	_check(_step() == "mq11_beacon/reach_beacon", "said goodbye to Maren")

	sb = await _beyond(MQ.nearest_spawn(MQ.site_xz("beacon")))
	var beacon: Vector3 = sb.site_position("beacon")
	sb.player.global_position = beacon + Vector3(0, 2.0, 20)
	await _wait(1.0)
	_check(_step() == "mq11_beacon/choose", "back at the Beacon")
	await _wait(1.0)
	_check(is_instance_valid(sb._vesper), "Vesper waits at the Beacon")
	_on_the_ground(sb, sb._vesper)
	_check(MQ.endings_open().size() == 3, "the third ending is open (the Sleeper trusts you)")
	var want := _ending_arg()
	var pick: int = MQ.endings_open().find(want)
	sb.player.global_position = sb._vesper.global_position + Vector3(2, 1.0, 2)
	n = await _click_until(sb.dialogue, func() -> bool: return _step() != "mq11_beacon/choose" and not sb._busy, 150.0, pick)
	_check(MQ.ending() == want and _step() == "mq11_beacon/go_home", "chose the %s ending (%d lines)" % [want, n])

	story = await _outpost()
	hosts = story.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	await _talk(story, "odric")
	await _wait(12.0)
	_check(MQ.act_three_done() and MQ.current().is_empty() and J.quests["mq11_beacon"]["state"] == "done", "Act III complete, the story is over")
	# Dawn: the woken titan's eye burns gold. Home: calm sea-green. Warden: it sleeps, eye shut.
	var eye_ok := func(st: Node) -> bool: return is_instance_valid(st._eye) != (want == &"warden")
	_check(eye_ok.call(story), "the Wall's eye after the %s ending (open: %s)" % [want, is_instance_valid(story._eye)])
	story = await _outpost()
	_check(eye_ok.call(story) and MQ.ending() == want, "the ending survives a reload")
	n = await _talk(story, "odric")
	_check(n > 0, "Odric has an after-the-story line")
