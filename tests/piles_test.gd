extends SceneTree
## Piles in the bag, at a chest and at a counter (ItemPiles). Headless, about 10 s:
##   godot --headless --path . --script res://tests/piles_test.gd
## With a renderer and `-- --shots` it also saves pictures to user://shots/piles_*.png.

var _fails := 0
var _shots := false


func _initialize() -> void:
	_shots = "--shots" in OS.get_cmdline_user_args()
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	print("ok   " if yes else "FAIL ", what)
	_fails += int(not yes)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(n: String) -> void:
	if not _shots:
		return
	await _frames(25)
	DirAccess.make_dir_recursive_absolute("user://shots")
	root.get_texture().get_image().save_png("user://shots/piles_%s.png" % n)


func _total() -> Dictionary:
	var out := {}
	for l: Array in [PlayerData.bag, Stash.items(Stash.LILY)]:
		for e in l:
			out[String(e.id)] = out.get(String(e.id), 0) + int(e.count)
	return out


func _fill() -> void:
	PlayerData.bag.clear()
	PlayerData.bag_capacity = 84
	var gear: Array = ItemCatalog.all_ids()
	for i in 14:
		PlayerData.add_item(StringName(gear[i * 9]))
	for i in 2:
		PlayerData.add_item(StringName(gear[9]))
	for id: StringName in [&"cinder_ore", &"ember_shard", &"boar_hide", &"glowmoss", &"thorn_tusk", &"bear_claw", &"bramble_pelt", &"map_scrap", &"map_fragment_vale", &"chess_vale_knight", &"crown_shard_sun"]:
		PlayerData.add_item(id, 3 if PlayerData.item(id).kind == "loot" else 1)
	var by := {}
	for id: StringName in LootCatalog.ITEMS:
		var cat: String = LootCatalog.ITEMS[id][1]
		by[cat] = by.get(cat, 0) + 1
		if by[cat] <= 3:
			PlayerData.add_item(id, 1)


func _run() -> void:
	SaveGame.new_game("metal", "male", "T")
	PlayerData.started = false
	PlayerData.ensure_started()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world

	ok(ItemPiles.of(PlayerData.item(&"cinder_ore")) == "ore" and ItemPiles.of(PlayerData.item(&"boar_hide")) == "part"
			and ItemPiles.of(PlayerData.item(&"map_scrap")) == "keep" and ItemPiles.of(PlayerData.item(&"chess_vale_knight")) == "treasure"
			and ItemPiles.of(PlayerData.item(&"arrow")) == "weapon", "ore, hides, maps, curios and arrows each find their pile")
	var lost := []
	for id: StringName in LootCatalog.ITEMS:
		if not ItemPiles.of(PlayerData.item(id)) in ItemPiles.ORDER:
			lost.append(id)
	ok(lost.is_empty(), "every loot item has a pile %s" % [lost])

	# --- the bag
	var menu := GameMenu.new()
	world.add_child(menu)
	await _frames(3)
	menu.open("inventory")
	await _frames(5)
	var inv = menu._get_tab("inventory")
	ok(inv.bag_slots().size() == inv._kinds(), "a newcomer's small bag lies open")
	await _shot("bag_small")
	menu.close()
	await _frames(30)
	_fill()
	var before := PlayerData.bag.duplicate(true)
	menu.open("inventory")
	await _frames(5)
	ok(inv.bag_slots().is_empty(), "a big bag comes folded")
	var heads: Array = ItemPiles.ORDER.filter(func(p: String) -> bool: return inv._piles[p].box.visible)
	ok(heads.size() == ItemPiles.sort(PlayerData.bag).size(), "one line for each pile there is (%d)" % heads.size())
	await _shot("bag_folded")
	inv._piles.ore.head.pressed.emit()
	await _frames(2)
	ok(inv.bag_slots().size() > 0 and inv.bag_slots().all(func(s: ItemSlot) -> bool: return ItemPiles.of(s.item) == "ore"), "a press on Ore opens the ore and nothing else")
	inv._piles.weapon.head.pressed.emit()
	await _frames(2)
	var shown := {}
	for s: ItemSlot in inv.bag_slots():
		shown[s.item.id] = s.count
	ok(PlayerData.bag.all(func(e: Dictionary) -> bool: return not ItemPiles.of(PlayerData.item(e.id)) in ["ore", "weapon"] or shown[e.id] == PlayerData.count_of(e.id)), "the same thing twice is one square with a number")
	inv._on_slot_selected(inv.bag_slots()[0])
	await _shot("bag_open")
	ok(PlayerData.bag == before, "looking at the piles moves nothing in the bag")
	var sword: ItemSlot = inv._piles.weapon.grid.get_child(0)
	var id: StringName = sword.item.id
	inv._on_slot_activated(sword)
	ok(PlayerData.equipment.values().has(id), "a double click still takes the weapon in hand (%s)" % id)
	menu.close()
	await _frames(30)
	menu.open("inventory")
	await _frames(3)
	ok(inv._piles.ore.grid.visible and not inv._piles.part.grid.visible, "what you opened is still open next time")
	menu.close()
	await _frames(30)

	# --- a chest
	var chest := StashMenu.new()
	world.add_child(chest)
	var all := _total()
	chest.open(Stash.LILY)
	await _frames(60)
	ok(chest._yours.count() == 0, "at a chest a big bag comes folded too")
	ok(root.gui_get_focus_owner() is ItemPiles.Heading, "and the first heading has the focus")
	var keep: StringName = &"cinder_ore"
	PlayerData.toggle_favorite(keep)
	chest._move_pile("pack", "ore")
	await _frames(40)
	ok(PlayerData.bag.filter(func(e: Dictionary) -> bool: return ItemPiles.of(PlayerData.item(e.id)) == "ore").map(func(e: Dictionary) -> StringName: return e.id) == [keep], "Store all on Ore stores the ore, and the favourite stays")
	PlayerData.toggle_favorite(keep)
	chest._move_pile("pack", "part")
	chest._move_pile("pack", "armor")
	await _frames(60)
	ok(_total() == all, "nothing is lost or doubled on the way")
	ok(Stash.used(Stash.LILY) <= Stash.LILY_ROOM, "the chest is not overfull (%d)" % Stash.used(Stash.LILY))
	await _shot("chest")
	chest._move_pile("stash", "ore")
	await _frames(40)
	ok(not Stash.items(Stash.LILY).any(func(e: Dictionary) -> bool: return ItemPiles.of(PlayerData.item(StringName(e.id))) == "ore") and _total() == all, "Take all brings the ore back")
	chest._fold("pack", "part")
	await _frames(40)
	chest.close()
	await _frames(40)

	# --- a counter
	var shop := ShopMenu.new()
	world.add_child(shop)
	for which: String in ["stall_loot", "armory"]:
		var info := ShopCatalog.get_shop(which)
		if info.is_empty():
			continue
		shop.open(info)
		await _frames(90)
		var wrong := []
		for p: Dictionary in ItemPiles.sort(PlayerData.bag):
			var wants: bool = p.entries.any(func(e: Array) -> bool: return ShopCatalog.sell_price(info, e[1]) > 0)
			var open: bool = p.entries.any(func(e: Array) -> bool: return shop._yours.place_of("pack", e[0]) >= 0)
			if wants != open:
				wrong.append(p.pile)
		ok(wrong.is_empty(), "%s: what they buy lies open, the rest is folded %s" % [which, wrong])
		await _shot("shop_" + which)
		var first: Dictionary = shop._yours.first()
		if not first.is_empty() and ShopCatalog.sell_price(info, PlayerData.item(first.id)) > 0:
			var next: Dictionary = shop._yours.beside("pack", first.index)
			shop._select("pack", first.index, first.id)
			var had := PlayerData.count_of(first.id)
			shop._act(true)
			await _frames(40)
			ok(PlayerData.count_of(first.id) < had, "%s: sold %s" % [which, first.id])
			if PlayerData.count_of(first.id) == 0:
				ok(shop._sel.get("id", &"") == next.id, "%s: the next one in the pile is picked" % which)
		shop.close()
		await _frames(40)
	print("PILES TEST ", "PASSED" if _fails == 0 else "FAILED (%d)" % _fails)
	quit(mini(_fails, 1))
