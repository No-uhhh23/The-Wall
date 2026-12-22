extends SceneTree
## Walks a player-sized body through the Unfallen on the land's own ground
## (headless, under a minute): along the road from the door to the far side, up
## the hanging street to the palm, onto the light and up to the crest, off the
## edge and gently down again. Then what lies there: every place holds
## something, all of it stands on a floor within reach, and no two hold the same.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/unfallen_test.gd

var fails := 0
var checks := 0
var body: CharacterBody3D
var wave: Node3D
var gen: Object


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	gen = load("res://scripts/beyond/beyond_world_gen.gd").new()
	gen.generate()
	body = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	body.floor_snap_length = 0.5
	root.add_child(body)
	var U: GDScript = load("res://scripts/beyond/unfallen/unfallen.gd")
	wave = U.new()
	wave.position = U.AT
	wave.gen = gen
	root.add_child(wave)
	_land()
	await wave.build_near()
	wave.player = body
	for i in 3:
		await physics_frame
	print("unfallen_test: built after %d ms" % Time.get_ticks_msec())

	# The road, right through, past the arm of stone.
	var at := await _walk([Vector3(0, 0, 90), Vector3(0, 0, 20), Vector3(0, 0, -130), Vector3(-9, 0, -170), Vector3(-9, 0, -205), Vector3(0, 0, -250), Vector3(0, 0, -400), Vector3(0, 0, -530), Vector3(0, 0, -556)], "road")
	ok(at.z < -554.0, "through the road, stopped at %s" % at)
	at = await _walk([Vector3(0, 0, -300), Vector3(0, 0, -250)], "back")
	ok(at.z > -251.5, "back into the hall, stopped at %s" % at)

	# Those who ran stand along both walls, and a day takes them south, not back.
	var runners: Node3D = wave.hall.runners
	var before: Array = runners.get_children().map(func(m: Node3D) -> float: return m.position.z)
	runners.stand(wave.strides() + 0.72)
	var forward := 0
	var seen := 0
	for i in before.size():
		var m: Node3D = runners.get_child(i)
		seen += 1 if m.visible and absf(m.position.x) > 5.0 else 0
		forward += 1 if m.position.z > before[i] else 0
	ok(seen == before.size() and seen >= 40, "%d of %d runners stand at a wall" % [seen, before.size()])
	ok(forward >= before.size() - 4, "%d of %d runners step south" % [forward, before.size()])
	runners.stand(wave.strides())

	_sights()

	# The street, from the ground to its end, and over into the palm.
	var hall: Node3D = wave.hall
	var way: Array = [hall.spot(hall.A0 - 0.12, 0.0, 0.5)]
	var a: float = hall.A0
	while a < hall.A1 - 0.03:
		way.append(hall.spot(a, _clear_side(hall, a)))
		a += 0.07
	way.append(hall.spot(hall.A1 - 0.03))
	at = await _walk(way, "street")
	ok(at.y > 100.0 + hall.CLIMB - 2.0, "up the whole street, stopped at %s" % at)
	at = await _walk([hall.spot(hall.A1 - 0.03, 0, 0.3), hall.PALM + Vector3(9, 0.3, 0), wave.crest.FOOT + Vector3(3.0, 0, 0)], "palm")
	ok(Vector2(at.x - wave.crest.FOOT.x, at.z - wave.crest.FOOT.z).length() < 4.0 and at.y > 204.0, "to the light in the palm, stopped at %s" % at)

	# Up, a walk on the crest, down again, up again and off the edge.
	await wave.crest.ride(false)
	await _fall(200)
	at = wave.to_local(body.global_position)
	ok(at.distance_to(wave.crest.LANDING) < 4.0 and body.is_on_floor(), "set down on the crest at %s" % at)
	at = await _walk([at, wave.CREST + Vector3(7.5, 0, 6), wave.CREST + Vector3(-4.0, 0, 6)], "crest")
	ok(at.y > wave.CREST.y - 4.0, "stays up on the crest, at %s" % at)
	await wave.crest.ride(true)
	await _fall(120)
	at = wave.to_local(body.global_position)
	ok(at.y > 200.0 and at.y < 215.0 and body.is_on_floor(), "back in the palm at %s" % at)
	body.global_position = wave.to_global(Vector3(20, 1000, 275))   # past the lip, over the pad
	body.velocity = Vector3.DOWN
	body.move_and_slide()
	var fastest := 0.0
	var frames := 0
	var last := 0.0
	while not body.is_on_floor() and frames < 60 * 90:
		body.velocity.y -= 9.8 / 60.0
		wave._physics_process(1.0 / 60.0)
		fastest = minf(fastest, body.velocity.y)
		last = body.velocity.y
		body.move_and_slide()
		frames += 1
		if frames % 20 == 0:
			await physics_frame
	at = wave.to_local(body.global_position)
	print("  falls %d s, at most %.0f m/s, lands at %s with %.1f m/s" % [frames / 60, -fastest, at, -last])
	ok(frames > 600 and frames < 60 * 90 and at.y < 100.0 and fastest > -36.0, "falls slowly to the pad")

	_finds()
	print("unfallen_test: %d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id())


## The land's ground under the road and the pad before it.
func _land() -> void:
	var hm := HeightMapShape3D.new()
	hm.map_width = 101
	hm.map_depth = 441
	var data := PackedFloat32Array()
	for j in 441:
		for i in 101:
			data.append(gen.height_at(wave.position.x + (i - 50) * 2.0, wave.position.z - 160.0 + (j - 220) * 2.0) / 2.0)
	hm.map_data = data
	var land := StaticBody3D.new()
	var hs := CollisionShape3D.new()
	hs.shape = hm
	hs.scale = Vector3.ONE * 2.0
	land.add_child(hs)
	land.position = wave.position + Vector3(0, 0, -160)
	land.position.y = 0.0
	root.add_child(land)


## The side of the street with the most room, as somebody looking ahead would pick.
func _clear_side(hall: Node3D, a: float) -> float:
	var space := root.world_3d.direct_space_state
	var shape := SphereShape3D.new()
	shape.radius = 0.5
	for out: float in [0.0, -1.2, 1.2, -2.3, 2.3, -3.0, 3.0]:
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = shape
		q.transform.origin = wave.to_global(hall.spot(a, out, 1.1))
		if space.intersect_shape(q, 1).is_empty():
			return out
	return 0.0


func _fall(frames: int) -> void:
	for i in frames:
		body.velocity.y -= 9.8 / 60.0
		body.move_and_slide()
		if i % 10 == 0:
			await physics_frame


func _walk(route: Array, what: String) -> Vector3:
	var start: Vector3 = route[0]
	if start.y == 0.0:
		start.y = wave.ground(start.x, start.z)
	body.global_position = wave.to_global(start + Vector3(0, 0.6, 0))
	body.velocity = Vector3.ZERO
	for leg in range(1, route.size()):
		var to: Vector3 = wave.to_global(route[leg])
		var there := false
		for i in 1400:
			var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
			if d.length() < 0.6:
				there = true
				break
			d = d.normalized() * 9.0
			body.velocity = Vector3(d.x, -1.0 if body.is_on_floor() else body.velocity.y - 0.5, d.z)
			body.move_and_slide()
			if i % 30 == 0:
				await physics_frame
		if not there:
			var hit := body.get_last_slide_collision()
			print("  %s: leg %d to %s stuck at %s against %s" % [what, leg, route[leg], wave.to_local(body.global_position), hit.get_collider().get_path() if hit else "nothing"])
			break
	return wave.to_local(body.global_position)


## What is left out of the picture must be out of sight: from where the hall is
## not drawn no line reaches it, and from where the land is not drawn no line
## reaches a mouth of the road.
func _sights() -> void:
	var hall: Node3D = wave.hall
	var space := root.world_3d.direct_space_state
	var clear := func(from: Vector3, to: Vector3) -> bool:
		return space.intersect_ray(PhysicsRayQueryParameters3D.create(wave.to_global(from), wave.to_global(to))).is_empty()
	var seen := 0
	var asked := 0
	var where := ""
	var rng := RandomNumberGenerator.new()
	for i in 4000:
		var south := i % 2 == 0
		var from := Vector3(rng.randf_range(-160, 160), 0, rng.randf_range(20, 200) if south else rng.randf_range(-760, -535))
		from.y = wave.ground(from.x, from.z) + 1.7 + (rng.randf() * 20.0 if i % 5 == 0 else 0.0)
		if hall._looks_in(from):
			continue
		var a := rng.randf() * TAU
		var to: Vector3 = hall.C + Vector3(cos(a) * rng.randf() * 34.0, rng.randf_range(2.0, 60.0), sin(a) * rng.randf() * 34.0)
		asked += 1
		if clear.call(from, to):
			seen += 1
			where = "%s to %s" % [from, to]
	ok(asked > 1000 and seen == 0, "the hall cannot be seen from where it is not drawn (%d of %d lines, %s)" % [seen, asked, where])
	seen = 0
	asked = 0
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.make_current()
	for i in 4000:
		var a := rng.randf_range(hall.A0, hall.A1)
		var from: Vector3 = hall.spot(a, rng.randf_range(-6.0, 6.0), rng.randf_range(1.0, 4.0)) if i % 3 else hall.C + Vector3(cos(a) * 20.0, rng.randf_range(1.5, 6.0), sin(a) * 40.0)
		cam.global_position = wave.to_global(from)
		if not wave._sealed():
			continue
		var z: float = wave.SOUTH if i % 2 else wave.NORTH
		var to := Vector3(rng.randf_range(-13, 13), wave.road_y(z) + rng.randf_range(0.6, 45.0), z)
		asked += 1
		if clear.call(from, to):
			seen += 1
			where = "%s to %s" % [from, to]
	ok(asked > 1000 and seen == 0, "no daylight from where the land is not drawn (%d of %d lines, %s)" % [seen, asked, where])
	body.global_position = wave.to_global(Vector3(60, 95, 60))
	hall._process(0.0)
	ok(not hall.get_node("Inn").visible and hall.get_node("Road").visible, "from beside the mouth only the road is drawn")
	body.global_position = wave.to_global(Vector3(0, 101, -100))
	hall._process(0.0)
	ok(hall.get_node("Inn").visible, "from the road the hall is drawn")
	cam.global_position = wave.to_global(hall.spot(TAU, 0.0, 2.0))
	wave._process(0.0)
	ok(not wave.get_node("Wave").visible, "deep in the hall the outside is left out")
	cam.global_position = wave.to_global(Vector3(0, 101, 0))
	wave._process(0.0)
	ok(wave.get_node("Wave").visible, "and back again in the road")
	cam.free()


func _finds() -> void:
	var space := root.world_3d.direct_space_state
	var spots := get_nodes_in_group("loot_spots").filter(func(n: Node) -> bool: return wave.is_ancestor_of(n))
	var chests := wave.find_children("*", "LootCache", true, false)
	print("  %d chests, %d loot spots" % [chests.size(), spots.size()])
	ok(chests.size() >= 14, "chests enough: %d" % chests.size())
	for c: Node3D in chests:
		var p := c.global_position
		var near := false
		for k in 16:
			var side := p + Vector3(cos(k * TAU / 16), 0, sin(k * TAU / 16)) * 1.3
			var q := PhysicsRayQueryParameters3D.create(side + Vector3(0, 1.3, 0), side + Vector3(0, -1.6, 0))
			near = near or not space.intersect_ray(q).is_empty()
		ok(near, "%s at %s has a floor beside it" % [c.name, wave.to_local(p)])
	for n: String in ["Bakery", "Weaver", "Tipped", "Inn", "Mapmaker", "Chapel"]:
		var house: Node3D = wave.hall.get_node_or_null(n)
		ok(house != null, "house " + n)
		if house:
			var c := house.global_position
			ok(chests.any(func(x: Node3D) -> bool: return x.global_position.distance_to(c) < 9.0), n + " holds something")
