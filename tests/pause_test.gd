extends "res://tests/skills_test.gd"
## The settings page holds the world still, the other pages shut at the first blow, and no pause ever gets stuck.
##   godot --headless --fixed-fps 60 --path . --script res://tests/pause_test.gd

var menu: GameMenu
var p: Node3D


func _flat_ground(_x: float, _z: float) -> float: return 0.0


func _hunted(page: String) -> void:
	await _clear()
	p = _spawn_player("metal")
	p.global_position = Vector3(0, 0.2, 0)
	if is_instance_valid(menu):
		menu.queue_free()
	menu = GameMenu.new()
	world.add_child(menu)
	for i in 40: await process_frame
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	menu.open(page)
	for k in 2:
		var m := Mob.create("briar_hound", 2)
		m.position = Vector3(k * 2.0 - 1.0, 0.3, -9)
		m.home = m.position
		m.ground_height = _flat_ground
		world.add_child(m)
		m.target = p
		m._set_state(Mob.State.CHASE)


func _lives() -> bool:
	return not paused and not WorldHold.held()


func _run() -> void:
	_make_world()
	# Settings: nothing moves, nothing hurts, no clock runs.
	await _hunted("settings")
	var h := Combat.health_of(p)
	var ctl := p.find_child("PlayerController", true, false)
	var full := h.health
	var clock := Combat.now_msec()
	var foes := get_nodes_in_group("mobs")
	var stood: Vector3 = foes[0].global_position
	var rang := [false]
	create_timer(1.0, false).timeout.connect(func() -> void: rang[0] = true)
	for i in 60 * 20: await physics_frame
	ok(paused, "the settings page holds the world")
	ok(h.health == full and foes[0].global_position.distance_to(stood) < 0.01, "nothing comes nearer or hurts")
	ok(Combat.now_msec() == clock and not rang[0], "no clock runs behind it")
	menu.show_tab("map")
	ok(_lives(), "turning to the map lets the world go")
	menu.show_tab("settings")
	ok(paused, "and back holds it again")
	menu.close()
	ok(_lives(), "closing lets it go")
	ok(absi(Combat.now_msec() - clock) < 50, "the clock goes on from where it stood")
	for i in 70: await physics_frame
	ok(rang[0], "and so do the timers")

	# The map: open while they come, shut in the frame of the first blow.
	await _hunted("map")
	h = Combat.health_of(p)
	ctl = p.find_child("PlayerController", true, false)
	full = h.health
	var blow := [-1, -1]
	h.damaged.connect(func(_a: float, _s: Node, _i: Dictionary) -> void: if blow[0] < 0: blow[0] = Engine.get_physics_frames())
	menu.closed.connect(func() -> void: blow[1] = Engine.get_physics_frames())
	for i in 60 * 20:
		await physics_frame
		if blow[0] >= 0:
			break
	ok(blow[0] >= 0 and blow[0] == blow[1], "the first blow shuts the map in its own frame")
	ok(not menu.is_open and not menu._sheet.visible, "the page is out of sight")
	ok(ctl == null or ctl.process_mode == Node.PROCESS_MODE_INHERIT, "your hands are yours again")
	var esc := InputEventAction.new()
	esc.action = "menu_close"
	esc.pressed = true
	ok(menu._is_menu_key(esc), "Esc is a menu key")
	await _clear()

	# Poison that was at work already does not shut it; a blow does.
	await _hunted("map")
	for m in get_nodes_in_group("mobs"): m.queue_free()
	menu.close()
	h = Combat.health_of(p)
	h.take_damage(1.0, null, {"dot": true})
	menu.open("inventory")
	h.take_damage(1.0, null, {"dot": true})
	ok(menu.is_open, "a burn you know of leaves the page open")
	h.take_damage(1.0, null, {})
	ok(not menu.is_open, "a blow shuts it")
	menu.open("inventory")
	ok(menu._sheet.visible, "and it opens again")

	# What was pressed for the page is no swing, no block, no spell; a dodge gets through.
	menu.open("map")
	menu._burning = false
	Input.action_press("attack")
	h.take_damage(1.0, null, {})
	ok(not menu.is_open and not Input.is_action_pressed("attack"), "a button held on the page is no swing")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var one := InputEventKey.new()
	one.physical_keycode = KEY_1
	one.pressed = true
	var walk := InputEventKey.new()
	walk.physical_keycode = KEY_W
	walk.pressed = true
	ok(menu._late(click) and menu._late(one) and not menu._late(walk), "clicks and numbers wait, walking doesn't")
	for e in InputMap.action_get_events("dodge"):
		var d: InputEvent = e.duplicate()
		d.set("pressed", true)
		ok(not menu._late(d), "a dodge gets through: " + e.as_text())
	menu._shut_msec -= 260
	menu._shut_frame -= 4
	ok(not menu._late(click) and menu._late(esc), "a quarter of a second on, a click is a swing again")
	menu._shut_msec -= 200
	ok(not menu._late(esc), "and Esc is Esc")
	menu.open("inventory")

	# The window in the background.
	GameMenu.heeds_window = true
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(paused and menu.current == "inventory", "an open page holds the world while the window is away")
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	ok(_lives() and menu.is_open, "and lets it go when it is back")
	menu.close()
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok(not menu.is_open, "in town the window may go")
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	var was := current_scene.scene_file_path if current_scene else ""
	current_scene = world
	world.scene_file_path = BeyondTravel.BEYOND_SCENE
	if ctl_of(p) == null:
		var c := Node.new()
		c.set_script(load("res://scripts/characters/player_controller.gd"))
		c.name = "PlayerController"
		p.add_child(c)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		ok(menu.is_open and menu.current == "settings" and paused, "beyond the Wall it opens the settings page")
		menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		ok(paused, "which waits for you")
		menu.close()
		ok(_lives() and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "and gives the world and the mouse back")
		# The controller drops out.
		var waits = menu._get_tab("settings")._waits
		Controls.on_pad = false
		Input.joy_connection_changed.emit(0, false)
		ok(not menu.is_open, "a controller nobody holds may go")
		Controls.on_pad = true
		Controls.pad = 1
		Input.joy_connection_changed.emit(0, false)
		ok(not menu.is_open, "nor does another one matter")
		Input.joy_connection_changed.emit(1, false)
		ok(menu.is_open and menu.current == "settings" and paused and "Controller lost" in waits.text, "the one in use drops out: the world waits, and the page says why")
		ok(not Controls.on_pad, "the keys shown are the keyboard's now")
		Input.joy_connection_changed.emit(1, true)
		ok(paused and not "lost" in waits.text, "it is back: the page waits for you")
		menu.close()
		ok(_lives(), "and the world goes on")
		menu.open("map")
		Controls.on_pad = true
		Input.joy_connection_changed.emit(1, false)
		ok(menu.current == "settings" and paused, "from an open page too")
		menu.close()
		var talk := DialogueBox.new()
		world.add_child(talk)
		talk.set("is_open", true)
		menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		ok(not menu.is_open, "not in a talk")
		menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		talk.free()
	else:
		print("no mouse here: losing the window not tried")
	world.scene_file_path = was

	# Two hold it; one of them is taken away with everything in it.
	var other := Node.new()
	WorldHold.hold(other, true)
	menu.open("settings")
	menu.close()
	ok(paused, "one lets go, the other still holds")
	other.free()
	menu.open("settings")
	menu.leaving = true
	menu.close()
	ok(paused, "on the way to the title the world stays still")
	menu.free()
	ok(_lives(), "and is free once the place is gone")

	# The rule for every timer in play.
	var late: Array[String] = []
	_look("res://scripts", late)
	ok(late.is_empty(), "timers that run on through a pause: " + ", ".join(late))
	print("pause_test: %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func ctl_of(b: Node) -> Node:
	return b.find_child("PlayerController", true, false)


const RUN_ON := ["moments.gd", "music_director.gd", "essentials_hud.gd", "combat.gd", "far_folk.gd", "kept_looks.gd", "bounty_board.gd", "wallbones.gd", "world_hold.gd"]


func _look(dir: String, out: Array[String]) -> void:
	for d in DirAccess.get_directories_at(dir):
		if d != "ui":
			_look(dir + "/" + d, out)
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd") or f in RUN_ON:
			continue
		for line in FileAccess.get_file_as_string(dir + "/" + f).split("\n"):
			if line.contains("create_timer(") and not line.contains(", false)"):
				out.append(f)
