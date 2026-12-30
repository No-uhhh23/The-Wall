extends SceneTree
## Working the anvil oneself at the Emberforge, in the real town: bought at Holt's counter, worked
## well once and left with Esc once. Both times the weapon is better and the player gets the game back.
##   godot --headless --fixed-fps 60 --path . --script res://tests/anvil_test.gd

const WeaponUpgrade := preload("res://scripts/items/weapon_upgrade.gd")

var bad: Array = []


func _check(ok: bool, what: String) -> void:
	print("  ", "ok    " if ok else "WRONG ", what)
	if not ok:
		bad.append(what)


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	SaveGame.intro_done = true
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var outpost: Node = world.find_child("Outpost", true, false)
	while not outpost.is_built or get_first_node_in_group("anvil_station") == null:
		await process_frame
	for i in 100:
		await process_frame
	WorldTime.set_time(3, 12.0)
	var desk: Node = world.find_children("*", "OutpostMerchants", true, false)[0]
	var station: Node = get_first_node_in_group("anvil_station")
	var stand: Dictionary = desk.stands.filter(func(st: Dictionary) -> bool: return st.shop.id == "emberforge")[0]
	var player: Node3D = world.get_node("Player")
	player.global_position = stand.pos + Vector3(-sin(stand.yaw), 0.3, -cos(stand.yaw)) * 2.2
	PlayerData.gold = 50000
	PlayerData.add_item(&"arming_sword", 1)
	for k in 2:      # whatever the next two levels take
		for e: Dictionary in WeaponUpgrade.needs(StringName("arming_sword" + ("+1" if k else ""))).items:
			PlayerData.add_item(e.id, 20)
	for well: bool in [true, false]:
		desk.open_shop(stand.shop, stand)
		for i in 30:
			await process_frame
		var shop: Node = desk.shop_menu
		var list := WeaponUpgrade.owned()
		var at := -1
		for i in list.size():
			if String(list[i].id).begins_with("arming_sword"):
				at = i
		_check(at >= 0, "the sword lies on the forge's list")
		if at < 0:
			break
		var before := WeaponUpgrade.level_of(list[at].id)
		var first: Dictionary = WeaponUpgrade.needs(list[at].id).items[0]
		var ore := PlayerData.count_of(first.id)
		var needs := int(first.count)
		_check(WeaponUpgrade.blocker(list[at].id) == "", "nothing stands in its way %s" % WeaponUpgrade.blocker(list[at].id))
		shop._select("forge", at, list[at].id)
		for i in 5:
			await process_frame
		_check(shop._detail.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.begins_with("WORK THE ANVIL")), "the button is there")
		shop._by_hand()
		await process_frame
		_check(station.is_open and not shop.is_open, "the anvil opens and the shop shuts")
		var frames := 0
		while station.is_open and frames < 6000:
			await process_frame
			frames += 1
			if well:
				station.hold_test = station.step == "heat" and station.warmth < 0.80
				if station.step == "strike" and station.ring >= 0.99 or station.step == "done":
					station.tap()
			elif frames == 60:
				var esc := InputEventKey.new()
				esc.physical_keycode = KEY_ESCAPE
				esc.pressed = true
				Input.parse_input_event(esc)
		station.hold_test = false
		_check(frames < 6000, "it ends (%.0f s)" % (frames / 60.0))
		for i in 30:
			await process_frame
		var now := 0
		for e: Dictionary in WeaponUpgrade.owned():
			if String(e.id).begins_with("arming_sword"):
				now = maxi(now, WeaponUpgrade.level_of(e.id))
		_check(now == before + 1, "sword from +%d to +%d" % [before, now])
		var want: int = station.ore_left(station.total(), needs) if well else 0
		_check(PlayerData.count_of(first.id) == ore - needs + want, "ore %d, %d used, %d back" % [ore, needs, want])
		if well:
			_check(want > 0, "clean work leaves ore over")
		var hands: Node = world.find_child("PlayerController", true, false)
		_check(hands != null and hands.process_mode == Node.PROCESS_MODE_INHERIT, "the player can move again")
		_check(player.look.visible and root.get_camera_3d() != station.cam, "the camera is back behind the player")
		_check(not paused, "the world runs")
	print("anvil_test: ", "PASS" if bad.is_empty() else "FAIL %s" % [bad])
	OS.kill(OS.get_process_id())
