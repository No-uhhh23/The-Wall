extends SceneTree
## Headless check of the outpost's shops and the menu rules around them.
##   godot --headless --path . --script res://tests/shops_test.gd
## Uses (and erases) the save slot, like title_menu_test.

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	# --- A new journey: an honest start ------------------------------------
	SaveGame.new_game("metal", "male")
	PlayerData.started = false
	PlayerData.ensure_started()
	ok(PlayerData.gold == 0, "new journey starts with no gold (got %d)" % PlayerData.gold)
	var loot := 0
	for e in PlayerData.bag:
		var it := PlayerData.item(e.id)
		if it.kind in ["loot", "map", "relic"]:
			loot += it.value * e.count
	ok(loot == 0, "no sample loot to sell on day one (worth %d)" % loot)
	ok(SaveGame.NIGHT_COST == 10, "a night costs 10")

	# Selling every piece of starter gear must not pay for a night.
	var forge := ShopCatalog.get_shop("emberforge")
	var armory := ShopCatalog.get_shop("armory")
	var scrap := 0
	for slot in PlayerData.equipment.keys():
		PlayerData.unequip(slot)
	for i in range(PlayerData.bag.size() - 1, -1, -1):
		var it := PlayerData.item(PlayerData.bag[i].id)
		for s in [forge, armory]:
			if ShopCatalog.sell_price(s, it) > 0:
				var before := PlayerData.gold
				ok(ShopCatalog.sell(s, i, 1) == "", "sell starter %s" % it.name)
				scrap += PlayerData.gold - before
				break
	ok(scrap < SaveGame.NIGHT_COST, "starter gear is scrap (%d gold for all of it)" % scrap)

	# --- Every shop has a real place in the catalogue and sensible stock ---
	for s in ShopCatalog.SHOPS:
		var w := ShopCatalog.wares(s)
		if not s.sells.is_empty():
			ok(not w.is_empty(), "%s has something to sell" % s.id)
		for e in w:
			var it := PlayerData.item(e.id)
			ok(it.description != "Unknown item.", "%s sells a real item (%s)" % [s.id, e.id])
			ok(int(it.get("tier", 1)) <= ShopCatalog.MAX_SHOP_TIER and it.rarity != "legendary", "%s keeps legendaries for beyond the Wall (%s)" % [s.id, e.id])
		ok(ShopCatalog.stock_for(s, 3) == ShopCatalog.stock_for(s, 3), "%s stock is stable within a day" % s.id)

	# --- Buying ---------------------------------------------------------------
	PlayerData.gold = 0
	var first: Dictionary = ShopCatalog.wares(forge)[0]
	ok(ShopCatalog.buy(forge, first.id) != "", "can't buy without gold")
	PlayerData.add_gold(5000)
	var price := ShopCatalog.buy_price(PlayerData.item(first.id))
	var g0 := PlayerData.gold
	ok(ShopCatalog.buy(forge, first.id) == "", "buy %s" % first.id)
	ok(PlayerData.gold == g0 - price, "paid the price")
	ok(PlayerData.count_of(first.id) >= 1, "it's in the bag")
	ok(ShopCatalog.buy(forge, first.id) == "Sold out.", "one of each gear piece per day")
	var bread_shop := ShopCatalog.get_shop("bakery")
	ok(ShopCatalog.buy(bread_shop, &"hearthbread", 3) == "", "buy three loaves")

	# --- Selling and buying back ----------------------------------------------
	PlayerData.add_item(&"frostpeak_pelt", 2)
	var idx := -1
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == &"frostpeak_pelt":
			idx = i
	var barrow := ShopCatalog.get_shop("stall_loot")
	var pelt := PlayerData.item(&"frostpeak_pelt")
	var g1 := PlayerData.gold
	ok(ShopCatalog.sell(barrow, idx, 2) == "", "sell two pelts")
	ok(PlayerData.gold == g1 + int(floor(pelt.value * 1.0)) * 2, "Old Mags pays full worth")
	ok(ShopCatalog.sell(ShopCatalog.get_shop("bakery"), 0, 1) != "" or PlayerData.item(PlayerData.bag[0].id).kind == "consumable", "the baker won't buy swords")
	ok(ShopCatalog.buyback(barrow).size() == 1, "pelts wait on the buy-back shelf")
	ok(ShopCatalog.buy_back(barrow, 0, 1) == "", "buy one pelt back")
	ok(PlayerData.count_of(&"frostpeak_pelt") == 1, "pelt is back")

	# --- Using supplies -------------------------------------------------------
	var n0 := PlayerData.count_of(&"hearthbread")
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == &"hearthbread":
			PlayerData.use_item(i, null)
			break
	ok(PlayerData.count_of(&"hearthbread") == n0 - 1, "eating bread uses one")

	# --- It all survives a reload ---------------------------------------------
	PlayerData.save()
	var gold_saved := PlayerData.gold
	var bought_saved: Dictionary = SaveGame.extra.shops.bought.duplicate(true)
	SaveGame.extra = {}
	PlayerData.started = false
	ok(SaveGame.load_game(), "save loads")
	PlayerData.ensure_started()
	ok(PlayerData.gold == gold_saved, "gold survives a reload")
	ok(SaveGame.extra.get("shops", {}).get("bought", {}) == bought_saved, "today's purchases survive a reload")
	ok(ShopCatalog.buy(forge, first.id) == "Sold out.", "still sold out after a reload")
	SaveGame.nights_slept += 1
	ok(ShopCatalog.buyback(barrow).is_empty(), "a night's sleep clears the buy-back shelf")

	# --- In the outpost -------------------------------------------------------
	SaveGame.intro_done = true
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	for i in 20:
		await process_frame
	var merchants := main.get_node_or_null("OutpostMerchants")
	ok(merchants != null, "GameMenu put the merchants in the outpost")
	if merchants:
		ok(merchants.stands.size() == ShopCatalog.everybody().size(), "all merchants found their counters (%d)" % merchants.stands.size())
		var player: Node3D = main.get_node("Player")
		var st: Dictionary = merchants.stands[0]
		for s in merchants.stands:
			print("  %-14s %-16s at %s" % [s.shop.id, s.shop.keeper, s.pos.snapped(Vector3.ONE * 0.1)])
		var talkers: Array = merchants.stands.filter(func(s): return s.shop.has("lines"))
		ok(talkers.size() == ShopCatalog.FOLK.size(), "everybody who only talks is there")
		ok(ShopCatalog.FOLK.all(func(f): return not f.has("sells") and not f.has("buys")), "and none of them trades")
		for a in merchants.stands:
			for b in merchants.stands:
				ok(a == b or a.pos.distance_to(b.pos) > 1.5, "%s and %s have room" % [a.shop.keeper, b.shop.keeper])
		player.global_position = st.pos + Vector3(0, 0.3, 1.5)
		player.get_node("PlayerController")._yaw = 0.0      # E is for whoever you look at
		for i in 40:
			await physics_frame
		await process_frame
		ok(st.body != null and is_instance_valid(st.body), "the merchant shows up when you come near")
		var hosts := main.get_node_or_null("OutpostHosts")
		if hosts:
			var cur: Dictionary = hosts.get("_current")
			ok(not cur.is_empty() and String(cur.text.call()).begins_with("Trade with"), "E prompt offers a trade (%s)" % (cur.text.call() if not cur.is_empty() else "none"))
		var menu: GameMenu = main.find_children("*", "GameMenu", true, false)[0]
		merchants.open_shop(st.shop, st)
		await process_frame
		ok(merchants.shop_menu.is_open, "the trade screen opens")
		ok(menu._blocked(), "the game menu stays shut while trading")
		merchants.shop_menu.close()
		for i in 3:
			await process_frame
		ok(not menu._blocked(), "the game menu works again after leaving the shop")
		menu.open("inventory")
		await process_frame
		for t in ["quests", "skills", "map", "friends", "settings", "inventory"]:
			menu.show_tab(t)
			await process_frame
		menu.close()
	SaveGame.erase()
	print("shops_test: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)
