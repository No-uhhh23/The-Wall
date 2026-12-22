extends SceneTree
## The critic's camera: pictures of any place in the finished game, quickly.
## One run loads the scene once and draws only the frames that are asked for.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/look.gd -- --scene=beyond --out=/tmp/look --no-mobs \
##     --at=millbrook:-300,200,40 --hours=12,23
##   --scene=beyond|outpost
##   --at=name:x,z,dist[,yaw,up]   look at that ground point from `dist` metres off.
##        yaw = the side the camera stands on, in degrees (0 = south of it); up = target's height.
##   --view=name:x,z,up,yaw,pitch  stand there and look (same meaning as qa_shots.gd)
##   --site=Name   a landmark beyond, near and far (part of a name is enough; "all" for each)
##   --town=candlewake:gate;street;x,y,z:x,y,z   views in a town's own space (names: tests/town_preview.gd)
##   --random=N --seed=S   N spots picked at random, at a player's eye height
##                 (--north=1: in the land north of the mountains)
##   --hours=12,23   every view once per hour given
## Clears the screen of menus. Save folder: set XDG_DATA_HOME to a scratch folder first.

var args := {"scene": "beyond", "hours": "12", "out": "/tmp/look", "seed": "1", "spawn": "verdant_gate"}
var ats: Array[String] = []
var views: Array[String] = []
var sites: Array[String] = []
var towns: Array[String] = []
var shots: Array = []   # [name, eye, target]
var scene: Node
var cam: Camera3D


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		match kv[0]:
			"at": ats.append(kv[1])
			"view": views.append(kv[1])
			"site": sites.append(kv[1])
			"town": towns.append(kv[1])
			_:
				if kv.size() > 1:
					args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	WorldTime.set_time(2, float(args.hours.get_slice(",", 0)))
	if args.scene == "beyond":
		scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
		BeyondTravel.pending_spawn = StringName(args.spawn)
		root.add_child(scene)
		current_scene = scene
		await scene.world_ready
		while not scene.north_ready:      # the land north of the mountains follows
			await process_frame
	else:
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
	for i in 90:
		await process_frame
	print("LOOK ready after %.0f s" % (Time.get_ticks_msec() / 1000.0))
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var p: Node3D = _player()
	if p:
		p.visible = false
		p.set_physics_process(false)
		var pc := p.get_node_or_null("PlayerController")
		if pc:
			pc.set_physics_process(false)
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.fov = 65.0
	scene.add_child(cam)
	_collect()
	for t in towns:   # each with its own pictures at once: a town goes when the player is far away
		await _town(t.get_slice(":", 0), t.substr(t.find(":") + 1))
		for hour: String in args.hours.split(","):
			for s in shots:
				await _shoot(s[0] + "_%sh" % hour, s[1], s[2], float(hour))
		shots.clear()
	for hour: String in args.hours.split(","):
		for s in shots:
			await _shoot(s[0] + "_%sh" % hour, s[1], s[2], float(hour))
	OS.kill(OS.get_process_id())   # a normal quit hangs for minutes in the cloud


## Has the town up and its people about, then its views.
func _town(id: String, names: String) -> void:
	var life: Node = scene.get_node("Towns")
	var t0 := Time.get_ticks_msec()
	_player().global_position = BeyondTowns.spot(id, "gate").origin + Vector3.UP
	while (life._named.get(id, []).size() < BeyondTowns.TOWNS[id].people.size() or life._walkers[id].size() < 5) and Time.get_ticks_msec() - t0 < 40000:
		await process_frame
	print("LOOK town after %d ms" % (Time.get_ticks_msec() - t0))
	var known: Dictionary = load("res://tests/town_preview.gd").VIEWS[id]
	for n in names.split(";"):
		var v: PackedStringArray = String(known.get(n, n)).split(":")
		var a := v[0].split_floats(",")
		var b := v[1].split_floats(",")
		shots.append([id + "_" + n.replace(":", "_").replace(",", "_"), BeyondTowns.frame(id) * Vector3(a[0], a[1], a[2]), BeyondTowns.frame(id) * Vector3(b[0], b[1], b[2])])


func _player() -> Node3D:
	var p: Node3D = scene.get_node_or_null("Player")
	return p if p else scene.get("player")


func _ground(x: float, z: float) -> float:
	if args.scene == "beyond":
		return maxf(scene.gen.height_at(x, z), 0.0)
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 120, z), Vector3(x, -50, z))
	var hit: Dictionary = root.world_3d.direct_space_state.intersect_ray(q)
	return hit.position.y if hit else 0.0


func _around(nm: String, at: Vector3, dist: float, yaw: float, up: float) -> void:
	var eye := at + Vector3(sin(deg_to_rad(yaw)), 0, cos(deg_to_rad(yaw))) * dist
	eye.y = maxf(_ground(eye.x, eye.z) + 1.7, at.y - dist * 0.2) + maxf(0.0, dist - 25.0) * 0.12
	shots.append([nm, eye, at + Vector3.UP * up])


func _collect() -> void:
	for a in ats:
		var n := a.get_slice(":", 1).split_floats(",")
		_around(a.get_slice(":", 0), Vector3(n[0], _ground(n[0], n[1]), n[1]), n[2], n[3] if n.size() > 3 else 35.0, n[4] if n.size() > 4 else 1.5)
	for v in views:
		var n := v.get_slice(":", 1).split_floats(",")
		var eye := Vector3(n[0], _ground(n[0], n[1]) + n[2], n[1])
		shots.append([v.get_slice(":", 0), eye, eye - Basis.from_euler(Vector3(deg_to_rad(n[4]), deg_to_rad(n[3]), 0)).z * 10.0])
	for s in sites:
		for l: Node3D in get_nodes_in_group("beyond_landmarks"):
			if s == "all" or String(l.name).to_lower().contains(s.to_lower()):
				_around("%s_near" % l.name, l.global_position, 22.0, 35.0, 3.0)
				_around("%s_far" % l.name, l.global_position, 120.0, 35.0, 8.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.seed)
	for i in int(args.get("random", "0")):
		var eye := Vector3.ZERO
		for k in 200:
			if args.scene == "beyond":
				var half: float = float(args.get("reach", "1800"))
				eye = Vector3(rng.randf_range(-half, half), 0, rng.randf_range(-half, half))
				if args.has("north"):
					eye.z = rng.randf_range(-5600.0, -2300.0)
				if scene.gen.height_at(eye.x, eye.z) > 2.0 and scene.gen.normal_at(eye.x, eye.z).y > 0.88:
					break
			else:
				eye = Vector3(rng.randf_range(-110, 110), 0, rng.randf_range(-150, 32))
				if _ground(eye.x, eye.z) < 1.5:
					break
		eye.y = _ground(eye.x, eye.z) + 1.8
		var way := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
		shots.append(["r%s_%02d" % [args.seed, i], eye, eye + way * 10.0 + Vector3.DOWN * 0.6])


func _shoot(nm: String, eye: Vector3, target: Vector3, hour: float) -> void:
	cam.global_position = eye
	cam.look_at(target)
	cam.make_current()
	var p := _player()
	if p:   # what streams in follows the player
		p.global_position = eye + cam.global_basis.z * 3.0
	if args.scene == "beyond":
		scene.terrain.viewer = cam
		scene.terrain.refresh_now(eye)
		var gc := scene.get_node_or_null("GroundCover")
		if gc:
			await gc.refresh_now()
	var air := scene.get_node_or_null("Atmosphere")
	if air:      # the region's mood takes a while to settle: here it is there at once
		air._target = air._mood_at(eye)
		air._cur = air._target.duplicate(true)
	var t0 := Time.get_ticks_msec()
	for i in 1000:   # some things look at the clock only twice a second
		if i >= 30 and Time.get_ticks_msec() - t0 > 1500:
			break
		WorldTime.set_time(2, hour)
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	cam.make_current()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [args.out, nm], 0.88)
	print("LOOK %s eye %.0f,%.1f,%.0f  %d draws  %.1fM tris  t=%.0f s" % [nm, eye.x, eye.y, eye.z,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6, Time.get_ticks_msec() / 1000.0])
