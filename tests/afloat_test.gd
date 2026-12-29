extends "res://tests/skills_test.gd"
## Loot over deep water floats, over dry ground and in the shallows it lies as ever (LootBag.lay). Headless, about a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/afloat_test.gd

const KINDS := [&"duskwing_bat", &"crag_gryphon", &"cinder_imp", &"lakemaw"]


func _run() -> void:
	_learn_all("metal")
	await _drowned()
	for deep: float in [8.0, 1.0, 0.0]:      # m of water over the ground
		await _place(deep)
		for id: StringName in KINDS:
			var p := _spawn_player("metal")
			p.global_position = Vector3(0, -minf(deep, 1.0), 0)
			var m := Mob.create(id, 5)
			m.position = Vector3(0, 1.0, -1.5)
			m.ground_height = func(_x: float, _z: float) -> float: return -deep
			world.add_child(m)
			await _wait(1.0)
			m.holds_gold = 10
			m.global_position = Vector3(0, 1.0 - deep * 0.2, -1.5)
			Combat.deal_damage(p, m, 99999.0, {"type": &"pierce", "true_damage": true})
			await _wait(6.0)
			var bag := _bag()
			var y := bag.global_position.y if bag else INF
			var name := "%s over %.0f m of water" % [id, deep]
			if deep > 2.0:
				ok(absf(y) < 0.1, name + ": the light floats, %.2f m" % y)
			else:
				ok(absf(y + deep) < 0.3, name + ": the light lies on the ground, %.2f m" % (y + deep))
			var side := Vector3(1.4, 0, 0)
			p.global_position = Vector3(bag.global_position.x, p.global_position.y, bag.global_position.z) + side
			await _wait(1.0)
			ok(bag.take(p), name + ": within reach, %.1f m" % p.global_position.distance_to(bag.global_position))
			p.queue_free()
			await _clear()
	await _place(8.0)
	# Your own pack, and one from an old save that lies on the bottom.
	var p := _spawn_player("metal")
	p.global_position = Vector3(0, -1.0, 0)
	await _wait(1.0)
	PlayerData.add_item(&"healing_draught", 2)
	Combat.health_of(p).take_damage(99999.0, null, {})
	await _wait(8.0)
	ok(_bag() != null and absf(_bag().global_position.y + 0.12) < 0.1, "your own pack floats")
	for b in get_nodes_in_group("loot_bags"):
		b.fallen_id = ""
		b.queue_free()
	await _wait(0.1)
	SaveGame.extra[FallenPack.KEY] = [{"id": "old", "x": 5.0, "y": -7.95, "z": 3.0, "items": [], "gold": 25, "unix": 1}]
	FallenPack.restore(world)
	await _wait(0.5)
	var old := _bag()
	ok(old != null and old.fallen_id == "old" and absf(old.global_position.y + 0.12) < 0.1, "a pack left on the bottom comes up")
	ok(absf(float(FallenPack.entries()[0].y) + 0.12) < 0.1, "and is remembered there")
	old.fallen_id = ""
	old.queue_free()
	# Over the brink: to solid ground, and the falling body no longer moves it.
	LootBag.ashore = func(q: Vector3) -> Vector3: return Vector3(20.0, 0.05, q.z) if q.x > 20.0 else q
	Adventurer.water_level = -INF
	var body := Node3D.new()
	world.add_child(body)
	var bag := LootBag.new()
	bag.gold = 5
	world.add_child(bag)
	bag.lay(Vector3(35.0, -60.0, 1.0))
	bag.follow(body)
	await _wait(2.0)
	ok(bag.global_position.is_equal_approx(Vector3(20.0, 0.05, 1.0)), "over the brink it lies at the edge: %s" % bag.global_position)
	LootBag.ashore = Callable()
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


## The body floats: face up at the surface, the pack beside it; and comes round from there without a jump.
func _drowned() -> void:
	await _place(8.0)
	var p := _spawn_player("metal")
	p.global_position = Vector3(0, -1.35, 0)
	await _wait(1.0)
	ok(p.swimming, "it swims before the blow")
	PlayerData.gold = 40
	var hips: Node3D = p.look.get_slot("hips")
	var last := hips.global_position
	var far := 0.0
	Combat.deal_damage(null, p, 99999.0, {"true_damage": true})
	for i in 150:
		await physics_frame
		await process_frame
		far = maxf(far, hips.global_position.distance_to(last))
		last = hips.global_position
	ok(far < 0.12, "the body rises without a jump (most in a frame %.3f m)" % far)
	ok(absf(hips.global_position.y + 0.1) < 0.12, "the hips are just under the surface (%.2f)" % hips.global_position.y)
	ok(hips.global_basis.z.normalized().y < -0.85, "it lies on its back (%.2f)" % hips.global_basis.z.normalized().y)
	var bag := _bag()
	if bag:
		ok(Vector2(bag.global_position.x - last.x, bag.global_position.z - last.z).length() > 0.7, "the pack drifts beside it")
	far = 0.0
	p.get_node("Health").revive()
	for i in 90:
		await physics_frame
		await process_frame
		far = maxf(far, hips.global_position.distance_to(last))
		last = hips.global_position
	ok(far < 0.15, "it comes round without a jump (most in a frame %.3f m)" % far)
	ok(hips.global_basis.y.y > 0.7, "and treads water again")
	# A creature floats, one of stone sinks.
	for id: StringName in [&"thornback_boar", &"slag_golem"]:
		var m := Mob.create(id, 5)
		m.position = Vector3(3, 1.0, 0)
		m.ground_height = func(_x: float, _z: float) -> float: return -8.0
		world.add_child(m)
		await _wait(0.5)
		m.global_position = Vector3(3, -1.5, 0)
		Combat.deal_damage(null, m, 99999.0, {"true_damage": true})
		await _wait(4.0)
		ok((m.global_position.y > -1.0) == (id == &"thornback_boar"), "%s lies at %.1f" % [id, m.global_position.y])
		m.queue_free()


func _place(deep: float) -> void:
	if world:
		world.queue_free()
		await process_frame
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_ := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(400, 1, 400)
	cs.shape = b
	floor_.add_child(cs)
	floor_.position.y = -deep - 0.5
	world.add_child(floor_)
	Adventurer.water_level = 0.0 if deep > 0.0 else -INF


func _bag() -> LootBag:
	for b in get_nodes_in_group("loot_bags"):
		if not b.is_queued_for_deletion():
			return b
	return null


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame
