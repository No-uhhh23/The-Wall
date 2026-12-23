extends SceneTree
## Plays the intro end to end without a person: climbs the trail by
## teleporting along it, clicks through every dialogue, sleeps, then checks
## the quest loop (loot, sell, pay). Headless:
##   godot --headless --path . --script res://tests/intro_test.gd

var _fail := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _journey() -> Node:
	return root.get_node("Journey")


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _run() -> void:
	var J := _journey()
	SaveGame.new_game("metal", "female")
	J.reset_for_new_game()
	J.intro_pending = true
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	var main := current_scene
	var director: Node = main.get_node_or_null("IntroDirector")
	var hosts: Node = main.get_node_or_null("OutpostHosts")
	_check(director != null and hosts != null, "intro director and hosts attached to main")
	var trail: Node = main.get_node_or_null("ClimbTrail")
	_check(trail != null, "climb trail built")
	if trail == null:
		quit(1)
		return
	var player: CharacterBody3D = main.get_node("Player")
	_check(player.global_position.y < -80.0, "player starts low on the cliff (y=%.1f)" % player.global_position.y)
	# The player must be standing on something.
	await _wait(1.5)
	_check(player.is_on_floor() and player.global_position.y < -80.0, "player stands on the start ledge (y=%.1f)" % player.global_position.y)
	# Walk each leg: teleport to each checkpoint and let physics settle.
	for c in trail.checkpoints:
		player.global_position = c["pos"] + Vector3(0, 0.5, 0)
		player.velocity = Vector3.ZERO
		await _wait(0.6)
		_check(player.is_on_floor() and absf(player.global_position.y - c["pos"].y) < 1.5, "stands on leg at y=%.1f (now %.1f)" % [c["pos"].y, player.global_position.y])
	# A slip off a bridge puts you back on the ledge before it, on the same leg.
	var ctl: Node = player.get_node("PlayerController")
	ctl.process_mode = Node.PROCESS_MODE_DISABLED   # it would overwrite our steps
	var hole: Vector3 = trail.road(2, trail.crossings[2][0]["s0"] - 1.0)
	player.global_position = hole + Vector3(0, 0.3, 0)
	await _wait(0.5)
	player.global_position = hole + Vector3(0, 0.0, 9.0)
	player.velocity = Vector3.ZERO
	await _wait(3.0)
	_check(director._stage == "climb" and player.is_on_floor() and player.global_position.distance_to(hole) < 14.0 and player.global_position.y > hole.y - 5.0,
		"a fall ends back on the ledge (%s, slipped at %s)" % [player.global_position, hole])
	# Walk the last ledge for real (tests/climb_course_test.gd does the whole climb).
	player.global_position = trail.road(trail.legs - 1, trail.leg_length - 8.0) + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	var last := {"pos": trail.road(trail.legs - 1, trail.leg_length - 4.0)}
	var t := 0.0
	while t < 20.0 and player.global_position.z > 38.6:
		var to_top: Vector3 = trail.top_point - player.global_position
		to_top.y = 0
		# Stay in the lane like a person would; turn in under the arch at the end.
		if absf(to_top.x) > 0.8:
			to_top.z = clampf((last["pos"] as Vector3).z - player.global_position.z, -2.0, 2.0)
			to_top.x = signf(to_top.x) * 4.0
		player.move_intent = to_top.normalized()
		player.wants_sprint = false
		await physics_frame
		t += 1.0 / 60.0
	print("  walked last leg in %.1fs, now at %s" % [t, player.global_position])
	ctl.process_mode = Node.PROCESS_MODE_INHERIT
	_check(player.global_position.y > -1.0, "reached the top of the trail by walking")
	t = 0.0
	while t < 4.0 and director._stage == "climb":
		player.move_intent = Vector3.FORWARD
		await physics_frame
		t += 1.0 / 60.0
	player.move_intent = Vector3.ZERO
	_check(director._stage == "greet", "arrival triggered (stage %s)" % director._stage)
	# Talk through everything; take the tour.
	var dlg: DialogueBox = hosts.dialogue
	var guide: Node3D = hosts.guide
	var lines_seen := 0
	var inside := false
	# The controller would zero move_intent every frame; drive the body ourselves.
	player.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	t = 0.0
	while t < 400.0 and director._stage != "bed":
		# Follow the waypoint (usually the guide).
		var wt = hosts._waypoint_target
		var goal: Vector3 = guide.global_position
		if wt is Node3D and is_instance_valid(wt):
			goal = wt.global_position
		elif wt is Vector3:
			goal = wt
		# The innkeeper is indoors: go in by the door, not at the wall beside it.
		if wt == hosts.innkeeper and not inside:
			goal = hosts.spot("InnDoor")
			var flat := goal - player.global_position
			flat.y = 0
			if flat.length() < 0.8:
				inside = true
		var to := goal - player.global_position
		to.y = 0
		if to.length() > (0.6 if wt == hosts.innkeeper and not inside else 3.0):
			if to.length() > 9.0:
				player.global_position = goal - to.normalized() * 2.5 + Vector3(0, 0.5, 0)
			player.move_intent = to.normalized()
		else:
			player.move_intent = Vector3.ZERO
		if dlg.is_open:
			if dlg._waiting_choice:
				dlg._picked.emit(0)
			else:
				dlg._finish_typing()
				dlg._advanced.emit()
				lines_seen += 1
		await _wait(0.05)
		t += 0.05
		if fmod(t, 20.0) < 0.05:
			var gb: GuideBrain = guide.get_node("GuideBrain")
			print("  phys=%d fps=%.0f t=%.0f stage=%s guide=%s moving=%s target=%s player=%s" % [Engine.get_physics_frames(), Engine.get_frames_per_second(), t, director._stage, guide.global_position.snapped(Vector3.ONE * 0.1), gb._moving, gb._target, player.global_position.snapped(Vector3.ONE * 0.1)])
	print("  tour lines: %d, time %.0fs" % [lines_seen, t])
	_check(director._stage == "bed", "tour and inn talk finished")
	_check(lines_seen >= 25, "heard the tour (%d lines)" % lines_seen)
	# Go to bed.
	for m in ["InnStairsFoot", "InnUpstairs", "FirstNightRoomDoor", "FirstNightBed"]:
		player.global_position = hosts.spot(m) + Vector3(0, 0.3, 0)
		await _wait(0.4)
	t = 0.0
	while t < 30.0 and not SaveGame.intro_done:
		await _wait(0.2)
		t += 0.2
	_check(SaveGame.intro_done, "slept: intro done")
	_check(SaveGame.nights_paid == 0 and SaveGame.nights_slept == 1, "free night used (paid %d, slept %d)" % [SaveGame.nights_paid, SaveGame.nights_slept])
	_check(J.active_quest_id() == J.QUEST, "first quest started")
	await _wait(8.0)
	_check(not is_instance_valid(director) or director._stage == "done", "director done")
	# Quest loop without the beyond scene.
	J.notify(&"entered_beyond")
	var before: int = J.loot_value()
	J.add_loot(&"cinder_ore", 2)
	_check(J.loot_value() == before + 12, "picked up 2 cinder ore (worth 12)")
	J.notify(&"returned_home")
	_check(J.current_step(J.QUEST)["id"] == "sell", "after loot and return: sell step")
	_check(PlayerData.get_quest(J.QUEST).objectives.size() == 6, "quest shows in the menus' quest log")
	var gold0: int = PlayerData.gold
	var earned: int = J.sell_all_loot()
	_check(earned >= 12 and PlayerData.gold == gold0 + earned and SaveGame.gold == PlayerData.gold, "sold loot for %d gold" % earned)
	_check(J.pay_night(), "paid for a night")
	_check(J.quests[String(J.QUEST)]["state"] == "done" and PlayerData.get_quest(J.QUEST).state == "done", "quest complete in both places")
	print("intro_test: %s (%d failures)" % ["OK" if _fail == 0 else "FAILED", _fail])
	quit(1 if _fail else 0)
