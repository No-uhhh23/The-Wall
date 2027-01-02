class_name MapSeen
extends RefCounted
## Which castles, ruins and other places beyond the Wall you have been to, so that the map draws them (and no other).
## Towns, places and wonders keep that themselves; castles and the old landmarks are noted here, in
## SaveGame.extra["map_seen"], as you come near.

const NEAR := {"castle": 190.0}
const ELSE := 90.0

static var all := false      # only tests/ink_map_shots.gd


static func has(nm: String) -> bool:
	if all:
		return true
	for id: String in BeyondTowns.TOWNS:
		if BeyondTowns.TOWNS[id].name == nm:
			return BeyondTowns.is_found(id)
	for k: StringName in BeyondPlaces.PLACES:
		if BeyondPlaces.PLACES[k].title == nm:
			return BeyondPlaceKeeper.is_found(k)
	return nm in SaveGame.extra.get("map_seen", []) or bool((SaveGame.extra.get("castle_secrets", {}) as Dictionary).get(nm, {}).get("taken", false))


## Called with the compass's own scan, twice a second.
static func look_round(tree: SceneTree, here: Vector3) -> void:
	for l: Node in tree.get_nodes_in_group("beyond_landmarks"):
		var kind := String(l.get_meta("landmark_kind", ""))
		if kind == "town" or not l is Node3D:
			continue
		var at := (l as Node3D).global_position
		if Vector2(at.x - here.x, at.z - here.z).length() > NEAR.get(kind, ELSE):
			continue
		var nm := String(l.get_meta("landmark_name", ""))
		if nm in BeyondLandmarks.SITES and not has(nm):
			SaveGame.extra["map_seen"] = SaveGame.extra.get("map_seen", []) + [nm]


## The castles and landmarks found so far, for the map: [{name, xz, castle}].
static func known(book: Dictionary) -> Array:
	var out: Array = []
	for nm: String in BeyondLandmarks.SITES:
		if book.has(nm) and has(nm):
			out.append({"name": nm, "xz": Vector2(book[nm].x, book[nm].z), "castle": BeyondLandmarks.SITES[nm][0] == "castle"})
	return out
