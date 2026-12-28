extends "res://tests/skills_test.gd"
## Who notices you, and from where (Mob.notices): eyes ahead, ears through walls, nothing through floors. Headless, a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/notice_test.gd

var hero: Adventurer
var running := false


func _run() -> void:
	_make_world()
	_learn_all("metal")
	_hero()
	var m := await _mob(&"rimefang_wolf", Vector3.ZERO)
	var reach := float(m.def.aggro)
	for row: Array in [["ahead", 0.0, 0.9, 1.05], ["beside", PI / 2.0, 0.5, 0.7], ["behind", PI, 0.3, 0.4]]:
		var way := Vector3.FORWARD.rotated(Vector3.UP, row[1])
		ok(await _sees(m, way * reach * row[2]), "it sees you %s at %.2f of its reach" % [row[0], row[2]])
		ok(not await _sees(m, way * reach * row[3]), "but not %s at %.2f" % [row[0], row[3]])
	running = true
	ok(await _sees(m, Vector3(0, 0, reach * 0.38)), "it hears you run behind it")
	running = false
	hero.clashed_ms = Time.get_ticks_msec()
	ok(await _sees(m, Vector3(0, 0, reach * 0.38)), "and hears you fight")
	hero.clashed_ms = -10000
	m.poses = MobPoses.new(m.rig.motion)
	m.poses.lie = 1.0
	ok(not await _sees(m, Vector3(0, 0, -reach * 0.5)), "asleep it doesn't see you")
	ok(await _sees(m, Vector3(0, 0, -reach * 0.2)), "but hears you")
	m.poses.lie = 0.0
	var wall := _box(Vector3(60, 12, 1), Vector3(0, 6, -3))
	ok(not await _sees(m, Vector3(0, 0, -reach * 0.5)), "nothing through a wall")
	ok(await _sees(m, Vector3(0, 0, -reach * 0.2)), "but it hears you behind it")
	m.set_meta("story", true)
	ok(await _sees(m, Vector3(0, 0, -reach * 0.5)), "one the story counts on knows you are there")
	wall.free()
	m.remove_meta("story")
	var floor_ := _box(Vector3(80, 0.6, 80), Vector3(0, 4.3, 0))
	ok(not await _sees(m, Vector3(0, 4.7, 0.5)), "nothing through a floor, however near")
	floor_.free()
	await _clear()

	# A pack: one sees you, those beside it look up; one far off, or one behind a floor, doesn't.
	_hero()
	hero.global_position = Vector3(0, 0, -reach * 0.8)
	var pack: Array[Mob] = []
	for at: Vector3 in [Vector3.ZERO, Vector3(5, 0, 2), Vector3(-6, 0, 3), Vector3(0, 0, 21)]:
		var one := await _mob(&"rimefang_wolf", at)
		one.rotation.y = 0.0 if pack.is_empty() else PI
		pack.append(one)
	for one in pack:
		one.ai_enabled = true
	for i in 90:
		await physics_frame
	ok(pack[0].target == hero and pack[1].target == hero and pack[2].target == hero, "the pack comes together")
	ok(pack[3].target == null, "one out of earshot goes on as before")
	await _clear()
	_hero()

	# An archer on a castle's wall, 13 m up behind battlements of 1.8 m: it sees who comes, and its arrows get there.
	var top := _box(Vector3(30, 1, 5), Vector3(0, 12.5, 0))
	var rampart := _box(Vector3(30, 1.8, 0.5), Vector3(0, 13.9, -2.2))
	var inner := _box(Vector3(30, 3, 0.5), Vector3(0, 14.5, 2.2))
	var bow := await _mob(&"revenant_archer", Vector3(0, 13.1, -1.1))
	bow.post_yaw = 0.0
	bow.stay_put = true
	hero.global_position = Vector3(3, 0.1, -16)
	ok(not bow.notices(hero, 30.0), "behind battlements a creature sees nobody below")
	bow.lookout = true
	ok(bow.notices(hero, 30.0), "one posted there looks over them")
	hero.global_position = Vector3(0, 0.1, 8)
	ok(not bow.notices(hero, 30.0), "but not into the yard behind it")
	hero.global_position = Vector3(3, 0.1, -16)
	var had: float = Combat.health_of(hero).health
	bow.ai_enabled = true
	for i in 600:
		await physics_frame
	ok(Combat.health_of(hero).health < had, "and its arrows get over: %.0f health lost in 10 s" % (had - Combat.health_of(hero).health))
	for n: Node in [top, rampart, inner]:
		n.free()
	await _clear()
	_hero()

	# What it costs: forty looking for you at once, all with you in their reach.
	var many: Array[Mob] = []
	for i in 40:
		many.append(await _mob(&"rimefang_wolf", Vector3((i % 8) * 2.5 - 9.0, 0, int(i / 8.0) * 2.5)))
	hero.global_position = Vector3(0, 0, -8)
	await physics_frame
	var t := Time.get_ticks_usec()
	for k in 20:
		for one in many:
			one.notices(hero, 30.0)
	var us := (Time.get_ticks_usec() - t) / 800.0
	print("one look costs %.1f us; forty creatures looking about 4 times a second: %.3f ms a frame" % [us, us * 40 * 4 / 60.0 / 1000.0])
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _hero() -> void:
	hero = _spawn_player("metal")
	hero.set_physics_process(false)


func _mob(id: StringName, at: Vector3) -> Mob:
	var m := Mob.create(id, 8)
	m.position = at + Vector3(0, 0.1, 0)
	m.home = m.position
	m.ai_enabled = false
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	await physics_frame
	return m


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var s := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	s.add_child(cs)
	s.position = at
	world.add_child(s)
	return s


func _sees(m: Mob, at: Vector3) -> bool:
	hero.global_position = at
	m.global_position = Vector3(0, 0.1, 0)
	m.rotation = Vector3.ZERO
	for i in 3:
		await physics_frame
	hero.wants_sprint = running
	hero.velocity = Vector3(8, 0, 0) if running else Vector3.ZERO
	return m.notices(hero, float(m.def.aggro))
