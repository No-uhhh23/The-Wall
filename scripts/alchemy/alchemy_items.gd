extends RefCounted
## What grows in Lily's field and what she can brew from it. Plain tables with
## no links to other scripts: PlayerData.item() reads them for the bag.

## Field herbs. They live in the shop's stores, never in the bag.
const HERBS := {
	"lavender": {"name": "Lavender", "color": Color(0.62, 0.5, 0.86), "petals": 0, "note": "Calms the hands, then the head."},
	"sage": {"name": "Hedge Sage", "color": Color(0.5, 0.64, 0.4), "petals": 0, "note": "Holds a brew together."},
	"rosebell": {"name": "Rosebell", "color": Color(0.95, 0.62, 0.72), "petals": 5, "note": "Closes what was opened."},
	"sunpetal": {"name": "Sunpetal", "color": Color(0.98, 0.8, 0.32), "petals": 9, "note": "Keeps a little of the afternoon."},
	"moonbell": {"name": "Moonbell", "color": Color(0.93, 0.92, 0.86), "petals": 6, "note": "Draws out poison. Smells of rain."},
	"violet": {"name": "Dusk Violet", "color": Color(0.52, 0.36, 0.8), "petals": 4, "note": "For eyes, and for secrets."},
	"poppy": {"name": "Ember Poppy", "color": Color(0.9, 0.42, 0.28), "petals": 4, "note": "Warm to the touch, even in snow."},
	"flax": {"name": "Blue Flax", "color": Color(0.52, 0.62, 0.92), "petals": 5, "note": "Steadies the feet."},
}
## Herbs.PETALS index -> herb
const BY_PETAL := ["rosebell", "sunpetal", "moonbell", "violet", "poppy", "flax"]

## heat: where the fire should sit (0 low .. 1 fierce). rank: RANKS index that
## knows it. price: what an explorer pays for a good one.
const RECIPES := {
	"dreamless_sleep": {"name": "Dreamless Sleep", "rank": 0, "price": 34, "heal": 25, "heat": 0.3, "color": Color(0.6, 0.5, 0.92), "rarity": "common",
		"need": {"lavender": 3, "moonbell": 1}, "for": "A whole night, with nothing in it."},
	"mending_draught": {"name": "Mending Draught", "rank": 0, "price": 46, "heal": 70, "heat": 0.45, "color": Color(0.93, 0.3, 0.4), "rarity": "common",
		"need": {"rosebell": 2, "sage": 1, "glowmoss": 1}, "for": "Cuts, bites and worse."},
	"clearwater_antidote": {"name": "Clearwater Antidote", "rank": 0, "price": 48, "heal": 45, "heat": 0.35, "color": Color(0.45, 0.85, 0.75), "rarity": "common",
		"need": {"moonbell": 2, "lavender": 1, "bog_jelly": 1}, "for": "Bad water and swamp fever."},
	"hearthfire_tonic": {"name": "Hearthfire Tonic", "rank": 0, "price": 56, "heal": 55, "heat": 0.75, "color": Color(1.0, 0.55, 0.2), "rarity": "common",
		"need": {"poppy": 2, "sunpetal": 1, "ember_shard": 1}, "for": "Cold that has got into the bones."},
	"ramfoot_tonic": {"name": "Ramfoot Tonic", "rank": 1, "price": 58, "heal": 50, "heat": 0.5, "color": Color(0.4, 0.6, 0.95), "rarity": "uncommon",
		"need": {"flax": 2, "sage": 1, "ram_wool": 1}, "for": "Sure feet on bad rock."},
	"owl_eye_drops": {"name": "Owl-Eye Drops", "rank": 1, "price": 62, "heal": 40, "heat": 0.25, "color": Color(0.72, 0.62, 1.0), "rarity": "uncommon",
		"need": {"violet": 2, "moonbell": 1, "wisp_dust": 1}, "for": "Seeing where no lamp should be lit."},
	"stoneskin_draught": {"name": "Stoneskin Draught", "rank": 1, "price": 86, "heal": 90, "heat": 0.65, "color": Color(0.62, 0.66, 0.58), "rarity": "uncommon",
		"need": {"sage": 2, "flax": 1, "chitin_plate": 2}, "for": "Taking a blow you saw coming."},
	"venomward": {"name": "Venomward", "rank": 2, "price": 112, "heal": 100, "heat": 0.4, "color": Color(0.55, 0.9, 0.35), "rarity": "rare",
		"need": {"moonbell": 2, "poppy": 1, "stinger_venom": 1}, "for": "Stings, before they happen."},
	"quiet_walker": {"name": "Quiet Walker", "rank": 2, "price": 126, "heal": 80, "heat": 0.3, "color": Color(0.35, 0.3, 0.55), "rarity": "rare",
		"need": {"violet": 2, "lavender": 2, "stalker_pelt": 1}, "for": "Footsteps nobody hears."},
	"emberblood": {"name": "Emberblood", "rank": 2, "price": 134, "heal": 120, "heat": 0.85, "color": Color(1.0, 0.32, 0.12), "rarity": "rare",
		"need": {"poppy": 3, "sunpetal": 1, "imp_horn": 1}, "for": "Walking where the ground burns."},
	"weavers_clarity": {"name": "Weaver's Clarity", "rank": 3, "price": 230, "heal": 140, "heat": 0.5, "color": Color(0.8, 0.9, 1.0), "rarity": "epic",
		"need": {"violet": 2, "flax": 2, "weaver_eye": 1}, "for": "Knowing which path is lying."},
	"drakeheart_elixir": {"name": "Drakeheart Elixir", "rank": 3, "price": 310, "heal": 200, "heat": 0.9, "color": Color(1.0, 0.75, 0.25), "rarity": "epic",
		"need": {"poppy": 2, "rosebell": 2, "drake_scale": 1}, "for": "Standing in front of something enormous."},
}

const RANKS := [["Herbwife", 0], ["Apothecary", 4], ["Trusted Apothecary", 12], ["Master Apothecary", 25]]   # name, customers served
const FINE := 0.55
const FLAWLESS := 0.84
const QUALITY := ["Cloudy", "Fine", "Flawless"]
const QUALITY_PAY := [0.7, 1.0, 1.4]


static func get_item(id: StringName) -> Dictionary:
	var k := String(id)
	if RECIPES.has(k):
		var r: Dictionary = RECIPES[k]
		return {"name": r.name, "kind": "consumable", "slot": "", "rarity": r.rarity, "weapon_type": "", "stats": {"heal": r.heal},
			"value": r.price, "weight": 0.3, "description": "%s Brewed at Moss & Wildflower. Restores %d health." % [r["for"], r.heal],
			"icon": "res://art/items/icons/loot/minor_tonic.png"}
	if HERBS.has(k):
		return {"name": HERBS[k].name, "kind": "loot", "rarity": "common", "stats": {}, "value": 2, "weight": 0.05, "description": HERBS[k].note}
	return {}
