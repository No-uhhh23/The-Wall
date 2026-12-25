extends SceneTree
## A walk along Lantern Way with the market stalls passing right behind the camera: how far the camera jumps per
## frame, headless; with --shots=from:to:step also a picture of those frames (what the player sees).
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --audio-driver Dummy --path . --script res://tests/camera_walk.gd
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --fixed-fps 60 ... -- --shots=200:260:4 --out=/tmp/walk
## Also runs on versions without CameraArm, to compare. Use a scratch XDG_DATA_HOME.

var shots := PackedInt32Array()
var out := "/tmp/walk"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			for n in a.get_slice("=", 1).split(":"):
				shots.append(int(n))
		elif a.begins_with("--out="):
			out = a.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	seed(1)
	RenderingServer.render_loop_enabled = false
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(960, 540)
	WorldTime.set_time(2, 12.0)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 120:
		await process_frame
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	var pc: Node = scene.find_child("PlayerController", true, false)
	var p: Adventurer = pc.get_parent()
	var cam: Camera3D = pc.camera
	cam.current = true
	pc.process_mode = Node.PROCESS_MODE_ALWAYS
	var town: Node = scene.outpost.town
	var row: Array = town._stalls.filter(func(st: Dictionary) -> bool: return st.n.x > 0.0)
	row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at.y > b.at.y)
	print("%d stalls on this side" % row.size())
	var jumps := {0.1: 0, 0.35: 0, 1.0: 0}
	var worst := 0.0
	var frame := 0
	var at: Array = []
	for st: Dictionary in row:
		var inward := Vector3(-st.n.x, 0, -st.n.y).normalized()          # towards the street
		var along := inward.cross(Vector3.UP).normalized()
		var from := Vector3(st.at.x, st.level + 0.3, st.at.y) + inward * 3.3 - along * 4.0
		p.global_position = from
		p.velocity = Vector3.ZERO
		pc._yaw = atan2(-inward.x, -inward.z)
		pc._pitch = -0.12
		for i in 30:
			await process_frame
		var last: float = cam.global_position.distance_to(pc.pivot.global_position)
		Input.action_press("move_right")
		for i in 100:
			await process_frame
			var d: float = cam.global_position.distance_to(pc.pivot.global_position)
			for j: float in jumps:
				if absf(d - last) > j:
					jumps[j] += 1
			worst = maxf(worst, absf(d - last))
			if absf(d - last) > 0.35:
				at.append("%d (%.2f to %.2f)" % [frame, last, d])
			last = d
			if shots.size() == 3 and frame >= shots[0] and frame <= shots[1] and (frame - shots[0]) % shots[2] == 0:
				RenderingServer.force_draw(false)
				RenderingServer.force_draw(false)
				root.get_texture().get_image().save_jpg("%s/%04d.jpg" % [out, frame], 0.9)
			frame += 1
		Input.action_release("move_right")
		if shots.size() == 3 and frame > shots[1]:
			break
	print("walk of %d frames: moves over 0.1 m a frame %d, over 0.35 m %d, over 1 m %d; the biggest %.2f m" % [frame, jumps[0.1], jumps[0.35], jumps[1.0], worst])
	print("at frames ", ", ".join(at.slice(0, 40)))
	OS.kill(OS.get_process_id())
