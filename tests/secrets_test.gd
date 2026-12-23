extends SceneTree
## Hidden places: builds the land beyond and the outpost, checks every place
## is placed, in its region, apart from the others, and that its puzzle,
## door and cache work.
##   godot --headless --script res://tests/secrets_test.gd -- --no-mobs [--outpost-only|--beyond-only]

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL ", what)


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var secrets: Node = root.get_node("Secrets")
	SaveGame.extra = {}
	if not "--outpost-only" in args:
		var scene: Node = load("res://scenes/beyond/beyond.tscn").instantiate()
		root.add_child(scene)
		await scene.world_ready
		# the places go up in slices during play: wait until nobody builds any more
		var pace: GDScript = load("res://scripts/ui/loading/load_pace.gd")
		for i in 9000:
			if i > 60 and not pace.active:
				break
			await process_frame
		var places: Array = secrets.places
		ok(places.size() == SecretCatalog.places_in("beyond").size(), "all beyond places built (%d)" % places.size())
		for i in places.size():
			var a: SecretPlace = places[i]
			var r := int(a.def.region)
			var b: int = scene.gen.biome_at(a.position.x, a.position.z)
			print("  %-22s %-28s %s  h=%.1f" % [a.def.id, BeyondWorldGen.BIOME_NAMES[b], Vector2(a.position.x, a.position.z).round(), a.position.y])
			if r >= 0:
				ok(b == r, "%s in its region" % a.def.id)
			ok(a.position.y > 1.0, "%s on dry ground" % a.def.id)
			for j in range(i + 1, places.size()):
				ok(a.position.distance_to(places[j].position) > 200.0, "%s apart from %s" % [a.def.id, places[j].def.id])
			for l in scene.landmarks.get_children():
				if l.has_meta("landmark_name") and not String(l.name).begins_with("FloatingIsland"):
					ok(Vector2(a.position.x, a.position.z).distance_to(Vector2(l.position.x, l.position.z)) > 120.0, "%s clear of %s" % [a.def.id, l.name])
		_caverns_and_stashes(secrets, places, scene)
		await _puzzles(secrets, places, scene)
		scene.queue_free()
		await process_frame
		await process_frame
	if not "--beyond-only" in args:
		var main: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(main)
		for i in 1200:
			if i > 60 and secrets.places.size() >= 3:
				break
			await physics_frame
		var op: Array = secrets.places
		ok(op.size() == 3, "3 outpost places (%d)" % op.size())
		for p: SecretPlace in op:
			print("  %-22s %s" % [p.def.id, p.global_position.round()])
	print("secrets_test: %d checks, %d failed" % [checks, fails])
	quit(1 if fails > 0 else 0)


## Deep caves have two side chests; hidden stashes: 8 per region, apart, in
## their region, on dry ground, clear of the hidden places, each with a chest
## and a glint, and finding one counts.
func _caverns_and_stashes(secrets: Node, places: Array, scene: Node) -> void:
	for p: SecretPlace in places:
		if p.def.get("deep", false):
			var n := 0
			for c in p.get_children():
				if c is LootCache:
					n += 1
			ok(n == 2, "%s has two side chests (%d)" % [p.def.id, n])
	var hs: HiddenStashes = secrets.stashes
	ok(hs != null, "hidden stashes built")
	if hs == null:
		return
	ok(hs.stashes.size() == HiddenStashes.total(), "%d stashes (%d)" % [HiddenStashes.total(), hs.stashes.size()])
	var per := {}
	var kinds := {}
	for i in hs.stashes.size():
		var s: Dictionary = hs.stashes[i]
		var pos: Vector3 = s.pos
		per[s.region] = int(per.get(s.region, 0)) + 1
		kinds[s.kind] = int(kinds.get(s.kind, 0)) + 1
		ok(scene.gen.biome_at(pos.x, pos.z) == int(s.region), "stash %s in its region" % s.key)
		ok(pos.y > 2.0, "stash %s on dry ground" % s.key)
		ok(s.get("cache") is LootCache, "stash %s has a chest" % s.key)
		ok(s.get("glint") is CPUParticles3D, "stash %s glints" % s.key)
		for j in range(i + 1, hs.stashes.size()):
			ok(pos.distance_to(hs.stashes[j].pos) > HiddenStashes.APART - 1.0, "stash %s apart from %s" % [s.key, hs.stashes[j].key])
		for p: SecretPlace in places:
			ok(Vector2(pos.x, pos.z).distance_to(Vector2(p.position.x, p.position.z)) > 60.0, "stash %s clear of %s" % [s.key, p.def.id])
		if s.get("cache") is LootCache:
			var c: LootCache = s.cache
			ok(absf(c.global_position.y - pos.y) < 4.0, "stash %s chest near the ground (%.1f vs %.1f)" % [s.key, c.global_position.y, pos.y])
	for r in 8:
		ok(int(per.get(r, 0)) == HiddenStashes.PER_REGION, "%d stashes in %s (%d)" % [HiddenStashes.PER_REGION, BeyondWorldGen.BIOME_NAMES[r], int(per.get(r, 0))])
	print("  stash kinds: ", kinds)
	ok(kinds.size() >= 7, "at least 7 kinds of hiding place (%d)" % kinds.size())
	var first: Dictionary = hs.stashes[0]
	hs._discover(first, secrets)
	ok(HiddenStashes.found_map().has(String(first.key)), "finding a stash is saved")
	ok(not first.has("glint"), "a found stash stops glinting")


func _puzzles(secrets: Node, places: Array, scene: Node) -> void:
	for p: SecretPlace in places:
		var kind := String(p.def.get("puzzle", ""))
		match kind:
			"braziers":
				var order: Array = p._piece_state.duplicate()
				p._light_brazier(order.find(2))
				ok(p._progress == 0, "wrong brazier resets")
				for n in range(1, order.size() + 1):
					p._light_brazier(order.find(n))
				ok(p.st.get("solved", false), "%s solved by lighting in order" % p.def.id)
			"bells":
				for i in p._piece_state:
					p._ring_bell(int(i))
				await create_timer(1.3).timeout
				ok(p.st.get("solved", false), "%s solved by the hymn" % p.def.id)
			"statues":
				for i in p._pieces.size():
					while int(p._piece_state[i]) != 0:
						p._turn_statue(i)
				await create_timer(1.2).timeout
				ok(p.st.get("solved", false), "%s solved by turning the watchers home" % p.def.id)
			"runes":
				for i in p._pieces.size():
					p._touch_rune(i)
				ok(p.st.get("solved", false), "%s solved by touching every rune" % p.def.id)
		if p._chest and p.def.form != "buried":
			var before: int = _bags_near(p).size()
			p._open_chest()
			await process_frame
			var bags := _bags_near(p)
			ok(bags.size() == before + 1, "%s cache drops a pack" % p.def.id)
			if bags.size() > before:
				var bag: LootBag = bags[bags.size() - 1]
				ok(not bag.items.is_empty() and bag.gold > 0, "%s pack has items and gold (%s)" % [p.def.id, bag.summary()])
				if p.def.get("relic", "") != "":
					ok(bag.items.any(func(e): return e.id == StringName(p.def.relic)), "%s gives its relic" % p.def.id)
			p._open_chest()
			await process_frame
			ok(_bags_near(p).size() == bags.size(), "%s cache stays empty until restock" % p.def.id)
	ok(secrets.carried_sigils().size() == 6, "six sigils from the puzzles (%d)" % secrets.carried_sigils().size())


## Loot bags round this place only: finds elsewhere in the land may still be
## arriving a frame at a time while the test runs.
func _bags_near(p: Node3D) -> Array:
	return p.get_tree().get_nodes_in_group("loot_bags").filter(func(b: Node) -> bool:
		return b is Node3D and b.is_inside_tree() and (b as Node3D).global_position.distance_to(p.global_position) < 40.0)
