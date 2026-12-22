extends SceneTree
## Headless check of the outpost's spyglasses: walk up to the Lookout's, press E,
## look round, zoom, step away with E and with Esc, and find everything as it was.
## Run: godot --headless --path . --script res://tests/spyglass_test.gd   (under a minute)

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveGame.new_game("metal", "male")
	SaveGame.mark_intro_done()
	SaveGame.loaded = true
	OS.low_processor_usage_mode_sleep_usec = 0
	var spy: GDScript = load("res://scripts/outpost/spyglass.gd")
	var off := OS.get_cmdline_user_args().has("--as-shipped")      # as players get it
	if not off:
		spy.usable = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await _wait(1.0)
	var t0 := Time.get_ticks_msec()      # the people come first, then their spyglasses
	while main.find_child("Spyglass", true, false) == null and Time.get_ticks_msec() - t0 < 40000:
		await _wait(0.2)
	print("ready after %d ms" % (Time.get_ticks_msec() - t0))
	var spots := get_nodes_in_group("spyglass_spots")
	print("spyglasses: ", spots.map(func(s: Node3D) -> String: return "%s %s" % [s.get_meta("view"), s.global_position]))
	_check("several spyglasses stand in the outpost", spots.size() >= 3)
	_check("each has its glass", spots.all(func(s: Node) -> bool: return s.has_node("Spyglass")))
	var spot: Node3D = null
	for s: Node3D in spots:
		if s.get_meta("view") == "lookout":
			spot = s
	_check("one is at the Lookout", spot != null)
	if spot == null:
		_end()
		return
	var glass: Node = spot.get_node("Spyglass")
	var hosts: Node = glass._hosts
	var player: CharacterBody3D = main.get_node("Player")
	var ctl: Node = player.find_child("PlayerController", true, false)
	player.global_position = spot.global_position - spot.global_basis.z * 1.3 + Vector3.UP * 0.4
	player.velocity = Vector3.ZERO
	await _wait(0.8)
	_check("standing on the ground behind it (%s)" % player.global_position, player.is_on_floor())
	if not spy.usable:
		_check("switched off, so no prompt", hosts._current.is_empty() or hosts._current.text.call() != "Look through the spyglass")
		_press("interact")
		await _wait(0.9)
		_check("and E does not open it", not glass.is_open and glass._layer == null)
		_end()
		return
	_check("the prompt offers it (%s)" % hosts._current.get("text", func() -> String: return "none").call(),
		not hosts._current.is_empty() and hosts._current.text.call() == "Look through the spyglass")
	var cam := root.get_camera_3d()
	var shown := root.find_children("*", "CanvasLayer", true, false).filter(func(c: CanvasLayer) -> bool: return c.visible)
	for way: String in ["interact", "ui_cancel"]:
		_press("interact")
		await _wait(0.9)
		_check("E opens it", glass.is_open and glass._lens.visible and root.get_camera_3d() == glass._cam)
		_check("the player is held", ctl.process_mode == Node.PROCESS_MODE_DISABLED)
		glass._yaw = 0.0
		var yaw: float = glass._yaw
		var move := InputEventMouseMotion.new()
		move.relative = Vector2(12, 0)
		Input.parse_input_event(move)
		var fov: float = glass._cam.fov
		for i in 12:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP
			wheel.pressed = true
			Input.parse_input_event(wheel)
		await _wait(0.9)
		_check("the mouse turns it (%.1f to %.1f)" % [yaw, glass._yaw], glass._yaw > yaw)
		_check("the wheel zooms in (%.1f to %.1f degrees)" % [fov, glass._cam.fov], glass._cam.fov < 7.0)
		if way == "interact":
			var blocked := []
			for pitch: float in [-38.0, -13.0, 0.0, 14.0]:
				for yaw_at in range(-72, 73, 8):
					glass._yaw = yaw_at
					glass._pitch = pitch
					glass._place(0.0)
					var from: Vector3 = glass._cam.global_position
					var q := PhysicsRayQueryParameters3D.create(from, from - glass._cam.global_basis.z * 150.0)
					var h: Dictionary = glass.get_world_3d().direct_space_state.intersect_ray(q)
					if not h.is_empty():
						blocked.append("%d/%d %.1fm %s" % [yaw_at, pitch, from.distance_to(h.position), h.collider.name])
			_check("nothing stands in front of the glass, whichever way it points %s" % str(blocked), blocked.is_empty())
		_press(way)
		await _wait(1.0)
		_check("%s steps away" % way, not glass.is_open and root.get_camera_3d() == cam and glass._layer == null)
		_check("the player walks again", ctl.process_mode != Node.PROCESS_MODE_DISABLED)
		_check("the screen is as it was", shown.all(func(c: Variant) -> bool: return not is_instance_valid(c) or c.visible))
		_check("no menu opened by the same press", get_nodes_in_group("modal_ui").all(func(m: Node) -> bool: return not (m.get("is_open") == true)))
	_end()


func _press(action: String) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)


func _wait(s: float) -> void:
	await create_timer(s).timeout


func _check(what: String, ok: bool) -> void:
	fails += int(not ok)
	print("PASS " if ok else "FAIL ", what)


func _end() -> void:
	print("SPYGLASS TEST %s" % ("PASS" if fails == 0 else "FAIL (%d)" % fails))
	OS.kill(OS.get_process_id())
