extends SceneTree
## Can one get out again? Wherever there is floor to stand on round a place, on it or in it,
## the player must be able to walk, jump and drop away from there. A map of half-metre spots
## finds the ones without a way out, then the player really tries to leave each of them.
##   godot --headless --path . --script res://tests/way_out_test.gd -- --no-mobs --sets=places
## Sets: places, castles, towns, sites, homes, rocks, elders, town (the whole outpost).
## Also: --only=ButteOrPlaceName  --parts=4 --part=0  --at=x,z,radius  --all (also spots one can hardly get into)
## About 10 to 40 seconds a place. "TRAP" is a fault; "tight" got out, but only just.

const Regions := preload("res://scripts/beyond/rim/rim_regions.gd")
const Homes := preload("res://scripts/beyond/rim/rim_homes.gd")
const Elders := preload("res://scripts/beyond/rim/rim_elders.gd")

const STEP := 0.5
const FLOOR := 0.62           # a normal's y: any steeper and the player slides (52 degrees)
const JUMP := 1.3             # metres; the jump itself is 1.54
const LEAP := 0.9             # out of the water
const LAYERS := 7             # floors above each other that are looked at

var scene: Node3D
var you: Adventurer
var space: PhysicsDirectSpaceState3D
var mask := 1
var pill := CapsuleShape3D.new()
var in_town := false

var at := PackedVector3Array()        # where the feet are
var steep := PackedByteArray()
var wet := PackedByteArray()
var top := PackedByteArray()          # nothing above it
var out := PackedByteArray()          # one gets away from here
var been := PackedByteArray()         # one can get here on foot from the open land
var cells := {}                       # Vector2i -> PackedInt32Array
var came := {}                        # first spot of a bunch -> how one gets in there
var mid := Vector3.ZERO
var _fell := false
var traps := 0
var looked := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(what: String, or_else := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % what):
			return a.get_slice("=", 1)
	return or_else


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	pill.radius = 0.37
	pill.height = 1.72
	var sets := _arg("sets", "places").split(",")
	in_town = "town" in sets
	if in_town:
		change_scene_to_file("res://scenes/main.tscn")
		await process_frame
		while current_scene == null or root.get_node("Loading").get("busy"):
			await process_frame
		scene = current_scene
		while not scene.get("is_built") or scene.get("player") == null:
			await process_frame
		for i in 300:
			await physics_frame
		you = scene.player
	else:
		BeyondTravel.pending_spawn = GateLocks.FIRST_GATE
		scene = load("res://scenes/beyond/beyond.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
		while not scene.ready_to_play or not scene.terrain.north_ready:
			await process_frame
		you = scene.player
	space = scene.get_world_3d().direct_space_state
	mask = you.collision_mask & ~TownDoor.LAYER
	WorldTime.frozen = true
	var pc := you.get_node_or_null("PlayerController")
	if pc:
		pc.process_mode = Node.PROCESS_MODE_DISABLED
	var life := you.get_node_or_null("Health")
	if life:
		life.invulnerable = true
	you.process_mode = Node.PROCESS_MODE_DISABLED
	var list := _places(sets)
	var part := int(_arg("part", "0"))
	var parts := int(_arg("parts", "1"))
	for i in list.size():
		if i % parts == part and (_arg("only") == "" or String(list[i][0]).containsn(_arg("only"))):
			await _look(list[i][0], list[i][1], list[i][2])
	print("WAY OUT TEST: %s, %d places looked at" % ["PASS" if traps == 0 else "%d FAILED" % traps, looked])
	OS.kill(OS.get_process_id())


## [name, middle, radius]
func _places(sets: PackedStringArray) -> Array:
	var list := []
	if _arg("at") != "":
		var n := _arg("at").split_floats(",")
		return [["here", Vector2(n[0], n[1]), n[2]]]
	if in_town:
		for x in range(-150, 151, 50):
			for z in range(-170, 71, 50):
				list.append(["town %d,%d" % [x, z], Vector2(x, z), 38.0])
	if "places" in sets:
		for k: StringName in BeyondPlaces.PLACES:
			list.append([String(k), BeyondPlaces.PLACES[k].xz, float(BeyondPlaces.PLACES[k].radius) + 8.0])
	if "castles" in sets:
		for k: String in BeyondWorldGen.CASTLES:
			list.append([k, BeyondWorldGen.CASTLES[k][0], 72.0])
	if "towns" in sets:
		for k: String in BeyondWorldGen.TOWNS:
			list.append([k, BeyondWorldGen.TOWNS[k][0], 85.0])
	if "sites" in sets:
		for n: Node3D in get_nodes_in_group("beyond_landmarks"):
			if not BeyondWorldGen.CASTLES.has(String(n.get_meta("title", n.name))):
				list.append([String(n.name), Vector2(n.global_position.x, n.global_position.z), 42.0])
	if "homes" in sets:
		for h: Array in Homes.AT:
			list.append(["%s %d,%d" % [h[0], h[1], h[2]], Vector2(h[1], h[2]), 16.0])
	if "rocks" in sets:
		for region: String in Regions.STANDS:
			for s: Array in Regions.STANDS[region]:
				var foot: Vector3 = Regions.FOOT[s[0]] * float(s[4])
				list.append(["%s %d,%d" % [s[0], s[1], s[2]], Vector2(s[1], s[2]), minf(maxf(foot.x, foot.y), 60.0) + 8.0])
	if "elders" in sets:
		for e: Array in Elders.ELDERS:
			list.append(["elder %d,%d" % [e[0], e[1]], Vector2(e[0], e[1]), 22.0])
	return list


func _ground(x: float, z: float) -> float:
	return -INF if in_town else scene.gen.height_at(x, z)


func _look(what: String, c: Vector2, r: float) -> void:
	var t0 := Time.get_ticks_msec()
	looked += 1
	var high := 60.0 if in_town else float(_ground(c.x, c.y))
	mid = Vector3(c.x, high, c.y)
	you.global_position = mid + Vector3.UP * 3.0
	you.velocity = Vector3.ZERO
	you.reset_physics_interpolation()
	# Everything within sight is put up as one comes near: wait until nothing is added any more.
	var before := -1
	var calm := 0
	var since := Time.get_ticks_msec()
	while calm < 4 and Time.get_ticks_msec() - since < 90000:
		var t := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t < 600:
			await process_frame
		var now := get_node_count()
		calm = calm + 1 if now == before else 0
		before = now
	if "--pen" in OS.get_cmdline_user_args():
		_pen(mid + Vector3(8, 0, 8))
	await physics_frame
	await physics_frame
	at.clear(); steep.clear(); wet.clear(); top.clear(); out.clear(); been.clear(); cells.clear(); came.clear()
	var n := int(r / STEP)
	for i in range(-n, n + 1):
		for j in range(-n, n + 1):
			if in_town or i * i + j * j <= n * n:
				_column(Vector2i(i, j))
	out = _flood(n, out, false)
	var bunches := _bunches(false)
	if not bunches.is_empty():
		been = _flood(n, been, true)
		bunches = _bunches(true)
	print("%-28s %6d spots, %d s, %d bunches without a way out on the map" % [what, at.size(), (Time.get_ticks_msec() - t0) / 1000, bunches.size()])
	for b: PackedInt32Array in bunches:
		if "--map" in OS.get_cmdline_user_args():
			_map(b)
		await _try(what, b)


## The spots round a bunch as letters: x no way out, . a way out, o the same but higher or lower, blank nothing to stand on.
func _map(b: PackedInt32Array) -> void:
	var from := _cell(b[0])
	var to := from
	for i in b:
		var c := _cell(i)
		from = Vector2i(mini(from.x, c.x), mini(from.y, c.y))
		to = Vector2i(maxi(to.x, c.x), maxi(to.y, c.y))
	for z in range(from.y - 8, to.y + 9):
		var row := ""
		for x in range(from.x - 8, to.x + 9):
			var sign := " "
			for a: int in cells.get(Vector2i(x, z), PackedInt32Array()):
				if out[a] == 0 and absf(at[a].y - at[b[0]].y) < 1.3:
					sign = "x"
				elif sign != "x":
					sign = "." if absf(at[a].y - at[b[0]].y) < 1.3 else ("o" if sign == " " else sign)
			row += sign
		print("    %7.1f |%s|" % [mid.z + z * STEP, row])


## Four walls one cannot jump, to see that this test finds what it looks for.
func _pen(p: Vector3) -> void:
	for i in 4:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(5.0, 8.0, 0.8)
		cs.shape = box
		body.add_child(cs)
		scene.add_child(body)
		var turn := Basis(Vector3.UP, i * PI * 0.5)
		body.global_transform = Transform3D(turn, Vector3(p.x, _ground(p.x, p.z) - 1.8, p.z) + turn * Vector3(0, 0, 2.1))


## Every floor above this spot of the map.
func _column(k: Vector2i) -> void:
	var x := mid.x + k.x * STEP
	var z := mid.z + k.y * STEP
	var y := mid.y + 90.0
	var here := PackedInt32Array()
	var ray := PhysicsRayQueryParameters3D.new()
	ray.collision_mask = mask
	ray.hit_back_faces = false
	ray.exclude = [you.get_rid()]
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = pill
	q.collision_mask = mask
	q.exclude = [you.get_rid()]
	var swim := Adventurer.water_level - Adventurer.SWIM_DEPTH
	for layer in LAYERS:
		ray.from = Vector3(x, y, z)
		ray.to = Vector3(x, mid.y - 90.0, z)
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			break
		var h: Vector3 = hit.position
		var ny: float = hit.normal.y
		y = h.y - 0.3
		if hit.collider is CharacterBody3D or ny < 0.15:
			continue
		if h.y < swim:
			_spot(k, here, Vector3(x, swim, z), false, true, layer == 0)
			break
		var lift := pill.radius * (1.0 / ny - 1.0) + 0.05
		var free := false
		for more: float in [0.0, 0.14, 0.3, 0.48, 0.66]:
			q.transform = Transform3D(Basis(), h + Vector3.UP * (lift + more + pill.height * 0.5))
			if _fits(q):
				lift += more
				free = true
				break
		if not free:
			continue
		var slides := ny < FLOOR
		if slides or lift > 0.25:
			# Held up by an edge, or between two slopes: does anything carry the feet?
			q.transform.origin.y -= 0.17
			slides = true
			var touch := space.collide_shape(q, 8)
			for i in range(0, touch.size(), 2):
				if (touch[i + 1] - touch[i]).normalized().y > FLOOR:
					slides = false
		_spot(k, here, Vector3(x, h.y + lift, z), slides, false, layer == 0)
	if not here.is_empty():
		cells[k] = here


func _spot(_k: Vector2i, here: PackedInt32Array, p: Vector3, slides: bool, water: bool, open: bool) -> void:
	here.append(at.size())
	at.append(p)
	steep.append(1 if slides else 0)
	wet.append(1 if water else 0)
	top.append(1 if open else 0)
	out.append(0)
	been.append(0)


func _cell(i: int) -> Vector2i:
	return Vector2i(roundi((at[i].x - mid.x) / STEP), roundi((at[i].z - mid.z) / STEP))


## 0: no way from a to b, 1: simply walked or dropped, 2: only if there is room to jump or climb out.
func _way(a: int, b: int, near: bool) -> int:
	var up := at[b].y - at[a].y
	if steep[a]:
		return (1 if up > -0.9 else 2) if up < -0.02 and near else 0
	if up > (LEAP if wet[a] else JUMP):
		return 0
	if not near:
		return 2        # over a gap, up onto an edge or down from one
	return 1 if absf(up) < 0.66 else 2


func _clear(a: int, b: int) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at[a] + Vector3.UP * 0.9, at[b] + Vector3.UP * 0.9, mask, [you.get_rid()])
	var hit := space.intersect_ray(ray)
	return hit.is_empty() or hit.collider is CharacterBody3D


## Room for the player; somebody standing there is no wall.
func _fits(q: PhysicsShapeQueryParameters3D) -> bool:
	return space.intersect_shape(q, 4).all(func(h: Dictionary) -> bool: return h.collider is CharacterBody3D)


## Up first and then across, or across and then down.
func _room(a: int, b: int) -> bool:
	var y := maxf(at[a].y, at[b].y) + 0.06
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = pill
	q.collision_mask = mask
	q.exclude = [you.get_rid()]
	var from := Vector3(at[a].x, y, at[a].z)
	var to := Vector3(at[b].x, y, at[b].z)
	for f: float in ([0.0, 1.0] if from.distance_to(to) < 0.8 else [0.0, 0.5, 1.0]):
		q.transform = Transform3D(Basis(), from.lerp(to, f) + Vector3.UP * pill.height * 0.5)
		if not _fits(q):
			return false
	if absf(from.y - at[a].y) + absf(to.y - at[b].y) < 0.8:
		return true
	# No roof in between, where one drops down or climbs up.
	var low := b if at[a].y > at[b].y else a
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at[low].x, y + 0.9, at[low].z), at[low] + Vector3.UP * 0.5, mask, [you.get_rid()])
	return space.intersect_ray(ray).is_empty()


## From the open land inwards. Against the way one walks: whoever stands on a marked spot gets out.
## With it (`onward`): the spots one can get to.
func _flood(n: int, mark: PackedByteArray, onward: bool) -> PackedByteArray:
	var todo := PackedInt32Array()
	var later: Array[Vector2i] = []
	for i in at.size():
		var c := _cell(i)
		var edge := (maxi(absi(c.x), absi(c.y)) >= n - 2) if in_town else c.x * c.x + c.y * c.y >= (n - 3) * (n - 3)
		if edge and top[i] and not steep[i] and (in_town or absf(at[i].y - _ground(at[i].x, at[i].z)) < 1.0 or wet[i]):
			mark[i] = 1
			todo.append(i)
	while not todo.is_empty() or not later.is_empty():
		if todo.is_empty():
			var e: Vector2i = later.pop_back()
			var new := e.y if onward else e.x
			if mark[new] == 0 and _room(e.x, e.y):
				mark[new] = 1
				todo.append(new)
			continue
		var b := todo[-1]
		todo.remove_at(todo.size() - 1)
		var c := _cell(b)
		for dx in range(-2, 3):
			for dz in range(-2, 3):
				if (dx == 0 and dz == 0) or not cells.has(c + Vector2i(dx, dz)):
					continue
				var near := absi(dx) < 2 and absi(dz) < 2
				for a: int in cells[c + Vector2i(dx, dz)]:
					if mark[a]:
						continue
					var from := b if onward else a
					var to := a if onward else b
					match _way(from, to, near):
						1:
							if _clear(from, to):
								mark[a] = 1
								todo.append(a)
						2:
							later.append(Vector2i(from, to))
	return mark


## The spots without a way out, in bunches, those one can get into from the rest.
func _bunches(on_foot: bool) -> Array:
	var seen := {}
	var all := []
	for i in at.size():
		if out[i] or seen.has(i):
			continue
		seen[i] = true
		var b := PackedInt32Array([i])
		var enter := false
		var k := 0
		while k < b.size():
			var c := _cell(b[k])
			for dx in range(-2, 3):
				for dz in range(-2, 3):
					if (dx == 0 and dz == 0) or not cells.has(c + Vector2i(dx, dz)):
						continue
					var near := absi(dx) < 2 and absi(dz) < 2
					for a: int in cells[c + Vector2i(dx, dz)]:
						if out[a] == 0:
							if near and not seen.has(a) and absf(at[a].y - at[b[k]].y) < 1.2:
								seen[a] = true
								b.append(a)
						elif not enter and (been[a] or not on_foot):
							var w := _way(a, b[k], near)
							enter = w > 0 and _clear(a, b[k]) and _room(a, b[k])
							if enter:
								came[b[0]] = "from %s to %s" % [at[a].snapped(Vector3.ONE * 0.1), at[b[k]].snapped(Vector3.ONE * 0.1)]
			k += 1
		if enter or "--all" in OS.get_cmdline_user_args():
			all.append(b)
	all.sort_custom(func(p: PackedInt32Array, q: PackedInt32Array) -> bool: return p.size() > q.size())
	return all.slice(0, 40)


## The player is set down there and tries: at the lowest places of the edge first, then every way round.
func _try(what: String, b: PackedInt32Array) -> void:
	var low := b[0]
	for i in b:
		low = i if at[i].y < at[low].y else low
	var tries := []            # [how high, from, towards]
	for i in b:
		var c := _cell(i)
		for dx in range(-5, 6):
			for dz in range(-5, 6):
				for a: int in cells.get(c + Vector2i(dx, dz), PackedInt32Array()):
					if out[a] and at[a].y - at[i].y < 1.6:
						tries.append([maxf(at[a].y - at[i].y, 0.0) + 0.2 * Vector2(dx, dz).length(), i, at[a]])
		if tries.size() > 4000:
			break
	tries.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var plan := []
	var used := {}
	for t: Array in tries:
		var key := (at[t[1]] * 0.7).round()
		if plan.size() < 8 and not used.has(key):
			used[key] = true
			plan.append([at[t[1]], (t[2] - at[t[1]]) * Vector3(1, 0, 1)])
	for i in 16:
		plan.append([at[low] if i % 2 == 0 else at[b[b.size() / 2]], Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 16.0)])
	var went := -1
	you.process_mode = Node.PROCESS_MODE_INHERIT
	for i in plan.size():
		you.global_position = plan[i][0] + Vector3.UP * 0.05
		you.velocity = Vector3.ZERO
		await _seconds(0.3, Vector3.ZERO, false)
		await _seconds(2.2, (plan[i][1] as Vector3).normalized(), true)
		await _seconds(0.7, (plan[i][1] as Vector3).normalized(), false)
		if _fell or _is_out(b):
			_fell = false
			went = i
			break
	you.velocity = Vector3.ZERO
	you.move_intent = Vector3.ZERO
	you.wants_sprint = false
	you.process_mode = Node.PROCESS_MODE_DISABLED
	var size := AABB(at[b[0]], Vector3.ZERO)
	for i in b:
		size = size.expand(at[i])
	var word := "TRAP " if went < 0 else ("tight" if went > 7 else "fine ")
	if went < 0:
		traps += 1
	if went != 0:
		var g := _ground(at[low].x, at[low].z)
		print("  %s %s: %d spots, lowest %s (%.1f over the land), %.1f x %.1f x %.1f m%s, in %s, by %s" % [word, what, b.size(), at[low].snapped(Vector3.ONE * 0.1),
			at[low].y - g, size.size.x, size.size.y, size.size.z, " in water" if wet[low] else (" on a slope" if steep[low] else ""), came.get(b[0], "nobody knows how"), _round(at[low])])


func _seconds(s: float, way: Vector3, jump: bool) -> void:
	for f in int(s * Engine.physics_ticks_per_second):
		you.move_intent = way
		you.wants_sprint = true
		you.wants_jump = jump and f % 6 == 5
		you.wants_rise = jump
		await physics_frame
		if you.global_position.y < mid.y - 150.0:      # off the edge of the world: that is a way out too
			you.velocity = Vector3.ZERO
			you.global_position = mid + Vector3.UP * 150.0
			_fell = true
			return


## On a spot with a way out, or far off altogether.
func _is_out(b: PackedInt32Array) -> bool:
	var p := you.global_position
	var c := Vector2i(roundi((p.x - mid.x) / STEP), roundi((p.z - mid.z) / STEP))
	var mine := INF
	var free := INF
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for a: int in cells.get(c + Vector2i(dx, dz), PackedInt32Array()):
				var d := at[a].distance_to(p)
				if out[a] and not steep[a]:
					free = minf(free, d)
				else:
					mine = minf(mine, d)
	if free < 0.6 and free < mine:
		return true
	return mine > 4.0 and free > 4.0 and p.distance_to(at[b[0]]) > 12.0


func _round(p: Vector3) -> String:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 1.0
	q.shape = ball
	q.collision_mask = mask
	q.exclude = [you.get_rid()]
	q.transform = Transform3D(Basis(), p + Vector3.UP * 0.6)
	var names := []
	for h: Dictionary in space.intersect_shape(q, 6):
		names.append(String(h.collider.get_path()).right(46) if h.collider else "one of the scattered things")
	return str(names)
