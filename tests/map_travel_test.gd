extends SceneTree
## Fast travel by the arches on the map: mouse and controller, from the Outpost and beyond. Needs a renderer:
##   xvfb-run -s "-screen 0 1152x648x24" godot --audio-driver Dummy --rendering-driver opengl3 \
##     --path . --resolution 1152x648 --script res://tests/map_travel_test.gd -- OUTDIR
## Uses (and erases) the save slot. The 3D view is never drawn. About 2 minutes.

const Tab := preload("res://scripts/ui/menus/tabs/map_tab.gd")
var out := ""
var fails := 0


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _shot(name: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + "/" + name + ".png")
	RenderingServer.render_loop_enabled = false


func _until(what: Callable, secs := 240.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < secs * 1000.0:
		await process_frame
		if what.call():
			return true
	return false


func _ready_in(path: String) -> bool:
	return await _until(func() -> bool:
		var s := current_scene
		return s != null and s.scene_file_path == path and s.get_node_or_null("EssentialsHud") != null and s.get("ready_to_play") != false and not root.get_node("Loading").get("busy"))


func _map() -> Array:
	var menu: GameMenu = current_scene.find_children("*", "GameMenu", true, false)[0]
	menu.open("map")
	var tab: Node = menu.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.get_script() == Tab)[0]
	RenderingServer.render_loop_enabled = tab._view.texture == null      # the town's chart is drawn once
	await _until(func() -> bool: return tab._view.texture != null, 60.0)
	for i in 10:
		await process_frame
	RenderingServer.render_loop_enabled = false
	return [menu, tab]


func _pin(view: Control, to: StringName) -> Dictionary:
	return view.doors().filter(func(p: Dictionary) -> bool: return p.to == to)[0]


func _mouse(view: Control, at: Vector2, drag := Vector2.ZERO) -> void:
	var p := view.get_global_transform_with_canvas() * at
	var m := InputEventMouseMotion.new()
	m.position = p
	m.global_position = p
	root.push_input(m, true)
	await process_frame
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = down
		b.position = p if down else p + drag
		b.global_position = b.position
		root.push_input(b, true)
		if down and drag != Vector2.ZERO:
			var d := InputEventMouseMotion.new()
			d.position = p + drag
			d.global_position = d.position
			d.relative = drag
			d.button_mask = MOUSE_BUTTON_MASK_LEFT
			root.push_input(d, true)


func _pad(button: int) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		root.push_input(e, true)
	await process_frame


func _hover(view: Control, at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = view.get_global_transform_with_canvas() * at
	m.global_position = m.position
	root.push_input(m, true)
	await process_frame


func _travel_buttons(tab: Node) -> int:
	return tab._legend.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text.begins_with("Travel to")).size()


func _run() -> void:
	out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	for g: StringName in [&"stonehorn_rise", &"verdant_gate", &"amber_meadow"]:
		GateLocks.mark(g, "open")
	Homestead._data().plot = 0
	root.disable_3d = true
	RenderingServer.render_loop_enabled = false
	change_scene_to_file("res://scenes/main.tscn")
	ok(await _ready_in("res://scenes/main.tscn"), "in the Outpost")
	var mt: Array = await _map()
	var tab: Node = mt[1]
	var view: Control = tab._view
	ok(_travel_buttons(tab) == 0, "no names to click for travel")
	tab._mode_buttons.beyond.pressed.emit()
	await _until(func() -> bool: return view.texture != null, 60.0)
	await process_frame
	ok(view.doors().size() == 4, "four open gates to choose (%d)" % view.doors().size())
	ok(view.doors().all(func(p: Dictionary) -> bool: return Rect2(Vector2.ZERO, view.size).has_point(view.to_screen(p.xz))), "all of them in sight")
	await _hover(view, view.to_screen(_pin(view, &"stonehorn_rise").xz) + Vector2(9, 7))
	ok(view.aim.get("to") == &"stonehorn_rise" and view.mouse_default_cursor_shape == Control.CURSOR_POINTING_HAND, "pointing near the arch picks it")
	await _shot("travel_outpost")
	await _mouse(view, view.to_screen(_pin(view, &"stonehorn_rise").xz), Vector2(60, 0))
	await process_frame
	ok(mt[0].is_open, "dragging the map from an arch goes nowhere")
	await _mouse(view, view.size * 0.5 + Vector2(0, 5000.0).limit_length(view.size.y * 0.45))
	ok(mt[0].is_open, "nor does a click on open land")
	await _mouse(view, view.to_screen(_pin(view, &"stonehorn_rise").xz))
	ok(await _ready_in(BeyondTravel.BEYOND_SCENE) and current_scene.spawn_name == &"stonehorn_rise", "a click on the arch leads there")

	# Beyond, at that gate: the controller.
	for i in 30:
		await process_frame
	ok(current_scene.gate_at_player() == &"stonehorn_rise", "standing at the gate")
	mt = await _map()
	tab = mt[1]
	view = tab._view
	ok(_travel_buttons(tab) == 0, "no names there either")
	ok(_pin(view, &"stonehorn_rise").why == "You are here", "the gate you stand at says so")
	mt[0]._pad_last = true
	tab.first_focus().grab_focus()
	await process_frame
	ok(view.has_focus() and view.aim.get("to") == &"verdant_gate", "the controller starts on the nearest other arch (%s)" % view.aim.get("name"))
	await _pad(JOY_BUTTON_DPAD_RIGHT)
	ok(view.aim.get("to") == &"stonehorn_rise", "right: Stonehorn Rise (%s)" % view.aim.get("name"))
	await _pad(JOY_BUTTON_A)
	ok(mt[0].is_open, "choosing the gate you are at stays")
	await _pad(JOY_BUTTON_DPAD_UP)
	ok(view.aim.get("to") == &"glasswind_steppe", "up: Glasswind Steppe (%s)" % view.aim.get("name"))
	await _shot("travel_beyond_pad")
	await _pad(JOY_BUTTON_A)
	ok(await _until(func() -> bool: return current_scene.ready_to_play and current_scene.spawn_name == &"glasswind_steppe" and current_scene.gate_at_player() == &"glasswind_steppe", 90.0), "and A leads there")

	# Away from any gate nothing answers.
	current_scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.player.global_position += Vector3(90, 5, 0)
	mt = await _map()
	view = mt[1]._view
	await _mouse(view, view.to_screen(_pin(view, &"stonehorn_rise").xz))
	await process_frame
	ok(mt[0].is_open and view.aim.why == "Stand at an open gate to travel", "away from a gate the arch says why not")
	mt[0].close()

	# The manor, from the Outpost's chart, at a gate.
	current_scene.player.global_position -= Vector3(90, 5, 0)
	Homestead._data().upper = true
	mt = await _map()
	mt[1]._mode_buttons.outpost.pressed.emit()
	view = mt[1]._view
	await _until(func() -> bool: return view.texture == MapCharts.outpost_texture, 30.0)
	await process_frame
	ok(view.doors().size() == 1 and view.doors()[0].why == "", "the manor's sign can be chosen from a gate")
	await _hover(view, view.to_screen(_pin(view, &"").xz))
	await _shot("travel_manor")
	await _mouse(view, view.to_screen(_pin(view, &"").xz))
	ok(await _ready_in("res://scenes/main.tscn"), "it leads back to the Outpost")
	var door := Homestead.doorstep().origin
	var p: Vector3 = current_scene.player.global_position
	ok(Vector2(p.x - door.x, p.z - door.z).length() < 6.0, "to your own front door (%s, %s)" % [p, door])
	SaveGame.erase()
	print("map_travel_test: %d failed" % fails)
	OS.kill(OS.get_process_id())
