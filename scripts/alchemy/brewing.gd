extends RefCounted
## The apothecary's books: stores of herbs and monster parts, customers
## served, what each explorer remembers. Kept in SaveGame.extra["alchemy"].

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const PART_MARKUP := 1.5      # what the hunters ask for a part, over its value


static func data() -> Dictionary:
	if not SaveGame.extra.get("alchemy") is Dictionary:
		SaveGame.extra["alchemy"] = {
			"store": {"lavender": 4, "moonbell": 2, "rosebell": 2, "sage": 1, "glowmoss": 2, "bog_jelly": 1, "ember_shard": 1},
			"served": 0, "known": {}, "picked": {}, "quality": {}}
	return SaveGame.extra["alchemy"]


static func stored(id: String) -> int:
	return int(data().store.get(id, 0))


static func stock(id: String, n: int) -> void:
	data().store[id] = maxi(0, stored(id) + n)


static func is_herb(id: String) -> bool:
	return Items.HERBS.has(id)


static func rank() -> int:
	var r := 0
	for i in Items.RANKS.size():
		if int(data().served) >= int(Items.RANKS[i][1]):
			r = i
	return r


static func known() -> Array:
	return Items.RECIPES.keys().filter(func(k: String) -> bool: return int(Items.RECIPES[k].rank) <= rank())


## Every monster part any recipe uses, whether or not it is known yet.
static func parts() -> Array:
	var out := []
	for r: Dictionary in Items.RECIPES.values():
		for k: String in r.need:
			if not is_herb(k) and not out.has(k):
				out.append(k)
	return out


static func can_brew(id: String) -> bool:
	var need: Dictionary = Items.RECIPES[id].need
	for k: String in need:
		if stored(k) < int(need[k]):
			return false
	return true


static func part_price(id: String) -> int:
	return ceili(int(PlayerData.item(StringName(id)).value) * PART_MARKUP)


## Buys one part from the hunters. "" or why not.
static func buy_part(id: String) -> String:
	var p := part_price(id)
	if not PlayerData.spend_gold(p):
		return "That is %d gold, and you have %d." % [p, PlayerData.gold]
	stock(id, 1)
	return ""


static func carried_parts() -> int:
	var n := 0
	for p: String in parts():
		n += PlayerData.count_of(StringName(p))
	return n


## Moves every usable monster part from the bag to the stores.
static func unpack() -> int:
	var n := 0
	for p: String in parts():
		var c := PlayerData.count_of(StringName(p))
		if c > 0 and PlayerData.remove_item(StringName(p), c):
			stock(p, c)
			n += c
	return n


static func use_up(id: String) -> void:
	var need: Dictionary = Items.RECIPES[id].need
	for k: String in need:
		stock(k, -int(need[k]))


static func grade(score: float) -> int:
	return 2 if score >= Items.FLAWLESS else (1 if score >= Items.FINE else 0)


## A finished bottle goes in the bag; the book notes how the last batch came out.
static func finish(id: String, score: float) -> int:
	var q := grade(score)
	data().quality[id] = q
	PlayerData.add_item(StringName(id))
	return q


static func quality(id: String) -> int:
	return int(data().quality.get(id, 1))


static func memory(who: String) -> Dictionary:
	return data().known.get(who, {})


## Hands a bottle over and takes the gold. Returns {pay, rank_up}.
static func deliver(id: String, who: String, price: int) -> Dictionary:
	if not PlayerData.remove_item(StringName(id), 1):
		return {}
	var q := quality(id)
	var pay := roundi(price * float(Items.QUALITY_PAY[q]))
	var before := rank()
	data().served = int(data().served) + 1
	data().known[who] = {"potion": id, "quality": q, "visits": int(memory(who).get("visits", 0)) + 1}
	PlayerData.add_gold(pay)
	PlayerData.add_xp(8 + int(price / 6.0))
	save()
	return {"pay": pay, "quality": q, "rank_up": rank() > before}


static func save() -> void:
	var journey := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Journey")
	if journey:
		journey.add_gold(0)   # shows the purse on screen and writes the save
	else:
		PlayerData.save()
