extends SceneTree
## How sharp is the far scenery? Same view with several upscalers, still and
## just after a quick pan (ghosting shows there).
##   godot --path . --resolution 1920x1080 --script res://tests/far_view_shots.gd --
##     --out=/tmp/far [--modes=fsr1:0.5,fsr2:0.5,fsr2:0.667,none:1] [--spawn=verdant_gate] [--at=x,z] [--target=x,z] [--gpu=8]
## The number is the 3D scale. --gpu=8 also times each mode over 8 rounds (real card only).

var args := {"out": "/tmp/far", "modes": "fsr1:0.5,fsr2:0.5", "spawn": "verdant_gate", "gpu": "0", "still": "24"}
const MODES := {"none": Viewport.SCALING_3D_MODE_BILINEAR, "fsr1": Viewport.SCALING_3D_MODE_FSR, "fsr2": Viewport.SCALING_3D_MODE_FSR2}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	root.disable_3d = true
	WorldTime.set_time(2, 14.0)
	BeyondTravel.pending_spawn = StringName(args.spawn)
	var t0 := Time.get_ticks_msec()
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	print("LOADED %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	for i in 10:
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var marks := {}
	for l: Node3D in get_nodes_in_group("beyond_landmarks"):
		marks[str(l.name)] = l.global_position
	print("LANDMARKS ", marks)
	var at := _xz(args.get("at", "772.7,-684"))
	var to := _xz(args.get("target", "451,-414"))
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 70.0
	scene.add_child(cam)
	cam.global_position = Vector3(at.x, scene.gen.height_at(at.x, at.y) + float(args.get("up", "5")), at.y)
	cam.look_at(Vector3(to.x, scene.gen.height_at(to.x, to.y) + 20.0, to.y))
	cam.make_current()
	if scene.get("player"):
		scene.player.global_position = cam.global_position + cam.global_basis.z * 6.0
	scene.terrain.viewer = cam
	await scene.terrain.refresh_now(cam.global_position)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var home := cam.global_basis
	root.disable_3d = false
	for spec: String in args.modes.split(","):
		root.scaling_3d_mode = MODES[spec.get_slice(":", 0)]
		root.scaling_3d_scale = float(spec.get_slice(":", 1))
		var tag := spec.replace(":", "_")
		cam.global_basis = home
		await _frames(int(args.still))
		await _save(tag + "_still")
		if args.has("pan"):
			for i in 6:
				cam.rotate_y(0.02)
				await process_frame
			await _save(tag + "_pan")
	if args.gpu != "0":
		await _time(int(args.gpu))
	OS.kill(OS.get_process_id())


## GPU time of each mode, taking turns for `rounds` rounds, so another program
## using the card weighs on all of them alike. Prints each mode's best and median.
func _time(rounds: int) -> void:
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var got := {}
	for r in rounds:
		for spec: String in args.modes.split(","):
			root.scaling_3d_mode = MODES[spec.get_slice(":", 0)]
			root.scaling_3d_scale = float(spec.get_slice(":", 1))
			await _frames(12)
			var all: Array = got.get_or_add(spec, [])
			for i in 20:
				await process_frame
				all.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	for spec: String in got:
		var all: Array = got[spec]
		all.sort()
		print("GPU %-10s best %.2f  low %.2f  median %.2f ms" % [spec, all[0], all[all.size() / 10], all[all.size() / 2]])


func _xz(s: String) -> Vector2:
	var f := s.split_floats(",")
	return Vector2(f[0], f[1])


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _save(nm: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [args.out, nm])
	print("SHOT ", nm, " ", Time.get_ticks_msec() / 1000)
