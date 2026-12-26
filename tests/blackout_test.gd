extends SceneTree
## Black screens: nothing lies on top of them but the night's own words and what somebody says, no hidden key
## hint can be pressed, and everything is back within 0.3 s.
##   godot --headless --fixed-fps 60 --path . --script res://tests/blackout_test.gd

var fails := 0
var hosts: Node
var pressed := 0
var probe := Node.new()


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	fails += int(not good)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


## Every control drawn over the black sheet, by the first part of its path.
func _over() -> Array:
	var out := {}
	for l: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		if l.layer < Blackout.LAYER or not l.visible or l.name == "Blackout" or l == hosts.hud:
			continue
		for c: Control in l.find_children("*", "Control", true, false):
			if c.get_canvas_layer_node() != l or not c.is_visible_in_tree() or not (c is Label or c is RichTextLabel or c is Panel or c is PanelContainer):
				continue
			var a := 1.0
			var at: Node = c
			while at is Control:
				a *= (at as Control).modulate.a
				at = at.get_parent()
			if a > 0.02 and c.get_global_rect().has_area():
				out["%s/%s" % [l.name, c.name]] = true
	return out.keys()


func _press() -> void:
	var key := InputMap.action_get_events("interact").filter(func(e: InputEvent) -> bool: return e is InputEventKey)[0] as InputEventKey
	for down: bool in [true, false]:
		var e := key.duplicate() as InputEventKey
		e.pressed = down
		Input.parse_input_event(e)
	Input.flush_buffered_events()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("metal", "male")
	root.get_node("Journey").finish_intro()
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 200000:
		await process_frame
		if current_scene and current_scene.has_node("OutpostHosts") and root.get_node("Loading")._curtain == null and Time.get_ticks_msec() - t0 > 5000:
			break
	hosts = current_scene.get_node("OutpostHosts")
	root.add_child(probe)
	var player: Node3D = hosts.player
	hosts.add_interaction(func() -> Vector3: return player.global_position, 2.0, func() -> String: return "Ring the bell", func() -> void: pressed += 1, func() -> bool: return true, 50)
	await _frames(240)
	ok(Notices.asking() == "Ring the bell", "a key hint is up (%s)" % Notices.asking())
	_press()
	await _frames(3)
	ok(pressed == 1, "and can be pressed")
	Notices.tell("Something to tell.")
	hosts.sleep_sequence(["Night falls over the outpost.", "Morning."])
	await _frames(100)
	await _dark("the night at the inn")
	Notices.say("Maren", "Said over the black.")
	await _frames(30)
	var over := _over()
	ok(over.size() > 0 and over.all(func(s: String) -> bool: return s.begins_with("Notices/")) and Notices._it._speech.modulate.a > 0.9 and Notices._it.layer > Blackout.LAYER, "what somebody says is over it %s" % [over])
	while Blackout.is_dark():
		await process_frame
	await _frames(18)
	ok(Notices._it._prompt.modulate.a == 1.0 and Notices.asking() == "Ring the bell" and Notices._it.layer == 15, "the key hint is back within 0.3 s")
	await _frames(90)
	# Talk over a dimmed screen: the box is on top, and its key works.
	hosts.fade_to(0.85, 0.2)
	hosts.dialogue.say([["Maren", "One."], ["Maren", "Two."]])
	await _frames(60)
	ok(hosts.dialogue.layer > Blackout.LAYER, "a talk over the black stays readable")
	hosts.dialogue._finish_typing()
	_press()
	await _frames(10)
	hosts.dialogue._finish_typing()
	_press()
	await _frames(20)
	ok(not hosts.dialogue.is_open, "and its key turns the page")
	hosts.fade_to(0.0, 0.2)
	await _frames(40)
	ok(hosts.dialogue.layer == 20, "then it is where it was")
	# Dying, and the Moonwell after it.
	var hud: CombatHud = root.find_children("*", "CombatHud", true, false)[0]
	hud.death("a test")
	root.find_children("*", "EssentialsHud", true, false)[0].recap("Your pack lies where you fell.")
	await _frames(140)
	ok("DeathWords" in str(_over()), "what became of your things is read over it")
	root.find_children("DeathWords", "CanvasLayer", true, false)[0].name = "Blackout"
	await _dark("a death")
	hud.death_clear()
	await _frames(20)
	ok(not Blackout.is_dark() and Notices._it._prompt.modulate.a == 1.0, "back after it")
	# The music card: some seconds, away in a talk, back when the book closes.
	var book: Node = root.find_children("*", "SongbookMenu", true, false)[0]
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await _frames(5)
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:      # needs a window: xvfb-run, --rendering-driver opengl3
		book._plate_t = 8.0
		await _frames(60)
		ok(book._plate.is_visible_in_tree() and book._holder.modulate.a == 1.0, "a new song shows its card")
		hosts.dialogue.say([["Maren", "One."]])
		await _frames(45)
		ok(not book._plate.visible, "away in a talk")
		hosts.dialogue._finish_typing()
		_press()
		await _frames(45)
		ok(book._plate.visible, "back after it")
		await _frames(60 * 9)
		ok(not book._plate.visible, "gone after its eight seconds")
		book.open_book() if book.has_method("open_book") else book.open()
		await _frames(30)
		book.close()
		await _frames(60)
		ok(book._plate.visible, "and here again when the book closes")
	var gate: Node = root.find_children("*", "ShaftEntrance", true, false).filter(func(n: Node) -> bool: return GateLocks.is_open(n.spawn))[0]
	current_scene._on_shaft_reached(gate)
	await _frames(40)
	await _dark("a gate")
	print("blackout: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _dark(what: String) -> void:
	ok(Blackout.is_dark(), "%s: dark (%.2f)" % [what, Blackout.amount()])
	var over := _over()
	if OS.get_cmdline_user_args().size() > 0:
		for i in 2:
			RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_cmdline_user_args()[0], what.replace(" ", "_")], 0.9)
	ok(over.is_empty(), "%s: nothing on the black %s" % [what, over])
	var was := pressed
	_press()
	await _frames(2)
	ok(pressed == was, "%s: a hidden key hint can't be pressed" % what)
