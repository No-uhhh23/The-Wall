extends Node
## Autoload "Journey": the player's story so far.
##
## Owns the intro flow, the quest list and the first-night lodging rules, and
## plugs the right helpers into each scene as it loads, so nobody has to edit
## main.gd or beyond.gd for it:
##   * scenes/main.tscn   -> OutpostHosts (guide, innkeeper, assessor, bed,
##                           quest tracker) and, during the intro, IntroDirector
##                           (the cliff climb and the guided tour).
##   * scenes/beyond/...  -> BeyondSatchels (lost satchels with loot for the first quest)
##
## Persistent data goes through SaveGame (scripts/ui/save_game.gd, made by the
## start menu thread): nights_paid, nights_slept, intro_done, and
## SaveGame.extra["journey"] for quests. Gold and items are PlayerData's.
##
## Other systems:
##   Journey.add_loot(&"cinder_ore")        # PlayerData item + quest progress
##   Journey.notify(&"sold_loot")           # quest events (see notify())
##   Journey.quests / Journey.quest_changed  # also mirrored into PlayerData.quests

signal quest_changed(quest_id: StringName)
signal gold_changed(gold: int)
signal loot_changed
## A step has come along or is done: here, by your own doing (SharedQuests tells the other player).
signal step_moved(quest_id: StringName, step_id: String, count: int)
## A main questline chapter began (MainQuest, scripts/story/).
signal story_started(quest_id: StringName)
## The player made a story choice with someone. sway: character key -> amount
## (+ warmer, - colder); the NPC relationships system (People) listens.
signal story_choice(choice_id: StringName, pick: StringName, sway: Dictionary)

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const MAIN_SCENE := "res://scenes/main.tscn"
const BEYOND_SCENE := "res://scenes/beyond/beyond.tscn"
const INTRO_SCENE := "res://scenes/intro/intro.tscn"

## Set by the prologue (scenes/intro/intro.tscn) right before main loads.
var intro_pending := false
## Set by the prologue's skip key: start at the top of the cliff.
var skip_climb := false
## True after the player has been through a shaft and not yet back.
var came_from_beyond := false

## Quest id -> { title, giver, summary, state ("active" | "done"),
##               steps: [{ id, text, done }] }
var quests: Dictionary = {}
## Story flags (scripts/story/): which class the questline follows, acts done...
var flags: Dictionary = {}


var _loaded := false


func _ready() -> void:
	_setup_input()
	MainQuest.register_items()
	# Lily's VRoid model is read on a worker thread now, so she appears without a hitch later
	preload("res://scripts/characters/vrm_body.gd").warm(ClassCatalog.get_info("apothecary").get("vrm", ""))
	for base: String in CharacterLook.BASE_VRM.values():
		preload("res://scripts/characters/vrm_body.gd").warm(base)
	for more: Array in CharacterLook.BASE_MORE.values():
		for base: String in more:
			preload("res://scripts/characters/vrm_body.gd").warm(base)
	for styles: Array in preload("res://scripts/characters/vrm_body.gd").HAIR_STYLES.values():
		for style: String in styles:
			preload("res://scripts/characters/vrm_body.gd").warm(style)
	get_tree().node_added.connect(_on_node_added)
	PlayerData.notifier.changed.connect(_on_bag)


func _exit_tree() -> void:
	preload("res://scripts/characters/vrm_body.gd").let_go()


# ----------------------------------------------------------------- save glue
# Gold and items live in PlayerData (the menus thread; combat drops from it
# too). Nights and intro progress live in SaveGame. Gold is mirrored into
# SaveGame.gold on every change so the title screen and saves agree.

func gold() -> int:
	return PlayerData.gold


func night_cost() -> int:
	return SaveGame.NIGHT_COST


func nights_paid() -> int:
	return SaveGame.nights_paid


func add_gold(n: int) -> void:
	PlayerData.add_gold(n)
	_sync_gold()


func _sync_gold() -> void:
	SaveGame.gold = PlayerData.gold
	gold_changed.emit(PlayerData.gold)
	save()


## Pays for one more night. Returns false if there is not enough gold.
func pay_night() -> bool:
	if not PlayerData.spend_gold(night_cost()):
		return false
	SaveGame.nights_paid += 1
	_sync_gold()
	notify(&"paid_lodging")
	return true


## Uses up one paid night. Returns false if none was paid for.
func sleep_night() -> bool:
	if SaveGame.nights_paid <= 0:
		return false
	SaveGame.nights_paid -= 1
	SaveGame.nights_slept += 1
	save()
	return true


func intro_done() -> bool:
	return SaveGame.intro_done


func finish_intro() -> void:
	intro_pending = false
	skip_climb = false
	start_quest(QUEST)
	complete_step(QUEST, "rest")
	SaveGame.mark_intro_done()   # also saves
	save()


## `slowly`: a little each frame, for saves in the middle of play (SaveGame.begin_copy; Essentials goes on with it).
func save(slowly := false) -> void:
	SaveGame.extra["journey"] = {"quests": quests, "flags": flags}
	PlayerData.save(false)   # refresh SaveGame.extra["player_data"] (bag, gold) first
	if slowly:
		SaveGame.begin_copy()
	else:
		SaveGame.save()


## Picks up quests from whatever SaveGame holds (a new game or a Continue).
func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var data: Dictionary = SaveGame.extra.get("journey", {})
	quests = data.get("quests", {})
	flags = data.get("flags", {})
	for id in quests:
		_publish(StringName(id))
	# Saves from before the main questline existed pick it up here.
	MainQuest.ensure_started()
	_unstick()


## Repairs quests a save left half-recorded so the tracker never waits on a
## step that is already behind the player (see MainQuest.repair).
func _unstick() -> void:
	var fixed := MainQuest.repair()
	# Paid before selling, in a version that didn't count it. Whoever climbed up slept one free night: a second was paid for.
	if String(current_step(QUEST).get("id", "")) == "pay" and (nights_paid() > 0 or (SaveGame.nights_slept > 1 and SaveGame.class_id != "apothecary")):
		complete_step(QUEST, "pay")
		fixed += 1
	# Halfway through the first trip in a version that asked for one find.
	var trip := current_step(QUEST)
	if trip.get("id", "") == "loot" and not trip.has("goal"):
		trip["goal"] = 2
		trip["count"] = mini((flags.get("packs", {}).get("taken", []) as Array).size(), 1)
		fixed += 1
	_held = _worth()
	# A quest whose steps are all done but was never closed: close it the
	# normal way (rewards, next chapter) by re-completing its last step.
	for id in quests.keys():
		var q: Dictionary = quests[id]
		var steps: Array = q.get("steps", [])
		if q.get("state", "") == "done" or steps.is_empty():
			continue
		if steps.all(func(s: Dictionary) -> bool: return s["done"]):
			steps[-1]["done"] = false
			complete_step(StringName(id), String(steps[-1]["id"]))
			fixed += 1
	if fixed > 0:
		print("Journey: repaired %d stuck quest step(s)" % fixed)
		for id in quests:
			_publish(StringName(id))
		save()


## Another character is about to be played: take up its quests. _load() does the
## rest when a scene comes up.
func forget() -> void:
	# Held straight away (not only in _load), so an early save() can't blank them.
	var data: Dictionary = SaveGame.extra.get("journey", {})
	quests = data.get("quests", {})
	flags = data.get("flags", {})
	intro_pending = false
	skip_climb = false
	came_from_beyond = false
	_loaded = false


## A new journey: forget old quests; a climber arrives with empty pockets.
func reset_for_new_game() -> void:
	quests = {}
	flags = {}
	came_from_beyond = false
	_loaded = true
	SaveGame.extra.erase("journey")
	SaveGame.extra.erase("intro")
	PlayerData.started = false
	PlayerData.ensure_started()   # honest starter kit for this save
	PlayerData.gold = SaveGame.gold
	PlayerData.quests = PlayerData.quests.filter(func(q: Dictionary) -> bool: return q.id != QUEST and not MainQuest.is_story(q.id))


# ------------------------------------------------------------------- loot
# Loot is real PlayerData items. Quillon at the Loot Exchange buys every
# "loot" and "map" item in the bag at its catalogue value (relics are for the
# Relic Vault, gear for the smiths).

const SELLABLE_KINDS := ["loot", "map"]


func add_loot(id: StringName, count := 1) -> void:
	_in_hand = true      # one find, however many things are in it
	PlayerData.add_item(id, count)
	_in_hand = false
	loot_changed.emit()
	notify(&"found_loot")


func sellable() -> Array:
	var out := []
	# What the weapons in your hands need for their next level stays with you
	# (sell it by hand at a shop if you want to).
	var keep: Dictionary = preload("res://scripts/items/weapon_upgrade.gd").reserved() if SaveGame.intro_done else {}
	if SaveGame.intro_done:
		var sewing: Dictionary = PlayerData.Outfitting.reserved()      # and what your next harness or pack is made of
		for id in sewing:
			keep[id] = int(keep.get(id, 0)) + int(sewing[id])
	for e in PlayerData.bag:
		if PlayerData.is_favorite(StringName(str(e.id))):
			continue
		var it := PlayerData.item(e.id)
		if SaveGame.intro_done and TreasureMaps.is_map(StringName(str(e.id))):
			continue      # an X on the map is worth more than its price; sell those by hand
		var n: int = int(e.count) - int(keep.get(StringName(str(e.id)), 0))
		if it.kind in SELLABLE_KINDS and it.value > 0 and n > 0:
			out.append({"id": e.id, "name": it.name, "count": n, "value": it.value * n})
	return out if not out.is_empty() or not _owes_a_sale() else _one_find()


## The first quest is waiting for something to sell.
func _owes_a_sale() -> bool:
	return String(current_step(QUEST).get("id", "")) in ["loot", "return", "sell"]


## With nothing in the bag but what would normally be kept (a map, a part for the next weapon level), Quillon still has
## something to find fault with: one piece, the cheapest that pays for a bed, a map last.
func _one_find() -> Array:
	var best := {}
	var rank := INF
	for e in PlayerData.bag:
		var it := PlayerData.item(e.id)
		if not it.kind in SELLABLE_KINDS or it.value <= 0 or PlayerData.is_favorite(StringName(str(e.id))):
			continue
		var r: float = it.value + (0.0 if it.value >= night_cost() else 1000.0 - it.value * 2.0) + (10000.0 if TreasureMaps.is_map(StringName(str(e.id))) else 0.0)
		if r < rank:
			rank = r
			best = {"id": e.id, "name": it.name, "count": 1, "value": it.value}
	return [] if best.is_empty() else [best]


func loot_value() -> int:
	var total := 0
	for e in sellable():
		total += int(e["value"])
	return total


## How many finds the first trip can ask for: a way out with room for one pack only asks for one.
func ask_for_finds(n: int) -> void:
	var step := current_step(QUEST)
	if step.get("id", "") != "loot" or int(step.get("goal", 1)) == clampi(n, 1, 2):
		return
	step["goal"] = clampi(n, 1, 2)
	add_step_progress(QUEST, "loot", 0)      # done already, or only the line on screen changes


var _in_hand := false
var _held := 0             # things worth selling in the bag, as last seen
var _found_at := -1        # the frame of the last find: a creature's whole drop is one

## The bag changed. What a creature or a chest gave counts as a find as much as a pack does (your own pack back after a
## death doesn't), and the line on screen depends on whether anything is in the bag.
func _on_bag(section: String) -> void:
	if not _loaded:
		return
	var had := _held
	_held = _worth()
	if section != "items":
		return
	var step := String(current_step(QUEST).get("id", ""))
	if step == "loot":
		if _held > had and not _in_hand and not PlayerData.getting_back and _found_at != Engine.get_process_frames():
			_found_at = Engine.get_process_frames()
			notify(&"found_loot")
	elif step in ["return", "sell"] and has_loot() != _carried:
		_carried = not _carried
		_publish(QUEST)
		quest_changed.emit(QUEST)


var _carried := false


func _worth() -> int:
	var n := 0
	for e in PlayerData.bag:
		var it := PlayerData.item(e.id)
		if it.kind in SELLABLE_KINDS and it.value > 0:
			n += int(e.get("count", 1))
	return n


func has_loot() -> bool:
	return not sellable().is_empty()


## Sells every sellable item. Returns the gold earned.
func sell_all_loot() -> int:
	var total := 0
	for e in sellable():
		if PlayerData.remove_item(e["id"], e["count"]):
			total += int(e["value"])
	if total <= 0:
		return 0
	loot_changed.emit()
	add_gold(total)
	notify(&"sold_loot")
	return total


# ------------------------------------------------------------------- quests

const QUEST := &"a_bed_for_the_night"   # same id the menus seeded, so it replaces theirs
const QUEST_DEFS := {
	&"a_bed_for_the_night": {
		"title": "A Bed for the Night",
		"giver": "Ilsabet, the Last Hearth",
		"location": "The Last Hearth",
		"summary": "Ten gold a night. I have none.\n\nWhat I know so far:\n1. The gold is on the other side of the Wall.\n2. So is everything else.\n3. One door is open, in the cave past the Wallwood, and I don't think it's open for my convenience.\n\nGo through. Find something Quillon can't find fault with. Come back.\n\nThat last part is underlined.",
		"steps": [
			["rest", "Sleep. The first night is free"],
			["cross", "Go through the one open door, in the cave past the Wallwood"],
			["loot", "Find something worth carrying home", 2],
			["return", "Get home alive"],
			["sell", "Hear what Quillon says is wrong with it, and sell it"],
			["pay", "Pay Ilsabet (%d gold) and get my key back"],
		],
		"rewards": {"xp": 120, "items": [&"hearthbread"]},
	},
}


## Records a story choice (flags.choices) and tells whoever listens.
func record_choice(choice_id: StringName, pick: StringName, sway: Dictionary = {}) -> void:
	if not flags.has("choices"):
		flags["choices"] = {}
	flags["choices"][String(choice_id)] = String(pick)
	story_choice.emit(choice_id, pick, sway)
	save()


## A quest's definition: the first quest here, the main questline in MainQuest.
func quest_def(id: StringName) -> Dictionary:
	return QUEST_DEFS.get(id, MainQuest.def(id))


func _quest_text(text: String) -> String:
	if "%d" in text:
		text = text % night_cost()
	return MainQuest.fmt(text)


func start_quest(id: StringName) -> void:
	if quests.has(String(id)):
		return
	var def := quest_def(id)
	if def.is_empty():
		push_warning("Unknown quest '%s'" % id)
		return
	var steps := []
	for st in def["steps"]:
		var step := {"id": st[0], "text": _quest_text(st[1]), "done": false}
		if st.size() > 2:   # a counted step: "Fight off ... (0/5)"
			step["goal"] = int(st[2])
			step["count"] = 0
		steps.append(step)
	quests[String(id)] = {
		"title": def["title"], "giver": def["giver"], "summary": _quest_text(def["summary"]),
		"state": "active", "steps": steps,
	}
	_publish(id)
	quest_changed.emit(id)
	save()


## Moves a counted step along; completes it when the count reaches its goal.
func add_step_progress(quest_id: StringName, step_id: String, amount := 1) -> void:
	var q: Dictionary = quests.get(String(quest_id), {})
	if q.is_empty() or q["state"] == "done":
		return
	for s in q["steps"]:
		if s["id"] != step_id or s["done"]:
			continue
		s["count"] = mini(int(s.get("count", 0)) + amount, int(s.get("goal", 1)))
		if s["count"] >= int(s.get("goal", 1)):
			complete_step(quest_id, step_id)
		else:
			_publish(quest_id)
			quest_changed.emit(quest_id)
			step_moved.emit(quest_id, step_id, int(s["count"]))
		return


const EMPTY_HANDED := "Find my pack, or something else worth carrying home"


## Step text with its count, for trackers: "Fight off the creatures (2/5)".
func step_label(step: Dictionary) -> String:
	if step.is_empty():
		return ""
	if step["id"] in ["return", "sell"] and _owes_a_sale():
		if not has_loot():       # died over there, and the pack with everything in it stayed behind
			return EMPTY_HANDED
		if step["id"] == "return" and get_tree().current_scene and get_tree().current_scene.scene_file_path == MAIN_SCENE:
			return quests[String(QUEST)]["steps"].filter(func(s: Dictionary) -> bool: return s["id"] == "sell")[0]["text"]
	if int(step.get("goal", 1)) > 1:
		return "%s (%d/%d)" % [step["text"], int(step.get("count", 0)), int(step["goal"])]
	return String(step["text"])


func complete_step(quest_id: StringName, step_id: String) -> void:
	var q: Dictionary = quests.get(String(quest_id), {})
	if q.is_empty() or q["state"] == "done":
		return
	var changed := false
	for s in q["steps"]:
		if s["id"] == step_id and not s["done"]:
			s["done"] = true
			changed = true
	if not changed:
		return
	for s in q["steps"]:
		if s["id"] == step_id and s.has("goal"):
			s["count"] = s["goal"]
	var all_done := true
	for s in q["steps"]:
		all_done = all_done and s["done"]
	if all_done:
		q["state"] = "done"
	_publish(quest_id)
	step_moved.emit(quest_id, step_id, q["steps"].filter(func(s: Dictionary) -> bool: return s["id"] == step_id)[0].get("goal", 1))
	if all_done:
		PlayerData.complete_quest(quest_id)   # pays the rewards
		_sync_gold()
		if quest_id == QUEST:
			Moments.ring("quest")      # the first one; a story chapter says so itself (StoryOutpost)
	quest_changed.emit(quest_id)
	save()
	if all_done:
		MainQuest.on_quest_done(quest_id)


## Mirrors a quest into PlayerData so the quest log menu shows it.
func _publish(id: StringName) -> void:
	var q: Dictionary = quests.get(String(id), {})
	if q.is_empty():
		return
	var def := quest_def(id)
	var objectives := []
	for st in q["steps"]:
		if st.has("goal"):
			objectives.append({"text": st["text"], "progress": int(st.get("count", 0)), "goal": int(st["goal"])})
		else:
			objectives.append({"text": step_label(st) if st == current_step(id) else st["text"], "progress": 1 if st["done"] else 0, "goal": 1})
	var existing := PlayerData.get_quest(id)
	if not existing.is_empty() and existing.state == "done":
		return
	PlayerData.add_quest({
		"id": id, "title": q["title"], "category": "main", "giver": q["giver"],
		"location": _quest_text(def.get("location", "")), "description": q["summary"],
		"state": "active", "objectives": objectives, "rewards": def.get("rewards", {}),
	})
	PlayerData.tracked_quest = id


## First quest step not done yet, or {} if the quest is done or unknown.
func current_step(quest_id: StringName) -> Dictionary:
	var q: Dictionary = quests.get(String(quest_id), {})
	if q.is_empty() or q["state"] == "done":
		return {}
	for s in q["steps"]:
		if not s["done"]:
			return s
	return {}


func active_quest_id() -> StringName:
	var tracked := String(PlayerData.tracked_quest)
	if quests.has(tracked) and quests[tracked]["state"] == "active":
		return StringName(tracked)
	for id in quests:
		if quests[id]["state"] == "active":
			return StringName(id)
	return &""


## Game events that move quests along.
func notify(event: StringName) -> void:
	var q := QUEST
	match event:
		&"entered_beyond":
			_held = _worth()
			complete_step(q, "cross")
		&"found_loot":
			complete_step(q, "cross")
			add_step_progress(q, "loot")
			save()
		&"returned_home":
			if has_loot():
				complete_step(q, "loot")      # whatever it was and wherever it came from
				complete_step(q, "return")
			_publish(q)
		&"sold_loot":
			for s in ["cross", "loot", "return", "sell"]:
				complete_step(q, s)
			_paid_already()
		&"paid_lodging":
			flags["paid"] = true
			_paid_already()


## Ilsabet has had her money, before or after Quillon had the loot: either way the key is back.
func _paid_already() -> void:
	if String(current_step(QUEST).get("id", "")) == "pay" and (flags.get("paid", false) or nights_paid() > 0):
		complete_step(QUEST, "pay")


# ------------------------------------------------------------ scene plug-ins

func _on_node_added(node: Node) -> void:
	if node.get_parent() != get_tree().root:
		return
	match node.scene_file_path:
		MAIN_SCENE:
			Pace.done_signal(node).connect(_on_main_ready.bind(node), CONNECT_ONE_SHOT)
		BEYOND_SCENE:
			node.ready.connect(_on_beyond_ready.bind(node), CONNECT_ONE_SHOT)


func _on_main_ready(main: Node) -> void:
	_load()
	await Pace.rest("")   # everyone who waits for the outpost takes a turn, not all in one frame
	if not is_instance_valid(main):
		return
	var hosts := OutpostHosts.new()
	hosts.name = "OutpostHosts"
	main.add_child(hosts)
	await Pace.rest("plug-in: hosts")
	if not is_instance_valid(main):
		return
	if intro_pending or not intro_done():
		var director := IntroDirector.new()
		director.name = "IntroDirector"
		director.hosts = hosts
		director.skip_climb = skip_climb
		main.add_child(director)
	elif came_from_beyond:
		came_from_beyond = false
		notify(&"returned_home")
		hosts.welcome_home()
	# The main questline's people, talks and waypoints (scripts/story/).
	var story := StoryOutpost.new()
	story.name = "StoryOutpost"
	story.hosts = hosts
	main.add_child(story)
	Pace.mark("plug-in: story")


func _on_beyond_ready(beyond: Node) -> void:
	_load()
	came_from_beyond = true
	notify(&"entered_beyond")
	# (The in-game menu is beyond.gd's own. One made here too, before that one stood, was a second menu behind the first.)
	var sat := BeyondSatchels.new()
	sat.name = "JourneySatchels"
	beyond.add_child(sat)
	var story := StoryBeyond.new()
	story.name = "StoryBeyond"
	beyond.add_child(story)


func _setup_input() -> void:
	var keys := {"interact": [KEY_E], "skip": [KEY_TAB]}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
