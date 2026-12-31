extends SceneTree
## The Far Beacon: what one sees round the tower is what one stands on (its rocks once swallowed people to the thighs),
## nobody walks into the wood shed's roof, and door, road and sign are clear of everything.
##   godot --headless --audio-driver Dummy --path . --script res://tests/beacon_solid_test.gd      (some seconds)

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	fails += int(not cond)


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var reach := Reach.new()
	world.add_child(reach)
	reach.anim = TownAnim.new()
	reach.add_child(reach.anim)
	await reach._place("beacon")
	for i in 4:
		await physics_frame
	var c := ReachPlaces.at("beacon")
	var seen: Array = []      # what is drawn, but for plants, flames and light
	for mi: MeshInstance3D in reach.places["beacon"].find_children("*", "MeshInstance3D", true, false):
		if mi.name in ["Halo", "Beam", "Dish", "Shadow"] or mi.mesh == null or mi.get_parent().name == "Mirror":
			continue
		var tris := mi.mesh.generate_triangle_mesh()
		if tris:
			seen.append([mi.global_transform, tris])
	ok(seen.size() > 0, "%d meshes stand" % seen.size())
	var space := world.get_world_3d().direct_space_state
	var top := func(x: float, z: float, from: float) -> float:      # the highest thing drawn below `from`
		var best := ReachShape.ground(x, z)
		for e: Array in seen:
			var back: Transform3D = (e[0] as Transform3D).affine_inverse()
			var hit: Dictionary = (e[1] as TriangleMesh).intersect_segment(back * Vector3(x, from, z), back * Vector3(x, best - 0.05, z))
			if not hit.is_empty():
				best = maxf(best, ((e[0] as Transform3D) * (hit.position as Vector3)).y)
		return best
	var tried := 0
	var sunk := 0
	var worst := 0.0
	for i in 41:
		for j in 41:
			var d := Vector2(i - 20, j - 20) * 0.4 + Vector2(0.03, 0.05)
			if d.length() < 3.9 or d.length() > 7.6:
				continue
			var p := c + d
			var ground := ReachShape.ground(p.x, p.y)
			var y: float = top.call(p.x, p.y, ground + 4.5)
			if y < ground + 0.45:      # grass, flags, chips one steps over
				continue
			tried += 1
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(p.x, ground + 5.0, p.y), Vector3(p.x, ground - 0.5, p.y)))
			var floor_y: float = hit.position.y if not hit.is_empty() else ground
			if y - floor_y > 0.3:
				sunk += 1
				worst = maxf(worst, y - floor_y)
				if sunk < 9:
					print("   one sinks %.2f m at %s" % [y - floor_y, d.snappedf(0.1)])
	ok(tried > 60 and sunk <= tried / 25, "one stands on what one sees: %d of %d spots sink, at worst %.2f m" % [sunk, tried, worst])
	# a person fits before the door, along the road to it, and beside the wood under the lean-to
	var body := CapsuleShape3D.new()
	body.radius = 0.35
	body.height = 1.8
	for spot: Array in [["before the door", Vector2(-4.9, 0.0)], ["on the way to it", Vector2(-8.0, -1.5)], ["at the end of the road", Vector2(-14.0, 0.0)], ["on the road by the shelter", Vector2(-19.0, 0.0)],
			["in the shelter", Vector2(-15.5, -9.0)], ["where the keeper sweeps", Vector2(-8.8, 4.6)]]:
		var p: Vector2 = c + spot[1]
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = body
		q.transform = Transform3D(Basis(), Vector3(p.x, ReachShape.ground(p.x, p.y) + 1.15, p.y))
		ok(space.intersect_shape(q, 1).is_empty(), "room for a person " + String(spot[0]))
	print("beacon_solid_test: ", "PASS" if fails == 0 else "%d FAILED" % fails)
	OS.kill(OS.get_process_id())
