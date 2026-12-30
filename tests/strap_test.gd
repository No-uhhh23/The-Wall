extends SceneTree
## Sewing a strap at Needle & Hem, in the real town: even stitches help on the next trip, a
## bad ones hardly, Esc gives the game back, coming home takes it away, and the stair can be walked.
##   godot --headless --fixed-fps 60 --path . --script res://tests/strap_test.gd

const Gift := preload("res://scripts/outpost/stores/strap_gift.gd")

var bad: Array = []


func _check(ok: bool, what: String) -> void:
	print("  ", "ok    " if ok else "WRONG ", what)
	if not ok:
		bad.append(what)


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	SaveGame.intro_done = true
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while get_first_node_in_group("seam_station") == null or world.get_node_or_null("OutpostHosts") == null:
		await process_frame
	for i in 100:
		await process_frame
	WorldTime.set_time(3, 12.0)
	var st: Node = get_first_node_in_group("seam_station")
	var hosts: Node = world.get_node("OutpostHosts")
	var player: Node3D = world.get_node("Player")
	player.global_position = st.spot() + Vector3(0, 0.1, 0)
	for i in 40:
		await process_frame
	_check(player.global_position.distance_to(st.spot()) < 0.6, "one can stand at the clamp (%.2f m off)" % player.global_position.distance_to(st.spot()))
	var offers: Array = hosts._interactables.filter(func(e: Dictionary) -> bool: return e.run == Callable(st, "sew"))
	_check(offers.size() == 1 and offers[0].enabled.call(), "the talk key offers it")
	SaveGame.extra.erase(Gift.KEY)
	for how: String in ["miss", "esc", "keys", "well"]:
		st.sew()
		var frames := 0
		while st.is_open and frames < 7000:
			await process_frame
			frames += 1
			if how == "esc" and frames == 200:
				var esc := InputEventKey.new()
				esc.physical_keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
			elif st.step == "draw":
				var hold := InputEventMouseButton.new()      # by the mouse, as one would
				hold.button_index = MOUSE_BUTTON_LEFT
				hold.pressed = st.slack > {"well": 0.03, "keys": 0.2, "miss": -9.0, "esc": 0.0}[how]
				if hold.pressed != st.pulling:
					st._press(hold)
			if st.step == "done" and st.done_t > 1.0:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				st._press(click)
		_check(frames < 7000, "%s: it ends (%.0f s, %d stitches)" % [how, frames / 60.0, st.left.size()])
		for i in 10:
			await process_frame
		var total: float = st.total()
		var got: float = Gift.mods().get("max_stamina", 0.0)
		_check(is_equal_approx(got, 10.0) if how == "well" else (got > 0.0 and got <= 6.0 if how == "keys" else got == 0.0), "%s: score %.2f, strap worth %.0f" % [how, total, got])
		_check(player.look.visible and root.get_camera_3d() != st.cam and not st.rooms.parts.Hand.visible, "camera, body and hand are back")
		var hands: Node = world.find_child("PlayerController", true, false)
		_check(hands != null and hands.process_mode == Node.PROCESS_MODE_INHERIT, "the player can move again")
	var with := SkillRuntime.total("max_stamina")
	SkillRuntime.on_arrive(true)
	_check(is_equal_approx(SkillRuntime.total("max_stamina"), with), "it goes along beyond the Wall")
	SkillRuntime.on_arrive(false)
	_check(is_equal_approx(SkillRuntime.total("max_stamina"), with - 10.0), "and is gone once home")
	_check(Gift.settle(1.0).contains("tomorrow") and Gift.mods().is_empty(), "once a day")
	# up the stair on one's own feet
	var ctl: Node = world.find_child("PlayerController", true, false)
	ctl.process_mode = Node.PROCESS_MODE_DISABLED
	var foot: Vector3 = st.rooms.to_global(st.rooms.spots.stair[0] + Vector3(0, 0.1, 0.35))
	var head: Vector3 = st.rooms.to_global(st.rooms.spots.stair[1] + Vector3(0, 0, -0.6))
	player.global_position = foot
	for i in 420:
		var to := head - player.global_position
		to.y = 0.0
		player.move_intent = to.normalized() if to.length() > 0.25 else Vector3.ZERO
		await process_frame
	_check(player.global_position.distance_to(head) < 0.7, "the stair can be walked (%.2f m from its head)" % player.global_position.distance_to(head))
	print("strap_test: ", "PASS" if bad.is_empty() else "FAIL %s" % [bad])
	OS.kill(OS.get_process_id())
