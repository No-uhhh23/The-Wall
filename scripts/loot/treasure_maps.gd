class_name TreasureMaps
extends RefCounted
## Map fragments you can use (Noah, Dec 22): each one marks an X on the map of
## the land beyond, over something you haven't found yet. The rarer the
## fragment, the more important the thing under the X:
##
##   uncommon   a hidden chest (HiddenStashes)
##   rare       a hidden place or a wonder, in the fragment's own region
##   epic       a deep, guarded hiding place, a town, a great place of the north
##   legendary  a dead king's weapon under a castle, or the Wardens' Vault
##
## When a region has nothing left, the X falls elsewhere; when a whole rank is
## found, on the next rank up, then down. With everything found the fragment
## is not used up.
##
## Where things stand is only known once the land beyond has been built, so
## beyond.gd calls remember() then, and the list is kept in the save: fragments
## work in the outpost too, after the first crossing.
##
## SaveGame.extra["treasure_spots"] = [[key, rank, region, x, z], ...]
## SaveGame.extra["treasure_marks"] = [{key, rank, region, x, z}, ...]
## Keys are "stash/<key>", "secret/<id>", "wonder/<id>", "place/<key>",
## "town/<id>", "castle/<name>", "beast/<id>" (HiddenMounts).
##
## Nothing here runs by itself. EssentialsHud calls sweep() with its compass
## scan, twice a second: a few dictionary lookups per X.

const CHEST := 1
const HIDDEN := 2
const GREAT := 3
const CROWN := 4

## Usable maps: id -> [rank, region (-1 = anywhere)].
const MAPS := {
	&"map_scrap": [CHEST, -1],
	&"map_fragment_vale": [HIDDEN, 0],
	&"map_fragment_deepwood": [HIDDEN, 1],
	&"map_fragment_frostpeaks": [HIDDEN, 2],
	&"map_fragment_badlands": [HIDDEN, 3],
	&"map_fragment_mirefen": [HIDDEN, 4],
	&"map_fragment_ashen": [HIDDEN, 5],
	&"map_fragment_shimmer": [HIDDEN, 6],
	&"map_fragment_highlands": [HIDDEN, 7],
	&"map_wardens_survey": [GREAT, -1],
	&"map_kings_chart": [CROWN, -1],
}
## What a mapmaker may have on the shelf. The better ones are only found.
const SOLD := [&"map_scrap", &"map_fragment_vale", &"map_fragment_deepwood", &"map_fragment_frostpeaks",
	&"map_fragment_badlands", &"map_fragment_mirefen", &"map_fragment_ashen", &"map_fragment_shimmer", &"map_fragment_highlands"]
const ON_COMPASS := 3            # the nearest few; the map shows them all


static func is_map(id: StringName) -> bool:
	return MAPS.has(id)


## The line on a fragment's card.
static func promise(id: StringName) -> String:
	if not MAPS.has(id):
		return ""
	match int(MAPS[id][0]):
		CHEST:
			return "Use it to mark an X on your map, over a hidden chest."
		HIDDEN:
			return "Use it to mark an X on your map, over a hidden place or a wonder in %s." % _the(BeyondWorldGen.BIOME_NAMES[MAPS[id][1]])
		GREAT:
			return "Use it to mark an X on your map, over one of the great finds: a guarded hoard, a lost town, a place out of legend, a great beast asleep."
	return "Use it to mark an X on your map, over the rarest finds of all: a dead king's weapon, the Wardens' own Vault, or the bed of a dragon."


## What an X says about itself. Never the name: that is for you to find.
static func label(m: Dictionary) -> String:
	match String(m.key).get_slice("/", 0):
		"stash": return "Hidden chest"
		"wonder": return "Strange sight"
		"town": return "Lost town"
		"place": return "Place of legend"
		"castle": return "A king's weapon"
		"beast": return "Something asleep"
	return "Sealed vault" if int(m.rank) == CROWN else ("Guarded hoard" if int(m.rank) == GREAT else "Hidden place")


# --- What there is to find --------------------------------------------------------

## Notes where everything stands. `wonder_spots` is Wonders.spots, `secret_spots`
## Secrets.beyond_spots(), `stash_spots` HiddenStashes.spots().
static func remember(gen: BeyondWorldGen, wonder_spots: Dictionary, secret_spots: Dictionary, stash_spots: Array) -> void:
	var out: Array = []
	var add := func(key: String, rank: int, at: Vector2) -> void:
		out.append([key, rank, gen.biome_at(at.x, at.y), at.x, at.y])
	for s: Dictionary in stash_spots:
		add.call("stash/" + String(s.key), CHEST, Vector2(s.pos.x, s.pos.z))
	for id: String in secret_spots:
		var def := SecretCatalog.get_place(id)
		add.call("secret/" + id, CROWN if int(def.tier) >= 5 else (GREAT if int(def.tier) == 4 and def.has("guards") else HIDDEN), Vector2(secret_spots[id][0].x, secret_spots[id][0].z))
	for id: String in wonder_spots:
		add.call("wonder/" + id, HIDDEN, wonder_spots[id].xz)
	for k: StringName in BeyondPlaces.PLACES:
		if BeyondPlaces.PLACES[k].kind == "wonder":
			add.call("place/" + String(k), GREAT, BeyondPlaces.PLACES[k].xz)
	for id: String in BeyondTowns.TOWNS:
		var o := BeyondTowns.frame(id).origin
		add.call("town/" + id, GREAT, Vector2(o.x, o.z))
	for c: String in BeyondWorldGen.CASTLES:
		add.call("castle/" + c, CROWN, BeyondWorldGen.CASTLES[c][0])
	for id: StringName in HiddenMounts.LAIRS:
		add.call("beast/" + String(id), CROWN if id == &"aldervane" else GREAT, HiddenMounts.LAIRS[id].at)
	SaveGame.extra["treasure_spots"] = out
	_mend(out)


## After an update moved the land about: every X goes where its find now is, and
## an X whose find is gone gets another of the same rank.
static func _mend(spots: Array) -> void:
	var by_key := {}
	for s: Array in spots:
		by_key[s[0]] = s
	var lost: Array = []
	var kept: Array = []
	for m: Dictionary in marks():
		if by_key.has(m.key):
			kept.append(_mark_of(by_key[m.key]))
		else:
			lost.append(m)
	SaveGame.extra["treasure_marks"] = kept
	for m: Dictionary in lost:
		var s := pick(int(m.rank), int(m.region))
		if not s.is_empty():
			kept.append(_mark_of(s))


static func _mark_of(s: Array) -> Dictionary:
	return {"key": s[0], "rank": s[1], "region": s[2], "x": s[3], "z": s[4]}


static func known_land() -> bool:
	return not _spots().is_empty()


static func _spots() -> Array:
	var s: Variant = SaveGame.extra.get("treasure_spots")
	return s if s is Array else []


static func marks() -> Array:
	if not SaveGame.extra.get("treasure_marks") is Array:
		SaveGame.extra["treasure_marks"] = []
	return SaveGame.extra["treasure_marks"]


static func xz(m: Dictionary) -> Vector2:
	return Vector2(m.x, m.z)


## Found already? For a castle: is its hidden weapon taken.
static func is_found(key: String) -> bool:
	var id := key.substr(key.find("/") + 1)
	match key.get_slice("/", 0):
		"stash": return HiddenStashes.found_map().has(id)
		"secret": return bool(_saved("secrets", id).get("found", false))
		"wonder": return bool(_saved("wonders", id).get("found", false))
		"place": return BeyondPlaceKeeper.is_found(StringName(id))
		"town": return BeyondTowns.is_found(id)
		"beast": return HiddenMounts.is_found(StringName(id))
		"castle": return bool(_saved("castle_secrets", id).get("taken", false))
	return true


static func _saved(section: String, id: String) -> Dictionary:
	var all: Variant = SaveGame.extra.get(section)
	var one: Variant = all.get(id) if all is Dictionary else null
	return one if one is Dictionary else {}


## Something of this rank that is neither found nor on the map yet, as a row of
## the list ([] when nothing at all is left).
static func pick(rank: int, region := -1, rng: RandomNumberGenerator = null) -> Array:
	var marked := {}
	for m: Dictionary in marks():
		marked[m.key] = true
	var left := {CHEST: [], HIDDEN: [], GREAT: [], CROWN: []}
	for s: Array in _spots():
		var key := String(s[0])
		if marked.has(key) or is_found(key):
			continue
		if key.begins_with("secret/") and _saved("secrets", key.substr(7)).get("revealed", false):
			continue      # the Moonwell's chart shows it already
		left[int(s[1])].append(s)
	var order := range(rank, CROWN + 1) + range(rank - 1, 0, -1)
	for r: int in order:
		var all: Array = left[r]
		var near := all.filter(func(s: Array) -> bool: return region >= 0 and BeyondWorldGen.KIN[int(s[2])] == region)
		var from := near if not near.is_empty() else all
		if not from.is_empty():
			return from[rng.randi_range(0, from.size() - 1) if rng else randi() % from.size()]
	return []


# --- Using one -----------------------------------------------------------------------

## Reads the fragment in this bag slot: {mark, text}. Without a mark nothing was
## used up, and the text says why.
static func use(bag_index: int, rng: RandomNumberGenerator = null) -> Dictionary:
	if bag_index < 0 or bag_index >= PlayerData.bag.size():
		return {"mark": {}, "text": ""}
	var id := StringName(str(PlayerData.bag[bag_index].id))
	if not is_map(id):
		return {"mark": {}, "text": ""}
	if not known_land():
		return {"mark": {}, "text": "You can't place it yet. Cross the Wall once, then look again."}
	var s := pick(int(MAPS[id][0]), int(MAPS[id][1]), rng)
	if s.is_empty():
		return {"mark": {}, "text": "You have already found everything it could show you."}
	var m := _mark_of(s)
	marks().append(m)
	var e: Dictionary = PlayerData.bag[bag_index]
	e.count = int(e.count) - 1
	if e.count <= 0:
		PlayerData.bag.remove_at(bag_index)
	PlayerData.notifier.changed.emit("items")
	return {"mark": m, "text": "An X in %s: %s." % [_the(BeyondWorldGen.BIOME_NAMES[int(m.region)]), label(m).to_lower()]}


static func _the(region: String) -> String:
	return "the " + region.trim_prefix("The ")


## Rubs out every X whose find has been made.
static func sweep() -> void:
	var list := marks()
	for i in range(list.size() - 1, -1, -1):
		if is_found(list[i].key):
			var m: Dictionary = list[i]
			list.remove_at(i)
			Combat.events.notice.emit("The map told the truth. X found: %s." % label(m).to_lower())


## The nearest marks, for the compass and minimap.
static func nearest(from: Vector2) -> Array:
	var list := marks().duplicate()
	if list.size() > ON_COMPASS:
		list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return from.distance_squared_to(xz(a)) < from.distance_squared_to(xz(b)))
		list.resize(ON_COMPASS)
	return list


# --- The X itself ----------------------------------------------------------------------

const INK := Color(0.72, 0.07, 0.08)

## Two brush strokes, `s` pixels from the middle to a tip. `drawn` 0..1 while
## it is being put down.
static func draw_x(on: CanvasItem, at: Vector2, s: float, col := INK, halo := Color(0.95, 0.88, 0.7, 0.9), drawn := 1.0) -> void:
	var strokes := [[Vector2(-1.0, -0.9), Vector2(0.95, 1.0)], [Vector2(1.0, -1.0), Vector2(-0.9, 0.95)]]
	for pass_i in 2:
		for i in 2:
			var part := clampf(drawn * 2.0 - i, 0.0, 1.0)
			if part <= 0.0:
				continue
			var a: Vector2 = strokes[i][0] * s
			var b: Vector2 = a.lerp(strokes[i][1] * s, part)
			var side := (b - a).normalized().orthogonal() * s
			var grow := 0.13 if pass_i == 0 else 0.0
			var dir := (b - a).normalized() * s * grow
			# thick in the middle, thin at the ends, a little bowed
			var mid := a.lerp(b, 0.45) + side * 0.07
			on.draw_colored_polygon(PackedVector2Array([at + a - dir - side * (0.09 + grow), at + mid - side * (0.24 + grow),
				at + b + dir - side * (0.07 + grow), at + b + dir + side * (0.07 + grow), at + mid + side * (0.17 + grow), at + a - dir + side * (0.12 + grow)]),
				halo if pass_i == 0 else col)
