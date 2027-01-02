extends SceneTree
## The outpost, the Wall and the view off the cliff from far away, in the renderer players use,
## on a machine without a graphics card: no people, no player, no menus. Colours, haze and storm
## are only right here (opengl3 mixes them differently).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy \
##     --path . --script res://tests/town_far_shots.gd -- --out=/tmp/far [--size=960x540] [--serve=DIR] [--climb] name:x,z,up,yaw,pitch,hour ...
## yaw 0 looks north at the Wall, 180 out over the cliff. up = metres over the ground there (over y 0 if it starts with =).
## --serve=DIR stays open: write more views (one a line) to DIR/views.txt, DIR/done appears after them, DIR/quit ends it.
## --land leaves the town, the wood and the caves out: the land on both sides, the Wall and the view, up in seconds.
## "cast=x0,x1,z" there says what throws a shadow on the line from x0 to x1 at z, at the hour of the last picture.
## --bag: a second world with its own light stands first in the tree, as the menus' does; the far views must not take theirs from it.
## Shaders named in DIR/views.txt as "shader=res://..." are read again from disk first.

var cam: Camera3D
var folk: ReachFolk            # --land: the people of the long ground
var out := "/tmp/far"
var world: Node3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var views: Array[String] = []
	var serve := ""
	CharacterLook.all_awake = true      # people off screen rest unposed
	root.size = Vector2i(960, 540)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.substr(6)
		elif a.begins_with("--serve="): serve = a.substr(8)
		elif a.begins_with("--size="): root.size = Vector2i(int(a.substr(7).get_slice("x", 0)), int(a.substr(7).get_slice("x", 1)))
		elif a.begins_with("--ship="): SaveGame.extra["reach"] = {"ship": int(a.substr(7)), "paid": 0, "crowns": []}
		elif not a.begins_with("--"): views.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.disable_3d = true
	WorldTime.set_time(2, 12.0)
	# main.tscn without what lives in it
	var full: Node = load("res://scenes/main.tscn").instantiate()
	world = Node3D.new()
	world.name = "Main"
	for n: String in ["WorldEnvironment", "Sun", "Vista", "Outpost"]:
		var c := full.get_node(n)
		c.owner = null
		full.remove_child(c)
		if n == "Outpost" and "--land" in OS.get_cmdline_user_args():
			c.free()
			c = Node3D.new()
			c.name = "Outpost"
		world.add_child(c)
	full.free()
	(world.get_node("WorldEnvironment") as WorldEnvironment).environment = ArtStyle.environment("outpost_day")
	var rig: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()      # as main.gd _apply_art_style
	var sun: DirectionalLight3D = world.get_node("Sun")
	for prop in ["light_color", "light_energy", "light_angular_distance", "shadow_bias", "shadow_normal_bias", "shadow_blur", "directional_shadow_mode",
			"directional_shadow_split_1", "directional_shadow_split_2", "directional_shadow_split_3", "directional_shadow_blend_splits"]:
		sun.set(prop, rig.get(prop))
	rig.free()
	sun.directional_shadow_max_distance = 200.0
	root.add_child(world)
	current_scene = world
	if "--bag" in OS.get_cmdline_user_args():      # as in the game: the bag's picture with its own light comes first in the tree, and no scene is current while it loads
		var bag := SubViewport.new()
		bag.own_world_3d = true
		var own := WorldEnvironment.new()
		own.environment = Environment.new()
		bag.add_child(own)
		bag.add_child(DirectionalLight3D.new())
		root.add_child(bag)
		root.move_child(bag, 0)
		current_scene = null
	var dn := DayNight.attach(world)
	cam = Camera3D.new()
	cam.fov = 65.0
	cam.far = 6000.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	cam.make_current()
	if "--land" in OS.get_cmdline_user_args():
		var bare := world.get_node("Outpost")
		var it := Reach.new()
		bare.add_child(it)
		var w := TheWall.new()
		w.carved_foot = true
		w.winged = true
		w.fissure_x = 0.0
		w.fissure_hw0 = WallCavern.HW0
		w.fissure_top = WallCavern.TOP
		w.position = Vector3(0, Rise.H, -300)
		bare.add_child(w)
		await it.build()
		folk = ReachFolk.new()
		folk.player = cam
		it.add_child(folk)
	else:
		var town: OutpostBuilder = world.get_node("Outpost")
		while not town.is_built:
			await process_frame
	var vista: CliffVista = world.get_node("Vista")
	while not vista.is_built() or (vista.front and not vista.front.is_ready):
		await process_frame
	var wall: TheWall = root.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is TheWall)[0]
	wall.finish_now()
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	if "--climb" in OS.get_cmdline_user_args():
		var trail := ClimbTrail.new()
		trail.vista = vista
		world.add_child(trail)
		if not trail.is_built:
			await trail.built
		print("FAR climb: start %s, top %s, warden (%.0f, %.0f)" % [trail.start_point, trail.top_point, trail.statue_x, trail.statue_base])
	print("FAR ready %d s" % (Time.get_ticks_msec() / 1000))
	for v in views:
		await _shoot(v, dn, wall, vista)
	while serve != "" and not FileAccess.file_exists(serve + "/quit"):
		await create_timer(0.3).timeout
		var f := serve + "/views.txt"
		if FileAccess.file_exists(f):
			var lines := FileAccess.get_file_as_string(f).split("\n", false)
			DirAccess.remove_absolute(f)
			for l in lines:
				if l.begins_with("shader="):
					var path := l.substr(7)
					(load(path) as Shader).code = FileAccess.get_file_as_string(path)
				elif l.begins_with("hide=") or l.begins_with("show="):      # every node of that name
					for g in root.find_children(l.substr(5), "Node3D", true, false):
						(g as Node3D).visible = l.begins_with("show=")
				elif l.begins_with("ray="):      # what lies under this point (0..1, 0..1) of the last picture, nearest first
					_ray(l.substr(4).split_floats(","))
				elif l == "foot":      # the Wall's carved pieces, baked anew meanwhile
					for g in root.find_children("*", "MeshInstance3D", true, false):
						var p: String = (g as MeshInstance3D).mesh.resource_path if (g as MeshInstance3D).mesh else ""
						if p.begins_with("res://scripts/wall/foot/"):
							(g as MeshInstance3D).mesh = ResourceLoader.load(p, "", ResourceLoader.CACHE_MODE_IGNORE)
				elif l.begins_with("cast="):
					_cast(l.substr(5).split_floats(","))
				else:
					await _shoot(l, dn, wall, vista)
			FileAccess.open(serve + "/done", FileAccess.WRITE).store_string("ok")
	OS.kill(OS.get_process_id())


func _ray(n: PackedFloat64Array) -> void:
	var cam := root.get_camera_3d()
	var at := Vector2(root.size) * Vector2(n[0], n[1])
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	var hits: Array = []
	for g in root.find_children("*", "MeshInstance3D", true, false):
		var mi := g as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree() or not (mi.global_transform * mi.mesh.get_aabb()).grow(0.5).intersects_segment(o, o + d * 900.0):
			continue
		var tm := mi.mesh.generate_triangle_mesh()
		var inv := mi.global_transform.affine_inverse()
		var hit := tm.intersect_ray(inv * o, inv.basis * d) if tm else {}
		if not hit.is_empty():
			hits.append([snappedf(o.distance_to(mi.global_transform * (hit.position as Vector3)), 0.1), mi.get_path(), mi.mesh.resource_path])
	hits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	for h: Array in hits.slice(0, 7):
		print("RAY ", n, " ", h)


func _cast(n: PackedFloat64Array) -> void:
	var d := (world.get_node("Sun") as DirectionalLight3D).global_basis.z
	for g in root.find_children("*", "GeometryInstance3D", true, false):
		var gi := g as GeometryInstance3D
		if gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not gi.is_visible_in_tree():
			continue
		var all: Array = []
		if gi is MeshInstance3D and (gi as MeshInstance3D).mesh:
			all = [[(gi as MeshInstance3D).mesh, gi.global_transform]]
		elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh and (gi as MultiMeshInstance3D).multimesh.mesh:
			var mm := (gi as MultiMeshInstance3D).multimesh
			for i in mm.instance_count:
				all.append([mm.mesh, gi.global_transform * mm.get_instance_transform(i)])
		for e: Array in all:
			var box: AABB = (e[1] as Transform3D) * (e[0] as Mesh).get_aabb()
			var mid := Vector3((n[0] + n[1]) * 0.5, ReachShape.ground(n[0], n[2]), n[2])
			if not box.grow(absf(n[1] - n[0])).intersects_segment(mid, mid + d * 400.0):
				continue
			var tm := (e[0] as Mesh).generate_triangle_mesh()
			if tm == null:
				continue
			var inv := (e[1] as Transform3D).affine_inverse()
			var hits: Array = []
			var x := n[0]
			while x < n[1]:
				var o := Vector3(x, ReachShape.ground(x, n[2]) + 0.05, n[2])
				var hit := tm.intersect_ray(inv * o, inv.basis * d)
				if not hit.is_empty():
					hits.append([snappedf(x, 0.01), ((e[1] as Transform3D) * (hit.position as Vector3)).snapped(Vector3.ONE * 0.1)])
				x += 0.04
			if not hits.is_empty():
				print("CAST %s: %d hits, %s to %s" % [root.get_path_to(gi), hits.size(), hits[0], hits[-1]])


var _hour := -1.0
func _shoot(v: String, dn: Node, wall: TheWall, vista: CliffVista) -> void:
	var up: String = v.get_slice(":", 1).get_slice(",", 2)
	var n := v.get_slice(":", 1).replace("=", "").split_floats(",")
	cam.global_position = Vector3(n[0], n[2] + 30.0, n[1])
	var reach: Reach = root.find_children("Reach", "", true, false)[0]
	for i in 3000:      # the land beyond the town is built as someone comes near
		await create_timer(0.02).timeout
		if i > 40 and reach.near.stands(Vector2(n[0], n[1]), 1500.0) and not reach._cells.values().has(null):
			break
	var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(n[0], 120, n[1]), Vector3(n[0], -50, n[1])))
	cam.global_position = Vector3(n[0], n[2] + (0.0 if up.begins_with("=") or not hit else hit.position.y), n[1])
	cam.rotation_degrees = Vector3(n[4], n[3], 0)
	cam.make_current()
	WorldTime.set_time(2, n[5])
	dn.update_now()
	for i in 900 if folk else 0:      # everybody who belongs here
		await create_timer(0.02).timeout
		folk.settle()
		if not folk.making and folk.missing() == 0:
			break
	for i in 70 if folk else 0:       # and time to bend to their work
		await create_timer(0.02).timeout
	for i in 4:
		await process_frame
	wall.sync_with_scene()
	vista._sync_with_scene()
	var t := Time.get_ticks_msec()
	root.disable_3d = false
	root.scaling_3d_scale = 0.25      # the sky's light takes a few frames: drawn small, they cost little
	for i in (3 if _hour == n[5] else 10):      # (the same hour as the last picture: the light is there already)
		await process_frame
	_hour = n[5]
	root.scaling_3d_scale = 1.0
	await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.offset = Vector2(9999, 0)          # (the clock shows itself again if hidden)
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, v.get_slice(":", 0)], 0.92)
	root.disable_3d = true
	print("FAR %s  %d draws  %.1fM tris  %d s" % [v, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, (Time.get_ticks_msec() - t) / 1000])
