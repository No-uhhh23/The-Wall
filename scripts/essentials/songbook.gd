class_name Songbook
extends RefCounted
## The outpost's songs and which one the player wants. MusicDirector plays
## whatever song() says while you are in the outpost; SongbookMenu (key B, or
## the Players' Stand on the plaza) changes it. Files: res://audio/music/<id>.ogg,
## written in tools/music/songbook.py. To add a song: render it, add a row here
## and put its id in a part of the day.
##
## The choice is kept in EssentialsSettings "outpost_song":
##   "day"      the players follow the hour (default)
##   "shuffle"  anything, in any order
##   a song id  that song, over and over, until you pick another

const DAY := "day"
const SHUFFLE := "shuffle"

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

## What the players choose for themselves, by hour: [from hour, songs].
const HOURS := [
	[0.0, ["moonwell", "old_stone", "rain_on_slate"]],
	[5.0, ["haven", "lantern_way"]],
	[9.0, ["lantern_way", "garden_waltz", "sixteen_gates", "haven"]],
	[14.0, ["garden_waltz", "masons_reel", "rain_on_slate", "haven", "sixteen_gates"]],
	[17.5, ["last_light", "ledge_jig", "haven", "masons_reel"]],
	[21.0, ["moonwell", "last_light", "rain_on_slate", "old_stone"]],
]

static var _playing := ""      # what the players settled on (day and shuffle)


static func choice() -> String:
	var c := String(EssentialsSettings.get_value("outpost_song"))
	return c if c in [DAY, SHUFFLE] or not info(c).is_empty() else DAY


static func choose(c: String) -> void:
	if c in [DAY, SHUFFLE]:
		if c != choice():
			_playing = ""
	EssentialsSettings.set_value("outpost_song", c)
	EssentialsSettings.save()


## The song for now. It only moves on by itself through next().
static func song() -> String:
	var c := choice()
	if c != DAY and c != SHUFFLE:
		return c
	if _playing == "":
		next()
	return _playing


## The players finished one: on to another (never the same twice running).
static func next() -> void:
	var from := all_ids() if choice() == SHUFFLE else for_hour(WorldTime.hour())
	var fresh := from.filter(func(s: String) -> bool: return s != _playing)
	if choice() == DAY:   # in the order written, so mornings open the same way
		_playing = from[(from.find(_playing) + 1) % from.size()]
	else:
		_playing = fresh.pick_random()


static func for_hour(h: float) -> Array:
	var out: Array = HOURS[0][1]
	for row in HOURS:
		if h >= row[0]:
			out = row[1]
	return out


static func all_ids() -> Array:
	return SONGS.map(func(s: Dictionary) -> String: return s.id)


static func info(id: String) -> Dictionary:
	for s in SONGS:
		if s.id == id:
			return s
	return {}


static func title(id: String) -> String:
	return info(id).get("title", "")
