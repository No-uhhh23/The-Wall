class_name LootTables
extends RefCounted
## Who drops what, where. Pools are built from LootCatalog's "regions" field,
## so adding an item there is all it takes to make it findable.
##
##   LootTables.monster_bonus(mob, rng)            -> [{id, count}]  extra drops on a kill
##   LootTables.roll_cache(theme, tier, rng)       -> [{id, count}]  a chest's contents
##   LootTables.cache_gold(tier, rng)              -> int
##   LootTables.region_at(node)                    -> biome int (or -1 outside the land beyond)
##
## Themes (hidden-locations thread): vale, deepwood, frost, badlands, mire,
## ashen, shimmer, highlands, outpost, vault. Tiers 1-5: satchel, chest,
## ornate chest, reliquary, vault.
## All chances and counts are in the consts below; the economy thread tunes them.

const THEMES := {
	"vale": 0, "deepwood": 1, "frost": 2, "badlands": 3, "mire": 4, "ashen": 5,
	"shimmer": 6, "highlands": 7, "outpost": -1, "vault": -2,
}

## Extra drops when a monster dies, by category: chance per kill.
## Bosses use BOSS_BONUS instead.
## Economy pass (EconomyBalance, tests/economy_test.gd): together with the
## monster's own parts a level 1 kill is worth ~10 gold, a level 40 one ~30.
## (Dec 27: a little less material, gems and treasure, for the weapons and armour
## creatures leave now, GearFinds; a kill is worth the same as before.)
const MOB_BONUS := {"material": 0.015, "herb": 0.02, "ore": 0.04, "gem": 0.008, "treasure": 0.008,
	"elixir": 0.01, "curio": 0.002, "trinket": 0.004, "map": 0.003, "relic": 0.0006}
## Ore carried by monsters made of, or living in, rock and steel: [id, chance a
## kill, most at once]. The Emberforge's upgrades (scripts/items/weapon_upgrade.gd)
## run on ore, so every kind of it has somebody to farm it from.
const MOB_ORE := {
	"thornkin": [["iron_ore", 0.15, 1]], "mudclaw_crab": [["iron_ore", 0.2, 2]],
	"stonehorn_ram": [["iron_ore", 0.25, 2]], "crag_sentinel": [["iron_ore", 0.6, 3], ["silver_ingot", 0.12, 1]],
	"rimehide_troll": [["iron_ore", 0.35, 2], ["silver_ingot", 0.1, 1]], "dunecarver": [["iron_ore", 0.35, 2]],
	"sandscale_raider": [["iron_ore", 0.2, 2], ["silver_ingot", 0.06, 1]],
	"slag_golem": [["obsidian_chunk", 0.3, 2], ["cinder_ore", 0.5, 3]], "cinder_imp": [["cinder_ore", 0.25, 2]],
	"cinderback_centipede": [["cinder_ore", 0.4, 2]], "magma_ooze": [["cinder_ore", 0.4, 2]],
	"cinder_wraith": [["obsidian_chunk", 0.35, 2]], "glassback_tortoise": [["silver_ingot", 0.15, 1]],
	"hollow_stalker": [["obsidian_chunk", 0.12, 1]],
}
## Common ore from MOB_BONUS comes in handfuls of up to this many.
const ORE_HANDFUL := 2
## Per-level growth of MOB_BONUS chances (level 10 => x1.23, level 40 => x1.98).
const MOB_LEVEL_GAIN := 0.021
## Bosses respawn every 15 minutes, so their extras stay modest; their own
## relic is in MobCatalog (EconomyBalance: 50 % first kill, 6 % after).
const BOSS_BONUS := {"gem": 0.8, "treasure": 0.8, "trinket": 0.25, "relic": 0.04, "curio": 0.2, "elixir": 0.5, "map": 0.15}

## A cache's contents by tier: [rolls, {category: weight}].
const CACHE := {
	1: [2, {"herb": 4, "material": 3, "elixir": 3, "treasure": 2, "gem": 2, "ore": 2, "map": 1}],
	2: [3, {"treasure": 4, "gem": 3, "elixir": 3, "ore": 3, "herb": 2, "map": 1, "trinket": 1, "curio": 1}],
	3: [3, {"treasure": 4, "gem": 4, "trinket": 2, "elixir": 3, "ore": 2, "curio": 2, "map": 1, "relic": 0.15}],
	4: [4, {"gem": 3, "treasure": 3, "trinket": 2, "curio": 3, "relic": 0.5, "elixir": 2, "map": 0.7}],
	5: [5, {"gem": 3, "treasure": 3, "trinket": 3, "curio": 3, "relic": 1.2, "map": 1}],
}
## Rarity weights by tier (common, uncommon, rare, epic, legendary).
const RARITY_BY_TIER := {
	1: [10, 4, 1, 0.1, 0.0],
	2: [6, 6, 3, 0.4, 0.02],
	3: [4, 5, 3, 0.5, 0.03],
	4: [2, 4, 4, 1.2, 0.1],
	5: [0, 2, 5, 3, 0.6],
}
## Chance a cache also holds one weapon or armour piece from ItemCatalog.
## Economy pass: average chest worth ~60 / 150 / 220 / 600 / 1,700 by tier.
const GEAR_CHANCE := {1: 0.05, 2: 0.08, 3: 0.15, 4: 0.3, 5: 0.6}
const GOLD := {1: Vector2i(4, 14), 2: Vector2i(10, 30), 3: Vector2i(20, 50), 4: Vector2i(40, 100), 5: Vector2i(90, 200)}

const RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]

## Loot defined outside LootCatalog that belongs in a pool ("region|category").
const EXTRA_POOL := {"1|map": [&"map_fragment_deepwood"]}

static var _pools: Dictionary = {}   # "region|category" -> Array[id]


static func _pool(region: int, category: String) -> Array:
	if region >= 0:
		region = BeyondWorldGen.KIN[region]   # the north shares the finds of its nearest kin
	var key := "%d|%s" % [region, category]
	if _pools.has(key):
		return _pools[key]
	var out: Array = []
	for id in LootCatalog.ITEMS:
		var r: Array = LootCatalog.ITEMS[id]
		if r[1] != category:
			continue
		var regions: Array = r[9]
		if regions.has(-1):
			continue
		# region -2 (vaults) and -1 (outpost) take only the "anywhere" items,
		# plus everything for vaults.
		if regions.is_empty() or region == -2 or regions.has(region):
			out.append(id)
	for id in EXTRA_POOL.get(key, []):
		out.append(id)
	_pools[key] = out
	return out


static func _rng_or_new(rng: RandomNumberGenerator) -> RandomNumberGenerator:
	if rng:
		return rng
	var r := RandomNumberGenerator.new()
	r.randomize()
	return r


## Picks one id of `category` for `region`, weighting rarities by `tier`.
static func pick(region: int, category: String, tier: int, rng: RandomNumberGenerator = null) -> StringName:
	rng = _rng_or_new(rng)
	var pool := _pool(region, category)
	if pool.is_empty():
		# Nothing of that kind here: a treasure instead (always exists).
		pool = _pool(region, "treasure") if category != "treasure" else _pool(-2, "treasure")
	if pool.is_empty():
		return &""
	var rw: Array = RARITY_BY_TIER[clampi(tier, 1, 5)]
	var weights := PackedFloat32Array()
	var total := 0.0
	for id in pool:
		var rar: String = LootCatalog.ITEMS[id][2] if LootCatalog.has_item(id) else PlayerData.item(id).rarity
		var w := float(rw[maxi(RARITIES.find(rar), 0)])
		# Region-specific items are a little more likely than "anywhere" ones.
		if not LootCatalog.has_item(id) or not (LootCatalog.ITEMS[id][9] as Array).is_empty():
			w *= 1.5
		weights.append(w)
		total += w
	if total <= 0.0:
		return pool[rng.randi_range(0, pool.size() - 1)]
	var x := rng.randf() * total
	for i in pool.size():
		x -= weights[i]
		if x <= 0.0:
			return pool[i]
	return pool[-1]


static func _weighted_key(weights: Dictionary, rng: RandomNumberGenerator) -> String:
	var total := 0.0
	for k in weights:
		total += float(weights[k])
	var x := rng.randf() * total
	for k in weights:
		x -= float(weights[k])
		if x <= 0.0:
			return k
	return weights.keys()[-1]


static func _add(out: Array, id: StringName, count := 1) -> void:
	if id == &"":
		return
	for e in out:
		if StringName(str(e.id)) == id:
			e.count = int(e.count) + count
			return
	out.append({"id": String(id), "count": count})


# --- caches ---------------------------------------------------------------------------

## Contents of a chest. theme: see THEMES; tier 1-5.
static func roll_cache(theme: String, tier: int, rng: RandomNumberGenerator) -> Array:
	rng = _rng_or_new(rng)
	tier = clampi(tier, 1, 5)
	var region: int = THEMES.get(theme, -1)
	var spec: Array = CACHE[tier]
	var out: Array = []
	var rolls: int = int(spec[0]) + (1 if rng.randf() < 0.3 else 0)
	for i in rolls:
		var cat := _weighted_key(spec[1], rng)
		var id := pick(region, cat, tier, rng)
		if cat in ["relic", "trinket", "curio"] and out.any(func(e): return StringName(str(e.id)) == id):
			id = pick(region, "treasure", tier, rng)
		var count := 1
		if cat in ["herb", "material", "ore", "elixir"]:
			count = rng.randi_range(1, 2 + tier / 2)
		_add(out, id, count)
	if rng.randf() < float(GEAR_CHANCE[tier]):
		var gear := ItemCatalog.random_drop(clampi(tier, 1, 5), "", rng)
		if gear != "":
			_add(out, StringName(gear))
	return out


static func cache_gold(tier: int, rng: RandomNumberGenerator) -> int:
	rng = _rng_or_new(rng)
	var g: Vector2i = GOLD[clampi(tier, 1, 5)]
	return rng.randi_range(g.x, g.y)


# --- monsters ----------------------------------------------------------------------------

## Extra drops on a monster kill, from the region it died in. Mob.roll_loot adds these.
static func monster_bonus(mob: Node, rng: RandomNumberGenerator = null) -> Array:
	rng = _rng_or_new(rng)
	var out: Array = []
	var region := region_at(mob)
	if region < 0:
		var def = mob.get("def")
		if def is Dictionary and not (def.get("biomes", []) as Array).is_empty():
			region = int(def.biomes[0])
	var level := int(mob.get("level")) if mob.get("level") != null else 1
	var boss := bool(mob.get("is_boss"))
	var tier := EconomyBalance.gear_tier_for_level(level)
	var purse := EconomyBalance.has_purse(StringName(str(mob.get("mob_id"))))
	if boss:
		tier = clampi(tier + 2, 3, 5)
		for cat in BOSS_BONUS:
			if rng.randf() < float(BOSS_BONUS[cat]):
				_add(out, _on_body(region, cat, tier, rng, purse))
		return out
	var gain := 1.0 + MOB_LEVEL_GAIN * float(maxi(level - 1, 0))
	for cat in MOB_BONUS:
		if rng.randf() < float(MOB_BONUS[cat]) * gain:
			var id := _on_body(region, cat, tier, rng, purse)
			var n := rng.randi_range(1, ORE_HANDFUL) if cat == "ore" and PlayerData.item(id).rarity == "common" else 1
			_add(out, id, n)
	for e in MOB_ORE.get(str(mob.get("mob_id")), []):
		if rng.randf() < float(e[1]):
			_add(out, StringName(str(e[0])), rng.randi_range(1, int(e[2])))
	return out


## Like pick(), but a beast has no coins or goblets on it: a gem instead.
static func _on_body(region: int, cat: String, tier: int, rng: RandomNumberGenerator, purse: bool) -> StringName:
	var id := pick(region, cat, tier, rng)
	if not purse and LootCatalog.has_item(id) and LootCatalog.ITEMS[id][1] == "treasure":
		id = pick(region, "gem", tier, rng)
	return id


## The land-beyond region a node stands in, or -1.
static func region_at(node: Node) -> int:
	if node == null or not (node is Node3D) or not node.is_inside_tree():
		return -1
	var scene := node.get_tree().current_scene
	var gen = scene.get("gen") if scene else null
	if gen == null or not gen.has_method("biome_at"):
		return -1
	var p := (node as Node3D).global_position
	return int(gen.biome_at(p.x, p.z))


static func theme_of_region(region: int) -> String:
	if region >= 0:
		region = BeyondWorldGen.KIN[region]
	for k in THEMES:
		if THEMES[k] == region:
			return k
	return "outpost"
