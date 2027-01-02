class_name ClassCatalog
extends RefCounted
## The six playable classes. Names, words and colours for each class live
## here; the look itself is built by CharacterLook, CharacterMaterials and
## CloakBuilder from the id ("shadow", "life", "metal", "water", "dragon").
## Every class shares one body shape; only the material and cloak change.

const IDS := ["shadow", "life", "metal", "water", "dragon", "apothecary"]
## Classes anyone may have. The Apothecary is Lily alone (Noah): no one else gets her look.
const NPC_IDS := ["shadow", "life", "metal", "water", "dragon"]
## Classes that begin life already living in town (no cliff climb).
const TOWNSFOLK := ["apothecary"]
const SEXES := ["male", "female"]

const CLASSES := {
	"shadow": {
		"name": "Voidborn",
		"element": "Shadow",
		"tagline": "An outline wrapped around nothing.",
		"description": "Raised where the lamps don't reach.",
		"fights": "Quick and hard to pin down. You slip through a blow, mark one enemy and finish them.",
		"cloak_name": "Veil of the Hollow",
		"cloak_description": "A deep hooded shroud. Its hem never stops dissolving into smoke and violet embers.",
		"accent": Color(0.66, 0.45, 1.0),
	},
	"life": {
		"name": "Verdant",
		"element": "Life",
		"tagline": "Grown, not born.",
		"description": "Their clothes are living leaves that mend overnight.",
		"fights": "You outlast everything. Your wounds close while roots hold enemies and poison does the rest.",
		"cloak_name": "Bloomcloak",
		"cloak_description": "A mantle of living leaves, shingled like a roof, with blossoms at the shoulders. It sheds petals as you walk.",
		"accent": Color(0.5, 0.92, 0.38),
	},
	"metal": {
		"name": "Argent",
		"element": "Metal",
		"tagline": "Polished to a mirror.",
		"description": "An order that trusts what can be forged and tested.",
		"fights": "You stand in front. You take the blow, throw it back, and charge.",
		"cloak_name": "Aegis Mantle",
		"cloak_description": "A cape of overlapping silver plates under a high standing collar and rounded pauldrons, all edged in gold.",
		"accent": Color(0.78, 0.86, 1.0),
	},
	"water": {
		"name": "Tidebound",
		"element": "Water",
		"tagline": "Never still.",
		"description": "Children of the long shore.",
		"fights": "You rule the distance: drag enemies in, spear a whole line of them, wash your wounds away.",
		"cloak_name": "Tidecloak",
		"cloak_description": "A waterfall that hangs from a rolling wave at the shoulders, foams at the hem and drips as you move.",
		"accent": Color(0.35, 0.78, 1.0),
	},
	"dragon": {
		"name": "Wyrmkin",
		"element": "Dragon",
		"tagline": "Scaled and smouldering.",
		"description": "The old blood runs hot, and it runs in them.",
		"fights": "You fight close and loud, with fire, a leap that lands like a rock, and a roar that shakes monsters.",
		"cloak_name": "Wingmantle",
		"cloak_description": "Folded wing membranes stretched over bone, lit from within like coals, with spiked horn pauldrons.",
		"accent": Color(1.0, 0.5, 0.22),
	},
	"apothecary": {
		"name": "Apothecary",
		"element": "Herb",
		"tagline": "Already home.",
		"description": "No cliff, no oath: the shop on Lantern Way is home.",
		"fights": "You garden, brew, sell, and get to know who comes in. The Wall can wait. When you do cross it, sap and roots look after you.",
		"cloak_name": "Herbwife's Shawl",
		"cloak_description": "A short shawl of undyed linen, its hem embroidered with sprigs of lavender and marigold.",
		"accent": Color(0.95, 0.82, 0.45),
		"names": {"female": "Lily"},
		"only_sex": "female",
		## Lily's ready-made VRoid model, if one is in the project (kept out of git; see HANDOFF).
		"vrm": "res://models/lily/lily.vrm",
	},
}

## What each class is born with; everything else is as for anybody. Combatant applies it, the class
## select puts it into words (born_with), so the two can't disagree.
const BORN := {
	"metal": {"max_health": 115.0, "armor": 0.08},                        # plated
	"life": {"regen": 3.5, "resist": {"nature": 0.3}},                    # heals
	"water": {"max_mana": 140.0, "mana_regen": 14.0, "resist": {"frost": 0.3}},      # deep mana
	"dragon": {"max_poise": 55.0, "resist": {"fire": 0.4}},               # tough, fireproof
	"apothecary": {"regen": 2.0, "resist": {"nature": 0.25, "poison": 0.3}},         # hardy, knows her herbs
	"shadow": {"max_stamina": 115.0, "resist": {"shadow": 0.4}},          # slippery
}
## The three powers of each class (ClassSkillTrees) in a few words, for who has never played.
## A number here has to stand in the power's own text (tests/class_words_test.gd).
const IN_SHORT := {
	"shadow_veilstep": "9 m through shadow, out of reach",
	"shadow_hollow_mark": "A marked enemy takes 20% more",
	"shadow_umbral_grasp": "Shadow hands hold all around you",
	"life_sap_mend": "Heals you at once, then for a while",
	"life_rootgrasp": "Roots hold what stands before you",
	"life_spore_burst": "A pod that bursts into poison",
	"metal_mirror_plate": "Throws the next 3 blows back",
	"metal_charge": "Charge 8 m through everything",
	"metal_shrapnel": "A fan of silver shards",
	"water_undertow": "Hauls an enemy to you from 20 m",
	"water_tidal_lance": "Pierces everyone in a line",
	"water_rain_cleanse": "Heals, and washes off fire and poison",
	"dragon_ember_breath": "A cone of fire that keeps burning",
	"dragon_wingbeat": "Leap up and land in a slam",
	"dragon_war_roar": "Shakes monsters, lifts your damage",
}


## The powers a class can learn, the earliest first (nodes of ClassSkillTrees).
static func powers(id: String) -> Array:
	var out := ClassSkillTrees.nodes(id).filter(func(n: Dictionary) -> bool: return n.kind == "active")
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.row < b.row if a.row != b.row else a.col < b.col)
	return out


## BORN in words: "15 more health, 8% off every blow".
static func born_with(id: String) -> String:
	var b: Dictionary = BORN.get(id, {})
	var out: PackedStringArray = []
	if b.has("max_health"):
		out.append("%d more health" % roundi(b.max_health - 100.0))
	if b.has("armor"):
		out.append("%d%% off every blow" % roundi(b.armor * 100.0))
	if b.has("regen"):
		out.append("wounds close faster")
	if b.has("max_stamina"):
		out.append("%d more stamina" % roundi(b.max_stamina - 100.0))
	if b.has("max_mana"):
		out.append("%d more mana" % roundi(b.max_mana - 100.0))
	if b.has("max_poise"):
		out.append("hard to stagger")
	for kind: String in b.get("resist", {}):
		out.append("%d%% %sfrom %s" % [roundi(b.resist[kind] * 100.0), "" if kind != b.resist.keys()[0] else "less harm ", kind])
	return ", ".join(out)


static func get_info(id: String) -> Dictionary:
	return CLASSES.get(id, CLASSES["shadow"])


static func is_valid(id: String) -> bool:
	return CLASSES.has(id)


## Townsfolk start their new game living in the outpost instead of climbing.
static func starts_in_town(id: String) -> bool:
	return id in TOWNSFOLK


static func random_id(rng: RandomNumberGenerator = null) -> String:
	return NPC_IDS[rng.randi() % NPC_IDS.size()] if rng else NPC_IDS.pick_random()


static func random_sex(rng: RandomNumberGenerator = null) -> String:
	return SEXES[rng.randi() % SEXES.size()] if rng else SEXES.pick_random()
