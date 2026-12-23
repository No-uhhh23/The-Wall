extends SceneTree
## The chest that bites (scripts/mobs/mimic_body.gd, woken by loot_cache.gd): stirs,
## wakes, fights, dies and leaves more than a chest would.
##   godot --headless --path . --script res://tests/mimic_test.gd     # ~30 s
## Set XDG_DATA_HOME to a scratch folder.

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good:
		bad += 1


func until(done: Callable, limit: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit * 1000.0:
		if done.call():
			return true
		await physics_frame
	return false


func _run() -> void:
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = WorldBoundaryShape3D.new()
	ground.add_child(cs)
	world.add_child(ground)
	var p: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	p.global_position = Vector3(0, 0.1, 300)

	# how many of a day's chests have teeth
	var far := Vector2.ZERO
	for x in range(-2000, 2001, 100):
		if EconomyBalance.zone_t(Vector2(x, -1200)) > 0.3:
			far = Vector2(x, -1200)
	var n := 0
	var other := 0
	for i in 600:
		var c := LootCache.new()
		c.kind = "trunk"
		c.may_bite = true
		c.position = Vector3(far.x + i * 3, 0, far.y)
		c.set_process(false)
		world.add_child(c)
		n += int(c._has_teeth())
		c.tier = 4
		other += int(c._has_teeth())
		c.free()
	ok(n > 20 and n < 80 and other == 0, "%d of 600 chests bite, none of the finest" % n)
	var near := LootCache.new()
	near.kind = "trunk"
	near.may_bite = true
	world.add_child(near)
	var first: Vector2 = BeyondTravel.SPAWNS.values()[0].xz
	for s: Dictionary in BeyondTravel.SPAWNS.values():
		if EconomyBalance.zone_t(s.xz) < EconomyBalance.zone_t(first):
			first = s.xz
	n = 0
	for i in 200:
		near.global_position = Vector3(first.x + i, 0, first.y)
		n += int(near._has_teeth())
	ok(n == 0, "none by the first gate")
	near.free()

	for kind: String in load("res://scripts/mobs/mimic_body.gd").KINDS:
		p.global_position = Vector3(0, 0.1, 300)
		var chest := LootCache.spawn(world, Vector3(0, 0, 0), "vale", 2, 0.6, false, kind)
		await until(func() -> bool: return not chest._measures.is_empty(), 5.0)
		chest.teeth = load("res://scripts/mobs/mimic_body.gd").new()
		var t0 := Time.get_ticks_usec()
		chest.teeth.prepare(chest._measures)
		var grown := (Time.get_ticks_usec() - t0) / 1000.0
		chest._stir()
		await create_timer(0.6).timeout
		ok(chest._lid.rotation.x < -0.03, "%s: its lid stirs (teeth took %.0f ms, on a worker)" % [kind, grown])
		await create_timer(0.8).timeout
		p.global_position = Vector3(1.4, 0.1, 1.6)
		t0 = Time.get_ticks_usec()
		var m := chest.wake(p)
		ok(m != null and chest.opened and m.holds.size() >= 1 and m.holds_gold > 0, "wakes with %d things and %d gold (%.1f ms)" % [m.holds.size(), m.holds_gold, (Time.get_ticks_usec() - t0) / 1000.0])
		ok(m.global_position.distance_to(chest.global_position) < 0.1 and chest.wake(p) == null, "where the chest stood, once")
		var hp := Combat.health_of(p)
		var before := hp.health
		ok(await until(func() -> bool: return hp.health < before or Combat.is_dead(p), 12.0), "it bites (%.0f of %.0f left)" % [hp.health, before])
		hp.health = hp.max_health
		await create_timer(1.0).timeout
		Combat.deal_damage(p, m, 99999.0)
		ok(m.is_dead(), "it dies")
		var bag: LootBag = null
		for b in world.get_children():
			if b is LootBag:
				bag = b
		ok(bag != null and bag.items.size() >= m.holds.size() and bag.gold >= m.holds_gold, "and leaves what it held")
		await create_timer(1.2).timeout
		ok(m.rig.guest.lid.rotation.x < -1.4, "lid thrown back, tongue out")
		if bag:
			bag.queue_free()
		m.queue_free()
		chest.queue_free()
		SaveGame.extra.erase("loot_caches")
		await process_frame

	# left alone it folds itself up again
	var idle := Mob.create(&"mimic", 3)
	idle.stay_put = true
	idle.position = Vector3(40, 0, 40)
	world.add_child(idle)
	p.global_position = Vector3(0, 0.1, 300)
	await create_timer(1.5).timeout
	ok(idle.rig.guest._up == 0.0 and not idle.rig.guest._bones.visible and absf(idle.rig.guest.lid.rotation.x) < 0.02, "alone, it is a chest")
	print("FAILED %d" % bad if bad else "all good")
	OS.kill(OS.get_process_id())
