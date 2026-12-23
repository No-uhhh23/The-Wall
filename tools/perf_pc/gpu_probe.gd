extends SceneTree
## Looks at the game for real: screenshots, shader compile errors and GPU frame
## times, in a window placed off screen so it disturbs nobody. tests/qa_shots.sh runs it.
##   --scene=outpost|beyond  --hour=14  --spawn=verdant_gate  --out=<dir>
##   --view=name:x,z,up,yaw,pitch[,ray_from_y]   any number; y is metres above the ground,
##   yaw in degrees (0 = north, 90 = west). No views = where the player stands.

var args := {"scene": "beyond", "hour": "14", "spawn": "verdant_gate", "out": "user://shots"}
var views: Array = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv[0] == "view":
			views.append(kv[1])
		elif kv.size() > 1:
			args[kv[0]] = kv[1]
	_run.call_deferred()


func _run() -> void:
	GameSettings.load_and_apply()   # the player's defaults: render cap, upscaler, ambient occlusion
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	DirAccess.make_dir_recursive_absolute(args.out)
	WorldTime.set_time(2, float(args.hour))
	var scene: Node
	if args.scene == "gallery":   # every monster on one field: a stand-in for a big fight
		scene = load("res://scenes/mobs/mob_gallery.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
	elif args.scene == "beyond":
		scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
		BeyondTravel.pending_spawn = StringName(args.spawn)
		root.add_child(scene)
		current_scene = scene
		await scene.world_ready
	else:
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
	for i in 120:
		await process_frame
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 65.0
	scene.add_child(cam)
	var player: Node3D = scene.get_node_or_null("Player")
	if player == null:
		player = scene.get("player")
	if args.has("loot") and player and args.scene == "beyond":   # --loot=1: a loot light on the steepest ground nearby
		await _loot_on_slope(scene, player, cam)
	if views.is_empty() and not args.has("group"):
		await _shot("player" if args.scene != "gallery" else "gallery")
		if args.has("cpu"):
			await _where(scene)
		if args.has("fx"):
			await _fx(scene)
	if args.has("hide"):    # --hide=npcs: what does that group cost?
		for m: Node3D in get_nodes_in_group(args.hide):
			print("HIDE %s: %d meshes" % [m.name, m.find_children("*", "GeometryInstance3D", true, false).size()])
			m.visible = false
	if args.has("group"):   # --group=strangers: portraits of up to 6 of them
		var seen := {}
		for m: Node3D in get_nodes_in_group(args.group):
			var k := str(m.get_meta("wardrobe", m.name))
			if seen.has(k) or seen.size() >= 6:
				continue
			seen[k] = true
			m.process_mode = Node.PROCESS_MODE_DISABLED
			cam.global_transform = Transform3D(Basis(), m.global_position + m.global_basis * Vector3(0.7, 1.5, -2.6))
			cam.look_at(m.global_position + Vector3(0, 1.05, 0))
			cam.make_current()
			for i in 12:
				await process_frame
			await _shot(k.validate_filename())
	if args.has("lights"):   # --lights=Wallwood: portraits of up to 4 of the lights under that node
		var k := 0
		for l: Node in scene.find_child(args.lights, true, false).find_children("*", "OmniLight3D", true, false):
			k += 1
			if k % 9 != 1 or k > 36:
				continue
			var at := (l as Node3D).global_position
			cam.global_transform = Transform3D(Basis(), at + Vector3(1.9, 0.1, 2.0))
			cam.look_at(at + Vector3(0, -0.35, 0))
			cam.make_current()
			for i in 12:
				await process_frame
			print("LIGHT %d at %v" % [k, at])
			await _shot("light%d" % k)
	for v: String in views:
		var nm := v.get_slice(":", 0)
		var n := v.get_slice(":", 1).split_floats(",")
		var y := 0.0
		if args.scene == "beyond":
			y = maxf(scene.gen.height_at(n[0], n[1]), 0.0)
		else:
			var q := PhysicsRayQueryParameters3D.create(Vector3(n[0], n[5] if n.size() > 5 else 120.0, n[1]), Vector3(n[0], -50, n[1]))   # 6th value: where the ground ray starts (under a roof)
			var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(q) if scene is Node3D else {}
			y = hit.position.y if hit else 0.0
		cam.global_position = Vector3(n[0], y + n[2], n[1])
		cam.rotation_degrees = Vector3(n[4], n[3], 0)
		cam.make_current()
		if args.scene == "beyond":
			if player:   # what streams in follows the player
				player.global_position = cam.global_position + cam.global_basis.z * 6.0
			scene.terrain.viewer = cam
			scene.terrain.refresh_now(cam.global_position)
		for i in 60:
			WorldTime.set_time(2, float(args.hour))
			await process_frame
		await _shot(nm)
		if args.has("cpu"):   # --cpu=1: where the frame goes
			await _where(scene)
		if args.has("profile"):   # --profile=1: what each branch of the scene adds to this view
			await _profile(scene)
		if args.has("fx"):   # --fx=1: GPU cost of each screen effect, sun shadows and grass at this view
			await _fx(scene)
	quit()


func _loot_on_slope(scene: Node, player: Node3D, cam: Camera3D) -> void:
	var best := player.global_position
	var steep := -1.0
	for i in 400:
		var a := TAU * i / 40.0
		var d := 4.0 + 1.5 * float(i / 40)
		var x := player.global_position.x + cos(a) * d
		var z := player.global_position.z + sin(a) * d
		var g := absf(scene.gen.height_at(x + 0.8, z) - scene.gen.height_at(x - 0.8, z)) + absf(scene.gen.height_at(x, z + 0.8) - scene.gen.height_at(x, z - 0.8))
		if g > steep:
			steep = g
			best = Vector3(x, scene.gen.height_at(x, z), z)
	var bag := LootBag.new()
	bag.items = [{"id": "starglass_shard", "count": 1}]
	bag.appear_delay = 0.0
	scene.add_child(bag)
	bag.global_position = best
	print("LOOT at %v, slope %.2f m per 1.6 m" % [best, steep * 0.5])
	cam.global_position = best + Vector3(3.2, 2.6, 3.2)
	cam.look_at(best)
	cam.make_current()
	for i in 120:
		await process_frame
	await _shot("loot")


func _shot(nm: String) -> void:
	for c in root.find_children("*", "CanvasLayer", true, false):   # no HUD in the picture
		c.visible = false
	var t0 := Time.get_ticks_usec()
	for i in 60:
		await process_frame
	var ms := (Time.get_ticks_usec() - t0) / 60000.0
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_jpg("%s/%s.jpg" % [args.out, nm], 0.85)
	print("SHOT %s  %.1f ms  %d draws  %.1fM tris" % [nm, ms,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1.0e6])


## Hides each branch in turn and prints how many draws and milliseconds it was worth.
func _profile(scene: Node) -> void:
	var todo: Array = []
	var stack: Array = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is Node3D and c.visible and not c is Camera3D:
				if n == scene or n.get_child_count() < 60 and c.get_child_count() > 0 and n.get_parent() == scene or n.name in ["Town", "Outpost"]:
					todo.append(c)
					stack.append(c)
	var base := await _cost()
	print("PROFILE all: %d draws %.1f ms, %d branches" % [base.x, base.y, todo.size()])
	var rows := []
	for c: Node3D in todo:
		c.visible = false
		var v := await _cost()
		c.visible = true
		rows.append([base.x - v.x, base.y - v.y, str(scene.get_path_to(c))])
	rows.sort_custom(func(x, y): return x[0] > y[0])
	for r in rows.slice(0, 22):
		print("PROFILE %6d draws %5.1f ms  %s" % r)


## Scripts, physics, render submission and GPU, then the frame with whole parts stopped.
func _where(scene: Node) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	if args.cpu == "2":     # --cpu=2: which part of a person costs what
		var kinds := {}
		for n in get_nodes_in_group("npcs"):
			for c in [n] + n.get_children():
				if c.get_script():
					var k: String = c.get_script().resource_path.get_file()
					if not kinds.has(k):
						kinds[k] = []
					kinds[k].append(c)
		var base := await _cost()
		for k in kinds:
			var was := []
			for c: Node in kinds[k]:
				was.append([c.is_processing(), c.is_physics_processing()])
				c.set_process(false)
				c.set_physics_process(false)
			var v := await _cost()
			var b2 := base
			for i in kinds[k].size():
				kinds[k][i].set_process(was[i][0])
				kinds[k][i].set_physics_process(was[i][1])
			base = await _cost()
			print("WHERE  %-26s x%d  %.2f ms" % [k, kinds[k].size(), (b2.y + base.y) * 0.5 - v.y])
		for n in get_nodes_in_group("npcs"):
			for x in n.find_children("Armor_*", "Node3D", true, false):
				x.get_parent().remove_child(x)
				x.queue_free()
		print("WHERE  armour nodes %.2f ms" % (base.y - (await _cost()).y))
	for mode in ["normal", "npcs stopped", "all scripts stopped"]:
		if mode == "npcs stopped":
			for n in get_nodes_in_group("npcs"):
				n.process_mode = Node.PROCESS_MODE_DISABLED
		elif mode == "all scripts stopped":
			scene.process_mode = Node.PROCESS_MODE_DISABLED
		for i in 20:
			await process_frame
		var sum := PackedFloat64Array([0, 0, 0, 0, 0])
		var t0 := Time.get_ticks_usec()
		for i in 60:
			await process_frame
			sum[0] += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
			sum[1] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
			sum[2] += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
			sum[3] += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		print("WHERE %-20s frame %.1f | process %.1f physics %.1f render-cpu %.1f gpu %.1f ms" % [mode, (Time.get_ticks_usec() - t0) / 60000.0, sum[0] / 60, sum[1] / 60, sum[2] / 60, sum[3] / 60])


## Turns each effect off alone, measures the GPU, turns it back on.
func _fx(scene: Node) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var env: Environment = root.get_world_3d().environment
	if env == null:
		for we in root.find_children("*", "WorldEnvironment", true, false):
			env = (we as WorldEnvironment).environment
	var suns := root.find_children("*", "DirectionalLight3D", true, false).filter(func(l): return l.visible and l.shadow_enabled)
	var posts := root.find_children("PainterlyPost", "", true, false)
	var grass := root.find_children("Grass", "", true, false) + root.find_children("ForestGrass", "", true, false) + root.find_children("GroundCover", "", true, false)
	var omni := root.find_children("*", "OmniLight3D", true, false)
	var toggles := {
		"ssao": [func(on): env.ssao_enabled = on, env and env.ssao_enabled],
		"ssil": [func(on): env.ssil_enabled = on, env and env.ssil_enabled],
		"sdfgi": [func(on): env.sdfgi_enabled = on, env and env.sdfgi_enabled],
		"glow": [func(on): env.glow_enabled = on, env and env.glow_enabled],
		"fog": [func(on): env.fog_enabled = on, env and env.fog_enabled],
		"volumetric fog": [func(on): env.volumetric_fog_enabled = on, env and env.volumetric_fog_enabled],
		"ssr": [func(on): env.ssr_enabled = on, env and env.ssr_enabled],
		"sun shadows": [func(on): for l in suns: l.shadow_enabled = on, not suns.is_empty()],
		"painterly post": [func(on): for p in posts: p.visible = on, not posts.is_empty()],
		"grass + ground cover": [func(on): for g in grass: g.visible = on, not grass.is_empty()],
		"omni lights": [func(on): for l in omni: l.visible = on, not omni.is_empty()],
		# not off, but cheaper: what fewer shadow passes would save
		"sun 2 splits": [func(on): for l in suns: l.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if on else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, not suns.is_empty()],
		"sun max 120 m": [func(on): for l in suns: l.directional_shadow_max_distance = l.get_meta("was_max", l.directional_shadow_max_distance) if on else _keep_max(l), not suns.is_empty()],
	}
	var base := await _gpu()
	print("FX all on: gpu %.2f ms, frame %.2f ms, render-cpu %.2f ms" % [base, _last_frame, _last_rcpu])
	var bf := _last_frame
	var br := _last_rcpu
	for k: String in toggles:
		if not toggles[k][1]:
			print("FX %-22s (not used here)" % k)
			continue
		toggles[k][0].call(false)
		var off := await _gpu()
		toggles[k][0].call(true)
		print("FX %-22s saves gpu %.2f, frame %.2f, render-cpu %.2f ms" % [k, base - off, bf - _last_frame, br - _last_rcpu])


func _keep_max(l: DirectionalLight3D) -> float:
	l.set_meta("was_max", l.directional_shadow_max_distance)
	return 120.0


var _last_frame := 0.0
var _last_rcpu := 0.0


## GPU ms; also leaves the frame and render-submission ms in _last_frame / _last_rcpu.
func _gpu() -> float:
	for i in 15:
		await process_frame
	var sum := 0.0
	var rc := 0.0
	var vp := root.get_viewport_rid()
	var t0 := Time.get_ticks_usec()
	for i in 45:
		await process_frame
		sum += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		rc += RenderingServer.viewport_get_measured_render_time_cpu(vp) + RenderingServer.get_frame_setup_time_cpu()
	_last_frame = (Time.get_ticks_usec() - t0) / 45000.0
	_last_rcpu = rc / 45.0
	return sum / 45.0


func _cost() -> Vector2:
	for i in 4:
		await process_frame
	var t := Time.get_ticks_usec()
	for i in 40:
		await process_frame
	return Vector2(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), (Time.get_ticks_usec() - t) / 40000.0)
