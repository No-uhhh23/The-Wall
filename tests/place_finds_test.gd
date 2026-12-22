extends SceneTree
## Walks every place in the land beyond (small places, castles, sites, wonders)
## and fails if one of them has nothing to find, if a find is empty, or if it
## lies in the ground or in the air.
## Run: godot --headless --path . --script res://tests/place_finds_test.gd -- --no-mobs --no-mount   (about a minute)

func _initialize() -> void:
	await process_frame
	var world: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.ready_to_play:
		await process_frame
	for i in 6:
		await physics_frame
	var bad := 0
	var kinds := {}
	var worth := 0.0
	var total := 0
	if world.get("wonders"):   # they only go up when someone comes near
		world.wonders.set_process(false)      # and the small ones come down again
		for id: String in world.wonders.spots.keys() + world.wonders.small.keys():
			if not world.wonders.made.has(id):
				await world.wonders._make(id)
	if world.has_node("Towns"):
		var towns := world.get_node("Towns")
		towns.set_process(false)            # or it takes the far ones down again
		for id: String in BeyondTowns.TOWNS:
			if not towns.bodies.has(id):
				await towns.raise(id)
			while not towns.bodies[id].has_meta("finds_made"):   # it was already going up
				await process_frame
			for i in TownFinds.spots(id).size() + 2:             # set down one a frame
				await process_frame
	var small_places: BeyondStructures = world.get_node("Structures")
	for w: Array in small_places._waiting.duplicate():   # nor do those of the far north
		small_places._waiting.erase(w)
		await small_places.raise_waiting(w)
	for group: String in PlaceFinds.GROUPS:
		for place: Node3D in get_nodes_in_group(group):
			if place.has_meta("nothing_to_find"):      # a wonder that roams, say
				continue
			total += 1
			var name := String(place.get_meta("poi_name", place.name))
			if place.has_method("open_up"):           # it lies in something shut (a trunk, a grave)
				place.call("open_up")
			var here := PlaceFinds.at_place(place)
			var chests := here.filter(func(n: Node) -> bool: return n is LootCache)
			var small := here.filter(func(n: Node) -> bool: return n is PlaceFind)
			var note := ""
			if here.is_empty():
				note += "  <-- NOTHING TO FIND"
			for f: PlaceFind in small:
				kinds[f.kind] = kinds.get(f.kind, 0) + 1
				var v := float(f.gold)
				for it: Dictionary in f.items:
					v += float(it.value) * int(it.count)
				worth += v
				if v <= 0.0:
					note += "  <-- %s IS EMPTY" % f.kind
				var hit := PlaceFinds._ray(f, f.global_position + Vector3.UP * 0.6, f.global_position + Vector3.DOWN * 3.0)
				if hit.is_empty():
					continue      # terrain without collision this far from the player
				if absf((hit.position as Vector3).y - f.global_position.y) > 0.4:
					note += "  <-- %s %.1f m off the floor" % [f.kind, f.global_position.y - float(hit.position.y)]
			if note != "":
				bad += 1
			print("%-28s %-12s chests %s  small %s%s" % [name, place.get_meta("poi_kind", group), chests.map(func(c: LootCache) -> int: return c.tier), small.map(func(f: PlaceFind) -> String: return f.kind), note])
	print("%d places, %d with a problem. Small finds: %s, %.1f gold each on average" % [total, bad, kinds, worth / maxf(1.0, get_nodes_in_group("place_finds").size())])
	OS.kill(OS.get_process_id()) if bad == 0 else quit(1)
