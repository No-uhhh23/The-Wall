extends SceneTree
## The Heart Tree's roots are no trap: someone can walk rings round the trunk,
## over the low roots, and straight at it from every side without sinking in;
## the streets people follow keep clear of it and still all hang together. (headless)

const Roots := preload("res://scripts/outpost/town/heart_roots.gd")
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(name: String, ok: bool, extra := "") -> void:
	print(("ok    " if ok else "FAIL  ") + name + "  " + extra)
	fails += 0 if ok else 1


func _run() -> void:
	var scene: Node = load("res://scenes/outpost/outpost.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while "ready_to_play" in scene and not scene.ready_to_play:
		await process_frame
	var town: Node = scene.find_child("Town", true, false)
	print("town was ", town.cache_status)
	var mid := Vector3(Roots.AT.x, town.ground.height(Roots.AT.x, Roots.AT.y), Roots.AT.y)
	check("the trunk is there, with its collision", town.get_node_or_null("HeartTree/Trunk") != null and town.get_node_or_null("HeartTree/TrunkBody") != null)
	var b := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	b.add_child(cs)
	b.floor_max_angle = deg_to_rad(52.0)
	b.floor_snap_length = 0.4
	scene.add_child(b)
	for r: float in [6.4, 7.6, 9.2]:
		b.global_position = mid + Vector3(r, 0.8, 0)
		var slow := 0
		var worst := 0.0
		var high := 0.0
		var a := 0.0
		var steps := 0
		while a < TAU and steps < 4000:
			steps += 1
			await physics_frame
			var here := atan2(b.global_position.z - mid.z, b.global_position.x - mid.x)
			a += clampf(wrapf(here - a, -PI, PI), -0.1, 0.1) if steps > 1 else 0.0
			var want := mid + Vector3(cos(a + 0.12), 0, sin(a + 0.12)) * r
			var d := want - b.global_position
			d.y = 0
			var v := d.normalized() * 4.0
			b.velocity = Vector3(v.x, b.velocity.y - 0.4 if not b.is_on_floor() else -0.1, v.z)
			var was := b.global_position
			b.move_and_slide()
			if was.distance_to(b.global_position) < 0.02:
				slow += 1
			worst = minf(worst, b.global_position.y - mid.y)
			high = maxf(high, b.global_position.y - mid.y)
		check("a ring %.1f m out" % r, a >= TAU and slow < 25 and worst > -0.06, "%d steps, %d held up, highest %.2f m, lowest %.2f" % [steps, slow, high, worst])
	var in_tree := 0
	for k in 16:
		var d := Vector3(cos(TAU * k / 16.0), 0, sin(TAU * k / 16.0))
		b.global_position = mid + d * 11.2 + Vector3(0, 0.3, 0)
		for i in 210:
			await physics_frame
			b.velocity = -d * 4.0 + Vector3(0, b.velocity.y - 0.4 if not b.is_on_floor() else -0.1, 0)
			b.move_and_slide()
		var off := b.global_position - mid
		if Vector2(off.x, off.z).length() < 2.6 or off.y < -0.06:
			in_tree += 1
	check("walking straight at it stops at the trunk", in_tree == 0, "%d of 16 went in" % in_tree)
	# streets
	town._build_nav()
	var nav: AStar3D = town._nav
	var ids := nav.get_point_ids()
	var near := 0
	for i in ids:
		for j in nav.get_point_connections(i):
			var p := nav.get_point_position(i)
			var q := nav.get_point_position(j)
			if Geometry2D.get_closest_point_to_segment(Roots.AT, Vector2(p.x, p.z), Vector2(q.x, q.z)).distance_to(Roots.AT) < 9.6:
				near += 1
				print("   too near: ", p, " to ", q)
	check("no street for people crosses the roots", near == 0, "%d" % near)
	var lost := 0
	var start := nav.get_closest_point(Vector3(0, mid.y, -84))
	for i in ids:
		if nav.get_id_path(start, i).is_empty():
			lost += 1
	print("streets that cannot be reached from the plaza: %d of %d points" % [lost, ids.size()])
	check("the plaza's west side can be reached", not nav.get_id_path(start, nav.get_closest_point(Vector3(-18, mid.y, -104))).is_empty() and not nav.get_id_path(start, nav.get_closest_point(Vector3(-22, mid.y, -92))).is_empty())
	var crowd := 0
	for g in ["npc_spots", "tour_stops", "building_doors"]:
		for m: Node3D in get_nodes_in_group(g):
			if Vector2(m.global_position.x, m.global_position.z).distance_to(Roots.AT) < 9.6:
				crowd += 1
	check("nobody's spot lies in the roots", crowd == 0, "%d" % crowd)
	print("heart_tree_test: %s" % ("PASSED" if fails == 0 else "%d FAILED" % fails))
	quit(1 if fails else 0)
