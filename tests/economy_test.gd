extends SceneTree
## Headless check of the economy (EconomyBalance): monster level bands, what a
## kill really pays through the game's own code (Mob.roll_loot, item values,
## EconomyBalance.kill_gold/kill_xp), boss relic odds, prices of land and rent,
## and who is likely to betray you.
##
##   godot --headless --path . --script res://tests/economy_test.gd
##   ... -- --dump   also writes user://economy_dump.json for tools/economy_sim.py

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


## Mobs set themselves up in _ready, so they go into the tree for a moment.
func _spawn(id: StringName, lvl: int) -> Mob:
	var m := Mob.create(id, lvl)
	m.set_physics_process(false)
	m.set_process(false)
	root.add_child(m)
	return m


func _run() -> void:
	await process_frame
	PlayerData.level = 1
	_levels()
	_kill_rewards()
	_who_pays_how()
	_relics()
	_chests()
	_prices()
	_people()
	if "--dump" in OS.get_cmdline_user_args():
		_dump()
	print("RESULT economy: %d/%d checks passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)


func _levels() -> void:
	ok(EconomyBalance.mob_level(0.0, 1) == 1, "level 1 player at the first gate meets level 1")
	var gate: Vector2 = BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].xz
	ok(EconomyBalance.zone_t(gate) == 0.0, "the first gate is zone 0")
	ok(EconomyBalance.mob_level(EconomyBalance.zone_t(gate), 1, 1) <= 2, "nothing above level 2 waits at the first gate")
	ok(EconomyBalance.mob_level(0.0, 30) == 12, "the first band caps at 12")
	ok(EconomyBalance.mob_level(1.0, 1) == 13, "the farthest lands never drops below 13")
	ok(EconomyBalance.mob_level(1.0, 40) == 40, "the farthest lands reach 40")
	ok(EconomyBalance.boss_level(0.0, 1) == EconomyBalance.BOSS_MIN, "bosses are at least level %d" % EconomyBalance.BOSS_MIN)
	var last := 0
	for i in 11:
		var c := EconomyBalance.zone_cap(i / 10.0)
		ok(c >= last and EconomyBalance.zone_floor(i / 10.0) <= c, "bands rise with distance (%.1f)" % (i / 10.0))
		last = c
	var m := _spawn(&"thornback_boar", 20)
	ok(is_equal_approx(m.max_health, 70.0 * EconomyBalance.mob_hp_mult(20)), "level 20 boar health %.0f" % m.max_health)
	m.free()
	for g in [1, 8, 16, 25, 34, 40]:
		print("  gear tier for level %d: %d" % [g, EconomyBalance.gear_tier_for_level(g)])


## Average gold + sell value of parts per kill, through the real roll.
func _kill_value(level: int, rolls := 60) -> Dictionary:
	var gold := 0.0
	var parts := 0.0
	var gear := 0.0
	var xp := 0.0
	var n := 0
	PlayerData.first_find = true      # that one is a gift, not a wage
	var missing := {}
	for id in MobCatalog.MOBS:
		var d: Dictionary = MobCatalog.MOBS[id]
		if d.get("boss", false) or d.get("garrison", false):
			continue
		var m := _spawn(id, level)
		m._rng.seed = 7      # the same throws in every run
		seed(7)
		for r in rolls:
			gold += EconomyBalance.kill_gold(m)
			for e in m.roll_loot():
				var it := PlayerData.item(StringName(e.id))
				var v := int(it.get("value", 0))
				if v <= 0:
					missing[e.id] = true
					v = Combat.MONSTER_LOOT_VALUE
				parts += v * int(e.count) * 0.85
			for i in 10:                  # rare and dear: more rolls for a steady number
				gear += int(PlayerData.item(GearFinds.on_kill(m, m._rng)).get("value", 0)) * 0.085
			xp += EconomyBalance.kill_xp(m.max_health, false)
			n += 1
		m.free()
	return {"gold": gold / n, "parts": parts / n, "gear": gear / n, "xp": xp / n, "missing": missing.keys()}


func _kill_rewards() -> void:
	print("  per kill (regular monsters, parts sold at ~85%):")
	var prev := 0.0
	for lvl in [1, 10, 20, 30, 40]:
		var k := _kill_value(lvl)
		var total: float = k.gold + k.parts + k.gear
		ok(k.gear < total * 0.11, "weapons and armour are about a tenth of what a level %d kill pays (%.1f of %.1f)" % [lvl, k.gear, total])
		print("    level %2d: gold %5.1f  parts %5.1f  gear %4.1f  = %5.1f   xp %5.1f   (~%d a run of 18 kills)" % [lvl, k.gold, k.parts, k.gear, total, k.xp, int(total * 18)])
		ok(total > prev, "kills pay more at level %d" % lvl)
		prev = total
		if lvl == 1:
			# Up to 18 since Dec 30: every kill leaves a part, no gold. The average is over all kinds; the ones a
			# level 1 hero really meets have the cheapest parts.
			ok(total >= 4.0 and total <= 18.0, "a level 1 kill pays 4-18 gold of value (%.1f)" % total)
			if not k.missing.is_empty():
				print("  NOTE: monster parts without an item entry yet (sell at %d): %s" % [Combat.MONSTER_LOOT_VALUE, ", ".join(k.missing)])
		if lvl == 40:
			ok(total >= 15.0 and total <= 45.0, "a level 40 kill pays 15-45 gold of value (%.1f)" % total)


## Hides from beasts, gold from people: what falls, and what the Creatures page says falls.
func _who_pays_how() -> void:
	for id: StringName in EconomyBalance.PURSES:
		ok(MobCatalog.MOBS.has(id), "%s, who carries gold, exists" % id)
	for id: StringName in MobCatalog.MOBS:
		if EconomyBalance.has_purse(id):
			continue
		var m := _spawn(id, 30)
		var gold := 0
		var coins := false
		for i in 400:
			gold += EconomyBalance.kill_gold(m)
			coins = coins or m.roll_loot().any(func(e: Dictionary) -> bool:
				return e.id == "old_coin" or LootCatalog.ITEMS.get(StringName(e.id), ["", ""])[1] == "treasure" and not m.is_boss and not m.def.loot.any(func(l: Array) -> bool: return l[0] == e.id))
		ok(gold == 0 and not coins, "%s has no gold on it" % id)
		m.free()
	var boar := _spawn(&"thornback_boar", 1)
	var n := 4000
	var empty := 0
	var got := {"boar_hide": 0, "thorn_tusk": 0}
	for i in n:
		var ids := boar.roll_loot().map(func(e: Dictionary) -> String: return e.id)
		empty += 0 if "boar_hide" in ids or "thorn_tusk" in ids else 1
		for k: String in got:
			got[k] += 1 if k in ids else 0
	ok(empty == 0, "every boar leaves a hide or a tusk (%d of %d did not)" % [empty, n])
	for c: Array in EconomyBalance.part_chances(boar.def.loot):
		print("  boar: %s %.0f%%, listed as %.0f%%" % [c[0], 100.0 * got[c[0]] / n, 100.0 * c[1]])
		ok(absf(float(got[c[0]]) / n - c[1]) < 0.04, "%s falls as often as the Creatures page says" % c[0])
	Combat.on_monster_death(boar, null)
	var bag := get_first_node_in_group("loot_bags") as LootBag
	ok(bag != null and bag.gold == 0 and not bag.items.is_empty(), "a dead boar's light holds parts and no gold")
	if bag:
		bag.free()
	boar.free()


func _relics() -> void:
	var boss := _spawn(&"hrimgar", 10)
	var own := &"relic_frostfang"   # its own relic (region bonus relics are counted apart)
	var first := 0
	var later := 0
	var bonus := 0
	for i in 2000:
		boss.set_meta("first_kill", true)
		for e in boss.roll_loot():
			if StringName(e.id) == own:
				first += 1
		boss.set_meta("first_kill", false)
		for e in boss.roll_loot():
			if StringName(e.id) == own:
				later += 1
			elif PlayerData.item(StringName(e.id)).get("kind", "") == "relic" and not boss.def.loot.any(func(l): return StringName(l[0]) == StringName(e.id)):
				bonus += 1
	print("  boss relics: own %.0f%% first kill, %.0f%% after; other relics %.1f%% a kill" % [first / 20.0, later / 20.0, bonus / 20.0])
	ok(bonus / 2000.0 < 0.1, "bosses rarely drop extra relics")
	boss.free()
	ok(absf(first / 2000.0 - EconomyBalance.RELIC_FIRST) < 0.05, "first boss kill relic chance ~%.2f (%.3f)" % [EconomyBalance.RELIC_FIRST, first / 2000.0])
	ok(absf(later / 2000.0 - EconomyBalance.RELIC_REPEAT) < 0.03, "later boss kill relic chance ~%.2f (%.3f)" % [EconomyBalance.RELIC_REPEAT, later / 2000.0])
	PlayerData.bosses_slain.clear()
	var b2 := _spawn(&"ashmaw", 10)
	EconomyBalance.mark_first_kill(b2)
	ok(b2.get_meta("first_kill", false), "a boss never slain is a first kill")
	PlayerData.bosses_slain.append("ashmaw")
	EconomyBalance.mark_first_kill(b2)
	ok(not b2.get_meta("first_kill", true), "a slain kind is not")
	b2.free()
	PlayerData.bosses_slain.clear()


func _chests() -> void:
	if not ClassDB.class_exists("LootTables") and not ResourceLoader.exists("res://scripts/loot/loot_tables.gd"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var limits := {1: [30, 120], 2: [80, 250], 3: [120, 350], 4: [300, 800], 5: [800, 2500]}
	for tier in [1, 2, 3, 4, 5]:
		var tot := 0.0
		for i in 1500:
			for e in LootTables.roll_cache("frost", tier, rng):
				tot += float(PlayerData.item(StringName(e.id)).get("value", 0)) * int(e.get("count", 1))
			tot += LootTables.cache_gold(tier, rng)
		var avg := tot / 1500.0
		print("  chest tier %d: worth ~%.0f" % [tier, avg])
		ok(avg >= limits[tier][0] and avg <= limits[tier][1], "tier %d chest worth %d-%d (%.0f)" % [tier, limits[tier][0], limits[tier][1], avg])


func _prices() -> void:
	var cheapest := 1 << 30
	for p in Homestead.PLOTS:
		cheapest = mini(cheapest, int(p.price))
	var dearest: int = Homestead.PLOTS.map(func(p: Dictionary) -> int: return p.price).max()
	var ground := 0
	for k in 4:
		ground += int(Homestead.ROOM_COST[k])
	var full := cheapest + ground
	var all := full + Homestead.UPPER_COST
	for k in range(4, 7):
		all += int(Homestead.ROOM_COST[k])
	print("  land: plots %d to %d, whole ground floor from %d, the whole manor from %d" % [cheapest, dearest, full, all])
	ok(cheapest >= 600 and cheapest <= 1500, "cheapest plot is a few hours of runs")
	ok(full >= 3000 and full <= 6000, "a whole ground floor is a mid-game goal")
	ok(all >= 10000 and all <= 18000, "the whole manor is what gold is for late in the game")
	var weeks: Array = StorehouseLease.TIERS.map(func(t): return int(t.week))
	ok(weeks[0] < weeks[1] and weeks[1] < weeks[2], "bigger spaces cost more")
	ok(weeks[2] * 26 > cheapest, "half a year of strongroom rent is worth a plot")
	var t3 := ItemCatalog.TIER_VALUE[3] * ItemCatalog.RARITY_VALUE["rare"]
	var t5 := ItemCatalog.TIER_VALUE[5] * ItemCatalog.RARITY_VALUE["legendary"]
	ok(t3 < cheapest and t5 > cheapest, "a tier 3 blade costs less than land, a legendary is a fortune")


func _people() -> void:
	var P: Node = root.get_node_or_null("People")
	if P == null:
		print("  (People autoload not found; skipped)")
		return
	P.affinity("ardan")   # loads starting feelings first
	for k in ["grenn", "kes", "mordecai", "ardan", "ottoline"]:
		P.aff[k] = float(P.JOIN_AT)
		var at_join: float = P.betrayal_chance(k)
		P.aff[k] = float(P.SWORN_AT)
		var sworn: float = P.betrayal_chance(k)
		print("  betrayal %-9s at join %.2f, sworn %.2f" % [k, at_join, sworn])
		ok(sworn <= at_join, k + " is no likelier to betray once sworn")
	P.aff["grenn"] = float(P.JOIN_AT)
	P.aff["ardan"] = float(P.JOIN_AT)
	ok(P.betrayal_chance("grenn") > 0.35 and P.betrayal_chance("ardan") < 0.05, "Grenn is a real risk, Ardan is not")


func _dump() -> void:
	var out := {"mobs": {}, "loot": {}, "xp": [], "kill": {}}
	for id in MobCatalog.MOBS:
		var d: Dictionary = MobCatalog.MOBS[id]
		out.mobs[String(id)] = {"health": d.get("health", 50.0), "boss": d.get("boss", false), "garrison": d.get("garrison", false),
			"pack": d.get("pack", [1, 1]), "weight": d.get("weight", 1.0), "loot": d.get("loot", [])}
		for e in d.get("loot", []):
			out.loot[String(e[0])] = int(PlayerData.item(StringName(e[0])).get("value", 0))
	for l in range(1, 41):
		out.xp.append(PlayerData.xp_needed(l))
	for lvl in [1, 5, 10, 15, 20, 25, 30, 35, 40]:
		var k := _kill_value(lvl, 20)
		out.kill[str(lvl)] = {"gold": k.gold, "parts": k.parts, "xp": k.xp}
	var f := FileAccess.open("user://economy_dump.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, " "))
	print("  wrote ", ProjectSettings.globalize_path("user://economy_dump.json"))
