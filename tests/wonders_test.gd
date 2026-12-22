extends SceneTree
## The wonders beyond the Wall: every one finds a place in the real land, off the
## trail but near it, clear of everything else; every one builds and runs by day
## and night; every place holds something to find; and the ones that act, act.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/wonders_test.gd -- --no-mobs --no-mount   (about 45 s)

var passed := 0
var failed := 0
var scene: Node
var you := Node3D.new()


func ok(what: String, yes: bool, extra := "") -> void:
	passed += int(yes)
	failed += int(not yes)
	if not yes:
		print("FAIL ", what, "  ", extra)


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	root.disable_3d = true
	_run.call_deferred()


func _run() -> void:
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	WorldTime.frozen = true
	if not scene.north_ready:
		await scene.north_built
	var ws: Wonders = scene.wonders
	ws.set_process(false)
	ws.player = you
	scene.add_child(you)
	var lines: Array = scene.trails.edges.map(func(e: Dictionary) -> Array: return Array(e.pts))
	for d: Dictionary in WonderCatalog.ALL:
		var id: String = d.id
		if not d.get("roam", false):
			ok(id + " has a place", ws.spots.has(id))
			if not ws.spots.has(id):
				continue
			var at: Vector2 = ws.spots[id].xz
			var near := 1e9
			for l: Array in lines:
				for p: Vector2 in l:
					near = minf(near, p.distance_to(at))
			ok(id + " leaves the trail free", near > float(d.room), "%.1f m" % near)
			ok(id + " can be seen from the trail", near < float(d.off[1]) + 30.0, "%.1f m" % near)
			for o: String in ws.spots:
				ok(id + " is not beside " + o, o == id or (ws.spots[o].xz as Vector2).distance_to(at) > 150.0)
			for n in get_nodes_in_group("beyond_pois") + get_nodes_in_group("beyond_landmarks"):
				ok(id + " clear of " + n.name, Vector2(n.global_position.x, n.global_position.z).distance_to(at) > float(d.room) + 8.0)
			you.global_position = Vector3(at.x, scene.gen.height_at(at.x, at.y), at.y) + Vector3(12, 1, 0)
		var t0 := Time.get_ticks_usec()
		var w: Wonder = await ws._make(id)
		ok(id + " builds", w != null and w.built and w.get_child_count() > 0)
		if not d.get("roam", false):
			var finds := w.find_children("*", "LootCache", true, false).size()
			ok(id + " holds something to find", finds > 0 or w.has_method("_leave_gift"))
			ws.found(w)
			ok(id + " is remembered", Wonders.known().any(func(k: Dictionary) -> bool: return k.name == d.name))
		for hour: float in [12.0, 23.0]:
			WorldTime.set_time(2, hour)
			w.awake = true
			for i in 300:
				w.tick(0.1, 12.0)
			w.rest()
		if has_method("_" + id):
			await call("_" + id, w)
		print("%s: %d ms" % [id, (Time.get_ticks_usec() - t0) / 1000])
	print("%d passed, %d failed" % [passed, failed])
	OS.kill(OS.get_process_id())


func _stand(w: Wonder, at: Vector3) -> void:
	you.global_position = w.to_global(at)


func _sky_chain(w: Wonder) -> void:
	for i in 3:
		w.call("_strike")
	for i in 400:
		w.tick(0.1, 5.0)
	var spots := w.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is SecretSpot and (n as SecretSpot).text.call() == "Pick up what it dropped")
	ok("three knocks bring the pin down", spots.size() == 1)
	if spots.size() == 1:
		spots[0].action.call()
		ok("the pin is yours", w.memory().get("kept", false))


func _breathing_hill(w: Wonder) -> void:
	_stand(w, Vector3(0, 1, -24))
	var widest := 0.0                      # it blinks
	for i in 200:
		w.tick(0.1, 24.0)
		widest = maxf(widest, w.get("_open"))
	ok("the eye opens", widest > 0.6)
	ok("it weeps", is_instance_valid(w.get("_tear")))
	_stand(w, Vector3(0, 1, -90))
	for i in 100:
		w.tick(0.1, 90.0)
	ok("it shuts again", float(w.get("_open")) < 0.3)


func _onlookers(w: Wonder) -> void:
	_stand(w, Vector3.ZERO)
	w.rest()
	for i in 260:
		w.tick(0.1, 0.0)
	ok("they gather and leave a chest", w.get("_gift_out"))


func _long_table(w: Wonder) -> void:
	w.call("_eat")
	for i in 60:
		w.tick(0.1, 2.0)
	ok("twelve plates are empty", (w.get("_eaten") as Node3D).visible and not (w.get("_full") as Node3D).visible)
	ok("the spoon is yours", w.memory().get("kept", false))
	w.rest()
	ok("laid again next time", (w.get("_full") as Node3D).visible)


func _swing(w: Wonder) -> void:
	_run_for(w, 10.0, 40.0)
	ok("it swings by itself", float(w.get("_swing")) > 0.5)
	ok("it can not be pushed while it does", not _press(w, "Push the swing"))
	_stand(w, Vector3(2.5, 1, -4))
	for i in 20:
		w.set("_held", true)
		w.set("_swing", move_toward(float(w.get("_swing")), 0.0, 0.2))
	ok("still, it can", _press(w, "Push the swing"))
	_run_for(w, 14.0, 4.0)
	ok("the ribbon is yours", w.memory().get("kept", false))
	_run_for(w, 60.0, 4.0)
	ok("and then it is done", float(w.get("_pushed")) < 0.0)


func _unfalling(w: Wonder) -> void:
	ok("a leaf can be caught", _press(w, "Catch a leaf") and w.memory().get("kept", false))
	var from := 0.0
	for s: Dictionary in w.get("_stones"):
		ok("the next stone can be reached", float(s.y) - from < 2.4 + w.g(0, 0) * float(from == 0.0), "%.1f" % (float(s.y) - from))
		from = float(s.y)


func _company(w: Wonder) -> void:
	w.rest()
	_stand(w, Vector3(0, 1, 0))
	var before: float = (w.get("_who")[0].at as Vector2).length()
	_run_for(w, 12.0, 1.0)
	ok("they come closer", (w.get("_who")[0].at as Vector2).length() < before - 3.0)
	w.set("_met", true)
	ok("the glass is yours", _press(w, "Kneel and look") and w.memory().get("kept", false))


func _house_shadow(w: Wonder) -> void:
	ok("you can knock", _press(w, "Knock on the shadow of the door"))
	_run_for(w, 5.0, 4.0)
	ok("somebody opens", float(w.get("_door")) > 0.9 and w.memory().get("kept", false))
	_run_for(w, 24.0, 4.0)
	ok("it shuts again", float(w.get("_door")) == 0.0 and _press(w, "Knock on the shadow of the door"))


func _dark_eyes(w: Wonder) -> void:
	_stand(w, Vector3(0, 1, 0))
	w.rest()
	w.set("_fled", 0.0)
	cam_away(w)
	var closest := func() -> float: return (w.get("_at") as Array).map(func(e: Dictionary) -> float: return e.r).min()
	_run_for(w, 7.0, 0.0)
	ok("the eyes creep in", closest.call() < 9.0, "%.1f" % closest.call())
	ok("the fire can be lit", _press(w, "Light the fire") and w.memory().get("kept", false))
	_run_for(w, 4.0, 0.0)
	ok("and they keep back", closest.call() > 15.0, "%.1f" % closest.call())
	_run_for(w, 60.0, 0.0)
	ok("fires burn down", _press(w, "Light the fire"))


func _last_daylight(w: Wonder) -> void:
	ok("you can sit", _press(w, "Sit in the sun a while") and w.memory().get("kept", false))


func _same_letter(w: Wonder) -> void:
	ok("the first opens", _press(w, "Open the bottle"))
	ok("so does the second", _press(w, "Open another"))
	ok("the third is yours", _press(w, "Open another") and w.memory().get("kept", false))


func _audience(w: Wonder) -> void:
	ok("there is a seat", _press(w, "Take your seat"))
	_run_for(w, 12.0, 1.0)
	ok("it comes up out of the sea", (w.get("_beast") as Node3D).visible)
	_run_for(w, 15.0, 1.0)
	ok("it goes down, and you have the programme", not (w.get("_beast") as Node3D).visible and w.memory().get("kept", false))
	for a: float in [-0.12, 0.0, 0.12]:
		var out := w.to_global(Vector3(sin(a), 0, -cos(a)) * 200.0)
		ok("there is sea to rise from", scene.gen.height_at(out.x, out.z) < -1.0, "%.1f" % scene.gen.height_at(out.x, out.z))


func cam_away(_w: Wonder) -> void:
	var c := root.get_camera_3d()
	if c:
		c.global_position = Vector3(0, 900, 0)
		c.look_at(Vector3(1, 2000, 0), Vector3.BACK)


## Press what the player would press, by its words.
func _press(w: Wonder, words: String) -> bool:
	for n in w.find_children("*", "", true, false):
		if n is SecretSpot and (n as SecretSpot).text.call() == words:
			(n as SecretSpot).action.call()
			return true
	return false


func _run_for(w: Wonder, seconds: float, d: float) -> void:
	for i in int(seconds * 10.0):
		w.tick(0.1, d)


func _standing_rain(w: Wonder) -> void:
	_stand(w, Vector3(0, 1, -1))
	ok("the cup can be taken", _press(w, "Take the cup"))
	_run_for(w, 3.0, 1.0)
	ok("then it rains", (w.get("_mat") as ShaderMaterial).get_shader_parameter("down") > 0.9)
	_run_for(w, 3.0, 1.0)
	ok("a drop is yours", w.memory().get("kept", false))
	_run_for(w, 40.0, 1.0)
	ok("and it goes back up", (w.get("_mat") as ShaderMaterial).get_shader_parameter("down") == 0.0)


func _held_lightning(w: Wonder) -> void:
	_stand(w, Vector3(0, 1, -2))
	ok("the bolt can be touched", _press(w, "Touch it"))
	_run_for(w, 4.0, 2.0)
	ok("the bolt is gone", not (w.get("_bolt") as Node3D).visible)
	ok("the last inch is yours", w.memory().get("kept", false))
	w.rest()
	ok("it stands again next time", (w.get("_bolt") as Node3D).visible)


func _empty_boots(w: Wonder) -> void:
	var water := scene.gen.height_at(w.to_global(Vector3(0, 0, -13)).x, w.to_global(Vector3(0, 0, -13)).z) as float
	ok("the boots walk into water", water < -0.5, "%.2f" % water)
	ok("they can be tried on", _press(w, "Try them on"))
	ok("the lace is yours", w.memory().get("kept", false))


func _star_pool(w: Wonder) -> void:
	_stand(w, Vector3(0, 1, -5.5))
	ok("you can drink", _press(w, "Drink"))
	_run_for(w, 8.0, 5.0)
	ok("the star is yours", w.memory().get("kept", false))


func _walked_ahead(w: Wonder) -> void:
	var path: PackedVector3Array = w.get("_path")
	w.rest()
	_stand(w, path[0])
	_run_for(w, 10.0, 40.0)
	var first: int = (w.get("_ahead") as MultiMesh).visible_instance_count
	ok("the prints wait for you", first > 3 and first < 12, str(first))
	for p in path:
		_stand(w, p)
		_run_for(w, 0.5, 10.0)
	_run_for(w, 4.0, 2.0)
	ok("they reach the pack", (w.get("_ahead") as MultiMesh).visible_instance_count == path.size())
	ok("the pack can be searched", _press(w, "Look in the pack"))
	_run_for(w, 10.0, 2.0)
	ok("they go round behind you", (w.get("_behind") as MultiMesh).visible_instance_count == 22)
	ok("the mitten is yours", w.memory().get("kept", false))


func _procession(w: Wonder) -> void:
	# From stops all along the trails: from a good share of them it can be seen.
	var stops := PackedVector2Array()
	for e: Dictionary in scene.trails.edges:
		stops.append(e.pts[e.pts.size() / 2])
	var from := Vector3.ZERO
	var seen := 0
	for s in stops:
		you.global_position = Vector3(s.x, scene.gen.height_at(s.x, s.y), s.y)
		w.rest()
		if w.call("appear"):
			seen += 1
			from = you.global_position
	ok("the procession can be seen from most trails", seen > stops.size() / 2, "%d of %d" % [seen, stops.size()])
	print("procession seen from %d of %d stops" % [seen, stops.size()])
	you.global_position = from
	w.rest()
	ok("the procession sets out", w.call("appear"))
	_run_for(w, 8.0, 100.0)
	var lan: Array = w.get("_lan")
	ok("its lanterns are lit", float(lan[0].on) > 0.9)
	you.global_position = (lan[0].node as Node3D).global_position + Vector3(6, 0, 0)
	_run_for(w, 9.0, 5.0)
	ok("they go out as you come", lan.filter(func(l: Dictionary) -> bool: return float(l.on) > 0.1).size() == 1)
	ok("the last can be taken", _press(w, "Take the lantern"))
	ok("the lantern is yours", w.memory().get("kept", false))


func _dry_ship(w: Wonder) -> void:
	ok("the bell can be rung", _press(w, "Ring the bell"))
	_run_for(w, 24.0, 6.0)
	ok("the shell is yours", w.memory().get("kept", false))
	w.rest()
	WorldTime.set_time(2, 23.0)
	_run_for(w, 6.0, 90.0)
	ok("a light aboard, from far off", (w.get("_flame") as Node3D).visible)
	_run_for(w, 6.0, 10.0)
	ok("and none when you get there", not (w.get("_flame") as Node3D).visible)


func _moth_tree(w: Wonder) -> void:
	_run_for(w, 5.0, 8.0)
	ok("the leaves fly off", float(w.get("_flight")) > 0.95)
	_run_for(w, 10.0, 40.0)
	ok("and settle again", float(w.get("_flight")) < 0.05)
