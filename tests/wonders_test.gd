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
