extends RefCounted
## Lily and the four people she may grow close to: what has happened so far, and
## what may happen next. Everything is kept in SaveGame.extra["romance"].
## Nobody has to be chosen. All four can be friends, one can be more, and
## saying no costs nothing.
##
## Each person has eight scenes (SCENES in lines_<key>.gd), played in order:
##   id, title
##   stage   how many main-quest chapters must be done (MainQuest.ORDER)
##   until   skipped for good once this many are done (the night before the Beacon)
##   at      where (RomanceOutpost.SPOTS); "shop" = they knock on her door
##   hours   [from, to] on the game clock; past 24 runs into the small hours
##   note    what the note under her door says, for scenes somewhere else
##   do      the steps, one after another:
##     [who, words, mood]       who = a PeopleRoster key, "" = telling, not speech.
##                              Moods: joy fun soft sorrow surprised (VrmFace)
##     {"ask": [who, words], "picks": [[answer, {f, love, commit, flag, act}, [steps]], ...]}
##                              f = fondness, love = it is a flirt (shown with a heart),
##                              commit = they are together from here on,
##                              flag = remembered, act = something done, not said
##     {"if": ..., "then": [...], "else": [...]}      see holds()
##     {"give"/"take": item id}, {"set": flag}, {"sfx": sound}
##     {"fade": words}          dark for a moment, time has passed
##     {"sit": true}            the two of them sit down on the garden bench (garden only);
##                              as the first step, they are already sitting
##     {"kiss": words}          they step close, and it goes dark
##     {"close": true}          a soft fade; what follows is said over the dark
## Every spoken line is recorded (tools/voices/), so after changing words run
## tools/voices/dump_shop.gd and lily_shop.py again.

const Suitors := preload("res://scripts/romance/suitors.gd")
const LINES := {
	"juno": preload("res://scripts/romance/lines_juno.gd"),
	"bastian": preload("res://scripts/romance/lines_bastian.gd"),
	"cass": preload("res://scripts/romance/lines_cass.gd"),
	"thess": preload("res://scripts/romance/lines_thess.gd"),
}
const FLIRTS := 2            # how many it takes before somebody asks
const CLOSE := 16.0          # fondness from which they talk like a friend
const HEART := 14.0          # fondness per heart in the Friends tab
const HEARTS := 6


static func data() -> Dictionary:
	if not SaveGame.extra.get("romance") is Dictionary:
		SaveGame.extra["romance"] = {"people": {}, "flags": {}, "partner": "", "last": -1, "read": {}}
	return SaveGame.extra["romance"]


static func person(key: String) -> Dictionary:
	var all: Dictionary = data().people
	if not all.has(key):
		all[key] = {"fond": 0.0, "flirts": 0, "seen": {}, "news": {}, "scene_day": -1, "chat_day": -1, "gift_day": -1, "said": -1}
	return all[key]


static func partner() -> String:
	return str(data().partner)


static func met(key: String) -> bool:
	return not (person(key).seen as Dictionary).is_empty()


## Chapters of the main quest behind her.
static func stage() -> int:
	var n := 0
	for id: StringName in MainQuest.ORDER:
		if Journey.quests.has(id) and str(Journey.quests[id].get("state", "")) == "done":
			n += 1
	return n


static func flag(f: String) -> bool:
	return bool(data().flags.get(f, false))


static func set_flag(f: String) -> void:
	data().flags[f] = true


## The conditions steps can ask about: "flirted", "partner", "before:8",
## "ending:dawn", or any flag.
static func holds(what: String, key: String) -> bool:
	match what:
		"flirted":
			return int(person(key).flirts) >= FLIRTS and partner() in ["", key]
		"partner":
			return partner() == key
	if what.begins_with("before:"):
		return stage() < int(what.get_slice(":", 1))
	if what.begins_with("ending:"):
		return str(MainQuest.choice(&"ending")) == what.get_slice(":", 1)
	return flag(what)


## The next scene in this person's story whose time in the main quest has
## come, or {} (nothing yet, or all told).
static func next_scene(key: String) -> Dictionary:
	var p := person(key)
	var now := stage()
	for s: Dictionary in LINES[key].SCENES:
		if p.seen.has(s.id):
			continue
		if s.has("until") and now >= int(s.until):
			continue
		return s if now >= int(s.stage) else {}
	return {}


## The next scene if it could be played today.
static func ready_scene(key: String) -> Dictionary:
	var s := next_scene(key)
	if s.is_empty() or int(person(key).scene_day) >= WorldTime.day():
		return {}
	if not met(key) and int(data().get("met_day", -1)) >= WorldTime.day():
		return {}   # one new face a day
	return s


static func in_hours(s: Dictionary, hour: float) -> bool:
	var from := float(s.hours[0])
	var to := float(s.hours[1])
	return (hour >= from and hour < to) or (to > 24.0 and hour < to - 24.0)


static func see(key: String, id: String) -> void:
	var p := person(key)
	if (p.seen as Dictionary).is_empty():
		data()["met_day"] = WorldTime.day()
	p.seen[id] = WorldTime.day()
	p.scene_day = WorldTime.day()


static func warm(key: String, amount: float) -> void:
	var p := person(key)
	p.fond = clampf(float(p.fond) + amount, 0.0, HEART * HEARTS)


static func flirt(key: String) -> void:
	person(key).flirts = int(person(key).flirts) + 1


static func hearts(key: String) -> int:
	return clampi(int(float(person(key).fond) / HEART), 0, HEARTS)


## Together, from here on. Somebody else's heart is let down first (see
## RomanceOutpost), so there is only ever one.
static func commit(key: String) -> void:
	data().partner = key
	data()["since"] = WorldTime.day()
	data().erase("parted_" + key)


static func part(key: String) -> void:
	if partner() == key:
		data().partner = ""
	data()["parted_" + key] = WorldTime.day()


## May Lily say it herself? Once they have had their evening, if there is
## nobody else, and not the same week she ended it.
static func can_tell(key: String) -> bool:
	if partner() != "" or not person(key).seen.has(asking(key)):
		return false
	var parted := int(data().get("parted_" + key, -99))
	return WorldTime.day() - parted >= 3


## The scene in which this person asks.
static func asking(key: String) -> String:
	return key + "_5"


## How the Friends tab puts it.
static func standing(key: String) -> String:
	if partner() == key:
		return "Sweetheart"
	if not met(key):
		return "Stranger"
	if data().has("parted_" + key):
		return "Was your sweetheart"
	var f := float(person(key).fond)
	return "Dear friend" if f >= CLOSE * 2.5 else ("Friend" if f >= CLOSE else "Getting to know each other")


static func opinion(key: String) -> String:
	if not met(key):
		return ""
	var pool: Array = LINES[key].CHAT["love" if partner() == key else ("close" if float(person(key).fond) >= CLOSE else "early")]
	return pool[WorldTime.day() % pool.size()]


## Where to look for them, in words.
static func whereabouts(key: String) -> String:
	var w: Dictionary = Suitors.WHO[key]
	if flag(key + "_home") and partner() == key:
		return "Home with you, mornings and evenings."
	return w.where_day if w.has("where_day") and flag("cass_lantern_out") else w.where


## Something to say today, never the same thing twice running.
static func chat(key: String) -> String:
	var p := person(key)
	var news: Dictionary = LINES[key].NEWS
	for at: int in news:
		if stage() >= at and stage() < at + 3 and not p.news.has(str(at)):
			p.news[str(at)] = true
			return news[at]
	var pool: Array = LINES[key].CHAT["love" if partner() == key else ("close" if float(p.fond) >= CLOSE else "early")]
	var i := randi() % pool.size()
	if i == int(p.said):
		i = (i + 1) % pool.size()
	p.said = i
	return pool[i]


## The keepsakes, as items. RomanceOutpost calls this before the bag is shown.
static func register_items() -> void:
	var items := {}
	for id: StringName in Suitors.ITEMS:
		var d: Dictionary = Suitors.ITEMS[id].duplicate(true)
		if d.has("icon_like"):
			d["icon"] = LootCatalog.icon_path(d.icon_like)
			d.erase("icon_like")
		items[id] = d
	PlayerData.register_items(items)


## Every line in the four files somebody says out loud: [roster key, words].
## tools/voices/dump_lines.gd reads this.
static func spoken() -> Array:
	var out := []
	for key: String in LINES:
		var L: Script = LINES[key]
		for s: Dictionary in L.SCENES:
			if s.has("note"):
				out.append([key, s.note])
			_gather(s.do, out)
		for pool: Array in L.CHAT.values():
			for t: String in pool:
				out.append([key, t])
		for t: String in L.NEWS.values() + L.GIFT.values() + L.HOME + L.BARK + L.BARK_LOVE + [L.THANKS, L.HEARD]:
			out.append([key, t])
		for words: Variant in L.ORDER.values() + L.SHOP.values():
			for t: String in (words if words is Array else [words]):
				out.append([key, t])
		_gather(L.LATE, out)
		_gather(L.PART, out)
		for e: Array in L.EVENINGS:
			_gather(e, out)
	return out


static func _gather(steps: Array, out: Array) -> void:
	for st: Variant in steps:
		if st is Array:
			if st[0] != "":
				out.append([st[0], st[1]])
			continue
		if st.has("ask"):
			if st.ask[0] != "":
				out.append([st.ask[0], st.ask[1]])
			for p: Array in st.picks:
				if not p[1].get("act", false):
					out.append(["lily", p[0]])
				_gather(p[2], out)
		if st.has("if"):
			_gather(st.then, out)
			_gather(st.get("else", []), out)
