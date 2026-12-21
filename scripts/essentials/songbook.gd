class_name Songbook
extends RefCounted
## The outpost's songs as a playlist. Every song is in it to begin with and the
## players move on to another every couple of minutes (MusicDirector asks for
## next() when one has run its course). The player can mark favorites (they come
## round twice as often), switch songs off, play one right now, or keep one on
## repeat: SongbookMenu, key B or the Players' Stand on the plaza.
## Files: res://audio/music/<id>.ogg, written in tools/music/songbook.py. To add
## a song: render it and add a row here.
##
## Kept in EssentialsSettings: "songs_favorite" and "songs_off" (lists of ids)
## and "song_repeat" (the id on repeat, "" for the playlist).

const SONGS := [
	{"id": "haven", "title": "Between the Wall and the Sky", "about": "Piano and cello. Home, one step away."},
	{"id": "lantern_way", "title": "Lantern Way", "about": "Recorder and folk harp, for a morning among the stalls."},
	{"id": "garden_waltz", "title": "The Herb Garden Waltz", "about": "Flute, clarinet and oboe, taking turns."},
	{"id": "ledge_jig", "title": "The Ledge at Closing Time", "about": "A tavern jig. Clapping is expected."},
	{"id": "masons_reel", "title": "The Masons' Reel", "about": "A fast one, with whatever is to hand to hit."},
	{"id": "sixteen_gates", "title": "Sixteen Gates", "about": "Horns, strings and a drum, for setting out."},
	{"id": "last_light", "title": "Last Light on the Cliff", "about": "Cello and harp, while the sun goes under."},
	{"id": "old_stone", "title": "Old Stone", "about": "Older than the town. Nobody knows the words."},
	{"id": "rain_on_slate", "title": "Rain on Slate", "about": "Piano, and a clarinet at the window."},
	{"id": "moonwell", "title": "Moonwell", "about": "Hand chimes and an ocarina, very late."},
]

static var _playing := ""
static var _bag: Array = []        # what is still to come before every song has had its turn


## The song for now. It only moves on through next(), play() and switching it off.
static func song() -> String:
	var r := repeating()
	if r != "":
		_playing = r
	elif _playing == "":
		next()
	return _playing


## On to another: every song that is on gets a turn, favorites get two, and
## the same one never plays twice running unless it is the only one.
static func next() -> void:
	var on := playlist()
	if on.size() == 1:
		_playing = on[0]
		return
	_bag = _bag.filter(func(s: String) -> bool: return s in on)
	if not _bag.any(func(s: String) -> bool: return s != _playing):
		_bag = on + on.filter(is_favorite)
		_bag.shuffle()
	for s: String in _bag:
		if s != _playing:
			_playing = s
			_bag.erase(s)
			return


## Hear this one now. The playlist carries on after it, or it becomes the one on repeat.
static func play(id: String) -> void:
	_playing = id
	_bag.erase(id)
	if repeating() != "":
		set_repeat(true)


## Skips ahead (and lets go of the one on repeat).
static func skip() -> void:
	set_repeat(false)
	next()


static func repeating() -> String:
	var id := String(EssentialsSettings.get_value("song_repeat"))
	return id if not info(id).is_empty() else ""


static func set_repeat(on: bool) -> void:
	EssentialsSettings.set_value("song_repeat", song() if on and repeating() == "" else (_playing if on else ""))
	EssentialsSettings.save()


static func is_favorite(id: String) -> bool:
	return id in EssentialsSettings.get_value("songs_favorite")


static func is_on(id: String) -> bool:
	return id not in EssentialsSettings.get_value("songs_off")


## A favorite is always in the playlist.
static func set_favorite(id: String, yes: bool) -> void:
	_mark("songs_favorite", id, yes)
	if yes:
		_mark("songs_off", id, false)
		_bag.append(id)
	EssentialsSettings.save()


## False if it is the last song left on: the playlist can't be empty.
static func set_on(id: String, yes: bool) -> bool:
	if not yes and is_on(id) and playlist().size() <= 1:
		return false
	_mark("songs_off", id, not yes)
	if yes:
		_bag.append(id)
	else:
		_mark("songs_favorite", id, false)
		if repeating() == id:
			set_repeat(false)
		if _playing == id:
			next()
	EssentialsSettings.save()
	return true


static func _mark(key: String, id: String, yes: bool) -> void:
	var list: Array = (EssentialsSettings.get_value(key) as Array).filter(func(s: Variant) -> bool: return s != id)
	if yes:
		list.append(id)
	EssentialsSettings.set_value(key, list)


## Every song that is on. (All of them, if a settings file says none.)
static func playlist() -> Array:
	var on := all_ids().filter(is_on)
	return on if not on.is_empty() else all_ids()


static func all_ids() -> Array:
	return SONGS.map(func(s: Dictionary) -> String: return s.id)


static func info(id: String) -> Dictionary:
	for s in SONGS:
		if s.id == id:
			return s
	return {}


static func title(id: String) -> String:
	return info(id).get("title", "")
