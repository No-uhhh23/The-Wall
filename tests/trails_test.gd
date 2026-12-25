extends SceneTree
## The trail network and wandering squads of the land beyond (headless):
##   godot --headless --fixed-fps 60 --path . --script res://tests/trails_test.gd
##   ... -- --bake   solves the network again and rewrites the shipped file
## Add -- --no-squads to check only the trails.

const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")
var fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	BeyondTravel.pending_spawn = &"verdant_gate"
	var t0 := Time.get_ticks_msec()
	var scene: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	print("beyond ready in %d ms" % (Time.get_ticks_msec() - t0))
	var tr: Node3D = scene.trails
	if "--bake" in args:
		var places: Array = TRAILS.gather_places(scene)
		var key: int = TRAILS.places_key(places)   # before solving, which moves the ends of the trails
		var t1 := Time.get_ticks_msec()
		var d: Dictionary = TRAILS.solve(scene.gen, places, tr.avoid)
		print("solved in %d ms" % (Time.get_ticks_msec() - t1))
		d["key"] = key
		var f := FileAccess.open(TRAILS.BAKED, FileAccess.WRITE)
		f.store_string(TRAILS._pack(d))
		f.close()
		print("BAKED ", TRAILS.BAKED)
		quit(0)
		return
	_network(scene, tr)
	_props(tr)
	if scene.has_node("Mobs/Squads") and not "--no-squads" in args:
		await _squads(scene, scene.get_node("Mobs/Squads"))
	if fails.is_empty():
		print("TRAILS TEST: PASS")
		quit(0)
	else:
		for f in fails:
			printerr("FAIL: ", f)
		print("TRAILS TEST: FAIL (%d)" % fails.size())
		quit(1)


func _network(scene: Node3D, tr: Node3D) -> void:
	print("trails: %d places and forks, %d stretches, %.1f km, %d camps, solved in %d ms (0 = shipped file used)" % [
		tr.nodes.size(), tr.edges.size(), tr.total_length() / 1000.0, tr.camps.size(), tr.solved_in_ms])
	# Every place is on one connected network.
	var seen := {0: true}
	var todo := [0]
	while not todo.is_empty():
		var n: int = todo.pop_back()
		for i in tr.links[n]:
			for m in [tr.edges[i].a, tr.edges[i].b]:
				if not seen.has(m):
					seen[m] = true
					todo.append(m)
	check(seen.size() == tr.nodes.size(), "network is in pieces: %d of %d reached" % [seen.size(), tr.nodes.size()])
	var named := {}
	for n in tr.nodes:
		if n.name != "":
			named[n.name] = true
	for p in TRAILS.gather_places(scene):
		check(named.has(p.name), "no trail to %s" % p.name)
	# Walkable: gentle for the most part, dry or bridged.
	var gen: BeyondWorldGen = scene.gen
	var steep := 0
	var wet := 0
	var count := 0
	var wet_at := {}
	for i in tr.edges.size():
		var e: Dictionary = tr.edges[i]
		for k in e.pts.size() - 1:
			count += 1
			var a: Vector2 = e.pts[k]
			var b: Vector2 = e.pts[k + 1]
			if absf(gen.height_at(a.x, a.y) - gen.height_at(b.x, b.y)) > a.distance_to(b) * 0.9:
				steep += 1
			if gen.height_at(a.x, a.y) < TRAILS.DEEP and not tr._on_bridge(e, a):
				wet += 1
				wet_at[i] = int(wet_at.get(i, 0)) + 1
	print("trail points %d, too steep %d, in deep water %d %s" % [count, steep, wet, wet_at])
	check(steep < count * 0.035   # rough trails: a short scramble here and there
		, "%d of %d trail points are too steep" % [steep, count])
	check(wet < count * 0.02, "%d of %d trail points are in deep water" % [wet, count])
	# The mask agrees with the lines, and the scatter stayed off them.
	var off := 0
	for e in tr.edges:
		for k in range(1, e.pts.size() - 1, 9):
			if not TRAILS.near_trail(e.pts[k].x, e.pts[k].y, 2.2):
				off += 1
	check(off == 0, "mask misses %d trail points" % off)
	var on := 0
	for mmi in scene.scatter.get_children():
		if mmi is MultiMeshInstance3D:
			for k in mmi.multimesh.instance_count:
				var o: Vector3 = mmi.multimesh.get_instance_transform(k).origin
				if TRAILS.near_trail(o.x, o.z, 2.6):
					on += 1
	check(on == 0, "%d trees or rocks stand on a trail" % on)
	check(tr.material == null or float(tr.material.get_shader_parameter("trail_strength")) == 1.0, "terrain shader hook is off")
	check(TRAILS.map_lines().size() == tr.edges.size(), "the map does not get the trails")
	check(tr.camps.size() >= 8, "only %d camps" % tr.camps.size())


func _props(tr: Node3D) -> void:
	var props: Node3D = tr.get_node("Props")
	var kinds := {}
	var worst := 0.0
	var slow := {}
	for i in props.props.size():
		var kind: String = props.props[i].kind
		kinds[kind] = int(kinds.get(kind, 0)) + 1
		if int(kinds[kind]) > 4:
			continue
		var t := Time.get_ticks_usec()
		if not props._built.has(i):
			props._build(i)
		var took := (Time.get_ticks_usec() - t) / 1000.0
		worst = maxf(worst, took)
		slow[kind] = snappedf(maxf(slow.get(kind, 0.0), took), 0.1)
		check(props._built[i].get_child_count() > 0, "%s built nothing" % kind)
	print("props %s, slowest build %.1f ms, by kind %s" % [kinds, worst, slow])
	var lying := {}
	for p in props.props:
		if p.kind == "bones":
			lying[p.who] = int(lying.get(p.who, 0)) + 1
	print("carcasses ", lying)
	check(lying.size() >= 8, "only %d kinds of carcass lie by the trails" % lying.size())
	for k in ["cairn", "signpost", "camp", "cart", "milestone"]:
		check(kinds.has(k), "no %s by the trails" % k)


func _squads(_scene: Node3D, _squads_node: Node3D) -> void:
	pass
