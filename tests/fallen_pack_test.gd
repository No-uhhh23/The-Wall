extends SceneTree
## Headless: your pack where you fell is saved, comes back after a scene
## change, shows on the map, and is forgotten once taken or carried off.
## Run: godot --headless --script res://tests/fallen_pack_test.gd

var fails := 0


func ok(c: bool, what: String) -> void:
	if not c:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	await process_frame
	SaveGame.new_game("warrior", "male")
	PlayerData.ensure_started()
	var scene := Node3D.new()
	root.add_child(scene)
	var bag := LootBag.new()
	bag.items = [{"id": "wolf_pelt", "count": 2, "name": "Wolf Pelt", "value": 5}]
	bag.gold = 40
	bag.dropped_by_local_player = true
	scene.add_child(bag)
	bag.global_position = Vector3(12, 3, -40)
	FallenPack.remember(bag)
	ok(bag.style == "fallen" and bag.is_in_group("fallen_packs"), "own pack looks special")
	ok(FallenPack.entries().size() == 1, "remembered")
	ok(FallenPack.map_points()[0].xz == Vector2(12, -40), "on the map")
	# Saved to disk and read back.
	SaveGame.extra = {}
	SaveGame.load_game()
	ok(FallenPack.entries().size() == 1, "survives a reload")
	# Scene change: the old node goes, the pack comes back.
	scene.free()
	scene = Node3D.new()
	root.add_child(scene)
	FallenPack.restore(scene)
	FallenPack.restore(scene)   # twice: still one
	var bags := get_nodes_in_group("fallen_packs")
	ok(bags.size() == 1, "restored once")
	var b: LootBag = bags[0]
	ok(b.global_position.distance_to(Vector3(12, 3, -40)) < 0.01 and b.gold == 40 and b.items.size() == 1, "restored where and what")
	# Someone else takes it: grudge, forgotten.
	var thief := Node3D.new()
	scene.add_child(thief)
	thief.global_position = b.global_position
	ok(b.take(thief), "taken")
	ok(FallenPack.entries().is_empty(), "forgotten once taken")
	ok(not b.is_in_group("loot_bags"), "out of the list at once")
	# A companion carrying it home (empties and frees it) also forgets it.
	var b2 := LootBag.new()
	b2.items = [{"id": "wolf_pelt", "count": 1}]
	b2.dropped_by_local_player = true
	scene.add_child(b2)
	FallenPack.remember(b2)
	b2.items = []
	b2.gold = 0
	b2.queue_free()
	await process_frame
	ok(FallenPack.entries().is_empty(), "forgotten when carried off")
	# Monster loot is a light, not a pack.
	var l := LootBag.new()
	l.items = [{"id": "wolf_pelt", "count": 1}]
	scene.add_child(l)
	ok(l.style == "light" and not l.is_in_group("fallen_packs"), "kills drop lights")
	print("fallen_pack_test: %d failed" % fails)
	quit(1 if fails else 0)
