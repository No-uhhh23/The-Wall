extends SceneTree
## Headless check of storage and land (scripts/housing/): renting at the
## Stash House (tiers, rent, sealing, arrears, credit, the free week, old
## saves), Cliffside Row (buying, building overnight, home storage, carting
## things over) and the outpost side (keeper desk and plot prompts, the
## dialogue flows, plots built and walkable, compass marker, relic shelf).
##   godot --headless --path . --script res://tests/housing_test.gd
## Uses (and erases) the save slot, like the other save tests.

var fails := 0
var checks := 0
var _answers: Array = []
var _flow_done := false


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _init() -> void:
	_run.call_deferred()


func _fresh(gold: int) -> void:
	SaveGame.new_game("metal", "male")
	SaveGame.extra.clear()
	PlayerData.started = false
	PlayerData.ensure_started()
	PlayerData.gold = gold
	WorldTime.frozen = true
	WorldTime.set_time(1, 10.0)


func _run() -> void:
	# --- Renting ----------------------------------------------------------------
	_fresh(100)
	StorehouseLease.migrate()
	ok(not StorehouseLease.has_lease(), "new journey rents nothing")
	PlayerData.add_item(&"cinder_ore", 3)
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 1) != "", "no lease, no storing")
	ok(StorehouseLease.start_free_week() == "", "free first week")
	ok(StorehouseLease.capacity() == 15 and StorehouseLease.paid_through() == 7, "free week = shelf through day 7")
	ok(StorehouseLease.start_free_week() != "", "free week only once")
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 3) == "", "store ore on the shelf")
	ok(Stash.deposit_gold(20) == "" and Stash.gold() == 20, "store gold")
	WorldTime.set_time(7, 23.0)
	ok(StorehouseLease.days_left() == 1 and not StorehouseLease.is_sealed(), "last day still open")
	ok(StorehouseLease.reminder() != "", "reminded on the last day")
	ok(StorehouseLease.reminder() == "", "reminded once a day")
	WorldTime.set_time(8, 6.0)
	ok(StorehouseLease.is_sealed(), "sealed after the rent runs out")
	ok(Stash.withdraw(0, 1) != "" and Stash.withdraw_gold(5) != "", "sealed: nothing comes out")
	ok(StorehouseLease.arrears() == 2, "one day owed on a shelf = 2 gold (got %d)" % StorehouseLease.arrears())
	WorldTime.set_time(40, 6.0)
	ok(StorehouseLease.days_overdue() == StorehouseLease.ARREARS_CAP_DAYS, "arrears are capped")
	ok(StorehouseLease.arrears() == 16, "14 days of shelf = 16 gold (got %d)" % StorehouseLease.arrears())
	var g := PlayerData.gold
	ok(StorehouseLease.settle() == "", "settle up")
	ok(PlayerData.gold == g - 24, "paid arrears + a week (24), paid %d" % (g - PlayerData.gold))
	ok(StorehouseLease.paid_through() == 46 and not StorehouseLease.is_sealed(), "open again through day 46")
	ok(Stash.items().size() == 1 and Stash.gold() == 20, "nothing was lost while sealed")
	# Upgrading credits unused days; extending has a limit.
	WorldTime.set_time(43, 6.0)   # 4 days left on the shelf
	var q := StorehouseLease.quote(1, 1)
	ok(q.credit == 4 and q.cost == 21, "bay costs 25 - 4 credit = 21 (got %s)" % q)
	g = PlayerData.gold
	ok(StorehouseLease.rent(1, 1) == "" and PlayerData.gold == g - 21, "switch to a bay")
	ok(StorehouseLease.capacity() == 35 and StorehouseLease.paid_through() == 49, "bay through day 49")
	ok(StorehouseLease.quote(1, 4).error != "", "can't pay more than 4 weeks ahead")
	PlayerData.gold = 200
	ok(StorehouseLease.rent(1, 2) == "" and StorehouseLease.paid_through() == 63, "extend 2 weeks")
	PlayerData.gold = 3
	ok(StorehouseLease.rent(2, 4) != "", "can't afford a month of strongroom")
	ok(StorehouseLease.end_lease() != "", "can't give back a space with things in it")
	ok(StorehouseLease.status_text().begins_with("Storage bay"), "status names the space")
	# Downsizing below what you keep is refused.
	PlayerData.gold = 500
	for i in 16:
		PlayerData.add_item(&"arming_sword", 1)
	for i in 16:
		Stash.deposit(_bag_index(&"arming_sword"), 1)
	ok(Stash.used() == 17, "17 things stored (got %d)" % Stash.used())
	ok(StorehouseLease.quote(0, 1).error != "", "a shelf can't hold 17 things")
	# Old saves keep their stash.
	_fresh(0)
	SaveGame.extra["stash"] = {"items": [{"id": "cinder_ore", "count": 4}, {"id": "arming_sword", "count": 1}], "gold": 9}
	StorehouseLease.migrate()
	ok(StorehouseLease.tier() == 0 and StorehouseLease.days_left() == 7, "old stash gets a week on a shelf")
	ok(Stash.withdraw(0, 1) == "", "and stays usable")

	# --- Land -------------------------------------------------------------------
	_fresh(1000)
	ok(Homestead.buy(0) != "", "can't buy Hillcrest with 1000")
	_fresh(1250)
	ok(Homestead.buy(2) == "", "buy Lanternview")
	ok(PlayerData.gold == 350 and Homestead.owns() and Homestead.stage() == 0, "paid 900, plot fenced")
	ok(Homestead.buy(1) != "", "one plot only")
	ok(Homestead.capacity() == 12, "strongbox holds 12")
	PlayerData.add_item(&"cinder_ore", 2)
	ok(Stash.deposit(_bag_index(&"cinder_ore"), 2, Stash.HOME) == "", "store at home")
	WorldTime.set_time(3, 14.0)
	ok(Homestead.order_next() != "", "can't afford the shed (450) with 350")
	PlayerData.gold = 550
	ok(Homestead.order_next() == "" and PlayerData.gold == 100, "order the shed (450)")
	ok(Homestead.building() == 1 and Homestead.capacity() == 12, "still a strongbox while building")
	ok(Homestead.order_next() != "", "one job at a time")
	WorldTime.set_time(4, 5.5)
	ok(not Homestead.update(), "not done before dawn")
	WorldTime.set_time(4, 6.0)
	ok(Homestead.update() and Homestead.stage() == 1 and Homestead.capacity() == 40, "shed stands at dawn")
	ok(Stash.items(Stash.HOME).size() == 1, "things at home kept through the build")
	# The keeper's cart.
	StorehouseLease.start_free_week()
	PlayerData.add_item(&"cinder_ore", 5)
	Stash.deposit(_bag_index(&"cinder_ore"), 5)
	Stash.deposit_gold(30)
	ok(Stash.move_all(Stash.STASH, Stash.HOME) == 5, "cart moves the ore")
	ok(Stash.used(Stash.STASH) == 0 and Stash.gold(Stash.STASH) == 0 and Stash.gold(Stash.HOME) == 30, "and the gold")
	ok(int(Stash.items(Stash.HOME)[0].count) == 7, "ore stacked at home")

	# --- The outpost --------------------------------------------------------------
	_fresh(5000)
	SaveGame.intro_done = true
	root.get_node("Journey").set("intro_pending", false)
	change_scene_to_file("res://scenes/main.tscn")
	var housing: Housing = null
	for i in 600:
		await process_frame
		var s := current_scene
		if s and s.get_node_or_null("Housing") and s.get_node("Housing").site:
			housing = s.get_node("Housing")
			break
	ok(housing != null, "Housing added to the outpost")
	if housing == null:
		_done()
		return
	var main := current_scene
	var hosts: Node = main.get_node("OutpostHosts")
	var site := housing.site
	ok(site.plots.size() == 4, "four plots on Cliffside Row")
	ok(_has_interaction(hosts, "Rent storage space"), "keeper offers storage")
	ok(_has_interaction(hosts, "Look at Hillcrest (1400 gold)"), "plot sign offers Hillcrest")
	ok(housing.keeper_spot != Vector3.ZERO, "keeper stands behind the Stash House counter")
	# Free week through the keeper's dialogue, then the screen opens.
	await _flow(housing.stash_desk, [0])
	ok(StorehouseLease.has_lease() and StorehouseLease.tier() == 0, "dialogue: took the free week")
	ok(housing.stash_menu.is_open and housing.stash_menu.where == Stash.STASH, "stash screen opened")
	housing.stash_menu.close()
	ok(_has_interaction(hosts, "Open your stash"), "prompt becomes 'Open your stash'")
	# Upgrade to a bay through the dialogue: Change my space -> bay -> pay.
	var g2 := PlayerData.gold
	await _flow(housing.stash_desk, [2, 1, 0])
	ok(StorehouseLease.tier() == 1 and PlayerData.gold < g2, "dialogue: rented a bay")
	housing.stash_menu.close()
	# Buy Oakshade at its sign.
	await _flow(housing.plot_gate.bind(3), [0])
	ok(Homestead.plot() == 3, "dialogue: bought Oakshade")
	await _frames(2)
	ok(site.plots[3].storage is Vector3, "strongbox placed")
	ok(_has_interaction(hosts, "Open your storage"), "storage prompt at home")
	ok(_has_interaction(hosts, "Plan building work"), "gate offers building work")
	ok(_has_interaction(hosts, "Read the sign (Hillcrest)"), "other plots no longer for sale to you")
	# Order the shed; scaffolding until dawn.
	await _flow(housing.plot_gate.bind(3), [0])
	ok(Homestead.building() == 1, "dialogue: builders hired")
	ok(site.plots[3].node.find_child("*", true, false) != null, "scaffolding up")
	WorldTime.minutes = Homestead.ready_at() + 1.0
	await _wait(1.3)
	ok(Homestead.stage() == 1, "shed finished by Housing at dawn")
	ok(site.plots[3].node.find_child("Home_oakshade", true, false) != null, "shed built")
	# Walk from the gate into the shed to the storage spot.
	var player: Adventurer = main.get_node("Player")
	player.get_node("PlayerController").set_physics_process(false)
	ok(await _walk(player, [site.plots[3].gate + Vector3(0, 0, 1.0), site.plots[3].gate, site.plots[3].storage]), "walk gate -> into the shed")
	# Then the storehouse, with a relic on the counter.
	SaveGame.extra["homestead"].stage = 2
	var relic_id := _a_relic()
	if relic_id != &"":
		Stash._add(relic_id, 1, Stash.HOME)
	site.rebuild(3, true)
	await _frames(3)
	var house := site.plots[3].node.find_child("Home_oakshade", true, false) as Node3D
	ok(house != null, "storehouse built")
	ok(relic_id == &"" or site.plots[3].node.find_child("Relic0", true, false) != null, "relic glows on the counter")
	ok(await _walk(player, [site.plots[3].gate + Vector3(0, 0, 1.0), site.plots[3].gate, site.plots[3].storage]), "walk gate -> up the steps -> into the storehouse")
	ok(_footprint_clear(main, site, 3), "storehouse doesn't overlap the town")
	for i in 4:
		ok(_footprint_clear(main, site, i, true), "%s yard is clear of town buildings" % Homestead.PLOTS[i].name)
	# The heads of beaten bosses hang by the door, and only of those beaten.
	PlayerData.bosses_slain = ["ashmaw", "azkar", "sandmaw"]
	SaveGame.extra["homestead"].stage = 2
	site.rebuild_all()
	var hung := []
	for i in 200:
		await process_frame
		hung = site.find_children("Trophy_*", "Node3D", true, false).filter(func(n: Node) -> bool: return not n.is_queued_for_deletion())
		if hung.size() == 2:
			break
	ok(hung.size() == 2, "two trophies for two beaten bosses (%d)" % hung.size())
	PlayerData.bosses_slain = []

	# Every plot, every stage: you can walk from the gate to the storage.
	for i in 4:
		for st in [0, 1, 2]:
			SaveGame.extra["homestead"].plot = i
			SaveGame.extra["homestead"].stage = st
			site.rebuild_all()
			await _frames(3)
			ok(await _walk(player, [site.plots[i].gate + Vector3(0, 0, 1.0), site.plots[i].gate, site.plots[i].gate - Vector3(0, 0, 2.2), site.plots[i].storage]),
				"walk to the storage at %s, stage %d" % [Homestead.PLOTS[i].name, st])
			if st == 2:
				ok(_footprint_clear(main, site, i), "%s storehouse doesn't overlap the town" % Homestead.PLOTS[i].name)
	SaveGame.extra["homestead"].plot = 3
	site.rebuild_all()
	await _frames(3)
	# Compass.
	var hud: EssentialsHud = main.get_node_or_null("EssentialsHud")
	if hud:
		hud._scan()
		ok(hud._markers.any(func(m): return m.kind == "land" and m.label == "Oakshade"), "compass marks your land")
	# Home storage screen.
	housing.open_store(Stash.HOME)
	ok(housing.stash_menu.is_open and housing.stash_menu._title.text == "OAKSHADE", "home storage screen")
	housing.stash_menu.close()
	_done()


func _done() -> void:
	SaveGame.erase()
	print("RESULT housing: %d/%d checks passed" % [checks - fails, checks])
	quit(1 if fails > 0 else 0)


## Runs a dialogue flow, answering choices from `answers` and skipping lines.
func _flow(fn: Callable, answers: Array) -> void:
	_answers = answers.duplicate()
	_flow_done = false
	var runner := func() -> void:
		await fn.call()
		_flow_done = true
	runner.call()
	var housing: Housing = current_scene.get_node("Housing")
	var box: DialogueBox = housing.hosts.dialogue
	for i in 600:
		if _flow_done:
			break
		await process_frame
		if box.is_open:
			if box.get("_waiting_choice"):
				box.emit_signal("_picked", _answers.pop_front() if not _answers.is_empty() else 0)
			else:
				box.emit_signal("_advanced")
		elif housing.stash_menu.is_open:
			# Leave the screen open for the checks; the flow ends here.
			break
	await process_frame


func _footprint_clear(main: Node, site: HomesteadSite, i: int, yard := false) -> bool:
	var c: Vector2 = Homestead.PLOTS[i].at
	var space := main.get_viewport().world_3d.direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(13.0, 2.0, float(Homestead.PLOTS[i].road) + 4.0) if yard else Vector3(9.0, 2.5, 7.5)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	var zc := c.y + (float(Homestead.PLOTS[i].road) - 7.5) * 0.5 if yard else c.y
	var base := site.gy(c.x, c.y)
	q.transform = Transform3D(Basis(), Vector3(c.x, base + 1.6, zc))
	var bad := []
	for h in space.intersect_shape(q, 64):
		var col: Node = h.collider
		if col == null or site.is_ancestor_of(col) or col.name == "TerrainBody" or col.get_parent() is Adventurer or col is Adventurer:
			continue
		if col.name.contains("Nature"):
			# Tree trunks would be a real problem; the town keeps them apart from plots.
			bad.append(col.name)
			continue
		bad.append(str(col.get_path()))
	if not bad.is_empty():
		print("  overlaps at %s: %s" % [Homestead.PLOTS[i].name, bad])
	return bad.is_empty()


func _a_relic() -> StringName:
	return &"glacial_heart" if PlayerData.item(&"glacial_heart").get("kind", "") == "relic" else &""


func _walk(p: Adventurer, pts: Array) -> bool:
	p.global_position = (pts[0] as Vector3) + Vector3(0, 0.6, 0)
	p.velocity = Vector3.ZERO
	await _frames(3)
	for k in range(1, pts.size()):
		var target: Vector3 = pts[k]
		var reached := false
		for f in 420:
			var d := target - p.global_position
			d.y = 0
			if d.length() < 0.8:
				reached = true
				break
			p.move_intent = d.normalized()
			p.wants_sprint = false
			await physics_frame
		if not reached:
			print("  stuck going to %s at %s" % [target, p.global_position])
			for k2 in p.get_slide_collision_count():
				var sc := p.get_slide_collision(k2)
				print("    against %s, normal %s" % [(sc.get_collider() as Node).get_path(), sc.get_normal()])
			print("    started from %s, on floor %s, scale %.1f" % [pts[k - 1], p.is_on_floor(), p.move_scale])
			var dir := target - p.global_position
			dir.y = 0
			for h in [0.2, 0.6, 1.0, 1.5]:
				var from := p.global_position + Vector3(0, h, 0)
				var q := PhysicsRayQueryParameters3D.create(from, from + dir.normalized() * 2.0)
				q.exclude = [p.get_rid()]
				var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
				if not hit.is_empty():
					print("    blocked %.1f m up by %s" % [h, (hit.collider as Node).get_path()])
			p.move_intent = Vector3.ZERO
			return false
	p.move_intent = Vector3.ZERO
	return true


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < sec * 1000.0:
		await process_frame


func _bag_index(id: StringName) -> int:
	for i in PlayerData.bag.size():
		if PlayerData.bag[i].id == id:
			return i
	return -1


func _has_interaction(hosts: Node, text: String) -> bool:
	if hosts == null:
		return false
	for it in hosts.get("_interactables"):
		if it.enabled.call() and (it.text as Callable).call() == text:
			return true
	return false
