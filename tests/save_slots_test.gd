extends SceneTree
## Several characters side by side: each keeps its own slot, nothing leaks from
## one to the next in the same sitting, erasing one leaves the others alone.
## Run on a fresh profile only (it refuses when saves exist):
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script res://tests/save_slots_test.gd
## With a renderer it also saves user://shots/saves_*.png.

var _fail := 0


func _initialize() -> void:
	await process_frame
	if not SaveGame.list().is_empty():
		print("RESULT: REFUSED, this profile has saves")
		OS.kill(OS.get_process_id())
		return
	DirAccess.make_dir_recursive_absolute("user://shots")
	var journey := root.get_node("Journey")
	var people := root.get_node("People")

	# A save as the one-slot game wrote it: slot 0, file save_0.cfg.
	await _begin("metal")
	ok(SaveGame.slot == 0 and FileAccess.file_exists("user://save_0.cfg"), "first character in save_0.cfg")
	SaveGame.intro_done = true
	PlayerData.level = 7
	PlayerData.duel_record = Vector2i(5, 2)
	PlayerData.bag_capacity = 60
	PlayerData.add_gold(500)
	PlayerData.add_item(&"boar_hide", 9)
	journey.flags["act1_done"] = true
	journey.start_quest(&"a_bed_for_the_night")
	people.aff[people.aff.keys()[0]] = 77.0
	PlayerData.add_grudge({"killer": "Garrow", "items": [{"id": "iron_ore", "count": 3}], "gold": 3})
	SkillRuntime.add_buff("test", 999.0, {"damage": 5.0})
	WorldTime.set_time(6, 13.0)
	root.get_node("GameClock").store()
	people.save_now()
	journey.save()
	var first_id: int = SaveGame.created_unix
	await _title()
	var before := FileAccess.get_file_as_string("user://save_0.cfg")

	await _begin("water")
	ok(SaveGame.slot == 1 and SaveGame.exists(0), "second character takes the next slot")
	ok(SaveGame.created_unix != first_id, "each character has its own identity")
	ok(PlayerData.level == 1 and PlayerData.gold == 0 and PlayerData.count_of(&"boar_hide") == 0, "second starts with an honest kit")
	ok(PlayerData.duel_record == Vector2i.ZERO and PlayerData.bag_capacity == 42, "duels and bag size do not carry over")
	ok(not journey.quests.has("a_bed_for_the_night") and not journey.flags.get("act1_done", false), "quests do not carry over")
	ok(people.aff.values().max() < 77.0, "bonds do not carry over")
	ok(PlayerData.grudges.is_empty() and SkillRuntime.buffs.is_empty(), "grudges and buffs do not carry over")
	ok(WorldTime.day() == 1, "clock back to day one")
	journey.save()
	ok(FileAccess.get_file_as_string("user://save_0.cfg") == before, "playing the second leaves the first's file alone")

	await _title()
	ok(await _load(0), "load the first again")
	ok(Combat.grudge_against("Garrow").get("items", []) == [{"id": &"iron_ore", "count": 3}], "and what was taken there can still be won back")
	ok(SaveGame.class_id == "metal" and PlayerChoice.class_id == "metal", "first is Argent")
	ok(PlayerData.level == 7 and PlayerData.gold == 500 and PlayerData.count_of(&"boar_hide") == 9, "level, gold and bag are back")
	ok(PlayerData.duel_record == Vector2i(5, 2) and PlayerData.bag_capacity == 60, "duels and bag size are back")
	ok(journey.flags.get("act1_done", false) and journey.quests.has("a_bed_for_the_night"), "quests are back")
	ok(people.aff.values().max() >= 77.0, "bonds are back")
	ok(WorldTime.day() == 6, "clock is back")

	# Back to the title from the outpost, which saves on the way out.
	PlayerData.add_gold(11)
	var title := await _title()
	ok(SaveGame.peek(0).gold == 511 and SaveGame.peek(1).class_id == "water", "leaving the outpost saves the right slot")
	ok(_labels(title) == ["Continue", "Load Journey", "New Journey", "Play Together", "Settings", "Quit"], "title entries")
	await _shot("saves_title")
	title._on_load_journey()
	await create_timer(0.5).timeout
	await _shot("saves_list")
	var panel := _panel(title)
	ok(panel.find_child("Play0", true, false) != null and panel.find_child("Play1", true, false) != null, "both listed")
	(panel.find_child("Erase1", true, false) as Button).pressed.emit()
	await create_timer(0.3).timeout
	await _shot("saves_erase")
	ok(SaveGame.exists(1), "erase asks first")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	Input.parse_input_event(esc)
	await create_timer(0.3).timeout
	ok(_panel(title) != null and not _panel(title)._asking, "Esc on the question returns to the list")
	(panel.find_child("Erase1", true, false) as Button).pressed.emit()
	await process_frame
	_button(panel, "Erase").pressed.emit()
	await process_frame
	ok(not SaveGame.exists(1) and SaveGame.exists(0), "only the chosen one is erased")

	# A damaged file keeps its place and never blocks the others.
	var f := FileAccess.open("user://save_1.cfg", FileAccess.WRITE)
	f.store_string("[player\nbroken")
	f.close()
	ok(SaveGame.first_free_slot() == 2 and SaveGame.latest_slot() == 0, "damaged file is skipped, not overwritten")

	# Full house.
	var made := ["shadow", "life", "dragon", "apothecary", "water", "metal", "life", "shadow"]
	for c: String in made:
		SaveGame.slot = SaveGame.first_free_slot()
		SaveGame.new_game(c, "female")
	ok(SaveGame.first_free_slot() == -1, "ten places")
	title = await _title()
	title._on_new_journey()
	await create_timer(0.5).timeout
	await _shot("saves_full")
	ok(current_scene == title and _panel(title) != null, "a full house opens the list instead of replacing anyone")
	SaveGame.erase(4)
	SaveGame.slot = 4
	SaveGame.loaded = false
	SaveGame.save()
	ok(not SaveGame.exists(4), "an erased character can't be saved back")

	print("RESULT: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	for i in SaveGame.MAX_SLOTS:
		SaveGame.erase(i)
	OS.kill(OS.get_process_id())


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	if not good:
		_fail += 1


## From the title to a new journey, the real way, until the climb is up.
func _begin(class_id: String) -> void:
	GameFlow.begin_new_game(self, class_id, "male")
	await _settle()


func _load(slot: int) -> bool:
	var good := GameFlow.continue_game(self, slot)
	await _settle()
	return good


## Waits for the loading screen to go (the checks run in the scene, as in play).
func _settle() -> void:
	await process_frame
	while root.get_node("Loading").busy:
		await create_timer(0.2).timeout
	await create_timer(1.0).timeout
	print("      now in ", current_scene.scene_file_path)


func _title() -> Node:
	GameFlow.to_title(self)
	await _settle()
	await create_timer(1.6).timeout
	return current_scene


func _labels(title: Node) -> Array:
	return title._entries.map(func(b: Button) -> String: return b.text)


func _panel(title: Node) -> Node:
	return title._overlay.find_children("*", "PanelContainer", true, false)[0] if title._overlay else null


func _button(where: Node, text: String) -> Button:
	for b: Button in where.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


func _shot(n: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shots/%s.png" % n)
