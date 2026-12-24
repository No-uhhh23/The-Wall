extends SceneTree
# --scene= --at=x,z,yaw;...
var scene := "outpost"; var spots := ["0,-20,0"]
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="): scene = a.substr(8)
		if a.begins_with("--at="): spots = Array(a.substr(5).split(";"))
	_run.call_deferred()
func fr(n: int) -> void:
	for i in n: await process_frame
func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	seed(3)
	var L: Node = root.get_node("Loading")
	if scene == "outpost": change_scene_to_file("res://scenes/main.tscn")
	else: load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
	await fr(5)
	while L.get("busy"):
		if L.get("_waiting_key"):
			var k := InputEventKey.new(); k.keycode = KEY_SPACE; k.pressed = true; root.push_input(k)
		await process_frame
	while current_scene == null or ("ready_to_play" in current_scene and not current_scene.get("ready_to_play")) or get_first_node_in_group("players") == null: await process_frame
	await fr(500)
	_bodies()
	for s: String in spots:
		var me: Node3D = get_first_node_in_group("players")
		if me == null: me = current_scene.get_node("Player")
		if s != "stay":
			var v := s.split_floats(",")
			var q := PhysicsRayQueryParameters3D.create(Vector3(v[0], 400, v[1]), Vector3(v[0], -80, v[1]))
			var h: Dictionary = me.get_world_3d().direct_space_state.intersect_ray(q)
			me.global_position = Vector3(v[0], (h.position.y if h else 0.0) + 0.3, v[1])
		await fr(400)
		print("SPOT ", s, " at ", me.global_position, " npcs ", get_nodes_in_group("npcs").size(), " nodes ", Performance.get_monitor(Performance.OBJECT_NODE_COUNT), " active bodies ", Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS), " pairs ", Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS))
		_moves(me)
		var t := Time.get_ticks_usec()
		await fr(300)
		print("PLAIN frame ms ", (Time.get_ticks_usec() - t) / 300000.0)
		paused = true
		await fr(5)
		t = Time.get_ticks_usec()
		await fr(200)
		print("PAUSED frame ms ", (Time.get_ticks_usec() - t) / 200000.0)
		paused = false
		await fr(5)
		EngineDebugger.send_message("probe:start", [])
		await fr(320)
		EngineDebugger.send_message("probe:stop", [scene + " " + s])
		await fr(10)
	await fr(30)
	OS.kill(OS.get_process_id())

func _bodies() -> void:
	var by := {}
	for n in current_scene.find_children("*", "CollisionObject3D", true, false):
		if n is StaticBody3D and not n is AnimatableBody3D:
			var trimesh := 0
			for c in n.get_children():
				if c is CollisionShape3D and c.shape is ConcavePolygonShape3D: trimesh += 1
			by["static"] = by.get("static", 0) + 1
			by["static trimesh"] = by.get("static trimesh", 0) + trimesh
			continue
		var k := "%s %s L%d M%d %s in %s" % [n.get_class(), n.get_script().resource_path.get_file() if n.get_script() else "-", n.collision_layer, n.collision_mask, ("mon%s able%s" % [n.monitoring, n.monitorable]) if n is Area3D else "", n.get_parent().get_script().resource_path.get_file() if n.get_parent().get_script() else n.get_parent().name]
		by[k] = by.get(k, 0) + 1
	for k in by: print("BODY ", by[k], " ", k)

func _moves(me: Node3D) -> void:
	var rows := []
	for b in current_scene.find_children("*", "CharacterBody3D", true, false):
		if b.global_position.distance_to(me.global_position) > 90.0 or not b.is_inside_tree(): continue
		var c := KinematicCollision3D.new()
		var t := Time.get_ticks_usec()
		for i in 20: b.test_move(b.global_transform, Vector3(0.03, -0.02, 0.03), c, 0.001, true, 6)
		var us := (Time.get_ticks_usec() - t) / 20.0
		var q := PhysicsShapeQueryParameters3D.new()
		var sh := SphereShape3D.new(); sh.radius = 1.0
		q.shape = sh; q.transform = Transform3D(Basis(), b.global_position); q.exclude = [b.get_rid()]
		var near := {}
		for h in b.get_world_3d().direct_space_state.intersect_shape(q, 64):
			var o: CollisionObject3D = h.collider
			var own: Shape3D = null
			var sid := o.shape_find_owner(h.shape)
			own = o.shape_owner_get_shape(sid, 0)
			var nm := "%s/%s:%s%s" % [o.get_parent().name, o.name, own.get_class().left(9), ("(%d)" % (own.get_faces().size() / 3)) if own is ConcavePolygonShape3D else ""]
			near[nm] = near.get(nm, 0) + 1
		rows.append([us, b.name, near])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	for r in rows.slice(0, 9): print("MOVE %.0f us %s  touches %s" % [r[0], r[1], str(r[2]).left(400)])
