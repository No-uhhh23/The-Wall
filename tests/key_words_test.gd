extends SceneTree
## Prompts name the key the player really uses: the bound one, or the controller's
## button while a controller is in hand. Run:
##   godot --headless --path . --script tests/key_words_test.gd

var _failed := 0


func _check(what: String, got: Variant, want: Variant) -> void:
	var ok: bool = got == want
	_failed += 0 if ok else 1
	print("%s  %s%s" % ["ok  " if ok else "FAIL", what, "" if ok else "  got %s, wanted %s" % [got, want]])


func _init() -> void:
	_run.call_deferred()


func b_key() -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = KEY_B
	return e


func _run() -> void:
	await process_frame
	var kept: Dictionary = EssentialsSettings.bindings().duplicate(true)
	EssentialsSettings.set_bindings({})
	Controls.reset_all()
	_check("keyboard", Controls.fill("{interact} talk  {menu}  {look}  {move}"), "E talk  Esc  Mouse  WASD")
	_check("first of two keys", Controls.key("dodge"), "Ctrl")
	_check("nothing to fill", Controls.fill("100% {of} it"), "100% {of} it")

	var l := Label.new()
	root.add_child(l)
	Controls.say(l, "{interact}  continue")
	var f := InputEventKey.new()
	f.physical_keycode = KEY_F
	Controls.rebind("interact", f)
	_check("label after rebinding", l.text, "F  continue")

	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_A
	b.pressed = true
	Input.parse_input_event(b)
	await process_frame
	await process_frame
	_check("label on a controller", l.text, "Y  continue")
	_check("page keys", Controls.fill("{pages} {move} {look} {close}"), "LB / RB Left stick Right stick B")
	_check("a button held with another", Controls.key("songbook"), "LB + D-pad down")
	var drift := InputEventJoypadMotion.new()
	drift.axis = JOY_AXIS_LEFT_X
	drift.axis_value = 0.1

	var k := InputEventKey.new()
	k.physical_keycode = KEY_W
	k.pressed = true
	Input.parse_input_event(k)
	await process_frame
	await process_frame
	_check("back on the keyboard", l.text, "F  continue")
	Input.parse_input_event(drift)
	await process_frame
	await process_frame
	_check("a drifting stick changes nothing", l.text, "F  continue")
	for id: String in Tips.TIPS:
		var said := Tips.text(id).replace("{skills}", "").replace("{use}", "")   # FirstPower fills these two
		if said.contains("{"):
			_check("tip %s" % id, said, "no braces")

	EssentialsSettings.set_bindings({})
	Controls.reset_all()
	_check("pages tip", Controls.fill("{menu_keys}"), "Tab opens your pack. J for quests, K for skills, M for the map, O for friends.")
	Controls.on_pad = true
	_check("pages tip on a controller", Controls.fill("{menu_keys}"), "View opens your pack, and LB / RB turns to quests, skills, the map and friends.")
	Controls.on_pad = false
	Controls.rebind("menu_inventory", b_key())
	InputMap.action_erase_events("menu_quests")
	_check("pages tip, rebound and one without a key", Controls.fill("{menu_keys}"), "B opens your pack. K for skills, M for the map, O for friends.")
	InputMap.action_erase_events("quick_heal")
	_check("no tip about a key you don't have", Controls.can_say("{quick_heal} heals"), false)
	var pad_keys := [KEY_KP_MULTIPLY, KEY_KP_ENTER, KEY_KP_0, KEY_KP_7, KEY_PAGEDOWN].map(func(code: int) -> String:
		var e := InputEventKey.new()
		e.physical_keycode = code
		return Controls.event_text(e))
	_check("keys as they are printed", pad_keys, ["Num *", "Num Enter", "Num 0", "Num 7", "Page Down"])
	Controls.reset_all()

	EssentialsSettings.set_bindings(kept)
	Controls.apply()
	EssentialsSettings.save()
	print("%d failed" % _failed)
	OS.kill(OS.get_process_id())
