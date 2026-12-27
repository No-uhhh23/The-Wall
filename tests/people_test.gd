extends SceneTree
## The people system (scripts/people/): reactions by personality, ripples
## through friends and rivals, quarrels, every personal scene, joining and
## refusing, gifts, thefts and grudges, voices, save/load, then the regulars
## in the outpost (spawned, talking, a quarrel in person) and a crossing with
## a companion (party rules, an ambush by a foe, a loyal friend keeping your
## pack when you fall).
## Headless (about 2-3 minutes):
##   godot --headless --path . --script res://tests/people_test.gd -- --no-mobs [--quick]

var _fail := 0
var P: Node   # the People autoload (fetched at run time: --script compiles without autoload names)


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _click_until(dlg: DialogueBox, done: Callable, pick := 0, limit := 60.0) -> int:
	var lines := 0
	var t := 0.0
	while t < limit and not done.call():
		if dlg and dlg.is_open:
			if dlg._waiting_choice:
				dlg._picked.emit(mini(pick, dlg._choices.get_child_count() - 1))
			else:
				dlg._finish_typing()
				dlg._advanced.emit()
				lines += 1
		await _wait(0.05)
		t += 0.05
	return lines


func _run() -> void:
	P = root.get_node("People")
	SaveGame.new_game("metal", "male")
	SaveGame.mark_intro_done()
	SaveGame.loaded = true
	PlayerData.started = false
	PlayerData.ensure_started()
	P.reset()

	# ------------------------------------------------ personality
	_check(P.reaction("grenn", "ruthless") > 0.5, "Grenn likes ruthless deeds (%.2f)" % P.reaction("grenn", "ruthless"))
	_check(P.reaction("ottoline", "ruthless") < -0.5, "Ottoline hates them (%.2f)" % P.reaction("ottoline", "ruthless"))
	_check(P.reaction("kes", "coin") > P.reaction("dorran", "coin"), "Kes likes coin more than Dorran does")
	var g0: int = P.affinity("grenn")
	var o0: int = P.affinity("ottoline")
	P.reputation("ruthless", 10.0)
	_check(P.affinity("grenn") > g0 and P.affinity("ottoline") < o0, "word of a killing: Grenn warms (%d), Ottoline cools (%d)" % [P.affinity("grenn"), P.affinity("ottoline")])

	# ------------------------------------------------ ripples and quarrels
	P.reset()
	var before := {}
	for k in ["ardan", "grenn", "dorran", "seraphine", "tam"]:
		before[k] = P.affinity(k)
	P.talks["ardan"] = 1
	P.talks["grenn"] = 1
	_check(P.disputes_for("ardan").has("ardan_grenn"), "Ardan and Grenn's quarrel is open once you've met both")
	var reply: Array = P.resolve_dispute("ardan_grenn", "a")
	_check(reply.size() == 2, "both sides answer the ruling")
	_check(P.affinity("ardan") > before.ardan and P.affinity("grenn") < before.grenn, "siding with Ardan: Ardan %d -> %d, Grenn %d -> %d" % [before.ardan, P.affinity("ardan"), before.grenn, P.affinity("grenn")])
	_check(P.affinity("dorran") > before.dorran, "Ardan's friend Dorran warms too (%d -> %d)" % [before.dorran, P.affinity("dorran")])
	_check(P.affinity("seraphine") < before.seraphine, "Grenn's friend Seraphine cools (%d -> %d)" % [before.seraphine, P.affinity("seraphine")])
	_check(P.opinion("ardan", "grenn") < -55.0, "the feud deepened (%.0f)" % P.opinion("ardan", "grenn"))
	_check(not P.disputes_for("ardan").has("ardan_grenn"), "a settled quarrel stays settled")
	P.reset()
	P.talks["ardan"] = 1
	P.talks["grenn"] = 1
	_check(P.scenes_for("ardan").has("ardan_1"), "Ardan talks of his brother's sword while the feud lasts")
	P.shift_opinion("ardan", "grenn", 130.0)   # what the quest "sq_corwen" does when the truth is told
	_check(not P.disputes_for("ardan").has("ardan_grenn") and not P.scenes_for("ardan").has("ardan_1"), "nobody quarrels on after they have made it up")

	# ------------------------------------------------ every scene and quarrel resolves
	var bad := []
	for id in PeopleLines.SCENES:
		var s: Dictionary = PeopleLines.SCENES[id]
		for i in s.options.size():
			P.reset()
			PlayerData.gold = 500
			var r: Array = P.resolve_scene(id, i)
			for l in r:
				if not (l is Array and l.size() == 2) or "@" in str(l[0]):
					bad.append("%s/%d" % [id, i])
			for k in s.options[i].get("fx", {}):
				if k != "@" and not PeopleRoster.has(k):
					bad.append("%s fx key %s" % [id, k])
	_check(bad.is_empty(), "all %d personal scenes resolve cleanly %s" % [PeopleLines.SCENES.size(), bad])
	bad.clear()
	for id in PeopleLines.DISPUTES:
		for side in ["a", "b", "peace"]:
			P.reset()
			PlayerData.gold = 500
			var r: Array = P.resolve_dispute(id, side)
			if r.size() != 2:
				bad.append(id + "/" + side)
	_check(bad.is_empty(), "all %d quarrels resolve every way %s" % [PeopleLines.DISPUTES.size(), bad])
	_check(PeopleRoster.feuds().size() == 7, "seven feuds in the roster (%d)" % PeopleRoster.feuds().size())

	# ------------------------------------------------ talking
	P.reset()
	bad.clear()
	for k in PeopleRoster.keys():
		for v in [-80, -20, 0, 20, 70]:
			P.aff[k] = float(v)
			var gline: String = PeopleMind.greeting(P, k)
			if gline.strip_edges() == "" or "{" in gline:
				bad.append("%s greet %d" % [k, v])
		for l in PeopleMind.chat(P, k):
			if "{" in str(l[1]):
				bad.append(k + " chat")
		for o in PeopleRoster.REGULARS:
			if o != k and "{" in PeopleMind.opinion_line(P, k, o):
				bad.append(k + " on " + o)
	_check(bad.is_empty(), "greetings, chat and gossip for everyone at every tier %s" % [bad.slice(0, 5)])
	P.reset()
	P.change("ardan", 10.0, "brave")
	_check(PeopleMind.memory_line(P, "ardan") != "", "Ardan remembers what you did")
	print("  Ardan says: " + PeopleMind.greeting(P, "ardan"))
	print("  Grenn on Ardan: " + PeopleMind.opinion_line(P, "grenn", "ardan"))

	# ------------------------------------------------ joining
	P.reset()
	_check(P.ask_to_join("ardan") != "", "a stranger won't cross with you")
	P.aff["ardan"] = 40.0
	P.aff["grenn"] = 40.0
	P.aff["wren"] = 40.0
	P.away.clear()
	WorldTime.set_time(WorldTime.day(), 10.0)
	_check(P.ask_to_join("ardan") == "", "a friend will")
	var no: String = P.ask_to_join("grenn")
	_check(no.contains("Ardan"), "Grenn won't walk with Ardan: \"%s\"" % no)
	_check(P.ask_to_join("wren") == "", "Wren joins too")
	P.aff["tam"] = 40.0
	_check(P.ask_to_join("tam") == PeopleLines.INVITE.full, "two companions is the limit")
	P.change("wren", -60.0, "betrayed")
	_check(not P.in_party("wren"), "a companion who turns against you leaves the party")

	# ------------------------------------------------ betrayal and theft
	P.reset()
	P.aff["kes"] = 30.0
	P.aff["ardan"] = 30.0
	_check(P.betrayal_chance("kes") > P.betrayal_chance("ardan") + 0.2, "Kes is likelier to take your pack than Ardan (%.2f vs %.2f)" % [P.betrayal_chance("kes"), P.betrayal_chance("ardan")])
	P.aff["kes"] = -60.0
	PlayerData.bag.clear()
	PlayerData.add_item(&"relic_shard" if PlayerData.item(&"relic_shard").size() > 0 else &"cinder_ore", 1)
	SaveGame.extra.erase("stash")
	var gold0 := PlayerData.gold
	var bag0 := PlayerData.bag.size()
	var text: String = P.try_theft("kes")
	print("  " + text.replace("\n", " / "))
	_check(text.contains("Kes"), "a greedy foe robs you in the night")
	_check(PlayerData.bag.size() < bag0 or PlayerData.gold < gold0, "something really went")
	_check(not Combat.grudge_against("Kestrel Marrow").is_empty(), "and you can duel her to win it back")
	var d: Dictionary = P.to_dict()
	var pd := PlayerData.to_dict()
	P.reset()
	PlayerData.from_dict(pd)
	P._from_dict(d)
	_check(P.affinity("kes") == -60 and P._has_open_theft("kes"), "bonds and thefts survive save and load")

	# ------------------------------------------------ gifts and peace
	P.reset()
	PlayerData.bag.clear()
	PlayerData.add_item(&"cinder_ore", 2)
	var m0: int = P.affinity("madge")
	P.give_gift("madge", 0)
	_check(P.affinity("madge") > m0, "a gift warms Madge (%d -> %d)" % [m0, P.affinity("madge")])
	P.aff["grenn"] = -50.0
	PlayerData.gold = 1000
	var price: int = P.peace_price("grenn")
	_check(price > 0 and P.make_peace("grenn") and not P.is_foe("grenn"), "peace with a foe has a price (%d gold)" % price)

	# ------------------------------------------------ voices
	_check(PeopleVoice.MODES == ["spoken", "off"], "no made-up babble: a line nobody recorded is silent")
	var other := PeopleRoster.voice_for("Some Stranger")
	_check(other.f0 > 0.0 and PeopleRoster.voice_for("Some Stranger").f0 == other.f0, "strangers get a voice too, always the same one")
	_check(PeopleRoster.key_for_name("Warden Hask") == "hask" and PeopleRoster.key_for_name("Ardan Vey") == "ardan", "story names map to people")

	# ------------------------------------------------ story choices
	P.reset()
	var q0: int = P.affinity("quillon")
	var mo0: int = P.affinity("mordecai")
	P._on_story_choice(&"pay_quillon", &"threaten", {"quillon": -1, "maren": 1})
	_check(P.affinity("quillon") < q0 and P.affinity("mordecai") < mo0, "a story choice against Quillon also cools his friend Mordecai")

	if "--quick" in OS.get_cmdline_user_args():
		_finish()
		return

	# ------------------------------------------------ the outpost
	P.reset()
	PlayerData.gold = 300
	WorldTime.set_time(2, 10.0)
	change_scene_to_file("res://scenes/main.tscn")
	var po: Node = null
	var t := 0.0
	while t < 90.0:
		await _wait(0.5)
		t += 0.5
		if current_scene and current_scene.get_node_or_null("PeopleOutpost") and current_scene.get_node("PeopleOutpost").npcs.size() > 0:
			po = current_scene.get_node("PeopleOutpost")
			break
	_check(po != null, "the regulars are in the outpost (%.0fs)" % t)
	if po == null:
		_finish()
		return
	await _wait(1.0)
	_check(po.npcs.size() == 12, "all twelve are home on a quiet day (%d)" % po.npcs.size())
	var hosts: Node = po.hosts
	hosts.player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var ardan: Node3D = po.npcs["ardan"]
	_check(Combat.combatant_of(ardan).weapon.kind == "greatsword", "Ardan carries his greatsword")
	# Talk: say hello, ask how things are, goodbye.
	hosts.player.global_position = ardan.global_position + Vector3(1.5, 0.3, 0)
	await _wait(0.5)
	var picks := [1, 99]   # "How are things?" (after his scene option), then the last (Goodbye)
	po._talk("ardan")
	var tt := 0.0
	var spoke := []
	hosts.dialogue.line_shown.connect(func(w, s): spoke.append([w, s]))
	while tt < 20.0 and po._busy:
		if hosts.dialogue.is_open:
			if hosts.dialogue._waiting_choice:
				var n: int = hosts.dialogue._choices.get_child_count()
				hosts.dialogue._picked.emit(mini(picks.pop_front() if not picks.is_empty() else 99, n - 1))
			else:
				hosts.dialogue._finish_typing()
				hosts.dialogue._advanced.emit()
		await _wait(0.05)
		tt += 0.05
	_check(not po._busy and spoke.size() >= 2, "a conversation with Ardan (%d lines)" % spoke.size())
	for s in spoke.slice(0, 4):
		print("    %s: %s" % s)
	_check(P.talks.get("ardan", 0) >= 1, "he remembers you've talked")
	# A quarrel in person.
	P.talks["grenn"] = 1
	var grenn: Node3D = po.npcs["grenn"]
	hosts.player.global_position = grenn.global_position + Vector3(1.5, 0.3, 0)
	po._talking_to = "grenn"
	po._busy = true
	var a0: int = P.affinity("ardan")
	po._dispute("ardan_grenn")
	await _click_until(hosts.dialogue, func() -> bool: return P.scenes_done.has("ardan_grenn"), 1)
	po._busy = false
	_check(P.scenes_done.get("ardan_grenn", "") == "b" and P.affinity("ardan") < a0, "sided with Grenn in person: Ardan %d -> %d" % [a0, P.affinity("ardan")])
	# Barks and the routine.
	po._say_over("pell", "Ho there!")
	await _wait(0.2)
	_check(String(load("res://scripts/people/people_hud.gd").last_caption).begins_with(po.npcs["pell"].display_name), "a caption for what Pell says")
	WorldTime.set_time(2, 23.9)
	# They really walk there now, down streets and stairs.
	for i in 140:
		po._routine()
		await _wait(0.5)
		if po.npcs.values().filter(func(n): return not n.visible).size() >= 3:
			break
	var hidden: int = po.npcs.values().filter(func(n): return not n.visible).size()
	_check(hidden >= 3, "at midnight people head off to bed (%d gone in)" % hidden)
	WorldTime.set_time(3, 9.0)
	po._routine()
	await _wait(0.5)
	_check(po.npcs.values().all(func(n): return n.visible), "and come out in the morning")

	# ------------------------------------------------ a crossing
	P.party.clear()
	P.aff["ardan"] = 70.0
	P.aff["grenn"] = -70.0
	P.away.clear()
	_check(P.ask_to_join("ardan") == "", "Ardan joins for a crossing")
	BeyondTravel.enter(self, &"verdant_gate")
	var pb: Node = null
	# Real seconds: the land loads on threads, and with --fixed-fps game time runs far ahead of them.
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 240000:
		await _wait(0.5)
		if current_scene and current_scene.get_node_or_null("PeopleBeyond") and current_scene.get_node("PeopleBeyond").player != null:
			pb = current_scene.get_node("PeopleBeyond")
			break
	print("  beyond %s after %.0f s" % ["ready" if pb else "NOT ready", (Time.get_ticks_msec() - began) / 1000.0])
	_check(pb != null and pb.companions.has("ardan"), "Ardan crossed with you")
	if pb == null or not pb.companions.has("ardan"):
		_finish()
		return
	var comp: Node3D = pb.companions["ardan"]
	var me: Node3D = pb.player
	me.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	_check(not Combat.can_harm(comp, me) and not Combat.can_harm(me, comp), "companions can't hurt each other")
	me.global_position += Vector3(-12, 2, 0)   # the way home is 12 m behind you
	await _wait(4.0)
	_check(comp.global_position.distance_to(me.global_position) < 9.0, "Ardan follows you (%.1f m)" % comp.global_position.distance_to(me.global_position))
	# The foe who follows you through.
	pb._ambush_key = "grenn"
	pb._ambush()
	await _wait(1.5)
	var foe := current_scene.get_node_or_null("Regular_grenn")
	_check(foe != null and foe.get_node("NpcCombatBrain").target == me, "Grenn followed you through the Wall and is coming for you")
	await _wait(3.0)
	_check(comp.get_node("NpcCombatBrain").target == foe, "Ardan steps in against him")
	# You fall: loyal Ardan keeps your pack.
	PlayerData.add_item(&"cinder_ore", 3)
	PlayerData.gold = 77
	if foe:
		foe.queue_free()
	await _wait(0.3)
	Combat.health_of(me).health = 1.0
	Combat.deal_damage(null, me, 500.0, {})
	await _wait(2.5)
	_check(P.held_packs.has("ardan") and int(P.held_packs.ardan.gold) == 77, "Ardan picked up your pack to carry home")
	_finish()


func _finish() -> void:
	print("\n%s: %d failure%s" % ["OK" if _fail == 0 else "FAILED", _fail, "" if _fail == 1 else "s"])
	quit(1 if _fail > 0 else 0)
