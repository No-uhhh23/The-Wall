extends RefCounted
## The apothecary's books: stores of herbs and monster parts, bottles on the
## shelf, how good Lily has become, what each customer remembers and what they
## would pay. Kept in SaveGame.extra["alchemy"].

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Explorers := preload("res://scripts/alchemy/explorers.gd")
const PART_MARKUP := 1.5      # what the hunters ask for a part, over its value
const RENAMED := {"Pell": "Wim Harrow", "Old Tam": "Old Garrick"}   # shared names with townsfolk
const GIFT_BOND := 7          # goodwill before a customer gives their gift


static func data() -> Dictionary:
	if not SaveGame.extra.get("alchemy") is Dictionary:
		SaveGame.extra["alchemy"] = {
			"store": {"lavender": 4, "moonbell": 2, "rosebell": 2, "sage": 1, "glowmoss": 2, "bog_jelly": 1, "ember_shard": 1},
			"served": 0, "known": {}, "picked": {}}
	var d: Dictionary = SaveGame.extra["alchemy"]
	if not d.has("craft"):
		_bring_up_to_date(d)
	return d


## Books kept before Lily's craft had levels: her rank stays what it was.
static func _bring_up_to_date(d: Dictionary) -> void:
	var s := int(d.get("served", 0))
	d["craft"] = s * 40 if s < 4 else (160 + (s - 4) * 68 if s < 12 else (710 + (s - 12) * 83 if s < 25 else 1800 + (s - 25) * 40))
	d["brews"] = {}
	d["shelf"] = {}
	d["tools"] = []
	d["day"] = {"n": -1, "came": 0, "seen": []}
	for old: String in RENAMED:
		if d.known.has(old):
			d.known[RENAMED[old]] = d.known[old]
			d.known.erase(old)


# ------------------------------------------------------------------- the stores

static func stored(id: String) -> int:
	return int(data().store.get(id, 0))


static func stock(id: String, n: int) -> void:
	data().store[id] = maxi(0, stored(id) + n)


static func is_herb(id: String) -> bool:
	return Items.HERBS.has(id)


## Every monster part any recipe uses, whether or not it is known yet.
static func parts() -> Array:
	var out := []
	for r: Dictionary in Items.RECIPES.values():
		for k: String in r.need:
			if not is_herb(k) and not out.has(k):
				out.append(k)
	return out


static func can_brew(id: String, batch := 1) -> bool:
	var need: Dictionary = Items.RECIPES[id].need
	for k: String in need:
		if stored(k) < int(need[k]) * batch:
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


static func use_up(id: String, batch := 1) -> void:
	var need: Dictionary = Items.RECIPES[id].need
	for k: String in need:
		stock(k, -int(need[k]) * batch)


# ------------------------------------------------------------------ Lily's craft

static func level() -> int:
	var xp := int(data().craft)
	var l := 1
	for i in Items.CRAFT_XP.size():
		if xp >= int(Items.CRAFT_XP[i]):
			l = i + 1
	return l


## How far into this level: 0..1 (1 at the top level).
static func level_part() -> float:
	var l := level()
	if l >= Items.CRAFT_XP.size():
		return 1.0
	var a := float(Items.CRAFT_XP[l - 1])
	return clampf((float(data().craft) - a) / (float(Items.CRAFT_XP[l]) - a), 0.0, 1.0)


static func title(l := 0) -> String:
	if l <= 0:
		l = level()
	var out := ""
	for k: int in Items.TITLES:
		if l >= k:
			out = Items.TITLES[k]
	return out


static func known(l := 0) -> Array:
	if l <= 0:
		l = level()
	return Items.RECIPES.keys().filter(func(k: String) -> bool: return int(Items.RECIPES[k].level) <= l)


static func brews(id: String) -> int:
	return int(data().brews.get(id, 0))


## How well she knows a recipe by heart, 0..5.
static func stars(id: String) -> int:
	return Items.STARS_AT.filter(func(n: int) -> bool: return brews(id) >= n).size()


static func has_tool(id: String) -> bool:
	return data().tools.has(id)


## Buys something for the bench. "" or why not.
static func buy_tool(id: String) -> String:
	var t: Dictionary = Items.TOOLS[id]
	if has_tool(id):
		return "You have that already."
	if level() < int(t.level):
		return "The maker only sells that to a level %d apothecary." % int(t.level)
	if not PlayerData.spend_gold(int(t.price)):
		return "That is %d gold, and you have %d." % [int(t.price), PlayerData.gold]
	data().tools.append(id)
	return ""


## The most bottles one brew can fill.
static func batch_max() -> int:
	return 3 if has_tool("third_flask") else (2 if has_tool("second_flask") else 1)


## How much wider the gold is for these hands: 1 for a beginner, about 1.6 for
## a master who knows the recipe by heart.
static func steadiness(id: String) -> float:
	return 1.0 + 0.025 * (level() - 1) + 0.06 * stars(id)


## What a fine bottle of this is worth from her, now.
static func price_for(id: String) -> int:
	var up := 1.0 + Items.PER_LEVEL * (level() - 1) + Items.PER_STAR * stars(id)
	return roundi(float(Items.RECIPES[id].price) * up * (1.1 if has_tool("moon_glass") else 1.0))


static func grade(id: String, score: float) -> int:
	if score >= Items.MASTERWORK and stars(id) >= Items.MASTER_STARS:
		return 3
	return 2 if score >= Items.FLAWLESS else (1 if score >= Items.FINE else 0)


static func _learn(xp: int) -> Dictionary:
	var before := level()
	data().craft = int(data().craft) + xp
	var now := level()
	var out := {"xp": xp, "level": now, "level_up": now > before, "news": []}
	if now > before:
		for id: String in Items.RECIPES:
			var l := int(Items.RECIPES[id].level)
			if l > before and l <= now:
				out.news.append("New recipe: %s" % Items.RECIPES[id].name)
		for l: int in Items.LEVEL_NEWS:
			if l > before and l <= now:
				out.news.append(Items.LEVEL_NEWS[l])
		if title(now) != title(before):
			out.news.push_front("They call you %s now." % title(now))
	return out


## A finished brew: `batch` bottles go on the shelf. Returns {quality, id, xp,
## level, level_up, news, star_up, stars}.
static func finish(id: String, score: float, batch := 1) -> Dictionary:
	var q := grade(id, score)
	var s0 := stars(id)
	data().brews[id] = brews(id) + 1
	var bottle: StringName = Items.bottle_id(id, q)
	shelve(bottle, batch)
	var out := _learn(8 + int(Items.RECIPES[id].level) * 2 + [0, 4, 9, 15][q])
	out.merge({"quality": q, "id": bottle, "stars": stars(id), "star_up": stars(id) > s0})
	return out


# ------------------------------------------------------------- bottles on hand

static func shelve(bottle: StringName, n := 1) -> void:
	var k := String(bottle)
	data().shelf[k] = int(data().shelf.get(k, 0)) + n


static func shelf_count(bottle: StringName) -> int:
	return int(data().shelf.get(String(bottle), 0))


static func take_off_shelf(bottle: StringName, n := 1) -> bool:
	var k := String(bottle)
	var have := shelf_count(bottle)
	if have < n:
		return false
	if have == n:
		data().shelf.erase(k)
	else:
		data().shelf[k] = have - n
	return true


## Every bottle of a recipe she could hand over, best first: shelf, then bag.
static func bottles_of(id: String) -> Array:
	var out := []
	for q in [3, 2, 1, 0]:
		var b: StringName = Items.bottle_id(id, q)
		if shelf_count(b) > 0 or PlayerData.count_of(b) > 0:
			out.append(b)
	return out


static func has_bottle(id: String) -> bool:
	return not bottles_of(id).is_empty()


## The shelf as a flat list of bottle ids, dearest first (for the display).
static func on_shelf() -> Array:
	var ids: Array = data().shelf.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return int(PlayerData.item(StringName(a)).value) > int(PlayerData.item(StringName(b)).value))
	var out := []
	for k: String in ids:
		for i in int(data().shelf[k]):
			out.append(StringName(k))
	return out


# ----------------------------------------------------------------- the customers

static func memory(who: String) -> Dictionary:
	return data().known.get(who, {})


static func remember(who: String, what: Dictionary) -> void:
	var m := memory(who).duplicate()
	m.merge(what, true)
	data().known[who] = m


## Which scene of their story comes next, or -1 when it is told or they are
## cross about the last bottle.
static func next_scene(who: Dictionary) -> int:
	var m := memory(who.name)
	var n := int(m.get("chapter", 0))
	if n >= (who.get("story", []) as Array).size() or int(m.get("quality", 1)) == 0:
		return -1
	return n


static func scene_told(who: String) -> void:
	remember(who, {"chapter": int(memory(who).get("chapter", 0)) + 1})


## People let in today, and who. A new day starts a new page.
static func today() -> Dictionary:
	var d: Dictionary = data().day
	if int(d.n) != WorldTime.day():
		data().day = {"n": WorldTime.day(), "came": 0, "seen": []}
	return data().day


## The hours at which people will still come in today, soonest first. Drawn when
## the day is first asked about: a quiet, a steady or a busy day, with a rush or
## two at any hour, and the rest dropped into the longest gaps.
static func plan(h: float, opens: float, closes: float) -> Array:
	var d := today()
	if not d.has("plan"):
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		d["plan"] = draw_day(rng, level(), clampf(h, opens, closes), closes)
	return d.plan


static func draw_day(rng: RandomNumberGenerator, lvl: int, from: float, closes: float) -> Array:
	var kind: Dictionary = Items.DAYS[rng.rand_weighted(PackedFloat32Array(Items.DAYS.map(func(k: Dictionary) -> float: return k.odds)))]
	var last := closes - 1.0
	var n := mini(rng.randi_range(kind.people[0], kind.people[1]) + int(lvl >= 7), ceili(maxf(last - from, 0.0) * 2.0))
	var out := []
	for r in rng.randi_range(kind.rushes[0], kind.rushes[1]):
		var at := rng.randf_range(from + 0.2, maxf(last - 0.6, from + 0.2))
		for i in mini(rng.randi_range(kind.rush[0], kind.rush[1]), n - out.size()):
			out.append(at)
			at += rng.randf_range(0.05, 0.22)      # 6 to 26 real seconds
	out.sort()
	while out.size() < n:
		var ends := [from] + out + [last]
		var widest := 0
		for i in ends.size() - 1:
			if ends[i + 1] - ends[i] > ends[widest + 1] - ends[widest]:
				widest = i
		out.append(lerpf(ends[widest], ends[widest + 1], rng.randf_range(0.35, 0.65)))
		out.sort()
	return out


## Whoever should have come before `before` tries again at some later hour.
static func put_off(h: float, before: float, closes: float) -> void:
	var p: Array = today().plan
	var late := p.filter(func(t: float) -> bool: return t < before).size()
	for i in late:
		p.pop_front()
	var last := closes - 1.0
	for i in mini(late, ceili(maxf(last - h, 0.0) * 2.0) - p.size()):
		p.append(randf_range(h + 0.05, last))
	p.sort()


static func day_done() -> bool:
	return today().has("plan") and (today().plan as Array).is_empty()


# -------------------------------------------------------------- who wants what

## Draws what the next person wants. Mending is asked for more than anything
## else; the rest take turns, newer recipes and what she could make now a bit
## ahead, and whatever was asked for lately stands back.
static func likely(ids: Array, rng: RandomNumberGenerator = null) -> String:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var lately: Array = data().get("lately", [])
	var others := ids.filter(func(id: String) -> bool: return id != "mending_draught")
	if others.is_empty():
		return "mending_draught"
	if ids.has("mending_draught") and rng.randf() < (Items.MENDING_AGAIN if not lately.is_empty() and lately[-1] == "mending_draught" else Items.MENDING):
		return "mending_draught"
	var odds := PackedFloat32Array()
	for id: String in others:
		var w := 1.0
		if int(Items.RECIPES[id].level) >= level() - 2:
			w *= 1.6
		if can_brew(id) or has_bottle(id):
			w *= 1.4
		var back := lately.size() - lately.rfind(id) if lately.has(id) else 99
		w *= 0.02 if back == 1 else 0.12 if back <= 3 else (0.4 if back <= 6 else 1.0)
		odds.append(w)
	return others[rng.rand_weighted(odds)]


static func came_for(who: String, recipe: String) -> void:
	var lately: Array = data().get_or_add("lately", [])
	lately.append(recipe)
	if lately.size() > 6:
		lately.pop_front()
	(data().get_or_add("came_on", {}) as Dictionary)[who] = WorldTime.day()


## Days since they last came in, 6 at most.
static func days_away(who: String) -> int:
	return clampi(WorldTime.day() - int((data().get("came_on", {}) as Dictionary).get(who, -9)), 0, 6)


## Goes round 0..n-1, one step each time it is asked about the same thing.
static func turn_of(what: String, n: int) -> int:
	var turns: Dictionary = data().get_or_add("turns", {})
	var i := int(turns.get(what, 0))
	turns[what] = i + 1
	return i % n


## Hands a bottle over. Returns {pay, quality, first_star...} without paying:
## settle() does that, in coin or in goods.
static func deliver(bottle: StringName, who: String, price: int) -> Dictionary:
	if not (take_off_shelf(bottle) or PlayerData.remove_item(bottle, 1)):
		return {}
	var id: String = Items.recipe_of(bottle)
	var q: int = Items.quality_of(bottle)
	data().served = int(data().served) + 1
	var m := memory(who)
	remember(who, {"potion": id, "quality": q, "visits": int(m.get("visits", 0)) + 1, "bond": int(m.get("bond", 0)) + q})
	PlayerData.add_xp(8 + int(price / 6.0))
	var out := _learn(6 + q * 4 + int(Items.RECIPES[id].level))
	out.merge({"pay": roundi(price * float(Items.QUALITY_PAY[q])), "quality": q})
	return out


## The gift this customer has been meaning to bring, once their story is told.
static func gift_due(who: Dictionary) -> String:
	var m := memory(who.name)
	if who.get("gift", "") == "" or m.get("gifted", false) or int(m.get("bond", 0)) < GIFT_BOND:
		return ""
	return who.gift if int(m.get("chapter", 0)) >= (who.get("story", []) as Array).size() else ""


## Something of theirs worth about what they owe, or a little more, for a
## customer who would rather pay in goods. "" when nothing fits.
static func offer(who: Dictionary, pay: int, q: int, rng: RandomNumberGenerator = null) -> String:
	if level() < 4 or q < 2 or not who.has("trade"):
		return ""
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	if rng.randf() > (0.65 if q == 3 else 0.4):
		return ""
	var lo := pay * 0.85
	var hi := pay * (2.6 if level() >= 9 else 2.0)
	var picks := []
	var best := []
	for id: String in ItemCatalog.ids_by_kind("weapon"):
		var it := ItemCatalog.get_item(StringName(id))
		if it.get("smith_only", false) or not (who.trade.get("weapon_types", []) as Array).has(it.weapon_type):
			continue
		if it.value >= lo and it.value <= hi and int(it.tier) <= 4:
			picks.append(id)
	for id: String in who.trade.get("ids", []):
		var v := int(PlayerData.item(StringName(id)).value)
		if v >= lo * 0.8 and v <= hi:
			best.append(id)
	if picks.is_empty() or (not best.is_empty() and rng.randf() < 0.25):
		picks = best
	return picks[rng.randi() % picks.size()] if not picks.is_empty() else ""


static func save() -> void:
	var journey := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Journey")
	if journey:
		journey.add_gold(0)   # shows the purse on screen and writes the save
	else:
		PlayerData.save()
