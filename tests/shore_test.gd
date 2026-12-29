extends "res://tests/powers_ground_test.gd"
## Creatures and deep water (Mob._mind_water): who can't swim stops where it could no longer stand, gives up on a
## swimmer, walks round a pond and comes back out if it is thrown in; who can, swims with its back out. Headless, 1 min:
##   godot --headless --fixed-fps 60 --path . --script res://tests/shore_test.gd

var bed: Callable


func _run() -> void:
	Adventurer.water_level = 0.0
	# The shore: dry for z > 0, then down to 6 m of water.
	await _shape(func(_x: float, z: float) -> float: return clampf(0.6 + z * 0.6, -6.0, 0.6))
	for id: StringName in [&"rimefang_wolf", &"thornback_boar", &"magma_ooze", &"lantern_toad", &"mire_serpent"]:
		var swims: bool = MobCatalog.get_def(id).get("swims", false)
		await _hero("metal")
		p.global_position = Vector3(0, -1.3, -14)
		var m := _put(id, Vector3(0, 1.0, 5))
		await physics_frame
		m.startle_at(p, 0.1)
		var under := 0
		var near := INF
		var gave_up := false
		for i in 60 * 14:
			await physics_frame
			p.global_position = Vector3(0, p.global_position.y, -14)
			Combat.health_of(p).health = Combat.health_of(p).max_health
			under += int(m.global_position.y + m.collision_size().y < -0.05)
			near = minf(near, m.global_position.distance_to(p.global_position))
			gave_up = gave_up or m._shunned != null or m._throws()
		ok(under == 0, "%s never goes under" % id)
		if swims:
			ok(near < 4.0, "%s swims out to you: %.1f m" % [id, near])
		else:
			ok(near > 8.0, "%s stays at the bank: %.1f m" % [id, near])
			ok(gave_up, "%s gives up after a while" % id)
		await _clear()
	# Shot at from the water: an animal runs out of bowshot, a boss goes home, and both close their wounds.
	for id: StringName in [&"rimefang_wolf", &"umbrel"]:
		await _hero("metal")
		p.global_position = Vector3(0, -1.3, -14)
		var m := _put(id, Vector3(0, 1.0, 5))
		await physics_frame
		m.startle_at(p, 0.1)
		for i in 60 * 30:
			await physics_frame
			p.global_position = Vector3(0, p.global_position.y, -14)
			Combat.health_of(p).health = Combat.health_of(p).max_health
			if i % 72 == 0 and not m.is_dead() and m.global_position.distance_to(p.global_position) < 45.0:
				m.take_damage(12.0, p, {"type": &"pierce"})
		ok(not m.is_dead() and m.health > m.max_health * 0.85, "%s shot at from the water for 30 s: %.0f of %.0f health" % [id, m.health, m.max_health])
		p.global_position = Vector3(0, 0.7, 4)
		for i in 60 * 8:
			await physics_frame
		ok(m._shunned == null, "%s forgets it once you are ashore" % id)
		await _clear()
	# Thrown in: it paddles back to dry land, its head out.
	for id: StringName in [&"rimefang_wolf", &"revenant_shieldbearer"]:
		var m := _put(id, Vector3(0, 0.5, -20))
		var low := INF
		var t := 0.0
		while t < 25.0 and m.global_position.y < -0.6:
			await physics_frame
			t += 1.0 / 60.0
			if t > 2.0:
				low = minf(low, m.global_position.y + m.collision_size().y)
		ok(m.global_position.y >= -0.6 and low > 0.0, "%s thrown in 20 m out is ashore after %.0f s, head at %.1f m" % [id, t, low])
		await _clear()
	# A ford is no obstacle, and a pond between it and its prey is walked round.
	await _shape(func(_x: float, z: float) -> float: return -0.4 if absf(z) < 4.0 else 0.6)
	await _chase("through a ford", 8.0)
	await _shape(func(x: float, z: float) -> float: return lerpf(-4.0, 0.6, clampf((Vector2(x, z).length() - 6.0) / 3.0, 0.0, 1.0)))
	await _chase("round a pond", 20.0)
	# A pier over deep water carries it.
	await _shape(func(_x: float, z: float) -> float: return clampf(0.6 + z * 0.6, -6.0, 0.6))
	var b := BoxShape3D.new()
	b.size = Vector3(4, 0.4, 26)
	_body(b, Vector3(0, 0.4, -12))
	await _hero("metal", 0.7)
	p.global_position = Vector3(0, 0.7, -20)
	await _reach("along a pier", _put(&"rimefang_wolf", Vector3(0, 1.0, 5)), 8.0)
	Adventurer.water_level = -INF
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _shape(height: Callable) -> void:
	bed = height
	await _land(height)


func _chase(what: String, within: float) -> void:
	await _hero("metal", 0.7)
	p.global_position = Vector3(0, 0.7, -13)
	await _reach(what, _put(&"rimefang_wolf", Vector3(0, 1.0, 13)), within)


func _reach(what: String, m: Mob, within: float) -> void:
	await physics_frame
	m.startle_at(p, 0.1)
	var t := 0.0
	while t < within and m.global_position.distance_to(p.global_position) > 6.5:
		await physics_frame
		t += 1.0 / 60.0
	ok(t < within, "it comes %s in %.1f s" % [what, t])
	await _clear()


func _put(id: StringName, at: Vector3) -> Mob:
	var m := Mob.create(id, 8)
	m.position = at
	m.home = Vector3(at.x, at.y, 6.0)
	m.ground_height = bed
	world.add_child(m)
	return m
