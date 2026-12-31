extends SceneTree
## Lily's working day, start to finish: pick herbs, buy and unpack monster
## parts, a customer walks in and talks, the potion is brewed (the station plays
## itself), handed over and paid for. Then everyone's whole story, to the gift.
##   godot --headless --audio-driver Dummy --path . --script res://tests/alchemy_test.gd
## Writes the save slot: run it with APPDATA pointed at a scratch folder.
## "-- --part=day", "-- --part=stories" and "-- --part=rush" are its parts, about a minute each.
## With a window and "-- --shots=<dir>" it also saves pictures of each part.

var fails := 0
var shots := ""
var part := ""         # "day", "stories" or "rush", to run the parts side by side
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
		if a.begins_with("--part="):
			part = a.trim_prefix("--part=")
	_run.call_deferred()


func _shot(title: String) -> void:
	if shots == "":
		return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, title], 0.88)


## What of the open world's screen furniture is showing: bars, compass, clock.
func _furniture() -> Array:
	return current_scene.find_children("*", "CanvasLayer", true, false).filter(
		func(l: CanvasLayer) -> bool: return l.visible and l.layer > 0 and l.layer < 20).map(
		func(l: CanvasLayer) -> String: return l.get_script().resource_path.get_file() if l.get_script() else "%s layer %d" % [l.get_parent().name, l.layer])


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

	if part in ["", "rush"]:
		await _rush(home, work, p)
	if part in ["", "day"]:
		await _day(main, home, work, p, data)
	if part in ["", "stories"]:
		await _stories(home, work, p, data)
	if shots != "":
		await _around(home)
	print("RESULT alchemy: %d failed" % fails)
	OS.kill(OS.get_process_id())


## Five want to come in at once: four find room, each in a place of their own.
## Then she is out for the afternoon, and nobody is lost by it.
func _rush(home: Node3D, work: Node3D, p: CharacterBody3D) -> void:
	p.global_position = home.station + home.global_basis * Vector3(0.6, 0.3, 0)
	var today: Dictionary = Brewing.today()
	today["plan"] = [10.9, 10.9, 10.9, 10.9, 10.9, 18.0]
	var quick := func() -> bool:
		work.next_in = minf(work.next_in, 1.5)
		return work.customers.size() == 4 and work.customers.all(func(c: Dictionary) -> bool: return c.state == "waiting")
	ok(await _until(quick, 90.0), "a rush: four in the shop at once %s" % [work.customers.map(func(c: Dictionary) -> String: return "%s %s" % [c.state, home.global_basis.inverse() * (c.body.global_position - home.front_door)])])
	var names := {}
	for c: Dictionary in work.customers:
		names[c.who.name] = c.recipe
		ok(c.body.global_position.distance_to(home.stand(c.slot)) < 1.5, "%s stands at place %d, wanting %s: %s" % [c.who.name, c.slot, c.recipe, c.need])
	ok(names.size() == 4 and today.plan.size() == 2, "four people, and the fifth waits for room")
	await _look(home.from_door(Vector3(-3.2, 2.1, -5.6)), home.from_door(Vector3(0.9, 1.0, -1.8)), "rush")
	work.next_in = 9999.0
	for c: Dictionary in work.customers.duplicate():
		work.leave(c)
	ok(await _until(func() -> bool: return work.customers.is_empty(), 40.0), "they all find their way out")
	p.global_position = home.front_door + Vector3(150, 5, 0)
	load("res://scripts/time/world_time.gd").set_time(1, 15.0)
	p.global_position = home.station + home.global_basis * Vector3(0.6, 0.3, 0)
	for i in 5:
		await process_frame
	ok(today.plan.size() == 2 and today.plan[0] > 15.0, "whoever missed her comes later: %s" % [today.plan])


func _day(main: Node, home: Node3D, work: Node3D, p: CharacterBody3D, data: Dictionary) -> void:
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

	# parts
	PlayerData.gold = 100
	ok(Brewing.buy_part("ember_shard") == "" and PlayerData.gold < 100, "bought a monster part")
	PlayerData.add_item(&"glowmoss", 3)
	var moss: int = Brewing.stored("glowmoss")
	ok(Brewing.unpack() >= 3 and Brewing.stored("glowmoss") == moss + 3, "unpacked parts from the bag")

	# a customer
	p.global_position = home.station + home.global_basis * Vector3(0.6, 0.3, 0)
	var Explorers: Script = load("res://scripts/alchemy/explorers.gd")
	var people: Array = Explorers.PEOPLE
	var c: Dictionary = work.come_in(people[0], "mending_draught")
	var front: TownDoor = home.rooms.get_node("FrontDoor")
	var opened := [0]
	front.moved.connect(func(open: bool) -> void: opened[0] += int(open and not front.opened_by_player))
	front.close(true)
	ok(await _until(func() -> bool: return c.state == "waiting", 40.0), "%s walks in" % c.who.name)
	ok(opened[0] > 0, "through the front door, which opens for them")
	ok(c.body.global_position.distance_to(home.stand(0)) < 1.5, "and stands at the counter")
	ok(is_equal_approx(c.body.look.age, people[0].age), "looking their age")
	await _look(home.from_door(Vector3(1.9, 1.9, -5.6)), home.station + home.global_basis * Vector3(-0.9, 0.7, 0.9), "bench")
	await _look(home.from_door(Vector3(-2.6, 1.8, -5.4)), home.stand(0) + home.global_basis * Vector3(0.4, 1.0, 0), "customer")
	var box: Node = work.hosts.dialogue
	work.talk(c)
	await _drive(box, func() -> bool: return c.state == "ordered" and not box.is_open)
	ok(work.menu.wanted.has("mending_draught"), "the order is on the bench")

	# the bench
	await _until(func() -> bool: return _furniture().has("quest_hud.gd"), 8.0)
	var before := _furniture()
	ok(before.has("clock_hud.gd") and before.has("quest_hud.gd"), "the clock, bars and quest tracker show in the shop: %s" % [before])
	work.menu.visit()
	for i in 20:
		await process_frame
	await _shot("menu")
	for t: Array in work.menu.TABS:
		work.menu._turn_to(t[0])
		await process_frame
	work.menu._turn_to("recipes")
	ok(work.menu.chosen == "mending_draught" and Brewing.can_brew("mending_draught"), "the recipe is ready to brew")
	var st: Node3D = work.menu.station
	st.autoplay = true
	var rose: int = Brewing.stored("rosebell")
	work.menu.brew("mending_draught")
	for i in 5:
		await process_frame
	ok(_furniture().is_empty(), "they step aside while she brews: %s" % [_furniture()])
	for step: String in ["grind", "add", "simmer", "pour", "done"]:
		ok(await _until(func() -> bool: return st.step == step, 25.0), "step: %s" % step)
	ok(await _until(func() -> bool: return not st.busy, 10.0), "brewed, scores %s" % [st.scores])
	for i in 10:
		await process_frame
	ok(Brewing.on_shelf() == [&"mending_draught@2"] and Brewing.stored("rosebell") == rose - 2, "a flawless one stands on the shelf")
	ok(not work.menu.is_open and Input.mouse_mode != Input.MOUSE_MODE_CONFINED_HIDDEN, "and she is back in the shop")
	for i in 5:
		await process_frame
	ok(_furniture() == before, "and they are all back: %s" % [_furniture()])
	ok(root.get_viewport().get_camera_3d() != null and p.look.visible, "with her own eyes and body")

	# walking away from a brew
	work.menu.visit()
	Brewing.stock("lavender", 9)
	Brewing.stock("moonbell", 9)
	work.menu.brew("dreamless_sleep")
	await _until(func() -> bool: return st.step == "add", 25.0)
	st.leave_early()
	ok(await _until(func() -> bool: return not st.busy, 5.0) and work.menu.is_open, "she can leave a brew half way")
	for i in 5:
		await process_frame
	ok(_furniture().is_empty(), "and nothing sits over the open book: %s" % [_furniture()])
	work.menu.close()
	ok(not work.menu.is_open and Brewing.on_shelf().size() == 1, "and nothing is bottled")

	# paid
	var gold: int = PlayerData.gold
	work.talk(c)
	await _drive(box, func() -> bool: return c.state == "leaving" and not box.is_open)
	ok(PlayerData.gold >= gold + int(c.price * 1.3) and Brewing.on_shelf().is_empty(), "paid %d gold" % (PlayerData.gold - gold))
	ok(int(Brewing.memory("Edda Marsh").get("visits", 0)) == 1, "and will remember it")
	ok(await _until(func() -> bool: return work.customers.is_empty(), 40.0), "then walks out")


func _stories(home: Node3D, work: Node3D, p: CharacterBody3D, data: Dictionary) -> void:
	var Explorers: Script = load("res://scripts/alchemy/explorers.gd")
	var people: Array = Explorers.PEOPLE
	var box: Node = work.hosts.dialogue
	var written := {}
	for l: Array in Explorers.all_lines():
		written[l[0] + "|" + l[1]] = true
	var unwritten := {}
	box.line_shown.connect(func(who: String, text: String) -> void:
		if who != "" and not written.has(Explorers.voice_of(who) + "|" + text):
			unwritten[who + ": " + text] = true)
	p.global_position = home.station + home.global_basis * Vector3(0.6, 0.3, 0)
	var heard := []
	work.served.connect(func(who: String, id: String, q: int) -> void: heard.append([who, id, q]))

	# everyone's whole story, up to the gift
	data.craft = 2500
	var goods := 0
	for who: Dictionary in people:
		for visit in 12:
			if Brewing.memory(who.name).get("gifted", false):
				break
			var need: String = who.needs.keys()[visit % who.needs.size()]
			var v: Dictionary = work.come_in(who, need)
			v.body.global_position = home.stand(v.slot)
			v.state = "waiting"
			Brewing.shelve(Items.bottle_id(need, 2 + visit % 2))
			var before: int = PlayerData.bag.size()
			work.talk(v)
			await _drive(box, func() -> bool: return v.state == "leaving" and not box.is_open)
			goods += maxi(0, PlayerData.bag.size() - before)
			await _until(func() -> bool: return not box.is_open, 3.0)
			for i in 4:
				await process_frame
			work.customers.erase(v)
			v.body.queue_free()
			v.brain.stop()
		ok(PlayerData.count_of(StringName(who.gift)) == 1 and int(Brewing.memory(who.name).chapter) == who.story.size(), "%s tells it all and gives %s (%d visits)" % [who.name, who.gift, Brewing.memory(who.name).visits])
	ok(goods >= 11, "%d things given or traded over the counter" % goods)
	ok(heard.size() > 40, "served told %d times" % heard.size())
	ok(unwritten.is_empty(), "every word said is one to record %s" % [unwritten.keys().slice(0, 6)])

	# a guest from another story, with nothing but a name
	var g: Dictionary = work.come_in({"name": "A Guest", "cls": "wood", "sex": "male", "thrift": 0.0, "hello": ["Hello."], "tale": "None.", "thanks": "Thanks."}, "owl_eye_drops")
	g.body.global_position = home.stand(g.slot)
	g.state = "waiting"
	Brewing.shelve(&"owl_eye_drops")
	work.talk(g)
	await _drive(box, func() -> bool: return g.state == "leaving" and not box.is_open)
	ok(heard[-1] == ["A Guest", "owl_eye_drops", 1], "a guest is served too")
	var on_disk := ConfigFile.new()
	on_disk.load("user://save_0.cfg")
	ok(int(on_disk.get_value("extra", "data", {}).get("alchemy", {}).get("served", 0)) == int(Brewing.data().served), "and it is all saved")


func _around(home: Node3D) -> void:
	await _shot("start")
	await _look(home.arrival + home.global_basis * Vector3(-1.5, 2.0, 5.5), home.from_door(Vector3(0.6, 2.2, 0)), "front")
	await _look(home.to_global(Vector3(6.2, 0, 7.0)) + Vector3(0, home.arrival.y + 0.6, 0), home.get_node("CarvedSign").global_position, "sign")
	await _look(home.field_middle + home.global_basis * Vector3(-13.5, 4.5, 11.0), home.field_middle + home.global_basis * Vector3(-3, 0, 0), "field")
	await _look(home.to_global(Vector3(-9.5, 0, 1.5)) + Vector3(0, home.front_door.y + 1.7, 0), home.to_global(Vector3(-7.2, 0, -7)) + Vector3(0, home.front_door.y, 0), "wall")
	await _look(home.field_middle + home.global_basis * Vector3(2, 17, -13), home.field_middle + home.global_basis * Vector3(-3, 0, 3), "above")
	print("FPS in the field: ", Engine.get_frames_per_second())


## Clicks through a conversation, always taking the first answer.
func _drive(box: Node, done: Callable) -> void:
	var end := Time.get_ticks_msec() + 25000
	while not done.call() and Time.get_ticks_msec() < end:
		for i in 2:
			await process_frame
		for card in get_nodes_in_group("modal_ui"):
			if card.has_signal("done"):
				card.done.emit()
		if not box.is_open:
			continue
		if box._waiting_choice:
			if box._choices.get_child_count() > 0:
				await _shot("talk")
				box._picked.emit(0)
		else:
			box._finish_typing()
			box._advanced.emit()
