extends SceneTree
## What each thing in the picture costs at the slowest spots of the lag walk: one is switched off at a time, and the
## whole frame, the processor's share of drawing and the graphics card's time are read with and without it.
##   godot --rendering-driver vulkan --windowed --resolution 1920x1080 --audio-driver Dummy --path . \
##     --script res://tests/part_cost.gd [-- --only=town|beyond --frames=150 --base]
## About 3 minutes a place on the PC. Prints PART lines: "saves" is what is gained with the thing off, in ms:
## frame / drawing on the processor / graphics card. Under 0.3 is noise.
## --count (cloud, no graphics card needed): draws and triangles of each part instead of times, in the picture and in
## the sun's shadow: xvfb-run -a godot --rendering-driver opengl3 --resolution 320x180 ... -- --count --only=town
## --more: finer questions (kinds of shadows, SSAO steps, each layer of the HUD) instead of the parts of the place.
## --passes: where the time goes inside the renderer, pass by pass, nothing switched off. Start Godot with --gpu-profile
## and have debug/settings/profiler/max_timestamp_query_elements=4096 in the copy's override.cfg.
## --inside=Sight_glasswind_steppe: the children of that one node instead of the whole place, and their shadows alone.
## --base: only the four directions at each spot, each with FirstPass and without, and a picture of both in user://shots.

const TOWN := [Vector2(26, -133), Vector2(-16, -67), Vector2(3, -100)]
const BEYOND := [Vector2(-339, -159), Vector2(-431, -1065), Vector2(-395, -1651), Vector2(-558, 99)]

var only := ""
var frames := 150
var base := false
var count := false
var more := false
var passes := false
var inside := ""
var spot := -1
var ctl: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		elif a.begins_with("--frames="):
			frames = int(a.substr(9))
		elif a == "--base":
			base = true
		elif a == "--more":
			more = true
		elif a.begins_with("--inside="):
			inside = a.substr(9)
		elif a == "--passes":
			passes = true
		elif a == "--count":
			count = true
		elif a.begins_with("--spot="):
			spot = int(a.substr(7))
	_run.call_deferred()


func _loaded(from: Node) -> void:
	var loading: Node = root.get_node("Loading")
	await process_frame
	while current_scene == from or loading.get("busy") or not (current_scene and current_scene.get("player")):
		if loading.get("_waiting_key"):
			var k := InputEventKey.new()
			k.keycode = KEY_SPACE
			k.pressed = true
			root.push_input(k)
		await process_frame


var drawn := Vector2.ZERO

func _read(v: RID) -> void:
	drawn = Vector2(RenderingServer.viewport_get_measured_render_time_cpu(v) + RenderingServer.get_frame_setup_time_cpu(),
		RenderingServer.viewport_get_measured_render_time_gpu(v))


## [whole frame, drawing on the processor, graphics card] in ms.
func _mean(n: int) -> Vector3:
	for i in 12:
		await process_frame
	var v := root.get_viewport_rid()
	var sum := Vector3.ZERO
	var t := Time.get_ticks_usec()
	for i in n:
		await process_frame
		RenderingServer.call_on_render_thread(_read.bind(v))      # asking from here would wait for a render thread
		sum.y += drawn.x
		sum.z += drawn.y
	sum.x = (Time.get_ticks_usec() - t) / 1000.0
	return sum / n


func _all(kind: String) -> Array:
	return root.find_children("*", kind, true, false)


## The game's own split of a frame (FrameLog.parts), mean: builders, scripts, physics, late, the rest (drawing, card, system)
func _split(n: int) -> String:
	var log_: Array = root.find_children("*", "", true, false).filter(func(x: Node) -> bool: return x is FrameLog)
	if log_.is_empty():
		return ""
	var sum := [0.0, 0.0, 0.0, 0.0, 0.0]
	for i in n:
		await process_frame
		for k in mini(5, log_[0].parts.size()):
			sum[k] += float(log_[0].parts[k]) / n
	return "builders %.1f, scripts %.1f, physics %.1f, late %.1f, rest %.1f" % sum


## name -> Callable(false) to switch it off, Callable(true) to put it back
func _things() -> Dictionary:
	if inside != "":
		var got := {}
		for c: Node in root.find_child(inside, true, false).get_children():
			if c is Node3D and c.visible:
				(got.get_or_add(String(c.name).rstrip("0123456789"), []) as Array).append(c)
		var switches := {}
		for nm: String in got:
			var geo: Array = []
			for c: Node3D in got[nm]:
				geo.append_array(([c] if c is GeometryInstance3D else []) + c.find_children("*", "GeometryInstance3D", true, false))
			switches["in " + nm] = func(on: bool) -> void:
				for c: Node3D in got[nm]:
					c.visible = on
			geo = geo.filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow == 1)
			if not geo.is_empty():
				switches["shadow of " + nm] = func(on: bool) -> void:
					for g: GeometryInstance3D in geo:
						g.cast_shadow = 1 if on else 0
		return switches
	var env: Environment = root.get_camera_3d().environment if root.get_camera_3d().environment else root.world_3d.environment
	var suns := _all("DirectionalLight3D").filter(func(l: DirectionalLight3D) -> bool: return l.shadow_enabled and l.is_visible_in_tree())
	var was := {}
	var hide := func(list: Array, on: bool) -> void:
		for n in list:
			if is_instance_valid(n):
				if not on:
					was[n] = n.visible
					n.visible = false
				elif was.has(n):
					n.visible = was[n]
	var put := func(list: Array, what: String, off: Variant, on: bool) -> void:
		for n in list:
			if is_instance_valid(n):
				var key := [n, what]
				if not on:
					was[key] = n.get(what)
					n.set(what, off)
				elif was.has(key):
					n.set(what, was[key])
	var out := {
		"whole game paused": func(on: bool) -> void: paused = not on,
		"sun shadows": func(on: bool) -> void: put.call(suns, "shadow_enabled", false, on),
		"sun shadows, 2 splits for 4": func(on: bool) -> void: put.call(suns, "directional_shadow_mode", DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS, on),
		"sun shadows, half the reach": func(on: bool) -> void: put.call(suns, "directional_shadow_max_distance", suns[0].directional_shadow_max_distance * 0.5 if suns else 100.0, on),
		"sun shadow map 2048 for 4096": func(on: bool) -> void: RenderingServer.directional_shadow_atlas_set_size(4096 if on else 2048, true),
		"SSAO": func(on: bool) -> void: put.call([env], "ssao_enabled", false, on),
		"glow": func(on: bool) -> void: put.call([env], "glow_enabled", false, on),
		"fog": func(on: bool) -> void: put.call([env], "fog_enabled", false, on),
		"sky": func(on: bool) -> void: put.call([env], "background_mode", Environment.BG_COLOR, on),
		"5/6 of the lines (900 for 1080)": func(on: bool) -> void: put.call([root], "scaling_3d_scale", root.scaling_3d_scale * 5.0 / 6.0, on),
		"FSR 2 (plain stretch)": func(on: bool) -> void: put.call([root], "scaling_3d_mode", Viewport.SCALING_3D_MODE_BILINEAR, on),
		"finer models (LOD threshold x2)": func(on: bool) -> void: put.call([root], "mesh_lod_threshold", root.mesh_lod_threshold * 2.0, on),
		"lamps and spots": func(on: bool) -> void: hide.call(_all("OmniLight3D") + _all("SpotLight3D"), on),
		"lamps' shadows": func(on: bool) -> void: put.call(_all("OmniLight3D") + _all("SpotLight3D"), "shadow_enabled", false, on),
		"particles": func(on: bool) -> void: hide.call(_all("GPUParticles3D") + _all("CPUParticles3D"), on),
		"HUD": func(on: bool) -> void: hide.call(_all("CanvasLayer"), on),
		"people and creatures": func(on: bool) -> void: hide.call(_all("CharacterBody3D").filter(func(b: Node) -> bool: return b != current_scene.get("player")), on),
		"small pictures in pictures": func(on: bool) -> void: put.call(_all("SubViewport"), "render_target_update_mode", SubViewport.UPDATE_DISABLED, on),
		"painterly finish": func(on: bool) -> void: hide.call(root.get_camera_3d().find_children("*", "MeshInstance3D", true, false), on),
	}
	# second look (--more): finer questions, without the parts of the place
	if more:
		var people: Array = []
		for b in _all("CharacterBody3D"):
			people.append_array(b.find_children("*", "GeometryInstance3D", true, false).filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow == 1))
		var eye := root.get_camera_3d().global_position
		var meshes := _all("MeshInstance3D").filter(func(g: MeshInstance3D) -> bool: return g.cast_shadow == 1 and g.mesh != null)
		var ssao := func(q: int, blur: int) -> void: RenderingServer.environment_set_ssao_quality(q as RenderingServer.EnvironmentSSAOQuality, true, 0.5, blur, 50.0, 300.0)
		var q: int = clampi(int(GameSettings.get_value("ao_quality")), 0, 3)
		out.merge({
			"the land (no 3D at all)": func(on: bool) -> void: put.call([root], "disable_3d", true, on),
			"SSAO very low": func(on: bool) -> void: ssao.call(q if on else 0, 2),
			"SSAO 1 blur for 2": func(on: bool) -> void: ssao.call(q, 2 if on else 1),
			"SSAO very low, 1 blur": func(on: bool) -> void: ssao.call(q if on else 0, 2 if on else 1),
			"shadow splits blended": func(on: bool) -> void: put.call(suns, "directional_shadow_blend_splits", false, on),
			"soft shadow filter": func(on: bool) -> void: RenderingServer.directional_soft_shadow_filter_set_quality(ProjectSettings.get_setting("rendering/lights_and_shadows/directional_shadow/soft_shadow_filter_quality") if on else RenderingServer.SHADOW_QUALITY_HARD),
			"people's shadows": func(on: bool) -> void: put.call(people, "cast_shadow", 0, on),
			"people's shadows past 30 m": func(on: bool) -> void: put.call(people.filter(func(g: Node3D) -> bool: return g.global_position.distance_to(eye) > 30.0), "cast_shadow", 0, on),
			"shadows of single things under 2 m past 30 m": func(on: bool) -> void: put.call(meshes.filter(func(g: MeshInstance3D) -> bool: return g.global_position.distance_to(eye) > 30.0 and (g.global_transform * g.get_aabb()).size.length() < 2.0), "cast_shadow", 0, on),
			"shadows of fields (MultiMesh)": func(on: bool) -> void: put.call(_all("MultiMeshInstance3D").filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow == 1), "cast_shadow", 0, on),
			"shadows of buildings (Shadow nodes)": func(on: bool) -> void: put.call(_all("MeshInstance3D").filter(func(g: GeometryInstance3D) -> bool: return g.cast_shadow == 3), "visible", false, on),
			"skeletons": func(on: bool) -> void: hide.call(_all("Skeleton3D"), on),
			"animation players": func(on: bool) -> void: put.call(_all("AnimationMixer"), "active", false, on),
			"physics at 60": func(on: bool) -> void: Engine.physics_ticks_per_second = 60 if on else 10,
		})
		for l in _all("CanvasLayer"):
			if l.visible:
				out["layer %s" % l.get_path()] = func(on: bool) -> void: hide.call([l], on)
		return out
	# the parts of the place, by name, numbers left out
	var parts := {}
	var homes: Array = [current_scene]
	for p in ["Outpost", "Outpost/Town", "Scatter"]:
		if current_scene.get_node_or_null(p):
			homes.append(current_scene.get_node(p))
	for h: Node in homes:
		for c in h.get_children():
			if not c is Node3D or c is Light3D or c == current_scene.get("player") or not c.visible or c in homes:
				continue
			var nm := ""
			for ch in String(c.name).trim_prefix("@"):
				if (ch >= "0" and ch <= "9") or ch == "@" or ch == "-":
					break
				nm += ch
			if c is GeometryInstance3D or not c.find_children("*", "GeometryInstance3D", true, false).is_empty():
				(parts.get_or_add("%s/%s" % [h.name, nm.trim_suffix("_")], []) as Array).append(c)
	for nm: String in parts:
		out["part " + nm] = func(on: bool) -> void: hide.call(parts[nm], on)
	return out


## [draws, thousand triangles] in the picture, then in shadows
func _counts() -> Array:
	for i in 3:
		await process_frame
	var v := root.get_viewport_rid()
	var out := []
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		out.append(RenderingServer.viewport_get_render_info(v, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME))
		out.append(RenderingServer.viewport_get_render_info(v, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000)
	return out


func _count_spot(label: String) -> void:
	root.mesh_lod_threshold = root.size.x / 1920.0      # as fine as on the 1920 wide picture
	for y in [0, 90, 180, 270]:
		if ctl:
			ctl._yaw = deg_to_rad(y)
		await create_timer(1.0).timeout
		var all: Array = await _counts()
		print("COUNT %s facing %d: picture %d draws %d k, shadow %d draws %d k" % ([label, y] + all))
		var things := _things()
		var got := []
		for nm: String in things:
			if nm.begins_with("part ") or nm in ["people and creatures", "particles", "lamps' shadows", "sun shadows"]:
				(things[nm] as Callable).call(false)
				var off: Array = await _counts()
				(things[nm] as Callable).call(true)
				got.append([nm, all[0] - off[0], all[1] - off[1], all[2] - off[2], all[3] - off[3]])
		got.sort_custom(func(a: Array, b: Array) -> bool: return a[1] + a[3] > b[1] + b[3])
		for g: Array in got.slice(0, 24):
			print("COUNT   %-44s %5d %6d k | %5d %6d k" % g)


## Mean ms of every pass of the renderer over n frames: [graphics card, processor], dearest first.
func _passes(label: String, n: int) -> void:
	var rd := RenderingServer.get_rendering_device()
	var sum := {}
	var seen := -1
	var got := 0
	for i in n:
		await process_frame
		if int(rd.get_captured_timestamps_frame()) == seen:
			continue
		seen = rd.get_captured_timestamps_frame()
		got += 1
		var up: Array[String] = []
		for k in rd.get_captured_timestamps_count() - 1:
			var nm := rd.get_captured_timestamp_name(k)
			if nm.begins_with("> "):
				up.append(nm.substr(2))
				nm = "(start)"
			elif nm.begins_with("< "):
				up.pop_back()
				nm = "(after %s)" % nm.substr(2)
			var key := "%s: %s" % [up[-1] if not up.is_empty() else "", nm.get_slice("_4", 0)]
			var e: Array = sum.get_or_add(key, [0.0, 0.0])
			e[0] += (rd.get_captured_timestamp_gpu_time(k + 1) - rd.get_captured_timestamp_gpu_time(k)) / 1e6
			e[1] += (rd.get_captured_timestamp_cpu_time(k + 1) - rd.get_captured_timestamp_cpu_time(k)) / 1e3
	var keys := sum.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return sum[a][0] + sum[a][1] > sum[b][0] + sum[b][1])
	for k: String in keys.slice(0, 26):
		print("PASS %s | %-64s card %5.2f  processor %5.2f" % [label, k, sum[k][0] / got, sum[k][1] / got])


func _shoot(nm: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	DirAccess.make_dir_recursive_absolute("user://shots")
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.resize(1280, 1280 * img.get_height() / img.get_width(), Image.INTERPOLATE_LANCZOS)
	img.save_jpg("user://shots/%s.jpg" % nm, 0.9)


func _spot(label: String, at: Vector2) -> void:
	var pl: Node3D = current_scene.player
	pl.global_position = Vector3(at.x, pl.global_position.y + 40.0, at.y)
	ctl = pl.get_node_or_null("PlayerController")
	await create_timer(12.0).timeout      # what goes up near the player stands by then
	if count:
		await _count_spot(label)
		return
	var worst := Vector3.ZERO
	var yaw := 0
	for y in [0, 90, 180, 270]:
		if ctl:
			ctl._yaw = deg_to_rad(y)
		await create_timer(1.5).timeout
		var m: Vector3 = await _mean(frames / 2)
		print("PART %s facing %d: frame %.1f, drawing on the processor %.1f, card %.1f" % [label, y, m.x, m.y, m.z])
		if m.x > worst.x:
			worst = m
			yaw = y
		if passes:
			print("PART %s split: %s" % [label, await _split(frames / 2)])
			await _passes("%s facing %d" % [label.get_slice(" (", 0), y], frames)
		if base and FirstPass._shown:
			await _shoot("%s_%d_once" % [label.get_slice(" (", 0).replace(" ", "_"), y])
			RenderingServer.global_shader_parameter_set("first_pass", load("res://art/textures/turf/none.png"))
			var twice: Vector3 = await _mean(frames / 2)
			print("PART %s facing %d, surfaces worked out twice: frame %.1f, drawing on the processor %.1f, card %.1f" % [label, y, twice.x, twice.y, twice.z])
			await _shoot("%s_%d_twice" % [label.get_slice(" (", 0).replace(" ", "_"), y])
			RenderingServer.global_shader_parameter_set("first_pass", FirstPass._shown)
	if base or passes:
		return
	if ctl:
		ctl._yaw = deg_to_rad(yaw)
	await create_timer(1.5).timeout
	# DayNight sets the sun and the air every frame: they are held still while things are switched.
	var held := []
	for n in root.find_children("*", "", true, false):
		var s: Script = n.get_script()
		if s and s.resource_path.get_file() in ["day_night.gd", "beyond_atmosphere.gd"] and n.is_processing():
			n.set_process(false)
			held.append(n)
	var things := _things()
	var on: Vector3 = await _mean(frames)
	print("PART %s facing %d, all on: frame %.1f, drawing on the processor %.1f, card %.1f | %d draws, %.1f M triangles" % [label, yaw, on.x, on.y, on.z,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	print("PART %s split: %s" % [label, await _split(frames)])
	var got := []
	for nm: String in things:
		var n := frames / 4 if nm.begins_with("part ") else frames
		(things[nm] as Callable).call(false)
		var off: Vector3 = await _mean(n)
		(things[nm] as Callable).call(true)
		var back: Vector3 = await _mean(n)
		got.append([nm, (on + back) * 0.5 - off])
		on = back
	got.sort_custom(func(a: Array, b: Array) -> bool: return maxf(a[1].x, a[1].z) > maxf(b[1].x, b[1].z))
	for g: Array in got:
		if absf(g[1].x) > 0.25 or absf(g[1].z) > 0.15 or not String(g[0]).begins_with("part "):
			print("PART %s | %-40s saves %5.1f / %5.1f / %5.1f" % [label, g[0], g[1].x, g[1].y, g[1].z])
	for n: Node in held:
		n.set_process(true)


func _run() -> void:
	OS.low_processor_usage_mode = false
	OS.low_processor_usage_mode_sleep_usec = 0
	SaveGame.intro_done = true
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	if only != "beyond":
		var was := current_scene
		change_scene_to_file(BeyondTravel.OUTPOST_SCENE)
		await _loaded(was)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		await create_timer(20.0).timeout
		for i in TOWN.size():
			if spot < 0 or spot == i:
				await _spot("town %d (%d, %d)" % [i, TOWN[i].x, TOWN[i].y], TOWN[i])
	if only != "town":
		var was := current_scene
		BeyondTravel.enter(self, &"verdant_gate")
		await _loaded(was)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = 0
		await create_timer(20.0).timeout
		for i in BEYOND.size():
			if spot < 0 or spot == i:
				await _spot("beyond %d (%d, %d)" % [i, BEYOND[i].x, BEYOND[i].y], BEYOND[i])
	print("PART done")
	OS.kill(OS.get_process_id())
