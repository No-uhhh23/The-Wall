extends SceneTree
## Cutting runes at Vell's table, in the real town: a true hand wakes the slate for the next trip, a
## bad one hardly, Esc gives the game back, coming home takes it away, and the stair can be walked.
##   godot --headless --fixed-fps 60 --path . --script res://tests/rune_slate_test.gd

const Charm := preload("res://scripts/outpost/stores/rune_charm.gd")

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
	while get_first_node_in_group("rune_station") == null or world.get_node_or_null("OutpostHosts") == null:
		await process_frame
	for i in 100:
		await process_frame
	WorldTime.set_time(3, 12.0)
	var st: Node = get_first_node_in_group("rune_station")
	var hosts: Node = world.get_node("OutpostHosts")
	var player: Node3D = world.get_node("Player")
	player.global_position = st.spot() + Vector3(0, 0.1, 0)
	for i in 40:
		await process_frame
	_check(player.global_position.distance_to(st.spot()) < 0.6, "one can stand at the table (%.2f m off)" % player.global_position.distance_to(st.spot()))
	var offers: Array = hosts._interactables.filter(func(e: Dictionary) -> bool: return e.run == Callable(st, "cut"))
	_check(offers.size() == 1 and offers[0].enabled.call(), "the talk key offers it")
	SaveGame.extra.erase(Charm.KEY)
	for how: String in ["miss", "esc", "keys", "well"]:
		st.cut()
		var frames := 0
		while st.is_open and frames < 7000:
			await process_frame
			frames += 1
			if how == "esc" and frames == 200:
				var esc := InputEventKey.new()
				esc.physical_keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
			elif st.step == "cut" and how == "well":
				var ev := InputEventMouseMotion.new()      # by the mouse, as one would
				var way: Vector2 = (st.guide - st.tip).limit_length(0.004) / st.BY_MOUSE
				ev.relative = Vector2(way.x, -way.y)
				st._press(ev)
			elif st.step == "cut" and how == "keys":      # a hand that is always a little behind
				st.move((st.guide - st.tip).limit_length(st.BY_KEY / 60.0) if not st.cutting or frames % 9 == 0 else Vector2.ZERO)
			elif st.step == "cut" and how == "miss":      # sets the point down and lets go
				st.move((st.guide - st.tip) if not st.cutting else Vector2.ZERO)
			if st.step == "done" and st.done_t > 1.0:
				var click := InputEventMouseButton.new()
				click.button_index = MOUSE_BUTTON_LEFT
				click.pressed = true
				st._press(click)
		_check(frames < 7000, "%s: it ends (%.0f s, %d lines)" % [how, frames / 60.0, st.marks.size()])
		for i in 10:
			await process_frame
		var total: float = st.total()
		var got: float = Charm.mods().get("dmg_ability_pct", 0.0)
		_check(is_equal_approx(got, 0.03) if how == "well" else got <= (0.02 if how == "keys" else 0.011), "%s: score %.2f, slate worth %.2f" % [how, total, got])
		_check(player.look.visible and root.get_camera_3d() != st.cam and not st.rooms.parts.Hand.visible, "camera, body and hand are back")
		var hands: Node = world.find_child("PlayerController", true, false)
		_check(hands != null and hands.process_mode == Node.PROCESS_MODE_INHERIT, "the player can move again")
	var with := SkillRuntime.total("dmg_ability_pct")
	SkillRuntime.on_arrive(true)
	_check(is_equal_approx(SkillRuntime.total("dmg_ability_pct"), with), "it goes along beyond the Wall")
	SkillRuntime.on_arrive(false)
	_check(is_equal_approx(SkillRuntime.total("dmg_ability_pct"), with - 0.03), "and is gone once home")
	_check(Charm.settle(1.0).contains("tomorrow") and Charm.mods().is_empty(), "once a day")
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
	print("rune_slate_test: ", "PASS" if bad.is_empty() else "FAIL %s" % [bad])
	OS.kill(OS.get_process_id())
