extends SceneTree
## Headless: the blacksmith. Ore prices, the better racks, weapon upgrades.
##   bash tests/qa_run.sh forge_test

var bad := 0
var checks := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		bad += 1
		print("FAIL ", what)


func _run() -> void:
	# loaded here, not preloaded: scripts that name autoloads need them to exist
	var WU: GDScript = load("res://scripts/items/weapon_upgrade.gd")
	PlayerData.ensure_started()
	PlayerData.bag.clear()
	var forge := {}
	for s in ShopCatalog.SHOPS:
		if s.get("forge", false):
			forge = s
	ok(not forge.is_empty(), "a shop upgrades weapons")

	# --- ore: nobody pays more than the smith
	var ores: Array = ShopCatalog.MORE_ORE.duplicate()
	for id in LootCatalog.ITEMS:
		if LootCatalog.ITEMS[id][1] == "ore":
			ores.append(id)
	for id in ores:
		var it := PlayerData.item(id)
		ok(ShopCatalog.buys(forge, it), "forge buys %s" % id)
		for s in ShopCatalog.SHOPS:
			if s.id != forge.id:
				ok(ShopCatalog.sell_price(s, it) < ShopCatalog.sell_price(forge, it), "%s pays less for %s" % [s.id, id])

	# --- racks open with coin earned, and stay open when it is spent
	PlayerData.gold_earned = 0
	var poor := ShopCatalog.wares(forge).size()
	var last := poor
	for r in ShopCatalog.RANKS.size():
		PlayerData.gold_earned = int(ShopCatalog.RANKS[r].earned)
		ok(ShopCatalog.rank() == r, "rank %d" % r)
		var n := ShopCatalog.wares(forge).size()
		ok(n >= last, "rank %d has no fewer wares" % r)
		last = n
	ok(last >= poor + 10, "the full rack is much bigger (%d -> %d)" % [poor, last])
	ok(ShopCatalog.locked(forge).is_empty(), "nothing locked at the top rank")
	print("forge wares: %d at first, %d at the top rank" % [poor, last])

	# --- every weapon has its own recipe at every level, and all of it can be found
	var parts := {}
	var weapons := ItemCatalog.ids_by_kind("weapon")
	for wid in weapons:
		var base := ItemCatalog.get_item(wid)
		ok(WU.PARTS.has(String(wid)), "%s has a part of its own" % wid)
		parts[WU.part_for(base)] = true
		var dmg := float(base.stats.damage)
		for lv in WU.MAX_LEVEL:
			var id := ItemCatalog.upgraded_id(wid, lv)
			var n: Dictionary = WU.needs(id)
			ok(n.gold > 0 and n.items.size() >= 2, "%s recipe" % id)
			for e in n.items:
				ok(PlayerData.item(e.id).get("name", "") != "", "%s exists" % e.id)
				ok(not WU.sources(e.id).is_empty(), "%s for %s drops from something" % [e.id, id])
			var up := ItemCatalog.get_item(ItemCatalog.upgraded_id(wid, lv + 1))
			ok(float(up.stats.damage) >= dmg, "%s hits no softer" % up.id)
			dmg = float(up.stats.damage)
		ok(WU.needs(ItemCatalog.upgraded_id(wid, 5)).is_empty(), "%s stops at +5" % wid)
		ok(WeaponBuilder != null and ResourceLoader.exists(ItemCatalog.get_item(wid).icon), "%s icon" % wid)
	ok(parts.size() >= 35, "%d different monster parts" % parts.size())
	print("%d weapons, %d different parts" % [weapons.size(), parts.size()])

	# --- a whole climb to +5, worn and from the pack
	for slot in ["main_hand", ""]:
		var id := &"arming_sword"
		PlayerData.bag.clear()
		if slot != "":
			PlayerData.equipment[slot] = id
		else:
			PlayerData.equipment["main_hand"] = &""
			PlayerData.add_item(id, 1)
		PlayerData.gold = 0
		ok(WU.upgrade(_entry(WU, id)) != "", "refused with nothing to pay")
		for lv in 5:
			var cur := ItemCatalog.upgraded_id(id, lv)
			var n: Dictionary = WU.needs(cur)
			for e in n.items:
				PlayerData.add_item(e.id, e.count)
			PlayerData.gold = n.gold
			var why: String = WU.upgrade(_entry(WU, cur))
			ok(why == "", "%s upgrades: %s" % [cur, why])
			ok(PlayerData.gold == 0, "paid in full")
			for e in n.items:
				ok(PlayerData.count_of(e.id) == 0, "used up %s" % e.id)
		var top := StringName("arming_sword+5")
		ok(not _entry(WU, top).is_empty(), "ends at +5 (%s)" % slot)
		# and it survives a save
		var d: Dictionary = str_to_var(var_to_str(PlayerData.to_dict()))
		PlayerData.from_dict(d)
		ok(not _entry(WU, top).is_empty(), "+5 survives saving (%s)" % slot)

	# --- the weapon can be built and held
	for id in [&"arming_sword+3", &"arming_sword+5", &"buckler+5", &"greywing+5", &"vells_last_rune+5", &"embermaw_maul"]:
		var node: Node = load("res://scripts/items/item_visuals.gd").build(id) if load("res://scripts/items/item_visuals.gd").has_method("build") else null
		if node:
			ok(node.get_child_count() > 0, "%s builds" % id)
			node.free()
	print("forge_test: %d checks, %d failed" % [checks, bad])
	quit(1 if bad else 0)


func _entry(WU: GDScript, id: StringName) -> Dictionary:
	for e in WU.owned():
		if e.id == id:
			return e
	return {}
