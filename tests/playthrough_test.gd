extends SceneTree
## The fixes of Dec 17, checked by doing them: weapons stay sheathed at home and
## come out beyond, the storm keeps quiet, loot survives both crossings and a
## reload from disk, water carries you, and people get themselves unstuck.
##   godot --headless --path . --script res://tests/playthrough_test.gd

var fails := 0


func ok(v: bool, what: String) -> void:
	print(("  ok    " if v else "  FAIL  ") + what)
	if not v:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _player() -> Node3D:
	if current_scene == null:
		return null
	var ctl := current_scene.find_child("PlayerController", true, false)
	return ctl.get_parent() as Node3D if ctl else null


func _wait_player(scene_part: String) -> Node3D:
	for i in 480:
		await create_timer(0.25).timeout
		if current_scene and current_scene.scene_file_path.contains(scene_part):
			var p := _player()
			if p and current_scene.get("ready_to_play") != false:
				await create_timer(2.0).timeout
				return _player()
	return null


func _count(id: StringName) -> int:
	var n := 0
	for s: Dictionary in PlayerData.bag:
		if StringName(s.id) == id:
			n += int(s.count)
	return n


func _run() -> void:
	await process_frame
	SaveGame.new_game("shadow", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	change_scene_to_file("res://scenes/main.tscn")
	var p := await _wait_player("main.tscn")
	ok(p != null, "the outpost starts")
	var eq: Node = p.find_children("*", "", true, false).filter(func(n): return n.has_method("set_drawn"))[0]
	ok(not eq.get("_drawn"), "weapon sheathed in the outpost")
	var storms := root.find_children("*", "", true, false).filter(func(n): return n.get_script() and String(n.get_script().resource_path).ends_with("wall_storm.gd"))
	var flashes := 0
	if not storms.is_empty():
		var last: float = storms[0].get("_timer")
		for i in 120:
			await create_timer(0.25).timeout
			var t: float = storms[0].get("_timer")
			if t > last:
				flashes += 1
			last = t
	ok(storms.size() == 1 and flashes <= 4, "at most a few far flashes in 30 s (%d)" % flashes)

	PlayerData.add_item(&"boar_hide", 3)
	BeyondTravel.enter(self, &"verdant_gate")
	p = await _wait_player("beyond")
	ok(p != null, "the land beyond starts")
	p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
	eq = p.find_children("*", "", true, false).filter(func(n): return n.has_method("set_drawn"))[0]
	ok(eq.get("_drawn"), "weapon in hand beyond the Wall")
	ok(_count(&"boar_hide") == 3, "the bag came along")
	PlayerData.add_item(&"thorn_tusk", 2)

	# Swimming: drop into deep water, float with the head out, climb back up.
	var gen: Object = current_scene.get("gen")
	var deep := Vector3.INF
	for k in 20000:
		var x := randf_range(-1700, 1700)
		var z := randf_range(-1700, 1700)
		if gen.height_at(x, z) < -5.0:
			deep = Vector3(x, 2.0, z)
			break
	ok(deep.is_finite(), "found deep water")
	p.global_position = deep
	p.set("velocity", Vector3.ZERO)
	await create_timer(5.0).timeout
	ok(p.get("swimming"), "you swim")
	ok(absf(-p.global_position.y - 1.35) < 0.35, "you float with your head out (feet at %.2f)" % p.global_position.y)
	var from := p.global_position
	p.set("move_intent", Vector3(1, 0, 0))
	await create_timer(2.0).timeout
	p.set("move_intent", Vector3.ZERO)
	ok(p.global_position.distance_to(from) > 2.0, "you get somewhere (%.1f m)" % p.global_position.distance_to(from))

	BeyondTravel.return_to_outpost(self)
	p = await _wait_player("main.tscn")
	ok(p != null, "home again")
	ok(_count(&"boar_hide") == 3 and _count(&"thorn_tusk") == 2, "loot came home")
	PlayerData.bag = []
	SaveGame.extra = {}
	SaveGame.load_game()
	PlayerData.from_dict(SaveGame.extra.get("player_data", {}))
	ok(_count(&"boar_hide") == 3 and _count(&"thorn_tusk") == 2, "loot is on disk")
	eq = p.find_children("*", "", true, false).filter(func(n): return n.has_method("set_drawn"))[0]
	ok(not eq.get("_drawn"), "weapon back in its sheath at home")

	await _unstick()
	print("playthrough_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	quit(1 if fails else 0)


## Someone walks at a rock between them and where they want to be.
func _unstick() -> void:
	var w := Node3D.new()
	current_scene.queue_free()
	root.add_child(w)
	current_scene = w
	await process_frame
	await process_frame
	for b: Array in [[Vector3(60, 1, 60), Vector3(0, -0.5, 0)], [Vector3(3, 4, 3), Vector3(0, 2, -4)]]:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = b[0]
		cs.shape = box
		body.add_child(cs)
		body.position = b[1]
		w.add_child(body)
	var a: Node3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	w.add_child(a)
	a.global_position = Vector3(0, 0.1, 0)
	var goal := Vector3(0, 0, -10)
	a.set("nav_goal", goal)
	var t := 0.0
	while t < 14.0 and a.global_position.distance_to(goal) > 2.0:
		var d := goal - a.global_position
		d.y = 0.0
		a.set("move_intent", d.normalized())
		await physics_frame
		t += 1.0 / 60.0
	ok(a.global_position.distance_to(goal) <= 2.5, "round the rock in %.1f s" % t)
