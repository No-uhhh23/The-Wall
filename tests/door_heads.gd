extends SceneTree
## Does the tallest person fit through every doorway without their head going
## through the lintel? Measures the lowest thing that is drawn over the middle of
## each door (town houses, their back and inner doors, Lily's house, the three
## towns) against the tallest man's crown. Tall people bend for the low ones
## (DoorKeeper): down to about 1.85 m is fine.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/door_heads.gd [-- --all]

const HALF := 0.17        # half a head and its hair, to either side
const DEEP := 1.3         # how far before and behind the door to look
const OVER := 0.03        # room there must be over the crown
const TOWNS := ["candlewake", "stillreed", "nevertide"]

var rows := []
var _faces := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var crown := await _crown()
	print("the tallest man's crown: %.2f m" % crown)
	var world := Node3D.new()
	root.add_child(world)
	var town: Node = load("res://scripts/outpost/town/town_builder.gd").new()
	town._define_roads()
	town._rng.seed = town.town_seed
	var building: GDScript = load("res://scripts/outpost/town/town_building.gd")
	var n := 0
	for s: Dictionary in town._building_specs():
		var q := s.duplicate()
		q.pos = Vector3(60.0 * (n % 8), 0, 60.0 * (n / 8))
		q.yaw = 0.0
		n += 1
		var b: Dictionary = await building.build(world, q)
		if s.has("rooms"):      # Lily's: the doorways without their leaves
			for z: float in [4.0, -4.0]:
				_measure(b.node, Transform3D(Basis(), Vector3(0, 0.06, z)), "%s %s" % [s.name, "front" if z > 0.0 else "back"])
		for d: TownDoor in b.node.find_children("*", "TownDoor", true, false):
			_measure(b.node, d.transform, "%s %s" % [s.name, d.name])
		b.node.queue_free()
		_faces.clear()
		await process_frame
	for t: String in TOWNS:
		var body: Node3D = load("res://models/towns/%s.scn" % t).instantiate()
		world.add_child(body)
		for d: Dictionary in body.get_meta("plan").doors:
			_measure(body, Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)), Vector3(d.p[0], d.p[1], d.p[2])), "%s %s" % [t, d.name])
		body.queue_free()
		_faces.clear()
		await process_frame
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var bad := 0
	for r: Array in rows:
		var low: bool = r[0] < crown + OVER
		bad += int(low)
		if low or "--all" in OS.get_cmdline_user_args():
			print("%s %.2f m  %s  (%s)" % ["LOW " if low else "ok  ", r[0], r[1], r[2]])
	print("door_heads: %d doorways, %d too low" % [rows.size(), bad])
	OS.kill(OS.get_process_id())


func _crown() -> float:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.class_id = "metal"
	a.sex = "male"
	a.set_meta("features", {"height": 1.05, "hair_style": 0})
	root.add_child(a)
	for i in 10:
		await process_frame
	var y := a.look.get_slot("head").global_position.y - a.look.global_position.y      # nothing holds them up here
	# the head joint sits at the neck: chin to crown is head_tall
	var top := y + float(a.look._d.head_tall) * a.look.tall
	a.queue_free()
	return top + 0.04      # and some hair


## Lowest thing drawn over the threshold, above the hips.
func _measure(top: Node3D, at: Transform3D, what: String) -> void:
	var inv := (top.global_transform * at).affine_inverse()
	var low := INF
	var by := ""
	for mi: MeshInstance3D in top.find_children("*", "MeshInstance3D", true, false):
		if not mi.is_visible_in_tree() or mi.mesh == null or mi.has_meta("shade") or String(mi.name).ends_with("_far") or _is_leaf(mi):
			continue
		var t := inv * mi.global_transform
		var box := t * mi.mesh.get_aabb()
		if not box.intersects(AABB(Vector3(-HALF, 1.4, -DEEP), Vector3(HALF * 2.0, 2.0, DEEP * 2.0))):
			continue
		if not _faces.has(mi.mesh):
			_faces[mi.mesh] = mi.mesh.get_faces()
		var f: PackedVector3Array = _faces[mi.mesh]
		var middle := t.affine_inverse() * Vector3(0, 2, 0)
		for i in range(0, f.size(), 3):
			if f[i].distance_squared_to(middle) > 25.0:
				continue
			var y := _lowest(t * f[i], t * f[i + 1], t * f[i + 2])
			if y < low:
				low = y
				by = String(mi.name)
	rows.append([low, what, by])


func _is_leaf(n: Node) -> bool:
	while n:
		if String(n.name).begins_with("Hinge") or String(n.name).begins_with("Door_") or (String(n.name).begins_with("Door") and not n is TownDoor):
			return true
		n = n.get_parent()
	return false


## Lowest point over 1.4 m of the part of a triangle inside the way through.
func _lowest(a: Vector3, b: Vector3, c: Vector3) -> float:
	if maxf(a.y, maxf(b.y, c.y)) < 1.4 or minf(a.x, minf(b.x, c.x)) > HALF or maxf(a.x, maxf(b.x, c.x)) < -HALF:
		return INF
	var poly := PackedVector3Array([a, b, c])
	for p: Plane in [Plane(Vector3.RIGHT, HALF), Plane(Vector3.LEFT, HALF), Plane(Vector3.BACK, DEEP), Plane(Vector3.FORWARD, DEEP), Plane(Vector3.DOWN, -1.4)]:
		poly = Geometry3D.clip_polygon(poly, p)
		if poly.is_empty():
			return INF
	var y := INF
	for v in poly:
		y = minf(y, v.y)
	return y
