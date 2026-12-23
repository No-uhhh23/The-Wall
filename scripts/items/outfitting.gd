extends RefCounted
## What lets you carry more: harnesses (each opens one more weapon slot) and
## backpacks (each adds rows to the pack). Sewn in the market from gold and
## monster parts: harnesses by Gideon (Rope & Climbing Gear), packs by Bram
## (Furs & Hides). The later harnesses also ask for bosses you have beaten.
## They are sewn on for good: never dropped, sold or lost when you die.
##
##   Outfitting.level("arms") / level("pack")   how many you own
##   Outfitting.next("pack")                    the next one, {} when you have all
##   Outfitting.blocker("pack")                 why you can't have it yet, or ""
##   Outfitting.buy("pack")                     "" on success, else the reason
## What you own is PlayerData.outfits; the trade screen's page is
## scripts/ui/menus/outfit_panel.gd.

const WeaponUpgrade := preload("res://scripts/items/weapon_upgrade.gd")

const BASE_ROOM := 42      # what everyone starts with; six rows of seven
const NUMERALS := ["I", "II", "III", "IV"]

## Prices sit between what a day's hunting and a plot of land cost at the hour
## most people get there (tools/economy_sim.py: about 1, 4 and 12 hours for the
## harnesses, 1, 3, 6, 10 and 16 for the packs).
const STEPS := {
	"arms": [
		{"id": &"outfit_arms_1", "name": "Crosser's Harness", "gold": 150, "bosses": 0, "rarity": "uncommon",
			"items": [[&"shimmer_shard", 4]],
			"text": "Two broad straps and a row of glass buckles that never slip. Room for a second weapon where your hand can find it."},
		{"id": &"outfit_arms_2", "name": "Ridgeback Harness", "gold": 900, "bosses": 1, "rarity": "rare",
			"items": [[&"aurochs_hide", 3], [&"sandscale_hide", 3]],
			"text": "Cut from hide that stops arrows. Gideon only sews it for people who will live to wear it out."},
		{"id": &"outfit_arms_3", "name": "Warden's Harness", "gold": 4500, "bosses": 4, "rarity": "epic",
			"items": [[&"wyrm_scale", 4], [&"gryphon_talon", 3]],
			"text": "The old Wardens went over the Wall with four weapons and came back with four stories."},
	],
	"pack": [
		{"id": &"outfit_pack_1", "name": "Boarhide Pack", "gold": 120, "room": 7, "carry": 10, "rarity": "common",
			"items": [[&"boar_hide", 4]],
			"text": "Smells of boar for the first month. After that you stop noticing."},
		{"id": &"outfit_pack_2", "name": "Stalkerhide Pack", "gold": 450, "room": 7, "carry": 10, "rarity": "uncommon",
			"items": [[&"stalker_pelt", 4], [&"gloomsilk", 2]],
			"text": "Dark, silent, and sewn with thread nothing can cut."},
		{"id": &"outfit_pack_3", "name": "Rimehide Pack", "gold": 1300, "room": 7, "carry": 15, "rarity": "rare",
			"items": [[&"rime_pelt", 5], [&"gloomsilk", 4]],
			"text": "Warm against the back, cold on the inside. Meat keeps for weeks."},
		{"id": &"outfit_pack_4", "name": "Emberhide Pack", "gold": 3200, "room": 7, "carry": 15, "rarity": "epic",
			"items": [[&"ember_hide", 5], [&"aurochs_hide", 4]],
			"text": "It has already been through the fire once. It isn't afraid of rain either."},
		{"id": &"outfit_pack_5", "name": "Drakescale Pack", "gold": 7500, "room": 14, "carry": 25, "rarity": "legendary",
			"items": [[&"drake_scale", 2], [&"shimmer_hide", 6]],
			"text": "Bram has made one of these before. The man who carried it is a very old man now."},
	],
}

## Who sews which, for the pointers in the menus.
const KEEPERS := {
	"arms": ["stall_rope", "Gideon", "Rope & Climbing Gear"],
	"pack": ["stall_furs", "Bram", "Furs & Hides"],
}


static func level(kind: String) -> int:
	return clampi(int(PlayerData.outfits.get(kind, 0)), 0, STEPS[kind].size())


static func next(kind: String) -> Dictionary:
	var l := level(kind)
	return STEPS[kind][l] if l < STEPS[kind].size() else {}


static func weapon_slots() -> int:
	return 1 + level("arms")


static func max_weapon_slots() -> int:
	return 1 + STEPS.arms.size()


static func pack_room() -> int:
	return BASE_ROOM + _sum("room")


## Extra weight the packs let you carry (SkillRuntime adds it to the limit).
static func carry_bonus() -> float:
	return float(_sum("carry"))


static func _sum(key: String) -> int:
	var n := 0
	for i in level("pack"):
		n += int(STEPS.pack[i][key])
	return n


## "Gideon at Rope & Climbing Gear"
static func keeper_text(kind: String) -> String:
	return "%s at %s" % [KEEPERS[kind][1], KEEPERS[kind][2]]


## What one gives: "Weapon slot II", "7 more spaces, 10 more weight".
static func gives(kind: String, index: int) -> String:
	if kind == "arms":
		return "Weapon slot " + NUMERALS[index + 1]
	return "%d more spaces  ·  %d more weight" % [STEPS.pack[index].room, STEPS.pack[index].carry]


static func bosses_text(n: int) -> String:
	return "Defeat a boss beyond the Wall" if n == 1 else "Defeat %d different bosses beyond the Wall" % n


## Why you can't have the next one yet, or "".
static func blocker(kind: String) -> String:
	var n := next(kind)
	if n.is_empty():
		return "There is nothing better to be had."
	var beaten := PlayerData.bosses_slain.size()
	if beaten < int(n.get("bosses", 0)):
		return "%s first." % bosses_text(int(n.bosses))
	for e in n["items"]:
		var short: int = int(e[1]) - PlayerData.count_of(e[0])
		if short > 0:
			return "You need %d more %s." % [short, PlayerData.item(e[0]).name]
	if PlayerData.gold < int(n.gold):
		return "You need %d more gold." % (int(n.gold) - PlayerData.gold)
	return ""


static func buy(kind: String) -> String:
	var why := blocker(kind)
	if why != "":
		return why
	var n := next(kind)
	for e in n["items"]:
		PlayerData.remove_item(e[0], int(e[1]))
	PlayerData.spend_gold(int(n.gold))
	PlayerData.outfits[kind] = level(kind) + 1
	if kind == "pack":
		PlayerData.carry_limit += float(n.carry)
	PlayerData.fit_outfits()
	PlayerData.notifier.changed.emit("equipment" if kind == "arms" else "items")
	return ""


## One of the steps as an item, so lists and cards can show it like any other.
static func as_item(kind: String, index: int) -> Dictionary:
	var s: Dictionary = STEPS[kind][index]
	return {"id": s.id, "name": s.name, "kind": "outfit", "slot": "", "rarity": s.rarity, "weapon_type": "",
			"stats": {}, "value": int(s.gold), "weight": 0.0, "description": s.text,
			"icon": "res://art/items/icons/outfits/%s.png" % s.id}


## The harness or pack that wants this item next: "Boarhide Pack", or "".
static func wanted_for(id: StringName) -> String:
	var out: Array = []
	for kind: String in STEPS:
		for e in next(kind).get("items", []):
			if e[0] == id:
				out.append(next(kind).name)
	return ", ".join(out)


## Parts "sell everything" should leave in the pack: only once you have the gold
## for the next one, so a newcomer's first loot can still pay for a bed.
static func reserved() -> Dictionary:
	var out := {}
	for kind: String in STEPS:
		var n := next(kind)
		if n.is_empty() or PlayerData.gold < int(n.gold) or PlayerData.bosses_slain.size() < int(n.get("bosses", 0)):
			continue
		for e in n["items"]:
			out[e[0]] = int(out.get(e[0], 0)) + int(e[1])
	return out
