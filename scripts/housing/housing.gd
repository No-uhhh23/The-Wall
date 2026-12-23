class_name Housing
extends Node
## Storage and land in the outpost: the Stash House keeper (renting space,
## see StorehouseLease) and Cliffside Row (buying a plot and building on it,
## see Homestead and HomesteadSite). Essentials adds one to the outpost
## scene; it talks through OutpostHosts' dialogue box and E prompt, and
## opens the StashMenu for either store.
##
## Names and lines are placeholders like the rest of the outpost's cast.

const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const KEEPER := "Maud Ferrow"
const KEEPER_CLASS := "metal"
const SPAWN_RANGE := 45.0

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
	site.on_gate = plot_gate
	site.on_storage = func(_i: int) -> void: await open_store(Stash.HOME)
	scene.add_child(site)
	await site.setup(_find_town(scene), hosts)
	_ready_done = true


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
	if Homestead.update() and hosts:
		hosts.call("toast", "The builders have finished your %s." % String(Homestead.stage_info().name).to_lower())
		_save()
	if site:
		for i in site.plots.size():
			site.rebuild(i)
	if hosts and not hosts.get("intro_active") and SaveGame.intro_done:
		var r := StorehouseLease.reminder()
		if r != "":
			hosts.call("toast", r)
	_keep_keeper()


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


func stash_desk() -> void:
	StorehouseLease.migrate()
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
	var home_ok := Stash.access_error(Stash.HOME) == ""
	if home_ok and (Stash.used(Stash.STASH) > 0 or Stash.gold(Stash.STASH) > 0):
		options[3] = "Cart it all to my land"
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
	var lines := [
		"Land? Out on Cliffside Row, west along the Cliff Walk. Four plots, a view off the edge, deeds sold on the spot.",
		"Buy one and it's fenced with a strongbox. Pay the builders and you'll have a shed, then a proper storehouse. No rent, no locks but your own.",
	]
	if Homestead.owns():
		lines = ["You've land already: %s. Want me to cart your things over there? Ask me any time." % Homestead.plot_info().name]
	await _say(lines)
	if not Homestead.owns() and hosts.has_method("set_waypoint"):
		hosts.call("set_waypoint", _nearest_plot_gate(), "Cliffside Row", true)


func _nearest_plot_gate() -> Vector3:
	var best := Vector3.ZERO
	var bd := INF
	if site == null:
		return best
	for p in site.plots:
		var d: float = keeper_spot.distance_to(p.gate)
		if d < bd:
			bd = d
			best = p.gate
	return best


func _cart_home() -> void:
	var free := Stash.capacity(Stash.HOME) - Stash.used(Stash.HOME)
	var n := Stash.move_all(Stash.STASH, Stash.HOME)
	_save()
	if n == 0 and free <= 0:
		await _say(["Your place out there is full. Build bigger, or sell something."])
		return
	var left := Stash.used(Stash.STASH)
	await _say(["Loaded up and sent to %s.%s" % [Homestead.plot_info().name,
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


# --- Cliffside Row ---------------------------------------------------------------

func _narrate(text: String) -> void:
	await hosts.dialogue.say([["", text]])


func plot_gate(i: int) -> void:
	var info: Dictionary = Homestead.PLOTS[i]
	if Homestead.plot() != i:
		if Homestead.owns():
			await _narrate("%s. %s It's for sale, but you have land of your own." % [info.name, info.blurb])
			return
		await _narrate("%s, for sale. %s" % [info.name, info.blurb])
		var pick: int = await hosts.dialogue.ask("", "The deed is %d gold. It comes fenced, with a strongbox for %d things." % [info.price, Homestead.STAGES[0].stacks],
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
		site.rebuild(i, true)
		await _narrate("%s is yours. A fence goes up while you watch, and the strongbox is already by the gate." % info.name)
		return
	if Homestead.building() >= 0:
		var h := Homestead.hours_left()
		await _narrate("The builders are raising your %s. It will stand at dawn (about %d hours)." % [String(Homestead.stage_info(Homestead.building()).name).to_lower(), ceili(h)])
		return
	var nx := Homestead.next_stage()
	if nx.is_empty():
		await _narrate("%s. Your storehouse, your relics on the counter, and nobody's rent but your own." % info.name)
		return
	var pick: int = await hosts.dialogue.ask("", "%s: %s It will hold %d things." % [nx.name, nx.blurb, nx.stacks],
		["Pay the builders %d gold" % nx.cost, "Not now"])
	if pick != 0:
		return
	var err := Homestead.order_next()
	if err != "":
		await _narrate(err)
		return
	_save()
	site.rebuild(i, true)
	await _narrate("The crew starts hauling stone. They work through the night: it will stand at dawn.")


func _save() -> void:
	var journey := get_node_or_null("/root/Journey")
	if SaveGame.loaded and journey:
		journey.add_gold(0)   # mirrors gold into SaveGame and writes the save
	else:
		PlayerData.save(false)
