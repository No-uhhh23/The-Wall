extends SceneTree
## Headless check of storage and land (scripts/housing/): renting at the
## Stash House (tiers, rent, sealing, arrears, credit, the free week, old
## saves), the seven manors (buying, rooms, the second storey, chests, things on
## show, paying back the plots of before) and the outpost side (prompts, dialogue
## flows, every plot free and reachable, every room walkable, sleeping, travel).
##   godot --headless --path . --script res://tests/housing_test.gd [-- --rules]
## --rules: only the first part, without the town (5 s).
## Uses (and erases) the save slot, like the other save tests.

var fails := 0
var checks := 0
var _answers: Array = []
var _flow_done := false


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _fresh(gold: int) -> void:
	SaveGame.new_game("metal", "male")
	SaveGame.extra.clear()
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.gold = gold
	WorldTime.frozen = true
	WorldTime.set_time(1, 10.0)


func _run() -> void:
	# --- Renting ----------------------------------------------------------------
	_fresh(100)
	StorehouseLease.migrate()
	ok(not StorehouseLease.has_lease(), "new journey rents nothing")
	PlayerData.add_item(&"cinder_ore", 3)
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 1) != "", "no lease, no storing")
	ok(StorehouseLease.start_free_week() == "", "free first week")
	ok(StorehouseLease.capacity() == 15 and StorehouseLease.paid_through() == 7, "free week = shelf through day 7")
	ok(StorehouseLease.start_free_week() != "", "free week only once")
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 3) == "", "store ore on the shelf")
	ok(Stash.deposit_gold(20) == "" and Stash.gold() == 20, "store gold")
	WorldTime.set_time(7, 23.0)
	ok(StorehouseLease.days_left() == 1 and not StorehouseLease.is_sealed(), "last day still open")
	ok(StorehouseLease.reminder() != "", "reminded on the last day")
	ok(StorehouseLease.reminder() == "", "reminded once a day")
	WorldTime.set_time(8, 6.0)
	ok(StorehouseLease.is_sealed(), "sealed after the rent runs out")
	ok(Stash.withdraw(0, 1) != "" and Stash.withdraw_gold(5) != "", "sealed: nothing comes out")
	ok(StorehouseLease.arrears() == 2, "one day owed on a shelf = 2 gold (got %d)" % StorehouseLease.arrears())
	WorldTime.set_time(40, 6.0)
	ok(StorehouseLease.days_overdue() == StorehouseLease.ARREARS_CAP_DAYS, "arrears are capped")
	ok(StorehouseLease.arrears() == 16, "14 days of shelf = 16 gold (got %d)" % StorehouseLease.arrears())
	var g := PlayerData.gold
	ok(StorehouseLease.settle() == "", "settle up")
	ok(PlayerData.gold == g - 24, "paid arrears + a week (24), paid %d" % (g - PlayerData.gold))
	ok(StorehouseLease.paid_through() == 46 and not StorehouseLease.is_sealed(), "open again through day 46")
	ok(Stash.items().size() == 1 and Stash.gold() == 20, "nothing was lost while sealed")
	# Upgrading credits unused days; extending has a limit.
	WorldTime.set_time(43, 6.0)   # 4 days left on the shelf
	var q := StorehouseLease.quote(1, 1)
	ok(q.credit == 4 and q.cost == 21, "bay costs 25 - 4 credit = 21 (got %s)" % q)
	g = PlayerData.gold
	ok(StorehouseLease.rent(1, 1) == "" and PlayerData.gold == g - 21, "switch to a bay")
	ok(StorehouseLease.capacity() == 35 and StorehouseLease.paid_through() == 49, "bay through day 49")
	ok(StorehouseLease.quote(1, 4).error != "", "can't pay more than 4 weeks ahead")
	PlayerData.gold = 200
	ok(StorehouseLease.rent(1, 2) == "" and StorehouseLease.paid_through() == 63, "extend 2 weeks")
	PlayerData.gold = 3
	ok(StorehouseLease.rent(2, 4) != "", "can't afford a month of strongroom")
	ok(StorehouseLease.end_lease() != "", "can't give back a space with things in it")
	ok(StorehouseLease.status_text().begins_with("Storage bay"), "status names the space")
	# Downsizing below what you keep is refused.
	PlayerData.gold = 500
	for i in 16:
		PlayerData.add_item(&"arming_sword", 1)
	for i in 16:
		Stash.deposit(_bag_index(&"arming_sword"), 1)
	ok(Stash.used() == 17, "17 things stored (got %d)" % Stash.used())
	ok(StorehouseLease.quote(0, 1).error != "", "a shelf can't hold 17 things")
	# Old saves keep their stash.
	_fresh(0)
	SaveGame.extra["stash"] = {"items": [{"id": "cinder_ore", "count": 4}, {"id": "arming_sword", "count": 1}], "gold": 9}
	StorehouseLease.migrate()
	ok(StorehouseLease.tier() == 0 and StorehouseLease.days_left() == 7, "old stash gets a week on a shelf")
	ok(Stash.withdraw(0, 1) == "", "and stays usable")

	# --- Manors -----------------------------------------------------------------
	ok(Homestead.PLOTS.size() == 7, "seven plots")
	var prices := Homestead.PLOTS.map(func(i: Dictionary) -> int: return i.price)
	ok(prices.all(func(v: int) -> bool: return prices.count(v) == 1), "seven different prices")
	_fresh(800)
	ok(Homestead.buy(0) != "", "can't buy Stormlee with 800")
	_fresh(1000)
	ok(Homestead.buy(0) == "" and PlayerData.gold == 100 and Homestead.manor_name() == "Stormlee Manor", "bought Stormlee for 900")
	ok(Homestead.buy(1) != "", "one plot only")
	ok(Homestead.capacity() == 30, "the trunk holds 30")
	PlayerData.add_item(&"cinder_ore", 2)
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 2, Stash.HOME) == "", "store at home")
	WorldTime.set_time(3, 14.0)
	ok(Homestead.order_room("armor", "west") != "", "can't afford a room with 100")
	PlayerData.gold = 100000
	ok(Homestead.order_upper() != "", "no second storey before the ground floor is whole")
	ok(Homestead.order_room("armor", "up_west") != "", "no room upstairs without a second storey")
	ok(Homestead.order_room("armor", "west") == "" and PlayerData.gold == 99500, "order the armor room (500)")
	ok(Homestead.order_room("weapons", "east") != "", "one job at a time")
	WorldTime.set_time(4, 5.5)
	ok(Homestead.update() == "", "not done before dawn")
	WorldTime.set_time(4, 6.0)
	ok(Homestead.update() == "armor room" and Homestead.room("west").kind == "armor", "armor room stands at dawn")
	ok(Homestead.order_room("armor", "east") != "", "no two armor rooms")
	# chests
	ok(Stash.access_error("manor/west/0") != "", "no chest yet")
	for k in 4:
		ok(Homestead.buy_chest("west") == "", "chest %d" % (k + 1))
	ok(Homestead.buy_chest("west") != "", "no fifth chest")
	PlayerData.add_item(&"cinder_ore", 5)
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 5, "manor/west/3") == "" and Stash.used("manor/west/3") == 1 and Stash.used("manor/west/2") == 0, "every chest keeps its own things")
	ok(Stash.capacity("manor/west/3") == 20 and Stash.capacity("manor/west/4") == 0, "20 spaces, no fifth chest")
	# all of it
	for k in 3:
		_build(["weapons", "relics", "trophies"][k], ["east", "northwest", "northeast"][k])
	ok(Homestead.ground_done() and not Homestead.can_travel(), "ground floor whole, no fast travel yet")
	ok(Homestead.order_upper() == "", "order the second storey")
	WorldTime.minutes = Homestead.ready_at() + 1.0
	ok(Homestead.update() == "second storey" and Homestead.can_travel() and Homestead.free_slots().size() == 3, "second storey: three empty rooms, and the way home on the map")
	for k in 3:
		_build(["great_hall", "library", "bedchamber"][k], Homestead.UPSTAIRS[k])
	ok(Homestead.finished(), "the whole manor")
	# on show, and turning a room into another
	Homestead.put_up("east", 0, &"arming_sword")
	ok(Homestead.shown("east", 0) == ["arming_sword"], "a sword on the wall")
	var copy: Dictionary = str_to_var(var_to_str(SaveGame.extra))
	SaveGame.extra = copy
	ok(Homestead.shown("east", 0) == ["arming_sword"] and Homestead.finished(), "kept through a save")
	ok(Homestead.refit("east", "garden_room") == "" and Homestead.room("east").kind == "garden_room", "weapon room becomes a garden room")
	ok(Stash.items(Stash.HOME).any(func(e: Dictionary) -> bool: return e.id == "arming_sword"), "and the sword is in the trunk")
	# The keeper's cart.
	StorehouseLease.start_free_week()
	PlayerData.add_item(&"cinder_ore", 5)
	Stash.deposit(_bag_index(&"cinder_ore"), 5)
	Stash.deposit_gold(30)
	ok(Stash.move_all(Stash.STASH, Stash.HOME) == 5 and Stash.gold(Stash.HOME) == 30, "cart moves the ore and the gold")
	# A save from before the manors: paid back in full, nothing stored is lost.
	_fresh(10)
	SaveGame.extra["homestead"] = {"plot": 0, "stage": 1, "building": 2, "ready_at": 0.0}
	SaveGame.extra["home_store"] = {"items": [{"id": "cinder_ore", "count": 4}], "gold": 7}
	ok(Homestead.settle_old() == 1400 + 450 + 1400 and PlayerData.gold == 3260, "old plot, shed and storehouse paid back")
	ok(Homestead.settle_old() == 0 and PlayerData.gold == 3260, "once")
	ok(not Homestead.owns() and Housing.old_goods() and Stash.access_error(Stash.HOME) == "", "Maud has what was stored there")
	ok(Stash.deposit(0, 1, Stash.HOME) != "" or PlayerData.bag.is_empty(), "but takes nothing more")
	ok(Stash.withdraw(0, 4, Stash.HOME) == "" and Stash.withdraw_gold(7, Stash.HOME) == "" and not Housing.old_goods(), "all of it comes back")
	if "--rules" in OS.get_cmdline_user_args():
		_done()
		return

	# --- The outpost --------------------------------------------------------------
	_fresh(5000)
	SaveGame.intro_done = true
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	var housing: Housing = null
	for i in 6000:
		await process_frame
		var s := current_scene
		if s and s.get_node_or_null("Housing") and s.get_node("Housing").site:
			housing = s.get_node("Housing")
			if housing._ready_done:
				break
	ok(housing != null, "Housing added to the outpost")
	if housing == null:
		_done()
		return
	var main := current_scene
	var hosts: Node = main.get_node("OutpostHosts")
	var site := housing.site
	ok(site.plots.size() == 7, "seven plots in town")
	ok(_has_interaction(hosts, "Rent storage space"), "keeper offers storage")
	for i: Dictionary in Homestead.PLOTS:
		ok(_has_interaction(hosts, "Look at %s (%d gold)" % [i.name, i.price]), "sign of " + i.name)
	print("[housing] town ready after %d s" % (Time.get_ticks_msec() / 1000))
	ok(housing.keeper_spot != Vector3.ZERO, "keeper stands behind the Stash House counter")
	# Free week through the keeper's dialogue, then the screen opens.
	await _flow(housing.stash_desk, [0])
	ok(StorehouseLease.has_lease() and StorehouseLease.tier() == 0, "dialogue: took the free week")
	ok(housing.stash_menu.is_open and housing.stash_menu.where == Stash.STASH, "stash screen opened")
	housing.stash_menu.close()
	ok(_has_interaction(hosts, "Open your stash"), "prompt becomes 'Open your stash'")
	# Upgrade to a bay through the dialogue: Change my space -> bay -> pay.
	var g2 := PlayerData.gold
	await _flow(housing.stash_desk, [2, 1, 0])
	ok(StorehouseLease.tier() == 1 and PlayerData.gold < g2, "dialogue: rented a bay")
	housing.stash_menu.close()
	var player: Adventurer = main.get_node("Player")
	player.get_node("PlayerController").set_physics_process(false)
	# Nothing wild grows on a manor's land. (Headless keeps no MultiMesh places: ask the plan.)
	var wild: Dictionary = load("res://scripts/outpost/town/places/meadow.gd").begin(main.get_node("Outpost/Town"))
	while not wild.done:      # planned on a worker
		await process_frame
	var grown := [0, 0]
	for beds: Dictionary in wild.plants.values():
		for bed: Array in beds.values():
			for e: Array in bed:
				var p: Vector3 = (e[0] as Transform3D).origin
				grown[int(Homestead.on_land(Vector2(p.x, p.z)))] += 1
	ok(grown[0] > 1000 and grown[1] == 0, "wild flowers keep off the plots: %d outside, %d on them" % grown)
	# Every plot is free of other things, and one can walk to it from the street.
	for i in 7:
		_plot_free(main, site, i)
		var way: Array = Homestead.PLOTS[i].way.duplicate()
		way.reverse()
		ok(await _walk(player, way.map(func(p: Vector2) -> Vector3: return Vector3(p.x, site.gy(p.x, p.y), p.y)) + [site._on(i, 0, 11)]), "walk from the street onto " + Homestead.PLOTS[i].name)
	# Buy one at its sign, build a room.
	PlayerData.gold = 100000
	await _flow(housing.plot_gate.bind(3), [0])
	ok(Homestead.plot() == 3, "dialogue: bought Oathstone")
	await _built(site)
	ok(site.home != null and site.house.have == ["hall"], "the cottage stands")
	ok(_has_interaction(hosts, "Plan building work"), "gate offers building work")
	ok(_has_interaction(hosts, "Read the sign (Stormlee)"), "other plots no longer for sale to you")
	ok(await _walk(player, [site._on(3, 0, 16.5), site._on(3, 0, 12), _in(site, 0, 9.4), _in(site, 0, 6.0), _in(site, -1.2, 1.6), _in(site, 0, 0.6)]), "walk through the front door to the trunk")
	# "Sleep" only beside the bed and looking at it; the door comes first when you look at that.
	var bed := site.home.global_transform * Transform3D(Basis(), site.house.hall_bed)
	ok(await _offered(site, bed * Vector3(-1.0, 0, 0), bed.origin) == "Sleep", "beside the bed, looking at it")
	ok(await _offered(site, bed * Vector3(-1.0, 0, 0), bed * Vector3(-9, 0, 0)) != "Sleep", "not with your back to it")
	ok(await _offered(site, bed * Vector3(-1.0, 0, -0.6), _in(site, 0, 8.2)) != "Sleep", "nor on the way to the door")
	ok(await _offered(site, bed * Vector3(-2.0, 0, 0), bed.origin) != "Sleep", "nor from the middle of the room")
	for z: float in [6.3, 6.9]:
		var says := await _offered(site, _in(site, 0, z), _in(site, 0, 9))
		ok(says.ends_with("the door"), "facing the front door you get the door (%s)" % says)
	var inn: Dictionary = main.outpost.town.building_named("LastHearthInn")
	var side := hosts.spot("FirstNightBed") as Vector3
	var into: Vector3 = inn.node.global_basis.x
	ok(await _offered(site, side, side + into) == "Sleep" and await _offered(site, side, side - into) != "Sleep" and await _offered(site, side - into * 0.8, side + into) != "Sleep", "the same in Room 1 at the inn")
	player.global_position = _in(site, 0, 0.6)
	ok(_prompt_here(site, "trunk") and site.prompt("trunk") == "Open your trunk", "trunk in reach")
	await _flow(housing.use.bind("trunk", 3, "", 0), [])
	ok(housing.stash_menu.is_open and housing.stash_menu._title.text == "OATHSTONE MANOR", "trunk screen")
	housing.stash_menu.close()
	await _flow(housing.plot_gate.bind(3), [0, 0, 0])
	ok(Homestead.work().get("kind", "") == "armor" and Homestead.work().slot == "west", "dialogue: armor room ordered")
	await _built(site)
	ok(site._work != null, "scaffolding up")
	# Sleep: the night passes and the room stands.
	var nights := SaveGame.nights_slept
	WorldTime.frozen = false
	WorldTime.set_time(WorldTime.day(), 22.0)
	housing.use_bed()
	for f in 900:
		await process_frame
		if Homestead.rooms().size() == 1 and not site._busy:
			break
	ok(SaveGame.nights_slept == nights + 1 and Homestead.rooms().size() == 1, "slept in your own bed, the armor room stands")
	await _frames(100)
	await _built(site)
	ok("west" in site.house.have and site._work == null, "house grown, scaffold gone")
	# Armor on a stand, and back on.
	PlayerData.equipment.erase("chest")
	var plate := ""
	for id: String in ItemCatalog.ids_by_kind("armor"):
		if ItemCatalog.get_item(StringName(id)).slot == "chest":
			plate = id
			break
	PlayerData.equipment["chest"] = StringName(plate)
	await _flow(housing.use.bind("place", 3, "west", 0), [0])
	ok(plate in Homestead.shown("west", 0) and not PlayerData.equipment.has("chest"), "what you wear goes on the stand")
	await _built(site)
	var on: Node = site.home.get_node_or_null("Shown_west")
	ok(on != null and on.find_children("Plates*", "MeshInstance3D", true, false).size() >= 1, "and is seen there")
	await _flow(housing.use.bind("place", 3, "west", 0), [0])
	ok(PlayerData.equipment.get("chest", &"") == StringName(plate) and Homestead.shown("west", 0).is_empty(), "change back into it")
	await _flow(housing.use.bind("chest", 3, "west", 0), [0])
	await _built(site)
	ok(site.home.get_node_or_null("Shown_west/Chest0") != null, "a chest bought in the room")
	# The whole house: every room can be walked into, up the stairs too.
	for k in 3:
		_build(["weapons", "relics", "trophies"][k], ["east", "northwest", "northeast"][k])
	Homestead.order_upper()
	WorldTime.minutes = Homestead.ready_at() + 1.0
	Homestead.update()
	for k in 3:
		_build(["great_hall", "library", "bedchamber"][k], Homestead.UPSTAIRS[k])
	Homestead.put_up("east", 0, &"arming_sword")
	PlayerData.add_item(&"rondel_dagger", 1)
	housing.use("place", 3, "east", 1)
	await _frames(6)
	var pages := housing.get_children().filter(func(n: Node) -> bool: return n is CanvasLayer and n.has_method("ask") and n.get("is_open") == true)
	ok(pages.size() == 1, "an empty board opens the page with your weapons")
	if pages.size() == 1:
		pages[0]._done(&"rondel_dagger")
		await _frames(3)
	ok(Homestead.shown("east", 1) == ["rondel_dagger"] and player.get_node("PlayerController").can_process(), "the chosen one hangs there, and you can walk again")
	PlayerData.bosses_slain = ["ashmaw", "azkar", "sandmaw"]
	await _built(site)
	ok(site.house.upper and site.home.find_children("Trophy_*", "Node3D", true, false).size() == 2, "two storeys, two trophies for two beaten bosses")
	PlayerData.bosses_slain = []
	var hall := _in(site, 0, 6.4)
	for r: Array in [["west", -5, 0.75], ["east", 5, 0.75], ["northwest", -1.75, -2.4], ["northeast", 1.75, -2.4]]:
		var before_it := _in(site, r[1], 0.6) if String(r[0]).begins_with("north") else _in(site, signf(r[1]) * 1.4, 0.75)
		ok(await _walk(player, [hall, _in(site, -1.2, 3.4), before_it, _in(site, r[1], r[2])]) and site.room_at(player.global_position) == r[0], "walk into the room " + r[0])
	var foot := _in(site, -2.68, 1.2)
	for r: Array in [["up_west", -5, 0.75], ["up_north", 0, -2.4], ["up_east", 5, 0.75]]:
		ok(await _walk(player, [_in(site, -1.2, 1.0), foot, _in(site, -2.68, 7.2, 3.8), _in(site, 0.2, 7.2, 3.8), _in(site, 0.2, 0.75, 3.8), _in(site, r[1], r[2], 3.8)]) and site.room_at(player.global_position) == r[0], "up the stairs into " + r[0])
	var up: String = Homestead.rooms().keys().filter(func(s: String) -> bool: return Homestead.room(s).kind == "bedchamber")[0]
	var wide: Transform3D = site.home.global_transform * (site.house.plans[up].bed as Transform3D)
	ok(await _offered(site, wide * Vector3(0, 0, 1.6), wide.origin) == "Sleep" and await _offered(site, wide * Vector3(0, 0, 1.6), wide * Vector3(0, 0, 9)) != "Sleep", "the bed in the bedchamber, from its foot")
	if site.house.back != "":
		var out: Vector2 = site.house._back_door()
		var got := await _offered(site, _in(site, out.x, out.y + 1.1), _in(site, out.x, out.y))
		ok(got.ends_with("the door"), "facing the back door you get the door (%s)" % got)
	# Something to do in every room.
	for slot: String in Homestead.SLOTS:
		ok(site.house.plans[slot].chests.size() == 4, "four places for chests in " + slot)
	ok(site.house.plans.west.places.size() >= 12 and site.house.plans.east.places.size() >= 10, "plenty to fill (%d stands, %d boards)" % [site.house.plans.west.places.size(), site.house.plans.east.places.size()])
	# Home from the map.
	main.go_home()
	await _frames(20)
	ok(site.home.to_local(player.global_position).distance_to(Vector3(0, 0, 11.2)) < 1.2, "travel puts you before your door")
	player.global_position = site._on(0, 0, 12)
	Homestead.going_home = true      # home from an open gate beyond the Wall
	BeyondTravel.last_spawn = GateLocks.FIRST_GATE
	main._place_returning_player()
	await _frames(20)
	ok(site.home.to_local(player.global_position).distance_to(Vector3(0, 0, 11.2)) < 1.2 and not Homestead.going_home and BeyondTravel.last_spawn == &"", "and so does travelling from beyond")
	# Arriving there by choice: the switch at the gate, coming back through a gate, loading.
	await _flow(housing.plot_gate.bind(3), [1])
	ok(Homestead.arrives_home(), "choose to arrive at the manor")
	for from: StringName in [GateLocks.FIRST_GATE, &""]:
		player.global_position = site._on(0, 0, 12)
		BeyondTravel.last_spawn = from
		main._place_returning_player()
		await _frames(20)
		ok(_at_door(site, player) and BeyondTravel.last_spawn == &"", "arrive at your door " + ("after loading" if from == &"" else "through a gate"))
	await _flow(housing.plot_gate.bind(3), [1])
	ok(not Homestead.arrives_home(), "and switch it off")
	BeyondTravel.last_spawn = GateLocks.FIRST_GATE
	main._place_returning_player()
	await _frames(5)
	ok(not _at_door(site, player), "then you step out of the gate again")
	# The real thing: the town built from nothing with the switch on.
	Homestead.set_arrival(true)
	BeyondTravel.last_spawn = &""
	main.free()
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	while not main.is_built or main.get_node_or_null("Housing") == null or main.get_node("Housing").site == null or main.get_node("Housing").site.home == null:
		await process_frame
	site = main.get_node("Housing").site
	await _built(site)
	await _frames(60)
	ok(_at_door(site, main.player) and absf(site.home.to_local(main.player.global_position).y) < 0.6 and main.player.is_on_floor(), "loading the game puts you on the ground at your door (%s)" % site.home.to_local(main.player.global_position))
	# Compass.
	var hud: EssentialsHud = main.get_node_or_null("EssentialsHud")
	if hud:
		hud._scan()
		ok(hud._markers.any(func(m): return m.kind == "land" and m.label == "Oathstone Manor"), "compass marks your manor")
	_done()


func _at_door(site: HomesteadSite, player: Node3D) -> bool:
	return site.home.to_local(player.global_position).distance_to(Vector3(0, 0, 11.2)) < 1.2


func _build(kind: String, slot: String) -> void:
	PlayerData.gold = 100000
	ok(Homestead.order_room(kind, slot) == "", "order %s %s" % [kind, slot])
	WorldTime.minutes = Homestead.ready_at() + 1.0
	Homestead.update()


func _built(site: HomesteadSite) -> void:
	await site.settled()
	await site.refresh()
	await _frames(3)


## A spot of the house in the world.
func _in(site: HomesteadSite, x: float, z: float, y := 0.1) -> Vector3:
	return site.home.global_transform * Vector3(x, y, z)


## What E offers to somebody standing here who looks there.
func _offered(site: HomesteadSite, at: Vector3, there: Vector3) -> String:
	var p: Node3D = site.hosts.player
	p.global_position = at + Vector3(0, 0.05, 0)
	p.velocity = Vector3.ZERO
	p.get_node("PlayerController")._yaw = atan2(at.x - there.x, at.z - there.z)
	for k in 24:
		await physics_frame
	await process_frame
	return "" if site.hosts._current.is_empty() else String(site.hosts._current.text.call())


func _prompt_here(site: HomesteadSite, what: String) -> bool:
	return site.nearest(what).distance_to(site._player_at()) < 1.9


func _done() -> void:
	SaveGame.erase()
	print("RESULT housing: %d/%d checks passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)


## Runs a dialogue flow, answering choices from `answers` and skipping lines.
func _flow(fn: Callable, answers: Array) -> void:
	_answers = answers.duplicate()
	_flow_done = false
	var runner := func() -> void:
		await fn.call()
		_flow_done = true
	runner.call()
	var housing: Housing = current_scene.get_node("Housing")
	var box: DialogueBox = housing.hosts.dialogue
	for i in 600:
		if _flow_done:
			break
		await process_frame
		if box.is_open:
			if box.get("_waiting_choice"):
				box.emit_signal("_picked", _answers.pop_front() if not _answers.is_empty() else 0)
			else:
				box.emit_signal("_advanced")
		elif housing.stash_menu.is_open:
			# Leave the screen open for the checks; the flow ends here.
			break
	await process_frame


## Nothing of the town stands on plot i.
func _plot_free(main: Node, site: HomesteadSite, i: int) -> void:
	var space := main.get_viewport().world_3d.direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(28.6, 5.0, 28.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Homestead.frame(i).translated(Vector3(0, site._on(i, 0, 0).y + 2.8, 0))
	var bad := []
	for h in space.intersect_shape(q, 64):
		var col: Node = h.collider
		if col is Area3D or site.is_ancestor_of(col) or col.name == "TerrainBody" or col is Adventurer or col.get_parent() is Adventurer:
			continue
		bad.append(str(main.get_path_to(col)) + str(col.shape_owner_get_owner(col.shape_find_owner(h.shape)).position if col is CollisionObject3D else ""))
	# things without a body, by where they stand
	var c: Vector2 = Homestead.PLOTS[i].at
	for n: Node in main.find_children("*", "Node3D", true, false):
		var at := (n as Node3D).global_position
		if site.is_ancestor_of(n) or n is Adventurer or n is Marker3D or n is CollisionShape3D or "/Meadow/" in str(n.get_path()) or absf(at.x - c.x) > 14.4 or absf(at.z - c.y) > 14.4 or n.get_parent() is Node3D and (n.get_parent() as Node3D).global_position.distance_to(at) < 0.5:
			continue
		bad.append("%s %s" % [main.get_path_to(n), at])
	ok(bad.is_empty(), "%s is free: %s" % [Homestead.PLOTS[i].name, bad.slice(0, 12)])


func _walk(p: Adventurer, pts: Array) -> bool:
	p.get_node("PlayerController").set_physics_process(false)      # (a dialogue that ends gives it back)
	p.global_position = (pts[0] as Vector3) + Vector3(0, 0.6, 0)
	p.velocity = Vector3.ZERO
	await _frames(3)
	for k in range(1, pts.size()):
		var target: Vector3 = pts[k]
		var reached := false
		for f in 420:
			var d := target - p.global_position
			d.y = 0
			if d.length() < 0.8:
				reached = true
				break
			p.move_intent = d.normalized()
			p.wants_sprint = false
			await physics_frame
		if not reached:
			print("  stuck going to %s at %s" % [target, p.global_position])
			for k2 in p.get_slide_collision_count():
				var sc := p.get_slide_collision(k2)
				print("    against %s, normal %s" % [(sc.get_collider() as Node).get_path(), sc.get_normal()])
			print("    started from %s, on floor %s, scale %.1f" % [pts[k - 1], p.is_on_floor(), p.move_scale])
			var dir := target - p.global_position
			dir.y = 0
			for h in [0.2, 0.6, 1.0, 1.5]:
				var from := p.global_position + Vector3(0, h, 0)
				var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 2.0)
				q.exclude = [p.get_rid()]
				var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					print("    blocked %.1f m up by %s" % [h, (hit.collider as Node).get_path()])
			p.move_intent = Vector3.ZERO
			return false
	p.move_intent = Vector3.ZERO
	return true


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await process_frame


func _bag_index(id: StringName) -> int:
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == id:
			return i
	return -1


func _has_interaction(hosts: Node, text: String) -> bool:
	if hosts == null:
		return false
	for it in hosts.get("_interactables"):
		if it.enabled.call() and (it.text as Callable).call() == text:
			return true
	return false
