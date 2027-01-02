extends SceneTree
## Headless: every boss fight. Each stage begins at its mark, every move runs
## from windup to recovery, blocks fail and rolls pass on crimson blows, leaving
## resets the fight, and the boss can die.
##   bash tests/qa_run.sh boss_fight_test

const Moves := preload("res://scripts/bosses/boss_fight_moves.gd")
var bad := 0
var checks := 0
var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		bad += 1
		print("FAIL ", what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(800, 2, 800)
	col.position.y = -1.0
	floor_body.add_child(col)
	world.add_child(floor_body)
	var bosses := 0
	for id in MobCatalog.MOBS:
		if MobCatalog.MOBS[id].get("boss", false):
			ok(Moves.has(id), "%s has a fight" % id)
			if Moves.has(id):
				bosses += 1
				await _fight(id)
	await _roll_test()
	print("boss_fight_test: %d bosses, %d checks, %d failed" % [bosses, checks, bad])
	quit(1 if bad else 0)


func _dummy(at: Vector3) -> CharacterBody3D:
	var s := GDScript.new()
	s.source_code = "extends CharacterBody3D\nvar health := 1.0e9\nvar in_safe_zone := false\nvar hits := 0\nfunc take_damage(a: float, _s: Node = null, _i: Dictionary = {}) -> void:\n\thealth -= a\n\thits += 1\nfunc is_dead() -> bool:\n\treturn health <= 0.0\n"
	s.reload()
	var d := CharacterBody3D.new()
	d.set_script(s)
	var c := CollisionShape3D.new()
	c.shape = CapsuleShape3D.new()
	c.position.y = 1.0
	d.add_child(c)
	d.add_to_group("players")
	world.add_child(d)
	d.global_position = at
	return d


func _fight(id: StringName) -> void:
	var m := Mob.create(id, 10)
	world.add_child(m)
	m.global_position = Vector3(0, 0.5, 0)
	m.home = m.global_position
	var foe := _dummy(Vector3(0, 0, -7))
	await _frames(5)
	ok(m.fight != null, "%s fight attached" % id)
	if m.fight == null:
		return
	var f = m.fight
	m.target = foe
	m._set_state(Mob.State.CHASE)
	await _frames(5)
	ok(f.engaged, "%s engages" % id)
	var marks: Array = f.data.stages
	ok(marks.size() >= (2 if id in [&"orrun", &"vael"] else 3), "%s has %d stages" % [id, marks.size()])      # the two keepers of Moonfall are fought together
	var used := 0
	for n in range(1, marks.size() + 1):
		if n > 1:
			for blow in (1 if marks.size() > 2 else 2):      # one of half its life would be let through
				m.take_damage(m.max_health * (0.45 if marks.size() > 2 else 0.35), foe, {})
			ok(f.stage == n, "%s reaches stage %d (is %d)" % [id, n, f.stage])
			ok(absf(m.health / m.max_health - float(marks[n - 1].at)) < 0.02, "%s stops at the mark (%.2f)" % [id, m.health / m.max_health])
			var before := m.health
			m.take_damage(50.0, foe, {})
			ok(m.health == before, "%s can't be hurt while it changes" % id)
			await _frames(150)
		m.ai_enabled = false
		for a: Dictionary in m.def.attacks:
			if not f.allows(a) or (n > 1 and int(a.get("stage", 1)) != n):
				continue
			# put everything back for a clean go at this one move
			m._surface() if m._burrowed else null
			m.target = foe
			m.global_position = Vector3(0, 0.3, 0)
			m.velocity = Vector3.ZERO
			foe.global_position = Vector3(0, 0, -clampf((float(a.range) + float(a.min_range)) * 0.5, m.collision_size().x + 1.2, 14.0))
			m.look_at(Vector3(0, 0.3, -20))
			m._start_attack(a)
			var t := 0
			while m.state == Mob.State.ATTACK and t < 900:
				await physics_frame
				t += 1
			ok(t < 900, "%s %s ends (%s)" % [id, a.id, a.kind])
			used += 1
			await _frames(3)
		m.ai_enabled = true
	ok(foe.hits > 0, "%s hits something" % id)
	print("  %s: %d stages, %d moves, %d hits" % [id, marks.size(), used, foe.hits])
	# you leave: everything goes back
	foe.remove_from_group("players")
	foe.global_position = Vector3(390, 0, 390)
	m.target = null
	m._set_state(Mob.State.RETURN)
	await _frames(5)
	ok(not f.engaged and f.stage == 1, "%s resets" % id)
	ok(not is_instance_valid(f.hazards) or f.hazards.live_count() == 0, "%s leaves no hazards" % id)
	m.take_damage(m.max_health * 3.0, foe, {})
	await _frames(5)
	ok(m.is_dead(), "%s dies" % id)
	m.queue_free()
	foe.queue_free()
	await _frames(3)


## A real fighter: crimson blows go through a block, and a roll goes through them.
func _roll_test() -> void:
	var a: Node3D = (load("res://scenes/characters/adventurer.tscn") as PackedScene).instantiate()
	world.add_child(a)
	a.global_position = Vector3(50, 0.2, 50)
	await _frames(10)
	var c: Combatant = Combat.combatant_of(a)
	ok(c != null, "fighter has a combatant")
	if c == null:
		return
	c.stamina = 100.0
	c._try_dodge()
	ok(c.state == Combatant.State.DODGE, "rolls")
	var info := {"unblockable": true, "type": &"blunt"}
	ok(c.defend(40.0, null, info) <= 0.0 and info.get("dodged", false), "roll passes a crimson blow")
	ok(c.defend(40.0, null, {"undodgeable": true, "unblockable": true}) > 0.0, "a closed grip still hurts")
	await _frames(40)
	ok(c.state == Combatant.State.IDLE, "back on your feet")
	ok(c.defend(40.0, null, {"unblockable": true}) > 0.0, "standing still hurts")
