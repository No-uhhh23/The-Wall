extends SceneTree
## Quitting on the first evening keeps your place: runs of the game, each ended abruptly, each going on from the
## one before through Continue (0: quits again on the same ledge; 6: a save from before places were kept). Headless, one after the other, with a scratch save folder:
##   for i in 1 0 0 2 3 4 5 7 6; do XDG_DATA_HOME=/tmp/x godot --headless --fixed-fps 60 --path . --script res://tests/intro_resume_test.gd -- --run=$i; done

var fails := 0
var run := 1
var main: Node
var d: Node
var hosts: Node
var p: CharacterBody3D


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--run="):
			run = int(a.get_slice("=", 1))
	_go.call_deferred()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _until(f: Callable, most: float) -> bool:
	var t := 0.0
	while t < most:
		if f.call():
			return true
		await _wait(0.05)
		t += 0.05
	return false


func _go() -> void:
	var J := root.get_node("Journey")
	if run in [1, 6]:
		SaveGame.new_game("metal", "female", "Test")
		J.reset_for_new_game()
		J.intro_pending = true
		if run == 6:
			SaveGame.save()
			ok(load("res://scripts/ui/game_flow.gd").continue_game(self) and SaveGame.intro_stage(SaveGame.extra) == "", "an older save opens")
			var t := Time.get_ticks_msec()
			while Time.get_ticks_msec() - t < 60000 and (current_scene == null or current_scene.scene_file_path == ""):
				await process_frame
			ok(current_scene != null and current_scene.scene_file_path == "res://scenes/intro/intro.tscn", "and begins its evening with the prologue, as before")
			print("run 6: %d failure(s)" % fails)
			OS.kill(OS.get_process_id())
			return
		change_scene_to_file("res://scenes/main.tscn")
	else:
		ok(load("res://scripts/ui/game_flow.gd").continue_game(self), "run %d: Continue finds the save, kept at \"%s\"" % [run, SaveGame.intro_stage(SaveGame.extra)])
	var t0 := Time.get_ticks_msec()            # loading takes real seconds, whatever --fixed-fps says
	while Time.get_ticks_msec() - t0 < 200000:
		await process_frame
		var k := InputEventKey.new()       # the loading picture may wait for a key
		k.physical_keycode = KEY_ENTER
		k.pressed = true
		root.push_input(k)
		if current_scene != null and current_scene.has_node("IntroDirector") and root.get_node("Loading")._curtain == null:
			break
	ok(current_scene.scene_file_path == "res://scenes/main.tscn", "no prologue again")
	main = current_scene
	d = main.get_node("IntroDirector")
	hosts = main.get_node("OutpostHosts")
	p = main.get_node("Player")
	match run:
		1:
			await _until(func() -> bool: return d.trail != null and d.trail.is_built, 60.0)
			await _wait(2.0)
			ok(p.global_position.distance_to(d.trail.start_point) < 2.0, "a new evening begins at the foot")
			await _stand_on(4)
			ok(SaveGame.intro_stage(SaveGame.extra) == "climb", "leg 4 is kept")
		0, 2:
			await _until(func() -> bool: return d.trail != null and d.trail.is_built, 60.0)
			await _wait(2.0)
			var at: Vector2 = d.trail.locate(p.global_position)
			ok(int(at.x) == 4 and p.is_on_floor(), "goes on from leg 4 (leg %d, %.1f m along)" % [at.x, at.y])
			if run == 0:
				print("run 0: %d failure(s)" % fails)
				OS.kill(OS.get_process_id())
				return
			p.global_position = d.trail.top_point + Vector3(0, 0.3, 0)
			ok(await _until(func() -> bool: return d._stage == "greet", 5.0), "reached the top")
		3:
			await _wait(1.0)
			ok(d._stage == "greet" and p.global_position.y > -1.0, "goes on at the top, with the greeting")
			ok(await _follow(func() -> bool: return "TourShrine" in d._stops, 300.0), "toured as far as the shrine (%s)" % [d._stops])
		4:
			var gap := p.global_position.distance_to(hosts.guide.global_position)
			ok("TourShrine" in d._stops and d._stage == "tour" and gap < 9.0, "goes on at the shrine, Odric %.1f m away" % gap)
			var n: int = d._stops.size()
			ok(await _follow(func() -> bool: return d._stage == "inn", 300.0), "and to the inn (%d of %d stops were left)" % [d._stops.size() - n, d._stops.size()])
		5:
			await _wait(1.0)
			ok(d._stage == "inn", "goes on with the walk to the inn, Odric %.1f m away" % p.global_position.distance_to(hosts.guide.global_position))
			ok(await _follow(func() -> bool: return d._stage == "bed", 300.0), "talked to the innkeeper")
			print("      you ", p.global_position, "  Odric ", hosts.guide.global_position, "  waypoint ", hosts._waypoint_target)
		7:
			await _wait(1.0)
			ok(d._stage == "bed" and p.is_on_floor(), "goes on in the inn, on the floor, %.1f m from the innkeeper" % p.global_position.distance_to(hosts.innkeeper.global_position))
			for m in ["InnStairsFoot", "InnUpstairs", "FirstNightRoomDoor", "FirstNightBed"]:
				p.global_position = hosts.spot(m) + Vector3(0, 0.3, 0)
				await _wait(0.4)
			ok(await _until(func() -> bool: return SaveGame.intro_done, 30.0), "slept: the first evening is over")
			ok(not SaveGame.extra.has("intro"), "and nothing of it is left in the save")
	print("run %d: %d failure(s)" % [run, fails])
	OS.kill(OS.get_process_id())          # as abrupt as it gets: only what was kept counts


func _stand_on(leg: int) -> void:
	for spot: Dictionary in d.trail.safe_spots:
		if spot.u >= leg * d.trail.leg_length:
			p.global_position = spot.pos
			p.velocity = Vector3.ZERO
			break
	await _wait(1.0)


## Walks after the waypoint and clicks through the talk, as in intro_test.gd.
func _follow(done: Callable, most: float) -> bool:
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	var dlg: Node = hosts.dialogue
	var inside := [false]          # (a lambda keeps its own copy of anything simpler)
	return await _until(func() -> bool:
		var wt: Variant = hosts._waypoint_target
		var goal: Vector3 = wt if wt is Vector3 else wt.global_position if is_instance_valid(wt) else hosts.guide.global_position
		if is_same(wt, hosts.innkeeper) and not inside[0]:
			goal = hosts.spot("InnDoor")
			inside[0] = Vector2(goal.x - p.global_position.x, goal.z - p.global_position.z).length() < 0.8
		var to := (goal - p.global_position) * Vector3(1, 0, 1)
		if to.length() > (0.6 if is_same(wt, hosts.innkeeper) and not inside[0] else 3.0):
			if to.length() > 9.0:
				p.global_position = goal - to.normalized() * 2.5 + Vector3(0, 0.5, 0)
			p.move_intent = to.normalized()
		else:
			p.move_intent = Vector3.ZERO
		if dlg.is_open:
			if dlg._waiting_choice:
				dlg._picked.emit(0)
			else:
				dlg._finish_typing()
				dlg._advanced.emit()
		return done.call(), most)
