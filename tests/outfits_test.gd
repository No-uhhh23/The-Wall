extends SceneTree
## Headless check of weapon slots and backpacks (scripts/items/outfitting.gd,
## PlayerData's weapon sets, WeaponSwap, a full pack, old saves). ~20 s.
##   godot --headless --path . --script res://tests/outfits_test.gd

const Outfitting := preload("res://scripts/items/outfitting.gd")
const WeaponUpgrade := preload("res://scripts/items/weapon_upgrade.gd")

var fails := 0
var checks := 0


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


## Everything you have on you, id -> count.
func _all() -> Dictionary:
	var h := Chronicle.holdings()
	var out := {}
	for k in h:
		out[String(k)] = h[k]
	return out


func _put(id: StringName, set_index := -1) -> void:
	PlayerData.add_item(id)
	ok(PlayerData.equip(PlayerData.bag.size() - 1, set_index), "equip %s in slot %d" % [id, set_index])


func _fresh() -> void:
	SaveGame.new_game("metal", "male")
	PlayerData.started = false
	PlayerData.ensure_started()


func _run() -> void:
	_steps()
	_buying()
	_slots()
	_old_saves()
	_full_pack()
	await _switching()
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)


func _steps() -> void:
	for kind: String in Outfitting.STEPS:
		var last := 0
		for s in Outfitting.STEPS[kind]:
			ok(int(s.gold) > last, "%s costs more than the one before" % s.name)
			last = int(s.gold)
			for e in s["items"]:
				ok(PlayerData.item(e[0]).description != "Unknown item.", "%s is a real item" % e[0])
				ok(not WeaponUpgrade.sources(e[0]).is_empty(), "a monster drops %s" % e[0])
			ok(ResourceLoader.exists(Outfitting.as_item(kind, 0).icon), "icon of %s" % s.name)
	for kind: String in Outfitting.KEEPERS:
		ok(ShopCatalog.get_shop(Outfitting.KEEPERS[kind][0]).get("outfits", "") == kind, "keeper sews " + kind)


func _buying() -> void:
	_fresh()
	ok(PlayerData.weapon_sets.size() == 1 and PlayerData.bag_capacity == 42, "a new game has one weapon slot and 42 spaces")
	ok(Outfitting.buy("arms") != "", "nothing for nothing")
	for kind: String in Outfitting.STEPS:
		for i in Outfitting.STEPS[kind].size():
			var s: Dictionary = Outfitting.STEPS[kind][i]
			PlayerData.gold = int(s.gold)
			ok(Outfitting.blocker(kind) != "", "%s needs its parts" % s.name)
			for e in s["items"]:
				PlayerData.add_item(e[0], int(e[1]))
			if int(s.get("bosses", 0)) > 0:
				PlayerData.bosses_slain = []
				ok(Outfitting.blocker(kind).contains("oss"), "%s needs bosses" % s.name)
				PlayerData.bosses_slain = [&"a", &"b", &"c", &"d"].slice(0, int(s.bosses))
			ok(Outfitting.wanted_for(s["items"][0][0]).contains(s.name), "the part says what it is for")
			ok(Outfitting.reserved().get(s["items"][0][0], 0) >= int(s["items"][0][1]), "sell-all keeps the parts of %s" % s.name)
			var room := PlayerData.bag_capacity
			ok(Outfitting.buy(kind) == "", "%s is sewn" % s.name)
			ok(PlayerData.gold == 0 and PlayerData.count_of(s["items"][0][0]) == 0, "%s is paid for" % s.name)
			if kind == "pack":
				ok(PlayerData.bag_capacity == room + int(s.room), "%s adds its room" % s.name)
			else:
				ok(PlayerData.weapon_sets.size() == i + 2, "%s opens a slot" % s.name)
		ok(Outfitting.next(kind).is_empty() and Outfitting.buy(kind) != "", "no more %s after the last" % kind)
	ok(PlayerData.bag_capacity == 84, "84 spaces with every pack (%d)" % PlayerData.bag_capacity)
	_fresh()
	PlayerData.add_item(&"shimmer_shard", 4)
	ok(Outfitting.reserved().is_empty(), "a newcomer can sell the first loot for a bed")


func _slots() -> void:
	_fresh()
	PlayerData.outfits = {"arms": 3}
	PlayerData.fit_outfits()
	_put(&"arming_sword")
	_put(&"heater_shield")
	_put(&"yew_longbow", 1)
	_put(&"iron_greatsword", 2)
	var before := _all()
	ok(PlayerData.equipment.main_hand == &"arming_sword", "slot I stays in hand")
	ok(PlayerData.switch_set(1) and PlayerData.equipment.get("main_hand") == &"yew_longbow" and not PlayerData.equipment.has("off_hand"), "bow in hand, shield put away")
	ok(PlayerData.hands_of(0) == {"main_hand": &"arming_sword", "off_hand": &"heater_shield"}, "sword and shield wait together")
	ok(not PlayerData.switch_set(1) and not PlayerData.switch_set(9), "no switch to the same or a missing slot")
	ok(PlayerData.exchange_sets(1, 2) and PlayerData.equipment.main_hand == &"iron_greatsword", "slots trade places")
	ok(PlayerData.exchange_sets(0, 3) and PlayerData.hands_of(0).is_empty(), "a slot can move to an empty one")
	ok(_all() == before, "switching loses nothing")
	# Two hands: a shield can't sit beside a greatsword, in any slot.
	_put(&"heater_shield", 2)
	ok(PlayerData.hands_of(2) == {"off_hand": &"heater_shield"} and PlayerData.count_of(&"yew_longbow") == 1, "a shield sends the bow to the pack")
	_put(&"iron_greatsword", 2)
	ok(PlayerData.hands_of(2) == {"main_hand": &"iron_greatsword"}, "a greatsword sends the shield to the pack")
	ok(PlayerData.empty_set(2, "main_hand") and PlayerData.hands_of(2).is_empty(), "a slot can be emptied")
	ok(PlayerData.owns(&"arming_sword") and not PlayerData.owns(&"dawnbreaker_x"), "owns() looks in the slots")
	# The anvil reaches weapons that are put away.
	var entry := {}
	for e in WeaponUpgrade.owned():
		if e.id == &"arming_sword" and e.has("set"):
			entry = e
	ok(not entry.is_empty(), "Holt sees the weapon in a slot")
	var n := WeaponUpgrade.needs(&"arming_sword")
	for e in n["items"]:
		PlayerData.add_item(e.id, int(e.count))
	PlayerData.gold = int(n.gold)
	ok(WeaponUpgrade.upgrade(entry) == "" and WeaponUpgrade.level_of(PlayerData.hands_of(entry.set).main_hand) == 1, "and upgrades it there")
	# Save and load.
	before = _all()
	var set_before := PlayerData.active_set
	PlayerData.save()
	SaveGame.load_game()
	PlayerData.started = false
	PlayerData.weapon_sets = [{}]
	PlayerData.outfits = {}
	PlayerData.ensure_started()
	ok(_all() == before and PlayerData.active_set == set_before and PlayerData.weapon_sets.size() == 4, "slots come back from the save")


func _old_saves() -> void:
	_fresh()
	for i in 50:
		PlayerData.add_item(&"arming_sword")
	var old := PlayerData.to_dict()
	for k in ["outfits", "weapon_sets", "active_set"]:
		old.erase(k)
	var before := _all()
	PlayerData.outfits = {"arms": 3, "pack": 5}
	PlayerData.fit_outfits()
	PlayerData.from_dict(old)
	ok(_all() == before, "an old save keeps every item, over-full pack and all")
	ok(PlayerData.weapon_sets.size() == 1 and PlayerData.active_set == 0 and PlayerData.bag_capacity == 42, "an old save starts with one slot, 42 spaces")
	# A damaged one: more weapons ready than slots.
	old["weapon_sets"] = [{"main_hand": &"yew_longbow"}, {"main_hand": &"war_hammer"}, {}]
	old["active_set"] = 2
	before = _all()
	PlayerData.from_dict(old)
	ok(PlayerData.count_of(&"yew_longbow") == 1 and PlayerData.count_of(&"war_hammer") == 1 and PlayerData.weapon_sets.size() == 1
			and PlayerData.equipment.size() == old.equipment.size(), "weapons without a slot go to the pack")


func _full_pack() -> void:
	_fresh()
	var me := Node3D.new()
	me.name = "Me"
	var ctl := Node.new()
	ctl.name = "PlayerController"
	me.add_child(ctl)
	root.add_child(me)
	ok(Combat.is_local_player(me), "stand-in counts as the player")
	PlayerData.add_item(&"boar_hide")
	while PlayerData.bag.size() < PlayerData.bag_capacity - 1:
		PlayerData.add_item(&"arming_sword")
	var pack := LootBag.new()
	pack.items = [{"id": "boar_hide", "count": 3}, {"id": "yew_longbow", "count": 1}, {"id": "war_hammer", "count": 1}, {"id": "gloomsilk", "count": 2}]
	pack.gold = 5
	root.add_child(pack)
	ok(pack.take(me), "takes what fits")
	ok(PlayerData.count_of(&"boar_hide") == 4 and PlayerData.count_of(&"yew_longbow") == 1 and PlayerData.gold == 5, "stacks, one weapon and the gold")
	ok(pack.items.size() == 2 and pack.is_in_group("loot_bags"), "the rest stays in the light")
	ok(not pack.take(me) and pack.items.size() == 2, "a full pack takes nothing, loses nothing")
	PlayerData.outfits = {"pack": 1}
	PlayerData.fit_outfits()
	ok(pack.take(me) and pack.items.is_empty() and PlayerData.owns(&"war_hammer"), "a bigger pack takes the rest")
	PlayerData.outfits["arms"] = 1
	PlayerData.fit_outfits()
	_put(&"boar_spear", 1)
	Combat.take_all_loot(me)
	ok(PlayerData.bag.all(func(e): return e.id == PlayerData.ARROW) and PlayerData.owns(&"boar_spear") and PlayerData.weapon_sets.size() == 2, "dying takes the pack, not the weapon slots")
	var own := LootBag.new()
	own.dropped_by_local_player = true
	for i in 30:
		own.items.append({"id": "arming_sword", "count": 1})
	root.add_child(own)
	var had := PlayerData.count_of(&"arming_sword")
	ok(own.take(me) and PlayerData.count_of(&"arming_sword") == had + 30, "your own fallen pack always comes back whole")
	me.free()


func _switching() -> void:
	_fresh()
	var holder := Node3D.new()
	root.add_child(holder)
	current_scene = holder
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = WorldBoundaryShape3D.new()
	floor_body.add_child(shape)
	holder.add_child(floor_body)
	var player: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
	holder.add_child(player)
	Combatant.attach(player)
	await _frames(20)
	PlayerData.outfits = {"arms": 2}
	PlayerData.fit_outfits()
	_put(&"arming_sword")
	_put(&"heater_shield")
	_put(&"light_crossbow", 1)
	GameMenu.sync_equipment(player)
	var swap := WeaponSwap.of(player)
	var c := Combat.combatant_of(player)
	await _frames(5)
	ok(c.weapon.kind != "crossbow" and c.offhand != null, "sword and shield to begin with (%s)" % c.weapon.kind)
	swap.ask_next()
	await _frames(4)
	ok(c.weapon.kind == "crossbow" and c.offhand == null and PlayerData.active_set == 1, "X brings the crossbow (%s)" % c.weapon.kind)
	c.loaded = false
	await _until(func(): return PlayerData.active_set == 0, func(): swap.ask(0))
	ok(c.weapon.kind != "crossbow" and c.offhand != null, "slot I brings sword and shield back")
	await _until(func(): return PlayerData.active_set == 1, func(): swap.ask(1))
	ok(not c.loaded, "switching does not wind the crossbow")
	await _until(func(): return PlayerData.active_set == 0, func(): swap.ask(0))
	# In the middle of a swing it waits.
	c.want_light = true
	await _until(func(): return c.state == Combatant.State.ATTACK)
	var swinging := c.state == Combatant.State.ATTACK
	swap.ask(1)
	await process_frame
	ok(swinging and PlayerData.active_set == 0, "a swing is finished first")
	await _until(func(): return PlayerData.active_set == 1)
	ok(PlayerData.active_set == 1 and c.state != Combatant.State.ATTACK, "then the weapon changes")
	swap.ask(2)
	swap.ask(3)
	await _frames(40)
	ok(PlayerData.active_set == 1, "empty and closed slots do nothing")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(done: Callable, first := Callable()) -> void:
	if first.is_valid():
		first.call()
	var t := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - t < 4000:
		await process_frame
	await _frames(3)
