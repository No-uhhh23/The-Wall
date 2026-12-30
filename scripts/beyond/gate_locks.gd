class_name GateLocks
extends RefCounted
## Which of the 16 shaft gates work, and which the player has found.
##
## A new arrival can only use one gate (FIRST_GATE). Every other gate is
## sealed on both sides. Out in the land beyond, each sealed gate is kept by
## a band of wardens (gate_wardens.gd). Kill them and the seal on the far
## side breaks; walk through that gate to come home by its shaft, and from
## then on it is open from the outpost too.
##
## States per spawn (BeyondTravel.SPAWNS key), kept in SaveGame.extra["gates"]:
##   (none)    never seen
##   "found"   seen beyond the Wall, still sealed and kept
##   "broken"  wardens beaten, seal gone, not walked through yet
##   "open"    walked through: usable from the outpost and for fast travel
##
## Only open gates show on the map, the minimap and the compass (Noah, Dec 30).
##
## Fast travel (map tab): from anywhere in the outpost to the far side of any
## open gate; beyond the Wall only while standing at an open gate, to another
## open gate. Never from beyond to the outpost: walk through a gate.

## The one gate that works on arrival. The story's first trip (MainQuest
## CAMP_SPAWN) goes through it, so the questline never meets a sealed gate.
const FIRST_GATE := &"glasswind_steppe"
## How close (m) to a gate's far-side arch counts as "at the gate".
const AT_GATE_RADIUS := 35.0
## How close (m) you must come to a sealed gate beyond to find it.
const FIND_RADIUS := 140.0

## Set when a walk through a gate opened it; the outpost says so and clears it.
static var just_opened: StringName = &""


static func _all() -> Dictionary:
	if not SaveGame.extra.has("gates") or not (SaveGame.extra["gates"] is Dictionary):
		SaveGame.extra["gates"] = {}
	return SaveGame.extra["gates"]


static func state(spawn: StringName) -> String:
	if spawn == FIRST_GATE:
		return "open"
	return String(_all().get(String(spawn), ""))


static func is_open(spawn: StringName) -> bool:
	return state(spawn) == "open"


## Seen by the player (found, broken or open). Maps ask is_open.
static func is_known(spawn: StringName) -> bool:
	return state(spawn) != ""


static func is_sealed(spawn: StringName) -> bool:
	return state(spawn) in ["", "found"]


## Raise a gate's state (never lowers it). Returns true if it changed.
static func mark(spawn: StringName, new_state: String) -> bool:
	const ORDER := ["", "found", "broken", "open"]
	var old := state(spawn)
	if ORDER.find(new_state) <= ORDER.find(old):
		return false
	_all()[String(spawn)] = new_state
	SaveGame.save()
	return true


## Open gates, sorted by title.
static func open_list() -> Array:
	var out: Array = []
	for s: StringName in BeyondTravel.SPAWNS:
		if is_open(s):
			out.append(s)
	out.sort_custom(func(a, b): return String(BeyondTravel.SPAWNS[a].title) < String(BeyondTravel.SPAWNS[b].title))
	return out


## Beyond the Wall: the marker of the open gate nearest to `at`, the way home
## that the compass, the minimap and the map all name. Null in the outpost.
static func nearest_open(tree: SceneTree, at: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for m: Node3D in tree.get_nodes_in_group("beyond_spawns"):
		var d := Vector2(m.global_position.x - at.x, m.global_position.z - at.z).length()
		if d < best_d and is_open(StringName(m.name)):
			best_d = d
			best = m
	return best


static func title(spawn: StringName) -> String:
	return String(BeyondTravel.SPAWNS.get(spawn, {}).get("title", spawn))
