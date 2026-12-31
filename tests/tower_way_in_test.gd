extends SceneTree
## Puts up every ruined watchtower, fort and stilt hut of the land beyond on real ground (headless, about a
## minute) and checks that one can walk in from outside, stand inside and get to what lies there,
## and that no stone of it is pulled out of shape.
##   godot --headless --path . --script res://tests/tower_way_in_test.gd [-- --verbose]

const STEP := 0.25
const REACH := {"stilt_hut": 19.0}      # (the walk ashore), others 14
const TALL := 1.85           # the biggest body
const WIDE := 0.36
const KERB := 0.55           # Adventurer.KERB, stepped up without stopping
const SmallPlaces := preload("res://scripts/beyond/small_places.gd")

var reach := 14.0
var fails := 0
var checks := 0
var scene := Node3D.new()
var verbose := "--verbose" in OS.get_cmdline_user_args()


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.add_child(scene)
	current_scene = scene
	var gen := BeyondWorldGen.new()
	gen.generate()
	var all := BeyondStructures.new()
	scene.add_child(all)
	all.gen = gen
	all.rng.seed = BeyondWorldGen.SEED + 900
	var n := 0
	for north: bool in [false, true]:
		for s: Vector2 in all._choose_spots([], north):
			var b := gen.biome_at(s.x, s.y)
			for kind: String in ["watchtower", "fort_ruin", "stilt_hut"]:
				if not kind in BeyondStructures.KINDS[b]:
					continue
				n += 1
				var at := all._mark_out(s, kind)
				await _one(gen, at, b, kind, 5000 + n * 37)
	print("tower way in: %d places, %d checks, %d failed" % [n, checks, fails])
	OS.kill(OS.get_process_id()) if fails == 0 else quit(1)


func _one(gen: BeyondWorldGen, at: Node3D, b: int, kind: String, seed_value: int) -> void:
	var place: RefCounted = SmallPlaces.plan(gen, at.transform, b, BeyondStructures.LOOK[b], seed_value)
	place.shape(kind)
	var name := "%s %s at %s, seed %d" % ["round" if place.get("round_one") else "square" if kind == "watchtower" else "old", kind, at.position.round(), seed_value]
	var torn := _torn(place.tm)
	ok(torn == 0, "%s: %d stones pulled out of shape" % [name, torn])
	await place.finish(at)
	reach = REACH.get(kind, 14.0)
	var mid := at.position      # walked round here; a fort's chest lies in its corner tower, off to one side
	for f: Array in place.finds:
		if kind == "fort_ruin" and f[2] == "main":
			mid = at.to_global(f[0])
	var land := _land(gen, mid)
	await physics_frame
	await physics_frame
	var ground := _walk(mid, gen)
	var inside := 0
	if kind == "watchtower":
		for g in ground:
			var q := at.to_local(g)
			if Vector2(q.x, q.z).length() < 1.6:
				inside += 1
		ok(inside >= 40, "%s: only %d places to stand inside" % [name, inside])
	for f: Array in place.finds:
		if f[2] == "main":
			var d := _near(ground, at.to_global(f[0]))
			ok(d < 1.6, "%s: its chest is %.1f m from where one can walk" % [name, d])
	if verbose:
		print("  %s: %d steps, %d inside" % [name, ground.size(), inside])
	at.free()
	land.free()


## Triangles longer than any stone laid here.
func _torn(tm: TownMesh) -> int:
	var out := 0
	for key: String in tm._surfaces:
		if not key.ends_with("_cut"):
			continue
		var v: PackedVector3Array = tm._surfaces[key].v
		for i in range(0, v.size() - 2, 3):
			if maxf(v[i].distance_to(v[i + 1]), v[i].distance_to(v[i + 2])) > 3.2:
				out += 1
	return out


func _land(gen: BeyondWorldGen, c: Vector3) -> StaticBody3D:
	var faces := PackedVector3Array()
	var n := int(reach) + 4
	for i in range(-n, n):
		for j in range(-n, n):
			var q := []
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
				var x := c.x + i + o.x
				var z := c.z + j + o.y
				q.append(Vector3(x, gen.height_at(x, z), z))
			faces.append_array([q[0], q[1], q[2], q[1], q[3], q[2]])
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	scene.add_child(body)
	return body


## Every spot one can get to on foot from outside.
func _walk(mid: Vector3, gen: BeyondWorldGen) -> Array[Vector3]:
	var space := scene.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = WIDE
	cap.height = TALL - KERB
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cap
	var ray := PhysicsRayQueryParameters3D.new()
	var out: Array[Vector3] = []
	var seen := {}
	var todo: Array[Vector3] = []
	for a in 8:
		var p := mid + Vector3(cos(a * TAU / 8.0), 0, sin(a * TAU / 8.0)) * (reach - 1.0)
		todo.append(Vector3(p.x, gen.height_at(p.x, p.z), p.z))
	while not todo.is_empty():
		var a: Vector3 = todo.pop_back()
		for d: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			var to := a + Vector3(d.x, 0, d.y) * STEP
			if Vector2(to.x - mid.x, to.z - mid.z).length() > reach:
				continue
			var key := Vector3i(roundi((to.x - mid.x) / STEP), roundi(a.y), roundi((to.z - mid.z) / STEP))
			if seen.has(key):
				continue
			ray.from = to + Vector3.UP * 0.75
			ray.to = to + Vector3.DOWN * 1.2
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or (hit.position as Vector3).y - a.y > KERB:
				continue
			q.transform = Transform3D(Basis(), (hit.position as Vector3) + Vector3.UP * (KERB + cap.height * 0.5))
			if not space.intersect_shape(q, 1).is_empty():
				continue
			seen[key] = true
			out.append(hit.position)
			todo.append(hit.position)
	return out


func _near(ground: Array[Vector3], p: Vector3) -> float:
	var best := INF
	for g in ground:
		best = minf(best, g.distance_to(p))
	return best
