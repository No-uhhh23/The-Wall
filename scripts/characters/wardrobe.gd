extends RefCounted
## What people wear. Dresses Adventurers in whole or mixed armor sets so no two
## groups look alike: pilgrims in veils, masked grave-watchers, crow-beaked
## corpse finders, patched mercenaries, and now and then somebody in real plate.
##
##   const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
##   Wardrobe.stranger(npc, rng)          # outpost crowd (sets name + group)
##   Wardrobe.regular(npc, "pell")        # a named person, always the same look
##   Wardrobe.fighter(npc, tier, rng)     # rivals and rogues out in the land
##
## Clothes go on one piece per frame (see _put_on), so a crowd never hitches.

const NameTags := preload("res://scripts/characters/name_tags.gd")
const SLOTS := ["chest", "head", "legs", "hands", "feet"]
## Worn gear protects NPCs too, but never this much.
const NPC_ARMOR_CAP := 0.22

## The crowd. `names` empty keeps the person's own name. `still`: share of time
## spent standing and looking at something old instead of walking.
const CROWD := [
	{"id": "pilgrim", "weight": 5, "sets": ["pilgrim"], "bare": 0.1, "still": 0.6,
		"names": ["A Pilgrim", "A Grey Pilgrim", "A Pilgrim, Barefoot", "The Last Pilgrim", "A Pilgrim, Singing", "The Pilgrim's Sister", "A Lost Pilgrim"]},
	{"id": "gravewatch", "weight": 3, "sets": ["gravewatch"], "bare": 0.0, "still": 0.5,
		"names": ["The Gravewatch", "A Grave-Warden", "The Night Digger", "Keeper of the Ninth Row"]},
	{"id": "listener", "weight": 3, "sets": ["listener"], "bare": 0.0, "still": 0.8,
		"names": ["One Who Listens", "A Listener", "The Hushed", "One Who Heard It"]},
	{"id": "crowfoot", "weight": 3, "sets": ["crowfoot"], "bare": 0.1, "still": 0.3,
		"names": ["A Corpse-Finder", "Beak", "Old Talon", "Carrion Jack", "Pluck"]},
	{"id": "toll", "weight": 1, "sets": ["tollkeeper"], "bare": 0.0, "still": 0.7,
		"names": ["The Tollkeeper"]},
	{"id": "mercenary", "weight": 6, "sets": ["outrider", "bogiron", "traveler", "crowfoot"], "bare": 0.3, "still": 0.1, "mix": true, "names": []},
	{"id": "climber", "weight": 5, "sets": ["traveler", "outrider", "pilgrim"], "bare": 0.35, "still": 0.1, "mix": true, "names": []},
	{"id": "veteran", "weight": 2, "sets": ["wallwarden", "stormcrag", "tidescale", "thornbark", "wyrmscale"], "bare": 0.15, "still": 0.2, "names": []},
]

## Signature looks of people you know. Faces stay bare on purpose for most:
## you should recognise them across the square.
const REGULARS := {
	"dragon": ["bogiron", "wyrmscale"], "shadow": ["crowfoot", "gravewatch"], "life": ["pilgrim", "thornbark"],
	"metal": ["outrider", "wallwarden"], "water": ["listener", "traveler"],
}


static func stranger(a: Node, rng: RandomNumberGenerator) -> Dictionary:
	var total := 0
	for c in CROWD:
		total += int(c.weight)
	var r := rng.randi_range(1, total)
	var kind: Dictionary = CROWD[0]
	for c in CROWD:
		r -= int(c.weight)
		if r <= 0:
			kind = c
			break
	if not (kind.names as Array).is_empty():
		var called := NameTags.unused(kind.names, rng)
		if called != "":   # else they go by their own name
			a.set("display_name", called)
		a.add_to_group("strangers")
	a.set_meta("wardrobe", kind.id)
	_put_on(a, outfit(kind, rng))
	return kind


static func regular(a: Node, key: String, wear := "") -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var pool: Array = REGULARS.get(str(a.get("class_id")), ["traveler"])
	var kind := {"sets": [pool[rng.randi() % pool.size()]], "bare": 0.12}
	if wear != "":
		kind = {"sets": [wear], "bare": 0.0}      # chosen for them: all of it
	var ids := outfit(kind, rng)
	var out := PackedStringArray()
	for id in ids:
		if not id.ends_with("_head"):
			out.append(id)
	_put_on(a, out)


## Exactly these pieces ("traveler_chest", ...), for somebody dressed by hand.
static func dress(a: Node, ids: Array) -> void:
	_put_on(a, PackedStringArray(ids))


static func fighter(a: Node, tier: int, rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool := []
	for s in ItemCatalog.ARMOR_SETS:
		if int(s.tier) <= tier:
			pool.append(s.id)
	_put_on(a, outfit({"sets": pool, "bare": 0.25, "mix": rng.randf() < 0.5}, rng))


static func outfit(kind: Dictionary, rng: RandomNumberGenerator) -> PackedStringArray:
	var sets: Array = kind.sets
	var main: String = sets[rng.randi() % sets.size()]
	var out := PackedStringArray()
	for slot in SLOTS:
		if slot != "chest" and rng.randf() < float(kind.get("bare", 0.0)):
			continue
		var from := main
		if kind.get("mix", false) and rng.randf() < 0.4:
			from = sets[rng.randi() % sets.size()]
		out.append("%s_%s" % [from, slot])
	return out


## A crowd in full kit is thousands of draws. The body underneath already throws
## the shadow, and nobody can tell a glove from a sleeve at 60 m.
static func _cheapen(a: Node) -> void:
	for n in a.find_children("Armor_*", "Node3D", true, false):
		var small: bool = str(n.get_meta("armor_slot", "")) in ["hands", "feet"]
		for g: GeometryInstance3D in n.find_children("*", "GeometryInstance3D", true, false):
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			g.visibility_range_end = 35.0 if small else 80.0


## Noah: in the outpost and town nobody hides their face behind a mask, visor
## or veil unless the story needs it (set meta "story_mask" on that person
## before dressing them). Out beyond the Wall they wear the full kit.
static func _in_town(a: Node) -> bool:
	var n := a   # the scene this person stands in (current_scene may still be the loading screen)
	while n.get_parent() and n.get_parent() != a.get_tree().root:
		n = n.get_parent()
	return n.scene_file_path == "res://scenes/main.tscn"


static func _put_on(a: Node, ids: PackedStringArray) -> void:
	if not a.is_inside_tree():
		await a.tree_entered
	var tree := a.get_tree()
	var town := _in_town(a)
	for id in ids:
		if town and ArmorBuilder.covers_face(id) and not a.has_meta("story_mask"):
			continue   # faces stay bare in town (see _in_town)
		await tree.process_frame
		if not is_instance_valid(a) or not a.is_inside_tree():
			return
		Equipment.of(a).equip(id)
	_cheapen(a)
	var h := Combat.health_of(a)
	if h:
		h.armor = minf(h.armor, NPC_ARMOR_CAP)
