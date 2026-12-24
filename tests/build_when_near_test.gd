extends SceneTree
## What stands far off in the land beyond waits until you come near (BuildWhenNear):
## arrives through the loading screen as a player does, then checks that
## everything within reach stands, that the rest waits, and that it goes up
## after a jump to the other end of the land.
##
##   godot --headless --path . --script res://tests/build_when_near_test.gd -- --no-mobs
## -- --stay  does the last check, whether anything in sight was missing, from the first gate

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var fails := 0


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if good else "FAIL", what])
	fails += int(not good)


func _run() -> void:
	SaveGame.extra = {}
	BeyondTravel.enter(self, &"verdant_gate")
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame
	while current_scene == null or not current_scene.get("ready_to_play"):
		await process_frame
	var land := current_scene
	var near: BuildWhenNear = land.near
	ok(near.by_distance, "through the loading screen far parts wait")
	await _settled(land)
	ok(land.north_ready and land.rim_ready, "it is known where everything goes")
	ok(near.left() > 100, "far parts still wait (%d)" % near.left())
	_look_round(land, "at the first gate")

	# The far end of the north, then the west coast.
	for to: Vector2 in [] if "--stay" in OS.get_cmdline_user_args() else [Vector2(900, -4900), Vector2(-4300, -1300)]:
		var before := near.left()
		var p: Adventurer = land.player
		p.global_position = Vector3(to.x, land.gen.height_at(to.x, to.y) + 1.0, to.y)
		p.velocity = Vector3.ZERO
		await _settled(land)
		ok(near.left() < before, "more stands after going to %s (%d parts)" % [to, before - near.left()])
		_look_round(land, "at %s" % to)
	if not "--stay" in OS.get_cmdline_user_args():
		await _fast_travel(land)
	await _nothing_in_sight_was_missing(land)
	print("build_when_near_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())


## From gate to gate without a loading screen: what is round the new gate stands when you see it.
func _fast_travel(land: Node) -> void:
	var from: Vector3 = land.spawn_position(&"verdant_gate")
	land.player.global_position = from + Vector3.UP
	await _settled(land)
	var to := &""
	var best := 0
	for m: Node3D in land.spawns_root.get_children():
		var missing := _missing(land, m)
		if missing > best:
			best = missing
			to = StringName(m.name)
	GateLocks.mark(&"verdant_gate", "open")
	GateLocks.mark(to, "open")
	var t := Time.get_ticks_msec()
	ok(await land.fast_travel(to), "fast travel to %s, where %d parts were missing" % [to, best])
	var gate: Node3D = land.spawns_root.get_node(String(to))
	ok(_missing(land, gate) == 0, "all within %d m stands when the picture comes back (%d ms)" % [land.ROUND_GATE, Time.get_ticks_msec() - t])
	ok(not Combat.health_of(land.player).invulnerable and land.near.viewer == land.player and Pace.budget == Pace.PLAY_BUDGET_USEC, "and all is as before")
	await _settled(land)


func _missing(land: Node, gate: Node3D) -> int:
	var at := Vector2(gate.global_position.x, gate.global_position.z)
	return land.near._parts.filter(func(p: Array) -> bool:
		var away := at.distance_to(p[0])
		return away < land.ROUND_GATE and away < float(p[1])).size()


## Builds all the rest from here, and looks whether any of it would have been drawn.
func _nothing_in_sight_was_missing(land: Node) -> void:
	var had := {}
	for g in _drawn(land):
		had[g.get_instance_id()] = true
	var eye: Vector3 = land.player.global_position
	land.near.by_distance = false
	await _settled(land)
	ok(land.near.left() == 0, "all of the land can go up")
	var far := 0
	var seen := []
	for g in _drawn(land):
		if had.has(g.get_instance_id()) or g is CPUParticles3D:      # sparks and dust, a few pixels up close
			continue
		far += 1
		var reach := g.visibility_range_end + g.visibility_range_end_margin
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			reach = minf(reach, 400.0)      # the sun's shadows end at 300 m
		if g.visibility_range_end <= 0.0 or _away(eye, g, land.scatter.CELL) < reach:
			seen.append("%s to %d m" % [land.get_path_to(g), reach])
	ok(far > 1000 and seen.is_empty(), "none of the %d parts that waited would have been in sight %s" % [far, seen.slice(0, 8)])


## A headless game knows no box of a MultiMesh: for those of a cell the nearest its middle can be.
func _away(eye: Vector3, g: GeometryInstance3D, cell: float) -> float:
	var at := String(g.name).split("_")
	var from := Vector2(at[1].to_int(), at[2].to_int()) * cell if at.size() > 3 else Vector2.ZERO
	if at[0] == "Cell":
		from -= Vector2.ONE * BeyondWorldGen.HALF
	elif at[0] != "Far":
		return eye.distance_to(g.global_transform * g.get_aabb().get_center())
	var here := Vector2(eye.x, eye.z)
	return here.distance_to(here.clamp(from, from + Vector2.ONE * cell))


func _drawn(land: Node) -> Array[GeometryInstance3D]:
	var out: Array[GeometryInstance3D] = []
	for part: String in ["Scatter", "Secrets", "HiddenStashes"]:
		for g in land.get_node(part).find_children("*", "GeometryInstance3D", true, false):
			if not String(g.name).begins_with("Near_"):      # picked out again as you walk
				out.append(g)
	return out


func _settled(land: Node) -> void:
	var quiet := Time.get_ticks_msec()
	while Time.get_ticks_msec() - quiet < 1500:      # it looks round four times a second
		await process_frame
		if not land.rim_ready or land.near._busy or Pace.waiting > 0:
			quiet = Time.get_ticks_msec()


func _look_round(land: Node, where: String) -> void:
	var near: BuildWhenNear = land.near
	var here := Vector2(land.player.global_position.x, land.player.global_position.z)
	ok(near._nearest(here) < 0, "nothing within reach is missing " + where)
	var secrets: Node = root.get_node("Secrets")
	var stand := 0
	for place: SecretPlace in secrets.places:
		if here.distance_to(Vector2(place.position.x, place.position.z)) < secrets.PLACE_FROM[String(place.def.form)]:
			stand += 1
			ok(place.is_processing() and place.get_child_count() > 2, "%s stands" % place.def.id)
	for s: Dictionary in secrets.stashes.stashes:
		if here.distance_to(Vector2(s.pos.x, s.pos.z)) < HiddenStashes.BUILT_FROM:
			stand += 1
			ok(s.get("cache") is LootCache, "stash %s has its chest" % s.key)
	ok(secrets.stashes.stashes.size() == HiddenStashes.total(), "every hidden chest is known")
	print("  %d hidden things near, %d plants and stones in the land" % [stand, land.scatter.instance_count])
	var plants := 0
	for f in land.scatter.get_children():
		if f.name.begins_with("Plants"):
			plants += f.count
	ok(plants > 0, "trees stand (%d)" % plants)
