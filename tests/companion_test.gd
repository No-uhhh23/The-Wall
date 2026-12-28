extends "res://tests/skills_test.gd"
## A companion joins your fights and starts none (CompanionBrain). Headless, about a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/companion_test.gd

var p: Adventurer
var a: Adventurer
var fight: NpcCombatBrain


func _run() -> void:
	_make_world()
	_learn_all("metal")
	for id: StringName in [&"mossling", &"thornback_boar", &"rimefang_wolf", &"stonehorn_ram", &"hollow_stalker"]:
		await _party()
		var m := _creature(id, Vector3(0, 0.4, -9), false)
		Combat.combatant_of(p).lock_target = m
		var before: float = m.health
		await _wait(5.0)
		ok(m.health == before and fight.mode == NpcCombatBrain.Mode.PEACE, "%s that minds its own business is left alone, locked on or not" % id)
		Combat.deal_damage(p, m, 5.0, {"type": "slash"})
		ok(await _until(func() -> bool: return fight.target == m, 1.0), "%s: you hurt it, the companion comes within a second" % id)
	await _party()
	var one := _creature(&"rimefang_wolf", Vector3(-4, 0.4, -7), true)
	ok(await _until(func() -> bool: return fight.target == one, 1.0), "it hunts you: the companion is on it within a second")
	var two := _creature(&"rimefang_wolf", Vector3(5, 0.4, -7), true)
	await _wait(0.6)
	Combat.combatant_of(p).lock_target = two
	ok(await _until(func() -> bool: return fight.target == two, 2.5), "you lock on to the other one: the companion changes over")
	for m: Mob in [one, two]:
		m.ai_enabled = false
		m.target = null
		m._set_state(Mob.State.IDLE)
	ok(await _until(func() -> bool: return fight.mode == NpcCombatBrain.Mode.PEACE, 3.0), "they let go of you: the companion does, too")
	await _party()
	var it := _creature(&"stonehorn_ram", Vector3(0, 0.4, -9), true)
	it.target = a
	ok(await _until(func() -> bool: return fight.target == it, 1.0), "it hunts the companion")
	await _party()
	it = _creature(&"stonehorn_ram", Vector3(6, 0.4, -9), false)
	it.ai_enabled = false
	it.target = p
	it._set_state(Mob.State.ALERT)
	it._state_t = 60.0
	await _wait(1.5)
	ok(fight.mode == NpcCombatBrain.Mode.PEACE and (-a.global_basis.z).dot((it.global_position - a.global_position).normalized()) > 0.9, "it has only noticed you: the companion faces it and waits")
	it.queue_free()
	await _wait(0.6)
	ok(a.face_dir == Vector3.ZERO, "it is gone: the companion looks where they go again")
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _party() -> void:
	await _clear()
	p = _spawn_player("metal")
	p.set_meta("party", "you")
	var h: Node = Combat.health_of(p)
	h.max_health = 1e6
	h.health = 1e6
	a = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "metal"
	a.sex = "male"
	a.add_to_group("npcs")
	a.set_meta("party", "you")
	world.add_child(a)
	a.global_position = Vector3(1.8, 0.1, 2.6)
	var cb := CompanionBrain.new()
	cb.name = "CompanionBrain"
	cb.leader = p
	a.add_child(cb)
	for i in 5:
		await physics_frame
	fight = a.get_node("NpcCombatBrain")


func _creature(id: StringName, at: Vector3, hunts: bool) -> Mob:
	var m := Mob.create(id, 8)
	m.position = at
	m.home = at
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	m.max_health = 1e6
	m.health = 1e6
	m.sight_scale = 0.0
	if hunts:
		m.target = p
		m._set_state(Mob.State.CHASE)
	return m


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame


func _until(done: Callable, seconds: float) -> bool:
	for i in int(seconds * 60.0):
		if done.call():
			return true
		await physics_frame
	return false
