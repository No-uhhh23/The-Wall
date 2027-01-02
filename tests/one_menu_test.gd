extends SceneTree
## Never two pages at once, and always a way out (scripts/ui/one_menu.gd), in the land beyond, where it costs lives:
## one in-game menu only, every two pages opened over each other both ways, a storm of keys, a trip through a gate with
## keys going down all the way, and death with a page open. With a window the pointer is watched as well:
##   xvfb-run -a godot --rendering-driver opengl3 --resolution 320x180 --path . --script res://tests/one_menu_test.gd

var fails := 0
var land: Node
var menu: CanvasLayer
var pointer := DisplayServer.get_name() != "headless"
var board: Node
var one: GDScript


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("ok    " if ok else "FAIL  ") + what)


func _frames(n := 2) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = code
		ev.keycode = code
		ev.pressed = down
		root.push_input(ev)


func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = down
		root.push_input(ev)


func _open_now() -> Array:
	return one.opened(self).map(func(n: Node) -> String: return String(n.get_script().resource_path.get_file()))


func _talks() -> bool:
	return one.talking(self)


## Nothing open, you can look and walk.
func _free() -> String:
	var ctl: Node = land.player.get_node("PlayerController")
	var bad: PackedStringArray = []
	if not _open_now().is_empty():
		bad.append("open: %s" % [_open_now()])
	if _talks():
		bad.append("a talk")
	if ctl.process_mode == Node.PROCESS_MODE_DISABLED or not ctl.is_physics_processing():
		bad.append("held")
	if paused:
		bad.append("the world stands still")
	if pointer and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		bad.append("pointer loose")
	return ", ".join(bad)


func _get_out(tries := 7) -> String:
	for i in tries:
		if _open_now().is_empty() and not _talks():
			break
		_key(KEY_ESCAPE)
		await _frames(3)
	await create_timer(0.75).timeout      # what is put right, is by now
	return _free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	one = load("res://scripts/ui/one_menu.gd")
	root.get_node("SideQuests")      # (autoloads are up)
	load("res://scripts/beyond/gate_locks.gd").mark(&"glasswind_steppe", "open")
	change_scene_to_file("res://scenes/beyond/beyond.tscn")
	while current_scene == null or not current_scene.get("ready_to_play"):
		await process_frame
	land = current_scene
	var life: Node = load("res://scripts/combat/combat.gd").health_of(land.player)
	life.invulnerable = true
	await create_timer(1.0).timeout
	var menus := get_nodes_in_group("game_menu")
	_check(menus.size() == 1, "one in-game menu beyond the Wall (%d)" % menus.size())
	menu = menus[0]
	var made := {}
	for f: String in ["ui/menus/shop_menu", "essentials/stash_menu", "mounts/mount_shop", "quests/bounty_board", "chronicle/wallbones"]:
		made[f] = load("res://scripts/%s.gd" % f).new()
		land.add_child(made[f])
	await _frames(20)
	var shop: Dictionary = load("res://scripts/ui/menus/shop_catalog.gd").SHOPS[0]
	var book: Node = root.get_node("Essentials").songbook
	var talk: Node = get_nodes_in_group("dialogue_boxes")[0]
	talk.player = land.player
	var ways := {
		"bag": func() -> void: menu.open("inventory"),
		"settings": func() -> void: menu.open("settings"),
		"keys page": func() -> void: root.get_node("Essentials").panel.open(),
		"shop": func() -> void: made["ui/menus/shop_menu"].open(shop),
		"stash": func() -> void: made["essentials/stash_menu"].open(),
		"stable": func() -> void: made["mounts/mount_shop"].open(),
		"bounties": func() -> void: made["quests/bounty_board"].read(land.player),
		"bones": func() -> void: made["chronicle/wallbones"].open(),
		"songs": func() -> void: book.open(),
		"talk": func() -> void: talk.say([["Wick", "One."], ["Wick", "Two."]]),
		"question": func() -> void: talk.ask("Wick", "Well?", ["Yes", "Not now."]),
	}
	var tried := 0
	var wrong := 0
	for a: String in ways:
		for b: String in ways:
			if a == b or (a in ["talk", "question"] and b in ["talk", "question"]):
				continue
			ways[a].call()
			if tried % 2 == 0:
				await _frames(1)      # every second pair in the very same frame
			ways[b].call()
			await _frames(3)
			var open := _open_now().filter(func(f: String) -> bool: return f != "essentials_panel.gd")
			var bad := ""
			if open.size() > 1 or (_talks() and "game_menu.gd" in open):
				bad = "both open: %s" % [open]
			var left := await _get_out()
			if bad != "" or left != "":
				wrong += 1
				print("      %s, then %s: %s  after Esc: %s" % [a, b, bad, left])
			tried += 1
	_check(wrong == 0, "%d pairs of pages over each other: never two, Esc gets out (%d wrong)" % [tried, wrong])

	# a storm of keys
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var keys := [KEY_TAB, KEY_I, KEY_J, KEY_K, KEY_M, KEY_L, KEY_O, KEY_U, KEY_ESCAPE, KEY_ESCAPE, KEY_E, KEY_B, KEY_Q, KEY_1, KEY_4, KEY_F, KEY_H]
	var pads := [JOY_BUTTON_BACK, JOY_BUTTON_START, JOY_BUTTON_Y, JOY_BUTTON_B, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_LEFT_SHOULDER]
	wrong = 0
	for round_ in 25:
		for i in 12:
			if rng.randf() < 0.75:
				_key(keys[rng.randi() % keys.size()])
			else:
				_pad(pads[rng.randi() % pads.size()])
			if rng.randf() < 0.15:      # the window goes and comes back
				menu._lost_window()
				menu._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
			if rng.randf() < 0.5:
				await _frames(1)
			if _open_now().filter(func(f: String) -> bool: return f != "essentials_panel.gd").size() > 1:
				await _frames(1)
				if _open_now().size() > 1:
					wrong += 1
		var left := await _get_out()
		if left != "":
			wrong += 1
			print("      round %d: %s" % [round_, left])
	_check(wrong == 0, "25 storms of 12 keys: Esc gets out of every one (%d wrong)" % wrong)

	# through a gate from the map, hammering the menu keys
	var locks: GDScript = load("res://scripts/beyond/gate_locks.gd")
	var to := &"glasswind_steppe" if land.spawn_name != &"glasswind_steppe" else &"verdant_gate"
	locks.mark(land.spawn_name, "open")
	locks.mark(to, "open")
	menu.open("map")
	await _frames(3)
	menu._tabs.map._travel(to)
	var unsafe := 0
	var peeked := 0
	var n := 0
	var until := Time.get_ticks_msec() + 60000
	while not land.ready_to_play and Time.get_ticks_msec() < until:
		_key([KEY_M, KEY_ESCAPE, KEY_TAB][n % 3])
		n += 1
		if not life.invulnerable:
			unsafe += 1
		if not _open_now().is_empty():
			peeked += 1
		await process_frame
	_check(land.ready_to_play and land.spawn_name == to, "travelled from the map to %s" % to)
	_check(n > 3 and peeked == 0 and unsafe == 0, "no menu opens on the way, and nothing hurts you (%d frames)" % n)
	await create_timer(0.8).timeout
	_check(_free() == "", "your hands are yours on arrival %s" % _free())
	_key(KEY_M)
	await _frames(3)
	_check(menu.is_open, "and the map opens again")

	# death with a page open
	menu.close()
	made["quests/bounty_board"].read(land.player)
	await _frames(5)
	life.invulnerable = false
	get_first_node_in_group("modal_ui")
	var card: GDScript = load("res://scripts/combat/death_card.gd")
	card._it.fall("A test")
	await _frames(3)
	_key(KEY_ESCAPE)
	_key(KEY_TAB)
	await _frames(3)
	_check(_open_now().is_empty(), "death shuts every page, and none opens over it %s" % [_open_now()])
	card._it.clear()
	await create_timer(0.8).timeout
	_check(_free() == "", "awake again, free again %s" % _free())

	# whatever forgets to let go: put right
	menu.open("map")
	await _frames(3)
	menu.is_open = false
	menu._root.visible = false
	await create_timer(0.9).timeout
	_check(_free() == "", "a page gone without letting go: put right %s" % _free())
	print("one_menu_test: %s" % ("PASSED" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())
