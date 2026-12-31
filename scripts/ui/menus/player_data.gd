class_name PlayerData
extends RefCounted
## Everything the in-game menus show about the local player: gold, bag,
## equipped gear, quests, skills, friends and grudges. Static, so it survives
## scene changes (outpost <-> beyond) without an autoload, like BeyondTravel.
## Later this belongs in the save file / online profile.
##
## Other systems talk to it like this:
##     PlayerData.add_gold(30)
##     PlayerData.add_item(&"wallwarden_longsword")
##     PlayerData.add_quest({...})   # see add_quest()
##     PlayerData.set_objective(&"a_bed_for_the_night", 1, 1)
##     PlayerData.add_grudge({"killer": "Garrow", "where": "The Deepwood",
##             "items": [&"ashwood_staff"], "gold": 42})
##     PlayerData.notifier.changed.connect(func(section): ...)
##
## Items are ids. Their details come from ItemCatalog.get_item(id) (the gear
## thread's scripts/items/item_catalog.gd) when that class exists, otherwise
## from SAMPLE_ITEMS below. Item dictionary keys: id, name, kind, slot,
## rarity, weapon_type, stats, value, weight, description, icon.

## Equipment slots in display order.
const AlchemyItems := preload("res://scripts/alchemy/alchemy_items.gd")
const Outfitting := preload("res://scripts/items/outfitting.gd")
const SLOTS := ["head", "chest", "hands", "legs", "feet", "main_hand", "off_hand", "back", "ring", "amulet"]
const SLOT_NAMES := {
	"head": "Head", "chest": "Chest", "hands": "Hands", "legs": "Legs", "feet": "Feet",
	"main_hand": "Main Hand", "off_hand": "Off Hand", "back": "Back", "ring": "Ring", "amulet": "Amulet",
}
const KIND_NAMES := {
	"weapon": "Weapon", "armor": "Armour", "relic": "Relic", "loot": "Loot",
	"consumable": "Supplies", "ammo": "Arrows", "map": "Map", "quest": "Quest Item",
}
## Kinds that pile up in one space of the pack.
const STACKING := ["loot", "consumable", "ammo"]
## What the player's bows and crossbows shoot (Combatant spends them). Crossbows
## take the same ones for now. Arrows stay on you when you fall, like worn gear.
const ARROW := &"arrow"
## Come with the first bow or crossbow a character ever owns.
const FIRST_ARROWS := 30
const STAT_NAMES := {
	"damage": "Damage", "armor": "Armour", "speed": "Attack speed", "magic": "Spellpower",
	"range": "Range", "block": "Block", "health": "Health", "stamina": "Stamina",
	"crit": "Critical", "resist": "Resistance", "heal": "Restores health", "mana": "Restores mana",
}

## Stand-in items until ItemCatalog exists. Same keys as ItemCatalog.
const SAMPLE_ITEMS := {
	&"wallwarden_longsword": {"name": "Wallwarden Longsword", "kind": "weapon", "slot": "main_hand", "rarity": "uncommon", "weapon_type": "sword",
		"stats": {"damage": 14, "speed": 1.1}, "value": 38, "weight": 3.5,
		"description": "Standard issue for the old Wardens of the Gate. Plain, honest steel, re-edged so often the fuller is nearly gone."},
	&"emberforge_maul": {"name": "Emberforge Maul", "kind": "weapon", "slot": "main_hand", "rarity": "rare", "weapon_type": "hammer",
		"stats": {"damage": 26, "speed": 0.7, "crit": 5}, "value": 120, "weight": 9.0,
		"description": "The smith swears the head was quenched in the last ember of a dragon's hearth. It is still warm."},
	&"ashwood_staff": {"name": "Ashwood Staff", "kind": "weapon", "slot": "main_hand", "rarity": "uncommon", "weapon_type": "staff",
		"stats": {"damage": 8, "magic": 16, "speed": 0.9}, "value": 55, "weight": 2.5,
		"description": "Cut from a tree that grew in the shadow of the Wall and never once saw the sun."},
	&"glasswind_wand": {"name": "Glasswind Wand", "kind": "weapon", "slot": "off_hand", "rarity": "epic", "weapon_type": "wand",
		"stats": {"magic": 22, "speed": 1.4}, "value": 240, "weight": 0.4,
		"description": "A shard of the Glasswind Steppe, humming one clear note when it is pointed north."},
	&"hunters_crossbow": {"name": "Hunter's Crossbow", "kind": "weapon", "slot": "main_hand", "rarity": "common", "weapon_type": "crossbow",
		"stats": {"damage": 18, "speed": 0.6, "range": 40}, "value": 45, "weight": 4.5,
		"description": "Slow to wind, quick to end an argument."},
	&"bonehilt_dagger": {"name": "Bonehilt Dagger", "kind": "weapon", "slot": "off_hand", "rarity": "common", "weapon_type": "dagger",
		"stats": {"damage": 7, "speed": 1.8}, "value": 14, "weight": 0.8,
		"description": "Everyone who crosses carries one. Few admit what they use it for."},
	&"wardstone_buckler": {"name": "Wardstone Buckler", "kind": "armor", "slot": "off_hand", "rarity": "uncommon", "weapon_type": "shield",
		"stats": {"armor": 6, "block": 25}, "value": 40, "weight": 3.0,
		"description": "A small round shield set with a chip of the Wall itself."},
	&"iron_coif": {"name": "Iron Coif", "kind": "armor", "slot": "head", "rarity": "common", "weapon_type": "",
		"stats": {"armor": 4}, "value": 16, "weight": 2.0, "description": "Rings of iron, slightly rusted, entirely dependable."},
	&"wanderers_brigandine": {"name": "Wanderer's Brigandine", "kind": "armor", "slot": "chest", "rarity": "uncommon", "weapon_type": "",
		"stats": {"armor": 12, "stamina": 5}, "value": 60, "weight": 7.0,
		"description": "Riveted plates hidden under worn canvas. It has crossed the Wall more times than its owner."},
	&"tanned_gloves": {"name": "Tanned Gloves", "kind": "armor", "slot": "hands", "rarity": "common", "weapon_type": "",
		"stats": {"armor": 2, "speed": 0.05}, "value": 8, "weight": 0.5, "description": "Soft enough to string a crossbow, tough enough to hold a blade."},
	&"ridgewalker_boots": {"name": "Ridgewalker Boots", "kind": "armor", "slot": "feet", "rarity": "rare", "weapon_type": "",
		"stats": {"armor": 4, "stamina": 12}, "value": 95, "weight": 1.5, "description": "Hobnailed for the climb. You hear them long before you see the wearer."},
	&"band_of_accord": {"name": "Band of the Accord", "kind": "armor", "slot": "ring", "rarity": "rare", "weapon_type": "",
		"stats": {"resist": 8, "health": 10}, "value": 110, "weight": 0.1,
		"description": "Given to those who honour the Outpost's peace. It tightens, very slightly, near a lie."},
	&"beacon_shard": {"name": "Shard of the Beacon", "kind": "relic", "slot": "amulet", "rarity": "legendary", "weapon_type": "",
		"stats": {"magic": 18, "health": 25}, "value": 600, "weight": 0.3,
		"description": "Light leaks from it in slow drops. The Relic Vault would pay a fortune; the Beacon would want it back."},
	&"frostpeak_pelt": {"name": "Frostpeak Pelt", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "",
		"stats": {}, "value": 22, "weight": 2.0, "description": "Thick white fur, still smelling of snow. The tanner on Market Row buys these."},
	&"cinder_ore": {"name": "Cinder Ore", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "",
		"stats": {}, "value": 6, "weight": 1.0, "description": "Glows faintly when breathed on. The Emberforge always needs more."},
	&"hearthbread": {"name": "Hearthbread", "kind": "consumable", "slot": "", "rarity": "common", "weapon_type": "",
		"stats": {"heal": 20}, "value": 2, "weight": 0.2, "description": "Dense, dark and still warm from The Last Hearth's oven."},
	&"minor_tonic": {"name": "Minor Tonic", "kind": "consumable", "slot": "", "rarity": "uncommon", "weapon_type": "",
		"stats": {"heal": 45}, "value": 12, "weight": 0.3, "description": "The apothecary's best seller. Tastes of pine and regret."},
	&"trail_rations": {"name": "Trail Rations", "kind": "consumable", "slot": "", "rarity": "common", "weapon_type": "",
		"stats": {"heal": 35}, "value": 5, "weight": 0.4, "description": "Hard cheese, harder biscuit, a strip of salt pork. Food for the far side."},
	&"arrow": {"name": "Arrow", "kind": "ammo", "slot": "", "rarity": "common", "weapon_type": "",
		"stats": {}, "value": 1, "weight": 0.02, "description": "Ash shaft, goose feather, iron point. Fits a bow, and with a little persuasion a crossbow."},
	&"greater_tonic": {"name": "Greater Tonic", "kind": "consumable", "slot": "", "rarity": "rare", "weapon_type": "",
		"stats": {"heal": 90}, "value": 30, "weight": 0.3, "description": "Lily won't say what's in it. Whatever it is, it closes wounds you can see bone through."},
	&"minor_mana_vial": {"name": "Minor Mana Vial", "kind": "consumable", "slot": "", "rarity": "uncommon", "weapon_type": "",
		"stats": {"mana": 50}, "value": 12, "weight": 0.3, "description": "Rain that fell through moonlight, or so the label says. Your fingertips hum for an hour."},
	&"greater_mana_vial": {"name": "Greater Mana Vial", "kind": "consumable", "slot": "", "rarity": "rare", "weapon_type": "",
		"stats": {"mana": 100}, "value": 30, "weight": 0.3, "description": "It is heavier than it looks, and the cork is always warm. Drink it before it thinks of something."},
	&"map_fragment_deepwood": {"name": "Map Fragment: Deepwood", "kind": "map", "slot": "", "rarity": "rare", "weapon_type": "",
		"stats": {}, "value": 35, "weight": 0.1, "description": "A torn corner of a survey, marking a path through the Deepwood no one has walked twice."},
}


## Monster loot (scripts/mobs/mob_catalog.gd "loot" ids). Sold at the Loot Exchange,
## to Quillon or piece by piece to Old Mags; relics go to the Relic Vault.
const MOB_LOOT := {
	&"boar_hide": {"name": "Boar Hide", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 8, "weight": 1.5,
		"description": "Coarse, bristled and stiff with mud. The tanner will soften it."},
	&"thorn_tusk": {"name": "Thorn Tusk", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 18, "weight": 0.6,
		"description": "Curved like a briar hook. Carvers love it."},
	&"glowmoss": {"name": "Glowmoss", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 6, "weight": 0.2,
		"description": "Still faintly lit, as if it remembers the dark it grew in."},
	&"meadow_bloom": {"name": "Meadow Bloom", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 16, "weight": 0.1,
		"description": "A flower that never wilts. The apothecary swears by it."},
	&"stalker_pelt": {"name": "Stalker Pelt", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 20, "weight": 2.0,
		"description": "Dark, silent fur. It drinks the light around it."},
	&"hollow_fang": {"name": "Hollow Fang", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 34, "weight": 0.3,
		"description": "A fang with a channel down the middle. For venom, or for whistling."},
	&"gloomsilk": {"name": "Gloomsilk", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 18, "weight": 0.2,
		"description": "Thread that is cold to the touch and impossible to cut with a cheap knife."},
	&"weaver_eye": {"name": "Weaver Eye", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 42, "weight": 0.2,
		"description": "Still watching. Wrap it before you sleep."},
	&"rime_pelt": {"name": "Rime Pelt", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 22, "weight": 2.0,
		"description": "White fur that frosts the hands that carry it."},
	&"frost_claw": {"name": "Frost Claw", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 30, "weight": 0.4,
		"description": "Sharp enough to scratch glass, cold enough to crack it."},
	&"glacial_heart": {"name": "Glacial Heart", "kind": "relic", "slot": "", "rarity": "epic", "weapon_type": "", "stats": {}, "value": 160, "weight": 0.8,
		"description": "A heart of blue ice that beats once an hour. The Relic Vault pays well."},
	&"wisp_dust": {"name": "Wisp Dust", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 7, "weight": 0.1,
		"description": "Glitters, then floats away if you open the pouch."},
	&"frost_wing": {"name": "Frost Wing", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 19, "weight": 0.2,
		"description": "A wing as thin as a breath on a window."},
	&"stinger_venom": {"name": "Stinger Venom", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 17, "weight": 0.3,
		"description": "Handle with gloves. Sell with care."},
	&"chitin_plate": {"name": "Chitin Plate", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 10, "weight": 1.2,
		"description": "Armourers press these into shields."},
	&"carrion_feather": {"name": "Carrion Feather", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 5, "weight": 0.1,
		"description": "Black, oily, smelling faintly of the Mesa."},
	&"sunbleached_skull": {"name": "Sunbleached Skull", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 38, "weight": 1.0,
		"description": "Nobody knows what it belonged to. Collectors argue about it."},
	&"bog_jelly": {"name": "Bog Jelly", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 6, "weight": 0.5,
		"description": "Wobbles when you are not looking at it."},
	&"lurker_eye": {"name": "Lurker Eye", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 36, "weight": 0.3,
		"description": "Wet, round and still blinking."},
	&"serpent_scale": {"name": "Serpent Scale", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 16, "weight": 0.2,
		"description": "Green-gold, hard as horn."},
	&"mire_venom": {"name": "Mire Venom", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 32, "weight": 0.3,
		"description": "Thick and slow. So is the death it brings."},
	&"ember_shard": {"name": "Ember Shard", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 9, "weight": 0.4,
		"description": "Warm enough to dry your socks on."},
	&"imp_horn": {"name": "Imp Horn", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 21, "weight": 0.3,
		"description": "Small, twisted and still smouldering at the tip."},
	&"slag_core": {"name": "Slag Core", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 18, "weight": 2.5,
		"description": "The Emberforge melts these down for something better."},
	&"obsidian_chunk": {"name": "Obsidian Chunk", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 9, "weight": 1.5,
		"description": "Black glass from the Ashen Reach. Sharp everywhere."},
	&"molten_heart": {"name": "Molten Heart", "kind": "relic", "slot": "", "rarity": "epic", "weapon_type": "", "stats": {}, "value": 180, "weight": 1.2,
		"description": "It never cools. The Relic Vault keeps a furnace just for these."},
	&"shimmer_shard": {"name": "Shimmer Shard", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 8, "weight": 0.2,
		"description": "Throws little rainbows on everything near it."},
	&"prism_core": {"name": "Prism Core", "kind": "relic", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 90, "weight": 0.5,
		"description": "Light goes in, every colour comes out."},
	&"prism_dust": {"name": "Prism Dust", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 7, "weight": 0.1,
		"description": "Gets in everything. Sells by the pinch."},
	&"ram_wool": {"name": "Ram Wool", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 7, "weight": 0.8,
		"description": "Thick and warm. Bram at Needle & Hem buys sacks of it."},
	&"stonehorn": {"name": "Stonehorn", "kind": "loot", "slot": "", "rarity": "uncommon", "weapon_type": "", "stats": {}, "value": 24, "weight": 1.6,
		"description": "A horn grown half into rock."},
	&"runestone": {"name": "Runestone", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 40, "weight": 1.0,
		"description": "Carved by someone, long ago, for someone else."},
	&"crag_moss": {"name": "Crag Moss", "kind": "loot", "slot": "", "rarity": "common", "weapon_type": "", "stats": {}, "value": 6, "weight": 0.2,
		"description": "Bitter, grey, and the only thing that grows that high."},
	&"heartwood": {"name": "Heartwood", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 48, "weight": 2.0,
		"description": "Cut from the warden of the forest. It still smells of rain."},
	&"warden_antler": {"name": "Warden Antler", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 60, "weight": 1.8,
		"description": "Branches like a winter tree. Wardens hang them over doors."},
	&"relic_verdant_crown": {"name": "Verdant Crown", "kind": "relic", "slot": "", "rarity": "legendary", "weapon_type": "", "stats": {}, "value": 420, "weight": 0.6,
		"description": "A crown of living leaves that never fall. The Relic Vault would weep."},
	&"drake_scale": {"name": "Drake Scale", "kind": "loot", "slot": "", "rarity": "rare", "weapon_type": "", "stats": {}, "value": 55, "weight": 0.8,
		"description": "Warm, layered and nearly unbreakable. Armourers fight over these."},
	&"cinder_heart": {"name": "Cinder Heart", "kind": "loot", "slot": "", "rarity": "epic", "weapon_type": "", "stats": {}, "value": 95, "weight": 1.0,
		"description": "Glows like a forge banked for the night."},
	&"relic_ashmaw_fang": {"name": "Ashmaw Fang", "kind": "relic", "slot": "", "rarity": "legendary", "weapon_type": "", "stats": {}, "value": 450, "weight": 0.9,
		"description": "The great drake's fang, still hot. Only the Vault can afford it."},
}

class Notifier extends RefCounted:
	## section: "gold", "items", "equipment", "quests", "skills", "friends", "all"
	signal changed(section: String)


static var notifier := Notifier.new()

static var started := false
static var player_name := "Wanderer"
static var gold := 0
## Coin ever earned (gold_earned never falls, so spending locks nothing away).
## The smiths open their better racks by it: ShopCatalog.RANKS.
static var gold_earned := 0
## Coin coming back to you that was counted before (a recovered pack, something
## sold and bought back): the next gold_owed of income is not counted again.
static var gold_owed := 0
static var level := 1
static var xp := 0
static var skill_points := 0
static var learned: Dictionary = {}        # skill id -> rank
## Practice with each weapon family (scripts/skills/weapon_mastery.gd).
static var mastery: Dictionary = {}
## XP earned beyond the Wall: banked when you come home alive (SkillRuntime).
static var carried_xp := 0
## The ability bar: four skill ids (&"" = empty slot), keys 1-4.
static var ability_slots: Array = [&"", &"", &"", &""]
## Times the skill trees were unlearned (the first one is free).
static var respecs := 0
## The potion picked for the quick slot (scripts/ui/quick_slot.gd); empty: the healing item that fits.
static var quick_item := ""
## Boss kinds slain at least once (first kills give double XP).
static var bosses_slain: Array = []
## [{ "id": StringName, "count": int }] in bag order.
static var bag: Array = []
static var bag_capacity := Outfitting.BASE_ROOM
static var carry_limit := 60.0
static var equipment: Dictionary = {}      # slot -> item id
## Harnesses and packs owned: {"arms": 0..3, "pack": 0..5} (Outfitting).
static var outfits: Dictionary = {}
## Weapons kept ready, one entry per open weapon slot: {"main_hand": id,
## "off_hand": id}. The slot in hand (active_set) is empty here: those two are
## in `equipment`, where everything else looks for them.
static var weapon_sets: Array = [{}]
static var active_set := 0
## Whether FIRST_ARROWS were handed out (saves from before arrows: not yet).
static var arrows_given := false
static var gear_dry := 0            # your kills beyond since a creature last had a weapon or armour (GearFinds)
static var first_find := false      # the hero has taken the one meant for them
static var rival_fought := false    # to the end, with a rival beyond the Wall: the first is a little weaker (RivalSpawner)
static var first_card := {}         # {id, why}: its card has not been shown yet
static var quests: Array = []              # see add_quest()
static var tracked_quest: StringName = &""
static var friends: Array = []             # see add_friend()
static var requests: Array = []            # incoming friend requests (names)
static var grudges: Array = []             # see add_grudge()
static var duel_record := Vector2i(0, 0)   # wins, losses

## Items other systems add at runtime (the main questline's quest items and
## Sigils, see register_items()). Same keys as SAMPLE_ITEMS.
static var extra_items: Dictionary = {}
static var _catalog_script: Script = null
static var _catalog_checked := false


# --- Items ------------------------------------------------------------------

## The gear thread's ItemCatalog script, or null if it does not exist yet.
static var _catalog_methods := {}


static func catalog() -> Script:
	if not _catalog_checked:
		_catalog_checked = true
		for c in ProjectSettings.get_global_class_list():
			if c["class"] == &"ItemCatalog":
				_catalog_script = load(c["path"])
				break
	return _catalog_script


## Asked with every single item: the list of methods is read once.
static func catalog_has(method: String) -> bool:
	if _catalog_methods.is_empty():
		var cat := catalog()
		if cat == null:
			return false
		for m in cat.get_script_method_list():
			_catalog_methods[m.name] = true
	return _catalog_methods.has(method)


## Full item dictionary for an id, with every key filled in.
static func item(id: StringName) -> Dictionary:
	var d: Dictionary = {}
	var cat := catalog()
	if catalog_has("get_item"):
		d = cat.call("get_item", id)
	if d.is_empty():
		d = LootCatalog.get_item(id)  # loot thread: region loot, trinkets, relics
	if d.is_empty() and SAMPLE_ITEMS.has(id):
		d = SAMPLE_ITEMS[id].duplicate(true)
	if d.is_empty() and MOB_LOOT.has(id):
		d = MOB_LOOT[id].duplicate(true)
	if d.is_empty():
		d = AlchemyItems.get_item(id)  # Lily's herbs and potions
	if d.is_empty() and extra_items.has(id):
		d = extra_items[id].duplicate(true)
	if d.is_empty():
		d = {"name": String(id).capitalize(), "kind": "loot", "description": "Unknown item."}
	d["id"] = id
	for k in ["name", "kind", "slot", "rarity", "weapon_type", "description", "icon"]:
		if not d.has(k) or d[k] == null:
			d[k] = ""
	if d.rarity == "":
		d.rarity = "common"
	if not d.has("stats") or not d.stats is Dictionary:
		d["stats"] = {}
	d["value"] = int(d.get("value", 0))
	d["weight"] = float(d.get("weight", 0.0))
	LootCatalog.decorate(d)  # loot icons for items defined elsewhere
	return d


## Adds item definitions (id -> dict with SAMPLE_ITEMS' keys). Kind "quest"
## marks story items: they stay in the bag when you die and nobody buys them.
static func register_items(items: Dictionary) -> void:
	for id in items:
		extra_items[StringName(id)] = items[id]


## Kinds of things you have had a look at. The bag puts a dot on the others.
static var looked := {}


static func is_new(id: StringName) -> bool:
	return id != &"" and not looked.has(String(id))


static func look_at(id: StringName) -> void:
	looked[String(id)] = true


## Things you marked to keep: no shop or store takes them until you unmark them.
## An upgraded weapon stays the same favourite.
static var favorites := {}


static func is_favorite(id: StringName) -> bool:
	return favorites.has(ItemCatalog.base_id(id))


static func toggle_favorite(id: StringName) -> void:
	var key := ItemCatalog.base_id(id)
	if key == "":
		return
	if not favorites.erase(key):
		favorites[key] = true
	notifier.changed.emit("items")


static func favorite_error(id: StringName) -> String:
	return "%s is a favourite. Press %s to take the star off first." % [item(id).name, "Y" if Controls.on_pad else "F"] if is_favorite(id) else ""


## F, or Y on a controller, while a list of your things is open.
static func is_favorite_key(ev: InputEvent) -> bool:
	return (ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_F) \
			or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_Y)


## Everything you carry and wear is old news: a new climber's kit, an old save.
static func _know_it_all() -> void:
	looked = {}
	for e in bag:
		look_at(StringName(str(e.id)))
	for slot in equipment:
		look_at(StringName(str(equipment[slot])))
	for worn: Dictionary in weapon_sets:
		for hand in worn:
			look_at(StringName(str(worn[hand])))


static var getting_back := false      # while your own fallen pack is being taken up: nothing in it is new


static func add_item(id: StringName, count := 1) -> void:
	var it := item(id)
	var stacks: bool = it.kind in STACKING
	if stacks:
		for e in bag:
			if e.id == id:
				e.count += count
				notifier.changed.emit("items")
				return
		bag.append({"id": id, "count": count})
	else:
		for i in count:
			bag.append({"id": id, "count": 1})
	notifier.changed.emit("items")
	if it.kind == "weapon" and _first_arrows():
		Combat.events.notice.emit("%d arrows came with it. More are 1 gold each at the Grey Goose." % FIRST_ARROWS)


## Hands out the first arrows once there is something to shoot them with.
static func _first_arrows() -> bool:
	if arrows_given:
		return false
	var mine: Array = bag.map(func(e): return e.id) + equipment.values()
	for worn: Dictionary in weapon_sets:
		mine.append_array(worn.values())
	if not mine.any(func(id): return item(StringName(str(id))).weapon_type in WeaponData.RANGED_KINDS):
		return false
	arrows_given = true
	bag.insert(maxi(bag.size() - 1, 0), {"id": ARROW, "count": FIRST_ARROWS})      # what was just added stays last
	notifier.changed.emit("items")
	return true


## Room for `count` more of `id`? Stacks only need a space for the first one.
static func has_room(id: StringName, count := 1) -> bool:
	var kind: String = item(id).kind
	if kind == "quest":
		return true
	if kind in STACKING:
		return count_of(id) > 0 or bag.size() < bag_capacity
	return bag.size() + count <= bag_capacity


static func remove_item(id: StringName, count := 1) -> bool:
	if count_of(id) < count:
		return false
	var left := count
	for i in range(bag.size() - 1, -1, -1):
		if left <= 0:
			break
		var e: Dictionary = bag[i]
		if e.id != id:
			continue
		var take := mini(left, e.count)
		e.count -= take
		left -= take
		if e.count <= 0:
			bag.remove_at(i)
	notifier.changed.emit("items")
	return true


static func count_of(id: StringName) -> int:
	var n := 0
	for e in bag:
		if e.id == id:
			n += e.count
	return n


static func carried_weight() -> float:
	var w := 0.0
	for e in bag:
		w += item(e.id).weight * e.count
	for s in equipment:
		w += item(equipment[s]).weight
	for worn in weapon_sets:
		for hand in worn:
			w += item(worn[hand]).weight
	return w


## Whether you have one anywhere on you: pack, worn, or in a weapon slot.
static func owns(id: StringName) -> bool:
	if count_of(id) > 0 or equipment.values().has(id):
		return true
	return weapon_sets.any(func(worn: Dictionary) -> bool: return worn.values().has(id))


# --- Weapon slots -------------------------------------------------------------

const HANDS := ["main_hand", "off_hand"]


## What is in weapon slot `index`: {"main_hand": id, "off_hand": id}, either
## one missing when empty.
static func hands_of(index: int) -> Dictionary:
	if index == active_set:
		var held := {}
		for hand in HANDS:
			if equipment.has(hand):
				held[hand] = equipment[hand]
		return held
	return weapon_sets[index] if index >= 0 and index < weapon_sets.size() else {}


## Takes weapon slot `index` in hand; what you held goes to its own slot.
static func switch_set(index: int) -> bool:
	if index == active_set or index < 0 or index >= weapon_sets.size():
		return false
	var taken: Dictionary = weapon_sets[index]
	weapon_sets[active_set] = hands_of(active_set)
	weapon_sets[index] = {}
	active_set = index
	for hand in HANDS:
		equipment.erase(hand)
		if taken.has(hand):
			equipment[hand] = taken[hand]
	notifier.changed.emit("equipment")
	return true


## Two weapon slots trade what they hold.
static func exchange_sets(a: int, b: int) -> bool:
	if a == b or mini(a, b) < 0 or maxi(a, b) >= weapon_sets.size():
		return false
	var in_a := hands_of(a)
	_fill_set(a, hands_of(b))
	_fill_set(b, in_a)
	notifier.changed.emit("equipment")
	return true


static func _fill_set(index: int, hands: Dictionary) -> void:
	if index != active_set:
		weapon_sets[index] = hands
		return
	for hand in HANDS:
		equipment.erase(hand)
		if hands.has(hand):
			equipment[hand] = hands[hand]


## Weapon slot `index` back into the pack, one hand of it.
static func empty_set(index: int, hand: String) -> bool:
	if index == active_set:
		return unequip(hand)
	if not hands_of(index).has(hand) or bag.size() >= bag_capacity:
		return false
	bag.append({"id": weapon_sets[index][hand], "count": 1})
	weapon_sets[index].erase(hand)
	notifier.changed.emit("equipment")
	return true


## Makes the slots and the pack match the harnesses and packs you own. Whatever
## would not fit goes to the pack, which may run over: nothing is ever lost.
static func fit_outfits() -> void:
	bag_capacity = maxi(Outfitting.pack_room(), bag_capacity)
	var want := Outfitting.weapon_slots()
	if active_set >= want or active_set < 0:
		var held := hands_of(active_set)
		active_set = 0
		if not weapon_sets.is_empty():
			for hand in weapon_sets[0]:
				bag.append({"id": weapon_sets[0][hand], "count": 1})
			weapon_sets[0] = {}
		_fill_set(0, held)
	while weapon_sets.size() > want:
		var extra: Dictionary = weapon_sets.pop_back()
		for hand in extra:
			bag.append({"id": extra[hand], "count": 1})
	while weapon_sets.size() < want:
		weapon_sets.append({})


## Equips a bag item into its slot; whatever was there goes back in the bag.
## `set_index`: which weapon slot a weapon or shield goes to (-1: the one in hand).
static func equip(bag_index: int, set_index := -1) -> bool:
	if bag_index < 0 or bag_index >= bag.size():
		return false
	var id: StringName = bag[bag_index].id
	var slot: String = item(id).slot
	if slot == "" or not slot in SLOTS:
		return false
	var worn := equipment
	if slot in HANDS and set_index >= 0 and set_index != active_set:
		if set_index >= weapon_sets.size():
			return false
		worn = weapon_sets[set_index]
	bag.remove_at(bag_index)
	if worn.has(slot):
		bag.insert(bag_index, {"id": worn[slot], "count": 1})
	# Two-handed weapons need both hands.
	var two_handed: bool = item(id).get("two_handed", false)
	if slot == "main_hand" and two_handed and worn.has("off_hand"):
		bag.append({"id": worn["off_hand"], "count": 1})
		worn.erase("off_hand")
	if slot == "off_hand" and worn.has("main_hand") and item(worn["main_hand"]).get("two_handed", false):
		bag.append({"id": worn["main_hand"], "count": 1})
		worn.erase("main_hand")
	worn[slot] = id
	notifier.changed.emit("equipment")
	return true


static func unequip(slot: String) -> bool:
	if not equipment.has(slot) or bag.size() >= bag_capacity:
		return false
	bag.append({"id": equipment[slot], "count": 1})
	equipment.erase(slot)
	notifier.changed.emit("equipment")
	return true


## Sum of a stat over everything equipped.
static func total_stat(stat: String) -> float:
	var t := 0.0
	for s in equipment:
		t += float(item(equipment[s]).stats.get(stat, 0))
	return t


## Uses a consumable from the bag: heals `user` (the player's body) through
## the combat thread's Health by the item's "heal" stat, then removes one.
## Returns the amount healed (0 if nothing to heal or not usable).
static func use_item(bag_index: int, user: Node = null) -> float:
	if bag_index < 0 or bag_index >= bag.size():
		return -1.0
	var it := item(bag[bag_index].id)
	if it.kind != "consumable":
		return -1.0
	var amount := use_up(bag_index)
	var healed := 0.0
	if user != null and amount > 0.0:
		var h = Combat.health_of(user)
		if h != null and h.has_method("heal"):
			var before: float = h.health
			h.heal(amount)
			healed = h.health - before
	return healed


## One of a consumable is gone from the bag. Returns the health it gives back (Sip lets it flow).
static func use_up(bag_index: int) -> float:
	var amount := float(item(bag[bag_index].id).stats.get("heal", 0)) * SkillRuntime.heal_item_mult()
	var e: Dictionary = bag[bag_index]
	e.count -= 1
	if e.count <= 0:
		bag.remove_at(bag_index)
	notifier.changed.emit("items")
	return amount


# --- Gold and progress ------------------------------------------------------

## earned = false for coin that was already yours (out of the stash).
static func add_gold(amount: int, earned := true) -> void:
	gold = maxi(gold + amount, 0)
	if earned and amount > 0:
		var repeat := mini(amount, gold_owed)
		gold_owed -= repeat
		gold_earned += amount - repeat
	notifier.changed.emit("gold")


## Call when `amount` is about to be, or could be, earned a second time.
static func already_earned(amount: int) -> void:
	gold_owed += maxi(amount, 0)


## Coin a character from before gold_earned existed has probably earned: the
## curve tools/economy_sim.py gives by level, never less than the purse.
static func guess_earned(lvl: int, purse: int) -> int:
	return maxi(int(18.5 * lvl * lvl) if lvl > 1 else 0, purse)


static func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	notifier.changed.emit("gold")
	return true


## Levels: 1 to 40. One skill point a level, plus one more at 10, 20, 30, 40.
const MAX_LEVEL := 40
const MILESTONE_LEVELS := [10, 20, 30, 40]


static func xp_to_next() -> int:
	return xp_needed(level)


## XP from `lvl` to the next level: 90 at level 1, ~1,500 at 20, ~6,800 at 39.
static func xp_needed(lvl: int) -> int:
	var k := maxi(lvl - 1, 0)
	return int(round((90.0 + 55.0 * k + 3.0 * k * k) / 5.0)) * 5


## Adds experience (skills and Pathfinder can raise it). `carried` = earned
## beyond the Wall: it waits in carried_xp until you get home alive, when
## SkillRuntime banks it. Returns the levels gained.
static func add_xp(amount: int, carried := false) -> int:
	if amount <= 0:
		return 0
	amount = int(round(amount * SkillRuntime.xp_mult()))
	if carried:
		carried_xp += amount
		notifier.changed.emit("skills")
		return 0
	return _gain_xp(amount)


static func _gain_xp(amount: int) -> int:
	var gained := 0
	if level < MAX_LEVEL:
		xp += amount
	while level < MAX_LEVEL and xp >= xp_to_next():
		xp -= xp_to_next()
		level += 1
		skill_points += 2 if level in MILESTONE_LEVELS else 1
		gained += 1
	if level >= MAX_LEVEL:
		xp = 0
	if gained > 0:
		notifier.changed.emit("level")
	notifier.changed.emit("skills")
	return gained


## Moves carried XP into your level, times `mult`. Returns the XP banked.
static func bank_carried(mult: float = 1.0) -> int:
	var amt := int(round(carried_xp * mult))
	carried_xp = 0
	if amt > 0:
		_gain_xp(amt)
	else:
		notifier.changed.emit("skills")
	return amt


static func rank_of(skill_id: StringName) -> int:
	return int(learned.get(StringName(skill_id), learned.get(String(skill_id), 0)))


static func learn(skill_id: StringName) -> bool:
	var node := SkillTreeData.get_node_info(skill_id)
	if node.is_empty() or skill_points <= 0 or not SkillTreeData.can_learn(skill_id):
		return false
	var key := StringName(skill_id)
	var r := rank_of(key)
	learned.erase(String(key))
	learned[key] = r + 1
	skill_points -= 1
	if node.has("ability") and not ability_slots.has(key):
		var free := ability_slots.find(&"")
		if free >= 0:
			ability_slots[free] = key
	notifier.changed.emit("skills")
	return true


## Puts an active skill on the ability bar (0..3), swapping if it was elsewhere.
static func set_ability_slot(index: int, skill_id: StringName) -> void:
	if index < 0 or index >= ability_slots.size():
		return
	var at := ability_slots.find(skill_id)
	if at >= 0:
		ability_slots[at] = ability_slots[index]
	ability_slots[index] = skill_id
	notifier.changed.emit("skills")


## Gold to unlearn every skill: free the first time, then 25 per level.
static func respec_cost() -> int:
	return 0 if respecs == 0 else 25 * level


static func points_spent() -> int:
	var s := 0
	for k in learned:
		s += int(learned[k])
	return s


## Unlearns every skill and gives all points back. False if you can't pay.
static func respec() -> bool:
	var cost := respec_cost()
	if gold < cost:
		return false
	gold -= cost
	skill_points += points_spent()
	learned = {}
	ability_slots = [&"", &"", &"", &""]
	respecs += 1
	notifier.changed.emit("gold")
	notifier.changed.emit("skills")
	return true


# --- Quests -----------------------------------------------------------------

## Adds or replaces (same id) a quest. Keys:
##   id: StringName, title, category ("main" | "outpost" | "bounty"),
##   giver, location, description, state ("active" | "done" | "failed"),
##   objectives: [{ "text": String, "progress": int, "goal": int }],
##   rewards: { "gold": int, "xp": int, "items": [ids] }
static func add_quest(q: Dictionary) -> void:
	var defaults := {"category": "outpost", "giver": "", "location": "", "description": "",
			"state": "active", "objectives": [], "rewards": {}}
	for k in defaults:
		if not q.has(k):
			q[k] = defaults[k]
	for i in quests.size():
		if quests[i].id == q.id:
			quests[i] = q
			notifier.changed.emit("quests")
			return
	quests.append(q)
	if tracked_quest == &"":
		tracked_quest = q.id
	notifier.changed.emit("quests")


static func get_quest(id: StringName) -> Dictionary:
	for q in quests:
		if q.id == id:
			return q
	return {}


static func set_objective(quest_id: StringName, index: int, progress: int) -> void:
	var q := get_quest(quest_id)
	if q.is_empty() or index >= q.objectives.size():
		return
	var o: Dictionary = q.objectives[index]
	o.progress = clampi(progress, 0, o.get("goal", 1))
	notifier.changed.emit("quests")


static func complete_quest(quest_id: StringName) -> void:
	var q := get_quest(quest_id)
	if q.is_empty() or q.state == "done":
		return
	q.state = "done"
	var r: Dictionary = q.rewards
	gold += int(r.get("gold", 0))
	for id in r.get("items", []):
		add_item(id)
	add_xp(int(r.get("xp", 0)))
	if tracked_quest == quest_id:
		tracked_quest = &""
	notifier.changed.emit("quests")


# --- Friends and grudges ----------------------------------------------------

## info: { "name", "class_id", "level", "status" ("outpost" | "beyond" |
## "offline"), "where", "last_seen" }
static func add_friend(info: Dictionary) -> void:
	for f in friends:
		if f.name == info.name:
			return
	friends.append(info)
	notifier.changed.emit("friends")


static func remove_friend(friend_name: String) -> void:
	friends = friends.filter(func(f): return f.name != friend_name)
	notifier.changed.emit("friends")


## Not won back yet, and not lost.
const UNSETTLED := ["open", "challenged"]


## Someone killed and looted you. info: { "killer", "where", "items": [{id, count}],
## "gold": int, "who" }. By Outpost law you may challenge them to a duel:
## win and the loot comes back, lose and they keep it. One who robs you twice has
## it all in one record. Returns the record.
static func add_grudge(info: Dictionary) -> Dictionary:
	info = _whole_grudge(info)
	for g: Dictionary in grudges:
		if g.killer == info.killer and g.state in UNSETTLED:
			g.items.append_array(info.items)
			g.gold += info.gold
			g.merge({"where": info.where, "who": info.get("who", g.get("who", {}))}, true)
			notifier.changed.emit("friends")
			return g
	grudges.push_front(info)
	notifier.changed.emit("friends")
	return info


## Saves from before Dec 27 list a grudge's things by id only: each of them once.
static func _whole_grudge(d: Dictionary) -> Dictionary:
	var g := d.duplicate(true)
	g["killer"] = str(g.get("killer", "Someone"))
	g["state"] = str(g.get("state", "open"))   # open | challenged | won | lost
	g["where"] = str(g.get("where", "beyond the wall"))
	g["gold"] = int(g.get("gold", 0))
	var things: Array = []
	for e: Variant in g.get("items", []):
		if e is Dictionary:
			things.append({"id": StringName(str(e.get("id", ""))), "count": maxi(int(e.get("count", 1)), 1)})
		else:
			things.append({"id": StringName(str(e)), "count": 1})
	g["items"] = things.filter(func(t: Dictionary) -> bool: return t.id != &"")
	return g


# --- Start, save and load --------------------------------------------------

## The price of a night at The Last Hearth (SaveGame owns it).
static func lodging_cost() -> int:
	return SaveGame.NIGHT_COST


## Called by the menus and the intro before they read anything.
## - A loaded save with menu data: restore it.
## - A journey started from the title screen (SaveGame.loaded) without menu
##   data yet: an honest new character (starter kit, no sample loot/quests).
## - Otherwise (main.tscn run directly, tests): the full sample character so
##   every screen has something in it.
static func ensure_started() -> void:
	if started:
		return
	started = true
	if SaveGame.loaded:
		var data: Dictionary = SaveGame.extra.get("player_data", {})
		if not data.is_empty():
			from_dict(data)
			gold = SaveGame.gold
			return
		_start_fresh(SaveGame.gold)
	else:
		_start_sample()
	favorites = {}
	_know_it_all()


## Writes everything into SaveGame.extra (and to disk if to_disk).
static func save(to_disk := true) -> void:
	if not SaveGame.loaded or not started:
		return
	SaveGame.extra["player_data"] = to_dict()
	SaveGame.gold = gold
	if to_disk:
		SaveGame.save()


static func to_dict() -> Dictionary:
	return {
		"version": 1, "player_name": player_name, "gold": gold,
		"gold_earned": gold_earned, "gold_owed": gold_owed, "level": level, "xp": xp,
		"skill_points": skill_points, "learned": learned.duplicate(),
		"mastery": mastery.duplicate(),
		"carried_xp": carried_xp, "ability_slots": ability_slots.map(func(x): return String(x)),
		"quick_item": quick_item, "respecs": respecs, "bosses_slain": bosses_slain.duplicate(),
		"bag": bag.duplicate(true), "bag_capacity": bag_capacity, "equipment": equipment.duplicate(),
		"outfits": outfits.duplicate(), "weapon_sets": weapon_sets.duplicate(true), "active_set": active_set,
		"arrows_given": arrows_given, "gear_dry": gear_dry, "first_find": first_find, "rival_fought": rival_fought, "first_card": first_card.duplicate(), "looked": looked.duplicate(), "favorites": favorites.duplicate(),
		"quests": quests.duplicate(true), "tracked_quest": tracked_quest,
		"friends": friends.duplicate(true), "requests": requests.duplicate(),
		"grudges": grudges.duplicate(true), "duel_record": duel_record,
	}


static func from_dict(d: Dictionary) -> void:
	player_name = d.get("player_name", player_name)
	gold = int(d.get("gold", 0))
	level = int(d.get("level", 1))
	gold_earned = int(d.get("gold_earned", guess_earned(level, gold)))
	gold_owed = int(d.get("gold_owed", 0))
	xp = int(d.get("xp", 0))
	skill_points = int(d.get("skill_points", 0))
	learned = {}
	var ld: Dictionary = d.get("learned", {})
	for k in ld:
		learned[StringName(str(k))] = int(ld[k])
	mastery = {}
	var md: Dictionary = d.get("mastery", {})
	for k in md:
		mastery[str(k)] = int(md[k])
	carried_xp = int(d.get("carried_xp", 0))
	ability_slots = [&"", &"", &"", &""]
	var slots: Array = d.get("ability_slots", [])
	for i in mini(slots.size(), 4):
		ability_slots[i] = StringName(str(slots[i]))
	quick_item = str(d.get("quick_item", ""))
	respecs = int(d.get("respecs", 0))
	bosses_slain = d.get("bosses_slain", []).duplicate()
	bag = d.get("bag", []).duplicate(true)
	bag_capacity = int(d.get("bag_capacity", Outfitting.BASE_ROOM))
	equipment = d.get("equipment", {}).duplicate()
	# Saves from before harnesses and packs have none of these three.
	outfits = d.get("outfits", {}).duplicate()
	weapon_sets = d.get("weapon_sets", [{}]).duplicate(true)
	active_set = int(d.get("active_set", 0))
	fit_outfits()
	quests = d.get("quests", []).duplicate(true)
	tracked_quest = StringName(d.get("tracked_quest", ""))
	friends = d.get("friends", []).duplicate(true)
	requests = d.get("requests", []).duplicate()
	grudges = d.get("grudges", []).map(_whole_grudge)
	duel_record = d.get("duel_record", Vector2i.ZERO)
	arrows_given = bool(d.get("arrows_given", false))
	gear_dry = int(d.get("gear_dry", 0))
	first_find = bool(d.get("first_find", false))
	rival_fought = bool(d.get("rival_fought", int(d.get("level", 1)) >= 8 or not d.get("grudges", []).is_empty()))
	first_card = d.get("first_card", {}).duplicate()
	favorites = d.get("favorites", {}).duplicate()
	if d.has("looked"):
		looked = d.looked.duplicate()
	else:
		_know_it_all()
	_first_arrows()
	notifier.changed.emit("all")


## A new climber: plain gear on, a little bread, empty purse, no quests (the
## intro publishes the first one), a couple of skill points to try.
static func _start_fresh(start_gold: int) -> void:
	player_name = PlayerChoice.display_name()
	gold = start_gold
	gold_earned = maxi(start_gold, 0)
	gold_owed = 0
	level = 1
	xp = 0
	skill_points = 1
	bag = []
	equipment = {}
	quests = []
	tracked_quest = &""
	grudges = []
	requests = []
	friends = []
	learned = {}
	mastery = {}
	quick_item = ""
	carried_xp = 0
	ability_slots = [&"", &"", &"", &""]
	respecs = 0
	bosses_slain = []
	bag_capacity = Outfitting.BASE_ROOM
	outfits = {}
	weapon_sets = [{}]
	active_set = 0
	arrows_given = false
	gear_dry = 0
	first_find = false
	rival_fought = false
	first_card = {}
	duel_record = Vector2i.ZERO
	if catalog_has("all_ids"):
		var all: Array = Array(catalog().call("all_ids"))
		for want in ["main_hand", "chest", "feet"]:
			var pool := all.filter(func(i):
				var it := item(i)
				return it.slot == want and int(it.get("tier", 1)) <= 1 and it.rarity == "common" and not it.get("two_handed", false))
			if not pool.is_empty():
				add_item(pool[0])
				# Townsfolk keep their own clothes on: the armour waits in the bag.
				if want == "main_hand" or not ClassCatalog.starts_in_town(PlayerChoice.class_id):
					equip(bag.size() - 1)
	add_item(&"hearthbread", 2)
	notifier.changed.emit("all")


static func _start_sample() -> void:
	player_name = PlayerChoice.display_name()
	gold = 12
	gold_earned = 12
	gold_owed = 0
	level = 2
	xp = 45
	skill_points = 2
	outfits = {}
	weapon_sets = [{}]
	active_set = 0
	arrows_given = false
	gear_dry = 0
	first_find = false
	rival_fought = false
	first_card = {}
	bag_capacity = Outfitting.BASE_ROOM
	_seed_items()
	_seed_quests()
	_seed_people()
	learned = {&"martial_edge": 1, &"wander_pack": 1}
	quick_item = ""
	carried_xp = 0
	ability_slots = [&"", &"", &"", &""]


static func _seed_items() -> void:
	# A modest first-day kit: low-tier gear from the armory (when it exists)
	# plus loot, supplies and a relic from the sample list.
	var ids: Array = []
	if catalog_has("all_ids"):
		var cat := catalog()
		var pick := func(where: Callable, n: int) -> void:
			var all: Array = Array(cat.call("all_ids")).filter(func(i): return where.call(item(i)))
			all.shuffle()
			ids.append_array(all.slice(0, n))
		pick.call(func(it): return it.slot == "main_hand" and int(it.get("tier", 1)) <= 2 and not it.get("two_handed", false), 3)
		pick.call(func(it): return it.slot == "main_hand" and it.get("two_handed", false) and int(it.get("tier", 1)) <= 2, 1)
		pick.call(func(it): return it.slot == "off_hand" and int(it.get("tier", 1)) <= 2, 1)
		pick.call(func(it): return it.kind == "weapon" and it.rarity in ["rare", "epic"], 1)
		for slot in ["head", "chest", "hands", "legs", "feet"]:
			pick.call(func(it): return it.slot == slot and int(it.get("tier", 1)) <= 1, 1)
		for id in SAMPLE_ITEMS:
			if not SAMPLE_ITEMS[id].kind in ["weapon", "armor"]:
				ids.append(id)
	else:
		ids = SAMPLE_ITEMS.keys()
	for id in ids:
		add_item(id, 3 if item(id).kind in STACKING else 1)
	# Start with a few things on.
	for want in ["main_hand", "chest", "head", "feet"]:
		for i in bag.size():
			var it := item(bag[i].id)
			if it.slot == want and not it.get("two_handed", false):
				equip(i)
				break


static func _seed_quests() -> void:
	add_quest({
		"id": &"a_bed_for_the_night", "title": "A Bed for the Night", "category": "main",
		"giver": "Maren, Keeper of the Accord", "location": "The Last Hearth",
		"description": "The Outpost gives every newcomer one night's grace. After that, a bed at The Last Hearth costs %d gold. Cross the Wall, bring back something worth selling, and pay your way.\n\nThe Outpost is safe. The other side is not." % lodging_cost(),
		"objectives": [
			{"text": "Rest your first night at The Last Hearth", "progress": 1, "goal": 1},
			{"text": "Cross the Wall by the open door in the cave", "progress": 0, "goal": 1},
			{"text": "Bring back loot from the land beyond", "progress": 0, "goal": 3},
			{"text": "Sell it at the Loot Exchange", "progress": 0, "goal": 1},
			{"text": "Pay for a second night (%d gold)" % lodging_cost(), "progress": 0, "goal": 1},
		],
		"rewards": {"xp": 120, "items": [&"hearthbread"]},
	})
	add_quest({
		"id": &"cartographers_survey", "title": "The Cartographer's Survey", "category": "outpost",
		"giver": "Ilse Vane, Cartographer", "location": "Cartographer's Tower",
		"description": "Ilse keeps a map of every shaft and where it opens. Half of it is guesswork. Walk three shafts she has never confirmed and tell her what you saw.",
		"objectives": [
			{"text": "Survey shafts beyond the Wall", "progress": 1, "goal": 3},
			{"text": "Return to the Cartographer's Tower", "progress": 0, "goal": 1},
		],
		"rewards": {"gold": 45, "xp": 80, "items": [&"map_fragment_deepwood"]},
	})
	add_quest({
		"id": &"embers_for_the_forge", "title": "Embers for the Forge", "category": "outpost",
		"giver": "Holt, the Emberforge smith", "location": "Emberforge Smithy",
		"description": "The forge is running cold. Cinder ore glows in the cracks of the Ashen Reach, if you can dig it out before something notices you.",
		"objectives": [{"text": "Gather cinder ore in the Ashen Reach", "progress": 3, "goal": 8}],
		"rewards": {"gold": 30, "xp": 60},
	})
	add_quest({
		"id": &"the_mirefen_lantern", "title": "The Lantern in the Mirefen", "category": "bounty",
		"giver": "Notice board, Warden's Gate", "location": "Mirefen Shallows",
		"description": "Three crossers have followed a lantern into the Mirefen this week. None came back. The Wardens pay for proof of what carries it.",
		"objectives": [
			{"text": "Find the lantern-bearer in the Mirefen", "progress": 0, "goal": 1},
			{"text": "Bring back proof", "progress": 0, "goal": 1},
		],
		"rewards": {"gold": 150, "xp": 200},
	})
	tracked_quest = &"a_bed_for_the_night"


static func _seed_people() -> void:
	var names: Array = NpcBrain.NAMES.duplicate()
	var in_town := ["Market Row", "The Ledge tavern", "Duel Ring"]
	var beyond := ["The Deepwood", "Sunscar Mesa", "Frostpeak Ledge"]
	var statuses := ["outpost", "beyond", "outpost", "beyond", "offline", "outpost", "offline", "beyond"]
	var seen := ["2 hours ago", "yesterday"]
	for i in 8:
		var st: String = statuses[i]
		var where := ""
		if st == "outpost":
			where = in_town.pop_front()
		elif st == "beyond":
			where = beyond.pop_front()
		add_friend({
			"name": names[i], "class_id": ClassCatalog.NPC_IDS[i % ClassCatalog.NPC_IDS.size()],
			"level": 2 + (i * 7) % 11, "status": st, "where": where,
			"last_seen": seen.pop_front() if st == "offline" else "",
			"duels": Vector2i((i * 3) % 5, (i * 2) % 4),
		})
	requests = [names[9], names[11]]
	add_grudge({"killer": names[10], "class_id": "dragon", "where": "Redrock Canyon",
			"items": [&"emberforge_maul" if catalog() == null else bag[0].id], "gold": 18, "when": "Last night"})
	duel_record = Vector2i(3, 1)
