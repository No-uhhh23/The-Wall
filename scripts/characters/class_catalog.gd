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
		"description": "A glowing silhouette around a body of polished obsidian dark. Look closely and the void inside has depth, like peering into a night sky.",
		"cloak_name": "Veil of the Hollow",
		"cloak_description": "A deep hooded shroud. Its hem never stops dissolving into smoke and violet embers.",
		"accent": Color(0.66, 0.45, 1.0),
	},
	"life": {
		"name": "Verdant",
		"element": "Life",
		"tagline": "Grown, not born.",
		"description": "Woven from bark, moss and leaf. Faint veins of light pulse beneath the surface like sap in spring.",
		"cloak_name": "Bloomcloak",
		"cloak_description": "A mantle of living leaves, shingled like a roof, with blossoms at the shoulders. It sheds petals as you walk.",
		"accent": Color(0.5, 0.92, 0.38),
	},
	"metal": {
		"name": "Argent",
		"element": "Metal",
		"tagline": "Polished to a mirror.",
		"description": "Brushed silver with fine seams, as if forged in sections and fitted together. The whole world reflects in it.",
		"cloak_name": "Aegis Mantle",
		"cloak_description": "A cape of overlapping silver plates under a high standing collar and rounded pauldrons, all edged in gold.",
		"accent": Color(0.78, 0.86, 1.0),
	},
	"water": {
		"name": "Tidebound",
		"element": "Water",
		"tagline": "Never still.",
		"description": "A body of living water. Light bends through it, caustics drift across it, and the surface never stops rippling.",
		"cloak_name": "Tidecloak",
		"cloak_description": "A waterfall that hangs from a rolling wave at the shoulders, foams at the hem and drips as you move.",
		"accent": Color(0.35, 0.78, 1.0),
	},
	"dragon": {
		"name": "Wyrmkin",
		"element": "Dragon",
		"tagline": "Scaled and smouldering.",
		"description": "Plated in crimson dragon scale with ember light glowing between every scale. Small horns sweep back from the brow.",
		"cloak_name": "Wingmantle",
		"cloak_description": "Folded wing membranes stretched over bone, lit from within like coals, with spiked horn pauldrons.",
		"accent": Color(1.0, 0.5, 0.22),
	},
	"apothecary": {
		"name": "Apothecary",
		"element": "Herb",
		"tagline": "Already home.",
		"description": "No climb, no oath at the cliff: you live here. The apothecary on Lantern Way is yours, and out the back door a walled garden of flowers and herbs waits to be picked.",
		"cloak_name": "Herbwife's Shawl",
		"cloak_description": "A short shawl of undyed linen, its hem embroidered with sprigs of lavender and marigold.",
		"accent": Color(0.95, 0.82, 0.45),
		"names": {"female": "Lily"},
		"only_sex": "female",
		## Lily's ready-made VRoid model, if one is in the project (kept out of git; see HANDOFF).
		"vrm": "res://models/lily/lily.vrm",
	},
}


static func get_info(id: String) -> Dictionary:
	return CLASSES.get(id, CLASSES["shadow"])


static func is_valid(id: String) -> bool:
	return CLASSES.has(id)


## Townsfolk start their new game living in the outpost instead of climbing.
static func starts_in_town(id: String) -> bool:
	return id in TOWNSFOLK


static func random_id() -> String:
	return NPC_IDS.pick_random()


static func random_sex() -> String:
	return SEXES.pick_random()
