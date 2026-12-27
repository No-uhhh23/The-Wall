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
	# Bosses keep their own.
	var before := PlayerData.gear_dry
	boar.is_boss = true
	ok(GearFinds.on_kill(boar, rng) == &"" and PlayerData.gear_dry == before, "bosses don't count")
	print("RESULT gear finds: %d failed" % fails)
	boar.free()
	OS.kill(OS.get_process_id())
