class_name ItemCatalog
extends RefCounted
## Every weapon and piece of armour in the game, as plain Dictionaries.
##
## Item format (shared with the menus and combat threads; extra keys are fine):
##   id            StringName-friendly id, e.g. "wallsteel_longsword"
##   name          display name
##   kind          "weapon" | "armor"   (menus also know "relic", "loot", "consumable", "map")
##   slot          "main_hand" | "off_hand" | "head" | "chest" | "hands" | "legs" | "feet"
##   rarity        "common" | "uncommon" | "rare" | "epic" | "legendary"
##   tier          1..5 (how deep beyond the Wall it drops / how good it is)
##   weapon_type   fine type: "dagger", "shortsword", "longsword", "saber", "rapier", "falchion",
##                 "greatsword", "greatblade", "axe", "greataxe", "hammer", "maul", "mace",
##                 "spear", "halberd", "staff", "wand", "bow", "crossbow", "shield"  ("" for armour)
##   moveset       the combat kind this swings like: one of WeaponData kinds
##                 ("sword","dagger","greatsword","axe","hammer","mace","spear","crossbow",
##                 "staff","wand","shield","bow")
##   two_handed    bool
##   damage_type   "slash" | "blunt" | "pierce" | "magic" | "fire" | "frost" | "shadow"
##   class_affinity "" or a class id ("shadow","life","metal","water","dragon")
##   stats         numbers only. Weapons: damage, attack_speed, reach, stamina_cost, poise,
##                 crit_chance, block_reduction; bows/crossbows add range, projectile_speed and
##                 draw_time (bow) or reload_time (crossbow); staves/wands add mana_cost.
##                 Armour: armor, poise, move_speed (negative = slower, fraction).
##   resistances   armour only: {damage_type: 0..1}
##   spell         staves/wands: "bolt" | "nova" | "lance"
##   spell_color   staves/wands: Color
##   set / set_name armour set id and display name
##   weight        kg-ish, value  gold the outpost buys it for (sell price is the shops' call)
##   description   one or two lines of flavour
##   icon          res:// path of a 256 px PNG (rendered by tests/items_icons.gd)
##   model         how ItemVisuals builds it (materials, sizes, variant)
##   effects       weapons only, optional: {bleed, burn, lifesteal, armor_pierce,
##                 guard_break, chill} (see scripts/combat/weapon_effects.gd);
##                 effects_text says it in words and is added to the description
##   smith_only    true on weapons only the masters of the outpost make: never
##                 in loot, sold once you have earned enough (ShopCatalog.RANKS)
##   hidden        true on the six weapons lying in the castle crypts: never in
##                 loot, never sold (scripts/beyond/castle_secret.gd), and on
##                 what the towns beyond give for their stories (scripts/quests/towns/)
##
## Upgraded weapons are ids with a level: "arming_sword+2". get_item works out
## their stats and adds base_id and upgrade (scripts/items/weapon_upgrade.gd).

const ICON_DIR := "res://art/items/icons/"

const RARITIES := ["common", "uncommon", "rare", "epic", "legendary"]
const RARITY_COLORS := {
	"common": Color(0.78, 0.76, 0.72),
	"uncommon": Color(0.45, 0.78, 0.4),
	"rare": Color(0.36, 0.6, 0.95),
	"epic": Color(0.7, 0.42, 0.95),
	"legendary": Color(0.95, 0.7, 0.28),
}
const RARITY_MULT := {"common": 1.0, "uncommon": 1.05, "rare": 1.1, "epic": 1.16, "legendary": 1.24}
## Values (economy pass, EconomyBalance): shops sell up to tier 3 at value; tier 4
## epics (~940) and tier 5 legendaries (~2,600) only drop, and sell for 35-45 %.
const RARITY_VALUE := {"common": 1.0, "uncommon": 1.6, "rare": 2.6, "epic": 3.6, "legendary": 5.0}
const TIER_VALUE := [0, 14, 40, 110, 260, 520]

## Baselines per weapon type at tier 1. Damage grows 35% per tier.
## Tuned with WeaponBalance so a tier 1 common of any melee type rates about
## 50 power, ranged about 40 (they fight from safety) and magic about 45;
## each type keeps its own shape (speed, reach, poise, crit). Re-run
## tests/weapons_test.gd after changing these: it prints the table and fails
## if a family falls out of the band.
const WEAPON_TYPES := {
	"dagger": {"moveset": "dagger", "two": false, "dt": "pierce", "w": 0.8,
		"s": {"damage": 7, "attack_speed": 1.6, "reach": 0.9, "stamina_cost": 6, "poise": 4, "crit_chance": 0.15, "block_reduction": 0.1}},
	"shortsword": {"moveset": "sword", "two": false, "dt": "slash", "w": 1.8,
		"s": {"damage": 12, "attack_speed": 1.25, "reach": 1.2, "stamina_cost": 9, "poise": 8, "crit_chance": 0.07, "block_reduction": 0.3}},
	"longsword": {"moveset": "sword", "two": false, "dt": "slash", "w": 2.6,
		"s": {"damage": 15, "attack_speed": 1.0, "reach": 1.5, "stamina_cost": 12, "poise": 12, "crit_chance": 0.06, "block_reduction": 0.4}},
	"saber": {"moveset": "sword", "two": false, "dt": "slash", "w": 2.2,
		"s": {"damage": 12.5, "attack_speed": 1.2, "reach": 1.35, "stamina_cost": 10, "poise": 9, "crit_chance": 0.09, "block_reduction": 0.3}},
	"rapier": {"moveset": "sword", "two": false, "dt": "pierce", "w": 1.6,
		"s": {"damage": 10.5, "attack_speed": 1.35, "reach": 1.6, "stamina_cost": 9, "poise": 6, "crit_chance": 0.12, "block_reduction": 0.25}},
	"falchion": {"moveset": "sword", "two": false, "dt": "slash", "w": 3.0,
		"s": {"damage": 17, "attack_speed": 0.9, "reach": 1.25, "stamina_cost": 13, "poise": 14, "crit_chance": 0.06, "block_reduction": 0.25}},
	"greatsword": {"moveset": "greatsword", "two": true, "dt": "slash", "w": 6.5,
		"s": {"damage": 30, "attack_speed": 0.7, "reach": 2.0, "stamina_cost": 22, "poise": 28, "crit_chance": 0.05, "block_reduction": 0.5}},
	"greatblade": {"moveset": "greatsword", "two": true, "dt": "slash", "w": 5.5,
		"s": {"damage": 26, "attack_speed": 0.78, "reach": 2.0, "stamina_cost": 20, "poise": 24, "crit_chance": 0.08, "block_reduction": 0.45}},
	"axe": {"moveset": "axe", "two": false, "dt": "slash", "w": 2.8,
		"s": {"damage": 19, "attack_speed": 1.1, "reach": 1.15, "stamina_cost": 13, "poise": 16, "crit_chance": 0.06, "block_reduction": 0.2}},
	"greataxe": {"moveset": "axe", "two": true, "dt": "slash", "w": 7.5,
		"s": {"damage": 36, "attack_speed": 0.62, "reach": 1.8, "stamina_cost": 24, "poise": 32, "crit_chance": 0.05, "block_reduction": 0.3}},
	"hammer": {"moveset": "hammer", "two": false, "dt": "blunt", "w": 3.8,
		"s": {"damage": 25, "attack_speed": 1.0, "reach": 1.25, "stamina_cost": 14, "poise": 22, "crit_chance": 0.05, "block_reduction": 0.3}},
	"maul": {"moveset": "hammer", "two": true, "dt": "blunt", "w": 9.5,
		"s": {"damage": 46, "attack_speed": 0.6, "reach": 1.8, "stamina_cost": 26, "poise": 45, "crit_chance": 0.04, "block_reduction": 0.35}},
	"mace": {"moveset": "mace", "two": false, "dt": "blunt", "w": 3.2,
		"s": {"damage": 18, "attack_speed": 0.95, "reach": 1.2, "stamina_cost": 13, "poise": 20, "crit_chance": 0.05, "block_reduction": 0.3}},
	"spear": {"moveset": "spear", "two": true, "dt": "pierce", "w": 3.5,
		"s": {"damage": 12.5, "attack_speed": 1.0, "reach": 2.4, "stamina_cost": 12, "poise": 12, "crit_chance": 0.08, "block_reduction": 0.3}},
	"halberd": {"moveset": "spear", "two": true, "dt": "slash", "w": 7.0,
		"s": {"damage": 20, "attack_speed": 0.7, "reach": 2.6, "stamina_cost": 20, "poise": 28, "crit_chance": 0.06, "block_reduction": 0.4}},
	"staff": {"moveset": "staff", "two": true, "dt": "magic", "w": 2.6,
		"s": {"damage": 19, "attack_speed": 0.85, "reach": 1.9, "stamina_cost": 8, "poise": 10, "crit_chance": 0.05, "block_reduction": 0.35, "mana_cost": 10, "range": 30, "projectile_speed": 28}},
	"wand": {"moveset": "wand", "two": false, "dt": "magic", "w": 0.4,
		"s": {"damage": 9, "attack_speed": 1.3, "reach": 0.6, "stamina_cost": 4, "poise": 4, "crit_chance": 0.08, "block_reduction": 0.0, "mana_cost": 6, "range": 25, "projectile_speed": 34}},
	"bow": {"moveset": "bow", "two": true, "dt": "pierce", "w": 1.4,
		"s": {"damage": 30, "attack_speed": 1.0, "reach": 0.9, "stamina_cost": 8, "poise": 8, "crit_chance": 0.1, "block_reduction": 0.0, "range": 45, "projectile_speed": 55, "draw_time": 0.8}},
	"crossbow": {"moveset": "crossbow", "two": true, "dt": "pierce", "w": 4.5,
		"s": {"damage": 49, "attack_speed": 1.0, "reach": 0.9, "stamina_cost": 6, "poise": 18, "crit_chance": 0.1, "block_reduction": 0.0, "range": 60, "projectile_speed": 80, "reload_time": 1.5}},
	"shield": {"moveset": "shield", "two": false, "dt": "blunt", "w": 4.0, "slot": "off_hand",
		"s": {"damage": 6, "attack_speed": 1.0, "reach": 0.8, "stamina_cost": 10, "poise": 16, "crit_chance": 0.0, "block_reduction": 0.8}},
}

## Armour: share of a set's total armour per slot, and set armour by tier.
const ARMOR_SLOTS := ["head", "chest", "hands", "legs", "feet"]
const ARMOR_SHARE := {"head": 0.18, "chest": 0.38, "hands": 0.12, "legs": 0.2, "feet": 0.12}
const ARMOR_BY_TIER := [0, 30, 55, 85, 120, 165]
const WEIGHT_CLASS := {"light": {"w": 1.0, "speed": 0.0, "armor": 0.75, "poise": 2},
	"medium": {"w": 2.2, "speed": -0.01, "armor": 1.0, "poise": 5},
	"heavy": {"w": 3.8, "speed": -0.025, "armor": 1.25, "poise": 9}}

static var _items: Dictionary = {}
static var _order: PackedStringArray = PackedStringArray()
static var _upgraded: Dictionary = {}   # "id+n" -> item, filled as they are asked for

## What each upgrade level adds. Five levels are worth about one tier.
const UPGRADE_MAX := 5
const UPGRADE_DAMAGE := 0.06
const UPGRADE_POISE := 0.04
const UPGRADE_BLOCK := 0.01          # shields only, up to UPGRADE_BLOCK_CAP
const UPGRADE_BLOCK_CAP := 0.95
const UPGRADE_CRIT := {3: 0.01, 5: 0.02}   # total bonus from that level on
## Value an upgrade adds, as a share of the base value per level: always less
## than the coin alone costs, so upgrading to sell never pays.
const UPGRADE_VALUE := 0.1


# --- public API -------------------------------------------------------------

## The item with this id, or {} if there is none. Returns a copy.
static func get_item(id: StringName) -> Dictionary:
	_ensure()
	var key := String(id)
	var it: Dictionary = _items.get(key, {})
	if it.is_empty() and key.contains("+"):
		it = _upgraded_item(key)
	return it.duplicate(true)


static func has_item(id: StringName) -> bool:
	_ensure()
	return _items.has(String(id)) or (String(id).contains("+") and not _upgraded_item(String(id)).is_empty())


## "arming_sword+2" -> "arming_sword"
static func base_id(id: StringName) -> String:
	return String(id).get_slice("+", 0)


## "arming_sword+2" -> 2, 0 for a plain one.
static func upgrade_level(id: StringName) -> int:
	var s := String(id)
	return clampi(s.get_slice("+", 1).to_int(), 0, UPGRADE_MAX) if s.contains("+") else 0


static func upgraded_id(id: StringName, level: int) -> StringName:
	level = clampi(level, 0, UPGRADE_MAX)
	return StringName(base_id(id) if level == 0 else "%s+%d" % [base_id(id), level])


static func _upgraded_item(key: String) -> Dictionary:
	if _upgraded.has(key):
		return _upgraded[key]
	var base: Dictionary = _items.get(base_id(key), {})
	if base.is_empty() or base.kind != "weapon":
		return {}
	var level := upgrade_level(key)
	var it := base.duplicate(true)
	it["id"] = key
	it["base_id"] = base.id
	it["upgrade"] = level
	if level > 0:
		it["name"] = "%s +%d" % [base.name, level]
		var s: Dictionary = it.stats
		s["damage"] = snappedf(float(s.damage) * (1.0 + UPGRADE_DAMAGE * level), 0.1)
		s["poise"] = snappedf(float(s.poise) * (1.0 + UPGRADE_POISE * level), 0.1)
		if base.weapon_type == "shield":
			s["block_reduction"] = maxf(float(s.block_reduction), minf(float(s.block_reduction) + UPGRADE_BLOCK * level, UPGRADE_BLOCK_CAP))
		else:
			var crit := 0.0
			for l in UPGRADE_CRIT:
				if level >= int(l):
					crit = float(UPGRADE_CRIT[l])
			s["crit_chance"] = float(s.crit_chance) + crit
		it["value"] = int(base.value) + int(float(base.value) * UPGRADE_VALUE * level)
	_upgraded[key] = it
	return it


## All ids, in catalog order (weapons by type, then shields, then armour sets).
static func all_ids() -> PackedStringArray:
	_ensure()
	return _order


static func ids_by_kind(kind: String) -> PackedStringArray:
	_ensure()
	var out := PackedStringArray()
	for id in _order:
		if _items[id].kind == kind:
			out.append(id)
	return out


static func ids_where(key: String, value: Variant) -> PackedStringArray:
	_ensure()
	var out := PackedStringArray()
	for id in _order:
		if _items[id].get(key) == value:
			out.append(id)
	return out


## Pieces of one armour set, head to feet.
static func set_pieces(set_id: String) -> PackedStringArray:
	return ids_where("set", set_id)


static func rarity_color(rarity: String) -> Color:
	return RARITY_COLORS.get(rarity, RARITY_COLORS["common"])


## Random drop for loot tables: a tier and optional filter on kind.
static func random_drop(tier: int, kind := "", rng: RandomNumberGenerator = null) -> String:
	var pool := drops_of(tier, kind)
	if pool.is_empty():
		return ""
	var i := rng.randi_range(0, pool.size() - 1) if rng else randi_range(0, pool.size() - 1)
	return pool[i]


## All that random_drop picks from.
static func drops_of(tier: int, kind := "") -> PackedStringArray:
	_ensure()
	var pool := PackedStringArray()
	for id in _order:
		var it: Dictionary = _items[id]
		if (kind != "" and it.kind != kind) or it.get("smith_only", false) or it.get("hidden", false):
			continue
		if int(it.tier) == tier or (int(it.tier) < tier and it.rarity == "common"):
			pool.append(id)
	return pool


## Builds the combat thread's WeaponData (scripts/combat/weapon_data.gd) for
## a weapon id, if that class exists. Returns null otherwise. Visuals are not
## set here: the Equipment node builds and attaches the model itself.
static func weapon_data(id: StringName) -> Resource:
	var it := get_item(id)
	if it.is_empty() or it.kind != "weapon":
		return null
	var path := "res://scripts/combat/weapon_data.gd"
	if not ResourceLoader.exists(path):
		return null
	var wd: Resource = (load(path) as Script).new()
	var s: Dictionary = it.stats
	var fields := {
		"id": String(it.id), "display_name": it.name, "kind": it.moveset,
		"damage": s.get("damage", 0.0), "damage_type": it.damage_type,
		"attack_speed": s.get("attack_speed", 1.0), "reach": s.get("reach", 1.0),
		"stamina_cost": s.get("stamina_cost", 0.0), "poise": s.get("poise", 0.0),
		"crit_chance": s.get("crit_chance", 0.0), "two_handed": it.two_handed,
		"block_reduction": s.get("block_reduction", 0.0),
		"bolt_speed": s.get("projectile_speed", 0.0), "reload_time": s.get("reload_time", s.get("draw_time", 0.0)),
		"spell": it.get("spell", ""), "mana_cost": s.get("mana_cost", 0.0),
		"spell_color": it.get("spell_color", Color.WHITE),
		"draw_time": s.get("draw_time", 0.0), "bow_draw_time": s.get("draw_time", 0.0),
		"arrow_speed": s.get("projectile_speed", 0.0),
		"range": s.get("range", 0.0), "item_id": String(it.id),
		"weight": it.get("weight", 2.5), "effects": it.get("effects", {}).duplicate(),
	}
	var have := {}
	for p in wd.get_property_list():
		have[p.name] = p.type
	for k in fields:
		if not have.has(k):
			continue
		var val: Variant = fields[k]
		# Bows fall back to the crossbow move set until combat knows "bow".
		if k == "kind" and val == "bow" and not _combat_knows_bow(wd):
			val = "crossbow"
		match have[k]:
			TYPE_FLOAT: wd.set(k, float(val))
			TYPE_INT: wd.set(k, int(val))
			TYPE_STRING: wd.set(k, str(val))
			TYPE_STRING_NAME: wd.set(k, StringName(str(val)))
			_: wd.set(k, val)
	return wd


static func _combat_knows_bow(wd: Resource) -> bool:
	if wd.has_method("supports_kind"):
		return wd.call("supports_kind", "bow")
	var consts: Dictionary = (wd.get_script() as Script).get_script_constant_map()
	var kinds = consts.get("KINDS")
	if kinds is Array or kinds is PackedStringArray:
		return "bow" in kinds
	return "bow_draw_time" in wd or "draw_time" in wd


# --- building the table -----------------------------------------------------

static func _ensure() -> void:
	if not _items.is_empty():
		return
	_weapons()
	_shields()
	_armor_sets()


static func _add(it: Dictionary) -> void:
	assert(not _items.has(it.id), "duplicate item id " + it.id)
	it["icon"] = ICON_DIR + str(it.get("icon_of", it.id)) + ".png"
	_items[it.id] = it
	_order.append(it.id)


## Weapon effects in words, for tooltips and descriptions.
static func effects_text(fx: Dictionary) -> String:
	var parts := PackedStringArray()
	if fx.has("bleed"):
		parts.append("Hits bleed for %d%% more over 3s." % roundi(float(fx.bleed) * 100.0))
	if fx.has("burn"):
		parts.append("Hits burn for %d%% more over 3s." % roundi(float(fx.burn) * 100.0))
	if fx.has("lifesteal"):
		parts.append("Heals you for %d%% of the damage." % roundi(float(fx.lifesteal) * 100.0))
	if fx.has("armor_pierce"):
		parts.append("Ignores %d%% of armour." % roundi(float(fx.armor_pierce) * 100.0))
	if fx.has("guard_break"):
		parts.append("Blocks against it cost %d%% more stamina." % roundi((float(fx.guard_break) - 1.0) * 100.0))
	if fx.has("chill"):
		parts.append("Chills: half speed for %.1fs." % float(fx.chill))
	if fx.has("rootburst"):
		parts.append("Heavy blows call up roots: whoever stands by takes %d%% of it." % roundi(float(fx.rootburst) * 100.0))
	if fx.has("moonfall"):
		parts.append("Heavy blows hang a small moon over whoever they strike: it draws foes in, then bursts for %d%% of the blow." % roundi(float(fx.moonfall) * 100.0))
	return " ".join(parts)


## One weapon. opts may set: affinity, dt (damage type), stats (overrides
## or multipliers via "x_<stat>"), spell, model, desc, effects, smith (only the
## outpost's masters make it), hidden (lies in one place in the world: never
## dropped or sold), icon_of (borrow another weapon's icon until
## tests/items_icons.gd has rendered its own).
static func _w(id: String, name: String, type: String, tier: int, rarity: String, desc: String,
		model: Dictionary = {}, opts: Dictionary = {}) -> void:
	var base: Dictionary = WEAPON_TYPES[type]
	var stats: Dictionary = (base.s as Dictionary).duplicate()
	var mult: float = (1.0 + 0.35 * (tier - 1)) * RARITY_MULT[rarity]
	stats["damage"] = roundf(stats.damage * mult)
	stats["poise"] = roundf(stats.poise * (1.0 + 0.15 * (tier - 1)))
	if stats.has("mana_cost"):
		# Better staves are more efficient: cost barely climbs while damage does.
		stats["mana_cost"] = roundf(stats.mana_cost * (1.0 + 0.05 * (tier - 1)))
	var ov: Dictionary = opts.get("stats", {})
	for k in ov:
		if k.begins_with("x_"):
			var sk: String = k.substr(2)
			stats[sk] = snappedf(stats[sk] * float(ov[k]), 0.01)
		else:
			stats[k] = ov[k]
	var dt: String = opts.get("dt", base.dt)
	var it := {
		"id": id, "name": name, "kind": "weapon", "slot": base.get("slot", "main_hand"),
		"rarity": rarity, "tier": tier, "weapon_type": type, "moveset": base.moveset,
		"two_handed": base.two, "damage_type": dt, "class_affinity": opts.get("affinity", ""),
		"stats": stats, "weight": snappedf(base.w * float(opts.get("x_weight", 1.0)), 0.1),
		"value": int(TIER_VALUE[tier] * RARITY_VALUE[rarity] * (1.4 if base.two else 1.0)),
		"description": desc, "model": model,
	}
	if opts.get("smith", false):
		it["smith_only"] = true
	if opts.get("hidden", false):
		it["hidden"] = true
	if opts.has("icon_of"):
		it["icon_of"] = opts.icon_of
	var fx: Dictionary = opts.get("effects", {})
	if not fx.is_empty():
		it["effects"] = fx.duplicate()
		it["effects_text"] = effects_text(fx)
		it["description"] = desc + " " + it.effects_text
	if type in ["staff", "wand"]:
		it["spell"] = opts.get("spell", "bolt")
		var glow: String = model.get("gem", "relic")
		it["spell_color"] = ItemMaterials.GLOWS.get(glow, ItemMaterials.GLOWS["relic"])
	_add(it)


static func _weapons() -> void:
	# --- daggers
	_w("skinning_knife", "Skinning Knife", "dagger", 1, "common",
		"Every climber carries one. Better for hides than for duels.",
		{"metal": "iron", "grip": "oak", "length": 0.75, "variant": "knife"})
	_w("rondel_dagger", "Rondel Dagger", "dagger", 2, "uncommon",
		"A stiff spike between two iron discs, made to find the gaps in plate.",
		{"metal": "steel", "grip": "leather_dark", "variant": "rondel"}, {"stats": {"x_crit_chance": 1.3}, "effects": {"armor_pierce": 0.35}})
	_w("parrying_dagger", "Parrying Dagger", "dagger", 2, "uncommon",
		"Swept quillons catch a blade long enough for the other hand to finish it.",
		{"metal": "steel", "grip": "leather", "guard": "bronze", "variant": "parry"}, {"stats": {"block_reduction": 0.4}, "effects": {"guard_break": 1.3}})
	_w("ghostfang", "Ghostfang", "dagger", 4, "epic",
		"Hollow-forged in the dark under the Wall. It makes no sound leaving the sheath.",
		{"metal": "obsidian", "grip": "cloth_violet", "guard": "darksteel", "gem": "shadow", "variant": "fang"},
		{"affinity": "shadow", "dt": "shadow", "stats": {"x_crit_chance": 1.5}, "effects": {"lifesteal": 0.08}})

	# --- short and long swords
	_w("rusted_shortsword", "Rusted Shortsword", "shortsword", 1, "common",
		"Found on the slope below the outpost. Still sharp enough to matter.",
		{"metal": "rust", "grip": "leather", "guard": "iron", "pommel": "iron"})
	_w("wardens_shortsword", "Warden's Shortsword", "shortsword", 1, "common",
		"Issued to the gate wardens. Plain, honest, and easy to sell.",
		{"metal": "steel", "grip": "leather_red", "guard": "iron", "pommel": "iron"})
	_w("arming_sword", "Arming Sword", "longsword", 2, "uncommon",
		"A balanced one-hander with a cross guard and a wheel pommel.",
		{"metal": "steel", "grip": "leather_dark", "guard": "steel", "pommel": "steel", "pommel_style": "wheel"})
	_w("climbers_bastard_sword", "Climber's Bastard Sword", "longsword", 2, "uncommon",
		"Long enough for two hands on a bad day, light enough for one on a good one.",
		{"metal": "steel", "grip": "leather", "guard": "iron", "length": 1.15, "grip_len": 1.4, "pommel_style": "pear"},
		{"stats": {"x_reach": 1.1, "x_attack_speed": 0.95}})
	_w("wallsteel_longsword", "Wallsteel Longsword", "longsword", 3, "rare",
		"Blued steel from the Emberforge, folded with grit from the Wall itself.",
		{"metal": "wallsteel", "grip": "cloth_midnight", "guard": "gold", "pommel": "gold", "section": "fuller", "pommel_style": "wheel"})
	_w("argent_oath", "Argent Oath", "longsword", 4, "epic",
		"Its guard is a pair of folded wings. The Argent swear on it before every crossing.",
		{"metal": "silver", "grip": "cloth_ivory", "guard": "gold", "pommel": "gold", "gem": "metal", "section": "fuller", "variant": "winged"},
		{"affinity": "metal", "dt": "magic", "effects": {"guard_break": 1.4}})
	_w("edge_of_the_hollow", "Edge of the Hollow", "longsword", 5, "legendary",
		"A sword that is mostly not there. What is there cuts through light.",
		{"metal": "gleam_shadow", "grip": "cloth_violet", "guard": "obsidian", "pommel": "obsidian", "gem": "shadow", "length": 1.1, "variant": "void"},
		{"affinity": "shadow", "dt": "shadow", "stats": {"x_crit_chance": 1.4}, "effects": {"armor_pierce": 0.5}})

	# --- sabers, rapiers, falchions
	_w("cavalry_saber", "Cavalry Saber", "saber", 2, "uncommon",
		"A gently curved blade with a knuckle bow, for cuts made on the move.",
		{"metal": "steel", "grip": "leather_dark", "guard": "bronze", "curve": 0.07, "variant": "knucklebow"})
	_w("verdant_thornblade", "Verdant Thornblade", "saber", 3, "rare",
		"Grown, not forged: a heartwood blade with a living thorn edge.",
		{"metal": "bark", "grip": "cloth_green", "guard": "bark", "gem": "life", "curve": 0.06, "variant": "thorn"},
		{"affinity": "life", "dt": "magic", "effects": {"lifesteal": 0.06}})
	_w("sunscar_scimitar", "Sunscar Scimitar", "saber", 3, "rare",
		"Wide at the tip and hungry for it. Carried by the mesa riders of the Sunscar.",
		{"metal": "steel", "grip": "leather_red", "guard": "gold", "pommel": "gold", "curve": 0.16, "width": 1.25, "variant": "scimitar"}, {"effects": {"bleed": 0.25}})
	_w("duelists_rapier", "Duelist's Rapier", "rapier", 2, "uncommon",
		"A swept hilt and a needle point. Favourite of the Duel Ring regulars.",
		{"metal": "steel", "grip": "leather_dark", "guard": "steel"})
	_w("silverthorn", "Silverthorn", "rapier", 4, "epic",
		"Its swept hilt has grown briars. Wounds it leaves keep blooming.",
		{"metal": "silver", "grip": "cloth_green", "guard": "gold", "gem": "life", "variant": "briar"},
		{"affinity": "life", "dt": "magic", "effects": {"bleed": 0.35}})
	_w("butchers_falchion", "Butcher's Falchion", "falchion", 1, "common",
		"Heavy at the tip like a cleaver. Crude, and very effective.",
		{"metal": "iron", "grip": "oak", "guard": "iron"})
	_w("ember_cleaver", "Ember Cleaver", "falchion", 3, "rare",
		"The spine still glows from the dragon fire that tempered it.",
		{"metal": "darksteel", "grip": "leather_red", "guard": "bronze", "gem": "dragon", "variant": "ember"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.3}})

	# --- two-handed swords
	_w("iron_greatsword", "Iron Greatsword", "greatsword", 2, "uncommon",
		"A slab of iron with an edge. Swing it once and the crowd makes room.",
		{"metal": "iron", "grip": "leather", "guard": "iron", "pommel": "iron"})
	_w("highland_claymore", "Highland Claymore", "greatsword", 3, "rare",
		"Downswept quillons ending in quatrefoils, carried by the cliff clans.",
		{"metal": "steel", "grip": "leather_dark", "guard": "steel", "pommel": "steel", "section": "fuller", "variant": "claymore"})
	_w("flamberge", "Flamberge", "greatsword", 4, "epic",
		"The waved blade sings on the swing and tears on the draw.",
		{"metal": "wallsteel", "grip": "cloth_crimson", "guard": "gold", "pommel": "gold", "variant": "flame"},
		{"stats": {"x_poise": 1.1}, "effects": {"bleed": 0.3}})
	_w("tidebreaker", "Tidebreaker", "greatsword", 5, "legendary",
		"Cut from the ice that holds back a sea no one has seen. It never melts.",
		{"metal": "ice", "grip": "cloth_teal", "guard": "silver", "pommel": "silver", "gem": "water", "variant": "tide", "length": 1.08},
		{"affinity": "water", "dt": "frost", "effects": {"chill": 1.5}})
	_w("glasswind_greatblade", "Glasswind Greatblade", "greatblade", 3, "rare",
		"A long, single-edged blade from the steppe, light enough to draw in one stroke.",
		{"metal": "steel", "grip": "cloth_midnight", "guard": "bronze", "curve": 0.1})
	_w("wyrmfang", "Wyrmfang", "greatblade", 5, "legendary",
		"A tooth of the old wyrm set into a hilt of its own bone. It remembers burning.",
		{"metal": "wyrmbone", "grip": "leather_red", "guard": "scale_red", "gem": "dragon", "curve": 0.14, "variant": "fang"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.35}})

	# --- axes
	_w("woodsmans_hatchet", "Woodsman's Hatchet", "axe", 1, "common",
		"Chops kindling and goblins with equal indifference.",
		{"metal": "iron", "haft": "ash", "variant": "hatchet"})
	_w("bearded_axe", "Bearded Axe", "axe", 2, "uncommon",
		"The long beard hooks shields and drags them down.",
		{"metal": "steel", "haft": "oak", "variant": "bearded"}, {"effects": {"guard_break": 1.5}})
	_w("twinbit_axe", "Twinbit Axe", "axe", 3, "rare",
		"Two edges, so you never swing the wrong way.",
		{"metal": "wallsteel", "haft": "darkwood", "trim": "bronze", "variant": "double"})
	_w("headsmans_greataxe", "Headsman's Greataxe", "greataxe", 3, "rare",
		"A broad crescent on a long haft. Its owner was very good at one thing.",
		{"metal": "darksteel", "haft": "darkwood", "trim": "iron", "variant": "crescent"}, {"effects": {"bleed": 0.25}})
	_w("wallbreaker", "Wallbreaker", "greataxe", 4, "epic",
		"Forged to cut a door through the Wall. It did not. It came close.",
		{"metal": "wallsteel", "haft": "darkwood", "trim": "gold", "gem": "relic", "variant": "double"},
		{"stats": {"x_poise": 1.2}, "effects": {"guard_break": 1.8, "armor_pierce": 0.2}})

	# --- hammers and mauls
	_w("smiths_hammer", "Smith's Hammer", "hammer", 1, "common",
		"Borrowed from the Emberforge. The smith would like it back.",
		{"metal": "iron", "haft": "oak", "variant": "smith"})
	_w("war_hammer", "War Hammer", "hammer", 2, "uncommon",
		"A crowned face for crushing and a back spike for opening helmets.",
		{"metal": "steel", "haft": "darkwood", "trim": "iron", "variant": "war"}, {"effects": {"armor_pierce": 0.25}})
	_w("runehammer", "Runehammer", "hammer", 3, "rare",
		"Runes cut into every face. Each blow leaves a little light behind.",
		{"metal": "darksteel", "haft": "darkwood", "trim": "bronze", "gem": "relic", "variant": "rune"}, {"dt": "magic"})
	_w("lucerne_hammer", "Lucerne Hammer", "hammer", 3, "rare",
		"Three prongs, a hook and a spike: a toolbox for taking knights apart.",
		{"metal": "steel", "haft": "ash", "trim": "steel", "variant": "lucerne", "haft_len": 1.25},
		{"stats": {"x_reach": 1.15}, "effects": {"armor_pierce": 0.3}})
	_w("sovereigns_gavel", "Sovereign's Gavel", "hammer", 4, "epic",
		"The ruling it hands down is final.",
		{"metal": "gold", "haft": "cloth_ivory", "trim": "silver", "gem": "holy", "variant": "gavel"})
	_w("stone_maul", "Stone Maul", "maul", 1, "common",
		"A Wall stone lashed to a post. Slow, crude, and it hits like the Wall.",
		{"metal": "stone", "haft": "oak", "trim": "leather", "variant": "stone"})
	_w("iron_maul", "Iron Maul", "maul", 2, "uncommon",
		"A block of iron on a banded haft. Breaks shields, bones and morale.",
		{"metal": "iron", "haft": "darkwood", "trim": "iron", "variant": "block"}, {"effects": {"guard_break": 1.6}})
	_w("glacier_hammer", "Glacier Hammer", "maul", 3, "rare",
		"An iceberg's heart in a silver cage. Frost spreads where it lands.",
		{"metal": "ice", "haft": "ash", "trim": "silver", "gem": "frost", "variant": "glacier"},
		{"affinity": "water", "dt": "frost", "effects": {"chill": 2.0}})
	_w("stormcaller_maul", "Stormcaller Maul", "maul", 4, "epic",
		"Lightning lives in the head and wants out.",
		{"metal": "darksteel", "haft": "darkwood", "trim": "gold", "gem": "storm", "variant": "storm"},
		{"dt": "magic"})
	_w("anvilfall", "Anvilfall", "maul", 5, "legendary",
		"A star-iron anvil on a silver haft. Lifting it is the first trial.",
		{"metal": "silver", "haft": "silver", "trim": "gold", "gem": "metal", "variant": "anvil"},
		{"affinity": "metal", "dt": "blunt", "stats": {"x_poise": 1.25, "x_damage": 1.08}, "effects": {"guard_break": 2.0}})

	# --- maces
	_w("knotted_cudgel", "Knotted Cudgel", "mace", 1, "common",
		"A branch with opinions.",
		{"metal": "oak", "haft": "oak", "variant": "cudgel"})
	_w("flanged_mace", "Flanged Mace", "mace", 2, "uncommon",
		"Seven steel flanges that turn armour into a problem for the wearer.",
		{"metal": "steel", "haft": "darkwood", "trim": "iron", "variant": "flanged"}, {"effects": {"armor_pierce": 0.3}})
	_w("morning_star", "Morning Star", "mace", 3, "rare",
		"A spiked iron ball on a stout haft. Wakes people up, briefly.",
		{"metal": "iron", "haft": "oak", "trim": "iron", "variant": "star"}, {"effects": {"bleed": 0.15}})
	_w("bloomcrusher", "Bloomcrusher", "mace", 4, "epic",
		"A stone bud wrapped in living vines. It blossoms on impact.",
		{"metal": "bark", "haft": "bark", "trim": "leaf", "gem": "life", "variant": "bloom"},
		{"affinity": "life", "dt": "magic", "effects": {"lifesteal": 0.08}})
	_w("gloommorn", "Gloommorn", "mace", 4, "epic",
		"Its spikes are shards of a night sky that broke.",
		{"metal": "obsidian", "haft": "darksteel", "trim": "darksteel", "gem": "shadow", "variant": "star"},
		{"affinity": "shadow", "dt": "shadow", "effects": {"armor_pierce": 0.3}})

	# --- polearms
	_w("hunting_spear", "Hunting Spear", "spear", 1, "common",
		"A leaf blade on an ash shaft. Keeps the teeth at a distance.",
		{"metal": "iron", "haft": "ash"})
	_w("boar_spear", "Boar Spear", "spear", 2, "uncommon",
		"Lugs below the blade stop a charging beast from running up the shaft.",
		{"metal": "steel", "haft": "oak", "trim": "iron", "variant": "boar"})
	_w("deepwater_trident", "Deepwater Trident", "spear", 4, "epic",
		"Three coral tines that drip seawater, even in the desert.",
		{"metal": "coral", "haft": "cloth_teal", "trim": "silver", "gem": "water", "variant": "trident"},
		{"affinity": "water", "dt": "frost", "effects": {"chill": 1.0}})
	_w("wyrmlance", "Wyrmlance", "spear", 4, "epic",
		"A barbed lance with a dragon's jaw for a socket. Its point smoulders.",
		{"metal": "darksteel", "haft": "scale_red", "trim": "gold", "gem": "dragon", "variant": "wyrm"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.3}})
	_w("wardens_halberd", "Warden's Halberd", "halberd", 2, "uncommon",
		"Axe, spike and hook on one pole. The gate wardens' answer to everything.",
		{"metal": "steel", "haft": "oak", "trim": "iron"}, {"effects": {"guard_break": 1.3}})
	_w("moonglaive", "Moonglaive", "halberd", 4, "epic",
		"A long crescent blade on a silver-bound pole. It cuts in wide, pale arcs.",
		{"metal": "silver", "haft": "darkwood", "trim": "silver", "gem": "frost", "variant": "glaive"}, {"effects": {"chill": 1.0}})

	# --- staves
	_w("apprentice_staff", "Apprentice Staff", "staff", 1, "common",
		"An ash staff with a chip of relic glass. Fizzles less than you'd think.",
		{"haft": "ash", "trim": "bronze", "gem": "relic", "variant": "plain"})
	_w("gnarled_oak_staff", "Gnarled Oak Staff", "staff", 2, "uncommon",
		"Cut from a Wallwood oak that grew around a stone. The stone hums.",
		{"haft": "oak", "trim": "leaf", "gem": "life", "variant": "gnarled"},
		{"affinity": "life", "spell": "bolt"})
	_w("staff_of_mirrors", "Staff of Mirrors", "staff", 3, "rare",
		"A silver rod crowned with floating facets that bend spells back on themselves.",
		{"haft": "silver", "trim": "gold", "gem": "metal", "variant": "facets"},
		{"affinity": "metal", "spell": "lance"})
	_w("tidecaller_staff", "Tidecaller Staff", "staff", 3, "rare",
		"Driftwood curled around a ball of still water that remembers the tide.",
		{"haft": "ash", "trim": "coral", "gem": "water", "variant": "curl"},
		{"affinity": "water", "dt": "frost", "spell": "bolt", "effects": {"chill": 1.5}})
	_w("staff_of_the_hollow_star", "Staff of the Hollow Star", "staff", 4, "epic",
		"A cage of obsidian claws holding a small, hungry dark.",
		{"haft": "obsidian", "trim": "darksteel", "gem": "shadow", "variant": "claws"},
		{"affinity": "shadow", "dt": "shadow", "spell": "nova", "effects": {"lifesteal": 0.08}})
	_w("emberwyrm_staff", "Emberwyrm Staff", "staff", 4, "epic",
		"A wyrm skull sleeps on top. Its eyes still open when you cast.",
		{"haft": "darkwood", "trim": "bronze", "gem": "dragon", "variant": "horns"},
		{"affinity": "dragon", "dt": "fire", "spell": "lance", "effects": {"burn": 0.25}})
	_w("wallwatchers_staff", "Wallwatcher's Staff", "staff", 5, "legendary",
		"An eye of relic glass in a gold halo. Whatever it looks at, it sees through.",
		{"haft": "darkwood", "trim": "gold", "gem": "relic", "variant": "halo"},
		{"dt": "magic", "spell": "nova", "stats": {"x_damage": 1.1}, "effects": {"armor_pierce": 0.5}})

	# --- wands
	_w("birch_wand", "Birch Wand", "wand", 1, "common",
		"White birch and a pinch of relic dust. Points the right way, mostly.",
		{"haft": "ash", "trim": "bronze", "gem": "relic"})
	_w("bone_wand", "Bone Wand", "wand", 2, "uncommon",
		"Carved from something's finger. Its owner does not want it back.",
		{"haft": "bone", "trim": "darksteel", "gem": "shadow", "variant": "bone"},
		{"affinity": "shadow", "dt": "shadow", "effects": {"lifesteal": 0.06}})
	_w("glimmer_wand", "Glimmer Wand", "wand", 3, "rare",
		"A spiral of glimmerglass that throws light like thrown knives.",
		{"haft": "darkwood", "trim": "silver", "gem": "relic", "variant": "spiral"})
	_w("coral_wand", "Coral Wand", "wand", 3, "rare",
		"Branching coral with a pearl of seawater at the tip.",
		{"haft": "coral", "trim": "silver", "gem": "water", "variant": "coral"},
		{"affinity": "water", "dt": "frost", "effects": {"chill": 1.0}})
	_w("cinder_wand", "Cinder Wand", "wand", 3, "rare",
		"A charred stick with an ember that never goes out.",
		{"haft": "darkwood", "trim": "bronze", "gem": "dragon", "variant": "cinder"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.3}})
	_w("thornwhisper", "Thornwhisper", "wand", 4, "epic",
		"A living briar. It whispers where to point.",
		{"haft": "bark", "trim": "leaf", "gem": "life", "variant": "thorn"},
		{"affinity": "life", "effects": {"lifesteal": 0.08}})
	_w("starfall_wand", "Starfall Wand", "wand", 5, "legendary",
		"Silver and gold around a captured star. Spells drop from it like meteors.",
		{"haft": "silver", "trim": "gold", "gem": "holy", "variant": "star"},
		{"affinity": "metal", "spell": "nova", "stats": {"x_damage": 1.08}, "effects": {"burn": 0.3}})

	# --- bows
	_w("hunters_shortbow", "Hunter's Shortbow", "bow", 1, "common",
		"Short, quick and forgiving. Perfect for the brush beyond the shafts.",
		{"haft": "yew", "trim": "leather", "length": 0.8})
	_w("yew_longbow", "Yew Longbow", "bow", 2, "uncommon",
		"Tall as its archer. Long draw, long reach.",
		{"haft": "yew", "trim": "leather_dark", "length": 1.2},
		{"stats": {"x_range": 1.25, "x_draw_time": 1.25, "x_damage": 1.1}})
	_w("steppe_recurve", "Steppe Recurve", "bow", 3, "rare",
		"Horn, sinew and wood, recurved at the tips. Fast to draw from horseback.",
		{"haft": "darkwood", "trim": "bone", "variant": "recurve"},
		{"stats": {"x_draw_time": 0.8}})
	_w("wyrmbone_bow", "Wyrmbone Bow", "bow", 4, "epic",
		"Two ribs of a young wyrm joined at a gold grip. Arrows leave it burning.",
		{"haft": "wyrmbone", "trim": "gold", "gem": "dragon", "variant": "recurve"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.3}})

	# --- crossbows (the most advanced weapon in the land)
	_w("light_crossbow", "Light Crossbow", "crossbow", 2, "uncommon",
		"A wooden tiller and a steel prod. Anyone can shoot it. Few can reload it fast.",
		{"haft": "oak", "metal": "steel", "trim": "iron"})
	_w("arbalest", "Arbalest", "crossbow", 3, "rare",
		"A heavy steel bow cranked by a windlass. Punches through shields.",
		{"haft": "darkwood", "metal": "wallsteel", "trim": "iron", "variant": "heavy"},
		{"stats": {"x_damage": 1.2, "x_reload_time": 1.3, "x_poise": 1.4}, "x_weight": 1.4, "effects": {"guard_break": 2.0}})
	_w("gatewatch_arbalest", "Gatewatch Arbalest", "crossbow", 4, "epic",
		"The Warden's Gate guards keep three. One went missing last winter.",
		{"haft": "darkwood", "metal": "darksteel", "trim": "gold", "gem": "relic", "variant": "heavy"},
		{"stats": {"x_damage": 1.15, "x_reload_time": 1.15}, "x_weight": 1.3, "effects": {"armor_pierce": 0.35}})


	# --- top picks: a legendary for every family that lacked one, so any
	# fighting style can be played at the top end. Each has its own trick.
	_w("widows_kiss", "Widow's Kiss", "dagger", 5, "legendary",
		"A black needle with a crimson grip. The first cut is a promise; the rest keep it.",
		{"metal": "obsidian", "grip": "cloth_crimson", "guard": "gold", "gem": "blood", "variant": "fang"},
		{"stats": {"x_crit_chance": 1.3}, "effects": {"bleed": 0.2, "lifesteal": 0.05}})
	_w("dawnwind_saber", "Dawnwind Saber", "saber", 5, "legendary",
		"Forged on the far side at first light. It cuts before the wind it makes arrives.",
		{"metal": "silver", "grip": "cloth_ivory", "guard": "gold", "pommel": "gold", "gem": "holy", "curve": 0.12, "variant": "scimitar"},
		{"effects": {"bleed": 0.25}})
	_w("emberbite", "Emberbite", "axe", 5, "legendary",
		"A bearded axe quenched in a dragon's last breath. The bite keeps burning.",
		{"metal": "darksteel", "haft": "darkwood", "trim": "gold", "gem": "dragon", "variant": "bearded"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.35, "guard_break": 1.3}})
	_w("worldsplitter", "Worldsplitter", "greataxe", 5, "legendary",
		"The crescent that finally split a stone of the Wall. The stone is in the Emberforge, in two pieces.",
		{"metal": "wallsteel", "haft": "darkwood", "trim": "gold", "gem": "relic", "variant": "crescent"},
		{"stats": {"x_poise": 1.2}, "effects": {"guard_break": 2.0, "armor_pierce": 0.3}})
	_w("thunderclap", "Thunderclap", "hammer", 5, "legendary",
		"Silver and storm-glass. You feel each blow in your teeth from across the plaza.",
		{"metal": "silver", "haft": "darkwood", "trim": "gold", "gem": "storm", "variant": "war"},
		{"dt": "magic", "stats": {"x_attack_speed": 1.06}, "effects": {"guard_break": 1.6, "armor_pierce": 0.25}})
	_w("dawnbringer", "Dawnbringer", "mace", 5, "legendary",
		"Gold flanges around a coal of morning. Each blow gives a little light back to its bearer.",
		{"metal": "gold", "haft": "cloth_ivory", "trim": "silver", "gem": "holy", "variant": "flanged"},
		{"dt": "magic", "stats": {"x_damage": 1.05}, "effects": {"lifesteal": 0.1, "armor_pierce": 0.2}})
	_w("skypiercer", "Skypiercer", "spear", 5, "legendary",
		"A silver leaf on a black shaft. Thrown once at a dragon; the dragon stayed down.",
		{"metal": "silver", "haft": "darkwood", "trim": "gold", "gem": "frost", "variant": "boar"},
		{"effects": {"armor_pierce": 0.45, "chill": 0.8}})
	_w("oathkeeper", "Oathkeeper", "halberd", 5, "legendary",
		"The first Warden's halberd. Its hook has pulled more knights down than any rope.",
		{"metal": "wallsteel", "haft": "darkwood", "trim": "gold", "gem": "metal"},
		{"affinity": "metal", "effects": {"guard_break": 1.6, "bleed": 0.2}})
	_w("stormstring", "Stormstring", "bow", 5, "legendary",
		"Strung with a thread of lightning. Arrows arrive before the thunder.",
		{"haft": "darkwood", "trim": "gold", "gem": "storm", "variant": "recurve", "length": 1.05},
		{"stats": {"x_draw_time": 0.85, "x_projectile_speed": 1.3}, "effects": {"armor_pierce": 0.3}})
	_w("dragonmaw", "Dragonmaw", "crossbow", 5, "legendary",
		"A heavy arbalest with a wyrm's jaw for a prod. Its bolts land already burning.",
		{"haft": "darkwood", "metal": "darksteel", "trim": "gold", "gem": "dragon", "variant": "heavy"},
		{"affinity": "dragon", "dt": "fire", "stats": {"x_damage": 1.1, "x_reload_time": 1.1}, "x_weight": 1.3, "effects": {"burn": 0.3, "armor_pierce": 0.3}})

	# --- made to order: the outpost's masters sell these to proven customers
	# (ShopCatalog.RANKS). The epics also drop; the "smith" ones never do.
	_w("gatewarden_gladius", "Gatewarden Gladius", "shortsword", 3, "rare",
		"Short, broad and quick. Made for fighting with your back against the Gate.",
		{"metal": "wallsteel", "grip": "leather_red", "guard": "bronze", "pommel": "bronze", "width": 1.2},
		{"effects": {"armor_pierce": 0.2}})
	_w("stormcut_saber", "Stormcut Saber", "saber", 4, "epic",
		"Quenched in a thunderhead. The air parts a moment before the edge arrives.",
		{"metal": "wallsteel", "grip": "cloth_midnight", "guard": "silver", "gem": "storm", "curve": 0.1, "variant": "knucklebow"},
		{"dt": "magic", "effects": {"bleed": 0.2}})
	_w("cinderwake", "Cinderwake", "falchion", 4, "epic",
		"Leaves a line of sparks behind every cut, and a longer one behind every miss.",
		{"metal": "darksteel", "grip": "leather_dark", "guard": "gold", "gem": "dragon", "variant": "ember"},
		{"affinity": "dragon", "dt": "fire", "effects": {"burn": 0.35}})
	_w("nightreaver", "Nightreaver", "greatblade", 4, "epic",
		"One edge, one purpose, and a finish that swallows lantern light.",
		{"metal": "obsidian", "grip": "cloth_violet", "guard": "darksteel", "gem": "shadow", "curve": 0.12},
		{"affinity": "shadow", "dt": "shadow", "effects": {"lifesteal": 0.06}})
	_w("reavers_axe", "Reaver's Axe", "axe", 4, "epic",
		"Holt copied it from one pulled out of the Gate. The original owner has not asked for it.",
		{"metal": "wallsteel", "haft": "darkwood", "trim": "gold", "gem": "blood", "variant": "bearded"},
		{"effects": {"bleed": 0.3, "guard_break": 1.4}})
	_w("wallsong", "Wallsong", "shortsword", 5, "legendary",
		"Folded from a nail of the First Gate. Rest it against the Wall and both of them hum.",
		{"metal": "silver", "grip": "cloth_midnight", "guard": "gold", "pommel": "gold", "gem": "relic", "width": 1.1},
		{"smith": true, "dt": "magic", "stats": {"x_crit_chance": 1.5}, "effects": {"armor_pierce": 0.3}})
	_w("holts_masterwork", "Holt's Masterwork", "longsword", 5, "legendary",
		"No gem, no curse, no legend. Just the best sword Holt will ever make, and he knows it.",
		{"metal": "wallsteel", "grip": "leather_dark", "guard": "gold", "pommel": "gold", "section": "fuller", "pommel_style": "wheel", "length": 1.08},
		{"smith": true, "stats": {"x_attack_speed": 1.05}, "effects": {"bleed": 0.2, "guard_break": 1.4}})
	_w("embermaw_maul", "Embermaw", "maul", 5, "legendary",
		"The first heart of the Emberforge, hafted when they built the second. Still lit.",
		{"metal": "darksteel", "haft": "darkwood", "trim": "gold", "gem": "dragon", "variant": "storm"},
		{"smith": true, "affinity": "dragon", "dt": "fire", "effects": {"burn": 0.2, "guard_break": 1.6}})
	_w("greywing", "Greywing", "bow", 5, "legendary",
		"Wenna's own bow, the one over the door. She says her shoulder is done with it.",
		{"haft": "yew", "trim": "silver", "gem": "frost", "variant": "recurve", "length": 1.15},
		{"smith": true, "stats": {"x_range": 1.2}, "effects": {"chill": 0.8, "bleed": 0.15}})
	_w("vells_last_rune", "Vell's Last Rune", "staff", 5, "legendary",
		"Vell carved one rune a year for forty years, then stopped. This is why.",
		{"haft": "silver", "trim": "gold", "gem": "storm", "variant": "facets"},
		{"smith": true, "spell": "lance", "effects": {"armor_pierce": 0.4, "chill": 0.8}})

	# --- hidden in the crypts of the seven castles beyond the Wall, one in each
	# (scripts/beyond/castle_secret.gd). Never dropped, never sold.
	_w("vels_last_dawn", "Vel's Last Dawn", "longsword", 5, "legendary",
		"The last king of Caer Vel held the gate alone with it until morning. Morning is still in the blade.",
		{"metal": "gleam_holy", "grip": "cloth_crimson", "guard": "gold", "pommel": "gold", "gem": "holy", "section": "fuller", "variant": "winged", "length": 1.12},
		{"hidden": true, "affinity": "metal", "dt": "magic", "stats": {"x_damage": 1.05}, "effects": {"lifesteal": 0.08, "guard_break": 1.5}})
	_w("merekings_trident", "Mereking's Trident", "spear", 5, "legendary",
		"The lord of Hollowmere drowned his own halls to keep it. The water never quite let go.",
		{"metal": "gleam_water", "haft": "darkwood", "trim": "silver", "gem": "water", "variant": "trident", "length": 1.08},
		{"hidden": true, "affinity": "water", "dt": "frost", "stats": {"x_poise": 1.15}, "effects": {"chill": 1.2, "bleed": 0.25}})
	_w("eventide", "Eventide", "greatsword", 5, "legendary",
		"Duskhold was named for the hour it was drawn. Lanterns lean toward it, then go out.",
		{"metal": "gleam_shadow", "grip": "cloth_violet", "guard": "obsidian", "pommel": "gold", "gem": "shadow", "variant": "flame", "length": 1.1},
		{"hidden": true, "affinity": "shadow", "dt": "shadow", "stats": {"x_crit_chance": 1.4}, "effects": {"bleed": 0.3, "lifesteal": 0.06}})
	_w("briar_vigil", "Briar Vigil", "bow", 5, "legendary",
		"Cut from the rose that swallowed Thornwatch. It has been waiting for something to cross the meadow.",
		{"haft": "bark", "trim": "gold", "gem": "life", "variant": "recurve", "length": 1.12},
		{"hidden": true, "affinity": "life", "stats": {"x_range": 1.15, "x_damage": 1.06}, "effects": {"bleed": 0.35, "armor_pierce": 0.25}})
	_w("winters_jaw", "Winter's Jaw", "greataxe", 5, "legendary",
		"Two crescents of ice older than the mountain. Frostfang was built around it, not the other way about.",
		{"metal": "ice", "haft": "darkwood", "trim": "silver", "gem": "frost", "variant": "double"},
		{"hidden": true, "affinity": "water", "dt": "frost", "stats": {"x_poise": 1.2}, "effects": {"chill": 1.6, "guard_break": 1.8}})
	_w("eye_of_the_sun_king", "Eye of the Sun King", "staff", 5, "legendary",
		"The Sunscar was green once. The king looked at it through this.",
		{"haft": "gold", "trim": "gold", "gem": "holy", "variant": "halo", "length": 1.08},
		{"hidden": true, "affinity": "dragon", "dt": "fire", "spell": "lance", "effects": {"burn": 0.2, "armor_pierce": 0.2}})

	_w("last_gale", "The Last Gale", "longsword", 5, "legendary",
		"The keepers of Windhallow swore to hold the edge of the world until the wind dropped. It never has.",
		{"metal": "gleam_water", "grip": "cloth_midnight", "guard": "silver", "pommel": "silver", "gem": "storm", "section": "fuller", "variant": "winged", "length": 1.12},
		{"hidden": true, "affinity": "water", "dt": "magic", "stats": {"x_crit_chance": 1.25}, "effects": {"armor_pierce": 0.25, "chill": 0.8}})

	# --- given at the end of the three towns' stories (scripts/quests/towns/)
	_w("merrows_rope", "Merrow's Rope", "bow", 4, "epic",
		"Strung with the rope of a bell that once called something enormous. It doesn't sing. Nothing it hits ever hears it coming.",
		{"haft": "ash", "trim": "bronze", "variant": "recurve", "length": 1.18},
		{"hidden": true, "affinity": "life", "stats": {"x_range": 1.2, "x_crit_chance": 1.35}, "effects": {"armor_pierce": 0.2, "bleed": 0.15}})
	_w("the_snuffer", "The Snuffer", "halberd", 5, "legendary",
		"For three hundred years it put out every flame in Candlewake but one. It carries that one now.",
		{"metal": "darksteel", "haft": "iron", "trim": "bronze", "gem": "dragon", "variant": "glaive"},
		{"hidden": true, "affinity": "dragon", "dt": "fire", "stats": {"x_poise": 1.1}, "effects": {"burn": 0.25, "lifesteal": 0.05}})
	_w("the_kedge", "The Kedge", "maul", 5, "legendary",
		"The small anchor off the Patience. You throw it ahead of you and haul yourself after it. That's also how to use it on people.",
		{"metal": "iron", "haft": "iron", "trim": "bronze", "gem": "water", "variant": "iron"},
		{"hidden": true, "affinity": "water", "dt": "blunt", "stats": {"x_poise": 1.25}, "effects": {"guard_break": 2.0, "chill": 0.6}})
	_w("mothers_heart", "The Mother's Heart", "maul", 5, "legendary",
		"A seed out of the Leafmother's breast, shut in a fist of her roots. It beats, slowly. She let you take it, and you will never be sure why.",
		{"metal": "bark", "haft": "bark", "trim": "bark", "gem": "dragon", "variant": "iron"},
		{"hidden": true, "affinity": "life", "dt": "blunt", "stats": {"x_poise": 1.2}, "effects": {"rootburst": 0.4, "lifesteal": 0.04}})
	_w("first_crescent", "The First Crescent", "greataxe", 5, "legendary",
		"A horn of the thing that never hatched, grown almost into a ring. The splinter in the middle touches nothing. Let go of it, and for a moment it forgets to fall.",
		{"metal": "silver", "haft": "darkwood", "trim": "silver", "gem": "frost", "variant": "crescent"},
		{"hidden": true, "affinity": "frost", "dt": "slash", "stats": {"x_poise": 1.1}, "effects": {"moonfall": 0.5, "armor_pierce": 0.15}})

static func _shields() -> void:
	_w("buckler", "Buckler", "shield", 1, "common",
		"A fist-sized steel disc for knocking blows aside.",
		{"metal": "iron", "trim": "iron", "variant": "buckler"}, {"stats": {"block_reduction": 0.55}, "x_weight": 0.5})
	_w("painted_roundshield", "Painted Roundshield", "shield", 1, "common",
		"Planks, an iron boss and somebody's colours, half scraped off.",
		{"metal": "oak", "trim": "iron", "paint": "cloth_crimson", "variant": "round"})
	_w("heater_shield", "Heater Shield", "shield", 2, "uncommon",
		"The classic knight's shield, faced with leather over linden.",
		{"metal": "steel", "trim": "steel", "paint": "cloth_midnight", "variant": "heater"})
	_w("wardens_kite_shield", "Warden's Kite Shield", "shield", 3, "rare",
		"Long enough to cover the legs. Carries the crimson tower of the gate wardens.",
		{"metal": "wallsteel", "trim": "gold", "paint": "cloth_crimson", "variant": "kite"})
	_w("wallstone_tower_shield", "Wallstone Tower Shield", "shield", 4, "epic",
		"A slab you can hide behind. The face is a sliver of the Wall itself.",
		{"metal": "darksteel", "trim": "iron", "paint": "stone", "variant": "tower"},
		{"stats": {"block_reduction": 0.92, "x_attack_speed": 0.8}, "x_weight": 2.0})
	_w("aegis_of_the_argent", "Aegis of the Argent", "shield", 5, "legendary",
		"A mirror-bright round shield with a sunburst in gold. Spells skid off it.",
		{"metal": "silver", "trim": "gold", "paint": "gold", "gem": "metal", "variant": "aegis"},
		{"affinity": "metal", "stats": {"block_reduction": 0.9}})


# --- armour -------------------------------------------------------------------

## Armour sets. Each makes a head, chest, hands, legs and feet piece.
## look: materials and shape choices for ArmorBuilder.
const ARMOR_SETS := [
	{"id": "traveler", "name": "Traveller's", "tier": 1, "rarity": "common", "weight": "light", "affinity": "",
		"res": {}, "look": {"style": "leather", "base": "leather", "trim": "leather_dark", "cloth": "cloth_brown", "helm": "hood"},
		"names": ["Traveller's Hood", "Traveller's Jerkin", "Traveller's Gloves", "Traveller's Leggings", "Traveller's Boots"],
		"desc": "Oiled leather and wool, patched on the climb up. Better than nothing, just."},
	{"id": "outrider", "name": "Outrider's", "tier": 2, "rarity": "uncommon", "weight": "medium", "affinity": "",
		"res": {"pierce": 0.05}, "look": {"style": "chain", "base": "chain", "trim": "leather", "plate": "iron", "cloth": "cloth_brown", "helm": "nasal"},
		"names": ["Outrider's Nasal Helm", "Outrider's Hauberk", "Outrider's Mitts", "Outrider's Chausses", "Outrider's Boots"],
		"desc": "Riveted mail over a padded coat. Standard kit for scouts who come back."},
	{"id": "wallwarden", "name": "Wallwarden", "tier": 3, "rarity": "rare", "weight": "heavy", "affinity": "",
		"res": {"slash": 0.08, "blunt": 0.04}, "look": {"style": "plate", "base": "steel", "trim": "gold", "cloth": "cloth_crimson", "helm": "great"},
		"names": ["Wallwarden Greathelm", "Wallwarden Cuirass", "Wallwarden Gauntlets", "Wallwarden Greaves", "Wallwarden Sabatons"],
		"desc": "Full plate of the gate wardens, crimson-sashed. Heavy, loud and very hard to argue with."},
	{"id": "voidweave", "name": "Voidweave", "tier": 4, "rarity": "epic", "weight": "medium", "affinity": "shadow",
		"res": {"shadow": 0.2, "magic": 0.08}, "look": {"style": "plate", "base": "obsidian", "trim": "darksteel", "cloth": "cloth_violet", "glow": "shadow", "helm": "cowl"},
		"names": ["Voidweave Cowl", "Voidweave Carapace", "Voidweave Grasps", "Voidweave Legguards", "Voidweave Treads"],
		"desc": "Obsidian plates stitched with thread spun from the dark between stars. Light slides off it."},
	{"id": "thornbark", "name": "Thornbark", "tier": 4, "rarity": "epic", "weight": "medium", "affinity": "life",
		"res": {"magic": 0.12, "frost": 0.05}, "look": {"style": "bark", "base": "bark", "trim": "leaf", "cloth": "cloth_green", "glow": "life", "helm": "antler"},
		"names": ["Thornbark Antlercrown", "Thornbark Heartplate", "Thornbark Bracers", "Thornbark Legwraps", "Thornbark Rootboots"],
		"desc": "Living bark coaxed into armour. It heals its own cuts, and sometimes flowers."},
	{"id": "argent_bastion", "name": "Argent Bastion", "tier": 4, "rarity": "epic", "weight": "heavy", "affinity": "metal",
		"res": {"slash": 0.1, "pierce": 0.1, "magic": 0.05}, "look": {"style": "plate", "base": "silver", "trim": "gold", "cloth": "cloth_midnight", "glow": "metal", "helm": "winged"},
		"names": ["Argent Winged Helm", "Argent Bastion Plate", "Argent Gauntlets", "Argent Cuisses", "Argent Sabatons"],
		"desc": "Mirror-polished silver plate edged in gold. You will be seen. That is the point."},
	{"id": "tidescale", "name": "Tidescale", "tier": 4, "rarity": "epic", "weight": "medium", "affinity": "water",
		"res": {"frost": 0.2, "fire": 0.08}, "look": {"style": "scale", "base": "scale_teal", "trim": "silver", "cloth": "cloth_teal", "glow": "water", "helm": "fin"},
		"names": ["Tidescale Finhelm", "Tidescale Hauberk", "Tidescale Gloves", "Tidescale Greaves", "Tidescale Boots"],
		"desc": "Overlapping scales that ripple like a shoal. Always cool, always slightly damp."},
	{"id": "wyrmscale", "name": "Wyrmscale", "tier": 4, "rarity": "epic", "weight": "heavy", "affinity": "dragon",
		"res": {"fire": 0.25, "slash": 0.05}, "look": {"style": "scale", "base": "scale_red", "trim": "bronze", "cloth": "leather_red", "glow": "dragon", "helm": "horned"},
		"names": ["Wyrmscale Horned Helm", "Wyrmscale Breastplate", "Wyrmscale Talons", "Wyrmscale Greaves", "Wyrmscale Clawboots"],
		"desc": "Shed scales of a living wyrm, riveted to blackened steel. Warm to the touch."},
	{"id": "sunforged", "name": "Sunforged", "tier": 5, "rarity": "legendary", "weight": "heavy", "affinity": "",
		"res": {"slash": 0.1, "blunt": 0.1, "pierce": 0.1, "magic": 0.1, "fire": 0.1, "frost": 0.1, "shadow": 0.1},
		"look": {"style": "plate", "base": "gold", "trim": "cloth_ivory", "plate": "gold", "cloth": "cloth_ivory", "glow": "holy", "helm": "crown"},
		"names": ["Sunforged Crown-Helm", "Sunforged Aegis Plate", "Sunforged Gauntlets", "Sunforged Greaves", "Sunforged Sabatons"],
		"desc": "Said to be forged at dawn on the far side, from light that never reached the outpost."},
	# --- Dec 18: stranger things.
	{"id": "pilgrim", "name": "Ashen Pilgrim's", "tier": 1, "rarity": "uncommon", "weight": "light", "affinity": "",
		"res": {"fire": 0.05}, "look": {"style": "leather", "base": "cloth_brown", "trim": "cloth_ivory", "cloth": "cloth_brown", "helm": "veil"},
		"names": ["Ashen Pilgrim's Veil", "Ashen Pilgrim's Wraps", "Ashen Pilgrim's Handwraps", "Ashen Pilgrim's Leggings", "Ashen Pilgrim's Sandals"],
		"desc": "Grey wool from people who walk toward the Wall and are not asked why. The veil is so it cannot learn your face."},
	{"id": "crowfoot", "name": "Crowfoot", "tier": 2, "rarity": "uncommon", "weight": "light", "affinity": "",
		"res": {"frost": 0.06, "pierce": 0.03}, "look": {"style": "leather", "base": "leather_dark", "trim": "bone", "plate": "leather", "cloth": "cloth_midnight", "helm": "beak"},
		"names": ["Crowfoot Beak", "Crowfoot Coat", "Crowfoot Gloves", "Crowfoot Breeches", "Crowfoot Boots"],
		"desc": "Corpse-finders wear it. The beak is stuffed with mint and something that is not mint."},
	{"id": "gravewatch", "name": "Gravewatch", "tier": 2, "rarity": "rare", "weight": "medium", "affinity": "",
		"res": {"shadow": 0.08}, "look": {"style": "chain", "base": "chain", "trim": "rust", "plate": "bone", "cloth": "cloth_midnight", "helm": "mask"},
		"names": ["Gravewatch Mask", "Gravewatch Hauberk", "Gravewatch Mitts", "Gravewatch Chausses", "Gravewatch Treads"],
		"desc": "The night shift among the old graves. Everyone gets the same face, so nobody is missed."},
	{"id": "bogiron", "name": "Bogiron", "tier": 2, "rarity": "uncommon", "weight": "heavy", "affinity": "",
		"res": {"blunt": 0.06}, "look": {"style": "plate", "base": "rust", "trim": "bronze", "cloth": "cloth_green", "helm": "great"},
		"names": ["Bogiron Bucket", "Bogiron Plate", "Bogiron Fists", "Bogiron Greaves", "Bogiron Stompers"],
		"desc": "Dug out of the Mirefen with the last owner still arguing. It has been hammered straight, mostly."},
	{"id": "listener", "name": "Listener's", "tier": 3, "rarity": "rare", "weight": "light", "affinity": "",
		"res": {"magic": 0.1, "shadow": 0.06}, "look": {"style": "leather", "base": "cloth_ivory", "trim": "silver", "plate": "cloth_ivory", "cloth": "cloth_violet", "helm": "veil"},
		"names": ["Listener's Shroud", "Listener's Robe", "Listener's Sleeves", "Listener's Skirts", "Listener's Slippers"],
		"desc": "They put an ear to the Wall at dusk and write down what they hear. None of the books have been opened."},
	{"id": "tollkeeper", "name": "Tollkeeper's", "tier": 3, "rarity": "rare", "weight": "medium", "affinity": "",
		"res": {"slash": 0.06, "pierce": 0.04}, "look": {"style": "scale", "base": "bronze", "trim": "gold", "plate": "bronze", "cloth": "cloth_teal", "helm": "mask"},
		"names": ["Tollkeeper's Visage", "Tollkeeper's Scales", "Tollkeeper's Cuffs", "Tollkeeper's Tassets", "Tollkeeper's Boots"],
		"desc": "A bronze face that has taken payment at sixteen doors. The mouth was never cut, so it cannot give change."},
	{"id": "stormcrag", "name": "Stormcrag", "tier": 4, "rarity": "epic", "weight": "heavy", "affinity": "",
		"res": {"frost": 0.12, "blunt": 0.1}, "look": {"style": "plate", "base": "wallsteel", "trim": "bronze", "cloth": "cloth_midnight", "glow": "storm", "helm": "horned"},
		"names": ["Stormcrag Horns", "Stormcrag Breastplate", "Stormcrag Grips", "Stormcrag Cuisses", "Stormcrag Sabatons"],
		"desc": "Highland plate, struck by lightning once a year on purpose. It hums before rain."},
	{"id": "hollow_choir", "name": "Hollow Choir", "tier": 5, "rarity": "legendary", "weight": "medium", "affinity": "",
		"res": {"shadow": 0.2, "magic": 0.15, "slash": 0.06}, "look": {"style": "plate", "base": "obsidian", "trim": "silver", "plate": "bone", "cloth": "cloth_ivory", "glow": "relic", "helm": "mask"},
		"names": ["Hollow Choir Face", "Hollow Choir Cuirass", "Hollow Choir Hands", "Hollow Choir Greaves", "Hollow Choir Steps"],
		"desc": "Thirteen suits were made for thirteen singers. The song was for something on the far side. It is said to have hummed along."},
	# --- given by the towns beyond the Wall for seeing their stories through
	# (scripts/quests/towns/). Hidden: never dropped, never sold.
	{"id": "hushweave", "name": "Hushweave", "tier": 3, "rarity": "rare", "weight": "light", "affinity": "", "hidden": true,
		"res": {"shadow": 0.12, "slash": 0.06}, "look": {"style": "leather", "base": "leather", "trim": "bark", "cloth": "cloth_green", "helm": "hood"},
		"names": ["Hushweave Hat", "Hushweave Coat", "Hushweave Mitts", "Hushweave Leggings", "Hushweave Soles"],
		"desc": "Sedge, felt and willow leaf, woven in Stillreed. There is no metal on it anywhere, and it makes less noise than you do."},
	{"id": "wakeglass", "name": "Wakeglass", "tier": 4, "rarity": "epic", "weight": "heavy", "affinity": "", "hidden": true,
		"res": {"fire": 0.18, "shadow": 0.16, "blunt": 0.05}, "look": {"style": "plate", "base": "obsidian", "trim": "gold", "cloth": "cloth_crimson", "glow": "fire", "helm": "crown"},
		"names": ["Wakeglass Crown", "Wakeglass Cuirass", "Wakeglass Gauntlets", "Wakeglass Greaves", "Wakeglass Sabatons"],
		"desc": "Black plates fired in the kilns of Candlewake and drowned in amber glaze. The candles were lit from the Long Candle. They do not get shorter."},
	{"id": "reefbound", "name": "Reefbound", "tier": 4, "rarity": "epic", "weight": "medium", "affinity": "", "hidden": true,
		"res": {"frost": 0.15, "pierce": 0.08, "slash": 0.06}, "look": {"style": "leather", "base": "leather", "trim": "bronze", "cloth": "cloth_ivory", "glow": "water", "helm": "hat"},
		"names": ["Reefbound Tricorne", "Reefbound Hullplate", "Reefbound Gauntlets", "Reefbound Breeches", "Reefbound Seaboots"],
		"desc": "Ship's planking, a good sail and somebody's hat, put together by the crews of Nevertide. The coral is still growing. It likes you."},
]


static func _armor_sets() -> void:
	for s in ARMOR_SETS:
		var set_def: Dictionary = s
		var wc: Dictionary = WEIGHT_CLASS[set_def.weight]
		var total: float = ARMOR_BY_TIER[set_def.tier] * float(wc.armor) * RARITY_MULT[set_def.rarity]
		for i in ARMOR_SLOTS.size():
			var slot: String = ARMOR_SLOTS[i]
			var share: float = ARMOR_SHARE[slot]
			var it := {
				"id": "%s_%s" % [set_def.id, slot], "name": set_def.names[i], "kind": "armor", "slot": slot,
				"rarity": set_def.rarity, "tier": set_def.tier, "weapon_type": "", "moveset": "",
				"two_handed": false, "damage_type": "", "class_affinity": set_def.affinity,
				"stats": {"armor": roundf(total * share), "poise": roundf(float(wc.poise) * share * 5.0),
					"move_speed": snappedf(float(wc.speed) * share * 5.0, 0.001)},
				"resistances": set_def.res.duplicate(),
				"set": set_def.id, "set_name": set_def.name, "armor_weight": set_def.weight,
				"weight": snappedf(float(wc.w) * share * 5.0, 0.1),
				"value": int(TIER_VALUE[set_def.tier] * RARITY_VALUE[set_def.rarity] * (0.6 + share * 2.0)),
				"description": set_def.desc, "model": set_def.look,
			}
			if set_def.get("hidden", false):
				it["hidden"] = true
			if set_def.has("icon_of"):
				it["icon_of"] = "%s_%s" % [set_def.icon_of, slot]
			_add(it)
