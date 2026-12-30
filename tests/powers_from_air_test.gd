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
