extends Node
## Side quests in the outpost: who offers them, who is waiting to hear about
## them, things to look at around town, Finch the bounty clerk with the notice
## board, and the rogues you brought home, in the stocks.

const Carving := preload("res://scripts/polish/carving.gd")
const Hud := preload("res://scripts/quests/quest_hud.gd")
const Props := preload("res://scripts/quests/quest_props.gd")
const Board := preload("res://scripts/quests/bounty_board.gd")
const Bounty := preload("res://scripts/quests/bounty_data.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const STOCKS := 3

var main: Node
var hosts: OutpostHosts
var story: Node
var folk: Node
var hud: CanvasLayer
var board: CanvasLayer
var finch: Adventurer
var board_at := Vector3.ZERO
var board_yaw := 0.0

var _signs := {}          # person key -> Label3D over their head
var _things := {}         # "quest/spot" -> prop
var _t := 0.0


func _ready() -> void:
	main = get_parent()
	for i in 20:
		await get_tree().process_frame
		hosts = main.get_node_or_null("OutpostHosts")
		story = main.get_node_or_null("StoryOutpost")
		folk = main.get_node_or_null("PeopleOutpost")
		if hosts and story and folk and is_instance_valid(folk.get("hosts")):
			break
	if hosts == null:
		return
	hud = Hud.new()
	hud.scene = main
	add_child(hud)
	add_child(hud.marker)
	_find_board()
	_hire_finch()
	_fill_stocks()
	board = Board.new()
	add_child(board)
	var free := func() -> bool: return not hosts.intro_active
	var keys := {}
	for id in SideQuests.Data.QUESTS:
		var q: Dictionary = SideQuests.Data.QUESTS[id]
		keys[q.giver] = true
		for st in q.steps:
			for k in [st.get("npc", ""), st.get("also", "")]:
				keys[k] = true
	for key in keys:
		if key == "" or key == "finch":
			continue
		hosts.add_interaction(func() -> Vector3: return where(key), 3.2, func() -> String: return _prompt(key), _talk.bind(key),
			func() -> bool: return free.call() and present(key) and _business(key) != &"", 1)
	hosts.add_interaction(func() -> Vector3: return where("finch"), 3.2,
		func() -> String: return "Report to Finch   ◇" if waiting("finch") != &"" else "Talk to Finch", _talk_finch, free, 1)
	hosts.add_interaction(func() -> Vector3: return board_at, 3.4, func() -> String: return "Read the notice board", _read_board, free)
	hosts.add_interaction(_nearest_thing, 2.4, func() -> String: return String(SideQuests.step(_thing_quest()).get("verb", "Look closer")) if _thing_quest() != &"" else "Pat the stone frog",
		_use_thing, func() -> bool: return free.call() and not _things.is_empty(), 1)
	SideQuests.changed.connect(_refresh)
	_refresh()


# --------------------------------------------------------------------- places

func _find_board() -> void:
	var board := Carving.find(get_tree(), "Bounties & Duel Challenges")
	if board:
		board_at = board.get_meta("anchor")
		board_yaw = deg_to_rad(-30.0)
		board_at.y = folk._ground(Vector3(board_at.x, board_at.y + 1.6, board_at.z) + _out() * 1.5).y if folk else board_at.y
		return
	board_at = hosts.spot("TourMarket") + Vector3(8, 0, 4)


func _out() -> Vector3:
	return Vector3(sin(board_yaw), 0, cos(board_yaw))


func _beside(side: float, out: float) -> Vector3:
	var right := _out().cross(Vector3.DOWN)
	return folk._ground(board_at + Vector3(0, 1, 0) + right * side + _out() * out)


func _hire_finch() -> void:
	finch = hosts._make_npc("Finch", "shadow", "female", _beside(2.7, 1.3))
	finch.rotation.y = atan2(-_out().x, -_out().z)
	finch.walk_speed = 2.4
	Wardrobe._put_on(finch, PackedStringArray(["traveler_chest", "traveler_legs"]))


## The last few rogues you brought in, each saying how it's going.
func _fill_stocks() -> void:
	var keys: Array = SideQuests.fates().keys().filter(func(k) -> bool: return SideQuests.fates()[k] == "caught" and SideQuests.state(Bounty.quest_id(k)).get("state", "") == "done")
	keys = keys.slice(-STOCKS)
	for i in keys.size():
		var r: Dictionary = Bounty.ROGUES[keys[i]]
		var at := _beside(-3.4 - i * 2.6, 0.6)
		var s := Props.make("stocks")
		add_child(s)
		s.global_position = at
		s.rotation.y = board_yaw
		var a := hosts._make_npc(r.name, r.cls, r.sex, at - _out() * 0.45)
		a.rotation.y = atan2(-_out().x, -_out().z)
		a.set_physics_process(false)
		Wardrobe._put_on(a, PackedStringArray(["traveler_chest", "traveler_legs"]))
		var ref: WeakRef = weakref(a)
		hosts.add_interaction(func() -> Vector3: return at, 2.4, func() -> String: return "Talk to %s" % r.name,
			func() -> void: await hosts.dialogue.say([[r.name, r.irons]]), func() -> bool: return ref.get_ref() != null)


## Where somebody stands now (their inn door while they sleep).
func where(key: String) -> Vector3:
	if key == "finch":
		return finch.global_position if is_instance_valid(finch) else board_at
	if key == "ilsabet":
		return hosts.innkeeper.global_position if is_instance_valid(hosts.innkeeper) else hosts.spot("TourInn")
	if folk and folk.npcs.has(key) and is_instance_valid(folk.npcs[key]):
		return folk.npcs[key].global_position if folk.npcs[key].visible else folk._door("LastHearthInn")
	var p: Vector3 = story.npc_position(key) if story else Vector3.ZERO
	return p if p != Vector3.ZERO else Vector3(0, -999, 0)


func present(key: String) -> bool:
	if folk and folk.npcs.has(key):
		var a = folk.npcs[key]
		return is_instance_valid(a) and a.visible and not Combat.is_dead(a)
	return where(key).y > -900.0


# ------------------------------------------------------------------- business

## A quest whose current step is to talk to this person.
func waiting(key: String) -> StringName:
	for id in SideQuests.active():
		var st := SideQuests.step(id)
		if st.get("kind", "") == "talk" and (st.npc == key or st.get("also", "") == key):
			return id
	return &""


func _business(key: String) -> StringName:
	var w := waiting(key)
	return w if w != &"" else SideQuests.offer_from(key)


func _prompt(key: String) -> String:
	var w := waiting(key)
	if w != &"":
		return "%s   ◇" % SideQuests.step(w).text
	return "%s has something to ask you   ◇" % PeopleRoster.short(key)


func _face(key: String) -> void:
	var a: Node3D = finch if key == "finch" else (hosts.innkeeper if key == "ilsabet" else (folk.npcs.get(key) if folk and folk.npcs.has(key) else story._npc_node(key)))
	if a and is_instance_valid(a) and a.has_node("GuideBrain"):
		(a.get_node("GuideBrain") as GuideBrain).stop()
		(a.get_node("GuideBrain") as GuideBrain).face_point(hosts.player.global_position)


func _talk(key: String) -> void:
	_face(key)
	if folk and folk.npcs.has(key):
		folk._busy = true
		folk._talking_to = key
	var w := waiting(key)
	if w != &"":
		await _turn_in(w, key)
	else:
		await _offer(SideQuests.offer_from(key), key)
	if folk and folk._talking_to == key:
		folk._busy = false
		folk._talking_to = ""


func _offer(id: StringName, key: String) -> void:
	if id == &"":
		return
	var d := SideQuests.def(id)
	await hosts.dialogue.say(d.offer)
	var who := PeopleRoster.short(key)
	var danger := SideQuests.danger(id)      # said before you say yes, in the same words as on the board
	var note := "" if danger.is_empty() else "[color=#%s]%s.[/color]  %s." % [
		(UiTheme.C.bad if danger.level > PlayerData.level + QuestDanger.HARD else UiTheme.C.gold).to_html(false), QuestDanger.words(danger), QuestDanger.road(danger)]
	if await hosts.dialogue.ask(who, d.ask, [d.yes, d.no], {}, null, note) == 0:
		SideQuests.accept(id)
		if d.has("yes_lines"):
			await hosts.dialogue.say(d.yes_lines)
		_give_first(id)
	else:
		SideQuests.turn_down(id)
		if d.has("no_lines"):
			await hosts.dialogue.say(d.no_lines)


func _give_first(id: StringName) -> void:
	for it in SideQuests.def(id).get("give", []):
		PlayerData.add_item(it)


func _turn_in(id: StringName, key: String) -> void:
	var st := SideQuests.step(id)
	if st.has("lines_for"):
		await hosts.dialogue.say(st.lines_for[key])
	elif st.has("lines"):
		await hosts.dialogue.say(st.lines)
	var opts: Array = st.options_for[key] if st.has("options_for") else st.get("options", [])
	if opts.is_empty():
		SideQuests.complete_step(id)
		return
	var ask: String = st.ask_for[key] if st.has("ask_for") else st.get("ask", "...")
	var o: Dictionary = opts[await hosts.dialogue.ask(PeopleRoster.short(key), ask, opts.map(func(x): return x.text))]
	if o.has("lines"):
		await hosts.dialogue.say(o.lines)
	if o.pick != "":
		SideQuests.complete_step(id, o)


# ---------------------------------------------------------------------- Finch

const HELLO := ["Careful, the ink's wet. The ink's always wet.", "Dead or alive, it says. Alive's less paperwork.",
	"I've never been past the Wall. I just write down who doesn't come back.", "You've got the look of someone who reads the small print. No? Nobody does."]


func _talk_finch() -> void:
	_face("finch")
	var w := waiting("finch")
	if w != &"":
		await _report(w)
		return
	if not Journey.flags.get("met_finch", false):
		Journey.flags["met_finch"] = true
		await hosts.dialogue.say([["Finch", "Finch. Bounty clerk. I do the posters, the paying and the sighing."],
			["Finch", "Some folk go over the Wall and decide there's no law out there. They're right. So people put money on my board instead."],
			["Finch", "Bring them back breathing and I pay a quarter more. What you two say to each other out there is your own business. I only write down what I can prove."]])
	var pick := await hosts.dialogue.ask("Finch", HELLO.pick_random(), ["Show me the board.", "How does this work?", "Goodbye."])
	if pick == 0:
		await _read_board()
	elif pick == 1:
		await hosts.dialogue.say([["Finch", "Take a poster. Find them beyond the Wall. Talk, fight, be clever, I'm not your mother."],
			["Finch", "When they've had enough they'll kneel. Bring them in, let them go, or take what they offer. Folk remember which."],
			["Finch", "The plain jobs change every morning. Nobody's ever written a song about them, but they pay."]])


func _report(id: StringName) -> void:
	var key := Bounty.key_of(id)
	if key == "":
		await _turn_in(id, "finch")
		return
	var lines: Array = Bounty.ROGUES[key].get(SideQuests.fates().get(key, "killed"), [])
	if not lines.is_empty():
		await hosts.dialogue.say(lines)
	SideQuests.complete_step(id)


func _read_board() -> void:
	await board.read(hosts.player)


# ---------------------------------------------------------- things to look at

## Stone frogs start their own quest the first time you pat one.
func _thing_list() -> Dictionary:
	var out := {}
	for id in SideQuests.active():
		var st := SideQuests.step(id)
		if st.get("kind", "") == "look":
			for i in st.spots.size():
				if not i in SideQuests.state(id).found:
					out["%s/%d" % [id, i]] = st
	for id in SideQuests.Data.QUESTS:
		var q: Dictionary = SideQuests.Data.QUESTS[id]
		if q.giver == "" and SideQuests.can_offer(id):
			for i in q.steps[0].spots.size():
				out["%s/%d" % [id, i]] = q.steps[0]
	return out


func _refresh() -> void:
	var want := _thing_list()
	for k in _things.keys():
		if not want.has(k):
			_things[k].queue_free()
			_things.erase(k)
	for k in want:
		if _things.has(k):
			continue
		var i := int(String(k).get_slice("/", 1))
		var spot: Array = want[k].spots[i]
		var p := Props.make(want[k].get("prop", "paper"), hash(k))
		add_child(p)
		var door: Vector3 = folk._door(spot[0])
		var out: Vector3 = folk._outward(spot[0], door)
		p.global_position = folk._ground(door + Vector3(0, 1, 0) + out * float(spot[2]) + Vector3(out.z, 0, -out.x) * float(spot[1]))
		p.rotation.y = atan2(out.x, out.z)
		_things[k] = p
	for key in _signs:
		_signs[key].queue_free()
	_signs.clear()


func _nearest_key() -> String:
	var best := ""
	var bd := INF
	for k in _things:
		var d: float = _things[k].global_position.distance_squared_to(hosts.player.global_position)
		if d < bd:
			bd = d
			best = k
	return best


func _nearest_thing() -> Vector3:
	var k := _nearest_key()
	return _things[k].global_position if k != "" else Vector3(0, -999, 0)


func _thing_quest() -> StringName:
	var id := StringName(_nearest_key().get_slice("/", 0))
	return id if SideQuests.is_active(id) else &""


func _use_thing() -> void:
	var k := _nearest_key()
	if k == "":
		return
	var id := StringName(k.get_slice("/", 0))
	if not SideQuests.is_active(id):
		SideQuests.accept(id)
	var st := SideQuests.step(id)
	var n := int(SideQuests.state(id).n)
	var last := SideQuests.progress(id, int(k.get_slice("/", 1)))
	_refresh()
	var each: Array = st.get("each", [])
	if not each.is_empty():
		await hosts.dialogue.say(each[mini(n, each.size() - 1)])
	if not last:
		return
	var o := {}
	if st.has("options"):
		o = st.options[await hosts.dialogue.ask("", st.ask, st.options.map(func(x): return x.text))]
		if o.has("lines"):
			await hosts.dialogue.say(o.lines)
	SideQuests.complete_step(id, o)


# ---------------------------------------------------------------- what to see

func _process(delta: float) -> void:
	if hud == null or hosts == null or not is_instance_valid(hosts.player):
		return
	hud.visible = not hosts.intro_active and not hosts.dialogue.is_open and not board.is_open
	_t -= delta
	if _t <= 0.0:
		_t = 0.5
		_put_signs()
	SkillBar.keep_clear(_signs.values(), delta)
	var id := SideQuests.tracked()
	var st := SideQuests.step(id) if id != &"" else {}
	var at := Vector3.INF
	var label := ""
	if not st.is_empty() and SideQuests.def(id).has("town"):
		# All of it happens in a town beyond the Wall: the shaft that leads there, by its own name.
		var o := BeyondTowns.frame(SideQuests.def(id).town).origin
		var near: StringName = MainQuest.nearest_open_spawn(Vector2(o.x, o.z))
		at = story._shaft_waypoint(near) if story else Vector3.INF
		label = MainQuest.shaft_for(near)
	elif st.has("site"):
		var spawn: StringName = st.site.spawn
		if not GateLocks.is_open(spawn):   # sealed: the open gate nearest to it
			spawn = MainQuest.nearest_open_spawn(BeyondTravel.SPAWNS[spawn].xz)
		at = story._shaft_waypoint(spawn) if story else Vector3.INF
		label = MainQuest.shaft_for(spawn)
	elif st.get("kind", "") == "talk":
		var key: String = st.npc
		if st.has("also") and where(st.also).distance_to(hosts.player.global_position) < where(key).distance_to(hosts.player.global_position):
			key = st.also
		at = where(key)
		label = "Finch" if key == "finch" else PeopleRoster.short(key)
		if at.y < -900.0:
			at = Vector3.INF
	elif st.get("kind", "") == "look":
		var bd := INF
		for k in _things:
			if String(k).begins_with(String(id) + "/"):
				var d: float = _things[k].global_position.distance_to(hosts.player.global_position)
				if d < bd:
					bd = d
					at = _things[k].global_position
		label = "Look"
	hud.point(at, label, hosts.player.global_position)


## "!" over people with something to ask, "?" over people waiting for you.
func _put_signs() -> void:
	var want := {}
	for q in SideQuests.Data.QUESTS.values():
		if q.giver != "" and not want.has(q.giver) and SideQuests.offer_from(q.giver) != &"":
			want[q.giver] = "!"
	for id in SideQuests.active():
		var st := SideQuests.step(id)
		if st.get("kind", "") == "talk" and not SideQuests.def(id).has("town"):
			for k in [st.npc, st.get("also", "")]:
				if k != "":
					want[k] = "?"
	for key in _signs.keys():
		if not want.has(key):
			_signs[key].queue_free()
			_signs.erase(key)
	for key in want:
		if not _signs.has(key):
			var l := Label3D.new()
			l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
			l.font_size = 96
			l.pixel_size = 0.005
			l.outline_size = 22
			l.modulate = Color(1.0, 0.84, 0.4)
			l.outline_modulate = Color(0.2, 0.1, 0.03)
			l.visibility_range_end = 60.0
			add_child(l)
			_signs[key] = l
		_signs[key].text = want[key]
		_signs[key].visible = present(key) and not hosts.intro_active and not QuestCorner.hidden() and not TalkView.names_away()
		_signs[key].global_position = where(key) + Vector3(0, 2.55, 0)
