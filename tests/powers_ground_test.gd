extends "res://tests/skills_test.gd"
## The hero's powers mind the ground and what stands in the way (Cover, SkillAbilities.drag). Headless, about a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/powers_ground_test.gd
## Pulls on slopes up and down, over a brink, out of deep water; every power that hurts, in the open and at a wall.

const HURTS := {"shadow": ["umbral_grasp"], "life": ["rootgrasp", "spore_burst", "worldbloom"], "metal": ["quicksilver_charge", "shrapnel_burst"],
	"water": ["undertow", "tidal_lance", "riptide_deluge"], "dragon": ["ember_breath", "wingbeat", "wyrms_wrath"]}

var p: Adventurer
var sc: SkillCaster
var c: Combatant


func _run() -> void:
	for deg: float in [18.0, 30.0]:
		var k := tan(deg_to_rad(deg))
		await _pulls("%d degrees" % deg, func(_x: float, z: float) -> float: return z * k)
	await _pulls("rough ground", func(x: float, z: float) -> float: return sin(x * 0.7) * 0.3 + sin(z * 0.9) * 0.25)      # low enough to see over
	# A trench 8 m deep between the two: it stays on its side.
	await _pull("a trench", func(_x: float, z: float) -> float: return -8.0 if absf(z + 8.0) < 2.0 else 0.0, &"rimefang_wolf", -15.0, false)
	Adventurer.lake_at = func(_x: float, z: float) -> float: return 0.0 if z < -5.0 else -INF
	await _pull("a lake between", func(_x: float, z: float) -> float: return -3.0 * smoothstep(3.0, 1.0, absf(z + 8.0)), &"rimefang_wolf", -15.0, false)
	Adventurer.lake_at = Callable()
	for cls: String in HURTS:
		await _class_powers(cls)
	await _nova()
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


func _land(height: Callable) -> void:
	if world:
		world.queue_free()
		await process_frame
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var d := PackedFloat32Array()
	for z in 121:
		for x in 121:
			d.append(height.call(x - 60.0, z - 60.0))
	var h := HeightMapShape3D.new()
	h.map_width = 121
	h.map_depth = 121
	h.map_data = d
	_body(h, Vector3.ZERO)


func _body(shape: Shape3D, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	b.add_child(cs)
	b.position = at
	world.add_child(b)
	return b


func _hero(cls: String, y: float = 0.1) -> void:
	_learn_all(cls)
	p = _spawn_player(cls)
	for i in 3:
		await physics_frame
	p.global_position.y = y
	sc = p.get_node("SkillCaster")
	c = Combat.combatant_of(p)


func _pulls(what: String, height: Callable) -> void:
	for id: StringName in [&"mossling", &"rimefang_wolf", &"frostwisp"]:
		for z: float in [-15.0, 15.0]:
			await _pull(what, height, id, z, true)


func _pull(what: String, height: Callable, id: StringName, z: float, comes: bool) -> void:
	await _land(height)
	await _hero("water", height.call(0.0, 0.0) + 0.1)
	var m := Mob.create(id, 20)
	m.position = Vector3(0, height.call(0.0, z) + (3.0 if m.flying else 0.3), z)
	m.home = m.position
	m.ground_height = height
	world.add_child(m)
	m.max_health = 1e6
	m.health = 1e6
	for i in 40:
		await physics_frame
	c.lock_target = m
	c.mana = c.max_mana
	c._set_state(Combatant.State.IDLE)
	sc.reset_cooldown(&"water_undertow")
	var name := "%s, %s from %s" % [what, id, "uphill" if z > 0.0 else "downhill"]
	ok(sc.use_skill(&"water_undertow"), name + ": goes off")
	var low := INF
	var high := -INF
	var near := INF
	for i in 120:
		await physics_frame
		await process_frame
		var up: float = m.global_position.y - float(height.call(m.global_position.x, m.global_position.z))
		low = minf(low, up)
		high = maxf(high, up)
		if i < 24:
			near = minf(near, m.global_position.distance_to(p.global_position))
	if m.flying:
		ok(low > 0.3, name + ": never in the ground, %.1f to %.1f m over it" % [low, high])
	elif comes:
		ok(low > -0.3 and high < 0.5, name + ": on the ground all the way, %.2f to %.2f m" % [low, high])
	else:
		ok(low > -0.5 and near > 9.0, name + ": stays on its side, %.2f m, %.1f m off" % [low, near])
	if comes:
		ok(near < 4.5, name + ": it comes, %.1f m off" % near)
	print("     %s: %.2f to %.2f m over the ground, %.1f m off" % [name, low, high, near])


func _class_powers(cls: String) -> void:
	await _land(func(_x: float, _z: float) -> float: return 0.0)
	await _hero(cls)
	for n: Dictionary in SkillTreeData.learned_actives().filter(func(x: Dictionary) -> bool: return x.ability.id in HURTS[cls]):
		var open := await _power(n, false)
		var wall := await _power(n, true)
		ok(open.dealt > 1.0, "%s hurts in the open" % n.ability.id)
		ok(wall.dealt == 0.0 and wall.over == 0, "%s stops at a wall: %.1f, %d pulled through" % [n.ability.id, wall.dealt, wall.over])
		if n.ability.id == "undertow":
			ok(not wall.used and wall.paid == 0.0, "nobody in reach behind a wall costs no mana")
			ok(wall.why == "Something stands in the way.", "it says why: " + wall.why)


func _power(n: Dictionary, walled: bool) -> Dictionary:
	var ms := _mobs(3, 4.5)
	var b := BoxShape3D.new()
	b.size = Vector3(30, 4, 0.4)
	var w := _body(b, Vector3(0, 2, -2.4)) if walled else null
	await physics_frame
	await physics_frame
	p.global_position = Vector3(0, 0.1, 0)
	p.velocity = Vector3.ZERO
	p.rotation.y = 0.0
	c.lock_target = ms[1]
	c.mana = c.max_mana
	c.stamina = c.max_stamina
	c._set_state(Combatant.State.IDLE)
	sc.reset_cooldown(n.id)
	var had := 0.0
	for m: Mob in ms:
		had += m.health
	var mana := c.mana
	var used := sc.use_skill(n.id)
	var paid := mana - c.mana
	var why := SkillAbilities._why_none(sc, 20.0, "Nothing in reach.")
	for i in 150:
		await physics_frame
	var over := 0
	for m in ms:
		if is_instance_valid(m):
			had -= m.health
			over += int(walled and m.global_position.z > -2.4)
			m.queue_free()
	if w:
		w.queue_free()
	SkillRuntime.buffs.clear()
	SkillRuntime.state.clear()
	await physics_frame
	return {"used": used, "paid": paid, "why": why, "dealt": had, "over": over}


func _nova() -> void:
	await _land(func(_x: float, _z: float) -> float: return 0.0)
	await _hero("shadow")
	c.lock_target = null
	ok(SkillAbilities._why_none(sc, 20.0, "Nothing in reach.") == "Nothing in reach.", "with nobody there it says so")
	for walled in [false, true]:
		var ms := _mobs(1, 3.5)
		var b := BoxShape3D.new()
		b.size = Vector3(30, 4, 0.4)
		if walled:
			_body(b, Vector3(0, 2, -2.0))
		await physics_frame
		await physics_frame
		var had: float = ms[0].health
		c._release_spell({"spell": "nova", "mult": 1.0, "poise": 1.0, "radius": 5.0})
		ok((ms[0].health < had) != walled, "the staff's nova %s" % ("stops at a wall" if walled else "hurts in the open"))
		ms[0].queue_free()
		await physics_frame
