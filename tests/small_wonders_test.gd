extends SceneTree
## The small things along the trails (scripts/wonders/small/): stands every one of them
## where it belongs, plays it by day and by night, presses whatever can be pressed, and
## measures how far apart things are on the road.
## Run: godot --headless --path . --script res://tests/small_wonders_test.gd -- --no-mobs --no-mount   (about a minute)

var passed := 0
var failed := 0
var you := Node3D.new()


func ok(what: String, good: bool, note := "") -> void:
	if good:
		passed += 1
	else:
		failed += 1
		print("FAILED ", what, "  ", note)


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	root.disable_3d = true
	_run.call_deferred()


func _run() -> void:
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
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
	var road := PackedVector2Array()
	for e: Dictionary in scene.trails.edges:
		road.append_array(PackedVector2Array(e.pts))
	var there: Array = ws.small.values().map(func(s: Dictionary) -> Vector2: return s.xz)
	var mine := there.size()
	for id: String in ws.spots:
		there.append(ws.spots[id].xz)
	for group: String in ["beyond_landmarks", "beyond_pois"]:
		for n: Node3D in get_nodes_in_group(group):
			there.append(Vector2(n.global_position.x, n.global_position.z))
	for k: StringName in BeyondPlaces.PLACES:
		there.append(BeyondPlaces.PLACES[k].xz)
	for t: String in BeyondWorldGen.TOWNS:
		there.append(BeyondWorldGen.TOWNS[t][0])
	for s: StringName in scene.gen.arrivals:
		there.append(Vector2(scene.gen.arrivals[s][0].x, scene.gen.arrivals[s][0].z))
	for q: Dictionary in scene.trails.get_node("Props").props:
		if q.kind in ["bones", "cart", "bridge", "poles", "camp"]:
			there.append(q.xz)
	var before := 0
	var after := 0
	var worst := 0.0
	var where := Vector2.ZERO
	for p in road:
		var old := 1e9
		var now := 1e9
		for i in there.size():
			var d := p.distance_to(there[i])
			now = minf(now, d)
			if i >= mine:
				old = minf(old, d)
		before += int(old > 150.0)
		after += int(now > 150.0)
		if now > worst:
			worst = now
			where = p
	print("ROAD: %d small things. Farther than 150 m from anything: %.1f %% before, %.1f %% now. Farthest %.0f m, at %s" % [mine, 100.0 * before / road.size(), 100.0 * after / road.size(), worst, where])
	ok("the road is hardly ever empty", after < road.size() * 0.03)
	var kinds := {}
	for id: String in ws.small:
		var s: Dictionary = ws.small[id]
		var d := SmallCatalog.get_def(id)
		kinds[d.script] = kinds.get(d.script, 0) + 1
		var near := 1e9
		for p in road:
			near = minf(near, p.distance_to(s.xz))
		ok(id + " leaves the trail free", near > float(d.room) * 0.8 + 3.0, "%.1f m" % near)
		for o: String in ws.small:
			ok(id + " is not beside " + o, o == id or (ws.small[o].xz as Vector2).distance_to(s.xz) > 45.0, str((ws.small[o].xz as Vector2).distance_to(s.xz)))
		for o: String in ws.spots:
			ok(id + " is not in " + o, (ws.spots[o].xz as Vector2).distance_to(s.xz) > float(WonderCatalog.get_def(o).room) + float(d.room))
		var ground := Vector3(s.xz.x, scene.gen.height_at(s.xz.x, s.xz.y), s.xz.y)
		you.global_position = ground + Vector3(12, 1, 0)
		var t0 := Time.get_ticks_usec()
		var w := await ws._make(id) as SmallWonder
		var took := (Time.get_ticks_usec() - t0) / 1000
		ok(id + " builds", w != null and w.built)
		ok(id + " is quick to build", took < 400 or passed < 400, "%d ms" % took)      # the first one reads the scripts
		var pressed := 0
		for hour: float in [12.0, 23.0]:
			WorldTime.set_time(2, hour)
			for far: float in [40.0, 12.0, 1.5, 0.8, 30.0]:
				you.global_position = w.to_global(w.on(0.2, -far))
				for i in 120:
					w.tick(0.1, far)
					if i % 20 == 0 and far < 2.0:
						for n in w.find_children("*", "", true, false):
							if n is SecretSpot and String((n as SecretSpot).text.call()) != "":
								(n as SecretSpot).action.call()
								pressed += 1
			w.rest()
		if d.script == "leading_light":                  # go where it goes
			w.tick(0.1, 3.0)
			for i in 400:
				you.global_position = w.to_global((w.get("_flame") as Node3D).position)
				w.tick(0.1, 3.0)
			ok(id + " leads to something", w.get("_shown") and w.find_children("Find_*", "", true, false).size() == 2)
			w.rest()
		ok(id + " holds something to find", not w.find_children("Find_*", "", true, false).is_empty())
		print("%-20s %-14s %4d ms, pressed %d, finds %s" % [id, BeyondWorldGen.BIOME_NAMES[w.biome].trim_prefix("The "), took, pressed, w.find_children("Find_*", "", true, false).map(func(n: Node) -> String: return n.kind)])
		w.free()
		ws.made.erase(id)
	print("KINDS ", kinds)
	for d: Dictionary in SmallCatalog.ALL:
		ok("there are some of " + d.script, kinds.get(d.script, 0) >= 2)
	print("%d passed, %d failed" % [passed, failed])
	OS.kill(OS.get_process_id())
