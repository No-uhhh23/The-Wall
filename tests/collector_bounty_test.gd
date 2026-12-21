extends SceneTree
## The Relic Vault's one-time collector's bounty for a made-whole collection.
##   godot --headless --script res://tests/collector_bounty_test.gd

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	await process_frame
	SaveGame.extra = {}
	var vault := {}
	for s in ShopCatalog.SHOPS:
		if s.id == "relic_vault":
			vault = s
	var crown := PlayerData.item(&"sundered_crown")
	var lantern := PlayerData.item(&"first_warden_lantern")
	var plain := PlayerData.item(&"cut_emerald")
	_check(LootCatalog.collection_of_result(&"sundered_crown") == "sundered_crown", "crown is a collection's result")
	_check(LootCatalog.collection_of_result(&"cut_emerald") == "", "a gem is not")
	var base := int(floor(int(crown.value) * 1.0 * SkillRuntime.sell_mult()))
	var with_bounty := ShopCatalog.sell_price(vault, crown)
	_check(with_bounty > base, "vault pays more for the crown while the bounty is open (%d > %d)" % [with_bounty, base])
	_check(ShopCatalog.sell_price(vault, lantern) > 0, "vault buys the lantern (a trinket) as a finished set")
	_check(ShopCatalog.sell_price(vault, plain) == 0, "vault still won't buy a gem")
	PlayerData.add_item(&"sundered_crown", 1)
	var idx := -1
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == &"sundered_crown":
			idx = i
	var gold_before := PlayerData.gold
	_check(ShopCatalog.sell(vault, idx, 1) == "", "selling the crown works")
	_check(PlayerData.gold - gold_before == with_bounty, "paid with the bounty")
	_check(not LootCatalog.bounty_open("sundered_crown"), "bounty claimed")
	_check(ShopCatalog.sell_price(vault, crown) < with_bounty, "second crown sells at the usual rate")
	print("%d failed" % fails)
	await process_frame
	quit(1 if fails > 0 else 0)
