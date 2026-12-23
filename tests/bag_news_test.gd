extends SceneTree
## The dot on things you haven't looked at, "Sell all loot" in the shops, and the
## loot that slides in at the side. Run:
##   godot --headless --path . --script tests/bag_news_test.gd
## Uses (and erases) the save slot.

var _failed := 0


func _check(what: String, ok: bool) -> void:
	_failed += 0 if ok else 1
	print("%s  %s" % ["ok  " if ok else "FAIL", what])


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	PlayerData.started = false
	PlayerData.ensure_started()
	var place := Node.new()
	root.add_child(place)
	current_scene = place

	# --- The dot
	_check("your first kit is not news", PlayerData.bag.all(func(e): return not PlayerData.is_new(e.id)))
	PlayerData.add_item(&"wraith_ash", 2)
	_check("a find is", PlayerData.is_new(&"wraith_ash"))
	var slot := ItemSlot.new()
	place.add_child(slot)
	slot.set_item(PlayerData.item(&"wraith_ash"), 2)
	slot.is_new = PlayerData.is_new(&"wraith_ash")
	_check("the slot shows a dot", slot._dot.visible)
	var kept := PlayerData.to_dict()
	PlayerData.from_dict(kept)
	_check("a save remembers it", PlayerData.is_new(&"wraith_ash"))
	slot.mouse_entered.emit()
	_check("looking takes it away", not slot._dot.visible and not PlayerData.is_new(&"wraith_ash"))
	PlayerData.remove_item(&"wraith_ash", 2)
	PlayerData.add_item(&"wraith_ash", 2)
	_check("the same thing again is no news", not PlayerData.is_new(&"wraith_ash"))
	kept.erase("looked")
	PlayerData.from_dict(kept)
	_check("an old save starts without dots", PlayerData.bag.all(func(e): return not PlayerData.is_new(e.id)))

	# --- Sell all loot
	PlayerData.bag = [{"id": &"hearthbread", "count": 2}, {"id": &"wraith_ash", "count": 3}, {"id": &"troll_tusk", "count": 1}, {"id": &"old_wardens_chart", "count": 1}]
	var shop := {}
	for s: Dictionary in ShopCatalog.SHOPS:
		if "loot" in s.get("buys", []) and s.get("buy_rate", 1.0) == 0.9:
			shop = s
	var asks: int = ShopCatalog.loot_for(shop).reduce(func(sum, e): return sum + e.gold, 0)
	var before := PlayerData.gold
	var menu := ShopMenu.new()
	place.add_child(menu)
	await process_frame
	menu.open(shop)
	await process_frame
	await process_frame
	_check("the button names the price (%s)" % menu._sell_loot.text, menu._sell_loot.is_visible_in_tree() and menu._sell_loot.text.contains(" %d " % asks) and asks > 0)
	_check("and who pays more", menu._more_for_loot.is_visible_in_tree() and menu._more_for_loot.text.contains("%d" % (3 * PlayerData.item(&"wraith_ash").value + PlayerData.item(&"troll_tusk").value)))
	menu._sell_loot.pressed.emit()
	await process_frame
	await process_frame
	_check("and pays it (%d)" % (PlayerData.gold - before), PlayerData.gold - before == asks)
	_check("only loot goes", PlayerData.count_of(&"hearthbread") == 2 and PlayerData.count_of(&"old_wardens_chart") == 1 and PlayerData.count_of(&"wraith_ash") == 0 and PlayerData.count_of(&"troll_tusk") == 0)
	_check("nothing left, no button", not menu._sell_loot.visible)
	_check("all of it can come back", ShopCatalog.buyback(shop).size() == 2)
	menu.close()

	# --- The feed
	LootFeed.took([{"id": "hearthbread", "count": 1}, {"id": "troll_tusk", "count": 1}, {"id": "hearthbread", "count": 2}], 40)
	await create_timer(1.0).timeout
	var rows: Array = LootFeed._it._rows.get_children()
	var names := rows.map(func(r: Node) -> String: return (r.get_child(0).get_child(0) as Label).text)
	_check("best first, gold last (%s)" % ", ".join(names), names.size() == 3 and names[0] == PlayerData.item(&"troll_tusk").name and names[1].ends_with("×3") and names[2] == "40 gold")
	var many := []
	for id in [&"wraith_ash", &"mantis_blade", &"aurochs_hide", &"bear_claw", &"barkplate", &"bramble_pelt"]:
		many.append({"id": id, "count": 1})
	LootFeed.took(many)
	await create_timer(1.0).timeout
	_check("never more than %d at once" % LootFeed.MOST, LootFeed._it._rows.get_child_count() == LootFeed.MOST)
	await create_timer(11.0).timeout
	_check("and all of them leave", LootFeed._it._rows.get_child_count() == 0 and LootFeed._it._queue.is_empty())
	SaveGame.erase()
	print("%d failed" % _failed)
	quit(1 if _failed else 0)
