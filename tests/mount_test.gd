extends SceneTree
## Headless check of mounts: buying (MountCatalog), every body building
## (MountRig), the mount waiting by the arch in the land beyond, riding
## (faster, seated, follows the rider), getting down, whistling it over,
## flying (take off, climb, fast flight, dive, land), climbing a wall,
## sure-footed slopes, the Stables screen and the stablemaster in the outpost.
## Run: godot --headless --path . --script res://tests/mount_test.gd -- --no-mobs --no-loot

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	# --- buying ----------------------------------------------------------------
	SaveGame.extra = {}
	PlayerData.gold = 100
	_check(not MountCatalog.owns_any(), "starts with no mount")
	_check(MountCatalog.buy("pony") != "", "can't buy the pony with 100 gold")
	PlayerData.gold = 1000
	_check(MountCatalog.buy("pony") == "", "buys the pony with 1000 gold")
	_check(PlayerData.gold == 880, "pony cost 120 (gold now %d)" % PlayerData.gold)
	_check(MountCatalog.buy("pony") != "", "can't buy the same mount twice")
	_check(MountCatalog.buy("courser") == "" and MountCatalog.active_id() == "courser", "a new purchase becomes the active mount")
	_check(MountCatalog.set_active("pony") == "" and MountCatalog.active_id() == "pony", "can switch back to the pony")
	_check(MountCatalog.set_active("ram") != "", "can't pick a mount you don't own")
	PlayerData.gold = 100000
	for m in MountCatalog.MOUNTS:
		if not MountCatalog.owns(m.id):
			MountCatalog.buy(m.id)
	var secret := MountCatalog.MOUNTS.filter(func(m): return m.get("hidden", false)).map(func(m): return m.id)
	_check(not secret.any(func(id): return MountCatalog.owns(id)) and MountCatalog.on_show().size() == MountCatalog.MOUNTS.size() - secret.size(),
		"what the world hides is not for sale: %s" % ", ".join(secret))
	_check(MountCatalog.give("tideray") and MountCatalog.active_id() == "tideray", "the tide ray can be given")
	for id in secret:
		MountCatalog.give(id)
	_check(MountCatalog.owned().size() == MountCatalog.MOUNTS.size(), "all %d mounts can be had" % MountCatalog.MOUNTS.size())
	var kinds := {}
	var abilities := {}
	for m in MountCatalog.MOUNTS:
		kinds[m.look.kind] = true
		abilities[m.get("ability", "")] = true
	_check(kinds.size() >= 6 and abilities.has("fly") and abilities.has("climb") and abilities.has("surefoot"),
		"variety: %d body kinds, flyers, climbers and sure-footed" % kinds.size())

	# --- bodies ----------------------------------------------------------------------
	var straight := MountMesh.tube([Vector3(0, 0, 1), Vector3(0, 0, 0), Vector3(0, 0, -1)], [Vector2(0.3, 0.3), Vector2(0.4, 0.4), Vector2(0.3, 0.3)])
	var arr := straight.surface_get_arrays(0)
	var out := 0
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		var radial := Vector3(vs[i].x, vs[i].y, 0)
		if radial.length() > 0.05 and ns[i].dot(radial) > 0.0:
			out += 1
	_check(out > vs.size() * 0.6, "tube surfaces face outward (%d of %d)" % [out, vs.size()])
	for m in MountCatalog.MOUNTS:
		var r := MountRig.new()
		root.add_child(r)
		r.setup(m.look)
		var meshes := r.find_children("*", "MeshInstance3D", true, false).size()
		var beast: bool = m.look.kind == "beast"      # one body and a saddle; its wings are part of it
		var wings: bool = "wings" in load("res://scripts/mounts/mount_bodies.gd").get_def(StringName(m.look.beast)).features if beast else r.find_child("wing_r", true, false) != null
		var flyer: bool = m.get("ability", "") == "fly"
		_check(meshes > (1 if beast else 0 if m.look.has("model") else 5) and r.seat_y > 0.7 and r.seat_y < (3.4 if beast else 2.6) and wings == flyer,
			"%-20s builds: %d parts, saddle %.2f m%s" % [m.name, meshes, r.seat_y, ", wings" if wings else ""])
		r.fly = 1.0 if flyer else 0.0
		r.move_speed = 12.0
		await process_frame
		await process_frame
		r.queue_free()

	# --- beyond: waiting by the arch -------------------------------------------------
	MountCatalog.set_active("courser")
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	var give_up := Time.get_ticks_msec() + 240000   # (a broken scene; a busy cloud machine needs 150 s)
	while Time.get_ticks_msec() < give_up:
		await process_frame
		if scene.get("ready_to_play"):
			break
	await _frames(10)
	var mount := scene.get_node_or_null("Mount") as Mount
	_check(mount != null, "the mount is in the land beyond")
	if mount == null:
		quit(1)
		return
	var p: Adventurer = scene.player
	p.get_node("PlayerController").set_physics_process(false)
	var marker := scene.spawns_root.get_node(String(scene.spawn_name)) as Node3D
	var arch := marker.get_node_or_null("WayBack") as Node3D
	var d_player := mount.global_position.distance_to(marker.global_position)
	_check(d_player < 7.5, "waits near where you come out (%.1f m from the spawn)" % d_player)
	if arch:
		var d_arch := mount.global_position.distance_to(arch.global_position)
		_check(d_arch < 12.0, "waits next to the arch (%.1f m from it)" % d_arch)
	var gy: float = scene.gen.height_at(mount.global_position.x, mount.global_position.z)
	gy = mount.ground_y(mount.global_position.x, mount.global_position.z)   # the court it waits on
	_check(absf(mount.global_position.y - gy) < 0.3, "stands on the ground (y %.2f, ground %.2f)" % [mount.global_position.y, gy])
	_check(mount._is_clear(), "nothing solid where it stands")

	# --- on foot vs riding -----------------------------------------------------------
	var fwd := -marker.global_basis.z
	var foot := await _run(p, fwd, 120)
	p.global_position = mount.global_position + mount.global_basis.x * 1.8 + Vector3(0, 0.5, 0)
	await _frames(20)
	_check(mount.can_ride(), "can ride when standing beside it")
	mount.ride()
	while p.look.vault:      # until they sit
		await process_frame
	await _frames(5)
	_check(mount.is_ridden() and p.look.seated and p.look.seat_height > 0.2, "seated on the saddle (seat %.2f m)" % p.look.seat_height)
	# Loot from the saddle: E takes the pack and keeps you mounted.
	var bag: Node3D = load("res://scripts/combat/loot_bag.gd").new()
	bag.gold = 7
	scene.add_child(bag)
	bag.global_position = p.global_position + mount.global_basis.x * 2.9
	await _frames(3)
	var before_gold: int = PlayerData.gold
	var press := InputEventAction.new()
	press.action = "interact"
	press.pressed = true
	Input.parse_input_event(press)
	await _frames(4)
	_check(mount.is_ridden() and (not is_instance_valid(bag) or not bag.is_in_group("loot_bags")) and PlayerData.gold == before_gold + 7,
		"picks up a pack from the saddle and stays on")
	var start := p.global_position
	var ridden := await _run(p, fwd, 120)
	print("      2 s sprint: on foot %.1f m, galloping %.1f m" % [foot, ridden])
	_check(ridden > foot * 1.4, "galloping is much faster than running")
	var gap := Vector2(mount.global_position.x - p.global_position.x, mount.global_position.z - p.global_position.z).length()
	_check(gap < 0.5, "the mount moves with its rider (%.2f m apart)" % gap)
	_check(p.global_position.distance_to(start) > 5.0, "the rider actually travelled")
	mount.dismount()
	await _frames(10)
	_check(not mount.is_ridden() and not p.look.seated and p.look.seat_height == 0.0, "gets down")
	_check(p.gravity_scale == 1.0 and p.sprint_speed < 12.0, "on-foot speeds restored")
	var off := p.global_position.distance_to(mount.global_position)
	_check(off > 0.8 and off < 3.5, "steps off beside it (%.1f m)" % off)

	# --- whistle ------------------------------------------------------------------------
	await _run(p, fwd, 240)
	_check(p.global_position.distance_to(mount.global_position) > Mount.CALL_DISTANCE, "walked away")
	var ev := InputEventAction.new()
	ev.action = "call_mount"
	ev.pressed = true
	mount._unhandled_input(ev)
	var called_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - called_at < 2500 and (mount._arrival.busy() or not mount.can_ride()):
		await _frames(1)
	_check(p.global_position.distance_to(mount.global_position) < 4.5, "whistling brings it over in %.1f s" % ((Time.get_ticks_msec() - called_at) / 1000.0))
	_check(mount.can_ride(), "and you can get on")

	# --- its nose, and a hand on its neck ----------------------------------------------
	mount.rig._scent = 0.0
	var nose := HiddenStashes.new()
	nose.name = "Nose"
	scene.add_child(nose)
	var secrets := root.get_node("Secrets")
	var kept: Variant = secrets.stashes
	secrets.stashes = nose
	nose.stashes = [{"key": "test_nose", "pos": mount.global_transform * Vector3(-20, 0, -6)}]
	var calls := [0]
	mount.sensed.connect(func(): calls[0] += 1)
	await create_timer(2.0).timeout
	_check(mount.rig.scent and mount.rig.scent_yaw > 0.5 and calls[0] == 1, "smells a hidden chest to its left (%.2f), and calls once" % mount.rig.scent_yaw)
	_check(mount.rig._look_yaw > 0.4, "and turns its head to it (%.2f)" % mount.rig._look_yaw)
	HiddenStashes.found_map()["test_nose"] = true
	await create_timer(0.8).timeout
	_check(not mount.rig.scent, "found: it thinks no more of it")
	HiddenStashes.found_map().erase("test_nose")
	secrets.stashes = kept
	nose.queue_free()
	var arm: Node3D = p.look.get_slot("shoulder_r")
	mount._unhandled_input(ev)
	await create_timer(1.2).timeout
	_check(mount.rig._pat > 0.0 and mount.rig._pat_w > 0.9 and arm.rotation.x > 0.8, "beside it, the same key strokes its neck (arm %.2f)" % arm.rotation.x)
	await create_timer(3.0).timeout
	_check(mount.rig._pat_w < 0.1 and arm.rotation.x < 0.7, "and the arm comes down again (%.2f)" % arm.rotation.x)

	# --- flying ---------------------------------------------------------------------------
	mount = await _swap_mount(scene, mount, "griffin")
	mount.ride()
	while p.look.vault:      # until they sit
		await process_frame
	await _frames(5)
	var y0 := p.global_position.y
	p.wants_jump = true
	Input.action_press("jump")
	await _frames(90)
	_check(mount.flying, "holding Space after a jump takes off")
	var rise := p.global_position.y - y0
	_check(rise > 6.0, "climbs while Space is held (+%.1f m)" % rise)
	Input.action_release("jump")
	var hs := 0.0
	for i in 150:
		p.move_intent = fwd
		p.wants_sprint = true
		await physics_frame
		hs = maxf(hs, Vector2(p.velocity.x, p.velocity.z).length())
	_check(hs > 22.0, "flies fast with Shift (%.0f m/s)" % hs)
	_check(absf(mount.global_position.y - p.global_position.y) < 0.6, "the griffin stays under its rider in the air")
	p.move_intent = Vector3.ZERO
	p.wants_sprint = false
	var high := p.global_position.y
	Input.action_press("dodge")
	var landed := false
	for i in 900:
		await physics_frame
		if not mount.flying:
			landed = true
			break
	Input.action_release("dodge")
	_check(high - p.global_position.y > 3.0, "Ctrl dives (%.0f m down)" % (high - p.global_position.y))
	_check(landed and p.gravity_scale == 1.0, "lands on touching the ground")
	mount.dismount()
	await _frames(5)

	# --- climbing ---------------------------------------------------------------------------
	mount = await _swap_mount(scene, mount, "cragback")
	mount.ride()
	while p.look.vault:      # until they sit
		await process_frame
	await _frames(5)
	var wall := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(16, 40, 2)
	cs.shape = box
	wall.add_child(cs)
	scene.add_child(wall)
	var base := p.global_position
	wall.global_transform = Transform3D(Basis.looking_at(fwd, Vector3.UP), base + fwd * 5.0 + Vector3(0, 19.0, 0))
	await _frames(3)
	var seen_climb := false
	var top := base.y
	for i in 240:
		p.move_intent = fwd
		await physics_frame
		seen_climb = seen_climb or mount.climbing
		top = maxf(top, p.global_position.y)
	_check(seen_climb and top - base.y > 8.0, "runs up a wall (+%.1f m)" % (top - base.y))
	p.move_intent = Vector3.ZERO
	await _frames(90)
	_check(not mount.climbing, "lets go of the wall when you stop pushing")
	wall.queue_free()
	mount.dismount()
	await _frames(5)

	# --- sure-footed -------------------------------------------------------------------------
	mount = await _swap_mount(scene, mount, "ram")
	mount.ride()
	while p.look.vault:      # until they sit
		await process_frame
	await _frames(3)
	_check(absf(rad_to_deg(p.floor_max_angle) - Mount.SUREFOOT_ANGLE) < 0.5, "the ram takes slopes up to %d degrees" % int(Mount.SUREFOOT_ANGLE))
	mount.dismount()
	_check(absf(rad_to_deg(p.floor_max_angle) - 52.0) < 1.0, "back to 52 degrees on foot")

	# --- the Stables screen ----------------------------------------------------------------------
	SaveGame.extra = {}
	PlayerData.gold = 500
	var shop := MountShop.new()
	root.add_child(shop)
	shop.open()   # not awaited: it waits for close()
	await process_frame
	_check(shop.is_open and shop._list.get_child_count() == MountCatalog.MOUNTS.filter(func(m): return not m.get("hidden", false)).size(),
			"the Stables screen lists every mount for sale")
	shop.select("drake")
	_check(shop._buy.disabled, "can't buy the drake with 500 gold")
	shop.select("courser")
	shop._on_buy()
	_check(MountCatalog.owns("courser") and PlayerData.gold == 120, "buys the courser from the screen")
	for i in 600:      # the body is read on a loader thread
		if shop._scene.shown == "courser":
			break
		await process_frame
	_check(shop._preview != null and shop._preview.kind == "kirin", "shows the mount on its stage")
	shop.close()
	_check(not shop.is_open, "closes")
	shop.queue_free()
	scene.queue_free()
	await _frames(5)

	# --- the Stables keeper in the outpost ------------------------------------------------
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 400:
		await process_frame
		var st := main.get_node_or_null("MountStable") as MountStable
		if st and st.keeper and st.hosts:
			break
	var stable := main.get_node_or_null("MountStable") as MountStable
	_check(stable != null, "the outpost has a stable")
	if stable:
		_check(stable.keeper != null, "the stablemaster stands at the Stables (%s)" % stable.keeper_pos)
		_check(stable.display != null, "a pony is tied at the rail")
		print("      griffin showpiece: %s" % ("standing by the stable" if stable.showpiece else "no room, skipped"))
		_check(stable.hosts != null, "the keeper can be talked to (E)")
	print("mount test: %d problem(s)" % fails)
	quit(1 if fails else 0)


## Replaces the mount in the scene with another of yours, next to the player.
func _swap_mount(scene: Node, old: Mount, id: String) -> Mount:
	old.dismount(false)
	scene.remove_child(old)
	old.queue_free()
	MountCatalog.set_active(id)
	var m := Mount.attach(scene)
	var p: Adventurer = scene.player
	m.call_to(p.global_position)
	await _frames(10)
	p.global_position = m.global_position + m.global_basis.x * 1.8 + Vector3(0, 0.5, 0)
	await _frames(10)
	return m


## Sprints the player along dir for n physics frames; returns metres covered.
func _run(p: Adventurer, dir: Vector3, n: int) -> float:
	var a := p.global_position
	for i in n:
		p.move_intent = dir
		p.wants_sprint = true
		if p.is_on_wall() and p.is_on_floor():
			p.wants_jump = true
		await physics_frame
	p.move_intent = Vector3.ZERO
	p.wants_sprint = false
	return Vector2(p.global_position.x - a.x, p.global_position.z - a.z).length()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
