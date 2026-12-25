extends SceneTree
## Travellers beyond the Wall and the fights that are the player's own (NpcBrain.keep_off,
## Mob.fell_to_others). They walk round a story site while its fight is owed, and what they
## kill there doesn't count unless you or yours had hurt it.
##   godot --headless --fixed-fps 60 --path . --script res://tests/travellers_test.gd -- --no-mobs --minutes=10

const CAMP := "camp"
var fails := 0
var J: Node
var MQ
var story: Node
var player: Node3D


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		fails += 1


func _count() -> int:
	for st in J.quests["mq1_dimming_shard"]["steps"]:
		if st["id"] == "clear_camp":
			return int(st.get("count", 0))
	return -1


func _at_camp() -> void:
	for m in story._guards:
		if is_instance_valid(m):
			m.free()
	story._guards.clear()
	story._guard_site = ""
	J.quests.erase("mq1_dimming_shard")
	J.start_quest(&"mq1_dimming_shard")
	for st in J.quests["mq1_dimming_shard"]["steps"]:
		if st["id"] == "clear_camp":
			break
		st["done"] = true


func _guard() -> Mob:
	for i in 60 * 40:
		var there: Array = story._guards.filter(func(m) -> bool: return is_instance_valid(m) and not m.is_dead())
		if not there.is_empty():
			return there[0]
		await process_frame
	return null


func _run() -> void:
	var minutes := 10.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--minutes="):
			minutes = float(a.get_slice("=", 1))
	J = root.get_node("Journey")
	MQ = load("res://scripts/story/main_quest.gd")
	SaveGame.slot = 0
	SaveGame.new_game("metal", "male")
	J.reset_for_new_game()
	J.finish_intro()
	BeyondTravel.pending_spawn = MQ.CAMP_SPAWN
	var beyond: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(beyond)
	current_scene = beyond
	while not beyond.ready_to_play:
		await process_frame
	player = beyond.player
	for i in 60:
		await process_frame
	story = beyond.find_children("*", "StoryBeyond", true, false)[0]
	var life := Combat.health_of(player)
	life.invulnerable = true
	var spawner: Node = beyond.find_children("*", "RivalSpawner", true, false)[0]
	spawner.set_physics_process(false)
	_at_camp()
	var at: Vector3 = story.site_position(CAMP)
	var by := at + Vector3(68, 0, 0)
	by.y = beyond.gen.height_at(by.x, by.z) + 0.2
	player.global_position = by

	# What counts. A stand-in for the traveller: only who struck matters here.
	var stranger := Node3D.new()
	stranger.set_meta("stranger", true)
	beyond.add_child(stranger)
	var friend := Node3D.new()
	beyond.add_child(friend)
	stranger.global_position = at
	friend.global_position = at
	for c: Array in [["a traveller's kill doesn't count", [stranger], 0], ["your own counts", [player], 1], ["wounded by a companion, finished by a traveller: counts", [friend, stranger], 1],
			["wounded by a traveller, finished by you: counts", [stranger, player], 1], ["wounded by you, then a fall: counts", [player, null], 1], ["a fall alone counts", [null], 1]]:
		_at_camp()
		var m := await _guard()
		if m == null:
			ok(false, "%s: nobody came" % c[0])
			continue
		for i in c[1].size():
			m.take_damage(m.health * 0.5 if i < c[1].size() - 1 else 1e6, c[1][i])
		await process_frame
		ok(_count() == c[2], "%s (%d)" % [c[0], _count()])
		if c[2] == 0:
			for g in story._guards:
				if is_instance_valid(g) and g != m:
					g.take_damage(1e6, stranger)
			await process_frame
			var next := await _guard()
			ok(next != null and _count() == 0, "and others come in their place")

	# Roaming about the camp, wherever they like.
	_at_camp()
	var near := INF
	var walked := {}
	var last := {}
	var fights := 0
	var asked := 0
	var in_there := 0
	for i in int(minutes * 3600.0):
		await process_frame
		life.health = life.max_health
		player.global_position = by
		player.velocity = Vector3.ZERO
		for m in story._guards:      # not what is looked at here
			if is_instance_valid(m):
				m.target = null
		if i % 300 == 0 and spawner.rivals.filter(func(r) -> bool: return is_instance_valid(r)).size() < 3:
			asked += 1
			spawner.spawn_one()
		for r in spawner.rivals:
			if not is_instance_valid(r) or Combat.is_dead(r):
				continue
			var cb: Node = r.get_node_or_null("NpcCombatBrain")
			if cb and cb.mode != 0:
				fights += 1
				cb._calm()
			var id: int = r.get_instance_id()
			var d := Vector2(r.global_position.x - at.x, r.global_position.z - at.z).length()
			near = minf(near, d)
			in_there += int(d < 50.0)
			walked[id] = float(walked.get(id, 0.0)) + (r.global_position.distance_to(last[id]) if last.has(id) else 0.0)
			last[id] = r.global_position
		if i % 3600 == 3599:      # new ones each minute, from other places
			for r in spawner.rivals:
				if is_instance_valid(r):
					r.queue_free()
			spawner.rivals.clear()
	var ways := walked.values()
	ways.sort()
	print("  %d travellers, walked %.0f m in the middle case, asked for %d times" % [ways.size(), ways[ways.size() / 2] if not ways.is_empty() else 0.0, asked])
	ok(ways.size() >= int(minutes * 2.0), "travellers still come")
	ok(in_there == 0, "none enters the camp, the nearest came to %.1f m" % near)
	print("failures: %d" % fails)
	OS.kill(OS.get_process_id())
