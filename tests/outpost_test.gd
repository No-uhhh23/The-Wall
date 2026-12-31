extends SceneTree
## Headless check of the outpost: every shaft exists, leads somewhere
## different, and can be reached on foot: the forest trail to the fissure,
## then through the cavern's halls to four of the doorways.
## Run: godot --headless --path . --script res://tests/outpost_test.gd

func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	print("outpost built in %d ms" % (Time.get_ticks_msec() - t0))
	var outpost: OutpostBuilder = main.get_node("Outpost")
	var spawns := {}
	for s in outpost.shafts:
		spawns[s["spawn"]] = true
	print("shafts=", outpost.shafts.size(), " distinct destinations=", spawns.size(),
		" entrances=", get_nodes_in_group("shafts").size())
	await _frames(60)
	var p: Adventurer = main.get_node("Player")
	print("player pos=", p.global_position, " on_floor=", p.is_on_floor(), " safe=", p.in_safe_zone)
	p.get_node("PlayerController").set_physics_process(false)
	# main.gd would change scene on arrival; count arrivals instead.
	var reached := []
	for e in get_nodes_in_group("shafts"):
		for c in e.player_reached.get_connections():
			e.player_reached.disconnect(c["callable"])
		e.player_reached.connect(func(s: ShaftEntrance) -> void: reached.append(s.shaft_name))
	# One forest trail leads to the great fissure; the 20 shafts are doorways
	# in the cavern behind it. Walk the trail once, then from the crack to
	# four doorways (front to back) through the cavern's halls and tunnels.
	var cave: WallCavern = outpost.get_node("Cavern")
	var trail: PackedVector2Array = outpost._paths[0]
	p.global_position = Vector3(trail[0].x, Rise.at(trail[0].y) + 1.0, trail[0].y)
	p.velocity = Vector3.ZERO
	await _frames(5)
	var route := PackedVector3Array()
	for k in range(1, trail.size()):
		route.append(Vector3(trail[k].x, 0, trail[k].y))
	var stalled := await _walk(p, route, reached, 0)
	var face_ok := p.global_position.z < WallCavern.FACE_Z + 6.0
	print("trail to the fissure: reached=%s pos=%s" % [face_ok, p.global_position])
	var crack := p.global_position
	# Shafts still sealed (GateLocks) have a GateSeal across their mouth. Check
	# that matches, then lift the seals: this test is about the way there.
	var sealed := 0
	var seal_ok := true
	for sh: ShaftEntrance in get_nodes_in_group("shafts"):
		var seal := sh.get_parent().get_node_or_null("Seal")
		sealed += int(seal != null)
		if (seal != null) == GateLocks.is_open(sh.spawn):
			seal_ok = false
			print("seal mismatch at ", sh.shaft_name)
		if seal:
			seal.free()
	print("sealed shafts=%d (match GateLocks: %s)" % [sealed, seal_ok])
	var ok := 0
	var picks := [0, 5, 10, 15, 17]
	for i in picks:
		p.global_position = crack + Vector3(0, 0.5, 0)
		p.velocity = Vector3.ZERO
		await _frames(5)
		var before := reached.size()
		var stuck := await _walk(p, _cave_route(cave, i), reached, before)
		# walk the last bit into the passage
		var out: Vector3 = outpost.shafts[i]["out"]
		for f in 240:
			if reached.size() > before:
				break
			p.move_intent = -Vector3(out.x, 0, out.z).normalized()
			await physics_frame
		var got := reached.size() > before
		ok += int(got)
		print("shaft %d (%s): reached=%s pos=%s stuck_at=%s" % [i, outpost.shafts[i]["name"], got, p.global_position, stuck])
	print("RESULT fissure %s, seals %s, shafts reached %d/%d" % ["ok" if face_ok else "NOT REACHED",
		"ok" if seal_ok else "MISMATCH", ok, picks.size()])
	print("return point for %s -> %s" % [outpost.shafts[3]["spawn"], outpost.return_point(outpost.shafts[3]["spawn"]).get("name")])
	quit()


## Walks p along the points (y ignored). Returns the first point it could not
## get near, or Vector3.INF.
func _walk(p: Adventurer, route: PackedVector3Array, reached: Array, before: int) -> Vector3:
	var stuck := Vector3.INF
	for target in route:
		var f := 0
		var budget := 120 + int(_flat_dist(target, p.global_position) * 20.0)
		while f < budget:
			var d := target - p.global_position
			d.y = 0
			if d.length() < 1.2 or reached.size() > before:
				break
			p.move_intent = d.normalized()
			p.wants_sprint = true
			await physics_frame
			f += 1
		if f >= budget and stuck == Vector3.INF:
			stuck = target
	p.move_intent = Vector3.ZERO
	return stuck


## Crack -> first hall -> halls and tunnels (shortest by room hops) -> the
## doorway's room -> in front of the doorway. World space.
func _cave_route(cave: WallCavern, door: int) -> PackedVector3Array:
	var pts := PackedVector3Array([Vector3(cave.fx, 0, WallCavern.CRACK_END - 4.0), WallCavern.ROOMS[0][0]])
	var goal: int = cave.door_rooms[door]
	# breadth-first over the tunnels
	var prev := {0: -1}
	var queue := [0]
	while not queue.is_empty():
		var r: int = queue.pop_front()
		for key: Vector2i in cave.tunnels:
			for pair in [[key.x, key.y], [key.y, key.x]]:
				if pair[0] == r and not prev.has(pair[1]):
					prev[pair[1]] = r
					queue.append(pair[1])
	var rooms := []
	var at := goal
	while at != -1:
		rooms.push_front(at)
		at = prev[at]
	for k in range(1, rooms.size()):
		var a: int = rooms[k - 1]
		var b: int = rooms[k]
		var seg: PackedVector3Array
		if cave.tunnels.has(Vector2i(a, b)):
			seg = cave.tunnels[Vector2i(a, b)]
		else:
			seg = cave.tunnels[Vector2i(b, a)].duplicate()
			seg.reverse()
		for q in range(1, seg.size()):
			pts.append(seg[q])
	pts.append_array(cave.door_spurs.get(door, PackedVector3Array()))      # a doorway at the end of its own dead end
	var mouth: Vector3 = cave.doors[door].position + cave.doors[door].basis.z * 3.0
	pts.append(mouth)
	var world := PackedVector3Array()
	for q in pts:
		world.append(cave.global_transform * q)
	return world


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


func _frames(n: int) -> void:
	for i in n:
		await physics_frame
