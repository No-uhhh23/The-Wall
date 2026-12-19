extends SceneTree
## Renders the outpost at different hours of the day.
## Run (needs a renderer): godot --audio-driver Dummy --path . --script res://tests/day_night_shots.gd [-- --hours=6.2,12,22 --views=cliff,town]
## Saves PNGs to user://shots/daynight_<view>_<hhmm>.png.

const VIEWS := {
	# name: [eye, yaw (0 = toward the Wall, + = right), pitch]
	"cliff": [Vector3(-30, 1.8, 37), 160.0, -7.0],
	"sky": [Vector3(-30, 1.8, 37), 160.0, 24.0],
	"town": [Vector3(-4, 1.8, 30), -4.0, 6.0],
	"wall": [Vector3(10, 1.8, -150), 6.0, 22.0],
}
const HOURS := [5.6, 7.0, 12.5, 18.0, 18.9, 19.7, 23.0]


func _initialize() -> void:
	var hours: Array = HOURS
	var views: Array = VIEWS.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = Array(a.substr(8).split(",")).map(func(x): return float(x))
		if a.begins_with("--views="):
			views = Array(a.substr(8).split(","))
	await process_frame   # autoloads (GameClock) come in after _initialize
	SaveGame.intro_done = true
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 30000.0
	world.add_child(cam)
	await process_frame
	if world.get_node_or_null("DayNight") == null:
		DayNight.attach(world)
	var pl := world.get_node_or_null("Player")
	if pl:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.visible = false
	for w in world.find_children("*", "Node3D", true, false):
		if w is TheWall:
			(w as TheWall).finish_now()
	WorldTime.frozen = true
	ArtStyle.add_post(cam)
	await create_timer(3.0).timeout
	DirAccess.make_dir_recursive_absolute("user://shots")
	for h in hours:
		WorldTime.set_time(3, h)
		for v in views:
			var s: Array = VIEWS[v]
			cam.make_current()
			cam.global_position = s[0]
			cam.rotation = Vector3(deg_to_rad(s[2]), deg_to_rad(-s[1]), 0)
			await create_timer(1.3).timeout   # vista re-reads the sky every second
			for i in 4:
				await process_frame
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			var p := "user://shots/daynight_%s_%s.png" % [v, WorldTime.clock_text(h).replace(":", "")]
			img.save_png(p)
			print("saved ", ProjectSettings.globalize_path(p))
	quit(0)
