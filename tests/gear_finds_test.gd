extends SceneTree
## Weapons and armour from creatures (GearFinds): 200 heroes of every class, 40
## kills each, then the save, whose kills count and what lies in the pack.
##   godot --headless --path . --script res://tests/gear_finds_test.gd

const HEROES := 200
var fails := 0
var rng := RandomNumberGenerator.new()


func ok(cond: bool, what: String) -> void:
	print("ok   " if cond else "FAIL ", what)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _hero(cls: String) -> void:
	SaveGame.new_game(cls, "female", "T")
	PlayerData.started = false
	PlayerData.ensure_started()


func _kill(mob: Mob, by: Node) -> LootBag:
	for b in get_nodes_in_group("loot_bags"):
		b.free()
	mob.remove_meta("loot_dropped")
	Combat.on_monster_death(mob, by)
	await process_frame
	var bags := get_nodes_in_group("loot_bags")
	return bags.back() if not bags.is_empty() else null


func _run() -> void:
	await process_frame
	rng.seed = 7
	var boar := Mob.create(&"thornback_boar", 1)
	boar.set_physics_process(false)
	boar.set_process(false)
	root.add_child(boar)
	for cls: String in ClassCatalog.IDS:
		var counts: Array[int] = []
		var firsts := {}
		var early := 99
		var late := 0
		var good := true
		for h in HEROES:
			_hero(cls)
			var found := 0
			for k in range(1, 41):
				var id := GearFinds.on_kill(boar, rng)
				if id == &"":
					continue
				found += 1
				GearFinds.taken(id)
				if found == 1:
					early = mini(early, k)
					late = maxi(late, k)
					var it := ItemCatalog.get_item(id)
					firsts[String(id)] = int(firsts.get(String(id), 0)) + 1
					good = good and it.slot == "main_hand" and it.class_affinity in ["", cls] and GearCompare.beats_worn(id) and GearCompare.beats_bag(id)
			counts.append(found)
		counts.sort()
		ok(early == GearFinds.FIRST_FROM and late == GearFinds.FIRST_BY, "%s: the first find falls between kill %d and %d" % [cls, early, late])
		ok(good, "%s: always a better weapon of their own kind: %s" % [cls, firsts])
		ok(counts[HEROES / 2] in [1, 2] and counts[0] >= 1, "%s: by kill 40 %d to %d finds, median %d" % [cls, counts[0], counts[-1], counts[HEROES / 2]])
	# Nobody goes without for longer than NO_LUCK.
	var dry := 0
	var worst := 0
	for i in 20000:
		dry += 1
		if GearFinds.on_kill(boar, rng) != &"":
			worst = maxi(worst, dry)
			dry = 0
	ok(worst == GearFinds.NO_LUCK, "the longest wait is %d kills" % worst)
	# The save: another go gives no second first find, and the count goes on.
	_hero("metal")
	for i in 5:
		GearFinds.on_kill(boar, rng)
	var kept := PlayerData.to_dict()
	_hero("metal")
	ok(PlayerData.gear_dry == 0, "a new hero starts from nothing")
	PlayerData.from_dict(kept)
	ok(PlayerData.gear_dry == 5 and not PlayerData.first_find, "the count comes back with the save")
	PlayerData.first_find = true
	kept = PlayerData.to_dict()
	_hero("metal")
	PlayerData.from_dict(str_to_var(var_to_str(kept)))
	ok(PlayerData.first_find, "so does having had it")
	kept.erase("first_find")
	kept.erase("gear_dry")
	PlayerData.from_dict(kept)
	ok(not PlayerData.first_find and PlayerData.gear_dry == 0, "a save from before still has it to come")
	# Heroes who own better, or fight another way.
	for case: Array in [["yew_longbow", "ranged"], ["bone_wand", "magic"], ["wardens_halberd", "melee"]]:
		_hero("shadow")
		PlayerData.add_item(StringName(case[0]))
		PlayerData.equip(PlayerData.bag.size() - 1)
		var got := {}
		var fits := true
		for i in 60:
			var id := GearFinds.first_find(3, rng)
			var it := ItemCatalog.get_item(id)
			got[id] = true
			fits = fits and not it.is_empty() and (it.kind == "armor" or (GearCompare._family(it) == case[1] and GearCompare.gain(id) <= GearFinds.FIRST_AT_MOST))
		ok(fits, "with a %s in hand: %s" % [case[0], got.keys()])
	# Through a real kill: whose counts, and what a full pack does with the find.
	var hero := CharacterBody3D.new()
	var pc := Node.new()
	pc.name = "PlayerController"
	hero.add_child(pc)
	root.add_child(hero)
	var friend := Node3D.new()
	friend.set_meta(&"party", "you")
	root.add_child(friend)
	var rival := Node3D.new()
	root.add_child(rival)
	SkillRuntime.beyond = true
	_hero("metal")
	for who: Array in [[rival, 0], [friend, 1], [hero, 2]]:
		await _kill(boar, who[0])
		ok(PlayerData.gear_dry == who[1], "kills counted after a stranger's, a friend's, your own: %d" % PlayerData.gear_dry)
	PlayerData.gear_dry = 11
	ok(PlayerData.first_card.is_empty(), "no card before there is a find")
	boar._rng.seed = 7            # no ring in this one: that would beat an empty finger, too
	var bag := await _kill(boar, hero)
	bag.items.push_front({"id": "rough_garnet", "count": 1})
	var piece := StringName(str(bag.items.filter(func(e: Dictionary) -> bool: return PlayerData.item(StringName(str(e.id))).kind == "weapon")[0].id))
	hero.global_position = bag.global_position
	while PlayerData.bag.size() < PlayerData.bag_capacity:
		PlayerData.add_item(&"traveler_hands")
	bag.gold = 0
	ok(bag.find == piece and bag.tint == LootBag.RARITY_TINT.get(PlayerData.item(piece).rarity, LootBag.RARITY_TINT.uncommon), "the light of the first find has the colour of its rarity")
	PlayerData.gear_dry = 11
	GearFinds.on_kill(boar, rng)
	ok(not GearFinds.gift, "no second one while it lies there")
	ok(not bag.take(hero) and bag.items.any(func(e: Dictionary) -> bool: return StringName(str(e.id)) == piece), "a full pack leaves the find lying")
	PlayerData.bag.pop_back()
	ok(bag.take(hero) and PlayerData.count_of(piece) == 1, "with room for one thing it is the find that goes in")
	ok(PlayerData.first_find and PlayerData.first_card.id == piece and PlayerData.first_card.why != "", "taking it brings its card: %s" % [PlayerData.first_card])
	kept = str_to_var(var_to_str(PlayerData.to_dict()))
	_hero("metal")
	ok(PlayerData.first_card.is_empty(), "a new hero has no card waiting")
	PlayerData.from_dict(kept)
	ok(PlayerData.first_card.get("id") == piece, "a card not seen yet comes back with the save")
	GearFinds.taken(&"wardens_halberd")
	ok(PlayerData.first_card.id == piece, "only ever one")
	# On the screen: after the fight, after what was up already, before a deed that falls with it, once.
	var notes := Notices._it
	var place := Node3D.new()
	root.add_child(place)
	current_scene = place
	Notices.told.clear()
	Notices.fight_top = 90.0
	await _frames(30)
	ok(Notices.told.is_empty(), "nothing while the fight is on")
	Notices.fight_top = 0.0
	Notices.tell("A deed.", 4.2, "Deed earned")
	notes._card.reparent(notes._rows, false)      # what the end of any fight does, card or not
	var from := Time.get_ticks_usec()
	notes._process(0.0)
	var cost := Time.get_ticks_usec() - from
	ok(cost < 2000, "the card costs %d us when it comes" % cost)
	await _frames(12)
	ok(Notices.told == [str(PlayerData.item(piece).name)], "then the card, before the deed: %s" % [Notices.told])
	ok(PlayerData.first_card.is_empty() and notes._find.visible and not notes._title.is_visible_in_tree(), "with its picture, in place of the words")
	await create_timer(FindCard.STAY + 1.2).timeout
	ok(Notices.told.size() == 2 and not notes._find.visible and notes._text.is_visible_in_tree(), "the deed after it: %s" % [Notices.told])
	# Bosses keep their own.
	var before := PlayerData.gear_dry
	boar.is_boss = true
	ok(GearFinds.on_kill(boar, rng) == &"" and PlayerData.gear_dry == before, "bosses don't count")
	print("RESULT gear finds: %d failed" % fails)
	boar.free()
	OS.kill(OS.get_process_id())


func _frames(n: int) -> void:
	for i in n:
		await process_frame
