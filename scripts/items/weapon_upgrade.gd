extends RefCounted
## Weapon upgrades at the Emberforge: +1 to +5, paid in coin, ore and a part
## cut from particular monsters. Every weapon has its own recipe.
##
##   const WeaponUpgrade := preload("res://scripts/items/weapon_upgrade.gd")
##   WeaponUpgrade.needs(id)      -> {gold, items: [{id, count}]} for the next level ({} at +5)
##   WeaponUpgrade.owned()        -> [{id, slot, bag}] weapons worn or in the pack
##   WeaponUpgrade.upgrade(entry) -> "" or why not
##   WeaponUpgrade.sources(id)    -> [{name, where, chance, boss}] who drops a material
##
## An upgraded weapon is its own item id, "<id>+<level>" (ItemCatalog.get_item
## works out stats, name and looks from it), so saves, stash, loot bags and
## grudges carry the level with no extra data, and old saves load as they are.

const MAX_LEVEL := 5
## Coin per level, as a share of the weapon's own value. All five come to 2.3x.
const GOLD_SHARE := [0.15, 0.25, 0.4, 0.6, 0.9]
const GOLD_MIN := 5
## Common ore per level (+1 from tier 3, +2 at tier 5) and fine ore.
const ORE_BASE := [2, 2, 3, 3, 4]
const ORE_FINE := [0, 0, 1, 1, 2]
## Monster parts per level: plentiful parts (catalogue chance 0.5 and up) and
## scarce ones. Both work out to roughly 50 kills of that monster for +5.
const PART_COMMON := [2, 3, 4, 5, 6]
const PART_SCARCE := [1, 1, 2, 2, 3]

## Common and fine ore by the weapon's nature.
const ORE_LINES := {
	"fire": [&"cinder_ore", &"slag_core"], "shadow": [&"obsidian_chunk", &"revenant_steel"],
	"magic": [&"iron_ore", &"silver_ingot"], "frost": [&"iron_ore", &"silver_ingot"],
	"": [&"iron_ore", &"revenant_steel"],
}

## weapon id -> the monster part it wants. Near regions for plain weapons,
## far ones for the great ones, and always something that suits the weapon.
const PARTS := {
	# daggers
	"skinning_knife": &"boar_hide", "rondel_dagger": &"bat_fang", "parrying_dagger": &"thorn_tusk",
	"ghostfang": &"hollow_fang", "widows_kiss": &"weaver_eye",
	# swords
	"rusted_shortsword": &"briar_pelt", "wardens_shortsword": &"thornkin_twig", "gatewarden_gladius": &"sandscale_hide",
	"wallsong": &"runestone", "arming_sword": &"stonehorn", "climbers_bastard_sword": &"ram_wool",
	"wallsteel_longsword": &"gryphon_talon", "argent_oath": &"prism_antler", "edge_of_the_hollow": &"hollow_fang",
	"holts_masterwork": &"crag_moss",
	# sabers, rapiers, falchions
	"cavalry_saber": &"gryphon_feather", "verdant_thornblade": &"barkplate", "sunscar_scimitar": &"sandscale_hide",
	"stormcut_saber": &"stormhorn", "dawnwind_saber": &"gryphon_talon", "duelists_rapier": &"stinger_venom",
	"silverthorn": &"thorn_tusk", "butchers_falchion": &"bear_claw", "ember_cleaver": &"ember_hide",
	"cinderwake": &"imp_horn",
	# greatswords
	"iron_greatsword": &"mossback_scute", "highland_claymore": &"aurochs_hide", "flamberge": &"mantis_blade",
	"tidebreaker": &"wyrm_scale", "glasswind_greatblade": &"shimmer_hide", "nightreaver": &"stalker_pelt",
	"wyrmfang": &"ember_hide",
	# axes
	"woodsmans_hatchet": &"thornkin_twig", "bearded_axe": &"rimefang_tooth", "twinbit_axe": &"carver_mandible",
	"reavers_axe": &"troll_tusk", "emberbite": &"wraith_ash", "headsmans_greataxe": &"bear_claw",
	"wallbreaker": &"runestone", "worldsplitter": &"stonehorn",
	# hammers and mauls
	"smiths_hammer": &"mossback_scute", "war_hammer": &"crab_shell", "runehammer": &"runestone",
	"lucerne_hammer": &"basilisk_scale", "sovereigns_gavel": &"prism_antler", "thunderclap": &"stormhorn",
	"stone_maul": &"crag_moss", "iron_maul": &"centipede_plate", "glacier_hammer": &"rime_pelt",
	"the_kedge": &"crab_shell", "mothers_heart": &"heartwood", "first_crescent": &"moonshell_plate", "stormcaller_maul": &"stormhorn", "anvilfall": &"glass_scute", "embermaw_maul": &"slag_core",
	# maces
	"knotted_cudgel": &"barkplate", "flanged_mace": &"chitin_plate", "morning_star": &"thorn_tusk",
	"bloomcrusher": &"spore_sac", "gloommorn": &"gloomsilk", "dawnbringer": &"prism_dust",
	# polearms
	"hunting_spear": &"boar_hide", "boar_spear": &"thorn_tusk", "deepwater_trident": &"serpent_scale",
	"the_snuffer": &"ember_hide", "wyrmlance": &"ember_hide", "skypiercer": &"gryphon_feather", "wardens_halberd": &"bramble_pelt",
	"moonglaive": &"dusk_membrane", "oathkeeper": &"aurochs_hide",
	# staves
	"apprentice_staff": &"glowmoss", "gnarled_oak_staff": &"glowcap", "staff_of_mirrors": &"shimmer_shard",
	"tidecaller_staff": &"bog_jelly", "staff_of_the_hollow_star": &"weaver_eye", "emberwyrm_staff": &"imp_horn",
	"wallwatchers_staff": &"lurker_eye", "vells_last_rune": &"runestone",
	# wands
	"birch_wand": &"meadow_bloom", "bone_wand": &"strider_leg", "glimmer_wand": &"prism_dust",
	"coral_wand": &"serpent_scale", "cinder_wand": &"ember_shard", "thornwhisper": &"spore_sac",
	"starfall_wand": &"wisp_dust",
	# bows and crossbows
	"hunters_shortbow": &"briar_pelt", "yew_longbow": &"dusk_membrane", "steppe_recurve": &"carrion_feather",
	"merrows_rope": &"gloomsilk", "wyrmbone_bow": &"imp_horn", "stormstring": &"stormhorn", "greywing": &"gryphon_feather",
	"light_crossbow": &"gloomsilk", "arbalest": &"chitin_plate", "gatewatch_arbalest": &"carver_mandible",
	"dragonmaw": &"ember_hide",
	# hidden in the castles
	"vels_last_dawn": &"gryphon_feather", "last_gale": &"gryphon_feather", "merekings_trident": &"serpent_scale", "eventide": &"gloomsilk",
	"briar_vigil": &"thorn_tusk", "winters_jaw": &"rime_pelt", "eye_of_the_sun_king": &"ember_shard",
	# shields
	"buckler": &"centipede_plate", "painted_roundshield": &"boar_hide", "heater_shield": &"crab_shell",
	"wardens_kite_shield": &"basilisk_scale", "wallstone_tower_shield": &"mossback_scute", "aegis_of_the_argent": &"glass_scute",
}
## A weapon missing from PARTS (a new one) still gets a recipe, by type.
const PART_FALLBACK := {"staff": &"glowmoss", "wand": &"prism_dust", "bow": &"gryphon_feather",
	"crossbow": &"chitin_plate", "shield": &"crab_shell"}

## The last step (+5) of a legendary also takes one boss trophy.
const TROPHIES := {
	"fire": &"drake_scale", "shadow": &"hollow_crown", "magic": &"warden_core", "frost": &"tyrant_crown_shard",
	"slash": &"warlord_sigil", "blunt": &"forgebound_core", "pierce": &"wyrm_fang",
}

static var _sources := {}   # part id -> Array, built once from MobCatalog


static func level_of(id: StringName) -> int:
	return ItemCatalog.upgrade_level(id)


## What the next level costs: {gold, items: [{id, count}]}. {} when it can't go on.
static func needs(id: StringName) -> Dictionary:
	var level := level_of(id)
	var base := ItemCatalog.get_item(ItemCatalog.base_id(id))
	if base.is_empty() or base.kind != "weapon" or level >= MAX_LEVEL:
		return {}
	var tier := int(base.tier)
	var line: Array = ORE_LINES.get(base.damage_type, ORE_LINES[""])
	var part := part_for(base)
	var items: Array = []
	_need(items, line[0], int(ORE_BASE[level]) + (2 if tier >= 5 else (1 if tier >= 3 else 0)))
	_need(items, line[1], int(ORE_FINE[level]))
	_need(items, part, int((PART_SCARCE if is_scarce(part) else PART_COMMON)[level]))
	if tier >= 5 and level == MAX_LEVEL - 1:
		_need(items, TROPHIES.get(base.damage_type, &"warlord_sigil"), 1)
	return {"gold": gold_cost(int(base.value), level), "items": items}


static func gold_cost(base_value: int, level: int) -> int:
	return maxi(int(round(base_value * float(GOLD_SHARE[level]))), GOLD_MIN * (level + 1))


static func part_for(base: Dictionary) -> StringName:
	return PARTS.get(String(base.id), PART_FALLBACK.get(base.weapon_type, &"stonehorn"))


static func is_scarce(part: StringName) -> bool:
	var best := 0.0
	for s in sources(part):
		best = maxf(best, float(s.chance))
	return best < 0.5


## Adds to a need list, joining with the same item if it is already there
## (a fire weapon can want slag both as ore and as its part).
static func _need(items: Array, id: StringName, count: int) -> void:
	if count <= 0:
		return
	for e in items:
		if e.id == id:
			e.count += count
			return
	items.append({"id": id, "count": count})


## Weapons that can be put on the anvil: in hand, in the other weapon slots,
## then the pack.
static func owned() -> Array:
	var out: Array = []
	for slot in ["main_hand", "off_hand"]:
		var id := StringName(str(PlayerData.equipment.get(slot, "")))
		if id != &"" and _upgradable(id):
			out.append({"id": id, "slot": slot, "bag": -1})
	for i in PlayerData.weapon_sets.size():      # put away, but ready
		for hand in PlayerData.weapon_sets[i]:
			var id := StringName(str(PlayerData.weapon_sets[i][hand]))
			if _upgradable(id):
				out.append({"id": id, "slot": hand, "set": i, "bag": -1})
	for i in PlayerData.bag.size():
		var id := StringName(str(PlayerData.bag[i].id))
		if _upgradable(id):
			out.append({"id": id, "slot": "", "bag": i})
	return out


static func _upgradable(id: StringName) -> bool:
	return ItemCatalog.has_item(id) and ItemCatalog.get_item(id).kind == "weapon"


## Why `id` can't be upgraded right now, or "".
static func blocker(id: StringName) -> String:
	var n := needs(id)
	if n.is_empty():
		return "It's as good as steel gets."
	for e in n.items:
		var short: int = int(e.count) - PlayerData.count_of(e.id)
		if short > 0:
			return "You need %d more %s." % [short, PlayerData.item(e.id).name]
	if PlayerData.gold < int(n.gold):
		return "You need %d more gold." % (int(n.gold) - PlayerData.gold)
	return ""


## Upgrades one entry from owned(). "" on success, else the reason.
static func upgrade(entry: Dictionary) -> String:
	var id := StringName(str(entry.get("id", "")))
	var slot := String(entry.get("slot", ""))
	var bag := int(entry.get("bag", -1))
	var set_index := int(entry.get("set", -1))
	var worn: Dictionary = PlayerData.equipment
	if set_index >= 0:
		worn = PlayerData.weapon_sets[set_index] if set_index < PlayerData.weapon_sets.size() else {}
	var there: bool = StringName(str(worn.get(slot, ""))) == id if slot != "" \
			else bag >= 0 and bag < PlayerData.bag.size() and StringName(str(PlayerData.bag[bag].id)) == id
	if id == &"" or not there:
		return "That weapon isn't here any more."
	var why := blocker(id)
	if why != "":
		return why
	var n := needs(id)
	var next := ItemCatalog.upgraded_id(id, level_of(id) + 1)
	# The weapon first: paying can remove bag rows and shift the indices.
	if slot != "":
		worn[slot] = next
	else:
		PlayerData.bag[bag].id = next
	for e in n.items:
		PlayerData.remove_item(e.id, int(e.count))
	PlayerData.spend_gold(int(n.gold))
	PlayerData.notifier.changed.emit("equipment" if slot != "" else "items")
	return ""


# --- Where it comes from --------------------------------------------------------

## Every monster that drops `part`, likeliest first: [{mob, name, where, chance, boss}].
static func sources(part: StringName) -> Array:
	if _sources.is_empty():
		for id in MobCatalog.MOBS:
			var d: Dictionary = MobCatalog.MOBS[id]
			if d.get("spawned_only", false):
				continue   # only appears out of another monster
			var where := "castles" if d.get("garrison", false) else ""
			if where == "":
				var names: Array = (d.get("biomes", []) as Array).map(func(b): return String(BeyondWorldGen.BIOME_NAMES[int(b)]))
				where = " and ".join(names)
			var rows: Array = (d.get("loot", []) as Array).duplicate()
			if not d.get("boss", false):
				rows.append_array(LootTables.MOB_ORE.get(String(id), []))
			for e in rows:
				var key := StringName(str(e[0]))
				if not _sources.has(key):
					_sources[key] = []
				_sources[key].append({"mob": id, "name": d.name, "where": where, "chance": float(e[1]), "boss": d.get("boss", false)})
		for key in _sources:
			_sources[key].sort_custom(func(a, b): return a.chance > b.chance)
	return _sources.get(part, [])


## "Thornback Boar (The Verdant Vale)" for the recipe list; monsters that roam
## several regions go by name alone, or the line runs to five rows.
static func source_text(part: StringName) -> String:
	var out: Array = []
	for s in sources(part).slice(0, 2):
		out.append(String(s.name) if " and " in s.where else "%s (%s)" % [s.name, s.where])
	if out.is_empty():
		return "chests and monsters beyond the Wall" if ShopCatalog.is_ore(part) else "beyond the Wall"
	return " or ".join(out) + (", and chests" if ShopCatalog.is_ore(part) else "")


## Your weapons whose next level wants this item: "Arming Sword +1", for hints.
static func wanted_for(item_id: StringName) -> String:
	var out: Array = []
	for w in owned():
		for e in needs(w.id).get("items", []):
			if e.id == item_id:
				var nm := String(ItemCatalog.get_item(w.id).name)
				if not nm in out:
					out.append(nm)
	return ", ".join(out)


## How many of each item the weapons in your hands need for their next level.
## Quillon's sell-all leaves these in the pack (Journey.sellable).
static func reserved() -> Dictionary:
	var out := {}
	for w in owned():
		if w.slot == "":
			continue
		for e in needs(w.id).get("items", []):
			out[e.id] = int(out.get(e.id, 0)) + int(e.count)
	return out
