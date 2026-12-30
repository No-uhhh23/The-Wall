extends SceneTree
## Holding the shield against the Wallstone Armory's practice arm, in the real town: a good bout sets
## the straps for the next trip, a bad one doesn't, Esc gives the game back, coming home takes it away.
##   godot --headless --fixed-fps 60 --path . --script res://tests/shield_bout_test.gd

const Fit := preload("res://scripts/outpost/stores/armory_fit.gd")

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
	while get_first_node_in_group("guard_station") == null or world.get_node_or_null("OutpostHosts") == null:
		await process_frame
	for i in 100:
		await process_frame
	WorldTime.set_time(3, 12.0)
	var st: Node = get_first_node_in_group("guard_station")
	var hosts: Node = world.get_node("OutpostHosts")
	var player: Node3D = world.get_node("Player")
	player.global_position = st.spot() + Vector3(0, 0.1, 0)
	for i in 40:
		await process_frame
	_check(player.global_position.distance_to(st.spot()) < 0.6, "one can stand at the arm (%.2f m off)" % player.global_position.distance_to(st.spot()))
	var offers: Array = hosts._interactables.filter(func(e: Dictionary) -> bool: return e.run == Callable(st, "bout"))
	_check(offers.size() == 1 and offers[0].enabled.call(), "the talk key offers it")
	SaveGame.extra.erase(Fit.KEY)
	for how: String in ["miss", "esc", "well"]:
		st.bout()
		var frames := 0
		while st.is_open and frames < 4000:
			await process_frame
			frames += 1
			if how == "esc" and frames == 200:
				var esc := InputEventKey.new()
				esc.physical_keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
			elif how == "well" and st.step == "guard" and not st._settled and st._met == "" and st.left() <= 0.03:
				st.raise(st.side)
			if st.step == "done" and st.done_t > 1.0:
				st.raise("high")
		_check(frames < 4000, "%s: it ends (%.0f s)" % [how, frames / 60.0])
		for i in 10:
			await process_frame
		var total: float = st.total()
		var fit: float = Fit.mods().get("armor", 0.0)
		_check(is_equal_approx(fit, 0.03) if how == "well" else fit == 0.0, "%s: score %.2f, straps worth %.2f" % [how, total, fit])
		_check(player.look.visible and root.get_camera_3d() != st.cam and not st.rooms.parts.Guard.visible, "camera, body and shield are back")
		var hands: Node = world.find_child("PlayerController", true, false)
		_check(hands != null and hands.process_mode == Node.PROCESS_MODE_INHERIT, "the player can move again")
	var with := SkillRuntime.total("armor")
	SkillRuntime.on_arrive(true)
	_check(is_equal_approx(SkillRuntime.total("armor"), with), "it goes along beyond the Wall")
	SkillRuntime.on_arrive(false)
	_check(is_equal_approx(SkillRuntime.total("armor"), with - 0.03), "and is gone once home")
	_check(Fit.settle(1.0).contains("tomorrow") and Fit.mods().is_empty(), "once a day")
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
	print("shield_bout_test: ", "PASS" if bad.is_empty() else "FAIL %s" % [bad])
	OS.kill(OS.get_process_id())
