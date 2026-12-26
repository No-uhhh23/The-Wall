extends SceneTree
## Checks the character select (naming, features, saving) and pictures it.
## Pictures need a renderer; the checks also run --headless. Writes a save:
## run with a fresh XDG_DATA_HOME, never on Noah's PC.
##   XDG_DATA_HOME=/tmp/x xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy \
##     --path . --script res://tests/character_select_shot.gd
## Shots: user://shots/select_*.jpg

var _fails := 0
var _headless := DisplayServer.get_name() == "headless"


func _initialize() -> void:
	if not SaveGame.list().is_empty():
		print("There are saves here. Use a fresh XDG_DATA_HOME.")
		OS.kill(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.size = Vector2i(1920, 1080)
	if _headless:      # no window: a 16:9 page all the same
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	change_scene_to_file("res://scenes/ui/character_select.tscn")
	await _wait(5)
	var sel: Node = current_scene
	for i in ClassCatalog.IDS.size():
		sel._class_buttons[i].grab_focus()   # as the player would
		sel._select_sex("female" if i % 2 else "male")
		await _wait(4)
		sel._stage._mix = 0.99
		var foot: float = maxf(sel._powers[2].get_global_rect().end.y, sel._back.get_global_rect().end.y)
		ok(foot <= root.get_visible_rect().size.y - 8.0, "%s: all of it on the screen (%d of %d)" % [ClassCatalog.IDS[i], foot, root.get_visible_rect().size.y])
		await _shot("select_" + ClassCatalog.IDS[i])
	ok(sel.features().is_empty() and not sel._name.editable and sel._name.text == "Lily", "Lily stays Lily")
	sel._select_class(1)
	ok(sel._name.editable and sel._name.text == "", "the name box comes back empty")
	# by pad: every power can be reached, and coming back from them or from the looks never changes who you are
	sel._in_classes = true
	sel._class_buttons[2].grab_focus()
	await _wait(60)
	var been := []
	for way in ["right", "down", "down", "right", "down", "left", "left"]:
		for on in [true, false]:
			var e := InputEventAction.new()
			e.action = "ui_" + way
			e.pressed = on
			Input.parse_input_event(e)
			await _wait(1)
		been.append(root.gui_get_focus_owner())
	ok(been.slice(0, 3) == sel._powers and been[3] == sel._begin, "the three powers, then on to the journey")
	ok(been[-1] == sel._class_buttons[2] and sel._class_index == 2, "and back to the same class")
	# by mouse: a class is a click away, wherever you were
	sel._sex_buttons["male"].grab_focus()
	await _wait(2)
	for on in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = on
		b.position = root.get_final_transform() * sel._class_buttons[4].get_global_rect().get_center()
		b.global_position = b.position
		Input.parse_input_event(b)
		await _wait(3)
	ok(sel._class_index == 4, "a click from the looks chooses another class")
	sel._select_class(1)
	sel._select_sex("male")
	sel._name.text = "  Rowan "
	sel._step_style(1)
	sel._step_beard(2)
	sel._picked["skin"] = sel._swatches["skin"][1][4]
	sel._changed()
	sel._on_height(1.05)
	await _wait(3)
	sel._close = 1.0
	await _shot("select_face")
	var want: Dictionary = sel.features()
	sel._select_class(4)
	ok(sel.features().beard == want.beard and sel.features().hair_style == want.hair_style, "choices survive a change of class")
	sel._select_class(1)
	var t := Time.get_ticks_usec()
	for k in 10:
		sel._look.rebuild()
	print("rebuild: %.1f ms" % ((Time.get_ticks_usec() - t) / 10000.0))

	SaveGame.new_game("life", "male", sel._name.text, want)
	SaveGame.char_name = ""
	SaveGame.features = {}
	ok(SaveGame.load_game(0) and SaveGame.char_name == "Rowan", "the name is saved")
	ok(SaveGame.features == want and PlayerChoice.features == want, "the looks are saved")
	ok(SaveGame.title(SaveGame.peek(0)) == "Rowan the Verdant", "the save list shows the name")
	var p: Node = load("res://scenes/characters/adventurer.tscn").instantiate()
	p.use_player_choice = true
	root.add_child(p)
	ok(p.look.features == want and absf(p.look.scale.y - sel._look.scale.y) < 0.001, "the character in the game wears them")
	p.queue_free()
	# a save from before names and looks
	var cf := ConfigFile.new()
	cf.load(SaveGame.path(0))
	cf.erase_section_key("player", "name")
	cf.erase_section_key("player", "features")
	cf.save(SaveGame.path(0))
	ok(SaveGame.load_game(0) and SaveGame.features.is_empty() and PlayerChoice.display_name() == "Verdant"
			and SaveGame.title(SaveGame.peek(0)) == "Verdant", "older saves read as before")
	print("RESULT: %s" % ("PASS" if _fails == 0 else "%d FAILED" % _fails))
	OS.kill(OS.get_process_id())


func ok(yes: bool, what: String) -> void:
	print(("ok    " if yes else "FAIL  ") + what)
	if not yes:
		_fails += 1


func _wait(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	if _headless:
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("user://shots/%s.jpg" % n, 0.92)
