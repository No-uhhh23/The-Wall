extends SceneTree
## Skill trees and leveling, end to end, no rendering.
##   godot --headless --fixed-fps 60 --path . --script res://tests/skills_test.gd
## Checks every class tree (layout, requirements, abilities), the XP curve,
## milestone points, carried XP and homecoming, respec, then puts a real
## player in an arena for each class, learns the whole class tree and uses
## every ability on monsters, and tries the passive triggers.

const PLAYER := "res://scenes/characters/player.tscn"

var world: Node3D
var fails: Array[String] = []
var checks := 0


## Lily's herbcraft shares the Verdant tree and its ids.
func _tree(cls: String) -> String:
	return "life" if cls == "apothecary" else cls


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails.append(what)
		print("FAIL  " + what)


func _run() -> void:
	_check_data()
	_check_leveling()
	_make_world()
	for cls in ClassCatalog.IDS:
		await _class_arena(cls)
	await _check_passives()
	await _check_depth()
	print("\n==== %d checks, %d failed" % [checks, fails.size()])
	for f in fails:
		print("FAIL  " + f)
	quit(1 if fails.size() > 0 else 0)


# --- data ------------------------------------------------------------------------

func _check_data() -> void:
	var known_abilities := ["veilstep", "hollow_mark", "umbral_grasp", "total_eclipse", "sap_mend", "rootgrasp",
		"spore_burst", "worldbloom", "mirror_plate", "quicksilver_charge", "shrapnel_burst", "argent_colossus",
		"undertow", "tidal_lance", "rain_cleanse", "riptide_deluge", "ember_breath", "wingbeat", "war_roar", "wyrms_wrath"]
	var seen_abilities := {}
	for cls in ClassCatalog.IDS:
		PlayerChoice.class_id = cls
		var trees := SkillTreeData.trees()
		ok(trees.size() == 4, "%s: 4 trees" % cls)
		var t: Dictionary = trees[0]
		ok(t.get("is_class", false), "%s: class tree first" % cls)
		ok(t.nodes.size() == 22, "%s: 22 class skills (has %d)" % [cls, t.nodes.size()])
		var spots := {}
		var signs := {}
		var actives := 0
		for n in t.nodes:
			ok(SkillGlyph.has(n.id), "%s: %s has a picture" % [cls, n.id])
			ok(not signs.has(SkillGlyph.SIGNS.get(n.id)), "%s: %s has its own picture" % [cls, n.id])
			signs[SkillGlyph.SIGNS.get(n.id)] = true
			ok(not spots.has(n.pos), "%s: %s has its own spot" % [cls, n.id])
			spots[n.pos] = true
			ok(String(n.id).begins_with(_tree(cls) + "_"), "%s: id prefix %s" % [cls, n.id])
			for r in n.requires:
				ok(not SkillTreeData.get_node_info(r).is_empty(), "%s: %s requires known %s" % [cls, n.id, r])
				ok(int(SkillTreeData.get_node_info(r).pos.y) < int(n.pos.y), "%s: %s requires a row above" % [cls, n.id])
			if n.has("ability"):
				actives += 1
				ok(String(n.ability.id) in known_abilities, "%s: ability %s is implemented" % [cls, n.ability.id])
				seen_abilities[n.ability.id] = true
			if "{v}" in String(n.text):
				ok(float(n.per_rank) > 0.0, "%s: %s shows a number" % [cls, n.id])
		ok(actives == 4, "%s: 4 abilities (has %d)" % [cls, actives])
	ok(seen_abilities.size() == 20, "20 different abilities (%d)" % seen_abilities.size())
	for tr in SkillTreeData.TREES:
		ok(tr.nodes.size() == 14, "%s: 14 skills" % tr.id)
		ok(tr.nodes.filter(func(n): return n.get("kind", "") == "oath").size() == 3, "%s: 3 oaths" % tr.id)
		var spots := {}
		for n in tr.nodes:
			ok(not spots.has(n.pos), "%s has its own spot" % n.id)
			spots[n.pos] = true
			for r in n.requires:
				var up := SkillTreeData.get_node_info(r)
				ok(not up.is_empty() and int(up.pos.y) < int(n.pos.y), "%s requires %s above it" % [n.id, r])


# --- leveling ----------------------------------------------------------------------

func _check_leveling() -> void:
	PlayerChoice.class_id = "metal"
	PlayerData._start_fresh(0)
	SkillRuntime.mark_dirty()
	ok(PlayerData.level == 1 and PlayerData.skill_points == 1, "fresh: level 1, one point")
	ok(PlayerData.xp_needed(1) == 90, "90 XP to level 2 (%d)" % PlayerData.xp_needed(1))
	var total := 0
	for l in range(1, PlayerData.MAX_LEVEL):
		total += PlayerData.xp_needed(l)
	print("XP from 1 to 40: %d  (to 10: %d, to 20: %d)" % [total, _sum_to(10), _sum_to(20)])
	ok(total > 60000 and total < 140000, "whole climb is long but finite")
	PlayerData.add_xp(_sum_to(10))
	ok(PlayerData.level == 10, "level 10 after the XP for it (%d)" % PlayerData.level)
	ok(PlayerData.skill_points == 1 + 9 + 1, "points by 10 = 11 incl. milestone (%d)" % PlayerData.skill_points)
	# Carried XP.
	SkillRuntime.beyond = true
	var lvl := PlayerData.level
	PlayerData.add_xp(400, true)
	ok(PlayerData.carried_xp == 400 and PlayerData.level == lvl, "beyond: XP is carried, not banked")
	var lost := SkillRuntime.on_fell_beyond()
	ok(lost == 200 and PlayerData.carried_xp == 200, "dying keeps half (%d)" % PlayerData.carried_xp)
	var xp_before := PlayerData.xp
	PlayerData.bank_carried(1.0)
	ok(PlayerData.carried_xp == 0 and PlayerData.xp == xp_before + 200, "banked 200")
	PlayerData.add_xp(100, true)
	PlayerData.bank_carried(SkillRuntime.HOMECOMING_BONUS)
	ok(PlayerData.xp == xp_before + 200 + 125, "homecoming bonus +25%")
	SkillRuntime.beyond = false
	# Learn and respec.
	PlayerData.gold = 1000
	ok(PlayerData.learn(&"metal_riveted"), "learn a row-0 skill")
	ok(not PlayerData.learn(&"metal_unstoppable"), "keystone refused at level 10")
	ok(not PlayerData.learn(&"metal_colossus"), "ultimate refused without keystone")
	ok(PlayerData.respec() and PlayerData.points_spent() == 0 and PlayerData.gold == 1000, "first respec free")
	PlayerData.learn(&"metal_riveted")
	ok(PlayerData.respec() and PlayerData.gold == 1000 - 25 * PlayerData.level, "second respec costs gold")
	# Save round trip.
	PlayerData.learn(&"metal_riveted")
	PlayerData.learn(&"metal_mirror_plate")
	PlayerData.carried_xp = 33
	var d := PlayerData.to_dict()
	var back: Variant = str_to_var(var_to_str(d))
	PlayerData.from_dict(back)
	ok(PlayerData.rank_of(&"metal_riveted") == 1, "learned survives a save")
	ok(StringName(PlayerData.ability_slots[0]) == &"metal_mirror_plate", "ability bar survives a save")
	ok(PlayerData.carried_xp == 33, "carried XP survives a save")
	# Mirror Plate moved to level 1 (Dec 26): every older hero keeps what they had, and gets the right number back.
	for had: Dictionary in [{&"metal_riveted": 1}, {&"metal_riveted": 3}, {&"metal_riveted": 1, &"metal_mirror_plate": 1}, {&"metal_mirror_plate": 1}]:
		PlayerData._start_fresh(0)
		PlayerData.level = 5
		PlayerData.skill_points = 2
		PlayerData.learned = had.duplicate()
		var spent := PlayerData.points_spent()
		PlayerData.from_dict(str_to_var(var_to_str(PlayerData.to_dict())))
		var kept := had.keys().all(func(k: StringName) -> bool: return PlayerData.rank_of(k) == had[k])
		ok(kept and PlayerData.skill_points == 2 and PlayerData.respec() and PlayerData.skill_points == 2 + spent, "older hero with %s: kept, and %d points back" % [had, spent])
	PlayerData.from_dict(back)


func _sum_to(lvl: int) -> int:
	var s := 0
	for l in range(1, lvl):
		s += PlayerData.xp_needed(l)
	return s


# --- arena ------------------------------------------------------------------------------

func _make_world() -> void:
	world = Node3D.new()
	world.name = "Arena"
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	world.add_child(floor_body)


func _clear() -> void:
	for c in world.get_children():
		if c is StaticBody3D:
			continue
		c.queue_free()
	await physics_frame
	await physics_frame


func _spawn_player(cls: String) -> Adventurer:
	PlayerChoice.class_id = cls
	PlayerChoice.sex = "female"
	SkillRuntime.mark_dirty()
	var p: Adventurer = load(PLAYER).instantiate()
	world.add_child(p)
	p.global_position = Vector3(0, 0.1, 0)
	return p


func _mobs(count: int, dist: float = 4.0) -> Array:
	var out: Array = []
	for i in count:
		var m := Mob.create(&"mossling", 3)
		var a := -0.5 + float(i) * 0.5
		m.position = Vector3(sin(a) * dist, 0.5, -cos(a) * dist)
		m.home = m.position
		m.ai_enabled = false
		world.add_child(m)
		out.append(m)
	return out


func _learn_all(cls: String) -> void:
	PlayerChoice.class_id = cls
	PlayerData._start_fresh(0)
	PlayerData.add_xp(_sum_to(30))
	PlayerData.skill_points = 200
	for pass_ in 6:
		for n in SkillTreeData.trees()[0].nodes:
			while PlayerData.learn(n.id):
				pass
	var all_in := true
	for n in SkillTreeData.trees()[0].nodes:
		if PlayerData.rank_of(n.id) < int(n.max):
			all_in = false
			print("  not learned: %s (%s)" % [n.id, SkillTreeData.blocker(n.id)])
	ok(all_in, "%s: whole tree learnable at level 30" % cls)


func _class_arena(cls: String) -> void:
	await _clear()
	_learn_all(cls)
	var p := _spawn_player(cls)
	for i in 3:
		await physics_frame
	var sc := p.get_node_or_null("SkillCaster") as SkillCaster
	ok(sc != null, "%s: player has a SkillCaster" % cls)
	if sc == null:
		return
	var c := Combat.combatant_of(p)
	var h := Combat.health_of(p)
	ok(h.max_health > 100.0, "%s: level adds health (%.0f)" % [cls, h.max_health])
	var actives := SkillTreeData.learned_actives().filter(func(n): return String(n.id).begins_with(_tree(cls)))
	ok(actives.size() == 4, "%s: 4 actives learned" % cls)
	for n in actives:
		var mobs := _mobs(3, 4.5)
		await physics_frame
		await physics_frame
		p.global_position = Vector3(0, 0.1, 0)
		p.rotation.y = 0.0   # facing -Z, toward the mobs
		c.lock_target = mobs[1]
		c.mana = c.max_mana
		c.stamina = c.max_stamina
		c._set_state(Combatant.State.IDLE)
		sc.reset_cooldown(n.id)
		var hp_before := 0.0
		for m in mobs:
			hp_before += float(m.health)
		h.health = h.max_health * 0.5
		var used := sc.use_skill(n.id)
		ok(used, "%s: %s goes off" % [cls, n.ability.id])
		for i in 200:
			await physics_frame
		var hp_after := 0.0
		for m in mobs:
			if is_instance_valid(m):
				hp_after += float(m.health)
		var dmg := hp_before - hp_after
		var healed := h.health - h.max_health * 0.5
		print("  %-8s %-20s dealt %6.1f  healed %5.1f  cd %.0fs" % [cls, n.ability.id, dmg, healed, sc.cooldown_of(n.id)])
		var support: bool = String(n.ability.id) in ["sap_mend", "rain_cleanse", "mirror_plate", "total_eclipse", "argent_colossus", "war_roar", "hollow_mark", "veilstep", "war_roar"]
		if not support:
			ok(dmg > 0.0, "%s: %s hurts monsters" % [cls, n.ability.id])
		ok(sc.cooldown_left(n.id) > 0.0 or sc._charges(n.id) > 1, "%s: %s goes on cooldown" % [cls, n.ability.id])
		ok(not sc.use_skill(n.id) or sc._charges(n.id) > 1, "%s: %s can't be spammed" % [cls, n.ability.id])
		for m in mobs:
			if is_instance_valid(m):
				m.queue_free()
		SkillRuntime.buffs.clear()
		SkillRuntime.state.clear()
		await physics_frame
	p.queue_free()
	await physics_frame


func _check_passives() -> void:
	await _clear()
	# Thorns (Verdant) and Last Breath, as a level 30 player beyond the Wall.
	_learn_all("life")
	PlayerData.skill_points = 50
	for id in [&"wander_pack", &"wander_foot", &"wander_sense", &"wander_scavenge", &"wander_quiet", &"wander_last"]:
		PlayerData.learn(id)
	ok(SkillRuntime.has(&"wander_last"), "Last Breath learned")
	var p := _spawn_player("life")
	for i in 3:
		await physics_frame
	SkillRuntime.on_arrive(true)
	var m := _mobs(1, 2.0)[0] as Mob
	await physics_frame
	var h := Combat.health_of(p)
	var mhp := m.health
	var info := {"type": "slash"}
	Combat.deal_damage(m, p, 20.0, info)
	ok(m.health < mhp, "thorns hurt the attacker (%.1f -> %.1f)" % [mhp, m.health])
	h.health = 5.0
	SkillRuntime.state["old_growth_at"] = Combat.now_msec() + 999999
	Combat.deal_damage(m, p, 500.0, {"type": "slash"})
	ok(not h.dead and h.health <= 1.01, "Last Breath leaves you on 1 health (%.1f)" % h.health)
	Combat.deal_damage(m, p, 500.0, {"type": "slash"})
	ok(h.dead, "Last Breath only once per crossing")
	# Carried XP from a kill beyond the Wall.
	await _clear()
	_learn_all("metal")
	var p2 := _spawn_player("metal")
	for i in 3:
		await physics_frame
	SkillRuntime.on_arrive(true)
	var lvl := PlayerData.level
	var carried := PlayerData.carried_xp
	var m2 := _mobs(1, 2.0)[0] as Mob
	await physics_frame
	Combat.deal_damage(p2, m2, 9999.0, {"type": "slash"})
	ok(PlayerData.carried_xp > carried and PlayerData.level == lvl, "kills beyond the Wall are carried (%d)" % PlayerData.carried_xp)
	# Mirror Plate turns a blow back.
	SkillRuntime.state["mirror"] = {"charges": 3, "until": Combat.now_msec() + 3000, "full": false}
	var m3 := _mobs(1, 2.0)[0] as Mob
	await physics_frame
	var h2 := Combat.health_of(p2)
	var before := h2.health
	var mhp3 := m3.health
	Combat.deal_damage(m3, p2, 30.0, {"type": "slash"})
	ok(h2.health == before and m3.health < mhp3, "Mirror Plate reflects")
	# Stats follow learning: Riveted armour.
	var arm := h2.trait_armor
	PlayerData.respec()
	await physics_frame
	ok(h2.trait_armor < arm, "unlearning drops the armour (%.2f -> %.2f)" % [arm, h2.trait_armor])
	SkillRuntime.on_arrive(false)


# --- disciplines, oaths and mastery -----------------------------------------------------

func _check_depth() -> void:
	await _clear()
	const WM := preload("res://scripts/skills/weapon_mastery.gd")
	PlayerChoice.class_id = "metal"
	PlayerData._start_fresh(0)
	PlayerData.add_xp(_sum_to(30))
	PlayerData.skill_points = 60
	for id in [&"martial_edge", &"martial_weight", &"martial_riposte", &"martial_wake", &"martial_wake", &"martial_crossbow", &"martial_sunder",
			&"martial_flurry", &"martial_hold", &"martial_headsman", &"oath_unshielded",
			&"wander_pack", &"wander_foot", &"wander_haggle", &"wander_sense", &"wander_scavenge", &"wander_quiet", &"wander_last"]:
		ok(PlayerData.learn(id), "learn %s (%s)" % [id, SkillTreeData.blocker(id)])
	ok(not PlayerData.learn(&"oath_hoard"), "a second oath is refused: " + SkillTreeData.blocker(&"oath_hoard"))
	ok(absf(SkillRuntime.total("dmg_taken_pct") - 0.15) < 0.001, "the oath has its price")
	var p := _spawn_player("metal")
	for i in 3:
		await physics_frame
	# Shockwave: a heavy blow on one hurts its neighbour, and only once.
	var ms := _mobs(2, 2.0)
	await physics_frame
	var a := ms[0] as Mob
	var b := ms[1] as Mob
	b.global_position = a.global_position + Vector3(1.2, 0, 0)
	a.health = 5000.0
	a.max_health = 5000.0
	b.health = 5000.0
	b.max_health = 5000.0
	Combat.deal_damage(p, a, 100.0, {"type": "slash", "heavy": true})
	ok(b.health < 5000.0 and b.health > 4600.0, "follow through hits the neighbour (%.0f)" % b.health)
	# Headsman: the same blow on a dying target hurts more.
	seed(4)
	a.health = 5000.0
	var full := SkillRuntime.before_damage(p, a, 100.0, {"type": "slash", "crit": true})
	a.health = 1000.0
	var low := SkillRuntime.before_damage(p, a, 100.0, {"type": "slash", "crit": true})
	ok(low > full * 1.04, "headsman (%.1f then %.1f)" % [full, low])
	# Mastery grows with use, gives its techniques, survives a save.
	var c := Combat.combatant_of(p)
	var fam: String = WM.family_of(String(c.weapon.kind))
	ok(WM.points(fam) > 0, "practice counts with %s (%d)" % [fam, WM.points(fam)])
	ok(WM.rank(fam) == 0, "still rank 0")
	PlayerData.mastery[fam] = 109
	Combat.deal_damage(p, a, 10.0, {"type": "slash"})
	ok(WM.rank(fam) == 3, "rank 3 (%d)" % WM.rank(fam))
	ok(absf(SkillRuntime.total("dmg_weapon_pct") - 0.045) < 0.001, "rank 3 adds 4.5%")
	var sum := 0
	for n in WM.NEED:
		sum += n
	PlayerData.mastery[fam] = sum + 50
	ok(WM.rank(fam) == 10 and WM.mods_for(String(c.weapon.kind)).size() >= 2, "rank 10 has techniques")
	var d: Dictionary = str_to_var(var_to_str(PlayerData.to_dict()))
	PlayerData.from_dict(d)
	ok(WM.rank(fam) == 10 and SkillTreeData.sworn() == &"oath_unshielded", "mastery and oath survive a save")
	for f: String in WM.FAMILIES:
		ok((WM.FAMILIES[f].perks as Array).size() == 3, f + " has three techniques")
