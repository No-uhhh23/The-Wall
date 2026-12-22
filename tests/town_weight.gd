extends SceneTree
## Who weighs what in the town: from a few street corners, adds up what is in view (triangles, draw
## calls, what of it casts a sun shadow within 90 m) per owner. No picture is drawn, so it is quick.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/town_weight.gd [-- --top=25]

const SPOTS := {
	"lantern": [Vector3(-3, 2.2, 30), Vector3(6, 2.0, -10)], "market": [Vector3(8, 2.0, -12), Vector3(0, 2.5, -55)],
	"plaza": [Vector3(0, 2.6, -80), Vector3(30, 4, -124)], "north": [Vector3(0, 6, -110), Vector3(-40, 5, -150)],
	"forge": [Vector3(82, 3.5, -35), Vector3(64, 3, -60)], "west": [Vector3(-60, 10, -10), Vector3(-90, 3, -40)]}


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var top := 25
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--top="):
			top = int(a.substr(6))
	await process_frame
	SaveGame.intro_done = true
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 4000.0
	world.add_child(cam)
	cam.make_current()
	for i in 200:
		await process_frame
	var town: Node = world.find_child("Town", true, false)
	var all := {}
	for n: String in SPOTS:
		var e: Vector3 = SPOTS[n][0]
		var a: Vector3 = SPOTS[n][1]
		e.y += town.ground.height(e.x, e.z)
		a.y += town.ground.height(a.x, a.z)
		cam.global_position = e
		cam.look_at(a)
		for i in 20:
			await process_frame
		var sums := {}
		var tot := [0, 0, 0, 0]
		for g: GeometryInstance3D in world.find_children("*", "GeometryInstance3D", true, false):
			var w := _weigh(g, cam, world)
			if w.is_empty():
				continue
			var s: Array = sums.get(w[0], [0, 0, 0, 0])
			for k in 4:
				s[k] += w[k + 1]
				tot[k] += w[k + 1]
			sums[w[0]] = s
		print("== %s: %.2f M triangles, %d draws, shadow %.2f M / %d draws" % [n, tot[0] / 1e6, tot[1], tot[2] / 1e6, tot[3]])
		for k: String in sums:
			var s: Array = all.get(k, [0, 0, 0, 0])
			for q in 4:
				s[q] += sums[k][q]
			all[k] = s
	var keys := all.keys()
	keys.sort_custom(func(x: String, y: String) -> bool: return all[x][0] + all[x][2] > all[y][0] + all[y][2])
	print("-- mean of all spots: k triangles, draws, shadow k triangles, shadow draws")
	for k: String in keys.slice(0, top):
		print("%8.0f %6.0f %8.0f %6.0f  %s" % [all[k][0] / 1e3 / SPOTS.size(), float(all[k][1]) / SPOTS.size(), all[k][2] / 1e3 / SPOTS.size(), float(all[k][3]) / SPOTS.size(), k])
	keys.sort_custom(func(x: String, y: String) -> bool: return all[x][1] + all[x][3] > all[y][1] + all[y][3])
	print("-- by draws")
	for k: String in keys.slice(0, top):
		print("%8.0f %6.0f %8.0f %6.0f  %s" % [all[k][0] / 1e3 / SPOTS.size(), float(all[k][1]) / SPOTS.size(), all[k][2] / 1e3 / SPOTS.size(), float(all[k][3]) / SPOTS.size(), k])
	var lights := world.find_children("*", "Light3D", true, false)
	print("lights %d, with shadow %d; nodes with a script running every frame:" % [lights.size(), lights.filter(func(l: Light3D) -> bool: return l.shadow_enabled and l.is_visible_in_tree()).size()])
	var run := {}
	for n in world.find_children("*", "", true, false):
		if n.get_script() and n.can_process() and (n.is_processing() or n.is_physics_processing()):
			var f: String = n.get_script().resource_path.get_file()
			run[f] = int(run.get(f, 0)) + 1
	print(run)
	OS.kill(OS.get_process_id())


var _tris := {}


func _count(m: Mesh) -> int:
	if m == null:
		return 0
	if not _tris.has(m):
		var t := 0
		for i in m.get_surface_count():
			if m is ArrayMesh:
				var ix: int = (m as ArrayMesh).surface_get_array_index_len(i)
				t += (ix if ix > 0 else (m as ArrayMesh).surface_get_array_len(i)) / 3
			else:
				t += m.get_faces().size() / 3
				break
		_tris[m] = t
	return _tris[m]


func _weigh(g: GeometryInstance3D, cam: Camera3D, world: Node) -> Array:
	if not g.is_visible_in_tree():
		return []
	var mesh: Mesh
	var times := 1
	if g is MeshInstance3D:
		mesh = g.mesh
	elif g is MultiMeshInstance3D and g.multimesh:
		mesh = g.multimesh.mesh
		times = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
	if mesh == null or times == 0:
		return []
	var box := g.global_transform * g.get_aabb()
	var far := cam.global_position.distance_to(box.get_center())
	if (g.visibility_range_end > 0.0 and far > g.visibility_range_end + g.visibility_range_end_margin) or far < g.visibility_range_begin:
		return []
	var tris := _count(mesh) * times
	var draws := mesh.get_surface_count()
	var seen := cam.get_frustum().all(func(p: Plane) -> bool:
		return p.distance_to(box.get_support(-p.normal)) < 0.0)
	var near := maxf(0.0, far - box.size.length() * 0.5) < 90.0
	var casts := near and g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		seen = false
	if not seen and not casts:
		return []
	var path := str(world.get_path_to(g)).split("/")
	var name := "/".join(path.slice(0, 4))
	var re := RegEx.create_from_string("@?[0-9_-]+@?|[0-9]+")
	return [re.sub(name, "#", true), tris if seen else 0, draws if seen else 0, tris if casts else 0, draws if casts else 0]
