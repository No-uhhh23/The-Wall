class_name LootCatalog
extends RefCounted
## Everything you can find beyond the Wall that isn't a weapon or armour:
## monster parts, herbs, ores, gems, treasures, curios, trinkets (rings and
## amulets that really do something when worn), relics, region maps and
## elixirs. Each entry also says what it looks like (LootModels builds the
## model, tests/loot_icons.gd renders the icon) and which regions it turns up
## in (LootTables builds its drop pools from that).
##
## PlayerData.item(id) asks LootCatalog.get_item(id) after ItemCatalog, so
## every id here works in the bag, shops, stash and loot bags. Items that
## already live in PlayerData (MOB_LOOT, SAMPLE_ITEMS) only get their art
## from ART below: their names and values stay where they are.
##
## Row format (ITEMS):
##   id: [name, category, rarity, value, weight, shape, c1, c2, glow, regions, description, extra]
## category -> kind: material/herb/ore/gem/treasure/curio/trophy = "loot",
##   trinket = "armor" (slot ring/amulet in extra), relic = "relic",
##   map = "map", elixir = "consumable".
## regions: BeyondWorldGen.Biome ints (0 Vale, 1 Deepwood, 2 Frostpeaks,
##   3 Badlands, 4 Mirefen, 5 Ashen, 6 Shimmerglass, 7 Highlands);
##   [] = anywhere; [-1] = never rolled at random (boss/collection only).
## extra: slot, mods (SkillRuntime keys, applied while worn), heal,
##   collection, boss, icon_of (borrow another item's icon until
##   tests/loot_icons.gd has rendered its own).
## Values follow the economy thread's bands; that thread owns the numbers.

const ICON_DIR := "res://art/items/icons/loot/"

const KIND_OF := {
	"material": "loot", "herb": "loot", "ore": "loot", "gem": "loot", "treasure": "loot",
	"curio": "loot", "trophy": "loot", "trinket": "armor", "relic": "relic", "map": "map",
	"elixir": "consumable",
}
const CATEGORY_NAMES := {
	"material": "Monster part", "herb": "Herb", "ore": "Ore", "gem": "Gem", "treasure": "Treasure",
	"curio": "Curio", "trophy": "Boss trophy", "trinket": "Trinket", "relic": "Relic", "map": "Map",
	"elixir": "Elixir",
}
## Words for worn effects (SkillRuntime mod keys).
const MOD_TEXT := {
	"max_health": "+%d health", "max_stamina": "+%d stamina", "max_mana": "+%d mana",
	"health_regen": "+%.1f health per second", "armor": "+%d%% damage reduction",
	"dmg_pct": "+%d%% damage", "dmg_melee_pct": "+%d%% melee damage", "dmg_bow_pct": "+%d%% bow damage",
	"dmg_magic_pct": "+%d%% spell damage", "dmg_blade_pct": "+%d%% blade damage",
	"dmg_blunt_pct": "+%d%% blunt damage", "dmg_heavy_pct": "+%d%% heavy attack damage",
	"crit_chance": "+%d%% critical chance", "move_speed_pct": "+%d%% move speed",
	"stamina_regen_pct": "+%d%% stamina regen", "mana_regen_pct": "+%d%% mana regen",
	"carry": "+%d carry weight", "poise_dmg_pct": "+%d%% stagger",
	"resist_fire": "+%d%% fire resistance", "resist_frost": "+%d%% frost resistance",
	"resist_shadow": "+%d%% shadow resistance", "resist_nature": "+%d%% nature resistance",
	"resist_magic_all": "+%d%% resistance to all magic", "resist_slash": "+%d%% slash resistance",
	"resist_blunt": "+%d%% blunt resistance", "resist_pierce": "+%d%% pierce resistance",
}
## Mod keys whose values are fractions (shown as percent).
const PCT_KEYS := ["armor", "dmg_pct", "dmg_melee_pct", "dmg_bow_pct", "dmg_magic_pct", "dmg_blade_pct",
	"dmg_blunt_pct", "dmg_heavy_pct", "crit_chance", "move_speed_pct", "stamina_regen_pct", "mana_regen_pct",
	"poise_dmg_pct", "resist_fire", "resist_frost", "resist_shadow", "resist_nature", "resist_magic_all",
	"resist_slash", "resist_blunt", "resist_pierce"]

## Sets of curios: hold every piece and they join into the set's item.
const COLLECTIONS := {
	"wanderers_chess": {"name": "The Wanderer's Chessmen", "result": "wanderers_chess_set",
		"pieces": ["chess_vale_knight", "chess_deepwood_rook", "chess_frost_queen", "chess_badlands_bishop",
			"chess_mire_pawn", "chess_ashen_king", "chess_shimmer_bishop", "chess_highland_rook"]},
	"sundered_crown": {"name": "The Sundered Crown", "result": "sundered_crown",
		"pieces": ["crown_shard_sun", "crown_shard_moon", "crown_shard_star", "crown_shard_storm"]},
	"wardens_lanterns": {"name": "Lanterns of the First Wardens", "result": "first_warden_lantern",
		"pieces": ["lantern_wick", "lantern_glass", "lantern_cage"]},
}

const ITEMS := {
	# --- Parts from the monsters added Dec 18 -------------------------------------------------
	&"bramble_pelt": ["Bramblehide Pelt", "material", "uncommon", 18, 3.0, "pelt", "#4a3222", "#3d5a24", "", [0, 1], "A bear's hide grown through with briar. It still flowers in spring.", {}],
	&"bear_claw": ["Bramblehide Claw", "material", "rare", 34, 0.4, "claw", "#efe4c8", "#4a3222", "", [0, 1], "As long as a dagger and nearly as sharp.", {}],
	&"barkplate": ["Barkplate", "material", "uncommon", 16, 2.2, "scale", "#5a4228", "#3d5a24", "#a0ff7a", [1], "A slab of treant bark, hard as oak and faintly warm.", {}],
	&"troll_tusk": ["Rimehide Tusk", "material", "rare", 32, 0.8, "tusk", "#d8ecf8", "#5a7890", "", [2, 7], "Frost never melts off it, even by the forge.", {}],
	&"carver_mandible": ["Dunecarver Mandible", "material", "uncommon", 18, 1.0, "fang", "#c79a52", "#4a2c1a", "", [3], "Built to chew through packed sand. It chews through leather easier.", {}],
	&"witch_fetish": ["Fen Witch Fetish", "material", "rare", 40, 0.3, "pouch", "#3a4a2a", "#c4ff4a", "#c4ff4a", [4], "Reeds, teeth and a knot of hair. It mutters if you hold it to your ear.", {}],
	&"wraith_ash": ["Wraith Ash", "material", "uncommon", 15, 0.2, "pouch", "#2a1c1a", "#ff7a2a", "#ffb04a", [5], "Ash that never cools. Keep it away from your pack straps.", {}],
	&"mantis_blade": ["Glassblade Scythe", "material", "rare", 38, 0.6, "claw", "#a0f0ff", "#4a8a7a", "#c8ffff", [6], "A crystal sickle that sings when the wind crosses it.", {}],
	&"aurochs_hide": ["Aurochs Hide", "material", "uncommon", 16, 3.5, "pelt", "#2e2622", "#6a5a48", "", [7, 0], "Thick enough to stop an arrow. Heavy enough to stop you.", {}],
	&"stormhorn": ["Stormhorn", "material", "rare", 36, 1.2, "tusk", "#e8e0cc", "#5a8ab0", "#a0d8ff", [7], "Crackles in dry weather. Bowyers fight over them.", {}],
	# --- Monster parts the mob catalog drops that had no entry --------------------------------
	&"briar_pelt": ["Briar Pelt", "material", "uncommon", 16, 1.8, "pelt", "#6b4a2e", "#3d5a24", "", [0], "Fur woven through with thorns. The tanner wears two pairs of gloves for these.", {}],
	&"glowcap": ["Glowcap", "herb", "common", 7, 0.2, "mushroom", "#3f6a8a", "#e6dcc0", "#7fe0ff", [1, 4], "A mushroom that lights the forest floor. Lily brews it into night-eye drops.", {}],
	&"spore_sac": ["Spore Sac", "material", "uncommon", 18, 0.4, "sac", "#a3b55a", "#6e7d34", "#d8ff7a", [1, 4], "Squeeze it and the air turns green. Don't squeeze it.", {}],
	&"wyrm_scale": ["Wyrm Scale", "material", "uncommon", 22, 0.6, "scale", "#9fc8e0", "#e8f6ff", "", [2], "Blue-white and colder than the ice it was found on.", {}],
	&"basilisk_scale": ["Basilisk Scale", "material", "uncommon", 20, 0.6, "scale", "#c79a52", "#7a5a2c", "", [3], "Sand-gold and rough as a whetstone. Armourers sew them into gauntlets.", {}],
	&"strider_leg": ["Strider Leg", "material", "common", 9, 1.0, "bone", "#5a5236", "#2c2a1c", "", [4], "Long, jointed and hollow. Fen folk make flutes from them.", {}],
	&"bog_bile": ["Bog Bile", "material", "uncommon", 15, 0.5, "vial", "#7f9a2e", "#3a4a18", "#c4ff4a", [4], "Bottled, it still eats through the cork in a week.", {}],
	&"ember_hide": ["Ember Hide", "material", "uncommon", 24, 1.8, "pelt", "#4a2a20", "#d4602a", "#ff8a3a", [5], "The hide of a magma hound. Embers still crawl through the fur.", {}],
	&"prism_antler": ["Prism Antler", "material", "rare", 48, 1.4, "antler", "#c9b8f0", "#8f7ed0", "#d9c8ff", [6], "Crystal grown in the shape of antlers. It sings when the wind blows through it.", {}],
	&"shimmer_hide": ["Shimmer Hide", "material", "uncommon", 20, 1.6, "pelt", "#b8a8d8", "#e8e0ff", "", [6], "Pale fur that shifts colour as you turn it.", {}],
	&"gryphon_feather": ["Gryphon Feather", "material", "common", 9, 0.1, "feather", "#b98a4e", "#f0e4c8", "", [2, 7], "As long as your arm. Fletchers pay well for a matched set.", {}],
	&"gryphon_talon": ["Gryphon Talon", "material", "rare", 36, 0.4, "claw", "#2e2a26", "#c8b890", "", [2, 7], "Hooked, black and sharp enough to open a helm.", {}],
	&"revenant_steel": ["Revenant Steel", "ore", "uncommon", 20, 1.5, "ingot", "#5a6878", "#9ab0c8", "#7fb4ff", [], "Old Wardens' steel, cold to the touch. It remembers who carried it.", {}],
	&"old_coin": ["Old Coin", "treasure", "common", 6, 0.05, "coin", "#b08a3e", "#6a5228", "", [], "Stamped with a king nobody remembers. Quillon buys them by the handful.", {}],
	&"tarnished_sigil": ["Tarnished Sigil", "treasure", "rare", 45, 0.2, "sigil", "#8a7a58", "#4a4434", "", [], "A Warden's badge of rank, gone green. Someone carried it to the end.", {}],
	&"prism_shard": ["Prism Shard", "gem", "rare", 52, 0.4, "crystal", "#bfa8ff", "#7058c0", "#e0d0ff", [6], "Broken off the Glasswarden. Light inside it moves on its own.", {}],
	# Parts the Dec 18 monsters dropped before they had an entry of their own.
	&"moonshell_plate": ["Moonshell Plate", "material", "epic", 60, 2.0, "scale", "#bdb8c0", "#6f7690", "#9fc4ff", [6], "A piece of Moonfall. Cratered outside, smooth inside, and it weighs a little less than it should.", {}],
	&"mossback_scute": ["Mossback Scute", "material", "common", 8, 1.2, "scale", "#5a5a3c", "#4e7a34", "", [0, 4], "A shield-sized plate of shell. The moss on it is still growing.", {}],
	&"thornkin_twig": ["Thornkin Twig", "material", "common", 5, 0.2, "log", "#5a4228", "#4e7a34", "", [0, 1], "Snap it and it swears at you, very quietly.", {}],
	&"dusk_membrane": ["Dusk Membrane", "material", "common", 8, 0.2, "pelt", "#2e2638", "#5a4a70", "", [1, 4, 7], "Bat wing, thin as paper and tougher than sailcloth.", {}],
	&"bat_fang": ["Duskwing Fang", "material", "uncommon", 14, 0.1, "fang", "#efe4c8", "#5a4a70", "", [1, 4, 7], "Needle-fine. It leaves a hole you only notice later.", {}],
	&"centipede_plate": ["Centipede Plate", "material", "common", 9, 0.9, "scale", "#5a2c1a", "#2c1a14", "", [1, 4, 5, 3], "One of about forty. It clicks when it is near the others.", {}],
	&"glass_scute": ["Glass Scute", "material", "uncommon", 15, 1.4, "scale", "#b8e8f0", "#8f7ed0", "#d9c8ff", [6], "Shell turned to crystal. Smiths temper silver against it.", {}],
	&"sandscale_hide": ["Sandscale Hide", "material", "uncommon", 13, 1.0, "pelt", "#c79a52", "#7a5a2c", "", [3], "Dry, pebbled and very good at not being cut.", {}],
	&"rimefang_tooth": ["Rimefang Tooth", "material", "uncommon", 15, 0.2, "fang", "#e8f6ff", "#7ab0d8", "", [2, 7], "Cold enough to stick to your glove.", {}],
	&"crab_shell": ["Mudclaw Shell", "material", "common", 8, 1.4, "scale", "#8a4a34", "#4a3222", "", [4, 0], "Thick, ridged and hard to argue with.", {}],
	# --- What the creatures of the round land leave behind (only from them) -------------------
	&"hoar_wool": ["Hoar Wool", "material", "uncommon", 18, 2.2, "wool", "#6a4a34", "#d8e4ee", "", [-1], "Never quite thaws. Frostpeak mothers line cradles with it, and the babies sleep till spring.", {}],
	&"mammoth_ivory": ["Mammoth Ivory", "material", "rare", 64, 6.0, "tusk", "#e6d8b8", "#7a5a3a", "", [-1], "Ringed like a tree. Count far enough back and there was no Wall.", {}],
	&"lynx_brush": ["Lynx Brush", "material", "uncommon", 20, 0.3, "pelt", "#dfe6ec", "#3a3f48", "", [-1], "It sweeps its own tracks away with this. Thieves pay double.", {}],
	&"hush_antler": ["Hush Antler", "material", "rare", 42, 1.6, "antler", "#6f6450", "#5f7a4c", "", [-1], "Knock on it. Go on. Nothing.", {}],
	&"old_mans_beard": ["Old Man's Beard", "material", "common", 10, 0.2, "moss", "#9aa886", "#c8d0b4", "", [-1], "Lichen off an elk that stood still too long. Good for burns, bad for conversation.", {}],
	&"veil_skin": ["Veil Skin", "material", "uncommon", 22, 0.4, "wing", "#d06a4a", "#f0c08a", "", [-1], "Folds to the size of a coin. Lampmakers on the far side want nothing else.", {}],
	&"thunder_quill": ["Thunder Quill", "material", "common", 11, 0.2, "arrows", "#e6dfcc", "#1c1716", "", [-1], "It hums before rain. Do not keep one in your boot.", {}],
	&"obsidian_horn": ["Obsidian Horn", "material", "rare", 58, 4.0, "horn", "#17141a", "#5a4a6a", "", [-1], "Black glass all the way through, and still warm at the root.", {}],
	&"ash_hide": ["Ash Hide", "material", "uncommon", 19, 3.0, "pelt", "#4a4442", "#8a7e76", "", [-1], "Beat it and it smokes. Smiths wear nothing else under the apron.", {}],
	&"lakemaw_tooth": ["Lakemaw Tooth", "material", "uncommon", 17, 0.4, "fang", "#d8d2b0", "#5a6242", "", [-1], "They grow a new row each summer. This one had a boot buckle behind it.", {}],
	&"lakemaw_scute": ["Lakemaw Scute", "material", "uncommon", 21, 1.8, "scale", "#46523a", "#7a8a54", "", [-1], "A plate off its back, with a little garden still growing on it.", {}],
	&"moon_pelt": ["Moon Pelt", "material", "uncommon", 24, 0.9, "pelt", "#1c1c28", "#eef2ff", "#dfe8ff", [-1], "Nine moons down the back. On the night of the new one, you cannot find it.", {}],
	&"owl_plume": ["Whiteout Plume", "material", "common", 10, 0.1, "feather", "#eef2f4", "#8a96a4", "", [-1], "Drop it and listen. You will not hear it land.", {}],
	&"skua_quill": ["Storm Quill", "material", "common", 8, 0.1, "feather", "#5a4636", "#f0ead8", "", [-1], "White at the root, like the flash you see before it takes your hat.", {}],
	&"cloud_silk": ["Cloud Silk", "material", "rare", 48, 0.1, "spool", "#b8c4e0", "#f4f6ff", "#c8dcff", [-1], "Shed by the rays along the brink. Tie down the loose end.", {}],
	&"wreck_plank": ["Drowned Plank", "material", "common", 7, 3.0, "log", "#5a5a4e", "#2e3a34", "", [-1], "Black oak, bored by worms, off a ship that never had a sea to sail.", {}],
	&"figurehead": ["The Smiling Figurehead", "treasure", "rare", 72, 5.0, "idol", "#b89a6a", "#4a7a86", "", [-1], "She has been smiling under a crab for sixty years. It takes a certain character.", {}],
	&"sun_honey": ["Sun Honey", "material", "uncommon", 23, 0.6, "jar", "#e8a030", "#8a5a1c", "#ffc850", [-1], "Noon, kept in a beetle. Warm to the hand at midnight.", {}],
	&"scarab_case": ["Sunjar Wing Case", "material", "uncommon", 18, 0.7, "scale", "#2f6a5a", "#d8a83a", "", [-1], "Hold it to the light and there is a small desert in it.", {}],
	&"vent_heart": ["Vent Heart", "material", "rare", 55, 2.4, "heart", "#2c2422", "#ff7a2a", "#ff8a3a", [-1], "It goes on breathing out. Keep it off the straw.", {}],
	&"cobra_veil": ["Cobra Veil", "material", "uncommon", 20, 0.3, "spool", "#e4d4b4", "#a84a2a", "", [-1], "A bride's veil, by the stitching. The snake had it from somebody.", {}],
	&"false_wick": ["False Wick", "material", "uncommon", 26, 0.2, "wick", "#ffb050", "#3a2e22", "#ffb454", [-1], "It burns under water. That was the whole trick, and the whole crime.", {}],
	&"gale_pennon": ["Gale Pennon", "treasure", "uncommon", 24, 0.4, "scroll", "#24406a", "#d8dce0", "", [-1], "Windhallow blue. It still points into the wind, indoors.", {}],
	&"reeves_vane": ["The Reeve's Vane", "trophy", "epic", 260, 3.0, "idol", "#4f8a78", "#a8743c", "", [-1], "The copper gull off Windhallow's highest tower. It turns to face whoever is about to lie to you.", {"boss": true}],
	# Boss trophies
	&"forgebound_core": ["Forgebound Core", "trophy", "epic", 230, 2.5, "core", "#3a2a26", "#ff7a2a", "#ff9a3a", [-1], "What drove Kharzul. It turns toward the nearest anvil.", {"boss": true}],
	&"warlord_sigil": ["Warlord's Sigil", "trophy", "epic", 170, 0.4, "sigil", "#d8a84e", "#8a2a1c", "#ffd27a", [-1], "The badge of a warlord the sun itself turned away from.", {"boss": true}],
	&"relic_forge_ember": ["Ember of the First Forge", "relic", "legendary", 1300, 1.0, "crystal", "#ff7a2a", "#3a2a26", "#ffb04a", [-1], "The coal Kharzul was chained to guard. It has never needed air.", {}],
	&"relic_frozen_tear": ["The Frozen Tear", "relic", "legendary", 1200, 0.5, "gem", "#c8f0ff", "#5a88b0", "#c8f0ff", [-1], "Rimecoil wept once, over the falls. This is it.", {}],
	&"relic_sunscar_banner": ["Banner of the Sunscar Host", "relic", "legendary", 1150, 1.5, "scroll", "#8a2a1c", "#d8a84e", "#ffd27a", [-1], "Four hundred marched under it. The cloth is still warm.", {}],
	&"tyrant_crown_shard": ["Tyrant's Crown Shard", "trophy", "epic", 160, 0.8, "crystal", "#a8d8f0", "#5a88b0", "#c8f0ff", [-1], "A spike of Hrimgar's ice crown. It does not melt, even in the forge.", {"boss": true}],
	&"hollow_crown": ["The Hollow Crown", "trophy", "epic", 220, 1.2, "crown", "#3a3448", "#8a7ab0", "#9a7aff", [-1], "The Hollow King's crown, empty in the middle where a jewel was torn out.", {"boss": true}],
	&"ember_plate": ["Ember Plate", "trophy", "epic", 180, 3.0, "plate", "#3a2a26", "#d4602a", "#ff7a2a", [-1], "A breastplate shard from Varkhul. The metal is still glowing from the inside.", {"boss": true}],
	&"warden_core": ["Glasswarden Core", "trophy", "epic", 240, 1.5, "core", "#d0c0ff", "#7a68c0", "#e8dcff", [-1], "The heart of a crystal golem. Hold it up and the room fills with colour.", {"boss": true}],
	&"ironhide": ["Ironhide", "trophy", "epic", 150, 4.0, "pelt", "#4a4440", "#8a8278", "", [-1], "Old Gnasher's hide, studded with a hundred broken arrowheads.", {"boss": true}],
	&"wyrm_fang": ["Dune Wyrm Fang", "trophy", "epic", 200, 2.0, "fang", "#e8dcc0", "#a08a60", "", [-1], "Longer than a sword. The Exchange keeps one over the door.", {"boss": true}],
	&"mother_heart": ["Heart of the Bog Mother", "trophy", "epic", 250, 2.0, "heart", "#5a7a2a", "#2c3a14", "#b4ff5a", [-1], "It still beats when it rains.", {"boss": true}],
	# Boss relics
	&"relic_frostfang": ["Frostfang", "relic", "legendary", 1200, 1.0, "fang", "#d8f0ff", "#7ab0d8", "#c8f0ff", [-1], "Hrimgar's own tooth, cut into a talisman by someone braver than you. Snow falls around it indoors.", {"boss": true}],
	&"relic_hollow_seal": ["Seal of the Hollow King", "relic", "legendary", 1300, 0.6, "sigil", "#2c2838", "#9a7aff", "#9a7aff", [-1], "The seal that sent the Highland legions to die. The wax it presses is always black.", {"boss": true}],
	&"relic_dusk_brand": ["The Dusk Brand", "relic", "legendary", 1250, 1.2, "brand", "#3a2a26", "#ff7a2a", "#ff9a3a", [-1], "Varkhul's branding iron, still red. Every knight of Duskhold bore its mark.", {"boss": true}],
	&"relic_glass_eye": ["The Glass Eye", "relic", "legendary", 1400, 0.4, "eye", "#e8e0ff", "#7058c0", "#d8c8ff", [-1], "The Glasswarden's eye. Look through it and you can see the wind.", {"boss": true}],
	&"relic_boar_king": ["Tusk of the Boar King", "relic", "legendary", 900, 2.5, "tusk", "#efe4c8", "#8a6a3a", "#ffe08a", [-1], "Old Gnasher's great tusk, carved along its length with every hunter it killed.", {"boss": true}],
	&"relic_sunken_eye": ["Eye of the Sunken Colossus", "relic", "legendary", 1350, 1.8, "orb", "#d8a84e", "#6a4a20", "#ffd27a", [-1], "Taken from Sandmaw's belly. It is the colossus's eye, and it is still looking for its body.", {"boss": true}],
	&"relic_drowned_idol": ["The Drowned Idol", "relic", "legendary", 1600, 3.0, "idol", "#3a6a5a", "#a8d8c0", "#7affd8", [-1], "Green stone that drips no matter how long it's been dry. The Drowned Temple was built to hold it.", {"boss": true}],

	# --- Anywhere: gems, coin, everyday treasures ------------------------------------------------
	&"rough_garnet": ["Rough Garnet", "gem", "common", 10, 0.1, "gem", "#8a1f2a", "#c84a50", "", [], "Dull until it's cut. Then it looks like a drop of wine.", {}],
	&"river_pearl": ["River Pearl", "gem", "uncommon", 22, 0.05, "pearl", "#ece4d8", "#c8b8c8", "", [0, 1, 4], "Not perfectly round, which is how you know it's real.", {}],
	&"moonstone": ["Moonstone", "gem", "uncommon", 25, 0.1, "gem", "#d8e0f0", "#9ab0d8", "#e8f0ff", [2, 6, 7], "Brighter at night. Lovers in the outpost trade them before a crossing.", {}],
	&"amber_drop": ["Amber Drop", "gem", "common", 12, 0.1, "pearl", "#d8902e", "#8a5414", "", [0, 1], "A beetle is trapped inside, older than the Wall.", {}],
	&"cut_sapphire": ["Cut Sapphire", "gem", "rare", 48, 0.1, "gem", "#2a4ab0", "#7a9aff", "", [2, 4, 6], "Square-cut by a jeweller who died long before you found it.", {}],
	&"cut_emerald": ["Cut Emerald", "gem", "rare", 48, 0.1, "gem", "#1f8a4a", "#7affb0", "", [0, 1, 4], "Green as the Vale in spring. The Relic Vault's clerk sighs when she sees one.", {}],
	&"cut_ruby": ["Cut Ruby", "gem", "rare", 52, 0.1, "gem", "#b01f2e", "#ff7a7a", "", [3, 5], "Warm in the hand. The Ashen folk say they are dragons' tears.", {}],
	&"star_diamond": ["Star Diamond", "gem", "epic", 140, 0.1, "gem", "#f0f4ff", "#c8d8ff", "#ffffff", [2, 6, 7], "A diamond with a six-pointed star caught inside it. There are maybe a dozen in the world.", {}],
	&"silver_ingot": ["Silver Ingot", "ore", "uncommon", 30, 1.5, "ingot", "#c8ccd8", "#8a90a0", "", [], "Stamped with the old mint mark of the Wall. Clean, heavy and easy to sell.", {}],
	&"gold_ingot": ["Gold Ingot", "ore", "rare", 75, 2.0, "ingot", "#e0b04e", "#a07020", "", [], "Gold bar from a treasury that no longer exists.", {}],
	&"coin_purse": ["Coin Purse", "treasure", "common", 14, 0.3, "purse", "#6a4a2e", "#c8a050", "", [], "Somebody's whole savings. They won't be needing it.", {}],
	&"silver_goblet": ["Silver Goblet", "treasure", "uncommon", 28, 0.6, "goblet", "#c8ccd8", "#8a90a0", "", [], "Dented from being thrown at someone in anger.", {}],
	&"gilded_chalice": ["Gilded Chalice", "treasure", "rare", 60, 0.8, "goblet", "#e0b04e", "#8a1f2a", "", [], "Set with garnets. Kings drank from this, or at least people who wanted to look like kings.", {}],
	&"old_war_horn": ["Old War Horn", "treasure", "uncommon", 26, 1.0, "warhorn", "#d8c8a0", "#6a4a2e", "", [0, 7], "Blow it and every crow in the valley takes off.", {}],
	&"jewelled_dagger_hilt": ["Jewelled Hilt", "treasure", "rare", 55, 0.4, "hilt", "#e0b04e", "#2a4ab0", "", [], "The blade is long gone. The hilt alone is worth a good sword.", {}],
	&"ancient_tablet": ["Ancient Tablet", "curio", "rare", 45, 2.0, "tablet", "#8a8478", "#5a544a", "#7affd8", [], "Writing in a script nobody at the outpost can read, though the runesmith pretends to.", {}],
	&"wardens_journal": ["A Warden's Journal", "curio", "uncommon", 24, 0.5, "book", "#5a3a2a", "#c8a050", "", [], "The last entries are written in a shaking hand. Collectors pay for the stories.", {}],

	# --- Elixirs (anywhere, from chests) --------------------------------------------------------
	&"wild_honey": ["Wild Honey", "elixir", "common", 6, 0.3, "jar", "#d8902e", "#e8dcc0", "", [0, 1, 7], "Comb honey from a hollow tree. Restores 30 health.", {"heal": 30}],
	&"wayfarers_draught": ["Wayfarer's Draught", "elixir", "uncommon", 18, 0.3, "potion", "#c84a50", "#e8dcc0", "#ff6a6a", [], "A traveller's flask of strong red tonic. Restores 60 health.", {"heal": 60}],
	&"emberroot_brew": ["Emberroot Brew", "elixir", "rare", 32, 0.3, "potion", "#d4602a", "#3a2a26", "#ff8a3a", [5, 3], "Burns all the way down. Restores 110 health.", {"heal": 110}],
	&"phoenix_tears": ["Phoenix Tears", "elixir", "epic", 90, 0.2, "potion", "#ffd27a", "#e0b04e", "#ffe8a0", [5, 6], "Three drops in a crystal vial. Restores 200 health.", {"heal": 200}],

	# --- Maps (used up to mark an X: TreasureMaps; the regions' own fragments are further down) ----
	&"map_scrap": ["Torn Map Scrap", "map", "uncommon", 18, 0.1, "map", "#d8c8a0", "#6a4a2e", "", [], "The corner of somebody's map. The rest is gone, but the cross is on this piece.", {}],
	&"map_wardens_survey": ["Warden's Survey Sheet", "map", "epic", 120, 0.1, "map", "#e8dcc0", "#2a4a6a", "#a0c8ff", [], "Drawn by the Wardens in blue ink, for Wardens. One place on it is circled three times.", {}],
	&"map_kings_chart": ["Chart of the Dead Kings", "map", "legendary", 320, 0.2, "map", "#f0dca0", "#8a1f2a", "#ffd27a", [], "Gold leaf on calfskin. Every king who owned it added one line, and none of them came back for what it shows.", {}],

	# --- The Verdant Vale (0) -----------------------------------------------------------------
	&"sunpetal": ["Sunpetal", "herb", "common", 7, 0.1, "flower", "#f0c040", "#4a7a2a", "", [0], "Turns to follow you as you walk past. The apothecary dries it for tea.", {}],
	&"shepherds_bell": ["Shepherd's Bell", "treasure", "common", 12, 0.4, "bell", "#b08a3e", "#6a4a2e", "", [0], "Bronze, worn smooth. The flock it called is long gone.", {}],
	&"vale_brooch": ["Vale Brooch", "treasure", "uncommon", 30, 0.1, "brooch", "#c8ccd8", "#1f8a4a", "", [0], "A silver leaf pin with an emerald dewdrop.", {}],
	&"ring_of_greenmeadow": ["Ring of Greenmeadow", "trinket", "uncommon", 70, 0.05, "ring", "#c8ccd8", "#1f8a4a", "#a0ff7a", [0], "A silver band set with a sprig of living clover.", {"slot": "ring", "mods": {"max_health": 15, "health_regen": 0.5}}],
	&"harvest_charm": ["Harvest Charm", "trinket", "rare", 120, 0.1, "amulet", "#d8902e", "#e8dcc0", "#ffd27a", [0], "Braided wheat around a bead of amber. Farmers say it keeps the legs strong.", {"slot": "amulet", "mods": {"max_stamina": 20, "stamina_regen_pct": 0.1}}],
	&"relic_first_seed": ["The First Seed", "relic", "epic", 420, 0.2, "seed", "#8a6a3a", "#3a5a24", "#a0ff7a", [0], "A seed the size of a fist. They say the whole Vale grew from its sister.", {}],
	&"map_fragment_vale": ["Map Fragment: Verdant Vale", "map", "rare", 35, 0.1, "map", "#e8dcc0", "#4a7a2a", "", [0], "A shepherd's map of the Vale, with the good grazing marked and the bad places scratched out.", {}],
	&"chess_vale_knight": ["Ivory Knight", "curio", "rare", 60, 0.2, "chess", "#efe4c8", "#8a6a3a", "", [0], "One of the Wanderer's Chessmen: a horse carved from bone. The set is scattered across the land beyond.", {"collection": "wanderers_chess"}],

	# --- The Deepwood (1) ---------------------------------------------------------------------
	&"nightshade": ["Nightshade", "herb", "uncommon", 15, 0.1, "flower", "#5a2a7a", "#1f3a1f", "#b07aff", [1], "Pretty, purple and quite deadly. Sold only to people with a reason.", {}],
	&"elderbark": ["Elderbark", "material", "common", 8, 0.8, "log", "#4a3424", "#2c4a1f", "", [1], "Bark from the oldest trees. Bowyers swear by it.", {}],
	&"fae_lantern": ["Fae Lantern", "treasure", "rare", 58, 0.6, "lantern", "#6a5a3a", "#a0ff7a", "#c8ff9a", [1], "A tiny lantern with a light inside that won't go out, and won't say what it is.", {}],
	&"rootbound_band": ["Rootbound Band", "trinket", "uncommon", 75, 0.05, "ring", "#4a3424", "#5a8a2a", "#a0ff7a", [1], "A ring of living root. It tightens when you're poisoned and you feel it less.", {"slot": "ring", "mods": {"resist_nature": 0.15, "max_health": 10}}],
	&"hunters_tooth_necklace": ["Hunter's Tooth Necklace", "trinket", "rare", 130, 0.1, "necklace", "#efe4c8", "#5a3a2a", "", [1, 7], "Teeth from every beast a hunter killed. It makes you want to keep going.", {"slot": "amulet", "mods": {"dmg_bow_pct": 0.1, "crit_chance": 0.03}}],
	&"relic_heart_of_the_grove": ["Heart of the Grove", "relic", "epic", 460, 1.0, "heart", "#5a7a2a", "#4a3424", "#a0ff7a", [1], "A knot of wood shaped like a heart. Put your ear to it: you'll hear the forest breathing.", {}],
	&"chess_deepwood_rook": ["Oaken Rook", "curio", "rare", 60, 0.2, "chess", "#6a4a2e", "#2c4a1f", "", [1], "One of the Wanderer's Chessmen: a little tower of black oak, moss still in its windows.", {"collection": "wanderers_chess"}],

	# --- The Frostpeaks (2) -------------------------------------------------------------------
	&"frostbloom": ["Frostbloom", "herb", "uncommon", 16, 0.1, "flower", "#c8e8ff", "#4a6a8a", "#c8f0ff", [2], "A flower made of frost. It lasts as long as you keep it cold.", {}],
	&"glacier_salt": ["Glacier Salt", "material", "common", 7, 0.5, "pouch", "#e8f0f8", "#7a9ab8", "", [2], "Blue salt from under the ice. Makes meat keep for a season.", {}],
	&"silver_icon": ["Silver Icon", "treasure", "uncommon", 34, 0.5, "plaque", "#c8ccd8", "#4a6a8a", "", [2], "A small silver plaque of a saint with a frozen beard.", {}],
	&"band_of_the_long_winter": ["Band of the Long Winter", "trinket", "rare", 135, 0.05, "ring", "#d8f0ff", "#7ab0d8", "#c8f0ff", [2], "Rimed silver. Cold slides off you like water off a duck.", {"slot": "ring", "mods": {"resist_frost": 0.2, "max_health": 15}}],
	&"yeti_fur_mantle_clasp": ["Snowmantle Clasp", "trinket", "uncommon", 80, 0.1, "brooch", "#c8ccd8", "#e8f0f8", "", [2, 7], "The clasp of a fur cloak. Wearing it you feel planted, like a mountain.", {"slot": "amulet", "mods": {"armor": 0.03, "max_stamina": 10}}],
	&"relic_everfrost_lens": ["Everfrost Lens", "relic", "epic", 480, 0.3, "lens", "#d8f0ff", "#c8ccd8", "#c8f0ff", [2], "A lens of ice in a silver frame. Through it, everything is still.", {}],
	&"map_fragment_frostpeaks": ["Map Fragment: Frostpeaks", "map", "rare", 35, 0.1, "map", "#e8f0f8", "#4a6a8a", "", [2], "Pass heights, avalanche runs and one cave marked only with a skull.", {}],
	&"chess_frost_queen": ["Crystal Queen", "curio", "rare", 70, 0.2, "chess", "#d8f0ff", "#7ab0d8", "", [2], "One of the Wanderer's Chessmen: a queen of clear ice that never melts.", {"collection": "wanderers_chess"}],

	# --- The Sunscar Badlands (3) -------------------------------------------------------------
	&"desert_sage": ["Desert Sage", "herb", "common", 7, 0.1, "flower", "#a8b890", "#6a7a4a", "", [3], "Silver-green and bitter. Chew it and the heat feels further away.", {}],
	&"desert_rose": ["Desert Rose", "gem", "common", 9, 0.3, "rose", "#d8a07a", "#a06a4a", "", [3], "Stone that grows like petals. Nobody knows why.", {}],
	&"sunscorched_scarab": ["Sunscorched Scarab", "treasure", "uncommon", 28, 0.1, "scarab", "#e0b04e", "#1f6a6a", "", [3], "A gold and turquoise beetle carving, warm as if it's been in the sun all day.", {}],
	&"caravan_ledger": ["Caravan Ledger", "curio", "common", 12, 0.5, "book", "#a06a4a", "#e8dcc0", "", [3], "Accounts of a caravan that crossed the Badlands and never reached the end of the page.", {}],
	&"scorpion_ring": ["Scorpion Ring", "trinket", "rare", 140, 0.05, "ring", "#e0b04e", "#3a2a26", "#ffb04a", [3], "A gold scorpion curled around the finger. Its tail always points at your enemy.", {"slot": "ring", "mods": {"crit_chance": 0.05, "dmg_blade_pct": 0.06}}],
	&"sunwards_amulet": ["Sunward Amulet", "trinket", "uncommon", 85, 0.1, "amulet", "#e0b04e", "#d8902e", "#ffd27a", [3, 5], "A sun disc on a leather cord. The heat bends around you.", {"slot": "amulet", "mods": {"resist_fire": 0.15, "max_stamina": 10}}],
	&"relic_sunstone_disc": ["Sunstone Disc", "relic", "epic", 450, 1.5, "disc", "#e0b04e", "#a07020", "#ffd27a", [3], "A carved disc that lights up at noon. The colossus held one like it in its hand.", {}],
	&"map_fragment_badlands": ["Map Fragment: Sunscar Badlands", "map", "rare", 35, 0.1, "map", "#e8c8a0", "#a06a4a", "", [3], "Waterholes, marked in blue. Some of them are crossed out.", {}],
	&"chess_badlands_bishop": ["Sandstone Bishop", "curio", "rare", 60, 0.2, "chess", "#d8a07a", "#a06a4a", "", [3], "One of the Wanderer's Chessmen: a bishop worn smooth by a hundred sandstorms.", {"collection": "wanderers_chess"}],

	# --- The Mirefen (4) ----------------------------------------------------------------------
	&"bogroot": ["Bogroot", "herb", "common", 6, 0.3, "root", "#6a5a3a", "#3a4a18", "", [4], "Smells terrible, cures worse. The apothecary always needs it.", {}],
	&"fen_pearl": ["Fen Pearl", "gem", "rare", 46, 0.05, "pearl", "#a8c8a0", "#5a7a5a", "#c8ffd8", [4], "A green pearl from a mire clam. It glows when the fog comes in.", {}],
	&"drowned_mans_locket": ["Drowned Man's Locket", "treasure", "uncommon", 32, 0.1, "locket", "#c8ccd8", "#3a6a5a", "", [4], "Inside is a picture too wet to make out.", {}],
	&"marsh_lights_charm": ["Marsh-light Charm", "trinket", "rare", 125, 0.1, "amulet", "#3a6a5a", "#a0ffb0", "#a0ffd8", [4], "A tiny will-o'-the-wisp in a glass bead. It knows the way home.", {"slot": "amulet", "mods": {"max_mana": 25, "mana_regen_pct": 0.12}}],
	&"toad_king_ring": ["Toad King's Ring", "trinket", "uncommon", 72, 0.05, "ring", "#5a7a2a", "#e0b04e", "", [4], "Too big for a toad, too ugly for a king.", {"slot": "ring", "mods": {"resist_nature": 0.12, "health_regen": 0.6}}],
	&"relic_mirelight_orb": ["Mirelight Orb", "relic", "epic", 440, 1.0, "orb", "#3a6a5a", "#a0ffd8", "#a0ffd8", [4], "A green-lit globe pulled out of the deep fen. The light inside swims.", {}],
	&"map_fragment_mirefen": ["Map Fragment: Mirefen", "map", "rare", 35, 0.1, "map", "#c8d8a0", "#3a4a18", "", [4], "The only safe paths through the fen, drawn by someone who learned the hard way.", {}],
	&"chess_mire_pawn": ["Bogwood Pawn", "curio", "uncommon", 50, 0.2, "chess", "#3a4a2a", "#a8c8a0", "", [4], "One of the Wanderer's Chessmen: a pawn of black bogwood, still damp.", {"collection": "wanderers_chess"}],

	# --- The Ashen Reach (5) ------------------------------------------------------------------
	&"ashbloom": ["Ashbloom", "herb", "uncommon", 15, 0.1, "flower", "#d4602a", "#3a3430", "#ff8a3a", [5], "A flower that only opens on fresh lava. Its petals are hot.", {}],
	&"fire_opal": ["Fire Opal", "gem", "rare", 55, 0.1, "gem", "#ff7a2a", "#ffd27a", "#ff9a3a", [5], "Flames move inside it, even in the dark.", {}],
	&"brimstone": ["Brimstone", "ore", "common", 7, 1.0, "ore", "#d8c040", "#6a5a20", "", [5, 3], "Yellow, crumbly and it stinks. Every forge in the outpost wants it.", {}],
	&"ashen_mask": ["Ashen Mask", "treasure", "uncommon", 36, 0.8, "mask", "#3a3430", "#d4602a", "", [5], "A cast-iron face from a forgotten fire cult. It's warm on the inside.", {}],
	&"cinderheart_ring": ["Cinderheart Ring", "trinket", "rare", 145, 0.05, "ring", "#3a2a26", "#ff7a2a", "#ff9a3a", [5], "A ring of black iron with a coal for a stone. Your blows land harder.", {"slot": "ring", "mods": {"dmg_pct": 0.06, "resist_fire": 0.1}}],
	&"smiths_ember_pendant": ["Smith's Ember Pendant", "trinket", "uncommon", 80, 0.1, "amulet", "#6a5a50", "#ff7a2a", "#ff9a3a", [5], "Worn by Emberforge masters. Heavy hammers feel lighter.", {"slot": "amulet", "mods": {"dmg_blunt_pct": 0.08, "dmg_heavy_pct": 0.05}}],
	&"relic_forge_heart": ["Heart of the First Forge", "relic", "epic", 500, 2.0, "core", "#3a2a26", "#ff7a2a", "#ff9a3a", [5], "The stone that lit the first fire of the Ember Forge. It is still lit.", {}],
	&"map_fragment_ashen": ["Map Fragment: Ashen Reach", "map", "rare", 35, 0.1, "map", "#b8a8a0", "#d4602a", "", [5], "Lava flows, dated. The newest ones aren't on it.", {}],
	&"chess_ashen_king": ["Obsidian King", "curio", "epic", 90, 0.2, "chess", "#2c2638", "#ff7a2a", "", [5], "One of the Wanderer's Chessmen: a king of black glass with a crown of fire.", {"collection": "wanderers_chess"}],

	# --- The Shimmerglass Wilds (6) -----------------------------------------------------------
	&"glasspetal": ["Glasspetal", "herb", "uncommon", 16, 0.1, "flower", "#c8b8f0", "#7a68c0", "#d9c8ff", [6], "Petals as thin as glass, and as sharp. They chime when they touch.", {}],
	&"singing_crystal": ["Singing Crystal", "gem", "uncommon", 22, 0.3, "crystal", "#c8b8f0", "#8f7ed0", "#d9c8ff", [6], "Tap it and it hums one note for an hour.", {}],
	&"starglass_shard": ["Starglass Shard", "gem", "rare", 50, 0.2, "crystal", "#a0c8ff", "#5a7ab0", "#c8e0ff", [6], "Glass that fell from the sky. It has stars inside it, even at noon.", {}],
	&"prismatic_feather": ["Prismatic Feather", "treasure", "uncommon", 30, 0.05, "feather", "#c8b8f0", "#7ae0ff", "#d9c8ff", [6], "Every colour at once. Hatmakers will pay anything.", {}],
	&"prism_loop": ["Prism Loop", "trinket", "rare", 150, 0.05, "ring", "#e8e0ff", "#8f7ed0", "#d9c8ff", [6], "A ring cut from one crystal. Spells come out of it brighter.", {"slot": "ring", "mods": {"dmg_magic_pct": 0.1, "max_mana": 15}}],
	&"glass_moth_pendant": ["Glass Moth Pendant", "trinket", "uncommon", 85, 0.1, "amulet", "#c8b8f0", "#7ae0ff", "#d9c8ff", [6], "A moth trapped in glass, still beating its wings. You feel lighter.", {"slot": "amulet", "mods": {"move_speed_pct": 0.05, "stamina_regen_pct": 0.08}}],
	&"relic_shard_of_the_sky": ["Shard of the Sky", "relic", "epic", 520, 0.5, "crystal", "#7ae0ff", "#e8f0ff", "#a0f0ff", [6], "A fragment of whatever fell and made the Shimmerglass. It hums in a key that makes dogs sit down.", {}],
	&"map_fragment_shimmer": ["Map Fragment: Shimmerglass Wilds", "map", "rare", 35, 0.1, "map", "#e0d8f0", "#8f7ed0", "", [6], "Drawn on glass-paper. The crystal fields move, so half of it is guesswork.", {}],
	&"chess_shimmer_bishop": ["Glass Bishop", "curio", "rare", 70, 0.2, "chess", "#c8b8f0", "#8f7ed0", "", [6], "One of the Wanderer's Chessmen: a bishop of violet glass.", {"collection": "wanderers_chess"}],

	# --- The Stonehorn Highlands (7) ----------------------------------------------------------
	&"highland_thistle": ["Highland Thistle", "herb", "common", 6, 0.1, "flower", "#8a5aa0", "#5a7a3a", "", [7], "Purple and stubborn. Highlanders put it on their banners.", {}],
	&"iron_ore": ["Iron Ore", "ore", "common", 7, 1.5, "ore", "#6a5a50", "#a06a4a", "", [], "Rust-streaked stone. The Emberforge always buys.", {}],
	&"clan_torc": ["Clan Torc", "treasure", "rare", 62, 0.8, "torc", "#e0b04e", "#a07020", "", [7], "A gold neck ring of a highland chief. The clan is gone; the gold isn't.", {}],
	&"stonehide_band": ["Stonehide Band", "trinket", "uncommon", 78, 0.05, "ring", "#8a8478", "#5a544a", "", [7], "A ring cut from one piece of granite. It makes you hard to knock down.", {"slot": "ring", "mods": {"armor": 0.03, "resist_blunt": 0.08}}],
	&"warlords_pendant": ["Warlord's Pendant", "trinket", "rare", 140, 0.1, "amulet", "#6a5a50", "#8a1f2a", "#ff6a6a", [7], "A bronze ram's head with ruby eyes. It wants a fight.", {"slot": "amulet", "mods": {"dmg_melee_pct": 0.08, "poise_dmg_pct": 0.1}}],
	&"relic_ram_kings_horn": ["Horn of the Ram King", "relic", "epic", 460, 2.0, "horn", "#d8c8a0", "#6a5a50", "#ffd27a", [7], "Blown once to call the highland clans to war. Nobody's blown it since.", {}],
	&"map_fragment_highlands": ["Map Fragment: Stonehorn Highlands", "map", "rare", 35, 0.1, "map", "#d8d0b8", "#5a7a3a", "", [7], "Clan borders, cairns and the old high road.", {}],
	&"chess_highland_rook": ["Granite Rook", "curio", "rare", 60, 0.2, "chess", "#8a8478", "#5a544a", "", [7], "One of the Wanderer's Chessmen: a heavy little tower of grey granite.", {"collection": "wanderers_chess"}],

	# --- Castle and vault finds (rare, from ornate chests and reliquaries) -----------------------
	&"crown_shard_sun": ["Crown Shard of the Sun", "curio", "epic", 120, 0.3, "shard", "#e0b04e", "#ffd27a", "#ffd27a", [0, 3, 5], "A gold piece of a broken crown. Its edges fit another piece somewhere.", {"collection": "sundered_crown"}],
	&"crown_shard_moon": ["Crown Shard of the Moon", "curio", "epic", 120, 0.3, "shard", "#c8ccd8", "#e8f0ff", "#e8f0ff", [2, 6], "A silver piece of a broken crown, cold as moonlight.", {"collection": "sundered_crown"}],
	&"crown_shard_star": ["Crown Shard of the Stars", "curio", "epic", 120, 0.3, "shard", "#2a4ab0", "#a0c8ff", "#c8e0ff", [1, 4], "A blue piece of a broken crown, flecked with points of light.", {"collection": "sundered_crown"}],
	&"crown_shard_storm": ["Crown Shard of the Storm", "curio", "epic", 120, 0.3, "shard", "#6a7a90", "#a0b8ff", "#a0b8ff", [7, 2], "A grey piece of a broken crown. It crackles before rain.", {"collection": "sundered_crown"}],
	&"lantern_wick": ["Undying Wick", "curio", "rare", 50, 0.05, "wick", "#efe4c8", "#ffd27a", "#ffd27a", [], "A wick that has been burning since the Wall was built. It doesn't get shorter.", {"collection": "wardens_lanterns"}],
	&"lantern_glass": ["Warden's Lantern Glass", "curio", "rare", 50, 0.3, "lens", "#e8f0f8", "#c8ccd8", "", [], "A pane of thick old glass, etched with the Warden's gate.", {"collection": "wardens_lanterns"}],
	&"lantern_cage": ["Lantern Cage", "curio", "rare", 50, 0.6, "cage", "#5a6878", "#e0b04e", "", [], "An iron lantern frame with the Wardens' mark on the hook.", {"collection": "wardens_lanterns"}],
	&"royal_seal_ring": ["Royal Seal Ring", "trinket", "epic", 260, 0.05, "ring", "#e0b04e", "#8a1f2a", "#ffd27a", [], "The signet of a dead kingdom. People stand a little straighter around you.", {"slot": "ring", "mods": {"dmg_pct": 0.05, "max_health": 20, "crit_chance": 0.03}}],
	&"amulet_of_the_wall": ["Amulet of the Wall", "trinket", "legendary", 520, 0.2, "amulet", "#5a6878", "#7affd8", "#7affd8", [], "A sliver of the Wall itself, set in Warden silver. While you wear it, you are hard to kill.", {"slot": "amulet", "mods": {"max_health": 40, "armor": 0.05, "resist_magic_all": 0.08}}],
	&"oathbreaker_ring": ["Oathbreaker's Ring", "trinket", "legendary", 480, 0.05, "ring", "#2c2638", "#b01f2e", "#ff4a5a", [], "Worn by the Warden who opened the gate. It makes you strong and it makes you reckless.", {"slot": "ring", "mods": {"dmg_pct": 0.12, "crit_chance": 0.06, "max_health": -15}}],

	# --- The Unfallen (scripts/beyond/unfallen/): each lies in one place, never in a chest ----------
	&"unfallen_noon": ["The Held Noon", "trinket", "legendary", 560, 0.1, "amulet", "#e8d8b0", "#ffc860", "#ffd27a", [-1], "A glass with the last of that afternoon in it. It has not gone down in three hundred years, and near it neither do you.", {"slot": "amulet", "mods": {"max_health": 30, "health_regen": 1.2, "stamina_regen_pct": 0.12}}],
	&"unfallen_ring_chip": ["Splinter of a Titan's Ring", "relic", "epic", 540, 1.4, "shard", "#8a7f74", "#e0b04e", "#ffd27a", [-1], "Off the ring on the second titan's arm. It is worn smooth on one side, as if by a thumb.", {}],
	&"unfallen_last_round": ["Somebody's Full Cup", "treasure", "rare", 74, 0.4, "goblet", "#c8ccd8", "#8a1f2a", "", [-1], "Poured three hundred years ago and still cold. Nobody has had the heart to finish it.", {}],
	&"unfallen_warm_loaf": ["Loaf from That Morning", "elixir", "rare", 38, 0.6, "bread", "#c88a48", "#f0d8a0", "", [-1], "Baked before the wave came. Still warm. Restores 120 health.", {"heal": 120}],
	&"unfallen_light_thread": ["Spool of Daylight", "material", "rare", 66, 0.1, "spool", "#ffd27a", "#8a5a34", "#ffd27a", [-1], "The weaver was spinning when the light came in at the window. Some of it went on the spool.", {}],
	&"unfallen_old_coast": ["Map of the World Below", "map", "epic", 130, 0.2, "map", "#e0d0a8", "#3a5a7a", "", [-1], "It shows the land on both sides of a mountain range, and no Wall between them.", {}],
	&"unfallen_kite": ["Child's Kite", "curio", "rare", 58, 0.2, "wing", "#c8402e", "#ffe0a0", "", [-1], "It tugs at the string, toward the south. There is no wind.", {}],

	# --- Collection results (made, never found) ------------------------------------------------
	&"wanderers_chess_set": ["The Wanderer's Chess Set", "relic", "legendary", 1100, 2.0, "chessboard", "#efe4c8", "#2c2638", "#ffd27a", [-1], "All eight Chessmen together again, on a board that unfolded from the King's base. The Relic Vault has wanted this for a hundred years.", {}],
	&"sundered_crown": ["The Sundered Crown, Remade", "relic", "legendary", 1500, 1.2, "crown", "#e0b04e", "#2a4ab0", "#ffd27a", [-1], "Sun, moon, stars and storm, back together. When the shards touched, they fused without a seam.", {}],
	&"first_warden_lantern": ["Lantern of the First Wardens", "trinket", "legendary", 600, 1.0, "lantern", "#5a6878", "#ffd27a", "#ffd27a", [-1], "Wick, glass and cage made whole. Worn at the belt it lights the way and steadies the heart.", {"slot": "amulet", "mods": {"max_health": 25, "health_regen": 1.0, "resist_shadow": 0.15}}],

	# Given at the end of the three towns' stories (scripts/quests/towns/).
	&"kept_glow": ["Kept Glow", "trinket", "epic", 260, 0.1, "amulet", "#6a5228", "#4a6a3a", "#8affb0", [-1], "A little light off something very large, in a bead of Stillreed glass. It dims when anything is listening.", {"slot": "amulet", "mods": {"move_speed_pct": 0.05, "stamina_regen_pct": 0.15, "resist_shadow": 0.12}}],
	&"tide_glass": ["Tide Glass", "trinket", "epic", 280, 0.05, "ring", "#b08a3e", "#3a9ab0", "#8ae0ff", [-1], "A ring with a window in it, and a sea behind the window. It comes in at night.", {"slot": "ring", "mods": {"max_stamina": 25, "resist_frost": 0.12, "carry": 12}}],
	&"candle_end": ["Candle End", "trinket", "legendary", 420, 0.1, "amulet", "#efe0b4", "#3a3030", "#ffb04a", [-1], "The last inch of the Long Candle, in a snuffer's cage. Whatever stands just outside the light stays there.", {"slot": "amulet", "mods": {"max_health": 25, "health_regen": 0.8, "resist_shadow": 0.2, "resist_fire": 0.12}}],
}

## Art for loot that is defined elsewhere (PlayerData.MOB_LOOT / SAMPLE_ITEMS
## and the main quest): [shape, c1, c2, glow].
const ART := {
	&"boar_hide": ["pelt", "#6a4a2e", "#3a2a1c", ""], &"thorn_tusk": ["tusk", "#efe4c8", "#6a4a2e", ""],
	&"glowmoss": ["moss", "#4a7a3a", "#2c4a1f", "#a0ff7a"], &"meadow_bloom": ["flower", "#f0a0c0", "#4a7a2a", ""],
	&"stalker_pelt": ["pelt", "#2c2a30", "#4a4450", ""], &"hollow_fang": ["fang", "#d8d0c0", "#4a4450", ""],
	&"gloomsilk": ["spool", "#4a4a6a", "#c8c8e0", "#a0a0ff"], &"weaver_eye": ["eye", "#2c1f2a", "#b01f2e", "#ff4a5a"],
	&"rime_pelt": ["pelt", "#e8f0f8", "#9ab0c8", ""], &"frost_claw": ["claw", "#c8e8ff", "#5a88b0", "#c8f0ff"],
	&"glacial_heart": ["heart", "#a8d8f0", "#5a88b0", "#c8f0ff"], &"wisp_dust": ["pouch", "#c8d8f0", "#7ab0d8", "#c8f0ff"],
	&"frost_wing": ["wing", "#d8f0ff", "#7ab0d8", "#c8f0ff"], &"stinger_venom": ["vial", "#a0b84a", "#6a5228", "#d8ff7a"],
	&"chitin_plate": ["plate", "#8a5a3a", "#4a2a1c", ""], &"carrion_feather": ["feather", "#1f1c24", "#4a4450", ""],
	&"sunbleached_skull": ["skull", "#efe4c8", "#a08a60", ""], &"bog_jelly": ["jelly", "#7a9a3a", "#3a4a18", "#c4ff4a"],
	&"lurker_eye": ["eye", "#3a4a18", "#d8c040", "#e8ff7a"], &"serpent_scale": ["scale", "#5a8a3a", "#c8b040", ""],
	&"mire_venom": ["vial", "#4a6a2a", "#2c3a14", "#a0ff5a"], &"ember_shard": ["crystal", "#d4602a", "#3a2a26", "#ff8a3a"],
	&"imp_horn": ["horn", "#3a2a26", "#d4602a", "#ff8a3a"], &"slag_core": ["core", "#4a4440", "#d4602a", "#ff7a2a"],
	&"obsidian_chunk": ["ore", "#1f1c26", "#4a4458", ""], &"molten_heart": ["heart", "#3a2a26", "#ff7a2a", "#ff9a3a"],
	&"shimmer_shard": ["crystal", "#c8b8f0", "#8f7ed0", "#d9c8ff"], &"prism_core": ["core", "#e8e0ff", "#8f7ed0", "#e8dcff"],
	&"prism_dust": ["pouch", "#e0d8f0", "#8f7ed0", "#d9c8ff"], &"ram_wool": ["wool", "#e8e0d0", "#a89880", ""],
	&"stonehorn": ["horn", "#8a8478", "#5a544a", ""], &"runestone": ["tablet", "#6a6a70", "#3a3a40", "#7affd8"],
	&"crag_moss": ["moss", "#7a8478", "#4a544a", ""], &"heartwood": ["log", "#8a5a3a", "#4a7a2a", "#a0ff7a"],
	&"warden_antler": ["antler", "#d8c8a0", "#6a5a40", ""], &"relic_verdant_crown": ["crown", "#5a8a2a", "#e0b04e", "#a0ff7a"],
	&"drake_scale": ["scale", "#8a2a1c", "#d4602a", ""], &"cinder_heart": ["heart", "#3a2a26", "#ff7a2a", "#ff8a3a"],
	&"relic_ashmaw_fang": ["fang", "#efe4c8", "#3a2a26", "#ff8a3a"],
	&"frostpeak_pelt": ["pelt", "#e8f0f8", "#9ab0c8", ""], &"cinder_ore": ["ore", "#4a4440", "#d4602a", "#ff7a2a"],
	&"map_fragment_deepwood": ["map", "#e8dcc0", "#2c4a1f", ""], &"beacon_shard": ["crystal", "#e8fff8", "#7affd8", "#7affd8"],
	&"band_of_accord": ["ring", "#c8ccd8", "#7affd8", ""], &"hearthbread": ["bread", "#a0703a", "#d8b080", ""],
	&"minor_tonic": ["potion", "#c84a50", "#e8dcc0", "#ff6a6a"], &"greater_tonic": ["potion", "#b01f2e", "#e0b04e", "#ff4a5a"],
	&"minor_mana_vial": ["vial", "#3a78c8", "#e8dcc0", "#7ac0ff"], &"greater_mana_vial": ["vial", "#2450b0", "#e0b04e", "#5aa0ff"],
	&"arrow": ["arrows", "#a07a4a", "#efe4c8", ""],
	&"trail_rations": ["bundle", "#6a4a2e", "#e8dcc0", ""],
	# Hidden places (scripts/secrets/, SecretCatalog): art only.
	&"secret_hedge_crown": ["crown", "#5a8a2a", "#c8a050", "#a0ff7a"], &"secret_hermit_lamp": ["lantern", "#6a5a50", "#ffd27a", "#ffd27a"],
	&"secret_icefall_tear": ["amulet", "#c8ccd8", "#a8e0ff", "#c8f0ff"], &"secret_thane_oathring": ["ring", "#c8a050", "#8a1f2a", "#ffd27a"],
	&"secret_vulture_charm": ["necklace", "#1f1c24", "#a06a4a", ""], &"secret_ash_mirror": ["lens", "#c8c0d8", "#3a3430", "#ff9a3a"],
	&"secret_glasswind_feather": ["feather", "#c8b8f0", "#7ae0ff", "#d9c8ff"], &"secret_delvers_horn": ["warhorn", "#d8c8a0", "#5a6878", ""],
	&"secret_first_warden_crown": ["crown", "#5a6878", "#7affd8", "#7affd8"], &"secret_smugglers_coin": ["coin", "#c8a050", "#1f1c24", ""],
	&"warden_sigil_wall": ["sigil", "#8a90a0", "#5a6878", "#7affd8"], &"warden_sigil_wood": ["sigil", "#6a4a2e", "#3a5a24", "#a0ff7a"],
	&"warden_sigil_sun": ["sigil", "#e0b04e", "#a07020", "#ffd27a"], &"warden_sigil_bell": ["sigil", "#b08a3e", "#6a5228", "#ffe8a0"],
	&"warden_sigil_ember": ["sigil", "#4a3430", "#d4602a", "#ff8a3a"], &"warden_sigil_prism": ["sigil", "#c8b8f0", "#7058c0", "#d9c8ff"],
	&"warden_sigil_horn": ["sigil", "#8a8478", "#5a544a", "#ffd27a"], &"old_wardens_chart": ["map", "#e0d0a8", "#5a6878", ""],
}

static var _cache: Dictionary = {}


## Full item dictionary (PlayerData keys) or {} if the id isn't loot from here.
static func get_item(id: StringName) -> Dictionary:
	if _cache.has(id):
		return (_cache[id] as Dictionary).duplicate(true)
	if not ITEMS.has(id):
		return {}
	var r: Array = ITEMS[id]
	var extra: Dictionary = r[11]
	var cat: String = r[1]
	var d := {
		"id": id, "name": r[0], "kind": KIND_OF.get(cat, "loot"), "category": cat,
		"category_name": CATEGORY_NAMES.get(cat, "Loot"), "slot": extra.get("slot", ""),
		"rarity": r[2], "weapon_type": "", "value": int(r[3]), "weight": float(r[4]),
		"description": r[10], "icon": icon_path(StringName(str(extra.get("icon_of", id)))), "regions": r[9], "stats": {},
	}
	if extra.has("heal"):
		d.stats["heal"] = int(extra.heal)
	if extra.has("mods"):
		d["mods"] = (extra.mods as Dictionary).duplicate()
		d.stats = display_stats(d.mods)
		d.description = "%s\n%s" % [d.description, mods_text(d.mods)]
	if extra.has("collection"):
		var col: Dictionary = COLLECTIONS[extra.collection]
		d["collection"] = extra.collection
		d.description = "%s\nPart of %s (%d pieces)." % [d.description, col.name, col.pieces.size()]
	if extra.get("boss", false):
		d["boss_drop"] = true
	_cache[id] = d
	return d.duplicate(true)


static func has_item(id: StringName) -> bool:
	return ITEMS.has(id)


static func all_ids() -> Array:
	return ITEMS.keys()


## Every id that has loot art: ITEMS plus the ART table.
static func art_ids() -> Array:
	return ITEMS.keys() + ART.keys()


static func ids_in(category: String) -> Array:
	var out: Array = []
	for id in ITEMS:
		if ITEMS[id][1] == category:
			out.append(id)
	return out


static func icon_path(id: StringName) -> String:
	return ICON_DIR + String(id) + ".png"


## [shape, c1, c2, glow] for LootModels, from ITEMS, ART, or a guess from
## the item's kind/slot/name (for loot other threads register at runtime).
static func art_of(id: StringName, it: Dictionary = {}) -> Array:
	if ITEMS.has(id):
		var r: Array = ITEMS[id]
		return [r[5], r[6], r[7], r[8]]
	if ART.has(id):
		return ART[id]
	return guess_art(it)


static func guess_art(it: Dictionary) -> Array:
	var n := String(it.get("name", "")).to_lower() + " " + String(it.get("id", ""))
	var rar: String = it.get("rarity", "common")
	var glow := "#7affd8" if rar in ["epic", "legendary"] or it.get("kind", "") == "relic" else ""
	var words := {"ring": "ring", "band": "ring", "signet": "ring", "amulet": "amulet", "pendant": "amulet",
		"locket": "locket", "sigil": "sigil", "seal": "sigil", "crown": "crown", "key": "key", "map": "map",
		"letter": "scroll", "scroll": "scroll", "note": "scroll", "journal": "book", "book": "book", "tome": "book",
		"idol": "idol", "statue": "idol", "eye": "eye", "heart": "heart", "feather": "feather", "fang": "fang",
		"tooth": "fang", "horn": "horn", "skull": "skull", "coin": "coin", "gem": "gem", "shard": "shard",
		"crystal": "crystal", "stone": "tablet", "orb": "orb", "lantern": "lantern", "bell": "bell",
		"mask": "mask", "flower": "flower", "potion": "potion", "tonic": "potion", "spark": "orb", "ember": "crystal"}
	for w in words:
		if n.contains(w):
			return [words[w], "#c8ccd8" if words[w] in ["ring", "amulet", "sigil", "key"] else "#a08a60", "#5a6878", glow]
	match it.get("slot", ""):
		"ring": return ["ring", "#c8ccd8", "#7affd8", glow]
		"amulet": return ["amulet", "#c8ccd8", "#7affd8", glow]
	match it.get("kind", ""):
		"relic": return ["orb", "#5a6878", "#7affd8", "#7affd8"]
		"map": return ["map", "#e8dcc0", "#6a4a2e", ""]
		"consumable": return ["potion", "#c84a50", "#e8dcc0", ""]
		"quest": return ["sigil", "#c8ccd8", "#e0b04e", "#ffd27a"]
	return ["pouch", "#6a4a2e", "#c8a050", glow]


## Fills in "icon" (and category) for loot defined elsewhere, if its icon exists.
static func decorate(d: Dictionary) -> void:
	var id := StringName(str(d.get("id", "")))
	if str(d.get("icon", "")) != "" or id == &"":
		return
	var p := icon_path(id)
	if ResourceLoader.exists(p):
		d["icon"] = p


# --- worn trinkets ------------------------------------------------------------------

static func mods_text(mods: Dictionary) -> String:
	var parts: Array = []
	for k in mods:
		var v := float(mods[k])
		var fmt: String = MOD_TEXT.get(k, "+%s " + String(k))
		if k in PCT_KEYS:
			v *= 100.0
		if v < 0.0:
			fmt = fmt.replace("+", "-")
			v = -v
		parts.append(fmt % (v if fmt.contains("%.1f") else int(round(v))))
	return "While worn: " + ", ".join(parts) + "."


## Rough numbers for the menus' stat lines (STAT_NAMES keys).
static func display_stats(mods: Dictionary) -> Dictionary:
	var s := {}
	for k in mods:
		var v := float(mods[k])
		match k:
			"max_health": s["health"] = int(v)
			"max_stamina": s["stamina"] = int(v)
			"max_mana", "dmg_magic_pct": s["magic"] = int(s.get("magic", 0)) + int(v if k == "max_mana" else v * 100.0)
			"crit_chance": s["crit"] = int(round(v * 100.0))
			"armor": s["armor"] = int(round(v * 100.0))
			"move_speed_pct": s["speed"] = snappedf(v, 0.01)
			_:
				if String(k).begins_with("resist"):
					s["resist"] = int(s.get("resist", 0)) + int(round(v * 100.0))
				elif String(k).begins_with("dmg"):
					s["damage"] = int(s.get("damage", 0)) + int(round(v * 100.0))
	return s


## Adds the mods of the player's worn ring and amulet to `totals`
## (SkillRuntime._recompute calls this).
static func add_worn_mods(totals: Dictionary) -> void:
	for slot in ["ring", "amulet"]:
		var id := StringName(str(PlayerData.equipment.get(slot, "")))
		if id == &"" or not ITEMS.has(id):
			continue
		var mods: Dictionary = (ITEMS[id][11] as Dictionary).get("mods", {})
		for k in mods:
			totals[k] = float(totals.get(k, 0.0)) + float(mods[k])


# --- collections ----------------------------------------------------------------------

static var _watching := false

## The Relic Vault pays this much more, once, for a made-whole collection.
const COLLECTOR_BOUNTY := 0.5


## The collection whose finished item is `id`, or "".
static func collection_of_result(id: StringName) -> String:
	for key in COLLECTIONS:
		if StringName(COLLECTIONS[key].result) == id:
			return key
	return ""


## True until the Relic Vault has paid its bounty for this collection.
static func bounty_open(key: String) -> bool:
	return key != "" and not (SaveGame.extra.get("collector_bounties", []) as Array).has(key)


static func claim_bounty(key: String) -> void:
	if not bounty_open(key):
		return
	var got: Array = SaveGame.extra.get("collector_bounties", [])
	got.append(key)
	SaveGame.extra["collector_bounties"] = got


## Starts watching the bag: when every piece of a collection is in it, the
## pieces join into the collection's item. Safe to call often.
static func watch_collections() -> void:
	if _watching:
		return
	_watching = true
	PlayerData.notifier.changed.connect(_on_data_changed)


static func _on_data_changed(section: String) -> void:
	if section in ["items", "all"]:
		_try_assemble.call_deferred()


static func _try_assemble() -> void:
	for key in COLLECTIONS:
		var col: Dictionary = COLLECTIONS[key]
		var have := true
		for p in col.pieces:
			if PlayerData.count_of(StringName(p)) <= 0:
				have = false
				break
		if not have:
			continue
		for p in col.pieces:
			PlayerData.remove_item(StringName(p), 1)
		PlayerData.add_item(StringName(col.result), 1)
		var it := get_item(StringName(col.result))
		Combat.events.notice.emit("The pieces fit together: %s!" % it.name)
		return
