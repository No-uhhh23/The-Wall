class_name BeyondPlaceKeeper
extends Node3D
## Looks after the hand-placed wonders (BeyondPlaces): builds each one when you
## first come near, and remembers the ones you have found.
##
## Found places: SaveGame.extra["places"][key] = the day you found it.
## Static, for the map tab, quests and tests: known() and is_found().

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const TICK := 0.5
const SCULPTS := {
	&"listening_bowl": ["ear0", "ear1"],
	&"masks_mill": ["mask0", "mask1", "mask2"], &"mirror_door": ["door_frame"], &"leviathan": ["leviathan_skull"],
	&"the_sleeper": ["sleeper"], &"singing_stacks": ["stack0", "stack1", "stack2"],
	&"the_long_walk": ["ash_trudge", "ash_staff", "ash_child", "ash_back", "ash_ahead", "ash_shield", "ash_carry", "ash_kneel"],
}
const FOUND_WITHIN := 24.0      # metres past a place's clear ground

class Events extends RefCounted:
	signal found(key: StringName)

static var events := Events.new()

var beyond: Node3D
var gen: BeyondWorldGen
var _roots := {}                # key -> Node3D, for the ones built or being built
var _t := 0.0
var _busy := false


static func attach(scene: Node3D) -> BeyondPlaceKeeper:
	var k := BeyondPlaceKeeper.new()
	k.name = "Places"
	k.beyond = scene
	k.gen = scene.gen
	scene.add_child(k)
	return k


static func is_found(key: StringName) -> bool:
	return (SaveGame.extra.get("places", {}) as Dictionary).has(String(key))


## Every place found so far: [{key, name, xz}].
static func known() -> Array:
	var out := []
	for k: StringName in BeyondPlaces.PLACES:
		if is_found(k):
			out.append({"key": k, "name": BeyondPlaces.PLACES[k].title, "xz": BeyondPlaces.PLACES[k].xz})
	return out


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or not beyond.get("ready_to_play"):
		return
	_t = TICK
	var p: Vector3 = beyond.player.global_position
	var here := Vector2(p.x, p.z)
	for k: StringName in BeyondPlaces.PLACES:
		var d := here.distance_to(BeyondPlaces.PLACES[k].xz)
		if d < BeyondPlaces.BUILD_RANGE and not _roots.has(k) and not _busy and beyond.terrain.north_ready:
			raise(k)
		if d < float(BeyondPlaces.PLACES[k].radius) + FOUND_WITHIN and not is_found(k):
			_find(k)


## Builds one place (also used by the picture tests).
func raise(key: StringName) -> Node3D:
	if _roots.has(key):
		return _roots[key]
	var info: Dictionary = BeyondPlaces.PLACES[key]
	var root := Node3D.new()
	root.name = String(key).to_pascal_case()
	root.position = Vector3(info.xz.x, gen.height_at(info.xz.x, info.xz.y), info.xz.y)
	root.rotation.y = info.yaw
	root.set_meta("place", key)
	root.set_meta("landmark_name", info.title)
	root.add_to_group("beyond_places")
	add_child(root)
	_roots[key] = root
	var path := BeyondPlaces.FOLDER + String(key) + ".gd"
	if ResourceLoader.exists(path):
		_busy = true
		Pace.build_in_play()
		var held := await _fetch(key)
		if not is_instance_valid(root):
			Pace.built_in_play()
			return null
		var kind: GDScript = load(path)
		if _is_place(kind):
			await BeyondPlace.raise(kind, key, root, gen, beyond)
		else:
			await kind.build(root, gen, beyond)
		Pace.built_in_play()
		if is_instance_valid(root) and root.is_inside_tree():
			await get_tree().process_frame     # the chests in a frame of their own
			LootCache.populate(beyond)
		held.clear()
		_busy = false
	return root


static func _is_place(kind: GDScript) -> bool:
	var up: Script = kind.get_base_script()
	while up != null and up != BeyondPlace:
		up = up.get_base_script()
	return up == BeyondPlace


## The sculpts of a place, read from disk on a thread before it goes up.
func _fetch(key: StringName) -> Array:
	var paths: Array = []
	for what: String in SCULPTS.get(key, []):
		for end: String in [".res", "_shape.res"]:
			paths.append("res://models/beyond/place_" + what + end)
	if key == &"leafmother":
		paths.append_array(["seat", "trunk", "ribs", "skull", "face_l", "face_r", "hand", "heart", "seat_shape"].map(func(n: String) -> String: return "res://models/bosses/mother_%s.res" % n))
	for p: String in paths:
		Reads.ask(p)
	while paths.any(func(p: String) -> bool: return ResourceLoader.load_threaded_get_status(p) == ResourceLoader.THREAD_LOAD_IN_PROGRESS):
		await get_tree().process_frame
	return paths.map(func(p: String) -> Resource: return ResourceLoader.load_threaded_get(p))


func _find(key: StringName) -> void:
	var all: Dictionary = SaveGame.extra.get("places", {})
	all[String(key)] = WorldTime.day()
	SaveGame.extra["places"] = all
	if BeyondPlaces.PLACES[key].kind != "pass":
		PlayerData.add_xp(FOUND_XP)
	Combat.events.notice.emit("You have found %s." % _in_a_sentence(BeyondPlaces.PLACES[key].title))
	events.found.emit(key)


const FOUND_XP := 250


static func _in_a_sentence(title: String) -> String:
	return "the " + title.substr(4) if title.begins_with("The ") else title
