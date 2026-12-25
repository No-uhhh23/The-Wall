extends SceneTree
## The first trip beyond the Wall by somebody who only follows the quest and the compass, at a walk (headless): out of a
## gate, to whatever the compass calls a lost pack, fighting what comes, and home again when the quest says so. Does the
## small creature meet them, how long does it take, and does the pack stop them without holding them?
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/first_trip_test.gd [-- --gates=glasswind_steppe,... --trips=2]

var fails := 0
var J: Node


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var gates := PackedStringArray()
	var trips := 2
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--gates="):
			gates = a.substr(8).split(",")
		elif a.begins_with("--trips="):
			trips = int(a.substr(8))
	if gates.is_empty():
		gates = PackedStringArray(["glasswind_steppe"])
	J = root.get_node("Journey")
	SaveGame.new_game("apothecary", "female")      # every class has the same first weapon; the armour in the bag is not on
	J.reset_for_new_game()
	J.finish_intro()
	J.sleep_night()
	BeyondTravel.pending_spawn = StringName(gates[0])
	change_scene_to_file("res://scenes/beyond/beyond.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 400000:
		await process_frame
		if current_scene and "ready_to_play" in current_scene and current_scene.ready_to_play:
			break
	print("beyond after %.0f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	(current_scene.player.get_node("PlayerController") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--settle="):
			for i in 60 * int(a.substr(9)):
				await process_frame
	current_scene.find_children("*", "BeyondSatchels", true, false).map(func(n: Node) -> void: n.free())
	for gate in gates:
		for k in trips:
			await _trip(gate, k)
	print("first trip: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _step() -> String:
	return J.current_step(J.QUEST).get("id", "done")


func _trip(gate: String, k: int) -> void:
	var scene := current_scene
	var p: Adventurer = scene.player
	J.quests.clear()
	J.flags.erase("packs")
	PlayerData.bag.clear()
	J.start_quest(J.QUEST)
	J.complete_step(J.QUEST, "rest")
	J.notify(&"entered_beyond")
	var from: Vector3 = scene.gen.arrivals[StringName(gate)][0]
	scene.spawn_name = StringName(gate)
	p.global_position = from + Vector3(0, 1.0, 0)
	p.velocity = Vector3.ZERO
	var h := Combat.health_of(p)
	h.health = h.max_health
	if StringName(gate) != GateLocks.FIRST_GATE:      # nobody new comes out here: a stronger traveller
		h.max_health = 5000.0
		h.health = 5000.0
	var low := 1.0
	await scene.terrain.refresh_now(from)
	var packs: Node3D = load("res://scripts/intro/beyond_satchels.gd").new()
	scene.ready_to_play = true
	scene.add_child(packs)
	for i in 180:
		await physics_frame
	scene.ready_to_play = false      # the gate behind them is not the end of the test
	var cb := Combat.combatant_of(p)
	var way: PackedVector2Array = packs._way_out(scene.trails, scene.gen, Vector2(from.x, from.z))
	var walked := 0.0
	var ticks := 0
	var met := false
	var fought := 0
	var stuck := 0
	var closest := INF
	var home := false
	var side := 0.0
	OS.low_processor_usage_mode_sleep_usec = 0
	var worst := 0.0
	var when := ""
	while ticks < 60 * 300:
		var t0 := Time.get_ticks_usec()
		await physics_frame
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		if ms > worst:
			worst = ms
			when = "%.1f s" % (ticks / 60.0)
		ticks += 1
		var foe: Mob = null
		for m in get_nodes_in_group("mobs"):
			if not Combat.is_dead(m) and m.global_position.distance_to(p.global_position) < (7.0 if m.get_parent() == packs else 5.0) and (m.get_parent() == packs or m.target == p):
				foe = m
				if m.get_parent() == packs and m.target == p:
					met = true
		var goal := from
		var marks := get_nodes_in_group("compass_markers").filter(func(n: Node) -> bool: return n.get_meta("compass_label", "") == "Lost pack")
		if foe:
			goal = foe.global_position
			fought += 1
		elif not marks.is_empty():
			goal = marks[0].global_position
		elif _step() == "return":
			if Vector2(from.x - p.global_position.x, from.z - p.global_position.z).length() < 4.0:
				home = true
				break
		else:
			break
		var to := (goal - p.global_position) * Vector3(1, 0, 1)
		# along the trail while it is far, as people walk; straight at it when near
		if not foe and to.length() > 12.0:
			var best := 0
			for i in way.size():
				if way[i].distance_squared_to(Vector2(goal.x, goal.z)) < way[best].distance_squared_to(Vector2(goal.x, goal.z)):
					best = i
			var here := 0
			for i in way.size():
				if way[i].distance_squared_to(Vector2(p.global_position.x, p.global_position.z)) < way[here].distance_squared_to(Vector2(p.global_position.x, p.global_position.z)):
					here = i
			if here != best:
				var next := way[clampi(here + 3 * signi(best - here), mini(here, best), maxi(here, best))]
				to = Vector3(next.x - p.global_position.x, 0, next.y - p.global_position.z)
		var dir := to.normalized()
		if side > 0.0:
			dir = dir.rotated(Vector3.UP, 1.2)
			side -= 1.0
		p.move_intent = Vector3.ZERO if foe and to.length() < 1.7 else dir
		if foe:
			p.look_at(p.global_position + to.normalized())
			if ticks % 45 == 0:
				cb.want_light = true
		if "--trace" in OS.get_cmdline_user_args() and ticks % 120 == 0:
			print("  %d s at %s, wants %s (%d m), marks %d, step %s, foe %s, hits %s, company %s" % [ticks / 60, p.global_position.round(), goal.round(), goal.distance_to(p.global_position), marks.size(), _step(), foe, p.get_slide_collision(0).get_collider() if p.get_slide_collision_count() > 0 else null, packs.get_children().filter(func(n: Node) -> bool: return n is Mob).map(func(m: Mob) -> String: return "%s %s %d m" % [Mob.STATE_NAMES[m.state], m.target, m.global_position.distance_to(p.global_position)])])
		low = minf(low, h.health / h.max_health)
		walked += (p.velocity * Vector3(1, 0, 1)).length() / 60.0
		if p.move_intent != Vector3.ZERO and p.get_real_velocity().length() < 0.4:
			stuck += 1
			if stuck % 45 == 0:
				side = 40.0
		for it: Dictionary in packs._satchels:
			closest = minf(closest, it.node.global_position.distance_to(p.global_position))
	p.move_intent = Vector3.ZERO
	# Walk into the first bonus pack's spot, where a taken one still stands, from eight sides.
	var held := 0
	var through := INF
	for body: Node3D in packs.find_children("Solid", "StaticBody3D", true, false).slice(0, 1):
		for q in 8:
			var at := Vector3(cos(TAU * q / 8.0), 0, sin(TAU * q / 8.0))
			var c: Vector3 = body.global_position
			p.global_position = c + at * 2.2 + Vector3(0, 0.6, 0)
			p.velocity = Vector3.ZERO
			for i in 15:
				await physics_frame
			for i in 70:
				p.move_intent = -at
				await physics_frame
				through = minf(through, ((p.global_position - c) * Vector3(1, 0, 1)).length())
			var b := p.global_position
			for i in 40:
				p.move_intent = at
				await physics_frame
			held += int(p.global_position.distance_to(b) < 1.5)
		p.move_intent = Vector3.ZERO
	ok(met and home and low > 0.0 and ticks / 60.0 < 240.0, "%s trip %d: %s the creature, %s, %.0f s (%.0f of them fighting), %.0f m walked, stopped for %.1f s, health never under %.0f %% with a %s and no rolls; longest frame %.0f ms at %s" % [gate, k + 1, "met" if met else "MISSED", "home" if home else "NOT home (%s)" % _step(), ticks / 60.0, fought / 60.0, walked, stuck / 60.0, low * 100.0, cb.weapon.kind, worst, when])
	ok(held == 0, "%s trip %d: from eight sides at a pack, never nearer than %.2f m to its middle, held fast %d times" % [gate, k + 1, through, held])
	packs.free()
