extends SceneTree
## Nobody is walled in beyond the Wall (headless, about a minute):
##   godot --headless --fixed-fps 60 --path . --script res://tests/open_land_test.gd -- --no-mobs
## Walks player-sized bodies with real physics (slopes, rocks and walls count)
## out of every gate and along every trail, both ways, then checks that the
## stretches they managed join all sixteen gates and every landmark.
## The whole map, trails or not: tools/bake_beyond_passes.py --check

const SPEED := 9.0      # a sprint
var scene: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
	scene = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	scene.terrain.set_process(false)
	var props: Node3D = scene.trails.get_node("Props")
	props.set_process(false)
	for i in props.props.size():      # bridges only go up when the player is near
		if props.props[i].kind == "bridge" and not props._built.has(i):
			props._build(i)
	while scene.find_children("WayBack", "Node3D", true, false).size() < 16:
		await process_frame
	var tr: Node3D = scene.trails
	var walkers := []
	for i in tr.edges.size():
		_there_and_back(walkers, tr.edges[i].a, tr.edges[i].b, tr.edges[i].pts)
	for m: Marker3D in scene.spawns_root.get_children():
		var at := -1
		for i in tr.nodes.size():
			if tr.nodes[i].name == String(m.get_meta("title")):
				at = i
		var gate: Vector2 = tr.nodes[at].xz
		var way := PackedVector2Array()
		for k in 7:
			way.append(Vector2(m.position.x, m.position.z).lerp(gate, k / 6.0))
		_there_and_back(walkers, tr.nodes.size() + m.get_index(), at, way)
	await physics_frame
	var left := walkers.size()
	var steps := 0
	while left > 0 and steps < 60 * 900:
		await physics_frame
		steps += 1
		left = 0
		for w: Dictionary in walkers:
			if not w.done:
				_step(w)
				left += 0 if w.done else 1
	# Which places hang together over the stretches that worked both ways.
	var group := range(tr.nodes.size() + 16)
	var failed := 0
	for i in range(0, walkers.size(), 2):
		var there: Dictionary = walkers[i]
		var back: Dictionary = walkers[i + 1]
		if there.stuck == "" and back.stuck == "" and there.done and back.done:
			var from: int = group[there.a]
			for k in group.size():
				if group[k] == from:
					group[k] = group[there.b]
			continue
		failed += 1
		for w: Dictionary in [there, back]:
			if w.stuck != "" or not w.done:
				print("blocked: %s -> %s %s" % [_name(w.a), _name(w.b), w.stuck])
	var cut: Array[String] = []
	var minor: Array[String] = []   # camps and towers off the trail: told, not failed
	var major := {}
	for m in scene.landmarks.get_children():
		major[String(m.get_meta("landmark_name", ""))] = true
	var home: int = group[tr.nodes.size() + scene.spawns_root.get_node(String(GateLocks.FIRST_GATE)).get_index()]
	for k in group.size():
		if group[k] != home and _name(k) != "fork":
			(cut if k >= tr.nodes.size() or major.has(_name(k)) else minor).append(_name(k))
	print("%d stretches walked both ways, %d blocked, %d s of walking" % [walkers.size() / 2, failed, steps / 60])
	if not minor.is_empty():
		print("no clear trail to " + ", ".join(minor))
	print("OPEN LAND TEST: %s" % ("PASS" if cut.is_empty() else "FAIL, no way on foot to " + ", ".join(cut)))
	OS.kill(OS.get_process_id())


func _name(k: int) -> String:
	var tr: Node3D = scene.trails
	if k >= tr.nodes.size():
		return "gate of " + String(scene.spawns_root.get_child(k - tr.nodes.size()).name)
	return tr.nodes[k].name if tr.nodes[k].name != "" else "fork"


func _there_and_back(walkers: Array, a: int, b: int, way: PackedVector2Array) -> void:
	var home := way.duplicate()
	home.reverse()
	walkers.append(_walker(way, a, b))
	walkers.append(_walker(home, b, a))


func _walker(way: PackedVector2Array, a: int, z: int) -> Dictionary:
	var b := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	b.add_child(cs)
	b.collision_layer = 0
	b.collision_mask = scene.player.collision_mask
	b.floor_max_angle = scene.player.floor_max_angle
	b.floor_snap_length = 0.5
	scene.add_child(b)
	b.global_position = Vector3(way[0].x, scene.gen.height_at(way[0].x, way[0].y) + 1.0, way[0].y)
	return {"a": a, "b": z, "way": way, "body": b, "at": 0, "still": 0, "hit": {},
		"done": false, "stuck": ""}


func _step(w: Dictionary) -> void:
	var b: CharacterBody3D = w.body
	var way: PackedVector2Array = w.way
	var here := Vector2(b.global_position.x, b.global_position.z)
	w.still += 1
	while w.at < way.size() and here.distance_to(way[w.at]) < 3.0:
		w.at += 1
		w.still = 0
		w.hit.clear()
	if w.at >= way.size():
		w.done = true
		return
	var dir := (way[w.at] - here).normalized()
	if w.still > 60:      # bumped into something: round one side, then the other, wider each time
		var turn: int = w.still / 100
		dir = dir.rotated((1.2 + 0.25 * (turn / 2 % 5)) * (1.0 if turn % 2 == 0 else -1.0))
		if w.still % 100 > 70:
			dir = (way[w.at] - here).normalized()
	for k in range(w.at + 1, mini(w.at + 8, way.size())):   # cut a corner
		if here.distance_to(way[k]) < 4.0:
			w.at = k
			w.still = 0
	if w.still > 60 * 25:
		w.done = true
		w.stuck = "stuck at (%d, %d, %d), %d m short" % [here.x, b.global_position.y, here.y, (way.size() - w.at) * 4]
		w.stuck += ", trail at (%d, %d, %d), against %s" % [way[w.at].x, scene.gen.height_at(way[w.at].x, way[w.at].y), way[w.at].y, w.hit]
		return
	# Falls, floats and hops as Adventurer does.
	var depth := BeyondWorldGen.SEA_LEVEL - b.global_position.y
	var up := b.velocity.y - 9.8 / 60.0
	if depth > Adventurer.SWIM_DEPTH - 0.25:
		up = 4.4 if w.still > 30 else (depth - Adventurer.SWIM_DEPTH) * 3.0
	elif b.is_on_floor():
		up = 5.5 if w.still > 60 and w.still % 45 == 0 else 0.0
	b.velocity = Vector3(dir.x * SPEED, up, dir.y * SPEED)
	b.move_and_slide()
	for i in b.get_slide_collision_count():
		var n := b.get_slide_collision(i).get_normal()
		if n.y < cos(b.floor_max_angle):
			w.hit[str(b.get_slide_collision(i).get_collider().get_path() if b.get_slide_collision(i).get_collider() else "?").trim_prefix("/root/Beyond/")] = snapped(n, Vector3.ONE * 0.01)

