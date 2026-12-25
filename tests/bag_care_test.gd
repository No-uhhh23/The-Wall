extends SceneTree
## Favourites that no shop or store takes, the green arrow on better gear, and the
## bars that may fade when nothing happens. Run:
##   godot --headless --path . --script tests/bag_care_test.gd
## Uses (and erases) the save slot.

var _failed := 0


func _check(what: String, ok: bool) -> void:
	_failed += 0 if ok else 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func _init() -> void:
	_run.call_deferred()


func _row_of(id: StringName) -> int:
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == id:
			return i
	return -1


func _press_f() -> void:
	for down: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.physical_keycode = KEY_F
		ev.keycode = KEY_F
		ev.pressed = down
		root.push_input(ev)


func _run() -> void:
	await process_frame
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	var place := Node.new()
	root.add_child(place)
	current_scene = place

	# --- Favourites
	PlayerData.bag = [{"id": &"wraith_ash", "count": 3}, {"id": &"troll_tusk", "count": 1}, {"id": &"arming_sword", "count": 1}]
	var shop := {}
	for s: Dictionary in ShopCatalog.SHOPS:
		if "loot" in s.get("buys", []) and s.get("buy_rate", 1.0) == 0.9:
			shop = s
	_check("nothing is a favourite at first", PlayerData.favorites.is_empty())
	PlayerData.toggle_favorite(&"wraith_ash")
	var why := ShopCatalog.sell(shop, _row_of(&"wraith_ash"))
	_check("a shop refuses a favourite (%s)" % why, why.contains("favourite") and PlayerData.count_of(&"wraith_ash") == 3)
	_check("Sell all loot leaves it out", ShopCatalog.loot_for(shop).map(func(e): return e.id) == [&"troll_tusk"])
	_check("so does the storehouse", Stash.deposit(_row_of(&"wraith_ash"), 1, Stash.WAKE).contains("favourite"))
	Stash.deposit_all_loot(Stash.WAKE)
	_check("and Store all loot", PlayerData.count_of(&"wraith_ash") == 3 and PlayerData.count_of(&"troll_tusk") == 0)
	PlayerData.toggle_favorite(&"arming_sword")
	_check("an upgraded favourite stays one", PlayerData.is_favorite(ItemCatalog.upgraded_id(&"arming_sword", 2)))
	var kept: Dictionary = str_to_var(var_to_str(PlayerData.to_dict()))
	PlayerData.favorites = {}
	PlayerData.from_dict(kept)
	_check("a save remembers", PlayerData.is_favorite(&"wraith_ash") and PlayerData.is_favorite(&"arming_sword"))
	kept.erase("favorites")
	PlayerData.from_dict(kept)
	_check("an old save has none", PlayerData.favorites.is_empty())

	# The key, in the bag, the shop and the storehouse
	var tab: Control = load("res://scripts/ui/menus/tabs/inventory_tab.gd").new()
	place.add_child(tab)
	tab.size = Vector2(1200, 700)
	await process_frame
	tab._selected_role = "bag"
	tab._selected_key = _row_of(&"wraith_ash")
	_press_f()
	await process_frame
	_check("F marks it in the bag", PlayerData.is_favorite(&"wraith_ash"))
	tab.refresh()
	tab._drop_selected()
	_check("a favourite can't be dropped", PlayerData.count_of(&"wraith_ash") == 3)
	tab.queue_free()
	await process_frame
	var menu := ShopMenu.new()
	place.add_child(menu)
	await process_frame
	menu.open(shop)
	await process_frame
	menu._sel = {"side": "pack", "index": _row_of(&"wraith_ash"), "id": &"wraith_ash"}
	_press_f()
	await process_frame
	await process_frame
	_check("F takes it off in the shop", not PlayerData.is_favorite(&"wraith_ash"))
	menu.close()
	menu.queue_free()
	await process_frame

	# --- The green arrow
	PlayerData.equipment = {"main_hand": &"arming_sword"}
	PlayerData.weapon_sets = [{}, {}]
	PlayerData.active_set = 0
	_check("the same sword is not better", not GearCompare.beats_worn(&"arming_sword"))
	_check("the same sword upgraded is", GearCompare.beats_worn(ItemCatalog.upgraded_id(&"arming_sword", 4)))
	PlayerData.equipment.main_hand = ItemCatalog.upgraded_id(&"arming_sword", 4)
	_check("the plain one no longer is", not GearCompare.beats_worn(&"arming_sword"))
	var by_slot := {}
	for id in ItemCatalog._items:
		var it := PlayerData.item(StringName(str(id)))
		if it.get("slot", "") == "chest" and it.kind != "outfit" and it.stats.has("armor"):
			by_slot[StringName(str(id))] = float(it.stats.armor)
	var ids := by_slot.keys()
	ids.sort_custom(func(a, b): return by_slot[a] < by_slot[b])
	_check("armour for an empty place is", GearCompare.beats_worn(ids[0]))
	PlayerData.equipment.chest = ids[0]
	_check("more armour is (%s over %s)" % [ids[-1], ids[0]], GearCompare.beats_worn(ids[-1]))
	PlayerData.equipment.chest = ids[-1]
	_check("less is not", not GearCompare.beats_worn(ids[0]))
	_check("food and loot never", not GearCompare.beats_worn(&"hearthbread") and not GearCompare.beats_worn(&"troll_tusk") and not GearCompare.beats_worn(&""))
	var t := Time.get_ticks_usec()
	for id in ItemCatalog._items:
		GearCompare.beats_worn(StringName(str(id)))
	var each := (Time.get_ticks_usec() - t) / 1000.0 / ItemCatalog._items.size()
	_check("quick enough to ask on every refresh (%.2f ms an item, first time)" % each, each < 1.0)

	# --- The bars
	_check("bars stay unless asked", EssentialsSettings.DEFAULTS[CalmFade.KEY] == false)
	var was: Variant = EssentialsSettings.get_value(CalmFade.KEY)
	var f := CalmFade.new()
	EssentialsSettings.set_value(CalmFade.KEY, false)
	for i in 200:
		f.step(0.1, false)
	_check("switched off, they never leave", f.alpha == 1.0)
	for i in 80:
		f.step(0.1, false, true)
	_check("except in the outpost", f.alpha == 0.0)
	f.step(1.0, true, true)
	EssentialsSettings.set_value(CalmFade.KEY, true)
	for i in 30:
		f.step(0.1, false)
	_check("they wait a moment", f.alpha == 1.0)
	for i in 40:
		f.step(0.1, false)
	_check("then leave", f.alpha == 0.0)
	for i in 10:
		f.step(1.0 / 60.0, true)
	_check("and are back at once", f.alpha == 1.0)
	EssentialsSettings.set_value(CalmFade.KEY, was)
	SaveGame.erase()
	print("%d failed" % _failed)
	quit(1 if _failed else 0)
