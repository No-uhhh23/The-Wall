class_name Chronicle
extends RefCounted
## The Chronicle: what the genre's players love most about coming home.
##   * Homecoming: walk back through a gate alive and a card tallies the trip
##     (time out, what you felled, every new thing in your pack and what it is
##     worth, records broken, your homecoming streak).
##   * The Ledger: lifetime numbers (crossings, returns, deaths, kills, gold
##     hauled, leagues walked, best haul ...).
##   * Deeds: feats that each grant a title you can wear (shown in the menu
##     under your name). Unlocking one shows a small banner.
## Everything lives in SaveGame.extra["chronicle"]:
##   {stats: {key: number}, deeds: {id: unix}, title: id, trips: [last 12],
##    gates: [spawn ids crossed], felled: {species: n}}
## The open trip is a static var only, so quitting beyond the Wall never
## counts as a homecoming. Plugged in by Essentials (attach()).

const KEY := "chronicle"
const MAX_TRIPS := 12

## id -> [name, how to earn it, title granted ("" = none)]
const DEEDS := {
	"first_cross": ["Through the Stone", "Cross the Wall for the first time.", "Wall-Crosser"],
	"home_alive": ["Home Again", "Come back through a gate alive.", "Survivor"],
	"home_10": ["Old Hand", "Come home alive ten times.", "Old Hand"],
	"home_50": ["The Wall Knows You", "Come home alive fifty times.", "Gatewise"],
	"streak_3": ["Three for Three", "Come home alive three trips in a row.", ""],
	"streak_10": ["Unbroken", "Come home alive ten trips in a row.", "the Unbroken"],
	"heron": ["The Heron Flies", "Raise the last of Aster's sky-ships.", "Sky-Captain"],
	"five_crowns": ["Five Crowns", "Read the doors of all five royal barrows.", ""],
	"first_blood": ["First Blood", "Fell your first creature beyond the Wall.", ""],
	"kills_100": ["Hundred Felled", "Fell a hundred creatures.", "Beastbane"],
	"kills_500": ["Thinning the Wilds", "Fell five hundred creatures.", "Wildsbane"],
	"elite": ["Not So Fierce", "Fell a creature of note (an elite).", ""],
	"boss": ["Crownbreaker", "Fell a boss.", "Giantsbane"],
	"boss_5": ["Bane of Crowns", "Fell five bosses.", "Bane of Crowns"],
	"species_25": ["Specialist", "Fell twenty-five of one kind of creature.", "the Specialist"],
	"duel_win": ["Steel at Dawn", "Win a duel.", "Duelist"],
	"duel_10": ["Ring Champion", "Win ten duels.", "Champion of the Ring"],
	"reclaim": ["What Was Mine", "Get back what was taken from you.", "Grudge-Settler"],
	"haul_100": ["Worth the Walk", "Bring home a haul worth 100 gold.", ""],
	"haul_500": ["Heavy Pack", "Bring home a haul worth 500 gold.", "Packmule"],
	"haul_2000": ["A King's Ransom", "Bring home a haul worth 2,000 gold.", "Wall-Baron"],
	"legendary": ["Touched by Luck", "Bring home a legendary find.", "the Lucky"],
	"by_a_thread": ["By a Thread", "Come home with less than a sixth of your health.", "Close Shave"],
	"long_trip": ["The Long Way Round", "Stay out 25 minutes and still come home.", "Long Walker"],
	"sightseer": ["Just Looking", "Come home with nothing new at all.", "Sightseer"],
	"gates_4": ["Wayfarer", "Cross through four different gates.", "Wayfarer"],
	"gates_16": ["Keeper of Gates", "Cross through all sixteen gates.", "Keeper of Gates"],
	"walk_10k": ["Long Road", "Walk ten kilometres beyond the Wall.", "Roadworn"],
	"died_5": ["Moonwell Regular", "Be given back by the Moonwell five times.", "Twice-Born"],
	"last_words": ["Keeper of Last Words", "Read twenty-five slates left by the fallen.", "Rememberer"],
	"bones": ["Bones Don't Lie", "Win ten games of Wallbones at The Ledge.", "Bonecaller"],
	"level_10": ["Seasoned", "Reach level 10.", ""],
	"level_25": ["Veteran", "Reach level 25.", "Veteran"],
	"town_stillreed": ["Sixty-One Years", "Answer the thing under the water at Stillreed.", "the Soft-Spoken"],
	"town_candlewake": ["Nod to the Flame", "See Candlewake through its last inch.", "Wakefriend"],
	"town_nevertide": ["When We Sail", "Help Nevertide make up its mind.", "Supernumerary, Paid"],
}

## What the Ledger shows, in order: [stat key, label, kind]
const LEDGER := [
	["crossings", "Crossings", "n"], ["homecomings", "Homecomings", "n"],
	["deaths", "Fallen beyond the Wall", "n"], ["best_streak", "Longest homecoming streak", "n"],
	["kills", "Creatures felled", "n"], ["elites", "Elites felled", "n"],
	["bosses", "Bosses felled", "n"], ["people", "People bested", "n"],
	["duels_won", "Duels won", "n"], ["duels_lost", "Duels lost", "n"],
	["hauled_value", "Worth brought home", "gold"], ["best_haul", "Best single haul", "gold"],
	["items_hauled", "Finds brought home", "n"], ["lost_value", "Worth left where you fell", "gold"],
	["notes_read", "Slates of the fallen read", "n"], ["dice_won", "Gold won at Wallbones", "gold"],
	["walked", "Walked beyond the Wall", "km"], ["time_out", "Time spent beyond the Wall", "time"],
]

## The trip in progress (beyond only). Empty = none.
static var trip: Dictionary = {}
## Deeds earned since the last homecoming card (shown on it).
static var fresh_deeds: Array = []
## Card waiting for the outpost to load: the finished trip.
static var pending_card: Dictionary = {}



# --- Data -------------------------------------------------------------------

static func data() -> Dictionary:
	var d = SaveGame.extra.get(KEY)
	if not d is Dictionary:
		d = {}
		SaveGame.extra[KEY] = d
	for k in ["stats", "deeds", "felled"]:
		if not d.get(k) is Dictionary:
			d[k] = {}
	for k in ["trips", "gates"]:
		if not d.get(k) is Array:
			d[k] = []
	if not d.has("title"):
		d["title"] = ""
	return d


static func stat(key: String) -> float:
	return float(data().stats.get(key, 0))


static func add(key: String, amount: float = 1.0) -> void:
	var s: Dictionary = data().stats
	s[key] = float(s.get(key, 0)) + amount


static func set_max(key: String, value: float) -> bool:
	var s: Dictionary = data().stats
	if value > float(s.get(key, 0)):
		s[key] = value
		return true
	return false


static func has_deed(id: String) -> bool:
	return data().deeds.has(id)


static func deed_count() -> int:
	return data().deeds.size()


## Grants a deed once. Returns true the first time.
static func award(id: String) -> bool:
	if not DEEDS.has(id) or has_deed(id):
		return false
	data().deeds[id] = Time.get_unix_time_from_system()
	fresh_deeds.append(id)
	var d: Array = DEEDS[id]
	Notices.after_fight("%s. %s%s" % [d[0], d[1], "\nTitle earned: %s." % d[2] if d[2] != "" else ""], 4.2, "Deed earned", &"coin")
	return true


static func title_text() -> String:
	var id: String = data().get("title", "")
	if id != "" and has_deed(id) and DEEDS.has(id):
		return DEEDS[id][2]
	return ""


static func wear_title(id: String) -> void:
	if id == "" or (has_deed(id) and DEEDS[id][2] != ""):
		data()["title"] = id


static func format_stat(value: float, kind: String) -> String:
	match kind:
		"gold":
			return "%s gold" % _thousands(int(value))
		"km":
			return "%.1f km" % (value / 1000.0)
		"time":
			var m := int(value) / 60
			return "%dh %02dm" % [m / 60, m % 60] if m >= 60 else "%d min" % m
	return _thousands(int(value))


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# --- Plugging in ------------------------------------------------------------

## Called by Essentials when a play scene is ready.
static func attach(scene: Node, player: Node3D, beyond: bool) -> void:
	data()
	var watch: Node = load("res://scripts/chronicle/chronicle_watch.gd").new()
	watch.name = "ChronicleWatch"
	watch.set("player", player)
	watch.set("beyond", beyond)
	scene.add_child(watch)
	if beyond:
		start_trip(String(BeyondTravel.last_spawn))
		var notes: Node = load("res://scripts/chronicle/fallen_notes.gd").new()
		notes.set("scene", scene)
		scene.add_child(notes)
	else:
		end_trip_home()
		var table: Node = load("res://scripts/chronicle/wallbones_table.gd").new()
		table.set("scene", scene)
		scene.add_child(table)
		if not pending_card.is_empty():
			var card: Node = load("res://scripts/chronicle/homecoming_card.gd").new()
			card.name = "HomecomingCard"
			card.set("trip", pending_card)
			scene.add_child(card)
			pending_card = {}
	check_levels()


# --- Trips ------------------------------------------------------------------

## What you hold right now: id -> count (bag and worn gear).
static func holdings() -> Dictionary:
	var h := {}
	for e in PlayerData.bag:
		h[e.id] = int(h.get(e.id, 0)) + int(e.count)
	for s in PlayerData.equipment:
		var id = PlayerData.equipment[s]
		if id != null and String(id) != "":
			h[id] = int(h.get(id, 0)) + 1
	for worn: Dictionary in PlayerData.weapon_sets:
		for id in worn.values():
			h[id] = int(h.get(id, 0)) + 1
	return h


static func start_trip(gate: String) -> void:
	if not trip.is_empty():
		return   # a second beyond scene in one trip (should not happen)
	fresh_deeds.clear()
	trip = {
		"gate": gate, "start_msec": Combat.now_msec(), "start_hold": holdings(),
		"start_gold": PlayerData.gold, "kills": 0, "felled": {}, "bosses": [],
		"walked": 0.0, "health": 1.0, "dead": false,
	}
	add("crossings")
	award("first_cross")
	var gates: Array = data().gates
	if gate != "" and not gates.has(gate):
		gates.append(gate)
	if gates.size() >= 4:
		award("gates_4")
	if gates.size() >= BeyondTravel.SPAWNS.size():
		award("gates_16")


static func note_kill(victim: Node) -> void:
	add("kills")
	award("first_blood")
	if stat("kills") >= 100:
		award("kills_100")
	if stat("kills") >= 500:
		award("kills_500")
	var species := String(CombatDepth.species_of(victim))
	if species != "":
		var f: Dictionary = data().felled
		f[species] = int(f.get(species, 0)) + 1
		if int(f[species]) >= 25:
			award("species_25")
	var boss: bool = victim.get("is_boss") == true
	if boss:
		add("bosses")
		award("boss")
		if stat("bosses") >= 5:
			award("boss_5")
	elif String(victim.get("elite") if victim.get("elite") != null else "") != "":
		add("elites")
		award("elite")
	if trip.is_empty():
		return
	trip.kills = int(trip.kills) + 1
	var name := Combat.display_name_of(victim)
	trip.felled[name] = int(trip.felled.get(name, 0)) + 1
	if boss:
		trip.bosses.append(name)


## You fell beyond the Wall: the trip ends with nothing brought home.
static func note_death() -> void:
	if trip.is_empty() or trip.dead:
		return
	trip.dead = true
	add("deaths")
	if stat("deaths") >= 5:
		award("died_5")
	data().stats["streak"] = 0
	var secs := (Combat.now_msec() - int(trip.start_msec)) / 1000.0
	add("time_out", secs)
	_remember({"gate": trip.gate, "secs": secs, "kills": trip.kills, "value": 0, "dead": true,
			"unix": Time.get_unix_time_from_system()})


## Your pack hit the ground where you fell: count what was in it.
static func note_pack_dropped(items: Array, gold: int) -> void:
	var v := gold
	for it in items:
		if it is Dictionary:
			v += int(it.get("value", PlayerData.item(StringName(str(it.get("id", "")))).get("value", 0))) * maxi(int(it.get("count", 1)), 1)
	add("lost_value", v)


## Called as the outpost loads: closes an open trip as a homecoming.
static func end_trip_home() -> void:
	if trip.is_empty():
		return
	var t := trip
	trip = {}
	if t.dead:
		return
	var secs := (Combat.now_msec() - int(t.start_msec)) / 1000.0
	var start: Dictionary = t.start_hold
	var now := holdings()
	var found: Array = []   # [{id, name, count, value, rarity}]
	var value := 0
	var n_items := 0
	for id in now:
		var gained := int(now[id]) - int(start.get(id, 0))
		if gained <= 0:
			continue
		var it := PlayerData.item(id)
		if it.kind == "ammo":      # bought on the way, not a find
			continue
		var v := int(it.get("value", 0))
		found.append({"id": id, "name": String(it.get("name", String(id))), "count": gained,
				"value": v * gained, "rarity": String(it.get("rarity", "common"))})
		value += v * gained
		n_items += gained
	found.sort_custom(func(a, b): return a.value > b.value)
	var gold := maxi(PlayerData.gold - int(t.start_gold), 0)
	value += gold
	var s: Dictionary = data().stats
	var record := value > 0 and value > float(s.get("best_haul", 0))
	add("homecomings")
	add("time_out", secs)
	add("hauled_value", value)
	add("items_hauled", n_items)
	s["streak"] = int(s.get("streak", 0)) + 1
	set_max("best_streak", s.streak)
	set_max("best_haul", value)
	award("home_alive")
	if stat("homecomings") >= 10: award("home_10")
	if stat("homecomings") >= 50: award("home_50")
	if int(s.streak) >= 3: award("streak_3")
	if int(s.streak) >= 10: award("streak_10")
	if value >= 100: award("haul_100")
	if value >= 500: award("haul_500")
	if value >= 2000: award("haul_2000")
	if secs >= 25 * 60: award("long_trip")
	if float(t.health) < 1.0 / 6.0: award("by_a_thread")
	if value == 0 and n_items == 0: award("sightseer")
	for f in found:
		if f.rarity == "legendary":
			award("legendary")
	_remember({"gate": t.gate, "secs": secs, "kills": t.kills, "value": value, "dead": false,
			"unix": Time.get_unix_time_from_system()})
	pending_card = {
		"gate": t.gate, "secs": secs, "kills": t.kills, "felled": t.felled, "bosses": t.bosses,
		"found": found, "gold": gold, "value": value, "record": record, "streak": int(s.streak),
		"walked": t.walked, "deeds": fresh_deeds.duplicate(),
	}
	fresh_deeds.clear()


static func _remember(entry: Dictionary) -> void:
	var trips: Array = data().trips
	trips.push_front(entry)
	while trips.size() > MAX_TRIPS:
		trips.pop_back()


static func check_levels() -> void:
	if PlayerData.level >= 10:
		award("level_10")
	if PlayerData.level >= 25:
		award("level_25")


static func gate_title(gate: String) -> String:
	if BeyondTravel.SPAWNS.has(StringName(gate)):
		return BeyondTravel.SPAWNS[StringName(gate)].title
	return "the Wall"
