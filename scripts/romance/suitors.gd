extends RefCounted
## The four people Lily may grow close to. This file is who they are (looks,
## tastes, where they spend the day); what they say is in lines_<key>.gd and
## the rules are in romance.gd. All four are adults, and so is Lily (written as
## in her middle twenties). Each one's story is tied to a thread of the main
## quest:
##   juno     the glassblower      cold glass and what is caught in it
##   bastian  walks out for the lost   who carries people home, and what it costs
##   cass     comes over the garden wall at night   the lanterns, and Wick
##   thess    sings at the Players' Stand   the song that bound the Wall
##
## PeopleRoster.SUITORS is ROSTER below, so names, ages and voices work as they
## do for everybody else.

const KEYS := ["juno", "bastian", "cass", "thess"]

const ROSTER := {
	"juno": {"name": "Juno Calder", "short": "Juno", "cls": "metal", "sex": "female", "age": 28,
		"role": "the glassblower behind the Emberforge",
		"traits": {"courage": 0.7, "greed": 0.2, "honor": 0.7, "warmth": 0.9, "temper": 0.5, "humor": 0.9},
		"voice": {"f0": 205.0, "formant": 1.16, "speed": 5.8, "breath": 0.15, "growl": 0.0, "tts_pitch": 1.15, "tts_rate": 1.1},
		"start": 0, "friends": {}, "rivals": {}},
	"bastian": {"name": "Bastian Ashby", "short": "Bastian", "cls": "metal", "sex": "male", "age": 34,
		"role": "the one who walks out past the Wall for the lost",
		"traits": {"courage": 0.9, "greed": 0.05, "honor": 0.9, "warmth": 0.8, "temper": 0.1, "humor": 0.4},
		"voice": {"f0": 98.0, "formant": 0.97, "speed": 4.2, "breath": 0.15, "growl": 0.1, "tts_pitch": 0.82, "tts_rate": 0.92},
		"start": 0, "friends": {}, "rivals": {}},
	"cass": {"name": "Cassian Wick", "short": "Cass", "cls": "shadow", "sex": "male", "age": 29,
		"role": "the one who comes over the garden wall after dark",
		"traits": {"courage": 0.5, "greed": 0.1, "honor": 0.5, "warmth": 0.7, "temper": 0.2, "humor": 0.95},
		"voice": {"f0": 124.0, "formant": 1.02, "speed": 5.0, "breath": 0.3, "growl": 0.0, "tts_pitch": 1.0, "tts_rate": 1.0},
		"start": 0, "friends": {}, "rivals": {}},
	"thess": {"name": "Thessaly Rook", "short": "Thessaly", "cls": "water", "sex": "female", "age": 31,
		"role": "first voice of the Players' Stand",
		"traits": {"courage": 0.6, "greed": 0.3, "honor": 0.6, "warmth": 0.7, "temper": 0.3, "humor": 0.8},
		"voice": {"f0": 178.0, "formant": 1.1, "speed": 4.7, "breath": 0.3, "growl": 0.0, "tts_pitch": 1.0, "tts_rate": 0.96},
		"start": 0, "friends": {}, "rivals": {}},
}

## features: CharacterLook.features (HAIR_STYLES and SKIN are indexes in VrmBody).
## wear: armour pieces, faces always bare.
## haunts: [from hour, to hour, spot]; no entry for the hour = not about.
## herb: the flower from Lily's own field they like best. likes / dislikes: item kinds.
## orders: what they come into the shop for.
## where: the same day in words, for the Friends tab.
## helps: what turns up on the counter some mornings once you are together.
const WHO := {
	"juno": {
		"features": {"hair_style": 1, "hair_color": Color(0.44, 0.18, 0.08), "eye_color": Color(0.45, 0.8, 0.5), "skin": 1, "height": 0.98},
		"wear": ["bogiron_chest", "traveler_legs", "traveler_feet", "traveler_hands"],
		"haunts": [[7.0, 12.0, "forge"], [12.0, 13.5, "bakery"], [13.5, 19.0, "forge"], [19.0, 22.5, "tavern"]],
		"where": "By day at the Emberforge, evenings at the Last Hearth.",
		"walk": 4.2, "herb": "poppy", "colour": Color(1.0, 0.66, 0.36),
		"orders": ["mending_draught", "hearthfire_tonic"],
		"helps": [["ember_shard", 1], ["poppy", 3], ["sunpetal", 2]],
	},
	"bastian": {
		"features": {"hair_style": 12, "hair_color": Color(0.2, 0.13, 0.09), "eye_color": Color(0.62, 0.42, 0.27), "skin": 2, "beard": 2, "height": 1.05},
		"wear": ["outrider_chest", "traveler_legs", "outrider_feet", "traveler_hands"],
		"haunts": [[6.5, 10.0, "wallgate"], [10.0, 15.0, "chapel"], [15.0, 19.0, "lodge"], [19.0, 22.0, "lookout"]],
		"where": "Mornings at the Wall gate, then the Cathedral, the lodge, and the lookout at dusk.",
		"walk": 3.2, "herb": "lavender", "colour": Color(0.62, 0.76, 0.95),
		"orders": ["mending_draught", "clearwater_antidote", "owl_eye_drops"],
		"helps": [["glowmoss", 2], ["ram_wool", 1], ["bog_jelly", 1], ["chitin_plate", 1]],
	},
	"cass": {
		"features": {"hair_style": 2, "hair_color": Color(0.68, 0.75, 0.84), "eye_color": Color(0.68, 0.72, 0.78), "skin": 0, "beard": 0, "height": 1.0},
		"wear": ["crowfoot_chest", "crowfoot_legs", "crowfoot_feet"],
		"haunts": [[20.0, 24.0, "garden"], [0.0, 1.5, "garden"]],
		"haunts_day": [[9.0, 13.0, "shrine"], [13.0, 17.0, "scribe"], [17.0, 24.0, "garden"]],   # once the lantern is out
		"where": "In your garden, once it is dark.",
		"where_day": "By the shrine in the morning, at the scribe's after noon, in your garden by evening.",
		"walk": 3.6, "herb": "moonbell", "colour": Color(0.78, 0.8, 1.0),
		"orders": ["dreamless_sleep", "quiet_walker"],
		"helps": [["moonbell", 3], ["violet", 2], ["wisp_dust", 1]],
	},
	"thess": {
		"features": {"hair_style": 3, "hair_color": Color(0.16, 0.1, 0.16), "eye_color": Color(0.95, 0.7, 0.3), "skin": 4, "height": 1.02},
		"wear": ["listener_chest", "listener_legs", "listener_feet"],
		"haunts": [[10.0, 13.0, "bath"], [13.0, 17.0, "plot"], [17.0, 23.0, "stand"]],
		"where": "Mornings by the bathhouse, then the little garden on Lantern Way, and the Players' Stand from late afternoon.",
		"walk": 3.4, "herb": "violet", "colour": Color(0.95, 0.62, 0.9),
		"orders": ["mending_draught", "dreamless_sleep"],
		"helps": [["violet", 3], ["lavender", 3], ["rosebell", 2]],
	},
}

## What they give Lily. Keepsakes stay hers (kind "quest"); the four from the
## night before the Beacon can be worn.
const ITEMS := {
	&"cold_bottle": {"name": "Juno's Clear Bottle", "kind": "quest", "rarity": "uncommon", "value": 0, "weight": 0.1,
		"icon": "res://art/items/icons/loot/minor_tonic.png",
		"description": "A present. It never fogs and never sweats, and it is always a little too cold to hold."},
	&"fogged_bottle": {"name": "Ordinary Bottle", "kind": "armor", "slot": "amulet", "rarity": "epic", "value": 0, "weight": 0.1,
		"stats": {"health": 25, "resist": 6}, "icon_like": &"glass_moth_pendant",
		"description": "Juno's own sand and Juno's own breath, on a cord. It fogs when you breathe on it. It is supposed to."},
	&"goat_bell": {"name": "Bastian's Bell", "kind": "armor", "slot": "amulet", "rarity": "epic", "value": 0, "weight": 0.1,
		"stats": {"health": 20, "stamina": 20}, "icon_like": &"harvest_charm",
		"description": "The little brass bell the lost listen for. \"Ring it if you're lost. I'll hear it.\""},
	&"cart_poem": {"name": "A Poem, Folded Small", "kind": "armor", "slot": "amulet", "rarity": "epic", "value": 0, "weight": 0.05,
		"stats": {"stamina": 25, "crit": 4}, "icon_like": &"marsh_lights_charm",
		"description": "Eight lines in a very good hand, worn in a locket. There is a cart in it."},
	&"tuning_fork": {"name": "Thessaly's Tuning Fork", "kind": "armor", "slot": "amulet", "rarity": "epic", "value": 0, "weight": 0.1,
		"stats": {"magic": 10, "health": 15}, "icon_like": &"sunwards_amulet",
		"description": "Strike it and it gives you the first note. It is up to you to finish the song."},
}


static func who(key: String) -> Dictionary:
	return WHO.get(key, {})


static func named(key: String) -> String:
	return ROSTER[key].short if ROSTER.has(key) else key.capitalize()


## A new body for one of them, not yet in the world: add it, then dress() it.
static func body(key: String) -> Adventurer:
	var i: Dictionary = ROSTER[key]
	var a: Adventurer = preload("res://scenes/characters/adventurer.tscn").instantiate()
	a.name = "Suitor_" + key
	a.display_name = i.name
	a.class_id = i.cls
	a.sex = i.sex
	a.walk_speed = float(WHO[key].walk)
	a.set_meta("people_key", key)
	a.set_meta("features", WHO[key].features)
	a.add_to_group("npcs")
	return a


static func dress(a: Adventurer, key: String) -> void:
	preload("res://scripts/characters/wardrobe.gd").dress(a, WHO[key].wear)
