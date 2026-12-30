extends SceneTree
## What a counter costs the frame: opening, buying, selling, "sell all", cold and warm, and that trade stays right.
##   godot --headless --path . --script res://tests/shop_cost_test.gd [-- --only-times]      (run it alone)

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	fails += int(not good)


## The call and the frames after it, in ms. Of several `times` the middle one counts: this machine has hiccups of its own.
func _cost(what: String, f: Callable, times := 1, limit := 14.0) -> void:
	var all: Array[float] = []
	for k in times:
		for i in 20:
			await process_frame
		var t := Time.get_ticks_usec()
		f.call()
		var worst := (Time.get_ticks_usec() - t) / 1000.0
		for i in 40:
			t = Time.get_ticks_usec()
			await process_frame
			worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
		all.append(worst)
	all.sort()
	ok(all[times / 2] <= limit, "%-34s longest frame %5.1f ms   %s" % [what, all[times / 2], all if times > 1 else ""])


func _rows(box: Container) -> Array:
	return box.get_children().filter(func(c: Node) -> bool: return c is Button and c.visible and not c is ItemPiles.Heading)


## The places in the bag as the piles lay them out: what this keeper buys, or (at a chest) all.
func _laid(shop: Dictionary) -> Array:
	var out := []
	for p: Dictionary in ItemPiles.sort(PlayerData.bag):
		if shop.is_empty() or p.entries.any(func(e: Array) -> bool: return ShopCatalog.sell_price(shop, e[1]) > 0):
			out.append_array(p.entries.map(func(e: Array) -> int: return e[0]))
	return out


func _agree(menu: ShopMenu, what: String) -> void:
	for i in 60:
		await process_frame
	var bag := PlayerData.bag.map(func(e: Dictionary) -> String: return PlayerData.item(e.id).name)
	var rows := _rows(menu._pack)
	var laid := _laid(menu.shop)
	var good := rows.size() == laid.size()
	for i in rows.size():
		var label: Label = rows[i].get_child(0).get_child(1).get_child(0)
		good = good and rows[i].get_meta("index") == laid[i] and label.text.begins_with(bag[laid[i]])
	ok(good, "%s: your side shows what you have, in order (%d)" % [what, bag.size()])
	var pressed: Array = _rows(menu._pack) + _rows(menu._wares)
	pressed = pressed.filter(func(b: Button) -> bool: return b.button_pressed)
	ok(pressed.size() == 1 and pressed[0].get_meta("side") == menu._sel.side and pressed[0].get_meta("index") == menu._sel.index and pressed[0].has_focus(), "%s: one row is picked, and has the focus" % what)


## Ten presses in ten frames, also while rows are still coming: gold and goods add up.
func _trade_is_right(menu: ShopMenu) -> void:
	var shop := ShopCatalog.get_shop("apothecary")
	PlayerData.gold = 5000
	PlayerData.bag.clear()
	for thing: StringName in [&"cinder_ore", &"boar_tusk", &"iron_sword", &"wolf_pelt"]:
		PlayerData.add_item(thing, 3)
	menu.open(shop)
	await process_frame
	var w: Dictionary = ShopCatalog.wares(shop)[1]
	var id := StringName(w.id)
	var had := PlayerData.count_of(id)
	menu._select("wares", 1, id)
	var n := mini(10, int(w.count) - 1)
	for i in n:
		menu._act(false)
		await process_frame
	ok(PlayerData.count_of(id) - had == n and PlayerData.gold == 5000 - n * ShopCatalog.buy_price(PlayerData.item(id)), "%d quick presses buy %d for the right price" % [n, n])
	await _agree(menu, "after buying")
	menu.close()
	menu.open(ShopCatalog.get_shop("stall_loot"))
	await _agree(menu, "at the next counter")
	var first := StringName(PlayerData.bag[0].id)
	var many: int = PlayerData.bag[0].count
	var second := StringName(PlayerData.bag[1].id)
	var others: int = PlayerData.count_of(second)
	menu._select("pack", 0, first)
	for i in many:
		menu._act(false)
	ok(PlayerData.count_of(first) == 0 and PlayerData.count_of(second) == others, "a stack sold in one frame, and nothing after it")
	await _agree(menu, "after selling")
	menu._select("pack", 1, StringName(PlayerData.bag[1].id))
	var was := PlayerData.bag.duplicate(true)
	menu._sel.id = &"gone"
	menu._act(false)
	ok(PlayerData.bag == was, "what isn't there isn't sold")
	menu._sell_all_loot()
	await _agree(menu, "after selling all")
	menu.close()


## The largest interface: two parts at a time, everything whole and in reach.
func _large(menu: ShopMenu) -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_factor = 1.5
	menu.open(ShopCatalog.get_shop("emberforge"))
	for page: String in ["wares", "work", "pack"]:
		for i in 60:
			await process_frame
		var view := menu._root.get_viewport_rect().grow(0.5)
		ok(menu._page() == page and range(3).all(func(i: int) -> bool: return not menu._body.get_child(i).visible or view.encloses(menu._body.get_child(i).get_global_rect())), "interface 1.5: %s stands whole in the picture" % page)
		ok(menu._sel.side == {"wares": "wares", "work": "forge", "pack": "pack"}[page] and root.gui_get_focus_owner().is_visible_in_tree(), "    and its first row has the focus")
		var cut := menu._root.find_children("*", "Label", true, false).filter(func(l: Label) -> bool:
			return l.is_visible_in_tree() and l.autowrap_mode == TextServer.AUTOWRAP_OFF and l.get_parent().get_parent().get_parent() is Button and l.get_index() == 0 \
					and l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x > l.size.x + 1.5)
		ok(cut.is_empty(), "    and every name can be read %s" % [cut.map(func(l: Label) -> String: return l.text)])
		menu._turn(1)
	menu.close()
	root.content_scale_factor = 1.0
	for i in 60:
		await process_frame


## A full chest and a full pack: moving things both ways.
func _chest(world: Node) -> void:
	var menu := StashMenu.new()
	world.add_child(menu)
	PlayerData.bag.clear()
	PlayerData.bag_capacity = 42
	var ids: Array = ItemCatalog.all_ids()
	for i in 40:
		PlayerData.bag.append({"id": StringName(ids[i * 3]), "count": 1 + i % 3})
	Stash.items(Stash.LILY).clear()
	for i in 25:
		Stash.items(Stash.LILY).append({"id": String(ids[i * 3 + 1]), "count": 1})
	for r in 2:
		SaveGame.extra["piles"] = {"pack/weapon": true, "pack/armor": true, "stash/weapon": true, "stash/armor": true}
		var n := "chest %s" % ("cold" if r == 0 else "warm")
		await _cost(n + ": open", func() -> void: menu.open(Stash.LILY))
		for i in 60:
			await process_frame
		var id: StringName = menu._yours._rows[2].id
		var kept := Stash.used(Stash.LILY)
		await _cost(n + ": store", func() -> void: menu._yours._rows[2].node.pressed.emit(), 1)
		ok(menu._pack.get_child(2).has_focus() and Stash.used(Stash.LILY) == kept + 1, "%s: %s is in the chest, the focus stays there" % [n, id])
		await _cost(n + ": take", func() -> void: menu._kept._rows[1].node.pressed.emit(), 1)
		var rows := _rows(menu._pack)
		ok(rows.size() == PlayerData.bag.size() and range(rows.size()).all(func(i: int) -> bool: return rows[i].get_meta("index") == _laid({})[i]), "%s: your side is whole and in order (%d)" % [n, rows.size()])
		await _cost(n + ": store all loot", func() -> void: menu._store_loot())
		await _cost(n + ": close", func() -> void: menu.close())


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	SaveGame.new_game("metal", "male", "T")
	PlayerData.started = false
	PlayerData.ensure_started()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var menu := ShopMenu.new()
	world.add_child(menu)
	for i in 60:
		await process_frame
	for r in 2:
		for id: String in ["emberforge", "armory", "stall_loot"]:
			var shop := ShopCatalog.get_shop(id)
			if shop.is_empty():
				continue
			PlayerData.gold = 5000
			PlayerData.bag.clear()
			for thing: StringName in [&"cinder_ore", &"boar_tusk", &"health_potion", &"iron_sword", &"leather_cap", &"moss_clump", &"quartz_shard", &"wolf_pelt", &"iron_ring", &"old_map", &"trail_ration", &"oak_staff"]:
				PlayerData.add_item(thing, 3)
			var n := "%s %s" % [id, "cold" if r == 0 else "warm"]
			await _cost(n + ": open", func() -> void: menu.open(shop), 1, 16.6 if r == 0 and id == "emberforge" else 14.0)      # the first of all: one frame at 60
			if not ShopCatalog.wares(shop).is_empty():
				menu._select("wares", 0, StringName(ShopCatalog.wares(shop)[0].id))
				await _cost(n + ": buy", func() -> void: menu._act(false), 3)
			if menu._has_work():
				await _cost(n + ": upgrade page", func() -> void: menu._turn(1))
				await _cost(n + ": back to the wares", func() -> void: menu._turn(-1))
			menu._select("pack", 0, StringName(PlayerData.bag[0].id))
			await _cost(n + ": sell", func() -> void: menu._act(false), 3)
			await _cost(n + ": sell all", func() -> void: menu._sell_all_loot())
			await _cost(n + ": close", func() -> void: menu.close())
	await _trade_is_right(menu)
	await _chest(world)
	await _large(menu)
	print("SHOP COST %s" % ("PASSED" if fails == 0 else "FAILED %d" % fails))
	OS.kill(OS.get_process_id())
