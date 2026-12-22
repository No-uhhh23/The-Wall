class_name BeyondTowns
extends Node3D
## The three towns beyond the Wall: who lives where, where things stand, what
## has been found and how each town's story left it. Everything here that is
## static works before a town is built (docs/BEYOND_TOWNS.md).

## Discovery and change, for quests, map and music to listen to.
class Events extends RefCounted:
	signal found(id: String)
	signal state_changed(id: String, state: String)

static var events := Events.new()
## person key -> Callable(speaker: Adventurer, player: Adventurer) that takes
## over when the player speaks to them.
static var talk_hooks := {}

## id -> what never changes about a town. `site`: its key in BeyondWorldGen.TOWNS.
## `rule`: "still" (no fighting at all), "truce" (steel yes, harming people no),
## "ring" (safe, duels only in the ring). `states`: the first is how it is found.
## people: key -> [name, sex, age, trade]; a trade other than "" keeps a shop.
const TOWNS := {
	"stillreed": {
		"name": "Stillreed", "site": "Stillreed", "line": "the town that makes no sound", "rule": "still",
		"states": ["empty", "hung", "gone"],
		"people": {
			"oona": ["Reedmother Oona Sall", "female", 71, ""], "hesk": ["Brother Hesk", "male", 64, ""], "tilly": ["Tilly Wend", "female", 20, ""], "ferrin": ["Ferrin Moss", "male", 38, ""],
			"marl": ["Marl Eddow", "male", 46, "eel_house"], "nessa": ["Nessa Rush", "female", 33, "rush_sole"], "dob": ["Dob Carrow", "male", 57, "glow_jars"], "wyn": ["Wyn Hallow", "female", 49, "soft_landing"],
		},
	},
	"candlewake": {
		"name": "Candlewake", "site": "Candlewake", "line": "the town that never sleeps", "rule": "truce",
		"states": ["lit", "dark", "bright"],
		"people": {
			"edda": ["Wakewarden Edda Brand", "female", 58, ""], "osk": ["Osk Tallow", "male", 69, "chandlery"], "mirren": ["Mirren Ash", "female", 34, "hives"], "jonah": ["Jonah Snuff", "male", 41, ""],
			"petra": ["Petra Kiln", "female", 47, "kiln_tongs"], "lumen": ["Sister Lumen", "female", 29, ""], "hob": ["Hob Cinder", "male", 52, "second_shift"], "pike": ["Vigil Pike", "male", 23, ""],
		},
	},
	"nevertide": {
		"name": "Nevertide", "site": "Nevertide", "line": "a fleet aground in a desert", "rule": "ring",
		"states": ["dark", "lit", "sea"],
		"people": {
			"ysabeau": ["Captain Ysabeau Thorne", "female", 61, ""], "dacre": ["Dacre Finn", "male", 44, "good_measure"], "barnaby": ["Barnaby Wrack", "male", 78, ""], "coralie": ["Coralie Strand", "female", 27, "night_nets"],
			"zuri": ["Zuri Halyard", "female", 33, "second_wife"], "tobias": ["Tobias Brine", "male", 50, "capsize"], "ilario": ["Ilario Sext", "male", 55, "compass_rose"], "nine": ["Nine", "female", 25, ""],
		},
	},
}


# ---- where

## The middle of a town on the levelled ground, local -Z the way in.
static func frame(id: String) -> Transform3D:
	var t: Array = BeyondWorldGen.TOWNS[TOWNS[id].site]
	return Transform3D(Basis(Vector3.UP, t[2]), Vector3(t[0].x, t[1], t[0].y))


## Where a named place is in the world: you stand at its origin looking along
## its -Z. Works before the town is built.
static func spot(id: String, place: String) -> Transform3D:
	var s: Array = TownSpots.SPOTS.get(id, {}).get(place, [])
	if s.is_empty():
		push_warning("BeyondTowns: %s has no spot '%s'" % [id, place])
		return frame(id)
	return frame(id) * Transform3D(Basis(Vector3.UP, deg_to_rad(s[3])), Vector3(s[0], s[1], s[2]))


## The town whose ground `at` stands on ("" when none), `reach` metres wide.
static func town_at(at: Vector3, reach := 62.0) -> String:
	for id: String in TOWNS:
		var o := frame(id).origin
		if Vector2(at.x - o.x, at.z - o.z).length() < reach:
			return id
	return ""


const BODIES := {"candlewake": "res://scripts/beyond/towns/candlewake_body.gd", "stillreed": "res://scripts/beyond/towns/stillreed_body.gd", "nevertide": "res://scripts/beyond/towns/nevertide_body.gd"}


## A town, not yet built: add it to the tree, place it and `await build()`.
static func make(id: String) -> Node3D:
	return (load(BODIES[id]) as GDScript).new(id)


# ---- the peace

const PEACE := 66.0             # metres from the middle of a town that its rule holds for

## Why these two may not fight a duel here ("" when they may): Combat.challenge asks.
static func no_duel(a: Node3D, b: Node3D) -> String:
	if b.is_in_group("town_people"):
		return "%s lives here, and will not fight you." % Combat.display_name_of(b)
	var id := town_at(a.global_position, PEACE) if _out_there(a) else ""
	if id == "":
		return ""
	match TOWNS[id].rule:
		"still":
			return "Not in Stillreed. Steel is loud."
		"truce":
			return "Nobody harms anybody in Candlewake. The dark does enough."
	return "" if spot(id, "sand_ring").origin.distance_to(a.global_position) < 11.0 else "Duels are fought in the Sand Ring."


## Townspeople can't be harmed, and where a truce holds nor can anybody but a monster.
static func keeps_peace(attacker: Node, target: Node) -> bool:
	if target.is_in_group("town_people") or attacker.is_in_group("town_people"):
		return true
	if not target is Node3D or Combat.faction_of(attacker) == &"monster" or Combat.faction_of(target) == &"monster" or not _out_there(target):
		return false
	var id := town_at((target as Node3D).global_position, PEACE)
	return id != "" and TOWNS[id].rule == "truce"


## The outpost has its own ground at the same coordinates.
static func _out_there(n: Node) -> bool:
	return n.get_tree().get_first_node_in_group("beyond_towns") != null


# ---- who

## The living person, or null while their town is not built.
static func person(id: String, key: String) -> Adventurer:
	var tree := Engine.get_main_loop() as SceneTree
	for n in tree.get_nodes_in_group("town_people"):
		if n.get_meta("town_id", "") == id and n.get_meta("person", "") == key:
			return n as Adventurer
	return null


static func person_name(id: String, key: String) -> String:
	return TOWNS[id].people[key][0]


# ---- what the player has found, and what became of it

static func is_found(id: String) -> bool:
	return id in SaveGame.extra.get("towns_found", [])


## True the first time only.
static func mark_found(id: String) -> bool:
	if is_found(id):
		return false
	var list: Array = SaveGame.extra.get("towns_found", []).duplicate()
	list.append(id)
	SaveGame.extra["towns_found"] = list
	events.found.emit(id)
	return true


static func state(id: String) -> String:
	return SaveGame.extra.get("town_states", {}).get(id, TOWNS[id].states[0])


## How a town's story left it (see `states`). Saved, and shown at once if the
## town is standing.
static func set_state(id: String, to: String) -> void:
	if to not in TOWNS[id].states:
		push_error("BeyondTowns: %s has no state '%s'" % [id, to])
		return
	var all: Dictionary = SaveGame.extra.get("town_states", {}).duplicate()
	all[id] = to
	SaveGame.extra["town_states"] = all
	events.state_changed.emit(id, to)


## Candlewake's bricked-up house, once a finished questline has given it to the player.
static func is_house_given(id: String) -> bool:
	return id in SaveGame.extra.get("town_houses", [])


static func give_house(id: String) -> void:
	if is_house_given(id):
		return
	var all: Array = SaveGame.extra.get("town_houses", []).duplicate()
	all.append(id)
	SaveGame.extra["town_houses"] = all
	events.state_changed.emit(id, state(id))
