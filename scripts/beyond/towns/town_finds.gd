class_name TownFinds
## What there is to find in the three towns: by a wall in every house, up on the
## lookout and in corners away from the ways (PlaceFinds' rules: something else
## every day, back the day after it was taken). tools/towns/walks.gd picks the
## places from the town's model; here is what suits them.

const FILE := "res://scripts/beyond/towns/town_finds.json"
## In plain sight, then tucked away.
const SUITS := {
	"candlewake": [["candlebox", "candlebox", "book", "jar", "purse", "sack", "bowl"], ["candlebox", "stone", "strongbox", "purse", "skull", "boots"]],
	"stillreed": [["creel", "creel", "bottles", "bedroll", "jar", "sack", "scrolls"], ["creel", "purse", "jar", "boots", "stone"]],
	"nevertide": [["conch", "conch", "pack", "scrolls", "bottles", "boots", "ore"], ["conch", "strongbox", "purse", "skull", "bottles"]],
}


static func spots(id: String) -> Array:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	return all.get(id, []).map(func(f: Array) -> Array: return [Vector3(f[0], f[1], f[2]), f[3], f[4], SUITS[id][1 if f[4] == "hidden" else 0]])
