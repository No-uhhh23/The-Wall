class_name SaveGame
extends RefCounted
## The single save slot. Static, so it survives scene changes without an
## autoload. Lives in user://save_0.cfg (a ConfigFile, easy to read by hand).
##
## Reading:   if SaveGame.exists(): SaveGame.load_game()
## Changing:  SaveGame.gold += 25; SaveGame.save()
## Helpers:   SaveGame.add_gold(25), SaveGame.mark_intro_done(),
##            SaveGame.pay_night() -> bool (spends NIGHT_COST gold)
##
## Online play later will replace this with a server profile; keep callers on
## these names and only this file has to change.

const PATH := "user://save_0.cfg"
const VERSION := 1
const NIGHT_COST := 10

static var class_id: String = "shadow"
static var sex: String = "male"
static var gold: int = 0
## Nights of lodging paid for (the first one is free, see the intro).
static var nights_paid: int = 0
## Nights slept so far.
static var nights_slept: int = 0
static var intro_done: bool = false
static var created_unix: int = 0
static var last_played_unix: int = 0
static var play_seconds: float = 0.0
## Free-form data for other systems (inventory, quests, stash...). Values must
## be ConfigFile-friendly (numbers, strings, arrays, dictionaries).
static var extra: Dictionary = {}
static var loaded: bool = false


static func exists() -> bool:
	return FileAccess.file_exists(PATH)


## Starts a fresh journey with the class picked on the select screen and
## writes it to disk straight away (so Continue works even if the game is
## closed during the intro).
static func new_game(p_class_id: String, p_sex: String) -> void:
	class_id = p_class_id
	sex = p_sex
	gold = 0
	nights_paid = 1
	nights_slept = 0
	intro_done = false
	created_unix = int(Time.get_unix_time_from_system())
	play_seconds = 0.0
	extra = {}
	loaded = true
	_push_choice()
	save()


static func load_game() -> bool:
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return false
	class_id = cf.get_value("player", "class_id", "shadow")
	sex = cf.get_value("player", "sex", "male")
	gold = cf.get_value("player", "gold", 0)
	nights_paid = cf.get_value("progress", "nights_paid", 0)
	nights_slept = cf.get_value("progress", "nights_slept", 0)
	intro_done = cf.get_value("progress", "intro_done", false)
	created_unix = cf.get_value("meta", "created_unix", 0)
	last_played_unix = cf.get_value("meta", "last_played_unix", 0)
	play_seconds = cf.get_value("meta", "play_seconds", 0.0)
	extra = cf.get_value("extra", "data", {})
	loaded = true
	_push_choice()
	return true


static func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", VERSION)
	cf.set_value("meta", "created_unix", created_unix)
	last_played_unix = int(Time.get_unix_time_from_system())
	cf.set_value("meta", "last_played_unix", last_played_unix)
	cf.set_value("meta", "play_seconds", play_seconds)
	cf.set_value("player", "class_id", class_id)
	cf.set_value("player", "sex", sex)
	cf.set_value("player", "gold", gold)
	cf.set_value("progress", "nights_paid", nights_paid)
	cf.set_value("progress", "nights_slept", nights_slept)
	cf.set_value("progress", "intro_done", intro_done)
	cf.set_value("extra", "data", extra)
	cf.save(PATH)


static func add_gold(amount: int) -> void:
	gold = maxi(gold + amount, 0)
	save()


static func mark_intro_done() -> void:
	intro_done = true
	save()


## Pays for one more night if the player can afford it.
static func pay_night(cost: int = NIGHT_COST) -> bool:
	if gold < cost:
		return false
	gold -= cost
	nights_paid += 1
	save()
	return true


## Removes the save (used by "New Journey" after the player confirms).
static func erase() -> void:
	if exists():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	loaded = false


## One line for the Continue button, e.g. "Voidborn  ·  42 gold  ·  3 nights".
static func summary() -> String:
	var info := ClassCatalog.get_info(class_id)
	var parts: Array[String] = [String(info.get("name", class_id.capitalize()))]
	parts.append("%d gold" % gold)
	var n := maxi(nights_slept, 0)
	parts.append("%d night%s at the outpost" % [n, "" if n == 1 else "s"])
	if last_played_unix > 0:
		parts.append(_ago(last_played_unix))
	return "  ·  ".join(parts)


static func _ago(unix: int) -> String:
	var s := int(Time.get_unix_time_from_system()) - unix
	if s < 90:
		return "just now"
	if s < 3600:
		return "%d min ago" % (s / 60)
	if s < 86400 * 2:
		return "%d h ago" % (s / 3600)
	return "%d days ago" % (s / 86400)


static func _push_choice() -> void:
	PlayerChoice.class_id = class_id
	PlayerChoice.sex = sex
	PlayerChoice.chosen = true
