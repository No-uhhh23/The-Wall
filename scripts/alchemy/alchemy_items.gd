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

## heat: where the fire should sit (0 low .. 1 fierce). level: the craft level
## that knows it. price: what an explorer pays for a fine one from a beginner.
## stir: it also has to be stirred (the harder brews). bottle: its shape (bottles.gd).
const RECIPES := {
	"dreamless_sleep": {"name": "Dreamless Sleep", "level": 1, "price": 22, "heal": 25, "heat": 0.3, "color": Color(0.6, 0.5, 0.92), "rarity": "common", "bottle": "round",
		"need": {"lavender": 3, "moonbell": 1}, "for": "A whole night, with nothing in it."},
	"mending_draught": {"name": "Mending Draught", "level": 1, "price": 30, "heal": 70, "heat": 0.45, "color": Color(0.93, 0.3, 0.4), "rarity": "common", "bottle": "heart",
		"need": {"rosebell": 2, "sage": 1, "glowmoss": 1}, "for": "Cuts, bites and worse."},
	"clearwater_antidote": {"name": "Clearwater Antidote", "level": 1, "price": 32, "heal": 45, "heat": 0.35, "color": Color(0.45, 0.85, 0.75), "rarity": "common", "bottle": "drop",
		"need": {"moonbell": 2, "lavender": 1, "bog_jelly": 1}, "for": "Bad water and swamp fever."},
	"hearthfire_tonic": {"name": "Hearthfire Tonic", "level": 1, "price": 36, "heal": 55, "heat": 0.75, "color": Color(1.0, 0.55, 0.2), "rarity": "common", "bottle": "squat",
		"need": {"poppy": 2, "sunpetal": 1, "ember_shard": 1}, "for": "Cold that has got into the bones."},
	"honeythroat_syrup": {"name": "Honeythroat Syrup", "level": 1, "price": 24, "heal": 25, "heat": 0.55, "color": Color(1.0, 0.76, 0.3), "rarity": "common", "bottle": "tall",
		"need": {"sunpetal": 2, "lavender": 1}, "for": "Coughs, and voices that have gone missing."},
	"settlewell_bitters": {"name": "Settlewell Bitters", "level": 1, "price": 26, "heal": 30, "heat": 0.4, "color": Color(0.62, 0.72, 0.3), "rarity": "common", "bottle": "vial",
		"need": {"sage": 2, "flax": 1}, "for": "Making peace with your supper."},
	"ramfoot_tonic": {"name": "Ramfoot Tonic", "level": 2, "price": 42, "heal": 50, "heat": 0.5, "color": Color(0.4, 0.6, 0.95), "rarity": "uncommon", "bottle": "square",
		"need": {"flax": 2, "sage": 1, "ram_wool": 1}, "for": "Sure feet on bad rock."},
	"candlewatch_tonic": {"name": "Candlewatch Tonic", "level": 2, "price": 44, "heal": 40, "heat": 0.65, "color": Color(1.0, 0.88, 0.45), "rarity": "uncommon", "bottle": "round",
		"need": {"sunpetal": 2, "sage": 1, "glowmoss": 1}, "for": "Staying awake until it's over."},
	"owl_eye_drops": {"name": "Owl-Eye Drops", "level": 3, "price": 50, "heal": 40, "heat": 0.25, "color": Color(0.72, 0.62, 1.0), "rarity": "uncommon", "bottle": "vial",
		"need": {"violet": 2, "moonbell": 1, "wisp_dust": 1}, "for": "Seeing where no lamp should be lit."},
	"frostward_cordial": {"name": "Frostward Cordial", "level": 3, "price": 64, "heal": 65, "heat": 0.6, "color": Color(0.62, 0.86, 1.0), "rarity": "uncommon", "bottle": "tall",
		"need": {"sunpetal": 2, "poppy": 1, "rime_pelt": 1}, "for": "Keeping the winter on the outside."},
	"stoutheart_cordial": {"name": "Stoutheart Cordial", "level": 3, "price": 54, "heal": 55, "heat": 0.7, "color": Color(0.9, 0.34, 0.24), "rarity": "uncommon", "bottle": "heart",
		"need": {"rosebell": 2, "poppy": 1, "ember_shard": 1}, "for": "Saying the thing out loud."},
	"stoneskin_draught": {"name": "Stoneskin Draught", "level": 4, "price": 74, "heal": 90, "heat": 0.65, "color": Color(0.62, 0.66, 0.58), "rarity": "uncommon", "bottle": "squat", "stir": true,
		"need": {"sage": 2, "flax": 1, "chitin_plate": 2}, "for": "Taking a blow you saw coming."},
	"gentlebeast_drops": {"name": "Gentlebeast Drops", "level": 4, "price": 68, "heal": 60, "heat": 0.3, "color": Color(0.8, 0.66, 0.52), "rarity": "uncommon", "bottle": "drop",
		"need": {"lavender": 2, "rosebell": 1, "ram_wool": 1}, "for": "Horses, hounds and goats with opinions."},
	"venomward": {"name": "Venomward", "level": 5, "price": 100, "heal": 100, "heat": 0.4, "color": Color(0.55, 0.9, 0.35), "rarity": "rare", "bottle": "drop", "stir": true,
		"need": {"moonbell": 2, "poppy": 1, "stinger_venom": 1}, "for": "Stings, before they happen."},
	"quiet_walker": {"name": "Quiet Walker", "level": 6, "price": 126, "heal": 80, "heat": 0.3, "color": Color(0.42, 0.34, 0.68), "rarity": "rare", "bottle": "tall", "stir": true,
		"need": {"violet": 2, "lavender": 2, "stalker_pelt": 1}, "for": "Footsteps nobody hears."},
	"featherstep": {"name": "Featherstep", "level": 6, "price": 118, "heal": 85, "heat": 0.45, "color": Color(0.98, 0.9, 0.62), "rarity": "rare", "bottle": "round", "stir": true,
		"need": {"flax": 2, "rosebell": 1, "gryphon_feather": 2}, "for": "Falling slowly enough to change your mind."},
	"rememberwell": {"name": "Rememberwell", "level": 6, "price": 112, "heal": 80, "heat": 0.35, "color": Color(0.5, 0.56, 0.92), "rarity": "rare", "bottle": "round", "stir": true,
		"need": {"violet": 3, "moonbell": 1, "wisp_dust": 1}, "for": "What was on the tip of your tongue."},
	"emberblood": {"name": "Emberblood", "level": 7, "price": 134, "heal": 120, "heat": 0.85, "color": Color(1.0, 0.32, 0.12), "rarity": "rare", "bottle": "heart", "stir": true,
		"need": {"poppy": 3, "sunpetal": 1, "imp_horn": 1}, "for": "Walking where the ground burns."},
	"stormglass_draught": {"name": "Stormglass Draught", "level": 8, "price": 160, "heal": 130, "heat": 0.7, "color": Color(0.36, 0.72, 1.0), "rarity": "rare", "bottle": "square", "stir": true,
		"need": {"flax": 2, "violet": 1, "prism_dust": 3}, "for": "When the sky is looking for you."},
	"weavers_clarity": {"name": "Weaver's Clarity", "level": 9, "price": 230, "heal": 140, "heat": 0.5, "color": Color(0.8, 0.9, 1.0), "rarity": "epic", "bottle": "vial", "stir": true,
		"need": {"violet": 2, "flax": 2, "weaver_eye": 1}, "for": "Knowing which path is lying."},
	"drakeheart_elixir": {"name": "Drakeheart Elixir", "level": 10, "price": 310, "heal": 200, "heat": 0.9, "color": Color(1.0, 0.75, 0.25), "rarity": "epic", "bottle": "crown", "stir": true,
		"need": {"poppy": 2, "rosebell": 2, "drake_scale": 1}, "for": "Standing in front of something enormous."},
	"moonwell_dew": {"name": "Moonwell Dew", "level": 12, "price": 380, "heal": 260, "heat": 0.2, "color": Color(0.86, 0.94, 1.0), "rarity": "legendary", "bottle": "moon", "stir": true,
		"need": {"moonbell": 3, "lavender": 2, "wisp_dust": 2, "glowcap": 2}, "for": "What the Moonwell gives, if you ask it properly."},
}

## Lily's craft. Potions brewed and customers served both teach her
## (Brewing.brew_xp / serve_xp); CRAFT_XP[level - 1] is what each level takes.
const CRAFT_XP := [0, 60, 160, 300, 480, 710, 1000, 1360, 1800, 2330, 2960, 3700]
const TITLES := {1: "Herbwife", 3: "Apothecary", 6: "Trusted Apothecary", 9: "Master Apothecary", 12: "Moonwell Apothecary"}
## Things that come with a level besides recipes.
const LEVEL_NEWS := {
	4: "Customers who love a potion may pay in goods.",
	6: "People bring better things to trade: steel, and stranger.",
	9: "Word has crossed the Wall. Rare weapons change hands over your counter.",
	11: "Heroes drink your potions, and pay like heroes."}
## What sort of day it is (Brewing.draw_day): how many come, in how many rushes,
## and how many in each.
const DAYS := [
	{"odds": 0.28, "people": [4, 5], "rushes": [0, 1], "rush": [2, 2]},      # quiet
	{"odds": 0.44, "people": [6, 7], "rushes": [1, 1], "rush": [2, 3]},
	{"odds": 0.28, "people": [9, 10], "rushes": [1, 2], "rush": [3, 4]}]      # busy
## How often the next order is a mending draught, and right after another one.
const MENDING := 0.32
const MENDING_AGAIN := 0.1

## A recipe brewed often is known by heart: stars (0..5) at these many brews.
const STARS_AT := [2, 5, 9, 14, 20]
const PER_LEVEL := 0.02     # each craft level is worth this much more on a price
const PER_STAR := 0.03      # and each star in the recipe
const SHOP_VALUE := 0.35    # the town's shops value a bottle far below the people who need it

const FINE := 0.55
const FLAWLESS := 0.82
const MASTERWORK := 0.93
const MASTER_STARS := 2     # a masterwork needs a recipe you know this well
const QUALITY := ["Cloudy", "Fine", "Flawless", "Masterwork"]
const QUALITY_PAY := [0.6, 1.0, 1.3, 1.6]
const QUALITY_COLORS := [Color(0.72, 0.7, 0.66), Color(0.95, 0.88, 0.7), Color(1.0, 0.84, 0.4), Color(0.78, 0.92, 1.0)]

## Better things for the bench, bought from the book. What each does lives in
## brew_station.gd (steadier gauges) and brewing.gd (batches, prices).
const TOOLS := {
	"river_pestle": {"name": "River-stone Pestle", "price": 120, "level": 2, "text": "Heavy and even. The gold on the grinding wheel is wider."},
	"second_flask": {"name": "Twin Funnels", "price": 260, "level": 4, "text": "Brew two bottles at once, if you have the herbs for both."},
	"dragon_bellows": {"name": "Dragonskin Bellows", "price": 340, "level": 5, "text": "They breathe out slowly. The fire swings less."},
	"silver_ladle": {"name": "Silver Ladle", "price": 480, "level": 7, "text": "Pours like it is thinking. It is easier to stop at the line."},
	"moon_glass": {"name": "Moonglass Bottles", "price": 700, "level": 8, "text": "People pay a tenth more for a potion that looks like that."},
	"third_flask": {"name": "The Big Pot's Own Tap", "price": 900, "level": 10, "text": "Three bottles from one brew."},
}


## A bottle's item id carries its quality: "venomward" is Fine, "venomward@2"
## is Flawless. So the bag, the shelf and the shops all know how good it is.
static func bottle_id(recipe: String, q: int) -> StringName:
	return StringName(recipe if q == 1 else "%s@%d" % [recipe, q])


static func recipe_of(id: StringName) -> String:
	var r := String(id).get_slice("@", 0)
	return r if RECIPES.has(r) else ""


static func quality_of(id: StringName) -> int:
	var k := String(id)
	return clampi(int(k.get_slice("@", 1)), 0, 3) if k.contains("@") else 1


static func get_item(id: StringName) -> Dictionary:
	var k := String(id)
	var rid := recipe_of(id)
	if rid != "":
		var r: Dictionary = RECIPES[rid]
		var q := quality_of(id)
		var heal := roundi(float(r.heal) * [0.7, 1.0, 1.25, 1.5][q])
		return {"name": r.name if q == 1 else "%s %s" % [QUALITY[q], r.name], "kind": "consumable", "slot": "", "rarity": r.rarity, "weapon_type": "",
			"stats": {"heal": heal}, "value": roundi(float(r.price) * SHOP_VALUE * float(QUALITY_PAY[q])), "weight": 0.3,
			"description": "%s Brewed at Moss & Wildflower. Restores %d health." % [r["for"], heal],
			"icon": "res://art/items/icons/loot/minor_tonic.png"}
	if HERBS.has(k):
		return {"name": HERBS[k].name, "kind": "loot", "rarity": "common", "stats": {}, "value": 2, "weight": 0.05, "description": HERBS[k].note}
	return {}
