extends SceneTree
## The Filch (scripts/mobs/filch.gd): comes nearer, runs when noticed, loses coins,
## stops for breath, digs in; caught, it gives up its sack.
##   godot --headless --path . --script res://tests/filch_test.gd             # on a floor, ~40 s
##   godot --headless --path . --script res://tests/filch_test.gd -- --land   # its visits, in the land beyond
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
	if "--land" in OS.get_cmdline_user_args():
		await _land()
	else:
		await _floor()
	print("FAILED %d" % bad if bad else "all good")
	OS.kill(OS.get_process_id())


func _bring(world: Node3D, p: Node3D, at: Vector3) -> Mob:
	var m := Mob.create(&"filch", 3)
	m.position = at
	load("res://scripts/mobs/filch.gd").hang(m, p)
	world.add_child(m)
	return m


func _floor() -> void:
	Engine.time_scale = 3.0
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
	p.global_position = Vector3(0, 0.1, 0)
	await create_timer(0.5).timeout
	var cam := root.get_camera_3d()
	var pc := p.get_node_or_null("PlayerController")
	if pc:
		pc.set("_yaw", 0.0)

	var m := _bring(world, p, Vector3(0, 0.1, 40))      # behind you
	var f: Node3D = m.brain
	await create_timer(9.0).timeout
	var d := m.global_position.distance_to(p.global_position)
	ok(f.phase == f.LURK and d < 34.0 and d > 9.0, "unseen, it creeps nearer (%.0f m)" % d)
	await until(func() -> bool: return f.phase != f.LURK or m.global_position.distance_to(p.global_position) < f.KEEP_OFF, 20.0)
	await create_timer(2.0).timeout
	d = m.global_position.distance_to(p.global_position)
	ok(f.phase == f.LURK and d > f.KEEP_OFF - 2.0, "and stops short of you (%.1f m)" % d)
	ok(not f._watched(), "not in your sight")
	cam = root.get_camera_3d()
	var eye := Camera3D.new()
	world.add_child(eye)
	eye.global_position = p.global_position + Vector3(0, 1.8, -2.5)
	eye.look_at(m.global_position + Vector3(0, 0.6, 0))
	eye.make_current()
	ok(await until(func() -> bool: return f.phase == f.RUN, 4.0), "looked at, it runs")
	if cam:
		cam.make_current()
	await create_timer(3.0).timeout
	ok(m.global_position.distance_to(p.global_position) > d + 8.0, "away from you (%.0f m)" % m.global_position.distance_to(p.global_position))
	ok(f._coins._lying.size() >= 1, "coins fall behind it (%d)" % f._coins._lying.size())
	var gold := PlayerData.gold
	p.global_position = f._coins._lying[0][0]
	await create_timer(0.8).timeout
	ok(PlayerData.gold > gold and f._coins.picked >= 1, "walk over them and they are yours (+%d)" % (PlayerData.gold - gold))
	ok(await until(func() -> bool: return f.phase == f.PUFF, 12.0), "it stops for breath")
	p.global_position = m.global_position + Vector3(1.5, 0, 0)
	ok(m.health == m.max_health, "unhurt so far")
	m.take_damage(9999.0, p)
	await create_timer(0.5).timeout
	var bags := get_nodes_in_group("loot_bags")
	Combat.on_monster_death(m, p) if bags.is_empty() else null
	bags = get_nodes_in_group("loot_bags")
	ok(bags.size() == 1 and (bags[0] as LootBag).items.size() >= 1 and bags[0].gold >= 5, "caught: the sack (%s)" % (bags[0].summary() if bags.size() else "none"))
	ok(is_instance_valid(f._coins) and f._coins._lying.size() >= 5, "and the coins it had in its hands")

	var n := _bring(world, p, p.global_position + Vector3(0, 0, 16))
	var g: Node3D = n.brain
	var gone := [false]
	g.got_away.connect(func() -> void: gone[0] = true)
	await create_timer(0.3).timeout
	g.startle()
	var coins: Node = g._coins
	ok(await until(func() -> bool: return gone[0], 60.0), "left alone, it digs itself in")
	await create_timer(0.5).timeout
	ok(not is_instance_valid(n) and is_instance_valid(coins) and coins._lying.size() > 0, "gone, and its coins still lie there")


func _land() -> void:
	BeyondTravel.enter(self, BeyondTravel.spawn_names()[0])
	for i in 1800:
		await create_timer(0.1).timeout
		var s := current_scene
		if s and s.scene_file_path.contains("beyond") and s.get("ready_to_play") != false and not root.get_node("Loading").busy:
			break
	var b := current_scene
	var v: Node = b.get_node("FilchVisits")
	var p: Adventurer = b.player
	p.set_physics_process(false)
	var came := 0
	var asked := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 200:
		var xz := Vector2(rng.randf_range(-1500, 1500), rng.randf_range(-1500, 1500))
		if not BeyondWorldGen.inside(xz.x, xz.y, 200.0) or not v.spawner._spot_ok(xz):
			continue
		asked += 1
		p.global_position = Vector3(xz.x, b.gen.height_at(xz.x, xz.y) + 0.2, xz.y)
		if v.come():
			came += 1
			if came < 12:
				v.out.free()
				v.out = null
			else:
				break
	ok(came >= 12, "finds good ground for it nearly everywhere (%d of %d tries)" % [came, asked])
	var m: Mob = v.out
	ok(await until(func() -> bool: return m.is_inside_tree(), 5.0), "it comes in like the others, a piece a frame")
	await create_timer(4.0).timeout
	var f: Node3D = m.brain
	f.startle()
	var from := m.global_position
	var low := 0.0
	var t0 := Time.get_ticks_msec()
	while is_instance_valid(m) and Time.get_ticks_msec() - t0 < 7000:
		low = minf(low, m.global_position.y - float(b.gen.height_at(m.global_position.x, m.global_position.z)))
		await physics_frame
	ok(is_instance_valid(m) and m.global_position.distance_to(from) > 18.0, "runs over real ground (%.0f m in 7 s)" % (m.global_position.distance_to(from) if is_instance_valid(m) else 0.0))
	ok(low > -0.8, "and stays on top of it (%.1f)" % low)
	ok(v.quiet(), "a quiet moment counts")
