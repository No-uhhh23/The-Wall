extends SceneTree
## The quest page keeps the size the interface setting asks for (1.0, 1.25, 1.5 at 720p and 1080p), nothing leaves the
## screen, and one can choose, read to the end, track and go back with a controller. Seconds; a window only for pictures:
##   godot --headless --path . --script res://tests/quest_page_test.gd [-- --shots=DIR]

var fails := 0
var shots := ""


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _button(b: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(3)


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(3)


func _shot(called: String) -> void:
	if shots != "":
		await _wait(6)
		root.get_texture().get_image().save_png("%s/%s.png" % [shots, called])


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
			DirAccess.make_dir_recursive_absolute(shots)
	SaveGame.new_game("metal", "female")
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData._seed_quests()
	for i in 3:
		PlayerData.add_quest({"id": StringName("long_%d" % i), "title": "The Lantern Nobody Lit", "category": "side", "giver": "Ilsabet", "location": "Lantern Row",
			"description": "Somebody hung a lantern by the old gate every night for eleven years, and then one night nobody did. Ilsabet would like to know who, and why they stopped, and whether anyone ought to be told. ".repeat(3),
			"objectives": [{"text": "Ask along Lantern Row", "progress": 1, "goal": 1}, {"text": "Find the lantern", "progress": 0, "goal": 1}, {"text": "Tell Ilsabet", "progress": 0, "goal": 1}],
			"rewards": {"gold": 60, "xp": 40}})
	Controls.apply()
	var place := Node3D.new()
	root.add_child(place)
	current_scene = place
	var menu := GameMenu.new()
	place.add_child(menu)
	await _wait(20)
	var tab: Control = menu._get_tab("quests")
	var quests: Array = PlayerData.quests.duplicate()
	ok(quests.size() > 3, "quests to read: %d" % quests.size())
	for tall: int in [720, 1080]:
		if DisplayServer.get_name() == "headless":
			root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
		root.size = Vector2i(tall * 16 / 9, tall)
		for size: float in [1.0, 1.25, 1.5]:
			var called := "%d lines, interface %.2f" % [tall, size]
			root.content_scale_factor = size
			await _button(JOY_BUTTON_BACK)
			await _button(JOY_BUTTON_RIGHT_SHOULDER)
			await _wait(30)
			ok(is_equal_approx(tab._row.get_global_transform().get_scale().x, 1.0), "%s: every letter of the quest page %.2f times as large as at 1.0" % [called, size * tab._row.get_global_transform().get_scale().x])
			ok(tab._narrow == (size > 1.1), "%s: %s" % [called, "one at a time" if tab._narrow else "side by side"])
			_look(called + ", list", menu._root)
			ok(tab._list_scroll.get_global_rect().grow(2).encloses(tab._chosen_row().get_global_rect()), "%s: the chosen quest is in sight in the list %s %s" % [called, tab._list_scroll.get_global_rect(), tab._chosen_row().get_global_rect()])
			await _shot("%d_%.2f_list" % [tall, size])
			var row := root.gui_get_focus_owner()
			await _button(JOY_BUTTON_DPAD_DOWN)
			ok(row != root.gui_get_focus_owner() and tab._list.is_ancestor_of(root.gui_get_focus_owner()), "%s: down the list" % called)
			await _button(JOY_BUTTON_A)
			await _wait(6)
			_look(called + ", quest", menu._root)
			await _shot("%d_%.2f_quest" % [tall, size])
			if tab._narrow:
				ok(tab._card.visible and not tab._left.visible, "%s: A opens the quest" % called)
				var steps := 0
				while root.gui_get_focus_owner() == tab._back and steps < 30:
					await _button(JOY_BUTTON_DPAD_DOWN)
					steps += 1
				var track := root.gui_get_focus_owner()
				ok(track.name.begins_with("Track"), "%s: read to the end in %d steps" % [called, steps])
				await _wait(4)
				ok(tab._scroll.get_global_rect().grow(2).encloses(track.get_global_rect()), "%s: the button is in sight" % called)
				var before := PlayerData.tracked_quest
				await _button(JOY_BUTTON_A)
				await _wait(6)
				ok(PlayerData.tracked_quest != before and root.gui_get_focus_owner() != null and root.gui_get_focus_owner().name.begins_with("Track"), "%s: tracked, and still in hand" % called)
				await _button(JOY_BUTTON_B)
				ok(menu.is_open and tab._left.visible and tab._list.is_ancestor_of(root.gui_get_focus_owner()), "%s: B goes back to the list" % called)
			if tall == 720 and size == 1.5:
				await _button(JOY_BUTTON_RIGHT_SHOULDER)
				await _button(JOY_BUTTON_RIGHT_SHOULDER)
				await _shot("next_page")
			await _button(JOY_BUTTON_B)
			ok(not menu.is_open, "%s: B closes the menu" % called)
			await _wait(20)
	# By keys: Escape goes back to the list first and closes second. The size changes while the page is open.
	root.content_scale_factor = 1.5
	menu.open("quests")
	await _wait(20)
	var chosen: Control = tab._list.get_children().filter(func(c: Node) -> bool: return c is Button)[4]
	chosen.pressed.emit()
	await _wait(4)
	var id: StringName = tab._selected
	await _key(KEY_ESCAPE)
	ok(menu.is_open and tab._left.visible and tab._selected == id and root.gui_get_focus_owner() == tab._chosen_row(), "Escape: the list, on the quest you left")
	for size: float in [1.0, 1.25, 0.8, 1.5]:
		root.content_scale_factor = size
		await _wait(6)
		_look("changed to %.2f while open" % size, menu._root)
		ok(tab._left.visible != tab._card.visible if size > 1.1 else tab._left.visible and tab._card.visible, "changed to %.2f: the right parts" % size)
	chosen = tab._chosen_row()
	chosen.pressed.emit()
	await _wait(3)
	PlayerData.quests.erase(PlayerData.get_quest(id))      # dropped while it is being read
	PlayerData.notifier.changed.emit("quests")
	await _wait(6)
	ok(tab._selected != id and tab._selected != &"", "a dropped quest makes room for another")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	ok(not menu.is_open, "Escape twice: closed")
	# Abandon, by the button itself.
	root.get_node("SideQuests").accept(&"bq_sable")
	await _wait(4)
	menu.open("quests")
	await _wait(10)
	tab._selected = &"bq_sable"
	tab.refresh()
	tab._read(true)
	await _wait(6)
	ok(menu._hint_box.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == "All quests"), "the key row says where Escape goes")
	var drop: Array = tab._detail.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text == "ABANDON" and not x.is_queued_for_deletion())
	ok(drop.size() == 1, "a side quest can be abandoned at 1.5")
	if drop.size() == 1:
		drop[0].pressed.emit()
		await _wait(6)
		ok(PlayerData.get_quest(&"bq_sable").is_empty() and tab._selected != &"bq_sable", "abandoned: gone from the page")
	await _key(KEY_ESCAPE)
	await _key(KEY_ESCAPE)
	PlayerData.quests = []
	menu.open("quests")
	await _wait(20)
	_look("no quests", menu._root)
	await _shot("none")
	ok(tab._left.visible, "no quests: the list says so")
	await _key(KEY_ESCAPE)
	ok(not menu.is_open, "no quests: Escape closes at once")
	# One quest only: nothing to choose from.
	PlayerData.quests = quests.slice(0, 1)
	menu.open("quests")
	await _wait(20)
	ok(tab._card.visible and not tab._left.visible, "a single quest is open at once")
	print("quest page: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _look(what: String, page: Control) -> void:
	var view := page.get_viewport_rect().grow(1.5)
	var off: PackedStringArray = []
	for c: Control in page.find_children("*", "Control", true, false):
		if (c is Label or c is BaseButton) and c.is_visible_in_tree() and c.size.x >= 1.0:
			var at := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
			if at.position.x < view.position.x or at.end.x > view.end.x or not _scrolls(c, page) and not view.encloses(at):
				off.append(str(c.get("text")))
	ok(off.is_empty(), "%s: all on the screen %s" % [what, ", ".join(off).left(120)])


func _scrolls(c: Node, page: Node) -> bool:
	while c != page:
		if c is ScrollContainer:
			return true
		c = c.get_parent()
	return false
