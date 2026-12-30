extends SceneTree
## Side quests and bounties. 1: every quest can be finished down every choice,
## and everything it names exists. 2: offers, board and turn-ins in the real
## outpost. 3: every site beyond the Wall can be found, fought, talked through.
## godot --headless --path . --script res://tests/quests_test.gd

var bad := 0
var SQ: Node


func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
	print(("PASS  " if c else "FAIL  ") + what)


func _initialize() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _reset() -> void:
	root.get_node("Journey").flags["side"] = {"q": {}, "no": {}, "fates": {}, "back": []}
	SQ.changed.emit()


func _run() -> void:
	await process_frame
	SQ = root.get_node("SideQuests")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	PlayerData.level = 8
	_data()
	await _outpost()
	await _beyond()
	print("quests_test: %d failed" % bad)
	quit(1 if bad else 0)


func _all_ids() -> Array:
	var ids: Array = SQ.Data.QUESTS.keys()
	for k in SQ.Bounty.ROGUES:
		ids.append(SQ.Bounty.quest_id(k))
	for day in 40:
		ids.append_array(SQ.Contracts.ids(day) + SQ.Contracts.pick(day))
	return ids


func _known_item(id: StringName) -> bool:
	return PlayerData.item(id).get("description", "") != "Unknown item."


func _data() -> void:
	var wrong: Array = []
	var props := {}
	for id in _all_ids():
		var d: Dictionary = SQ.def(id)
		if d.giver != "" and d.giver != "finch" and not PeopleRoster.has(d.giver):
			wrong.append("%s giver %s" % [id, d.giver])
		for st in d.steps:
			for it in st.get("take", []) + st.get("give", []) + [st.get("item", &"q_goods")] + d.rewards.get("items", []):
				if not _known_item(it):
					wrong.append("%s item %s" % [id, it])
			for m in st.get("mobs", []) + st.get("guards", []) + [st.get("who", {}).get("mob", &"briar_hound")]:
				if m != "local" and not MobCatalog.has(m):
					wrong.append("%s mob %s" % [id, m])
			if st.has("site") and not BeyondTravel.SPAWNS.has(st.site.spawn):
				wrong.append("%s spawn %s" % [id, st.site.spawn])
			if st.has("prop"):
				props[st.prop] = true
			for k in [st.get("npc", "finch"), st.get("also", "finch")]:
				if k != "finch" and not PeopleRoster.has(k):
					wrong.append("%s npc %s" % [id, k])
	for k in SQ.Bounty.ROGUES:
		var r: Dictionary = SQ.Bounty.ROGUES[k]
		for who in [r] + r.get("help", []):
			for it in who.kit:
				if not _known_item(StringName(it)):
					wrong.append("%s kit %s" % [k, it])
	ok(wrong.is_empty(), "every name in the quests exists %s" % [wrong])
	var P: Script = load("res://scripts/quests/quest_props.gd")
	# (its shapes are joined into a mesh for each material; the glint over it is 24 triangles)
	var empty := props.keys().filter(func(p):
		var n: Node = P.make(p)
		var faces := 0
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			faces += m.mesh.get_faces().size() / 3
		n.free()
		return faces <= 24)
	ok(empty.is_empty(), "every prop has a shape %s" % [empty])
	# A hint must not send you to a gate that is still sealed.
	var kept_gates = SaveGame.extra.get("gates", {})
	SaveGame.extra["gates"] = {}
	_reset()
	SQ.accept(&"sq_fever")
	SQ.accept(&"sq_riddle_stone")
	ok("still sealed" in SQ.hint(&"sq_fever"), "a sealed gate's hint says so: %s" % SQ.hint(&"sq_fever"))
	ok(not "still sealed" in SQ.hint(&"sq_riddle_stone"), "the open gate's hint doesn't")
	GateLocks.mark(&"frostpeak_ledge", "open")
	ok(not "still sealed" in SQ.hint(&"sq_fever"), "nor once that gate is open")
	SaveGame.extra["gates"] = kept_gates
	# Play each quest down every branch, on paper.
	var runs := 0
	var stuck: Array = []
	for id in _all_ids():
		for branch in 4:
			_reset()
			SQ.accept(id)
			for guard in 20:
				if not SQ.is_active(id):
					break
				var st: Dictionary = SQ.step(id)
				if st.kind == "rogue":
					SQ.settle_rogue(st.rogue, ["caught", "spared", "bribed", "killed"][branch])
					continue
				for i in SQ.goal(st) if st.kind in ["find", "look", "kill"] else 0:
					SQ.progress(id, i if st.kind != "kill" else -1)
				var opts: Array = st.get("options", st.get("options_for", {}).values()[branch % 2] if st.has("options_for") else [])
				opts = opts.filter(func(o): return o.pick != "")
				SQ.complete_step(id, opts[branch % opts.size()] if not opts.is_empty() else {})
			runs += 1
			if SQ.state(id).get("state", "") != "done":
				stuck.append("%s/%d" % [id, branch])
	ok(stuck.is_empty(), "%d playthroughs on paper finish %s" % [runs, stuck])
	var left: Array = PlayerData.bag.filter(func(e): return String(e.id).begins_with("q_")).map(func(e): return e.id)
	ok(left.is_empty(), "no quest items left behind %s" % [left])
	_reset()
	SQ.accept(&"sq_fever")
	SQ.progress(&"sq_fever", 0)
	SQ.state(&"sq_fever").t = 0.01
	SQ._process(0.1)
	ok(SQ.is_active(&"sq_fever") and int(SQ.state(&"sq_fever").n) == 0 and PlayerData.count_of(&"q_frostbell") == 0, "running out of time starts the quest over")
	_reset()


## Answers every conversation: says next, and picks `pick` (or the last there is).
func _until(box: Node, done: Callable, pick: int, secs := 20.0) -> bool:
	var t := 0.0
	while t < secs:
		if done.call() and not box.is_open:
			return true
		if box.is_open:
			if box._waiting_choice:
				box._picked.emit(mini(pick, box._choices.get_child_count() - 1))
			else:
				box._advanced.emit()
		await physics_frame
		t += 1.0 / 60.0
	return false


func _outpost() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(200)
	var s: Node = main.get_node("SideQuestScene")
	var hosts: Node = main.get_node("OutpostHosts")
	ok(is_instance_valid(s.finch) and s.finch.global_position.distance_to(s.board_at) < 5.0, "Finch stands by the board %s, Finch %s, plaza %s" % [s.board_at, s.finch.global_position, hosts.spot("TourMarket")])
	ok(s._things.size() == 6, "six stone frogs are hidden in town (%d)" % s._things.size())
	var lost: Array = []
	for k in s._things:
		if absf(s._things[k].global_position.y) > 12.0:
			lost.append(k)
	ok(lost.is_empty(), "the frogs sit on the ground %s" % [lost])
	var givers := {}
	for q in SQ.Data.QUESTS.values():
		if q.giver != "":
			givers[q.giver] = true
	var none := givers.keys().filter(func(g): return s.where(g).y < -900.0)
	ok(none.is_empty(), "everyone who gives a quest can be found %s" % [none])
	ok(s._signs.size() >= 8, "%d people show they have something to ask" % s._signs.size())
	s._talk("pell")
	ok(await _until(hosts.dialogue, func(): return SQ.is_active(&"sq_fiddle"), 0), "Pell asks, you accept")
	await _frames(30)
	ok(s.hud.marker.visible, "a marker shows the way (%s)" % s.hud.marker.text.replace("\n", " "))
	# A quest in a town beyond marks the shaft that leads there, by the shaft's name and once.
	var tq := &"tq_candle_1"
	SQ.accept(tq)
	PlayerData.tracked_quest = tq
	await _frames(40)
	var compass: Node = main.get_node("EssentialsHud")
	current_scene = main
	compass._scan()
	current_scene = null
	var names: Array = compass._markers.map(func(m: Dictionary) -> String: return m.label)
	var way: String = s.hud.marker.get_meta("compass_label")
	ok(SQ.tracked() == tq and names.count(way) == 1 and way in main.outpost.shafts.map(func(x: Dictionary) -> String: return x.name) and not "Candlewake" in names, "a quest in Candlewake marks the shaft there, once: %s of %s" % [way, names])
	ok(main.outpost.shafts.all(func(x: Dictionary) -> bool: return x.name == load("res://scripts/story/main_quest.gd").shaft_for(x.spawn)), "quests and the map call each shaft the same")
	s._read_board()
	await _frames(20)
	ok(s.board.is_open and s.board._row.get_child_count() == 3, "the board shows three posters")
	SQ.accept(&"bq_sable")
	SQ.settle_rogue("sable", "caught")
	s.board.close()
	var gold := PlayerData.gold
	s._talk_finch()
	ok(await _until(hosts.dialogue, func(): return SQ.state(&"bq_sable").get("state", "") == "done", 0), "Finch takes the report")
	ok(PlayerData.gold > gold, "and pays (%d gold, level %d, %s)" % [PlayerData.gold - gold, PlayerData.level, SQ.rewards(&"bq_sable")])
	main.queue_free()
	await _frames(5)


func _beyond() -> void:
	_reset()
	BeyondTravel.pending_spawn = &"deepwood_hollow"
	var b: Node = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(b)
	var give_up := Time.get_ticks_msec() + 240000   # (a busy cloud machine needs 150 s)
	while Time.get_ticks_msec() < give_up:
		await physics_frame
		if b.get("ready_to_play"):
			break
	await _frames(150)
	var s: Node = b.get_node("SideQuestScene")
	var p: Node3D = b.player
	p.get_node("PlayerController").set_physics_process(false)
	var spawner := b.find_children("*", "MobSpawner", true, false)
	for m in spawner:
		m.process_mode = Node.PROCESS_MODE_DISABLED
	var hp := Combat.health_of(p)
	for id in SQ.Data.QUESTS.keys() + SQ.Bounty.ROGUES.keys().map(func(k): return SQ.Bounty.quest_id(k)) + SQ.Contracts.ids(3) + SQ.Contracts.pick(3):
		var steps: Array = SQ.def(id).steps
		if not steps.any(func(st): return st.has("site")):
			continue
		_reset()
		SQ.accept(id)
		var trail := ""
		var fine := true
		for guard in 10:
			var st: Dictionary = SQ.step(id)
			if st.is_empty():
				break
			if not st.has("site"):
				SQ.complete_step(id, st.get("options", [{}])[0])
				continue
			fine = fine and await _do_site(s, p, hp, id, st)
			trail += " %s" % st.id
			if not fine:
				break
		ok(fine, "%s:%s" % [id, trail])


## Walks in, does what the step wants, and waits for it to be over.
func _do_site(s: Node, p: Node3D, hp: Node, id: StringName, st: Dictionary) -> bool:
	var at: Vector3 = s.site_at(id, st)
	p.global_position = at + Vector3(3, 1.5, 3)
	p.velocity = Vector3.ZERO
	var over := func() -> bool: return SQ.step(id).get("id", "") != st.id
	var t := 0
	var dead_at := {}
	while t < 60 * 40:
		t += 1
		hp.health = hp.max_health
		if over.call() and not s.dialogue.is_open and not s._busy:
			return true
		if s.dialogue.is_open:
			if s.dialogue._waiting_choice:
				var pick := 0
				if st.kind == "riddle":
					for a in st.asks:
						if a[0] == s.dialogue._text.text.replace("[i]", "").replace("[/i]", ""):
							pick = a[2]
				s.dialogue._picked.emit(pick)
			else:
				s.dialogue._advanced.emit()
		elif t % 20 == 0 and s._live.has(id):
			var l: Dictionary = s._live[id]
			for m in s._alive(l):
				if m.is_in_group("damageable"):
					m.take_damage(99999.0, p)
			if l.has("rogue") and is_instance_valid(l.rogue):
				var rg: Node = l.rogue
				if is_instance_valid(rg.body):
					p.global_position = rg.body.global_position + Vector3(1.5, 0.3, 1.5)
					if rg.mood == 1:
						for a in rg.help + [rg.body]:
							if rg._standing(a):
								Combat.health_of(a).take_damage(Combat.health_of(a).max_health * 0.2, p)
			elif l.get("walking", false):
				var arch: Vector3 = s.beyond.spawn_position(st.site.spawn)
				p.global_position = p.global_position.move_toward(arch + Vector3(0, 1.5, 0), 12.0)
				p.global_position.y = s.ground(p.global_position).y + 1.0
			elif not l.uses.is_empty() and not s._busy:
				for u in l.uses:
					if s._open(u):
						p.global_position = (u.who.global_position if u.has("who") else u.at) + Vector3(1.2, 0.6, 0)
						break
			s._prompts()
			if not s._near.is_empty() and not s._busy:
				s._run(s._near.run)
		await physics_frame
	print("   stuck: ", id, " ", st.id, " live ", s._live.has(id), " busy ", s._busy, " ", s._live.get(id, {}).get("mobs", []).size())
	s._busy = false
	return false
