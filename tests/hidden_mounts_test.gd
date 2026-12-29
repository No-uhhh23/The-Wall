extends SceneTree
## Headless, in the real land beyond: every hidden mount from sleep to saddle.
## It sleeps in its lair, wakes when you come, fights, gives in instead of
## dying, waits lying down (also after you went away), takes the saddle, can be
## ridden, stays yours in the save, and is never found in its lair again.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/hidden_mounts_test.gd [-- --only=azkar]

var bad := 0
var scene: Node
var p: Adventurer


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	print(("  ok   " if yes else "  FAIL ") + what)
	if not yes:
		bad += 1


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		only = a.trim_prefix("--only=") if a.begins_with("--only=") else only
	SaveGame.extra = {}
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	var safe := false     # the land takes its time here, and the one who waits at the gate must not be eaten meanwhile
	while not scene.get("ready_to_play") or not scene.north_ready:
		if not safe and scene.get("ready_to_play"):
			safe = true
			Combat.health_of(scene.player).invulnerable = true
		await process_frame
	Combat.health_of(scene.player).invulnerable = false
	print("loaded after %d s" % (Time.get_ticks_msec() / 1000))
	OS.low_processor_usage_mode_sleep_usec = 0
	p = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	for id: StringName in HiddenMounts.LAIRS:
		if only == "" or String(id) in only.split(","):
			await _one(id)
	print("RESULT hidden mounts: %d failures" % bad)
	OS.kill(OS.get_process_id())


func _one(id: StringName) -> void:
	print(id)
	var l: Dictionary = HiddenMounts.LAIRS[id]
	var out := Vector2(-sin(l.yaw), -cos(l.yaw))       # the open side
	var lairs: HiddenMounts = scene.get_node("HiddenMounts")
	_stand(l.at + out * 70.0)
	var m: Mob = await _wait_for(id, 900)
	ok(m != null, "stands in its lair")
	if m == null:
		return
	ok(m.poses.lie > 0.95 and m.poses.asleep and m.state == Mob.State.IDLE, "asleep, lying down")
	for i in 900:
		if not lairs._busy and lairs._lairs.has(id):
			break
		await process_frame
	var place: Node3D = lairs._lairs.get(id)
	var chests := 0
	if place:
		for n in get_nodes_in_group("loot_caches"):
			chests += 1 if place.is_ancestor_of(n) else 0
	ok(chests >= 1, "the lair is built and holds %d chest(s)" % chests)
	_stand(l.at + out * 9.0)
	Combat.health_of(p).heal(1.0e6, false)
	var woke := false
	var struck := false
	for i in 900:
		await physics_frame
		Combat.health_of(p).heal(1.0e6, false)
		woke = woke or (m.poses.lie < 0.1 and m.state != Mob.State.IDLE)
		struck = struck or m.state == Mob.State.ATTACK
		if woke and struck:
			break
	ok(woke, "wakes and gets up")
	ok(struck, "attacks")
	m.take_damage(1.0e7, p, {})
	ok(m.is_dead(), "beaten")
	ok(bool(HiddenMounts.memory(id).get("beaten", false)) and bool(HiddenMounts.memory(id).get("found", false)), "the save knows it was found and beaten")
	_stand(Vector2(m.global_position.x, m.global_position.z) + out * 3.5)
	await _frames(200)
	ok(is_instance_valid(m) and m.poses.lie > 0.95 and m.rig.visible, "lies down before you, whole")
	# away and back: it is still lying there
	_stand(l.at + out * 900.0 if absf(l.at.x + out.x * 900.0) < 1900.0 else l.at - out * 900.0)
	for i in 600:
		await process_frame
		if not is_instance_valid(m):
			break
	ok(not is_instance_valid(m), "left behind when you go far away")
	_stand(l.at + out * 30.0)
	m = await _wait_for(id, 900)
	ok(m != null and m.is_dead() and m.poses.lie > 0.95, "still lying there when you come back")
	if m == null:
		return
	_stand(Vector2(m.global_position.x, m.global_position.z) + out * 3.5)
	await _frames(20)
	var spots := m.find_children("*", "SecretSpot", true, false)
	ok(spots.size() == 1 and (spots[0] as SecretSpot).prompt() != "", "offers itself: %s" % ((spots[0] as SecretSpot).prompt() if spots else "nothing"))
	if spots.is_empty():
		return
	(spots[0] as SecretSpot).use()
	for i in 1200:
		await process_frame
		if not lairs._taking and MountCatalog.owns(String(id)):
			break
	ok(MountCatalog.owns(String(id)) and MountCatalog.active_id() == String(id), "yours")
	await _frames(240)
	var mounts := scene.get_children().filter(func(n): return n is Mount and not n.is_queued_for_deletion())
	ok(mounts.size() == 1, "one mount in the world (%d)" % mounts.size())
	var mount: Mount = mounts[0]
	ok(mount.rig._beast != null and mount.rig.lying() < 0.05, "stands with a saddle on")
	p.global_position = mount.global_position + mount.global_basis.x * 2.4 + Vector3(0, 0.6, 0)
	await _frames(20)
	ok(mount.can_ride(), "can be ridden")
	mount.ride()
	await _frames(10)
	ok(mount.is_ridden() and p.look.seated, "you sit on it (%.2f m up)" % p.look.seat_height)
	var saddle: float = mount.rig._beast._seat.global_position.y - mount.global_position.y
	ok(absf(saddle - mount.rig.seat_y) < 0.35 and absf(p.look.seat_height + 1.0 - saddle) < 0.4, "the saddle is under you (%.2f m up)" % saddle)
	var a := p.global_position
	var slip := 0.0
	var frame := -1
	for i in 150:
		p.move_intent = Vector3(out.x, 0, out.y)
		p.wants_sprint = true
		await physics_frame
		Combat.health_of(p).heal(1.0e6, false)
		if Engine.get_process_frames() != frame:      # the mount is placed once a drawn frame, so only a frame's first tick counts, less that tick's own way
			slip = maxf(slip, Vector2(p.global_position.x - mount.global_position.x, p.global_position.z - mount.global_position.z).length() - p.velocity.length() / 60.0)
		frame = Engine.get_process_frames()
	p.move_intent = Vector3.ZERO
	p.wants_sprint = false
	ok(p.global_position.distance_to(a) > 18.0 and slip < 0.6, "gallops %.0f m in 2.5 s" % p.global_position.distance_to(a))
	if String(mount.info.get("ability", "")) == "fly":
		var y := p.global_position.y
		p.wants_jump = true
		Input.action_press("jump")
		await _frames(100)
		Input.action_release("jump")
		ok(mount.flying and p.global_position.y - y > 5.0, "flies (+%.0f m)" % (p.global_position.y - y))
		Input.action_press("dodge")
		for i in 900:
			await physics_frame
			if not mount.flying:
				break
		Input.action_release("dodge")
		ok(not mount.flying, "lands")
	mount.dismount()
	await _frames(20)
	ok(not mount.is_ridden(), "gets down")
	var kept: Variant = JSON.parse_string(JSON.stringify(SaveGame.extra))
	SaveGame.extra = kept
	ok(MountCatalog.owns(String(id)) and not HiddenMounts.at_home(id), "still yours after saving and loading")
	_stand(l.at + out * 30.0)
	ok(await _wait_for(id, 240) == null, "its lair is empty now")


func _stand(at: Vector2) -> void:
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(at.x, scene.gen.height_at(at.x, at.y) + 1.0, at.y)


func _wait_for(id: StringName, frames: int) -> Mob:
	for i in frames:
		await process_frame
		for n in get_nodes_in_group("mobs"):
			if n is Mob and n.mob_id == id and not n.is_queued_for_deletion() and n.is_inside_tree():
				return n
	return null


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
