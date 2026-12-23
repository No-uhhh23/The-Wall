extends SceneTree
## Walks over every castle, metre by metre from its gate, and writes down where one can
## stand and which spots join: scripts/world/castle_ways.res, for Ways. Run it again after
## changing a castle's walls, floors, stairs or place (about a minute):
##   LOAD_PACE=0 godot --headless --path . --script res://tests/bake_castle_ways.gd -- --no-mobs

const Ways := preload("res://scripts/world/ways.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
	var scene: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	var feet: CharacterBody3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	scene.add_child(feet)
	feet.process_mode = Node.PROCESS_MODE_DISABLED
	feet.global_position = Vector3(0, -900, 0)
	await physics_frame
	await physics_frame
	var ways := Ways.new(feet)
	var space := scene.get_world_3d().direct_space_state
	var out := Resource.new()
	for castle: String in BeyondWorldGen.CASTLES:
		var c: Array = BeyondWorldGen.CASTLES[castle]
		var gate := Vector3(c[0].x, c[1], c[0].y) + Basis(Vector3.UP, c[2]) * Vector3(0, 0, -58)
		var start := Vector3(roundf(gate.x), scene.gen.height_at(roundf(gate.x), roundf(gate.z)), roundf(gate.z))
		var spots: Array[Vector3] = [start]
		var ids := {_key(start): 0}
		var joins: Array[PackedInt32Array] = [PackedInt32Array()]
		var i := 0
		while i < spots.size():
			var p := spots[i]
			for d: Vector2i in Ways.DIRS:
				var to := Vector3(p.x + d.x, p.y, p.z + d.y)
				if Vector2(to.x, to.z).distance_to(c[0]) > scene.CASTLE_REACH:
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
				if ids[k] > i and not joins[i].has(ids[k]) and joins[i].size() < 4:
					joins[i].append(ids[k])
				elif ids[k] < i and not joins[ids[k]].has(i) and not joins[i].has(ids[k]) and joins[i].size() < 4:
					joins[i].append(ids[k])
			i += 1
		assert(spots.size() < 0xffff)
		var cells := PackedInt32Array()
		var high := 0
		for n in spots.size():
			while joins[n].size() < 4:
				joins[n].append(0xffff)
			cells.append_array([int(spots[n].x), roundi(spots[n].y * 100.0), int(spots[n].z), joins[n][0] | joins[n][1] << 16, joins[n][2] | joins[n][3] << 16])
			high += int(spots[n].y > c[1] + 10.0)
		out.set_meta(castle.to_snake_case(), cells)
		print("CASTLE WAYS %s: %d spots, %d of them high up" % [castle, spots.size(), high])
	print("CASTLE WAYS saved: ", error_string(ResourceSaver.save(out, Ways.MAPS, ResourceSaver.FLAG_COMPRESS)))
	OS.kill(OS.get_process_id())


func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x), roundi(p.y / 1.5), roundi(p.z))
