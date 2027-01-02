extends Node
## Side quests, bounties and the board's daily contracts (autoload).
## The words are in quest_data.gd, bounty_data.gd and contract_gen.gd. This
## keeps score and hands out rewards; quest_outpost.gd and quest_beyond.gd put
## the people, things and fights in the two worlds.
##
## Everything remembered is in Journey.flags.side:
##   q     {id: {state, i, n, found, picks, reward, t, hint}}   i = step index
##   no    {id: day} offers turned down (asked again the next day)
##   fates {rogue: "caught"|"spared"|"bribed"|"killed"}
##   back  [rogues who already came back to help]

signal changed
## One of a counted step's things is done, by you (SharedQuests tells the other player). `which`: of several, or -1.
signal step_moved(id: StringName, step_id: String, which: int)
signal said(text: String)      # and, after it, a sound of Moments if there is one

const Data := preload("res://scripts/quests/quest_data.gd")
const Bounty := preload("res://scripts/quests/bounty_data.gd")
const Contracts := preload("res://scripts/quests/contract_gen.gd")
const Tales := preload("res://scripts/quests/towns/town_tales.gd")
const OutpostSide := "res://scripts/quests/quest_outpost.gd"
const BeyondSide := "res://scripts/quests/quest_beyond.gd"
const FATE_PAY := {"caught": 1.25, "killed": 1.0, "spared": 0.0, "bribed": 0.0}

var _defs := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	var items := {}
	for id in Data.ITEMS:
		items[id] = {"name": Data.ITEMS[id][0], "kind": "quest", "rarity": "uncommon", "value": 0, "weight": 0.1, "description": Data.ITEMS[id][1]}
	var town_items := Tales.items()
	for id in town_items:
		items[id] = {"name": town_items[id][0], "kind": "quest", "rarity": "uncommon", "value": 0, "weight": 0.1, "description": town_items[id][1]}
	PlayerData.register_items(items)
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node.get_parent() != get_tree().root:
		return
	var side: String = {"res://scenes/main.tscn": OutpostSide, "res://scenes/beyond/beyond.tscn": BeyondSide}.get(node.scene_file_path, "")
	if side == "":
		return
	preload("res://scripts/ui/loading/load_pace.gd").done_signal(node).connect(func() -> void:
		_tidy()
		await preload("res://scripts/ui/loading/load_pace.gd").rest("plug-in: side quests")
		if not is_instance_valid(node):
			return
		var s: Node = load(side).new()
		s.name = "SideQuestScene"
		node.add_child(s), CONNECT_ONE_SHOT)


func _process(delta: float) -> void:
	for id in active():
		var s := state(id)
		if float(s.get("t", -1.0)) >= 0.0:
			s.t -= delta
			if s.t <= 0.0:
				_fail(id)


# ------------------------------------------------------------------- records

func book() -> Dictionary:
	if not Journey.flags.has("side"):
		Journey.flags["side"] = {"q": {}, "no": {}, "fates": {}, "back": []}
	return Journey.flags["side"]


func def(id: StringName) -> Dictionary:
	var rogue := Bounty.key_of(id)
	if rogue != "" and Bounty.ROGUES.get(rogue, {}).has("was"):      # a poster taken before its rogue moved stays as it was
		var s := state(id)
		var old := not s.is_empty() and not s.has("moved")
		if not _defs.has(id) or _defs[id].get("old", false) != old:
			_defs[id] = Bounty.quest(rogue, old).merged({"old": old})
		return _defs[id]
	if not _defs.has(id):
		var d: Dictionary = Data.QUESTS.get(id, {})
		if d.is_empty():
			d = Bounty.quest(rogue)
		if d.is_empty():
			d = Contracts.quest(id)
		if d.is_empty():
			d = Tales.quest(id)
		_defs[id] = d
	return _defs[id]


func is_side(id: StringName) -> bool:
	return not def(id).is_empty()


func state(id: StringName) -> Dictionary:
	return book().q.get(String(id), {})


func is_active(id: StringName) -> bool:
	return state(id).get("state", "") == "active"


func active() -> Array:
	var out: Array = []
	for k in book().q:
		if book().q[k].state == "active":
			out.append(StringName(k))
	return out


func step(id: StringName) -> Dictionary:
	var s := state(id)
	var steps: Array = def(id).get("steps", [])
	return steps[s.i] if s.get("state", "") == "active" and int(s.i) < steps.size() else {}


## The quest the marker follows: the one tracked in the journal, else the last taken.
func tracked() -> StringName:
	if is_active(PlayerData.tracked_quest):
		book()["track"] = String(PlayerData.tracked_quest)
	var t := StringName(book().get("track", ""))
	if is_active(t):
		return t
	var a := active()
	return a[-1] if not a.is_empty() else &""


func fates() -> Dictionary:
	return book().fates


## True while a quest is waiting on this person, so they never leave town.
func needs(key: String) -> bool:
	if not Journey.flags.has("side"):
		return false
	for id in active():
		var st := step(id)
		if st.get("npc", "") == key or st.get("also", "") == key:
			return true
	return false


## Old contracts leave the board; open ones stay until done.
func _tidy() -> void:
	var today := WorldTime.day()
	for k in book().q.keys():
		if String(k).begins_with("ct_") and book().q[k].state != "active" and int(String(k).split("_")[1]) < today:
			book().q.erase(k)
	for k in book().q:
		if not def(StringName(k)).is_empty():
			publish(StringName(k))


# -------------------------------------------------------------------- offers

func can_offer(id: StringName) -> bool:
	if not Journey.intro_done() or book().q.has(String(id)) or int(book().no.get(String(id), -1)) >= WorldTime.day():
		return false
	for k: String in Journey.flags.get("sleepers", []):
		if _names(id, k):
			return false   # someone in it is asleep at the Shrine
	return unlocked(id)


## Does this quest need that person at any point?
func _names(id: StringName, key: String) -> bool:
	var d := def(id)
	if d.get("giver", "") == key:
		return true
	for st: Dictionary in d.get("steps", []):
		if st.get("npc", "") == key or st.get("also", "") == key:
			return true
	return false


## Is this person part of any quest you have open?
func involves(key: String) -> bool:
	if not Journey.flags.has("side"):
		return false
	for id in active():
		if _names(id, key):
			return true
	return false


func unlocked(id: StringName) -> bool:
	var need: Dictionary = def(id).get("need", {})
	if def(id).has("town") and not BeyondTowns.is_found(def(id).town):
		return false
	if PlayerData.level < int(need.get("level", 1)) or fates().size() < int(need.get("fates", 0)):
		return false
	var after := StringName(need.get("after", &""))
	return after == &"" or state(after).get("state", "") == "done"


## The notice board's three for today: drawn once, kept in the save, whatever you open or learn meanwhile.
func jobs() -> Array:
	var today := WorldTime.day()
	var b: Dictionary = book().get("board", {})
	if int(b.get("day", -1)) != today:
		b = {"day": today, "ids": Contracts.pick(today, b.get("ids", [])).map(func(id: StringName) -> String: return String(id))}
		book()["board"] = b
	return b.ids.map(func(id: String) -> StringName: return StringName(id))


## How dangerous what is left of it is for you now ({} when it never leaves town).
func danger(id: StringName) -> Dictionary:
	return QuestDanger.of(def(id), int(state(id).get("i", 0)))


## What this person would like to ask of you ("" = nothing).
func offer_from(giver: String) -> StringName:
	for id in Data.QUESTS:
		if Data.QUESTS[id].giver == giver and can_offer(id):
			return id
	return &""


## The same for somebody in a town beyond the Wall.
func town_offer(giver: String) -> StringName:
	var town := Tales.town_of(giver)
	if town != "":
		for id in Tales.TALES[town].QUESTS:
			if Tales.TALES[town].QUESTS[id].giver == giver and can_offer(id):
				return id
	return &""


func turn_down(id: StringName) -> void:
	if def(id).has("town"):
		return   # out there you may change your mind on the doorstep
	book().no[String(id)] = WorldTime.day()
	changed.emit()


func accept(id: StringName) -> void:
	if book().q.has(String(id)):
		return
	book().q[String(id)] = {"state": "active", "i": 0, "n": 0, "found": [], "picks": {}, "reward": {}, "t": -1.0}
	if Bounty.ROGUES.get(Bounty.key_of(id), {}).has("was"):
		book().q[String(id)]["moved"] = true
	book()["track"] = String(id)
	_settle(id)
	publish(id)
	said.emit("New: %s" % def(id).title)
	Journey.save()
	changed.emit()


func abandon(id: StringName) -> void:
	_drop_items(id)
	book().q.erase(String(id))
	book().no[String(id)] = WorldTime.day()
	PlayerData.quests = PlayerData.quests.filter(func(q) -> bool: return q.id != id)
	if PlayerData.tracked_quest == id:
		PlayerData.tracked_quest = &""
	PlayerData.notifier.changed.emit("quests")
	Journey.save()
	changed.emit()


# ------------------------------------------------------------------ progress

## One of a counted step's things is done. Returns true when that was the last.
func progress(id: StringName, which := -1, by_friend := false) -> bool:
	var s := state(id)
	var st := step(id)
	if st.is_empty():
		return false
	if which >= 0:
		if which in s.found:
			return false
		s.found.append(which)
	elif int(s.n) >= goal(st):      # that was done already, and its last words are being said
		return false
	s.n = int(s.n) + 1
	if st.has("timer") and float(s.t) < 0.0:
		s.t = float(st.timer)
	if st.has("item"):
		PlayerData.add_item(st.item)
	publish(id)
	changed.emit()
	if not by_friend:
		step_moved.emit(id, String(st.id), which)
	return int(s.n) >= goal(st)


static func goal(st: Dictionary) -> int:
	for many in ["phrases", "people"]:
		if st.has(many):
			return st[many].size()
	return int(st.get("n", st.get("spots", [0]).size()))


## The current step is over; `option` is what was chosen, if there was a choice.
func complete_step(id: StringName, option := {}) -> void:
	var st := step(id)
	if st.is_empty():
		return
	var s := state(id)
	for it in st.get("take", []):
		PlayerData.remove_item(it, PlayerData.count_of(it))
	for it in st.get("give", []):
		PlayerData.add_item(it)
	if option.has("pick"):
		s.picks[st.id] = option.pick
	apply_fx(id, st.get("fx", {}))
	apply_fx(id, option.get("fx", {}))
	s.i = int(s.i) + 1
	s.n = 0
	s.found = []
	s.erase("hint")
	_settle(id)
	if int(s.i) >= def(id).steps.size():
		_finish(id)
	else:
		publish(id)
	Journey.save()
	changed.emit()


## Skips steps that belong to the choice you didn't make.
func _settle(id: StringName) -> void:
	var s := state(id)
	var steps: Array = def(id).steps
	while int(s.i) < steps.size():
		var cond: Dictionary = steps[s.i].get("if", {})
		var ok := true
		for k in cond:
			ok = ok and s.picks.get(k, "") in cond[k]
		if ok:
			return
		s.i = int(s.i) + 1


func apply_fx(id: StringName, fx: Dictionary) -> void:
	if fx.has("gold"):
		PlayerData.add_gold(int(fx.gold))
	for it in fx.get("items", []):
		PlayerData.add_item(it)
		said.emit("Received: %s" % PlayerData.item(it).name)
	if fx.has("reward") and not state(id).is_empty():
		state(id).reward = fx.reward.duplicate()
	for who in fx.get("sway", {}):
		People.change(who, float(fx.sway[who]))
	for tag in fx.get("rep", []):
		People.reputation(tag)
	for b in fx.get("bond", []):
		People.shift_opinion(b[0], b[1], float(b[2]))
	if fx.has("flag"):
		Journey.flags[fx.flag] = true
	for town in fx.get("town", {}):
		if BeyondTowns.state(town) != fx.town[town]:
			BeyondTowns.set_state(town, fx.town[town])
	if fx.has("title"):
		preload("res://scripts/chronicle/chronicle.gd").award(fx.title)
	if fx.has("home"):
		SaveGame.extra["town_home"] = fx.home
		BeyondTowns.give_house(fx.home)
	if fx.has("mount") and MountCatalog.give(fx.mount):
		said.emit("%s is yours. It waits at the arch when you come through." % MountCatalog.get_mount(fx.mount).name)


## Level-1 numbers, grown to the player's level.
func rewards(id: StringName) -> Dictionary:
	var r: Dictionary = def(id).get("rewards", {}).duplicate()
	var over: Dictionary = state(id).get("reward", {})
	if not over.is_empty():
		r = over.duplicate()
	var lvl := PlayerData.level
	r["gold"] = int(round(float(r.get("gold", 0)) * (1.0 + 0.1 * (lvl - 1)) / 5.0)) * 5
	r["xp"] = int(round(float(r.get("xp", 0)) * pow(PlayerData.xp_needed(lvl) / 90.0, 0.7) / 5.0)) * 5
	return r


func _finish(id: StringName) -> void:
	var r := rewards(id)
	state(id).state = "done"
	state(id).t = -1.0
	publish(id)
	var q := PlayerData.get_quest(id)
	q.rewards = r
	q.state = "active"
	PlayerData.complete_quest(id)
	var bits: Array = []
	if int(r.gold) > 0:
		bits.append("%d gold" % r.gold)
	if int(r.xp) > 0:
		bits.append("%d experience" % r.xp)
	for it in r.get("items", []):
		bits.append(PlayerData.item(it).name)
	said.emit("%s: done.\n%s" % [def(id).title, ", ".join(bits)], &"quest")


func _drop_items(id: StringName) -> void:
	for st in def(id).get("steps", []):
		for it in [st.get("item", &"")] + st.get("give", []) + def(id).get("give", []):
			if it != &"" and PlayerData.item(it).kind == "quest":
				PlayerData.remove_item(it, PlayerData.count_of(it))


## Out of time: from the top, nothing lost but the walk.
func _fail(id: StringName) -> void:
	_drop_items(id)
	var s := state(id)
	s.merge({"i": 0, "n": 0, "found": [], "picks": {}, "t": -1.0}, true)
	publish(id)
	said.emit(def(id).get("fail_text", "Too late. You can try again."))
	Journey.save()
	changed.emit()


# ------------------------------------------------------------------ bounties

func settle_rogue(key: String, fate: String) -> void:
	var id := Bounty.quest_id(key)
	if not is_active(id) or step(id).get("kind", "") != "rogue":
		return
	var r: Dictionary = Bounty.ROGUES[key]
	fates()[key] = fate
	var base: Dictionary = r.rewards
	var pay := float(FATE_PAY[fate]) * (2.0 if key == "maud" else 1.0)
	state(id).reward = {"gold": int(base.gold * pay), "xp": int(base.xp * (1.0 if fate != "bribed" else 0.5)), "items": base.get("items", []) if fate != "bribed" else []}
	if fate == "bribed" and not r.get("fake", false):
		PlayerData.add_gold(int(r.get("bribe", 0) * (1.0 + 0.1 * (PlayerData.level - 1))))
	apply_fx(id, r.get("fx", {}).get(fate, {}))
	if fate in ["caught", "killed"]:
		People.reputation("law", 3.0)
	elif fate == "spared":
		People.reputation("mercy", 3.0)
	complete_step(id)


# ------------------------------------------------------------------- journal

func hint(id: StringName) -> String:
	var st := step(id)
	var text := String(st.get("hint", ""))
	var spawn := StringName(st.get("site", {}).get("spawn", &""))
	if text != "" and spawn != &"" and not GateLocks.is_open(spawn):
		var near: StringName = MainQuest.nearest_open_spawn(BeyondTravel.SPAWNS[spawn].xz)
		text += " The gate at %s is still sealed, so go in by %s and walk from there." % [GateLocks.title(spawn), GateLocks.title(near)]
	return text


func ask_hint(id: StringName) -> void:
	if is_active(id):
		state(id)["hint"] = true
		changed.emit()


## Whether the marker may show where to go.
func shows_marker(id: StringName) -> bool:
	return not step(id).get("secret", false) or state(id).get("hint", false)


func fmt(text: String) -> String:
	return text.replace("{you}", "you")


func publish(id: StringName) -> void:
	var s := state(id)
	var d := def(id)
	if s.is_empty():
		return
	var old := PlayerData.get_quest(id)
	if not old.is_empty() and old.state == "done":
		return
	var list: Array = []
	for k in mini(int(s.i) + 1, d.steps.size()):
		var st: Dictionary = d.steps[k]
		var mine := true
		for c in st.get("if", {}):
			mine = mine and s.picks.get(c, "") in st["if"][c]
		if not mine:
			continue
		var g := goal(st)
		list.append({"text": st.text, "goal": maxi(g, 1), "progress": maxi(g, 1) if k < int(s.i) else int(s.n)})
	var giver: String = d.giver
	PlayerData.add_quest({"id": id, "title": d.title, "category": d.get("category", "side"),
		"giver": who_is(giver),
		"location": d.place, "description": fmt(d.summary), "state": s.state, "objectives": list, "rewards": rewards(id)})


## A quest person's name, wherever they live.
static func who_is(key: String) -> String:
	if key == "finch":
		return "Finch"
	if Tales.has_person(key):
		return Tales.full(key)
	return PeopleRoster.short(key) if key != "" else "Nobody asked"
