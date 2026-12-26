class_name ShopCatalog
extends RefCounted
## Every merchant in the outpost: who they are, where they stand, what they
## sell and what they buy. Data only; ShopMenu is the trade screen and
## OutpostMerchants puts the people in the world.
##
## Places are found by name in the town: building shops stand at the town's
## "<Building>_Shopkeeper" (or _Barkeep) marker, stall keepers behind the
## counter of the stall whose sign says `stall`. A shop whose place is missing
## from the town is simply skipped.
##
## Shop keys:
##   id, keeper (name), title (shown under the name), greeting,
##   building (marker prefix) or stall (sign text),
##   sex, class, features (face, hair, height; see VrmBody), wear (armour ids):
##     how the keeper looks. Left out, they follow from the name and id.
##   woken: what they say when rung for at night, instead of OutpostMerchants.WOKEN.
##     After changing keepers or these lines, run tools/voices (dump, then render).
##   sells: Array of filters ({kind, slot, weapon_types, tier_max, ids, ...}),
##   stock_size: how many different wares at once (restocked every night),
##   buys: Array of item kinds this merchant buys ("all" = anything),
##   buy_rate: share of an item's value paid when the player sells (0..1).
##   ranked: true = also sells the better weapons of its trade (its
##     weapon_types, tier 3 and up), opened by RANKS.
##   ore_rate: buys ore, at this share of its value (over 1 on purpose).
##   forge: true = upgrades weapons (scripts/items/weapon_upgrade.gd).
##   outfits: "arms" sews harnesses (weapon slots), "pack" sews backpacks
##     (scripts/items/outfitting.gd).
##
## Prices: the player pays the item's value. Selling gets value * buy_rate,
## but worn first-tier commons fetch only SCRAP_PRICE (nobody pays for a
## climber's starter steel). The Loot Exchange, the Relic Vault and the map
## sellers pay full value for their own trade.

const SCRAP_PRICE := 1
const MAX_SHOP_TIER := 3
## Arrows: how many a shop has each day, and how many Shift buys at once.
const ARROWS_A_DAY := 500
const ARROW_BUNDLE := 20

## The smiths' better racks open as you earn. `earned` counts every coin ever
## earned (PlayerData.gold_earned), so spending never closes one again.
## By tools/economy_sim.py: about 1, 3, 9 and 17 hours of play.
const RANKS := [
	{"name": "Open rack", "earned": 0},
	{"name": "Known customer", "earned": 400},       # tier 3, one hand
	{"name": "Trusted hand", "earned": 1500},        # tier 3, two hands
	{"name": "Patron of the forge", "earned": 7500}, # tier 4
	{"name": "Master's table", "earned": 20000},     # tier 5, made here only
]
## Ore that lives outside LootCatalog's "ore" category.
const MORE_ORE := [&"cinder_ore", &"obsidian_chunk", &"slag_core"]

const BLADES := ["shortsword", "longsword", "saber", "falchion", "rapier", "dagger", "axe", "greatsword", "greatblade", "greataxe"]
const HAMMERS := ["hammer", "mace", "maul"]
const RANGED := ["bow", "crossbow"]
const POLEARMS := ["spear", "halberd"]
const CASTING := ["staff", "wand"]
const ARMOUR := ["head", "chest", "hands", "legs", "feet"]

const SHOPS := [
	# --- buildings --------------------------------------------------------
	{"id": "emberforge", "keeper": "Holt", "title": "Emberforge  ·  blades, hammers & upgrades", "building": "Emberforge",
		"greeting": "Steel's honest. Mind the heat.",
		"sells": [{"kind": "weapon", "weapon_types": BLADES + HAMMERS, "tier_max": 2}], "stock_size": 9, "ranked": true,
		"buys": ["weapon"], "buy_rate": 0.4, "ore_rate": 1.35, "forge": true},
	{"id": "armory", "keeper": "Brannoc", "title": "Wallstone Armory  ·  plate, mail & shields", "building": "WallstoneArmory",
		"greeting": "The Wall doesn't care how brave you are. Wear something.",
		"sells": [{"kind": "armor", "slots": ARMOUR, "tier_max": 3}, {"weapon_types": ["shield"], "tier_max": 3}], "stock_size": 10,
		"buys": ["armor"], "buy_rate": 0.4},
	{"id": "fletcher", "keeper": "Wenna Grey", "title": "Grey Goose  ·  bows & crossbows", "building": "Fletcher",
		"greeting": "Kill it before it reaches you. That's the whole trick.",
		"sells": [{"kind": "weapon", "weapon_types": RANGED + POLEARMS, "tier_max": 2}, {"ids": [PlayerData.ARROW]}], "stock_size": 8, "ranked": true,
		"buys": ["weapon"], "buy_rate": 0.4},
	{"id": "runesmith", "keeper": "Vell", "title": "Vell the Runesmith  ·  relics bound to steel", "building": "Runesmith",
		"greeting": "Every staff remembers the tree. Choose one that remembers kindly.",
		"sells": [{"kind": "weapon", "weapon_types": CASTING, "tier_max": 2}, {"ids": [&"band_of_accord"]}], "stock_size": 7, "ranked": true,
		"buys": ["weapon", "relic"], "buy_rate": 0.45},
	{"id": "apothecary", "keeper": "Lily", "title": "Moss & Wildflower  ·  apothecary", "building": "Apothecary",
		"class": "apothecary", "sex": "female",
		"greeting": "Drink it slowly. Or quickly, if something is chewing on you.",
		"sells": [{"ids": [&"minor_tonic", &"greater_tonic", &"hearthbread"]}], "stock_size": 3,
		"buys": ["consumable", "loot"], "buy_rate": 0.5},
	{"id": "bakery", "keeper": "Pell", "title": "Crust & Crumb  ·  bakery", "building": "Bakery",
		"greeting": "Fresh this morning. Well. This morning somewhere.",
		"sells": [{"ids": [&"hearthbread", &"trail_rations"]}], "stock_size": 2,
		"buys": ["consumable"], "buy_rate": 0.5},
	{"id": "scribe", "keeper": "Oswin", "title": "Inkwell & Quill  ·  books, maps, letters", "building": "Scribe",
		"greeting": "A map is a promise someone made. Most of them were lying.",
		"sells": [{"ids": TreasureMaps.SOLD}], "stock_size": 2,
		"buys": ["map"], "buy_rate": 1.0},
	{"id": "cartographer", "keeper": "Ilse Vane", "title": "The Cartographer  ·  map data bought & sold", "building": "CartographerTower",
		"greeting": "Where did you cross? Tell me everything. I pay for everything.",
		"sells": [{"ids": TreasureMaps.SOLD}], "stock_size": 2,
		"buys": ["map"], "buy_rate": 1.0},
	{"id": "relic_vault", "keeper": "Custodian Aurel", "title": "The Relic Vault", "building": "RelicVault",
		"greeting": "Relics are bought at their worth. Nothing more. Nothing less.",
		"sells": [], "stock_size": 0,
		"buys": ["relic"], "buy_rate": 1.0},
	{"id": "tavern", "keeper": "Dunstan", "title": "The Ledge  ·  tavern", "building": "LedgeTavern", "marker": "Barkeep",
		"greeting": "Sit. Eat. Lie about what you saw over there.",
		"sells": [{"ids": [&"hearthbread", &"trail_rations"]}], "stock_size": 2,
		"buys": ["consumable"], "buy_rate": 0.5},
	# --- Lantern Way stalls -------------------------------------------------
	{"id": "stall_plate", "keeper": "Hollis", "title": "Hollis Plate & Mail", "stall": "Hollis Plate & Mail",
		"greeting": "Second-hand, first-rate. Mostly.",
		"sells": [{"kind": "armor", "slots": ARMOUR, "tier_max": 2}], "stock_size": 6,
		"buys": ["armor"], "buy_rate": 0.35},
	{"id": "stall_blades", "keeper": "Saffi", "title": "Keen Edge Blades", "stall": "Keen Edge Blades",
		"greeting": "Sharp enough to shave the Wall.",
		"sells": [{"kind": "weapon", "weapon_types": BLADES, "tier_max": 2}], "stock_size": 6,
		"buys": ["weapon"], "buy_rate": 0.35},
	{"id": "stall_loot", "keeper": "Old Mags", "title": "Loot Barrow", "stall": "Loot Barrow",
		"greeting": "Bring me anything. I'll give you something for it.",
		"sells": [], "stock_size": 0,
		"buys": ["loot", "map", "relic"], "buy_rate": 0.8},
	{"id": "stall_relics", "keeper": "Tamsin", "title": "Relics & Curios", "stall": "Relics & Curios",
		"greeting": "Careful. That one bites.",
		"sells": [{"slots": ["ring", "amulet"], "tier_max": 3}], "stock_size": 3,
		"buys": ["relic"], "buy_rate": 0.7},
	{"id": "stall_maps", "keeper": "Corwin", "title": "Map Data", "stall": "Map Data",
		"greeting": "Every shaft opens somewhere. I know a few of the somewheres.",
		"sells": [{"ids": TreasureMaps.SOLD}], "stock_size": 2,
		"buys": ["map"], "buy_rate": 0.9},
	{"id": "stall_brews", "keeper": "Linnet", "title": "Brews & Tonics", "stall": "Brews & Tonics",
		"greeting": "Two for the road, one for the way back.",
		"sells": [{"ids": [&"minor_tonic", &"greater_tonic"]}], "stock_size": 2,
		"buys": ["consumable"], "buy_rate": 0.5},
	{"id": "stall_furs", "keeper": "Bram", "title": "Furs & Hides", "stall": "Furs & Hides",
		"greeting": "Pelts, hides, whatever you skinned. I'm not asking.",
		"sells": [], "stock_size": 0, "outfits": "pack",
		"buys": ["loot"], "buy_rate": 0.9},
	{"id": "stall_bolts", "keeper": "Fen", "title": "Bolts & Strings", "stall": "Bolts & Strings",
		"greeting": "Strings, stocks and the odd bow nobody came back for.",
		"sells": [{"kind": "weapon", "weapon_types": RANGED, "tier_max": 2}, {"ids": [PlayerData.ARROW]}], "stock_size": 5,
		"buys": ["weapon"], "buy_rate": 0.35},
	{"id": "stall_charms", "keeper": "Wisp", "title": "Charms & Wards", "stall": "Charms & Wards",
		"greeting": "Nothing here is guaranteed. That's what makes it magic.",
		"sells": [{"slots": ["ring", "amulet"], "tier_max": 3}, {"weapon_types": ["wand"], "tier_max": 2}], "stock_size": 4,
		"buys": ["relic"], "buy_rate": 0.6},
	{"id": "stall_rations", "keeper": "Huw", "title": "Trail Rations", "stall": "Trail Rations",
		"greeting": "You can't fight on an empty belly. Well. Not for long.",
		"sells": [{"ids": [&"hearthbread", &"trail_rations"]}], "stock_size": 2,
		"buys": ["consumable"], "buy_rate": 0.5},
	{"id": "stall_rope", "keeper": "Gideon", "title": "Rope & Climbing Gear", "stall": "Rope & Climbing Gear",
		"greeting": "Boots, gloves, rope. The three things that bring you home.",
		"sells": [{"kind": "armor", "slots": ["hands", "feet"], "tier_max": 2}, {"ids": [&"trail_rations"]}], "stock_size": 5,
		"buys": ["armor"], "buy_rate": 0.35, "outfits": "arms"},
	{"id": "stall_cloth", "keeper": "Mirelle", "title": "Cloth & Dyes", "stall": "Cloth & Dyes", "sex": "female", "class": "life",
		"features": {"hair_style": 2, "hair_color": Color(0.62, 0.22, 0.1), "eye_color": Color(0.45, 0.8, 0.5), "skin": 2, "height": 0.97},
		"wear": ["traveler_chest", "traveler_legs", "traveler_feet"],
		"greeting": "Don't mind the hands. The left one's madder, the right one's woad, and neither ever comes off.",
		"woken": ["Mind the vats. I dyed a man blue once, coming in without a lamp.", "I wasn't asleep. I was thinking about red."],
		"sells": [{"ids": [&"traveler_head", &"traveler_chest", &"traveler_hands", &"traveler_legs", &"pilgrim_head", &"pilgrim_chest",
			&"pilgrim_hands", &"pilgrim_legs", &"listener_chest"]}], "stock_size": 5,
		"buys": ["armor"], "buy_rate": 0.35},
	{"id": "stall_shields", "keeper": "Jessamy", "sex": "female", "title": "Second-Hand Shields", "stall": "Second-Hand Shields",
		"greeting": "Every dent's a story. Every hole's a shorter one.",
		"sells": [{"weapon_types": ["shield"], "tier_max": 2}], "stock_size": 4,
		"buys": ["weapon", "armor"], "buy_rate": 0.35},
	{"id": "stall_gems", "keeper": "Opaline", "title": "Gems of the Deep", "stall": "Gems of the Deep",
		"greeting": "Ore, crystal, anything that glitters in the dark.",
		"sells": [], "stock_size": 0,
		"buys": ["loot"], "buy_rate": 0.9},
]


## The sex of a merchant's body and voice, or "" if nobody of that name keeps a shop.
static func keeper_sex(keeper: String) -> String:
	for s in SHOPS:
		if s.keeper == keeper:
			var known := PeopleRoster.key_for_name(keeper)      # somebody with a story: the body their voice belongs to
			if known != "":
				return PeopleRoster.info(known).get("sex", "male")
			return s.get("sex", "female" if absi(keeper.hash()) % 2 == 0 else "male")
	return ""


static func get_shop(id: String) -> Dictionary:
	for s in SHOPS:
		if s.id == id:
			return s
	return {}


# --- Prices -----------------------------------------------------------------

static func buy_price(it: Dictionary) -> int:
	return maxi(int(it.get("value", 0)), 1)


## What `shop` pays for one of `it`, or 0 if it does not deal in it.
static func sell_price(shop: Dictionary, it: Dictionary) -> int:
	if not buys(shop, it):
		return 0
	var value := int(it.get("value", 0))
	if value <= 0:
		return 0
	if it.kind in ["weapon", "armor"] and int(it.get("tier", 1)) <= 1 and it.rarity == "common":
		return SCRAP_PRICE
	var rate := float(shop.get("buy_rate", 0.4))
	if shop.has("ore_rate") and is_ore(it.id):
		rate = float(shop.ore_rate)
	if collector_bounty(shop, it):
		rate *= 1.0 + LootCatalog.COLLECTOR_BOUNTY
	return maxi(int(floor(value * rate * SkillRuntime.sell_mult())), 1)


## The Relic Vault pays a one-time bounty for each collection made whole
## (and buys a finished set whatever kind of item it is).
static func collector_bounty(shop: Dictionary, it: Dictionary) -> bool:
	return shop.get("id", "") == "relic_vault" and LootCatalog.bounty_open(LootCatalog.collection_of_result(StringName(it.get("id", &""))))


static func buys(shop: Dictionary, it: Dictionary) -> bool:
	if it.get("kind", "") == "ammo":      # sold on at what they cost, they would count as gold earned
		return false
	var kinds: Array = shop.get("buys", [])
	if shop.get("id", "") == "relic_vault" and LootCatalog.collection_of_result(StringName(it.get("id", &""))) != "":
		return true
	return "all" in kinds or it.get("kind", "") in kinds or (shop.has("ore_rate") and is_ore(it.get("id", &"")))


static func is_ore(id: StringName) -> bool:
	return StringName(id) in MORE_ORE or (LootCatalog.has_item(id) and LootCatalog.ITEMS[id][1] == "ore")


## Nobody keeps this shop: the player is its keeper (Lily).
static func away(shop: Dictionary) -> bool:
	return shop.get("class", "") == PlayerChoice.class_id and ClassCatalog.starts_in_town(PlayerChoice.class_id)


## The merchant who pays most for one of these, or {}.
static func best_buyer(it: Dictionary) -> Dictionary:
	var best := {}
	var top := 0
	for s in SHOPS:
		if away(s):
			continue
		var p := sell_price(s, it)
		if p > top:
			top = p
			best = s
	return best


# --- The better racks ---------------------------------------------------------

## The player's standing: an index into RANKS.
static func rank() -> int:
	var r := 0
	for i in RANKS.size():
		if PlayerData.gold_earned >= int(RANKS[i].earned):
			r = i
	return r


## The rank that opens a weapon, or -1 if no shop ever sells it.
static func rank_of(it: Dictionary) -> int:
	if it.rarity == "legendary":
		return 4 if it.get("smith_only", false) else -1
	match int(it.get("tier", 1)):
		1, 2: return 0
		3: return 2 if it.get("two_handed", false) else 1
		4: return 3
	return -1


static var _racks := {}   # shop id -> [{id, rank}], by rank then price


static func _rack(shop: Dictionary) -> Array:
	if not shop.get("ranked", false):
		return []
	if _racks.has(shop.id):
		return _racks[shop.id]
	var types: Array = []
	for f in shop.sells:
		types.append_array(f.get("weapon_types", []))
	var out: Array = []
	for id in ItemCatalog.ids_by_kind("weapon"):
		var it := _fact(StringName(id))
		var r := rank_of(it)
		if r > 0 and it.weapon_type in types:
			out.append({"id": StringName(id), "rank": r, "value": int(it.value)})
	out.sort_custom(func(a, b): return a.value < b.value if a.rank == b.rank else a.rank < b.rank)
	_racks[shop.id] = out
	return out


## What this shop keeps back until you have earned more: [{id, rank}].
static func locked(shop: Dictionary) -> Array:
	var mine := rank()
	return _rack(shop).filter(func(e): return e.rank > mine)


# --- Stock ------------------------------------------------------------------

## The wares on the shelf today: [{id, count}]. Same list all day for a given
## shop; it changes each night (day = WorldTime.market_day(): every dawn
## and every night slept).
static func stock_for(shop: Dictionary, day: int) -> Array:
	var key := [shop.id, day]
	if not _stock.has(key):
		if _stock.size() > 80:
			_stock.clear()
		_stock[key] = _stock_up(shop, day)
	return _stock[key].duplicate(true)


static var _stock := {}      # [shop id, day] -> what stock_for gives: worked out once a day


static var _facts := {}      # item id -> what it is. To look at, never to change or hand out


static func _fact(id: StringName) -> Dictionary:
	if not _facts.has(id):
		_facts[id] = PlayerData.item(id)
	return _facts[id]


static func _catalog_ids() -> Array:
	return Array(PlayerData.catalog().call("all_ids")) if PlayerData.catalog_has("all_ids") else []


## Reads up on all that can be sold, so many ids from `from` on: ShopMenu does that ahead, a little every
## frame, and the first counter of the day opens like any other. False when there is nothing left.
static func learn(from: int, many: int) -> bool:
	var ids := _catalog_ids() + PlayerData.SAMPLE_ITEMS.keys()
	for id in ids.slice(from, from + many):
		if _fact(StringName(id)).weapon_type != "":
			GearCompare._power(StringName(id))
	return from + many < ids.size()


static func _stock_up(shop: Dictionary, day: int) -> Array:
	var pool := _pool(shop)
	var out: Array = []
	if pool.is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d" % [shop.id, day])
	# Supplies are always all there, in deep stacks.
	var supplies := pool.filter(func(id): return _fact(id).kind in ["consumable", "ammo"])
	for id in supplies:
		if id == PlayerData.ARROW:
			out.append({"id": id, "count": ARROWS_A_DAY})
			continue
		out.append({"id": id, "count": 6 + rng.randi() % 10})
	var gear := pool.filter(func(id): return not id in supplies)
	# Cheaper things are likelier to be on the shelf.
	var want := mini(int(shop.get("stock_size", 6)) - supplies.size(), gear.size())
	var picked: Array = []
	var guard := 0
	while picked.size() < want and guard < 400:
		guard += 1
		var id = gear[rng.randi() % gear.size()]
		if id in picked:
			continue
		var tier := int(_fact(id).get("tier", 1))
		if rng.randf() > 1.0 / float(tier):
			continue
		picked.append(id)
	picked.sort_custom(func(a, b): return buy_price(_fact(a)) < buy_price(_fact(b)))
	for id in picked:
		out.append({"id": id, "count": 1})
	return out


static var _pools := {}      # shop id -> all it could ever have on the shelf


static func _pool(shop: Dictionary) -> Array:
	if not _pools.has(shop.id):
		_pools[shop.id] = _all_for(shop)
	return _pools[shop.id]


static func _all_for(shop: Dictionary) -> Array:
	var ids: Array = []
	var catalog_ids := _catalog_ids()
	var extra_ids: Array = PlayerData.SAMPLE_ITEMS.keys()
	for f in shop.get("sells", []):
		if f.has("ids"):
			for id in f.ids:
				if not id in ids:
					ids.append(id)
			continue
		for id in catalog_ids + extra_ids:
			var sid := StringName(id)
			if sid in ids:
				continue
			# Sample weapons and armour stand in only when there is no catalog.
			var sample: Dictionary = PlayerData.SAMPLE_ITEMS.get(id, {})
			if not catalog_ids.is_empty() and not sample.is_empty() and sample.kind in ["weapon", "armor"] \
					and not sample.slot in ["ring", "amulet"]:
				continue
			if _matches(f, _fact(sid)):
				ids.append(sid)
	return ids


static func _matches(f: Dictionary, it: Dictionary) -> bool:
	if f.has("kind") and it.kind != f.kind:
		return false
	if f.has("weapon_types") and not it.weapon_type in f.weapon_types:
		return false
	if f.has("slots") and not it.slot in f.slots:
		return false
	var tier := int(it.get("tier", 1))
	if tier > int(f.get("tier_max", MAX_SHOP_TIER)):
		return false
	if it.rarity == "legendary":
		return false
	return int(it.get("value", 0)) > 0


# --- What happened today ------------------------------------------------------
# Kept in SaveGame.extra["shops"] = {day, bought: {shop: {id: n}},
# sold: {shop: [{id, count, price}]}} so a reload does not refill the shelves
# or forget what you could buy back. A new day (dawn, or a night slept) clears it.

static func _today() -> Dictionary:
	var day := WorldTime.market_day()
	var st: Dictionary = SaveGame.extra.get("shops", {})
	if int(st.get("day", -1)) != day:
		st = {"day": day, "bought": {}, "sold": {}}
		SaveGame.extra["shops"] = st
	return st


## Today's shelf minus what the player already bought.
static func wares(shop: Dictionary) -> Array:
	var bought: Dictionary = _today().bought.get(shop.id, {})
	var out: Array = []
	for e in stock_for(shop, WorldTime.market_day()):
		var left: int = e.count - int(bought.get(String(e.id), 0))
		if left > 0:
			out.append({"id": e.id, "count": left})
	# The racks you have earned: one of each a day.
	var mine := rank()
	for e in _rack(shop):
		if e.rank <= mine and int(bought.get(String(e.id), 0)) < 1:
			out.append({"id": e.id, "count": 1})
	return out


## Things the player sold here today, which they may buy back at the price
## they got.
static func buyback(shop: Dictionary) -> Array:
	return _today().sold.get(shop.id, [])


static func note_bought(shop: Dictionary, id: StringName, n: int) -> void:
	var t := _today()
	var b: Dictionary = t.bought.get(shop.id, {})
	b[String(id)] = int(b.get(String(id), 0)) + n
	t.bought[shop.id] = b


const BUYBACK_KINDS := 40      # a whole pack sold at one press can all come back

static func note_sold(shop: Dictionary, id: StringName, n: int, price: int) -> void:
	var t := _today()
	var list: Array = t.sold.get(shop.id, [])
	for e in list:
		if e.id == String(id) and int(e.price) == price:
			e.count = int(e.count) + n
			t.sold[shop.id] = list
			return
	list.push_front({"id": String(id), "count": n, "price": price})
	t.sold[shop.id] = list.slice(0, BUYBACK_KINDS)


static func take_buyback(shop: Dictionary, index: int, n: int) -> void:
	var list: Array = _today().sold.get(shop.id, [])
	if index < 0 or index >= list.size():
		return
	list[index].count = int(list[index].count) - n
	if list[index].count <= 0:
		list.remove_at(index)


# --- Trading --------------------------------------------------------------------
# One place for the rules, so the trade screen and tests agree. Each returns
# "" on success or a reason to show the player.

static func buy(shop: Dictionary, id: StringName, n := 1) -> String:
	var it := PlayerData.item(id)
	var have := 0
	for e in wares(shop):
		if e.id == id:
			have = e.count
	if have < n:
		return "Sold out."
	var cost := buy_price(it) * n
	if PlayerData.gold < cost:
		return "You need %d more gold." % (cost - PlayerData.gold)
	if not _bag_has_room(id, n):
		return "Your pack is full."
	PlayerData.spend_gold(cost)
	PlayerData.add_item(id, n)
	note_bought(shop, id, n)
	_after_trade()
	return ""


static func buy_back(shop: Dictionary, index: int, n := 1) -> String:
	var list := buyback(shop)
	if index < 0 or index >= list.size():
		return "Gone."
	var e: Dictionary = list[index]
	n = mini(n, int(e.count))
	var cost := int(e.price) * n
	if PlayerData.gold < cost:
		return "You need %d more gold." % (cost - PlayerData.gold)
	if not _bag_has_room(StringName(e.id), n):
		return "Your pack is full."
	PlayerData.spend_gold(cost)
	PlayerData.already_earned(cost)   # selling it again is not new income
	PlayerData.add_item(StringName(e.id), n)
	take_buyback(shop, index, n)
	_after_trade()
	return ""


## Sells n of the bag entry at bag_index. Returns "" or a reason.
static func sell(shop: Dictionary, bag_index: int, n := 1) -> String:
	if bag_index < 0 or bag_index >= PlayerData.bag.size():
		return "Nothing to sell."
	var id: StringName = PlayerData.bag[bag_index].id
	var it := PlayerData.item(id)
	if PlayerData.is_favorite(id):
		return PlayerData.favorite_error(id)
	var price := sell_price(shop, it)
	if price <= 0:
		return "%s doesn't deal in that." % shop.keeper
	n = mini(n, int(PlayerData.bag[bag_index].count))
	if not _remove_at(bag_index, n):
		return "Nothing to sell."
	var gold := price * n
	if collector_bounty(shop, it):
		# the bounty is paid once: any more of the same set sell at the usual rate
		LootCatalog.claim_bounty(LootCatalog.collection_of_result(id))
		gold = price + sell_price(shop, it) * (n - 1)
		Combat.events.notice.emit("%s pays a collector's bounty for %s." % [shop.keeper, it.name])
	PlayerData.add_gold(gold)
	note_sold(shop, id, n, price)
	if it.kind in ["loot", "map"]:
		_journey_event(&"sold_loot")
	_after_trade()
	return ""


## The loot this merchant would take off your hands, as [{id, count, gold}]. Leaves
## what Journey.sellable() leaves: maps, and parts your smith and tailor need.
static func loot_for(shop: Dictionary) -> Array:
	var j := _journey()
	var out := []
	for e: Dictionary in j.sellable() if j else []:
		var price := sell_price(shop, PlayerData.item(StringName(str(e.id))))
		if price > 0:
			out.append({"id": StringName(str(e.id)), "count": int(e.count), "gold": price * int(e.count)})
	return out


## Sells all of that. Returns [things sold, gold earned].
static func sell_loot(shop: Dictionary) -> Array:
	var n := 0
	var before := PlayerData.gold
	for e in loot_for(shop):
		for i in PlayerData.bag.size():
			if PlayerData.bag[i].id == e.id:
				if sell(shop, i, e.count) == "":
					n += e.count
				break
	return [n, PlayerData.gold - before]


static func _remove_at(bag_index: int, n: int) -> bool:
	var e: Dictionary = PlayerData.bag[bag_index]
	if e.count < n:
		return false
	e.count -= n
	if e.count <= 0:
		PlayerData.bag.remove_at(bag_index)
	PlayerData.notifier.changed.emit("items")
	return true


static func _bag_has_room(id: StringName, n: int) -> bool:
	return PlayerData.has_room(id, n)


static func _after_trade() -> void:
	PlayerData.save(false)
	var j := _journey()
	if j and j.has_signal("gold_changed"):
		j.emit_signal("gold_changed", PlayerData.gold)
	SaveGame.gold = PlayerData.gold


static func _journey_event(ev: StringName) -> void:
	var j := _journey()
	if j and j.has_method("notify"):
		j.call("notify", ev)


static func _journey() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("Journey") if loop else null
