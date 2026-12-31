extends SceneTree
## The land beside the town: one can walk the whole Long Walk both ways, stands on solid ground beside every place,
## cannot get over the brink's wall, and everything there can be done: the ship raised and flown, wagons, graves.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/reach_test.gd        about 1.5 min

var fails := 0
var hosts: Node      # OutpostHosts (not named: its autoloads are not up when this script is read)
var said: Array = []


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	fails += int(not cond)


## Clicks through whatever is said; picks the first answer, or `pick`.
var pick := 0
func _click() -> void:
	while true:
		await process_frame
		if hosts and hosts.dialogue.is_open:
			var line: String = hosts.dialogue._text.text
			if said.is_empty() or said[-1] != line:
				said.append(line)
			if hosts.dialogue._waiting_choice:
				hosts.dialogue._picked.emit(pick)
			else:
				hosts.dialogue._advanced.emit()


func _run() -> void:
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	var outpost: Node
	while Time.get_ticks_msec() - t0 < 200000:
		await process_frame
		outpost = current_scene.find_child("Outpost", true, false) if current_scene else null
		hosts = current_scene.get_node_or_null("OutpostHosts") if current_scene else null
		if outpost and outpost.is_built and hosts and is_instance_valid(hosts.player):
			break
	hosts.intro_active = false
	print("up after %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	_click()
	var reach: Reach = outpost.reach
	var works: Node = reach.get_node("Works")
	var player: Adventurer = hosts.player
	for i in 30:
		await physics_frame
	var space := player.get_world_3d().direct_space_state
	# the ground, all along both sides
	for side: float in [-1.0, 1.0]:
		var holes := 0
		var seen := 0
		for x: float in range(300, 2110, 130):
			player.global_position = Vector3(side * x, ReachShape.ground(side * x, ReachShape.road(side * x)) + 0.2, ReachShape.road(side * x))
			player.velocity = Vector3.ZERO
			await process_frame
			await process_frame
			await reach.near.whole(Vector2(side * x, ReachShape.road(side * x)))
			await physics_frame
			await physics_frame
			for dx in range(-60, 61, 12):
				var ax := side * (x + dx)
				for z: float in [ReachShape.road(ax), ReachShape.edge(ax) - 4.0, ReachShape.WALL_Z + 9.0]:
					var y := ReachShape.ground(ax, z)
					seen += 1
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(ax, y + 30.0, z), Vector3(ax, y - 3.0, z), 1))
					if hit.is_empty() or hit.position.y < y - 0.35:
						holes += 1
						if holes < 4:
							print("   hole at ", Vector2(ax, z).round(), " ", hit.get("position"))
				if x + dx < 2150.0:      # nobody walks over the brink
					var e := ReachShape.edge(ax)
					var y := ReachShape.ground(ax, e - 5.0) + 1.0
					var over := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(ax, y, e - 5.0), Vector3(ax, y, e + 1.0), 1 | Adventurer.KEEP_BACK))
					if over.is_empty():
						holes += 1
						print("   a way over the brink at ", roundi(ax))
		ok(holes == 0, "%s: solid ground and a kept brink at %d spots" % ["west" if side < 0.0 else "east", seen])
	# every place by name, and what it says on being asked
	for n: String in ReachPlaces.SPOTS:
		if not n.begins_with("wagon"):
			ok(reach.places.has(n), "%s stands" % n)
	ok(is_instance_valid(works._keeper) and is_instance_valid(works._wright), "the gravekeeper and the shipwright are there")
	# people at their work: every one stands on the ground or on a floor, none in a wall of the Long Walk
	var folk: ReachFolk = works.get_node("ReachFolk")
	var eye := Node3D.new()
	works.add_child(eye)
	var you := folk.player
	WorldTime.set_time(2, 11.0)
	for n: String in ["shipyard", "rows_a"]:
		var c := ReachPlaces.at(n)
		eye.global_position = Vector3(c.x, ReachShape.ground(c.x, c.y) + 1.7, c.y)
		folk.player = eye
		for i in 1500:
			folk.settle()
			await process_frame
			if folk.missing() == 0 and not folk.making:
				break
		var there := folk.folk.filter(func(a: Variant) -> bool: return a != null and a.global_position.distance_to(eye.global_position) < ReachFolk.GONE)
		ok(folk.missing() == 0 and there.size() >= 3, "%s: %d people at work or on their way" % [n, there.size()])
	eye.global_position = Vector3(0, 0, 0)
	for i in 5:
		folk.settle()
		await process_frame
	ok(folk.folk.all(func(a: Variant) -> bool: return a == null), "they are gone when nobody is near")
	folk.player = you
	eye.queue_free()
	for i in 40:
		await physics_frame
	for a: Adventurer in [works._keeper, works._wright]:
		var g := ReachShape.ground(a.global_position.x, a.global_position.z)
		ok(absf(a.global_position.y - g) < 0.6, "%s stands on the ground (%.2f over it)" % [a.name, a.global_position.y - g])
	await works._talk_keeper()
	# the ship: gold, monster parts, then the rest
	PlayerData.gold = 200
	pick = 0
	await works._talk_wright()
	ok(PlayerData.gold == 0 and int(works.kept().paid) == 200, "200 gold given (%d kept toward her)" % int(works.kept().paid))
	PlayerData.bag.clear()
	PlayerData.add_item(&"bear_claw", 4)
	pick = 1
	await works._talk_wright()
	ok(int(works.kept().ship) == 1 and PlayerData.count_of(&"bear_claw") == 2, "two claws are worth the last 100: her hull is planked (stage %d, %d claws left)" % [int(works.kept().ship), PlayerData.count_of(&"bear_claw")])
	pick = 0
	PlayerData.gold = 20000
	for i in 3:
		await works._talk_wright()
	ok(int(works.kept().ship) == 4 and PlayerData.gold == 20000 - 6600, "she is finished (%d gold left)" % PlayerData.gold)
	ok(Chronicle.has_deed("heron"), "and it is a deed")
	SaveGame.save()
	ok((SaveGame.extra.reach as Dictionary).ship == 4, "kept in the save")
	# on deck
	var deck: Vector3 = works._ship.global_transform * works.DECK
	player.global_position = deck + Vector3(0, 0.6, 0)
	for i in 40:
		await physics_frame
	ok(player.global_position.distance_to(deck) < 0.6, "one stands on her deck (%.2f m off)" % player.global_position.distance_to(deck))
	Engine.time_scale = 8.0
	var lowest := INF
	var gone := [false]
	(func() -> void:
		await works._fly(false)
		gone[0] = true).call()
	var top := 0.0
	while not gone[0]:
		await physics_frame
		if works._flying:
			top = maxf(top, player.global_position.y)
			if player.global_position.y > 12.0:
				lowest = minf(lowest, player.global_position.y)
	Engine.time_scale = 1.0
	for i in 30:
		await physics_frame
	var c := ReachPlaces.at("cairns")
	ok(Vector2(player.global_position.x, player.global_position.z).distance_to(c) < 12.0 and absf(player.global_position.y - ReachShape.ground(player.global_position.x, player.global_position.z)) < 0.6 and top > 30.0,
		"flown to the cairns, set down on the ground (up to %.0f m)" % top)
	Engine.time_scale = 8.0
	await works._fly(true)
	ok(not works._away and Vector2(player.global_position.x, player.global_position.z).distance_to(ReachPlaces.at("shipyard")) < 40.0, "and home again")
	await works._ride("wagon_e1")
	ok(player.global_position.distance_to(Vector3(ReachPlaces.at("wagon_e0").x, player.global_position.y, ReachPlaces.at("wagon_e0").y)) < 14.0, "the wagon goes to the edge of town")
	await works._ride("wagon_w0")
	await works._row()
	await works._stone()
	await works._bell()
	for k in 5:
		await works._crown(k)
	ok(Chronicle.has_deed("five_crowns"), "all five crowns read")
	Engine.time_scale = 1.0
	for t: String in said:
		print("   | ", t)
	print("reach_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())
