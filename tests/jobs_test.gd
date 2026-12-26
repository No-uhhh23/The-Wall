extends SceneTree
## The notice board's three jobs a day over 60 days, for heroes of level 1, 3, 6 and 12 with matching gates open: one
## fit for you, one harder, one a dare, never the same twice running, and kept through saving. Side quests ask for a
## level at which their creatures can be fought. Old saves keep what they had. Seconds:
##   godot --headless --path . --script res://tests/jobs_test.gd [-- --list]

const HEROES := {1: [], 3: ["stonehorn_rise"], 6: ["stonehorn_rise", "frostpeak_ledge", "verdant_gate"],
	12: ["stonehorn_rise", "frostpeak_ledge", "verdant_gate", "deepwood_hollow", "cinder_hollow", "highcrag_pass", "sunscar_mesa"]}
const DAYS := 60

var fails := 0


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var sq: Node = root.get_node("SideQuests")
	var list := "--list" in OS.get_cmdline_user_args()
	for level: int in HEROES:
		SaveGame.new_game("metal", "male")
		root.get_node("Journey").finish_intro()
		PlayerData._start_fresh(0)
		PlayerData.started = true
		PlayerData.level = level
		for g: String in HEROES[level]:
			GateLocks.mark(StringName(g), "open")
		var before: Array = []
		var none := 0
		var twice := 0
		var stale := 0
		var pays_less := 0
		var past := 0
		var kinds := {}
		var alone := 0
		for day in range(2, 2 + DAYS):
			var ids: Array = sq.Contracts.pick(day, before)
			var how: Array = ids.map(func(id: StringName) -> int: return int(sq.danger(id).level))
			none += int(absi(how[0] - level) > 1)
			stale += int(how[1] <= how[0] or how[2] < how[1])
			twice += ids.filter(func(id: StringName) -> bool: return before.any(func(b: StringName) -> bool: return sq.def(b).title == sq.def(id).title and sq.def(b).place == sq.def(id).place)).size()
			pays_less += int(sq.rewards(ids[2]).gold <= sq.rewards(ids[1]).gold or sq.rewards(ids[1]).gold <= sq.rewards(ids[0]).gold)
			alone += int(level >= 12 and int(sq.def(ids[2]).steps[0].n) != 2)
			past += int(level == 1 and how[0] >= 3)
			for id: StringName in ids:
				kinds["%s, %s" % [sq.def(id).title, sq.def(id).place]] = true
				if list and day < 7:
					print("      day %d  %-34s %-18s %4d gold  %s. %s" % [day, sq.def(id).title, sq.def(id).place, sq.rewards(id).gold, QuestDanger.words(sq.danger(id)), QuestDanger.road(sq.danger(id))])
			before = ids
		ok(none == 0, "level %d: every day a job within one level (%d days without)" % [level, none])
		ok(stale == 0, "level %d: the second is harder than the first, the third no easier (%d days not)" % [level, stale])
		ok(twice == 0, "level %d: nothing two days running (%d)" % [level, twice])
		ok(pays_less == 0, "level %d: harder pays more (%d days not)" % [level, pays_less])
		ok(past == 0, "level %d: the fit one never leads past anything stronger" % level)
		ok(alone == 0, "level %d: the dare is two of them together from level 12 on (%d days not)" % [level, alone])
		print("      %d different jobs in %d days" % [kinds.size(), DAYS])
	# What a new hero may take on their first free day.
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	var fair: Array = []
	for id: StringName in sq.Data.QUESTS.keys() + sq.jobs():
		if sq.can_offer(id) and (sq.danger(id).is_empty() or sq.danger(id).level <= 2):
			fair.append(sq.def(id).title)
	ok(fair.size() >= 2, "level 1 can win: %s" % ", ".join(fair))
	# Nothing asks for a hero its creatures would kill, and nothing waits for a quest that can't be had.
	for id: StringName in sq.Data.QUESTS.keys() + sq.Bounty.ROGUES.keys().map(sq.Bounty.quest_id):
		var need := int(sq.def(id).get("need", {}).get("level", 1))
		PlayerData.level = need
		var d: Dictionary = sq.danger(id)
		if list:
			print("      %-14s from level %2d: %s" % [id, need, QuestDanger.words(d) if not d.is_empty() else "in town"])
		ok(d.is_empty() or int(d.level) <= need + QuestDanger.HARD + (QuestDanger.ELITE if d.level < 6 else 0), "%s from level %d meets level %s" % [id, need, d.get("level", "none")])
		var after := StringName(sq.def(id).get("need", {}).get("after", &""))
		ok(after == &"" or int(sq.def(after).get("need", {}).get("level", 1)) <= need, "%s can follow %s" % [id, after])
	# Sable, the first poster: a new hero can take it, and whoever took it before she moved finds her where she was.
	PlayerData.level = 1
	var sable: StringName = sq.Bounty.quest_id("sable")
	var there: Dictionary = sq.danger(sable)
	print("      Sable: %s. %s" % [QuestDanger.words(there), QuestDanger.road(there)])
	ok(sq.unlocked(sable) and int(there.level) <= 2, "a level 1 hero can take the first poster")
	sq.accept(sable)
	ok(sq.def(sable).place == "Stonehorn Rise", "taken now, she waits at Stonehorn Rise")
	sq.book().q[String(sable)].erase("moved")
	ok(sq.def(sable).place == "Deepwood Hollow" and sq.def(sable).steps[0].site.spawn == &"deepwood_hollow", "taken before, she stays in Deepwood Hollow")
	sq.book().q.erase(String(sable))
	# Drawn once: a level, a gate, a save and a load change nothing.
	PlayerData.level = 1
	var today: Array = sq.jobs()
	PlayerData.level = 9
	GateLocks.mark(&"amber_meadow", "open")
	var t := Time.get_ticks_usec()
	sq.Contracts.pick(3, today)
	print("      drawing a day's jobs takes %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	ok(sq.jobs() == today, "a level and a gate later the same three hang there")
	var kept: Dictionary = str_to_var(var_to_str(root.get_node("Journey").flags["side"]))
	root.get_node("Journey").flags["side"] = kept
	ok(sq.jobs() == today, "and after saving and loading")
	# A save from before, with three of the old jobs running.
	root.get_node("Journey").flags["side"] = {"q": {}, "no": {}, "fates": {}, "back": []}
	var old: Array = sq.Contracts.ids(12)
	for id: StringName in old:
		sq.accept(id)
	sq._defs.clear()
	sq._tidy()
	ok(old.all(func(id: StringName) -> bool: return sq.is_active(id) and not sq.def(id).is_empty() and not PlayerData.get_quest(id).is_empty()), "an older save keeps its three jobs: %s" % ", ".join(old.map(func(id: StringName) -> String: return "%s at %s" % [sq.def(id).title, sq.def(id).place])))
	print("jobs: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())
