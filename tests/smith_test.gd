extends SceneTree
## The keepers of the houses stand at their counters and trade: every shop with a building, at noon on
## day 7, and Holt at the Emberforge in his face-to-the-door place and with the forge open.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/smith_test.gd

const Merchants := preload("res://scripts/ui/menus/outpost_merchants.gd")


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	await process_frame
	SaveGame.intro_done = true
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var outpost: Node = world.find_child("Outpost", true, false)
	while not outpost.is_built:
		await process_frame
	for i in 200:
		await process_frame
	WorldTime.set_time(7, 12.0)
	var desk: Node = world.find_children("*", "OutpostMerchants", true, false)[0]
	var player: Node3D = world.get_node("Player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var bad: Array = []
	for shop: Dictionary in ShopCatalog.everybody():
		if ShopCatalog.away(shop):
			continue
		var at: Array = desk.stands.filter(func(st: Dictionary) -> bool: return st.shop.id == shop.id)
		if at.is_empty():
			bad.append("%s has no counter" % shop.id)
			continue
		if not shop.has("building"):
			continue
		var st: Dictionary = at[0]
		player.global_position = st.pos + Vector3(-sin(st.yaw), 0.3, -cos(st.yaw)) * 2.2
		for i in 90:
			await physics_frame
		var there: bool = is_instance_valid(st.body) and (st.body as Node3D).global_position.distance_to(st.pos) < 1.5 and (st.body as Node3D).visible
		print("  %s: %s at %s, %s" % [shop.building, shop.keeper, (st.pos as Vector3).round(), "there" if there else "MISSING"])
		if not there:
			bad.append(shop.id)
		if shop.id == "emberforge":
			desk.open_shop(shop, st)
			for i in 30:
				await process_frame
			print("  forge open: %s, trading: %s, wares %d" % [shop.get("forge", false), desk.shop_menu.is_open, ShopCatalog.wares(shop).size()])
			if not desk.shop_menu.is_open:
				bad.append("Holt does not trade")
			desk.shop_menu.close()
			for i in 10:
				await process_frame
	print("smith_test: ", "PASS" if bad.is_empty() else "FAIL %s" % [bad])
	OS.kill(OS.get_process_id())
