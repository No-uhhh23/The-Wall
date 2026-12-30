extends SceneTree
## The long sleep (scripts/story/long_sleep.gd): who falls asleep and when,
## the shard's light on the night of the raid, deaths that someone else pays
## for, and who wakes at each ending. With a window and OUT it saves pictures.

var MQ: GDScript   # loaded late: it needs the autoloads
var fails := 0
var LS: GDScript


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("OUT"):
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), name], 0.9)


func journey() -> Node:
	return root.get_node("Journey")


func finish(upto: int) -> void:
	var j := journey()
	for i in upto:
		var id := String(MQ.ORDER[i])
		if not j.quests.has(id):
			j.start_quest(StringName(id))
		j.quests[id]["state"] = "done"
		for s in j.quests[id]["steps"]:
			s["done"] = true
	for k in [["act1_done", 3], ["act2_done", 8]]:
		if upto >= k[1]:
			j.flags[k[0]] = true
	if upto < MQ.ORDER.size() and not j.quests.has(String(MQ.ORDER[upto])):
		j.start_quest(MQ.ORDER[upto])


func outpost() -> Node:
	var old := current_scene
	var l := root.get_node_or_null(^"Loading")
	while l != null and bool(l.get("busy")):
		await wait(0.2)
	if old == null or not old.scene_file_path.contains("main.tscn"):
		change_scene_to_file("res://scenes/main.tscn")
	else:
		reload_current_scene()
	await wait(0.5)
	for i in 240:
		await wait(0.25)
		var s := current_scene
		if s and s.get_node_or_null("StoryOutpost") and s.get_node("StoryOutpost").get("maren") != null:
			break
	await wait(3.0)
	return current_scene.get_node("StoryOutpost")


## Talks to them and says goodbye; how many of their WOKEN words were heard.
func talk(folk: Node, story: Node, key: String) -> int:
	if not folk.npcs.has(key):
		folk._spawn(key)
		await wait(0.3)
	var heard: Array = []
	var box: Node = story.hosts.dialogue
	var note := func(_who: String, text: String) -> void:
		if LS.WOKEN[key].any(func(l: Array) -> bool: return l[1] == text):
			heard.append(text)
	box.line_shown.connect(note)
	var over := [false]
	(func() -> void:
		await folk._talk(key)
		over[0] = true).call()
	for i in 400:
		if over[0]:
			break
		if box.is_open:
			if box._waiting_choice:
				box._picked.emit(box._choices.get_child_count() - 1)
			else:
				box._advanced.emit()
		await process_frame
	box.line_shown.disconnect(note)
	check(over[0], "the talk with %s ends" % key)
	return heard.size()


func _run() -> void:
	await process_frame
	MQ = load("res://scripts/story/main_quest.gd")
	LS = load("res://scripts/story/long_sleep.gd")
	SaveGame.new_game("warrior", "female")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var j := journey()
	j._load()
	j.finish_intro()
	j.quests["a_bed_for_the_night"]["state"] = "done"
	WorldTime.set_time(2, 10.0)

	print("before chapter 4")
	finish(3)
	var story := await outpost()
	check(LS.sleepers().is_empty(), "nobody sleeps yet")

	print("after chapter 6")
	finish(6)
	story = await outpost()
	var folk: Node = current_scene.get_node("PeopleOutpost")
	check(LS.sleepers() == ["pell", "tam"], "Pell and Tam did not wake %s" % str(LS.sleepers()))
	check(not folk.npcs.has("pell") and root.get_node("People").is_away("pell"), "Pell is off the streets")
	check(is_instance_valid(story.sleep._lying.get("tam")), "Tam lies at the Shrine")
	for i in 60:
		if story.sleep._company != null and story.sleep._company.body != null:
			break
		await wait(0.25)
	var bed: Node3D = story.sleep._lying["pell"]
	var asleep_there: Adventurer = bed.body
	check(asleep_there != null and asleep_there.visible and asleep_there.look.get_driver().lie.has("knee_l"), "Pell lies in the bed")
	var heart: Vector3 = (story.hosts.spot("TourShrine") + Vector3(0, 0, -8.5) - bed.global_position) * Vector3(1, 0, 1)
	check(bed.global_basis.z.dot(heart.normalized()) > 0.98 and heart.length() > 12.0, "feet toward the crystal, on the ground (%s)" % str(bed.global_position))
	check(story.sleep._company.body != null and story.sleep._company.body.visible, "somebody sits with them by day: %s" % story.sleep._company.who)
	var quests := root.get_node("SideQuests")
	var blocked := true
	for id in load("res://scripts/quests/quest_data.gd").QUESTS:
		if quests._names(id, "pell") and quests.can_offer(id):
			blocked = false
	check(blocked, "no quest that needs a sleeper is offered")
	await wait(1.5)
	await shot("bell")
	await wait(9.0)
	var p: Adventurer = story.hosts.player
	var at: Vector3 = (story.sleep._lying["pell"] as Node3D).global_position
	var out: Vector3 = (at - (story.hosts.spot("TourShrine") + Vector3(0, 0, -8.5))).normalized()
	p.global_position = at + out * 4.0 + Vector3(1.5, 0.6, 0)
	var ctl := p.get_node("PlayerController")
	ctl._yaw = atan2(out.x, out.z)
	ctl._pitch = -0.28
	await wait(1.5)
	await shot("vigil")

	print("sitting with Pell")
	var seat_at: Vector3 = bed.to_global(bed.SEAT)
	p.global_position = bed.to_global(Vector3(-2.2, 0.3, 0.6))
	await wait(1.0)
	story.sleep.sit_with("pell")
	for i in 80:
		if story.hosts.dialogue.is_open:
			break
		await wait(0.1)
	check(story.hosts.dialogue.is_open and Vector2(p.global_position.x - seat_at.x, p.global_position.z - seat_at.z).length() < 0.4, "you sit on the stool beside them while it is said")
	await wait(3.0)
	await shot("sit")
	check(not story.sleep._seat.is_processing_input(), "the keys belong to the words meanwhile")
	while story.hosts.dialogue.is_open:
		story.hosts.dialogue._advanced.emit()
		await wait(0.2)
	await wait(1.0)
	check(story.sleep._seat.is_open and story.sleep._seat.seated, "and stay as long as you like")
	check(story.sleep._seat.is_processing_input(), "and to you afterwards")
	var e := InputEventAction.new()
	e.action = "interact"
	e.pressed = true
	Input.parse_input_event(e)
	for i in 40:
		if not story.sleep._seat.is_open:
			break
		await wait(0.1)
	check(not story.sleep._seat.is_open and p.get_node("PlayerController").is_physics_processing(), "then get up again")

	print("the night of the raid")
	finish(7)
	j.complete_step(&"mq8_eyes_open", "talk_maren")
	for i in 60:
		if story.sleep.shard > 0.0:
			break
		await wait(0.5)
	await wait(2.0)   # the raid starts by itself when a save is picked up here
	check(not story.sleep._company.body.visible, "whoever sat there has gone home")
	check(story._raid_running and story.sleep.shard > 0.0, "the raid runs and the shard burns (%.0f)" % story.sleep.shard)
	p.global_position = story._shrine_pos() + Vector3(0, 0.5, 9)
	await wait(1.0)
	await shot("raid")
	var before: float = story.sleep.shard
	await wait(3.0)
	check(story.sleep.shard < before, "raiders drain it (%.1f in 3 s)" % (before - story.sleep.shard))
	story.sleep.shard = 0.01
	await wait(0.5)
	check(story.sleep.shard == 0.0, "it can go out")
	for i in 80:
		if not MQ.at(&"mq8_eyes_open", "hold_shrine"):
			break
		for r in story._raiders.duplicate():
			if is_instance_valid(r) and not Combat.is_dead(r):
				Combat.health_of(r).take_damage(99999.0, p, {})
		await wait(0.5)
	await wait(1.0)
	check(LS.sleepers().size() == 3 and j.flags.has("raid_lost"), "someone dear was lost: %s" % str(j.flags.get("raid_lost", "")))
	check(is_instance_valid(story._vesper), "and the story goes on: Vesper comes")

	print("the price of falling")
	finish(8)
	j.flags["sleep_known"] = true
	j.flags["sleep_debt"] = 2
	Combat.accord_failing = false
	story = await outpost()
	check(LS.sleepers().size() == 4, "one more paid: %s" % str(LS.sleepers()))
	check(int(j.flags.sleep_debt) == 0, "and the debt is settled")

	print("waking")
	var all: Array = LS.sleepers().duplicate()
	LS.wake_all("dawn")
	check(LS.sleepers() == ["pell"], "dawn: all but the first wake")
	j.flags["sleepers"] = all
	LS.wake_all("home")
	story.sleep.rise()
	await wait(0.5)
	folk = current_scene.get_node("PeopleOutpost")
	check(LS.sleepers().is_empty() and folk.npcs.has("tam") and story.sleep._lying.is_empty(), "home: everyone wakes and Tam is back")

	print("what the woken say")
	var clips: PeopleVoice = root.get_node("People").voice
	check(j.flags.get("sat_with", []) == ["pell"], "you sat with Pell %s" % str(j.flags.get("sat_with", [])))
	for key: String in PeopleRoster.REGULARS:
		check(LS.WOKEN.has(key) and LS.WOKEN[key].size() == 2 and LS.WOKEN[key][0][0] == PeopleRoster.short(key), "%s has words" % key)
		for l: Array in LS.WOKEN.get(key, []):
			for part: String in PeopleVoice.sentences(l[1]):
				if not clips._has_clip(PeopleVoice.bank_path(key, part)):
					check(false, "%s has recorded: %s" % [key, part])
	root.get_node("People").change("grenn", -200.0, "test")
	check(root.get_node("People").is_foe("grenn"), "Grenn is a foe, and has his word too")
	for ending: String in ["warden", "dawn", "home"]:
		j.flags["sleepers"] = ["pell", "tam", "grenn"]
		LS.wake_all(ending)
		var up: Array = ["tam", "grenn"] if ending == "dawn" else ["pell", "tam", "grenn"]
		check(j.flags.woke == up, "%s: %s have a word to say" % [ending, str(up)])
		for key: String in ["pell", "tam", "grenn", "wren"]:
			var said: Array = []
			for turn in 2:
				said.append(await talk(folk, story, key))
				if turn == 0:      # saved, quit, picked up again
					j.save()
					SaveGame.load_game()
					j._loaded = false
					j._load()
			var want: int = 0 if not key in up else (2 if key == "pell" else 1)
			check(said[0] == want and said[1] == 0, "%s: %s says %d, then nothing more %s" % [ending, key, want, str(said)])
	await shot("woken")
	j.flags["sleepers"] = ["pell"]
	j.flags["act3_done"] = true
	story.sleep.lay_out("pell")
	await wait(1.0)
	var told: Array = []
	story.hosts.dialogue.line_shown.connect(func(_w: String, t: String) -> void: told.append(t))
	story.sleep.sit_with("pell")
	for i in 80:
		if not told.is_empty():
			break
		await wait(0.1)
	check(told.size() == 1 and "sleeps on" in told[0], "at dawn the last one's bedside knows it: %s" % str(told))
	print("long_sleep_test: ", "PASS" if fails == 0 else "FAILED (%d)" % fails)
	quit(1 if fails else 0)
