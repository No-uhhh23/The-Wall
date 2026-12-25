extends SceneTree
## Saves beyond the Wall: soon after a find, never in a fight, and what was found and where always from one moment.
##   godot --headless --fixed-fps 60 --path . --script res://tests/save_beyond_test.gd -- --no-mobs

var fails := 0
var SG: Script
var PD: Script
var scene: Node
var player: Node3D
var life: Node


func ok(good: bool, what: String) -> void:
	print("PASS  " if good else "FAIL  ", what)
	if not good:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _disk() -> Dictionary:
	SG.finish()
	var cf := ConfigFile.new()
	cf.load(SG.path())
	return cf.get_value("extra", "data", {})


func _ore(d: Dictionary) -> int:
	var n := 0
	for it in d.get("player_data", {}).get("bag", []):
		if str(it.id) == "cinder_ore":
			n += int(it.count)
	return n


## Game seconds until `done`, or -1 after `limit`; `each` runs every frame.
func _until(done: Callable, limit: float, each := Callable()) -> float:
	for i in int(limit * 60.0):
		if each.is_valid():
			each.call(i)
		await process_frame
		if i % 15 == 0 and done.call():
			return i / 60.0
	return -1.0


func _run() -> void:
	SG = load("res://scripts/ui/save_game.gd")
	PD = load("res://scripts/ui/menus/player_data.gd")
	var J := root.get_node("Journey")
	SG.new_game("metal", "male")
	J.reset_for_new_game()
	J.finish_intro()
	J.complete_step(J.QUEST, "loot")      # the first find of a new game saves by itself
	change_scene_to_file("res://scenes/beyond/beyond.tscn")
	while current_scene == null or current_scene.get("ready_to_play") != true:
		await process_frame
	scene = current_scene
	player = scene.player
	life = load("res://scripts/combat/combat.gd").health_of(player)
	for n in get_nodes_in_group("players"):      # other wanderers would join in
		if n != player:
			n.queue_free()
	await _until(func() -> bool: return false, 25.0)

	PD.add_item(&"cinder_ore", 7)
	PD.add_gold(55)
	var t: float = await _until(func() -> bool: return _ore(_disk()) == 7, 30.0)
	ok(t > 0.0 and t <= 20.0, "a find is on disk after %.0f s" % t)
	ok(int(_disk().player_data.gold) == PD.gold, "with its gold")

	# a chest: opened, its pile left lying, then taken
	var caches := scene.find_children("*", "LootCache", true, false)
	var chest: Node = null
	for c in caches:
		if not c.opened:
			chest = c
			break
	if chest:
		player.set_physics_process(false)
		player.global_position = chest.global_position + Vector3(0, 0.2, 1.2)
		var bag: Node = chest.open()
		PD.add_xp(1)
		t = await _until(func() -> bool: return _disk().get("loot_caches", {}).has(chest.save_key()), 15.0)
		ok(t < 0.0, "a chest whose pile still lies there is not saved as empty")
		bag.take(player)
		t = await _until(func() -> bool: return _disk().get("loot_caches", {}).has(chest.save_key()), 20.0)
		ok(t > 0.0, "taken: saved after %.0f s" % t)
		ok(var_to_str(_disk().player_data.bag) == var_to_str(PD.bag), "the chest empty and its things in the bag")
		player.set_physics_process(true)
	else:
		print("      no chest near enough to be built")

	# a fight, then calm
	var m: Node3D = load("res://scripts/mobs/mob.gd").create(&"shardling", 1)
	m.position = player.global_position + Vector3(4, 0.5, 0)
	m.ground_height = scene.gen.height_at
	scene.add_child(m)
	m.set_physics_process(false)
	m.target = player
	PD.add_item(&"cinder_ore", 1)
	t = await _until(func() -> bool: return _ore(_disk()) == 8, 60.0, func(i: int) -> void:
		life.health = life.max_health - (10.0 if (i / 120) % 2 == 0 else 1.0))
	ok(t < 0.0, "no save in a minute of fighting")
	m.queue_free()
	t = await _until(func() -> bool: return _ore(_disk()) == 8, 30.0)
	ok(t > 0.0 and t <= 10.0, "saved %.0f s after it" % t)

	# something that hunts you and never comes
	m = load("res://scripts/mobs/mob.gd").create(&"shardling", 1)
	m.position = player.global_position + Vector3(15, 6, 0)
	scene.add_child(m)
	m.set_physics_process(false)
	m.target = player
	PD.add_item(&"cinder_ore", 1)
	t = await _until(func() -> bool: return _ore(_disk()) == 9, 90.0)
	ok(t > 20.0 and t < 45.0, "a hunter that can't get at you holds it off %.0f s" % t)
	m.queue_free()

	# dying
	PD.add_item(&"cinder_ore", 1)
	life.take_damage(99999.0, null) if life.has_method("take_damage") else null
	await _until(func() -> bool: return false, 3.0)
	var d := _disk()
	var packs: Array = d.get("fallen_packs", [])
	print("      keys: ", d.keys())
	ok(_ore(d) == 0 and packs.size() == 1, "dead: %d ore in the bag, %d pack lying beyond" % [_ore(d), packs.size()])
	print("save beyond: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())
