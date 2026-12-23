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
	_check("no button for it: still the key", Controls.key("songbook"), "B")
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
		if Tips.text(id).contains("{"):
			_check("tip %s" % id, Tips.text(id), "no braces")

	EssentialsSettings.set_bindings(kept)
	Controls.apply()
	EssentialsSettings.save()
	print("%d failed" % _failed)
	quit(1 if _failed else 0)
