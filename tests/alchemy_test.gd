extends SceneTree
## Lily's working day, start to finish: pick herbs, buy and unpack monster
## parts, a customer walks in and talks, the potion is brewed (the game plays
## itself), handed over and paid for.
##   godot --headless --audio-driver Dummy --path . --script res://tests/alchemy_test.gd
## Writes the save slot: run it with APPDATA pointed at a scratch folder.
## With a window and "-- --shots=<dir>" it also saves pictures of each part.

var fails := 0
var shots := ""
var Brewing: Script
var Items: Script


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func _shot(title: String) -> void:
	if shots == "":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, title], 0.88)


func _look(from: Vector3, at: Vector3, title: String) -> void:
	if shots == "":
		return
	var cam := Camera3D.new()
	cam.fov = 62.0
	current_scene.add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.make_current()
	for i in 25:
		await process_frame
	await _shot(title)
	cam.queue_free()


func _until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await process_frame
	return what.call()


func _run() -> void:
	await process_frame
	Brewing = load("res://scripts/alchemy/brewing.gd")
	Items = load("res://scripts/alchemy/alchemy_items.gd")
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	if not await _until(func() -> bool: return current_scene != null and current_scene.name == "Main" and current_scene.get("is_built"), 80.0):
		ok(false, "the town loads")
		quit(1)
		return
	var main: Node = current_scene
	var home: Node3D = main.get_node("ApothecaryHome")
	var work: Node3D = home.get_node("ApothecaryWork")
	ok(await _until(func() -> bool: return work.player != null, 20.0), "the shop is open for work")
	load("res://scripts/time/world_time.gd").set_time(1, 11.0)
	work.next_in = 9999.0
	if shots != "":
		await create_timer(6.0).timeout   # the loading screen fades
	var p: CharacterBody3D = main.player
	var data: Dictionary = Brewing.data()

	# the field
	var spot: Array = home.herb_spots[400]
	p.global_position = spot[1] + Vector3(0, 0.3, 0)
	ok(await _until(func() -> bool: return work._near_spot >= 0, 4.0), "a herb is in reach")
	var herb: String = home.herb_spots[work._near_spot][0]
	var had: int = Brewing.stored(herb)
	await work.pick()
	ok(Brewing.stored(herb) > had and data.picked.size() > 0, "picked %d %s" % [Brewing.stored(herb) - had, herb])
	var kinds := {}
	for s: Array in home.herb_spots:
		kinds[s[0]] = int(kinds.get(s[0], 0)) + 1
	ok(kinds.size() == Items.HERBS.size(), "every herb grows here: %s" % kinds)

	# parts and recipes
	for id: String in Items.RECIPES:
		for k: String in Items.RECIPES[id].need:
			if PlayerData.item(StringName(k)).description == "Unknown item.":
				ok(false, "%s needs %s, which does not exist" % [id, k])
		var parts_cost := 0
		for k: String in Items.RECIPES[id].need:
			if not Brewing.is_herb(k):
				parts_cost += Brewing.part_price(k) * int(Items.RECIPES[id].need[k])
		ok(Items.RECIPES[id].price > parts_cost * 1.5, "%s earns more than its parts cost (%d for %d)" % [id, Items.RECIPES[id].price, parts_cost])
	PlayerData.gold = 100
	ok(Brewing.buy_part("ember_shard") == "" and PlayerData.gold < 100, "bought a monster part")
	PlayerData.add_item(&"glowmoss", 3)
	var moss: int = Brewing.stored("glowmoss")
	ok(Brewing.unpack() >= 3 and Brewing.stored("glowmoss") == moss + 3, "unpacked parts from the bag")

	# a customer
	p.global_position = home.station + home.global_basis * Vector3(0.6, 0.3, 0)
	var people: Array = load("res://scripts/alchemy/explorers.gd").PEOPLE
	var c: Dictionary = work.come_in(people[0], "mending_draught")
	ok(await _until(func() -> bool: return c.state == "waiting", 40.0), "%s walks in" % c.who.name)
	ok(c.body.global_position.distance_to(home.stand(0)) < 1.5, "and stands at the counter")
	await _look(home.from_door(Vector3(1.9, 1.9, -5.6)), home.station + home.global_basis * Vector3(-0.9, 0.7, 0.9), "bench")
	await _look(home.from_door(Vector3(-2.6, 1.8, -5.4)), home.stand(0) + home.global_basis * Vector3(0.4, 1.0, 0), "customer")
	var box: Node = work.hosts.dialogue
	work.talk(c)
	await _drive(box, func() -> bool: return c.state == "ordered" and not box.is_open)
	ok(work.menu.wanted.has("mending_draught"), "the order is on the bench")

	# the bench
	work.menu.visit()
	for i in 20:
		await process_frame
	await _shot("menu")
	ok(work.menu.chosen == "mending_draught" and Brewing.can_brew("mending_draught"), "the recipe is ready to brew")
	var game: Control = work.menu.game
	game.autoplay = true
	work.menu.brew("mending_draught")
	for s: Array in [["grind", 2.5], ["add", 2.2], ["simmer", 4.0], ["pour", 1.4], ["done", 0.7]]:
		ok(await _until(func() -> bool: return game.step == s[0], 20.0), "step: %s" % s[0])
		if shots != "":
			await create_timer(s[1]).timeout
			await _shot("game_" + s[0])
	ok(await _until(func() -> bool: return not game.visible, 10.0), "brewed, scores %s" % [game.scores])
	await process_frame
	ok(PlayerData.count_of(&"mending_draught") == 1, "the bottle is in the bag")
	work.menu.close()
	ok(not work.menu.is_open, "the bench closes")

	# paid
	var gold: int = PlayerData.gold
	work.talk(c)
	await _drive(box, func() -> bool: return c.state == "leaving" and not box.is_open)
	ok(PlayerData.gold >= gold + int(c.price) and PlayerData.count_of(&"mending_draught") == 0, "paid %d gold" % (PlayerData.gold - gold))
	ok(int(Brewing.memory("Edda Marsh").get("visits", 0)) == 1, "and will remember it")
	ok(await _until(func() -> bool: return work.customers.is_empty(), 40.0), "then walks out")
	var on_disk := ConfigFile.new()
	on_disk.load("user://save_0.cfg")
	ok(int(on_disk.get_value("extra", "data", {}).get("alchemy", {}).get("served", 0)) == 1, "and it is all saved")
	await _shot("start")
	await _look(home.arrival + home.global_basis * Vector3(-1.5, 2.0, 5.5), home.from_door(Vector3(0.6, 2.2, 0)), "front")
	await _look(home.to_global(Vector3(6.2, 0, 7.0)) + Vector3(0, home.arrival.y + 0.6, 0), home.get_node("CarvedSign").global_position, "sign")
	await _look(home.field_middle + home.global_basis * Vector3(-13.5, 4.5, 11.0), home.field_middle + home.global_basis * Vector3(-3, 0, 0), "field")
	await _look(home.to_global(Vector3(-9.5, 0, 1.5)) + Vector3(0, home.front_door.y + 1.7, 0), home.to_global(Vector3(-7.2, 0, -7)) + Vector3(0, home.front_door.y, 0), "wall")
	await _look(home.field_middle + home.global_basis * Vector3(2, 17, -13), home.field_middle + home.global_basis * Vector3(-3, 0, 3), "above")
	if shots != "":
		print("FPS in the field: ", Engine.get_frames_per_second())
	print("RESULT alchemy: %d failed" % fails)
	quit(1 if fails else 0)


## Clicks through a conversation, always taking the first answer.
func _drive(box: Node, done: Callable) -> void:
	var end := Time.get_ticks_msec() + 15000
	while not done.call() and Time.get_ticks_msec() < end:
		for i in 3:
			await process_frame
		if not box.is_open:
			continue
		if box._waiting_choice:
			if box._choices.get_child_count() > 0:
				await _shot("talk")
				box._picked.emit(0)
		else:
			box._finish_typing()
			box._advanced.emit()
