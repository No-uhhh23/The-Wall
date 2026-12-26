extends SceneTree
## The third chapter for all six heroes: who guards your own crown's castle until you have its Sigil and after, what the
## quest page and Odric say about the way there, and whether a stand-in with your body and starting gear wins against
## three of the garrison, one by one, as often as an Argent does at Frostfang (--runs=N fights each, 0 to leave them out).
##   godot --headless --fixed-fps 60 --path . --script res://tests/castle_level_test.gd [-- --runs=20]

const HEROES := ["metal", "water", "dragon", "shadow", "life", "apothecary"]

var fails := 0
var MQ: Script
var world: Node3D


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func hero(cls: String, level: int) -> void:
	SaveGame.new_game(cls, "female" if cls == "apothecary" else "male", "T")
	var j := root.get_node("Journey")
	j.reset_for_new_game()
	j.finish_intro()
	j.quests.clear()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	PlayerData.level = level
	GateLocks.mark(&"glasswind_steppe", "open")
	j.start_quest(&"mq3_wardens_oath")


func _run() -> void:
	await process_frame
	OS.low_processor_usage_mode_sleep_usec = 0
	MQ = load("res://scripts/story/main_quest.gd")
	var L = load("res://scripts/story/story_lines.gd")
	var j := root.get_node("Journey")
	var before := {}
	for cls: String in HEROES:
		for level: int in [4, 5]:
			hero(cls, level)
			var name: String = MQ.fmt("{castle}")
			var xz: Vector2 = MQ.site_xz("castle")
			var land := EconomyBalance.mob_level(EconomyBalance.zone_t(xz)) + 1
			var now := MobSpawner.garrison_level(name, xz)
			var d: Dictionary = MQ.danger(&"mq3_wardens_oath")
			var others := 0
			for c: String in L.CROWNS:
				var o: String = L.CROWNS[c].castle
				if o != name:
					var at := BeyondLandmarks.placed_xz(o)
					others += int(MobSpawner.garrison_level(o, at) != EconomyBalance.mob_level(EconomyBalance.zone_t(at)) + 1)
			for st: Dictionary in j.quests["mq3_wardens_oath"]["steps"]:
				if st["id"] in ["reach_castle", "clear_castle", "take_sigil"]:
					st["done"] = true
			var after := MobSpawner.garrison_level(name, xz)
			before[cls] = land
			print("      %-10s level %d  %-18s garrison %2d until the Sigil, %2d after   %s. %s" % [cls, level, name, now, after, QuestDanger.words(d), QuestDanger.road(d)])
			ok(absi(now - level) <= 1 and after == land and others == 0, "%s at level %d: within one level until the Sigil, as before after it, no other castle touched" % [cls, level])
	hero("life", 4)
	ok(MQ.danger(&"mq1_dimming_shard").is_empty(), "a page of another chapter says nothing of this way")
	ok(MQ.shut_gate_nearer(), "a sealed gate near Thornwatch would shorten the way")
	for g: StringName in BeyondTravel.SPAWNS:
		GateLocks.mark(g, "open")
	ok(not MQ.shut_gate_nearer(), "and with every gate open there is none")
	var runs := 20
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--runs="):
			runs = int(a.trim_prefix("--runs="))
	if runs > 0:
		_floor()
		var won := {}
		for cls: String in ["metal", "life", "apothecary"]:
			won[cls] = await _fights(cls, 4, runs)
		print("      as it was: %d of %d as life against level %d" % [await _fights("life", before["life"], runs), runs, before["life"]])
		for cls: String in ["life", "apothecary"]:
			ok(absi(won[cls] - won["metal"]) <= maxi(runs / 4, 1), "%s wins %d of %d, Argent %d" % [cls, won[cls], runs, won["metal"]])
	print("castle levels: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _floor() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var f := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(300, 2, 300)
	col.position.y = -1.0
	f.add_child(col)
	world.add_child(f)


## How many of `runs` the hero wins against three of them, one after the other, eating in between.
func _fights(cls: String, foe: int, runs: int) -> int:
	hero(cls, 4)
	var won := 0
	var left := 0.0
	for r in runs:
		seed(100 + r)
		var p: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
		p.position = Vector3(0, 0.1, 0)
		world.add_child(p)
		p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
		var me := Combat.combatant_of(p)
		var foes: Array = []
		var ids: Array[StringName] = [&"revenant", &"revenant_archer", &"revenant_shieldbearer"]
		for i in 3:
			var m := Mob.create(ids[i], foe)
			m.position = Vector3((i - 1) * 5.0, 0.3, -9.0 - i * 7.0)
			m.home = m.position
			m.ground_height = func(_x: float, _z: float) -> float: return 0.0
			world.add_child(m)
			foes.append(m)
		for i in 20:
			await physics_frame
		var life := Combat.health_of(p)
		life.health = life.max_health
		var t := 0.0
		var up := 3
		var warned := false
		while t < 150.0 and not life.dead:
			var alive := foes.filter(func(m: Variant) -> bool: return is_instance_valid(m) and not m.is_dead())
			if alive.is_empty():
				break
			if alive.size() < up:      # it fell: a mouthful of bread before the next one comes
				up = alive.size()
				life.health = minf(life.health + life.max_health * 0.5, life.max_health)
			for m: Mob in alive:
				m.target = p if m == alive[0] else null
				m.set_physics_process(m == alive[0])
			# Walks up, strikes between its blows, and guards against five in six.
			var foe_now: Mob = alive[0]
			var d := (foe_now.global_position - p.global_position) * Vector3(1, 0, 1)
			var near := Combat.gap_to(foe_now, p.global_position)
			me.aim_point = Combat.aim_point_of(foe_now)
			p.move_intent = d.normalized() if near > 1.4 else d.normalized() * 0.05
			if foe_now.state == Mob.State.ATTACK and not warned:
				warned = true
				me.want_block = randf() < 0.85
			elif foe_now.state != Mob.State.ATTACK:
				warned = false
				me.want_block = false
				if near < 2.2 and me.stamina > 25.0:
					me.want_light = true
			await physics_frame
			t += 1.0 / 60.0
		if not life.dead and t < 150.0:
			won += 1
			left += life.ratio()
		if r < 3:
			print("        fight %d: %.0f s, %d of them left, health %.0f of %.0f" % [r, t, up, life.health, life.max_health])
		for i in 5:
			await physics_frame
		for n in world.get_children():
			if not n is StaticBody3D:
				n.queue_free()
	print("      %s against level %d: %d of %d won, %.0f%% of health left" % [cls, foe, won, runs, 100.0 * left / maxf(won, 1)])
	return won
