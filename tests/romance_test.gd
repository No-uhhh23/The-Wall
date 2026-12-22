extends SceneTree
## Lily's four (scripts/romance/), start to finish, in the real town: every
## scene is staged and answered, one of them becomes her sweetheart, the others
## stay friends, and all of it survives a save. Also the rules on their own.
##   godot --headless --audio-driver Dummy --path . --script res://tests/romance_test.gd [-- --love=juno] [--only=rules|places]
## Writes the save slot: run it with XDG_DATA_HOME (APPDATA) at a scratch folder.

var Romance: Script      # loaded once the autoloads are there
var Suitors: Script
var Journey: Node
var Quest: Script

var fails := 0
var love := "juno"
var ro: Node
var box: DialogueBox
var said := {}


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	Journey = root.get_node("Journey")
	Quest = load("res://scripts/story/main_quest.gd")
	Romance = load("res://scripts/romance/romance.gd")
	Suitors = load("res://scripts/romance/suitors.gd")
	var args := OS.get_cmdline_user_args()
	for a in args:
		if a.begins_with("--love="):
			love = a.get_slice("=", 1)
	_words()
	_rules()
	if not args.has("--only=rules"):
		await _town()
	print("RESULT romance: %d failed" % fails)
	OS.kill(OS.get_process_id())


# ------------------------------------------------------------------- the words

func _words() -> void:
	Romance.register_items()
	var bad := []
	for l: Array in Romance.spoken():
		if not (PeopleRoster.has(l[0]) or l[0] == "lily"):
			bad.append("nobody is called %s" % l[0])
		if l[1].contains("—") or l[1].contains("{") or l[1].contains("%"):
			bad.append(l[1])
	ok(bad.is_empty(), "every line has a speaker and plain words %s" % [bad])
	var say: Script = load("res://scripts/romance/scene_player.gd")
	var voice: PeopleVoice = root.get_node("People").voice
	var silent := []
	for l: Array in Romance.spoken():
		if voice.bank_clips(say.name_of(l[0]), l[1]).is_empty():
			silent.append(l)
	ok(silent.is_empty(), "every line is recorded: %d are not %s" % [silent.size(), silent.slice(0, 6)])
	for key: String in Suitors.KEYS:
		var scenes: Array = Romance.LINES[key].SCENES
		ok(scenes.size() == 8, "%s has eight scenes" % key)
		var last := -1
		for s: Dictionary in scenes:
			ok(int(s.stage) >= last, "%s comes in story order" % s.id)
			last = int(s.stage)
			ok(s.at == "shop" or s.has("note") or s.id == "cass_1", "%s: she can know where to go" % s.id)
			_steps(s.do, s.id)
		ok(int(PeopleRoster.info(key).age) >= 21, "%s is an adult" % key)
		ok(PeopleRoster.key_for_name(Suitors.ROSTER[key].name) == key and not PeopleRoster.keys().has(key), "%s is known by name, and left out of feuds" % key)
	print("lines spoken: %d" % Romance.spoken().size())


func _steps(steps: Array, id: String) -> void:
	for st: Variant in steps:
		if st is Array:
			if st.size() > 2 and not load("res://scripts/characters/vrm_face.gd").MOODS.has(st[2]):
				ok(false, "%s: no such mood %s" % [id, st[2]])
			continue
		for k: String in st:
			if not k in ["ask", "picks", "if", "then", "else", "give", "take", "set", "sfx", "fade", "kiss", "close", "sit"]:
				ok(false, "%s: no such step %s" % [id, k])
		if st.has("give"):
			ok(Suitors.ITEMS.has(StringName(st.give)) and PlayerData.item(StringName(st.give)).name == Suitors.ITEMS[StringName(st.give)].name, "%s gives %s" % [id, st.give])
		if st.has("picks"):
			for p: Array in st.picks:
				_steps(p[2], id)
		if st.has("then"):
			_steps(st.then, id)
			_steps(st.get("else", []), id)


# ------------------------------------------------------------------- the rules

func _chapters(n: int) -> void:
	for i in Quest.ORDER.size():
		var id: StringName = Quest.ORDER[i]
		if i < n:
			Journey.quests[id] = {"state": "done", "steps": []}
		else:
			Journey.quests.erase(id)


func _rules() -> void:
	SaveGame.extra.erase("romance")
	_chapters(0)
	WorldTime.set_time(1, 10.0)
	ok(Romance.ready_scene("juno").get("id", "") == "juno_1", "Juno may call on the first day")
	ok(Romance.ready_scene("cass").is_empty(), "Cass waits for the first chapter")
	Romance.see("juno", "juno_1")
	ok(Romance.ready_scene("juno").is_empty(), "one scene a day each")
	ok(Romance.ready_scene("bastian").is_empty(), "one new face a day")
	WorldTime.set_time(2, 10.0)
	ok(Romance.ready_scene("juno").is_empty() and Romance.ready_scene("bastian").get("id", "") == "bastian_1", "the next one comes tomorrow")
	_chapters(1)
	ok(Romance.ready_scene("juno").get("id", "") == "juno_2", "the story moves her on")
	ok(not Romance.holds("flirted", "juno"), "nobody is courted by accident")
	Romance.flirt("juno")
	Romance.flirt("juno")
	ok(Romance.holds("flirted", "juno"), "two flirts are a hint")
	Romance.commit("thess")
	ok(not Romance.holds("flirted", "juno") and Romance.holds("partner", "thess"), "only one sweetheart")
	Romance.part("thess")
	ok(Romance.partner() == "" and not Romance.can_tell("thess"), "parting is a parting")
	for s in ["juno_2", "juno_3", "juno_4", "juno_5", "juno_6"]:
		Romance.see("juno", s)
	WorldTime.set_time(9, 10.0)
	ok(Romance.can_tell("juno"), "she can say it herself later")
	_chapters(11)
	ok(Romance.next_scene("juno").get("id", "") == "juno_8", "the night before the Beacon cannot come after it")
	ok(Romance.in_hours({"hours": [20, 25.5]}, 1.0) and not Romance.in_hours({"hours": [20, 25.5]}, 2.0), "late hours run past midnight")
	SaveGame.extra.erase("romance")
	_chapters(0)


# -------------------------------------------------------------------- the town

func _town() -> void:
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	var main: Node = null
	for i in 6000:
		await process_frame
		if current_scene and current_scene.name == "Main" and current_scene.get("is_built"):
			main = current_scene
			break
	ok(main != null, "the town is there (%d ms)" % Time.get_ticks_msec())
	for i in 2000:
		await process_frame
		ro = main.get_node_or_null("RomanceOutpost")
		if ro and ro.bodies.size() == 4:
			break
	ok(ro != null and ro.bodies.size() == 4, "the four of them live here")
	if ro == null:
		return
	ro.stage.hurry = true
	box = ro.hosts.dialogue
	box.line_shown.connect(func(who: String, _t: String) -> void: said[who] = int(said.get(who, 0)) + 1)
	_places(main)
	await _shop()
	if OS.get_cmdline_user_args().has("--only=places"):
		return
	_answer_for_her()
	var day := 1
	WorldTime.set_time(day, 10.0)
	# the first knock comes by itself
	ro.player.global_position = ro.home.stand(0) + Vector3(0, 0.1, 0)
	ro._peace = 0.0
	for i in 400:
		await process_frame
		if ro._knocking != "":
			break
	ok(ro._knocking == "juno", "somebody knocks on the first morning (%s)" % ro._knocking)
	# every scene of all four, a chapter at a time
	for n in 12:
		_chapters(n)
		if n == 11:
			Journey.record_choice(&"ending", {"juno": &"dawn", "bastian": &"warden", "cass": &"home", "thess": &"dawn"}[love], {})
		for turn in 3:
			day += 1
			WorldTime.set_time(day, 10.0)
			for key: String in Suitors.KEYS:
				var s: Dictionary = Romance.ready_scene(key)
				if s.is_empty():
					continue
				ro._knocking = ""
				var before := said.size()
				await ro._play_scene(key, s)
				ok(Romance.person(key).seen.has(s.id) and not box.is_open and not box.held and ro.player.is_inside_tree(), "played %s  (day %d, chapter %d)" % [s.id, day, n])
	ok(Romance.partner() == love, "%s is her sweetheart (%s)" % [love, Romance.partner()])
	for key: String in Suitors.KEYS:
		ok(Romance.person(key).seen.size() == 8 or (Romance.person(key).seen.size() == 7), "%s: %d scenes, %d hearts, %s" % [key, Romance.person(key).seen.size(), Romance.hearts(key), Romance.standing(key)])
	ok(PlayerData.count_of(&"cold_bottle") == 0 and PlayerData.count_of(&"fogged_bottle") == 1, "the cold bottle is broken, the fogged one is hers")
	ok(PlayerData.count_of(&"goat_bell") + PlayerData.count_of(&"cart_poem") + PlayerData.count_of(&"tuning_fork") == 3, "and she has the other three keepsakes")
	var cam: Camera3D = main.get_viewport().get_camera_3d()
	ok(cam != null and cam.is_in_group("player_camera"), "her own camera is back")
	# a save and a load
	var was: String = var_to_str(Romance.data())
	SaveGame.save()
	SaveGame.extra = {}
	SaveGame.load_game()
	ok(var_to_str(Romance.data()) == was, "all of it is in the save")
	print("lines said: ", said)


## Places have floors, and room for two.
func _places(main: Node) -> void:
	var space: PhysicsDirectSpaceState3D = main.get_viewport().world_3d.direct_space_state
	for at: String in ["shop", "garden", "forge", "bakery", "tavern", "wallgate", "chapel", "lodge", "lookout", "shrine", "scribe", "bath", "tailor", "stand", "odric", "hearttree", "inside"]:
		var p: Dictionary = ro.place(at, "thess")
		var free := true
		var why := ""
		for who: String in ["them", "lily"]:
			var q := PhysicsShapeQueryParameters3D.new()
			var c := CapsuleShape3D.new()
			c.radius = 0.28
			c.height = 1.3
			q.shape = c
			q.transform = Transform3D(Basis(), p[who] + Vector3(0, 1.05, 0))
			q.exclude = ro._everyone()
			for h in space.intersect_shape(q, 8):
				if not h.collider is Area3D and not h.collider is CharacterBody3D:
					free = false
					why += "%s in %s; " % [who, h.collider.get_path()]
			var down := PhysicsRayQueryParameters3D.create(p[who] + Vector3(0, 1.0, 0), p[who] - Vector3(0, 1.2, 0), 1)
			down.exclude = ro._everyone()
			if space.intersect_ray(down).is_empty():
				free = false
				why += "%s has no floor; " % who
		ok(free, "%s %s has room for two %s" % [at, p.them.snapped(Vector3.ONE * 0.1), why])


## Bastian comes in for a potion like anybody else, with his own words and face.
func _shop() -> void:
	var work: Node = ro.home.get_node_or_null("ApothecaryWork")
	ok(work != null, "the shop is open")
	var kept: Dictionary = SaveGame.extra.get("romance", {}).duplicate(true)
	Romance.see("bastian", "bastian_1")
	ro._shop_for_something(10.0)
	ok(work.customers.size() == 1 and work.customers[0].who.name == "Bastian Ashby", "Bastian walks in as a customer")
	if work.customers.size() == 1:
		var c: Dictionary = work.customers[0]
		var need: String = work._need(c.who, c.recipe)
		ok(Romance.LINES.bastian.ORDER.values().has(need), "and asks in his own words: %s" % need)
		ok(c.body.look.features == Suitors.WHO.bastian.features and not ro.bodies.bastian.visible, "it is him, and there is one of him")
		work.leave(c)
		c.body.queue_free()
		work.customers.clear()
		await process_frame
	ro._busy_with = ""
	SaveGame.extra["romance"] = kept if not kept.is_empty() else {"people": {}, "flags": {}, "partner": "", "last": -1, "read": {}}


## Presses the keys: flirts with one, is kind to the rest.
func _answer_for_her() -> void:
	while true:
		await process_frame
		if box == null or not is_instance_valid(box):
			return
		if not box.is_open or not box._root.visible:
			continue
		if box._waiting_choice:
			var n := box._choices.get_child_count()
			var pick := 0
			for i in n:
				var b := box._choices.get_child(i) as Button
				if b.is_queued_for_deletion():
					continue
				var heart := b.icon != null
				if heart == (ro.stage.key == love):
					pick = i
					break
			box._picked.emit(pick)
		else:
			box._advanced.emit()
