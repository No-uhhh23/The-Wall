extends SceneTree
## Monster checks (runs headless):
##   godot --headless --path . --script res://tests/mob_test.gd
## 1. Every mob in MobCatalog builds, plays every attack, gets hit and dies.
## 2. A hostile mob notices a stand-in player, chases it and hurts it.
## 3. A passive mob ignores the player until hit, then fights back.
## 4. Mobs ignore a player standing in a safe zone.

var failures: Array[String] = []
var world: Node3D

const DUMMY_SRC := """
extends CharacterBody3D
var health := 1000.0
var in_safe_zone := false
var hits := 0
func take_damage(amount: float, _source: Node = null, _info: Dictionary = {}) -> void:
	health -= amount
	hits += 1
func is_dead() -> bool:
	return health <= 0.0
"""


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 2, 600)
	col.shape = box
	col.position.y = -1.0
	floor_body.add_child(col)
	world.add_child(floor_body)

	await _test_every_mob()
	await _test_chase_and_hurt()
	await _test_passive()
	await _test_safe_zone()

	if failures.is_empty():
		print("MOB TEST: PASS (%d monsters)" % MobCatalog.ids().size())
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		print("MOB TEST: FAIL (%d)" % failures.size())
		quit(1)


func _check(ok: bool, what: String) -> void:
	if not ok:
		failures.append(what)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _dummy(at: Vector3) -> CharacterBody3D:
	var s := GDScript.new()
	s.source_code = DUMMY_SRC
	s.reload()
	var d := CharacterBody3D.new()
	d.set_script(s)
	var c := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	c.shape = cap
	c.position.y = 1.0
	d.add_child(c)
	d.add_to_group("players")
	world.add_child(d)
	d.global_position = at
	return d


func _test_every_mob() -> void:
	var x := -200.0
	for id: StringName in MobCatalog.ids():
		var m := Mob.create(id, 1)
		m.ai_enabled = false
		m.position = Vector3(x, 0.3, -200)
		x += 22.0
		world.add_child(m)
		await _frames(2)
		_check(m.rig != null and m.rig.get_child_count() > 0, "%s: rig built" % id)
		_check(m.max_health > 0.0 and m.health == m.max_health, "%s: health set" % id)
		_check(m.is_in_group("mobs") and m.is_in_group("damageable"), "%s: groups" % id)
		_check(m.rig.mouth != null, "%s: has a mouth point" % id)
		for i in m.def.attacks.size():
			m.preview_attack(i)
			var a: Dictionary = m.def.attacks[i]
			var total: float = a.windup + a.strike + a.hold + a.recover
			_check(m.state == Mob.State.ATTACK, "%s: attack %s started" % [id, a.id])
			await _frames(int(total * 60.0) + 12)
			_check(m.state != Mob.State.ATTACK, "%s: attack %s finished" % [id, a.id])
		m.preview_alert()
		await _frames(30)
		var got := [0.0]
		m.damaged.connect(func(a: float, _s: Node) -> void: got[0] += a)
		m.take_damage(5.0, null, {"knockback": Vector3(1, 0, 0)})
		_check(got[0] == 5.0 and m.health == m.max_health - 5.0, "%s: takes damage" % id)
		var died := [false]
		m.died.connect(func(_m: Mob) -> void: died[0] = true)
		m.corpse_time = 0.2
		m.take_damage(m.max_health * 2.0, null, {})
		_check(died[0] and m.is_dead(), "%s: dies" % id)
		_check(m.roll_loot() is Array, "%s: loot rolls" % id)
		await _frames(int((0.2 + 2.8) * 60.0))
		if MobCatalog.MOBS[id].get("yields", false):      # a hidden mount gives in and waits for you
			_check(is_instance_valid(m) and m.poses.lie > 0.9, "%s: lies down, stays" % id)
			m.free()
			continue
		_check(not is_instance_valid(m), "%s: corpse removed" % id)
	print("  every mob: built, attacked, hit, died")


func _test_chase_and_hurt() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var m := Mob.create(&"hollow_stalker", 1)
	m.position = Vector3(14, 0.3, 0)
	world.add_child(m)
	var saw_alert := false
	var saw_chase := false
	for i in 60 * 12:
		await physics_frame
		saw_alert = saw_alert or m.state == Mob.State.ALERT
		saw_chase = saw_chase or m.state == Mob.State.CHASE
		if p.hits > 0:
			break
	_check(saw_alert, "stalker noticed the player")
	_check(saw_chase, "stalker chased the player")
	_check(p.hits > 0 and p.health < 1000.0, "stalker hurt the player (hits %d)" % p.hits)
	# Ranged: a frostwisp should shoot.
	var w := Mob.create(&"frostwisp", 1)
	w.position = Vector3(-14, 3.5, 0)
	w.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(w)
	var before: int = p.hits
	for i in 60 * 12:
		await physics_frame
		if p.hits > before:
			break
	_check(p.hits > before, "frostwisp hit the player from range")
	m.queue_free()
	w.queue_free()
	p.queue_free()
	await _frames(2)
	print("  chase and hurt: ok")


func _test_passive() -> void:
	var p := _dummy(Vector3(100, 0, 0))
	var m := Mob.create(&"mossling", 1)
	m.position = Vector3(104, 0.3, 0)
	world.add_child(m)
	await _frames(120)
	_check(m.target == null, "mossling stays calm next to a player")
	m.take_damage(3.0, p, {})
	await _frames(10)
	_check(m.target == p and m.state in [Mob.State.CHASE, Mob.State.ATTACK], "mossling fights back when hit")
	m.queue_free()
	p.queue_free()
	await _frames(2)
	print("  passive: ok")


func _test_safe_zone() -> void:
	var p := _dummy(Vector3(-100, 0, 50))
	p.in_safe_zone = true
	var m := Mob.create(&"cinder_imp", 1)
	m.position = Vector3(-96, 0.3, 50)
	world.add_child(m)
	await _frames(180)
	_check(m.target == null and p.hits == 0, "imp ignores a player in a safe zone")
	m.queue_free()
	p.queue_free()
	await _frames(2)
	print("  safe zone: ok")
