extends SceneTree
## Nobody is walled in beyond the Wall (headless, about a minute):
##   godot --headless --fixed-fps 60 --path . --script res://tests/open_land_test.gd -- --no-mobs
## Walks a player-sized body along the trails from the first gate to each of
## the other fifteen and back, with real physics: slopes, rocks and walls count.
## The whole map, trails or not: tools/bake_beyond_passes.py --check

const SPEED := 9.0      # a sprint
var scene: Node3D
var links := {}      # node index -> [[edge, other node]]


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
	var walkers := []
	for s: StringName in BeyondTravel.SPAWNS:
		if s == GateLocks.FIRST_GATE:
			continue
		var way := _route(BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].title, BeyondTravel.SPAWNS[s].title)
		walkers.append(_walker("to " + String(s), way))
		way.reverse()
		walkers.append(_walker("from " + String(s), way))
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
	var bad := 0
	for w: Dictionary in walkers:
		if w.stuck != "" or not w.done:
			bad += 1
			print("FAIL %s: %s" % [w.name, w.stuck])
		else:
			print("ok   %s, %d m, %d s of detours" % [w.name, w.way.size() * 4, w.detour / 60])
	print("OPEN LAND TEST: %s" % ("PASS" if bad == 0 else "FAIL (%d)" % bad))
	OS.kill(OS.get_process_id())


func _walker(label: String, way: PackedVector2Array) -> Dictionary:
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
	if not way.is_empty():
		b.global_position = Vector3(way[0].x, scene.gen.height_at(way[0].x, way[0].y) + 1.0, way[0].y)
	return {"name": label, "way": way.duplicate(), "body": b, "at": 0, "still": 0, "detour": 0,
		"done": way.is_empty(), "stuck": "no trail" if way.is_empty() else ""}


func _step(w: Dictionary) -> void:
	var b: CharacterBody3D = w.body
	var way: PackedVector2Array = w.way
	var here := Vector2(b.global_position.x, b.global_position.z)
	w.still += 1
	while w.at < way.size() and here.distance_to(way[w.at]) < 3.0:
		w.at += 1
		w.still = 0
	if w.at >= way.size():
		w.done = true
		return
	var dir := (way[w.at] - here).normalized()
	if w.still > 60:      # bumped into something: round one side, then the other, wider each time
		w.detour += 1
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
		for i in mini(b.get_slide_collision_count(), 2):
			w.stuck += ", against %s (%s)" % [b.get_slide_collision(i).get_collider().get_path(), b.get_slide_collision(i).get_normal()]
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


## Shortest way along the trails between two named places.
func _route(from: String, to: String) -> PackedVector2Array:
	var tr: Node3D = scene.trails
	var a := -1
	var z := -1
	for i in tr.nodes.size():
		if tr.nodes[i].name == from: a = i
		if tr.nodes[i].name == to: z = i
	var dist := {a: 0.0}
	var via := {}
	var closed := {}
	while not closed.has(z):
		var u := -1
		for k in dist:
			if not closed.has(k) and (u == -1 or dist[k] < dist[u]):
				u = k
		if u == -1:
			return PackedVector2Array()
		closed[u] = true
		for i: int in tr.links[u]:
			var e: Dictionary = tr.edges[i]
			var v: int = e.b if e.a == u else e.a
			if dist[u] + e.len < dist.get(v, INF):
				dist[v] = dist[u] + e.len
				via[v] = [i, u]
	var out := PackedVector2Array()
	var n := z
	while n != a:
		var e: Dictionary = tr.edges[via[n][0]]
		var pts: PackedVector2Array = e.pts.duplicate()
		if e.a == via[n][1]:
			pts.reverse()
		out.append_array(pts)
		n = via[n][1]
	out.reverse()
	return out
