class_name PeopleRoster
extends RefCounted
## Who lives in the outpost: the twelve regulars (adventurers you can befriend,
## raid with, or make into enemies) and the story cast (so their voices,
## moods and opinions of you work the same way).
##
## Edit freely: People reads everything from here. Words they say live in
## PeopleLines; this file is who they are.
##
## traits (0..1): courage, greed, honor, warmth, temper, humor.
##   They decide how each person reacts to what you do (People.TAG_WEIGHTS),
##   whether they join a raid, and whether they betray you.
## voice: how they sound. f0 = speaking pitch in Hz,
##   formant = vocal tract scale (1.0 adult male, ~1.18 adult female, ~1.3 young),
##   speed = syllables per second, breath = 0..1 airiness, growl = 0..1 roughness,
##   tts_pitch / tts_rate = for the spoken (system text-to-speech) voice.
## kit: weapon kind (WeaponData.make) they carry beyond the Wall; shield = has one.
## haunts: town buildings they hang about (TownBuilder names; morning, afternoon, evening).
## start: affinity toward you on a new journey (-100..100).
## friends / rivals: their bonds with others. A rival entry is the reason, in
##   their own words, which they will tell you if you ask.

const REGULARS := {
	"ardan": {
		"name": "Ardan Vey", "short": "Ardan", "cls": "dragon", "sex": "male", "age": 52,
		"role": "a scarred veteran of forty crossings",
		"traits": {"courage": 0.9, "greed": 0.25, "honor": 0.85, "warmth": 0.4, "temper": 0.75, "humor": 0.25},
		"voice": {"f0": 92.0, "formant": 0.96, "speed": 4.2, "breath": 0.15, "growl": 0.45, "tts_pitch": 0.72, "tts_rate": 0.92},
		"kit": "greatsword", "shield": false, "level": 14,
		"haunts": ["WallstoneArmory", "WardenLodge", "LedgeTavern"],
		"start": 0,
		"friends": {"dorran": 55},
		"rivals": {"grenn": "Grenn Halvard left my brother to the Ashmaw and walked home with his sword. He wears it on his hip. Every day."},
		"likes": ["brave", "honor_duel", "mercy", "law"], "dislikes": ["coward", "ruthless", "robbed_friend"],
	},
	"kes": {
		"name": "Kestrel Marrow", "short": "Kes", "cls": "shadow", "sex": "female", "age": 26,
		"role": "a cheerful thief with very quick hands",
		"traits": {"courage": 0.55, "greed": 0.85, "honor": 0.2, "warmth": 0.6, "temper": 0.3, "humor": 0.9},
		"voice": {"f0": 205.0, "formant": 1.16, "speed": 6.4, "breath": 0.25, "growl": 0.0, "tts_pitch": 1.25, "tts_rate": 1.18},
		"kit": "dagger", "shield": false, "level": 9,
		"haunts": ["LootExchange", "StashHouse", "LedgeTavern"],
		"start": 5,
		"friends": {"mordecai": 45},
		"rivals": {
			"dorran": "Captain Ashby chased me across three provinces over a duke's spoons. Three! He still carries the warrant. Folded. Lovingly.",
			"tam": "The boy says I took his first pack. He left it lying in the grass. That's not stealing, that's tidying.",
		},
		"likes": ["generous", "clever", "coin", "rule_bent"], "dislikes": ["law", "preachy", "stingy"],
	},
	"ottoline": {
		"name": "Sister Ottoline", "short": "Ottoline", "cls": "life", "sex": "female", "age": 58,
		"role": "a battlefield healer who keeps the Cathedral",
		"traits": {"courage": 0.6, "greed": 0.1, "honor": 0.9, "warmth": 0.85, "temper": 0.35, "humor": 0.35},
		"voice": {"f0": 185.0, "formant": 1.12, "speed": 4.6, "breath": 0.35, "growl": 0.0, "tts_pitch": 1.08, "tts_rate": 0.9},
		"kit": "staff", "shield": false, "level": 11,
		"haunts": ["Chapel", "Apothecary", "Bathhouse"],
		"start": 8,
		"friends": {"tam": 50, "maren": 45},
		"rivals": {"mordecai": "Mordecai Thrale digs up the dead and sells them by the ounce. Their rings. Their crowns. Their bones, if the price is right."},
		"likes": ["mercy", "generous", "faith", "brave"], "dislikes": ["ruthless", "grave_robbing", "robbed_friend"],
	},
	"dorran": {
		"name": "Captain Dorran Ashby", "short": "Dorran", "cls": "metal", "sex": "male", "age": 61,
		"role": "a retired watch captain who still keeps the peace",
		"traits": {"courage": 0.8, "greed": 0.2, "honor": 0.95, "warmth": 0.4, "temper": 0.5, "humor": 0.15},
		"voice": {"f0": 112.0, "formant": 1.0, "speed": 4.4, "breath": 0.05, "growl": 0.15, "tts_pitch": 0.85, "tts_rate": 0.95},
		"kit": "sword", "shield": true, "level": 12,
		"haunts": ["WardenLodge", "Scribe", "LedgeTavern"],
		"start": 0,
		"friends": {"ardan": 55, "hask": 40},
		"rivals": {"kes": "Kestrel Marrow is a thief with a warrant and a smile. The smile is the dangerous part."},
		"likes": ["law", "honor_duel", "brave", "mercy"], "dislikes": ["rule_bent", "ruthless", "coin", "robbed_friend"],
	},
	"mordecai": {
		"name": "Mordecai Thrale", "short": "Mordecai", "cls": "shadow", "sex": "male", "age": 56,
		"role": "a soft-spoken relic dealer",
		"traits": {"courage": 0.45, "greed": 0.8, "honor": 0.35, "warmth": 0.25, "temper": 0.2, "humor": 0.55},
		"voice": {"f0": 104.0, "formant": 0.98, "speed": 3.8, "breath": 0.55, "growl": 0.0, "tts_pitch": 0.8, "tts_rate": 0.82},
		"kit": "wand", "shield": false, "level": 10,
		"haunts": ["RelicVault", "LootExchange", "Bathhouse"],
		"start": 0,
		"friends": {"kes": 45, "quillon": 40},
		"rivals": {"ottoline": "The good Sister calls me a grave robber. What roof her cathedral still has was paid for with my relic money. She knows. She prays about it."},
		"likes": ["coin", "clever", "grave_robbing", "ruthless"], "dislikes": ["preachy", "faith", "stingy"],
	},
	"pell": {
		"name": "Pell Brightwater", "short": "Pell", "cls": "water", "sex": "male", "age": 38,
		"role": "a big-hearted drinker who sings too loud",
		"traits": {"courage": 0.3, "greed": 0.3, "honor": 0.55, "warmth": 0.9, "temper": 0.2, "humor": 0.95},
		"voice": {"f0": 128.0, "formant": 1.02, "speed": 3.9, "breath": 0.2, "growl": 0.1, "tts_pitch": 1.0, "tts_rate": 0.86},
		"kit": "hammer", "shield": false, "level": 6,
		"haunts": ["LedgeTavern", "Bakery", "Bathhouse"],
		"start": 15,
		"friends": {"madge": 45},
		"rivals": {"jory": "Old Jory thinks I killed his dog. I sang. Near a bear. It's not the same thing. ...It's a bit the same thing."},
		"likes": ["generous", "mercy", "fun"], "dislikes": ["ruthless", "stingy", "preachy"],
	},
	"wren": {
		"name": "Wren Ashdown", "short": "Wren", "cls": "water", "sex": "female", "age": 24,
		"role": "a nervous scholar mapping the land beyond",
		"traits": {"courage": 0.25, "greed": 0.2, "honor": 0.7, "warmth": 0.65, "temper": 0.25, "humor": 0.4},
		"voice": {"f0": 228.0, "formant": 1.2, "speed": 6.0, "breath": 0.45, "growl": 0.0, "tts_pitch": 1.35, "tts_rate": 1.12},
		"kit": "crossbow", "shield": false, "level": 5,
		"haunts": ["CartographerTower", "Scribe", "Chapel"],
		"start": 10,
		"friends": {"jory": 50, "ilse": 35},
		"rivals": {"grenn": "Grenn burned three months of my maps so nobody else could find his hunting grounds. He laughed. He warmed his hands on them."},
		"likes": ["clever", "mercy", "brave", "generous"], "dislikes": ["ruthless", "grave_robbing"],
	},
	"grenn": {
		"name": "Grenn Halvard", "short": "Grenn", "cls": "dragon", "sex": "male", "age": 42,
		"role": "a hulking raider they call the Butcher",
		"traits": {"courage": 0.85, "greed": 0.9, "honor": 0.1, "warmth": 0.1, "temper": 0.85, "humor": 0.4},
		"voice": {"f0": 84.0, "formant": 0.92, "speed": 3.6, "breath": 0.1, "growl": 0.75, "tts_pitch": 0.62, "tts_rate": 0.88},
		"kit": "axe", "shield": false, "level": 15,
		"haunts": ["Emberforge", "LootExchange", "LedgeTavern"],
		"start": -10,
		"friends": {"seraphine": 40},
		"rivals": {
			"ardan": "Vey's brother was slow. The Ashmaw was fast. I was faster. That's the whole story, and Vey can choke on it.",
			"wren": "The little map girl drew my hunting grounds for any fool to read. So I fed the maps to a fire. Cheaper than feeding her to one.",
		},
		"likes": ["ruthless", "brave", "coin", "strength"], "dislikes": ["coward", "mercy", "preachy", "law"],
	},
	"seraphine": {
		"name": "Seraphine Duval", "short": "Seraphine", "cls": "metal", "sex": "female", "age": 31,
		"role": "a proud duelist with a famous blade",
		"traits": {"courage": 0.75, "greed": 0.45, "honor": 0.65, "warmth": 0.3, "temper": 0.65, "humor": 0.3},
		"voice": {"f0": 196.0, "formant": 1.14, "speed": 5.2, "breath": 0.1, "growl": 0.0, "tts_pitch": 1.12, "tts_rate": 1.02},
		"kit": "sword", "shield": false, "level": 13,
		"haunts": ["LanternGarden", "WallstoneArmory", "Bathhouse"],
		"start": 0,
		"friends": {"grenn": 40},
		"rivals": {"madge": "Margery Coyle sold me my grandmother's blade. My grandmother's blade was tin. Painted tin. I want my gold, and an apology, in that order."},
		"likes": ["honor_duel", "strength", "brave", "flattery"], "dislikes": ["coward", "coin", "rule_bent"],
	},
	"tam": {
		"name": "Tam Fennick", "short": "Tam", "cls": "life", "sex": "male", "age": 17,
		"role": "a starry-eyed youngster on his first season",
		"traits": {"courage": 0.6, "greed": 0.35, "honor": 0.7, "warmth": 0.8, "temper": 0.45, "humor": 0.6},
		"voice": {"f0": 158.0, "formant": 1.22, "speed": 6.2, "breath": 0.15, "growl": 0.0, "tts_pitch": 1.3, "tts_rate": 1.2},
		"kit": "spear", "shield": false, "level": 3,
		"haunts": ["Fletcher", "Stables", "Chapel"],
		"start": 20,
		"friends": {"ottoline": 50, "ardan": 35},
		"rivals": {"kes": "Kes took my first pack! I'd only put it down for a second. There was a frog."},
		"likes": ["brave", "generous", "honor_duel", "mercy"], "dislikes": ["ruthless", "robbed_friend", "stingy"],
	},
	"madge": {
		"name": "Margery Coyle", "short": "Madge", "cls": "metal", "sex": "female", "age": 51,
		"role": "a shrewd trader who crosses for the margins",
		"traits": {"courage": 0.5, "greed": 0.75, "honor": 0.4, "warmth": 0.55, "temper": 0.35, "humor": 0.7},
		"voice": {"f0": 172.0, "formant": 1.1, "speed": 5.6, "breath": 0.1, "growl": 0.1, "tts_pitch": 1.02, "tts_rate": 1.1},
		"kit": "mace", "shield": true, "level": 8,
		"haunts": ["Bakery", "LootExchange", "LedgeTavern"],
		"start": 5,
		"friends": {"pell": 45, "quillon": 25},
		"rivals": {"seraphine": "Duval bought a sword at a fair price and broke it on a troll. Now it's 'tin'. Everything's tin when you hit a troll with it, love."},
		"likes": ["coin", "clever", "generous", "fun"], "dislikes": ["stingy", "preachy", "ruthless"],
	},
	"jory": {
		"name": "Old Jory Thistle", "short": "Jory", "cls": "life", "sex": "male", "age": 71,
		"role": "a cynical old trapper who knows every trail",
		"traits": {"courage": 0.65, "greed": 0.4, "honor": 0.55, "warmth": 0.2, "temper": 0.6, "humor": 0.5},
		"voice": {"f0": 98.0, "formant": 0.97, "speed": 3.4, "breath": 0.4, "growl": 0.35, "tts_pitch": 0.75, "tts_rate": 0.8},
		"kit": "bow", "shield": false, "level": 12,
		"haunts": ["Stables", "Fletcher", "LedgeTavern"],
		"start": -5,
		"friends": {"wren": 50},
		"rivals": {"pell": "Brightwater sang. At a bear. The bear came. My dog went to meet it. Ask him to sing you that one."},
		"likes": ["brave", "clever", "quiet"], "dislikes": ["coward", "fun", "reckless"],
	},
}

## The main questline's people. Same fields; they never join raids
## (no "kit") and stay where the story puts them.
const STORY := {
	"odric": {"name": "Odric", "short": "Odric", "cls": "metal", "sex": "male", "age": 82,
		"traits": {"courage": 0.6, "greed": 0.2, "honor": 0.7, "warmth": 0.8, "temper": 0.2, "humor": 0.6},
		"voice": {"f0": 118.0, "formant": 1.0, "speed": 4.6, "breath": 0.2, "growl": 0.1, "tts_pitch": 0.92, "tts_rate": 0.95},
		"start": 15, "friends": {"ilsabet": 40}, "rivals": {}},
	"ilsabet": {"name": "Ilsabet", "short": "Ilsabet", "cls": "life", "sex": "female", "age": 54,
		"traits": {"courage": 0.4, "greed": 0.4, "honor": 0.7, "warmth": 0.85, "temper": 0.3, "humor": 0.6},
		"voice": {"f0": 180.0, "formant": 1.12, "speed": 5.0, "breath": 0.2, "growl": 0.0, "tts_pitch": 1.05, "tts_rate": 1.0},
		"start": 15, "friends": {"odric": 40, "pell": 30}, "rivals": {}},
	"quillon": {"name": "Quillon", "short": "Quillon", "cls": "water", "sex": "male", "age": 44,
		"traits": {"courage": 0.3, "greed": 0.85, "honor": 0.35, "warmth": 0.3, "temper": 0.3, "humor": 0.5},
		"voice": {"f0": 135.0, "formant": 1.04, "speed": 5.4, "breath": 0.3, "growl": 0.0, "tts_pitch": 1.1, "tts_rate": 1.08},
		"start": 0, "friends": {"mordecai": 40, "madge": 25}, "rivals": {}},
	"maren": {"name": "Maren", "short": "Maren", "cls": "life", "sex": "female", "age": 66,
		"traits": {"courage": 0.6, "greed": 0.1, "honor": 0.85, "warmth": 0.7, "temper": 0.3, "humor": 0.3},
		"voice": {"f0": 170.0, "formant": 1.1, "speed": 4.4, "breath": 0.4, "growl": 0.0, "tts_pitch": 0.98, "tts_rate": 0.9},
		"start": 5, "friends": {"ottoline": 45}, "rivals": {}},
	"hask": {"name": "Warden Hask", "short": "Hask", "cls": "metal", "sex": "male", "age": 57,
		"traits": {"courage": 0.8, "greed": 0.2, "honor": 0.8, "warmth": 0.3, "temper": 0.55, "humor": 0.1},
		"voice": {"f0": 100.0, "formant": 0.97, "speed": 4.0, "breath": 0.05, "growl": 0.3, "tts_pitch": 0.7, "tts_rate": 0.9},
		"start": 0, "friends": {"dorran": 40}, "rivals": {}},
	"ilse": {"name": "Ilse Vane", "short": "Ilse", "cls": "water", "sex": "female", "age": 47,
		"traits": {"courage": 0.5, "greed": 0.3, "honor": 0.6, "warmth": 0.5, "temper": 0.3, "humor": 0.7},
		"voice": {"f0": 200.0, "formant": 1.15, "speed": 5.6, "breath": 0.2, "growl": 0.0, "tts_pitch": 1.15, "tts_rate": 1.08},
		"start": 5, "friends": {"wren": 35}, "rivals": {}},
	"aurel": {"name": "Custodian Aurel", "short": "Aurel", "cls": "metal", "sex": "male", "age": 74,
		"traits": {"courage": 0.4, "greed": 0.3, "honor": 0.8, "warmth": 0.4, "temper": 0.2, "humor": 0.2},
		"voice": {"f0": 124.0, "formant": 1.02, "speed": 3.9, "breath": 0.3, "growl": 0.0, "tts_pitch": 0.95, "tts_rate": 0.85},
		"start": 0, "friends": {}, "rivals": {}},
	"vesper": {"name": "Vesper", "short": "Vesper", "cls": "shadow", "sex": "female", "age": 29,
		"traits": {"courage": 0.9, "greed": 0.2, "honor": 0.5, "warmth": 0.3, "temper": 0.2, "humor": 0.4},
		"voice": {"f0": 165.0, "formant": 1.08, "speed": 4.0, "breath": 0.6, "growl": 0.0, "tts_pitch": 0.9, "tts_rate": 0.85},
		"start": 0, "friends": {}, "rivals": {}},
}

## Faces that must fit the person (CharacterLook.features; the numbers count
## VrmBody.HAIR_STYLES and BEARDS). Whoever is missing keeps the draw their name gives.
const LOOKS := {
	"ardan": {"hair_style": 12, "beard": 2, "hair_color": Color(0.20, 0.13, 0.10), "skin": 2},          # forty crossings
	"dorran": {"hair_style": 15, "beard": 1, "hair_color": Color(0.16, 0.15, 0.17), "skin": 1},         # a captain, not a brawler
	"grenn": {"hair_style": 7, "beard": 2, "hair_color": Color(0.42, 0.17, 0.08), "skin": 1},
	"tam": {"hair_style": 0, "beard": 0, "hair_color": Color(0.46, 0.30, 0.17), "skin": 1},                                                             # "the boy"
	"odric": {"beard": 3, "hair_color": Color(0.36, 0.30, 0.26), "skin": 1},                          # bald at 82, and all of it in the beard
	"hask": {"hair_style": 3, "beard": 1, "hair_color": Color(0.17, 0.13, 0.11), "skin": 2},
	"mordecai": {"hair_style": 12, "beard": 4, "hair_color": Color(0.10, 0.09, 0.10), "skin": 0},
	"pell": {"hair_style": 15, "beard": 2, "hair_color": Color(0.50, 0.33, 0.17), "skin": 1},
	"jory": {"hair_style": 2, "beard": 3, "hair_color": Color(0.33, 0.27, 0.22), "skin": 2},
	"kes": {"hair_style": 1, "hair_color": Color(0.30, 0.10, 0.09), "eye_color": Color(0.45, 0.66, 0.44), "skin": 1},
	"wren": {"hair_style": 2, "hair_color": Color(0.38, 0.27, 0.18), "eye_color": Color(0.42, 0.50, 0.62), "skin": 0},
	"seraphine": {"hair_style": 3, "hair_color": Color(0.13, 0.08, 0.08), "eye_color": Color(0.42, 0.30, 0.26), "skin": 2},
	"ottoline": {"hair_style": 0, "hair_color": Color(0.40, 0.34, 0.29), "skin": 1},
	"ilsabet": {"hair_style": 2, "hair_color": Color(0.40, 0.20, 0.11), "eye_color": Color(0.40, 0.52, 0.34), "skin": 2},
	"maren": {"hair_style": 4, "hair_color": Color(0.42, 0.38, 0.34), "skin": 1},
	"ilse": {"hair_style": 0, "hair_color": Color(0.22, 0.19, 0.18), "eye_color": Color(0.38, 0.52, 0.52), "skin": 1},   # the same Ilse on the street and in her tower
	"vesper": {"hair_style": 3, "hair_color": Color(0.56, 0.52, 0.64), "eye_color": Color(0.55, 0.50, 0.66), "skin": 0},   # the one odd head of hair in the square
	"madge": {"hair_style": 4, "hair_color": Color(0.36, 0.20, 0.12)},
	"quillon": {"hair_style": 11, "beard": 4, "hair_color": Color(0.10, 0.10, 0.13), "skin": 1},        # an assessor's neatness
	"aurel": {"hair_style": 12, "beard": 3, "hair_color": Color(0.30, 0.26, 0.24)},                    # white by now
	# behind the counters, by name
	"Holt": {"hair_style": 4, "hair_color": Color(0.24, 0.13, 0.08), "skin": 3}, "Brannoc": {"hair_style": 5, "beard": 2, "hair_color": Color(0.36, 0.18, 0.09), "skin": 1},
	"Wenna Grey": {"hair_style": 1, "hair_color": Color(0.46, 0.43, 0.40), "skin": 1}, "Oswin": {"hair_style": 11, "beard": 0, "hair_color": Color(0.36, 0.20, 0.10), "skin": 0},
	"Dunstan": {"hair_style": 3, "beard": 2, "hair_color": Color(0.28, 0.17, 0.10), "skin": 1}, "Hollis": {"hair_style": 0, "hair_color": Color(0.56, 0.43, 0.26), "skin": 1},
	"Saffi": {"hair_style": 1, "hair_color": Color(0.11, 0.09, 0.09), "eye_color": Color(0.40, 0.28, 0.20), "skin": 4}, "Old Mags": {"hair_style": 4, "hair_color": Color(0.70, 0.68, 0.65), "skin": 2},
	"Corwin": {"hair_style": 14, "beard": 4, "hair_color": Color(0.38, 0.14, 0.09), "skin": 1}, "Linnet": {"hair_style": 2, "hair_color": Color(0.48, 0.26, 0.13), "skin": 1},
	"Opaline": {"hair_style": 3, "hair_color": Color(0.58, 0.56, 0.54), "eye_color": Color(0.42, 0.56, 0.54), "skin": 2}, "Bram": {"hair_style": 7, "beard": 2, "hair_color": Color(0.22, 0.15, 0.10), "skin": 2},
	"Huw": {"hair_style": 15, "beard": 1, "hair_color": Color(0.42, 0.28, 0.16), "skin": 1}, "Gideon": {"hair_style": 9, "beard": 1, "hair_color": Color(0.16, 0.12, 0.10), "skin": 3},
	"Fen": {"hair_style": 4, "hair_color": Color(0.30, 0.20, 0.13), "skin": 2}, "Wisp": {"hair_style": 3, "hair_color": Color(0.72, 0.70, 0.62), "skin": 0},
	"Jessamy": {"hair_style": 1, "hair_color": Color(0.33, 0.16, 0.10), "skin": 3}, "Tamsin": {"hair_style": 0, "hair_color": Color(0.20, 0.15, 0.13), "skin": 2},
}


static func look_of(who: String) -> Dictionary:
	var key := key_for_name(who)
	return LOOKS.get(key if key != "" else who, {}).duplicate()


## Display names the story uses that differ from "name" above.
const ALIASES := {"Warden Hask": "hask", "Custodian Aurel": "aurel", "Ilse Vane": "ilse"}


## How old someone is, by full or short name (0 when not on the roster).
static func age_of(who: String) -> float:
	var key := key_for_name(who)
	return float(info(key).get("age", 0)) if key != "" else 0.0


## The four people Lily may grow close to (scripts/romance/). Known by name,
## face and voice like everyone here, but left out of keys() and all(): they
## have their own feelings about her, and no part in feuds, raids or thefts.
const SUITORS := preload("res://scripts/romance/suitors.gd").ROSTER


static func all() -> Dictionary:
	var d := REGULARS.duplicate()
	d.merge(STORY)
	return d


static func has(key: String) -> bool:
	return REGULARS.has(key) or STORY.has(key) or SUITORS.has(key)


static func info(key: String) -> Dictionary:
	if REGULARS.has(key):
		return REGULARS[key]
	return STORY.get(key, SUITORS.get(key, {}))


static func is_regular(key: String) -> bool:
	return REGULARS.has(key)


static func keys() -> Array:
	return REGULARS.keys() + STORY.keys()


## Finds who a display name belongs to ("Ardan Vey", "Ardan", "Warden Hask").
## "" when nobody on the roster has that name.
static func key_for_name(who: String) -> String:
	if who == "":
		return ""
	if ALIASES.has(who):
		return ALIASES[who]
	var low := who.to_lower()
	if has(low):
		return low
	for k in keys() + SUITORS.keys():
		var i := info(k)
		if i.get("name", "") == who or i.get("short", "") == who:
			return k
	return ""


static func display(key: String) -> String:
	return info(key).get("name", key.capitalize())


static func short(key: String) -> String:
	return info(key).get("short", display(key))


static func trait_of(key: String, t: String) -> float:
	return float(info(key).get("traits", {}).get(t, 0.5))


## The reason `key` gives for disliking `other`, or "".
static func grievance(key: String, other: String) -> String:
	return str(info(key).get("rivals", {}).get(other, ""))


## Every pair of people who start out at odds: [[a, b], ...] (each pair once).
static func feuds() -> Array:
	var out: Array = []
	for k in REGULARS:
		for r in REGULARS[k].get("rivals", {}):
			if not out.any(func(p): return (p[0] == r and p[1] == k)):
				out.append([k, r])
	return out


## Somebody not on the roster: merchants sound like the body behind the counter,
## anyone else is a stable pick from the name.
static func sounds_female(who: String) -> bool:
	var sex := ShopCatalog.keeper_sex(who)
	if sex == "":
		sex = preload("res://scripts/outpost/householders_lines.gd").sex_of(who)
	return sex == "female" if sex != "" else (absi(who.hash()) % 2) == 1


## A voice for anybody, even people not on the roster (merchants, rivals):
## a stable pick from the name, so the same stranger always sounds the same.
static func voice_for(who: String) -> Dictionary:
	var key := key_for_name(who)
	if key != "":
		var v: Dictionary = info(key).get("voice", {}).duplicate()
		v["sex"] = info(key).get("sex", "male")
		return v
	var h := absi(who.hash())
	var female := sounds_female(who)
	var r := float((h / 7) % 1000) / 1000.0
	var r2 := float((h / 7001) % 1000) / 1000.0
	return {
		"f0": (165.0 + r * 60.0) if female else (90.0 + r * 50.0),
		"formant": (1.1 + r2 * 0.1) if female else (0.94 + r2 * 0.1),
		"speed": 4.0 + r2 * 2.0, "breath": r * 0.4, "growl": 0.0 if female else r2 * 0.3,
		"tts_pitch": (1.0 + r * 0.3) if female else (0.7 + r * 0.3), "tts_rate": 0.9 + r2 * 0.2,
		"sex": "female" if female else "male",
	}
