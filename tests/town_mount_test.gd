extends SceneTree
## Your mount in the outpost: whistle, ride through the streets, people out of the way, off at a door, sent home,
## never on top of anybody, nothing there before the whistle. In the real town, headless (about 100 s a part).
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/town_mount_test.gd -- [--id=courser,aldervane]
##   --part=streets: a ride along the roads [--roads=lantern_way,...]    --part=edges: the cliff, a gate, a duel

var fails := 0
var main: Node
var me: Adventurer


func check(ok: bool, what: String) -> void:
	print("TOWNMOUNT %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func ticks(n: int) -> void:
	for i in n:
		await physics_frame
		await process_frame


func until(done: Callable, sec: float) -> bool:
	for i in int(sec * 60.0):
		if done.call():
			return true
		await ticks(1)
	return done.call()


func key(down: bool) -> void:
	var e := InputEventAction.new()
	e.action = "call_mount"
	e.pressed = down
	Input.parse_input_event(e)


func whistle(hold := 0.1) -> void:
	key(true)
	await ticks(int(hold * 60.0) + 2)
	key(false)
	await ticks(2)


func mount() -> TownMount:
	var m := main.get_node_or_null("Mount") as TownMount
	return null if m and m.is_queued_for_deletion() else m


func set_down(at: Vector3, yaw := 0.0) -> void:
	me.global_position = at
	me.velocity = Vector3.ZERO
	me.rotation.y = yaw
	var pc := me.get_node("PlayerController")
	pc._yaw = yaw
	me.reset_physics_interpolation()
	await ticks(20)


## Steers by hand: the keys' own node is off.
func go(dir: Vector3, run: bool, sec: float, stop := Callable()) -> bool:
	for i in int(sec * 60.0):
		me.move_intent = dir
		me.wants_sprint = run
		me.hands_on = Engine.get_physics_frames()
		await ticks(1)
		if stop.is_valid() and stop.call():
			me.move_intent = Vector3.ZERO
			return true
	me.move_intent = Vector3.ZERO
	return false


func sit() -> bool:
	if mount() == null:
		return false
	mount().ride()
	return await until(func() -> bool: return me.look.vault == null, 6.0) and mount().is_ridden()


func _run() -> void:
	var ids := ["courser"]
	var part := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			ids = Array(a.substr(5).split(","))
		if a.begins_with("--part="):
			part = a.substr(7)
		if a.begins_with("--roads="):
			_roads = Array(a.substr(8).split(","))
	SaveGame.intro_done = true
	SaveGame.extra = {"mounts": {"owned": MountCatalog.MOUNTS.map(func(m: Dictionary) -> String: return m.id), "active": ids[0]}}
	RenderingServer.render_loop_enabled = false      # only the pictures are drawn; needs --fixed-fps
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	var t := Time.get_ticks_msec()
	while not main.is_built and Time.get_ticks_msec() - t < 400000:
		await process_frame
	await until(func() -> bool: return main.has_node("TownWhistle") and main.has_node("OutpostHosts"), 60.0)
	await ticks(120)
	me = main.player
	var hosts := main.get_node("OutpostHosts")
	check(mount() == null, "nothing of it in town before the whistle")
	me.get_node("PlayerController").set_physics_process(false)
	var street: Vector3 = hosts.spot("TourInn")
	for id: String in ids:
		print("TOWNMOUNT --- ", id)
		MountCatalog.set_active(id)
		await set_down(street + Vector3(0, 0.3, 0))
		if part != "":
			await call("_" + part)
		else:
			await _round(id, hosts, street)
	print("TOWNMOUNT %s" % ("PASSED" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())


func _round(_id: String, hosts: Node, street: Vector3) -> void:
	var t := Time.get_ticks_usec()
	var made: TownMount = main.get_node("TownWhistle").call_it()
	print("TOWNMOUNT   made in %.1f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
	check(made != null and await until(func() -> bool: return mount() and not mount()._coming and not mount()._arrival.busy(), 12.0), "it comes when called")
	if mount() == null:
		return
	check(mount().global_position.distance_to(me.global_position) < 7.0, "and stands beside you (%.1f m)" % mount().global_position.distance_to(me.global_position))
	check(await sit(), "you can ride it")
	await ticks(10)
	check(hosts._current.is_empty(), "E is for getting down only")

	# somebody stands in the way
	var ahead := Vector3.ZERO
	for i in 16:      # the longest free way
		var dir := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)
		var from := me.global_position + Vector3.UP * 1.2
		var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + dir * 40.0, 1, [me.get_rid()]))
		var far: float = 40.0 if hit.is_empty() else from.distance_to(hit.position)
		if far > ahead.length():
			ahead = dir * far
	print("TOWNMOUNT   free way %.0f m" % ahead.length())
	var folk: Array = get_nodes_in_group("npcs").filter(func(n: Node) -> bool: return n is Adventurer and n.is_calm())
	var who: Adventurer = folk[0]
	var on := ahead.normalized()
	who.global_position = me.global_position + on * minf(ahead.length() * 0.6, 14.0) + Vector3.UP * 0.2
	who.velocity = Vector3.ZERO
	var was := who.global_position
	var near := [INF, 0.0]
	var m := mount()
	await go(on, true, 2.2, func() -> bool:
		if is_instance_valid(who):
			var rel: Vector3 = who.global_position - me.global_position
			near[0] = minf(near[0], maxf(absf(rel.dot(on.cross(Vector3.UP))) - m._half.x, absf(rel.dot(on)) - m._half.z))
		near[1] = maxf(near[1], Vector2(me.velocity.x, me.velocity.z).length())
		return false)
	check(near[0] > 0.1, "nobody is run over: %.2f m clear, they moved %.1f m, top speed %.1f m/s" % [near[0], was.distance_to(who.global_position), near[1]])
	check(near[1] <= TownMount.GALLOP + 0.5, "no faster than the town allows")

	# a wall ahead: the nose stops, and a door gets you down
	var door: Node3D = _a_door(street)
	check(door != null, "found a door to ride at")
	if door:
		var out := door.global_basis.z
		var at := door.global_position + out * 7.0
		await set_down(Vector3(at.x, door.global_position.y + 0.6, at.z), atan2(out.x, out.z))
		check(me.mount != null, "still in the saddle after being set down")
		var off := await go(-out, true, 5.0, func() -> bool: return me.mount == null)
		check(off, "you hop off for the door by yourself")
		await until(func() -> bool: return me.look.vault == null, 4.0)
		var q: Vector3 = mount().global_position - door.global_position
		print("TOWNMOUNT   it stands %.1f m from the door" % q.dot(out))
		check(q.dot(out) - mount()._half.z > 0.7, "its nose is outside")
		var inside := await go_to(door.global_position - out * 1.2, 8.0)
		check(inside, "and you walk in (%.1f m before it)" % (me.global_position - door.global_position).dot(out))
		await ticks(20)
		var why := TownWhistle.refusal(me)
		check(why != "", "it does not come indoors: %s" % why)
		await set_down(Vector3(at.x, door.global_position.y + 0.6, at.z))
	# sent home, held key
	await until(func() -> bool: return me.look.vault == null, 4.0)
	if mount() and mount().global_position.distance_to(me.global_position) > 7.0:
		await whistle()
		check(await until(func() -> bool: return mount() and not mount()._arrival.busy(), 12.0), "whistled over again")
	check(await sit(), "up again")
	await whistle(0.7)
	check(me.mount == null and mount() != null and mount().is_going_home(), "held, the key gets you down and sends it home")
	check(await until(func() -> bool: return mount() == null, 25.0), "it is gone from town")
	check(me.collision_mask & Adventurer.KEEP_BACK == 0 and not me.has_node("RiderHead") and is_equal_approx(me.gravity_scale, 1.0), "you walk as before")
	print("TOWNMOUNT   walk %.1f run %.1f jump %.1f" % [me.walk_speed, me.sprint_speed, me.jump_velocity])


var _roads: Array = ["lantern_way", "lantern_north", "west_link", "forge_lane"]


func _streets() -> void:
	main.get_node("TownWhistle").call_it()
	check(await until(func() -> bool: return mount() and not mount()._coming and not mount()._arrival.busy(), 12.0) and await sit(), "up")
	var m := mount()
	var town: TownBuilder = main.outpost.town
	# along the roads, from point to point
	var rides := 0
	var stuck: Array = []
	var offs: Array = []
	var nearest := INF
	var hit := ""
	var spent := 0
	var frames := 0
	var folk: Array = get_nodes_in_group("players").filter(func(n: Node) -> bool: return n is Adventurer and n != me)
	town._define_roads()
	for road: String in _roads:
		var pts: PackedVector2Array = town.roads[road].pts
		rides += 1
		var a := _on_land(town, pts[0])
		if me.mount == null:
			m.global_position = a
			m.ride()
			await until(func() -> bool: return me.look.vault == null, 6.0)
		await set_down(a + Vector3.UP * 0.4)
		for i in range(1, pts.size()):
			var to := _on_land(town, pts[i])
			var t := 0.0
			var still := 0.0
			while t < 14.0 and me.mount:
				var d := (to - me.global_position) * Vector3(1, 0, 1)
				if d.length() < 2.5:
					break
				var before := me.global_position
				me.move_intent = d.normalized()
				me.wants_sprint = true
				me.hands_on = Engine.get_physics_frames()
				var u := Time.get_ticks_usec()
				m._physics_process(0.0)
				spent += Time.get_ticks_usec() - u
				frames += 1
				await ticks(1)
				t += 1.0 / 60.0
				still = still + 1.0 / 60.0 if before.distance_to(me.global_position) < 0.01 else 0.0
				for b: Variant in folk:
					if is_instance_valid(b) and b.collision_layer & 1:
						var rel: Vector3 = b.global_position - me.global_position
						if absf(rel.y) < 1.8:
							var flat := rel.rotated(Vector3.UP, -me.global_rotation.y)
							var gap := Vector2(maxf(absf(flat.x) - m._half.x, 0.0), maxf(absf(flat.z) - m._half.z, 0.0)).length()
							if gap < nearest:
								nearest = gap
								hit = "%s, %s, can %s, aside %s, at %s, slow %.1f, round %s" % [b.display_name, me.velocity.snappedf(0.1), TownMount.DoorWay._can(b), b.is_making_way(), flat.snappedf(0.1), m._slow, m._round.snappedf(0.1)]
				if still > 2.5:
					stuck.append([road, i, me.global_position.round(), _held_by()])
					break
			if me.mount == null:
				offs.append([road, i, me.global_position.round()])
				break
	check(rides == _roads.size(), "%d roads ridden; %.2f ms a tick for streets and people" % [rides, spent / 1000.0 / maxi(frames, 1)])
	print("TOWNMOUNT   stood still: %s" % [stuck])
	print("TOWNMOUNT   hopped off: %s" % [offs])
	check(nearest > 0.05, "nobody touched on the way: nearest %.2f m (%s)" % [nearest, hit])


## What holds the two up just now.
func _held_by() -> String:
	var out: Array = ["slow %s" % mount()._slow, "door %s" % mount()._door_ahead(-me.global_basis.z), "on floor %s" % me.is_on_floor()]
	for i in me.get_slide_collision_count():
		var c := me.get_slide_collision(i)
		out.append("%s/%s n%s" % [(c.get_collider() as Node).get_parent().name, (c.get_collider() as Node).name, c.get_normal().snappedf(0.1)])
	var from := me.global_position + Vector3.UP * 1.2
	var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from - me.global_basis.z * mount()._nose, 1, [me.get_rid()]))
	out.append("nose %s" % [(hit.collider as Node).get_path() if hit else "free"])
	return ", ".join(out)


## Pictures (xvfb, opengl3): --part=shots --out=DIR
func _shots() -> void:
	var out := "/tmp"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	for v: SubViewport in root.find_children("*", "SubViewport", true, false):
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var town: TownBuilder = main.outpost.town
	await set_down(_on_land(town, Vector2(7, -18)) + Vector3.UP * 0.4, PI)
	main.get_node("TownWhistle").call_it()
	await until(func() -> bool: return mount() and not mount()._coming and not mount()._arrival.busy(), 12.0)
	await _shoot(out + "/town_mount_waits.png")
	await sit()
	me.get_node("PlayerController")._yaw = 0.0
	await go(Vector3(0.25, 0, -1).normalized(), false, 1.5)
	await _shoot(out + "/town_mount_ride.png", false)


func _shoot(file: String, still := true) -> void:
	if still:
		await ticks(20)
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(file)
	print("TOWNMOUNT   picture ", file)


func _edges() -> void:
	main.get_node("TownWhistle").call_it()
	check(await until(func() -> bool: return mount() and not mount()._coming and not mount()._arrival.busy(), 12.0) and await sit(), "up")
	var m := mount()
	var town: TownBuilder = main.outpost.town
	# the cliff
	await set_down(town.to_global(Vector3(0, 0.9, 30.0)), PI)
	var low := me.global_position.y
	await go(Vector3.BACK, true, 4.0)
	check(me.global_position.y > low - 2.0 and not me.is_dead(), "it does not run over the cliff (%s)" % me.global_position.round())

	# through a gate in the saddle
	for shaft: Node in get_nodes_in_group("shafts"):
		if shaft.spawn != GateLocks.FIRST_GATE:
			continue
		var info: Dictionary = main.outpost.shafts.filter(func(s: Dictionary) -> bool: return s.spawn == shaft.spawn)[0]
		var out: Vector3 = info.out
		if me.mount == null:
			m.ride()
		await set_down(info.mouth + out * 3.0 + Vector3.UP * 0.4, atan2(out.x, out.z))
		main._travelling = false
		shaft.player_reached.disconnect(main._on_shaft_reached)
		var got := [false]
		shaft.player_reached.connect(func(_s: Node) -> void: got[0] = true, CONNECT_ONE_SHOT)
		await go(-out, false, 6.0, func() -> bool: return got[0])
		check(got[0], "%s can be entered, %s" % [shaft.shaft_name, "in the saddle" if me.mount else "on foot"])
		if not got[0]:
			print("TOWNMOUNT   mouth %s out %s, at %s: %s" % [info.mouth, out, me.global_position, _held_by() if me.mount else ""])
		break

	# a duel
	await set_down(main.get_node("OutpostHosts").spot("TourInn") + Vector3(0, 0.4, 0))
	if me.mount == null and mount():
		mount().ride()
	var foe: Adventurer = get_nodes_in_group("npcs")[0]
	check(RingDuel.begin(me, foe, false), "a duel is called")
	check(await until(func() -> bool: return mount() == null and me.mount == null, 8.0), "it takes you out of the saddle and the mount home")
	await ticks(60)
	check(TownWhistle.refusal(me) != "" and not me.has_node("RiderHead"), "and it stays away from the ring")


func _on_land(town: TownBuilder, p: Variant) -> Vector3:
	var at := Vector3(p.x, 0, p.y if p is Vector2 else p.z)
	at = town.to_global(at)
	at.y = town.ground.height(at.x, at.z)
	return at


func go_to(to: Vector3, sec: float) -> bool:
	for i in int(sec * 60.0):
		var d := to - me.global_position
		d.y = 0.0
		if d.length() < 0.5:
			me.move_intent = Vector3.ZERO
			return true
		me.move_intent = d.normalized()
		me.wants_sprint = false
		me.hands_on = Engine.get_physics_frames()
		await ticks(1)
	me.move_intent = Vector3.ZERO
	return false


func _a_door(street: Vector3) -> Node3D:
	var keeper: Node = TownMount.DoorKeeper._it
	var doors: Array = keeper.doors.filter(func(d: Node3D) -> bool:
		if d.barred():
			return false
		var out := d.global_basis.z
		var from := d.global_position + Vector3.UP * 1.2 + out * 0.6
		var side := out.cross(Vector3.UP)
		for s: float in [-1.2, 0.0, 1.2]:
			if not root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from + side * s, from + side * s + out * 9.0, 1)).is_empty():
				return false
		return true)
	doors.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(street) < b.global_position.distance_to(street))
	return doors[0] if not doors.is_empty() else null
