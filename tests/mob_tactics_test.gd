extends SceneTree
## Monster fighting checks added Dec 18 (headless):
##   godot --headless --fixed-fps 60 --path . --script res://tests/mob_tactics_test.gd
## Detail pass, pack slots, combos, leap, line spikes, burrow, blink, summon,
## enrage, kiting, shields, elites (warded, volatile).

var failures: Array[String] = []
var world: Node3D

const DUMMY_SRC := """
extends CharacterBody3D
var health := 100000.0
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
	box.size = Vector3(800, 2, 800)
	col.shape = box
	col.position.y = -1.0
	floor_body.add_child(col)
	world.add_child(floor_body)

	await _test_detail()
	await _test_pack_slots()
	await _test_combo()
	await _test_leap()
	await _test_line()
	await _test_burrow()
	await _test_blink_and_kite()
	await _test_boss_enrage_summon()
	await _test_guard()
	await _test_elites()

	if failures.is_empty():
		print("MOB TACTICS TEST: PASS")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL: ", f)
		print("MOB TACTICS TEST: FAIL (%d)" % failures.size())
		quit(1)


func _check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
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
	c.shape = CapsuleShape3D.new()
	c.position.y = 1.0
	d.add_child(c)
	d.add_to_group("players")
	world.add_child(d)
	d.global_position = at
	return d


func _mob(id: StringName, at: Vector3, elite := "") -> Mob:
	var m := Mob.create(id, 1)
	m.elite = elite
	m.position = at
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	return m


func _clear() -> void:
	for n in world.get_children():
		if n is Mob or n.is_in_group("players") or n is MobProjectile:
			n.queue_free()
	await _frames(3)


func _meshes(n: Node) -> int:
	return n.find_children("*", "MeshInstance3D", true, false).size()


func _test_detail() -> void:
	for id: StringName in [&"thornback_boar", &"rimeclaw", &"gloomweaver", &"mire_serpent", &"bog_lurker", &"sunscar_vulture", &"glassblade_mantis", &"revenant_shieldbearer"]:
		var plain := MobRig.new()
		plain.setup(MobCatalog.get_def(id))
		if plain.sculpt != null:
			# A sculpted body is one mesh that already carries its detail.
			var tris := 0
			for mi: MeshInstance3D in plain.find_children("*", "MeshInstance3D", true, false):
				tris += mi.mesh.get_faces().size() / 3
			_check(tris > 4000, "%s: sculpted body is detailed (%d triangles)" % [id, tris])
			plain.free()
			continue
		var before := _meshes(plain)
		MobDetail.dress(plain)
		var after := _meshes(plain)
		_check(after > before, "%s: detail pass adds parts (%d -> %d)" % [id, before, after])
		plain.free()
	var sb := _mob(&"revenant_shieldbearer", Vector3(0, 0.3, 0))
	await _frames(2)
	_check(sb.rig.pivots.has("shield"), "shieldbearer carries a shield")
	await _clear()


func _test_pack_slots() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var pack: Array = []
	for i in 5:
		var a := TAU * i / 5.0
		pack.append(_mob(&"hollow_stalker", Vector3(cos(a) * 9.0, 0.3, sin(a) * 9.0)))
	var most := 0
	var circled := false
	for f in 60 * 10:
		await physics_frame
		var n := 0
		for m: Mob in pack:
			if is_instance_valid(m) and m.state == Mob.State.ATTACK:
				n += 1
			if is_instance_valid(m) and m.state == Mob.State.CHASE and m._circle_t > 0.0:
				circled = true
		most = maxi(most, n)
	_check(p.hits > 0, "pack hurt the player (%d hits)" % p.hits)
	_check(most <= Mob.MAX_ENGAGED + 1, "no more than %d of the pack swing at once (saw %d)" % [Mob.MAX_ENGAGED + 1, most])
	_check(circled, "the rest of the pack circled, waiting for an opening")
	await _clear()


func _test_combo() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var m := _mob(&"glassblade_mantis", Vector3(0, 0.3, -2.6))
	m.target = p
	m._rng.seed = 7
	var seen := {}
	var chained := false
	var last := ""
	for f in 60 * 8:
		await physics_frame
		if m.state == Mob.State.ATTACK and not m._attack.is_empty():
			var id := String(m._attack.id)
			seen[id] = true
			if last == "scythe" and id == "scythe2":
				chained = true
			last = id
	_check(chained, "mantis chains scythe into scythe2 (saw %s)" % str(seen.keys()))
	await _clear()


func _test_leap() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var m := _mob(&"bramble_bear", Vector3(0, 0.3, -9.0))
	await _frames(2)
	m.target = p
	m.ai_enabled = false
	m.look_at(Vector3(0, m.global_position.y, 0), Vector3.UP)
	m._start_attack(m._attack_by_id("pounce"))
	var start := m.global_position
	var a: Dictionary = m._attack
	await _frames(int((a.windup + a.strike + a.hold + a.recover) * 60.0) + 10)
	_check(m.global_position.distance_to(start) > 5.0, "bear's pounce carries it (%.1f m)" % m.global_position.distance_to(start))
	_check(p.hits > 0, "bear's pounce lands on the player")
	await _clear()


func _test_line() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var m := _mob(&"barkhide_treant", Vector3(0, 0.3, -9.0))
	await _frames(2)
	m.target = p
	m.ai_enabled = false
	m.look_at(Vector3(0, m.global_position.y, 0), Vector3.UP)
	m._start_attack(m._attack_by_id("roots"))
	await _frames(90)
	_check(p.hits == 1, "root line reaches the player 9 m away, once (hits %d)" % p.hits)
	await _clear()


func _test_burrow() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var m := _mob(&"dunecarver", Vector3(0, 0.3, -14.0))
	await _frames(2)
	m.target = p
	m.ai_enabled = false
	m._start_attack(m._attack_by_id("burrow"))
	var was_under := false
	var untouchable := false
	var up_at := INF      # how far off it came up; after its blow it steps back
	for f in 60 * 6:
		await physics_frame
		if was_under and not m._burrowed and up_at == INF:
			up_at = m.global_position.distance_to(p.global_position)
		if m._burrowed:
			was_under = true
			untouchable = not m.is_in_group("damageable") and m.collision_layer == 0
	_check(was_under and untouchable, "dunecarver goes under and can't be hit there")
	_check(not m._burrowed and m.is_in_group("damageable"), "dunecarver surfaces")
	_check(up_at < 2.5, "surfaced next to the player (%.1f m)" % up_at)
	_check(p.hits > 0, "eruption hurt the player")
	await _clear()


func _test_blink_and_kite() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var w := _mob(&"fen_witch", Vector3(0, 0.3, -3.0))
	await _frames(2)
	w.target = p
	w._set_state(Mob.State.CHASE)
	w._cooldowns = {"hex": 99.0, "slip": 99.0, "mire": 99.0}
	var d0 := w.global_position.distance_to(p.global_position)
	await _frames(60)
	_check(w.global_position.distance_to(p.global_position) > d0 + 1.5, "fen witch backs off to her range (%.1f -> %.1f m)" % [d0, w.global_position.distance_to(p.global_position)])
	w._cooldowns = {"hex": 99.0, "mire": 99.0}
	w.ai_enabled = false
	w._start_attack(w._attack_by_id("slip"))
	await _frames(int(0.45 * 60.0) + 2)
	_check(w.global_position.distance_to(p.global_position) < 5.0, "fen witch blinks next to the player")
	await _frames(60)
	_check(String(w._attack.get("id", "")) == "rake" or p.hits > 0, "and rakes straight after")
	await _clear()


func _test_boss_enrage_summon() -> void:
	var p := _dummy(Vector3(0, 0, 0))
	var b := _mob(&"rootwarden", Vector3(0, 0.3, -12.0))
	await _frames(2)
	b.target = p
	b.take_damage(b.max_health * 0.65, p, {})
	_check(b.enraged, "boss enrages below 40%")
	b.ai_enabled = false
	await _frames(80)
	b._start_attack(b._attack_by_id("call"))
	await _frames(90)
	var adds := 0
	for n in world.get_children():
		if n is Mob and (n as Mob).mob_id == &"thornkin":
			adds += 1
	_check(adds >= 2, "rootwarden calls up thornkin (%d)" % adds)
	_check(b._live_summons() == adds, "and keeps count of them")
	await _clear()


func _test_guard() -> void:
	var front := _dummy(Vector3(0, 0, -3.0))
	var sb := _mob(&"revenant_shieldbearer", Vector3(0, 0.3, 0))
	await _frames(2)
	sb.ai_enabled = false
	sb.look_at(Vector3(0, sb.global_position.y, -3.0), Vector3.UP)
	var info := {}
	var mf := sb.incoming_damage_mult(front, info)
	_check(mf < 0.5 and info.get("guarded", false), "shield blocks from the front (x%.2f)" % mf)
	front.global_position = Vector3(0, 0, 3.0)
	_check(is_equal_approx(sb.incoming_damage_mult(front, {}), 1.0), "but not from behind")
	_check(is_equal_approx(sb.incoming_damage_mult(Node3D.new(), {"unblockable": true}), 1.0), "nor unblockable blows")
	await _clear()


func _test_elites() -> void:
	var plain := _mob(&"thornback_boar", Vector3(-6, 0.3, -20))
	var w := _mob(&"thornback_boar", Vector3(6, 0.3, -20), "warded")
	await _frames(2)
	_check(w.max_health > plain.max_health * 1.8, "elite is tougher (%.0f vs %.0f)" % [w.max_health, plain.max_health])
	_check(w.display_name.begins_with("Warded"), "elite is named for its affix")
	_check(w.get_node_or_null("EliteAura") != null, "elite has an aura")
	var hp := w.health
	w.take_damage(w.max_health * 0.1, null, {})
	_check(is_equal_approx(w.health, hp), "ward soaks the first blows")
	w.take_damage(w.max_health * 0.5, null, {})
	_check(w.health < hp and w.state == Mob.State.STAGGER, "breaking the ward staggers it")
	await _clear()
	var p := _dummy(Vector3(0, 0, 0))
	var v := _mob(&"thornback_boar", Vector3(0, 0.3, -2.0), "volatile")
	await _frames(2)
	v.ai_enabled = false
	v.corpse_time = 0.2
	v.take_damage(v.max_health * 3.0, null, {})
	var hits0: int = p.hits
	await _frames(100)
	_check(p.hits > hits0, "volatile elite bursts after death and hurts nearby")
	await _frames(240)
	_check(not is_instance_valid(v), "and its corpse still goes away")
	await _clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var n := 0
	for i in 2000:
		if MobSpawner.roll_elite(rng, 10, 0.0) != "":
			n += 1
	_check(n > 60 and n < 300, "about one in ten spawns is an elite (%d / 2000)" % n)
