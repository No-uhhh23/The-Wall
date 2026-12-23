extends SceneTree
## Nobody stays trapped beyond the Wall: not at the foot of slopes, in dips, nor behind rocks.
## Wanderers roam as rivals do, half of them set down in steep places; companions, monsters
## going home and people walking to a spot have a cliff between them and where they want to be.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/trapped_test.gd -- --no-mobs [--secs=90 --each=24 --seed=5]

const NPC := preload("res://scenes/characters/npc.tscn")
const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const WINDOW := 30          # seconds without getting anywhere: trapped
const STEEP := 0.62         # a normal's y: steeper than anybody can stand on

var gen: BeyondWorldGen
var scene: Node3D
var rng := RandomNumberGenerator.new()
var _bad := 0
var _all := []              # {who, kind, from, goal, was, trail, moved, got}


func _initialize() -> void:
	_run.call_deferred()


func _arg(what: String, or_else: float) -> float:
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--%s=" % what):
			return s.get_slice("=", 1).to_float()
	return or_else


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	rng.seed = int(_arg("seed", 5))
	seed(rng.seed)
	if "--town" in OS.get_cmdline_user_args():
		await _town()
		OS.kill(OS.get_process_id())
		return
	BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
	scene = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	while not scene.ready_to_play:
		await process_frame
	gen = scene.gen
	scene.player.process_mode = Node.PROCESS_MODE_DISABLED
	for n in scene.find_children("*", "RivalSpawner", true, false):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	if "--castles" in OS.get_cmdline_user_args() or "--towns" in OS.get_cmdline_user_args():
		await _set_down_in_places()
	else:
		var each := int(_arg("each", 24))
		for i in each:
			var steep := i % 2 == 1
			var at := _spot(steep)
			var a := _person(at, true)
			var b: NpcBrain = a.get_node("NpcBrain")
			b.area_min = Vector2(at.x - 40, at.z - 40)
			b.area_max = Vector2(at.x + 40, at.z + 40)
			b.shaft_point = at
			b._pick_target()
			_watch(a, "wanderer in a steep place" if steep else "wanderer", at, Vector3.INF)
		for i in each / 2:
			var pair := _across()
			var a := _person(pair[0], false)
			var lead := Node3D.new()
			scene.add_child(lead)
			lead.global_position = pair[1]
			var c := CompanionBrain.new()
			c.leader = lead
			a.add_child(c)
			_watch(a, "companion", pair[0], pair[1])
			pair = _across()
			var m := Mob.create(MobCatalog.MOBS.keys()[(i * 5) % 30], 3)
			if m.flying or float(m.def.get("run", 5.0)) < 2.5:
				m.free()
				m = Mob.create(MobCatalog.MOBS.keys()[0], 3)
			m.ground_height = gen.height_at
			m.position = pair[0] + Vector3(0, 0.5, 0)
			scene.add_child(m)
			m.home = pair[1]
			m.ai_enabled = false
			m._set_state(Mob.State.RETURN)
			_watch(m, "monster going home", pair[0], pair[1])
	var secs := int(_arg("secs", 90))
	var cost := 0
	for s in secs:
		for f in 60:
			var t := Time.get_ticks_usec()
			await physics_frame
			cost += Time.get_ticks_usec() - t
			for w: Dictionary in _all:
				if not is_instance_valid(w.who):
					continue
				var p: Vector3 = w.who.global_position
				if Vector2(p.x - w.was.x, p.z - w.was.z).length() > 1.2:
					w.moved += 1
				w.was = p
				if w.goal != Vector3.INF and Vector2(p.x - w.goal.x, p.z - w.goal.z).length() < 6.0 and absf(p.y - w.goal.y) < (3.0 if w.kind.contains(":") else INF) and w.got < 0:
					w.got = s
		for w: Dictionary in _all:
			if is_instance_valid(w.who):
				w.trail.append(w.who.global_position)
				if w.who is Adventurer and w.who.ways:
					var b: NpcBrain = w.who.get_node_or_null("NpcBrain")
					w.log.append("%d: %s way %d left %s lost %d%s" % [s, w.who.global_position.snapped(Vector3.ONE * 0.1), w.who.ways.state, w.who.ways._points.slice(0, 1), w.who.ways._lost, " wait %.1f to %s" % [b._wait, b._target.round()] if b else ""])
	var kinds := {}
	for w: Dictionary in _all:
		var k: Dictionary = kinds.get_or_add(w.kind, {"n": 0, "bad": 0, "moved": 0, "secs": 0})
		k.n += 1
		k.moved += w.moved
		var trapped := false
		if w.goal == Vector3.INF:
			for i in range(0, w.trail.size() - WINDOW, 5):
				var far := 0.0
				for j in WINDOW:
					far = maxf(far, w.trail[i].distance_to(w.trail[i + j]))
				trapped = trapped or far < 5.0
		else:
			# There, on the way, dead, or settled where it fell: all fine.
			trapped = w.got < 0 and is_instance_valid(w.who) and not (w.who is Mob and (w.who.home != w.goal or w.who.is_dead())) \
				and w.trail[-1].distance_to(w.trail[-20]) < 5.0
			k.secs += maxi(w.got, 0)
		if trapped:
			k.bad += 1
			if "--log" in OS.get_cmdline_user_args():
				print("\n".join(w.log))
			var ways: Variant = w.who.get("ways") if is_instance_valid(w.who) else null
			if ways:
				print("TRAPPED     state %d, lost %d, left %s, on floor %s, floor %s, speed %s, touching %s" % [ways.state, ways._lost, ways._points.slice(0, 3), w.who.is_on_floor(), w.who.get_floor_normal(), w.who.velocity.snapped(Vector3.ONE * 0.1), range(w.who.get_slide_collision_count()).map(func(i: int) -> String: return "%s %s" % [w.who.get_slide_collision(i).get_collider(), w.who.get_slide_collision(i).get_normal().snapped(Vector3.ONE * 0.1)])])
				if w.who is Mob:
					print("TRAPPED     ", w.who.mob_id, " ", w.who.state, " ", w.who.collision_size())
			var e: Vector3 = w.trail[-1] if w.trail.size() > 0 else Vector3.INF
			print("TRAPPED   %s from %s, now at %s (ground %.1f, normal %.2f)%s" % [w.kind, w.from.round(), e.round(), gen.height_at(e.x, e.z), gen.normal_at(e.x, e.z).y, "" if w.goal == Vector3.INF else ", wanted %s, %.0f m short" % [w.goal.round(), e.distance_to(w.goal)]])
	for k: String in kinds:
		var r: Dictionary = kinds[k]
		_bad += r.bad
		print("TRAPPED %s %-28s %d of %d trapped, moved at once %d times%s" % ["ok  " if r.bad == 0 else "FAIL", k, r.bad, r.n, r.moved, "" if r.secs == 0 else ", there in %.0f s on average" % (float(r.secs) / maxi(r.n - r.bad, 1))])
	print("TRAPPED TEST: %s, %.2f ms a tick for everything" % ["PASS" if _bad == 0 else "%d FAILED" % _bad, cost / 1000.0 / (secs * 60)])
	OS.kill(OS.get_process_id())


func _watch(who: Node3D, kind: String, from: Vector3, goal: Vector3) -> void:
	_all.append({"who": who, "kind": kind, "from": from, "goal": goal, "was": from, "trail": [], "moved": 0, "log": [], "got": -1})


func _person(at: Vector3, roams: bool) -> Adventurer:
	var a: Adventurer = (NPC if roams else ADVENTURER).instantiate()
	a.class_id = "life"
	a.sex = "female"
	a.position = at + Vector3(0, 0.6, 0)
	scene.add_child(a)
	var cb := a.get_node_or_null("NpcCombatBrain")
	if cb:
		cb.aggression = 0.0
		cb.notice_range = 0.0
	return a


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, gen.height_at(x, z), z)


## Somewhere dry within 700 m of the first gate or in any region, away from castles and towns.
func _spot(steep: bool) -> Vector3:
	var home: Vector3 = scene.player.global_position
	while true:
		var near := rng.randf() < 0.5
		var x := home.x + rng.randf_range(-400, 400) if near else rng.randf_range(-1500, 1500)
		var z := home.z + rng.randf_range(-400, 400) if near else rng.randf_range(-4600, 1500)
		if not BeyondWorldGen.inside(x, z, 160.0):
			continue
		var p := _ground(x, z)
		var n := gen.normal_at(x, z).y
		if p.y < 1.5 or (n > STEEP if steep else n < 0.85) or _built(p):
			continue
		return p
	return Vector3.ZERO


func _built(p: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 60.0, p + Vector3.DOWN * 5.0)
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(q)
	return hit.is_empty() or absf(hit.position.y - p.y) > 1.0


## Two spots one could stand on, 18 to 40 m apart, with a cliff between them.
func _across() -> Array:
	while true:
		var a := _spot(false)
		var to := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(18.0, 40.0)
		var b := _ground(a.x + to.x, a.z + to.y)
		if b.y < 1.5 or gen.normal_at(b.x, b.z).y < 0.85 or _built(b):
			continue
		for i in 20:
			var p := a.lerp(b, i / 20.0)
			if gen.normal_at(p.x, p.z).y < 0.55:
				return [a, b] if rng.randf() < 0.5 else [b, a]
	return []


const Castles := preload("res://tests/castle_walk_test.gd")

## Inside every castle and town: friends left behind, wanderers, and (castles) monsters away from their post.
func _set_down_in_places() -> void:
	while not scene.north_ready:
		await process_frame
	var spots := {}       # place: floors one gets to on foot
	if "--castles" in OS.get_cmdline_user_args():
		for l: Node3D in scene.landmarks.get_children():
			if l.has_meta("garrison_spots"):
				var some := []
				for i in l.get_meta("garrison_spots").size():
					if not l.get_meta("garrison_high")[i]:
						some.append(l.get_meta("garrison_spots")[i])
				for r: String in Castles.ROUTES:
					if r != "keep's roof":
						for p: Vector3 in Castles.ROUTES[r]:
							some.append(l.global_transform * p)
				spots[l.get_meta("landmark_name")] = some
	else:
		var life: BeyondTownLife = scene.get_node("Towns")      # they only go up when you come near
		life.set_process(false)
		for t: String in BeyondTowns.TOWNS:
			await life.raise(t)
		for t: String in ["candlewake", "stillreed", "nevertide"]:
			var walks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/beyond/towns/town_walks.json"))[t]
			var some := []
			for k: String in walks:
				var w: Array = walks[k]
				for i in range(0, w.size(), 12):
					some.append(BeyondTowns.frame(t) * Vector3(w[i], w[i + 1], w[i + 2]))
			spots[t] = some
	var each := int(_arg("each", 8))
	for place: String in spots:
		for i in each:
			var from: Vector3 = _floor_at(spots[place][rng.randi() % spots[place].size()])
			var to := from
			while to.distance_to(from) < 14.0 or to.distance_to(from) > 45.0:
				to = _floor_at(spots[place][rng.randi() % spots[place].size()])
			match i % 4 if "--castles" in OS.get_cmdline_user_args() else [0, 1, 3, 3][i % 4]:      # no monsters in the towns
				0, 1:
					var a := _person(from - Vector3(0, 0.5, 0), false)
					var lead := Node3D.new()
					scene.add_child(lead)
					lead.global_position = to
					var c := CompanionBrain.new()
					c.leader = lead
					a.add_child(c)
					_watch(a, place + ": companion", from, to)
				2:
					var m := Mob.create(&"revenant", 3)
					m.ground_height = gen.height_at
					m.position = from
					scene.add_child(m)
					m.home = to
					m.ai_enabled = false
					m._set_state(Mob.State.RETURN)
					_watch(m, place + ": monster", from, to)
				3:
					var a := _person(from - Vector3(0, 0.5, 0), true)
					var b: NpcBrain = a.get_node("NpcBrain")
					b.area_min = Vector2(from.x - 40, from.z - 40)
					b.area_max = Vector2(from.x + 40, from.z + 40)
					b.shaft_point = from
					b._pick_target()
					_watch(a, place + ": wanderer", from, Vector3.INF)
	await physics_frame


func _floor_at(p: Vector3) -> Vector3:
	var hit := scene.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 1.2, p + Vector3.DOWN * 4.0))
	return (hit.position if hit else p) + Vector3(0, 0.1, 0)


## In the outpost: thirty people set down off the streets, at the foot of terrace walls, on banks
## and behind houses, each sent to a street. Who isn't on it in time is trapped.
func _town() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in 5:
		await process_frame
	while root.get_node("Loading").get("busy"):
		await process_frame
	for i in 200:
		await process_frame
	scene = current_scene
	var town: TownBuilder = null
	for n: Node in get_nodes_in_group("npcs"):
		if n.has_node("NpcBrain") and n.get_node("NpcBrain").town:
			town = n.get_node("NpcBrain").town
	var space := scene.get_world_3d().direct_space_state
	while _all.size() < 30:
		var x := rng.randf_range(-150, 150)
		var z := rng.randf_range(-165, 20)
		var h := town.ground.height(x, z)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, h + 40, z), Vector3(x, h - 3, z))
		var hit := space.intersect_ray(q)
		if hit.is_empty() or absf(hit.position.y - h) > 0.4 or town.ground.relief(x, z) < (0.7 if _all.size() % 2 == 0 else 0.0):
			continue
		var a := _person(hit.position, true)
		var b: NpcBrain = a.get_node("NpcBrain")
		b.town = town
		b._pick_target()
		_watch(a, "off the street", hit.position, Vector3.INF)
	var secs := int(_arg("secs", 60))
	for s in secs:
		for f in 60:
			await physics_frame
			for w: Dictionary in _all:
				if is_instance_valid(w.who):
					var p: Vector3 = w.who.global_position
					if Vector2(p.x - w.was.x, p.z - w.was.z).length() > 1.2:
						w.moved += 1
					w.was = p
					if w.got < 0 and p.distance_to(w.from) > 15.0:
						w.got = s
	var left := 0
	var moved := 0
	for w: Dictionary in _all:
		moved += w.moved
		if w.got < 0:
			left += 1
			print("TRAPPED   from %s now %s, wanted %s, relief %.1f" % [w.from.round(), w.was.round(), w.who.get_node("NpcBrain")._target.round(), town.ground.relief(w.was.x, w.was.z)])
	print("TRAPPED TOWN: %s, %d of %d still by where they were set down, moved at once %d times" % ["PASS" if left == 0 else "FAIL", left, _all.size(), moved])
