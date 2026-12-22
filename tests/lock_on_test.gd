extends SceneTree
## Check of lock-on: Q turns it on and then right off, however many others are
## near; wheel and right stick move it to the next one round, only while locked.
## Needs a window (the mouse is captured), so in the cloud:
##   xvfb-run godot --path . --rendering-driver opengl3 --script res://tests/lock_on_test.gd

var fails := 0
var _cb: Combatant


func _check(ok: bool, what: String) -> void:
	var at: Variant = _cb.lock_target if _cb else null
	print(("ok    " if ok else "FAIL  ") + what + ("" if ok else " (locked on: %s)" % [at.name if is_instance_valid(at) else "nobody"]))
	if not ok:
		fails += 1


func _initialize() -> void:
	Controls.apply()
	InputMap.add_action("toggle_mouse")   # main.gd's
	var world := Node3D.new()
	root.add_child(world)
	_box(world, Vector3(200, 1, 200), Vector3(0, -0.5, 0))
	var p: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	# left, middle, right of the way you face, and one behind a wall
	var left := _dummy(world, Vector3(-4, 0, -8))
	var mid := _dummy(world, Vector3(0, 0, -8))
	var right := _dummy(world, Vector3(4, 0, -8))
	_box(world, Vector3(4, 6, 0.5), Vector3(14, 3, -8))
	var hidden := _dummy(world, Vector3(18, 0, -10))
	for i in 60:
		await physics_frame
	# The loading curtain warms up at launch and swallows key presses meanwhile.
	var clear := 0
	while clear < 20:
		await process_frame
		clear = 0 if root.get_node("Loading")._curtain else clear + 1
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	await process_frame
	_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "the mouse is captured")
	var cb: Combatant = p.get_node("Combatant")
	_cb = cb
	mid.name = "Mid"
	left.name = "Left"
	right.name = "Right"
	hidden.name = "Hidden"

	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(cb.lock_target == null, "the wheel does nothing while not locked on")
	for round in 3:
		await _q()
		_check(cb.lock_target == mid, "Q locks on to the one in front")
		await _q()
		_check(cb.lock_target == null, "Q again lets go, with others near")

	await _q()
	await _wheel(MOUSE_BUTTON_WHEEL_DOWN)
	_check(cb.lock_target == right, "wheel down: the one to the right")
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(cb.lock_target == mid, "wheel up: back to the left")
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(cb.lock_target == left, "wheel up again: further left")
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(cb.lock_target == right, "round the circle, past the one behind a wall")
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	_wheel(MOUSE_BUTTON_WHEEL_UP)
	await _wheel(MOUSE_BUTTON_WHEEL_UP)
	_check(cb.lock_target == mid, "three notches at once are one switch")
	await _q()
	_check(cb.lock_target == null, "Q lets go after switching")

	await _q()
	var was := cb.lock_target
	await _stick(1.0)
	var after := cb.lock_target
	_check(after != null and after != was, "a flick of the right stick switches")
	await _stick(0.9)
	_check(cb.lock_target == after, "holding the stick doesn't switch again")
	await _stick(0.0)
	await _stick(-1.0)
	_check(cb.lock_target == was, "a flick back returns")
	await _stick(0.0)
	await _pad(JOY_BUTTON_RIGHT_STICK)
	_check(cb.lock_target == null, "R3 lets go")

	await _q()
	if cb.lock_target:
		cb.lock_target.queue_free()
	await _wait(0.2)
	_check(not is_instance_valid(cb.lock_target), "lock ends when they are gone")
	_check(is_instance_valid(hidden), "the one behind the wall was there all along")
	print("lock on: %d failure(s)" % fails)
	quit(1 if fails else 0)


func _box(world: Node3D, size: Vector3, at: Vector3) -> void:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	s.shape = box
	b.add_child(s)
	b.position = at
	world.add_child(b)


func _dummy(world: Node3D, at: Vector3) -> Node3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	s.shape = CapsuleShape3D.new()
	s.position.y = 1.0
	b.add_child(s)
	b.position = at
	b.add_to_group("damageable")
	world.add_child(b)
	return b


func _wait(t: float) -> void:
	await create_timer(t).timeout
	for i in 3:   # a slow renderer still gets the event to the game
		await process_frame
		await physics_frame


func _press(ev: InputEvent) -> void:
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := ev.duplicate()
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await _wait(0.2)


func _q() -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_Q
	await _press(ev)


func _wheel(button: MouseButton) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	await _press(ev)


func _pad(button: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button
	await _press(ev)


func _stick(x: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = JOY_AXIS_RIGHT_X
	ev.axis_value = x
	Input.parse_input_event(ev)
	Input.flush_buffered_events()
	await _wait(0.2)
