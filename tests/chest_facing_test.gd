extends SceneTree
## Every chest beyond the Wall can be opened from the front: nothing solid and no
## drop before it, and a hiding place's chest looks out of its opening.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/chest_facing_test.gd -- --no-mobs --no-mount
## `--list` also names the ones that turned themselves round (LootCache._face_out).

var checks := 0
var fails := 0


func _initialize() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	root.disable_3d = true
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	while not world.ready_to_play:
		await process_frame
	if not world.north_ready:
		await world.north_built
	world.wonders.set_process(false)
	for id: String in world.wonders.spots.keys() + world.wonders.small.keys():
		if not world.wonders.made.has(id):
			await world.wonders._make(id)
	var small: BeyondStructures = world.get_node("Structures")
	for w: Array in small._waiting.duplicate():
		small._waiting.erase(w)
		await small.raise_waiting(w)
	for s: HiddenStashes in world.find_children("*", "HiddenStashes", true, false):
		var i := 0
		for spot: Dictionary in HiddenStashes.spots(world.gen, world.landmarks, _avoid(s)):
			i += 1
			if not s.has_node("Stash_" + String(spot.key)):
				await s._build_one(spot, {}, BeyondWorldGen.SEED + 31337 + i * 71)
	for p: Dictionary in _places():
		var at := Node3D.new()
		at.name = "Place_" + String(p.key)
		at.position = Vector3(p.xz.x, world.gen.height_at(p.xz.x, p.xz.y), p.xz.y)
		at.rotation.y = p.yaw
		world.add_child(at)
		await BeyondPlace.raise(load(BeyondPlaces.FOLDER + String(p.key) + ".gd"), p.key, at, world.gen, world)
	var pace: GDScript = load("res://scripts/ui/loading/load_pace.gd")
	var quiet := 0
	for i in 3000:                  # until nobody builds or sets down any more
		quiet = 0 if pace.active else quiet + 1
		if quiet > 90:
			break
		await physics_frame
	var space := world.get_world_3d().direct_space_state
	for c: LootCache in get_nodes_in_group("loot_caches"):
		if c.hidden_model or c.settle_from < 0.0:
			continue
		checks += 1
		var where := String(world.get_path_to(c.get_parent())) + " " + str(c.global_position.round())
		var skip: Array[RID] = []
		for b in c.find_children("*", "CollisionObject3D", true, false):
			skip.append((b as CollisionObject3D).get_rid())
		var free := c._room_before(space, c.global_rotation.y, skip)
		if free < 1.0:
			fails += 1
			var q := PhysicsRayQueryParameters3D.create(c.global_position + Vector3(0, 0.5, 0), c.global_position + Vector3(0, 0.5, 0) + c.global_basis.z, 1, skip)
			q.hit_from_inside = true
			var hit := space.intersect_ray(q)
			print("FAIL %s: %.1f m free before the %s (%s)" % [where, free, c.kind, world.get_path_to(hit.collider) if hit else "an edge"])
		if String(c.get_parent().name).begins_with("Stash_"):
			var off := rad_to_deg(absf(c.rotation.y))
			if "--list" in OS.get_cmdline_user_args():
				print("stash ", c.get_parent().name, " chest at ", c.position.snapped(Vector3.ONE * 0.01), " turned ", int(off), ", room ", free)
			if off > 50.0:
				fails += 1
				print("FAIL %s: looks %d degrees away from the opening" % [where, off])
		if c.turned != 0.0 and "--list" in OS.get_cmdline_user_args():
			var all := []
			for k in 16:
				all.append(snappedf(c._room_before(space, c.global_rotation.y - c.turned + TAU * k / 16.0, skip), 0.1))
			print("turned %4d  %s, now %.1f m free; as put, all round: %s" % [rad_to_deg(c.turned), where, free, all])
	for site: Node3D in get_nodes_in_group("beyond_landmarks"):      # nor would a place without a chest of its own get one inside its walls
		if site.has_meta("site_kind"):
			for n: Array in await PlaceFinds.nooks(site, float(site.get_meta("poi_radius", 24.0)), 4):
				checks += 1
				if PlaceFinds._inside(site, n[3]):
					fails += 1
					print("FAIL a find of %s would lie inside it, at %s" % [site.name, n[3]])
	print("chest facing: %d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id()) if fails == 0 else quit(1)


func _avoid(_s: HiddenStashes) -> Array:
	return []


func _places() -> Array:
	var out := []
	for key: StringName in BeyondPlaces.PLACES:
		if ResourceLoader.exists(BeyondPlaces.FOLDER + String(key) + ".gd"):
			out.append(BeyondPlaces.PLACES[key].merged({"key": key}))
	return out
