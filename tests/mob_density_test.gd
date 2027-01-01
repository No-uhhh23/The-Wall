extends SceneTree
## How often a traveller meets monsters. Headless, about a minute:
##   godot --headless --path . --script res://tests/mob_density_test.gd [-- --level=12]
## Walks the trails of the land beyond at a run, kilometres of them and with no
## waiting, and lets the spawner do its work at every half second of the way.
## Nobody is fought. Counts the packs that come within MEET metres, the longest
## stretches without one, and how many monsters are out at once (their cost).

const MEET := 55.0        # near enough to see what it is
const RUN := 6.5          # metres a second
const WALKS := 10
const LENGTH := 1600.0

var fails: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var level := 12
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--level="):
			level = int(a.substr(8))
	var scene: Node3D = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	PlayerData.level = level
	var sp: Node3D = scene.get_node("Mobs")
	sp.set_physics_process(false)
	sp.set_process(false)          # nobody is built: where they would stand is enough
	if sp.squads:
		sp.squads.set_physics_process(false)
	scene.player.set_physics_process(false)
	scene.process_mode = Node.PROCESS_MODE_DISABLED
	var body := Node3D.new()
	root.add_child(body)
	sp.player = body
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var all_met := 0
	var all_m := 0.0
	var gaps: Array = []
	var live: Array = []
	var close: Array = []
	var starts: Array = BeyondTravel.SPAWNS.keys()
	for w in WALKS:
		var from: Vector2 = BeyondTravel.SPAWNS[starts[w * starts.size() / WALKS]].xz
		var way := _way(scene.trails, from, rng)
		var met := {}
		var gap := 0.0
		var worst := 0.0
		var most := 0
		for p: Vector2 in way:
			body.global_position = Vector3(p.x, scene.gen.height_at(p.x, p.y), p.y)
			sp._physics_process(0.5)
			sp._waiting.clear()
			gap += RUN * 0.5
			var n := 0
			var by := 0
			for pack: Array in sp._cells.values() + sp._pois.map(func(g: Dictionary) -> Array: return g.mobs):
				for m in pack:
					if not is_instance_valid(m) or m.is_queued_for_deletion():
						continue
					n += 1
					var d := Vector2(m.position.x, m.position.z).distance_to(p)
					if d < 60.0:
						by += 1
					if d < MEET:
						met[pack[0].get_instance_id()] = true
						worst = maxf(worst, gap)
						gap = 0.0
			live.append(n)
			close.append(by)
			most = maxi(most, n)
			if live.size() % 20 == 0:
				await process_frame       # those left behind are freed
		worst = maxf(worst, gap)
		var metres := way.size() * RUN * 0.5
		all_met += met.size()
		all_m += metres
		gaps.append(worst)
		print("%-20s %4.0f m  %2d packs met, longest stretch without %4.0f m (%3.0f s), most out at once %d" % [
			starts[w * starts.size() / WALKS], metres, met.size(), worst, worst / RUN, most])
	gaps.sort()
	live.sort()
	close.sort()
	var per_km := all_met / all_m * 1000.0
	print("DENSITY level %d: %.1f packs a km, a pack every %.0f s; middle longest stretch %.0f s; out at once: middle %d, most %d; within 60 m: middle %d, most %d" % [
		level, per_km, 1000.0 / per_km / RUN, gaps[gaps.size() / 2] / RUN, live[live.size() / 2], live[-1], close[close.size() / 2], close[-1]])
	if per_km < 9.0:
		fails.append("fewer than 9 packs a km")
	if live[-1] > 75:
		fails.append("over 75 monsters out at once")
	for f in fails:
		print("FAIL: ", f)
	print("MOB DENSITY TEST: ", "PASS" if fails.is_empty() else "FAIL")
	OS.kill(OS.get_process_id())


## Points RUN / 2 apart along the trails from the one nearest to `from`,
## on to whichever begins nearest to where the last ended.
func _way(trails: Node3D, from: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array()
	var used := {}
	var at := from
	while out.size() * RUN * 0.5 < LENGTH:
		var best := -1
		var best_d := INF
		var back := false
		for i in trails.edges.size():
			if used.has(i):
				continue
			var pts: PackedVector2Array = trails.edges[i].pts
			for e in 2:
				var d := at.distance_to(pts[0] if e == 0 else pts[-1]) + rng.randf() * 5.0
				if d < best_d:
					best_d = d
					best = i
					back = e == 1
		if best < 0:
			break
		used[best] = true
		var line: PackedVector2Array = trails.edges[best].pts.duplicate()
		if back:
			line.reverse()
		for p in line:
			while at.distance_to(p) > RUN * 0.5 and out.size() * RUN * 0.5 < LENGTH:
				at = at.move_toward(p, RUN * 0.5)
				out.append(at)
	return out
