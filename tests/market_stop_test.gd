extends SceneTree
## Odric's first stop is a market: the boot by his side, people on errands, every spot, door and the
## street itself free to walk. About 1.5 min:
##   godot --headless --path . --script res://tests/market_stop_test.gd

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(what: String, good: bool) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	_failed += 0 if good else 1


func _run() -> void:
	await process_frame
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	WorldTime.set_time(1, 16.0)
	change_scene_to_file("res://scenes/main.tscn")
	while not (current_scene and current_scene.name == "Main" and current_scene.has_node("TourProps/KeyWall")):
		await process_frame
	WorldTime.set_time(1, 16.0)
	await create_timer(2.0).timeout
	var hosts = current_scene.get_node("OutpostHosts")
	var town = hosts.town()
	var Yard = load("res://scripts/outpost/town/places/market_yard.gd")
	var at: Vector3 = hosts.spot("TourMarket")
	var boot: Vector3 = hosts.props.boot_at
	ok("the boot stands %.1f m from him" % boot.distance_to(at), boot.distance_to(at) < 4.5 and boot.distance_to(at) > 1.5)
	var space: PhysicsDirectSpaceState3D = current_scene.get_world_3d().direct_space_state
	var blocked := func(p: Vector2, r := 0.38) -> String:
		var q := PhysicsShapeQueryParameters3D.new()
		var c := CapsuleShape3D.new()
		c.radius = r
		c.height = 1.6
		q.shape = c
		q.collision_mask = 1
		q.transform = Transform3D(Basis(), Vector3(p.x, town._gy(p.x, p.y) + 1.25, p.y))
		for hit: Dictionary in space.intersect_shape(q, 8):      # people are not in the way, they walk on
			if hit.collider is StaticBody3D:
				return str(hit.collider.get_path()).right(60)
		return ""
	for e in Yard.ERRANDS:
		ok("room to stand at %s %s" % [e[0], blocked.call(e[0])], blocked.call(e[0]) == "")
	ok("room for the guide %s" % blocked.call(Yard.STOP), blocked.call(Yard.STOP) == "")
	for s in range(66, 100, 2):      # the street, a cart wide
		var rp: Dictionary = town.road_point("lantern_way", s)
		for off: float in [-2.0, 0.0, 2.0]:
			var p: Vector2 = rp.p + Vector2(-rp.dir.y, rp.dir.x) * off
			if blocked.call(p) != "":
				ok("the street is free at %s %s" % [p, blocked.call(p)], false)
	for b: String in ["Tailor", "Fletcher"]:
		var door: Vector3
		for n in get_nodes_in_group("building_doors"):
			if String(n.name) == b + "_Door":
				door = (n as Node3D).global_position
		var from := Vector2(door.x, door.z)
		var to: Vector2 = town.nearest_road(from).p
		var way := from.direction_to(to)
		for k in range(2, int(from.distance_to(to) * 2.0)):
			var p := from + way * k * 0.5
			if blocked.call(p) != "":
				ok("the way to %s at %s %s" % [b, p, blocked.call(p)], false)
	var count := func(r: float) -> int:
		var n := 0
		for g: String in ["npcs", "story_npcs"]:
			for a in get_nodes_in_group(g):
				if a is Node3D and a.visible and a.global_position.distance_to(at) < r:
					n += 1
		return n
	print("hour %.1f, people within 15 m: %d" % [WorldTime.hour(), count.call(15.0)])
	ok("six or more are about the market", count.call(15.0) >= 6)
	Engine.time_scale = 4.0
	Engine.physics_ticks_per_second = 240
	var low := 99
	for k in 12:
		await create_timer(15.0).timeout
		low = mini(low, count.call(15.0))
	print("fewest in the next three minutes: %d" % low)
	ok("and it stays so", low >= 4)
	print("RESULT %d failed" % _failed)
	OS.kill(OS.get_process_id())
