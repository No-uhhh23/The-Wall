extends Node
## Autoload "People": how everyone in the outpost feels about you and about
## each other, and what they do about it.
##
## The "native AI" is small and runs entirely offline:
##   * Each person has traits (PeopleRoster): courage, greed, honour, warmth,
##     temper, humour. Everything you do is a tagged event ("mercy",
##     "ruthless", "generous", "coin", ...). TAG_WEIGHTS turns traits into a
##     reaction, so the same act pleases Grenn and appals Ottoline.
##   * Affinity toward you (-100..100) moves with those reactions, with
##     personal scenes and quarrels (PeopleLines.SCENES / DISPUTES), gifts,
##     raids together, and main questline choices (Journey.story_choice).
##   * Feelings ripple: when you please or anger someone, their friends move
##     the same way and their rivals the other way. Siding with one person in
##     a feud makes enemies of the other and their friends.
##   * They remember: the last things you did that they cared about, which
##     they bring up when you talk (PeopleMind).
##   * Mood changes day to day; some days they are away on their own runs.
##   * Friends (affinity >= 25) will cross the Wall with you (PeopleBeyond),
##     sworn friends (>= 60) come running when you are in trouble out there.
##     Foes (<= -30) ambush you beyond the Wall, and greedy foes rob your
##     stash or bag while you sleep. Either way the outpost law applies:
##     challenge them to a duel (G) to win your things back.
##   * A greedy companion who doesn't love you enough may take your pack
##     when you fall. A loyal one carries it home for you.
##
## API for other systems (guard with get_node_or_null("/root/People")):
##   People.affinity(key) -> int          People.tier(key) -> StringName
##   People.is_friend(key) / is_foe(key)  People.change(key, amount, tag)
##   People.reputation(tag, strength)     everyone reacts by their traits
##   signal bond_changed(key, value), tier_changed(key, old, new), party_changed
## Keys: PeopleRoster.keys() (12 regulars + story cast: odric, ilsabet,
## quillon, maren, hask, ilse, aurel, vesper).
##
## Saved in SaveGame.extra["people"].

signal bond_changed(key: String, value: int)
signal tier_changed(key: String, old_tier: StringName, new_tier: StringName)
signal party_changed
signal notice(text: String)

const MAIN_SCENE := "res://scenes/main.tscn"
const BEYOND_SCENE := "res://scenes/beyond/beyond.tscn"
const MAX_PARTY := 2
const LongSleep := preload("res://scripts/story/long_sleep.gd")
const JOIN_AT := 25          # affinity needed to cross the Wall with you
const SWORN_AT := 60
const FOE_AT := -30

## How traits shape a reaction to each kind of deed. +1 trait weight means
## people high in that trait like it, -1 means they dislike it.
const TAG_WEIGHTS := {
	"brave": {"courage": 1.0, "honor": 0.3},
	"coward": {"courage": -1.0, "temper": -0.3},
	"mercy": {"warmth": 0.8, "honor": 0.6, "temper": -0.4, "greed": -0.3},
	"ruthless": {"warmth": -0.9, "honor": -0.8, "greed": 0.4, "temper": 0.3},
	"generous": {"warmth": 0.7, "greed": 0.5},
	"stingy": {"greed": 0.3, "warmth": -0.6, "honor": -0.2},
	"honor_duel": {"honor": 0.8, "courage": 0.5},
	"robbed": {"greed": 0.8, "honor": -0.9, "warmth": -0.4},
	"robbed_friend": {"honor": -1.0, "warmth": -1.0, "greed": -0.2},
	"law": {"honor": 0.9, "greed": -0.4},
	"rule_bent": {"honor": -0.8, "greed": 0.5, "humor": 0.3},
	"faith": {"honor": 0.5, "warmth": 0.4, "greed": -0.5},
	"coin": {"greed": 0.9, "honor": -0.3},
	"grave_robbing": {"greed": 0.6, "honor": -0.7, "warmth": -0.3},
	"clever": {"humor": 0.4, "greed": 0.2, "temper": -0.3},
	"preachy": {"honor": 0.3, "humor": -0.7, "greed": -0.3},
	"fun": {"humor": 1.0, "warmth": 0.3, "temper": -0.2},
	"strength": {"courage": 0.7, "temper": 0.4},
	"flattery": {"warmth": 0.2},
	"quiet": {"humor": -0.4},
	"reckless": {"courage": 0.4, "honor": -0.2},
}

## Affinity tiers, from the bottom up.
const TIERS := [
	[-60, &"nemesis"], [-30, &"foe"], [-10, &"wary"], [10, &"neutral"],
	[25, &"friendly"], [60, &"friend"], [101, &"sworn"],
]
const TIER_NAMES := {
	&"nemesis": "Nemesis", &"foe": "Foe", &"wary": "Wary", &"neutral": "Neutral",
	&"friendly": "Friendly", &"friend": "Friend", &"sworn": "Sworn friend",
}

var aff: Dictionary = {}          # key -> float, toward you
var rel: Dictionary = {}          # "a|b" -> float, a toward b (starts from the roster)
var memory: Dictionary = {}       # key -> [{tag, delta, day}] newest first
var talks: Dictionary = {}        # key -> times chatted
var scenes_done: Dictionary = {}  # scene id -> option picked
var party: Array = []             # keys crossing the Wall with you
var away: Dictionary = {}         # key -> day they come back
var mood: Dictionary = {}         # key -> -1..1, rerolled daily
var held_packs: Dictionary = {}   # key -> {items, gold}: your pack, kept safe by a friend
var thefts: Array = []            # [{thief, items, gold}]: what foes took (re-armed as grudges on load)
var flags: Dictionary = {}
var last_gift_day: Dictionary = {}

var voice: PeopleVoice
var _loaded_for := -1
var _dead_adventurers: Dictionary = {}   # display name -> true (packs from people, not monsters)
var _last_raid := {}                     # filled by PeopleBeyond for the share-the-haul talk


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	voice = PeopleVoice.new()
	voice.name = "Voice"
	add_child(voice)
	get_tree().node_added.connect(_on_node_added)
	_connect_events.call_deferred()


func _connect_events() -> void:
	var ev = Combat.events
	ev.killed.connect(_on_killed)
	ev.loot_taken.connect(_on_loot_taken)
	ev.duel_ended.connect(_on_duel_ended)
	var clock := get_node_or_null("/root/GameClock")
	if clock:
		clock.day_changed.connect(_on_new_day)
		clock.slept.connect(_on_slept)
	var journey := get_node_or_null("/root/Journey")
	if journey and journey.has_signal("story_choice"):
		journey.connect("story_choice", _on_story_choice)


# ------------------------------------------------------------------ reading

func affinity(key: String) -> int:
	_ensure()
	return roundi(float(aff.get(key, 0.0)))


func tier(key: String) -> StringName:
	return tier_for(affinity(key))


static func tier_for(v: int) -> StringName:
	for t in TIERS:
		if v < t[0]:
			return t[1]
	return &"sworn"


## Five buckets the dialogue uses.
func bucket(key: String) -> String:
	match tier(key):
		&"nemesis", &"foe": return "foe"
		&"wary": return "wary"
		&"neutral": return "neutral"
		&"friendly": return "friendly"
	return "friend"


func is_friend(key: String) -> bool:
	return affinity(key) >= JOIN_AT


func is_foe(key: String) -> bool:
	return affinity(key) <= FOE_AT


func tier_name(key: String) -> String:
	return TIER_NAMES.get(tier(key), "")


## How `a` feels about `b` (-100..100). Starts from the roster's friends and rivals.
func opinion(a: String, b: String) -> float:
	var k := a + "|" + b
	if rel.has(k):
		return rel[k]
	var i := PeopleRoster.info(a)
	if i.get("rivals", {}).has(b):
		return -55.0
	return float(i.get("friends", {}).get(b, 0.0))


func set_opinion(a: String, b: String, v: float) -> void:
	rel[a + "|" + b] = clampf(v, -100.0, 100.0)


func are_rivals(a: String, b: String) -> bool:
	return opinion(a, b) <= -30.0 or opinion(b, a) <= -30.0


## The last thing `key` remembers about you, or {}.
func last_memory(key: String) -> Dictionary:
	var m: Array = memory.get(key, [])
	return m[0] if not m.is_empty() else {}


func is_away(key: String) -> bool:
	if LongSleep.asleep(key):
		return true   # lying at the Shrine (scripts/story/long_sleep.gd)
	return int(away.get(key, -1)) > WorldTime.day() and not SideQuests.needs(key)   # quest people stay reachable


func in_party(key: String) -> bool:
	return party.has(key)


# ------------------------------------------------------------------ changing

## Moves how `key` feels about you. Ripples to their friends and rivals
## (unless ripple is false). tag = what it was about, for their memory.
func change(key: String, amount: float, tag := "", ripple := true) -> void:
	_ensure()
	if not PeopleRoster.has(key) or is_zero_approx(amount):
		return
	var touched := {key: tier(key)}
	_apply(key, amount, tag)
	if ripple and absf(amount) >= 3.0:
		for o in PeopleRoster.keys():
			if o == key:
				continue
			var r := opinion(o, key)
			if absf(r) < 20.0:
				continue
			# Friends of theirs move with them, rivals against.
			var d := amount * 0.3 * clampf(r / 55.0, -1.2, 1.2)
			if absf(d) >= 0.5:
				touched[o] = tier(o)
				_apply(o, d, "sided_with" if (d > 0 and r < 0) else ("sided_against" if d < 0 and r > 0 else ""))
	for k in touched:
		_check_tier(k, touched[k])
	_store()


func _apply(key: String, amount: float, tag: String) -> void:
	var v := clampf(float(aff.get(key, 0.0)) + amount, -100.0, 100.0)
	aff[key] = v
	if tag != "" and absf(amount) >= 2.0:
		var m: Array = memory.get(key, [])
		m.push_front({"tag": tag, "delta": roundi(amount), "day": WorldTime.day()})
		if m.size() > 8:
			m.resize(8)
		memory[key] = m
	bond_changed.emit(key, roundi(v))


func _check_tier(key: String, old: StringName) -> void:
	var now := tier(key)
	if now == old:
		return
	tier_changed.emit(key, old, now)
	_sync_friend_list(key)
	if not PeopleRoster.is_regular(key):
		return
	var up := tier_rank(now) > tier_rank(old)
	var table: Dictionary = PeopleLines.TIER_UP if up else PeopleLines.TIER_DOWN
	if table.has(String(now)):
		notice.emit(String(table[String(now)]).format({"name": PeopleRoster.short(key)}))
	# A companion who stops liking you leaves the party (beyond the Wall,
	# PeopleBeyond may have them turn on you instead).
	if in_party(key) and affinity(key) < 0:
		party.erase(key)
		party_changed.emit()


static func tier_rank(t: StringName) -> int:
	for i in TIERS.size():
		if TIERS[i][1] == t:
			return i
	return 3


## Something you did that people hear about. Everyone reacts by their own
## traits; `witnesses` (keys who saw it) react fully, the rest at 40%.
func reputation(tag: String, strength := 5.0, witnesses: Array = []) -> void:
	_ensure()
	var touched := {}
	for k in PeopleRoster.keys():
		var r := reaction(k, tag)
		if absf(r) < 0.05:
			continue
		var d := strength * r * (1.0 if witnesses.has(k) else 0.4)
		if absf(d) < 0.3:
			continue
		touched[k] = tier(k)
		_apply(k, d, tag if absf(d) >= 2.0 else "")
	for k in touched:
		_check_tier(k, touched[k])
	_store()


## -1.5..1.5: how much `key` likes deeds of this kind.
func reaction(key: String, tag: String) -> float:
	var i := PeopleRoster.info(key)
	var r := 0.0
	for t in TAG_WEIGHTS.get(tag, {}):
		r += TAG_WEIGHTS[tag][t] * (PeopleRoster.trait_of(key, t) - 0.5) * 2.0
	if i.get("likes", []).has(tag):
		r += 0.8
	if i.get("dislikes", []).has(tag):
		r -= 0.8
	return clampf(r, -1.5, 1.5)


## Feelings between two people move too (quarrels, betrayals).
func shift_opinion(a: String, b: String, amount: float, both_ways := true) -> void:
	set_opinion(a, b, opinion(a, b) + amount)
	if both_ways:
		set_opinion(b, a, opinion(b, a) + amount)


# ------------------------------------------------------------------ party

## Asks `key` to cross with you. Returns "" if they said yes, else the reason
## line (already in their words).
func ask_to_join(key: String) -> String:
	var L := PeopleLines.INVITE
	if not PeopleRoster.is_regular(key):
		return L.not_enough[0]
	if in_party(key):
		return ""
	if affinity(key) < JOIN_AT:
		return L.not_enough.pick_random()
	if party.size() >= MAX_PARTY:
		return L.full
	for p in party:
		if are_rivals(key, p):
			return String(L.rival).format({"other": PeopleRoster.short(p), "you": "friend"})
	if WorldTime.is_night() and PeopleRoster.trait_of(key, "courage") < 0.4 and affinity(key) < SWORN_AT:
		return L.night
	if is_away(key):
		return L.away
	party.append(key)
	party_changed.emit()
	_store()
	return ""


func leave_party(key: String) -> void:
	if party.has(key):
		party.erase(key)
		party_changed.emit()
		_store()


## Would `key` betray you right now if the chance came (your pack on the
## ground, you weak)? A small utility score: greed and temper push toward it,
## honour, warmth and how much they like you push away.
func betrayal_chance(key: String) -> float:
	var g := PeopleRoster.trait_of(key, "greed")
	var h := PeopleRoster.trait_of(key, "honor")
	var w := PeopleRoster.trait_of(key, "warmth")
	var a := affinity(key) / 100.0
	# Tuned in the economy pass: greedy, hot-tempered people are a real risk
	# when they only just like you (Grenn ~55 %, Kes ~35 %, Mordecai ~25 %)
	# and much less once sworn; honourable people never turn on a friend.
	var s := 0.08 + g * 0.75 + PeopleRoster.trait_of(key, "temper") * 0.12 - h * 0.45 - w * 0.12 - a * 1.0
	return clampf(s, 0.0, 0.85)


# ------------------------------------------------------------------ scenes

## The personal scenes and quarrels `key` has waiting for you right now.
func scenes_for(key: String) -> Array:
	var out: Array = []
	for id in PeopleLines.SCENES:
		var s: Dictionary = PeopleLines.SCENES[id]
		if s.who != key or scenes_done.has(id):
			continue
		var need: Dictionary = s.get("need", {})
		if int(talks.get(key, 0)) < int(need.get("talks", 0)):
			continue
		if affinity(key) < int(need.get("min", -101)):
			continue
		if need.has("after") and not scenes_done.has(need.after):
			continue
		if need.has("rivals") and not are_rivals(need.rivals[0], need.rivals[1]):
			continue   # they have made it up since
		if need.has("before") and SideQuests.state(need.before).get("state", "") == "done":
			continue
		out.append(id)
	return out


## Quarrels that involve `key` and can be settled now (both have met you, and
## they haven't made it up since, as some side quests let them).
func disputes_for(key: String) -> Array:
	var out: Array = []
	for id in PeopleLines.DISPUTES:
		var d: Dictionary = PeopleLines.DISPUTES[id]
		if scenes_done.has(id) or not (d.a == key or d.b == key) or not are_rivals(d.a, d.b):
			continue
		if int(talks.get(d.a, 0)) >= 1 and int(talks.get(d.b, 0)) >= 1:
			out.append(id)
	return out


## Applies the effects of a scene option. Returns the reply lines with
## speakers filled in.
func resolve_scene(id: String, pick: int) -> Array:
	var s: Dictionary = PeopleLines.SCENES[id]
	var opt: Dictionary = s.options[pick]
	scenes_done[id] = pick
	var who: String = s.who
	if opt.has("gold"):
		if int(opt.gold) > 0:
			PlayerData.add_gold(int(opt.gold))
		else:
			PlayerData.spend_gold(-int(opt.gold))
	var tags: Array = opt.get("tags", [])
	for tag in tags:
		reputation(tag, 3.0, [who])
	var main_tag: String = tags[0] if not tags.is_empty() else ""
	var fx: Dictionary = opt.get("fx", {})
	for k in fx:
		var key := who if k == "@" else String(k)
		change(key, float(fx[k]), main_tag if k == "@" else ("sided_with" if float(fx[k]) > 0 else "sided_against"), k == "@")
	if opt.has("flag"):
		flags[opt.flag] = true
	_store()
	return _fill(opt.get("reply", []), {"@": PeopleRoster.short(who)})


## A quarrel ruled on. side: "a", "b" or "peace". Returns reply lines.
func resolve_dispute(id: String, side: String, gold := 0) -> Array:
	var d: Dictionary = PeopleLines.DISPUTES[id]
	scenes_done[id] = side
	var a: String = d.a
	var b: String = d.b
	var R := PeopleLines.DISPUTE_REPLY
	var out: Array = []
	if gold < 0:
		PlayerData.spend_gold(-gold)
	if side == "peace":
		# Warm, honourable people like a peacemaker; hot tempers resent it.
		for k in [a, b]:
			var r := PeopleRoster.trait_of(k, "warmth") * 0.6 + PeopleRoster.trait_of(k, "honor") * 0.4 - PeopleRoster.trait_of(k, "temper") * 0.7
			var amount := 10.0 * r
			change(k, amount, "mercy", false)
			out.append([PeopleRoster.short(k), (R.peace_ok if amount >= 0 else R.peace_bad).pick_random()])
		shift_opinion(a, b, 15.0)
		reputation("mercy", 2.0)
	else:
		var win := a if side == "a" else b
		var lose := b if side == "a" else a
		change(win, 16.0, "sided_with")
		change(lose, -22.0, "sided_against")
		shift_opinion(a, b, -10.0)
		out.append([PeopleRoster.short(win), R.won.pick_random()])
		out.append([PeopleRoster.short(lose), R.lost.pick_random()])
	_store()
	return out


func _fill(lines: Array, who: Dictionary) -> Array:
	var out: Array = []
	for l in lines:
		out.append([who.get(l[0], l[0]), l[1]])
	return out


## A gift from your bag. Returns their reaction line.
func give_gift(key: String, bag_index: int) -> String:
	if bag_index < 0 or bag_index >= PlayerData.bag.size():
		return ""
	var e: Dictionary = PlayerData.bag[bag_index]
	var it := PlayerData.item(e.id)
	var value := int(it.get("value", 5))
	PlayerData.remove_item(e.id, 1)
	var g := PeopleRoster.trait_of(key, "greed")
	var w := PeopleRoster.trait_of(key, "warmth")
	var repeat := int(last_gift_day.get(key, -10)) == WorldTime.day()
	# Worth matters: bread is a nod (~2), a good pelt a real gesture (~6),
	# a relic about as much as a gift can do (cap 18).
	var amount := (sqrt(float(value)) * (0.6 + g) * 1.2 + w * 1.5) * (0.4 if repeat else 1.0)
	last_gift_day[key] = WorldTime.day()
	change(key, minf(amount, 18.0), "gift")
	if value >= 60:
		return "For me? This is worth a fortune. I... thank you."
	if amount >= 6.0:
		return "That's kind of you. I'll keep it close."
	return "Oh. Thanks. I suppose." if g > 0.6 else "That's sweet. Thank you."


## Pay a foe to call it even. Returns the price (0 = they won't).
func peace_price(key: String) -> int:
	var a := affinity(key)
	if a > FOE_AT:
		return 0
	# Scales with your level so peace stays a real price as you grow rich.
	return int(round(-a * (1.0 + PeopleRoster.trait_of(key, "greed")) * 1.2 * (1.0 + 0.05 * PlayerData.level)))


func make_peace(key: String) -> bool:
	var price := peace_price(key)
	if price <= 0 or not PlayerData.spend_gold(price):
		return false
	aff[key] = -5.0
	_check_tier(key, &"foe")
	bond_changed.emit(key, -5)
	_store()
	return true


func note_talk(key: String) -> void:
	_ensure()
	talks[key] = int(talks.get(key, 0)) + 1
	_store()


# ------------------------------------------------------------------ events

func _on_story_choice(choice_id: StringName, pick: StringName, sway: Dictionary) -> void:
	_ensure()
	for k in sway:
		var ks := String(k)
		if ks.begins_with("#"):
			reputation(ks.substr(1), 4.0 * float(sway[k]))
		elif PeopleRoster.has(ks):
			change(ks, 8.0 * float(sway[k]), "faith" if float(sway[k]) > 0 else "sided_against")
	flags["story_" + String(choice_id)] = String(pick)
	_store()


func _on_killed(victim: Node, killer: Node) -> void:
	if victim == null or not is_instance_valid(victim):
		return
	if Combat.faction_of(victim) == &"player" and not Combat.is_local_player(victim):
		_dead_adventurers[Combat.display_name_of(victim)] = true
	if not Combat.is_local_player(killer):
		return
	if Combat.faction_of(victim) == &"monster":
		if bool(victim.get("is_boss")):
			reputation("brave", 3.0, party)
		return
	if Combat.is_local_player(victim) or Combat.in_safe_zone(victim):
		return
	var key := PeopleRoster.key_for_name(Combat.display_name_of(victim))
	if key != "" and PeopleRoster.is_regular(key):
		change(key, -45.0, "betrayed")
		reputation("robbed_friend", 4.0)
	elif victim.has_meta("attacked_player"):
		reputation("brave", 1.5, party)
	else:
		reputation("ruthless", 4.0, party)


func _on_loot_taken(bag: Node, taker: Node) -> void:
	if not Combat.is_local_player(taker) or bag == null:
		return
	var owner_name := str(bag.get("owner_name"))
	if bool(bag.get("dropped_by_local_player")) or not _dead_adventurers.has(owner_name):
		return
	var key := PeopleRoster.key_for_name(owner_name)
	if key != "" and PeopleRoster.is_regular(key):
		change(key, -30.0, "robbed_friend")
		reputation("robbed_friend", 3.0)
	else:
		reputation("robbed", 2.5, party)


func _on_duel_ended(winner: Node, loser: Node, d: Dictionary) -> void:
	var me: Node = winner if Combat.is_local_player(winner) else (loser if Combat.is_local_player(loser) else null)
	if me == null:
		return
	var other: Node = loser if me == winner else winner
	var key := PeopleRoster.key_for_name(Combat.display_name_of(other))
	var won := me == winner
	if key != "":
		# Honourable people respect a clean fight either way; proud, hot
		# tempers hate losing to you.
		var h := PeopleRoster.trait_of(key, "honor")
		var t := PeopleRoster.trait_of(key, "temper")
		var amount := (h * 8.0 - (t * 8.0 if won else 0.0)) - 2.0
		change(key, amount, "honor_duel", false)
		if d.get("reclaim", false) and won:
			change(key, -6.0, "", false)
			_settle_theft(Combat.display_name_of(other))
	reputation("honor_duel", 1.5 if won else 0.6)


func _settle_theft(thief_name: String) -> void:
	for t in thefts.duplicate():
		if t.thief == thief_name:
			thefts.erase(t)
	_store()


func _on_new_day(_day: int) -> void:
	_ensure()
	_roll_day()
	_store()


## A new day: moods, who's away on their own runs, feuds simmer.
func _roll_day() -> void:
	for k in PeopleRoster.REGULARS:
		var base := (PeopleRoster.trait_of(k, "warmth") - 0.5) * 0.6 + (PeopleRoster.trait_of(k, "humor") - 0.5) * 0.4
		mood[k] = clampf(base + randf_range(-0.55, 0.55), -1.0, 1.0)
		if not in_party(k) and not _has_open_theft(k) and not is_away(k):
			if randf() < 0.12 * PeopleRoster.trait_of(k, "courage") * 2.0:
				away[k] = WorldTime.day() + randi_range(1, 2)
	for pair in PeopleRoster.feuds():
		shift_opinion(pair[0], pair[1], -0.5)


func _has_open_theft(key: String) -> bool:
	var n := PeopleRoster.display(key)
	return thefts.any(func(t): return t.thief == n)


## While you sleep, greedy foes may help themselves. Returns the toast text
## (or "") so the outpost can show it when you wake.
func _on_slept() -> void:
	_ensure()
	var text := try_theft()
	if text != "":
		notice.emit(text)


func try_theft(force_key := "") -> String:
	var candidates: Array = []
	for k in PeopleRoster.REGULARS:
		if force_key != "" and k != force_key:
			continue
		if not is_foe(k) or is_away(k) or _has_open_theft(k):
			continue
		var g := PeopleRoster.trait_of(k, "greed")
		var chance := 0.15 + g * 0.35 + (0.2 if tier(k) == &"nemesis" else 0.0)
		if force_key != "" or (g >= 0.35 and randf() < chance):
			candidates.append(k)
	if candidates.is_empty():
		return ""
	var thief: String = candidates.pick_random()
	var took := _steal()
	if took.items.is_empty() and took.gold <= 0:
		return ""
	var tname := PeopleRoster.display(thief)
	thefts.append({"thief": tname, "items": took.items, "gold": took.gold})
	Combat.add_grudge(tname, took.items, took.gold)
	_store(true)
	var what: String = took.items[0].get("name", "something") if not took.items.is_empty() else "%d gold" % took.gold
	var line: String = PeopleLines.THEFT.pick_random()
	var fmt := {"thief": PeopleRoster.short(thief), "what": what, "What": what.substr(0, 1).to_upper() + what.substr(1)}
	return line.format(fmt) + "\n" + Controls.fill(PeopleLines.THEFT_HINT.format({"thief": PeopleRoster.short(thief)}))


## Takes the most valuable thing a thief could reach: from the stash first
## (it's not as safe as people think), then the bag, then gold.
func _steal() -> Dictionary:
	var out := {"items": [], "gold": 0}
	var best := -1
	var best_val := 0
	var stash_items: Array = Stash.items()
	for i in stash_items.size():
		var it := PlayerData.item(stash_items[i].id)
		if it.get("kind", "") == "quest":
			continue
		var v := int(it.get("value", 0))
		if v > best_val:
			best_val = v
			best = i
	if best >= 0:
		var e: Dictionary = stash_items[best]
		var it := PlayerData.item(e.id)
		out.items.append({"id": e.id, "count": 1, "name": it.get("name", str(e.id)), "value": best_val})
		e["count"] = int(e.get("count", 1)) - 1
		if int(e.count) <= 0:
			stash_items.remove_at(best)
		Stash._changed()
		return out
	for i in PlayerData.bag.size():
		var e: Dictionary = PlayerData.bag[i]
		var it := PlayerData.item(e.id)
		if it.get("kind", "") in ["loot", "relic", "map", "material"] and int(it.get("value", 0)) > best_val:
			best_val = int(it.get("value", 0))
			best = i
	if best >= 0:
		var e: Dictionary = PlayerData.bag[best]
		var it := PlayerData.item(e.id)
		out.items.append({"id": e.id, "count": 1, "name": it.get("name", str(e.id)), "value": best_val})
		PlayerData.remove_item(e.id, 1)
		return out
	var g := mini(PlayerData.gold, 10 + randi() % 25)
	if g > 0 and PlayerData.spend_gold(g):
		out.gold = g
	return out


# ------------------------------------------------------------------ friends list

func _sync_friend_list(key: String) -> void:
	if not PeopleRoster.is_regular(key):
		return
	var n := PeopleRoster.display(key)
	var i := PeopleRoster.info(key)
	var listed := PlayerData.friends.any(func(f): return f.name == n)
	if is_friend(key) and not listed:
		PlayerData.add_friend({"name": n, "class_id": i.cls, "level": int(i.get("level", 5)), "status": "outpost", "where": "", "regular": key})
	elif not is_friend(key) and listed:
		PlayerData.remove_friend(n)


# ------------------------------------------------------------------ save / load

## Loads (or starts) the bonds for the save slot in use.
func _ensure() -> void:
	var slot := SaveGame.created_unix
	if _loaded_for == slot:
		return
	_loaded_for = slot
	var d: Dictionary = SaveGame.extra.get("people", {})
	if d.is_empty() or int(d.get("slot", slot)) != slot:
		_fresh()
	else:
		_from_dict(d)


func _fresh() -> void:
	aff.clear()
	rel.clear()
	memory.clear()
	talks.clear()
	scenes_done.clear()
	party.clear()
	away.clear()
	held_packs.clear()
	thefts.clear()
	flags.clear()
	last_gift_day.clear()
	for k in PeopleRoster.keys():
		aff[k] = float(PeopleRoster.info(k).get("start", 0))
	_roll_day()
	away.clear()   # everyone's home on day one


func _from_dict(d: Dictionary) -> void:
	_fresh()
	for k in d.get("aff", {}):
		aff[k] = float(d.aff[k])
	rel = d.get("rel", {}).duplicate()
	memory = d.get("memory", {}).duplicate(true)
	talks = d.get("talks", {}).duplicate()
	scenes_done = d.get("scenes", {}).duplicate()
	party = d.get("party", []).duplicate()
	away = d.get("away", {}).duplicate()
	mood = d.get("mood", mood).duplicate()
	held_packs = d.get("held", {}).duplicate(true)
	thefts = d.get("thefts", []).duplicate(true)
	flags = d.get("flags", {}).duplicate()
	last_gift_day = d.get("gifts", {}).duplicate()
	# What foes stole can still be won back in a duel.
	for t in thefts:
		if Combat.grudge_against(t.thief).is_empty():
			Combat.grudges.append({"killer_name": t.thief, "items": t.items, "gold": t.gold, "msec": 0})


func to_dict() -> Dictionary:
	return {
		"slot": SaveGame.created_unix, "aff": aff.duplicate(), "rel": rel.duplicate(),
		"memory": memory.duplicate(true), "talks": talks.duplicate(), "scenes": scenes_done.duplicate(),
		"party": party.duplicate(), "away": away.duplicate(), "mood": mood.duplicate(),
		"held": held_packs.duplicate(true), "thefts": thefts.duplicate(true),
		"flags": flags.duplicate(), "gifts": last_gift_day.duplicate(),
	}


## Keeps SaveGame.extra up to date; to_disk writes the slot now.
func _store(to_disk := false) -> void:
	SaveGame.extra["people"] = to_dict()
	if to_disk and SaveGame.loaded:
		PlayerData.save(true)


func save_now() -> void:
	_store(true)


## Another character is about to be played: load its bonds now.
func forget() -> void:
	_loaded_for = -1
	_last_raid = {}
	_dead_adventurers.clear()
	_ensure()


## Starts over (tests, or a new journey made without the title screen).
func reset() -> void:
	_loaded_for = SaveGame.created_unix
	_fresh()
	_store()


# ------------------------------------------------------------------ scene plug-ins

func _on_node_added(node: Node) -> void:
	if node is DialogueBox:
		voice.watch(node)
		return
	if node.get_parent() != get_tree().root:
		return
	match node.scene_file_path:
		MAIN_SCENE:
			preload("res://scripts/ui/loading/load_pace.gd").done_signal(node).connect(_on_main_ready.bind(node), CONNECT_ONE_SHOT)
		BEYOND_SCENE:
			node.ready.connect(_on_beyond_ready.bind(node), CONNECT_ONE_SHOT)


func _on_main_ready(main: Node) -> void:
	_ensure()
	if "--no-people" in OS.get_cmdline_user_args():
		return
	await preload("res://scripts/ui/loading/load_pace.gd").rest("plug-in: people")
	if not is_instance_valid(main):
		return
	if preload("res://scripts/housing/apothecary_home.gd").lives_here():   # Lily's own story
		var ro := preload("res://scripts/romance/romance_outpost.gd").new()
		ro.people = self
		ro.came_back = not _last_raid.is_empty()
		main.add_child(ro)
	var po := PeopleOutpost.new()
	po.name = "PeopleOutpost"
	po.people = self
	main.add_child(po)


func _on_beyond_ready(beyond: Node) -> void:
	_ensure()
	if "--no-people" in OS.get_cmdline_user_args():
		return
	var pb := PeopleBeyond.new()
	pb.name = "PeopleBeyond"
	pb.people = self
	beyond.add_child(pb)
