class_name SaveGame
extends RefCounted
## The character being played, and the save slots on disk. Static, so it
## survives scene changes without an autoload. Each slot is one file,
## user://save_<slot>.cfg (a ConfigFile, easy to read by hand); everything
## below reads and writes the slot in `slot`.
##
## A crash or a power cut can't lose the character: a save is written beside the old one (.new), read back, and only
## then takes its place; the one before it stays as .bak. Reading takes the first whole one of the three.
##
## Slots:     SaveGame.list() (newest first), first_free_slot(), erase(slot).
##            Looking never touches the character in play; load_game(slot) does.
##            To change character go through GameFlow (it also clears what the
##            autoloads remember about the last one).
## Reading:   if SaveGame.exists(): SaveGame.load_game()
## Changing:  SaveGame.gold += 25; SaveGame.save()
## Helpers:   SaveGame.add_gold(25), SaveGame.mark_intro_done(),
##            SaveGame.pay_night() -> bool (spends NIGHT_COST gold)
##
## Online play later will replace this with a server profile; keep callers on
## these names and only this file has to change.

const MAX_SLOTS := 10
## The test journey's own place (scripts/testing/): outside the ten, so no list, Continue or free place ever finds it.
const TEST_SLOT := 99
const VERSION := 1
const NIGHT_COST := 10

## The slot in play.
static var slot: int = 0
static var class_id: String = "shadow"
static var sex: String = "male"
static var gold: int = 0
## The name given on the select screen ("" in saves from before Dec 21) and the
## chosen looks (CharacterLook.features).
static var char_name: String = ""
static var features: Dictionary = {}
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


static func path(of_slot: int = slot) -> String:
	return "user://test_journey.cfg" if of_slot == TEST_SLOT else "user://save_%d.cfg" % of_slot


## Is it the test journey that is being played? Everything in scripts/testing/ asks this before it touches anything.
static func in_test() -> bool:
	return loaded and slot == TEST_SLOT


static func exists(of_slot: int = slot) -> bool:
	for tail in COPIES:
		if FileAccess.file_exists(path(of_slot) + tail):
			return true
	return false


# --- the copies on disk ---------------------------------------------------------

## In the order they are trusted.
const COPIES := ["", ".new", ".bak"]
## The .bak is at least this old when it is replaced: what was written a moment ago may not have reached the disk yet
## when the power goes, however well it reads back.
const BACKUP_EVERY_MSEC := 60000

static var _written := ""        # what the slot's file holds, as far as this session wrote or read it
static var _written_slot := -1
static var _backed_msec := 0


## The save in a file's words, or null when they are cut short or spoilt.
static func _whole(words: String) -> ConfigFile:
	if words == "":
		return null
	var cf := ConfigFile.new()
	if cf.parse(words) != OK or not cf.has_section("player"):
		return null
	# Cut between two lines a file still parses: newer ones say at the top that they have an end.
	if cf.get_value("meta", "has_end", false) and not cf.has_section_key("end", "whole"):
		return null
	return cf


static func _words_of(file: String) -> String:
	if not FileAccess.file_exists(file):
		return ""
	var bytes := FileAccess.get_file_as_bytes(file)
	return "" if bytes.has(0) else bytes.get_string_from_utf8()      # a power cut can leave a file full of zeros


## The best copy a slot has: {cf, words, tail}, or {} when none is whole.
static func _best(of_slot: int) -> Dictionary:
	finish()
	for tail in COPIES:
		var words := _words_of(path(of_slot) + tail)
		var cf := _whole(words)
		if cf:
			return {"cf": cf, "words": words, "tail": tail}
	return {}


static func _move(from: String, to: String) -> bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(from), ProjectSettings.globalize_path(to)) == OK


static var _behind: Thread      # writing a save. Its own thread: the shared workers may be seconds deep in building land


## Waits for the save being written behind the game, if there is one. Everything that touches the files calls this
## first, and so does the game as it ends.
static func finish() -> void:
	if _behind:
		_behind.wait_to_finish()
		_behind = null


## Puts `words` on disk as the slot's save. A stop at any point leaves a whole copy that is at most one save old.
## May run on a thread: only one at a time, and nothing else here runs until finish().
static func _write(words: String, to_slot: int) -> void:
	var file := path(to_slot)
	var there := _words_of(file)
	var good := there != "" and ((_written_slot == to_slot and there == _written) or _whole(there) != null)
	if not good and _whole(_words_of(file + ".new")) != null:
		good = _move(file + ".new", file)      # the last session stopped just before this step
	var f := FileAccess.open(file + ".new", FileAccess.WRITE)
	if f:
		f.store_string(words)
		f.close()
	if _words_of(file + ".new") != words:
		push_error("The save could not be written (is the disk full?). The one before it is kept.")
		return
	if good and (_written_slot != to_slot or Time.get_ticks_msec() - _backed_msec > BACKUP_EVERY_MSEC \
			or not FileAccess.file_exists(file + ".bak")):
		if _move(file, file + ".bak"):
			_backed_msec = Time.get_ticks_msec()
	if _move(file + ".new", file):
		_written = words
		_written_slot = to_slot


## The first slot without a file, or -1 when all are taken.
static func first_free_slot() -> int:
	for i in MAX_SLOTS:
		if not exists(i):
			return i
	return -1


## Every save on disk, last played first: [{slot, ok, name, class_id, sex, gold,
## nights_slept, intro_done, created_unix, last_played_unix, extra}].
## ok is false for a file that can't be read (it still holds its slot).
static func list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in MAX_SLOTS:
		if exists(i):
			out.append(peek(i))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.last_played_unix > b.last_played_unix)
	return out


## What a slot holds, without loading it.
static func peek(of_slot: int) -> Dictionary:
	var best := _best(of_slot)
	var ok := not best.is_empty()
	var cf: ConfigFile = best.cf if ok else ConfigFile.new()
	return {
		"slot": of_slot, "ok": ok,
		"name": cf.get_value("player", "name", ""),
		"class_id": cf.get_value("player", "class_id", "shadow"),
		"sex": cf.get_value("player", "sex", "male"),
		"gold": cf.get_value("player", "gold", 0),
		"nights_slept": cf.get_value("progress", "nights_slept", 0),
		"intro_done": cf.get_value("progress", "intro_done", false),
		"created_unix": cf.get_value("meta", "created_unix", 0),
		"last_played_unix": cf.get_value("meta", "last_played_unix", 0),
		"extra": cf.get_value("extra", "data", {}),
	}


## The slot Continue picks up: the last one played. -1 when there is none.
static func latest_slot() -> int:
	for s in list():
		if s.ok:
			return s.slot
	return -1


## Starts a fresh journey in the slot in use, with the class picked on the
## select screen, and writes it to disk straight away (so Continue works even
## if the game is closed during the intro).
static func new_game(p_class_id: String, p_sex: String, p_name := "", p_features := {}) -> void:
	drop_copy()       # half a copy of the game before must never end up in this one
	char_name = p_name.strip_edges()
	features = p_features.duplicate()
	class_id = p_class_id
	sex = p_sex
	gold = 0
	nights_paid = 1
	nights_slept = 0
	intro_done = false
	# Also the character's identity (GameClock, People): never the same twice.
	var taken := list().map(func(s: Dictionary) -> int: return s.created_unix)
	created_unix = int(Time.get_unix_time_from_system())
	while created_unix in taken:
		created_unix += 1
	play_seconds = 0.0
	extra = {}
	erase()      # no older copy may stand in for this one
	loaded = true
	_push_choice()
	save()


## Loads a slot (the one in use by default) and makes it the one in play.
static func load_game(from_slot: int = slot) -> bool:
	drop_copy()
	var best := _best(from_slot)
	if best.is_empty():
		return false
	var cf: ConfigFile = best.cf
	if best.tail != "":
		push_warning("save_%d.cfg could not be read, so its %s copy was taken." % [from_slot, best.tail])
	slot = from_slot
	class_id = cf.get_value("player", "class_id", "shadow")
	sex = cf.get_value("player", "sex", "male")
	char_name = cf.get_value("player", "name", "")
	features = cf.get_value("player", "features", {})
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


## Writes the slot in play. Does nothing when no character is loaded (main.tscn
## run on its own, or the character was just erased), so no slot is clobbered.
static func save() -> void:
	if not loaded:
		return
	drop_copy()
	finish()
	_write(_as_file(extra).encode_to_text(), slot)


static func _as_file(with_extra: Dictionary) -> ConfigFile:
	var cf := ConfigFile.new()
	cf.set_value("meta", "version", VERSION)
	cf.set_value("meta", "has_end", true)
	cf.set_value("meta", "created_unix", created_unix)
	last_played_unix = int(Time.get_unix_time_from_system())
	cf.set_value("meta", "last_played_unix", last_played_unix)
	cf.set_value("meta", "play_seconds", play_seconds)
	cf.set_value("player", "class_id", class_id)
	cf.set_value("player", "sex", sex)
	cf.set_value("player", "name", char_name)
	cf.set_value("player", "features", features)
	cf.set_value("player", "gold", gold)
	cf.set_value("progress", "nights_paid", nights_paid)
	cf.set_value("progress", "nights_slept", nights_slept)
	cf.set_value("progress", "intro_done", intro_done)
	cf.set_value("extra", "data", with_extra)
	cf.set_value("end", "whole", true)
	return cf


# --- saving in the middle of play -------------------------------------------------
# Copying a long journey's save takes several milliseconds, so it is copied a little each frame, then turned into text
# and written on a thread. If anything is gained or lost meanwhile the copy is dropped (Essentials), so what was found
# and the place it was found in are always from the same moment.

static var _copy := {}       # what is copied so far
static var _to_copy: Array = []      # [from, into, its keys, next]: what is still to do, last first
static var _copying := false


static func begin_copy() -> void:
	_copy = {}
	_to_copy = [[extra, _copy, extra.keys(), 0]]
	_copying = loaded


static func drop_copy() -> void:
	_copy = {}
	_to_copy = []
	_copying = false


static func copying() -> bool:
	return _copying


## Goes on copying for about `usec`; the last time it hands the copy to the thread that writes it.
static func copy_on(usec: int) -> void:
	var t0 := Time.get_ticks_usec()
	while not _to_copy.is_empty():
		var job: Array = _to_copy[-1]
		if job[3] >= job[2].size():
			_to_copy.pop_back()
			continue
		var k: Variant = job[2][job[3]]
		job[3] += 1
		if job[0] is Array:      # its entries were taken when it began
			job[1].append(k.duplicate(true) if k is Dictionary or k is Array else k)
		elif job[0].has(k):
			var v: Variant = job[0][k]
			if is_same(job[0], extra) and str(k) == "player_data":
				_copy[k] = v      # made anew for each save (PlayerData.to_dict): nobody else holds it
			elif is_same(job[0], extra) and (v is Dictionary or v is Array):
				var into: Variant = v.duplicate()
				into.clear()
				_copy[k] = into
				_to_copy.append([v, into, v.keys() if v is Dictionary else v.duplicate(), 0])
			else:
				job[1][k] = v.duplicate(true) if v is Dictionary or v is Array else v
		if Time.get_ticks_usec() - t0 > usec:
			return
	var whole := _copy
	drop_copy()
	finish()
	var cf := _as_file(whole)
	var to_slot := slot
	_behind = Thread.new()
	_behind.start(func() -> void: _write(cf.encode_to_text(), to_slot))


static func add_gold(amount: int) -> void:
	gold = maxi(gold + amount, 0)
	save()


## Where a character stands in the first evening, from a save's `extra` (IntroDirector keeps it there); "" when it
## never began.
static func intro_stage(of_extra: Dictionary) -> String:
	var kept: Variant = of_extra.get("intro", {})
	return String(kept.get("stage", "")) if kept is Dictionary else ""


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


## Removes a slot and its copies (the title screen asks first).
static func erase(of_slot: int = slot) -> void:
	finish()
	for tail in [".bak", ".new", ""]:
		if FileAccess.file_exists(path(of_slot) + tail):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path(of_slot) + tail))
	if of_slot == _written_slot:
		_written_slot = -1
	if of_slot == slot:
		loaded = false


## One line for the Continue button, from a list() or peek() entry:
## "Voidborn  ·  42 gold  ·  3 nights at the outpost  ·  2 h ago".
static func summary(s: Dictionary) -> String:
	return "  ·  ".join([title(s), details(s)])


## "Rowan the Verdant", or just the class for a character without a name.
static func title(s: Dictionary) -> String:
	var called := String(s.get("name", ""))
	return "%s the %s" % [called, class_title(s)] if called != "" else class_title(s)


static func class_title(s: Dictionary) -> String:
	return String(ClassCatalog.get_info(s.class_id).get("name", String(s.class_id).capitalize()))


static func details(s: Dictionary) -> String:
	var parts: Array[String] = ["%d gold" % s.gold]
	var n := maxi(s.nights_slept, 0)
	parts.append("%d night%s at the outpost" % [n, "" if n == 1 else "s"])
	if s.last_played_unix > 0:
		parts.append(_ago(s.last_played_unix))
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
	PlayerChoice.char_name = char_name
	PlayerChoice.features = features
	PlayerChoice.chosen = true
