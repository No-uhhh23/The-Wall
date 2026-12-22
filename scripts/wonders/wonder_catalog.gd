class_name WonderCatalog
extends RefCounted
## Every wonder: what it is, where it may stand and how much room it needs.
##
##   script   scripts/wonders/kinds/<script>.gd
##   name     shown once, when you find it
##   lore     one line under the name. Never an explanation.
##   regions  BeyondWorldGen.Biome ids it suits ([] = anywhere)
##   off      how far from the trail, [least, most] metres
##   room     radius of ground it needs clear and fairly level
##   rough    most the ground may rise or fall inside that room
##   find     you have found it when you are this close
##   wake     it gets frames within this distance
##   far      built from this distance (0: when you are within wake + 200)
##   models   sculpts to read from disk first (models/beyond/wonder_*.res)
##   roam     true: has no place, turns up by itself (night sky, far ridges)
##
## Order matters: the first ones get the pick of the empty stretches.

const B := BeyondWorldGen.Biome

const ALL: Array = [
	{"id": "sky_chain", "script": "sky_chain", "name": "The Mooring", "lore": "Every link is as long as a cart. Nobody has seen what it holds.",
		"regions": [B.VALE, B.HIGHLANDS, B.ASHEN, B.BADLANDS], "off": [45, 110], "room": 12.0, "rough": 4.0, "find": 40.0, "wake": 420.0, "far": 1700.0, "models": ["link", "link_shape", "staple"]},
	{"id": "breathing_hill", "script": "breathing_hill", "name": "The Hill That Breathes", "lore": "Shepherds graze their flocks elsewhere. They do not say why.",
		"regions": [B.VALE, B.HIGHLANDS, B.DEEPWOOD], "off": [38, 75], "room": 27.0, "rough": 7.0, "find": 24.0, "wake": 120.0, "models": ["socket", "socket_shape", "lid_up", "lid_low"]},
	{"id": "onlookers", "script": "onlookers", "name": "The Onlookers", "lore": "Seven travellers, turned to stone. You counted six from the road.",
		"regions": [B.DEEPWOOD, B.HIGHLANDS, B.ASHEN], "off": [24, 60], "room": 17.0, "rough": 4.5, "find": 20.0, "wake": 70.0, "models": ["onlooker0", "onlooker1", "onlooker2", "onlooker3"]},
	{"id": "long_table", "script": "long_table", "name": "The Long Table", "lore": "Laid for thirteen. The soup is still hot.",
		"regions": [B.VALE, B.SHIMMER], "off": [22, 60], "room": 11.0, "rough": 1.8, "find": 14.0, "wake": 80.0, "models": ["board", "chair", "chair_high", "roast", "loaf", "pie", "fruit", "goblet", "dish", "bones"]},
	{"id": "night_drifter", "script": "night_drifter", "name": "The Night Drifter", "lore": "It has never once looked down.",
		"roam": true, "find": 230.0, "wake": 1200.0, "models": ["drifter"]},
	{"id": "long_walker", "script": "long_walker", "name": "The Long Walker", "lore": "It was closer than the hills. It is hard to say how much closer.",
		"roam": true, "find": 420.0, "wake": 1200.0, "models": ["walker_body", "walker_leg", "walker_arm", "walker_foot", "walker_hand"]},
]

## Keepsakes, one from each wonder that gives one.
const ITEMS := {
	&"wonder_tear": {"name": "A Tear, Cold as Glass", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"magic": 10, "health": 14}, "value": 170, "weight": 0.3,
		"description": "It rolled out of the hill and stopped at your feet. Hold it to your ear and you can hear breathing."},
	&"wonder_link_pin": {"name": "Pin from the Mooring", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"armor": 5, "stamina": 10}, "value": 160, "weight": 0.6,
		"description": "It fell a very long way. Somebody up there let go of it."},
	&"wonder_place_card": {"name": "Thirteenth Spoon", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"health": 16}, "value": 90, "weight": 0.1,
		"description": "Silver. The initials worn into the handle are yours."},
}


static func get_def(id: String) -> Dictionary:
	for d: Dictionary in ALL:
		if d.id == id:
			return d
	return {}
