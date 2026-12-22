extends SceneTree
## Lily's craft without the town (a few seconds): recipes earn their parts,
## levels, prices, trades, old saves, and what her days bring in.
##   godot --headless --path . --script res://tests/potion_craft_test.gd

var fails := 0


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var Brewing: Script = load("res://scripts/alchemy/brewing.gd")
	var Items: Script = load("res://scripts/alchemy/alchemy_items.gd")
	var Explorers: Script = load("res://scripts/alchemy/explorers.gd")
	# an old save keeps its rank and its friends
	SaveGame.extra["alchemy"] = {"store": {"sage": 2}, "served": 12, "known": {"Pell": {"visits": 3, "potion": "venomward", "quality": 1}}, "picked": {}}
	ok(Brewing.level() == 6 and Brewing.memory("Wim Harrow").get("visits", 0) == 3, "an old save comes in at level %d" % Brewing.level())
	SaveGame.extra.erase("alchemy")
	var data: Dictionary = Brewing.data()

	for id: String in Items.RECIPES:
		var r: Dictionary = Items.RECIPES[id]
		var cost := 0
		for k: String in r.need:
			if PlayerData.item(StringName(k)).description == "Unknown item.":
				ok(false, "%s needs %s, which does not exist" % [id, k])
			if not Brewing.is_herb(k):
				cost += Brewing.part_price(k) * int(r.need[k])
		ok(r.price > cost * 1.5, "%s earns more than its parts cost (%d for %d)" % [id, r.price, cost])
		for q in 4:
			var b: StringName = Items.bottle_id(id, q)
			if Items.recipe_of(b) != id or Items.quality_of(b) != q or int(PlayerData.item(b).value) >= int(r.price):
				ok(false, "%s knows what it is" % b)
	for p: Dictionary in Explorers.PEOPLE:
		var first: Array = p.needs.keys().filter(func(id: String) -> bool: return int(Items.RECIPES[id].level) == 1)
		ok(not first.is_empty() and p.story.size() == 5 and PlayerData.item(StringName(p.gift)).kind == "weapon", "%s has something to ask for on day one" % p.name)
		for id: String in p.needs:
			if not Items.RECIPES.has(id):
				ok(false, "%s wants %s" % [p.name, id])

	# a player who brews fairly well, day by day
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	PlayerData.gold = 0
	var days := []
	var goods := []
	var spent := 0
	for day in 30:
		var gold := 0
		var traded := false
		for n in Brewing.day_limit():
			var who: Dictionary = Explorers.PEOPLE[rng.randi() % 10]
			var can: Array = Brewing.known().filter(func(id: String) -> bool: return who.needs.has(id))
			var id: String = can[-1 if rng.randf() < 0.5 else rng.randi() % can.size()]
			var skill := clampf(0.68 + 0.02 * Brewing.level() + 0.02 * Brewing.stars(id) + rng.randf_range(-0.14, 0.14), 0.0, 1.0)
			for k: String in Items.RECIPES[id].need:
				if not Brewing.is_herb(k):
					spent += Brewing.part_price(k) * int(Items.RECIPES[id].need[k])
			var made: Dictionary = Brewing.finish(id, skill)
			var paid: Dictionary = Brewing.deliver(made.id, who.name, Brewing.price_for(id))
			var thing: String = Brewing.offer(who, paid.pay, paid.quality, rng)
			if thing != "" and not traded:
				traded = true
				goods.append("%s(%d for %d)" % [thing, PlayerData.item(StringName(thing)).value, paid.pay])
			else:
				gold += paid.pay
		days.append([Brewing.level(), gold])
	print("level and gold, day by day: ", days)
	print("traded: ", goods)
	print("parts bought would have cost ", spent)
	ok(days[0][1] > 150 and days[0][1] < 420, "a first day brings in %d gold" % days[0][1])
	ok(days[4][0] >= 4 and days[4][0] <= 7, "five days in she is level %d" % days[4][0])
	ok(days[8][0] <= 9 and days[29][0] == 12, "a month in she is level %d" % days[29][0])
	ok(goods.size() >= 8, "%d paid in weapons and goods" % goods.size())
	var voice: PeopleVoice = root.get_node("People").voice
	var silent := []
	for l: Array in Explorers.all_lines():
		var who: String = "Lily" if l[0] == "lily" else String(Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return p.voice == l[0])[0].name)
		if voice.bank_clips(who, l[1]).size() != 1:
			silent.append(l)
	ok(silent.is_empty(), "every word said in the shop is recorded, in one take (missing %d: %s)" % [silent.size(), silent.slice(0, 3)])
	print("RESULT potion_craft: %d failed" % fails)
	OS.kill(OS.get_process_id())
