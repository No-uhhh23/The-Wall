extends SceneTree
## Who robbed you stands by the Duel Ring at home: the same person, nobody else renamed, marked while it is open,
## gone the morning after. Run: godot --headless --fixed-fps 60 --path . --script res://tests/robber_test.gd -- --no-mobs   (own XDG_DATA_HOME)
## In a window it also saves the killer beyond and the one in town side by side: user://robber_*.png

const Travel := preload("res://scripts/beyond/beyond_travel.gd")
var fails := 0
var worst := 0.0


func ok(good: bool, what: String) -> void:
	print("ok   " if good else "FAIL ", what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _go(scene: String) -> void:
	LoadingScreen.go(self, scene, {})
	for i in 5:
		await process_frame
	while not (current_scene and current_scene.scene_file_path == scene and root.get_node("Loading")._curtain == null and _you() != null):
		await process_frame


func _you() -> Node3D:
	for n in get_nodes_in_group("players"):
		if Combat.is_local_player(n):
			return n
	return null


func _names() -> Dictionary:
	var out := {}
	for n in get_nodes_in_group("npcs"):
		out[n.get_instance_id()] = Combat.display_name_of(n)
	return out


func _wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await process_frame


func _home() -> RobbersHome:
	return current_scene.get_node_or_null("RobbersHome")


func _picture(of: Node3D, file: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var cam := Camera3D.new()
	cam.fov = 32.0
	current_scene.add_child(cam)
	cam.global_position = of.global_position - of.global_basis.z * 4.0 + Vector3.UP * 1.3
	cam.look_at(of.global_position + Vector3.UP * 0.95)
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	for i in 4:
		await process_frame
	root.get_texture().get_image().save_png("user://%s.png" % file)
	RenderingServer.render_loop_enabled = false
	cam.queue_free()


func _run() -> void:
	RenderingServer.render_loop_enabled = false      # needs --fixed-fps 60 in a window
	SaveGame.new_game("metal", "male", "T")
	var journey := root.get_node("Journey")
	journey.reset_for_new_game()
	journey.finish_intro()
	PlayerData.started = false
	PlayerData.ensure_started()
	Travel.pending_spawn = &"glasswind_steppe"
	await _go(Travel.BEYOND_SCENE)
	var player: Node3D = _you()
	await _wait(3)
	var maker := RivalSpawner.new()
	maker.set_physics_process(false)
	maker.player = player
	current_scene.add_child(maker)
	var whos := []
	for i in 3:
		var npc := await maker.build(maker._choose())
		RivalSpawner.release(npc, player.global_position + Vector3(3 + i * 2, 0.5, 3))
		var bag := LootBag.new()
		bag.items = [{"id": &"iron_ore", "count": 3}] if i else [{"id": &"arming_sword", "count": 1}]
		bag.gold = 10 + i
		bag.dropped_by_local_player = true
		current_scene.add_child(bag)
		bag.global_position = npc.global_position
		ok(bag.take(npc), "%s takes your pack" % npc.display_name)
		npc.process_mode = Node.PROCESS_MODE_DISABLED
		whos.append(npc.get_meta("who"))
		await _picture(npc, "robber_%d_beyond" % i)
	Combat.add_grudge("Kestrel Marrow", [{"id": &"iron_ore", "count": 1}], 0)
	PlayerData.grudges.push_back(PlayerData.grudges.pop_front())      # older than the other three
	PlayerData.from_dict(str_to_var(var_to_str(PlayerData.to_dict())))
	await _go("res://scenes/main.tscn")
	player = _you()
	await _wait(0.5)
	var before := _names()
	var t := Time.get_ticks_usec()
	for i in 1500:
		await process_frame
		var now := Time.get_ticks_usec()
		if _home() and _home()._busy:
			worst = maxf(worst, (now - t) / 1000.0)
		t = now
		if _home() and _home()._here.size() == 3:
			break
	var home := _home()
	ok(home._here.size() == 3, "three of them are home, no more")
	print("     longest frame while they were made: %.1f ms" % worst)
	var at := []
	for who: Dictionary in whos:
		var n: Adventurer = home._here.get(who.name)
		ok(n != null and n.class_id == who.class_id and n.sex == who.sex and n.face == who.look and n.get_meta("who").wears == who.wears, "%s, the same person" % who.name)
		if n == null:
			continue
		ok(n.is_in_group("robbers") and n.is_in_group("compass_markers"), "marked")
		var sits: bool = n.get_children().any(func(c: Node) -> bool: return c is RobberWait and c.seated)
		ok((sits or Standing.fits(n, n.global_position + Vector3.UP * 0.1)) and at.all(func(p: Vector3) -> bool: return p.distance_to(n.global_position) > 2.5), "stands free, %.0f m from the ring" % n.global_position.distance_to(home._ring()))
		at.append(n.global_position)
		await _picture(n, "robber_%d_home" % whos.find(who))
	var after := _names()
	ok(before.keys().all(func(id: int) -> bool: return not after.has(id) or after[id] == before[id]), "nobody else changed their name")
	# The duel, by the key; night and day are the same to them.
	WorldTime.set_time(WorldTime.day(), 1.0)
	var foe: Adventurer = home._here[whos[0].name]
	player.global_position = foe.global_position + (home._ring() - foe.global_position).normalized() * 3.0 + Vector3.UP * 0.3
	for i in 140:
		if Notices.told.any(func(s: String) -> bool: return s.contains("Arming Sword")):
			break
		await _wait(0.5)
	ok(Notices.told.any(func(s: String) -> bool: return s.contains("Arming Sword")), "says what they took: %s" % [Notices.told.slice(-4)])
	ok(foe.visible and Combat.challenge(player, foe, true) == "", "can be challenged at night")
	for i in 600:
		await process_frame
		if Combat.are_dueling(player, foe):
			break
	ok(Combat.are_dueling(player, foe), "and takes it up")
	if Combat.duel_of(player):
		Combat.end_duel(Combat.duel_of(player), player, foe)
	await _wait(1.5)
	ok(PlayerData.count_of(&"arming_sword") == 1 and not foe.is_in_group("robbers"), "won: the sword is back, the mark is gone")
	ok(is_instance_valid(foe) and foe.is_inside_tree(), "they stay for the day")
	var tells := func(s: String) -> bool: return s.contains("your things and") and whos.all(func(w: Dictionary) -> bool: return s.contains(w.name))
	for i in 40:      # the one before it may still be up
		if Notices.told.any(tells):
			break
		await _wait(0.5)
	print("     told: ", Notices.told)
	ok(Notices.told.filter(func(s: String) -> bool: return s.contains("your things and") and whos.any(func(w: Dictionary) -> bool: return s.contains(w.name))).size() == 1,
			"one line says who is back, all three: %s" % [Notices.told])
	# The others wait: in to the seats, down, and up again when you come.
	player.global_position = home._ring() + Vector3(90, 30, 0)
	var other: Adventurer = home._here[whos[1].name]
	var wait: RobberWait = other.get_children().filter(func(n: Node) -> bool: return n is RobberWait)[0]
	wait._left = 0.0
	for i in 60:
		await _wait(0.5)
		if wait.seated and not wait._moving:
			break
	ok(wait.seated and other.global_position.distance_to(home._ring()) < 15.3, "sits down by the sand")
	player.global_position = other.global_position + (home._ring() - other.global_position).normalized() * 5.0 + Vector3.UP * 0.3
	await _wait(1.5)
	ok(not wait.seated and other.is_on_floor() and Standing.fits(other, other.global_position + Vector3.UP * 0.1), "gets up when you come")
	# All three settled the same day: there is room for the next one.
	for who: Dictionary in whos:
		Combat.settle_grudge(Combat.grudge_against(who.name), true)
	Combat.add_grudge("Fenn Ashby", [{"id": &"iron_ore", "count": 1}], 0)
	player.global_position = home._ring() + Vector3(90, 30, 0)
	await _wait(12)
	ok(home._here.has("Fenn Ashby") and home._here["Fenn Ashby"].is_in_group("robbers"), "the next one comes the same day")
	WorldTime.set_time(WorldTime.day() + 1, 8.0)
	player.global_position = home._ring() + Vector3(90, 30, 0)
	await _wait(12)
	ok(not is_instance_valid(foe), "and are gone the next morning")
	ok(home._here.has("Kestrel Marrow") and get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return Combat.display_name_of(n) == "Kestrel Marrow").size() == 1, "a regular is there once, with the mark")
	print("RESULT robbers: %d failed" % fails)
	OS.kill(OS.get_process_id())
