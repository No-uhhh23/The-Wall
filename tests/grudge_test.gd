extends SceneTree
## A stolen pack can be won back, once, whatever comes between: saving and quitting, two robbers, the same robber
## twice, a full backpack, saves from before the things were kept, a robber beaten beyond the Wall.
## Run: godot --headless --path . --script res://tests/grudge_test.gd   (its own XDG_DATA_HOME: it saves)

const ADV := "res://scenes/characters/adventurer.tscn"
const PLAYER := "res://scenes/characters/player.tscn"
const THINGS := [{"id": &"arming_sword+2", "count": 1}, {"id": &"iron_ore", "count": 7}, {"id": &"arrow", "count": 23}]

var fails := 0
var world: Node3D
var you: Node3D


func ok(good: bool, what: String) -> void:
	print("ok   " if good else "FAIL ", what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _person(name: String, at: Vector3, scene := ADV) -> Node3D:
	var n: Node3D = load(scene).instantiate()
	n.display_name = name
	world.add_child(n)
	n.global_position = at
	return n


func _hero() -> void:
	PlayerData._start_fresh(50)
	PlayerData.started = true
	PlayerData.bag = []


## What the program does when it is closed and opened again.
func _again() -> void:
	var file: Dictionary = str_to_var(var_to_str(SaveGame.extra["player_data"]))
	_hero()
	PlayerData.grudges = []
	Combat.duels.clear()
	PlayerData.from_dict(file)


func _rob(by: Node3D, things: Array, gold: int) -> void:
	var bag := LootBag.new()
	bag.items = things.duplicate(true)
	bag.gold = gold
	bag.dropped_by_local_player = true
	world.add_child(bag)
	bag.global_position = by.global_position
	ok(bag.take(by), "%s takes your pack" % by.display_name)


func _duel(with: Node3D, win: bool) -> void:
	var d := Combat.start_duel(you, with, true)
	Combat.end_duel(d, you if win else with, with if win else you)


func _all_back() -> bool:
	return THINGS.all(func(t: Dictionary) -> bool: return PlayerData.count_of(t.id) == t.count)


func _run() -> void:
	await process_frame
	SaveGame.new_game("metal", "male", "T")
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	you = _person("You", Vector3.ZERO, PLAYER)
	var garrow := _person("Garrow", Vector3(2, 0, 0))
	var mira := _person("Mira", Vector3(-2, 0, 0))
	await process_frame
	ok(Combat.is_local_player(you), "you are you")

	_hero()
	_rob(garrow, THINGS, 77)
	_again()
	ok(PlayerData.gold == 50 and not Combat.grudge_against("Garrow").is_empty(), "robbed, quit, loaded: the grudge is open")
	Combat.start_duel(you, garrow, true)
	_again()
	ok(PlayerData.gold == 50 and not Combat.grudge_against("Garrow").is_empty() and PlayerData.bag.is_empty(), "quit in the middle of the duel: nothing lost, nothing gained")
	var before := str_to_var(var_to_str(SaveGame.extra["player_data"])) as Dictionary
	_duel(garrow, true)
	ok(_all_back() and PlayerData.gold == 127, "won: every thing, count and coin is back")
	_again()
	ok(_all_back() and PlayerData.gold == 127 and Combat.grudge_against("Garrow").is_empty(), "quit right after: still, and it is settled")
	_duel(garrow, true)
	ok(_all_back() and PlayerData.gold == 127, "another win gives nothing more")
	SaveGame.extra["player_data"] = before
	_again()
	ok(PlayerData.gold == 50 and PlayerData.bag.is_empty() and not Combat.grudge_against("Garrow").is_empty(), "an older save has the grudge, not the things")
	_duel(garrow, false)
	_again()
	ok(PlayerData.gold == 50 and PlayerData.bag.is_empty() and Combat.grudge_against("Garrow").is_empty(), "lost: gone, after loading too")

	_hero()
	_rob(garrow, [THINGS[0]], 5)
	_rob(mira, [{"id": "silver_goblet", "count": 1}], 6)
	_rob(garrow, [THINGS[1], THINGS[2]], 7)
	_again()
	_duel(garrow, true)
	ok(_all_back() and PlayerData.gold == 62 and PlayerData.count_of(&"silver_goblet") == 0, "robbed twice by one: one duel for all of it")
	ok(Combat.grudge_against("Mira").gold == 6, "the other's stays open")
	_again()
	_duel(mira, true)
	ok(PlayerData.count_of(&"silver_goblet") == 1 and PlayerData.gold == 68, "and is won on its own")

	_hero()
	_rob(garrow, THINGS, 1)
	while PlayerData.bag.size() < PlayerData.bag_capacity:
		PlayerData.add_item(&"traveler_hands")
	_duel(garrow, true)
	ok(_all_back(), "a full backpack loses nothing")

	# Beaten beyond: from their pack, from the pack of one who had it from them, or handed over on their knees.
	for way in 3:
		_hero()
		garrow.remove_meta(Combat.HOLDS) if garrow.has_meta(Combat.HOLDS) else null
		Combat.pack_of(garrow).items.clear()
		Combat.pack_of(garrow).gold = 0
		_rob(garrow, THINGS, 30)
		if way == 2:
			var brain := garrow.get_node_or_null("NpcCombatBrain") as NpcCombatBrain
			if brain == null:
				brain = NpcCombatBrain.new()
				brain.body = garrow
				brain.combatant = Combat.combatant_of(garrow)
			brain.mode = NpcCombatBrain.Mode.MERCY
			var got := brain.spare(you)
			Combat.give_loot(you, got.items, got.gold)
			Combat.got_back(got.get("yours", []))
		else:
			Combat.on_death(garrow, you)
			var bag: LootBag = get_nodes_in_group("loot_bags").back()
			if way == 1:
				bag.global_position = mira.global_position
				bag.take(mira)
				ok(not Combat.grudge_against("Garrow").is_empty(), "somebody else has it now: the grudge stays")
				Combat.on_death(mira, you)
				bag = get_nodes_in_group("loot_bags").back()
			bag.global_position = you.global_position
			ok(bag.take(you), "you take it")
		_again()
		ok(_all_back() and PlayerData.gold == 80, "%s: all back" % ["out of the robber's pack", "out of another's", "on their knees"][way])
		_duel(garrow, true)
		ok(_all_back() and PlayerData.gold == 80, "and no duel gives it a second time")

	# From before: ids only, and one thing the game no longer has.
	_hero()
	var old := PlayerData.to_dict()
	old["grudges"] = [{"killer": "Garrow", "items": [&"iron_ore", "a_thing_that_was"], "gold": 9, "where": "x", "state": "challenged"},
			{"killer": "Mira", "items": [&"iron_ore"], "gold": 9, "where": "x", "state": "lost"}]
	PlayerData.from_dict(old)
	var people := root.get_node("People")
	people._from_dict({"thefts": [{"thief": "Garrow", "items": [], "gold": 9}, {"thief": "Kestrel Marrow", "items": [{"id": "iron_ore", "count": 1}], "gold": 0}]})
	ok(PlayerData.grudges.size() == 3 and not Combat.grudge_against("Kestrel Marrow").is_empty() and Combat.grudge_against("Mira").is_empty(), "an old save's grudges and thefts, each once")
	_duel(garrow, true)
	ok(PlayerData.count_of(&"iron_ore") == 1 and PlayerData.gold == 59, "the listed things once each, and the gold")
	SaveGame.new_game("shadow", "female", "Other")
	PlayerData.started = false
	PlayerData.ensure_started()
	ok(PlayerData.grudges.is_empty(), "another hero knows nothing of it")
	print("RESULT grudges: %d failed" % fails)
	OS.kill(OS.get_process_id())
