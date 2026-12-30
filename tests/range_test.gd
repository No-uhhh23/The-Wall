extends SceneTree
## Trying the bows over the Grey Goose's sill, in the real town: a good round brings arrows once a
## day, a careless one nothing, Esc gives the game back, one's own quiver is never touched.
##   godot --headless --fixed-fps 60 --path . --script res://tests/range_test.gd

const Prize := preload("res://scripts/outpost/stores/range_prize.gd")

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
	while get_first_node_in_group("range_station") == null or world.get_node_or_null("OutpostHosts") == null:
		await process_frame
	for i in 100:
		await process_frame
	WorldTime.set_time(3, 12.0)
	var st: Node = get_first_node_in_group("range_station")
	var hosts: Node = world.get_node("OutpostHosts")
	var player: Node3D = world.get_node("Player")
	player.global_position = st.spot() + Vector3(0, 0.1, 0)
	for i in 40:
		await process_frame
	_check(player.global_position.distance_to(st.spot()) < 0.6, "one can stand at the sill (%.2f m off)" % player.global_position.distance_to(st.spot()))
	var offers: Array = hosts._interactables.filter(func(e: Dictionary) -> bool: return e.run == Callable(st, "round_"))
	_check(offers.size() == 1 and offers[0].enabled.call(), "the talk key offers it")
	for i in 3:
		print("  butt %d: ground %.2f" % [i, st.rooms.low(st.Yard.BUTTS[i][0].x, st.Yard.BUTTS[i][0].y)])
	# nothing stands in the way of an arrow
	var space := player.get_world_3d().direct_space_state
	for i in 3:
		for off: Vector3 in [Vector3.ZERO, Vector3(0.5, 0.2, 0), Vector3(-0.5, 0.2, 0)]:
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(st.rooms.to_global(Vector3(0, 1.8, -5.2)), st.rooms.to_global(st._faces[i] * (off + Vector3(0, 0, 0.3)))))
			_check(hit.is_empty(), "the way to butt %d is clear %s" % [i, "" if hit.is_empty() else str(hit.collider)])
	SaveGame.extra.erase(Prize.KEY)
	var quiver := PlayerData.count_of(PlayerData.ARROW)
	for how: String in ["careless", "esc", "well", "again"]:
		st.round_()
		var frames := 0
		while st.is_open and frames < 6000:
			await process_frame
			frames += 1
			if how == "esc" and frames == 200:
				var esc := InputEventKey.new()
				esc.physical_keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
			if st.step == "shoot":
				if how in ["well", "again"]:
					st.aim_at(st.shot % 4)
				else:
					st._yaw = 0.3
				if st.state == 0 and st.shot == 5:
					st.swap(1 if st.which == 0 else 0)
				st.hold_test = st.state == 0 and not st._need_let_go or st.state == 3 and st._drawn_for < st.draw_time() + 0.15
			elif st.step == "done" and st.done_t > 1.0:
				st._leave()
		_check(frames < 6000, "%s: it ends (%.0f s)" % [how, frames / 60.0])
		for i in 10:
			await process_frame
		var got := PlayerData.count_of(PlayerData.ARROW) - quiver
		_check(got == (15 if how in ["well", "again"] else 0), "%s: %d points %s, %d arrows given" % [how, st.points, st.marks, got])
		_check(player.look.visible and root.get_camera_3d() != st.cam and not st.rooms.parts.BowHand.visible and st.rooms.parts.Arrow9.visible, "camera, body and arrows are back")
		var hands: Node = world.find_child("PlayerController", true, false)
		_check(hands != null and hands.process_mode == Node.PROCESS_MODE_INHERIT, "the player can move again")
	_check(Prize.best() >= 90, "the best round is kept (%d)" % Prize.best())
	print("WRONG: %s" % [bad] if bad else "range test: all good")
	OS.kill(OS.get_process_id())
