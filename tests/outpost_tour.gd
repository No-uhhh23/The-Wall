extends SceneTree
## Loads the outpost once, then takes pictures on request, so each asset can be looked at in its
## place without waiting for a new load (about 40 s to load, then 2 to 6 s a picture).
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##     --resolution 1280x720 --path . --script res://tests/outpost_tour.gd -- --dir=<dir> [--serve]
## Reads <dir>/views.txt, one picture a line:  name | what | hour | fov
##   what:  at x,y,z to x,y,z     (y above the ground there)
##          house <Name> front|left|right|back|door|in|in2|in3   (a building of the town)
##          house <Name> spot x,y,z to x,y,z     (in the building's own frame)
##          sign <number> [distance] [turn]     (a carved sign, straight on; a negative distance: from behind; turn: degrees to the side)
##          near x,z [distance] [bearing] [eye height] [look height]   (something standing at x,z)
## --quick: several times faster: short sun shadows, and rooms drawn without the town behind their walls.
## --serve: waits for the next views.txt (removes each one it has read); a file "quit" ends it.

var world: Node3D
var town: TownBuilder
var cam: Camera3D
var hour := -1.0
var quick := OS.get_cmdline_user_args().has("--quick")


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var dir := "user://shots"
	var serve := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			dir = a.substr(6)
		serve = serve or a == "--serve"
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	SaveGame.intro_done = true
	world = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 40:
		await process_frame
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for l in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	if world.get_node_or_null("DayNight") == null:
		DayNight.attach(world)
	var pl := world.get_node_or_null("Player")
	if pl:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.visible = false
	for w in world.find_children("*", "Node3D", true, false):
		if w is TheWall:
			(w as TheWall).finish_now()
	cam = Camera3D.new()
	cam.far = 30000.0
	cam.near = 0.05
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	town = world.find_child("Town", true, false) as TownBuilder
	WorldTime.frozen = true
	print("ready, town ", town.cache_status)
	if quick:
		for l: DirectionalLight3D in world.find_children("*", "DirectionalLight3D", true, false):
			l.directional_shadow_max_distance = 45.0
			l.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	Engine.max_fps = 30
	while true:
		var f := dir + "/views.txt"
		if FileAccess.file_exists(f):
			var lines := FileAccess.get_file_as_string(f).split("\n", false)
			if serve:
				DirAccess.remove_absolute(f)
			for line in lines:
				if line.strip_edges() != "":
					await _shoot(dir, line)
			FileAccess.open(dir + "/done", FileAccess.WRITE).store_string("ok")
		if not serve or FileAccess.file_exists(dir + "/quit"):
			break
		await create_timer(0.3).timeout
	OS.kill(OS.get_process_id())


## `x | who x,z radius` prints what stands there: node, middle, size, material.
func _who(at: Vector2, reach: float) -> void:
	for mi: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or not m.is_inside_tree():
			continue
		var box := m.global_transform * m.get_aabb()
		var c := box.get_center()
		if Vector2(c.x, c.z).distance_to(at) < reach and box.size.length() < 14.0:
			print("who %s  at %s size %s  %s" % [m.get_path(), c.snappedf(0.1), box.size.snappedf(0.1), m.get_active_material(0)])


func _shoot(dir: String, line: String) -> void:
	if line.contains("| who "):
		var q := line.get_slice("| who ", 1).split(" ", false)
		_who(Vector2(float(q[0].get_slice(",", 0)), float(q[0].get_slice(",", 1))), float(q[1]))
		return
	var part := Array(line.split("|")).map(func(s: String) -> String: return s.strip_edges())
	var h := float(part[2]) if part.size() > 2 and part[2] != "" else 13.0
	cam.fov = float(part[3]) if part.size() > 3 and part[3] != "" else 65.0
	var spot := _place(part[1])
	if spot.is_empty():
		print("? ", line)
		return
	if h != hour:
		hour = h
		WorldTime.set_time(3, h)
		await create_timer(1.6).timeout
	cam.global_position = spot[0]
	cam.look_at(spot[1])
	if quick:
		cam.far = 26.0 if part[1].begins_with("house") and (part[1].contains(" in") or part[1].contains(" spot ")) else 900.0
	await create_timer(0.5).timeout
	for i in 3:
		await process_frame
	RenderingServer.force_draw(false)
	if not quick:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, part[0]], 0.9)
	print("saved ", part[0], "  draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		"  triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _v(s: String) -> Vector3:
	var p := s.split_floats(",")
	return Vector3(p[0], p[1] + _ground(p[0], p[2]), p[2])


func _ground(x: float, z: float) -> float:
	var hit := world.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, 60, z), Vector3(x, -30, z), 1))
	if z > -190.0 and z < 38.0:
		return town.ground.height(x, z)
	return hit.position.y if hit else 0.0


func _place(what: String) -> Array:
	var w := what.split(" ", false)
	match w[0]:
		"at":
			return [_v(w[1]), _v(w[3])]
		"sign":
			var all := town.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_meta("text"))
			if int(w[1]) >= all.size():
				return []
			var s: Node3D = all[int(w[1])]
			print("sign ", w[1], " of ", all.size(), ": ", str(s.get_meta("text")).replace("\n", " / "), " at ", s.global_position)
			var away := float(w[2]) if w.size() > 2 else 2.4      # negative: from behind
			var way := s.global_basis.z.normalized().rotated(Vector3.UP, deg_to_rad(float(w[3])) if w.size() > 3 else 0.0)
			return [s.global_position + way * away + Vector3(0, 0.1, 0), s.global_position]
		"near":
			var c := w[1].split_floats(",")
			var far := float(w[2]) if w.size() > 2 else 6.0
			var turn := deg_to_rad(float(w[3])) if w.size() > 3 else 0.0
			var eye := Vector3(c[0] + sin(turn) * far, 0, c[1] + cos(turn) * far)
			eye.y = maxf(_ground(eye.x, eye.z), _ground(c[0], c[1]) - 1.0) + (float(w[4]) if w.size() > 4 else 1.7)
			return [eye, Vector3(c[0], _ground(c[0], c[1]) + (float(w[5]) if w.size() > 5 else 1.2), c[1])]
		"house":
			var b := town.building_named(w[1])
			if b.is_empty():
				return []
			var n: Node3D = b.node
			var at := n.global_transform.orthonormalized()
			var half := Vector2(4, 4)
			var tall := 5.0
			for m in n.find_children("*", "MeshInstance3D", true, false):
				var box := at.affine_inverse() * (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb()
				tall = maxf(tall, minf(box.end.y, 16.0))
			for f: Array in town.footprints:
				if (f[0] as Vector2).distance_to(Vector2(at.origin.x, at.origin.z)) < 0.1:
					half = f[1]
			var d := at.affine_inverse() * (b.door as Vector3)
			var side: float = {"front": 0.0, "right": 90.0, "back": 180.0, "left": -90.0}.get(w[2], 0.0)
			match w[2]:
				"in":
					return [at * Vector3(d.x * 0.5, 1.75, half.y - 0.7), at * Vector3(-d.x * 0.3, 1.0, -half.y)]
				"in2":
					return [at * Vector3(-half.x + 0.8, 1.9, -half.y + 0.9), at * Vector3(half.x, 0.8, half.y)]
				"in3":
					return [at * Vector3(half.x - 0.8, 1.9, -half.y + 0.9), at * Vector3(-half.x, 0.8, half.y)]
				"spot":
					var e := w[3].split_floats(",")
					var l := w[5].split_floats(",")
					return [at * Vector3(e[0], e[1], e[2]), at * Vector3(l[0], l[1], l[2])]
				"door":
					return [at * Vector3(d.x + 0.8, 1.7, half.y + 3.6), at * Vector3(d.x, 1.5, half.y)]
			var way := Basis(Vector3.UP, deg_to_rad(side + 24.0)) * Vector3.BACK
			var eye := at * (way * (maxf(half.x, half.y) + 3.0 + tall * 0.75))
			eye.y = _ground(eye.x, eye.z) + 1.9
			return [eye, at * Vector3(0, tall * 0.42, 0)]
	return []
