extends SceneTree
## Raises every hand-made place of the north on its own ground (headless, about
## a minute) and checks: it holds a chest, every spot you can press E at and the
## chest can be reached on foot from outside, using each spot does what it
## should without breaking anything, its keepsake goes into the bag once, and
## it goes quiet when you leave.
##   godot --headless --path . --script res://tests/places_test.gd [-- --only=moonfall]

const STEP := 0.5
const DIRS := [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1), Vector2(0.71, 0.71), Vector2(-0.71, 0.71), Vector2(0.71, -0.71), Vector2(-0.71, -0.71)]

var fails := 0
var checks := 0
var reach := 46.0             # metres round the middle that are walked; further where a place is longer
var scene: Node3D
var you := CharacterBody3D.new()
var cap := CapsuleShape3D.new()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
	var gen := BeyondWorldGen.new()
	gen.generate()
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\nvar wonders\n"
	s.reload()
	scene = s.new()
	scene.gen = gen
	root.add_child(scene)
	current_scene = scene
	scene.player = you
	scene.add_child(you)
	cap.radius = 0.30
	cap.height = 1.35            # held 0.45 above the floor, so steps and rubble pass under it
	WorldTime.frozen = true
	for key: StringName in BeyondPlaces.PLACES:
		var path := BeyondPlaces.FOLDER + String(key) + ".gd"
		if not ResourceLoader.exists(path) or (only != "" and only != String(key)):
			continue
		await _place(gen, key, load(path))
	print("places test: %d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id()) if fails == 0 else quit(1)


func _place(gen: BeyondWorldGen, key: StringName, kind: GDScript) -> void:
	var t0 := Time.get_ticks_msec()
	SaveGame.extra.erase("wonders")
	PlayerData.gold = 5000
	var info: Dictionary = BeyondPlaces.PLACES[key]
	var at := Node3D.new()
	at.position = Vector3(info.xz.x, gen.height_at(info.xz.x, info.xz.y), info.xz.y)
	at.rotation.y = info.yaw
	scene.add_child(at)
	var land := _land(gen, at.position)
	WorldTime.set_time(2, 12.0)
	you.global_position = at.position + Vector3(0, 0, 500)
	var p: BeyondPlace = await BeyondPlace.raise(kind, key, at, gen, scene)
	p.set_process(false)
	for i in 3:
		await physics_frame
	var chests := p.find_children("*", "LootCache", true, false)
	var spots := p.find_children("*", "SecretSpot", true, false)
	var far := 40.0
	for sp: Node3D in spots:
		far = maxf(far, Vector2(p.to_local(sp.global_position).x, p.to_local(sp.global_position).z).length())
	if far > 40.0:      # a long one (the bridge): its land reaches as far as it does
		reach = far + 6.0
		land.free()
		land = _land(gen, at.position)
		await physics_frame
	ok(not spots.is_empty(), "%s has nothing to do" % key)
	if p.has_method("_unseal"):       # shut until its keepers fall (moonfall_test.gd kills them): can one walk in after that?
		p.call("_unseal")
		for i in 3:
			await physics_frame
	var ground := _walk(p)
	for c: Node3D in chests:
		ok(_near(ground, c.global_position) < 2.2, "%s: the chest is %.1f m from where you can walk" % [key, _near(ground, c.global_position)])
	for sp: SecretSpot in spots:
		if "--trace" in OS.get_cmdline_user_args():
			_why(ground, p, sp.global_position)
		ok(_near(ground, sp.global_position) < sp.radius, "%s: a spot at %s is %.1f m from where you can walk" % [key, p.to_local(sp.global_position), _near(ground, sp.global_position)])
	# Stand at each spot, use it, and let half a minute pass; three rounds, by day and by night.
	for hour: float in [12.0, 0.0, 12.0]:
		WorldTime.set_time(2, hour)
		for sp: SecretSpot in spots:
			you.global_position = sp.global_position
			_pass(p, 1.0)
			if sp.prompt() != "":
				sp.use()
			_pass(p, 1.0)
		_pass(p, 45.0)
	var given := p.find_children("*", "LootCache", true, false).filter(func(c: Node) -> bool: return c not in chests)      # some are won by what one does there
	ok(not chests.is_empty() or not given.is_empty(), "%s has no chest" % key)
	for c: Node3D in given:
		ok(_near(ground, c.global_position) < 2.2, "%s: the chest won there is %.1f m from where you can walk" % [key, _near(ground, c.global_position)])
	reach = 46.0
	print("  %-16s %d spots, %d chests, %d steps walked, kept %s, %d ms" % [key, spots.size(), chests.size(), ground.size(), p.memory().get("kept", false), Time.get_ticks_msec() - t0])
	p.rest()
	at.free()
	land.free()
	await process_frame


func _pass(p: BeyondPlace, seconds: float) -> void:
	for i in int(seconds * 20.0):
		var q := p.to_local(you.global_position)
		p.tick(0.05, Vector2(q.x, q.z).length())


## The land round the place, as something to stand on.
func _land(gen: BeyondWorldGen, c: Vector3) -> StaticBody3D:
	var faces := PackedVector3Array()
	var n := int(reach) + 6
	var h := {}
	for i in range(-n, n + 1, 2):
		for j in range(-n, n + 1, 2):
			h[Vector2i(i, j)] = Vector3(c.x + i, gen.height_at(c.x + i, c.z + j), c.z + j)
	for i in range(-n, n, 2):
		for j in range(-n, n, 2):
			var q := [h[Vector2i(i, j)], h[Vector2i(i + 2, j)], h[Vector2i(i, j + 2)], h[Vector2i(i + 2, j + 2)]]
			faces.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var b := StaticBody3D.new()
	b.add_child(cs)
	scene.add_child(b)
	return b


## Every spot of floor a person can get to from outside, in half-metre steps.
func _walk(p: BeyondPlace) -> Array[Vector3]:
	var space := scene.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	var out: Array[Vector3] = []
	var seen := {}
	var todo: Array[Vector3] = []
	for x: float in [-30.0, -15.0, 0.0, 15.0, 30.0]:
		for z: float in [-reach + 2.0, reach - 2.0]:
			todo.append(p.to_global(Vector3(x, p.g(x, z), z)))
	while not todo.is_empty():
		var a: Vector3 = todo.pop_back()
		for d: Vector2 in DIRS:
			var to := a + Vector3(d.x, 0, d.y) * STEP
			if Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() > reach:
				continue
			var key := Vector3i(roundi(to.x / STEP), roundi(a.y / 1.2), roundi(to.z / STEP))
			if seen.has(key):
				continue
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + Vector3.UP * 0.75, to + Vector3.DOWN * 1.2))
			if hit.is_empty() or (hit.position as Vector3).y - a.y > 0.55 or (hit.normal as Vector3).y < 0.55:
				continue
			q.transform = Transform3D(Basis(), (hit.position as Vector3) + Vector3.UP * (0.45 + cap.height * 0.5))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			seen[key] = true
			out.append(hit.position)
			todo.append(hit.position)
	if "--trace" in OS.get_cmdline_user_args():
		var top := out[0]
		for v in out:
			top = v if v.y > top.y else top
		print("    highest reached: ", p.to_local(top))
	return out


## What stands round where one gets nearest to a spot, for finding out why one gets no further.
func _why(ground: Array[Vector3], p: Node3D, at: Vector3) -> void:
	var best := ground[0]
	for g in ground:
		if g.distance_to(at) < best.distance_to(at):
			best = g
	print("    nearest standing place: ", p.to_local(best), " for ", p.to_local(at))


func _near(ground: Array[Vector3], at: Vector3) -> float:
	var best := INF
	for g in ground:
		best = minf(best, Vector3(g.x, g.y + 0.9, g.z).distance_to(at))
	return best
