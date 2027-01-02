extends SceneTree
## The skill tree: a click only chooses a star, IMPROVE on its card spends the point; the same with a controller.
##   godot --headless --path . --script res://tests/skill_choose_test.gd      [-- --shot=FILE.png, with a window]

var fails := 0
var menu: GameMenu
var page: Control


func _check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print(("ok    " if ok else "FAIL  ") + what)


func _frames(n := 3) -> void:
	for i in n:
		await process_frame


func _mouse(at: Vector2, press := true) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	root.push_input(m, true)
	if press:
		for down in [true, false]:
			var b := InputEventMouseButton.new()
			b.button_index = MOUSE_BUTTON_LEFT
			b.position = at
			b.global_position = at
			b.pressed = down
			root.push_input(b, true)
	await _frames()


func _pad(b: JoyButton) -> void:
	for down in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = b
		ev.pressed = down
		root.push_input(ev)
	await _frames()


func _star(id: StringName) -> Vector2:
	return page._canvas.get_global_transform_with_canvas() * page._canvas._pos[id]


func _middle(c: Control) -> Vector2:
	return c.get_global_transform_with_canvas() * (c.size * 0.5)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	PlayerData.ensure_started()
	PlayerData.learned.clear()
	PlayerData.level = 8
	PlayerData.skill_points = 5
	menu = GameMenu.new()
	scene.add_child(menu)
	await create_timer(1.5).timeout
	menu.open("skills")
	await create_timer(0.5).timeout
	page = menu._tabs.skills
	var open: Array = page._canvas.tree.nodes.filter(func(n: Dictionary) -> bool: return SkillTreeData.can_learn(n.id)).map(func(n: Dictionary) -> StringName: return n.id)
	open.sort_custom(func(x: StringName, y: StringName) -> bool: return int(SkillTreeData.get_node_info(x).max) > int(SkillTreeData.get_node_info(y).max))
	var a: StringName = open[0]      # one with several ranks
	var b: StringName = open[1]
	await _mouse(_star(a), false)
	_check(page._focus == a and page._improve_button() == null, "hovering reads, without a button")
	await _mouse(_star(a))
	_check(PlayerData.skill_points == 5 and PlayerData.rank_of(a) == 0, "one click spends nothing")
	await _mouse(_star(a))
	_check(PlayerData.skill_points == 5, "nor does a second one")
	_check(page._picked == a and page._improve_button() != null and page._improve_button().text == "IMPROVE", "but the star is chosen, with IMPROVE on its card")
	await _mouse(_star(b), false)
	_check(page._focus == a, "the card stays while the pointer passes over others")
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--shot="):
			await create_timer(0.5).timeout
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(a_.get_slice("=", 1))
	await _mouse(_middle(page._improve_button()))
	_check(PlayerData.skill_points == 4 and PlayerData.rank_of(a) == 1, "IMPROVE spends one point")
	await _mouse(_middle(page._improve_button()))
	_check(PlayerData.rank_of(a) == 2 and page._picked == a, "and again, the star still chosen")
	await _mouse(_star(b))
	_check(page._picked == b and PlayerData.rank_of(b) == 0, "another click, another star")
	await _mouse(page._canvas.get_global_transform_with_canvas() * Vector2(4, 4))
	_check(page._picked == &"", "a click on the sky lets go")
	# a controller
	page._canvas.grab_focus()
	page._canvas._set_hover(b)
	await _pad(JOY_BUTTON_A)
	_check(page._picked == b and PlayerData.rank_of(b) == 0 and page._improve_button().has_focus(), "A chooses, and lights IMPROVE")
	await _pad(JOY_BUTTON_A)
	_check(PlayerData.rank_of(b) == 1, "A again improves")
	_check(root.gui_get_focus_owner() != null, "something stays lit")
	await _pad(JOY_BUTTON_B)
	_check(menu.is_open and page._picked == &"" and page._canvas.has_focus(), "B goes back to the stars")
	await _pad(JOY_BUTTON_B)
	_check(not menu.is_open, "B once more leaves")
	print("skill_choose_test: %s" % ("PASSED" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())
