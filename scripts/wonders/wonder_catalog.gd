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
##   shore    true: stands where the land runs down into water, and faces it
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
	{"id": "standing_rain", "script": "standing_rain", "name": "The Standing Rain", "lore": "It began to rain here once. Then something was said, and it stopped to listen.",
		"regions": [B.SHIMMER], "off": [24, 60], "room": 15.0, "rough": 4.0, "find": 14.0, "wake": 130.0, "far": 420.0, "models": ["goblet"]},
	{"id": "dry_ship", "script": "dry_ship", "name": "The Ship That Came Overland", "lore": "No river. No road wide enough. Her anchor is still up.",
		"regions": [B.BADLANDS, B.FROSTPEAKS, B.ASHEN], "off": [30, 80], "room": 14.0, "rough": 3.2, "find": 18.0, "wake": 170.0, "far": 700.0, "models": ["ship", "ship_shape", "mast", "mast_shape", "bell", "lantern"]},
	{"id": "moth_tree", "script": "moth_tree", "name": "The Tree in Leaf", "lore": "It has not had a leaf of its own in a hundred years.",
		"regions": [B.SHIMMER, B.VALE, B.DEEPWOOD], "off": [20, 50], "room": 9.0, "rough": 2.6, "find": 9.0, "wake": 90.0, "far": 450.0},
	{"id": "held_lightning", "script": "held_lightning", "name": "The Held Breath", "lore": "You are still waiting for the thunder.",
		"regions": [B.HIGHLANDS, B.ASHEN, B.BADLANDS], "off": [40, 110], "room": 9.0, "bare": 1.6, "rough": 3.0, "find": 30.0, "wake": 260.0, "far": 1500.0, "models": ["split_oak", "split_oak_shape"]},
	{"id": "empty_boots", "script": "empty_boots", "name": "The Last Step", "lore": "Twenty-seven pairs, and none of them hurried.",
		"regions": [B.MIREFEN, B.DEEPWOOD, B.VALE, B.HIGHLANDS], "off": [9, 90], "room": 7.0, "rough": 6.0, "find": 9.0, "wake": 90.0, "shore": true, "models": ["boot_tall", "boot_low"]},
	{"id": "star_pool", "script": "star_pool", "name": "The Other Sky", "lore": "Shepherds use the stars in it to find their way. They do not get home.",
		"regions": [B.HIGHLANDS, B.SHIMMER, B.FROSTPEAKS, B.MIREFEN], "off": [20, 55], "room": 9.0, "rough": 0.7, "bare": 9.0, "find": 9.0, "wake": 70.0},
	{"id": "walked_ahead", "script": "walked_ahead", "name": "The One Who Walked Ahead", "lore": "Bare feet. This high up. And always just in front.",
		"regions": [B.FROSTPEAKS], "off": [36, 60], "room": 8.0, "rough": 4.0, "find": 7.0, "wake": 85.0, "models": ["boot_tall", "pack", "bedroll"]},
	{"id": "swing", "script": "swing", "name": "The Swing", "lore": "Higher, they always say. Higher.",
		"regions": [B.EVERFALL], "off": [18, 45], "room": 17.0, "rough": 4.5, "open": true, "find": 12.0, "wake": 90.0, "far": 380.0, "models": ["swing"]},
	{"id": "unfalling", "script": "unfalling", "name": "The Unfalling", "lore": "Every autumn that ever was is still in there, on its way back up.",
		"regions": [B.EVERFALL], "off": [20, 50], "room": 10.0, "rough": 3.0, "find": 10.0, "wake": 130.0, "far": 420.0},
	{"id": "company", "script": "company", "name": "The Company", "lore": "Look up, and you are alone. Look down.",
		"regions": [B.SALTMIRROR], "off": [16, 40], "room": 11.0, "rough": 0.8, "bare": 10.0, "find": 10.0, "wake": 80.0, "far": 300.0, "models": ["boot_low"]},
	{"id": "house_shadow", "script": "house_shadow", "name": "The Shadow of the House", "lore": "It has not moved since noon, and that was a long time ago.",
		"regions": [B.SALTMIRROR], "off": [16, 36], "room": 17.0, "rough": 2.2, "find": 15.0, "wake": 90.0, "far": 450.0},
	{"id": "last_daylight", "script": "last_daylight", "name": "The Last of the Daylight", "lore": "Half past four, in June. It is always half past four.",
		"regions": [B.NIGHTFOLD], "off": [24, 70], "room": 8.0, "rough": 2.0, "bare": 5.0, "find": 9.0, "wake": 90.0, "far": 700.0, "models": ["chair"]},
	{"id": "dark_eyes", "script": "dark_eyes", "name": "The Fire Somebody Left", "lore": "They let it go out. Only for a moment.",
		"regions": [B.NIGHTFOLD], "off": [16, 45], "room": 8.0, "rough": 2.4, "bare": 1.4, "find": 7.0, "wake": 70.0, "models": ["pack", "bedroll"]},
	{"id": "audience", "script": "audience", "name": "The Audience", "lore": "There is one seat left.",
		"regions": [B.SHORE], "off": [9, 120], "room": 8.0, "rough": 6.0, "find": 12.0, "wake": 90.0, "shore": true, "sea": 240, "models": ["chair", "leviathan"]},
	{"id": "same_letter", "script": "same_letter", "name": "The Same Letter", "lore": "It is always addressed to whoever opens it.",
		"regions": [B.SHORE], "off": [9, 120], "room": 8.5, "rough": 6.0, "find": 10.0, "wake": 60.0, "shore": true, "models": ["bottle"]},
	{"id": "barrow", "script": "barrow", "name": "The Long Barrow", "lore": "Somebody keeps the candles lit. Nobody has asked who for.",
		"regions": [B.DEEPWOOD, B.HIGHLANDS, B.VALE, B.ASHEN], "off": [18, 60], "room": 13.0, "rough": 1.25, "bare": 12.0, "find": 14.0, "wake": 80.0, "far": 480.0, "models": ["barrow", "onlooker3"]},
	{"id": "old_moss", "script": "old_moss", "name": "Old Moss", "lore": "The hill was on the other side of the path this morning.",
		"regions": [B.VALE, B.HIGHLANDS, B.MIREFEN], "off": [24, 70], "room": 20.0, "rough": 6.0, "find": 22.0, "wake": 170.0, "far": 520.0, "models": ["tortoise", "tortoise_leg", "tortoise_head"]},
	{"id": "ninepins", "script": "ninepins", "name": "The Giant's Ninepins", "lore": "The hill keeps score.",
		"regions": [B.HIGHLANDS, B.VALE, B.FROSTPEAKS], "off": [18, 60], "room": 13.0, "rough": 1.8, "bare": 9.0, "find": 13.0, "wake": 90.0, "far": 420.0, "models": ["ninepin", "bowl"]},
	{"id": "grass_hunter", "script": "grass_hunter", "name": "The Tall Grass", "lore": "Do not run. On second thoughts, run.",
		"regions": [B.VALE, B.HIGHLANDS, B.DEEPWOOD], "off": [22, 60], "room": 18.0, "rough": 4.0, "find": 17.0, "wake": 80.0, "far": 300.0, "models": ["boot_low", "boot_tall"]},
	{"id": "leap", "script": "leap", "name": "The Drumhead", "lore": "What goes up is not always in a hurry.",
		"regions": [B.BADLANDS, B.ASHEN, B.HIGHLANDS], "off": [16, 50], "room": 14.0, "clear": 22.0, "rough": 3.2, "bare": 5.0, "find": 9.0, "wake": 100.0, "far": 520.0, "models": ["drumhead", "sky_stone"]},
	{"id": "procession", "script": "procession", "name": "The Procession", "lore": "Eleven lights. The dogs will not look at them.",
		"roam": true, "find": 210.0, "wake": 1e9, "models": ["lantern"]},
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
	&"wonder_shell": {"name": "Shell from the Hold", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"stamina": 18}, "value": 150, "weight": 0.2,
		"description": "Wet, and full of sand that is not from here. Hold it to your ear. No, not yet. Wait until you are alone."},
	&"wonder_wing": {"name": "Wing That Kept Its Colour", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"magic": 9}, "value": 95, "weight": 0.1,
		"description": "Dry as paper. It opens, very slightly, when you breathe on it."},
	&"wonder_drop": {"name": "A Drop That Never Landed", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"magic": 14}, "value": 165, "weight": 0.1,
		"description": "It hangs a finger's width above the band. You can turn your hand over. It stays."},
	&"wonder_fulgurite": {"name": "The Last Inch of Lightning", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"magic": 8, "stamina": 10}, "value": 175, "weight": 0.4,
		"description": "Sand turned to glass, warm all the way through. It hums before a storm, and after one."},
	&"wonder_lace": {"name": "A Bootlace, Still Tied", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"stamina": 14}, "value": 85, "weight": 0.1,
		"description": "Tied by somebody who meant to come back and untie it."},
	&"wonder_star": {"name": "Wet Star", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"magic": 12, "health": 6}, "value": 180, "weight": 0.1,
		"description": "It was in your hands when you had finished drinking. On clear nights there is a gap in the sky the same shape."},
	&"wonder_mitten": {"name": "Mitten, Small", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"health": 12, "stamina": 6}, "value": 90, "weight": 0.1,
		"description": "Red wool, darned at the thumb. The other one is missing. It is a very small hand."},
	&"wonder_lantern": {"name": "Lantern Nobody Carried", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"health": 10, "magic": 8}, "value": 170, "weight": 0.9,
		"description": "The handle was warm. It pulls, a little, toward the trail."},
	&"wonder_ribbon": {"name": "Yellow Ribbon", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"stamina": 16}, "value": 130, "weight": 0.1,
		"description": "Tied to the rope at the height of a child's hand. It flutters forward, then back."},
	&"wonder_leaf": {"name": "Leaf on Its Way Up", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"stamina": 10, "magic": 6}, "value": 135, "weight": 0.0,
		"description": "Weighs a little less than nothing. Keep the pocket buttoned."},
	&"wonder_glass": {"name": "Coin of Still Water", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"magic": 13, "health": 5}, "value": 210, "weight": 0.1,
		"description": "You can see yourself in it, and over your shoulder."},
	&"wonder_key": {"name": "Key to No House", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"health": 14, "stamina": 6}, "value": 215, "weight": 0.2,
		"description": "Black, and flat as paper from the side. It was put into your hand by a hand with no one behind it."},
	&"wonder_petal": {"name": "Pressed Buttercup", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"health": 18}, "value": 200, "weight": 0.0,
		"description": "Still warm. Hold it under your chin and somebody, somewhere, laughs."},
	&"wonder_tinder": {"name": "Tinderbox with One Match", "kind": "relic", "slot": "ring", "rarity": "rare",
		"stats": {"magic": 8, "stamina": 10}, "value": 220, "weight": 0.2,
		"description": "There is always one match. You have stopped counting how often you have used it."},
	&"wonder_letter": {"name": "The Same Letter", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"magic": 11}, "value": 140, "weight": 0.0,
		"description": "Your handwriting. You are quite sure that you have never been here."},
	&"wonder_programme": {"name": "Programme for One Night", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"health": 8, "magic": 10}, "value": 225, "weight": 0.1,
		"description": "One performer, one act. The name has been left blank for the audience to fill in, and nobody has dared."},
	&"wonder_collar": {"name": "Collar with a Small Bell", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"stamina": 14, "health": 6}, "value": 220, "weight": 0.2,
		"description": "Big enough for a horse. The tag says BISCUIT, and on the back, in smaller letters: she only wants to play."},
	&"wonder_feather": {"name": "Feather from Too High Up", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"stamina": 16}, "value": 210, "weight": 0.0,
		"description": "Something got there before you, and sat down to wait."},
	&"wonder_barrow_ring": {"name": "Ring of the One Who Stayed", "kind": "relic", "slot": "ring", "rarity": "epic",
		"stats": {"health": 14, "magic": 10}, "value": 340, "weight": 0.1,
		"description": "Cold in daylight. In the dark it is just as warm as a hand."},
	&"wonder_moss": {"name": "Pebble from Old Moss", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"health": 14}, "value": 140, "weight": 0.2,
		"description": "It was put into your palm very carefully, with a very large mouth."},
	&"wonder_skittle": {"name": "Champion's Skittle", "kind": "relic", "slot": "amulet", "rarity": "rare",
		"stats": {"stamina": 10, "health": 8}, "value": 230, "weight": 0.3,
		"description": "Carved with a thumbnail, by a thumb the size of a door. It says WELL PLAYED."},
	&"wonder_place_card": {"name": "Thirteenth Spoon", "kind": "relic", "slot": "amulet", "rarity": "uncommon",
		"stats": {"health": 16}, "value": 90, "weight": 0.1,
		"description": "Silver. The initials worn into the handle are yours."},
}


static func get_def(id: String) -> Dictionary:
	for d: Dictionary in ALL:
		if d.id == id:
			return d
	return {}
