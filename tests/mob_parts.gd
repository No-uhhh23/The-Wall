extends SceneTree
## Can every part of every monster be shot? Headless, about a minute:
##   godot --headless --path . --fixed-fps 60 --script res://tests/mob_parts.gd [-- --only=veilneck,bat]
## Aims at spots all over the real skin, standing, walking and striking, and counts how many a shot
## meets with the trunk's capsule alone ("trunk") and with MobParts ("now"). "air": how much of what is hit
## beside the trunk meets no skin at all, nor comes within 0.3 m of it.
##
## --bake    measures the boxes from the meshes first and writes models/mobs/hit_parts.res. Run it after a
##           body is new or changed.

const LEAST := 0.95       # of the skin must be hittable
const MOST_AIR := 0.12
const HOLES := {&"bog_mother": 0.25}      # the stone frame on her back: a shot through it counts

var world: Node3D
var opt := {}
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	await process_frame
	rng.seed = 7
	for a in OS.get_cmdline_user_args():
		opt[a.get_slice("=", 0).trim_prefix("--")] = a.get_slice("=", 1)
	if opt.has("bake"):
		_bake()
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var only := str(opt.get("only", "")).split(",", false)
	var bad := 0
	var seen := 0
	print("%-24s %6s %6s %6s" % ["monster", "trunk", "now", "air"])
	for id: StringName in MobCatalog.ids():
		if not only.is_empty() and not Array(only).any(func(o: String) -> bool: return String(id).contains(o)):
			continue
		if MobCatalog.MOBS[id].has("own_mob"):       # moves and is hit by parts of its own: leafmother_test, moonfall_test
			continue
		var r := await _look(id)
		seen += 1
		var wrong: bool = r.y < LEAST or r.z > HOLES.get(id, MOST_AIR)
		bad += int(wrong)
		print("%-24s %5.0f%% %5.0f%% %5.1f%%%s" % [id, r.x * 100.0, r.y * 100.0, r.z * 100.0, "  <- FAIL" if wrong else ""])
	print("%d monsters, %d failed" % [seen, bad])
	await process_frame
	OS.kill(OS.get_process_id()) if bad == 0 else quit(1)


func _look(id: StringName) -> Vector3:
	var m := Mob.create(id, 1)
	m.ai_enabled = false
	m.ground_height = func(_x: float, _z: float) -> float: return 0.0
	world.add_child(m)
	var old := 0
	var now := 0
	var all := 0
	var air := 0
	var extra := 0
	var blows: Array = m.def.get("attacks", [])
	for pose in 3:
		if pose == 2 and not blows.is_empty():
			var a: Dictionary = blows[0]
			m.rig.play(StringName(a.get("anim", "bite")), 0.2, 0.2, 1.0, 0.3, a)
		for i in 26:
			m.rig.move_speed = 3.0 if pose == 1 else 0.0
			m.rig._process(1.0 / 60.0)
		var skin := _skin(m)
		if skin.is_empty():
			continue
		var whole := PackedVector3Array()
		var cs := m.collision_size()
		var span := Combat.hit_span_of(m)
		for i in 90:
			var spot := skin[rng.randi() % skin.size()]
			var way := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized()
			var a := spot - way * 20.0
			var b := spot + way * 20.0
			all += 1
			var trunk := _trunk(m, a, b, span, cs.x)
			old += int(trunk)
			now += int(trunk or not m.part_hit(a, b, 0.0).is_empty())
			# and a little beside it: does it hit nothing but air?
			var off := way.cross(Vector3.UP).normalized() * rng.randf_range(-1.2, 1.2) * m.rig.size + Vector3.UP * rng.randf_range(-0.8, 0.8) * m.rig.size
			if _trunk(m, a + off, b + off, span, cs.x):
				continue
			var hit := m.part_hit(a + off, b + off, 0.0)
			if hit.is_empty():
				continue
			extra += 1
			var near := INF
			for p in skin:
				near = minf(near, Geometry3D.get_closest_point_to_segment(p, a + off, b + off).distance_squared_to(p))
			if near > 0.09 * maxf(m.rig.size, 1.0):      # between two spots, or really in the air?
				if whole.is_empty():
					whole = _skin(m, true)
				air += int(not _meets(whole, a + off, b + off))
	m.free()
	return Vector3(float(old) / maxi(all, 1), float(now) / maxi(all, 1), float(air) / maxi(extra, 1))


func _trunk(m: Mob, a: Vector3, b: Vector3, span: Vector2, r: float) -> bool:
	var at := m.global_position
	var s := Geometry3D.get_closest_points_between_segments(a, b, at + Vector3(0, minf(span.x + r, 0.0 if m.flying else INF), 0), at + Vector3(0, maxf(span.y - r, span.x + r), 0))
	return s[0].distance_to(s[1]) <= r


func _meets(tris: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
	for i in range(0, tris.size(), 3):
		if Geometry3D.segment_intersects_triangle(a, b, tris[i], tris[i + 1], tris[i + 2]) != null:
			return true
	return false


## Spots on the skin as it is bent now (hair left out); `whole`: every triangle of it.
func _skin(m: Mob, whole := false) -> PackedVector3Array:
	var out := PackedVector3Array()
	var body := m.rig.sculpt
	if body:
		body.follow(true)
	for mi: MeshInstance3D in m.rig.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or mi.name == "Shade" or not mi.is_visible_in_tree() or (body == null and mi.skin):
			continue
		if body and mi.get_parent() != body:
			continue
		for s in mi.mesh.get_surface_count():
			if body and (mi.mesh as ArrayMesh).surface_get_name(s) == "hair":
				continue
			var arr := mi.mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var picks: Array = range(0, v.size(), maxi(v.size() / 500, 1))
			if whole:
				picks = Array(arr[Mesh.ARRAY_INDEX]) if arr[Mesh.ARRAY_INDEX] != null else range(v.size())
			for i: int in picks:
				if body == null:
					out.append(mi.global_transform * v[i])
					continue
				var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
				var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
				var per := bi.size() / v.size()
				var q := Vector3.ZERO
				for k in per:
					var w := bw[i * per + k]
					if w > 0.0:
						var b := bi[i * per + k]
						q += (body.global_transform * body.get_bone_global_pose(mi.skin.get_bind_bone(b)) * mi.skin.get_bind_pose(b) * v[i]) * w
				out.append(q)
	return out


# --- measuring -----------------------------------------------------------------------------------------

func _bake() -> void:
	var parts := {}
	var count := 0
	for id: StringName in MobCatalog.ids():
		var m := Mob.create(id, 1)
		while m._built < 4:
			m.build_next()
		var model := MobBody.path_of(m.rig.def).get_file().get_basename()
		if m.rig.sculpt and not parts.has(model):
			parts[model] = _measure(m.rig.sculpt)
			for k: String in parts[model]:
				count += parts[model][k].size()
		m.free()
	var r := Resource.new()
	r.set_meta("parts", parts)
	print("baked %d bodies, %d boxes, error %d" % [parts.size(), count, ResourceSaver.save(r, MobParts.FILE, ResourceSaver.FLAG_COMPRESS)])
	MobParts._baked = parts


func _measure(body: MobBody) -> Dictionary:
	var mi := body.get_node("Mesh") as MeshInstance3D
	var mesh := mi.mesh as ArrayMesh
	var of := {}            # bone -> points in its own space
	for s in mesh.get_surface_count():
		if mesh.surface_get_name(s) == "hair":
			continue
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bi: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var bw: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := bi.size() / v.size()
		for i in v.size():
			# a spot between two joints belongs to both, so that nothing opens when they bend
			for k in per:
				if bw[i * per + k] >= 0.35:
					var b := bi[i * per + k]
					if not of.has(b):
						of[b] = PackedVector3Array()
					of[b].append(mi.skin.get_bind_pose(b) * v[i])
	var out := {}
	for b: int in of:
		if of[b].size() < 6:
			continue
		var boxes: Array = []
		_split(of[b], 5, boxes)
		out[body.get_bone_name(mi.skin.get_bind_bone(b))] = boxes
	return out


## One box round them, or two where that leaves out much air.
func _split(pts: PackedVector3Array, deep: int, out: Array) -> void:
	var box := _box(pts)
	if deep > 0 and pts.size() >= 24:
		var t: Transform3D = (box[0] as Transform3D).affine_inverse()
		var long := (box[1] as Vector3).max_axis_index()
		var a := PackedVector3Array()
		var b := PackedVector3Array()
		var slack := (box[1] as Vector3)[long] * 0.08
		for p in pts:
			var x := (t * p)[long]
			if x <= slack:
				a.append(p)
			if x >= -slack:
				b.append(p)
		if a.size() >= 8 and b.size() >= 8 and _room(_box(a)) + _room(_box(b)) < _room(box) * 0.9:
			_split(a, deep - 1, out)
			_split(b, deep - 1, out)
			return
	var inv: Transform3D = (box[0] as Transform3D).affine_inverse()
	var cut := PackedFloat32Array()
	for way in MobParts.CUTS:
		var lo := INF
		var hi := -INF
		for p in pts:
			var x := (inv * p).dot(way)
			lo = minf(lo, x)
			hi = maxf(hi, x)
		cut.append_array([lo - 0.012, hi + 0.012])
	box.append(cut)
	out.append(box)


func _room(box: Array) -> float:
	var h: Vector3 = (box[1] as Vector3) + Vector3.ONE * 0.03
	return h.x * h.y * h.z


## The smallest box found by turning it in turn about each axis.
func _box(pts: PackedVector3Array) -> Array:
	var some := PackedVector3Array()
	for i in range(0, pts.size(), maxi(pts.size() / 60, 1)):
		some.append(pts[i])
	var turn := Basis()
	var least := _span(some, turn)
	for step: float in [0.5, 0.25, 0.12, 0.06]:
		for again in 3:
			for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
				for way: float in [-step, step]:
					var t := turn * Basis(axis, way)
					var r := _span(some, t)
					if _room([null, r.size * 0.5]) < _room([null, least.size * 0.5]):
						least = r
						turn = t
	turn = turn.orthonormalized()
	var full := _span(pts, turn)
	return [Transform3D(turn, turn * full.get_center()), full.size * 0.5 + Vector3.ONE * 0.012]


func _span(pts: PackedVector3Array, turn: Basis) -> AABB:
	var inv := turn.transposed()
	var b := AABB(inv * pts[0], Vector3.ZERO)
	for p in pts:
		b = b.expand(inv * p)
	return b
