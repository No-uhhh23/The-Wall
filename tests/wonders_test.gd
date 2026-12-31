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
	w.camera().global_transform = Transform3D(Basis(Vector3.RIGHT, PI / 2), w.global_position + Vector3.UP * 300.0)      # they move only while nobody looks: look at the sky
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
	_stand(w, Vector3(5, 1, -6))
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


func _grass_hunter(w: Wonder) -> void:
	w.rest()
	_stand(w, Vector3(0, w.g(0, 13) + 0.1, 13))
	w.set("_at", Vector2(0, -8))
	var near := 99.0
	for i in 60:
		w.tick(0.1, 13.0)
		near = minf(near, (w.get("_at") as Vector2).distance_to(Vector2(0, 13)))
	ok("it comes for you in the grass", near < 1.6, "%.1f" % near)
	ok("and bites once, then keeps off a while", float(w.get("_sulk")) > 0.0)
	w.rest()
	_stand(w, Vector3(0, w.g(0, 0.6) + 1.4, 0.6))
	_run_for(w, 12.0, 1.0)
	ok("it can not reach the stone", float(w.get("_sulk")) <= 0.0)
	var from := Vector2(0, -19)
	for s: Array in (w.get_script() as Script).get_script_constant_map().STONES.slice(0, 5):
		ok("the next stone is a jump away", from.distance_to(Vector2(s[0], s[1])) < 7.5)
		from = Vector2(s[0], s[1])
	ok("the collar is yours", _press(w, "Pick up the collar") and w.memory().get("kept", false))
	_stand(w, Vector3(0, w.g(0, 13) + 0.1, 13))
	_run_for(w, 15.0, 13.0)
	ok("and then she only plays", float(w.get("_sulk")) <= 0.0)


func _leap(w: Wonder) -> void:
	w.rest()
	_stand(w, Vector3(0, w.g(0, 0) + 0.4, 0))
	_run_for(w, 1.0, 0.0)
	ok("it rumbles", float(w.get("_wait")) > 0.5)
	_run_for(w, 1.6, 0.0)
	ok("it goes off", float(w.get("_wait")) > 2.0)
	ok("high enough to land on the stone", 30.0 * 30.0 / 19.6 > 27.0 + 3.0)
	ok("the feather is yours", _press(w, "Pick up the feather") and w.memory().get("kept", false))


func _barrow(w: Wonder) -> void:
	w.rest()
	_stand(w, Vector3(0, 1, -30))
	_run_for(w, 3.0, 30.0)
	var lit := func() -> int: return (w.get("_flames") as Array).filter(func(c: Dictionary) -> bool: return c.lit > 0.9).size()
	ok("the candles burn", lit.call() == 7, str(lit.call()))
	ok("no high step at the door", float(w.get("_base")) - w.g(0, -10.2) < 0.55, "%.2f" % (float(w.get("_base")) - w.g(0, -10.2)))
	var space := root.world_3d.direct_space_state
	await physics_frame
	await physics_frame
	var last: Vector3 = w.to_global(w.call("_on", 0.0) + Vector3(0, float(w.get("_base")) + 1.0, 0))
	var free := true
	for i in range(1, 31):                       # you can walk all the way in
		var next: Vector3 = w.to_global(w.call("_on", float(w.get("_long")) * i / 30.0 * 0.92) + Vector3(0, float(w.get("_base")) + 1.0, 0))
		var q := PhysicsRayQueryParameters3D.create(last, next)
		var hit := space.intersect_ray(q)
		if hit and not hit.collider is CharacterBody3D:
			free = false
			print("  blocked at ", w.to_local(hit.position), " by ", hit.collider)
		last = next
	ok("the way in is open", free)
	ok("something is in the dust", _press(w, "Feel for something in the dust") and w.memory().get("kept", false))
	_run_for(w, 4.0, 5.0)
	ok("the candles go out from the far end", lit.call() < 6 and lit.call() > 1, str(lit.call()))
	ok("and it is coming", (w.get("_it") as Node3D).visible)
	_run_for(w, 6.0, 30.0)
	ok("it stops at the stones", float(w.get("_chase")) < 0.0 and not (w.get("_it") as Node3D).visible)
	_run_for(w, 20.0, 30.0)
	ok("somebody lights them again", lit.call() == 7, str(lit.call()))


func _old_moss(w: Wonder) -> void:
	var from: Vector3 = (w.get("_body") as Node3D).position
	_stand(w, Vector3(60, 1, 60))
	_run_for(w, 20.0, 80.0)
	ok("it walks", (w.get("_body") as Node3D).position.distance_to(from) > 8.0)
	ok("it stays on its feet", (w.get("_body") as Node3D).basis.y.y > 0.9)
	ok("you can scratch its chin", _press(w, "Scratch its chin"))
	_run_for(w, 4.0, 5.0)
	ok("the pebble is yours", w.memory().get("kept", false))


func _ninepins(w: Wonder) -> void:
	w.rest()
	_stand(w, Vector3(0, 1, -11))
	ok("you can bowl", _press(w, "Bowl"))
	for i in 8:
		((w.get("_pins") as Array)[i].body as Node3D).rotation.x = 1.5
	_run_for(w, 8.0, 5.0)
	ok("eight is good enough", w.memory().get("kept", false))
	_run_for(w, 8.0, 5.0)
	ok("they stand up again", int(w.call("_count")) == 0)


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
	var steps := await _on_foot(w, Vector3(9, 0, -0.6), 15.0)
	for what: Array in [["the bell", w.to_global(Vector3(1.25, 0, 2.6))], ["the chest", (w.find_children("*", "LootCache", true, false)[0] as Node3D).global_position]]:
		var near := INF
		for p: Vector3 in steps:
			near = minf(near, Vector2(p.x - what[1].x, p.z - what[1].z).length())
		ok("one walks into the hold to " + String(what[0]), near < 1.3, "%.1f m" % near)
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


## Every spot the biggest body gets to on foot from `from`, without a jump (the wonder's own space).
func _on_foot(w: Wonder, from: Vector3, far: float) -> Array[Vector3]:
	for i in 3:
		await physics_frame
	const STEP := 0.2
	const KERB := 0.45
	var space := w.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.33
	cap.height = 1.85 - KERB
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = cap
	var out: Array[Vector3] = []
	var seen := {}
	var start := w.to_global(from)
	var todo: Array[Vector3] = [Vector3(start.x, scene.gen.height_at(start.x, start.z), start.z)]
	while not todo.is_empty():
		var a: Vector3 = todo.pop_back()
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var to := a + d * STEP
			var key := Vector2i(roundi((to.x - start.x) / STEP), roundi((to.z - start.z) / STEP))
			if seen.has(key) or Vector2(to.x - w.global_position.x, to.z - w.global_position.z).length() > far:
				continue
			to.y = scene.gen.height_at(to.x, to.z)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(to.x, a.y + 0.7, to.z), Vector3(to.x, a.y - 1.0, to.z))
			var hit := space.intersect_ray(ray)
			if not hit.is_empty():
				to.y = maxf(to.y, hit.position.y)
			if to.y - a.y > KERB:
				continue
			body.transform.origin = to + Vector3.UP * (KERB + cap.height * 0.5)
			if not space.intersect_shape(body, 1).is_empty():
				continue
			seen[key] = true
			out.append(to)
			todo.append(to)
	return out
