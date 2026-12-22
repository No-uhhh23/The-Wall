extends SceneTree
## Nothing may stand in a street: walks every road, and the path to every house door, and
## looks for anything solid that rises out of the ground there. About a minute.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/street_clear_test.gd [-- --list]

const KERB := 0.25      # higher than this has to be climbed
const ALLOWED := ["StreamBody"]      # the bridges
var town: TownBuilder
var _ball := SphereShape3D.new()
var space: PhysicsDirectSpaceState3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(5.0).timeout
	town = current_scene.find_child("Town", true, false) as TownBuilder
	space = town.get_world_3d().direct_space_state
	var found := {}
	_ball.radius = 0.3
	for name: String in town.roads:
		var pts: PackedVector2Array = town.roads[name].pts
		var half: float = town.roads[name].w / 2.0 - 0.5
		for i in pts.size() - 1:
			var side := (pts[i + 1] - pts[i]).normalized().orthogonal()
			var off := -half
			while off <= half + 0.01:
				_look(pts[i] + side * off, name, found)
				off += 0.4
	for b in town.buildings:
		var node: Node3D = b.node
		var out := node.global_basis.z
		var door := Vector2(b.door.x + out.x * 1.2, b.door.z + out.z * 1.2)
		var to: Vector2 = town.nearest_road(door).p
		for k in int(door.distance_to(to) / 0.4) + 1:
			var p: Vector2 = door.move_toward(to, k * 0.4)
			for side in [-0.5, 0.0, 0.5]:
				_look(p + (to - door).normalized().orthogonal() * side, "door of " + str(node.name), found)
	# signs: a board on legs or a name stone, whole width (hanging shop signs are over head height)
	for sign: Node3D in town.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("text")):
		var low := sign.global_position.y - town.ground.height(sign.global_position.x, sign.global_position.z)
		if low > 1.9:
			continue
		for x in [-1.1, -0.5, 0.0, 0.5, 1.1]:
			var p: Vector3 = sign.global_position + sign.global_basis.x.normalized() * x
			var rd := town.nearest_road(Vector2(p.x, p.z))
			if rd.dist < rd.w / 2.0:
				found["%s | sign \"%s\"" % [rd.road, str(sign.get_meta("text")).replace("\n", " / ")]] = [1, low, Vector2(p.x, p.z)]
	for key: String in found:
		print("  in the way: %s  (%d spots, up to %.2f m, near %.0f, %.0f)" % [key, found[key][0], found[key][1], found[key][2].x, found[key][2].y])
	print("street_clear_test: ", "PASS" if found.is_empty() else "FAILED (%d)" % found.size())
	OS.kill(OS.get_process_id())


func _look(p: Vector2, where: String, found: Dictionary) -> void:
	var y := town.ground.height(p.x, p.y)
	# posts and legs are thin: anything within an arm's width, at waist height
	var s := PhysicsShapeQueryParameters3D.new()
	s.shape = _ball
	s.transform.origin = Vector3(p.x, y + 1.0, p.y)
	s.collision_mask = 1
	for h in space.intersect_shape(s, 8):
		var path := str(town.get_path_to(h.collider))
		if h.collider is CharacterBody3D or ALLOWED.any(func(a: String) -> bool: return a in path) or path.begins_with("Ground") \
				or (where.begins_with("door of ") and path.begins_with(where.trim_prefix("door of "))):
			continue
		var key := "%s | %s | %d,%d (post)" % [where, path, roundi(p.x / 4.0) * 4, roundi(p.y / 4.0) * 4]
		var was: Array = found.get(key, [0, 1.0, p])
		found[key] = [was[0] + 1, 1.0, p]
	var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, y + 1.9, p.y), Vector3(p.x, y - 0.2, p.y), 1)
	for i in 4:
		var hit := space.intersect_ray(q)
		if hit.is_empty() or hit.position.y - y < KERB:
			return
		if not hit.collider is CharacterBody3D:
			var body := str(town.get_path_to(hit.collider))
			if where.begins_with("door of ") and body.begins_with(where.trim_prefix("door of ")):
				return      # its own doorstep
			if ALLOWED.any(func(a: String) -> bool: return a in body):
				return
			var spot := "%s | %s | %d,%d" % [where, body, roundi(p.x / 8.0) * 8, roundi(p.y / 8.0) * 8]
			var before: Array = found.get(spot, [0, 0.0, p])
			var up: float = hit.position.y - y
			found[spot] = [before[0] + 1, maxf(before[1], up), p if up > before[1] else before[2]]
			return
		q.exclude = q.exclude + [hit.rid]
