class_name PeopleOutpost
extends Node
## The regulars in the outpost: they live their day (haunts by the hour,
## the tavern in the evening, the inn at night, away on their own runs some
## days), greet or glare as you pass, snipe at their rivals, and talk with
## you: chat, gossip, their personal scenes, quarrels to settle, gifts,
## joining your next crossing, making peace.
## People (autoload) adds this to main.tscn; it uses OutpostHosts for the
## E prompt and the dialogue box.

const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LongSleep := preload("res://scripts/story/long_sleep.gd")
const Whispers := preload("res://scripts/outpost/town/town_whispers.gd")
const ADVENTURER := "res://scenes/characters/adventurer.tscn"
const BARK_RANGE := 9.0
const BARK_COOLDOWN := 45.0
## Fallback spots if the town has no door for a building.
const FALLBACK_SPOTS := [Vector3(6, 0, -8), Vector3(-38, 0, -80), Vector3(48, 0, -95), Vector3(0, 0, -78), Vector3(30, 0, -24), Vector3(-20, 0, -40)]

var people: Node
var hosts: OutpostHosts
var main: Node
var player: Node3D
var hud: PeopleHud
var npcs: Dictionary = {}       # key -> Adventurer
var _spot_cache: Dictionary = {}
var _bark_cd: Dictionary = {}
var _bark_t := 2.0
var _routine_t := 0.0
var _busy := false


func _ready() -> void:
	main = get_parent()
	player = main.get_node_or_null("Player")
	hud = PeopleHud.new()
	hud.name = "PeopleHud"
	add_child(hud)
	# OutpostHosts is added by Journey on the same ready signal; wait for it.
	for i in 10:
		hosts = main.get_node_or_null("OutpostHosts") as OutpostHosts
		if hosts:
			break
		await get_tree().process_frame
	people.notice.connect(_on_notice)
	await _spawn_all()
	if not is_inside_tree():
		return
	if is_instance_valid(hosts):
		Whispers.register(hosts, get_tree())
		Spyglass.register(hosts, get_tree())
	_after_raid.call_deferred()


func _exit_tree() -> void:
	if people and people.notice.is_connected(_on_notice):
		people.notice.disconnect(_on_notice)


func _on_notice(text: String) -> void:
	# Thefts happen in the dark: show it once the screen is back.
	await get_tree().create_timer(2.5 if text.contains("\n") else 0.1, false).timeout
	if is_inside_tree():
		hud.notice(text, 7.0 if text.contains("\n") else 4.5)


# ------------------------------------------------------------------ spawning

func _spawn_all() -> void:
	for key in PeopleRoster.REGULARS:
		if people.is_away(key):
			continue
		_spawn(key)
		await Pace.next("person: " + key)
		if not is_inside_tree():   # left for the title while people were arriving
			return


func _spawn(key: String) -> Adventurer:
	var i := PeopleRoster.info(key)
	var a: Adventurer = load(ADVENTURER).instantiate()
	a.name = "Regular_" + key
	a.display_name = i.name
	a.class_id = i.cls
	a.sex = i.sex
	a.walk_speed = 3.4 + PeopleRoster.trait_of(key, "temper") * 0.8
	a.add_to_group("npcs")
	a.add_to_group("people_regulars")
	a.set_meta("people_key", key)
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	brain.notice_range = 6.0
	a.add_child(brain)
	main.add_child(a)
	brain.watch = player
	a.global_position = _spot_for(key) + Vector3(0, 0.2, 0)
	var c := Combat.combatant_of(a)
	if c:
		c.equip(WeaponData.make(i.get("kit", "sword")))
		if i.get("shield", false):
			c.equip(WeaponData.make("shield"))
	Wardrobe.regular(a, key)
	if is_instance_valid(hosts):
		brain.town = hosts.town()
	npcs[key] = a
	if is_instance_valid(hosts):
		var ref: WeakRef = weakref(a)   # they can die (the raid), and the prompt must not cling to them
		hosts.add_interaction(func() -> Vector3: return OutpostHosts.place_of(ref),
			3.0, func() -> String: return _prompt(key), func() -> void: await _talk(key),
			func() -> bool:
				var body: Variant = ref.get_ref()
				return body != null and body.visible and not Combat.is_dead(body) and not hosts.intro_active)
	return a


func _prompt(key: String) -> String:
	var n := PeopleRoster.short(key)
	if people.is_foe(key):
		return "Talk to %s  (hostile)" % n
	if not people.scenes_for(key).is_empty() or not people.disputes_for(key).is_empty():
		return "Talk to %s  (!)" % n
	if people.held_packs.has(key):
		return "Get your pack from %s" % n
	return "Talk to %s" % n


# ------------------------------------------------------------------ the day

func _physics_process(delta: float) -> void:
	_routine_t -= delta
	if _routine_t <= 0.0:
		_routine_t = 6.0
		_routine()
	_bark_t -= delta
	if _bark_t <= 0.0:
		_bark_t = 1.5
		_barks()
	for k in _bark_cd:
		_bark_cd[k] = maxf(_bark_cd[k] - delta, 0.0)


## Where each person should be this hour. Party members wait by the Wall gate.
func _routine() -> void:
	var h := WorldTime.hour()
	for key in npcs:
		var a: Adventurer = npcs[key]
		if not is_instance_valid(a) or Combat.is_dead(a) or Combat.duel_of(a) or RingDuel.holds(a):
			continue
		if _busy and _talking_to == key:
			continue
		var asleep := h >= 23.5 or h < 6.0
		var brain := a.get_node("GuideBrain") as GuideBrain
		if asleep and not people.in_party(key):
			# Off to bed at the inn: walk to the door, then out of sight.
			var door := _door("LastHearthInn")
			if a.visible and a.global_position.distance_to(door) < 3.0:
				_set_present(a, false)
			elif a.visible and not brain.is_moving():
				brain.go_to(door)
			continue
		if not a.visible:
			_set_present(a, true)
			brain.place(_door("LastHearthInn") + Vector3(randf_range(-1.5, 1.5), 0, randf_range(1.0, 2.0)))
		var want := _spot_for(key)
		if a.global_position.distance_to(want) > 4.0 and not brain.is_moving():
			brain.go_to(want)


var _talking_to := ""


func _set_present(a: Adventurer, on: bool) -> void:
	a.visible = on
	a.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var col := a.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.disabled = not on


func _spot_for(key: String) -> Vector3:
	var h := WorldTime.hour()
	var i := PeopleRoster.info(key)
	var haunts: Array = i.get("haunts", [])
	var slot := 0 if h < 12.0 else (1 if h < 18.0 else 2)
	if people.in_party(key):
		return _named_spot("TourWallGate", key)
	var b: String = haunts[slot] if slot < haunts.size() else "LedgeTavern"
	var ck := "%s|%s" % [key, b]
	if not _spot_cache.has(ck):
		var door := _door(b)
		var out := _outward(b, door)
		var side := Vector3(out.z, 0, -out.x)
		var jitter := float(absi(key.hash()) % 100) / 100.0 - 0.5
		_spot_cache[ck] = _ground(door + out * randf_range(2.2, 3.6) + side * (jitter * 2.4 + signf(jitter + 0.001) * 1.5))      # beside the way in, not in it
	return _spot_cache[ck]


func _named_spot(marker: String, key: String) -> Vector3:
	var base: Vector3 = hosts.spot(marker) if is_instance_valid(hosts) else Vector3(0, 0, -168)
	var a := float(absi(key.hash()) % 628) / 100.0
	return _ground(base + Vector3(cos(a), 0, sin(a)) * 3.0)


func _door(building: String) -> Vector3:
	for n in get_tree().get_nodes_in_group("building_doors"):
		if String(n.name) == building + "_Door":
			return (n as Node3D).global_position
	return FALLBACK_SPOTS[absi(building.hash()) % FALLBACK_SPOTS.size()]


## Out of the door, away from the building.
func _outward(building: String, door: Vector3) -> Vector3:
	var b := main.find_child(building, true, false) as Node3D
	if b:
		var d := door - b.global_position
		d.y = 0.0
		if d.length() > 0.1:
			return d.normalized()
	return Vector3(0, 0, 1)


func _ground(p: Vector3) -> Vector3:
	if not is_inside_tree():
		return p
	var space := main.get_viewport().world_3d.direct_space_state if main.get_viewport() else null
	if space == null:
		return p
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 30, 0), p - Vector3(0, 30, 0))
	q.collision_mask = 1
	var hit := space.intersect_ray(q)
	return hit.position if hit else p


# ------------------------------------------------------------------ barks

func _barks() -> void:
	if not is_instance_valid(player) or (is_instance_valid(hosts) and hosts.dialogue.is_open):
		return
	var best := ""
	var best_d := BARK_RANGE
	for key in npcs:
		var a: Adventurer = npcs[key]
		if not is_instance_valid(a) or not a.visible or _bark_cd.get(key, 0.0) > 0.0:
			continue
		var d := a.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = key
	if best != "" and randf() < 0.45:
		_bark_cd[best] = BARK_COOLDOWN * randf_range(0.8, 1.4)
		var line := PeopleMind.bark(people, best)
		_say_over(best, line)
		return
	# Rivals passing each other.
	for pair in PeopleRoster.feuds():
		var a: Node3D = npcs.get(pair[0])
		var b: Node3D = npcs.get(pair[1])
		if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b) or not a.visible or not b.visible:
			continue
		if a.global_position.distance_to(b.global_position) > 8.0 or a.global_position.distance_to(player.global_position) > 25.0:
			continue
		if _bark_cd.get(pair[0], 0.0) > 0.0 or randf() > 0.3:
			continue
		_bark_cd[pair[0]] = BARK_COOLDOWN
		_bark_cd[pair[1]] = BARK_COOLDOWN
		_say_over(pair[0], PeopleMind.snipe(pair[0], pair[1]))
		await get_tree().create_timer(2.2, false).timeout
		if is_instance_valid(b):
			_say_over(pair[1], PeopleMind.snipe(pair[1], pair[0]))
		return


func _say_over(key: String, line: String) -> void:
	var a: Node3D = npcs.get(key)
	if a == null or not is_instance_valid(a):
		return
	PeopleHud.bubble(a, line)
	people.voice.say_at(PeopleRoster.display(key), line, a, player)


# ------------------------------------------------------------------ talking

func _say(lines: Array) -> void:
	await hosts.dialogue.say(lines)


func _ask(key: String, text: String, options: Array) -> int:
	return await hosts.dialogue.ask(PeopleRoster.short(key), text, options)


func _talk(key: String) -> void:
	var a: Adventurer = npcs.get(key)
	if a == null:
		return
	_busy = true
	_talking_to = key
	var brain := a.get_node("GuideBrain") as GuideBrain
	brain.stop()
	brain.face_point(player.global_position)
	people.note_talk(key)
	var who := PeopleRoster.short(key)
	var woken := LongSleep.woken_words(key)
	if not woken.is_empty():      # they were asleep at the Shrine: that comes first, once
		await _say(woken)
		LongSleep.woken_said(key)
	if people.is_foe(key):
		await _talk_foe(key)
	else:
		await _talk_friendly(key, who)
	_busy = false
	_talking_to = ""


func _talk_foe(key: String) -> void:
	var price: int = people.peace_price(key)
	var opts := ["What's your problem with me?"]
	if price > 0:
		opts.append("Let's make peace. (%d gold)" % price)
	opts.append("Leave")
	var pick := await _ask(key, PeopleMind.greeting(people, key), opts)
	match opts[pick]:
		"What's your problem with me?":
			var m: Dictionary = people.last_memory(key)
			var why: String = PeopleLines.MEMORY.get(m.get("tag", ""), {}).get("cross", "") if not m.is_empty() else ""
			await _say([[PeopleRoster.short(key), why if why != "" else "You know what you did."]])
		_:
			if opts[pick].begins_with("Let's make peace"):
				var ask := PeopleLines.MAKE_PEACE_ASK.format({"gold": price})
				var yes := await _ask(key, ask, ["Pay %d gold" % price, "Forget it"])
				if yes == 0 and people.make_peace(key):
					await _say([[PeopleRoster.short(key), PeopleLines.MAKE_PEACE_YES]])
				elif yes == 0:
					await _say([[PeopleRoster.short(key), "You can't afford peace. Figures."]])
				else:
					await _say([[PeopleRoster.short(key), PeopleLines.MAKE_PEACE_NO]])


func _talk_friendly(key: String, who: String) -> void:
	var line := PeopleMind.greeting(people, key)
	while is_inside_tree():
		var opts: Array = []
		var acts: Array = []
		for id in people.scenes_for(key).slice(0, 1):
			opts.append(PeopleLines.SCENES[id].title)
			acts.append(["scene", id])
		for id in people.disputes_for(key).slice(0, 1):
			opts.append(PeopleLines.DISPUTES[id].title)
			acts.append(["dispute", id])
		if people.held_packs.has(key):
			opts.append("Could I have my pack back?")
			acts.append(["pack", ""])
		opts.append("How are things?")
		acts.append(["chat", ""])
		opts.append("What do you make of the others?")
		acts.append(["gossip", ""])
		if people.in_party(key):
			opts.append("Let's part ways for now.")
			acts.append(["leave", ""])
		else:
			opts.append("Cross the Wall with me.")
			acts.append(["join", ""])
		if not _gift_choices().is_empty():
			opts.append("I brought you something.")
			acts.append(["gift", ""])
		opts.append("Goodbye.")
		acts.append(["bye", ""])
		var pick := await _ask(key, line, opts)
		var act: Array = acts[pick]
		match act[0]:
			"bye":
				return
			"chat":
				await _say(PeopleMind.chat(people, key))
				line = "Anything else?"
			"gossip":
				await _gossip(key)
				line = "What else?"
			"join":
				var no: String = people.ask_to_join(key)
				if no == "":
					await _say([[who, PeopleLines.INVITE.yes.pick_random()]])
					hud.notice("%s will cross the Wall with you. They'll wait at the Wall gate." % who)
				else:
					await _say([[who, no]])
				line = "Anything else?"
			"leave":
				people.leave_party(key)
				await _say([[who, PeopleLines.INVITE.leave.pick_random()]])
				line = "Something else?"
			"gift":
				await _gift(key)
				line = "Anything else?"
			"pack":
				var p: Dictionary = people.held_packs[key]
				people.held_packs.erase(key)
				Combat.give_loot(player, p.get("items", []), int(p.get("gold", 0)))
				people.change(key, 2.0, "saved", false)
				await _say([[who, "Here. Every coin, every scrap. I counted twice so you wouldn't have to."]])
				line = "Anything else?"
			"scene":
				await _scene(act[1])
				line = "Anything else?"
			"dispute":
				await _dispute(act[1])
				return


func _gossip(key: String) -> void:
	var others: Array = []
	for o in PeopleRoster.REGULARS:
		if o != key and int(people.talks.get(o, 0)) > 0:
			others.append(o)
	# Rivals first: that's where the stories are.
	others.sort_custom(func(x, y): return people.opinion(key, x) < people.opinion(key, y))
	if others.is_empty():
		await _say([[PeopleRoster.short(key), "Who? You've not met anyone yet. Go and say hello to people."]])
		return
	var pick_from: Array = others.slice(0, 4)
	var names := pick_from.map(func(o): return PeopleRoster.short(o))
	names.append("Never mind.")
	var pick := await _ask(key, "About whom?", names)
	if pick >= pick_from.size():
		return
	await _say([[PeopleRoster.short(key), PeopleMind.opinion_line(people, key, pick_from[pick])]])


func _gift_choices() -> Array:
	var list: Array = []
	for i in PlayerData.bag.size():
		var it := PlayerData.item(PlayerData.bag[i].id)
		if it.get("kind", "") in ["quest"]:
			continue
		list.append([i, int(it.get("value", 0)), str(it.get("name", PlayerData.bag[i].id))])
	list.sort_custom(func(x, y): return x[1] > y[1])
	return list.slice(0, 3)


func _gift(key: String) -> void:
	var list := _gift_choices()
	var opts := list.map(func(x): return "%s  (%d gold)" % [x[2], x[1]])
	opts.append("Never mind.")
	var pick := await _ask(key, "Oh? What is it?", opts)
	if pick >= list.size():
		return
	var reply: String = people.give_gift(key, list[pick][0])
	await _say([[PeopleRoster.short(key), reply]])


func _scene(id: String) -> void:
	var s: Dictionary = PeopleLines.SCENES[id]
	var who := PeopleRoster.short(s.who)
	await _say(people._fill(s.lines, {"@": who}))
	var opts: Array = []
	var idx: Array = []
	for i in s.options.size():
		var o: Dictionary = s.options[i]
		if o.has("need_gold") and PlayerData.gold < int(o.need_gold):
			continue
		opts.append(o.text)
		idx.append(i)
	var pick := await _ask(s.who, s.ask, opts)
	var reply: Array = people.resolve_scene(id, idx[pick])
	if not reply.is_empty():
		await _say(reply)


func _dispute(id: String) -> void:
	var d: Dictionary = PeopleLines.DISPUTES[id]
	var a_key: String = d.a
	var b_key: String = d.b
	# Fetch the other one over so the quarrel happens in person.
	var other: String = b_key if _talking_to == a_key else a_key
	var on: Adventurer = npcs.get(other)
	if on and is_instance_valid(on) and on.visible:
		var ob := on.get_node("GuideBrain") as GuideBrain
		var near: Adventurer = npcs[_talking_to]
		ob.go_to(near.global_position + (player.global_position - near.global_position).normalized().rotated(Vector3.UP, 1.2) * 2.0)
		await get_tree().create_timer(1.2, false).timeout
	var names := {"@a": PeopleRoster.short(a_key), "@b": PeopleRoster.short(b_key)}
	await _say(people._fill(d.lines, names))
	var opts: Array = []
	var sides: Array = []
	for o in d.options:
		if o.has("gold") and PlayerData.gold < -int(o.gold):
			continue
		opts.append(o.text)
		sides.append(o)
	opts.append("This isn't my fight.")
	sides.append({})
	var pick := await _ask(_talking_to, "Well?", opts)
	var chosen: Dictionary = sides[pick]
	if chosen.is_empty():
		await _say([[names["@a"], "Coward."], [names["@b"], "Ha. Smart."]] if PeopleRoster.trait_of(a_key, "temper") > 0.5 else [[names["@a"], "Fine. Stay out of it."]])
		people.change(a_key, -2.0, "", false)
		people.change(b_key, -2.0, "", false)
		return
	await _say(people.resolve_dispute(id, chosen.side, int(chosen.get("gold", 0))))


# ------------------------------------------------------------------ after a raid

## Back from the land beyond: companions who made it home say so, and the
## greediest of them asks for a share of the haul.
func _after_raid() -> void:
	var r: Dictionary = people._last_raid
	if r.is_empty():
		return
	people._last_raid = {}
	await get_tree().create_timer(2.0, false).timeout
	for key in people.held_packs:
		hud.notice("%s kept your pack safe. Talk to them to get it back." % PeopleRoster.short(key))
	for k in r.get("went", []):
		people.remember(k, "sent_home", 1)
	for k in r.get("left", []):
		people.change(k, -5.0, "abandoned", false)
	var came_home: Array = r.get("home", [])
	if came_home.is_empty():
		return
	for k in came_home:
		people.change(k, 5.0, "fought_together")
		if k in r.get("helped", []):
			people.change(k, 3.0, "saved", false)
	var gained := int(r.get("gained", 0))
	if gained < 20:
		return
	var greedy := ""
	var g := -1.0
	for k in came_home:
		if PeopleRoster.trait_of(k, "greed") > g:
			g = PeopleRoster.trait_of(k, "greed")
			greedy = k
	if g < 0.35:
		return
	var a: Adventurer = npcs.get(greedy)
	if a == null or not is_instance_valid(a) or not is_instance_valid(hosts):
		return
	# They come to you.
	(a.get_node("GuideBrain") as GuideBrain).go_to(player.global_position + player.global_basis.z * -2.0)
	await get_tree().create_timer(2.5, false).timeout
	while hosts.dialogue.is_open:
		await get_tree().create_timer(0.5, false).timeout
	var half := gained / 2 / maxi(came_home.size(), 1)
	var more := int(half * 1.5)
	var opts: Array = []
	for o in PeopleLines.SHARE_OPTIONS:
		opts.append(o.format({"half": half, "more": more}))
	_busy = true
	var pick := await _ask(greedy, PeopleLines.SHARE_ASK.format({"gold": gained}), opts)
	var who := PeopleRoster.short(greedy)
	if pick == 0 and PlayerData.spend_gold(half):
		people.change(greedy, 6.0, "generous")
		await _say([[who, PeopleLines.SHARE_REPLY.fair]])
	elif pick == 1 and PlayerData.spend_gold(more):
		people.change(greedy, 12.0, "generous")
		await _say([[who, PeopleLines.SHARE_REPLY.more]])
	else:
		people.change(greedy, -6.0 - g * 14.0, "stingy")
		for k in came_home:
			if k != greedy:
				people.change(k, -4.0 * PeopleRoster.trait_of(k, "greed"), "stingy", false)
		await _say([[who, PeopleLines.SHARE_REPLY.keep]])
	_busy = false
