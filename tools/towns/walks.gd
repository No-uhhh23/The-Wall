extends SceneTree
## Walks every town on foot from its gate, as a flood over the real collision:
## says which named places can't be reached, and writes the paths its people
## walk between them to scripts/beyond/towns/town_walks.json.
##   godot --headless --path . --script res://tools/towns/walks.gd [-- candlewake ...]
## Run again after a town's model changed. It also picks where there is something
## to find (town_finds.json, read by TownFinds): by a wall in every house one can
## enter, on the lookout, and in corners away from the ways.

const OUT := "res://scripts/beyond/towns/town_walks.json"
const FINDS := "res://scripts/beyond/towns/town_finds.json"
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
	var finds: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FINDS)) if FileAccess.file_exists(FINDS) else {}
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
		_enter(town)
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
		finds[id] = _finds(town, id, all[id])
		town.free()
		for i in 2:
			await physics_frame
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	f.store_string(JSON.stringify(all))
	f.close()
	f = FileAccess.open(FINDS, FileAccess.WRITE)
	f.store_string(JSON.stringify(finds))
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
	_spread_from(_foot(from + Vector3(0, 0.3, 0)))


## Narrow doors fall between the flood's steps: whoever walks straight through
## one goes on from the other side.
func _enter(town: Node3D) -> void:
	for d: Dictionary in town.plan.doors:
		if town.keep_shut(d.name):
			continue
		var way := -Vector3(sin(deg_to_rad(d.yaw)), 0, cos(deg_to_rad(d.yaw)))
		var p: Vector3 = BeyondTownBody.v(d.p) - way * 1.1
		if _nearest(p) == Vector4i.MAX:
			continue
		for i in 12:
			var f := _foot(p + way * i * 0.2)
			if not f.is_finite() or not _fits(f):
				print("  THE DOOR of ", d.name, " is blocked %.1f m in" % (i * 0.2 - 1.1))
				break
			p.y = f.y
			if i == 11 and not at.has(_key(f)):
				_spread_from(f)


func _spread_from(start: Vector3) -> void:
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


# ------------------------------------------------------------------ something to find

## Places without a door of their own: [name, spot, metres].
const OPEN_ROOMS := {"candlewake": [], "stillreed": [["eel_house", "marl", 4.6]], "nevertide": []}
## Houses where the best thing is a chest; elsewhere it is something small.
const CHESTS := ["home_c", "wakehouse", "home_e", "eel_house", "patience", "compass_rose"]


## [[x, y, z, degrees, "main" / "small" / "hidden", house or "yard" or "lookout"], ...]
func _finds(town: Node3D, id: String, paths: Dictionary) -> Array:
	var keep: Array[Vector3] = []            # where people stand and stories happen
	for s: String in TownSpots.SPOTS[id]:
		var p: Array = TownSpots.SPOTS[id][s]
		keep.append(Vector3(p[0], p[1], p[2]))
	for j: Array in TownWork.places(town.plan):
		keep.append((j[1] as Transform3D).origin)
	var ways: Array[Vector3] = []
	for k: String in paths:
		var a: Array = paths[k]
		for i in range(3, a.size(), 3):
			var from := Vector3(a[i - 3], a[i - 2], a[i - 1])
			var to := Vector3(a[i], a[i + 1], a[i + 2])
			for n in ceili(from.distance_to(to)) + 1:
				ways.append(from.lerp(to, float(n) / ceilf(from.distance_to(to) + 0.01)))
	var out := []
	var rooms := []                          # [name, door or middle, way in or zero, metres]
	for d: Dictionary in town.plan.doors:
		if not town.keep_shut(d.name):
			rooms.append([d.name, BeyondTownBody.v(d.p), -Vector3(sin(deg_to_rad(d.yaw)), 0, cos(deg_to_rad(d.yaw))), 9.0])
	for r: Array in OPEN_ROOMS[id]:
		var p: Array = TownSpots.SPOTS[id][r[1]]
		rooms.append([r[0], Vector3(p[0], p[1], p[2]), Vector3.ZERO, r[2]])
	for r: Array in rooms:
		var fit := []
		for k: Vector4i in at:
			var p: Vector3 = at[k]
			var d: Vector3 = p - r[1]
			if absf(d.y) > 0.6 or Vector2(d.x, d.z).length() > float(r[3]) or (r[2] != Vector3.ZERO and d.dot(r[2]) < 1.3):
				continue
			if not (_seen(r[1] + r[2] * 1.2, p) or _seen(r[1] + r[2] * 2.4, p)) or keep.any(func(q: Vector3) -> bool: return q.distance_to(p) < 1.3):
				continue
			var c := _corner(p)
			var tight_one := c.is_empty()
			if tight_one:                       # a small full room: with less space round it
				c = _corner(p, 0.17, 12)
			if not c.is_empty():
				fit.append([float(c[2]) + minf(d.length(), 6.0) * 0.25 - (9.0 if tight_one else 0.0), c])
		var chest: bool = r[0] in CHESTS
		var got := _spread(fit, 2 if chest else 1 + hash(r[0]) % 2, 2.2)
		if got.is_empty():
			print("  NOTHING FITS in ", r[0], ", floor walked: ", at.values().filter(func(p: Vector3) -> bool: return absf(p.y - r[1].y) < 0.6 and p.distance_to(r[1]) < 7.0 and (p - r[1]).dot(r[2]) > 0.6).size())
		for i in got.size():
			_put(out, got[i], "main" if chest and i == 0 else ("hidden" if i == 1 else "small"), r[0])
	var up := []
	var yard := []
	var top: Array = TownSpots.SPOTS[id].lookout
	for k: Vector4i in at:
		var p: Vector3 = at[k]
		if p.distance_to(Vector3(top[0], top[1], top[2])) < 4.5 and absf(p.y - float(top[1])) < 0.5:
			var c := _corner(p)
			if not c.is_empty():
				up.append([p.distance_to(Vector3(top[0], top[1], top[2])), c])
		elif p.y > -2.4 and p.y < 0.6 and Vector2(p.x, p.z).length() < 44.0 and not rooms.any(func(r: Array) -> bool: return p.distance_to(r[1] + r[2] * 4.0) < float(r[3])) \
				and not keep.any(func(q: Vector3) -> bool: return q.distance_to(p) < 4.0) and not ways.any(func(q: Vector3) -> bool: return q.distance_to(p) < 2.5):
			var c := _corner(p)
			if not c.is_empty():
				yard.append([float(c[2]) + fposmod(sin(p.x * 12.9 + p.z * 78.2) * 43758.5, 1.0), c])
	for c in _spread(up, 1, 1.0):
		_put(out, c, "main", "lookout")
	var got := _spread(yard, 5, 13.0)
	for i in got.size():
		_put(out, got[i], "hidden" if i % 2 == 0 else "small", "yard")
	print("  finds: ", out.map(func(f: Array) -> String: return "%s %s (%.1f, %.1f, %.1f)" % [f[5], f[4], f[0], f[1], f[2]]))
	return out


func _put(out: Array, c: Array, role: String, where: String) -> void:
	var p: Vector3 = c[0]
	out.append([snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01), snappedf(c[1], 0.1), role, where])


func _seen(from: Vector3, to: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from + Vector3(0, 1.5, 0), to + Vector3(0, 1.0, 0), 1)).is_empty()


## A place at the foot of something, its back to it: [where, degrees, how much of a corner], or [].
func _corner(p: Vector3, room := 0.28, most := 10) -> Array:
	var near := INF
	var way := Vector3.ZERO
	var shut := 0
	for i in 12:
		var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 12.0)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.3, 0), p + Vector3(0, 0.3, 0) + d * 1.3, 1))
		if hit.is_empty():
			continue
		shut += 1
		var l := p.distance_to((hit.position as Vector3) - Vector3(0, 0.3, 0))
		if l < near:
			near = l
			way = d
	if shut == 0 or shut > most:
		return []
	var q := p + way * maxf(near - room - 0.14, 0.0)
	var f := _foot(q)
	if not f.is_finite() or absf(f.y - p.y) > 0.12:
		return []
	if not _seen(f - Vector3(0, 1.3, 0), f + Vector3(0, 0.2, 0)):      # nothing hanging or shelved over it
		return []
	for i in 8:                              # room all round it, on the same floor
		var d := Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.25, 0), f + Vector3(0, 0.25, 0) + d * room, 1)).is_empty():
			return []
		var g := _foot(f + d * room)
		if not g.is_finite() or absf(g.y - f.y) > 0.16:
			return []
	return [f, rad_to_deg(atan2(-way.x, -way.z)), minf(shut, 6) * 0.4]


func _spread(list: Array, n: int, apart: float) -> Array:
	list.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var out := []
	for l: Array in list:
		if out.size() < n and out.all(func(c: Array) -> bool: return (c[0] as Vector3).distance_to(l[1][0]) > apart):
			out.append(l[1])
	return out
