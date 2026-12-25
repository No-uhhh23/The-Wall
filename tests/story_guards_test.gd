extends SceneTree
## The creatures of the first story chapters (camp, Beacon, castle): none may come into being in the picture within 50 m,
## or anywhere within 15; the next ones arrive soon after the last has fallen; leaving, dying and loading keep the count.
##   godot --headless --fixed-fps 60 --path . --script res://tests/story_guards_test.gd -- --no-mobs [--runs=7]
## Works on older versions too (they fail).

var J: Node
var MQ: Script
var beyond: Node3D
var story: Node3D
var player: Node3D
var cam: Camera3D
var fails := 0
var born: Array = []        # [site, metres from the player, in the picture]
var site := ""
var fallen: Array = []
var frames: Array = []       # how long each took, ms
var clock := 0


func ok(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _born(n: Node) -> void:
	if not (story and n.get_parent() == story and n is CharacterBody3D):
		return
	n.died.connect(func(_m: Node) -> void: fallen.append("%s %.0f m away" % [n.mob_id, n.global_position.distance_to(player.global_position)]))
	await process_frame
	if not is_instance_valid(n):
		return
	var g: Vector3 = n.global_position
	born.append([site, g.distance_to(player.global_position), g.distance_to(player.global_position) < 50.0 and _seen(g), n, Engine.get_process_frames()])


func _seen(g: Vector3) -> bool:
	for up in [0.3, 1.5]:
		var p := g + Vector3(0, up, 0)
		if cam.is_position_in_frustum(p):
			var q := PhysicsRayQueryParameters3D.create(cam.global_position, p)
			q.exclude = [player.get_rid()]
			var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
			if hit.is_empty() or not hit.collider or hit.collider.is_in_group("mobs"):
				return true
	return false


## The player walks (or stands) with the camera behind, looking at `to`.
func _put(p: Vector3, to: Vector3) -> void:
	p.y = maxf(beyond.gen.height_at(p.x, p.z) + 0.1, p.y if site == "castle" else -1000.0)
	player.global_position = p
	player.velocity = Vector3.ZERO
	var way := (to - p) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.5 else Vector3.FORWARD
	cam.global_position = p - way * 4.0 + Vector3(0, 2.4, 0)
	cam.look_at(p + way * 6.0 + Vector3(0, 1.2, 0))


func _guards() -> Array:
	return story._guards.filter(func(m) -> bool: return is_instance_valid(m) and not m.is_dead())


func _again(quest: StringName, step: String) -> void:
	for m in story._guards:
		if is_instance_valid(m):
			m.free()
	story._guards.clear()
	story._guard_site = ""
	for q in J.quests.keys():
		if MQ.is_story(q):
			J.quests.erase(q)
	J.start_quest(quest)
	for st in J.quests[String(quest)]["steps"]:
		if st["id"] == step:
			break
		st["done"] = true


func _run() -> void:
	J = root.get_node("Journey")
	MQ = load("res://scripts/story/main_quest.gd")
	var runs := 7
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.substr(7))
	load("res://scripts/ui/save_game.gd").new_game("metal", "male")
	J.reset_for_new_game()
	J.finish_intro()
	J.quests.clear()
	load("res://scripts/beyond/beyond_travel.gd").pending_spawn = MQ.CAMP_SPAWN
	beyond = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(beyond)
	current_scene = beyond
	while not beyond.ready_to_play:
		await process_frame
	player = beyond.player
	player.set_physics_process(false)
	var life: Node = load("res://scripts/combat/combat.gd").health_of(player)
	life.max_health = 9999.0
	cam = Camera3D.new()
	cam.fov = 70
	beyond.add_child(cam)
	cam.make_current()
	while not story:
		await process_frame
		for n in beyond.get_children():
			if n.get_script() and n.get_script().resource_path.ends_with("story_beyond.gd"):
				story = n
	while story._sites.size() < 3:
		await process_frame
	node_added.connect(_born)
	for plan in [["camp", &"mq1_dimming_shard", "find_camp", "clear_camp", 4], ["beacon", &"mq2_wall_remembers", "defend_beacon", "defend_beacon", 5],
			["castle", &"mq3_wardens_oath", "reach_castle", "clear_castle", 6]]:
		site = plan[0]
		var at: Vector3 = story.site_position(site)
		var waits: Array = []
		var first := 0
		for run in runs:
			born.clear()
			fallen.clear()
			_again(plan[1], plan[2])
			var a := run * TAU / runs
			var from := at + Vector3(cos(a), 0, sin(a)) * (100.0 if site != "beacon" else 20.0)
			if site == "beacon":
				from = at + Vector3(cos(a), 0, sin(a)) * 45.0
			var killed := 0
			var t := 0.0
			var last := -1.0
			var stand := at + Vector3(cos(a), 0, sin(a)) * (3.0 if site != "beacon" else 45.0)
			while killed < plan[4] and t < 90.0:
				var k := clampf(t / 16.0, 0.0, 1.0)      # walks in at 6 m/s
				_put(from.lerp(stand, k), at if k < 1.0 else at + Vector3(cos(a + 2.0), 0, sin(a + 2.0)) * 30.0)
				await process_frame
				life.health = 9999.0
				var now := Time.get_ticks_usec()
				if t > 1.0:
					frames.append((now - clock) / 1000.0)
				clock = now
				t += 1.0 / 60.0
				var there := _guards()
				if site == "camp" and killed == 0 and int(t * 60.0) == 400:
					ok(there.any(func(m) -> bool: return m.picks_over and m.rig.graze > 0.5), "camp run %d: one is over the bedrolls" % run)
				if there.is_empty():
					continue
				if k == 1.0:
					if last >= 0.0 and there.any(func(m) -> bool: return m.state == 4 or m.global_position.distance_to(player.global_position) < 6.0):
						waits.append(t - last)
						last = -1.0
					if last >= 0.0 and int(t * 60.0) % 300 == 0:
						for m in there:
							print("   on its way: %s %.0f m, state %d, %s" % [m.mob_id, m.global_position.distance_to(player.global_position), m.state, m.global_position - at])
					if last < 0.0:
						for m in there:
							m.take_damage(99999.0, player)
							killed += 1
						last = t
			var c: Dictionary = MQ.current()
			if killed != plan[4] or (not c.is_empty() and String(c["key"]).ends_with(plan[3])):
				ok(false, "%s run %d: %d killed, now at %s, fallen: %s" % [site, run, killed, c.get("key", ""), fallen])
			for b in born:
				if b[2] or b[1] < 15.0:
					first += 1
					print("   %s run %d: born %.0f m away, %s" % [site, run, b[1], "in the picture" if b[2] else "out of it"])
		waits.sort()
		ok(first == 0, "%s: %d runs, %d born in sight or under 15 m" % [site, runs, first])
		ok(waits.is_empty() or waits[-1] < 10.0, "%s: the next ones arrive after %s s" % [site, waits.map(func(w: float) -> String: return "%.1f" % w)])
	await _halfway()
	frames.sort()
	print("story guards: %d failure(s); the longest frames took %s ms, the middle one %.1f" % [fails,
			frames.slice(-6).map(func(f: float) -> int: return roundi(f)), frames[frames.size() / 2]])
	OS.kill(OS.get_process_id())


## One down, then away, then a load (the story node made afresh, as each arrival beyond makes it): never more than owed.
func _halfway() -> void:
	site = "camp"
	var at: Vector3 = story.site_position(site)
	_again(&"mq1_dimming_shard", "find_camp")
	var fell := [0]
	var most := 0
	for part in 4:
		if part == 2:
			for m in story._guards:
				if is_instance_valid(m):
					m.queue_free()
			var old := story
			story = old.get_script().new()
			old.queue_free()
			beyond.add_child(story)
		var off: Vector3 = [Vector3(100, 0, 0), Vector3(300, 0, 0), Vector3(100, 0, 0), Vector3(3, 0, 0)][part]
		for i in 60 * 30:
			_put(at + off * (1.0 if part != 0 or i < 300 else 0.03), at)
			await process_frame
			var there := _guards()
			most = maxi(most, there.size() + fell[0])
			if part == 0 and i > 900 and there.size() > 0 and fell[0] == 0:
				there[0].take_damage(99999.0, player)
				fell[0] += 1
			elif part == 3 and i > 200 and there.size() > 0:
				there[0].take_damage(99999.0, player)
				fell[0] += 1
	ok(fell[0] == 4 and most == 4 and String(MQ.current()["key"]).ends_with("search_camp"), "camp: away and loaded halfway, %d fell, never more than %d, now at %s" % [fell[0], most, MQ.current()["key"]])
