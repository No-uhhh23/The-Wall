extends SceneTree
## Looks at the storm on the Wall and times it. Needs a renderer; see HANDOFF "The Wall itself".
## Run it muted and off screen: godot --path . --audio-driver Dummy --windowed --position 12000,12000 --script ...
##   --scene=outpost|beyond|bare (just the Wall, quick) --hour=14 --out=<dir> --only=a,b --strike --time (GPU cost with and without the storm)

const OUTPOST := {   # eye, yaw (0 = north, + = right), pitch
	"town": [Vector3(0, 14, 10), 0.0, 60.0],
	"over": [Vector3(0, 1600, 900), 0.0, -25.0],
	"foot": [Vector3(-16, 1.7, -291), 0.0, 68.0],
	"far": [Vector3(0, 40, 340), 0.0, 24.0],
	"side": [Vector3(-300, 650, 300), 20.0, 18.0],
	"inside": [Vector3(60, 930, 40), 25.0, 4.0],
}
const BEYOND := {   # x, z, metres above the ground, yaw (180 = south), pitch
	"near": [447, 1700, 45, 180, 35], "mid": [-300, 1100, 45, 175, 18], "far": [600, 300, 45, 180, 12],
	"vale": [0, -600, 3, 180, 8],
}
var args := {"scene": "outpost", "hour": "14", "out": "user://shots", "only": ""}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var beyond: bool = args.scene == "beyond"
	var hours: PackedStringArray = args.hour.split(",")
	WorldTime.set_time(2, float(hours[0]))
	var scene: Node = _bare() if args.scene == "bare" else load("res://scenes/beyond/beyond.tscn" if beyond else "res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	if beyond:
		if not scene.has_signal("world_ready"):   # a broken script elsewhere: say so instead of hanging
			print("FAIL: the land beyond did not load")
			quit(1)
			return
		await scene.world_ready
	for i in 90:
		await process_frame
	var wall: TheWall = root.find_children("*", "Node3D", true, false).filter(func(n): return n is TheWall)[0]
	wall.finish_now()
	var cam := Camera3D.new()
	cam.far = 8000.0
	cam.fov = 70.0
	scene.add_child(cam)
	if args.has("scale"):   # --scale=0.7: the render scale setting, which also picks the cheaper storm
		root.scaling_3d_scale = float(args.scale)
	var vp := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	var storm: Node3D = wall.get_node("Storm")
	var views: Dictionary = BEYOND if beyond else OUTPOST
	for hour in hours:
		for v: String in views:
			if args.only != "" and not v in args.only.split(","):
				continue
			var s: Array = views[v]
			if beyond:
				cam.global_position = Vector3(s[0], scene.gen.height_at(s[0], s[1]) + s[2], s[1])
				cam.rotation_degrees = Vector3(s[4], s[3], 0)
				scene.terrain.viewer = cam
				scene.terrain.refresh_now(cam.global_position)
			else:
				cam.global_position = s[0]
				cam.rotation_degrees = Vector3(s[2], -s[1], 0)
			cam.make_current()
			for c in root.find_children("*", "CanvasLayer", true, false):
				c.visible = false
			for i in 70:
				WorldTime.set_time(2, float(hour))
				await process_frame
			wall.sync_with_scene()
			if args.has("strike"):
				storm.call("strike")
				for i in 2:
					await process_frame
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/storm_%s_%s_%s.jpg" % [args.out, args.scene, v, hour], 0.9)
			print("SHOT %s %s" % [v, hour])
			if args.has("time"):
				var on: Array[float] = []
				var off: Array[float] = []
				for k in 6:
					storm.visible = true
					on.append(await _gpu(vp))
					storm.visible = false
					off.append(await _gpu(vp))
				storm.visible = true
				on.sort()
				off.sort()
				print("SHOT   gpu with %.2f ms, without %.2f ms: storm %.2f ms" % [on[2], off[2], on[2] - off[2]])
	quit()


func _gpu(vp: RID) -> float:
	for i in 5:
		await process_frame
	var all: Array[float] = []
	for i in 25:
		await process_frame
		all.append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	all.sort()
	return all[8]


func _bare() -> Node3D:
	var n := Node3D.new()
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.62, 0.85)
	env.fog_enabled = true
	env.fog_light_color = Color(0.68, 0.66, 0.64)
	env.fog_density = 0.0012
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	n.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 150, 0)
	n.add_child(sun)
	var wall := TheWall.new()
	wall.ambience = false
	wall.position.z = -300.0
	n.add_child(wall)
	return n
