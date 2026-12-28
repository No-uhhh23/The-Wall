extends SceneTree
## Voices on the Audio page: once at the title, once in the game's menu, the same two rows; what you set there is kept
## for the next start, and "Restore defaults" covers it. Set with the mouse, as a player does. Under a minute.
##   XDG_DATA_HOME=/tmp/x godot --headless --path . --script res://tests/voice_settings_test.gd
## With a renderer it saves pictures at interface 1.0 and 1.5 to user://shots/<page>_<place>_<10|15>.png.

const CFG := "user://people.cfg"

var _fails := 0
var _voice: Node


func _initialize() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _ok(good: bool, what: String) -> void:
	_fails += 0 if good else 1
	print("ok    " if good else "FAIL  ", what)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.size = Vector2i(1280, 720)      # headless the pages would have twice the room
	SaveGame.new_game("apothecary", "female", "Lily")
	PlayerData.started = false
	PlayerData.ensure_started()
	_voice = root.get_node(^"People").voice
	_ok(not _voice.bank_clips(SettingsPanel.SAMPLE[0], SettingsPanel.SAMPLE[1]).is_empty(), "the sample is a recorded line")
	for scale: float in [1.0, 1.5]:
		root.content_scale_factor = scale
		change_scene_to_file("res://scenes/ui/title_menu.tscn")
		await create_timer(3.0).timeout
		current_scene._on_settings()
		await create_timer(0.4).timeout
		await _page_works("title", scale, current_scene)
		var place := Node3D.new()
		root.add_child(place)
		current_scene.queue_free()
		current_scene = place
		var menu := GameMenu.new()
		place.add_child(menu)
		await _wait(3)
		menu.open("settings")
		await _page_works("game", scale, menu)
	print("RESULT VOICES ", "PASS" if _fails == 0 else "FAILED %d" % _fails)
	OS.kill(OS.get_process_id())


func _page_works(where: String, scale: float, under: Node) -> void:
	var at := "%s at %.1f: " % [where, scale]
	await _wait(20)
	var panels := under.find_children("*", "SettingsPanel", true, false)
	_ok(panels.size() == 1, at + "one settings panel")
	var panel: SettingsPanel = panels[0]
	panel._tab_buttons["Audio"].button_pressed = true
	panel._show_page("Audio")
	await _wait(10)
	var words := under.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree() and l.text.to_lower().begins_with("voices"))
	_ok(words.size() == 1, at + "voices stand there once (%d)" % words.size())
	var bar: HSlider = panel._controls["voice_volume"]
	var pick: OptionButton = panel._controls["voice_mode"]
	var screen := bar.get_viewport_rect().grow(1.0)
	for c: Control in [bar, pick]:
		var scroll := _scroll_of(c)
		if scroll:
			scroll.ensure_control_visible(c)
			await _wait(3)
		_ok(screen.encloses(c.get_global_rect()), at + "%s is on the screen" % c.get_class())
	for page: String in ["Display", "Controls", "Audio"]:
		panel._show_page(page)
		panel._tab_buttons[page].button_pressed = true
		await _wait(4)
		var room := panel._scroll.size.y
		_ok(panel._pages[page].size.y <= room + 1.0, at + "%s needs no scrolling (%d of %d)" % [page, panel._pages[page].size.y, room])
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("user://shots/%s_%s_%d.png" % [page, where, roundi(scale * 10)])
	var top: Control = panel._controls["master_volume"]
	for b: Button in panel._tab_buttons.values():
		b.grab_focus()
		await _key(KEY_DOWN)
		_ok(root.gui_get_focus_owner() == top, at + "down from %s goes to the first row" % b.text)
	bar.grab_focus()
	var said: int = _voice._line_serial
	for i in 3:
		await _key(KEY_LEFT)
	_ok(_voice._line_serial == said, at + "quiet while the keys move it")
	await create_timer(0.6).timeout
	_ok(_voice._line_serial == said + 1, at + "one sentence once it rests (%d)" % (_voice._line_serial - said))
	_ok(_voice._player.playing or _voice._talk != null and _voice._talk.playing, at + "and it is heard")
	var before: float = _voice.volume
	await _click(bar, 0.3)
	_ok(absf(_voice.volume - 0.3) < 0.04 and _voice.volume != before, at + "a click on the bar sets it (%.2f)" % _voice.volume)
	pick.select(1)
	pick.item_selected.emit(1)
	_ok(_voice.mode == "off", at + "Off is off")
	var again: Node = load("res://scripts/people/people_voice.gd").new()
	again._load_settings()
	_ok(again.mode == "off" and is_equal_approx(again.volume, _voice.volume), at + "the next start has it")
	again.free()
	panel._on_reset()
	_ok(_voice.mode == "spoken" and is_equal_approx(_voice.volume, 0.9) and pick.selected == 0 and is_equal_approx(bar.value, 0.9), at + "Restore defaults brings them back")


func _scroll_of(c: Node) -> ScrollContainer:
	while c and not c is ScrollContainer:
		c = c.get_parent()
	return c


func _key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(2)


func _click(c: Control, along: float) -> void:
	var r := c.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, c.size)
	var here := r.position + r.size * Vector2(along, 0.5)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = root.get_final_transform() * here
		e.global_position = e.position
		Input.parse_input_event(e)
		await _wait(3)
