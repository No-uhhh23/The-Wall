extends SceneTree
## Nothing in town stands through anything else: lamp posts (and their lanterns), the strings over
## the street and their poles, the corner posts of stalls, and tree trunks, each against every mesh of the town. (headless, about a minute)
##   godot --headless --path . --script res://tests/posts_clear_test.gd

const SKIP := ["Ground", "Cobbles", "Grass", "Anim", "Lamps", "PlantList", "Markers", "SkyLanterns", "Stream", "Meadow", "Flowers", "Litter"]
const LOW := 0.55       # the foot may touch a step, a stone or a bush

var bars: Array = []    # [name, from, to, radius, box, {mesh: [hits, where]}]


func _initialize() -> void:
	_run.call_deferred()


func _bar(what: String, a: Vector3, b: Vector3, r: float) -> void:
	bars.append([what, a, b, r, AABB(a, Vector3.ZERO).expand(b).grow(r), {}])


func _run() -> void:
	var town := TownBuilder.new()
	town.name = "Town"
	town.use_cache = false
	root.add_child(town)
	await town.build([OutpostBuilder.FISSURE_X])
	for p: Array in town.posts:
		var foot: Vector3 = p[1]
		var where := "%s %.1f,%.1f" % [p[0], foot.x, foot.z]
		_bar(where, foot + Vector3(0, LOW, 0), foot + Vector3(0, p[2], 0), 0.13 if p[0] == "lamp" else 0.09)
		if p[0] == "lamp":
			_bar(where + " lantern", p[3] - Vector3(0, 0.2, 0), p[3] + Vector3(0, 0.2, 0), 0.2)
		else:
			var last := Vector3.INF
			for k in 13:
				var t := lerpf(0.02, 0.98, k / 12.0)
				var q := (foot + Vector3(0, p[2], 0)).lerp(p[3], t) - Vector3(0, 0.6 * 4.0 * t * (1.0 - t), 0)
				if k > 0:
					_bar(where + " line", last, q, 0.03)
				last = q
	for t: Array in town._plants:
		if t[0] is String and t[0] in ["oak", "autumn", "blossom", "poplar", "gold", "pine", "birch", "willow"]:
			var at: Vector3 = (t[1] as Transform3D).origin
			_bar("%s %.1f,%.1f" % [t[0], at.x, at.z], at + Vector3(0, LOW, 0), at + Vector3(0, 2.4, 0), 0.12)
	for st: Dictionary in town._stalls:
		var w: float = TownProps.MarketStall.PLANS[st.wares].w * 0.5 + 0.13
		for c: Vector2 in [Vector2(-w, 1.0), Vector2(w, 1.0), Vector2(-w, -1.1), Vector2(w, -1.1)]:
			var q: Vector2 = st.at + c.rotated(-deg_to_rad(st.yaw))
			_bar("post of the stall %s" % st.title, Vector3(q.x, st.level + LOW, q.y), Vector3(q.x, st.level + 2.4, q.y), 0.08)
	print("%d bars, built in %d ms" % [bars.size(), Time.get_ticks_msec()])
	for m: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
		var path := String(town.get_path_to(m))
		if m.mesh == null or SKIP.any(func(s: String) -> bool: return path.begins_with(s)):
			continue
		var x := m.global_transform
		var box := x * m.mesh.get_aabb()
		var near := bars.filter(func(b: Array) -> bool: return box.intersects(b[4]))
		if path.begins_with("Market") or path.begins_with("Stall"):      # (stalls and strings are drawn in there)
			near = near.filter(func(b: Array) -> bool: return not (String(b[0]).begins_with("string") or String(b[0]).begins_with("post of")))
		if near.is_empty():
			continue
		for i in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = x * (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var idx = arr[Mesh.ARRAY_INDEX]
			for b: Array in near:
				_try(b, v, idx, path + " " + _mat(m, i))
	var bad := 0
	for b: Array in bars:
		if b[5].is_empty():
			continue
		bad += 1
		print("THROUGH  ", b[0])
		for k: String in b[5]:
			print("      %s  x%d at %.2f above its foot" % [k, b[5][k][0], b[5][k][1]])
	print("PASS" if bad == 0 else "FAIL %d of %d" % [bad, bars.size()])
	OS.kill(OS.get_process_id())


func _mat(m: MeshInstance3D, i: int) -> String:
	var mat := m.get_active_material(i)
	return "" if mat == null else (mat.resource_name if mat.resource_name != "" else mat.resource_path.get_file())


func _try(b: Array, v: PackedVector3Array, idx, key: String) -> void:
	var lo: Vector3 = (b[4] as AABB).position
	var hi: Vector3 = (b[4] as AABB).end
	var n: int = idx.size() if idx else v.size()
	for t in range(0, n, 3):
		var p := v[idx[t]] if idx else v[t]
		var q := v[idx[t + 1]] if idx else v[t + 1]
		var r := v[idx[t + 2]] if idx else v[t + 2]
		if (p.x < lo.x and q.x < lo.x and r.x < lo.x) or (p.x > hi.x and q.x > hi.x and r.x > hi.x) or (p.z < lo.z and q.z < lo.z and r.z < lo.z) \
				or (p.z > hi.z and q.z > hi.z and r.z > hi.z) or (p.y < lo.y and q.y < lo.y and r.y < lo.y) or (p.y > hi.y and q.y > hi.y and r.y > hi.y):
			continue
		var hit := Geometry3D.segment_intersects_triangle(b[1], b[2], p, q, r) != null
		for e: Array in [[p, q], [q, r], [r, p]]:
			if not hit:
				var c := Geometry3D.get_closest_points_between_segments(b[1], b[2], e[0], e[1])
				hit = c[0].distance_to(c[1]) < float(b[3])
		if hit:
			var was: Array = b[5].get(key, [0, (p.y + q.y + r.y) / 3.0 - (b[1] as Vector3).y + LOW])
			was[0] += 1
			b[5][key] = was
