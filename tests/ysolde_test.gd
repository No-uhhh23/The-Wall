extends SceneTree
## The wind of Ysolde Gale (headless, half a minute): it throws you the way the ground
## showed, a roll goes through it, a guard softens it, it never throws anybody out of the
## court, it stops with whoever calls it, and no frame is long when a stage begins.
##   godot --headless --fixed-fps 60 --path . --script res://tests/ysolde_test.gd

const COURT := 13.0      # radius of the compass laid in the floor (windhallow_rooms.gd)
var bad := 0
var world: Node3D
var a: Adventurer
var c: Combatant
var m: Mob
var reeled := false


func _initialize() -> void:
	_run.call_deferred()


func _ok(good: bool, what: String) -> void:
	bad += 0 if good else 1
	print("YSOLDE ", "ok   " if good else "FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


## One gust at the player standing at `at`: {hurt, moved, way, dir}. act: "", "roll" or "block".
func _gust(at: Vector3, act := "", stage := 1) -> Dictionary:
	m.global_position = Vector3(0, 0.1, 0)
	a.global_position = at
	a.velocity = Vector3.ZERO
	var h := Combat.health_of(a)
	h.health = h.max_health
	c.stamina = 100.0
	a.look_at(Vector3(0, at.y, 0))
	m.look_at(Vector3(at.x, 0.1, at.z))
	m.target = a
	m._set_state(Mob.State.CHASE)
	m.fight._engage()
	m.fight.stage = stage
	await _frames(3)
	m._start_attack(m._attack_by_id("gust"))
	var haz: Node = m.fight.hazards
	var it: Dictionary = haz._items[haz._items.size() / 2]
	var h0 := h.health
	var due: float = float(it.delay) + (float(it.len) * 0.5 - 1.4) / float(it.speed)
	c.want_block = act == "block"
	var rolled := false
	reeled = false
	for i in 150:
		if act == "roll" and not rolled and float(it.t) > due - 0.08:
			c._try_dodge()
			rolled = true
		if act == "parry":
			c.want_block = float(it.t) > due - 0.06
		reeled = reeled or m.state == Mob.State.STAGGER
		await physics_frame
	c.want_block = false
	var way := (a.global_position - at) * Vector3(1, 0, 1)
	return {"hurt": h0 - h.health, "moved": way.length(), "along": way.normalized().dot(it.dir), "dir": it.dir}


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(400, 2, 400)
	col.position.y = -1.0
	floor_body.add_child(col)
	world.add_child(floor_body)
	a = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "metal"
	world.add_child(a)
	a.get_node("NpcCombatBrain").set_physics_process(false)
	c = Combat.combatant_of(a)
	c.equip(WeaponData.make("sword"))
	Combat.health_of(a).max_health = 400.0
	m = Mob.create(&"ysolde_gale", 10)
	world.add_child(m)
	m.home = Vector3.ZERO
	m.ai_enabled = false
	await _frames(30)
	var stand := await _gust(Vector3(0, 0.1, 8))
	_ok(stand.hurt > 5.0 and stand.moved > 3.0 and stand.along > 0.9, "standing still: %.0f hurt, thrown %.1f m the way the ground showed (%.2f)" % [stand.hurt, stand.moved, stand.along])
	var guard := await _gust(Vector3(0, 0.1, 8), "block")
	_ok(guard.hurt < stand.hurt * 0.8, "behind a guard: %.0f hurt" % guard.hurt)
	# A guard raised as it comes turns it aside, but whoever called it stands too far off to be thrown off balance.
	var turned := await _gust(Vector3(0, 0.1, 8), "parry")
	_ok(turned.hurt <= 0.0 and turned.moved < 1.0 and not reeled and not CombatDepth.is_exposed(m), "turned aside in time: %.0f hurt, moved %.1f m, Ysolde %s" % [turned.hurt, turned.moved, "reels" if reeled else "stands"])
	var roll := await _gust(Vector3(0, 0.1, 8), "roll")
	_ok(roll.hurt <= 0.0, "a roll goes through it (%.0f hurt)" % roll.hurt)
	var out := 0.0
	for k in 16:
		var at := Vector3(cos(TAU * k / 16.0), 0.0, sin(TAU * k / 16.0)) * (COURT - 0.5) + Vector3(0, 0.1, 0)
		await _gust(at, "", 1 + k % 3)
		out = maxf(out, (a.global_position * Vector3(1, 0, 1)).length())
	_ok(out <= COURT, "from sixteen spots on the rim it blows inward: farthest from the middle after it %.1f m (court %.0f)" % [out, COURT])
	# Broken out of it: no wind.
	m._start_attack(m._attack_by_id("gust"))
	await _frames(40)
	m._attack = {}
	m._set_state(Mob.State.CHASE)
	await _frames(5)
	_ok(m.fight.hazards.live_count() == 0, "broken out of the move, the wind stays away")
	m.fight._disengage()
	# The real fight, left to itself: how long is the longest frame round each new stage?
	OS.low_processor_usage_mode_sleep_usec = 0
	a.global_position = Vector3(0, 0.1, 9)
	Combat.health_of(a).invulnerable = true
	m.ai_enabled = true
	m.target = a
	m.health = m.max_health
	m._set_state(Mob.State.CHASE)
	await _frames(60)
	for n in [2, 3]:
		m.take_damage(m.max_health * 0.45, a, {})
		var worst := 0.0
		var when := 0
		for i in 420:
			var t0 := Time.get_ticks_usec()
			await physics_frame
			await process_frame
			var ms := (Time.get_ticks_usec() - t0) / 1000.0
			if ms > worst:
				worst = ms
				when = i
		_ok(worst < 25.0 and m.fight.stage == n, "stage %d of the fight: longest frame %.1f ms (%d frames in)" % [m.fight.stage, worst, when])
	_ok(m._live_summons() <= 2 and m._live_summons() > 0, "%d of the guard answer the muster" % m._live_summons())
	m.ai_enabled = false
	m.target = null
	m._set_state(Mob.State.RETURN)
	await _frames(5)
	_ok(m.fight.stage == 1 and m.fight.hazards.live_count() == 0 and m._summons.is_empty() and m.rig.blown == Vector3.ZERO, "left alone: first stage again, no wind, no guard")
	print("ysolde_test: %d failed" % bad)
	OS.kill(OS.get_process_id())
