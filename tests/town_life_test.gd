extends SceneTree
## The three towns with their people, without the rest of the land (about 40 s):
##   godot --headless --path . --script res://tests/town_life_test.gd [-- candlewake]
## Everybody is at their post and stays up, walkers walk, prompts and shops are
## there, a first visit is remembered, and each town keeps its rule on fighting.

const PLAYER := preload("res://scenes/characters/player.tscn")
var bad := 0


class World extends Node3D:
	var ready_to_play := true
	var player: Adventurer
	var said := ""
	func _flash(t: String) -> void:
		said = t


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	print("  ", "ok   " if yes else "BAD  ", what)
	bad += 0 if yes else 1


func _run() -> void:
	WorldTime.frozen = true
	WorldTime.set_time(3, 12.0)
	var w := World.new()
	root.add_child(w)
	w.player = PLAYER.instantiate()
	w.add_child(w.player)
	w.player.process_mode = Node.PROCESS_MODE_DISABLED
	var ids: Array = Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return BeyondTowns.TOWNS.has(a))
	if ids.is_empty():
		ids = BeyondTowns.TOWNS.keys()
	SaveGame.extra = {}
	var life := BeyondTownLife.attach(w)
	Adventurer.water_level = 0.0
	for id: String in ids:
		print(id)
		_ground(w, id)
		var gate := BeyondTowns.spot(id, "gate")
		w.player.global_position = gate.origin + Vector3(0, 0.5, 0)
		var t0 := Time.get_ticks_msec()
		while not life._named.has(id) or life._named[id].size() < BeyondTowns.TOWNS[id].people.size():
			await physics_frame
			if Time.get_ticks_msec() - t0 > 25000:
				break
		ok(life._named.has(id), "stands and is awake after %d ms" % (Time.get_ticks_msec() - t0))
		for i in 1200:                       # walkers come one at a time
			await physics_frame
			if i > 420 and life._walkers[id].size() >= TownFolk.WALKERS[id].n + BeyondTownLife.APPRENTICES:
				break
		ok(BeyondTowns.is_found(id), "found on walking in")
		ok(life._marks[id].is_in_group("compass_markers"), "on the compass")
		for key: String in BeyondTowns.TOWNS[id].people:
			var a := BeyondTowns.person(id, key)
			var post := BeyondTowns.spot(id, key).origin
			ok(a != null and a.global_position.distance_to(post) < 0.7, "%s at their post%s" % [key, "" if a == null or a.global_position.distance_to(post) < 0.7 else " BUT %.2v from it" % (a.global_position - post)])
			if a == null:
				continue
			var talk: SecretSpot = a.get_node("Talk")
			var trade: String = BeyondTowns.TOWNS[id].people[key][3]
			var says := talk.prompt()
			ok(says.begins_with("Trade" if trade != "" else "Speak"), says)
			BeyondTowns.talk_hooks[key] = func(_a: Node, _b: Node) -> void: pass
			ok(talk.prompt() == "", "   leaves them to a story")
			BeyondTowns.talk_hooks.erase(key)
			if trade != "":
				var s := TownFolk.shop(id, key)
				var stock := ShopCatalog.stock_for(s, 3)
				ok(stock.size() > 0 and s.greeting != "", "   sells %d things: %s" % [stock.size(), ", ".join(stock.map(func(e: Dictionary) -> String: return PlayerData.item(e.id).name).slice(0, 4))])
			ok(not Combat.can_harm(w.player, a), "   can't be harmed")
		var there: Array = life._walkers[id].values()
		var from := there.map(func(a: Adventurer) -> Vector3: return a.global_position)
		ok(there.size() == TownFolk.WALKERS[id].n + BeyondTownLife.APPRENTICES, "%d people about" % there.size())
		for i in 900:
			await physics_frame
		var went := 0
		for i in there.size():
			if there[i].global_position.distance_to(from[i]) > 1.5:
				went += 1
			var low: float = there[i].global_position.y - BeyondTowns.frame(id).origin.y
			ok(low > (-2.7 if id == "stillreed" else -0.5), "   %s on their feet at %.1f, %.1v" % [there[i].display_name, low, BeyondTowns.frame(id).affine_inverse() * there[i].global_position])
		ok(went >= there.size() / 2, "%d of them went somewhere" % went)
		var foe := TownFolk.walker(id, 90)
		foe.remove_from_group("town_people")
		w.add_child(foe)
		foe.global_position = gate.origin + gate.basis.z * -2.0
		for i in 20:
			await physics_frame
		ok(not Combat.can_harm(w.player, foe), "no killing among people")
		var said := Combat.challenge(w.player, foe)
		ok(said != "", "no duel at the gate: " + said)
		if id == "nevertide":
			var ring := BeyondTowns.spot(id, "sand_ring").origin
			w.player.global_position = ring
			foe.global_position = ring + Vector3(2, 0, 0)
			ok(Combat.challenge(w.player, foe) == "", "a duel in the Sand Ring")
		foe.queue_free()
		w.player.global_position = gate.origin + Vector3(0, 400, 0)
		for i in 40:
			await physics_frame
		ok(not life._named.has(id), "asleep again when nobody is there")
	print("town life: ", "ok" if bad == 0 else "%d BAD" % bad)
	OS.kill(OS.get_process_id())


func _ground(w: Node3D, id: String) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = 141
	hm.map_depth = 141
	var h := BeyondTowns.frame(id).origin.y
	var d := PackedFloat32Array()
	for z in 141:
		for x in 141:
			d.append(BeyondTownGround.level(id, Vector2(x - 70, z - 70), h - BeyondTownGround.SINK, h - BeyondTownGround.SINK) - h)
	hm.map_data = d
	cs.shape = hm
	sb.add_child(cs)
	w.add_child(sb)
	sb.global_transform = BeyondTowns.frame(id)
