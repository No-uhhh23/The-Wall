extends "res://tests/from_above_test.gd"
## Powers used from the air: each one that hurts either reaches its foe or is kept, free of charge ("Too high up.").
## And the lance from above wins no free fights. Headless, about 2 minutes:
##   godot --headless --fixed-fps 60 --path . --script res://tests/powers_from_air_test.gd

const HURTS := {
	"dragon": ["ember_breath", "wingbeat", "wyrms_wrath"], "shadow": ["umbral_grasp"], "life": ["rootgrasp", "spore_burst", "worldbloom"],
	"metal": ["quicksilver_charge", "shrapnel_burst"], "water": ["undertow", "tidal_lance", "riptide_deluge"],
}
const REACH := {"spore_burst": 14.0, "tidal_lance": 14.0, "undertow": 14.0}      # these strike down that far


func _run() -> void:
	_make_world()
	for cls: String in HURTS:
		_learn_all(cls)
		for n: Dictionary in SkillTreeData.learned_actives().filter(func(d: Dictionary) -> bool: return String(d.ability.id) in HURTS[cls]):
			var id := String(n.ability.id)
			for up: float in [0.0, 2.5, 14.0, 30.0]:
				var r := await _cast(cls, n, up, Vector3(0, 0.3, -5))
				if up < 4.0:
					ok(r.used and r.hurt > 0.0, "%s %.1f m up hurts: %.0f" % [id, up, r.hurt])
				elif r.used:
					ok(r.hurt > 0.0 and up <= REACH.get(id, 0.0), "%s %.0f m up hurts: %.0f" % [id, up, r.hurt])
				else:
					ok(absf(r.paid) < 1.0 and r.wait < 0.05 and not REACH.get(id, 0.0) >= up, "%s %.0f m up is kept and costs nothing (%.0f paid, %.1f s)" % [id, up, r.paid, r.wait])
	# On foot, off a ledge or in a jump, the two leaps carry the hero, foe or none.
	for e: Array in [["dragon", "wingbeat"], ["metal", "quicksilver_charge"]]:
		_learn_all(e[0])
		var leap: Dictionary = SkillTreeData.learned_actives().filter(func(d: Dictionary) -> bool: return d.ability.id == e[1])[0]
		var r := await _cast(e[0], leap, 6.0, Vector3(0, 0.3, 60), false)
		ok(r.used and r.went > 3.0, "%s on foot in the air carries you %.0f m" % [e[1], r.went])
		# From one roof, 8 m up, to the next, 7 m of air between, used in mid-jump.
		for z: float in [3.0, -11.0]:
			var roof := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			cs.shape = BoxShape3D.new()
			(cs.shape as BoxShape3D).size = Vector3(8, 8, 7)
			roof.add_child(cs)
			world.add_child(roof)
			roof.add_to_group("roofs")
			roof.position = Vector3(0, 4, z)
		await _hunt(&"rimefang_wolf")
		PlayerChoice.class_id = e[0]
		SkillRuntime.mark_dirty()
		m.queue_free()
		p.global_position = Vector3(0, 9.2, -1.2)
		p.velocity = Vector3(0, 1.0, -3.0)
		var hero := p as Adventurer
		hero.move_intent = Vector3.FORWARD
		Combat.combatant_of(p).mana = 500.0
		(p.find_children("*", "SkillCaster", true, false)[0] as SkillCaster).use_skill(leap.id)
		var landed := false
		for i in 90:
			await physics_frame
			if i > 5 and hero.is_on_floor():
				landed = true
				hero.move_intent = Vector3.ZERO
		ok(landed and p.global_position.y > 7.5 and p.global_position.z < -7.5, "%s in mid-jump reaches the next roof: %s" % [e[1], p.global_position])
		get_nodes_in_group("roofs").map(func(n: Node) -> void: n.free())
	# With somebody beside you up there they work.
	_learn_all("shadow")
	var grasp: Dictionary = SkillTreeData.learned_actives().filter(func(d: Dictionary) -> bool: return d.ability.id == "umbral_grasp")[0]
	var beside := await _cast("shadow", grasp, 14.0, Vector3(0, 14.0, -3))
	ok(beside.used and beside.hurt > 0.0, "a foe in the air beside you is in reach: %.0f" % beside.hurt)
	# Nobody locked on: the aim stays level on the ground, whatever lies behind the foe, and goes down from up high.
	await _hunt(&"rimefang_wolf")
	var who := Combat.combatant_of(p)
	var caster: SkillCaster = p.find_children("*", "SkillCaster", true, false)[0]
	who.lock_target = null
	for e: Array in [[Vector3(0, 90, -280), 0.0, true, "into the sky"], [Vector3(0, -20, -120), 0.0, true, "at a far valley"], [Vector3(0, 6, -12), 0.0, true, "at a wall behind"],
			[Vector3(0, 0, -10), 0.0, true, "at the ground"], [Vector3(0, 0, -10), 14.0, false, "down from 14 m"]]:
		p.global_position = Vector3(0, e[1] + 0.05, 0)
		who.aim_point = e[0]
		ok((absf(SkillAbilities.aim_dir_steep(caster).y) < 0.001) == e[2], "without a lock, looking %s: %s" % [e[3], "level" if e[2] else "down"])
	# A foe up a slope: the level way runs into the ground, so the lance follows the slope, with and without a lock.
	var hill := StaticBody3D.new()
	var slope := CollisionShape3D.new()
	slope.shape = BoxShape3D.new()
	(slope.shape as BoxShape3D).size = Vector3(20, 2, 40)
	hill.add_child(slope)
	world.add_child(hill)
	hill.rotation.x = deg_to_rad(17.0)
	hill.position = Vector3(0, tan(deg_to_rad(17.0)) * 20.0 - 1.0 / cos(deg_to_rad(17.0)), -20)
	for lock: bool in [true, false]:
		p.global_position = Vector3(0, 0.05, 0)
		m.ai_enabled = false
		m.global_position = Vector3(0, tan(deg_to_rad(17.0)) * 9.0 + 0.1, -9)
		for i in 5:
			await physics_frame
		who.lock_target = m if lock else null
		who.aim_point = Combat.aim_point_of(m)
		var level := SkillAbilities._lance_foes(caster, caster.aim_dir()).has(m)
		ok(not level and SkillAbilities._lance_foes(caster, SkillAbilities.aim_dir_steep(caster)).has(m), "a wolf 9 m off up a slope is in the lance's way, %s" % ("locked on" if lock else "without a lock"))
	hill.free()
	# A hump that leaves only the locked foe's head free: the lance goes for the head.
	var bump := StaticBody3D.new()
	var lump := CollisionShape3D.new()
	lump.shape = BoxShape3D.new()
	(lump.shape as BoxShape3D).size = Vector3(6, 4, 0.4)
	bump.add_child(lump)
	world.add_child(bump)
	p.global_position = Vector3(0, 0.05, 0)
	m.global_position = Vector3(0, 1.0, -9)
	who.lock_target = m
	var eye := p.global_position.y + 1.3
	var at_middle := lerpf(eye, Combat.aim_point_of(m).y, 1.0 / 3.0)
	var at_head := lerpf(eye, m.global_position.y + load("res://scripts/combat/cover.gd").head_height(m), 1.0 / 3.0)
	bump.position = Vector3(0, (at_middle + at_head) / 2.0 - 2.0, -3)
	await physics_frame
	await physics_frame
	m.global_position = Vector3(0, 1.0, -9)
	ok(SkillAbilities._lance_foes(caster, SkillAbilities.aim_dir_steep(caster)).has(m), "a wolf of which only the head shows is hit")
	bump.position.y += 3.0
	await physics_frame
	await physics_frame
	ok(not SkillAbilities._lance_foes(caster, SkillAbilities.aim_dir_steep(caster)).has(m), "a wolf wholly behind the hump is not")
	bump.free()
	# The lance again and again from above: as with arrows the wolf leaves and heals.
	_learn_all("water")
	var lance: Dictionary = SkillTreeData.learned_actives().filter(func(d: Dictionary) -> bool: return d.ability.id == "tidal_lance")[0]
	await _hunt(&"rimefang_wolf")
	PlayerChoice.class_id = "water"
	SkillRuntime.mark_dirty()
	var sc: SkillCaster = p.find_children("*", "SkillCaster", true, false)[0]
	var c := Combat.combatant_of(p)
	var hits := 0
	for i in 1800:
		p.global_position = Vector3(0, 14, 0)
		p.velocity = Vector3.ZERO
		c.mana = 500.0
		c.lock_target = m if _far() < 60.0 else null
		if i % 60 == 0 and c.lock_target:
			sc.reset_cooldown(lance.id)
			var had := m.health
			sc.use_skill(lance.id)
			hits += int(m.health < had)
		await physics_frame
	ok(hits >= 1 and _far() > 45.0 and m.health > m.max_health * 0.95, "the lance from above: %d hits, then it is %.0f m off with %.0f %% health" % [hits, _far(), 100.0 * m.health / m.max_health])
	print("RESULT %d checks, %d failed" % [checks, fails.size()])
	OS.kill(OS.get_process_id())


## Casts at a wolf at `where` from `up` metres.
func _cast(cls: String, n: Dictionary, up: float, where: Vector3, rides := true) -> Dictionary:
	await _clear()
	p = _spawn_player(cls)
	await physics_frame
	for part: String in ["PlayerCombatInput", "PlayerController"]:
		p.get_node(part).process_mode = Node.PROCESS_MODE_DISABLED
	var c := Combat.combatant_of(p)
	var sc: SkillCaster = p.find_children("*", "SkillCaster", true, false)[0]
	Combat.health_of(p).max_health = 9e5
	Combat.health_of(p).health = 9e5
	m = Mob.create(&"rimefang_wolf", 12)
	m.position = where
	m.home = where
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	await physics_frame
	m.max_health = 9e5
	m.health = 9e5
	m.ai_enabled = false
	c.mana = 500.0
	c.stamina = 90.0
	c.lock_target = m
	var hold := func() -> void:
		if up > 0.0:
			p.velocity.y = 0.0
			p.gravity_scale = 0.0
		if where.y > 1.0:
			m.global_position = where
	p.global_position = Vector3(0, up + 0.05, 0)
	p.velocity = Vector3.ZERO
	hold.call()
	await physics_frame
	var had := Vector2(c.mana, c.stamina)
	sc.reset_cooldown(n.id)
	var seat := Node3D.new()
	if up > 4.0 and rides:      # for the asking only: a real griffin is in overnight/tools/griffin_powers.gd
		(p as Adventurer).mount = seat
	var used := sc.use_skill(n.id)
	(p as Adventurer).mount = null
	seat.free()
	var paid := had.x - c.mana + had.y - c.stamina
	var wait := sc.cooldown_left(n.id)
	for i in 180:
		hold.call()
		await physics_frame
	return {"used": used, "went": Vector2(p.global_position.x, p.global_position.z).length(), "paid": paid, "wait": wait, "hurt": 9e5 - m.health}
