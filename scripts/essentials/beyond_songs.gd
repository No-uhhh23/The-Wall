class_name BeyondSongs
extends RefCounted
## The music for beyond the Wall: two playlists of their own, nothing to do with the
## outpost's (Songbook). ROAD is for walking: each region keeps its own theme and
## these come round in between. FIGHTS is for when somebody wants what you carry.
## Hearts and switches work as in the outpost and are kept in the same lists
## ("songs_favorite", "songs_off"). MusicDirector asks for next_road() and
## next_fight(); the pieces are written in tools/music/beyond.py.
##
## Files in res://audio/music/: <id>.ogg for the road. A fight has <id>_1.ogg and
## <id>_2.ogg, the same length and played together (the second only when it turns
## against you), <id>_hunt.ogg for before the first blow and <id>_end.ogg for after
## the last. <id>_blow.ogg is a single hit laid over an entrance. The boss piece has three layers and no hunt.
##
## bars: how many the piece has. beats: how many times a foot taps in one.
## soft: its first bar needs that hit too. split: a second place in a long bar where the
## next layer may join.
## enter: bars a fight may start from. up: [from bar, to bar, semitones] where the
## piece stands higher than it started, so that the ending can follow.

const ROAD := [
	{"id": "past_the_last_lantern", "title": "Past the Last Lantern", "about": "One horn, then company. For setting out.", "when": "day"},
	{"id": "the_long_grass_moves", "title": "The Long Grass Moves", "about": "A low flute in five. Something is keeping pace.", "when": ""},
	{"id": "crown_of_the_far_hills", "title": "Crown of the Far Hills", "about": "Trumpet and strings, for the top of the ridge.", "when": "day"},
	{"id": "here_be_teeth", "title": "Here Be Teeth", "about": "A bassoon on tiptoe. Stop when it stops.", "when": ""},
	{"id": "fireflies_and_bad_ideas", "title": "Fireflies and Bad Ideas", "about": "A waltz after some lights you shouldn't follow.", "when": "night"},
	{"id": "night_without_walls", "title": "Night Without Walls", "about": "Piano, cello, and a great deal of sky.", "when": "night"},
]

const FIGHTS := [
	{"id": "steel_before_breakfast", "title": "Steel Before Breakfast", "about": "Fiddle and trumpet cross swords.", "dire": false,
		"bars": 70, "beats": 4, "enter": [0, 10, 26], "up": [[46, 63, 2]]},
	{"id": "teeth_and_torchlight", "title": "Teeth and Torchlight", "about": "Fiddles and hand drums, in seven.", "dire": false,
		"bars": 84, "beats": 3.5, "soft": true, "enter": [0, 12, 44], "up": [[60, 77, 2]]},
	{"id": "blood_on_the_map", "title": "Blood on the Map", "about": "A tarantella, lit from underneath.", "dire": false,
		"bars": 116, "beats": 3, "enter": [0, 12, 36], "up": [[52, 60, 5], [60, 68, -4], [76, 109, 3]]},
	{"id": "big_ugly_things", "title": "Big Ugly Things", "about": "Tubas and iron. It has all day.", "dire": false,
		"bars": 28, "beats": 7, "split": 4.0 / 7.0, "enter": [0, 3, 9], "up": [[17, 26, 3]]},
	{"id": "everything_you_carry", "title": "Everything You Carry", "about": "When the whole pack is at stake.", "dire": true,
		"bars": 92, "beats": 4, "soft": true, "enter": [0, 12, 28], "up": [[64, 85, 3]]},
	{"id": "not_today", "title": "Not Today", "about": "Your back to a cliff, and a decision.", "dire": true,
		"bars": 65, "beats": 5, "enter": [0, 9, 17], "up": [[31, 39, 5], [43, 60, 2]]},
]

const BOSS := {"id": "what_the_wall_was_for", "title": "What the Wall Was For", "bars": 82, "beats": 4, "up": [[58, 75, 2]]}

static var _last_road := ""
static var _last_fight := ""


static func info(id: String) -> Dictionary:
	for s: Dictionary in ROAD + FIGHTS + [BOSS]:
		if s.id == id:
			return s
	return {}


static func title(id: String) -> String:
	return info(id).get("title", "")


static func list_of(id: String) -> Array:
	return ROAD if ROAD.any(func(s: Dictionary) -> bool: return s.id == id) else FIGHTS


static func ids(list: Array) -> Array:
	return list.map(func(s: Dictionary) -> String: return s.id)


## What is switched on in one of the two lists. (All of it, if a settings file says none.)
static func playlist(list: Array) -> Array:
	var on := ids(list).filter(Songbook.is_on)
	return on if not on.is_empty() else ids(list)


## The next piece for walking: never the last one again, favorites twice as often,
## day and night pieces only at their hour (unless you left nothing else on).
static func next_road(night: bool) -> String:
	var wrong := "day" if night else "night"
	_last_road = _draw(ROAD, _last_road, func(s: Dictionary) -> float: return 0.0 if s.when == wrong else (2.0 if s.when != "" else 1.0))
	return _last_road


## The next fight's music. `dire`: this is the kind you may not walk away from.
static func next_fight(dire: bool, avoid := "") -> String:
	return _draw(FIGHTS, avoid if avoid != "" else _last_fight, func(s: Dictionary) -> float: return 1.0 if s.dire == dire else 0.0)


## This one was heard just now, so the next fight gets another.
static func heard(id: String) -> void:
	_last_fight = id


static func _draw(list: Array, last: String, weigh: Callable) -> String:
	var on := playlist(list)
	for strict in [true, false]:
		var pool := []
		var total := 0.0
		for s: Dictionary in list:
			if s.id not in on or (s.id == last and on.size() > 1):
				continue
			var w: float = (weigh.call(s) if strict else 1.0) * (2.0 if Songbook.is_favorite(s.id) else 1.0)
			if w > 0.0:
				total += w
				pool.append([total, s.id])
		if pool.is_empty():
			continue
		var r := randf() * total
		for p in pool:
			if r <= p[0]:
				return p[1]
	return on[0]


static func set_favorite(id: String, yes: bool) -> void:
	Songbook._mark("songs_favorite", id, yes)
	if yes:
		Songbook._mark("songs_off", id, false)
	EssentialsSettings.save()


## False if it is the last one left on in its list.
static func set_on(id: String, yes: bool) -> bool:
	if not yes and Songbook.is_on(id) and playlist(list_of(id)).size() <= 1:
		return false
	Songbook._mark("songs_off", id, not yes)
	if not yes:
		Songbook._mark("songs_favorite", id, false)
	EssentialsSettings.save()
	return true


## How far above its first key a fight stands in this bar (semitones).
static func lift(id: String, bar: int) -> int:
	for u: Array in info(id).get("up", []):
		if bar >= int(u[0]) and bar < int(u[1]):
			return int(u[2])
	return 0
