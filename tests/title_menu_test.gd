extends SceneTree
## Title screen check. Saves screenshots to user://shots/title_*.png and walks
## the flow: title -> settings -> back, title -> class select -> new game
## (save written) -> title again shows Continue.
## Run (needs a renderer): godot --audio-driver Dummy --path . --script res://tests/title_menu_test.gd
## Erases every save slot: use a fresh XDG_DATA_HOME. Headless also works for the flow part: add --headless.

var _fail := 0


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("user://shots")
	for i in SaveGame.MAX_SLOTS:
		SaveGame.erase(i)
	var title := await _open(GameFlow.TITLE)
	await create_timer(2.6).timeout
	await _shot("title_fresh")
	_check(not _has_entry(title, "Continue"), "no Continue without a save")
	title._on_settings()
	await _wait(30)
	await _shot("title_settings")
	var panel: SettingsPanel = title.find_children("*", "SettingsPanel", true, false)[0]
	panel._tab_buttons["Display"].button_pressed = true
	panel._show_page("Display")
	await _wait(10)
	await _shot("title_settings_display")
	GameSettings.set_value("fov", 82.0)
	panel.close()
	await _wait(20)
	var cf := ConfigFile.new()
	_check(cf.load(GameSettings.PATH) == OK and is_equal_approx(cf.get_value("settings", "fov"), 82.0), "settings saved")
	GameSettings.reset_to_defaults()
	GameSettings.save()

	title._on_new_journey()
	await create_timer(1.2).timeout
	await _wait(5)
	_check(current_scene.scene_file_path == GameFlow.CHARACTER_SELECT, "new journey opens class select")
	current_scene._select_class(2)
	current_scene._start_game()
	await _wait(30)
	_check(SaveGame.exists() and SaveGame.class_id == "metal", "save written for chosen class")
	print("after select: ", current_scene.scene_file_path)
	# The intro loads behind a loading screen: let it arrive, or it would replace
	# the title we open next.
	for i in 400:
		if current_scene and current_scene.scene_file_path == GameFlow.INTRO:
			break
		await create_timer(0.1).timeout
	await create_timer(2.0).timeout

	title = await _open(GameFlow.TITLE)
	await create_timer(2.6).timeout
	_check(_has_entry(title, "Continue"), "Continue shown with a save")
	await _shot("title_continue")
	title._on_new_journey()
	await create_timer(1.2).timeout
	await _wait(5)
	_check(current_scene.scene_file_path == GameFlow.CHARACTER_SELECT and SaveGame.exists(0), "a second journey keeps the first")
	print("RESULT: ", "PASS" if _fail == 0 else "FAIL (%d)" % _fail)
	SaveGame.erase()
	quit(_fail)


func _open(path: String) -> Node:
	change_scene_to_file(path)
	await process_frame
	await process_frame
	return current_scene


func _has_entry(title: Node, text: String) -> bool:
	for b in title._entries:
		if b.text == text:
			return true
	return false


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("user://shots/%s.png" % name)
	print("saved ", name)
