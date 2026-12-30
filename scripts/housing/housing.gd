class_name Housing
extends Node
## Storage and land in the outpost: the Stash House keeper (renting space,
## see StorehouseLease) and the seven manors (buying a plot, building on it,
## chests, things on show, sleeping: see Homestead and HomesteadSite).
## Essentials adds one to the outpost scene; it talks through OutpostHosts'
## dialogue box and E prompt, and opens the StashMenu for every store.
##
## Names and lines are placeholders like the rest of the outpost's cast.

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const KEEPER := "Maud Ferrow"
const KEEPER_CLASS := "metal"
const SPAWN_RANGE := 45.0
const EVENING := 19.0
const BODY := ["head", "chest", "hands", "legs", "feet", "back"]

var stash_menu: StashMenu
var hud: Node               # EssentialsHud, for first-time tips (optional)
var hosts: Node
var site: HomesteadSite
var keeper_spot := Vector3.ZERO
var keeper: Node3D

var _scene: Node
var _player: Node3D
var _t := 0.0
var _ready_done := false


## Wires everything up once the town's markers and OutpostHosts exist.
func setup(scene: Node, menu: StashMenu) -> void:
	_scene = scene
	stash_menu = menu
	StorehouseLease.migrate()
	Homestead.update()
	var repaid := Homestead.settle_old()
	var spot: Node3D = null
	for i in 240:
		if not is_instance_valid(scene):
			return
		if spot == null:
			for n in get_tree().get_nodes_in_group("npc_spots"):
				if String(n.name) == "StashHouse_Shopkeeper":
					spot = n
		hosts = scene.get_node_or_null("OutpostHosts")
		if spot and hosts and hosts.has_method("add_interaction"):
			break
		await get_tree().process_frame
	if hosts == null or not hosts.has_method("add_interaction"):
		return
	_player = scene.get_node_or_null("Player") as Node3D
	if spot:
		keeper_spot = spot.global_position
		hosts.call("add_interaction",
			func() -> Vector3: return keeper_spot,
			2.8,
			desk_prompt,
			func() -> void: await stash_desk(),
			func() -> bool: return not hosts.get("intro_active") and not stash_menu.is_open)
	site = HomesteadSite.new()
	site.on_use = use
	scene.add_child(site)
	await site.setup(_find_town(scene), hosts)
	_ready_done = true
	if repaid > 0:
		_save()
		hosts.call("toast", "Cliffside Row is no more. The town has paid back the %d gold you put into your plot." % repaid)
		if old_goods():
			hosts.call("toast", "What you kept there is safe with Maud at the Stash House.")


func _find_town(scene: Node) -> Node3D:
	var t := scene.find_child("Town", true, false)
	return t as Node3D


func _process(delta: float) -> void:
	if not _ready_done:
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 1.0
	_builders_done()
	if site:
		site.refresh()
	if hosts and not hosts.get("intro_active") and SaveGame.intro_done:
		var r := StorehouseLease.reminder()
		if r != "":
			hosts.call("toast", r)
	_keep_keeper()


func _builders_done() -> void:
	var done := Homestead.update()
	if done != "" and hosts:
		hosts.call("toast", "The builders have finished your %s." % done)
		_save()


# --- The keeper's body ----------------------------------------------------------

func _keep_keeper() -> void:
	if keeper_spot == Vector3.ZERO:
		return
	if _player == null or not is_instance_valid(_player):
		_player = _scene.get_node_or_null("Player") as Node3D if is_instance_valid(_scene) else null
		if _player == null:
			return
	var d := _player.global_position.distance_to(keeper_spot)
	if (keeper == null or not is_instance_valid(keeper)) and d < SPAWN_RANGE:
		var a = ADVENTURER.instantiate()
		a.name = "StashKeeper"
		a.display_name = KEEPER
		a.class_id = KEEPER_CLASS
		a.sex = "female"
		a.add_to_group("merchants")
		_scene.add_child(a)
		a.global_position = keeper_spot + Vector3(0, 0.15, 0)
		a.rotation.y = _yaw_to_door()
		keeper = a
	elif keeper and is_instance_valid(keeper) and d > SPAWN_RANGE + 13.0:
		keeper.queue_free()
		keeper = null
	elif keeper and is_instance_valid(keeper) and keeper.global_position.distance_to(keeper_spot) > 1.5:
		keeper.global_position = keeper_spot + Vector3(0, 0.15, 0)


func _yaw_to_door() -> float:
	var door := _scene.find_child("StashHouse_Door", true, false) as Node3D
	if door == null:
		return 0.0
	var to := door.global_position - keeper_spot
	return atan2(-to.x, -to.z)


# --- The Stash House desk -------------------------------------------------------

func desk_prompt() -> String:
	if not StorehouseLease.has_lease():
		return "Rent storage space"
	if StorehouseLease.is_sealed():
		return "Settle your rent (%d gold)" % (StorehouseLease.arrears() + int(StorehouseLease.tier_info().week))
	return "Open your stash"


func _say(lines: Array) -> void:
	var l := []
	for t in lines:
		l.append([KEEPER, t])
	await hosts.dialogue.say(l)


func _ask(text: String, options: Array) -> int:
	return await hosts.dialogue.ask(KEEPER, text, options)


## Things from a plot of before the manors, with no manor yet to keep them in.
static func old_goods() -> bool:
	return not Homestead.owns() and (Stash.used(Stash.HOME) > 0 or Stash.gold(Stash.HOME) > 0)


func stash_desk() -> void:
	StorehouseLease.migrate()
	if old_goods():
		var pick := await _ask("They cleared Cliffside Row, and what you had out there came to me. No charge, no hurry. Buy one of the new plots and I'll send it on.",
			["Show me my things from the old plot", "Something else"])
		if pick == 0:
			await open_store(Stash.HOME)
			return
	if not StorehouseLease.has_lease():
		await _new_customer()
	elif StorehouseLease.is_sealed():
		await _sealed()
	else:
		await _regular()


func _new_customer() -> void:
	if not StorehouseLease.free_week_used():
		await _say([
			"Anything you carry past the Wall, you can lose. Anything you leave with me, you can't. That's the whole trade.",
			"I rent space by the week. First week on a shelf is on the house, so you can see I keep my word.",
		])
		var pick := await _ask("A free week on a shelf?", ["Take the free week", "Show me the bigger spaces", "Tell me about owning land", "Not now"])
		match pick:
			0:
				StorehouseLease.start_free_week()
				_save()
				await _say(["Shelf's yours through day %d. Fifteen spaces. Mind you pay before it runs out, or I lock it till you do." % StorehouseLease.paid_through()])
				await open_store(Stash.STASH)
			1:
				await _choose_tier()
			2:
				await _about_land()
		return
	await _choose_tier()


func _sealed() -> void:
	var owed := StorehouseLease.arrears()
	var week := int(StorehouseLease.tier_info().week)
	await _say(["Your rent ran out on day %d. Nothing's been touched, but it stays locked till you settle up." % StorehouseLease.paid_through()])
	var pick := await _ask("%d gold owed, %d for the week ahead: %d in all." % [owed, week, owed + week],
		["Pay %d gold" % (owed + week), "Not now"])
	if pick != 0:
		return
	var err := StorehouseLease.settle()
	if err != "":
		await _say([err])
		return
	_save()
	await _say(["Good. Paid through day %d." % StorehouseLease.paid_through()])
	await open_store(Stash.STASH)


func _regular() -> void:
	var options := ["Open my space", "Pay rent ahead", "Change my space", "Ask about owning land"]
	if Homestead.owns() and (Stash.used(Stash.STASH) > 0 or Stash.gold(Stash.STASH) > 0):
		options[3] = "Cart it all to my manor"
	var pick := await _ask(StorehouseLease.status_text(), options)
	match pick:
		0:
			await open_store(Stash.STASH)
		1:
			await _pay_ahead()
		2:
			await _choose_tier()
		3:
			if options[3].begins_with("Cart"):
				await _cart_home()
			else:
				await _about_land()


func _pay_ahead() -> void:
	var t := StorehouseLease.tier()
	var week := int(StorehouseLease.tier_info().week)
	var opts := []
	var weeks := [1, 2, 4]
	for w in weeks:
		opts.append("%d week%s (%d gold)" % [w, "" if w == 1 else "s", week * w])
	opts.append("Never mind")
	var pick := await _ask("Paid through day %d. How far ahead?" % StorehouseLease.paid_through(), opts)
	if pick >= weeks.size():
		return
	var err := StorehouseLease.rent(t, weeks[pick])
	if err != "":
		await _say([err])
		return
	_save()
	await _say(["Paid through day %d." % StorehouseLease.paid_through()])


func _choose_tier() -> void:
	var opts := []
	for i in StorehouseLease.TIERS.size():
		var tier: Dictionary = StorehouseLease.TIERS[i]
		var mark := "  (yours)" if i == StorehouseLease.tier() else ""
		opts.append("%s: %d spaces, %d gold a week%s" % [tier.name, tier.stacks, tier.week, mark])
	var can_end := StorehouseLease.has_lease() and Stash.used(Stash.STASH) == 0 and Stash.gold(Stash.STASH) == 0
	opts.append("Give my space back" if can_end else "Never mind")
	var pick := await _ask("Shelf, bay or strongroom?", opts)
	if pick >= StorehouseLease.TIERS.size():
		if can_end:
			StorehouseLease.end_lease()
			_save()
			await _say(["Done. Come back when you've something worth keeping."])
		return
	if pick == StorehouseLease.tier():
		await _pay_ahead()
		return
	var tier: Dictionary = StorehouseLease.TIERS[pick]
	var q := StorehouseLease.quote(pick, 1)
	if q.error != "":
		await _say([q.error])
		return
	var text := "%s. %s" % [tier.name, tier.blurb]
	await _say([text])
	var price := "%d gold for the first week" % q.cost
	if int(q.credit) > 0:
		price += ", with %d off for the days left on your %s" % [q.credit, String(StorehouseLease.tier_info().name).to_lower()]
	var yes := await _ask(price + ".", ["Pay %d gold" % q.cost, "Not now"])
	if yes != 0:
		return
	var err := StorehouseLease.rent(pick, 1)
	if err != "":
		await _say([err])
		return
	_save()
	await _say(["It's yours through day %d. %d spaces." % [StorehouseLease.paid_through(), tier.stacks]])
	await open_store(Stash.STASH)


func _about_land() -> void:
	if Homestead.owns():
		await _say(["You've a home already: %s. Want me to cart your things over there? Ask me any time." % Homestead.manor_name()])
		return
	await _say([
		"Land? The town sells seven plots, and nobody gets two. So choose the one you want to grow old on.",
		"You start with one room, a bed and a trunk. Pay the builders and it grows: four rooms round the hall, then a second storey. No rent, no locks but your own.",
	])
	var opts := Homestead.PLOTS.map(func(p: Dictionary) -> String: return "%s, %d gold" % [p.name, p.price])
	var pick := await _pick(KEEPER, "I can mark one on your compass. Which?", opts)
	if pick < 0 or not hosts.has_method("set_waypoint"):
		return
	hosts.call("set_waypoint", site.plots[pick].gate, Homestead.PLOTS[pick].name, true)
	await _say([Homestead.PLOTS[pick].blurb])


func _cart_home() -> void:
	var free := Stash.capacity(Stash.HOME) - Stash.used(Stash.HOME)
	var n := Stash.move_all(Stash.STASH, Stash.HOME)
	_save()
	if n == 0 and free <= 0:
		await _say(["Your trunk out there is full. Buy a chest or two for your rooms, or sell something."])
		return
	var left := Stash.used(Stash.STASH)
	await _say(["Loaded up and sent to %s.%s" % [Homestead.manor_name(),
		"" if left == 0 else " %d didn't fit; they're still here." % left]])


## Opens the storage screen for either store, if you may use it.
func open_store(where: String) -> void:
	var err := Stash.access_error(where)
	if err != "":
		if hosts:
			hosts.call("toast", err)
		return
	if hud and is_instance_valid(hud) and hud.has_method("tip"):
		hud.call("tip", "stash", Tips.title("stash"), Tips.text("stash"))
	await stash_menu.visit(where)


# --- The manors -------------------------------------------------------------------

func _narrate(text: String) -> void:
	await hosts.dialogue.say([["", text]])


## A question with any number of answers, six at a time. Returns the index, or -1 for "Not now".
func _pick(who: String, text: String, labels: Array, icons := {}) -> int:
	const PAGE := 6
	var page := 0
	while true:
		var part := labels.slice(page * PAGE, (page + 1) * PAGE)
		var pics := {}
		for k in part.size():
			if icons.has(page * PAGE + k):
				pics[k] = icons[page * PAGE + k]
		var more := labels.size() > PAGE
		var got: int = await hosts.dialogue.ask(who, text, part + (["More"] if more else []) + ["Not now"], pics)
		if got < part.size():
			return page * PAGE + got
		if not more or got > part.size():
			return -1
		page = (page + 1) % ceili(float(labels.size()) / PAGE)
	return -1


## Everything one can do at a plot (HomesteadSite.on_use).
func use(what: String, i: int, slot: String, place: int) -> void:
	match what:
		"gate": await plot_gate(i)
		"trunk":
			site.lid("", 0, true)
			await open_store(Stash.HOME)
			site.lid("", 0, false)
		"bed": await use_bed()
		"chest": await _chest(slot, place)
		"place":
			if Homestead.room(slot).kind == "armor":
				await _armor_stand(slot, place)
			else:
				await _show_one(slot, place)


func plot_gate(i: int) -> void:
	var info: Dictionary = Homestead.PLOTS[i]
	if Homestead.plot() != i:
		await _for_sale(i, info)
		return
	var labels := []
	var acts: Array[Callable] = []
	var busy := not Homestead.work().is_empty()
	if busy:
		pass      # one thing at a time
	elif not Homestead.free_slots().is_empty():
		labels.append("Build a room (%d gold)" % Homestead.room_cost())
		acts.append(_add_room)
	elif not Homestead.has_upper():
		labels.append("Raise a second storey (%d gold)" % Homestead.UPPER_COST)
		acts.append(_raise)
	if not busy and not Homestead.rooms().is_empty() and not Homestead.free_kinds().is_empty():
		labels.append("Turn a room into something else (%d gold)" % Homestead.REFIT_COST)
		acts.append(_refit)
	labels.append("Arrive at the gates again" if Homestead.arrives_home() else "Arrive here from now on")
	acts.append(_switch_arrival)
	labels.append("Not now")
	var text := "%s. " % Homestead.manor_name()
	if busy:
		text += "The builders are at work on your %s. It will stand at dawn (about %d hours)." % [Homestead.work_name(), ceili(Homestead.hours_left())]
	elif Homestead.finished():
		text += "Every room is built. What you do with them is up to you."
	elif Homestead.has_upper():
		text += "%d of 3 rooms upstairs are done." % Homestead.built(Homestead.UPSTAIRS)
	elif Homestead.ground_done():
		text += "The ground floor is whole and will carry a second storey: three empty rooms up there, and the way home on your map from then on."
	else:
		text += "%d of 4 rooms round the hall are built. When all four stand, a second storey can go on top." % Homestead.built(Homestead.GROUND)
	var pick: int = await hosts.dialogue.ask("", text, labels)
	if pick < acts.size():
		await acts[pick].call()


## Where you step out when you come home from beyond the Wall, or load the game.
func _switch_arrival() -> void:
	Homestead.set_arrival(not Homestead.arrives_home())
	_save()
	if Homestead.arrives_home():
		await _narrate("From now on every gate brings you home to this door, and so does loading your game. Only the Moonwell keeps its own: if you fall beyond the Wall, you wake there.")
	else:
		await _narrate("You will step out of the gate you came through again, as before.")


func _for_sale(i: int, info: Dictionary) -> void:
	if Homestead.owns():
		await _narrate("%s. %s It's for sale, but the town sells nobody two." % [info.name, info.blurb])
		return
	await _narrate("%s, for sale. %s" % [info.name, info.blurb])
	var pick: int = await hosts.dialogue.ask("", "The deed is %d gold. It comes with a one-room house, a bed and a trunk for %d things. You can only ever own one plot, and there is no selling it back." % [info.price, Homestead.TRUNK],
		["Buy %s (%d gold)" % [info.name, info.price], "Not now"])
	if pick != 0:
		return
	var err := Homestead.buy(i)
	if err != "":
		await _narrate(err)
		return
	_save()
	if hosts.has_method("set_waypoint"):
		hosts.call("set_waypoint", null)
	site.refresh()
	await _narrate("%s is yours, for good. It isn't much of a manor yet, but the door opens and the roof is tight. At the gate you can also choose to arrive here whenever you come back from beyond the Wall." % Homestead.manor_name())


func _add_room() -> void:
	var kind := await _which_kind("What should it be?")
	if kind == "":
		return
	var slots := Homestead.free_slots()
	var at := await _pick("", "%s. %s Where?" % [Homestead.ROOMS[kind].name, Homestead.ROOMS[kind].blurb],
		slots.map(func(s: String) -> String: return _cap(Homestead.SLOTS[s].words)))
	if at < 0:
		return
	await _ordered(Homestead.order_room(kind, slots[at]))


func _raise() -> void:
	await _ordered(Homestead.order_upper())


func _ordered(err: String) -> void:
	if err != "":
		await _narrate(err)
		return
	_save()
	site.refresh()
	await _narrate("The crew starts hauling stone. They work through the night: your %s will stand at dawn." % Homestead.work_name())


func _refit() -> void:
	var slots := Homestead.rooms().keys()
	var at := await _pick("", "Which room? What is on show in it goes to your trunk. The chests stay.",
		slots.map(func(s: String) -> String: return "%s, %s" % [Homestead.ROOMS[Homestead.room(s).kind].name, Homestead.SLOTS[s].words]))
	if at < 0:
		return
	var kind := await _which_kind("What should it become?")
	if kind == "":
		return
	var err := Homestead.refit(slots[at], kind)
	if err != "":
		await _narrate(err)
		return
	_save()
	await hosts.fade_to(1.0, 0.5)
	await site.settled()
	await site.refresh()
	await hosts.fade_to(0.0, 0.6)


func _which_kind(text: String) -> String:
	var kinds := Homestead.free_kinds()
	var pick := await _pick("", text, kinds.map(func(k: String) -> String: return Homestead.ROOMS[k].name))
	return kinds[pick] if pick >= 0 else ""


static func _cap(t: String) -> String:
	return t.left(1).to_upper() + t.substr(1)


# --- Chests, and things on show -----------------------------------------------------

func _chest(slot: String, n: int) -> void:
	if n < int(Homestead.room(slot).chests):
		site.lid(slot, n, true)
		await open_store("manor/%s/%d" % [slot, n])
		site.lid(slot, n, false)
		return
	var pick: int = await hosts.dialogue.ask("", "A chest for this corner holds %d things. This one is %d gold, and four fit in a room." % [Homestead.CHEST, Homestead.chest_cost(slot)],
		["Buy it (%d gold)" % Homestead.chest_cost(slot), "Not now"])
	if pick != 0:
		return
	var err := Homestead.buy_chest(slot)
	if err != "":
		await _narrate(err)
		return
	_save()
	await site.refresh()


static func _icon(id: StringName) -> Texture2D:
	var path := String(PlayerData.item(id).icon)
	return load(path) if path != "" and ResourceLoader.exists(path) else null


## Lets the player choose something in the bag that may stand in this room, or in hand (weapons). "" = nothing.
func _from_bag(kind: String, text: String, skip := []) -> StringName:
	var ids := []
	for e: Dictionary in PlayerData.bag:
		if Homestead.fits(kind, e.id) and not e.id in ids and not String(PlayerData.item(e.id).slot) in skip:
			ids.append(e.id)
	if ids.is_empty():
		await _narrate("You carry nothing in your bag that belongs here.")
		return &""
	var icons := {}
	for k in ids.size():
		var pic := _icon(ids[k])
		if pic:
			icons[k] = pic
	var pick := await _pick("", text, ids.map(func(id: StringName) -> String: return PlayerData.item(id).name), icons)
	return ids[pick] if pick >= 0 else &""


func _put_up(slot: String, place: int, id: StringName) -> void:
	if id != &"" and PlayerData.remove_item(id):
		Homestead.put_up(slot, place, id)
		_shown_changed()


func _shown_changed() -> void:
	_save()
	site.refresh()


## Back into the bag, if there is room for all of it.
func _take(slot: String, place: int) -> void:
	if PlayerData.bag.size() + Homestead.shown(slot, place).size() > PlayerData.bag_capacity:
		hosts.call("toast", "Your bag is too full for that.")
		return
	for id: String in Homestead.take_down(slot, place):
		PlayerData.add_item(StringName(id))
	_shown_changed()


func _show_one(slot: String, place: int) -> void:
	var kind: String = Homestead.room(slot).kind
	var here := Homestead.shown(slot, place)
	if here.is_empty():
		_put_up(slot, place, await _from_bag(kind, "Hang up which one?" if kind == "weapons" else "Put which one here?"))
		return
	var it := PlayerData.item(StringName(here[0]))
	var icons := {}
	if _icon(it.id):
		icons[0] = _icon(it.id)
	var pick: int = await hosts.dialogue.ask("", "%s. %s" % [it.name, it.description], ["Take it with you", "Leave it"], icons)
	if pick == 0:
		_take(slot, place)


func _armor_stand(slot: String, place: int) -> void:
	var here := Homestead.shown(slot, place)
	var worn := BODY.filter(func(s: String) -> bool: return PlayerData.equipment.has(s) and Homestead.fits("armor", PlayerData.equipment[s]))
	var slots := here.map(func(id: String) -> String: return PlayerData.item(StringName(id)).slot)
	if here.is_empty():
		var opts := ["Take off what you wear and put it here"] if not worn.is_empty() else []
		opts += ["Put up a piece from your bag", "Not now"]
		var pick: int = await hosts.dialogue.ask("", "An empty stand, just your size.", opts)
		if pick == opts.size() - 1:
			return
		if pick == 0 and not worn.is_empty():
			_swap(slot, place)
		else:
			_put_up(slot, place, await _from_bag("armor", "Which piece?"))
		return
	var names := ", ".join(here.map(func(id: String) -> String: return PlayerData.item(StringName(id)).name))
	var pick: int = await hosts.dialogue.ask("", names + ".",
		["Change into it" if worn.is_empty() else "Change into it, and leave what you wear here", "Add a piece from your bag", "Put it all in your bag", "Leave it"])
	match pick:
		0: _swap(slot, place)
		1: _put_up(slot, place, await _from_bag("armor", "Which piece?", slots))
		2: _take(slot, place)


## What you wear goes on the stand and what stood there goes on you.
func _swap(slot: String, place: int) -> void:
	var from_stand := Homestead.take_down(slot, place) if not Homestead.shown(slot, place).is_empty() else []
	for s: String in BODY:
		if PlayerData.equipment.has(s) and Homestead.fits("armor", PlayerData.equipment[s]):
			Homestead.put_up(slot, place, PlayerData.equipment[s])
			PlayerData.equipment.erase(s)
	for id: String in from_stand:
		PlayerData.equipment[PlayerData.item(StringName(id)).slot] = StringName(id)
	PlayerData.notifier.changed.emit("equipment")
	_shown_changed()


# --- Your own bed -------------------------------------------------------------------

func use_bed() -> void:
	var late := WorldTime.hour() >= EVENING - 0.5 or WorldTime.hour() < 5.0
	if late:
		await _sleep(true)
		return
	match await hosts.dialogue.ask("", "It is %s. Your own bed, and nobody at the door." % WorldTime.clock_text(), ["Sleep until morning", "Doze until evening", "Not yet"]):
		0: await _sleep(true)
		1: await _sleep(false)


## A whole night counts as one (shops restock, builders finish, the story moves on); a doze only moves the clock.
func _sleep(night: bool) -> void:
	await hosts.fade_to(1.0, 1.0)
	if night:
		var clock := get_node_or_null("/root/GameClock")
		var before := WorldTime.minutes
		SaveGame.nights_slept += 1
		var left := 5.0      # GameClock sees the night and moves on to the morning itself
		while clock and WorldTime.minutes < before + 30.0 and left > 0.0:
			await get_tree().process_frame
			left -= get_process_delta_time()
	else:
		WorldTime.advance_to_hour(EVENING)
	var h := Combat.health_of(_player) if is_instance_valid(_player) else null
	if h and not h.is_dead():
		h.heal(h.max_health, false)
	_builders_done()
	await site.settled()
	await site.refresh()      # what they built overnight stands when you open your eyes
	await hosts.fade_to(0.0, 1.2)
	_save()
	hosts.call("toast", "%s. You feel rested." % WorldTime.clock_text())


func _save() -> void:
	var journey := get_node_or_null("/root/Journey")
	if SaveGame.loaded and journey:
		journey.add_gold(0)   # mirrors gold into SaveGame and writes the save
	else:
		PlayerData.save(false)
