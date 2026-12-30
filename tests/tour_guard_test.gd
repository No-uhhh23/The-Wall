extends "res://tests/playtest.gd"
## Odric's tour can't stand still for ever (IntroDirector._keep_going). A new game up to his greeting, then
## the way from the Ring to the next stop four times over: he is halted from outside, his mind stops, you are
## under the street while he waits for you. Without the guard the first leaves the tour stuck for good.
##   godot --headless --fixed-fps 60 --path . --script res://tests/tour_guard_test.gd        (about 3 min)

func _tour() -> bool:
	var director: Node = current_scene.get_node("IntroDirector")
	var hosts: Node = current_scene.get_node("OutpostHosts")
	var talk: DialogueBox = hosts.dialogue
	var g: Node = hosts.brain_of(hosts.guide)
	var bad := 0
	drive(true)
	while director._stage != "tour":      # his greeting
		_click(talk)
		await wait(0.05)
	var ways: Array = ["halted", "asleep", "you under the street", "you stand off"]
	for a in OS.get_cmdline_user_args():      # -- --way=2
		if a.begins_with("--way="):
			ways = [ways[a.trim_prefix("--way=").to_int()]]
	for way: String in ways:
		var before: int = director._guide_carried
		director._stops.assign(["TourMarket", "TourShrine", "TourDuelRing", "TourWallGate"])
		g.stop()
		g.arrived.emit()                    # what went before is over
		for i in 40:
			_click(talk)
			await wait(0.05)
		hosts.guide.global_position = Vector3(20, 6.8, -86)
		put(Vector3(17, 6.8, -86))
		director._stops.assign(["TourMarket", "TourShrine", "TourDuelRing", "TourWallGate"])
		var done := [false]
		var go := func() -> void:
			await director._tour()
			done[0] = true
		go.call()
		var t := 0.0
		var hurt := false
		while t < 90.0 and not done[0]:
			if way == "you stand off" and t < 60.0:      # nothing is wrong: he waits, however long
				hurt = true
				if t > 2.0:
					put(hosts.guide.global_position + Vector3(-1, 0, 0) * (7.5 if t < 30.0 else 25.0) + Vector3(0, 0.5, 0))
					player().move_intent = Vector3.ZERO
					_click(talk)
					await wait(0.05)
					t += 0.05
					if done[0]:
						t = -1.0
					continue
			if t > 2.0 and not hurt and way in ["halted", "asleep"]:
				hurt = true
				g.set_physics_process(way != "asleep")
				if way == "halted":
					g.stop()
				hosts.guide.move_intent = Vector3.ZERO
			var under: bool = way == "you under the street" and t > 2.0 and director._guide_carried == before
			var to: Vector3 = hosts.guide.global_position - player().global_position
			to.y = 0.0
			player().move_intent = to.normalized() if to.length() > 3.0 else Vector3.ZERO
			if under:
				hurt = true
				player().global_position = hosts.guide.global_position + Vector3(0.5, -7.0, 0)
				player().velocity = Vector3.ZERO
			elif to.length() > 9.0:
				put(hosts.guide.global_position - to.normalized() * 2.5 + Vector3(0, 0.5, 0))
			_click(talk)
			await wait(0.05)
			t += 0.05
		g.set_physics_process(true)
		var fine: bool = done[0] and hurt and director._guide_carried == before + (0 if way == "you stand off" else 1) and t >= 0.0
		print("%s  %s: the tour goes on (%.0f s, helped %d times)" % ["ok  " if fine else "FAIL", way, t, director._guide_carried - before])
		bad += 0 if fine else 1
	print("RESULT tour guard: %d failures" % bad)
	OS.kill(OS.get_process_id())
	return false


func _click(talk: DialogueBox) -> void:
	if not talk.is_open:
		return
	if talk._waiting_choice:
		talk._picked.emit(0)
	else:
		talk._finish_typing()
		talk._advanced.emit()
