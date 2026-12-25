extends SceneTree
## F11 and Alt+Enter, and what a first start opens as.
##   Needs a window manager, or the window never fills the screen (openbox does):
##   XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 3840x2160x24" bash -c "openbox & sleep 1; godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/full_screen_test.gd"

var fails := 0
var checks := 0
var pressed := 0
var heard := 0


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		print("FAIL  ", what)


func _key(code: Key, alt := false) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.alt_pressed = alt
		k.pressed = down
		Input.parse_input_event(k)
		for i in 6:
			await process_frame


func _write(values: Dictionary) -> void:
	var cf := ConfigFile.new()
	for k in values:
		cf.set_value("settings", k, values[k])
	cf.save(GameSettings.PATH)


func _initialize() -> void:
	for i in 90:       # until the window has settled and has the keyboard
		await process_frame
	var DS := DisplayServer
	# what is read from disk, without touching the window
	DirAccess.remove_absolute(ProjectSettings.globalize_path(GameSettings.PATH))
	GameSettings._load()
	ok(int(GameSettings.get_value("window_mode")) == 0, "a test script is no first start")
	for m in 3:
		_write({"window_mode": m})
		GameSettings._load()
		ok(int(GameSettings.get_value("window_mode")) == m, "old choice %d is kept" % m)
	_write({"fov": 80.0})
	GameSettings._load()
	ok(int(GameSettings.get_value("window_mode")) == 0, "an old file without a choice stays a window")

	GameSettings.load_and_apply()

	var button := Button.new()
	button.text = "x"
	root.add_child(button)
	button.grab_focus()
	button.pressed.connect(func() -> void: pressed += 1)
	var ear := preload("res://tests/key_ear.gd").new()
	root.add_child(ear)
	ear.enter.connect(func() -> void: heard += 1)
	var panel := SettingsPanel.new()
	panel.embedded = true
	root.add_child(panel)
	await process_frame
	button.grab_focus()
	await _key(KEY_ENTER)
	ok(pressed == 1 and heard == 1, "Enter alone presses (%d, %d)" % [pressed, heard])

	DS.window_set_size(Vector2i(1600, 900))
	DS.window_set_position(Vector2i(300, 200))
	for i in 10:
		await process_frame
	var size_was := DS.window_get_size()
	var pos_was := DS.window_get_position()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	for i in 10:
		if i == 5:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			paused = true
		var mouse := Input.mouse_mode
		await _key(KEY_F11 if i % 4 < 2 else KEY_ENTER, i % 4 >= 2)
		var full := GameSettings.is_full_screen()
		ok(full == (i % 2 == 0), "press %d: full %s" % [i + 1, full])
		ok(Input.mouse_mode == mouse, "press %d: the mouse as it was" % (i + 1))
		var cf := ConfigFile.new()
		cf.load(GameSettings.PATH)
		ok(int(cf.get_value("settings", "window_mode")) == int(full), "press %d: remembered" % (i + 1))
		ok(panel._controls["window_mode"].selected == int(full), "press %d: Settings shows it" % (i + 1))
		var lines := root.size.y * root.scaling_3d_scale
		ok(absf(lines - minf(root.size.y, 1080.0)) < 2.0, "press %d: 3D at %d lines of %d" % [i + 1, lines, root.size.y])
		if not full:
			ok(DS.window_get_size() == size_was and DS.window_get_position() == pos_was, "press %d: the window as it was %s %s" % [i + 1, DS.window_get_size(), DS.window_get_position()])
		else:
			ok(DS.window_get_size() == DS.screen_get_size(), "press %d: fills the screen %s" % [i + 1, DS.window_get_size()])
			print("full screen %s, 3D %d x %d" % [root.size, root.size.x * root.scaling_3d_scale, lines])
	paused = false
	ok(pressed == 1 and heard == 1, "Alt+Enter pressed nothing (%d, %d)" % [pressed, heard])

	# exclusive stays exclusive; a game that opened full screen goes back to a fair window
	GameSettings.set_value("window_mode", 2)
	for i in 6:
		await process_frame
	await _key(KEY_F11)
	await _key(KEY_F11)
	ok(int(GameSettings.get_value("window_mode")) == 2, "the other full screen comes back")
	GameSettings._window_rect = Rect2i()
	await _key(KEY_F11)
	var room := DS.screen_get_usable_rect()
	ok(DS.window_get_size() == room.size * 3 / 4, "a fair window: %s" % DS.window_get_size())
	print("full screen: %d checks, %d failure(s)" % [checks, fails])
	OS.kill(OS.get_process_id())
