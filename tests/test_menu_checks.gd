extends Node
## The checks of tests/test_menu_test.gd, which says how to run them.

const Journeys := preload("res://scripts/testing/test_journey.gd")
const Travel := preload("res://scripts/testing/test_travel.gd")

var _bad := 0
var _menu: Node


func ok(good: bool, what: String) -> bool:
	if not good:
		_bad += 1
	if not good or "-v" in OS.get_cmdline_user_args():
		print(("ok    " if good else "FAIL  ") + what)
	return good


func run() -> void:
	if not SaveGame.list().is_empty() or SaveGame.exists(SaveGame.TEST_SLOT):
		print("RESULT: REFUSED, this profile has saves")
		OS.kill(OS.get_process_id())
		return
	var args := OS.get_cmdline_user_args()
	_menu = get_node("/root/Essentials/TestMenu")
	for a in args:
		if a.begins_with("--pictures="):
			await _pictures(a.trim_prefix("--pictures="))
			OS.kill(OS.get_process_id())
			return
	_real_saves()
	_story()
	_side()
	_plays()
	if not "paper" in args:
		await _in_the_game("places" in args)
	print("RESULT: ", "PASS" if _bad == 0 else "FAIL (%d)" % _bad)
	OS.kill(OS.get_process_id())


## Everything on disk that belongs to a real character.
func _files() -> Dictionary:
	var out := {}
	for f in DirAccess.get_files_at("user://"):
		if f.begins_with("save_"):
			out[f] = FileAccess.get_md5("user://" + f)
	return out


var _before := {}


func _real_saves() -> void:
	SaveGame.slot = 0
	SaveGame.new_game("metal", "female", "Real")
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.add_gold(77)
	get_node("/root/Journey").forget()
	get_node("/root/Journey").start_quest(MainQuest.AFTER)
	get_node("/root/Journey").save()
	_before = _files()
	# With a real character in play nothing in the menu does anything.
	Journeys.set_gold(5)
	Journeys.set_level(30)
	Journeys.fit_out()
	Journeys.give(&"hearthbread", 9)
	Journeys.open_gates()
	Journeys.tell_story(&"mq9_titans_ribs", 2)
	Journeys.tell_side(Journeys.side_groups()[0].ids[0], 1)
	_menu.travel.go({"beyond": true, "gate": &"everfall"})
	ok(PlayerData.gold == 77 and PlayerData.level == 1 and not GateLocks.is_open(&"everfall") and not _menu.travel.moving \
			and get_node("/root/Journey").quests.size() == 1 and not get_node("/root/Journey").flags.has("side"), "a real character can't be changed")
	ok(_files() == _before, "and nothing is written to its save")
	_begin("shadow")
	ok(SaveGame.in_test() and SaveGame.list().size() == 1 and SaveGame.latest_slot() == 0 and SaveGame.first_free_slot() == 1, "the test journey is in no list, and Continue never finds it")
	ok(FileAccess.file_exists("user://test_journey.cfg") and PlayerData.gold == 0 and PlayerData.level == 1, "it has a file of its own and starts afresh")


## What GameFlow.begin_test_journey does, without going anywhere.
func _begin(cls: String) -> void:
	var j := get_node("/root/Journey")
	SaveGame.slot = SaveGame.TEST_SLOT
	SaveGame.new_game(cls, "female", "Tester")
	GameFlow._fresh_session(get_tree(), -1)
	j.reset_for_new_game()
	j.finish_intro()


func _story() -> void:
	var j := get_node("/root/Journey")
	var all := []
	for q: StringName in Journeys.chapters():
		for i in Journeys.steps_of(q).size():
			all.append([q, i])
	ok(all.size() > 50, "%d story steps" % all.size())
	for k: String in Journeys.GIVES:
		ok(Journeys.steps_of(StringName(k.get_slice("/", 0))).any(func(s: Array) -> bool: return s[0] == k.get_slice("/", 1)), "GIVES names a real step: " + k)
	# Forwards, and backwards: a jump back leaves nothing of what came after.
	var bags := {}
	for back: bool in [false, true]:
		Journeys.set_level(1)
		for e: Array in _reversed(all) if back else all:
			var q: StringName = e[0]
			var step: String = Journeys.steps_of(q)[e[1]][0]
			var what := "%s/%s" % [q, step]
			Journeys.tell_story(q, e[1])
			ok(String(j.current_step(q).get("id", "")) == step, "stands at " + what)
			ok(q == MainQuest.AFTER or MainQuest.at(q, step), "the story waits for " + what)
			ok(MainQuest.repair() == 0, "nothing to repair at " + what)
			var things: Array = PlayerData.bag.map(func(b: Dictionary) -> String: return str(b.id)).filter(func(id: String) -> bool: return MainQuest.ITEMS.has(StringName(id)) or MainQuest.ACT2_ITEMS.has(StringName(id)) or MainQuest.ACT3_ITEMS.has(StringName(id)))
			things.sort()
			var flags: Array = [things, j.flags.get("act1_done", false), j.flags.get("act2_done", false), j.flags.get("act3_done", false), (j.flags.get("choices", {}) as Dictionary).size()]
			if back:
				ok(str(bags[what]) == str(flags), "the same coming from later: %s %s, was %s" % [what, flags, bags[what]])
			bags[what] = flags
			for item: StringName in MainQuest.PROOF_ITEMS:
				ok(PlayerData.count_of(item) <= 1, "one %s at most at %s" % [item, what])
			var goal := Travel.step_goal(q, step)
			ok(goal.beyond == (MainQuest.TARGETS.get(what, {}).has("site") or step in ["loot", "return"] and q == MainQuest.AFTER), "goal of " + what)
			if goal.has("xz"):
				ok((goal.xz as Vector2).length() > 1.0, "a place for " + what)
	Journeys.tell_story(&"mq9_titans_ribs", 0)
	var lvl := PlayerData.level
	ok(lvl > 5, "brought up to level %d for act three" % lvl)
	Journeys.tell_story(&"", 0)
	ok(MainQuest.act_three_done() and MainQuest.current().is_empty() and MainQuest.ending() == &"home", "all of it told")
	ok(PlayerData.quests.filter(func(q: Dictionary) -> bool: return q.category == "main").all(func(q: Dictionary) -> bool: return q.state == "done"), "and the journal says so")
	# What was set is what a Continue finds.
	Journeys.tell_story(&"mq6_ash_and_oath", 3)
	Journeys.set_gold(1234)
	var was: Dictionary = j.quests.duplicate(true)
	ok(SaveGame.load_game(SaveGame.TEST_SLOT), "the test save loads")
	GameFlow._fresh_session(get_tree(), -1)
	j._load()
	ok(j.quests == was, "quests come back")
	ok(PlayerData.gold == 1234 and MainQuest.at(&"mq6_ash_and_oath", "slay_ashmaw"), "gold and the step come back: %d, %s" % [PlayerData.gold, MainQuest.current().get("key")])
	for l: int in [40, 12, 1]:
		Journeys.set_level(l)
		Journeys.fit_out()
		ok(PlayerData.level == l and PlayerData.skill_points + PlayerData.points_spent() == l + int(l / 10), "level %d and its points" % l)
		ok(PlayerData.equipment.has("main_hand") and PlayerData.equipment.has("chest") and int(ItemCatalog.get_item(PlayerData.equipment.main_hand).tier) == EconomyBalance.gear_tier_for_level(l), "gear for level %d" % l)
	ok(_files() == _before, "the real save is as it was")


func _reversed(a: Array) -> Array:
	var b := a.duplicate()
	b.reverse()
	return b


func _side() -> void:
	var s := get_node("/root/SideQuests")
	var n := 0
	for g: Dictionary in Journeys.side_groups():
		for id: StringName in g.ids:
			var steps: Array = s.def(id).steps
			for i in steps.size() + 1:
				Journeys.tell_side(id, i)
				n += 1
				if i == steps.size():
					ok(s.state(id).state == "done", "%s is done" % id)
				else:
					ok(s.is_active(id) and int(s.state(id).i) == i, "%s stands at step %d, not %s" % [id, i, s.state(id).get("i")])
				Travel.side_goal(id)
	ok(n > 100, "%d side quest steps" % n)
	ok(_files() == _before, "the real save is as it was after the side quests")


# ------------------------------------------------------------------- in the game

func _settle() -> void:
	await get_tree().process_frame
	while get_node("/root/Loading").busy or _menu.travel.moving:
		await get_tree().process_frame


func _press(called: String) -> bool:
	var b := _menu._card.find_child(called, true, false) as Button if _menu.is_open else null
	if ok(b != null and not b.disabled, "there is a button " + called):
		b.pressed.emit()
		return true
	return false


func _key() -> void:
	var k := InputEventKey.new()
	k.physical_keycode = KEY_F3
	k.pressed = true
	Input.parse_input_event(k)
	await get_tree().process_frame
	await get_tree().process_frame


## Went there, on your feet, within `near` metres of the goal.
func _stands(what: String, goal: Dictionary, near: float) -> void:
	var p: Adventurer = get_tree().current_scene.player
	for i in 30:
		await get_tree().physics_frame
	var at := p.global_position
	var far := -1.0
	if goal.has("who"):
		far = at.distance_to(_menu.travel._person(get_tree().current_scene, goal.who))
	elif goal.has("xz"):
		far = Vector2(at.x, at.z).distance_to(goal.xz)
	ok(_menu.travel.last_word == "" and p.is_on_floor() and far <= near, "%s: %s, %.0f m from it, %s" % [what, _menu.travel.last_word, far, "standing" if p.is_on_floor() else "in the air at %s" % at])


func _in_the_game(everywhere: bool) -> void:
	SaveGame.load_game(0)
	GameFlow.to_title(get_tree())
	await _settle()
	await get_tree().create_timer(2.5).timeout
	_before = _files()
	await _key()
	if not ok(_menu.is_open, "F3 on the title screen opens the test page"):
		return
	_press("Class_life")
	_press("Start")
	ok(_menu.is_open and SaveGame.slot != SaveGame.TEST_SLOT, "asks before the old test journey goes")
	_press("Start")
	await _settle()
	ok(SaveGame.in_test() and SaveGame.class_id == "life" and get_tree().current_scene.scene_file_path == GameFlow.GAME, "in town, as a Verdant")
	await get_tree().create_timer(2.0).timeout
	await _key()
	var net := get_node("/root/Together")
	ok(net.open_world() != "" and net.role == 0, "the test journey opens its world to nobody")
	ok(_menu.is_open and get_tree().paused, "F3 opens the menu, and the world stands still")
	for p: Array in _menu.PAGES:
		_press("Page_" + p[0])
		ok(_menu._card.find_child("List", true, false).get_child_count() > 2, "page " + p[1])
	_press("Page_me")
	_press("Gold1000")
	_press("Level20")
	_press("FitOut")
	_press("Unhurt")
	_press("Swift")
	ok(PlayerData.gold == 1000 and PlayerData.level == 20, "money and level")
	_press("Page_places")
	var goal := {"beyond": false, "who": "maren"}
	_press("Place_MarenattheShrine")
	await _settle()
	ok(not get_tree().paused, "the world goes on")
	await _stands("Maren", goal, 4.0)
	for who: String in ["ilsabet", "quillon", "hask", "ilse", "aurel", "odric", "finch"] if not "short" in OS.get_cmdline_user_args() else []:
		_menu.travel.go({"beyond": false, "who": who})
		await _settle()
		await _stands(who, {"who": who}, 4.5)
	for n: String in ReachPlaces.NAMES:
		goal = {"beyond": false, "xz": ReachPlaces.at(n), "off": 9.0}
		var t0 := Time.get_ticks_msec()
		_menu.travel.go(goal)
		await _settle()
		await _stands(n, goal, 30.0)
		print("      %s, %.1f s" % [n, (Time.get_ticks_msec() - t0) / 1000.0])
	if "reach" in OS.get_cmdline_user_args():
		return
	await get_tree().create_timer(0.5).timeout
	var player: Adventurer = get_tree().current_scene.player
	Combat.health_of(player).take_damage(50.0)
	ok(Combat.health_of(player).health == Combat.health_of(player).max_health and player.sprint_speed > 30.0, "nothing hurts, and you run fast")
	# A story step, from the page.
	await _key()
	_press("Page_story")
	_press("Quest_mq5_gardeners_grief")
	_press("Step_mq5_gardeners_grief_2")
	await _settle()
	ok(get_tree().current_scene.scene_file_path == BeyondTravel.BEYOND_SCENE and MainQuest.at(&"mq5_gardeners_grief", "slay_rootwarden"), "beyond the Wall, at the Rootwarden")
	await _stands("the Rootwarden", Travel.step_goal(&"mq5_gardeners_grief", "slay_rootwarden"), 200.0)
	await get_tree().create_timer(0.5).timeout
	ok(Combat.health_of(get_tree().current_scene.player).invulnerable and get_tree().current_scene.player.sprint_speed > 30.0, "both hold in the next scene")
	var boss: Node
	for i in 1200:
		await get_tree().physics_frame
		boss = get_tree().current_scene.get_node("StoryBeyond")._boss
		if is_instance_valid(boss):
			break
	ok(is_instance_valid(boss), "the boss is in its lair")
	if is_instance_valid(boss):
		get_tree().current_scene.player.global_position = boss.global_position + Vector3(6, 2, 0)
		await _key()
		_press("Page_me")
		_press("Fell")
		await get_tree().create_timer(1.0).timeout
		ok(MainQuest.at(&"mq5_gardeners_grief", "race_spark"), "struck down, and the story goes on")
	# A side quest in a town out there, and one back home.
	Journeys.tell_side(&"sq_fiddle", 0)
	var far := _places()
	var some: Array = far if everywhere else ([far[0], far[1], far[3], far[20]] + far.slice(-3) if not "short" in OS.get_cmdline_user_args() else [])
	for e: Array in some:
		var t0 := Time.get_ticks_msec()
		_menu.travel.go(e[1])
		await _settle()
		await _stands(e[0], e[1], float(e[1].off) * 2.9 + 3.0)
		print("      %s, %.1f s" % [e[0], (Time.get_ticks_msec() - t0) / 1000.0])
	await _key()
	_press("Page_world")
	_press("WeatherRain")
	await get_tree().create_timer(1.0).timeout
	_menu.travel.go(Travel.side_goal(&"sq_fiddle"), true)
	await _settle()
	ok(_menu.travel.last_word == "" and get_tree().current_scene.scene_file_path == (BeyondTravel.BEYOND_SCENE if Travel.side_goal(&"sq_fiddle").beyond else GameFlow.GAME), "to the fiddle")
	GameFlow.to_title(get_tree())
	await _settle()
	await get_tree().create_timer(2.5).timeout
	ok(_files() == _before, "the real save is as it was, to the last byte")
	ok(SaveGame.peek(SaveGame.TEST_SLOT).gold >= 1000, "the test journey is saved")
	var net2 := get_node("/root/Together")
	ok(net2.open_world() == "", "a real world can be opened after it")
	net2.close()
	await _key()
	_press("Continue")
	await _settle()
	ok(SaveGame.in_test() and PlayerData.gold >= 1000, "and goes on")


func _places() -> Array:
	var out := []
	for t: String in BeyondTowns.TOWNS:
		out.append([t, {"beyond": true, "xz": Travel._flat(BeyondTowns.frame(t).origin), "off": 50.0}])
	for l: String in BeyondLandmarks.SITES:
		out.append([l, {"beyond": true, "xz": BeyondLandmarks.placed_xz(l), "off": 85.0 if BeyondLandmarks.SITES[l][0] == "castle" else 45.0}])
	for what: String in MainQuest.TARGETS:
		if MainQuest.TARGETS[what].has("site"):
			out.append([what, Travel.step_goal(StringName(what.get_slice("/", 0)), what.get_slice("/", 1))])
	for g: StringName in [&"verdant_gate", &"stonehorn_rise"]:
		if BeyondTravel.SPAWNS.has(g):
			out.append(["gate " + g, {"beyond": true, "gate": g, "off": 300.0}])
	for k: StringName in BeyondPlaces.PLACES:
		out.append([String(k), {"beyond": true, "xz": BeyondPlaces.PLACES[k].xz, "off": float(BeyondPlaces.PLACES[k].radius) + 8.0}])
	return out


## The first quest, and a side quest told twice, as they are played.
func _plays() -> void:
	var j := get_node("/root/Journey")
	for step: Array in [["sell", 4], ["pay", 5]]:
		while j.has_loot():
			j.sell_all_loot()
		Journeys.set_gold(0)
		Journeys.tell_story(MainQuest.AFTER, step[1])
		ok(j.current_step(MainQuest.AFTER).id == step[0], "first quest at " + step[0])
		if step[0] == "sell":
			ok(j.sell_all_loot() > 0 and j.current_step(MainQuest.AFTER).id == "pay", "Quillon buys what is in the bag")
	ok(PlayerData.gold >= j.night_cost(), "and Ilsabet can be paid")
	j.flags["wake_osk_gone"] = true
	Journeys.tell_side(&"tq_candle_3", 0)
	ok(not j.flags.has("wake_osk_gone"), "nor does a later quest of its town stand in its way")
	var last: StringName = &"tq_candle_4"
	var steps: Array = Journeys.side().def(last).steps
	Journeys.tell_side(last, steps.size())
	j.flags["wake_osk_gone"] = true
	Journeys.tell_side(last, 0)
	ok(not j.flags.has("wake_osk_gone") and BeyondTowns.state("candlewake") == BeyondTowns.TOWNS.candlewake.states[0], "a side quest told again forgets how it ended")


## Every page over a plain ground, for the eye.
func _pictures(dir: String) -> void:
	var land := ColorRect.new()
	land.color = Color(0.36, 0.42, 0.33)
	land.set_anchors_preset(Control.PRESET_FULL_RECT)
	get_tree().root.add_child(land)
	_begin("shadow")
	Journeys.set_gold(12340)
	Journeys.set_level(22)
	Journeys.tell_story(&"mq5_gardeners_grief", 2)
	for p: Array in _menu.PAGES:
		_menu._page = p[0]
		await _picture(dir + "/%s.png" % p[0], func() -> void: _menu._build())
	await _picture(dir + "/title.png", func() -> void:
		_menu._build()
		for c in _menu._card.get_children():
			c.free()
		var v := UiTheme.vbox(10)
		_menu._card.add_child(v)
		_menu._title_page(v))


func _picture(to: String, build: Callable) -> void:
	build.call()
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(to)
	_menu._root.queue_free()
	_menu._root = null
	await get_tree().process_frame
