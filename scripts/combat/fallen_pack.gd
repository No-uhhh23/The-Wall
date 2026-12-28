class_name FallenPack
extends RefCounted
## Your belongings where you fell beyond the Wall. When the local player dies
## beyond the Wall their pack (LootBag, style "fallen") is remembered here, in
## SaveGame.extra["fallen_packs"], so it is still lying there after you wake at
## the outpost, after a crossing and after a restart. It is marked on the map
## (Beyond chart) and the compass, and glows so you can find it. Walk up and
## press E to take everything back. Whoever else takes it earns a grudge.
##
## Entries: {"id", "x", "y", "z", "items": Array, "gold": int, "unix": int}.
## Up to MAX_KEPT are kept; dying more often than that lets the oldest crumble.

const KEY := "fallen_packs"
const MAX_KEPT := 3
const SOUL := Color(0.55, 0.88, 1.0)


static func entries() -> Array:
	var a = SaveGame.extra.get(KEY)
	return a if a is Array else []


static func has_any() -> bool:
	return not entries().is_empty()


## Remembers a freshly dropped pack (only the local player's, only beyond).
static func remember(bag: LootBag) -> void:
	if bag.items.is_empty() and bag.gold <= 0:
		return
	var list := entries().duplicate()
	var id := "fp%d_%d" % [Time.get_unix_time_from_system(), randi() % 100000]
	var items: Array = []
	for it in bag.items:
		var e: Dictionary = (it as Dictionary).duplicate()
		e["id"] = String(e.get("id", ""))
		items.append(e)
	var p := bag.global_position
	list.append({"id": id, "x": p.x, "y": p.y, "z": p.z, "items": items, "gold": bag.gold,
			"unix": int(Time.get_unix_time_from_system())})
	while list.size() > MAX_KEPT:
		list.pop_front()
	SaveGame.extra[KEY] = list
	bag.fallen_id = id
	# On disk now, so quitting right after dying can't lose (or copy) your things.
	PlayerData.save(true)


## Its body slid on a little before it lay still: remember where it is now.
static func moved(bag: LootBag) -> void:
	for e in entries():
		if str(e.get("id", "")) == bag.fallen_id:
			e["x"] = bag.global_position.x
			e["y"] = bag.global_position.y
			e["z"] = bag.global_position.z
			PlayerData.save(true)
			return


## The pack was taken (by you or anyone) or carried off by a companion.
static func forget(id: String, to_disk := true) -> void:
	if id == "":
		return
	var list := entries().filter(func(e): return str(e.get("id", "")) != id)
	if list.size() == entries().size():
		return
	SaveGame.extra[KEY] = list
	if to_disk:
		PlayerData.save(true)


## Lays every remembered pack back where it fell. Called when the land beyond
## finishes loading (PlayerCombatInput._after_arrival).
static func restore(scene: Node) -> void:
	if scene == null:
		return
	var present := {}
	for b in scene.get_tree().get_nodes_in_group("loot_bags"):
		if b is LootBag and (b as LootBag).fallen_id != "":
			present[(b as LootBag).fallen_id] = true
	for e in entries():
		var id := str(e.get("id", ""))
		if present.has(id):
			continue
		var bag := LootBag.new()
		bag.items = (e.get("items", []) as Array).duplicate(true)
		bag.gold = int(e.get("gold", 0))
		bag.owner_name = PlayerData.player_name
		bag.dropped_by_local_player = true
		bag.fallen_id = id
		bag.appear_delay = 0.0
		bag.appear_time = 0.01
		scene.add_child(bag)
		bag.style = "fallen"
		bag.lay(Vector3(float(e.x), float(e.y), float(e.z)))      # up from the bottom, if it was left there once
		if bag.global_position.distance_to(Vector3(float(e.x), float(e.y), float(e.z))) > 1.0:
			moved(bag)
		bag.lean(GroundRest.normal_at(bag, bag.global_position))


## Map pins for the Beyond chart: [{xz, label}].
static func map_points() -> Array:
	var out: Array = []
	for e in entries():
		var n: int = (e.get("items", []) as Array).size()
		var g := int(e.get("gold", 0))
		var bits: Array = []
		if n > 0:
			bits.append("%d item%s" % [n, "" if n == 1 else "s"])
		if g > 0:
			bits.append("%d gold" % g)
		out.append({"xz": Vector2(float(e.x), float(e.z)), "label": "Your fallen pack", "sub": ", ".join(bits)})
	return out
