extends SceneTree
## Opens every page of the in-game menu and saves a screenshot of each to
## user://shots/menu_<tab>.png. Needs a renderer (not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/menus_shots.gd            # over the outpost
##   godot --audio-driver Dummy --path . --script res://tests/menus_shots.gd -- --plain # over a plain backdrop
## Also checks basic behaviour (equip, quest tracking, learning a skill).

const TABS := ["inventory", "quests", "skills", "map", "creatures", "chronicle", "friends", "settings"]

var _fails := 0


func _initialize() -> void:
	root.size = Vector2i(1920, 1080)
	_run.call_deferred()


func _check(cond: bool, what: String) -> void:
	if not cond:
		_fails += 1
		push_error("FAIL: " + what)
	else:
		print("ok   ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	var plain := "--plain" in OS.get_cmdline_user_args()
	if plain:
		var bg := ColorRect.new()
		bg.color = Color(0.35, 0.45, 0.55)
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		var holder := Node.new()
		root.add_child(holder)
		holder.add_child(bg)
		current_scene = holder
	else:
		change_scene_to_file("res://scenes/main.tscn")
		await _frames(90)
	var menu: GameMenu = current_scene.find_child("GameMenu", true, false)
	if menu == null:
		menu = GameMenu.new()
		current_scene.add_child(menu)
		await _frames(2)

	# Behaviour.
	PlayerData.ensure_started()
	_check(PlayerData.bag.size() > 0, "starting bag has items")
	_check(PlayerData.equipment.has("main_hand"), "starts with a weapon in hand")
	var before := PlayerData.bag.size()
	_check(PlayerData.unequip("main_hand"), "unequip main hand")
	_check(PlayerData.bag.size() == before + 1, "unequipped item went to the bag")
	var idx := -1
	for i in PlayerData.bag.size():
		if PlayerData.item(PlayerData.bag[i].id).slot == "main_hand":
			idx = i
	_check(PlayerData.equip(idx), "equip from bag")
	var pts := PlayerData.skill_points
	_check(PlayerData.learn(&"martial_edge"), "learn a skill with a free point")
	_check(PlayerData.skill_points == pts - 1, "skill point spent")
	_check(not PlayerData.learn(&"martial_hold"), "capstone stays locked")
	_check(PlayerData.get_quest(&"a_bed_for_the_night").size() > 0, "main quest exists")

	var dir := "user://shots"
	DirAccess.make_dir_recursive_absolute(dir)
	for t in TABS:
		menu.open(t)
		await _frames(40 if t == "map" else 20)
		if t == "inventory":
			var inv = menu._tabs["inventory"]
			var first = inv.bag_slots()[1] if inv.bag_slots().size() > 1 else inv.reveal(0)
			inv._on_slot_selected(first)
			await _frames(5)
		if t == "map":
			# The beyond chart is drawn on a worker thread the first time.
			for i in 600:
				if MapCharts.beyond_texture:
					break
				MapCharts.beyond()
				await _frames(1)
		var img := root.get_texture().get_image()
		img.save_png("%s/menu_%s.png" % [dir, t])
		print("shot ", t)
	# Second map page.
	var map_tab = menu._tabs.get("map")
	if map_tab:
		menu.open("map")
		map_tab._set_mode("beyond")
		for i in 600:
			if MapCharts.beyond_texture:
				break
			await _frames(1)
		await _frames(30)
		root.get_texture().get_image().save_png(dir + "/menu_map_beyond.png")
		map_tab._set_mode("outpost")
		await _frames(30)
		map_tab._view._zoom = map_tab._view._min_zoom * 2.4
		map_tab._view._apply()
		await _frames(10)
		root.get_texture().get_image().save_png(dir + "/menu_map_zoom.png")
	var friends = menu._tabs.get("friends")
	if friends:
		menu.open("friends")
		friends._view = "grudges"
		friends._selected = ""
		friends.refresh()
		await _frames(15)
		root.get_texture().get_image().save_png(dir + "/menu_friends_grudges.png")
	menu.close()
	await _frames(20)
	_check(not menu.is_open, "menu closes")

	# New journey from the title screen: honest start, then save and restore.
	var keep_loaded := SaveGame.loaded
	var keep_extra := SaveGame.extra
	var keep_gold := SaveGame.gold
	SaveGame.loaded = true
	SaveGame.extra = {}
	SaveGame.gold = 0
	PlayerData.started = false
	PlayerData.ensure_started()
	_check(PlayerData.gold == 0, "new journey starts with no gold")
	_check(not PlayerData.bag.any(func(e): return PlayerData.item(e.id).kind in ["loot", "relic", "map"]), "new journey has no sample loot")
	_check(PlayerData.quests.is_empty(), "new journey has no sample quests")
	PlayerData.add_gold(7)
	PlayerData.add_item(&"cinder_ore", 2)
	PlayerData.save(false)
	var bag_before := PlayerData.bag.size()
	PlayerData.started = false
	PlayerData.bag = []
	PlayerData.ensure_started()
	_check(PlayerData.bag.size() == bag_before and PlayerData.count_of(&"cinder_ore") == 2, "bag restored from SaveGame.extra")
	_check(PlayerData.gold == 7, "gold restored")
	SaveGame.loaded = keep_loaded
	SaveGame.extra = keep_extra
	SaveGame.gold = keep_gold
	print("shots in ", ProjectSettings.globalize_path(dir))
	print("FAILED %d" % _fails if _fails else "ALL PASSED")
	quit(1 if _fails else 0)
