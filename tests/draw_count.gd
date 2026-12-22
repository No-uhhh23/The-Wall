extends SceneTree
## Who is in view, by part: draws (one a surface) and triangles at full detail,
## worked out from frustum and visibility ranges, about a minute. Needs a renderer for the
## MultiMeshes' sizes, though nothing is drawn:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/draw_count.gd -- [--at=x,z,yaw;x,z,yaw] [--deep=NodeName] [--rows=20]

var spots := [Vector3(0, 1400, 0), Vector3(-700, 300, 90), Vector3(700, -900, 0), Vector3(-300, -3000, 0), Vector3(900, -3500, 40)]
var deep: Array = []
var rows_max := 18


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--at="):
			spots = Array(a.substr(5).split(";")).map(func(s: String) -> Vector3: return Vector3(float(s.get_slice(",", 0)), float(s.get_slice(",", 1)), float(s.get_slice(",", 2))))
		elif a.begins_with("--deep="):
			deep = Array(a.substr(7).split(","))
		elif a.begins_with("--rows="):
			rows_max = int(a.substr(7))
	_run.call_deferred()


func _run() -> void:
	root.disable_3d = true
	load("res://scripts/beyond/beyond_travel.gd").enter(self, &"verdant_gate")
	var loading: Node = root.get_node("Loading")
	await process_frame
	while loading.get("busy"):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame
	while current_scene == null or not current_scene.get("ready_to_play"):
		await process_frame
	var land := current_scene
	while not land.north_ready:
		await process_frame
	var player: Node3D = land.player
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 70.0
	root.add_child(cam)
	for s: Vector3 in spots:
		var p := Vector3(s.x, land.gen.height_at(s.x, s.y), s.y)
		player.global_position = p
		await land.terrain.refresh_now(p)
		await create_timer(8.0).timeout
		cam.global_position = p + Vector3(0, 2.6, 0)
		cam.rotation.y = deg_to_rad(s.z)
		_count(land, cam, s)
	OS.kill(OS.get_process_id())


func _count(land: Node, cam: Camera3D, s: Vector3) -> void:
	var planes := cam.get_frustum()
	# the root window may not be 16:9 without a screen: build the side planes by hand
	var sums := {}
	var small := {}
	var total := [0, 0.0, 0, 0.0, 0]
	var stack: Array = []
	for n in land.get_children():
		stack.append([n, String(n.name)])
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		if n is Node3D and not (n as Node3D).visible:
			continue
		for c in n.get_children():
			stack.append([c, "%s/%s" % [e[1], _plain(c.name)] if String(e[1]) in deep or String(n.name) in deep else e[1]])
		if not n is GeometryInstance3D:
			continue
		var g := n as GeometryInstance3D
		var draws := 0
		var tris := 0.0
		if g is MeshInstance3D and g.mesh:
			draws = g.mesh.get_surface_count()
			tris = _tris(g.mesh)
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			draws = g.multimesh.mesh.get_surface_count()
			tris = _tris(g.multimesh.mesh) * (g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count)
		elif g is GPUParticles3D and g.emitting:
			draws = 1
		else:
			continue
		var box := g.global_transform * g.get_aabb()
		var d := cam.global_position.distance_to(box.get_center())
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin:
			continue
		if g.visibility_range_begin > 0.0 and d < g.visibility_range_begin - g.visibility_range_begin_margin:
			continue
		var near := cam.global_position.distance_to(box.get_support(cam.global_position - box.get_center()))
		var casts := g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and near < 450.0
		var seen := g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		for pl in planes:
			if pl.distance_to(box.get_support(-pl.normal)) > 0.0:
				seen = false
		var v: Array = sums.get_or_add(e[1], [0, 0.0, 0, 0.0, 0])
		if seen:   # how much would go if things vanished at n times their size
			for n_: float in [60.0, 100.0, 150.0, 250.0]:
				if d > box.size.length() * n_:
					var w: Array = small.get_or_add([e[1], n_], [0, 0.0])
					w[0] += draws
					w[1] += tris / 1e3
		v[4] += 1
		if seen:
			v[0] += draws
			v[1] += tris / 1e3
			total[0] += draws
			total[1] += tris / 1e3
		if casts:
			v[2] += draws
			v[3] += tris / 1e3
			total[2] += draws
			total[3] += tris / 1e3
	print("COUNT at %s: seen %d draws %.0fk full triangles; could cast shadows %d draws %.0fk" % ([s] + total.slice(0, 4)))
	var names: Array = sums.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return sums[a][0] > sums[b][0])
	for k: String in names.slice(0, rows_max):
		print("COUNT   %-34s seen %5d draws %7.0fk   shadow %5d draws %7.0fk   of %d nodes%s" % ([k] + sums[k] + ["".join([60.0, 100.0, 150.0, 250.0].map(func(n_: float) -> String: return "  <1/%d: %d" % [n_, small.get([k, n_], [0])[0]]))]))


## Names without their numbers: all cells of a kind count together.
func _plain(n: String) -> String:
	var out := ""
	for ch in n:
		if not (ch >= "0" and ch <= "9") and ch != "-":
			out += ch
	return out


var _size := {}
func _tris(m: Mesh) -> float:
	if not _size.has(m):
		var n := 0.0
		for i in m.get_surface_count():
			if m is ArrayMesh:
				var c: int = m.surface_get_array_index_len(i)
				n += (c if c > 0 else m.surface_get_array_len(i)) / 3.0
			else:
				n += (m.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3.0
		_size[m] = n
	return _size[m]
