extends SceneTree
## Headless checks for the loot thread (scripts/loot/):
##   godot --headless --path . --script res://tests/loot_test.gd
## Every loot item resolves through PlayerData.item, every model builds, every
## monster loot id is defined, chests roll for every theme and tier, worn
## trinkets change the player's numbers, collections assemble, caches open.

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# Catalog
	for id in LootCatalog.all_ids():
		var it := PlayerData.item(id)
		ok(it.description != "Unknown item.", "item resolves: %s" % id)
		ok(it.rarity in LootTables.RARITIES, "rarity: %s" % id)
		ok(int(it.value) > 0, "value: %s" % id)
		ok(it.kind in ["loot", "relic", "map", "consumable", "armor"], "kind: %s" % id)
		if it.kind == "armor":
			ok(it.slot in ["ring", "amulet"], "trinket slot: %s" % id)
		if it.kind == "consumable":
			ok(int(it.stats.get("heal", 0)) > 0, "elixir heals: %s" % id)
		ok(String(it.icon).begins_with(LootCatalog.ICON_DIR), "icon path: %s" % id)
	# Every monster loot id is a real item now.
	for key in MobCatalog.MOBS:
		for e in MobCatalog.MOBS[key].get("loot", []):
			var it := PlayerData.item(StringName(e[0]))
			ok(it.description != "Unknown item.", "mob loot %s (%s)" % [e[0], key])
	# Models
	var shapes := {}
	for id in LootCatalog.art_ids():
		var a := LootCatalog.art_of(id)
		shapes[a[0]] = true
		var n := LootModels.build(id)
		var b := LootModels.bounds(n)
		ok(n.get_child_count() > 0 and b.size.length() > 0.2 and b.size.length() < 4.0, "model %s (%s) size %s" % [id, a[0], b.size])
		n.free()
	for f in DirAccess.get_files_at(LootModels.DIR):
		var id := f.trim_suffix(".remap").get_basename()
		var made := LootModels.shape_part(id) if id in LootModels.PARTS else LootModels.shape_mesh(StringName(id))
		var baked: ArrayMesh = load(LootModels.DIR + id + ".res")
		ok(baked.get_aabb().is_equal_approx(made.get_aabb()) and baked.get_surface_count() == made.get_surface_count(), "%s is baked from its design (run tests/loot_bake.gd)" % id)
	ok(LootCatalog.guess_art({"name": "Warden Sigil of Ash", "kind": "quest"})[0] == "sigil", "guess art")
	# Collections reference real items
	for k in LootCatalog.COLLECTIONS:
		var c: Dictionary = LootCatalog.COLLECTIONS[k]
		ok(LootCatalog.has_item(StringName(c.result)), "collection result %s" % k)
		for p in c.pieces:
			ok(LootCatalog.has_item(StringName(p)), "piece %s" % p)
	# Pools: every region has something of each everyday category.
	for r in 8:
		for cat in ["herb", "material", "gem", "treasure", "trinket", "relic", "map", "curio"]:
			ok(not LootTables._pool(r, cat).is_empty(), "pool region %d %s" % [r, cat])
	# Caches
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var by_rarity := {}
	for th in LootTables.THEMES:
		for tier in range(1, 6):
			for i in 30:
				var got := LootTables.roll_cache(th, tier, rng)
				ok(not got.is_empty(), "cache %s t%d not empty" % [th, tier])
				for e in got:
					var it := PlayerData.item(StringName(str(e.id)))
					ok(it.description != "Unknown item.", "cache item %s" % e.id)
					by_rarity[tier] = by_rarity.get(tier, {})
					by_rarity[tier][it.rarity] = int(by_rarity[tier].get(it.rarity, 0)) + 1
			ok(LootTables.cache_gold(tier, rng) > 0, "gold")
	print("cache rarities by tier: ", by_rarity)
	# Worn trinket mods
	PlayerData.equipment["ring"] = &"ring_of_greenmeadow"
	PlayerData.equipment["amulet"] = &"amulet_of_the_wall"
	var totals := {}
	LootCatalog.add_worn_mods(totals)
	ok(is_equal_approx(float(totals.get("max_health", 0)), 55.0), "worn max_health %s" % totals)
	SkillRuntime.mark_dirty()
	ok(SkillRuntime.total("max_health") >= 55.0, "skill runtime sees trinkets")
	PlayerData.equipment.clear()
	ok(LootCatalog.get_item(&"scorpion_ring").description.contains("critical"), "mods text")
	# Collections assemble
	LootCatalog.watch_collections()
	PlayerData.bag.clear()
	for p in LootCatalog.COLLECTIONS.sundered_crown.pieces:
		PlayerData.add_item(StringName(p), 1)
	await process_frame
	await process_frame
	ok(PlayerData.count_of(&"sundered_crown") == 1, "crown assembled")
	ok(PlayerData.count_of(&"crown_shard_sun") == 0, "pieces used")
	# A cache opens into a LootBag
	var world := Node3D.new()
	root.add_child(world)
	for tier in range(1, 6):
		var c := LootCache.spawn(world, Vector3(tier * 3.0, 0, 0), "frost", tier)
		var bag := c.open()
		ok(bag != null and (bag.items.size() > 0 or bag.gold > 0), "cache tier %d opens" % tier)
		ok(c.open() == null, "opens once")
	# Emptied chests stay empty until the next game day.
	var again := LootCache.spawn(world, Vector3(3.0, 0, 0), "frost", 1)
	await process_frame
	await process_frame
	ok(again.opened and again.open() == null, "emptied today stays empty")
	WorldTime.minutes += WorldTime.DAY_MINUTES
	var next_day := LootCache.spawn(world, Vector3(3.0, 0, 0), "frost", 1)
	await process_frame
	await process_frame
	ok(not next_day.opened and next_day.open() != null, "refills next day")
	# Monster bonus from a real mob
	var m := Mob.create(&"rimeclaw", 8)
	world.add_child(m)
	var n := 0
	for i in 400:
		n += LootTables.monster_bonus(m, rng).size()
	print("rimeclaw lvl 8: %.2f bonus drops per kill" % (n / 400.0))
	ok(n > 0, "monster bonus drops")
	# A monster killed while a habit steers it (MobHabits stands in as its brain, and has no purse) still drops its things.
	m.brain = MobHabits.new()
	m.holds_gold = 7
	var lying := get_nodes_in_group("loot_bags").size()
	Combat.on_monster_death(m, null)
	ok(get_nodes_in_group("loot_bags").size() == lying + 1, "killed in a habit: it still drops")
	m.brain.free()
	print("loot_test: %d checks, %d failures, %d items, %d shapes" % [checks, fails, LootCatalog.all_ids().size(), shapes.size()])
	quit(1 if fails > 0 else 0)
