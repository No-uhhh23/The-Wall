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
	{"id": "townsfolk", "weight": 16, "sets": [], "still": 0.35, "names": []},      # see plain()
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

## People who live here and fight nobody: work clothes, wool dyed from the
## same few pots everyone in town uses (CharacterLook.set_garb).
const PLAIN := {"male": ["folk_smith", "folk_vest", "folk_smock", "folk_coat", "folk_jacket", "folk_vest"],
	"female": ["folk_gown", "folk_shawl", "folk_kirtle", "folk_smith", "folk_vest", "folk_coat"]}
const DYES := [Color("7a4a36"), Color("5f6d49"), Color("4c6178"), Color("8c6f3f"), Color("6d5b70"),
	Color("81776a"), Color("4f6c67"), Color("8e5046")]
## Everybody with a name: what they wear, the colour of its wool, and (own)
## whose few things go on top of it: folk.py, who_*. Shops go by their id.
const PERSONS := {
	# on the wall and in the square
	"odric": ["folk_greatcoat", Color("45503a"), "odric"], "hask": ["folk_greatcoat", Color("333f4c"), "hask"],
	"dorran": ["folk_greatcoat", Color("48565c"), "dorran"], "aurel": ["folk_greatcoat", Color("37332f"), "aurel"],
	"corin": ["folk_greatcoat", Color("6a6d68"), "corin"], "seraphine": ["folk_greatcoat", Color("5a2c33"), "seraphine"],
	"ardan": ["folk_brigandine", Color("5c2c26"), "ardan"], "grenn": ["folk_brigandine", Color("63442f"), "grenn"],
	"isolde": ["folk_brigandine", Color("3a3836"), "isolde"],
	"kes": ["folk_jacket", Color("4c5544"), "kes"], "tam": ["folk_jacket", Color("80683a"), "tam"], "edda": ["folk_jacket", Color("45483a"), "edda"],
	"mordecai": ["folk_coat", Color("49323f"), "mordecai"], "pell": ["folk_vest", Color("3f6a62"), "pell"], "madge": ["folk_vest", Color("66503a"), "madge"],
	"wren": ["folk_robe", Color("4c6070"), "wren"], "quillon": ["folk_robe", Color("2f2e32"), "quillon"], "marta": ["folk_robe", Color("5b4738"), "marta"],
	"ilse": ["folk_robe", Color("3c5a5a"), "ilse"], "vesper": ["folk_robe", Color("2d3048"), "vesper"],
	"ottoline": ["folk_gown", Color("505a62"), "ottoline"], "ilsabet": ["folk_kirtle", Color("56683f"), "ilsabet"], "maren": ["folk_shawl", Color("66757a"), "maren"],
	"jory": ["folk_smock", Color("5c5f48"), "jory"],
	# Lily's customers, by name
	"Edda Marsh": ["folk_jacket", Color("45483a"), "edda"], "Corin Vask": ["folk_greatcoat", Color("6a6d68"), "corin"],
	"Little Hob": ["folk_vest", Color("86703c"), "little_hob"], "Sister Anwen": ["folk_kirtle", Color("6e6c68"), "anwen"],
	"Rusk": ["folk_smock", Color("4c463e"), "rusk"], "Marta Quill": ["folk_robe", Color("5b4738"), "marta"],
	"Old Garrick": ["folk_coat", Color("7a7263"), "garrick"], "Isolde Fenn": ["folk_brigandine", Color("3a3836"), "isolde"],
	"Wim Harrow": ["folk_smock", Color("867246"), "wim"], "Brigid Stone": ["folk_smith", Color("6f6a60"), "brigid"],
	# the four Lily may grow close to
	"juno": ["folk_jacket", Color("3a5644"), "juno"], "bastian": ["folk_coat", Color("4e5a64"), "bastian"],
	"cass": ["folk_jacket", Color("302d36"), "cass"], "thess": ["folk_robe", Color("5a3047"), "thessaly"],
	# keepers, by shop
	"emberforge": ["folk_smith", Color("7a4a36")], "armory": ["folk_smith", Color("81776a")], "fletcher": ["folk_vest", Color("5f6d49")],
	"scribe": ["folk_vest", Color("56613f"), "oswin"], "cartographer": ["folk_robe", Color("3c5a5a"), "ilse"], "tavern": ["folk_vest", Color("6b4436"), "dunstan"],
	"relic_vault": ["folk_greatcoat", Color("37332f"), "aurel"],
	"bakery": ["folk_smith", Color("8a8272")], "stall_plate": ["folk_brigandine", Color("55606a"), "hollis"], "stall_blades": ["folk_smith", Color("453a40"), "saffi"],
	"stall_furs": ["folk_smock", Color("7a4a36")], "stall_rations": ["folk_smith", Color("8c6f3f")], "stall_brews": ["folk_gown", Color("8a7040"), "linnet"],
	"stall_charms": ["folk_shawl", Color("6d5b70")], "stall_loot": ["folk_shawl", Color("7a4a36")], "stall_gems": ["folk_kirtle", Color("4a6468"), "opaline"],
	"stall_maps": ["folk_coat", Color("5c4a5c"), "corwin"], "stall_rope": ["folk_smock", Color("8c6f3f")], "stall_bolts": ["folk_jacket", Color("4c6178")],
	"stall_shields": ["folk_brigandine", Color("6d5b46")], "stall_cloth": ["folk_kirtle", Color("7c4656")]}
## Who still dresses for the road or for their office.
const KEEP_CLASS := ["runesmith", "stall_relics", "apothecary"]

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
	if kind.id == "townsfolk":
		a.set_meta("wardrobe", kind.id)
		plain(a, rng)
		return kind
	if not (kind.names as Array).is_empty():
		var called := NameTags.unused(kind.names, rng)
		if called != "":   # else they go by their own name
			a.set("display_name", called)
		a.add_to_group("strangers")
	a.set_meta("wardrobe", kind.id)
	_put_on(a, outfit(kind, rng))
	return kind


## Work clothes. outfit "" = drawn; dye -1 = drawn.
static func plain(a: Node, rng: RandomNumberGenerator, outfit := "", dye := -1) -> void:
	var draw := rng.randi()
	var pot := rng.randi() % DYES.size()
	if not a.is_node_ready():
		await a.ready      # man or woman may only be settled there
	var pool: Array = PLAIN.get(str(a.get("sex")), PLAIN.male)
	var pick: String = pool[draw % pool.size()]
	var look: CharacterLook = a.get("look")
	if look == null:
		return
	look.set_cloak_visible(false)
	if outfit in ["folk_gown", "folk_shawl", "folk_kirtle"] and look.sex == "male":
		outfit = "folk_coat"      # there is no man's cut of the gown: he stood there without a shirt
	look.set_garb(outfit if outfit != "" else pick, DYES[dye if dye >= 0 else pot])


## A shop's keeper: their trade's clothes, the same ones every day.
static func keeper(a: Node, shop: String) -> void:
	if shop in KEEP_CLASS:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(shop)
	if PERSONS.has(shop):
		person(a, shop)
	else:
		plain(a, rng)


## Somebody with a name, in their own clothes. Whoever fights for a living is no
## easier to hurt in wool than they were in iron.
static func person(a: Node, key: String) -> void:
	if not a.is_node_ready():
		await a.ready
	var look: CharacterLook = a.get("look")
	if look == null:
		return
	var p: Array = PERSONS[key]
	look.set_cloak_visible(false)
	look.set_garb(p[0], p[1], p[2] if p.size() > 2 else "")
	var h := Combat.health_of(a)
	if h and p[0] in ["folk_brigandine", "folk_greatcoat", "folk_jacket", "folk_robe"]:
		h.armor = maxf(h.armor, NPC_ARMOR_CAP)


static func regular(a: Node, key: String, wear := "") -> void:
	if PERSONS.has(key):
		person(a, key)
		return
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
	_put_on(a, fighter_kit(tier, rng))


## What fighter() would put on, to read it beforehand (then dress() them in it).
static func fighter_kit(tier: int, rng: RandomNumberGenerator = null) -> PackedStringArray:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool := []
	for s in ItemCatalog.ARMOR_SETS:
		if int(s.tier) <= tier and not s.get("hidden", false):
			pool.append(s.id)
	return outfit({"sets": pool, "bare": 0.25, "mix": rng.randf() < 0.5}, rng)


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
