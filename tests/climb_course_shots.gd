extends SceneTree
## Pictures of the intro climb on its own (no town: a minute or two in the
## cloud). Needs a renderer:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --audio-driver Dummy --path . \
##     --script res://tests/climb_course_shots.gd -- --out=/tmp/climb --hour=12 --only=far,0.1,5.1
##   far          the whole climb from over the drop
##   falls, edge, landing, flags, camp, underL, restL (the ledge halfway up leg L)
##   warden       the statue from the bottom camp, its face, and from below
##   waymark, bendL (the landing after leg L), leftL (what lies halfway up it)
##   L.K          leg L, crossing K, as the player sees it from the ledge before it
##   L.K.side     the same from out over the drop;  L.K.down  from its middle, looking down
##   L.K.back     looking back along it
##   L.K.play     a player runs across, every 0.4 s through their own camera (--size=640x360 keeps it quick)

var trail: ClimbTrail
var cam := Camera3D.new()
var args := {"out": "/tmp/climb", "hour": "12", "only": "far", "size": "1280x720"}


func _initialize() -> void:
	_run.call_deferred()


func _shot(name: String, from: Vector3, to: Vector3, fov := 70.0) -> void:
	cam.global_position = from
	cam.look_at(to)
	cam.fov = fov
	for k in 3:
		await process_frame
	for k in 2:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, name], 0.88)
	print("%s  %d draws, %d k triangles" % [name, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000])


func _cost() -> void:
	var read := func() -> Vector2i:
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000)
	var all: Vector2i = await read.call()
	var parts := {}
	for n in current_scene.find_children("*", "GeometryInstance3D", true, false):
		if not (n as Node3D).is_visible_in_tree():
			continue
		var key := str(n.name).rstrip("0123456789").get_slice("@", 1 if str(n.name).begins_with("@") else 0)
		if not trail.is_ancestor_of(n):
			key = "vista"
		parts[key] = parts.get(key, []) + [n]
	for key: String in parts:
		for n: Node3D in parts[key]:
			n.visible = false
		var now: Vector2i = await read.call()
		for n: Node3D in parts[key]:
			n.visible = true
		if all.y - now.y > 20 or all.x - now.x > 8:
			print("cost %s (%d): %d draws, %d k" % [key, parts[key].size(), all.x - now.x, all.y - now.y])
	print("cost all: ", all)


## Six frames from one spot, a sixth of a second apart: strip_falls, strip_birds, strip_wind.
func _strip(what: String) -> void:
	cam.fov = 45.0
	var top := Vector3(trail.falls_x, trail.falls_top, trail.cliff_z + trail.face_d(trail.falls_x, trail.falls_top))
	match what:
		"strip_falls":
			cam.look_at_from_position(top + Vector3(-9, -6, 16), top + Vector3(0, -9, 0))
		"strip_birds":
			var flock := trail.find_children("Birds*", "Node3D", true, false)[0] as Node3D
			var many := flock.find_children("*", "MultiMeshInstance3D", true, false)
			var one := flock.global_transform * (many[0].multimesh as MultiMesh).get_instance_transform(0).origin if many else (flock.get_child(0) as Node3D).global_position
			cam.look_at_from_position(one + Vector3(-4, 3.5, 12), one)
		"strip_wind":
			var player: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
			current_scene.add_child(player)
			player.fall.off = true
			player.get_node("PlayerController").set_physics_process(false)
			player.global_position = trail.road(3, 30.0) + Vector3(0, 0.2, 0)
			trail.course.hazards.start(player)
			cam.look_at_from_position(player.global_position + Vector3(-5, 2.2, 3.5), player.global_position + Vector3(3, 1.0, 0))
			cam.current = true
	for k in 12:
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	for k in 6:
		if what == "strip_wind":
			trail.course.hazards.set("_gust_t", 3.0)
			trail.course.hazards.set("_gust", 1.0)
			trail.course.hazards._process(0.16)
		RenderingServer.force_draw(false, 0.16)
		RenderingServer.force_draw(false, 0.0)
		root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [args.out, what, k], 0.9)


func _play(i: int, c: Dictionary, what: String) -> void:
	var player: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	current_scene.add_child(player)
	player.fall.off = true
	var ctl := player.get_node("PlayerController")
	ctl.set_physics_process(false)
	var from: Vector3 = trail.road(i, maxf(c["s0"] - 4.5, 0.5))
	player.global_position = from + Vector3(0, 0.2, 0)
	player.rotation.y = -PI / 2 * trail._legs[i]["dir"]
	ctl._yaw = player.rotation.y
	trail.course.hazards.start(player)
	(player.get_node("CameraPivot/SpringArm3D/Camera3D") as Camera3D).current = true
	for k in 120:
		await physics_frame
	var route: Array = trail.course.route
	var k := 0
	for n in route.size():
		if route[n]["leg"] == i and absf(route[n]["p"].x - trail.lane_x(i, c["s0"])) < 1.2:
			k = n
			break
	var frames := 0
	var shots := 0
	var jumped := false
	while k < route.size() and shots < 14:
		var off: Vector3 = (route[k]["p"] - player.global_position) * Vector3(1, 0, 1)
		if off.length() < 0.5 and (player.is_on_floor() or not route[k - 1]["jump"]):
			k += 1
			jumped = false
			continue
		player.move_intent = off.normalized() * clampf(off.length() / 1.2, 0.25, 1.0)
		player.wants_sprint = true
		if route[k - 1]["jump"] and not jumped:
			player.wants_jump = true
			jumped = true
		await physics_frame
		frames += 1
		if frames % 24 == 0:
			shots += 1
			await process_frame
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [args.out, what, shots], 0.9)
	cam.current = true
	player.queue_free()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.trim_prefix("--").get_slice("=", 0)] = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	RenderingServer.render_loop_enabled = false
	var scene := Node3D.new()
	root.add_child(scene)
	current_scene = scene
	var we := WorldEnvironment.new()
	we.environment = ArtStyle.environment("golden_hour" if float(args.hour) > 17.0 else "outpost_day")
	scene.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	sun.directional_shadow_max_distance = 220.0
	sun.rotation_degrees = Vector3(-45, 30, 0)
	scene.add_child(sun)
	var vista: Node = load("res://scenes/vista/cliff_vista.tscn").instantiate()
	vista.position = Vector3(0, 0, 40)
	scene.add_child(vista)
	trail = ClimbTrail.new()
	trail.arrival = Vector3(-70, 0, 38)
	trail.vista = vista
	scene.add_child(trail)
	while not trail.is_built:
		await process_frame
	cam.far = 30000.0
	scene.add_child(cam)
	cam.current = true
	for k in 20:
		await process_frame
	RenderingServer.force_draw(false)
	for what: String in args.only.split(","):
		if what == "cost":       # what each part costs in the view before it: draws, thousands of triangles
			await _cost()
			continue
		if what == "shelf":       # heather and juniper beside the spring
			var top := Vector3(trail.falls_x - 13.0, trail.falls_top - 3.0, 0)
			top.z = trail.cliff_z + trail.face_d(top.x, top.y)
			await _shot("shelf", top + Vector3(-2.0, 3.5, 11.0), top, 50.0)
			continue
		if what == "pine":        # the one beside the road
			var at := trail.road(2, trail.leg_length - 7.5)
			var d: float = trail._legs[2]["dir"]
			await _shot("pine", at + Vector3(-d * 7.5, 1.8, 1.0), at + Vector3(0, 2.2, -1.2), 60.0)
			continue
		if what.begins_with("strip_"):
			await _strip(what)
			continue
		if what == "far":
			await _shot("far", Vector3(-118, -50, 185), Vector3(-112, -56, 50), 62.0)
			await _shot("far_left", Vector3(-215, -75, 120), Vector3(-110, -55, 50), 60.0)
			continue
		if what == "falls":
			var top := Vector3(trail.falls_x, trail.falls_top, trail.cliff_z + trail.face_d(trail.falls_x, trail.falls_top))
			await _shot("falls_mouth", top + Vector3(-7, 2.5, 13), top + Vector3(0, 0, 0), 60.0)
			await _shot("falls_mid", top + Vector3(-22, -28, 36), top + Vector3(0, -26, 0), 60.0)
			continue
		if what == "edge":
			var at := trail.top_point + Vector3(-34, -5, 30)
			await _shot("edge", at, at + Vector3(-14, 3.5, -30), 60.0)
			continue
		if what == "landing":
			var L: Dictionary = trail._legs[1]
			var at := Vector3(L["x0"] + L["dir"] * 86.0, L["y1"] - 3.0, trail.cliff_z + trail.face_d(L["x0"] + L["dir"] * 86.0, L["y1"]) + 22.0)
			await _shot("landing", at, at + Vector3(0, 2.0, -20), 60.0)
			continue
		if what == "flags":
			var L: Dictionary = trail._legs[1]
			var at := Vector3(L["x0"] + L["dir"] * 88.0, L["y1"] + 1.7, trail.road(1, 84.0).z + 4.6)
			await _shot("flags", at, at + Vector3(L["dir"] * -5.0, 2.6, -6.0), 65.0)
			continue
		if what == "camp":
			var at := trail.start_point
			var d: float = trail._legs[0]["dir"]
			await _shot("camp", at + Vector3(d * 5.0, 2.2, 2.0), at + Vector3(-d * 3.5, 0.5, 0.0), 65.0)
			await _shot("camp_near", at + Vector3(-d * 0.4, 1.4, 2.6), at + Vector3(-d * 3.6, 0.3, 0.4), 60.0)
			continue
		if what == "waymark":
			var at := trail.start_point
			var d: float = trail._legs[0]["dir"]
			await _shot("waymark", at + Vector3(d * 3.0, 1.7, 1.6), at + Vector3(d * 7.6, 1.2, -2.0), 60.0)
			continue
		if what.begins_with("bend"):
			var i := int(what.trim_prefix("bend"))
			var at := trail.road(i, trail.leg_length - 4.0) + Vector3(0, 1.7, 1.0)
			await _shot(what, at, at + Vector3(trail._legs[i]["dir"] * 6.0, -0.9, -0.4), 70.0)
			continue
		if what.begins_with("left"):
			var i := int(what.trim_prefix("left"))
			var p: Vector3 = trail.wayside.finds[i]["pos"]
			var d: float = trail._legs[i]["dir"]
			await _shot(what, p + Vector3(-d * 1.4, 1.55, 2.0), p + Vector3(0, 0.55, 0), 60.0)
			await _shot(what + "_road", p + Vector3(-d * 6.5, 1.8, 1.2), p + Vector3(d * 1.0, 0.7, 0.4), 65.0)
			continue
		if what.begins_with("under"):
			var i := int(what.trim_prefix("under"))
			var part: Array = trail.ledges[i][1]
			var at := trail.road(i, (part[0] + part[1]) * 0.5)
			await _shot(what, at + Vector3(-4, -3.2, 7), at + Vector3(0, -1.0, 0), 60.0)
			continue
		if what.begins_with("rest"):
			var i := int(what.trim_prefix("rest"))
			var part: Array = trail.ledges[i][1]
			var at := trail.road(i, part[0] + 0.5)
			var to := trail.road(i, (part[0] + part[1]) * 0.5)
			await _shot(what, at + Vector3(0, 2.0, 0.9), to + Vector3(0, 0.5, -0.8), 65.0)
			continue
		if what == "warden":
			var foot := Vector3(trail.statue_x, trail.statue_base, 0)
			foot.z = trail.cliff_z + trail.NICHE_FOOT
			var eye: Vector3 = trail.start_point + Vector3(0, 2.1, 0)
			await _shot("warden_camp", eye, foot + Vector3(0, 22, 0), 75.0)
			await _shot("warden_zoom", eye, foot + Vector3(0, 27, 0), 42.0)
			await _shot("warden_face", foot + Vector3(7, 32, 26), foot + Vector3(0, 36, 0), 45.0)
			await _shot("warden_all", foot + Vector3(-14, 20, 55), foot + Vector3(0, 22, 0), 55.0)
			continue
		var bits := what.split(".")
		var i := int(bits[0])
		var c: Dictionary = trail.crossings[i][int(bits[1])]
		var a := trail.road(i, c["s0"])
		var b := trail.road(i, c["s1"])
		var mid := trail.road(i, (c["s0"] + c["s1"]) * 0.5)
		var way := ((b - a) * Vector3(1, 0, 1)).normalized()
		match bits[2] if bits.size() > 2 else "":
			"side":
				await _shot(what, mid + Vector3(-way.x * 7.0, 3.5, 17.0), mid + Vector3(0, -1.0, 0))
			"under":
				await _shot(what, mid + Vector3(-way.x * 4.0, 6.0, 20.0), mid + Vector3(0, 14.0, 0))
			"down":
				await _shot(what, mid - way * 3.0 + Vector3(0.0, 2.6, -0.4), mid + way * 3.5 + Vector3(0, -5.0, 2.0))
			"play":
				await _play(i, c, what)
			"back":
				await _shot(what, b + way * 4.0 + Vector3(0, 2.3, 0), a + Vector3(0, 0.5, 0))
			_:
				await _shot(what, trail.road(i, maxf(c["s0"] - 4.5, 0.0)) + Vector3(0, 2.1, 0.3), mid + Vector3(0, 0.6, 0))
	OS.kill(OS.get_process_id())
