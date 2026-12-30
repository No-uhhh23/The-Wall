extends "res://tests/skills_test.gd"
## Fighting from the saddle: creatures stay outside the animal, the horse brings the foe to the sword side, and without
## a lock the blow goes where the player looks. Headless, about 20 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/saddle_fight_test.gd

var p: Adventurer
var c: Combatant
var mt: Mount


func _up(id: String) -> void:
	await _clear()
	p = _spawn_player("metal")
	await physics_frame
	(p.get_node("PlayerCombatInput") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	p.get_node("PlayerController").set_physics_process(false)      # it would write over move_intent
	c = Combat.combatant_of(p)
	c.equip(WeaponData.make("sword"))
	var h := Combat.health_of(p)
	h.max_health = 1e6
	h.health = 1e6
	mt = Mount.tamed(world, id, Transform3D(Basis.IDENTITY, Vector3(1, 0, 0)))
	for i in 3:
		await physics_frame
	mt.player = p
	mt.ride(p)
	while p.look.vault:      # until they sit
		await physics_frame


func _foe(id: StringName, at: Vector3, awake := true) -> Mob:
	var m := Mob.create(id, 5)
	m.position = at
	m.home = at
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	await physics_frame
	await physics_frame
	m.max_health = 1e6
	m.health = 1e6
	if awake:
		m.target = p
		m._set_state(Mob.State.CHASE)
	else:
		m.set_physics_process(false)
	return m


## Metres between the animal's skin and the creature's middle, less its own half width.
func _clear_of(m: Mob) -> float:
	var out := m.global_position - p.global_position
	out.y = 0.0
	return out.length() - mt.edge(out.normalized()) - m.collision_size().x


func _run() -> void:
	_make_world()
	for id: String in ["pony", "destrier", "swiftfang", "cragback"]:
		await _up(id)
		var m := await _foe(&"revenant", Vector3(0, 0.3, -7))
		c.lock_target = m
		var deep := 0
		var off := 0.0
		for i in 600:
			c.stamina = 100.0
			c.want_light = i % 5 == 0
			await physics_frame
			if i > 200:
				deep += int(_clear_of(m) < -0.3)
				var to := m.global_position - p.global_position
				to.y = 0.0
				off += c.forward().signed_angle_to(to, Vector3.UP) / 399.0
		ok(deep < 20, "%s: nobody stands in it (%d of 399 ticks)" % [id, deep])
		ok(off < -0.4 and off > -1.0, "%s: the foe is kept on the sword side (%.0f degrees)" % [id, rad_to_deg(off)])
	# Pushed out when the horse walks into it, also with a wall behind.
	await _up("courser")
	var m2 := await _foe(&"bramble_bear", Vector3(0, 0.3, -1.2))
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20, 6, 1)
	cs.shape = box
	wall.add_child(cs)
	world.add_child(wall)
	wall.global_position = Vector3(0, 3, -4.5)
	for i in 240:
		p.move_intent = Vector3(0, 0, -1)
		await physics_frame
	ok(m2.global_position.z > -4.6, "a creature between horse and wall stays this side of it (%.1f)" % m2.global_position.z)
	var before := p.global_position
	for i in 90:
		p.move_intent = Vector3(0, 0, 1)
		await physics_frame
	ok(p.global_position.distance_to(before) > 3.0, "and the horse gets away again (%.1f m)" % p.global_position.distance_to(before))
	# No lock: to the side the player looks.
	await _up("courser")
	var right := await _foe(&"revenant", p.global_position + p.global_basis * Vector3(1.6, 0.1, 0), false)
	var left := await _foe(&"revenant", p.global_position + p.global_basis * Vector3(-1.5, 0.1, -0.9), false)
	for side: Mob in [right, left]:
		var hits := {}
		var f := func(_a: Node, t: Node, _d: float, _i: Dictionary) -> void: hits[t] = true
		Combat.events.hit_landed.connect(f)
		var yaw := p.rotation.y
		for i in 40:
			c.aim_point = side.global_position + Vector3(0, 1, 0)
			c.want_light = i < 10
			await physics_frame
		Combat.events.hit_landed.disconnect(f)
		ok(hits.has(side) and hits.size() == 1, "without a lock the blow goes to the %s, where you look" % ("right" if side == right else "left"))
		ok(absf(angle_difference(yaw, p.rotation.y)) < 0.05, "and the horse stays as it stood")
		for i in 60:
			await physics_frame
	# On foot nothing changed.
	mt.dismount()
	ok(Combat.rim(p, Vector3.RIGHT) == 0.0 and c.saddle_twist() == 0.0, "on foot there is no rim and no twist")
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())
