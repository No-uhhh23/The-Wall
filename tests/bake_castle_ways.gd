extends SceneTree
## Walks over every castle, metre by metre from its gate, and over the three towns beyond, and writes down where one can
## stand and which spots join: scripts/world/castle_ways.res, for Ways. Run it again after
## changing a castle's or a town's walls, floors, stairs or place (about a minute):
##   LOAD_PACE=0 godot --headless --path . --script res://tests/bake_castle_ways.gd -- --no-mobs

const Ways := preload("res://scripts/world/ways.gd")


var ways: Ways
var space: PhysicsDirectSpaceState3D
var spots: Array[Vector3] = []
var ids := {}
var joins: Array[PackedInt32Array] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
	var scene: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	while not scene.north_ready:
		await process_frame
	var life: BeyondTownLife = scene.get_node("Towns")      # they only go up when you come near
	life.set_process(false)
	for t: String in BeyondTowns.TOWNS:
		await life.raise(t)
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	var feet: CharacterBody3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	scene.add_child(feet)
	feet.process_mode = Node.PROCESS_MODE_DISABLED
	feet.global_position = Vector3(0, -900, 0)
	await physics_frame
	await physics_frame
	ways = Ways.new(feet)
	space = scene.get_world_3d().direct_space_state
	var out := Resource.new()
	var walks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/beyond/towns/town_walks.json"))
	var places := {}      # name: middle, height, a spot at the way in, metres round it
	for castle: String in BeyondWorldGen.CASTLES:
		var c: Array = BeyondWorldGen.CASTLES[castle]
		places[castle] = [c[0], c[1], Vector3(c[0].x, c[1], c[0].y) + Basis(Vector3.UP, c[2]) * Vector3(0, 0, -58), scene.CASTLE_REACH]
	for town: String in BeyondTowns.TOWNS:
		var f := BeyondTowns.frame(town)
		var w: Array = walks[town].values()[0]
		places[town] = [Vector2(f.origin.x, f.origin.z), f.origin.y, f * Vector3(w[0], w[1], w[2]), scene.TOWN_REACH]
	for castle: String in places:
		var c: Array = places[castle]
		var start := Vector3(roundf(c[2].x), scene.gen.height_at(roundf(c[2].x), roundf(c[2].z)), roundf(c[2].z))
		if walks.has(castle):
			start.y = c[2].y      # Stillreed stands on boards over a lake
		spots = [start]
		ids = {_key(start): 0}
		joins = [PackedInt32Array()]
		_flood(0, c[0], c[3])
		if walks.has(castle):      # through doors the metre grid misses, by the steps the townspeople take
			for w: Array in walks[castle].values():
				var steps: Array[Vector3] = []
				for n in range(0, w.size(), 3):
					steps.append(BeyondTowns.frame(castle) * Vector3(w[n], w[n + 1], w[n + 2]))
				_lead(steps, c[0], c[3])
			var body: Node3D = life.bodies[castle]
			for d: Dictionary in body.plan.doors:
				var in_door := body.global_transform * Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)), Vector3(d.p[0], d.p[1], d.p[2]))
				var steps: Array[Vector3] = []
				for off: float in [1.8, 0.9, 0.0, -0.9, -1.8]:
					var p := in_door * Vector3(0, 0, off)
					var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP, p + Vector3.DOWN, feet.collision_mask & ~TownDoor.LAYER))
					if hit and (steps.is_empty() or not ways._meets(space, steps[-1], hit.position)):
						steps.append(hit.position)
					elif not steps.is_empty():
						break
				if steps.size() < 5:
					print("CASTLE WAYS    no way through the door of ", d.name, " after ", steps.size())
				_lead(steps, c[0], c[3], 0.2)      # straight through the middle, not past the jamb
		assert(spots.size() < 0xffff)
		var cells := PackedInt32Array()
		var high := 0
		for n in spots.size():
			while joins[n].size() < 4:
				joins[n].append(0xffff)
			cells.append_array([roundi(spots[n].x * 100.0), roundi(spots[n].y * 100.0), roundi(spots[n].z * 100.0), joins[n][0] | joins[n][1] << 16, joins[n][2] | joins[n][3] << 16])
			high += int(spots[n].y > c[1] + 10.0)
		out.set_meta(castle.to_snake_case(), cells)
		print("CASTLE WAYS %s: %d spots, %d of them high up" % [castle, spots.size(), high])
		if walks.has(castle):
			var off := 0
			var all := 0
			for w: Array in walks[castle].values():
				for n in range(0, w.size(), 3):
					var p: Vector3 = BeyondTowns.frame(castle) * Vector3(w[n], w[n + 1], w[n + 2])
					all += 1
					off += int(not spots.any(func(q: Vector3) -> bool: return absf(q.y - p.y) < 0.7 and Vector2(q.x - p.x, q.z - p.z).length() < 1.1))
			print("CASTLE WAYS    %d of %d steps of the townspeople are not on it" % [off, all])
	print("CASTLE WAYS saved: ", error_string(ResourceSaver.save(out, Ways.MAPS, ResourceSaver.FLAG_COMPRESS)))
	OS.kill(OS.get_process_id())


## On from spot i, to everywhere one can step.
func _flood(i: int, middle: Vector2, reach: float) -> void:
	while i < spots.size():
		var p := spots[i]
		for d: Vector2i in Ways.DIRS:
			var to := Vector3(p.x + d.x, p.y, p.z + d.y)
			if Vector2(to.x, to.z).distance_to(middle) > reach:
				continue
			var y := ways._feel_step(space, p, to)
			if is_nan(y) or absf(y - p.y) > 1.0:
				continue
			to.y = y
			var k := _key(to)
			if not ids.has(k):
				ids[k] = spots.size()
				spots.append(to)
				joins.append(PackedInt32Array())
			_join(i, ids[k])
		i += 1


## Along steps somebody can take: what the map lacks of them is added, and all that lies beyond.
func _lead(steps: Array[Vector3], middle: Vector2, reach: float, near := 0.75) -> void:
	var last := -1
	var added := false
	for p in steps:
		var at := _spot_at(p, near)
		var here := at < 0
		if here:
			at = spots.size()
			spots.append(p)
			joins.append(PackedInt32Array())
			var beside := Vector3(roundf(p.x), p.y, roundf(p.z))
			beside.y = ways._feel_step(space, p, beside)
			if not is_nan(beside.y) and ids.has(_key(beside)):
				_join(at, ids[_key(beside)])
			elif not is_nan(beside.y):
				ids[_key(beside)] = spots.size()
				spots.append(beside)
				joins.append(PackedInt32Array())
				_join(at, at + 1)
				_flood(at + 1, middle, reach)
		if last >= 0 and (here or added):
			_join(at, last)
		added = here
		last = at


## Four numbers to a spot: whichever of the two has room keeps the join.
func _join(a: int, b: int) -> void:
	if a == b or joins[a].has(b) or joins[b].has(a):
		return
	if joins[a].size() < 4:
		joins[a].append(b)
	elif joins[b].size() < 4:
		joins[b].append(a)


func _spot_at(p: Vector3, near := 0.75) -> int:
	for i in spots.size():
		var q := spots[i]
		if absf(q.y - p.y) < 0.7 and Vector2(q.x - p.x, q.z - p.z).length() < near and not ways._meets(space, p, q):
			return i
	return -1


func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x), roundi(p.y / 1.5), roundi(p.z))
