extends SceneTree
## What a crowd in armour costs to draw: frame, GPU and CPU time, draw calls and
## triangles for 1 and 18 people, near and far, at 1920x1080.
##   Godot --audio-driver Dummy --path . --windowed --resolution 64x64 --position 12000,12000 \
##     --script res://tests/people_perf.gd [-- --still]

const SETS := ["voidweave", "thornbark", "argent_bastion", "tidescale", "wyrmscale", "sunforged", "wallwarden", "outrider", "tollkeeper"]
const CLASSES := ["shadow", "life", "metal", "water", "dragon"]


func _initialize() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := SubViewport.new()
	vp.size = Vector2i(1920, 1080)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	RenderingServer.viewport_set_measure_render_time(vp.get_viewport_rid(), true)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	vp.add_child(env)
	vp.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var cam := Camera3D.new()
	cam.fov = 60
	vp.add_child(cam)
	cam.current = true
	var bodies := []
	for i in 18:
		var body := CharacterBody3D.new()
		body.position = Vector3((i % 6 - 2.5) * 1.3, 0, (i / 6) * 1.6)
		vp.add_child(body)
		var look := CharacterLook.new()
		look.name = "Look"
		look.class_id = CLASSES[i % 5]
		look.sex = "male" if i % 2 else "female"
		body.add_child(look)
		bodies.append(body)
	for i in 10:
		await process_frame
	for i in 18:
		var ids := []
		for slot in ["head", "chest", "hands", "legs", "feet"]:
			ids.append(SETS[i % SETS.size()] + "_" + slot)
		Equipment.of(bodies[i]).equip_many(ids)
	for shot in [["empty", 0, 5.0], ["1 near", 1, 3.0], ["18 near", 18, 5.0], ["18 at 20 m", 18, 20.0], ["18 at 45 m", 18, 45.0], ["empty again", 0, 5.0], ["18 near again", 18, 5.0]]:
		for i in 18:
			bodies[i].visible = i < shot[1]
			bodies[i].process_mode = Node.PROCESS_MODE_INHERIT if i < shot[1] else Node.PROCESS_MODE_DISABLED
		for i in 18:      # clothes hanging still, to see what their motion costs
			var cloth: Node = bodies[i].get_node("Look/ClothDriver")
			cloth.process_mode = Node.PROCESS_MODE_DISABLED if "--still" in OS.get_cmdline_user_args() else Node.PROCESS_MODE_INHERIT
		cam.position = Vector3(0 if shot[1] != 1 else -3.25, 1.5, -float(shot[2]))
		cam.rotation.y = PI
		for i in 90:
			await process_frame
		var rid := vp.get_viewport_rid()
		var all := []
		var gpu := []
		var cpu := []
		var last := Time.get_ticks_usec()
		for i in 400:
			await process_frame
			var now := Time.get_ticks_usec()
			all.append((now - last) / 1000.0)
			last = now
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
		all.sort(); gpu.sort(); cpu.sort()
		var calls := 0
		var prims := 0
		for t in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
			calls += RenderingServer.viewport_get_render_info(rid, t, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
			prims += RenderingServer.viewport_get_render_info(rid, t, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
		print("PERF %-14s frame %.2f ms  gpu %.2f  cpu %.2f  calls %d  tris %d" % [shot[0], all[200], gpu[200], cpu[200], calls, prims])
	quit()
