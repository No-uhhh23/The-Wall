extends "res://tests/skills_test.gd"
## Shooting creatures from the air is no free win: they run, heal, and come back once you land. Headless, under a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/from_above_test.gd

var p: Node3D
var m: Mob


func _run() -> void:
	_make_world()
	await _hunt(&"rimefang_wolf")
	var hits := await _shoot(30.0, 14.0)
	ok(hits.x >= 2, "the wolf is hit at first, %d times" % hits.x)
	ok(hits.y <= 2, "and hardly at the end, %d times in the last 10 s" % hits.y)
	ok(_far() > 45.0, "it ran %.0f m" % _far())
	ok(m.health > m.max_health * 0.95, "its wounds closed, %.0f %%" % (100.0 * m.health / m.max_health))
	m.global_position = Vector3(0, 0.3, -9)
	await _shoot(4.0, 0.05, false)
	ok(m.target == p, "on the ground again it fights you")

	await _hunt(&"rimefang_wolf")
	await _shoot(12.0, 14.0, true, true)
	ok(m.health > m.max_health * 0.5, "flying after it wins little, %.0f %% left" % (100.0 * m.health / m.max_health))

	await _hunt(&"rimefang_wolf")
	await _shoot(12.0, 2.0)
	ok(m.target == p or _far() < 20.0, "low over its head it fights on, %.0f m off" % _far())

	await _hunt(&"fen_witch")
	await _shoot(8.0, 14.0)
	ok(_far() < 30.0, "one that throws fights on, %.0f m off" % _far())

	await _hunt(&"old_gnasher")
	await _shoot(20.0, 14.0)
	ok(m.health > m.max_health * 0.9, "a boss goes home and heals, %.0f %%" % (100.0 * m.health / m.max_health))
	# The real thing: up on a griffin, by its own wings.
	await _hunt(&"rimefang_wolf")
	var hero := p as Adventurer
	var wings := Mount.tamed(world, "griffin", Transform3D(Basis.IDENTITY, Vector3(1, 0, 0)))
	await physics_frame
	wings.get_up()
	wings.rig.lie(0.0, true)
	wings.player = hero
	wings.ride(hero)
	m.target = p
	wings.take_off()
	for i in 90:
		hero.velocity.y = 8.0
		await physics_frame
	var rose := hero.global_position.y
	for i in 600:
		if i % 60 == 0 and m._shunned == null:
			m.take_damage(1.0, p, {}) if m.has_method("take_damage") else Combat.deal_damage(p, m, 1.0, {})
		await physics_frame
	ok(rose > 6.0 and _far() > 30.0, "%.0f m up on a griffin the wolf leaves, %.0f m off" % [rose, _far()])
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _far() -> float:
	return Vector2(m.global_position.x - p.global_position.x, m.global_position.z - p.global_position.z).length()


func _hunt(id: StringName) -> void:
	await _clear()
	p = _spawn_player("metal")
	await physics_frame
	for part: String in ["PlayerCombatInput", "PlayerController"]:
		p.get_node(part).process_mode = Node.PROCESS_MODE_DISABLED
	Combat.combatant_of(p).equip(WeaponData.make("bow"))
	Combat.health_of(p).max_health = 99999.0
	Combat.health_of(p).health = 99999.0
	m = Mob.create(id, 12)
	m.position = Vector3(0, 0.3, -10)
	m.home = m.position
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	await physics_frame
	m.max_health = maxf(m.max_health, 1500.0)
	m.health = m.max_health


## Holds the hero `up` m high for `seconds`. Returns the hits, all and in the last 10 s.
func _shoot(seconds: float, up: float, shoots := true, after := false) -> Vector2i:
	var c := Combat.combatant_of(p)
	var hits := [0, 0]
	var left := [seconds]
	var count := func(_a: Variant, t: Variant, _d: Variant, _i: Variant) -> void:
		if t == m:
			hits[0] += 1
			hits[1] += int(left[0] < 10.0)
	Combat.events.hit_landed.connect(count)
	var at := Vector3(0, up, 0)
	while left[0] > 0.0:
		left[0] -= 1.0 / 60.0
		if after and _far() > 15.0:      # at a griffin's pace
			at = at.move_toward(Vector3(m.global_position.x, up, m.global_position.z), 14.0 / 60.0)
		p.global_position = at
		p.velocity = Vector3.ZERO
		c.stamina = 100.0
		PlayerData.bag = [{"id": String(PlayerData.ARROW), "count": 99}]
		c.lock_target = m if shoots and _far() < 60.0 else null
		c.hold_attack = c.lock_target != null and c.draw_amount < 0.99
		await physics_frame
	Combat.events.hit_landed.disconnect(count)
	return Vector2i(hits[0], hits[1])
