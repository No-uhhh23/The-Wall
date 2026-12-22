extends RefCounted
## The questlines of the three towns beyond the Wall, gathered: which quests a
## town has, who says what in which voice, and the small words after an ending.
## The stories themselves are stillreed_tale.gd, candlewake_tale.gd and
## nevertide_tale.gd; town_beyond.gd puts them on their feet.

const TALES := {
	"stillreed": preload("res://scripts/quests/towns/stillreed_tale.gd"),
	"candlewake": preload("res://scripts/quests/towns/candlewake_tale.gd"),
	"nevertide": preload("res://scripts/quests/towns/nevertide_tale.gd"),
}
## Voices whose key is not the person's own (Lily's customers had the name first).
const VOICE_OF := {"edda": "ebrand", "hob": "hcinder"}

static var _town := {}     # person key -> town id
static var _who := {}      # name in any form we use, lower case -> person key


static func _index() -> void:
	for t: String in BeyondTowns.TOWNS:
		for key: String in BeyondTowns.TOWNS[t].people:
			_town[key] = t
			_who[key] = key
			_who[String(BeyondTowns.TOWNS[t].people[key][0]).to_lower()] = key


static func has_person(key: String) -> bool:
	return town_of(key) != ""


static func town_of(key: String) -> String:
	if _town.is_empty():
		_index()
	return _town.get(key, "")


## "Wakewarden Edda Brand"
static func full(key: String) -> String:
	return BeyondTowns.person_name(town_of(key), key)


## "Edda": what you call them once you've met.
static func short(key: String) -> String:
	return key.capitalize()


## The recorded voice of someone who lives out there ("" = not one of ours).
static func voice_of(who: String) -> String:
	if _who.is_empty():
		_index()
	var key: String = _who.get(who.to_lower(), "")
	return VOICE_OF.get(key, key)


## Lines as the dialogue box wants them, under full names.
static func said(lines: Array) -> Array:
	return lines.map(func(l: Array) -> Array: return [speaker(l[0]), l[1]])


static func speaker(who: String) -> String:
	return full(who.to_lower()) if has_person(who.to_lower()) else who


# ---------------------------------------------------------------- the quests

static func quest(id: StringName) -> Dictionary:
	for t in TALES:
		if TALES[t].QUESTS.has(id):
			return TALES[t].QUESTS[id]
	return {}


static func all_quests() -> Array:
	var out: Array = []
	for t in TALES:
		out.append_array(TALES[t].QUESTS.keys())
	return out


static func items() -> Dictionary:
	var out := {}
	for t in TALES:
		out.merge(TALES[t].ITEMS)
	return out


## How a town's story ended ("" while it hasn't): hung, gone, empty; lit, dark,
## bright; sea, dark, lit.
static func ending(town: String) -> String:
	var last: StringName = TALES[town].QUESTS.keys()[-1]
	var book: Node = Engine.get_main_loop().root.get_node("SideQuests")   # by path: PeopleVoice loads this file before autoloads have names
	var s: Dictionary = book.state(last)
	return s.picks.get("choose", "") if s.get("state", "") == "done" else ""


## What a person says about how it all went ("" = nothing to add).
static func after(key: String) -> String:
	var town := town_of(key)
	var end := ending(town)
	for a: Array in TALES[town].AFTER:
		if a[0] == key and a[1] == end:
			return a[2]
	return ""


# ------------------------------------------------------------ for the recorder

## Everything anybody says out loud, [voice, words]: the tales and the towns' small talk.
static func spoken() -> Array:
	var out: Array = []
	for t: String in TALES:
		_gather(TALES[t].QUESTS, "", out)
		for a: Array in TALES[t].AFTER:
			out.append([voice_of(a[0]), a[2]])
		for key: String in TownLines.LINES[t]:
			for kind: String in TownLines.LINES[t][key]:
				for words: String in TownLines.LINES[t][key][kind]:
					out.append([voice_of(key), words])
			for words: String in TownLines.PASSING[t]:
				out.append([voice_of(key), words])
	return out


## `who`: the person the nearest quest or step belongs to, who asks its questions.
static func _gather(v: Variant, who: String, out: Array) -> void:
	if v is Array:
		if v.size() == 2 and v[0] is String and v[1] is String and voice_of(v[0]) != "" and not has_person(v[1]):
			out.append([voice_of(v[0]), v[1]])
			return
		for x in v:
			_gather(x, who, out)
	elif v is Dictionary:
		who = v.get("speaker", v.get("npc", v.get("giver", who)))
		if v.has("ask") and who != "":
			out.append([voice_of(who), v.ask])
		for k in v:
			if v[k] is Array or v[k] is Dictionary:
				_gather(v[k], who, out)
