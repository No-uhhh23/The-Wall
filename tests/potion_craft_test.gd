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
		var townsfolk: bool = p.has("garb")
		ok(not first.is_empty() and p.story.size() == (3 if townsfolk else 5) and (PlayerData.item(StringName(p.gift)).kind == "weapon") != townsfolk
			and PlayerData.item(StringName(p.gift)).description != "Unknown item.", "%s has something to ask for on day one" % p.name)
		for id: String in p.needs:
			if not Items.RECIPES.has(id):
				ok(false, "%s wants %s" % [p.name, id])

	_days(Brewing, Items, Explorers)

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
		for n in Brewing.draw_day(rng, Brewing.level(), 7.0, 21.0).size():
			var id: String = Brewing.likely(Brewing.known(), rng)
			var able: Array = Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return p.needs.has(id))
			var who: Dictionary = able[rng.randi() % able.size()]
			Brewing.came_for(who.name, id)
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


## Mending leads, but never crowds out the rest; and no two days run alike.
func _days(Brewing: Script, Items: Script, Explorers: Script) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for xp: int in [0, 710, 3700]:
		Brewing.data().craft = xp
		var count := {}
		var twice := 0
		var last := ""
		for i in 1000:
			var id: String = Brewing.likely(Brewing.known(), rng)
			Brewing.came_for("Nobody", id)
			count[id] = int(count.get(id, 0)) + 1
			twice += int(id == last)
			last = id
		var most: int = count.values().filter(func(n: int) -> bool: return n != count.mending_draught).max()
		ok(count.size() == Brewing.known().size() and count.mending_draught > most and count.mending_draught < 330 and twice < 90,
			"level %d: of 1000 orders %d mend, the next most asked is %d, all %d recipes come up, %d twice running" % [Brewing.level(), count.mending_draught, most, count.size(), twice])
	Brewing.data().craft = 0
	Brewing.data().erase("lately")
	Brewing.data().erase("came_on")
	for id: String in Items.RECIPES:
		ok(Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return p.needs.has(id)).size() >= 2, "somebody wants %s" % id)
	var sizes := {}
	var rushes := 0
	var longest := 0.0
	for i in 300:
		var d: Array = Brewing.draw_day(rng, 1, 7.0, 21.0)
		sizes[d.size()] = int(sizes.get(d.size(), 0)) + 1
		for k in range(1, d.size()):
			longest = maxf(longest, d[k] - d[k - 1])
			rushes += int(d[k] - d[k - 1] < 0.23)
		if d[0] < 7.0 or d[-1] > 20.8:
			ok(false, "a day kept to its hours: %s" % [d])
	ok(sizes.size() >= 5 and rushes > 300 and longest > 2.0 and longest < 7.0, "300 days: sizes %s, %d on each other's heels, the longest lull %.1f h" % [sizes, rushes, longest])
	ok(Brewing.draw_day(rng, 1, 19.5, 21.0).size() <= 1, "an evening is not a whole day")
