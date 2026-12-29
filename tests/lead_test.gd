extends "res://tests/skills_test.gd"
## Locked on, the player's shots go where the foe will be (Combatant.lead_point); free aim and everybody else's shots don't.
## Headless, seconds:
##   godot --headless --fixed-fps 60 --path . --script res://tests/lead_test.gd


func _foe(at: Vector3) -> Mob:
	var m := Mob.create(&"briar_hound", 3)
	m.position = at
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	m.set_physics_process(false)
	m.state = Mob.State.CHASE
	return m


func _walk(m: Mob, v: Vector3, secs: float) -> void:
	for i in int(secs * 60.0):
		m.velocity = v
		m.global_position += v / 60.0
		await physics_frame


func _run() -> void:
	_make_world()
	var p := _spawn_player("metal")
	(p.get_node("PlayerCombatInput") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	p.global_position = Vector3(0, 0.1, 0)
	var c := Combat.combatant_of(p)
	c.equip(WeaponData.make("bow"))
	var from := Vector3(0, 1.4, 0)
	var m := _foe(Vector3(-4, 0.1, -18))
	c.lock_target = m
	await _walk(m, Vector3.ZERO, 0.5)
	ok(c.lead_point(from, 55.0).distance_to(Combat.aim_point_of(m)) < 0.01, "a standing foe is aimed at itself")
	await _walk(m, Vector3(5.5, 0, 0), 0.8)
	var ahead := c.lead_point(from, 55.0) - Combat.aim_point_of(m)
	ok(absf(ahead.x - 5.5 * 18.5 / 55.0) < 0.25, "one that crosses is led (%.2f m)" % ahead.x)
	ok(absf(c.lead_point(from, 5.0).x - Combat.aim_point_of(m).x - 5.5 * 0.8) < 0.3, "never more than 0.8 s ahead")
	c.aim_point = Vector3(3, 1, -10)
	c.lock_target = null
	ok(c._aim_dir(from).is_equal_approx((c.aim_point - from).normalized()), "free aim goes where you point")
	c.lock_target = m
	await _walk(m, Vector3(5.5, 0, 0), 0.4)
	# A wall just ahead of it.
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.4, 4, 4)
	cs.shape = box
	wall.add_child(cs)
	world.add_child(wall)
	wall.global_position = m.global_position + Vector3(1.4, 1, 0)
	await _walk(m, Vector3(5.5, 0, 0), 0.05)
	ok(c.lead_point(from, 30.0).x < wall.global_position.x - 0.2, "the point stops at a wall")
	wall.queue_free()
	await _walk(m, Vector3(5.5, 0, 0), 0.4)
	m.state = Mob.State.STAGGER
	await _walk(m, Vector3(9, 0, 0), 0.6)
	ok(absf(c.lead_point(from, 55.0).x - Combat.aim_point_of(m).x) < 0.15, "a shove isn't where it is going")
	m.state = Mob.State.CHASE
	m.global_position.x = -8.0
	await _walk(m, Vector3(5.5, 0, 0), 0.4)
	# Somebody else's shot at the same foe: as ever.
	var r := _spawn_dummy_archer()
	r.lock_target = m
	await _walk(m, Vector3(5.5, 0, 0), 0.6)
	ok(r.lead_point(from, 55.0).distance_to(Combat.aim_point_of(m)) < 0.01, "nobody but the player leads")
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _spawn_dummy_archer() -> Combatant:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "metal"
	world.add_child(a)
	a.global_position = Vector3(6, 0.1, 6)
	var c := Combat.combatant_of(a)
	c.equip(WeaponData.make("bow"))
	return c
