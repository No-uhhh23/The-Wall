extends SceneTree
## Usable map fragments (scripts/loot/treasure_maps.gd): builds the land beyond,
## then reads fragments until nothing is left to find.
##   godot --headless --path . --script res://tests/treasure_maps_test.gd -- --no-mobs --no-mount

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", what)


## Marks a find as made, the way its own system does.
func _find(key: String) -> void:
	var id := key.substr(key.find("/") + 1)
	match key.get_slice("/", 0):
		"stash": HiddenStashes.found_map()[id] = true
		"secret": root.get_node("Secrets").state(id)["found"] = true
		"wonder": Wonders.memory(id)["found"] = true
		"place":
			var all: Dictionary = SaveGame.extra.get("places", {})
			all[id] = 1
			SaveGame.extra["places"] = all
		"town": BeyondTowns.mark_found(id)
		"castle":
			var all: Dictionary = SaveGame.extra.get("castle_secrets", {})
			all[id] = {"lit": [], "taken": true}
			SaveGame.extra["castle_secrets"] = all


func _use(id: StringName) -> Dictionary:
	PlayerData.bag.clear()
	PlayerData.add_item(id, 1)
	return TreasureMaps.use(0)


func _initialize() -> void:
	await process_frame
	SaveGame.extra = {}
	PlayerData.started = true
	for id: StringName in TreasureMaps.MAPS:
		var it := PlayerData.item(id)
		ok(it.kind == "map" and it.icon != "", "%s is a map with an icon" % id)
		ok(it.rarity == ["", "uncommon", "rare", "epic", "legendary"][TreasureMaps.MAPS[id][0]], "%s: rarity follows what it leads to" % id)
	var early := _use(&"map_scrap")
	ok(early.mark.is_empty() and PlayerData.bag.size() == 1, "before the first crossing it is kept")

	var world: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.ready_to_play:
		await process_frame
	var spots: Array = SaveGame.extra.get("treasure_spots", [])
	var count := {}
	for s: Array in spots:
		count["%s %d" % [String(s[0]).get_slice("/", 0), s[1]]] = int(count.get("%s %d" % [String(s[0]).get_slice("/", 0), s[1]], 0)) + 1
		ok(not TreasureMaps.is_found(s[0]), "%s starts unfound" % s[0])
		ok(MapCharts.world_rect().has_point(Vector2(s[3], s[4])), "%s is on the chart" % s[0])
	print("finds by kind and rank: ", count)
	ok(count.get("stash 1", 0) == HiddenStashes.total(), "every hidden chest is known")
	ok(count.get("castle 4", 0) == BeyondWorldGen.CASTLES.size() and count.get("secret 4", 0) == 1, "a king's weapon in every castle, and the Vault")

	# Each leads to its own rank, regional ones into their region.
	for id: StringName in TreasureMaps.MAPS:
		for i in 3:
			var got := _use(id)
			ok(not got.mark.is_empty() and PlayerData.bag.is_empty(), "%s is used up" % id)
			ok(int(got.mark.rank) == TreasureMaps.MAPS[id][0], "%s: rank %s" % [id, got.mark])
			if i == 0 and TreasureMaps.MAPS[id][1] >= 0:
				ok(BeyondWorldGen.KIN[got.mark.region] == TreasureMaps.MAPS[id][1], "%s stays in its region" % id)
		print("  %-26s %s" % [id, TreasureMaps.marks()[-1]])

	# The live X's follow the places themselves.
	for p in root.get_node("Secrets").places:
		for s: Array in spots:
			if s[0] == "secret/" + p.def.id:
				ok(Vector2(s[3], s[4]).distance_to(Vector2(p.position.x, p.position.z)) < 1.0, "%s stands under its X" % p.def.id)

	# Finding clears the X; the saved list survives the save file's round trip.
	var before := TreasureMaps.marks().size()
	var first: Dictionary = TreasureMaps.marks()[0]
	SaveGame.extra = str_to_var(var_to_str(SaveGame.extra))
	ok(TreasureMaps.marks().size() == before, "marks survive saving")
	_find(first.key)
	TreasureMaps.sweep()
	ok(TreasureMaps.marks().size() == before - 1, "a found X is rubbed out")
	ok(TreasureMaps.nearest(Vector2.ZERO).size() <= TreasureMaps.ON_COMPASS, "only the nearest on the compass")
	# An X whose find moved away gets another.
	TreasureMaps.marks()[0].key = "stash/gone_0_0"
	TreasureMaps._mend(SaveGame.extra["treasure_spots"])
	ok(TreasureMaps.marks().size() == before - 1 and not TreasureMaps.marks().any(func(m): return m.key == "stash/gone_0_0"), "a lost X is replaced")

	# Never the same thing twice, never something found, until all is found.
	var seen := {}
	for m in TreasureMaps.marks():
		seen[m.key] = true
	while true:
		var got := _use(&"map_scrap")
		if got.mark.is_empty():
			break
		ok(not seen.has(got.mark.key) and got.mark.key != first.key, "%s only once" % got.mark.key)
		seen[got.mark.key] = true
	ok(seen.size() == spots.size() - 1, "every find gets its X (%d of %d)" % [seen.size(), spots.size() - 1])
	ok(PlayerData.bag.size() == 1, "with nothing left the fragment is kept")
	var t0 := Time.get_ticks_usec()
	for i in 100:
		TreasureMaps.sweep()
	print("sweep over %d marks: %.3f ms" % [TreasureMaps.marks().size(), (Time.get_ticks_usec() - t0) / 100000.0])

	# How rare each really is: fragments per 1000 chests of each tier.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for tier in range(1, 6):
		var n := {}
		for i in 4000:
			for e in LootTables.roll_cache("frost", tier, rng):
				if TreasureMaps.is_map(StringName(str(e.id))):
					var r: String = PlayerData.item(StringName(str(e.id))).rarity
					n[r] = int(n.get(r, 0)) + 1
		print("tier %d chests, maps per 1000: " % tier, n.keys().map(func(k): return "%s %.1f" % [k, n[k] / 4.0]))
	print("treasure maps: %d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id())
