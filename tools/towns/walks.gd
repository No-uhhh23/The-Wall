extends SceneTree
## Walks every town on foot from its gate, as a flood over the real collision:
## says which named places can't be reached, and writes the paths its people
## walk between them to scripts/beyond/towns/town_walks.json.
##   godot --headless --path . --script res://tools/towns/walks.gd [-- candlewake ...]
## Run again after a town's model changed.

const OUT := "res://scripts/beyond/towns/town_walks.json"
const CELL := 0.5
const STEP := 0.55              # how high a foot can lift
const DROP := 0.7
const REACH := 64.0
## Where people stop by, besides every house door.
const STOPS := {
	"candlewake": ["gate", "inn", "hall", "shrine", "long_candle"],
	"stillreed": ["gate", "inn", "bell_pool", "belfry", "ferry", "shrine"],
	"nevertide": ["gate", "inn", "sand_ring", "lighthouse", "shrine"],
}

var space: PhysicsDirectSpaceState3D
var body := CapsuleShape3D.new()
var at := {}                    # cell -> Vector3 (feet)
var tight := {}
var wet := -INF


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	body.radius = 0.38            # an Adventurer's own size, lifted over a step
	body.height = 1.4
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT)) if FileAccess.file_exists(OUT) else {}
	var bad := 0
	var ids: Array = Array(OS.get_cmdline_user_args()).filter(func(a: String) -> bool: return BeyondTowns.TOWNS.has(a))
	for id: String in ids if not ids.is_empty() else BeyondTowns.TOWNS.keys():
		var town := BeyondTowns.make(id)
		root.add_child(town)
		await town.build()
		_floor(town, id)
		for i in 3:
			await physics_frame
		space = root.world_3d.direct_space_state
		_flood(BeyondTowns.frame(id).affine_inverse() * BeyondTowns.spot(id, "gate").origin)
		print(id, ": ", at.size(), " steps of floor")
		var places := {}
		for s: String in TownSpots.SPOTS[id]:
			var p: Array = TownSpots.SPOTS[id][s]
			var here := _nearest(Vector3(p[0], p[1], p[2]))
			if here == Vector4i.MAX:
				print("  NO WAY to ", s, " ", p)
				bad += 1
			elif s in STOPS[id]:
				places[s] = here
		for s: String in town.plan.spots:
			if s.begins_with("door_") and not town.keep_shut(s.trim_prefix("door_")):
				var here := _nearest(BeyondTownBody.v(town.plan.spots[s][0]))
				if here == Vector4i.MAX:
					print("  NO WAY to ", s)
					bad += 1
				else:
					places[s] = here
		all[id] = _paths(places)
		town.free()
		for i in 2:
			await physics_frame
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f.close()
	print("walks: ", "all reached" if bad == 0 else "%d places out of reach" % bad)
	OS.kill(OS.get_process_id())


## The land as BeyondTownGround levels it, near enough: flat, and Stillreed's bank and mere.
func _floor(town: Node3D, id: String) -> void:
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var hm := HeightMapShape3D.new()
	hm.map_width = 141
	hm.map_depth = 141
	var d := PackedFloat32Array()
	var h := BeyondTowns.frame(id).origin.y
	for z in 141:
		for x in 141:
			d.append(BeyondTownGround.level(id, Vector2(x - 70, z - 70), h - BeyondTownGround.SINK, h - BeyondTownGround.SINK) - h)
	hm.map_data = d
	wet = -h - 0.5 if id == "stillreed" else -INF      # nobody walks under water
	cs.shape = hm
	sb.add_child(cs)
	town.add_child(sb)


func _foot(p: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, STEP + 0.3, 0), p - Vector3(0, DROP, 0), 1)
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.55 or hit.position.y > p.y + STEP or hit.position.y < wet:
		return Vector3.INF
	return hit.position


func _fits(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = body
	q.collision_mask = 1
	q.transform.origin = p + Vector3(0, 0.42 + 0.7, 0)
	return space.intersect_shape(q, 1).is_empty()


func _key(p: Vector3) -> Vector4i:
	return Vector4i(roundi(p.x / CELL), roundi(p.z / CELL), roundi(p.y / 1.2), 0)


func _flood(from: Vector3) -> void:
	at.clear()
	tight.clear()
	var start := _foot(from + Vector3(0, 0.3, 0))
	var list: Array[Vector4i] = [_key(start)]
	at[list[0]] = start
	var i := 0
	while i < list.size():
		var k := list[i]
		var p: Vector3 = at[k]
		i += 1
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
			var to := Vector3((k.x + o.x) * CELL, p.y, (k.y + o.y) * CELL)
			if Vector2(to.x, to.z).length() > REACH:
				continue
			var f := _foot(to)
			if not f.is_finite():
				tight[k] = true
				continue
			var n := _key(f)
			if at.has(n):
				continue
			if not _fits(f):
				tight[k] = true
				continue
			at[n] = f
			list.append(n)


func _nearest(p: Vector3) -> Vector4i:
	var best := Vector4i.MAX
	var bd := 1.1
	for x in range(-2, 3):
		for z in range(-2, 3):
			for y in [-1, 0, 1]:
				var k := _key(p) + Vector4i(x, z, y, 0)
				if at.has(k) and (at[k] as Vector3).distance_to(p) < bd:
					bd = (at[k] as Vector3).distance_to(p)
					best = k
	return best


func _paths(places: Dictionary) -> Dictionary:
	var a := AStar3D.new()
	var num := {}
	var keys := at.keys()
	for i in keys.size():
		num[keys[i]] = i
		a.add_point(i, at[keys[i]], 3.0 if tight.has(keys[i]) else 1.0)
	for i in keys.size():
		var k: Vector4i = keys[i]
		for o: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
			for y in [-1, 0, 1]:
				var n := k + Vector4i(o.x, o.y, y, 0)
				if num.has(n) and absf((at[n] as Vector3).y - (at[k] as Vector3).y) < STEP:
					a.connect_points(i, num[n])
	var out := {}
	var names := places.keys()
	for i in names.size():
		for j in range(i + 1, names.size()):
			var pts := a.get_point_path(num[places[names[i]]], num[places[names[j]]])
			var flat := []
			for p in _pull(pts):
				flat.append_array([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)])
			out[names[i] + ">" + names[j]] = flat
	return out


## Corners only.
func _pull(pts: PackedVector3Array) -> PackedVector3Array:
	var out := PackedVector3Array([pts[0]])
	var i := 0
	while i < pts.size() - 1:
		var j := mini(i + 24, pts.size() - 1)
		while j > i + 1 and not _clear(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


func _clear(a: Vector3, b: Vector3) -> bool:
	var n := ceili(a.distance_to(b) / 0.3)
	for i in range(1, n):
		var k := _key(a.lerp(b, float(i) / n))
		var ok := false
		for y in [-1, 0, 1]:
			var q := k + Vector4i(0, 0, y, 0)
			ok = ok or (at.has(q) and not tight.has(q))
		if not ok:
			return false
	return true
