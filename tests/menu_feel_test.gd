extends SceneTree
## Headless check that the in-game menu feels quick: how long opening it,
## switching tabs and reacting to a change take on the main thread, and that
## the keys behave (number keys, Q/E, Esc).
##   godot --headless --path . --script res://tests/menu_feel_test.gd
## Prints per-step milliseconds; fails if a step blows its budget.

const TABS := ["inventory", "quests", "skills", "map", "creatures", "chronicle", "friends", "settings"]
## Main-thread budget (ms) for any one open / switch / refresh, headless.
const BUDGET_MS := 20.0

var fails := 0


func ok(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
		print("FAIL: ", what)
	else:
		print("ok   ", what)


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Fades take time, not frames: headless, 30 frames can be shorter than a fade.
func _sec(s: float) -> void:
	await create_timer(s).timeout


func _ms(t0: int) -> float:
	return (Time.get_ticks_usec() - t0) / 1000.0


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate()
	up.pressed = false
	root.push_input(up)


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(120)
	var menu: GameMenu = current_scene.get_node_or_null("GameMenu")
	ok(menu != null, "the scene's menu is named GameMenu")
	if menu == null:
		quit(1)
		return
	ok(menu._tabs.size() == TABS.size(), "every page was built ahead of time (%d)" % menu._tabs.size())
	# Let the menu warm its pages in the background, as it would in play.
	await _frames(60)

	for t in TABS:
		var t0 := Time.get_ticks_usec()
		menu.open(t)
		var ms := _ms(t0)
		await _frames(2)
		ok(ms < BUDGET_MS, "open/show %s in %.1f ms" % [t, ms])
	# Switching between pages that already exist.
	var worst := 0.0
	var slowest := ""
	for i in 12:
		var t0 := Time.get_ticks_usec()
		menu.step_tab(1)
		var took := _ms(t0)
		if took > worst:
			worst = took
			slowest = menu.current
		await _frames(1)
	ok(worst < BUDGET_MS, "worst tab switch %.1f ms (%s)" % [worst, slowest])

	# A data change while the bag is open should not rebuild everything.
	menu.open("inventory")
	await _frames(3)
	var inv = menu._tabs["inventory"]
	for pile: String in ItemPiles.ORDER:      # a big bag comes folded
		if inv._piles[pile].box.visible and not inv._piles[pile].grid.visible:
			inv._fold(pile)
	var first_slot = inv.bag_slots()[0]
	var t1 := Time.get_ticks_usec()
	PlayerData.gold += 1
	PlayerData.notifier.changed.emit("gold")
	var ms_gold := _ms(t1)
	ok(ms_gold < BUDGET_MS, "gold change refresh %.1f ms" % ms_gold)
	var t2 := Time.get_ticks_usec()
	PlayerData.notifier.changed.emit("items")
	PlayerData.notifier.changed.emit("equipment")
	PlayerData.notifier.changed.emit("stats")
	await process_frame
	ok(_ms(t2) < BUDGET_MS + 20.0, "three changes in one frame refresh once (%.1f ms incl. the frame)" % _ms(t2))
	await _frames(2)
	ok(is_instance_valid(first_slot) and first_slot in inv.bag_slots(), "bag slots are reused, not rebuilt")
	var ids := {}
	for e in PlayerData.bag:
		ids[e.id] = true
	ok(inv.bag_slots().size() == ids.size(), "the open bag shows each kind of thing once (%d)" % ids.size())

	# Keys: number keys jump to pages, Q/E step, Esc closes.
	menu.close()
	await _frames(20)
	_key(KEY_3)
	await _frames(2)
	ok(not menu.is_open, "number keys do nothing while the menu is shut")
	_key(KEY_J)
	await _frames(2)
	ok(menu.is_open and menu.current == "quests", "J opens quests")
	_key(KEY_4)
	await _frames(2)
	ok(menu.current == "map", "4 jumps to the map (got %s)" % menu.current)
	_key(KEY_E)
	await _frames(2)
	ok(menu.current == "creatures", "E steps right (got %s)" % menu.current)
	_key(KEY_ESCAPE)
	await _frames(2)
	ok(not menu.is_open, "Esc closes")
	await _sec(0.5)
	ok(not menu._root.visible, "menu root hidden after the close fade")

	# Reopen straight after closing (no stuck half-fade).
	menu.open("inventory")
	menu.close()
	menu.open("skills")
	await _sec(0.5)
	ok(menu._root.visible and menu.is_open and menu._sheet.modulate.a > 0.99, "close then reopen ends fully visible")
	menu.close()
	await _sec(0.5)

	# A pad player gets focus inside the page so the d-pad works at once.
	var jb := InputEventJoypadButton.new()
	jb.button_index = JOY_BUTTON_BACK
	jb.pressed = true
	root.push_input(jb)
	await _frames(3)
	ok(menu.is_open and menu.current == "inventory", "pad Back opens the bag")
	var foc := root.gui_get_focus_owner()
	ok(foc != null and menu._tabs["inventory"].is_ancestor_of(foc), "pad: focus lands inside the page")
	var jb2 := jb.duplicate()
	jb2.button_index = JOY_BUTTON_B
	root.push_input(jb2)
	await _frames(30)
	ok(not menu.is_open, "pad B closes")

	# Interface sounds were made off the main thread and play without error.
	UiSfx.finish_warm()
	for n in UiSfx.NAMES:
		ok(UiSfx._stream(n) != null, "ui sound '%s' exists" % n)
	UiSfx.play("click")
	await _frames(2)
	ok(root.get_node_or_null("UiSfx") != null and root.get_node("UiSfx").get_child_count() == UiSfx.POOL, "ui sound pool under root")

	print("menu_feel_test: %s (%d failures)" % ["PASS" if fails == 0 else "FAIL", fails])
	quit(1 if fails else 0)
