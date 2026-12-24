extends SceneTree
## The land round the two squares (BeyondRim, BeyondRimLand): the ground is solid where it is
## drawn, the seams with the squares are level, the lakes end at the rim, and falling off brings you back.
##   godot --headless --path . --script res://tests/rim_test.gd      (about a minute)

var fails := 0
var checks := 0


func _init() -> void:
	_run.call_deferred()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _run() -> void:
	BeyondTravel.pending_spawn = &"verdant_gate"
	var t0 := Time.get_ticks_msec()
	var scene: Node3D = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	print("ready after %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	ok(scene.rim_land.solid, "the rim is solid before you can play")
	var gen: BeyondWorldGen = scene.gen
	var rim := gen.rim
	await physics_frame
	await physics_frame
	var space := scene.get_world_3d().direct_space_state
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var r := rim.rect()
	var tried := 0
	var worst := 0.0
	while tried < 400:
		var p := Vector2(rng.randf_range(r.position.x, r.end.x), rng.randf_range(r.position.y, r.end.y))
		if BeyondWorldGen.inside(p.x, p.y, -8.0) or not gen.on_land(p.x, p.y, 4.0) or gen.height_at(p.x, p.y) < 0.5:
			continue
		tried += 1
		var y := gen.height_at(p.x, p.y)
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 900, p.y), Vector3(p.x, -400, p.y))
		q.exclude = scene.scatter._bodies + get_nodes_in_group("great_rocks").map(func(b: StaticBody3D) -> RID: return b.get_rid())
		var hit := space.intersect_ray(q)
		var off := absf((hit.position as Vector3).y - y) if not hit.is_empty() else INF
		worst = maxf(worst, off)
		ok(off < 14.0, "solid ground at %s (off by %.1f)" % [p, off])
	print("ground: 400 spots, furthest off %.1f m" % worst)
	# The seams: the ground just outside a square continues the ground just inside it.
	var step := 0.0
	for k in 1000:
		var z := lerpf(-BeyondWorldGen.NORTH, BeyondWorldGen.HALF - 90.0, k / 1000.0)
		for sd: float in [-1.0, 1.0]:
			var x := BeyondWorldGen.HALF * sd
			step = maxf(step, absf(gen.height_at(x - sd * 0.05, z) - gen.height_at(x + sd * 0.05, z)))
	ok(step < 1.0, "the seams are level (%.2f m)" % step)
	print("seams: highest step %.2f m" % step)
	# Off the edge.
	var player: Adventurer = scene.player
	player.global_position = Vector3(-3000, 0.0, -3300)
	for i in 3:
		await physics_frame
	ok(Adventurer.water_level == BeyondWorldGen.SEA_LEVEL, "the lakes hold water")
	# The carved rock: all there, solid where the player is.
	var rock: Node3D = scene.rim_land.get_node("Cliffs")
	ok(rock._rocks.size() > 100, "%d blocks of carved rock" % rock._rocks.size())
	var b: Vector2i = rock._rocks.keys().filter(func(k: Vector2i) -> bool: return rock._rocks[k].mesh.get_meta("solid").size() > 3000)[0]
	var corner: Vector3 = rock._rocks[b].mesh.get_meta("solid")[0] + rock._rocks[b].position
	player.global_position = Vector3(corner.x, gen.height_at(corner.x, corner.z) + 2.0, corner.z)
	for i in 240:
		if rock.get_children().any(func(n: Node) -> bool: return n is StaticBody3D):
			break
		await physics_frame
	ok(rock.get_children().any(func(n: Node) -> bool: return n is StaticBody3D), "the rock near by is solid")
	player.global_position = Vector3(-5500, -30.0, -2048)
	for i in 3:
		await physics_frame
	ok(Adventurer.water_level < -1000.0, "no water in the air past the rim")
	player.global_position.y = scene.FALL_LIMIT - 5.0
	for i in 20:
		await physics_frame
	ok(player.global_position.distance_to(scene.spawn_position(&"verdant_gate")) < 30.0, "who falls off is back at the gate")
	player.global_position = Vector3(scene.rim_land.crater.LAVA.x, scene.rim_land.crater.get_node("Lava").position.y, scene.rim_land.crater.LAVA.y)
	ok(scene.rim_land.burns(player.global_position), "the crater burns")
	player.global_position = Vector3(-3000, 6.0, -3300)      # or they burn while the plants go up
	while not scene.rim_ready:
		await process_frame
	print("everything stands after %.1f s, %d plants and rocks" % [(Time.get_ticks_msec() - t0) / 1000.0, scene.scatter.instance_count])
	print("rim test: %d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id())
